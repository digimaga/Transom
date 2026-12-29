import AppKit
import ApplicationServices
import TransomBridge
import TransomCore

extension AXAppWorker: NativeDragWorker {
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

    private func matchesCurrentProcess() -> Bool {
        guard let launchDate = descriptor.launchDate,
              let app = NSRunningApplication(processIdentifier: descriptor.pid) else { return false }
        return !app.isTerminated && app.launchDate == launchDate
    }
}
