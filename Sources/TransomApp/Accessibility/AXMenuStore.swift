import Foundation
import ApplicationServices
import TransomCore

/// Queue-confined references. Never exported to the UI or serialized.
struct AXPathStep {
    let index: Int
    let element: AXUIElement
    let role: String
    let title: String
}
struct AXCommandReference {
    let path: [AXPathStep]
    var element: AXUIElement { path[path.count - 1].element }
}
struct AXMenuCursor {
    let path: [AXPathStep]
    var containerDepth = 0
    var index = 0
    var expectedNext: AXUIElement?
}
struct AXContextWitness {
    let stamp: ContextStamp
    let focusedElement: AXUIElement?
    let selectionRange: CFTypeRef?
}
final class AXMenuSession {
    let id: UUID
    let target: WindowToken
    let witness: AXContextWitness
    let permit: OperationPermit
    var root: AXUIElement?
    var commands: [UUID: AXCommandReference] = [:]
    var submenus: [UUID: [AXMenuCursor]] = [:]
    init(target: WindowToken, witness: AXContextWitness, permit: OperationPermit) {
        id = UUID(); self.target = target; self.witness = witness; self.permit = permit
    }
}

private enum HeadingMismatch: Error {
    case index, signature
}

private func isExecutableLeaf(children: AnyObject?, popup: AnyObject?) -> Bool {
    guard children == nil || children is [AnyObject], popup == nil || popup is NSNumber else {
        return false
    }
    return (children as? [AnyObject] ?? []).isEmpty && !((popup as? NSNumber)?.boolValue ?? false)
}

private func resolveMenuPath(_ path: [AXPathStep], from root: AXUIElement, budget: AXBudget,
                             checkActive: () throws -> Void) throws -> AXUIElement {
    var parent = root
    for step in path {
        try checkActive()
        let children = try AX.menuChildren(parent, budget: budget)
        guard children.indices.contains(step.index) else { throw TransomError.stale }
        let current = children[step.index]
        // Strict reference AND signature equality. Never search for a similarly named item.
        guard CFEqual(current, step.element),
              try AX.string(current, kAXRoleAttribute, budget: budget) == step.role,
              (try AX.string(current, kAXTitleAttribute, budget: budget) ?? "") == step.title else {
            throw TransomError.stale
        }
        parent = current
    }
    return parent
}

extension AXAppWorker {
    func readHeadings(budget: AXBudget) throws -> [MenuHeading] {
        guard let bar = AX.element(try AX.value(application, kAXMenuBarAttribute, budget: budget)) else { return [] }
        let children = try AX.menuChildren(bar, budget: budget)
        var headings: [MenuHeading] = []
        for (index, element) in children.enumerated().prefix(40) {
            guard let title = try AX.string(element, kAXTitleAttribute, budget: budget), !title.isEmpty else { continue }
            if index == 0 && ["Apple", "アップル", ""].contains(title) { continue }
            headings.append(MenuHeading(index: index, title: title))
        }
        return headings
    }
    private func witness(_ token: WindowToken) throws -> AXContextWitness {
        let record = try validateFocus(token)
        let title = try AX.string(record.element, kAXTitleAttribute) ?? ""
        let document = try AX.string(record.element, kAXDocumentAttribute)
        let focused = AX.element(try AX.value(application, kAXFocusedUIElementAttribute))
        let range = try focused.flatMap { try AX.value($0, kAXSelectedTextRangeAttribute) }
        return AXContextWitness(stamp: ContextStamp(token: token, title: title, document: document),
                                focusedElement: focused, selectionRange: range)
    }
    private func validateWitness(_ session: AXMenuSession) throws {
        let current = try witness(session.target)
        let reason: String?
        if !FocusPolicy.permits(expected: session.witness.stamp, current: current.stamp,
                                frontmostPID: try frontmostPID(), isModal: false, isMinimized: false) {
            reason = current.stamp == session.witness.stamp ? "frontmost-pid" : "context-stamp"
        } else if !AX.equal(current.focusedElement, session.witness.focusedElement) { reason = "focused-element" }
        else if !AX.equal(current.selectionRange, session.witness.selectionRange) { reason = "selection-range" }
        else { reason = nil }
        if let reason {
            // Reason code only; never the title, document or selection itself.
            AXAppWorker.focusLogger.info("メニュー文脈の再照合に失敗しました。理由コード: \(reason, privacy: .public)")
            throw TransomError.stale
        }
    }
    func prepareMenu(for target: WindowToken, headings requested: [MenuHeading],
                     permit: OperationPermit, completion: @escaping @MainActor (Result<PreparedMenu, Error>) -> Void) {
        submit({ worker in
            guard permit.isValid(), !requested.isEmpty else { throw TransomError.cancelled }
            let witness = try worker.witness(target)
            let session = AXMenuSession(target: target, witness: witness, permit: permit)
            let reader = AXMenuReader(worker: worker, session: session)
            let entries: [MenuEntry]
            do {
                entries = try reader.read(headings: requested)
            } catch is HeadingMismatch {
                worker.invalidateHeadings()
                throw TransomError.stale
            }
            try reader.checkActive()
            // Focus/document state may have changed while the level was being fetched.
            try worker.validateWitness(session)
            try reader.checkActive()
            reader.publishReferences()
            worker.menus[session.id] = session
            return PreparedMenu(sessionID: session.id, target: target, entries: entries,
                                truncated: reader.truncated)
        }, completion: completion)
    }
    func loadSubmenu(sessionID: UUID, submenuID: UUID,
                     completion: @escaping @MainActor (Result<[MenuEntry], Error>) -> Void) {
        submit({ worker in
            guard let session = worker.menus[sessionID],
                  let cursors = session.submenus[submenuID] else { throw TransomError.stale }
            guard session.permit.isValid() else { throw TransomError.cancelled }
            try worker.validateWitness(session)
            let reader = AXMenuReader(worker: worker, session: session)
            try reader.checkActive()
            let entries = try reader.read(cursors: cursors)
            try reader.checkActive()
            try worker.validateWitness(session)
            try reader.checkActive()
            reader.publishReferences()
            return entries
        }, completion: completion)
    }
    func discardMenu(_ id: UUID) {
        queue.async { self.menus.removeValue(forKey: id)?.permit.cancel() }
    }
    func execute(sessionID: UUID, commandID: UUID, completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        submit({ worker in
            guard let session = worker.menus[sessionID], session.permit.isValid(),
                  let command = session.commands[commandID] else { throw TransomError.stale }
            defer { worker.menus.removeValue(forKey: sessionID) }
            try worker.validateWitness(session)
            let budget = AXBudget(seconds: 1.4)
            guard let root = session.root,
                  let currentRoot = AX.element(try AX.value(worker.application, kAXMenuBarAttribute, budget: budget)),
                  CFEqual(root, currentRoot) else { throw TransomError.stale }
            let current = try resolveMenuPath(command.path, from: currentRoot, budget: budget) {
                guard worker.lifetime.isValid(), session.permit.isValid() else { throw TransomError.cancelled }
            }
            guard try AX.bool(current, kAXEnabledAttribute, budget: budget) == true,
                  try AX.actions(current, budget: budget).contains(kAXPressAction),
                  isExecutableLeaf(children: try AX.value(current, kAXChildrenAttribute, budget: budget),
                                   popup: try AX.value(current, "AXHasPopup", budget: budget)) else { throw TransomError.stale }
            try worker.validateWitness(session)
            // Last check immediately before dispatch. Cross-process UI actions cannot be atomic.
            guard worker.lifetime.isValid(), session.permit.commitOnce() else { throw TransomError.cancelled }
            AX.configure(current)
            let result = AXUIElementPerformAction(current, kAXPressAction as CFString)
            if result == .cannotComplete { throw TransomError.actionUncertain }
            guard result == .success else { throw TransomError.ax(result.rawValue) }
            // Success means the AX request was accepted, not that a save operation finished.
        }, completion: completion)
    }
}

private final class AXMenuReader {
    private struct Frame {
        var cursor: AXMenuCursor
        let children: [AXUIElement]

        var next: AXUIElement? {
            children.indices.contains(cursor.index) ? children[cursor.index] : nil
        }
        var remaining: AXMenuCursor? {
            guard let next else { return nil }
            var remainingCursor = cursor
            remainingCursor.expectedNext = next
            return remainingCursor
        }
    }

    private let worker: AXAppWorker
    private let session: AXMenuSession
    private let budget = AXBudget(seconds: 1.2)
    private var commands: [UUID: AXCommandReference] = [:]
    private var submenus: [UUID: [AXMenuCursor]] = [:]
    private(set) var truncated = false

    init(worker: AXAppWorker, session: AXMenuSession) {
        self.worker = worker
        self.session = session
    }

    func checkActive() throws {
        guard worker.lifetime.isValid(), session.permit.isValid() else { throw TransomError.cancelled }
    }

    func publishReferences() {
        session.commands.merge(commands) { _, new in new }
        session.submenus.merge(submenus) { _, new in new }
    }

    func read(headings: [MenuHeading]) throws -> [MenuEntry] {
        guard let root = AX.element(try AX.value(worker.application, kAXMenuBarAttribute, budget: budget)) else {
            throw TransomError.unavailable(NSLocalizedString("このアプリはメニュー情報を公開していません。", comment: "Error: app doesn't expose menu information"))
        }
        session.root = root
        let tops = try AX.menuChildren(root, budget: budget)
        let cursors = try headings.map { heading in
            try checkActive()
            guard tops.indices.contains(heading.index) else {
                AXAppWorker.focusLogger.info("メニュー見出しの照合に失敗しました。理由コード: heading-index")
                throw HeadingMismatch.index
            }
            let top = tops[heading.index]
            guard try AX.string(top, kAXTitleAttribute, budget: budget) == heading.title,
                  try AX.string(top, kAXRoleAttribute, budget: budget) == kAXMenuBarItemRole else {
                AXAppWorker.focusLogger.info("メニュー見出しの照合に失敗しました。理由コード: heading-signature")
                throw HeadingMismatch.signature
            }
            let step = AXPathStep(index: heading.index, element: top, role: kAXMenuBarItemRole, title: heading.title)
            return AXMenuCursor(path: [step])
        }
        if cursors.count == 1, let cursor = cursors.first, let top = cursor.path.last?.element {
            return try readPage([frame(for: cursor, parent: top)], root: root)
        }
        return zip(headings, cursors).map { heading, cursor in
            submenu(title: heading.title, cursors: [cursor])
        }
    }

    func read(cursors: [AXMenuCursor]) throws -> [MenuEntry] {
        guard let expectedRoot = session.root,
              let root = AX.element(try AX.value(worker.application, kAXMenuBarAttribute, budget: budget)),
              CFEqual(expectedRoot, root) else { throw TransomError.stale }
        let frames = try cursors.map { cursor in
            try checkActive()
            let parent = try resolveMenuPath(cursor.path, from: root, budget: budget, checkActive: checkActive)
            return try frame(for: cursor, parent: parent)
        }
        return try readPage(frames, root: root)
    }

    private func frame(for cursor: AXMenuCursor, parent: AXUIElement) throws -> Frame {
        try checkActive()
        let frame = Frame(cursor: cursor, children: try AX.menuChildren(parent, budget: budget))
        if let expected = cursor.expectedNext {
            guard let next = frame.next, CFEqual(expected, next) else { throw TransomError.stale }
        }
        return frame
    }

    private func readPage(_ initialFrames: [Frame], root: AXUIElement) throws -> [MenuEntry] {
        var frames = initialFrames
        var entries: [MenuEntry] = []
        var visited = 0
        while let current = frames.last {
            guard let element = current.next else {
                frames.removeLast()
                continue
            }
            try checkActive()
            if visited == 500 { return endPage(entries, frames: frames) }
            do {
                let fields = try AX.batch(element, attributes: [kAXRoleAttribute, kAXTitleAttribute,
                    kAXEnabledAttribute, kAXMenuItemMarkCharAttribute, kAXMenuItemCmdCharAttribute,
                    kAXMenuItemCmdModifiersAttribute, "AXHasPopup"], budget: budget)
                let step = AXPathStep(index: current.cursor.index, element: element,
                                      role: fields[kAXRoleAttribute] as? String ?? "",
                                      title: fields[kAXTitleAttribute] as? String ?? "")
                let path = current.cursor.path + [step]
                // Transparent AXMenu containers belong to this display level, but remain in AX paths.
                guard !CFEqual(root, element),
                      !current.cursor.path.contains(where: { CFEqual($0.element, element) }) else {
                    throw TransomError.stale
                }
                if step.role == kAXMenuRole {
                    guard current.cursor.containerDepth < 7 else { throw TransomError.stale }
                    let cursor = AXMenuCursor(path: path, containerDepth: current.cursor.containerDepth + 1)
                    let child = try frame(for: cursor, parent: element)
                    frames[frames.count - 1].cursor.index += 1
                    frames.append(child)
                } else {
                    entries.append(try entry(for: step, path: path, fields: fields))
                    frames[frames.count - 1].cursor.index += 1
                }
                visited += 1
            } catch TransomError.deadline {
                return endPage(entries, frames: frames)
            } catch TransomError.cancelled {
                throw TransomError.cancelled
            } catch {
                return failure(after: entries)
            }
        }
        if entries.isEmpty {
            return [.notice(NSLocalizedString("未展開または非対応のメニューです。元のMacメニューを使用してください。",
                                               comment: "Menu notice: unexpanded or unsupported menu"))]
        }
        return entries
    }

    private func endPage(_ entries: [MenuEntry], frames: [Frame]) -> [MenuEntry] {
        // Each continuation advances from a page that showed at least one new entry.
        guard !entries.isEmpty else { return failure(after: entries) }
        let more = submenu(title: NSLocalizedString("続きを表示", comment: "Submenu: show more menu items"),
                           cursors: frames.compactMap(\.remaining))
        return entries + [more]
    }

    private func failure(after entries: [MenuEntry]) -> [MenuEntry] {
        truncated = true
        return entries + [.notice(NSLocalizedString("メニューの取得に失敗しました。元のMacメニューを使用してください。",
                                                     comment: "Menu notice: failed to retrieve the menu"))]
    }

    private func submenu(title: String, enabled: Bool = true, mark: String = "", shortcut: String = "",
                         cursors: [AXMenuCursor]) -> MenuEntry {
        let id = UUID()
        submenus[id] = cursors
        return MenuEntry(title: title, enabled: enabled, mark: mark, shortcut: shortcut, submenuID: id)
    }

    private func entry(for step: AXPathStep, path: [AXPathStep], fields: [String: AnyObject]) throws -> MenuEntry {
        let title = step.title
        guard step.role == kAXMenuItemRole else {
            return .notice(title.isEmpty
                ? NSLocalizedString("非対応のメニュー部品", comment: "Menu notice: unsupported menu part") : title)
        }
        let enabled = (fields[kAXEnabledAttribute] as? NSNumber)?.boolValue ?? false
        let mark = fields[kAXMenuItemMarkCharAttribute] as? String ?? ""
        let char = fields[kAXMenuItemCmdCharAttribute] as? String ?? ""
        let modifiers = (fields[kAXMenuItemCmdModifiersAttribute] as? NSNumber)?.intValue ?? 0
        let shortcut = shortcutString(char: char, modifiers: modifiers)
        try checkActive()
        switch try hasSubmenu(step.element, popup: fields["AXHasPopup"]) {
        case true?:
            let title = title.isEmpty ? NSLocalizedString("メニュー", comment: "Fallback menu title") : title
            return submenu(title: title, enabled: enabled, mark: mark, shortcut: shortcut,
                           cursors: [AXMenuCursor(path: path)])
        case false?:
            if title.isEmpty && !enabled { return MenuEntry(title: "", isSeparator: true) }
            try checkActive()
            if enabled, !title.isEmpty, try AX.actions(step.element, budget: budget).contains(kAXPressAction) {
                let id = UUID()
                commands[id] = AXCommandReference(path: path)
                return MenuEntry(commandID: id, title: title, enabled: true, mark: mark, shortcut: shortcut)
            }
            return MenuEntry(title: title.isEmpty
                ? NSLocalizedString("名称なし（非対応）", comment: "Fallback title: unnamed, unsupported item") : title,
                             enabled: false, mark: mark, shortcut: shortcut)
        case nil:
            return .notice(title.isEmpty
                ? NSLocalizedString("未展開のメニュー", comment: "Fallback title: unexpanded menu") : title)
        }
    }

    private func hasSubmenu(_ element: AXUIElement, popup: AnyObject?) throws -> Bool? {
        switch AX.batchValue(popup) {
        case .value(let raw):
            guard let popup = raw as? NSNumber else { return nil }
            if popup.boolValue { return true }
        case .missing: break
        case .failure: return nil
        }
        do { return try AX.menuChildCount(element, budget: budget) > 0 }
        catch TransomError.deadline { throw TransomError.deadline }
        catch { return nil } // Unknown item state must never register a command.
    }
    private func shortcutString(char: String, modifiers: Int) -> String {
        guard !char.isEmpty else { return "" }
        // AXMenuItemModifiers: Shift=1, Option=2, Control=4, NoCommand=8.
        return (modifiers & 4 != 0 ? "⌃" : "") + (modifiers & 2 != 0 ? "⌥" : "") +
               (modifiers & 1 != 0 ? "⇧" : "") + (modifiers & 8 == 0 ? "⌘" : "") + char.uppercased()
    }
}
