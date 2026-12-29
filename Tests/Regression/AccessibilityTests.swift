import AppKit
import ApplicationServices
import Foundation
import TransomCore

private struct AXTestContext {
    let worker: AXAppWorker
    let application: AXFixtureNode
    let window: AXFixtureNode
    let button: AXFixtureNode
    let token: WindowToken
}

private enum AXRegression {
    static var count = 0
    static var failures: [String] = []

    static func check(_ condition: @autoclosure () -> Bool, _ name: String) {
        count += 1
        if !condition() { failures.append(name); print("FAIL \(name)") }
    }

    static func context() -> AXTestContext {
        AXFixture.reset()
        let application = AXFixture.application()
        let window = AXFixture.make(windowID: 777)
        let button = AXFixture.make()
        let descriptor = ApplicationDescriptor(instance: UUID(), pid: AXFixture.pid,
                                               name: "Fixture", bundleIdentifier: nil, launchDate: nil)
        let worker = AXAppWorker(descriptor: descriptor)
        let token = WindowToken(processInstance: descriptor.instance, pid: descriptor.pid,
                                windowID: 777, incarnation: 1)
        window.fields[kAXRoleAttribute] = kAXWindowRole as NSString
        window.fields[kAXSubroleAttribute] = kAXStandardWindowSubrole as NSString
        window.fields[kAXTitleAttribute] = "Document" as NSString
        window.fields[kAXDocumentAttribute] = "fixture://one" as NSString
        window.fields[kAXMinimizedAttribute] = NSNumber(value: false)
        window.fields["AXFullScreen"] = NSNumber(value: false)
        window.fields["AXModal"] = NSNumber(value: false)
        window.fields[kAXPositionAttribute] = NSValue(point: NSPoint(x: 100, y: 100))
        window.fields[kAXSizeAttribute] = NSValue(size: NSSize(width: 400, height: 300))
        window.fields[kAXCloseButtonAttribute] = button.reference
        window.fields[kAXMinimizeButtonAttribute] = button.reference
        window.settable.insert(kAXPositionAttribute)
        window.settable.insert(kAXSizeAttribute)
        button.fields[kAXEnabledAttribute] = NSNumber(value: true)
        button.actions = [kAXPressAction]
        application.fields[kAXFocusedWindowAttribute] = window.reference
        application.fields[kAXWindowsAttribute] = [window.reference] as NSArray
        application.fields[kAXFocusedUIElementAttribute] = window.reference
        let snapshot = WindowSnapshot(token: token, appName: "Fixture", bundleIdentifier: nil,
                                      title: "Document", frame: AXFixture.frameValue,
                                      focused: true, minimized: false, fullscreen: false,
                                      modal: false, eligible: true, headings: [], observedAt: 0)
        worker.records[777] = AXAppWorker.Record(token: token, element: window.reference,
                                                  snapshot: snapshot)
        return AXTestContext(worker: worker, application: application, window: window,
                             button: button, token: token)
    }

    @MainActor static func submitted<T>(_ worker: AXAppWorker,
                                        _ body: @escaping (AXAppWorker) throws -> T) async -> Result<T, Error> {
        await withCheckedContinuation { continuation in
            worker.submit(body) { continuation.resume(returning: $0) }
        }
    }
    @MainActor static func pressed(_ context: AXTestContext, permit: OperationPermit) async -> Result<Void, Error> {
        await withCheckedContinuation { continuation in
            context.worker.pressWindowButton(context.token, attribute: kAXCloseButtonAttribute,
                                             permit: permit) { continuation.resume(returning: $0) }
        }
    }
    @MainActor static func focused(_ context: AXTestContext, permit: OperationPermit) async -> Result<Void, Error> {
        await withCheckedContinuation { continuation in
            context.worker.focus(context.token, permit: permit) { continuation.resume(returning: $0) }
        }
    }
    @MainActor static func moved(_ context: AXTestContext, permit: OperationPermit, thorough: Bool = true,
                                 nextPoint: @escaping @Sendable () -> Point? = { Point(x: 120, y: 130) }) async -> Result<Void, Error> {
        await withCheckedContinuation { continuation in
            context.worker.move(context.token, nextPoint: nextPoint, thorough: thorough,
                                permit: permit) { continuation.resume(returning: $0) }
        }
    }
    @MainActor static func reserved(_ context: AXTestContext, permit: OperationPermit,
                                    expected: Rect? = nil, desired: Rect? = nil) async -> Result<Rect, Error> {
        await withCheckedContinuation { continuation in
            context.worker.reserve(context.token, expected: expected ?? AXFixture.frameValue,
                                   desired: desired ?? AXFixture.frameValue, permit: permit) {
                continuation.resume(returning: $0)
            }
        }
    }
    @MainActor static func scanned(_ worker: AXAppWorker) async -> Result<ApplicationScan, Error> {
        await withCheckedContinuation { continuation in
            worker.scan { continuation.resume(returning: $0) }
        }
    }
    @MainActor static func prepared(_ context: AXTestContext, permit: OperationPermit,
                                    headings: [MenuHeading] = [MenuHeading(index: 0, title: "File")]) async -> Result<PreparedMenu, Error> {
        await withCheckedContinuation { continuation in
            context.worker.prepareMenu(for: context.token, headings: headings,
                                       permit: permit) { continuation.resume(returning: $0) }
        }
    }
    @MainActor static func loaded(_ context: AXTestContext, menu: PreparedMenu,
                                  id: UUID) async -> Result<[MenuEntry], Error> {
        await withCheckedContinuation { continuation in
            context.worker.loadSubmenu(sessionID: menu.sessionID, submenuID: id) { continuation.resume(returning: $0) }
        }
    }
    @MainActor static func executed(_ context: AXTestContext, sessionID: UUID,
                                    commandID: UUID) async -> Result<Void, Error> {
        await withCheckedContinuation { continuation in
            context.worker.execute(sessionID: sessionID, commandID: commandID) {
                continuation.resume(returning: $0)
            }
        }
    }
    static func failed<T>(_ result: Result<T, Error>) -> Bool {
        if case .failure = result { return true }
        return false
    }
    static func succeeded<T>(_ result: Result<T, Error>) -> Bool {
        if case .success = result { return true }
        return false
    }
    static func actions() -> Int { AXFixture.writes.filter { $0.hasPrefix("action:") }.count }

    @MainActor static func focusCases() async {
        let variants: [(String, (AXTestContext) -> Void)] = [
            ("different PID", { _ in AXFixture.frontmostPID = AXFixture.pid + 99 }),
            ("different focus", { context in
                context.application.fields[kAXFocusedWindowAttribute] = AXFixture.make(windowID: 778).reference
            }),
            ("minimized", { $0.window.fields[kAXMinimizedAttribute] = NSNumber(value: true) }),
            ("fullscreen", { $0.window.fields["AXFullScreen"] = NSNumber(value: true) }),
            ("modal", { $0.window.fields["AXModal"] = NSNumber(value: true) }),
            ("sheet", { context in context.window.fields["AXSheets"] = [AXFixture.make().reference] as NSArray }),
            ("role", { $0.window.fields[kAXRoleAttribute] = "AXDialog" as NSString }),
            ("subrole", { $0.window.fields[kAXSubroleAttribute] = "AXDialog" as NSString })
        ]
        for (name, mutate) in variants {
            let context = context()
            mutate(context)
            let result = await submitted(context.worker) { try $0.validateFocus(context.token) }
            check(failed(result), "validateFocus rejects \(name)")
            check(AXFixture.writes.isEmpty, "validateFocus has no side effects for \(name)")
        }
        let good = context()
        let result = await submitted(good.worker) { try $0.validateFocus(good.token) }
        check(succeeded(result), "validateFocus normal control")
        check(AXFixture.writes.isEmpty, "validateFocus normal is read only")

        let stale = context()
        let replacement = AXFixture.make(windowID: stale.token.windowID)
        stale.worker.records[stale.token.windowID] = AXAppWorker.Record(
            token: stale.token, element: replacement.reference,
            snapshot: stale.worker.records[stale.token.windowID]!.snapshot)
        let sameID = await submitted(stale.worker) { try $0.validateFocus(stale.token) }
        check(failed(sameID), "same ID different AX reference rejects")
        let nextInstance = WindowToken(processInstance: UUID(), pid: stale.token.pid,
                                       windowID: stale.token.windowID, incarnation: stale.token.incarnation)
        let wrongProcess = await submitted(stale.worker) { try $0.exactRecord(nextInstance) }
        check(failed(wrongProcess), "new process instance rejects")
        let nextIncarnation = WindowToken(processInstance: stale.token.processInstance, pid: stale.token.pid,
                                          windowID: stale.token.windowID, incarnation: 2)
        let wrongIncarnation = await submitted(stale.worker) { try $0.exactRecord(nextIncarnation) }
        check(failed(wrongIncarnation), "different incarnation rejects")
    }

    @MainActor static func actionCases() async {
        for (name, answer) in [("success", AXError.success), ("uncertain", AXError.cannotComplete),
                               ("error", AXError.failure)] {
            let context = context()
            AXFixture.actionResult = answer
            let permit = OperationPermit()
            let first = await pressed(context, permit: permit)
            let second = await pressed(context, permit: permit)
            check(answer == .success ? succeeded(first) : failed(first), "button \(name) response")
            check(failed(second), "button \(name) same permit refused")
            check(actions() == 1, "button \(name) single AXPress")
        }
        let cancelled = context()
        let permit = OperationPermit()
        AXFixture.readHook = { if $0 == "bool:\(kAXEnabledAttribute)" { permit.cancel() } }
        let result = await pressed(cancelled, permit: permit)
        check(failed(result), "button cancellation after last read")
        check(actions() == 0, "cancelled button no AXPress")
    }

    @MainActor static func cancellationCases() async {
        for lifetime in [false, true] {
            let focusContext = context()
            let focusPermit = OperationPermit()
            AXFixture.readHook = { key in
                if key == "settable:\(kAXFrontmostAttribute)" {
                    if lifetime { focusContext.worker.stop() } else { focusPermit.cancel() }
                }
            }
            let focusResult = await focused(focusContext, permit: focusPermit)
            check(failed(focusResult), "focus cancellation \(lifetime)")
            check(AXFixture.writes.isEmpty, "focus cancellation zero writes \(lifetime)")

            let moveContext = context()
            let movePermit = OperationPermit()
            AXFixture.readHook = { key in
                if key == "settable:\(kAXPositionAttribute)" {
                    if lifetime { moveContext.worker.stop() } else { movePermit.cancel() }
                }
            }
            let moveResult = await moved(moveContext, permit: movePermit)
            check(failed(moveResult), "move cancellation \(lifetime)")
            check(AXFixture.writes.isEmpty, "move cancellation zero writes \(lifetime)")

            let reserveContext = context()
            let reservePermit = OperationPermit()
            AXFixture.readHook = { key in
                if key == "settable:\(kAXPositionAttribute)" {
                    if lifetime { reserveContext.worker.stop() } else { reservePermit.cancel() }
                }
            }
            let reserveResult = await reserved(reserveContext, permit: reservePermit)
            check(failed(reserveResult), "reserve cancellation \(lifetime)")
            check(AXFixture.writes.isEmpty, "reserve cancellation zero writes \(lifetime)")
        }
        let focusContext = context()
        focusContext.application.settable.insert(kAXFrontmostAttribute)
        focusContext.window.settable.insert(kAXMainAttribute)
        focusContext.application.settable.insert(kAXFocusedWindowAttribute)
        let focusResult = await focused(focusContext, permit: OperationPermit())
        check(succeeded(focusResult), "focus normal control")
        check(AXFixture.writes.contains("action:777:\(kAXRaiseAction)"), "focus normal sends raise")
        let moveContext = context()
        let moveResult = await moved(moveContext, permit: OperationPermit())
        check(succeeded(moveResult), "move normal control")
        check(AXFixture.writes == ["position"], "move normal one position write")
        let reserveContext = context()
        let reserveResult = await reserved(reserveContext, permit: OperationPermit())
        check(succeeded(reserveResult), "reserve normal control")
        check(AXFixture.writes == ["position"], "reserve normal one position write")
    }

    @MainActor static func quickMoveFrontmostCases() async {
        let foreign = context()
        AXFixture.frontmostPID = AXFixture.pid + 1
        let foreignResult = await moved(foreign, permit: OperationPermit(), thorough: false)
        check(failed(foreignResult), "quick move rejects other frontmost PID with same focused window")
        check(AXFixture.writes.isEmpty, "quick move foreign frontmost sends zero position writes")

        let normal = context()
        let normalResult = await moved(normal, permit: OperationPermit(), thorough: false)
        check(succeeded(normalResult), "quick move accepts target frontmost PID")
        check(AXFixture.writes == ["position"], "quick move normal frontmost writes position once")

        let cancelled = context()
        let permit = OperationPermit()
        AXFixture.readHook = { if $0 == "focusedPID" { permit.cancel() } }
        let cancelledResult = await moved(cancelled, permit: permit, thorough: false)
        check(failed(cancelledResult), "quick move cancellation during frontmost read fails")
        check(AXFixture.writes.isEmpty, "quick move cancellation after frontmost read sends zero writes")
    }

    @MainActor static func moveDestinationCases() async {
        let latest = Point(x: 140, y: 150)
        for thorough in [false, true] {
            let target = context()
            let finalCheck = thorough ? "settable:\(kAXPositionAttribute)" : "focusedPID"
            AXFixture.failFrameAt = 1
            let result = await moved(target, permit: OperationPermit(), thorough: thorough) {
                AXFixture.reads.last == finalCheck ? latest : Point(x: 120, y: 130)
            }
            check(succeeded(result), "move succeeds without reading back frame, thorough=\(thorough)")
            check(AXFixture.frameValue.x == latest.x && AXFixture.frameValue.y == latest.y,
                  "move obtains destination after final AX check, thorough=\(thorough)")
            check(AXFixture.writes == ["position"] && AXFixture.frameReads == 0,
                  "move performs a single write without frame reads, thorough=\(thorough)")
        }

        for invalid: Point? in [nil, Point(x: .infinity, y: 150)] {
            let target = context()
            let result = await moved(target, permit: OperationPermit()) { invalid }
            check(failed(result) && AXFixture.writes.isEmpty, "move rejects missing or non-finite destination")
        }

        let target = context()
        let permit = OperationPermit()
        let revoked = await moved(target, permit: permit) {
            permit.cancel()
            return latest
        }
        check(failed(revoked) && AXFixture.writes.isEmpty, "move rechecks permit before sending committed destination")

        let failing = context()
        AXFixture.failWriteAt = 1
        let failure = await moved(failing, permit: OperationPermit())
        check(failed(failure) && AXFixture.writes == ["position"] && AXFixture.frameReads == 0,
              "move reports the write error without reading back or retrying")
    }

    @MainActor static func placementCases() async {
        let expected = Rect(x: 100, y: 100, width: 400, height: 300)
        let growing = Rect(x: 80, y: 70, width: 800, height: 600)
        let growContext = context()
        let growResult = await reserved(growContext, permit: OperationPermit(),
                                        expected: expected, desired: growing)
        if case .success(let actual) = growResult {
            check(actual == growing, "growing reserve returns accepted frame")
        } else { check(false, "growing reserve succeeds") }
        check(AXFixture.writes == ["position", "size"], "growing reserve moves then resizes once")
        check(AXFixture.describedIDs == [[growContext.token.windowID], [growContext.token.windowID]],
              "growing reserve confirms exact CG ID after both writes")
        check(AXFixture.flushCount == 2, "growing reserve flushes both placement checks")

        let shrinking = Rect(x: 120, y: 140, width: 300, height: 200)
        let shrinkContext = context()
        let shrinkResult = await reserved(shrinkContext, permit: OperationPermit(),
                                          expected: expected, desired: shrinking)
        if case .success(let actual) = shrinkResult {
            check(actual == shrinking, "shrinking reserve returns accepted frame")
        } else { check(false, "shrinking reserve succeeds") }
        check(AXFixture.writes == ["size", "position"], "shrinking reserve resizes then moves once")
        check(AXFixture.describedIDs == [[shrinkContext.token.windowID], [shrinkContext.token.windowID]],
              "shrinking reserve confirms exact CG ID after both writes")

        let acceptedContext = context()
        let accepted = Rect(x: 80, y: 70, width: 760, height: 540)
        AXFixture.acceptedAfterWrite = 2
        AXFixture.acceptedFrame = accepted
        let acceptedResult = await reserved(acceptedContext, permit: OperationPermit(),
                                            expected: expected, desired: growing)
        if case .success(let actual) = acceptedResult {
            check(actual == accepted && actual != growing, "reserve reports app-clamped accepted frame")
        } else { check(false, "app-clamped reserve succeeds") }
        check(AXFixture.writes == ["position", "size"], "app-clamped reserve does not retry writes")
        check(AXFixture.describedIDs.count == 2, "app-clamped frame confirmed at both CG steps")

        let foreignContext = context()
        AXFixture.serverPID = AXFixture.pid + 1
        let foreignResult = await reserved(foreignContext, permit: OperationPermit(),
                                           expected: expected, desired: growing)
        check(failed(foreignResult), "foreign CG owner rejects placement")
        check(AXFixture.writes == ["position"], "foreign CG owner prevents second AX write")
        check(AXFixture.describedIDs == [[foreignContext.token.windowID]],
              "foreign CG owner was checked for exact requested ID")
    }

    @MainActor static func placementFailureAndDelayCases() async {
        let expected = Rect(x: 100, y: 100, width: 400, height: 300)
        for desired in [Rect(x: 80, y: 70, width: 800, height: 600),
                        Rect(x: 120, y: 140, width: 300, height: 200)] {
            for write in [1, 2] {
                let c = context()
                AXFixture.failWriteAt = write
                let result = await reserved(c, permit: OperationPermit(), expected: expected, desired: desired)
                if case .failure(TransomError.placementUncertain) = result { check(true, "write failure uncertain \(write)") }
                else { check(false, "write failure uncertain \(write)") }
                check(AXFixture.writes.count == write, "no write retry \(write)")
            }
            for read in [2, 3, 4, 5] {
                let c = context()
                AXFixture.failFrameAt = read
                let result = await reserved(c, permit: OperationPermit(), expected: expected, desired: desired)
                if read <= 3 {
                    if case .failure(TransomError.placementPartial) = result { check(true, "read failure partial \(read)") }
                    else { check(false, "read failure partial \(read)") }
                } else {
                    if case .failure(TransomError.placementUncertain) = result { check(true, "read failure uncertain \(read)") }
                    else { check(false, "read failure uncertain \(read)") }
                }
                check(AXFixture.writes.count == (read <= 3 ? 1 : 2), "read failure preserves write count \(read)")
            }
            for stage in [1, 2] {
                let changed = context()
                var checks = 0
                AXFixture.describeHook = {
                    checks += 1
                    if checks == stage { AXFixture.frontmostPID = AXFixture.pid + 1 }
                }
                let result = await reserved(changed, permit: OperationPermit(), expected: expected, desired: desired)
                if stage == 1 {
                    if case .failure(TransomError.placementPartial) = result { check(true, "focus loss after write partial \(stage)") }
                    else { check(false, "focus loss after write partial \(stage)") }
                } else {
                    if case .failure(TransomError.placementUncertain) = result { check(true, "focus loss after write uncertain \(stage)") }
                    else { check(false, "focus loss after write uncertain \(stage)") }
                }
                check(AXFixture.writes.count == stage, "focus loss prevents further writes \(stage)")
            }
            for stage in [1, 2] {
                let changed = context()
                var checks = 0
                AXFixture.describeHook = {
                    checks += 1
                    if checks == stage { AXFixture.serverPID = AXFixture.pid + 1 }
                }
                let result = await reserved(changed, permit: OperationPermit(), expected: expected, desired: desired)
                if stage == 1 {
                    if case .failure(TransomError.placementPartial) = result { check(true, "CG failure after write partial \(stage)") }
                    else { check(false, "CG failure after write partial \(stage)") }
                } else {
                    if case .failure(TransomError.placementUncertain) = result { check(true, "CG failure after write uncertain \(stage)") }
                    else { check(false, "CG failure after write uncertain \(stage)") }
                }
                check(AXFixture.writes.count == stage, "CG failure prevents further writes \(stage)")
            }
            let adjusted = context()
            AXFixture.readHook = { key in
                if key == "frame" && AXFixture.frameReads == 4 { AXFixture.frameValue.x += 10 }
            }
            let adjustedResult = await reserved(adjusted, permit: OperationPermit(), expected: expected, desired: desired)
            if case .failure(TransomError.unavailable(let message)) = adjustedResult {
                check(message == "アプリが配置を補正しました。実際の配置を確認してください。", "final frame mismatch retains adjustment message")
            } else { check(false, "final frame mismatch retains adjustment message") }
            check(AXFixture.writes.count == 2, "final frame mismatch does not retry writes")
            let c = context()
            AXFixture.frontmostPID = AXFixture.pid + 1
            let before = await reserved(c, permit: OperationPermit(), expected: expected, desired: desired)
            if case .failure(TransomError.focusMismatch) = before { check(true, "before write preserves error") }
            else { check(false, "before write preserves error") }
            check(AXFixture.writes.isEmpty, "before write has no writes")
        }
        for cancel in [false, true] {
            let c = context()
            let permit = OperationPermit()
            let desired = Rect(x: 80, y: 70, width: 800, height: 600)
            AXFixture.serverFrame = expected
            var reads = 0
            var completions = 0
            AXFixture.describeHook = {
                reads += 1
                if reads == 1 {
                    check(AXFixture.writes == ["position"], "old CG frame blocks second write")
                    if cancel { permit.cancel() }
                } else if reads == 2 {
                    check(AXFixture.writes == ["position"], "second write waits for CG")
                    AXFixture.serverFrame = AXFixture.frameValue
                } else if reads == 3 {
                    check(AXFixture.writes == ["position", "size"] && completions == 0, "second CG delay blocks success")
                } else if reads == 4 {
                    check(completions == 0, "success waits for final CG")
                    AXFixture.serverFrame = AXFixture.frameValue
                }
            }
            let result: Result<Rect, Error> = await withCheckedContinuation { continuation in
                c.worker.reserve(c.token, expected: expected, desired: desired, permit: permit) {
                    completions += 1
                    continuation.resume(returning: $0)
                }
            }
            check(completions == 1, "placement completes once")
            if cancel {
                if case .failure(TransomError.placementPartial) = result { check(true, "cancel after first write partial") }
                else { check(false, "cancel after first write partial") }
                check(AXFixture.writes == ["position"], "cancel prevents second write")
            } else {
                check(succeeded(result), "delayed CG eventually succeeds")
                check(AXFixture.writes == ["position", "size"] && reads == 4, "both delayed stages confirmed")
            }
        }
    }

    @MainActor static func placementStoppedAfterWriteCases() async {
        for stopAfter in [1, 2] {
            let c = context()
            let expected = AXFixture.frameValue
            let desired = Rect(x: 80, y: 70, width: 800, height: 600)
            var confirms = 0
            AXFixture.describeHook = {
                confirms += 1
                if confirms == stopAfter { c.worker.stop() }
            }
            let result = await reserved(c, permit: OperationPermit(), expected: expected, desired: desired)
            if stopAfter == 1 {
                if case .failure(TransomError.placementPartial) = result { check(true, "stopped after first write partial") }
                else { check(false, "stopped after first write partial") }
            } else {
                if case .failure(TransomError.placementUncertain) = result { check(true, "stopped after final write uncertain") }
                else { check(false, "stopped after final write uncertain") }
            }
            check(AXFixture.writes.count == stopAfter, "stopped after write count \(stopAfter)")
        }
    }

    @MainActor static func buttonAndFrontmostCases() async {
        for selected in 0..<4 {
            let c = context()
            let other = AXFixture.make(windowID: 778)
            let buttons = (0..<4).map { _ in AXFixture.make() }
            for b in buttons { b.actions = [kAXPressAction]; b.fields[kAXEnabledAttribute] = NSNumber(value: true) }
            c.window.fields[kAXCloseButtonAttribute] = buttons[0].reference
            c.window.fields[kAXMinimizeButtonAttribute] = buttons[1].reference
            other.fields = c.window.fields
            other.fields[kAXCloseButtonAttribute] = buttons[2].reference
            other.fields[kAXMinimizeButtonAttribute] = buttons[3].reference
            let token = WindowToken(processInstance: c.token.processInstance, pid: c.token.pid, windowID: 778, incarnation: 1)
            c.worker.records[778] = AXAppWorker.Record(token: token, element: other.reference, snapshot: c.worker.records[777]!.snapshot)
            let result: Result<Void, Error> = await withCheckedContinuation { continuation in
                c.worker.pressWindowButton(selected < 2 ? c.token : token,
                    attribute: selected % 2 == 0 ? kAXCloseButtonAttribute : kAXMinimizeButtonAttribute,
                    permit: OperationPermit()) { continuation.resume(returning: $0) }
            }
            check(succeeded(result), "selected button succeeds \(selected)")
            for i in 0..<4 { check(buttons[i].actionCount == (i == selected ? 1 : 0), "button destination \(selected) \(i)") }
        }
        for switchSucceeds in [true, false] {
            let c = context()
            c.application.fields[kAXFocusedWindowAttribute] = AXFixture.make(windowID: 778).reference
            c.window.settable.insert(kAXMainAttribute)
            AXFixture.focusOnMain = switchSucceeds
            let result = await focused(c, permit: OperationPermit())
            check(switchSucceeds ? succeeded(result) : failed(result), "AXMain focus switch \(switchSucceeds)")
            check(AXFixture.writes.contains("set:\(kAXMainAttribute)"), "AXMain requested")
        }
        for mode in 0..<3 {
            let c = context()
            AXFixture.frontmostPID = mode == 0 ? nil : AXFixture.pid + 1
            AXFixture.focusedPIDThrows = mode == 2
            let result = await moved(c, permit: OperationPermit(), thorough: false)
            check(mode == 0 ? succeeded(result) : failed(result), "frontmost PID mode \(mode)")
            check(AXFixture.writes == (mode == 0 ? ["position"] : []), "frontmost PID write count \(mode)")
        }
    }

    @MainActor static func mainRunLoopCase() {
        let trackingMode = CFRunLoopMode(rawValue: RunLoop.Mode.eventTracking.rawValue as CFString)
        CFRunLoopAddCommonMode(CFRunLoopGetMain(), trackingMode)
        var delivered = false
        var deliveredMode: String?
        var direct = false
        RunLoop.main.perform(inModes: [.eventTracking]) { direct = true }
        MainRunLoop.perform {
            delivered = true
            deliveredMode = CFRunLoopCopyCurrentMode(CFRunLoopGetMain())?.rawValue as String?
        }
        _ = CFRunLoopRunInMode(trackingMode, 0.5, false)
        check(direct && delivered && deliveredMode == RunLoop.Mode.eventTracking.rawValue,
              "MainRunLoop completion reaches event tracking common mode")
    }

    @MainActor static func sheetBudgetCases() async {
        let cached = context()
        _ = menuTree(cached)
        _ = await scanned(cached.worker)
        cached.window.children = (0..<5).map { _ in AXFixture.make().reference }
        AXFixture.readHook = { key in
            if key == "string:AXRole" { ProcessInfo.processInfo.offset += 0.1 }
        }
        let cachedResult = await scanned(cached.worker)
        if case .success(let scan) = cachedResult {
            check(!scan.hidden.contains(cached.token) && scan.windows.contains { $0.token == cached.token },
                  "cached headings leave full budget for a single window")
        } else { check(false, "cached headings scan succeeds") }
        let boundary = context()
        ProcessInfo.processInfo.fixed = 100
        let zeroBudget = AXBudget(seconds: 0)
        let before = AXFixture.reads.count
        _ = try? AX.value(boundary.application.reference, kAXWindowsAttribute, budget: zeroBudget)
        check(AXFixture.reads.count == before, "zero budget does not start an AX query")
        ProcessInfo.processInfo.fixed = nil
        let context = context()
        let other = AXFixture.make(windowID: 778)
        other.fields = context.window.fields
        context.application.fields[kAXWindowsAttribute] = [context.window.reference, other.reference] as NSArray
        context.window.children = (0..<30).map { _ in AXFixture.make().reference }
        _ = menuTree(context)
        AXFixture.readHook = { key in
            if key == "string:AXRole" { ProcessInfo.processInfo.offset += 0.1 }
        }
        let result = await scanned(context.worker)
        check(AXFixture.reads.contains("value:AXMenuBar"), "heading refresh retains time after a slow window")
        if case .success(let scan) = result {
            check(scan.hidden.contains(context.token), "slow sheet scan hides first window")
            check(scan.windows.contains { $0.token.windowID == 778 && $0.headings.first?.title == "File" },
                  "slow first window preserves second window and headings")
        } else { check(false, "slow sheet scan succeeds") }
        ProcessInfo.processInfo.offset += 3.1
        let retry = await scanned(context.worker)
        if case .success(let scan) = retry {
            check(scan.hidden.contains(context.token) && scan.windows.contains {
                $0.token.windowID == 778 && $0.headings.first?.title == "File"
            }, "repeated slow scan preserves second window and headings")
        } else { check(false, "repeated slow sheet scan succeeds") }
        let focusContext = contextForBudget()
        AXFixture.readHook = { key in
            if key == "string:AXRole" { ProcessInfo.processInfo.offset += 0.1 }
        }
        let focusResult = await submitted(focusContext.worker) { try $0.validateFocus(focusContext.token) }
        check(failed(focusResult), "focus rejects expired sheet validation")
        check(AXFixture.reads.filter { $0 == "string:AXRole" }.count < 30, "focus sheet validation is bounded")
    }
    @MainActor static func headingDecisionCases() async {
        for mode in 0..<3 {
            let c = context()
            ProcessInfo.processInfo.fixed = 100
            let (_, heading, _) = menuTree(c)
            _ = await scanned(c.worker)
            if mode == 1 {
                ProcessInfo.processInfo.offset = 16
                c.application.failedAttributes.insert(kAXMenuBarAttribute)
                _ = await scanned(c.worker)
                c.application.failedAttributes.remove(kAXMenuBarAttribute)
                ProcessInfo.processInfo.offset += 2.8
            } else {
                ProcessInfo.processInfo.offset = mode == 0 ? 14.8 : 16
            }
            heading.fields[kAXTitleAttribute] = "Edit" as NSString
            let other = AXFixture.make(windowID: 778)
            other.fields = c.window.fields
            c.application.fields[kAXWindowsAttribute] = [c.window.reference, other.reference] as NSArray
            c.window.children = (0..<30).map { _ in AXFixture.make().reference }
            other.children = (0..<2).map { _ in AXFixture.make().reference }
            let before = AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count
            AXFixture.readHook = { key in
                if key == "string:AXRole" { ProcessInfo.processInfo.offset += 0.1 }
            }
            let result = await scanned(c.worker)
            if case .success(let scan) = result {
                check(scan.windows.contains { $0.token.windowID == 778 } && !scan.hidden.contains { $0.windowID == 778 },
                      "heading decision preserves later window mode \(mode)")
                check(scan.windows.first { $0.token.windowID == 778 }?.headings.first?.title == (mode == 2 ? "Edit" : "File"),
                      "heading decision preserves expected headings mode \(mode)")
            } else { check(false, "heading decision scan succeeds mode \(mode)") }
            let reads = AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count
            check(reads == before + (mode == 2 ? 1 : 0), "heading decision controls reads mode \(mode)")
        }
    }
    static func contextForBudget() -> AXTestContext {
        let result = context()
        result.window.children = (0..<30).map { _ in AXFixture.make().reference }
        return result
    }

    @MainActor static func scanCases() async {
        let context = context()
        context.worker.records.removeAll()
        let first = await scanned(context.worker)
        check(succeeded(first), "scan complete list succeeds")
        guard case .success(let initial) = first, let scannedToken = initial.windows.first?.token else {
            check(false, "scan provides initial token")
            return
        }
        if case .success(let scan) = first {
            check(scan.complete && scan.hidden.isEmpty && scan.windows.count == 1, "scan complete refreshes")
        }
        context.window.failBatch = true
        let partial = await scanned(context.worker)
        if case .success(let scan) = partial {
            check(!scan.complete && scan.hidden == [scannedToken] && scan.windows.count == 1,
                  "partial attribute failure hides but retains")
        } else { check(false, "partial attribute failure returns scan") }
        context.window.failBatch = false
        AXFixture.listFails = true
        let unavailable = await scanned(context.worker)
        check(failed(unavailable), "window list failure returns error")
        check(context.worker.records[777] != nil, "window list failure retains record")
        AXFixture.listFails = false
        context.application.fields[kAXWindowsAttribute] = [] as NSArray
        let missingOnce = await scanned(context.worker)
        if case .success(let scan) = missingOnce {
            check(scan.hidden == [scannedToken] && scan.windows.count == 1, "first missing list hides")
        } else { check(false, "first missing list succeeds") }
        let missingTwice = await scanned(context.worker)
        if case .success(let scan) = missingTwice {
            check(scan.windows.isEmpty && context.worker.records[777] == nil, "second missing list removes")
        } else { check(false, "second missing list succeeds") }
        let replacement = AXFixture.make(windowID: 777)
        replacement.fields = context.window.fields
        context.application.fields[kAXWindowsAttribute] = [replacement.reference] as NSArray
        context.application.fields[kAXFocusedWindowAttribute] = replacement.reference
        let returned = await scanned(context.worker)
        if case .success(let scan) = returned {
            check(scan.windows.count == 1 && scan.windows[0].token.incarnation > scannedToken.incarnation,
                  "reappeared window gets new incarnation")
        } else { check(false, "reappeared window succeeds") }
    }

    @MainActor static func sheetAndHeadingCases() async {
        for position in [1, 16, 17, 20] {
            let context = context()
            context.window.children = (1...20).map { index in
                let child = AXFixture.make()
                child.fields[kAXRoleAttribute] = (index == position ? "AXSheet" : "AXButton") as NSString
                return child.reference
            }
            let result = await scanned(context.worker)
            if case .success(let scan) = result {
                check(scan.windows.first?.modal == true, "sheet at position \(position) detected")
            } else { check(false, "sheet scan succeeds at \(position)") }
        }
        do {
            let context = context()
            let child = AXFixture.make()
            context.window.children = [child.reference]
            check(AX.hasSheet(context.window.reference, budget: AXBudget(seconds: 1)) == .absent, "missing child role is not a sheet")
            let result = await scanned(context.worker)
            if case .success(let scan) = result {
                check(scan.windows.contains { $0.token == context.token && !$0.modal } && !scan.hidden.contains(context.token),
                      "missing child role keeps window visible")
            } else { check(false, "missing child role scan succeeds") }
            child.failedAttributes.insert(kAXRoleAttribute)
            check(AX.hasSheet(context.window.reference, budget: AXBudget(seconds: 1)) == .unknown, "child role error is uncertain")
            let failedScan = await scanned(context.worker)
            if case .success(let scan) = failedScan {
                check(scan.hidden.contains(context.token), "child role error hides window")
            } else { check(false, "child role error scan succeeds") }
        }
        do {
            let context = context()
            let (_, heading, _) = menuTree(context)
            let first = await scanned(context.worker)
            if case .success(let scan) = first {
                check(scan.windows.first?.headings.first?.title == "File", "first scan includes headings")
            } else { check(false, "first heading scan succeeds") }
            ProcessInfo.processInfo.offset += 16
            context.application.failedAttributes.insert(kAXMenuBarAttribute)
            let failedRefresh = await scanned(context.worker)
            if case .success(let scan) = failedRefresh {
                check(scan.windows.first?.headings.first?.title == "File", "expired heading survives refresh failure")
            } else { check(false, "failed heading refresh scan succeeds") }
            let reads = AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count
            context.application.failedAttributes.remove(kAXMenuBarAttribute)
            heading.fields[kAXTitleAttribute] = "Edit" as NSString
            _ = await scanned(context.worker)
            check(AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count == reads, "expired heading retry waits")
            ProcessInfo.processInfo.offset += 3.1
            let refreshed = await scanned(context.worker)
            if case .success(let scan) = refreshed {
                check(scan.windows.first?.headings.first?.title == "Edit", "refreshed heading appears in same scan")
            } else { check(false, "heading refresh scan succeeds") }
            context.worker.invalidateHeadings()
            context.application.failedAttributes.insert(kAXMenuBarAttribute)
            let invalidated = await scanned(context.worker)
            if case .success(let scan) = invalidated {
                check(scan.windows.first?.headings.first?.title == "Edit", "invalidated heading survives failure")
            } else { check(false, "invalidated heading scan succeeds") }
            context.application.failedAttributes.remove(kAXMenuBarAttribute)
            context.application.fields.removeValue(forKey: kAXMenuBarAttribute)
            ProcessInfo.processInfo.offset += 3.1
            let emptied = await scanned(context.worker)
            if case .success(let scan) = emptied {
                check(scan.windows.first?.headings.isEmpty == true, "successful empty refresh clears headings immediately")
            } else { check(false, "empty heading refresh scan succeeds") }
            let emptyReads = AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count
            _ = await scanned(context.worker)
            check(AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count == emptyReads, "empty heading refresh retry waits")
        }
        for failure in ["attribute", "budget"] {
            let context = context()
            let other = AXFixture.make(windowID: 778)
            other.fields = context.window.fields
            context.application.fields[kAXWindowsAttribute] = [other.reference, context.window.reference] as NSArray
            _ = await scanned(context.worker)
            if failure == "attribute" { context.window.failedAttributes.insert(kAXChildrenAttribute) }
            else { AXFixture.readHook = { key in if key == "children" { Thread.sleep(forTimeInterval: 0.9) } } }
            let failedScan = await scanned(context.worker)
            if case .success(let scan) = failedScan {
                check(scan.hidden.contains(context.token), "\(failure) hides uncertain sheet window")
                if failure == "attribute" { check(scan.windows.contains { $0.token.windowID == 778 && !scan.hidden.contains($0.token) }, "other window continues") }
            } else { check(false, "\(failure) scan returns") }
            AXFixture.readHook = nil
            if failure == "budget" { AXFixture.readHook = { if $0 == "children" { Thread.sleep(forTimeInterval: 0.9) } } }
            let press = await pressed(context, permit: OperationPermit())
            check(failed(press) && actions() == 0, "\(failure) sheet uncertainty prevents press")
            AXFixture.readHook = nil
            context.window.failedAttributes.removeAll()
            let recovered = await scanned(context.worker)
            if case .success(let scan) = recovered {
                check(!scan.hidden.contains(context.token) && scan.windows.contains { $0.token == context.token }, "\(failure) recovers same incarnation")
            } else { check(false, "\(failure) recovers") }
        }
        for mode in ["empty", "failure", "delay"] {
            let context = context()
            if mode == "failure" { context.application.failedAttributes.insert(kAXMenuBarAttribute) }
            if mode == "delay" { AXFixture.readHook = { if $0 == "value:AXMenuBar" { ProcessInfo.processInfo.offset += 0.9 } } }
            let first = await scanned(context.worker)
            if case .success(let scan) = first { check(!scan.hidden.contains(context.token), "\(mode) headings do not block window") }
            else { check(false, "\(mode) headings scan succeeds") }
            AXFixture.readHook = nil
            let before = AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count
            let second = await scanned(context.worker)
            if case .success(let scan) = second { check(!scan.hidden.contains(context.token), "\(mode) next scan updates window") }
            else { check(false, "\(mode) next scan succeeds") }
            check(AXFixture.reads.filter { $0 == "value:AXMenuBar" }.count == before, "\(mode) heading retry is delayed")
            if mode == "empty" {
                _ = menuTree(context)
                ProcessInfo.processInfo.offset += 3.1
                let populated = await scanned(context.worker)
                if case .success(let scan) = populated {
                    check(scan.windows.first?.headings.first?.title == "File", "headings recover after retry interval")
                } else { check(false, "headings recover scan succeeds") }
                context.worker.invalidateHeadings()
                context.application.failedAttributes.insert(kAXMenuBarAttribute)
                let invalidated = await scanned(context.worker)
                if case .success(let scan) = invalidated {
                    check(scan.windows.first?.headings.first?.title == "File", "failed refresh preserves headings")
                } else { check(false, "invalidated headings scan succeeds") }
            }
        }
    }

    static func menuTree(_ context: AXTestContext) -> (AXFixtureNode, AXFixtureNode, AXFixtureNode) {
        let root = AXFixture.make()
        let heading = AXFixture.make()
        let item = menuItem("Save")
        context.application.fields[kAXMenuBarAttribute] = root.reference
        root.children = [heading.reference]
        heading.fields[kAXTitleAttribute] = "File" as NSString
        heading.fields[kAXRoleAttribute] = kAXMenuBarItemRole as NSString
        heading.children = [item.reference]
        return (root, heading, item)
    }
    static func menuItem(_ title: String, id: UInt32? = nil) -> AXFixtureNode {
        let item = AXFixture.make(windowID: id)
        item.fields[kAXTitleAttribute] = title as NSString
        item.fields[kAXRoleAttribute] = kAXMenuItemRole as NSString
        item.fields[kAXEnabledAttribute] = NSNumber(value: true)
        item.actions = [kAXPressAction]
        return item
    }
    @MainActor static func menuLeafSafetyCases() async {
        let variants: [(String, (AXFixtureNode) -> Void)] = [
            ("unchanged", { _ in }),
            ("child added", { $0.children = [AXFixture.make().reference] }),
            ("popup added", { $0.fields["AXHasPopup"] = NSNumber(value: true) }),
            ("disabled", { $0.fields[kAXEnabledAttribute] = NSNumber(value: false) }),
            ("children read failure", { $0.failingValues.insert(kAXChildrenAttribute) }),
            ("popup read failure", { $0.failingValues.insert("AXHasPopup") })
        ]
        for (name, mutate) in variants {
            let context = context()
            let (_, _, item) = menuTree(context)
            guard case .success(let menu) = await prepared(context, permit: OperationPermit()),
                  let command = context.worker.menus[menu.sessionID]?.commands.keys.first else {
                check(false, "leaf preparation \(name)"); continue
            }
            mutate(item)
            let result = await executed(context, sessionID: menu.sessionID, commandID: command)
            check(name == "unchanged" ? succeeded(result) : failed(result), "leaf result \(name)")
            check(actions() == (name == "unchanged" ? 1 : 0), "leaf press count \(name)")
        }
        for change in ["document", "selection", "permit"] {
            let context = context()
            _ = menuTree(context)
            let permit = OperationPermit()
            guard case .success(let menu) = await prepared(context, permit: permit),
                  let command = context.worker.menus[menu.sessionID]?.commands.keys.first else {
                check(false, "final witness preparation \(change)"); continue
            }
            AXFixture.readHook = { key in
                if key == "value:AXHasPopup" {
                    if change == "document" { context.window.fields[kAXDocumentAttribute] = "fixture://changed" as NSString }
                    if change == "selection" { context.window.fields[kAXSelectedTextRangeAttribute] = NSValue(range: NSRange(location: 3, length: 1)) }
                    if change == "permit" { permit.cancel() }
                    AXFixture.readHook = nil
                }
            }
            let result = await executed(context, sessionID: menu.sessionID, commandID: command)
            check(failed(result), "final witness rejects \(change)")
            check(actions() == 0, "final witness no press \(change)")
        }
    }

    @MainActor static func menuBatchMissingCase() async {
        let c = context()
        let (_, _, item) = menuTree(c)
        item.batchOverrides["AXHasPopup"] = NSNull()
        guard case .success(let menu) = await prepared(c, permit: OperationPermit()),
              let command = menu.entries.first?.commandID else {
            check(false, "unsupported popup and absent children register command"); return
        }
        check(true, "unsupported popup and absent children register command")
        let result = await executed(c, sessionID: menu.sessionID, commandID: command)
        check(succeeded(result) && item.actionCount == 1, "missing attributes execute exactly once")
    }

    @MainActor static func menuBatchFailureCase() async {
        let context = context()
        let (_, heading, failedItem) = menuTree(context)
        failedItem.failingValues.insert(kAXChildrenAttribute)
        let other = AXFixture.make()
        other.fields = failedItem.fields
        other.fields[kAXTitleAttribute] = "Other" as NSString
        other.actions = [kAXPressAction]
        heading.children.append(other.reference)
        guard case .success(let menu) = await prepared(context, permit: OperationPermit()) else {
            check(false, "batch attribute failure preparation"); return
        }
        check(menu.entries.count == 2, "batch attribute failure preserves siblings")
        check(menu.entries.first?.enabled == false && menu.entries.first?.commandID == nil,
              "batch attribute failure disables item")
        check(menu.entries.last?.enabled == true && menu.entries.last?.commandID != nil,
              "batch attribute failure preserves sibling command")
        check(failedItem.childListReads == 0 && other.childListReads == 0 &&
              !AXFixture.reads.contains("value:AXHasPopup"), "menu retrieval adds no leaf value reads")
    }

    @MainActor static func menuBoundaryCases() async {
        for containers in [7, 8] {
            let context = context()
            let (_, heading, item) = menuTree(context)
            var parent = heading
            for _ in 0..<containers {
                let container = AXFixture.make()
                container.fields[kAXRoleAttribute] = kAXMenuRole as NSString
                parent.children = [container.reference]
                parent = container
            }
            parent.children = [item.reference]
            if case .success(let menu) = await prepared(context, permit: OperationPermit()) {
                check(menu.truncated == (containers == 8), "depth \(containers + 1) truncation")
                check(context.worker.menus[menu.sessionID]?.commands.count == (containers == 7 ? 1 : 0),
                      "depth \(containers + 1) command count")
                if containers == 8 {
                    check(menu.entries.last?.enabled == false && menu.entries.last?.submenuID == nil,
                          "overdeep transparent containers stop without a continuation")
                }
            } else { check(false, "depth preparation \(containers + 1)") }
        }
        for total in [499, 500, 501, 1005] {
            let context = context()
            let (_, heading, _) = menuTree(context)
            let items = (0..<total).map { menuItem("Item \($0)", id: UInt32($0 + 1000)) }
            heading.children = items.map(\.reference)
            guard case .success(let menu) = await prepared(context, permit: OperationPermit()) else {
                check(false, "count preparation \(total)"); continue
            }
            check(!menu.truncated && menu.entries.filter { $0.commandID != nil }.count == min(total, 500),
                  "count \(total) first page reaches the boundary")
            check(items[min(total - 1, 500)].batchReads == (total > 500 ? 0 : 1),
                  "count \(total) only requested page is read")
            var page = menu.entries
            var titles: [String] = []
            while let more = page.last?.submenuID, titles.count < total {
                check(page.last?.title == "続きを表示", "count \(total) continuation label")
                titles += page.dropLast().map(\.title)
                guard case .success(let next) = await loaded(context, menu: menu, id: more) else {
                    check(false, "count \(total) continuation load"); break
                }
                page = next
            }
            titles += page.map(\.title)
            check(titles == (0..<total).map { "Item \($0)" }, "count \(total) no missing or duplicate items")
            guard let last = page.last?.commandID else { check(false, "count \(total) last command"); continue }
            let result = await executed(context, sessionID: menu.sessionID, commandID: last)
            check(succeeded(result) && AXFixture.writes == ["action:\(total + 999):AXPress"],
                  "count \(total) last item executes once at its exact index")
        }
    }

    @MainActor static func lazyMenuCase() async {
        let c = context()
        let (_, heading, _) = menuTree(c)
        let folder = menuItem("Folder")
        let prefix = (1...15).map { menuItem("Before \($0)") }
        let suffix = (1...20).map { menuItem("After \($0)") }
        heading.children = (prefix + [folder] + suffix).map(\.reference)

        let deepFolders = (1...10).map { menuItem("Deep \($0)") }
        let unopened = menuItem("Unopened")
        unopened.children = (1...501).map { menuItem("Hidden \($0)").reference }
        let leaf = menuItem("Last bookmark", id: 3400)
        folder.children = [deepFolders[0].reference, unopened.reference]
        for (parent, child) in zip(deepFolders, deepFolders.dropFirst() + [leaf]) {
            parent.children = [child.reference]
        }
        guard case .success(let menu) = await prepared(c, permit: OperationPermit()), menu.entries.count > 15,
              let folderID = menu.entries[15].submenuID else {
            check(false, "folder is available on first page"); return
        }
        check(menu.entries.map(\.title) == (prefix + [folder] + suffix).map { $0.fields[kAXTitleAttribute] as? String ?? "" },
              "large closed folder does not hide its following siblings")
        check(menu.entries[15].commandID == nil && menu.entries[15].children.isEmpty,
              "folder has only a lazy submenu identifier")
        check(folder.childCountReads == 1 && folder.childListReads == 0 &&
              deepFolders[0].batchReads == 0 && unopened.batchReads == 0, "closed folder content is unread")
        let folderCommand = await executed(c, sessionID: menu.sessionID, commandID: folderID)
        check(failed(folderCommand) && actions() == 0, "folder identifier cannot dispatch AXPress")

        var current = folderID
        for depth in 0..<deepFolders.count {
            guard case .success(let entries) = await loaded(c, menu: menu, id: current),
                  let next = entries.first?.submenuID else {
                check(false, "loads only requested folder at depth \(depth)"); return
            }
            check(deepFolders[depth].batchReads == 1 && deepFolders[depth].childListReads == 0,
                  "next closed folder at depth \(depth) has no list read")
            current = next
        }
        check(unopened.childListReads == 0, "unopened sibling still has no child list read")
        guard case .success(let entries) = await loaded(c, menu: menu, id: current),
              let id = entries.first?.commandID else {
            check(false, "deep bookmark loads"); return
        }
        let result = await executed(c, sessionID: menu.sessionID, commandID: id)
        check(succeeded(result) && AXFixture.writes == ["action:3400:AXPress"], "deep bookmark executes exactly once")
    }

    @MainActor static func lazyHeadingsCase() async {
        let c = context()
        let (root, heading, item) = menuTree(c)
        let second = AXFixture.make()
        second.fields[kAXTitleAttribute] = "Edit" as NSString
        second.fields[kAXRoleAttribute] = kAXMenuBarItemRole as NSString
        let secondItem = menuItem("Copy")
        second.children = [secondItem.reference]
        root.children.append(second.reference)
        let headings = [MenuHeading(index: 0, title: "File"), MenuHeading(index: 1, title: "Edit")]
        guard case .success(let menu) = await prepared(c, permit: OperationPermit(), headings: headings),
              let secondID = menu.entries.last?.submenuID else {
            check(false, "overflow headings prepare"); return
        }
        check(menu.entries.count == 2 && menu.entries.allSatisfy { $0.submenuID != nil && $0.commandID == nil },
              "multiple headings have lazy submenu identifiers")
        check(heading.childListReads == 0 && second.childListReads == 0, "closed headings are unread")
        let result = await loaded(c, menu: menu, id: secondID)
        check((try? result.get().first?.title) == "Copy" && secondItem.batchReads == 1 && item.batchReads == 0,
              "opening one heading leaves other headings unread")
    }

    @MainActor static func menuDeadlineCases() async {
        for mode in ["continued", "same-named replacement", "no progress", "AX error"] {
            let c = context()
            let (_, heading, first) = menuTree(c)
            let container = AXFixture.make()
            container.fields[kAXRoleAttribute] = kAXMenuRole as NSString
            let inner = menuItem("Inner")
            let pending = menuItem("Pending", id: 3300)
            let last = menuItem("Last", id: 3301)
            container.children = [inner.reference, pending.reference]
            heading.children = [first.reference, container.reference, last.reference]
            if mode == "AX error" { pending.failBatch = true }
            else {
                var batches = 0
                AXFixture.readHook = { key in
                    guard key == "batch" else { return }
                    batches += 1
                    if batches == (mode == "no progress" ? 1 : 4) {
                        ProcessInfo.processInfo.offset += 1.3
                        AXFixture.readHook = nil
                    }
                }
            }
            guard case .success(let menu) = await prepared(c, permit: OperationPermit()) else {
                check(false, "interrupted menu prepares a response for \(mode)"); continue
            }
            if mode == "no progress" || mode == "AX error" {
                let expected = mode == "no progress" ? [] : ["Save", "Inner"]
                check(menu.truncated && menu.entries.dropLast().map(\.title) == expected &&
                      menu.entries.last?.submenuID == nil && menu.entries.last?.enabled == false,
                      "terminal interruption keeps prior entries without continuation for \(mode)")
                continue
            }
            check(!menu.truncated && menu.entries.dropLast().map(\.title) == ["Save", "Inner"],
                  "deadline preserves the retrieved prefix for \(mode)")
            guard let id = menu.entries.last?.submenuID else { check(false, "deadline continuation for \(mode)"); continue }
            if mode == "same-named replacement" {
                container.children[1] = menuItem("Pending", id: 3302).reference
                let result = await loaded(c, menu: menu, id: id)
                check(failed(result) && actions() == 0, "continuation rejects same-named replacement at its cursor")
                continue
            }
            guard case .success(let entries) = await loaded(c, menu: menu, id: id),
                  let command = entries.last?.commandID else {
                check(false, "deadline continuation opens"); continue
            }
            check(entries.map(\.title) == ["Pending", "Last"], "continuation resumes inside a container then visits later siblings")
            let result = await executed(c, sessionID: menu.sessionID, commandID: command)
            check(succeeded(result) && AXFixture.writes == ["action:3301:AXPress"], "resumed sibling uses its actual path")
        }
    }

    @MainActor static func submenuSafetyCases() async {
        for mode in ["same-named folder", "selection", "window generation", "cancel during read", "stop during read", "empty popup"] {
            let c = context()
            let (_, heading, folder) = menuTree(c)
            let leaf = menuItem("Child", id: 3303)
            folder.fields["AXHasPopup"] = NSNumber(value: true)
            if mode != "empty popup" { folder.children = [leaf.reference] }
            let permit = OperationPermit()
            guard case .success(let menu) = await prepared(c, permit: permit), let id = menu.entries.first?.submenuID else {
                check(false, "popup folder preparation for \(mode)"); continue
            }
            switch mode {
            case "same-named folder":
                let replacement = menuItem("Save")
                replacement.children = [leaf.reference]
                heading.children[0] = replacement.reference
            case "selection":
                AXFixture.readHook = { key in
                    guard key == "batch" else { return }
                    c.window.fields[kAXSelectedTextRangeAttribute] = NSValue(range: NSRange(location: 2, length: 1))
                }
            case "window generation":
                let record = c.worker.records[c.token.windowID]!
                let replacement = WindowToken(processInstance: c.token.processInstance, pid: c.token.pid,
                                              windowID: c.token.windowID, incarnation: c.token.incarnation + 1)
                c.worker.records[c.token.windowID] = AXAppWorker.Record(token: replacement, element: record.element,
                                                                        snapshot: record.snapshot)
            case "cancel during read", "stop during read":
                AXFixture.readHook = { key in
                    guard key == "batch" else { return }
                    if mode == "cancel during read" { permit.cancel() }
                    else { c.worker.stop() }
                }
            default: break
            }
            let result = await loaded(c, menu: menu, id: id)
            if mode == "empty popup", case .success(let entries) = result {
                check(entries.count == 1 && entries.first?.enabled == false && entries.first?.submenuID == nil,
                      "an empty popup stays non-executable and shows a notice")
            } else {
                check(failed(result) && mode != "empty popup", "submenu read rejects \(mode)")
            }
            check(c.worker.menus[menu.sessionID]?.commands.isEmpty == true && actions() == 0,
                  "submenu read registers no commands or AXPress for \(mode)")
        }
    }

    @MainActor static func menuDestinationCase() async {
        let context = context()
        let (_, heading, first) = menuTree(context)
        first.windowID = 801
        let container = AXFixture.make()
        container.fields[kAXRoleAttribute] = kAXMenuRole as NSString
        let secondContainer = AXFixture.make()
        secondContainer.fields[kAXRoleAttribute] = kAXMenuRole as NSString
        let second = AXFixture.make(windowID: 802)
        second.fields = first.fields
        second.actions = first.actions
        heading.children = [first.reference, container.reference]
        container.children = [secondContainer.reference]
        secondContainer.children = [second.reference]
        guard case .success(let menu) = await prepared(context, permit: OperationPermit()),
              let session = context.worker.menus[menu.sessionID],
              let command = session.commands.first(where: { CFEqual($0.value.element, second.reference) })?.key else {
            check(false, "nested destination preparation"); return
        }
        check(session.commands.count == 2, "same title commands have distinct IDs")
        let result = await executed(context, sessionID: menu.sessionID, commandID: command)
        check(succeeded(result), "nested destination succeeds")
        check(AXFixture.writes == ["action:802:AXPress"], "nested destination exact reference")
    }

    @MainActor static func menuCases() async {
        let changedDuringRead = context()
        _ = menuTree(changedDuringRead)
        AXFixture.readHook = { key in
            if key == "batch" {
                changedDuringRead.window.fields[kAXDocumentAttribute] = "fixture://changed" as NSString
                AXFixture.readHook = nil
            }
        }
        let changedResult = await prepared(changedDuringRead, permit: OperationPermit())
        check(failed(changedResult), "prepareMenu rejects document change during tree read")
        check(changedDuringRead.worker.menus.isEmpty, "prepareMenu does not retain stale session")
        check(actions() == 0, "prepareMenu change has no AXPress")

        let variants: [(String, (AXTestContext, AXFixtureNode, AXFixtureNode, AXFixtureNode) -> Void)] = [
            ("different focused window", { context, _, _, _ in
                context.application.fields[kAXFocusedWindowAttribute] = AXFixture.make(windowID: 778).reference
            }),
            ("different document", { context, _, _, _ in
                context.window.fields[kAXDocumentAttribute] = "fixture://two" as NSString
            }),
            ("different focused element", { context, _, _, _ in
                context.application.fields[kAXFocusedUIElementAttribute] = AXFixture.make().reference
            }),
            ("different selection range", { context, _, _, _ in
                context.window.fields[kAXSelectedTextRangeAttribute] = NSValue(range: NSRange(location: 1, length: 2))
            }),
            ("different root", { context, _, _, _ in
                context.application.fields[kAXMenuBarAttribute] = AXFixture.make().reference
            }),
            ("different path reference", { _, root, _, _ in
                root.children = [AXFixture.make().reference]
            }),
            ("different role", { _, _, _, item in item.fields[kAXRoleAttribute] = "AXButton" as NSString }),
            ("different title", { _, _, _, item in item.fields[kAXTitleAttribute] = "Open" as NSString }),
            ("disabled", { _, _, _, item in item.fields[kAXEnabledAttribute] = NSNumber(value: false) })
        ]
        for (name, mutate) in variants {
            let context = context()
            let (root, heading, item) = menuTree(context)
            let prepared = await prepared(context, permit: OperationPermit())
            guard case .success(let menu) = prepared,
                  let commandID = context.worker.menus[menu.sessionID]?.commands.keys.first else {
                check(false, "prepareMenu normal before \(name)")
                continue
            }
            mutate(context, root, heading, item)
            let result = await executed(context, sessionID: menu.sessionID, commandID: commandID)
            check(failed(result), "execute rejects \(name)")
            check(actions() == 0, "execute has no AXPress for \(name)")
        }
        for (name, answer) in [("success", AXError.success), ("uncertain", AXError.cannotComplete),
                               ("error", AXError.failure)] {
            let context = context()
            _ = menuTree(context)
            let permit = OperationPermit()
            let prepared = await prepared(context, permit: permit)
            guard case .success(let menu) = prepared,
                  let commandID = context.worker.menus[menu.sessionID]?.commands.keys.first else {
                check(false, "prepareMenu normal for \(name)")
                continue
            }
            AXFixture.actionResult = answer
            let first = await executed(context, sessionID: menu.sessionID, commandID: commandID)
            let second = await executed(context, sessionID: menu.sessionID, commandID: commandID)
            check(answer == .success ? succeeded(first) : failed(first), "menu \(name) response")
            check(failed(second), "menu \(name) same session refused")
            check(actions() == 1, "menu \(name) single AXPress")
        }
    }
}

@main struct AccessibilityTests {
    @MainActor static func main() async {
        DispatchQueue.global().asyncAfter(deadline: .now() + 20) {
            fputs("Accessibility regression timed out\n", stderr)
            exit(124)
        }
        await AXRegression.focusCases()
        await AXRegression.actionCases()
        await AXRegression.cancellationCases()
        await AXRegression.quickMoveFrontmostCases()
        await AXRegression.moveDestinationCases()
        await AXRegression.placementCases()
        await AXRegression.placementFailureAndDelayCases()
        await AXRegression.placementStoppedAfterWriteCases()
        await AXRegression.buttonAndFrontmostCases()
        await AXRegression.sheetBudgetCases()
        await AXRegression.headingDecisionCases()
        await AXRegression.scanCases()
        await AXRegression.sheetAndHeadingCases()
        await AXRegression.menuCases()
        await AXRegression.menuLeafSafetyCases()
        await AXRegression.menuBatchMissingCase()
        await AXRegression.menuBatchFailureCase()
        await AXRegression.menuBoundaryCases()
        await AXRegression.lazyMenuCase()
        await AXRegression.lazyHeadingsCase()
        await AXRegression.menuDeadlineCases()
        await AXRegression.submenuSafetyCases()
        await AXRegression.menuDestinationCase()
        AXRegression.mainRunLoopCase()
        print("RESULT accessibility passed=\(AXRegression.count - AXRegression.failures.count) total=\(AXRegression.count)")
        if !AXRegression.failures.isEmpty { exit(1) }
    }
}
