import AppKit
import Testing
@testable import TransomApp

@Suite(.serialized) @MainActor struct NativeDragPreferenceTests {
    @Test func startupPreflightDoesNotChangeSettingAndDragRechecksPermission() throws {
        let name = "Transom.NativeDragPreferenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(true, forKey: "useNativeWindowDrag")
        var permitted = true
        var checks = 0
        let preference = NativeDragPreference(defaults: defaults, isSupported: { true },
            hasPermission: { checks += 1; return permitted },
            explainPermission: { Issue.record("Unexpected explanation"); return false },
            requestPermission: { Issue.record("Unexpected request"); return false },
            openSettings: { Issue.record("Unexpected Settings") })
        #expect(checks == 1)
        #expect(defaults.bool(forKey: "useNativeWindowDrag"))
        permitted = false
        #expect(!preference.isEnabledForDrag())
        #expect(checks == 2)
        #expect(!defaults.bool(forKey: "useNativeWindowDrag"))
    }

    @Test func startupWithDeniedPermissionOrUnsupportedEnvironmentDoesNotChangeSetting() throws {
        let name = "Transom.NativeDragPreferenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(true, forKey: "useNativeWindowDrag")
        var checks = 0
        var supported = false
        func makePreference() -> NativeDragPreference {
            NativeDragPreference(defaults: defaults, isSupported: { supported },
                hasPermission: { checks += 1; return false },
                explainPermission: { Issue.record("Unexpected explanation"); return false },
                requestPermission: { Issue.record("Unexpected request"); return false },
                openSettings: { Issue.record("Unexpected Settings") })
        }
        _ = makePreference()
        #expect(checks == 0)
        #expect(defaults.bool(forKey: "useNativeWindowDrag"))
        supported = true
        let preference = makePreference()
        #expect(checks == 1)
        #expect(defaults.bool(forKey: "useNativeWindowDrag"))
        preference.refresh()
        #expect(checks == 2)
        #expect(!defaults.bool(forKey: "useNativeWindowDrag"))
    }

    @Test func offAndUnsupportedNeverCheckPermission() throws {
        let name = "Transom.NativeDragPreferenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var checks = 0
        var supported = true
        var supportChecks = 0
        let preference = NativeDragPreference(defaults: defaults, isSupported: { supportChecks += 1; return supported },
            hasPermission: { checks += 1; return true }, explainPermission: { false },
            requestPermission: { Issue.record("Unexpected request"); return false }, openSettings: { Issue.record("Unexpected Settings") })
        #expect(!preference.isEnabledForDrag())
        #expect(supportChecks == 0)
        preference.refresh()
        #expect(supportChecks == 1)
        #expect(preference.menuItem.state == .off)
        #expect(checks == 0)
        defaults.set(true, forKey: "useNativeWindowDrag")
        supported = false
        preference.refresh()
        #expect(preference.menuItem.state == .off)
        #expect(!preference.menuItem.isEnabled)
        #expect(!defaults.bool(forKey: "useNativeWindowDrag"))
        #expect(checks == 0)
    }

    @Test func cancelAndDeniedStayOff() throws {
        let name = "Transom.NativeDragPreferenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var consent = false
        var requests = 0
        var settings = 0
        let preference = NativeDragPreference(defaults: defaults, isSupported: { true },
            hasPermission: { false }, explainPermission: { consent },
            requestPermission: { requests += 1; return false }, openSettings: { settings += 1 })
        let item = preference.menuItem
        _ = item.target?.perform(item.action, with: item)
        #expect(requests == 0 && settings == 0)
        #expect(!preference.isEnabledForDrag())
        consent = true
        _ = item.target?.perform(item.action, with: item)
        #expect(requests == 1 && settings == 1)
        #expect(!defaults.bool(forKey: "useNativeWindowDrag"))
        preference.refresh()
        #expect(requests == 1 && settings == 1)
    }

    @Test func enabledSettingSurvivesRestartOnlyWithPermission() throws {
        let name = "Transom.NativeDragPreferenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var permitted = true
        func makePreference() -> NativeDragPreference {
            NativeDragPreference(defaults: defaults, isSupported: { true }, hasPermission: { permitted },
                explainPermission: { Issue.record("Unexpected explanation"); return false },
                requestPermission: { Issue.record("Unexpected request"); return false },
                openSettings: { Issue.record("Unexpected Settings") })
        }
        let first = makePreference()
        let item = first.menuItem
        _ = item.target?.perform(item.action, with: item)
        #expect(first.isEnabledForDrag())
        let restarted = makePreference()
        #expect(restarted.isEnabledForDrag())
        let restartedItem = restarted.menuItem
        _ = restartedItem.target?.perform(restartedItem.action, with: restartedItem)
        #expect(!restarted.isEnabledForDrag())
        _ = restartedItem.target?.perform(restartedItem.action, with: restartedItem)
        #expect(restarted.isEnabledForDrag())
        permitted = false
        #expect(!restarted.isEnabledForDrag())
        #expect(!defaults.bool(forKey: "useNativeWindowDrag"))
        permitted = true
        #expect(!makePreference().isEnabledForDrag())
    }
}
