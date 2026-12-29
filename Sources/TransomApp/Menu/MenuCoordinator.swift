import AppKit
import TransomCore

/// Native popup menus provide tracking, Escape, keyboard navigation and accessibility.
/// This does not assume NSMenu is focus-safe: all AX context is revalidated AFTER dismissal.
@MainActor
final class MenuCoordinator {
    var workerFor: ((WindowToken) -> AXAppWorker?)?
    var isTargetValid: ((WindowToken) -> Bool)?
    var onStatus: ((String) -> Void)?
    private(set) var target: WindowToken?
    private var permit: OperationPermit?
    private var activeMenu: NSMenu?
    private var requestID = UUID()

    func cancel() {
        requestID = UUID()
        permit?.cancel()
        let menu = activeMenu
        activeMenu = nil
        permit = nil
        target = nil
        menu?.cancelTrackingWithoutAnimation()
    }
    func cancel(ifTarget token: WindowToken) { if target == token { cancel() } }
    func releaseIfExpired() {
        guard activeMenu != nil, permit?.isValid() == false else { return }
        cancel()
    }

    func request(target: WindowToken, headings: [MenuHeading], panel: HeaderPanel, anchor: NSPoint) {
        cancel()
        guard let worker = workerFor?(target), isTargetValid?(target) == true else { return }
        let request = UUID()
        requestID = request
        self.target = target
        let permit = OperationPermit(lifetime: 45)
        self.permit = permit
        let originalFrame = panel.frame
        guard let app = NSRunningApplication(processIdentifier: target.pid), !app.isTerminated else {
            onStatus?(NSLocalizedString("対象アプリをアクティブにできませんでした。", comment: "Status: failed to activate the target app"))
            cancel()
            return
        }
        // Best effort only: cooperative activation may refuse this from a non-active accessory app.
        // The AX frontmost/raise path in focus() and its strict validateFocus decide the outcome.
        _ = app.activate()
        worker.focus(target, permit: permit) { [weak self, weak panel] focusResult in
            guard let self, let panel, self.requestID == request, permit.isValid() else { return }
            guard case .success = focusResult else { self.fail(focusResult); return }
            worker.prepareMenu(for: target, headings: headings, permit: permit) { [weak self, weak panel] result in
                guard let self, let panel, self.requestID == request, permit.isValid() else {
                    if case .success(let model) = result { worker.discardMenu(model.sessionID) }
                    return
                }
                guard case .success(let model) = result else { self.fail(result); return }
                guard self.isTargetCurrent(target, permit: permit),
                      Rect(panel.frame).approximatelyEquals(Rect(originalFrame), tolerance: 1) else {
                    worker.discardMenu(model.sessionID)
                    self.cancel()
                    return
                }
                let presentation = MenuPresentation(worker: worker, sessionID: model.sessionID) { [weak self] in
                    guard let self, self.requestID == request, self.activeMenu != nil else { return false }
                    return self.isTargetCurrent(target, permit: permit)
                }
                let menu = presentation.makeMenu(model.entries)
                self.activeMenu = menu
                // The panel remains non-key and this app is never explicitly activated here.
                // A view-bound popup joins the header's ordering group. Reordering that header
                // behind the target can then put the lower menu rows behind the target too.
                // Screen coordinates keep the native menu independent of the non-key header.
                let screenAnchor = panel.convertPoint(toScreen: panel.headerView.convert(anchor, to: nil))
                let didSelect = menu.popUp(positioning: nil, at: screenAnchor, in: nil)
                // The tracking loop can start another request. Finish only this request's session;
                // its successor owns activeMenu, target and permit now.
                guard self.requestID == request else {
                    worker.discardMenu(model.sessionID)
                    return
                }
                self.activeMenu = nil
                guard didSelect, self.isTargetCurrent(target, permit: permit),
                      let command = presentation.commandID else {
                    worker.discardMenu(model.sessionID)
                    self.cancel()
                    return
                }
                worker.execute(sessionID: model.sessionID, commandID: command) { [weak self] result in
                    guard let self, self.requestID == request else { return }
                    if case .failure(let error) = result { self.onStatus?(error.localizedDescription) }
                    else { self.onStatus?(NSLocalizedString("元アプリへ実行要求を送りました。", comment: "Status: sent the action to the original app")) }
                    if self.requestID == request { self.cancel() }
                }
            }
        }
    }

    private func isTargetCurrent(_ target: WindowToken, permit: OperationPermit) -> Bool {
        permit.isValid() && isTargetValid?(target) == true &&
            NSWorkspace.shared.frontmostApplication?.processIdentifier == target.pid
    }

    private func fail<T>(_ result: Result<T, Error>) {
        if case .failure(let error) = result { onStatus?(error.localizedDescription) }
        cancel()
    }
}

/// Holds the command target and submenu state for one native popup.
@MainActor
private final class MenuPresentation: NSObject, NSMenuDelegate {
    private final class Submenu {
        enum Contents { case waiting, loading, ready([MenuEntry]), displayed, failed }
        let id: UUID
        var isOpen = false
        var contents = Contents.waiting
        init(id: UUID) { self.id = id }
    }

    private static let loading = NSLocalizedString("読み込み中…", comment: "Menu: loading submenu items")
    private static let failed = NSLocalizedString("メニューを読み込めませんでした。", comment: "Menu: submenu load failed")
    private static let empty = NSLocalizedString("項目がありません。", comment: "Menu: submenu has no items")

    private let worker: AXAppWorker
    private let sessionID: UUID
    private let isCurrent: () -> Bool
    private var submenus: [ObjectIdentifier: Submenu] = [:]
    private(set) var commandID: UUID?

    init(worker: AXAppWorker, sessionID: UUID, isCurrent: @escaping () -> Bool) {
        self.worker = worker
        self.sessionID = sessionID
        self.isCurrent = isCurrent
    }

    @objc private func choose(_ sender: NSMenuItem) {
        guard sender.isEnabled, sender.menu != nil, isCurrent() else { return }
        commandID = sender.representedObject as? UUID
    }

    func makeMenu(_ entries: [MenuEntry]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.font = .systemFont(ofSize: 13)
        addItems(entries, to: menu)
        return menu
    }

    private func addItems(_ entries: [MenuEntry], to menu: NSMenu) {
        for entry in entries {
            if entry.isSeparator { menu.addItem(.separator()); continue }
            let title = entry.title + (entry.shortcut.isEmpty ? "" : "    \(entry.shortcut)")
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.isEnabled = entry.enabled
            if !entry.mark.isEmpty { item.state = ["-", "–", "−"].contains(entry.mark) ? .mixed : .on }
            if let id = entry.submenuID {
                if entry.enabled {
                    let submenu = makeMenu([.notice(Self.loading)])
                    submenus[ObjectIdentifier(submenu)] = Submenu(id: id)
                    submenu.delegate = self
                    item.submenu = submenu
                }
            } else if !entry.children.isEmpty {
                item.submenu = makeMenu(entry.children)
            } else if let id = entry.commandID, entry.enabled {
                item.target = self
                item.action = #selector(choose(_:))
                item.representedObject = id
            }
            // Never bind the source shortcut to Transom's own responder chain.
            menu.addItem(item)
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard isCurrent(), let submenu = submenus[ObjectIdentifier(menu)] else { return }
        switch submenu.contents {
        case .ready(let entries):
            submenu.contents = .displayed
            replaceItems(in: menu, with: entries.isEmpty ? [.notice(Self.empty)] : entries)
        case .failed where !submenu.isOpen:
            submenu.contents = .waiting
            menu.items.first?.title = Self.loading
        case .loading:
            menu.items.first?.title = Self.loading
        default:
            break
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard isCurrent(), let submenu = submenus[ObjectIdentifier(menu)], !submenu.isOpen else { return }
        submenu.isOpen = true
        // AppKit can call menuNeedsUpdate during key-equivalent matching. Only an actual
        // opening starts an AX read. The worker delivers the result on a later run-loop turn.
        switch submenu.contents {
        case .waiting, .failed: break
        default: return
        }
        submenu.contents = .loading
        worker.loadSubmenu(sessionID: sessionID, submenuID: submenu.id) { [weak self, weak menu] result in
            guard let self, let menu, self.isCurrent() else { return }
            self.didLoad(result, for: submenu, in: menu)
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        submenus[ObjectIdentifier(menu)]?.isOpen = false
    }

    private func didLoad(_ result: Result<[MenuEntry], Error>, for submenu: Submenu, in menu: NSMenu) {
        switch result {
        case .success(let entries):
            submenu.contents = .ready(entries)
            guard submenu.isOpen else { return }
            menuNeedsUpdate(menu)
        case .failure:
            submenu.contents = submenu.isOpen ? .failed : .waiting
            guard submenu.isOpen else { return }
            menu.items.first?.title = Self.failed
        }
        menu.update()
    }

    private func replaceItems(in menu: NSMenu, with entries: [MenuEntry]) {
        menu.removeAllItems()
        addItems(entries, to: menu)
    }
}
