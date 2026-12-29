import AppKit
import CoreGraphics

@MainActor final class NativeDragPreference: NSObject {
    private static let key = "useNativeWindowDrag"
    private let defaults: UserDefaults
    private let isSupported: () -> Bool
    private let hasPermission: () -> Bool
    private let explainPermission: () -> Bool
    private let requestPermission: () -> Bool
    private let openSettings: () -> Void

    lazy var menuItem: NSMenuItem = {
        let item = NSMenuItem(title: NSLocalizedString("Mac標準の方法でドラッグ（試験的）", comment: "Experimental native window drag"), action: #selector(toggle), keyEquivalent: "")
        item.target = self
        return item
    }()

    convenience init(isSupported: @escaping () -> Bool) {
        self.init(defaults: .standard, isSupported: isSupported,
                  hasPermission: { CGPreflightScreenCaptureAccess() },
                  explainPermission: Self.showPermissionExplanation,
                  requestPermission: { CGRequestScreenCaptureAccess() },
                  openSettings: Self.openScreenRecordingSettings)
    }

    init(defaults: UserDefaults, isSupported: @escaping () -> Bool,
         hasPermission: @escaping () -> Bool, explainPermission: @escaping () -> Bool,
         requestPermission: @escaping () -> Bool, openSettings: @escaping () -> Void) {
        self.defaults = defaults
        self.isSupported = isSupported
        self.hasPermission = hasPermission
        self.explainPermission = explainPermission
        self.requestPermission = requestPermission
        self.openSettings = openSettings
        super.init()
        // Pay the first permission query's setup cost before the first drag.
        // Never cache permission: both the menu and the actual handoff recheck it.
        if defaults.bool(forKey: Self.key) && isSupported() {
            _ = hasPermission()
        }
    }

    func isEnabledForDrag() -> Bool {
        guard defaults.bool(forKey: Self.key) else { return false }
        refresh()
        return menuItem.state == .on
    }

    func refresh() {
        let supported = isSupported()
        var enabled = defaults.bool(forKey: Self.key)
        if enabled && (!supported || !hasPermission()) {
            enabled = false
            defaults.set(false, forKey: Self.key)
        }
        menuItem.state = enabled ? .on : .off
        menuItem.isEnabled = supported
    }

    @objc private func toggle() {
        guard isSupported() else { refresh(); return }
        if defaults.bool(forKey: Self.key) {
            defaults.set(false, forKey: Self.key)
        } else if hasPermission() {
            defaults.set(true, forKey: Self.key)
        } else if explainPermission() {
            // A denied request can no longer show the system prompt; Settings lets the user change it.
            if requestPermission() {
                defaults.set(true, forKey: Self.key)
            } else {
                openSettings()
            }
        }
        refresh()
    }

    private static func showPermissionExplanation() -> Bool {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("画面収録の許可が必要です", comment: "Native drag permission title")
        alert.informativeText = NSLocalizedString("この機能には、macOSの「画面収録とシステムオーディオ録音」の許可が必要です。Transomは画面や音声を取得・保存しません。許可を変更した後は、Transomの再起動が必要になる場合があります。", comment: "Native drag permission explanation")
        alert.addButton(withTitle: NSLocalizedString("許可手順に進む", comment: "Continue to permission request"))
        alert.addButton(withTitle: NSLocalizedString("キャンセル", comment: "Cancel"))
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    private static func openScreenRecordingSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else { return }
        NSWorkspace.shared.open(url)
    }
}
