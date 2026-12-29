import Foundation
import Testing
import TransomCore
@testable import TransomApp

@MainActor private final class DelayedDragWorker: DragWorker {
    var focusCompletion: (@MainActor (Result<Void, Error>) -> Void)?
    var moves: [Point] = []
    var completions: [@MainActor (Result<Void, Error>) -> Void] = []
    private var nextPoint: (@Sendable () -> Point?)?
    func focus(_ token: WindowToken, permit: OperationPermit,
               completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        focusCompletion = completion
    }
    func move(_ token: WindowToken, nextPoint: @escaping @Sendable () -> Point?, thorough: Bool,
              permit: OperationPermit, completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        self.nextPoint = nextPoint
        completions.append(completion)
    }
    func commitMove() {
        if let point = nextPoint?() { moves.append(point) }
        nextPoint = nil
    }
    func finishMove() {
        commitMove()
        completions.removeFirst()(.success(()))
    }
}

@Suite @MainActor struct DragCoordinatorTests {
    private let token = WindowToken(processInstance: UUID(), pid: 123, windowID: 1, incarnation: 1)
    private let frame = Rect(x: 0, y: 0, width: 300, height: 200)
    private let zero = Point(x: 0, y: 0)
    private func begin(_ drag: DragCoordinator, _ worker: DelayedDragWorker) {
        drag.begin(token: token, worker: worker, frame: frame, initialMouse: zero)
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
