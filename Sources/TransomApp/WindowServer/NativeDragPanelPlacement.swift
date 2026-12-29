import TransomCore

struct NativeDragPanelPlacement {
    let targetFrame: Rect
    let headerFrame: Rect
    let panelFrame: Rect

    static func confirmed(in snapshot: ServerSnapshot, token: WindowToken, previousFrame: Rect,
                          panelID: UInt32, ownPID: Int32, geometry: ScreenGeometry,
                          headerHeight: Double) -> Self? {
        guard token.windowID != 0, token.pid != ownPID, panelID != 0,
              let window = snapshot.byID[token.windowID], window.pid == token.pid,
              window.layer == 0, window.alpha > 0, snapshot.byID[panelID]?.pid == ownPID else { return nil }

        let frame = window.frame
        guard frame.width == previousFrame.width, frame.height == previousFrame.height,
              Geometry.isEligibleSize(frame),
              !geometry.fullFrames.contains(where: { $0.approximatelyEquals(frame, tolerance: 1) }),
              let screen = Geometry.bestScreen(for: frame, visibleFrames: geometry.visibleFrames),
              let header = Geometry.externalHeader(for: frame, in: screen, height: headerHeight) else { return nil }

        let panel = Geometry.panelFrame(forHeader: header)
        guard OrderingPolicy.isDirectlyBehind(headerID: panelID, targetID: token.windowID, ownPID: ownPID,
                                              headerFrame: panel, frontToBack: snapshot.ordering) else { return nil }
        return Self(targetFrame: frame, headerFrame: header, panelFrame: panel)
    }
}
