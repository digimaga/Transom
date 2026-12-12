import AppKit
import OSLog
import TransomCore

@MainActor
protocol DragWorker {
    func focus(_ token: WindowToken, permit: OperationPermit,
               completion: @escaping @MainActor (Result<Void, Error>) -> Void)
    func move(_ token: WindowToken, to point: Point, thorough: Bool, permit: OperationPermit,
              completion: @escaping @MainActor (Result<Rect, Error>) -> Void)
}
extension AXAppWorker: DragWorker {}

@MainActor
final class DragCoordinator {
    private final class Session {
        let id = UUID()
        let token: WindowToken
        let worker: any DragWorker
        let origin: Rect
        let initialMouse: Point
        let permit: OperationPermit
        var ready = false
        var released = false
        var releasedAt: TimeInterval?
        var inFlight = false
        var desired: Point?
        var lastThoroughCheck: TimeInterval = 0
        init(token: WindowToken, worker: any DragWorker, origin: Rect, mouse: Point, permit: OperationPermit) {
            self.token = token; self.worker = worker; self.origin = origin; initialMouse = mouse; self.permit = permit
        }
    }
    private static let logger = Logger(subsystem: "dev.local.Transom", category: "drag")
    var onStatus: ((String) -> Void)?
    /// The target was raised and focus-validated; move steps start now.
    var onReady: ((WindowToken) -> Void)?
    /// One step landed: the frame the window actually took.
    var onMoved: ((WindowToken, Rect) -> Void)?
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
        guard let session, let geometry = ScreenGeometry.current() else { return }
        let mouse = geometry.globalMouse()
        let desired = Point(x: session.origin.x + mouse.x - session.initialMouse.x,
                            y: session.origin.y + mouse.y - session.initialMouse.y)
        // Locate the physical screen first, then use its usable top edge for the header constraint.
        let point = Geometry.dragPoint(desired, mouse: mouse, fullFrames: geometry.fullFrames,
                                       visibleFrames: geometry.visibleFrames, headerHeight: headerHeight)
        moved(to: point)
    }
    func moved(to point: Point) {
        guard let session else { return }
        session.desired = point
        pump()
    }
    func cancelReleasedPendingFocus() {
        guard let session, session.released, !session.ready else { return }
        cancel()
    }
    func ended() {
        guard let session else { return }
        session.released = true
        if session.releasedAt == nil { session.releasedAt = clock() }
        pump()
    }
    private func pump() {
        guard let session else { return }
        guard session.permit.isValid() else { cancel(); return }
        guard session.ready, !session.inFlight else { return }
        guard let point = session.desired else { if session.released { cancel() }; return }
        session.desired = nil
        session.inFlight = true
        // Full validation on the first step and periodically; the cheap identity check in between.
        let now = ProcessInfo.processInfo.systemUptime
        let thorough = now - session.lastThoroughCheck > 0.25
        if thorough { session.lastThoroughCheck = now }
        session.worker.move(session.token, to: point, thorough: thorough, permit: session.permit) { [weak self, weak session] result in
            guard let self, let session, self.session?.id == session.id else { return }
            session.inFlight = false
            let elapsed = (ProcessInfo.processInfo.systemUptime - now) * 1000
            DragCoordinator.logger.debug("move step \(thorough ? "thorough" : "quick", privacy: .public) \(elapsed, format: .fixed(precision: 1), privacy: .public) ms")
            switch result {
            case .success(let actual): self.onMoved?(session.token, actual)
            case .failure(let error): self.onStatus?(error.localizedDescription); self.cancel(); return
            }
            self.pump() // single in-flight write, latest requested point wins; no unbounded mouse queue
        }
    }
}
