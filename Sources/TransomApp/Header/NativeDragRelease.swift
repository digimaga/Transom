import AppKit
import TransomBridge
import TransomCore

@MainActor
protocol NativeDragReleaseWorker: NativeDragWorker {
    func finishNativeDragAtRelease(_ token: WindowToken, origin: Rect, point: Point, permit: OperationPermit,
                                   inputUnchanged: @escaping @Sendable () -> Bool,
                                   completion: @escaping @MainActor (Result<Bool, Error>) -> Void)
}

/// The counters can veto a correction. They never supply a missing mouse event or its location.
struct NativeDragReleaseInput: Equatable, Sendable {
    let drags: UInt32
    let otherInput: [UInt32]
    let modified: Bool

    static func read() -> Self {
        let state = CGEventSourceStateID.combinedSessionState
        return Self(drags: CGEventSource.counterForEventType(state, eventType: .leftMouseDragged),
                    otherInput: [CGEventType.rightMouseDown, .otherMouseDown, .keyDown, .flagsChanged].map {
                        CGEventSource.counterForEventType(state, eventType: $0)
                    }, modified: hasModifiers(CGEventSource.flagsState(state)) ||
                        CGEventSource.buttonState(state, button: .right) ||
                        CGEventSource.buttonState(state, button: .center))
    }

    func follows(_ initial: Self, observedDrags: UInt32) -> Bool {
        // The first drag may already be counted by the time AppKit delivers the mouse-down.
        !modified && otherInput == initial.otherInput && drags &- initial.drags <= observedDrags
    }

    static func hasModifiers(_ flags: CGEventFlags) -> Bool {
        !flags.intersection([.maskShift, .maskControl, .maskAlternate, .maskCommand, .maskAlphaShift,
                             .maskSecondaryFn, .maskHelp]).isEmpty
    }
}

struct NativeDragReleaseSample {
    enum Kind { case down, drag, up }
    let kind: Kind
    let time: TimeInterval
    let point: Point
    let number: Int64

    init(kind: Kind, time: TimeInterval, point: Point, number: Int64) {
        self.kind = kind
        self.time = time
        self.point = point
        self.number = number
    }

    init?(event: NSEvent) {
        guard let raw = event.cgEvent, !NativeDragReleaseInput.hasModifiers(raw.flags) else { return nil }
        let kind: Kind
        switch (event.type, raw.type) {
        case (.leftMouseDown, .leftMouseDown): kind = .down
        case (.leftMouseDragged, .leftMouseDragged): kind = .drag
        case (.leftMouseUp, .leftMouseUp): kind = .up
        default: return nil
        }
        self.init(kind: kind, time: event.timestamp, point: Point(x: raw.location.x, y: raw.location.y),
                  number: raw.getIntegerValueField(.mouseEventNumber))
    }
}

/// Require a short, nearly straight path with no reversal or missing actual mouse-up.
struct NativeDragReleasePath {
    static let maximumDuration: TimeInterval = 0.050
    let start: Point
    let pressedAt: TimeInterval
    private(set) var firstDragAt: TimeInterval?
    private(set) var dragCount: UInt32 = 0
    private var direction: Point?
    private var progress = 0.0
    private var lastTime: TimeInterval = 0

    mutating func add(_ point: Point, at time: TimeInterval, isRelease: Bool) -> Bool {
        let dx = point.x - start.x
        let dy = point.y - start.y
        let length = hypot(dx, dy)
        guard time > max(pressedAt, lastTime), length <= 20, dragCount < 16 else { return false }
        if !isRelease { firstDragAt = firstDragAt ?? time }
        guard let firstDragAt, time - firstDragAt <= Self.maximumDuration else { return false }
        if direction == nil, length > 0 { direction = Point(x: dx / length, y: dy / length) }
        if let direction {
            let forward = dx * direction.x + dy * direction.y
            guard forward >= progress - 0.001, abs(dx * direction.y - dy * direction.x) <= 1 else { return false }
            progress = max(progress, forward)
        }
        lastTime = time
        if !isRelease { dragCount += 1 }
        return !isRelease || (progress >= 3 && length >= 3)
    }
}

@MainActor
final class NativeDragRelease {
    struct Release: Sendable {
        let time: TimeInterval
        let point: Point
        let inputUnchanged: @Sendable () -> Bool
    }

    typealias Scheduler = @MainActor (TimeInterval, @escaping @MainActor @Sendable () -> Void) -> Void

    private static let writeDeadline: TimeInterval = 0.105
    let origin: Rect
    let confirmsOrigin: () -> Bool
    private let request: NativeDragRequest
    private let pressNumber: Int64
    private let viewport: Rect
    private let initialInput: NativeDragReleaseInput
    private let readInput: @Sendable () -> NativeDragReleaseInput
    private let readButtons: @Sendable () -> WBNativeDragButtons
    private var path: NativeDragReleasePath
    private(set) var release: Release?
    private(set) var writePermit: OperationPermit?

    init?(press: NativeDragReleaseSample, request: NativeDragRequest, origin: Rect, viewport: Rect,
          readInput: @escaping @Sendable () -> NativeDragReleaseInput = { NativeDragReleaseInput.read() },
          readButtons: @escaping @Sendable () -> WBNativeDragButtons = { WBReadNativeDragButtons() },
          confirmsOrigin: @escaping () -> Bool) {
        guard press.kind == .down, press.number != 0, origin.isValid, viewport.contains(origin),
              Self.contains(press.point, in: viewport) else { return nil }
        let input = readInput()
        guard !input.modified, request.isHeld(in: readButtons()) else { return nil }
        self.origin = origin
        self.confirmsOrigin = confirmsOrigin
        self.request = request
        self.pressNumber = press.number
        self.viewport = viewport
        self.initialInput = input
        self.readInput = readInput
        self.readButtons = readButtons
        self.path = NativeDragReleasePath(start: press.point, pressedAt: press.time)
    }

    func record(_ sample: NativeDragReleaseSample) -> Bool {
        let isRelease = sample.kind == .up
        guard release == nil, sample.kind != .down, !isRelease || sample.number == pressNumber,
              Self.contains(sample.point, in: viewport),
              path.add(sample.point, at: sample.time, isRelease: isRelease) else { return false }
        guard isRelease else { return true }
        return captureRelease(sample)
    }

    private func captureRelease(_ sample: NativeDragReleaseSample) -> Bool {
        let input = readInput()
        guard input.follows(initialInput, observedDrags: path.dragCount),
              Self.isReleased(request.buttons, readButtons()) else { return false }
        let finalFrame = Rect(x: origin.x + sample.point.x - path.start.x,
                              y: origin.y + sample.point.y - path.start.y,
                              width: origin.width, height: origin.height)
        guard viewport.contains(finalFrame) else { return false }
        let press = request.buttons
        let readInput = self.readInput
        let readButtons = self.readButtons
        release = Release(time: sample.time, point: Point(x: finalFrame.x, y: finalFrame.y), inputUnchanged: {
            readInput() == input && Self.isReleased(press, readButtons())
        })
        return true
    }

    func mayWaitForRelease(at now: TimeInterval, buttons current: WBNativeDragButtons) -> Bool {
        guard Self.isReleased(request.buttons, current) else { return false }
        if let release { return now - release.time <= Self.writeDeadline }
        guard let firstDragAt = path.firstDragAt else { return false }
        return now - firstDragAt <= NativeDragReleasePath.maximumDuration + 0.025
    }

    func prepareWrite(for release: Release) -> OperationPermit? {
        guard writePermit == nil, release.inputUnchanged() else { return nil }
        let permit = OperationPermit(lifetime: Self.writeDeadline, now: release.time)
        writePermit = permit
        return permit
    }

    func checkStableOrigin(after release: Release, permit: OperationPermit, clock: @escaping () -> TimeInterval,
                           schedule: @escaping Scheduler, completion: @escaping @MainActor (Bool) -> Void) {
        // The window can still move or snap after button-up. Check two distinct points in time.
        schedule(max(0, release.time + 0.040 - clock())) { [weak self] in
            guard let self, clock() <= release.time + 0.055, permit.isValid(now: clock()),
                  release.inputUnchanged(), self.confirmsOrigin() else { completion(false); return }
            let delay = max(release.time + 0.060 - clock(), 0.015)
            schedule(delay) { [weak self] in
                guard let self, clock() <= release.time + 0.080, permit.isValid(now: clock()),
                      release.inputUnchanged(), self.confirmsOrigin() else { completion(false); return }
                completion(true)
            }
        }
    }

    nonisolated private static func isReleased(_ press: WBNativeDragButtons, _ current: WBNativeDragButtons) -> Bool {
        !current.held && current.downs == press.downs && current.ups == press.ups &+ 1
    }

    private static func contains(_ point: Point, in frame: Rect) -> Bool {
        frame.contains(Rect(x: point.x, y: point.y, width: 1, height: 1))
    }
}
