import AppKit
import ServiceManagement
import Testing
@testable import TransomApp

@Suite(.serialized) @MainActor struct SettingsPolicyTests {
    @Test func loginActionsReflectServiceStatus() {
        #expect(AppController.loginAction(.enabled) == .unregister)
        #expect(AppController.loginAction(.requiresApproval) == .approval)
        #expect(AppController.loginAction(.notRegistered) == .register)
        #expect(AppController.loginAction(.notFound) == .register)
    }

    @Test func contrastUsesRelativeLuminance() {
        let gray = NSColor(srgbRed: 136.0 / 255, green: 136.0 / 255, blue: 136.0 / 255, alpha: 1)
        #expect(HeaderView.readableTextColor(on: gray) == .black)
        #expect(HeaderView.readableTextColor(on: .black) == .white)
        #expect(HeaderView.readableTextColor(on: .white) == .black)
    }

    @Test func failedColorConversionIsNotAccepted() throws {
        struct ConversionFailure: Error {}
        let data = try NSKeyedArchiver.archivedData(withRootObject: NSColor.red, requiringSecureCoding: true)
        #expect(AppController.acceptedColorData(.success(data)) == data)
        #expect(AppController.acceptedColorData(.failure(ConversionFailure())) == nil)
        let name = "Transom.SettingsPolicyTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(data, forKey: "barBaseColor")
        let saved = try #require(defaults.data(forKey: "barBaseColor"))
        let decoded = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: saved)
        let restored = try #require(decoded)
        #expect(restored == NSColor.red)
    }
}
