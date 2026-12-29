import Foundation
import Testing
import TransomBridge
import TransomCore
@testable import TransomApp

@MainActor private final class DelayedDragWorker: NativeDragWorker {
    var focusCompletion: (@MainActor (Result<Void, Error>) -> Void)?
    var nativeAuthorization: NativeDragAuthorization?
    var nativeCompletion: (@MainActor (Result<WBNativeDragResult, Error>) -> Void)?
    var nativeCalls = 0
    var focusedWindow: WindowToken?
    var thoroughChecks: [Bool] = []
    var moves: [Point] = []
    var completions: [@MainActor (Result<Void, Error>) -> Void] = []
    private var moveTarget: WindowToken?
    private var nextPoint: (@Sendable () -> Point?)?
    func focus(_ token: WindowToken, permit: OperationPermit,
               completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        focusCompletion = { [weak self] result in
            if case .success = result { self?.focusedWindow = token }
            completion(result)
        }
    }
    func handoffDrag(_ token: WindowToken, request: NativeDragRequest, authorization: NativeDragAuthorization,
                     completion: @escaping @MainActor (Result<WBNativeDragResult, Error>) -> Void) {
        nativeCalls += 1
        nativeAuthorization = authorization
        nativeCompletion = completion
    }
    func finishNative(_ result: WBNativeDragResult) {
        nativeAuthorization?.finish(result)
        nativeCompletion?(.success(result))
    }
    func move(_ token: WindowToken, nextPoint: @escaping @Sendable () -> Point?, thorough: Bool,
              permit: OperationPermit, completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        moveTarget = token
        thoroughChecks.append(thorough)
        self.nextPoint = nextPoint
        completions.append(completion)
    }
    func commitMove() {
        if moveTarget == focusedWindow, let point = nextPoint?() { moves.append(point) }
        nextPoint = nil
    }
    func finishMove() {
        commitMove()
        completions.removeFirst()(moveTarget == focusedWindow ? .success(()) : .failure(TransomError.focusMismatch))
    }
}

private final class DragButtonsFixture: @unchecked Sendable {
    private let lock = NSLock()
    private var buttons = WBNativeDragButtons(downs: 2, ups: 1, held: true)
    func read() -> WBNativeDragButtons { lock.withLock { buttons } }
    func release() { lock.withLock { buttons = WBNativeDragButtons(downs: 2, ups: 2, held: false) } }
    func pressAgain() { lock.withLock { buttons = WBNativeDragButtons(downs: 3, ups: 2, held: true) } }
}

@Suite @MainActor struct DragCoordinatorTests {
    private let token = WindowToken(processInstance: UUID(), pid: 123, windowID: 1, incarnation: 1)
    private let frame = Rect(x: 0, y: 0, width: 300, height: 200)
    private let zero = Point(x: 0, y: 0)
    private func begin(_ drag: DragCoordinator, _ worker: DelayedDragWorker) {
        drag.begin(token: token, worker: worker, frame: frame, initialMouse: zero)
    }
    private func beginNative(_ drag: DragCoordinator, _ worker: DelayedDragWorker, _ buttons: DragButtonsFixture,
                             beforeFocus: Bool = false, prepare: @escaping () -> Bool = { true }) {
        let request = NativeDragRequest(buttons: buttons.read(), offset: CGPoint(x: 30, y: -15))
        if beforeFocus { worker.focusedWindow = token }
        drag.begin(token: token, worker: worker, frame: frame, initialMouse: zero, nativeRequest: request,
                   preferNativeBeforeFocus: beforeFocus, prepareNative: prepare)
        if !beforeFocus { worker.focusCompletion?(.success(())) }
        #expect(worker.nativeCalls == 0)
    }
    @Test func defaultDragDoesNotReadNativeButtonState() {
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: {
            Issue.record("The default drag must not read native button state")
            return WBNativeDragButtons()
        })
        let worker = DelayedDragWorker()
        drag.onNativeAccepted = { _ in Issue.record("The default drag must not trigger the order repair") }
        begin(drag, worker)
        worker.focusCompletion?(.success(()))
        drag.moved(to: Point(x: 10, y: 20))
        drag.releaseIfExpired()
        worker.finishMove()
        #expect(worker.nativeCalls == 0)
        #expect(worker.moves == [Point(x: 10, y: 20)])
    }
    @Test(arguments: [false, true])
    func releaseDuringNativeValidationUsesOriginalReleasePoint(beforeFocus: Bool) throws {
        let buttons = DragButtonsFixture()
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        beginNative(drag, worker, buttons, beforeFocus: beforeFocus)
        drag.moved(to: Point(x: 10, y: 20))
        drag.moved(to: Point(x: 12, y: 23))
        #expect(worker.nativeCalls == 1)
        #expect(drag.nativeDragTarget == nil)
        buttons.release()
        drag.releaseIfExpired()
        let release = Point(x: 15, y: 26)
        drag.ended(to: release)
        #expect(worker.nativeAuthorization?.begin() == false)
        #expect(worker.completions.isEmpty)
        worker.finishNative(WBNativeDragNotInvoked)
        if beforeFocus { #expect(worker.focusCompletion == nil) }
        try #require(worker.completions.count == 1)
        worker.finishMove()
        #expect(worker.nativeCalls == 1)
        #expect(worker.moves == [release])
        #expect(drag.target == nil)
    }
    @Test(arguments: [false, true])
    func declinedHandoffWaitsForTheReleaseEvent(beforeFocus: Bool) throws {
        let buttons = DragButtonsFixture()
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        beginNative(drag, worker, buttons, beforeFocus: beforeFocus)
        drag.moved(to: Point(x: 10, y: 20))
        buttons.release()
        worker.finishNative(WBNativeDragNotInvoked)
        #expect(worker.completions.isEmpty)
        if beforeFocus { #expect(worker.focusCompletion == nil) }
        let release = Point(x: 15, y: 26)
        drag.ended(to: release)
        if beforeFocus { #expect(worker.focusCompletion == nil) }
        try #require(worker.completions.count == 1)
        worker.finishMove()
        #expect(worker.moves == [release])
        #expect(drag.target == nil)
    }
    @Test func releaseBeforeFocusDoesNotDispatchNativeHandoff() {
        let buttons = DragButtonsFixture()
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        let request = NativeDragRequest(buttons: buttons.read(), offset: CGPoint(x: 30, y: -15))
        drag.begin(token: token, worker: worker, frame: frame, initialMouse: zero, nativeRequest: request)
        drag.moved(to: Point(x: 10, y: 20))
        buttons.release()
        let release = Point(x: 15, y: 26)
        drag.ended(to: release)
        worker.focusCompletion?(.success(()))
        worker.finishMove()
        #expect(worker.nativeCalls == 0)
        #expect(worker.moves == [release])
        #expect(drag.target == nil)
    }
    @Test(arguments: [false, true])
    func nativeDispatchIsVisibleAndEndsWithoutAnAppKitRelease(beforeFocus: Bool) {
        let buttons = DragButtonsFixture()
        var activations = 0
        let drag = DragCoordinator(activate: { _ in
            activations += 1
            return true
        },
                                   readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        var didRaise: [Bool] = []
        var accepted: [WindowToken] = []
        var finished: [WindowToken] = []
        drag.onReady = { _, wasRaised in didRaise.append(wasRaised) }
        drag.onNativeAccepted = { accepted.append($0) }
        drag.onFinished = { finished.append($0) }
        beginNative(drag, worker, buttons, beforeFocus: beforeFocus)
        drag.moved(to: Point(x: 10, y: 20))
        #expect(worker.nativeAuthorization?.begin() == true)
        #expect(drag.nativeDragTarget == token)
        #expect(accepted.isEmpty)
        worker.finishNative(WBNativeDragAccepted)
        drag.moved(to: Point(x: 20, y: 30))
        #expect(activations == (beforeFocus ? 0 : 1))
        #expect((worker.focusCompletion == nil) == beforeFocus)
        #expect(didRaise == [!beforeFocus])
        #expect(accepted == [token])
        #expect(worker.nativeCalls == 1)
        #expect(worker.completions.isEmpty)
        buttons.release()
        drag.releaseIfExpired()
        #expect(drag.nativeDragTarget == nil)
        #expect(drag.target == nil)
        #expect(finished == [token])
    }
    @Test func completedHandoffDoesNotRepairAfterRelease() {
        let buttons = DragButtonsFixture()
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        drag.onNativeAccepted = { _ in Issue.record("The released press must not trigger the order repair") }
        beginNative(drag, worker, buttons, beforeFocus: true)
        drag.moved(to: Point(x: 10, y: 20))
        #expect(worker.nativeAuthorization?.begin() == true)
        buttons.release()
        worker.finishNative(WBNativeDragAccepted)
        #expect(worker.moves.isEmpty)
        #expect(drag.target == nil)
    }
    @Test(arguments: [false, true])
    func invocationWithUncertainOutcomeDoesNotMoveThroughAX(beforeFocus: Bool) {
        let buttons = DragButtonsFixture()
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        drag.onNativeAccepted = { _ in Issue.record("An uncertain handoff must not trigger the order repair") }
        beginNative(drag, worker, buttons, beforeFocus: beforeFocus)
        drag.moved(to: Point(x: 10, y: 20))
        #expect(worker.nativeAuthorization?.begin() == true)
        worker.finishNative(WBNativeDragInvoked)
        drag.ended(to: Point(x: 15, y: 26))
        #expect(worker.completions.isEmpty)
        #expect(drag.nativeDragTarget == nil)
        #expect(drag.target == nil)
    }
    @Test func clickOnInitiallyFocusedWindowNeverActivatesOrMoves() {
        let buttons = DragButtonsFixture()
        var activations = 0
        let drag = DragCoordinator(activate: { _ in activations += 1; return true },
                                   readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        beginNative(drag, worker, buttons, beforeFocus: true)
        let sibling = siblingWindow()
        worker.focusedWindow = sibling
        buttons.release()
        drag.ended(to: Point(x: 2, y: 3))
        #expect(worker.focusCompletion == nil)
        worker.focusCompletion?(.success(()))
        #expect(activations == 0)
        #expect(worker.focusedWindow == sibling)
        #expect(worker.nativeCalls == 0)
        #expect(worker.completions.isEmpty)
        #expect(drag.target == nil)
    }
    @Test func rejectedPlacementWithFocusUnchangedUsesThoroughAX() throws {
        let buttons = DragButtonsFixture()
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        beginNative(drag, worker, buttons, beforeFocus: true, prepare: { false })
        let point = Point(x: 10, y: 20)
        drag.moved(to: point)
        #expect(worker.focusCompletion == nil)
        #expect(worker.thoroughChecks == [true])
        try #require(worker.completions.count == 1)
        worker.finishMove()
        #expect(worker.nativeCalls == 0)
        #expect(worker.moves == [point])
    }
    private func siblingWindow() -> WindowToken {
        WindowToken(processInstance: token.processInstance, pid: token.pid, windowID: 2, incarnation: 1)
    }
    enum Fallback: CaseIterable, Sendable { case declined, placementRejected, releasedBeforeDispatch }

    @Test(arguments: Fallback.allCases)
    func fallbackDoesNotReclaimFocusFromSibling(_ fallback: Fallback) throws {
        let buttons = DragButtonsFixture()
        var activations = 0
        let drag = DragCoordinator(activate: { _ in activations += 1; return true },
                                   readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        var ready: [Bool] = []
        var finished: [WindowToken] = []
        drag.onReady = { _, wasRaised in ready.append(wasRaised) }
        drag.onFinished = { finished.append($0) }
        beginNative(drag, worker, buttons, beforeFocus: true, prepare: { fallback != .placementRejected })
        let sibling = siblingWindow()
        worker.focusedWindow = sibling
        let point = Point(x: 10, y: 20)
        if fallback == .releasedBeforeDispatch {
            drag.moved(to: nil)
            buttons.release()
            drag.ended(to: point)
        } else {
            drag.moved(to: point)
            if fallback == .declined { worker.finishNative(WBNativeDragNotInvoked) }
        }
        #expect(worker.nativeCalls == (fallback == .declined ? 1 : 0))
        #expect(worker.focusCompletion == nil)
        // If the coordinator requests focus, simulate the real worker succeeding and observe the write.
        worker.focusCompletion?(.success(()))
        #expect(activations == 0)
        #expect(worker.thoroughChecks == [true])
        try #require(worker.completions.count == 1)
        worker.finishMove()
        #expect(worker.focusedWindow == sibling)
        #expect(worker.moves.isEmpty)
        #expect(ready == [false])
        #expect(finished == [token])
        #expect(drag.target == nil)
    }
    @Test(arguments: [false, true])
    func aNewPressRevokesADeferredHandoff(beforeFocus: Bool) {
        let buttons = DragButtonsFixture()
        let drag = DragCoordinator(activate: { _ in true }, readNativeButtons: { buttons.read() })
        let worker = DelayedDragWorker()
        beginNative(drag, worker, buttons, beforeFocus: beforeFocus)
        drag.moved(to: Point(x: 10, y: 20))
        buttons.release()
        drag.ended(to: Point(x: 15, y: 26))
        buttons.pressAgain()
        drag.cancelReleasedPendingFocus()
        #expect(worker.nativeAuthorization?.begin() == false)
        worker.finishNative(WBNativeDragNotInvoked)
        #expect(worker.completions.isEmpty)
        #expect(drag.target == nil)
    }
    @Test func expiredFocusEndsSessionWithoutMoving() {
        let permit = OperationPermit(lifetime: 180)
        let drag = DragCoordinator(makePermit: { permit }, activate: { _ in true })
        let worker = DelayedDragWorker()
        begin(drag, worker); drag.moved(to: Point(x: 10, y: 20))
        permit.cancel(); worker.focusCompletion?(.success(()))
        #expect(worker.moves.isEmpty)
        #expect(drag.target == nil)
    }
    @Test func explicitExpiryCheckStopsSessionEvenWithoutMoreEvents() {
        let permit = OperationPermit(lifetime: 180)
        let drag = DragCoordinator(makePermit: { permit }, activate: { _ in true })
        let worker = DelayedDragWorker()
        begin(drag, worker); worker.focusCompletion?(.success(()))
        drag.moved(to: Point(x: 1, y: 1))
        worker.commitMove()
        permit.cancel()
        #expect(drag.target == token)
        drag.releaseIfExpired()
        #expect(drag.target == nil)
        worker.finishMove()
        #expect(drag.target == nil)
        #expect(worker.moves.count == 1)
    }
    @Test func clickBeforeFocusWaitsAndEndsWithoutMoving() {
        let permit = OperationPermit(lifetime: 180)
        let drag = DragCoordinator(makePermit: { permit }, activate: { _ in true })
        let worker = DelayedDragWorker()
        begin(drag, worker); drag.ended(to: Point(x: 10, y: 20))
        #expect(drag.target == token)
        #expect(permit.isValid())
        worker.focusCompletion?(.success(()))
        #expect(drag.target == nil)
        #expect(worker.moves.isEmpty)
    }
    @Test func subsequentMouseDownCancelsOnlyReleasedPendingFocus() {
        let permit = OperationPermit(lifetime: 180)
        let drag = DragCoordinator(makePermit: { permit }, activate: { _ in true })
        let worker = DelayedDragWorker()
        begin(drag, worker)
        drag.cancelReleasedPendingFocus()
        #expect(permit.isValid())
        drag.ended()
        drag.cancelReleasedPendingFocus()
        #expect(!permit.isValid())
        #expect(drag.target == nil)
        worker.focusCompletion?(.success(()))
        #expect(worker.moves.isEmpty)
    }
    @Test func releasedPendingFocusExpiresAfterThreeSeconds() {
        var now: TimeInterval = 100
        let permit = OperationPermit(lifetime: 180)
        let drag = DragCoordinator(makePermit: { permit }, activate: { _ in true }, clock: { now })
        let worker = DelayedDragWorker()
        begin(drag, worker); drag.ended()
        now += 2.99; drag.releaseIfExpired()
        #expect(drag.target == token); #expect(permit.isValid())
        now += 0.02; drag.releaseIfExpired()
        #expect(drag.target == nil); #expect(!permit.isValid())
        worker.focusCompletion?(.success(()))
        #expect(worker.moves.isEmpty)
    }
    @Test func releaseWithMovementBeforeFocusMovesToLatestPoint() {
        let drag = DragCoordinator(activate: { _ in true })
        let worker = DelayedDragWorker()
        let latest = Point(x: 10, y: 20)
        var finished = 0
        drag.onFinished = { _ in finished += 1 }
        begin(drag, worker)
        drag.moved(to: Point(x: 1, y: 2)); drag.ended(to: latest)
        #expect(drag.target == token)
        worker.focusCompletion?(.success(()))
        worker.finishMove()
        #expect(worker.moves == [latest])
        #expect(drag.target == nil); #expect(finished == 1)
    }
    @Test func expiryAfterReleaseBeforeFocusDoesNotMove() {
        let permit = OperationPermit(lifetime: 180)
        let drag = DragCoordinator(makePermit: { permit }, activate: { _ in true })
        let worker = DelayedDragWorker()
        begin(drag, worker); drag.moved(to: Point(x: 10, y: 20)); drag.ended()
        permit.cancel(); drag.releaseIfExpired()
        #expect(drag.target == nil)
        worker.focusCompletion?(.success(()))
        #expect(worker.moves.isEmpty)
    }
    @Test func coalescesBeforeCommitAndSendsReleasePointAfterCommit() {
        let drag = DragCoordinator(activate: { _ in true })
        let worker = DelayedDragWorker()
        let latest = Point(x: 3, y: 3), released = Point(x: 5, y: 5)
        var finished = 0
        drag.onFinished = { _ in finished += 1 }
        begin(drag, worker); worker.focusCompletion?(.success(()))
        drag.moved(to: Point(x: 1, y: 1))
        drag.moved(to: Point(x: 2, y: 2))
        drag.moved(to: latest)
        drag.moved(to: Point(x: .nan, y: 3))
        #expect(worker.moves.isEmpty); #expect(worker.completions.count == 1)
        worker.commitMove()
        #expect(worker.moves == [latest])
        drag.moved(to: Point(x: 4, y: 4))
        drag.ended(to: released)
        drag.moved(to: Point(x: 6, y: 6))
        #expect(worker.completions.count == 1)
        worker.finishMove()
        #expect(worker.moves == [latest]); #expect(worker.completions.count == 1)
        worker.finishMove()
        #expect(worker.moves == [latest, released])
        #expect(drag.target == nil); #expect(finished == 1)
    }
    @Test func releaseAtCommittedPointDoesNotRepeatTheWrite() {
        let drag = DragCoordinator(activate: { _ in true })
        let worker = DelayedDragWorker()
        let point = Point(x: 1, y: 2)
        begin(drag, worker); worker.focusCompletion?(.success(()))
        drag.moved(to: point)
        worker.commitMove()
        drag.ended(to: point)
        worker.finishMove()
        #expect(worker.moves == [point])
        #expect(worker.completions.isEmpty)
        #expect(drag.target == nil)
    }
    @Test func releaseReplacesPointStillAwaitingValidation() {
        let drag = DragCoordinator(activate: { _ in true })
        let worker = DelayedDragWorker()
        let released = Point(x: 5, y: 5)
        begin(drag, worker); worker.focusCompletion?(.success(()))
        drag.moved(to: Point(x: 1, y: 1))
        drag.ended(to: released)
        #expect(worker.completions.count == 1)
        worker.finishMove()
        #expect(worker.moves == [released])
        #expect(worker.completions.isEmpty)
        #expect(drag.target == nil)
    }
    @Test func oldCompletionCannotAffectNewSession() {
        let drag = DragCoordinator(activate: { _ in true })
        let old = DelayedDragWorker(), new = DelayedDragWorker()
        var moved = 0, finished = 0
        drag.onMoved = { _ in moved += 1 }; drag.onFinished = { _ in finished += 1 }
        begin(drag, old); old.focusCompletion?(.success(())); drag.moved(to: Point(x: 1, y: 1))
        old.commitMove()
        begin(drag, new); new.focusCompletion?(.success(())); drag.moved(to: Point(x: 2, y: 2))
        old.finishMove()
        #expect(drag.target == token); #expect(moved == 0); #expect(finished == 1)
        #expect(new.completions.count == 1)
        new.finishMove(); drag.ended()
        #expect(old.moves == [Point(x: 1, y: 1)])
        #expect(new.moves == [Point(x: 2, y: 2)])
        #expect(moved == 1); #expect(finished == 2); #expect(drag.target == nil)
    }
}
