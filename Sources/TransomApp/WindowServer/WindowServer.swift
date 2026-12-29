import AppKit
import CoreGraphics
import OSLog
import QuartzCore
import TransomBridge
import TransomCore

struct ServerWindow {
    let id: UInt32
    let pid: Int32
    let layer: Int
    let alpha: Double
    let frame: Rect

    init(id: UInt32, pid: Int32, layer: Int, alpha: Double, frame: Rect) {
        self.id = id; self.pid = pid; self.layer = layer; self.alpha = alpha; self.frame = frame
    }
    /// One row of a CGWindowList description. Only metadata keys are read: never kCGWindowName.
    init?(row: [String: Any]) {
        guard let id = row[kCGWindowNumber as String] as? NSNumber,
              let pid = row[kCGWindowOwnerPID as String] as? NSNumber,
              let layer = row[kCGWindowLayer as String] as? NSNumber,
              let bounds = row[kCGWindowBounds as String] as? [String: Any],
              let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary),
              let number = UInt32(exactly: id.uint64Value) else { return nil }
        self.id = number
        self.pid = pid.int32Value
        self.layer = layer.intValue
        self.alpha = (row[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
        self.frame = Rect(frame)
    }
}
struct ServerSnapshot {
    let windows: [ServerWindow] // ordered front-to-back, including our own transparent probe panels
    let readAt: TimeInterval
    let byID: [UInt32: ServerWindow]
    let ordering: [OrderedWindow]

    init(windows: [ServerWindow], readAt: TimeInterval) {
        self.windows = windows
        self.readAt = readAt
        self.byID = Dictionary(windows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.ordering = windows.map { OrderedWindow(id: $0.id, pid: $0.pid, frame: $0.frame) }
    }
}

/// Reads metadata only: never requests pixels, kCGWindowName, or Screen Recording.
///
/// Every CGWindowList query first synchronizes with this connection's last CoreAnimation/SkyLight
/// transaction (the previous header move or re-order), holding the connection lock while it waits. Run
/// from a background queue, that wait and the main thread's next commit (which needs the same lock) block
/// each other until a 0.5 s timeout: observed on macOS 26.6 as a header and its window freezing for half a
/// second at the end of a drag. So the reads are done on the main thread, right after flushing the pending
/// transaction, where the synchronization is immediate. A full read costs about a millisecond.
@MainActor
final class WindowServer {
    let privateOrdering = WBHasRelativeOrdering()
    let exactIdentity = WBHasAXWindowID()
    /// Diagnostics only (no window content): last private-path step code, its raw CGError, and failure count.
    private(set) var lastPrivateOrderCode: Int32 = 0
    private(set) var lastPrivateCGError: Int32 = 0
    private(set) var privateOrderFailures = 0
    /// Kept for the status report only: the private path is no longer called (see `order(_:behind:)`).
    private(set) var privateOrderingDisabled = false
    private static let logger = Logger(subsystem: "dev.local.Transom", category: "metadata")

    /// Front-to-back on-screen windows. `own`: this process's window numbers (the header panels) and pid.
    /// They keep their place in the ordering but are not described: their frames are known locally.
    func read(own: (pid: Int32, windows: Set<UInt32>)) -> ServerSnapshot? {
        read(own: own, requiringOrderOf: nil)
    }

    private func read(own: (pid: Int32, windows: Set<UInt32>),
                      requiringOrderOf pair: (target: UInt32, panel: UInt32)?) -> ServerSnapshot? {
        precondition(Thread.isMainThread)
        let started = ProcessInfo.processInfo.systemUptime
        WindowServer.flushPendingTransaction()
        guard let list = WBCopyOnScreenWindowIDs()?.takeRetainedValue() else { return nil }
        var ordered: [UInt32] = []
        for index in 0..<CFArrayGetCount(list) {
            ordered.append(UInt32(truncatingIfNeeded: UInt(bitPattern: CFArrayGetValueAtIndex(list, index))))
        }
        let foreign = ordered.filter { !own.windows.contains($0) }
        let described = Dictionary(WindowServer.describe(foreign).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        if let pair {
            // A missing description in the gap would make the overlap check pass by omission.
            guard let target = ordered.firstIndex(of: pair.target), described[pair.target] != nil,
                  let panel = ordered.firstIndex(of: pair.panel), target < panel,
                  ordered[(target + 1)..<panel].allSatisfy({ own.windows.contains($0) || described[$0] != nil }) else {
                return nil
            }
        }
        var windows: [ServerWindow] = []
        var seen = Set<UInt32>()
        for id in ordered where seen.insert(id).inserted {
            if own.windows.contains(id) {
                windows.append(ServerWindow(id: id, pid: own.pid, layer: 0, alpha: 1, frame: Rect(x: 0, y: 0, width: 0, height: 0)))
            } else if let window = described[id] {
                windows.append(window)
            }
        }
        let elapsed = ProcessInfo.processInfo.systemUptime - started
        if elapsed > 0.02 {
            WindowServer.logger.debug("on-screen metadata read took \(elapsed * 1000, format: .fixed(precision: 1), privacy: .public) ms")
        }
        return ServerSnapshot(windows: windows, readAt: ProcessInfo.processInfo.systemUptime)
    }
    /// Commits the implicit CoreAnimation transaction now, so that a window-list query that follows does
    /// not wait for the end of the run-loop iteration (or, from another thread, for the lock this commit
    /// itself needs). Cheap when nothing is pending.
    static func flushPendingTransaction() { CATransaction.flush() }
    /// Descriptions of exactly these windows (metadata only). A window that no longer exists is absent.
    /// Main thread only, after `flushPendingTransaction`, for the reason given on the class.
    static func describe(_ ids: [UInt32]) -> [ServerWindow] {
        // CGWindowListCreateDescriptionFromArray takes the raw window IDs as the CFArray values.
        var pointers: [UnsafeRawPointer?] = ids.map { UnsafeRawPointer(bitPattern: UInt($0)) }
        guard let array = CFArrayCreate(nil, &pointers, pointers.count, nil),
              let rows = CGWindowListCreateDescriptionFromArray(array) as? [[String: Any]] else { return [] }
        return rows.compactMap(ServerWindow.init(row:))
    }
    /// Puts the panel directly BEHIND its target with AppKit's public relative order. The target then hides
    /// the panel's backfill band and leaves only the bar above the window visible. The private SkyLight
    /// transaction (WBOrderAboveWindow) is not used: it orders above, and it failed on macOS 26 anyway.
    /// Flush and verify the resulting order in this same main-thread turn. A successful AppKit call
    /// alone does not prove the panel is safe to reveal; missing IDs or an intervening window fail.
    @discardableResult
    func order(_ panel: HeaderPanel, behind target: UInt32) -> ServerSnapshot? {
        guard let header = panel.globalHeaderFrame,
              let (id, confirmed) = orderAndRead(panel, behind: target, own: [], requireCompleteOrder: false) else {
            return nil
        }
        guard OrderingPolicy.isDirectlyBehind(headerID: id, targetID: target,
            ownPID: ProcessInfo.processInfo.processIdentifier,
            headerFrame: Geometry.panelFrame(forHeader: header), frontToBack: confirmed.ordering) else { return nil }
        return confirmed
    }

    /// Reads the new order for the drag repair, whose overlap check needs the target's refreshed frame.
    /// The caller must validate that frame and the resulting panel placement before revealing it.
    func orderSnapshot(_ panel: HeaderPanel, own: Set<UInt32>) -> ServerSnapshot? {
        orderAndRead(panel, behind: panel.token.windowID, own: own, requireCompleteOrder: true)?.1
    }

    private func orderAndRead(_ panel: HeaderPanel, behind target: UInt32, own: Set<UInt32>,
                              requireCompleteOrder: Bool) -> (UInt32, ServerSnapshot)? {
        precondition(Thread.isMainThread)
        guard target != 0, target == panel.token.windowID, !own.contains(target) else { return nil }
        panel.level = .normal
        panel.order(.below, relativeTo: Int(target))
        guard let id = UInt32(exactly: panel.windowNumber), id != 0, id != target,
              let confirmed = read(own: (pid: ProcessInfo.processInfo.processIdentifier, windows: own.union([id])),
                                   requiringOrderOf: requireCompleteOrder ? (target, id) : nil) else { return nil }
        return (id, confirmed)
    }
}
