import AppKit
import ApplicationServices
import TransomBridge
import TransomCore

extension AXAppWorker: NativeDragReleaseWorker {
    func handoffDrag(_ token: WindowToken, request: NativeDragRequest, authorization: NativeDragAuthorization,
                     completion: @escaping @MainActor (Result<WBNativeDragResult, Error>) -> Void) {
        submit({ worker in
            guard authorization.isValid, request.isHeld(in: WBReadNativeDragButtons()),
                  CGPreflightScreenCaptureAccess(),
                  worker.matchesCurrentProcess(), let record = try? worker.validateFocus(token),
                  AX.settable(record.element, kAXPositionAttribute),
                  authorization.isValid, request.isHeld(in: WBReadNativeDragButtons()) else { return WBNativeDragNotInvoked }
            // Re-read identity and focus after the slower state and settability checks.
            guard let current = try? worker.validateDragTarget(token), CFEqual(current.element, record.element),
                  worker.matchesCurrentProcess(), worker.lifetime.isValid() else { return WBNativeDragNotInvoked }
            let result = withExtendedLifetime(authorization) {
                WBTryNativeDrag(token.windowID, request.offset, request.buttons, { context in
                    guard let context else { return false }
                    return Unmanaged<NativeDragAuthorization>.fromOpaque(context).takeUnretainedValue().begin()
                }, Unmanaged.passUnretained(authorization).toOpaque())
            }
            authorization.finish(result)
            return result
        }, completion: completion)
    }

    func finishNativeDragAtRelease(_ token: WindowToken, origin: Rect, point: Point, permit: OperationPermit,
                                   inputUnchanged: @escaping @Sendable () -> Bool,
                                   completion: @escaping @MainActor (Result<Bool, Error>) -> Void) {
        submit({ worker in
            guard permit.isValid(), inputUnchanged(), worker.matchesCurrentProcess(),
                  AXIsProcessTrusted(), CGPreflightScreenCaptureAccess(),
                  let record = try? worker.validateFocus(token), AX.settable(record.element, kAXPositionAttribute),
                  try AX.frame(record.element) == origin,
                  let current = try? worker.validateDragTarget(token), CFEqual(record.element, current.element),
                  try AX.frame(current.element) == origin, worker.lifetime.isValid(),
                  worker.matchesCurrentProcess(), inputUnchanged(), permit.commitOnce() else { return false }
            try AX.setPosition(current.element, point)
            return true
        }, completion: completion)
    }

    private func matchesCurrentProcess() -> Bool {
        guard let launchDate = descriptor.launchDate,
              let app = NSRunningApplication(processIdentifier: descriptor.pid) else { return false }
        return !app.isTerminated && app.launchDate == launchDate
    }
}
