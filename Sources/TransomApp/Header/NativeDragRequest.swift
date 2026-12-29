import AppKit
import TransomBridge
import TransomCore

struct NativeDragRequest {
    let buttons: WBNativeDragButtons
    let offset: CGPoint

    func isHeld(in current: WBNativeDragButtons) -> Bool {
        current.held && current.downs == buttons.downs && current.ups == buttons.ups
    }
}

extension NativeDragRequest {
    init?(event: NSEvent, windowNumber: Int, frame: Rect, header: Rect) {
        guard event.type == .leftMouseDown, event.windowNumber == windowNumber,
              let original = event.cgEvent, original.type == .leftMouseDown else { return nil }
        let location = original.location
        guard frame.isValid, header.isValid,
              location.x >= header.x, location.x < header.maxX,
              location.y >= header.y, location.y < header.maxY else { return nil }
        let offset = CGPoint(x: location.x - frame.x, y: location.y - frame.y)
        guard offset.y < 0, offset.x >= 0, offset.x < frame.width else { return nil }

        let buttons = WBReadNativeDragButtons()
        let sinceRelease = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseUp)
        let lastRelease = ProcessInfo.processInfo.systemUptime - sinceRelease
        guard buttons.held, event.timestamp > 0, sinceRelease >= 0, event.timestamp > lastRelease else { return nil }
        self.init(buttons: buttons, offset: offset)
        guard isHeld(in: WBReadNativeDragButtons()) else { return nil }
    }
}

@MainActor
protocol NativeDragWorker: DragWorker {
    func handoffDrag(_ token: WindowToken, request: NativeDragRequest, authorization: NativeDragAuthorization,
                     completion: @escaping @MainActor (Result<WBNativeDragResult, Error>) -> Void)
}

/// The AX queue records dispatch here so rendering can see it without waiting for completion on MainActor.
final class NativeDragAuthorization: @unchecked Sendable {
    private let permit = OperationPermit(lifetime: 5)
    private let lock = NSLock()
    private var tracking = false

    var isValid: Bool { permit.isValid() }
    var isTracking: Bool { lock.withLock { tracking } }

    func cancel() { permit.cancel() }

    func begin() -> Bool {
        lock.withLock {
            guard permit.commitOnce() else { return false }
            tracking = true
            return true
        }
    }

    func finish(_ result: WBNativeDragResult) {
        lock.withLock { tracking = result == WBNativeDragAccepted }
    }
}
