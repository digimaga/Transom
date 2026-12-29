import Foundation
import Testing
import TransomBridge
import TransomCore
@testable import TransomApp

private final class ReleaseInputFixture: @unchecked Sendable {
    private let lock = NSLock()
    private var press = WBNativeDragButtons(downs: 2, ups: 1, held: true)
    private var dragCount: UInt32 = 80

    func buttons() -> WBNativeDragButtons { lock.withLock { press } }
    func input() -> NativeDragReleaseInput {
        lock.withLock { NativeDragReleaseInput(drags: dragCount, otherInput: [1, 2, 3, 4], modified: false) }
    }

    func countDrags(_ count: UInt32) { lock.withLock { dragCount &+= count } }
    func release() { lock.withLock { press = WBNativeDragButtons(downs: 2, ups: 2, held: false) } }
    func pressAgain() { lock.withLock { press = WBNativeDragButtons(downs: 3, ups: 2, held: true) } }
}

@MainActor
private final class NativeReleaseFixture: NativeDragReleaseWorker {
    private let start = ProcessInfo.processInfo.systemUptime
    private let input = ReleaseInputFixture()
    private let frame = Rect(x: 100, y: 100, width: 300, height: 200)
    let token = WindowToken(processInstance: UUID(), pid: 123, windowID: 1, incarnation: 1)
    private lazy var now = start
    private var jobs: [(time: TimeInterval, check: @MainActor () -> Void)] = []
    private var nativeCompletion: (@MainActor (Result<WBNativeDragResult, Error>) -> Void)?
    private var workerCheck: (@MainActor () -> Bool)?
    private var workerCompletion: (@MainActor (Result<Bool, Error>) -> Void)?
    private(set) var checkedFrames = 0
    private(set) var writeRequests: [Point] = []
    private(set) var nativeCalls = 0
    var unchangedFrame = true

    private(set) lazy var drag = DragCoordinator(
        activate: { _ in Issue.record("The focused native path does not activate the app"); return false },
        clock: { [unowned self] in now },
        readNativeButtons: { [input] in input.buttons() },
        scheduleReleaseCheck: { [weak self] delay, check in
            guard let self else { return }
            jobs.append((now + delay, check))
        }
    )

    func begin(observedDrags: Int = 2, countedDrags: UInt32 = 1) throws {
        let request = NativeDragRequest(buttons: input.buttons(), offset: CGPoint(x: 30, y: -15))
        let correction = NativeDragRelease(
            press: sample(.down, offset: 0, time: 0), request: request,
            origin: frame, viewport: Rect(x: 40, y: 40, width: 700, height: 500),
            readInput: { [input] in input.input() }, readButtons: { [input] in input.buttons() },
            confirmsOrigin: { [weak self] in
                guard let self else { return false }
                checkedFrames += 1
                return unchangedFrame
            }
        )
        let releaseCorrection = try #require(correction)
        drag.begin(token: token, worker: self, frame: frame, initialMouse: .init(x: 130, y: 85),
                   nativeRequest: request, preferNativeBeforeFocus: true, releaseCorrection: releaseCorrection)
        input.countDrags(countedDrags)
        for step in 0..<observedDrags {
            drag.recordNativeReleaseSample(sample(.drag, offset: Double(step + 1) * 5, time: Double(step + 1) * 0.010))
            drag.moved(to: Point(x: 105 + Double(step) * 5, y: 100))
        }
    }

    func release(number: Int64 = -23, deliver: Bool = true, offset: Double = 10) {
        input.release()
        now = start + 0.030
        drag.releaseIfExpired()
        if deliver {
            drag.recordNativeReleaseSample(sample(.up, offset: offset, time: 0.030, number: number))
            drag.ended(to: .init(x: 110, y: 100))
        }
    }

    func finishNative(_ result: WBNativeDragResult = WBNativeDragAccepted) { nativeCompletion?(.success(result)) }
    func extraSystemDrag() { input.countDrags(1) }
    func nextPress() { input.pressAgain(); drag.releaseIfExpired() }

    func runSample() {
        guard !jobs.isEmpty else { return }
        let job = jobs.removeFirst()
        now = job.time
        job.check()
    }

    func tryWrite() -> Bool { workerCheck?() ?? false }
    func finishWrite(_ wrote: Bool) { workerCompletion?(.success(wrote)) }

    private func sample(_ kind: NativeDragReleaseSample.Kind, offset: Double, time: TimeInterval,
                        number: Int64 = -23) -> NativeDragReleaseSample {
        NativeDragReleaseSample(kind: kind, time: start + time, point: .init(x: 130 + offset, y: 85), number: number)
    }

    func focus(_ token: WindowToken, permit: OperationPermit,
               completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        Issue.record("A correction cannot request focus")
    }

    func move(_ token: WindowToken, nextPoint: @escaping @Sendable () -> Point?, thorough: Bool,
              permit: OperationPermit, completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        Issue.record("An accepted native drag cannot return to the continuous AX drag path")
    }

    func handoffDrag(_ token: WindowToken, request: NativeDragRequest, authorization: NativeDragAuthorization,
                     completion: @escaping @MainActor (Result<WBNativeDragResult, Error>) -> Void) {
        nativeCalls += 1
        #expect(authorization.begin())
        nativeCompletion = { result in
            if case .success(let outcome) = result { authorization.finish(outcome) }
            completion(result)
        }
    }

    func finishNativeDragAtRelease(_ token: WindowToken, origin: Rect, point: Point, permit: OperationPermit,
                                   inputUnchanged: @escaping @Sendable () -> Bool,
                                   completion: @escaping @MainActor (Result<Bool, Error>) -> Void) {
        #expect(token == self.token)
        #expect(origin == frame)
        writeRequests.append(point)
        workerCheck = { [weak self] in
            guard let self else { return false }
            return inputUnchanged() && permit.commitOnce(now: now)
        }
        workerCompletion = completion
    }
}

@Suite @MainActor struct NativeDragReleaseTests {
    @Test func acceptsMatchingNegativeNumberAndLateNativeSuccessOnce() throws {
        let fixture = NativeReleaseFixture()
        try fixture.begin()
        fixture.release(offset: 12)
        #expect(fixture.writeRequests.isEmpty)
        fixture.finishNative()
        fixture.runSample()
        #expect(fixture.checkedFrames == 1)
        #expect(fixture.writeRequests.isEmpty)
        fixture.runSample()
        #expect(fixture.checkedFrames == 2)
        #expect(fixture.writeRequests == [Point(x: 112, y: 100)])
        #expect(fixture.nativeCalls == 1)
        #expect(fixture.tryWrite())
        #expect(!fixture.tryWrite())
        fixture.finishWrite(true)
        #expect(fixture.drag.target == nil)
    }

    @Test func skipsMissingReleaseWrongNumberAndUnobservedMotion() throws {
        for (number, deliver, count): (Int64, Bool, UInt32) in [(-23, false, 1), (23, true, 1), (-23, true, 3)] {
            let fixture = NativeReleaseFixture()
            try fixture.begin(countedDrags: count)
            fixture.finishNative()
            fixture.release(number: number, deliver: deliver)
            fixture.runSample()
            fixture.runSample()
            #expect(fixture.writeRequests.isEmpty)
            fixture.drag.cancel()
        }
    }

    @Test func requiresBothOriginalFramesAndConfirmedNativeSuccess() throws {
        let fixture = NativeReleaseFixture()
        try fixture.begin()
        fixture.finishNative()
        fixture.release()
        fixture.runSample()
        fixture.unchangedFrame = false
        fixture.runSample()
        #expect(fixture.checkedFrames == 2)
        #expect(fixture.writeRequests.isEmpty)
        #expect(fixture.drag.target == nil)

        let refused = NativeReleaseFixture()
        try refused.begin()
        refused.release()
        refused.finishNative(WBNativeDragInvoked)
        refused.runSample()
        refused.runSample()
        #expect(refused.checkedFrames == 0)
        #expect(refused.writeRequests.isEmpty)
        #expect(refused.drag.target == nil)
    }

    @Test func anAlreadyQueuedWriteLosesItsPermissionOrInputProof() throws {
        for interrupt in 0..<3 {
            let fixture = NativeReleaseFixture()
            try fixture.begin()
            fixture.finishNative()
            fixture.release()
            fixture.runSample()
            fixture.runSample()
            #expect(fixture.writeRequests.count == 1)
            switch interrupt {
            case 0: fixture.drag.cancelNativeRelease(pid: fixture.token.pid)
            case 1: fixture.nextPress()
            default: fixture.extraSystemDrag()
            }
            #expect(!fixture.tryWrite())
            fixture.finishWrite(false)
            #expect(fixture.drag.target == nil)
        }
    }

    @Test func rejectsReversalTurnsAndLateRelease() {
        for (x, y, time) in [(104.0, 100.0, 1.020), (110, 103, 1.020), (121, 100, 1.020), (111, 100, 1.061)] {
            var path = NativeDragReleasePath(start: Point(x: 100, y: 100), pressedAt: 1)
            let dragged = path.add(Point(x: 105, y: 100), at: 1.010, isRelease: false)
            let released = path.add(Point(x: x, y: y), at: time, isRelease: true)
            #expect(dragged)
            #expect(!released)
        }
    }
}
