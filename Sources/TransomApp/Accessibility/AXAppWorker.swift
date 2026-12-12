import AppKit
import Foundation
import ApplicationServices
import OSLog
import TransomCore

/// Owns every AXUIElement and menu command reference for one process instance.
/// Only value snapshots cross to the main queue. Never execute synchronous AX IPC in AppKit callbacks.
final class AXAppWorker {
    struct Record {
        let token: WindowToken
        let element: AXUIElement
        var snapshot: WindowSnapshot
    }
    let descriptor: ApplicationDescriptor
    let queue: DispatchQueue
    let lifetime = OperationPermit(lifetime: .greatestFiniteMagnitude)
    let application: AXUIElement
    private var observer: AXObserver?
    var records: [UInt32: Record] = [:]
    private var nextIncarnation: UInt64 = 0
    private var presence = PresenceTracker()
    private var headings: [MenuHeading] = []
    private var headingsReadAt: TimeInterval = 0
    private var headingsRetryAt: TimeInterval = 0
    private static let headingRetryInterval: TimeInterval = 3
    func invalidateHeadings() { headingsReadAt = 0; headingsRetryAt = 0 }
    private func shouldReadHeadings(at now: TimeInterval) -> Bool {
        (headingsReadAt == 0 || now - headingsReadAt > 15) && now >= headingsRetryAt
    }
    var menus: [UUID: AXMenuSession] = [:]

    init(descriptor: ApplicationDescriptor) {
        self.descriptor = descriptor
        queue = DispatchQueue(label: "Transom.AX.\(descriptor.pid).\(descriptor.instance.uuidString)", qos: .userInitiated)
        application = AXUIElementCreateApplication(descriptor.pid)
    }
    func stop() { lifetime.cancel() }

    func submit<T>(_ body: @escaping (AXAppWorker) throws -> T, completion: @escaping @MainActor (Result<T, Error>) -> Void) {
        queue.async {
            let result = Result { () throws -> T in
                guard self.lifetime.isValid() else { throw TransomError.cancelled }
                return try body(self)
            }
            MainRunLoop.perform { completion(result) } // not DispatchQueue.main: must run during NSMenu tracking
        }
    }
    func installObserver(_ observer: AXObserver) {
        queue.async {
            guard self.lifetime.isValid() else { return }
            self.observer = observer
            AX.configure(self.application)
            for name in [kAXWindowCreatedNotification, kAXFocusedWindowChangedNotification,
                         kAXMainWindowChangedNotification, kAXMenuOpenedNotification, kAXMenuClosedNotification] {
                AXObserverAddNotification(observer, self.application, name as CFString, nil)
            }
        }
    }
    private static let windowNotifications = [kAXMovedNotification, kAXResizedNotification, kAXTitleChangedNotification,
                                              kAXUIElementDestroyedNotification, kAXWindowMiniaturizedNotification,
                                              kAXWindowDeminiaturizedNotification]
    private func observeWindow(_ element: AXUIElement) {
        guard let observer else { return }
        for name in Self.windowNotifications {
            AXObserverAddNotification(observer, element, name as CFString, nil)
        }
    }
    private func unobserveWindow(_ element: AXUIElement) {
        guard let observer else { return }
        for name in Self.windowNotifications {
            AXObserverRemoveNotification(observer, element, name as CFString)
        }
    }
    func scan(completion: @escaping @MainActor (Result<ApplicationScan, Error>) -> Void) {
        submit({ try $0.scanNow() }, completion: completion)
    }
    private func scanNow() throws -> ApplicationScan {
        let budget = AXBudget(seconds: 0.85)
        // A successful list read is distinguished from unavailable/timeout, including an empty list.
        guard let raw = try AX.value(application, kAXWindowsAttribute, budget: budget),
              CFGetTypeID(raw) == CFArrayGetTypeID() else {
            throw TransomError.unavailable(NSLocalizedString("ウィンドウ一覧を読み取れません。", comment: "Error: failed to read the window list"))
        }
        let elements = AX.elements(raw)
        let focused = try? AX.element(AX.value(application, kAXFocusedWindowAttribute, budget: budget))
        let focusedID = focused.flatMap { try? AX.windowID($0) }
        var seen = Set<WindowToken>()
        var hidden = Set<WindowToken>()
        var complete = true
        let attributes = [kAXTitleAttribute, kAXRoleAttribute, kAXSubroleAttribute,
                          kAXPositionAttribute, kAXSizeAttribute, kAXMinimizedAttribute,
                          "AXFullScreen", "AXModal", "AXSheets"]
        // Read known focused windows first, improving responsiveness when another window is slow.
        let ordered = elements.sorted { a, b in
            let aFocused = focused.map { CFEqual(a, $0) } ?? false
            let bFocused = focused.map { CFEqual(b, $0) } ?? false
            return aFocused && !bFocused
        }
        for (index, element) in ordered.enumerated() {
            do {
                try budget.check()
                let id = try AX.windowID(element)
                let values = try AX.batch(element, attributes: attributes, budget: budget)
                guard let position = AX.point(values[kAXPositionAttribute]),
                      let size = AX.size(values[kAXSizeAttribute]) else { complete = false; continue }
                let remaining = max(0, budget.deadline - ProcessInfo.processInfo.systemUptime)
                let headingSlot = shouldReadHeadings(at: ProcessInfo.processInfo.systemUptime) ? 1 : 0
                let sheetBudget = AXBudget(seconds: remaining / Double(ordered.count - index + headingSlot))
                let sheet = !(values["AXSheets"] as? [AnyObject] ?? []).isEmpty
                    ? SheetPresence.present : AX.hasSheet(element, budget: sheetBudget)
                guard sheet != .unknown else { complete = false; continue }
                let old = records[id]
                let token: WindowToken
                if let old, CFEqual(old.element, element) { token = old.token }
                else {
                    if let old { unobserveWindow(old.element) }
                    nextIncarnation &+= 1
                    token = WindowToken(processInstance: descriptor.instance, pid: descriptor.pid,
                                        windowID: id, incarnation: nextIncarnation)
                    observeWindow(element)
                }
                let title = values[kAXTitleAttribute] as? String ?? ""
                let frame = Rect(x: Double(position.x), y: Double(position.y),
                                 width: Double(size.width), height: Double(size.height))
                let modal = (values["AXModal"] as? NSNumber)?.boolValue ?? false
                let standard = (values[kAXRoleAttribute] as? String) == kAXWindowRole &&
                               (values[kAXSubroleAttribute] as? String) == kAXStandardWindowSubrole
                let snapshot = WindowSnapshot(token: token, appName: descriptor.name,
                    bundleIdentifier: descriptor.bundleIdentifier, title: title, frame: frame,
                    focused: focusedID == id,
                    minimized: (values[kAXMinimizedAttribute] as? NSNumber)?.boolValue ?? false,
                    fullscreen: (values["AXFullScreen"] as? NSNumber)?.boolValue ?? false,
                    modal: modal || sheet == .present,
                    eligible: standard && Geometry.isEligibleSize(frame),
                    headings: headings, observedAt: ProcessInfo.processInfo.systemUptime)
                records[id] = Record(token: token, element: element, snapshot: snapshot)
                seen.insert(token)
            } catch {
                complete = false
                // Do not erase records because a single app/window failed to answer.
                if ProcessInfo.processInfo.systemUptime >= budget.deadline { break }
            }
        }
        let known = Set(records.values.map(\.token))
        let listed = Set(records.values.compactMap { record in
            elements.contains { CFEqual($0, record.element) } ? record.token : nil
        })
        let changes = presence.reconcile(known: known, observed: listed, refreshed: seen)
        hidden.formUnion(changes.hidden)
        for token in changes.removed {
            if let old = records.removeValue(forKey: token.windowID) { unobserveWindow(old.element) }
        }
        let headingNow = ProcessInfo.processInfo.systemUptime
        if shouldReadHeadings(at: headingNow) {
            do {
                let fresh = try readHeadings(budget: budget)
                if fresh != headings {
                    headings = fresh
                    for (id, record) in records {
                        let old = record.snapshot
                        let snapshot = WindowSnapshot(token: old.token, appName: old.appName,
                            bundleIdentifier: old.bundleIdentifier, title: old.title, frame: old.frame,
                            focused: old.focused, minimized: old.minimized, fullscreen: old.fullscreen,
                            modal: old.modal, eligible: old.eligible, headings: fresh, observedAt: old.observedAt)
                        records[id] = Record(token: record.token, element: record.element, snapshot: snapshot)
                    }
                }
                if fresh.isEmpty {
                    headingsReadAt = 0
                    headingsRetryAt = ProcessInfo.processInfo.systemUptime + Self.headingRetryInterval
                } else {
                    headingsReadAt = ProcessInfo.processInfo.systemUptime
                    headingsRetryAt = 0
                }
            } catch {
                headingsRetryAt = ProcessInfo.processInfo.systemUptime + Self.headingRetryInterval
            }
        }
        menus = menus.filter { $0.value.permit.isValid() }
        return ApplicationScan(instance: descriptor.instance, windows: records.values.map(\.snapshot),
                               hidden: hidden, complete: complete)
    }

    func exactRecord(_ token: WindowToken) throws -> Record {
        guard lifetime.isValid(), token.processInstance == descriptor.instance,
              let record = records[token.windowID], record.token == token,
              try AX.windowID(record.element) == token.windowID else { throw TransomError.stale }
        return record
    }
    /// Diagnostics only: the last reason validateFocus failed (a fixed code, never a title/URL).
    private(set) var lastFocusMismatch = ""
    static let focusLogger = Logger(subsystem: "dev.local.Transom", category: "focus")

    /// Frontmost process as seen by the system-wide AX element. Chromium/Electron apps (e.g. Claude, Chrome)
    /// can leave AXFocusedApplication unanswered (nil) while frontmost; ONLY in that no-answer case the
    /// workspace's notion of the frontmost app is used. A different pid from AX is still a mismatch.
    func frontmostPID() throws -> Int32? {
        if let pid = try AX.focusedPID() { return pid }
        return NSWorkspace.shared.frontmostApplication?.processIdentifier
    }

    func validateFocus(_ token: WindowToken, budget: AXBudget = AXBudget(seconds: 0.6)) throws -> Record {
        let record = try exactRecord(token)
        do {
            let reason: String?
            let focused = AX.element(try AX.value(application, kAXFocusedWindowAttribute, budget: budget))
            // The exact-window checks below stay in force regardless of how the frontmost pid was obtained.
            let focusedPID = try frontmostPID()
            if focusedPID != token.pid { reason = "frontmost-pid(observed=\(focusedPID.map(String.init) ?? "nil"))" }
            else if focused == nil || !CFEqual(focused!, record.element) { reason = "focused-window" }
            else if try AX.windowID(focused!) != token.windowID { reason = "window-id" }
            else if try AX.string(record.element, kAXRoleAttribute, budget: budget) != kAXWindowRole { reason = "role" }
            else if try AX.string(record.element, kAXSubroleAttribute, budget: budget) != kAXStandardWindowSubrole { reason = "subrole" }
            else if try AX.bool(record.element, kAXMinimizedAttribute, budget: budget) == true { reason = "minimized" }
            else if try AX.bool(record.element, "AXFullScreen", budget: budget) == true { reason = "fullscreen" }
            else if try AX.bool(record.element, "AXModal", budget: budget) == true { reason = "modal" }
            else if AX.hasSheet(record.element, budget: budget) != .absent { reason = "sheets" }
            else { reason = nil }
            if let reason { lastFocusMismatch = reason; throw TransomError.focusMismatch }
        } catch let error as TransomError {
            if case .ax(let code) = error { lastFocusMismatch = "ax-error(\(code))" }
            throw error
        }
        return record
    }
    /// Activation of the application is requested by the main queue as best effort only.
    /// macOS 14+ cooperative activation can refuse NSRunningApplication.activate() for a
    /// non-active accessory app, so the accessibility-backed frontmost request is made here.
    func focus(_ token: WindowToken, permit: OperationPermit,
               completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        submit({ worker in
            guard permit.isValid() else { throw TransomError.cancelled }
            let record = try worker.exactRecord(token)
            AX.configure(record.element)
            // AX IPC only on this per-app worker queue, never on MainActor.
            // A refusal here is not fatal: validateFocus below remains the only gate.
            if AX.settable(worker.application, kAXFrontmostAttribute) {
                guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
                try? AX.set(worker.application, kAXFrontmostAttribute, kCFBooleanTrue as CFTypeRef)
            }
            guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
            let error = AXUIElementPerformAction(record.element, kAXRaiseAction as CFString)
            guard error == .success else { throw TransomError.ax(error.rawValue) }
            // AXRaise can succeed while a sibling stays focused (observed on macOS 27).
            // AppKit exposes AXMain on each standard window even when the application's
            // AXFocusedWindow is read-only. Request the exact window as main, then verify
            // focused identity below; this never substitutes a different window or retries a command.
            if AX.settable(record.element, kAXMainAttribute) {
                guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
                try AX.set(record.element, kAXMainAttribute, kCFBooleanTrue as CFTypeRef)
            }
            if AX.settable(worker.application, kAXFocusedWindowAttribute) {
                guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
                try AX.set(worker.application, kAXFocusedWindowAttribute, record.element)
            }
            let deadline = ProcessInfo.processInfo.systemUptime + 0.6
            repeat {
                guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
                if (try? worker.validateFocus(token, budget: AXBudget(seconds: max(0, deadline - ProcessInfo.processInfo.systemUptime)))) != nil { return }
                Thread.sleep(forTimeInterval: 0.025) // worker only; bounded, no MainActor blocking
            } while ProcessInfo.processInfo.systemUptime < deadline
            // Reason code only (frontmost-pid / focused-window / subrole / ax-error(n) ...). No titles or URLs.
            AXAppWorker.focusLogger.info("フォーカス検証が0.6秒以内に通りませんでした。最終理由コード: \(worker.lastFocusMismatch, privacy: .public)")
            throw TransomError.focusMismatch
        }, completion: completion)
    }
    /// Between thorough checks of one drag: the exact window ID, its app-local focused window,
    /// and the system-wide frontmost app. The activation notification may not have cancelled the
    /// drag yet, so app-local focus alone cannot authorize another position write.
    private func validateDragTarget(_ token: WindowToken) throws -> Record {
        let record = try exactRecord(token)
        let focused = AX.element(try AX.value(application, kAXFocusedWindowAttribute))
        guard let focused, CFEqual(focused, record.element) else {
            lastFocusMismatch = "focused-window"
            throw TransomError.focusMismatch
        }
        let focusedPID = try frontmostPID()
        guard focusedPID == token.pid else {
            lastFocusMismatch = "frontmost-pid(observed=\(focusedPID.map(String.init) ?? "nil"))"
            throw TransomError.focusMismatch
        }
        return record
    }
    /// One step of a header drag. `thorough` runs the full focus/state validation and the settability
    /// check; otherwise the exact ID, focused-window identity, and frontmost PID are re-read, keeping each step to a
    /// few AX round trips so the window keeps up with the mouse. Returns the frame the window actually
    /// took (an app may clamp or refuse the position), so the header can be placed on it right away.
    func move(_ token: WindowToken, to point: Point, thorough: Bool, permit: OperationPermit,
              completion: @escaping @MainActor (Result<Rect, Error>) -> Void) {
        let enqueued = ProcessInfo.processInfo.systemUptime
        submit({ worker in
            let started = ProcessInfo.processInfo.systemUptime
            let record = thorough ? try worker.validateFocus(token) : try worker.validateDragTarget(token)
            guard permit.isValid(), worker.lifetime.isValid(), point.x.isFinite, point.y.isFinite else {
                throw TransomError.cancelled
            }
            if thorough, !AX.settable(record.element, kAXPositionAttribute) { throw TransomError.cancelled }
            guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
            let validated = ProcessInfo.processInfo.systemUptime
            try AX.setPosition(record.element, point)
            let actual = try AX.frame(record.element)
            let finished = ProcessInfo.processInfo.systemUptime
            // Timing only (no titles): queue wait, validation, set+readback, in ms.
            AXAppWorker.focusLogger.debug("move step ax queue-wait \((started - enqueued) * 1000, format: .fixed(precision: 1), privacy: .public) validate \((validated - started) * 1000, format: .fixed(precision: 1), privacy: .public) set \((finished - validated) * 1000, format: .fixed(precision: 1), privacy: .public)")
            return actual
        }, completion: completion)
    }
    /// Presses one of the target window's own standard buttons (AXMinimizeButton / AXCloseButton) exactly
    /// once. The button element is read from the exact window element, so nothing else can be hit. Close
    /// is not undoable: the application's own "unsaved changes" dialog is the only safety net, and a
    /// cannotComplete answer is reported as "uncertain" with no retry, like a menu command.
    func pressWindowButton(_ token: WindowToken, attribute: String, permit: OperationPermit,
                           completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        submit({ worker in
            let record = try worker.exactRecord(token)
            let budget = AXBudget(seconds: 0.8)
            guard try AX.string(record.element, kAXRoleAttribute, budget: budget) == kAXWindowRole,
                  try AX.string(record.element, kAXSubroleAttribute, budget: budget) == kAXStandardWindowSubrole,
                  try AX.bool(record.element, "AXModal", budget: budget) != true,
                  AX.hasSheet(record.element, budget: budget) == .absent else { throw TransomError.focusMismatch }
            guard let button = AX.element(try AX.value(record.element, attribute, budget: budget)),
                  try AX.actions(button, budget: budget).contains(kAXPressAction) else {
                throw TransomError.unavailable(NSLocalizedString("このウィンドウにはそのボタンがありません。", comment: "Error: window doesn't have the requested button"))
            }
            guard try AX.bool(button, kAXEnabledAttribute, budget: budget) != false else {
                throw TransomError.unavailable(NSLocalizedString("このウィンドウではそのボタンが無効です。", comment: "Error: button is disabled on this window"))
            }
            guard permit.isValid(), worker.lifetime.isValid(), permit.commitOnce() else { throw TransomError.cancelled }
            AX.configure(button)
            let result = AXUIElementPerformAction(button, kAXPressAction as CFString)
            if result == .cannotComplete { throw TransomError.actionUncertain }
            guard result == .success else { throw TransomError.ax(result.rawValue) }
        }, completion: completion)
    }
    func reserve(_ token: WindowToken, expected: Rect, desired: Rect, permit: OperationPermit,
                 completion: @escaping @MainActor (Result<Rect, Error>) -> Void) {
        let sizeChanges = abs(expected.height - desired.height) > 0.5 || abs(expected.width - desired.width) > 0.5
        let grows = desired.width > expected.width + 0.5 || desired.height > expected.height + 0.5
        submit({ worker in
            let record = try worker.validateFocus(token)
            guard permit.isValid(), worker.lifetime.isValid(), desired.isValid,
                  try AX.frame(record.element).approximatelyEquals(expected, tolerance: 2),
                  AX.settable(record.element, kAXPositionAttribute) else { throw TransomError.stale }
            if sizeChanges, !AX.settable(record.element, kAXSizeAttribute) {
                throw TransomError.unavailable(NSLocalizedString("このウィンドウはサイズを変更できません。", comment: "Error: window's size can't be changed"))
            }
            guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
            // Grow: move first. Shrink: resize first. Neither write is retried or rolled back.
            let wroteFirst = grows || sizeChanges
            if wroteFirst {
                do {
                    if grows { try AX.setPosition(record.element, Point(x: desired.x, y: desired.y)) }
                    else { try AX.setSize(record.element, desired) }
                } catch { throw TransomError.placementUncertain }
            }
            do { return (try AX.frame(record.element), wroteFirst) }
            catch { if wroteFirst { throw TransomError.placementPartial }; throw error }
        }) { result in
            guard case .success(let (actualStep1, wroteFirst)) = result else {
                if case .failure(let error) = result { completion(.failure(error)) }
                return
            }
            // Wait for WindowServer before issuing the next single AX write.
            self.awaitPlacement(token, frame: actualStep1, tolerance: 0.5, permit: permit) { result in
                if case .failure(let error) = result {
                    completion(.failure(wroteFirst ? TransomError.placementPartial : error)); return
                }
                self.submit({ worker in
                    let record: Record
                    do {
                        record = try worker.validateFocus(token)
                        guard permit.isValid(), worker.lifetime.isValid(),
                              try AX.frame(record.element).approximatelyEquals(actualStep1, tolerance: 2) else {
                            throw TransomError.stale
                        }
                        guard permit.isValid(), worker.lifetime.isValid() else { throw TransomError.cancelled }
                    } catch { if wroteFirst { throw TransomError.placementPartial }; throw error }
                    let writesSecond = !grows || sizeChanges
                    if writesSecond {
                        do {
                            if grows { try AX.setSize(record.element, desired) }
                            else { try AX.setPosition(record.element, Point(x: desired.x, y: desired.y)) }
                        } catch { throw TransomError.placementUncertain }
                    }
                    do { return try AX.frame(record.element) }
                    catch { if wroteFirst || writesSecond { throw TransomError.placementUncertain }; throw error }
                }) { result in
                    guard case .success(let actualStep2) = result else {
                        if case .failure(let error) = result {
                            if wroteFirst, case TransomError.cancelled = error {
                                completion(.failure(TransomError.placementPartial))
                            } else { completion(.failure(error)) }
                        }
                        return
                    }
                    self.awaitPlacement(token, frame: actualStep2, tolerance: 2, permit: permit) { result in
                        if case .failure = result { completion(.failure(TransomError.placementUncertain)); return }
                        self.submit({ worker in
                            let actual: Rect
                            do {
                                let record = try worker.validateFocus(token)
                                guard permit.isValid() else { throw TransomError.cancelled }
                                actual = try AX.frame(record.element)
                            } catch { throw TransomError.placementUncertain }
                            guard actual.approximatelyEquals(actualStep2, tolerance: 2) else {
                                throw TransomError.unavailable(NSLocalizedString("アプリが配置を補正しました。実際の配置を確認してください。", comment: "Status: app adjusted the requested placement"))
                            }
                            return actual
                        }) { result in
                            if case .failure(TransomError.cancelled) = result {
                                completion(.failure(TransomError.placementUncertain))
                            } else { completion(result) }
                        }
                    }
                }
            }
        }
    }

    /// Read-only confirmation uses the operation's existing permit deadline, with no AX write retry.
    /// CG metadata stays on MainActor; synchronous AX calls stay on the per-app queue.
    @MainActor
    private func awaitPlacement(_ token: WindowToken, frame: Rect, tolerance: Double, permit: OperationPermit,
                                completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        guard permit.isValid(), lifetime.isValid() else {
            completion(.failure(TransomError.cancelled)); return
        }
        WindowServer.flushPendingTransaction()
        guard let actual = WindowServer.describe([token.windowID]).first, actual.pid == token.pid else {
            completion(.failure(TransomError.stale)); return
        }
        if actual.frame.approximatelyEquals(frame, tolerance: tolerance) { completion(.success(())); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) {
            MainRunLoop.perform { self.awaitPlacement(token, frame: frame, tolerance: tolerance, permit: permit, completion: completion) }
        }
    }
}
