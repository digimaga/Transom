import AppKit
import ApplicationServices
import Foundation
import TransomCore

enum ProcessInfo {
    static let processInfo = Clock()
    final class Clock {
        var offset: TimeInterval = 0
        var fixed: TimeInterval?
        var systemUptime: TimeInterval { (fixed ?? Foundation.ProcessInfo.processInfo.systemUptime) + offset }
    }
}

final class AXFixtureNode {
    let reference: AXUIElement
    var windowID: UInt32?
    var fields: [String: AnyObject] = [:]
    var children: [AXUIElement] = []
    var childListReads = 0
    var childCountReads = 0
    var batchReads = 0
    var actions: [String] = []
    var settable: Set<String> = []
    var failedAttributes: Set<String> = []
    var failBatch = false
    var batchOverrides: [String: AnyObject] = [:]
    var failingValues: Set<String> = []
    var actionCount = 0

    init(reference: AXUIElement, windowID: UInt32? = nil) {
        self.reference = reference
        self.windowID = windowID
    }
}

enum AXFixture {
    static let pid: Int32 = 981234
    static var nextPID: Int32 = pid + 1
    static var nodes: [AXFixtureNode] = []
    static var frontmostPID: Int32? = pid
    static var focusedPIDThrows = false
    static var workspacePID: Int32? = pid
    static var focusOnMain = false
    static var failWriteAt: Int?
    static var frameReads = 0
    static var failFrameAt: Int?
    static var serverFrame: Rect?
    static var describeHook: (() -> Void)?
    static var reads: [String] = []
    static var writes: [String] = []
    static var readHook: ((String) -> Void)?
    static var actionResult: AXError = .success
    static var listFails = false
    static var frameValue = Rect(x: 100, y: 100, width: 400, height: 300)
    static var acceptedFrame: Rect?
    static var acceptedAfterWrite: Int?
    static var serverPID: Int32 = pid
    static var describedIDs: [[UInt32]] = []
    static var flushCount = 0

    static func reset() {
        ProcessInfo.processInfo.offset = 0
        ProcessInfo.processInfo.fixed = nil
        nextPID = pid + 1
        nodes = []
        frontmostPID = pid
        focusedPIDThrows = false
        workspacePID = pid
        focusOnMain = false
        failWriteAt = nil
        frameReads = 0
        failFrameAt = nil
        serverFrame = nil
        describeHook = nil
        reads = []
        writes = []
        readHook = nil
        actionResult = .success
        listFails = false
        frameValue = Rect(x: 100, y: 100, width: 400, height: 300)
        acceptedFrame = nil
        acceptedAfterWrite = nil
        serverPID = pid
        describedIDs = []
        flushCount = 0
    }
    static func make(windowID: UInt32? = nil) -> AXFixtureNode {
        let result = AXFixtureNode(reference: AXUIElementCreateApplication(nextPID), windowID: windowID)
        nextPID += 1
        nodes.append(result)
        return result
    }
    static func application() -> AXFixtureNode {
        let result = AXFixtureNode(reference: AXUIElementCreateApplication(pid))
        nodes.append(result)
        return result
    }
    static func node(_ reference: AXUIElement) -> AXFixtureNode {
        guard let result = nodes.first(where: { CFEqual($0.reference, reference) }) else {
            fatalError("Unknown fixture AX reference")
        }
        return result
    }
    static func read(_ key: String) {
        reads.append(key)
        readHook?(key)
    }
    static func performAction(_ element: AXUIElement, _ action: CFString) -> AXError {
        node(element).actionCount += 1
        writes.append("action:\(node(element).windowID.map(String.init) ?? "node"):\(action)")
        return actionResult
    }
    static func forbiddenObserverCall(_ observer: AXObserver, _ element: AXUIElement,
                                      _ name: CFString, _ context: UnsafeMutableRawPointer? = nil) -> AXError {
        fatalError("Observer IPC is outside fixture scope")
    }
    static func acceptFrameIfConfigured() {
        let frameWrites = writes.filter { $0 == "position" || $0 == "size" }.count
        if let acceptedAfterWrite, frameWrites == acceptedAfterWrite,
           let acceptedFrame { frameValue = acceptedFrame }
    }
}

enum AX {
    static func configure(_ element: AXUIElement) {}
    static func windowID(_ element: AXUIElement) throws -> UInt32 {
        AXFixture.read("windowID")
        guard let windowID = AXFixture.node(element).windowID else { throw TransomError.stale }
        return windowID
    }
    static func value(_ element: AXUIElement, _ name: String, budget: AXBudget? = nil) throws -> CFTypeRef? {
        try budget?.check()
        AXFixture.read("value:\(name)")
        if AXFixture.node(element).failedAttributes.contains(name) { throw TransomError.ax(AXError.cannotComplete.rawValue) }
        if name == kAXWindowsAttribute && AXFixture.listFails { throw TransomError.ax(AXError.cannotComplete.rawValue) }
        let node = AXFixture.node(element)
        if node.failingValues.contains(name) { throw TransomError.ax(AXError.cannotComplete.rawValue) }
        if name == kAXChildrenAttribute {
            node.childListReads += 1
            return node.fields[name] ?? (node.children as NSArray)
        }
        return node.fields[name]
    }
    static func element(_ value: CFTypeRef?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXUIElement.self)
    }
    static func elements(_ value: CFTypeRef?) -> [AXUIElement] {
        guard let value, CFGetTypeID(value) == CFArrayGetTypeID() else { return [] }
        return (value as? [AXUIElement]) ?? []
    }
    static func point(_ value: AnyObject?) -> CGPoint? {
        (value as? NSValue)?.pointValue
    }
    static func size(_ value: AnyObject?) -> CGSize? {
        (value as? NSValue)?.sizeValue
    }
    static func batch(_ element: AXUIElement, attributes: [String], budget: AXBudget) throws -> [String: AnyObject] {
        try budget.check()
        AXFixture.read("batch")
        let target = AXFixture.node(element)
        target.batchReads += 1
        if target.failBatch { throw TransomError.ax(AXError.cannotComplete.rawValue) }
        func errorValue(_ error: AXError) -> AnyObject {
            var error = error
            return AXValueCreate(.axError, &error)!
        }
        var fields: [String: AnyObject] = [:]
        for name in attributes {
            if name == kAXChildrenAttribute { target.childListReads += 1 }
            if let override = target.batchOverrides[name] { fields[name] = override }
            else if target.failingValues.contains(name) { fields[name] = errorValue(.cannotComplete) }
            else if name == kAXChildrenAttribute { fields[name] = target.children as NSArray }
            else { fields[name] = target.fields[name] ?? errorValue(.attributeUnsupported) }
        }
        return fields
    }
    static func menuChildCount(_ element: AXUIElement, budget: AXBudget) throws -> Int {
        try budget.check()
        AXFixture.read("menuChildCount")
        let node = AXFixture.node(element)
        node.childCountReads += 1
        if node.failingValues.contains(kAXChildrenAttribute) {
            throw TransomError.ax(AXError.cannotComplete.rawValue)
        }
        if let raw = node.fields[kAXChildrenAttribute] {
            guard let array = raw as? [AnyObject] else { throw TransomError.ax(AXError.illegalArgument.rawValue) }
            return array.count
        }
        return node.children.count
    }
    static func focusedPID() throws -> Int32? {
        AXFixture.read("focusedPID")
        if AXFixture.focusedPIDThrows { throw TransomError.ax(AXError.cannotComplete.rawValue) }
        return AXFixture.frontmostPID
    }
    static func string(_ element: AXUIElement, _ name: String, budget: AXBudget? = nil) throws -> String? {
        try budget?.check()
        AXFixture.read("string:\(name)")
        if AXFixture.node(element).failedAttributes.contains(name) { throw TransomError.ax(AXError.cannotComplete.rawValue) }
        return AXFixture.node(element).fields[name] as? String
    }
    static func bool(_ element: AXUIElement, _ name: String, budget: AXBudget? = nil) throws -> Bool? {
        try budget?.check()
        AXFixture.read("bool:\(name)")
        return (AXFixture.node(element).fields[name] as? NSNumber)?.boolValue
    }
    static func settable(_ element: AXUIElement, _ name: String) -> Bool {
        AXFixture.read("settable:\(name)")
        return AXFixture.node(element).settable.contains(name)
    }
    static func set(_ element: AXUIElement, _ name: String, _ value: CFTypeRef) throws {
        AXFixture.writes.append("set:\(name)")
        if name == kAXMainAttribute && AXFixture.focusOnMain {
            AXFixture.nodes.first(where: { CFEqual($0.reference, AXUIElementCreateApplication(AXFixture.pid)) })?.fields[kAXFocusedWindowAttribute] = element
        }
    }
    static func setPosition(_ element: AXUIElement, _ point: Point) throws {
        AXFixture.writes.append("position")
        if AXFixture.failWriteAt == AXFixture.writes.filter({ $0 == "position" || $0 == "size" }).count { throw TransomError.ax(AXError.failure.rawValue) }
        AXFixture.frameValue.x = point.x
        AXFixture.frameValue.y = point.y
        AXFixture.acceptFrameIfConfigured()
    }
    static func setSize(_ element: AXUIElement, _ rect: Rect) throws {
        AXFixture.writes.append("size")
        if AXFixture.failWriteAt == AXFixture.writes.filter({ $0 == "position" || $0 == "size" }).count { throw TransomError.ax(AXError.failure.rawValue) }
        AXFixture.frameValue.width = rect.width
        AXFixture.frameValue.height = rect.height
        AXFixture.acceptFrameIfConfigured()
    }
    static func frame(_ element: AXUIElement) throws -> Rect {
        AXFixture.read("frame")
        AXFixture.frameReads += 1
        if AXFixture.failFrameAt == AXFixture.frameReads { throw TransomError.ax(AXError.failure.rawValue) }
        return AXFixture.frameValue
    }
    static func actions(_ element: AXUIElement, budget: AXBudget? = nil) throws -> [String] {
        try budget?.check()
        AXFixture.read("actions")
        return AXFixture.node(element).actions
    }
    static func children(_ element: AXUIElement, budget: AXBudget? = nil) throws -> [AXUIElement] {
        try budget?.check()
        AXFixture.read("children")
        if AXFixture.node(element).failedAttributes.contains(kAXChildrenAttribute) { throw TransomError.ax(AXError.cannotComplete.rawValue) }
        return AXFixture.node(element).children
    }
    static func equal(_ first: CFTypeRef?, _ second: CFTypeRef?) -> Bool {
        switch (first, second) {
        case (nil, nil): return true
        case let (first?, second?): return CFEqual(first, second)
        default: return false
        }
    }
}

enum WindowServer {
    struct Description { let pid: Int32; let frame: Rect }
    static func flushPendingTransaction() { AXFixture.flushCount += 1 }
    static func describe(_ ids: [UInt32]) -> [Description] {
        AXFixture.describedIDs.append(ids)
        AXFixture.describeHook?()
        guard ids.contains(777) else { return [] }
        return [Description(pid: AXFixture.serverPID, frame: AXFixture.serverFrame ?? AXFixture.frameValue)]
    }
}

struct FixtureFrontmostApplication { let processIdentifier: Int32 }
struct NSWorkspace {
    static let shared = NSWorkspace()
    var frontmostApplication: FixtureFrontmostApplication? { AXFixture.workspacePID.map { FixtureFrontmostApplication(processIdentifier: $0) } }
}
