import Foundation
import Testing
import TransomCore
@testable import TransomApp

@Suite struct NativeDragPanelPlacementTests {
    private let token = WindowToken(processInstance: UUID(), pid: 123, windowID: 1, incarnation: 2)
    private let previous = Rect(x: 100, y: 150, width: 320, height: 240)
    private let moved = Rect(x: 550, y: 250, width: 320, height: 240)
    private let panel = ServerWindow(id: 2, pid: 456, layer: 0, alpha: 1,
                                     frame: Rect(x: 0, y: 0, width: 0, height: 0))
    private let geometry = ScreenGeometry(primaryHeight: 800,
        visibleFrames: [Rect(x: 0, y: 30, width: 1040, height: 740)],
        fullFrames: [Rect(x: 0, y: 0, width: 1040, height: 800)])

    private func target(_ frame: Rect, id: UInt32 = 1, pid: Int32 = 123,
                        layer: Int = 0, alpha: Double = 1) -> ServerWindow {
        ServerWindow(id: id, pid: pid, layer: layer, alpha: alpha, frame: frame)
    }

    private func placement(_ windows: [ServerWindow], from before: Rect? = nil) -> NativeDragPanelPlacement? {
        NativeDragPanelPlacement.confirmed(in: ServerSnapshot(windows: windows, readAt: 1), token: token,
            previousFrame: before ?? previous, panelID: panel.id, ownPID: panel.pid,
            geometry: geometry, headerHeight: 30)
    }

    @Test func usesRefreshedFrameAndOverlapFromTheSameSnapshot() throws {
        let coversOld = target(Rect(x: 160, y: 145, width: 110, height: 40), id: 3, pid: 789)
        let coversNew = target(Rect(x: 700, y: 270, width: 110, height: 40), id: 3, pid: 789)
        let otherPanel = target(coversNew.frame, id: 4, pid: panel.pid)
        let result = try #require(placement([target(moved), coversOld, otherPanel, panel]))
        #expect(result.targetFrame == moved)
        #expect(result.headerFrame == Rect(x: 550, y: 220, width: 320, height: 30))
        #expect(result.panelFrame == Rect(x: 550, y: 220, width: 320, height: 78))
        #expect(placement([target(moved), coversNew, panel]) == nil)
    }

    @Test func requiresExactIdentitiesVisibilityAndOrder() {
        #expect(placement([target(moved, id: 3), panel]) == nil)
        #expect(placement([target(moved, pid: 789), panel]) == nil)
        #expect(placement([target(moved, layer: 1), panel]) == nil)
        #expect(placement([target(moved, alpha: 0), panel]) == nil)
        #expect(placement([target(moved)]) == nil)
        #expect(placement([target(moved), target(panel.frame, id: panel.id, pid: 789)]) == nil)
        #expect(placement([panel, target(moved)]) == nil)
    }

    @Test func requiresSameEligibleSizeAndRoomOnScreen() {
        let resized = Rect(x: moved.x, y: moved.y, width: moved.width + 1, height: moved.height)
        let thumbnail = Rect(x: moved.x, y: moved.y, width: 160, height: 100)
        let atTop = Rect(x: moved.x, y: 35, width: moved.width, height: moved.height)
        let offscreen = Rect(x: 1100, y: moved.y, width: moved.width, height: moved.height)
        let fullscreen = geometry.fullFrames[0]
        #expect(placement([target(resized), panel]) == nil)
        #expect(placement([target(thumbnail), panel], from: thumbnail) == nil)
        #expect(placement([target(atTop), panel]) == nil)
        #expect(placement([target(offscreen), panel]) == nil)
        #expect(placement([target(fullscreen), panel], from: fullscreen) == nil)
    }
}
