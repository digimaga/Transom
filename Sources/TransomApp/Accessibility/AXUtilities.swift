import Foundation
import ApplicationServices
import TransomBridge
import TransomCore

final class AXBudget {
    let deadline: TimeInterval
    init(seconds: TimeInterval) { deadline = ProcessInfo.processInfo.systemUptime + seconds }
    func check() throws {
        if ProcessInfo.processInfo.systemUptime >= deadline { throw TransomError.deadline }
    }
}

enum SheetPresence {
    case present, absent, unknown
}

enum AX {
    enum BatchValue {
        case value(AnyObject), missing, failure
    }
    static func batchValue(_ raw: AnyObject?) -> BatchValue {
        guard let raw, CFGetTypeID(raw) != CFNullGetTypeID() else { return .missing }
        guard CFGetTypeID(raw) == AXValueGetTypeID() else { return .value(raw) }
        let value = unsafeBitCast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .axError else { return .value(raw) }
        var error = AXError.success
        guard AXValueGetValue(value, .axError, &error) else { return .failure }
        return error == .attributeUnsupported || error == .noValue ? .missing : .failure
    }
    static let timeout: Float = 0.16
    static func configure(_ element: AXUIElement) { AXUIElementSetMessagingTimeout(element, timeout) }

    static func value(_ element: AXUIElement, _ name: String, budget: AXBudget? = nil) throws -> CFTypeRef? {
        try budget?.check()
        configure(element)
        var result: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &result)
        switch error {
        case .success: return result
        case .attributeUnsupported, .noValue: return nil
        default: throw TransomError.ax(error.rawValue)
        }
    }
    static func string(_ element: AXUIElement, _ name: String, budget: AXBudget? = nil) throws -> String? {
        try value(element, name, budget: budget) as? String
    }
    static func bool(_ element: AXUIElement, _ name: String, budget: AXBudget? = nil) throws -> Bool? {
        (try value(element, name, budget: budget) as? NSNumber)?.boolValue
    }
    static func element(_ value: CFTypeRef?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXUIElement.self)
    }
    static func elements(_ value: CFTypeRef?) -> [AXUIElement] {
        guard let array = value as? [AnyObject] else { return [] }
        return array.compactMap { element($0) }
    }
    static func children(_ element: AXUIElement, budget: AXBudget? = nil) throws -> [AXUIElement] {
        elements(try value(element, kAXChildrenAttribute, budget: budget))
    }
    /// Menu paths use the actual AXChildren indices. A malformed child must not shift them.
    static func menuChildren(_ parent: AXUIElement, budget: AXBudget) throws -> [AXUIElement] {
        guard let raw = try value(parent, kAXChildrenAttribute, budget: budget) else { return [] }
        guard let values = raw as? [AnyObject] else { throw TransomError.stale }
        let children = values.compactMap { element($0) }
        guard children.count == values.count else { throw TransomError.stale }
        return children
    }
    /// A closed menu item's child count can classify it without fetching its children.
    static func menuChildCount(_ element: AXUIElement, budget: AXBudget) throws -> Int {
        try budget.check()
        configure(element)
        var count = 0
        let error = AXUIElementGetAttributeValueCount(element, kAXChildrenAttribute as CFString, &count)
        switch error {
        case .success: return count
        case .attributeUnsupported, .noValue: return 0
        default: throw TransomError.ax(error.rawValue)
        }
    }
    /// NSAlert sheets may appear only as AXSheet children, not in AXSheets.
    static func hasSheet(_ window: AXUIElement, budget: AXBudget) -> SheetPresence {
        do {
            if !elements(try value(window, "AXSheets", budget: budget)).isEmpty { return .present }
            for child in try children(window, budget: budget) {
                if try string(child, kAXRoleAttribute, budget: budget) == "AXSheet" { return .present }
            }
            try budget.check()
            return .absent
        } catch {
            return .unknown
        }
    }
    static func windowID(_ element: AXUIElement) throws -> UInt32 {
        configure(element)
        var id: UInt32 = 0
        let error = WBCopyAXWindowID(element, &id)
        guard error == .success, id != 0 else {
            throw TransomError.unavailable(NSLocalizedString("正確なウィンドウIDを取得できません。", comment: "Error: failed to get the exact window ID"))
        }
        return id
    }
    static func point(_ value: CFTypeRef?) -> CGPoint? {
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        let axValue = unsafeBitCast(value, to: AXValue.self)
        var point = CGPoint.zero
        guard AXValueGetType(axValue) == .cgPoint, AXValueGetValue(axValue, .cgPoint, &point) else { return nil }
        return point
    }
    static func size(_ value: CFTypeRef?) -> CGSize? {
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        let axValue = unsafeBitCast(value, to: AXValue.self)
        var size = CGSize.zero
        guard AXValueGetType(axValue) == .cgSize, AXValueGetValue(axValue, .cgSize, &size) else { return nil }
        return size
    }
    static func frame(_ element: AXUIElement) throws -> Rect {
        guard let p = point(try value(element, kAXPositionAttribute)),
              let s = size(try value(element, kAXSizeAttribute)) else { throw TransomError.stale }
        return Rect(x: Double(p.x), y: Double(p.y), width: Double(s.width), height: Double(s.height))
    }
    static func settable(_ element: AXUIElement, _ name: String) -> Bool {
        configure(element)
        var flag: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(element, name as CFString, &flag) == .success && flag.boolValue
    }
    static func set(_ element: AXUIElement, _ name: String, _ value: CFTypeRef) throws {
        configure(element)
        let error = AXUIElementSetAttributeValue(element, name as CFString, value)
        guard error == .success else { throw TransomError.ax(error.rawValue) }
    }
    static func setPosition(_ element: AXUIElement, _ p: Point) throws {
        var p = CGPoint(x: p.x, y: p.y)
        guard let value = AXValueCreate(.cgPoint, &p) else { throw TransomError.stale }
        try set(element, kAXPositionAttribute, value)
    }
    static func setSize(_ element: AXUIElement, _ rect: Rect) throws {
        var size = CGSize(width: rect.width, height: rect.height)
        guard let value = AXValueCreate(.cgSize, &size) else { throw TransomError.stale }
        try set(element, kAXSizeAttribute, value)
    }
    static func actions(_ element: AXUIElement, budget: AXBudget? = nil) throws -> [String] {
        try budget?.check()
        configure(element)
        var raw: CFArray?
        let error = AXUIElementCopyActionNames(element, &raw)
        guard error == .success else { throw TransomError.ax(error.rawValue) }
        return raw as? [String] ?? []
    }
    static func equal(_ a: CFTypeRef?, _ b: CFTypeRef?) -> Bool {
        switch (a, b) {
        case (nil, nil): return true
        case (let a?, let b?): return CFEqual(a, b)
        default: return false
        }
    }
    static func focusedPID() throws -> Int32? {
        let system = AXUIElementCreateSystemWide()
        guard let application = element(try value(system, kAXFocusedApplicationAttribute)) else { return nil }
        var pid: pid_t = 0
        guard AXUIElementGetPid(application, &pid) == .success else { return nil }
        return pid
    }
    static func batch(_ element: AXUIElement, attributes: [String], budget: AXBudget) throws -> [String: AnyObject] {
        try budget.check()
        configure(element)
        var raw: CFArray?
        let error = AXUIElementCopyMultipleAttributeValues(element, attributes as CFArray, [], &raw)
        guard error == .success, let values = raw as? [AnyObject], values.count == attributes.count else {
            throw TransomError.ax(error.rawValue)
        }
        return Dictionary(uniqueKeysWithValues: zip(attributes, values))
    }
}
