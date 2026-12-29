import AppKit
import OSLog
import TransomBridge
import TransomCore

@MainActor
protocol DragWorker {
    func focus(_ token: WindowToken, permit: OperationPermit,
               completion: @escaping @MainActor (Result<Void, Error>) -> Void)
    func move(_ token: WindowToken, nextPoint: @escaping @Sendable () -> Point?, thorough: Bool,
              permit: OperationPermit, completion: @escaping @MainActor (Result<Void, Error>) -> Void)
}
extension AXAppWorker: DragWorker {}

@MainActor
final class DragCoordinator {
    /// One slot shared by the input handler and this session's AX worker.
    /// Taking it commits the point for one write; later input stays pending for the next write.
    private final class Destinations: @unchecked Sendable {
        private let lock = NSLock()
        private var latest: Point?
        private var pending = false

        var hasPending: Bool { lock.withLock { pending } }

        func offer(_ point: Point) {
            guard point.x.isFinite, point.y.isFinite else { return }
            lock.withLock {
                guard latest != point else { return }
                latest = point
                pending = true
            }
        }

        func take() -> Point? {
            lock.withLock {
                guard pending else { return nil }
                pending = false
                return latest
            }
        }
    }

    @MainActor private final class Session {
        enum Phase { case awaitingFocus, awaitingFirstMove, tracking }

        let id = UUID()
        let token: WindowToken
        let worker: any DragWorker
        let origin: Rect
        let initialMouse: Point
        let permit: OperationPermit
        var native: NativeHandoff?
        let destinations = Destinations()
        var phase = Phase.awaitingFocus
        var hasDragged = false
        var released = false
        var releasedAt: TimeInterval?
        var inFlight = false
        var lastThoroughCheck: TimeInterval?
        init(token: WindowToken, worker: any DragWorker, origin: Rect, mouse: Point, permit: OperationPermit) {
            self.token = token; self.worker = worker; self.origin = origin; initialMouse = mouse; self.permit = permit
        }
    }
    private final class NativeHandoff {
        enum Phase { case waiting, validating, accepted, fallback }
        let request: NativeDragRequest
        let prepare: () -> Bool
        let authorization = NativeDragAuthorization()
        var phase = Phase.waiting
        var pressEndedAt: TimeInterval?
        var releaseCorrection: NativeDragRelease?

        init(request: NativeDragRequest, prepare: @escaping () -> Bool) {
            self.request = request
            self.prepare = prepare
        }
    }
    private static let logger = Logger(subsystem: "dev.local.Transom", category: "drag")
    var onStatus: ((String) -> Void)?
    /// The drag can proceed. Only a normal focus request can require reordering the header.
    var onReady: ((_ token: WindowToken, _ wasRaised: Bool) -> Void)?
    /// macOS accepted the handoff and the original press is still held.
    var onNativeAccepted: ((WindowToken) -> Void)?
    /// The AX position write succeeded; the caller samples the visible frame.
    var onMoved: ((WindowToken) -> Void)?
    /// The session ended (release, failure or cancellation) after at least one step was attempted.
    var onFinished: ((WindowToken) -> Void)?
    private var session: Session?
    private let makePermit: () -> OperationPermit
    private let activate: (WindowToken) -> Bool
    private let clock: () -> TimeInterval
    private let readNativeButtons: @Sendable () -> WBNativeDragButtons
    private let scheduleReleaseCheck: NativeDragRelease.Scheduler
    private var lastNativePress: UInt32?
    private static let releaseTimeout: TimeInterval = 3
    init(makePermit: @escaping () -> OperationPermit = { OperationPermit(lifetime: 180) },
         activate: @escaping (WindowToken) -> Bool = { token in
             guard let app = NSRunningApplication(processIdentifier: token.pid), !app.isTerminated else { return false }
             _ = app.activate()
             return true
         }, clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
         readNativeButtons: @escaping @Sendable () -> WBNativeDragButtons = { WBReadNativeDragButtons() },
         scheduleReleaseCheck: @escaping NativeDragRelease.Scheduler = { delay, check in
             DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: check)
         }) {
        self.makePermit = makePermit
        self.activate = activate
        self.clock = clock
        self.readNativeButtons = readNativeButtons
        self.scheduleReleaseCheck = scheduleReleaseCheck
    }
    /// Height of the external header; a drag keeps this much of the bar reachable on the target screen.
    var headerHeight = Geometry.headerHeight
    var target: WindowToken? { session?.token }
    var nativeDragTarget: WindowToken? {
        guard let session, !session.released, let native = session.native,
              native.pressEndedAt == nil, native.authorization.isTracking else { return nil }
        return session.token
    }

    func releaseIfExpired() {
        guard let session else { return }
        if let native = session.native {
            let current = readNativeButtons()
            if current.downs != native.request.buttons.downs {
                cancel()
                return
            }
            if !native.request.isHeld(in: current) {
                native.authorization.cancel()
                if native.phase == .validating || native.phase == .accepted,
                   session.permit.isValid(), native.releaseCorrection?.mayWaitForRelease(at: clock(), buttons: current) == true {
                    native.pressEndedAt = native.pressEndedAt ?? clock()
                    return
                }
                if native.phase == .accepted || native.authorization.isTracking { cancel(); return }
                // An unsuccessful handoff normally gets the original AppKit mouse-up. Give it a
                // chance to deliver the exact release point before clearing a missing mouse-up.
                let now = clock()
                native.pressEndedAt = native.pressEndedAt ?? now
                if let endedAt = native.pressEndedAt, now - endedAt >= Self.releaseTimeout {
                    cancel()
                    return
                }
            }
        }
        if !session.permit.isValid() || (session.phase != .tracking && session.releasedAt.map { clock() - $0 >= Self.releaseTimeout } == true) {
            cancel()
        }
    }

    func cancel() {
        guard let session else { return }
        cancelNativeRelease()
        session.native?.authorization.cancel()
        session.permit.cancel()
        self.session = nil
        if session.phase == .tracking || session.native?.authorization.isTracking == true { onFinished?(session.token) }
    }
    func begin(token: WindowToken, worker: any DragWorker, frame: Rect, initialMouse: Point,
               nativeRequest: NativeDragRequest? = nil, preferNativeBeforeFocus: Bool = false,
               releaseCorrection: NativeDragRelease? = nil, prepareNative: @escaping () -> Bool = { true }) {
        if let nativeRequest, nativeRequest.buttons.downs == lastNativePress { return }
        cancel()
        let session = Session(token: token, worker: worker, origin: frame, mouse: initialMouse, permit: makePermit())
        if let nativeRequest, worker is any NativeDragWorker {
            session.native = NativeHandoff(request: nativeRequest, prepare: prepareNative)
            if preferNativeBeforeFocus { session.native?.releaseCorrection = releaseCorrection }
        }
        self.session = session
        if preferNativeBeforeFocus, session.native != nil {
            // An initially focused drag must keep its target's live focus, even if handoff fails.
            session.phase = .awaitingFirstMove
        } else {
            requestFocus(for: session)
        }
    }
    private func requestFocus(for session: Session) {
        guard activate(session.token) else { cancel(); return }
        session.worker.focus(session.token, permit: session.permit) { [weak self, weak session] result in
            guard let self, let session, self.session?.id == session.id else { return }
            guard session.permit.isValid() else { self.cancel(); return }
            guard case .success = result else {
                if case .failure(let error) = result { self.onStatus?(error.localizedDescription) }
                self.cancel()
                return
            }
            self.startTracking(session, wasRaised: true)
            self.pump()
        }
    }
    func moved() {
        moved(to: destination(at: NSEvent.mouseLocation))
    }
    private func destination(at location: NSPoint) -> Point? {
        guard let session, let geometry = ScreenGeometry.current() else { return nil }
        let mouse = geometry.globalMouse(at: location)
        let desired = Point(x: session.origin.x + mouse.x - session.initialMouse.x,
                            y: session.origin.y + mouse.y - session.initialMouse.y)
        // Locate the physical screen first, then use its usable top edge for the header constraint.
        return Geometry.dragPoint(desired, mouse: mouse, fullFrames: geometry.fullFrames,
                                  visibleFrames: geometry.visibleFrames, headerHeight: headerHeight)
    }
    func moved(to point: Point?) {
        guard let session, !session.released else { return }
        session.hasDragged = true
        if let point { session.destinations.offer(point) }
        pump()
    }
    func cancelReleasedPendingFocus() {
        if let native = session?.native, readNativeButtons().downs != native.request.buttons.downs {
            cancel()
            return
        }
        guard let session, session.released, session.phase != .tracking else { return }
        cancel()
    }
    func ended(at location: NSPoint?) {
        ended(to: location.flatMap { destination(at: $0) })
    }
    func ended(to point: Point? = nil) {
        guard let session, !session.released else { return }
        session.released = true
        session.native?.authorization.cancel()
        session.releasedAt = clock()
        if session.hasDragged, let point { session.destinations.offer(point) }

        if let native = session.native, native.releaseCorrection?.release != nil {
            if native.phase == .accepted { finishNativeRelease(session, native: native); return }
            if native.phase == .validating { return }
        }
        if session.native?.authorization.isTracking == true { cancel(); return }
        pump()
    }
    private func startTracking(_ session: Session, wasRaised: Bool) {
        guard session.phase != .tracking else { return }
        session.phase = .tracking
        onReady?(session.token, wasRaised)
    }
    private func pump() {
        guard let session else { return }
        guard session.permit.isValid() else { cancel(); return }
        guard !session.inFlight, session.phase != .awaitingFocus else { return }
        if let native = session.native, routeNative(native, session: session) { return }
        let destinations = session.destinations
        guard destinations.hasPending else { if session.released { cancel() }; return }
        session.inFlight = true
        startTracking(session, wasRaised: false)
        // Full validation on the first step and periodically; the cheap identity check in between.
        let now = ProcessInfo.processInfo.systemUptime
        let thorough = session.lastThoroughCheck.map { now - $0 > 0.25 } ?? true
        if thorough { session.lastThoroughCheck = now }
        let originalPressCount = session.native?.request.buttons.downs
        let readButtons = readNativeButtons
        session.worker.move(session.token, nextPoint: {
            if let originalPressCount, readButtons().downs != originalPressCount { return nil }
            return destinations.take()
        }, thorough: thorough,
                            permit: session.permit) { [weak self, weak session] result in
            guard let self, let session, self.session?.id == session.id else { return }
            session.inFlight = false
            let elapsed = (ProcessInfo.processInfo.systemUptime - now) * 1000
            DragCoordinator.logger.debug("move step \(thorough ? "thorough" : "quick", privacy: .public) \(elapsed, format: .fixed(precision: 1), privacy: .public) ms")
            switch result {
            case .success: self.onMoved?(session.token)
            case .failure(let error): self.onStatus?(error.localizedDescription); self.cancel(); return
            }
            self.pump() // single in-flight write, latest requested point wins; no unbounded mouse queue
        }
    }

    /// Returns true while native validation or a WindowServer drag owns this gesture.
    private func routeNative(_ native: NativeHandoff, session: Session) -> Bool {
        // The button can be up before AppKit delivers the event with the release location.
        if !session.released, native.phase == .waiting || native.phase == .fallback {
            releaseIfExpired()
            guard self.session === session, native.pressEndedAt == nil else { return true }
        }
        switch native.phase {
        case .fallback: return false
        case .validating: return true
        case .accepted:
            if session.released || native.releaseCorrection?.release != nil { finishNativeRelease(session, native: native) }
            return true
        case .waiting: break
        }
        guard !session.released, native.authorization.isValid else {
            cancelNativeRelease()
            native.phase = .fallback
            return false
        }
        guard session.destinations.hasPending else { return true }
        guard let worker = session.worker as? any NativeDragWorker, native.prepare() else {
            cancelNativeRelease()
            native.phase = .fallback
            return false
        }
        native.phase = .validating
        lastNativePress = native.request.buttons.downs
        worker.handoffDrag(session.token, request: native.request, authorization: native.authorization) { [weak self, weak session] result in
            guard let self, let session, self.session?.id == session.id else { return }
            switch (try? result.get()) ?? WBNativeDragNotInvoked {
            case WBNativeDragNotInvoked:
                self.cancelNativeRelease()
                native.phase = .fallback
            case WBNativeDragAccepted:
                native.phase = .accepted
                self.startTracking(session, wasRaised: false)
                let current = self.readNativeButtons()
                if !native.request.isHeld(in: current) {
                    if native.releaseCorrection?.release != nil {
                        self.finishNativeRelease(session, native: native)
                    } else if native.releaseCorrection?.mayWaitForRelease(at: self.clock(), buttons: current) != true {
                        self.cancel()
                    }
                    return
                }
                self.onNativeAccepted?(session.token)
            default:
                self.cancel()
                return
            }
            self.pump()
        }
        return true
    }

    func recordNativeReleaseInput(_ event: NSEvent) {
        guard session?.native?.releaseCorrection != nil else { return }
        switch event.type {
        case .leftMouseDragged, .leftMouseUp:
            recordNativeReleaseSample(NativeDragReleaseSample(event: event))
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            cancelNativeRelease()
        default:
            break
        }
    }

    func recordNativeReleaseSample(_ sample: NativeDragReleaseSample?) {
        guard let session, let native = session.native, let correction = native.releaseCorrection else { return }
        guard let sample, correction.record(sample) else { cancelNativeRelease(); return }
        if correction.release != nil, native.phase == .accepted { finishNativeRelease(session, native: native) }
    }

    func cancelNativeRelease(pid: Int32? = nil) {
        guard let session, pid == nil || session.token.pid == pid, let native = session.native else { return }
        native.releaseCorrection?.writePermit?.cancel()
        native.releaseCorrection = nil
    }

    private func finishNativeRelease(_ session: Session, native: NativeHandoff) {
        guard let correction = native.releaseCorrection, let release = correction.release,
              let worker = session.worker as? any NativeDragReleaseWorker else { cancel(); return }
        guard correction.writePermit == nil else { return }
        guard session.permit.isValid(), let permit = correction.prepareWrite(for: release) else { cancel(); return }
        session.released = true
        native.pressEndedAt = release.time
        native.authorization.cancel()
        correction.checkStableOrigin(after: release, permit: permit, clock: clock, schedule: scheduleReleaseCheck) {
            [weak self, weak session, weak correction] stable in
            guard let self, let session, self.session === session else { return }
            guard stable, let correction, session.native?.releaseCorrection === correction,
                  session.permit.isValid(), permit.isValid(now: self.clock()) else { self.cancel(); return }
            let sessionPermit = session.permit
            worker.finishNativeDragAtRelease(session.token, origin: correction.origin, point: release.point, permit: permit,
                                             inputUnchanged: { sessionPermit.isValid() && release.inputUnchanged() }) {
                [weak self, weak session] result in
                guard let self, let session, self.session === session else { return }
                if case .success(true) = result { self.onMoved?(session.token) }
                self.cancel()
            }
        }
    }
}
