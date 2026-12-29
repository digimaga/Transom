import AppKit
import OSLog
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

    private final class Session {
        let id = UUID()
        let token: WindowToken
        let worker: any DragWorker
        let origin: Rect
        let initialMouse: Point
        let permit: OperationPermit
        let destinations = Destinations()
        var ready = false
        var hasDragged = false
        var released = false
        var releasedAt: TimeInterval?
        var inFlight = false
        var lastThoroughCheck: TimeInterval = 0
        init(token: WindowToken, worker: any DragWorker, origin: Rect, mouse: Point, permit: OperationPermit) {
            self.token = token; self.worker = worker; self.origin = origin; initialMouse = mouse; self.permit = permit
        }
    }
    private static let logger = Logger(subsystem: "dev.local.Transom", category: "drag")
    var onStatus: ((String) -> Void)?
    /// The target was raised and focus-validated; move steps start now.
    var onReady: ((WindowToken) -> Void)?
    /// The AX position write succeeded; the caller samples the visible frame.
    var onMoved: ((WindowToken) -> Void)?
    /// The session ended (release, failure or cancellation) after at least one step was attempted.
    var onFinished: ((WindowToken) -> Void)?
    private var session: Session?
    private let makePermit: () -> OperationPermit
    private let activate: (WindowToken) -> Bool
    private let clock: () -> TimeInterval
    private static let releaseTimeout: TimeInterval = 3
    init(makePermit: @escaping () -> OperationPermit = { OperationPermit(lifetime: 180) },
         activate: @escaping (WindowToken) -> Bool = { token in
             guard let app = NSRunningApplication(processIdentifier: token.pid), !app.isTerminated else { return false }
             _ = app.activate()
             return true
         }, clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.makePermit = makePermit
        self.activate = activate
        self.clock = clock
    }
    /// Height of the external header; a drag keeps this much of the bar reachable on the target screen.
    var headerHeight = Geometry.headerHeight
    var target: WindowToken? { session?.token }

    func releaseIfExpired() {
        guard let session else { return }
        if !session.permit.isValid() || (!session.ready && session.releasedAt.map { clock() - $0 >= Self.releaseTimeout } == true) {
            cancel()
        }
    }

    func cancel() {
        guard let session else { return }
        session.permit.cancel()
        self.session = nil
        if session.ready { onFinished?(session.token) }
    }
    func begin(token: WindowToken, worker: any DragWorker, frame: Rect, initialMouse: Point) {
        cancel()
        guard activate(token) else { return }
        let session = Session(token: token, worker: worker, origin: frame, mouse: initialMouse, permit: makePermit())
        self.session = session
        worker.focus(token, permit: session.permit) { [weak self, weak session] result in
            guard let self, let session, self.session?.id == session.id else { return }
            guard session.permit.isValid() else { self.cancel(); return }
            guard case .success = result else {
                if case .failure(let error) = result { self.onStatus?(error.localizedDescription) }
                self.cancel()
                return
            }
            session.ready = true
            self.onReady?(session.token)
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
        guard let session, session.released, !session.ready else { return }
        cancel()
    }
    func ended(at location: NSPoint?) {
        ended(to: location.flatMap { destination(at: $0) })
    }
    func ended(to point: Point? = nil) {
        guard let session, !session.released else { return }
        session.released = true
        session.releasedAt = clock()
        if session.hasDragged, let point { session.destinations.offer(point) }
        pump()
    }
    private func pump() {
        guard let session else { return }
        guard session.permit.isValid() else { cancel(); return }
        guard session.ready, !session.inFlight else { return }
        let destinations = session.destinations
        guard destinations.hasPending else { if session.released { cancel() }; return }
        session.inFlight = true
        // Full validation on the first step and periodically; the cheap identity check in between.
        let now = ProcessInfo.processInfo.systemUptime
        let thorough = now - session.lastThoroughCheck > 0.25
        if thorough { session.lastThoroughCheck = now }
        session.worker.move(session.token, nextPoint: { destinations.take() }, thorough: thorough,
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
}
