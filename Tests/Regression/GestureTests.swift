import AppKit
import TransomCore

@main struct GestureTests {
    @MainActor static func main() {
        _ = NSApplication.shared
        var passed = 0
        for titleSurface in [false, true] {
            let pointer = NSEvent.mouseLocation
            let window = NSWindow(contentRect: NSRect(x: pointer.x + 1000, y: pointer.y + 1000,
                                                      width: 600, height: 30),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            let header = HeaderView(frame: NSRect(x: 0, y: 0, width: 600, height: 30))
            window.contentView = header
            header.layoutSubtreeIfNeeded()
            let surface = titleSurface ? header.subviews[1] : header
            var beginnings: [NSPoint] = []
            var releases: [NSPoint?] = []
            var actions: [String] = []
            header.onDragBegan = { point, _ in beginnings.append(point); actions.append("begin") }
            header.onDragMoved = { actions.append("move") }
            header.onDragEnded = { releases.append($0); actions.append("end") }
            header.onMaximize = { actions.append("maximize") }
            header.onVerticalMaximize = { actions.append("vertical") }
            func event(_ type: NSEvent.EventType, x: CGFloat, y: CGFloat = 15, clicks: Int = 1) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: y), modifierFlags: [],
                    timestamp: 1, windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                    clickCount: clicks, pressure: 1)!
            }
            func screen(_ event: NSEvent) -> NSPoint { window.convertPoint(toScreen: event.locationInWindow) }
            func quartzEvent(_ type: CGEventType, at point: NSPoint) -> NSEvent {
                let quartzPoint = CGPoint(x: point.x, y: CGDisplayBounds(CGMainDisplayID()).height - point.y)
                let event = CGEvent(mouseEventSource: nil, mouseType: type,
                                    mouseCursorPosition: quartzPoint, mouseButton: .left)!
                event.setIntegerValueField(.mouseEventClickState, value: 1)
                return NSEvent(cgEvent: event)!
            }
            func require(_ condition: Bool, _ message: String) {
                guard condition else {
                    fputs("FAIL \(message); titleSurface=\(titleSurface)\n", stderr)
                    exit(1)
                }
            }
            let origin = window.frame.origin
            let start = window.convertPoint(toScreen: NSPoint(x: 300, y: 15))
            let finish = NSPoint(x: start.x + 30, y: start.y + 8)
            // A window-relative NSEvent.mouseEvent can rebuild its CGEvent with the new window origin.
            let down = quartzEvent(.leftMouseDown, at: start)
            window.setFrameOrigin(NSPoint(x: origin.x + 20, y: origin.y))
            require(window.frame.minX == origin.x + 20, "window moved after the press was created")
            require(start != NSEvent.mouseLocation, "fixture must differ from live pointer")
            surface.mouseDown(with: down)
            surface.mouseDragged(with: quartzEvent(.leftMouseDragged, at: NSPoint(x: start.x + 10, y: start.y)))
            let up = quartzEvent(.leftMouseUp, at: finish)
            window.setFrameOrigin(NSPoint(x: origin.x + 40, y: origin.y))
            require(window.frame.minX == origin.x + 40, "window moved after the release was created")
            header.isHidden = true
            surface.mouseUp(with: up)
            require(beginnings == [start], "press position survives a window move")
            require(releases == [finish], "release position survives a window move")
            require(actions == ["begin", "move", "end"], "hidden drag")
            header.isHidden = false
            beginnings.removeAll(); releases.removeAll(); actions.removeAll()
            surface.mouseDown(with: event(.leftMouseDown, x: 200))
            surface.mouseUp(with: event(.leftMouseUp, x: 200))
            require(actions == ["begin", "end"], "single click")
            beginnings.removeAll(); releases.removeAll(); actions.removeAll()
            let secondDown = event(.leftMouseDown, x: 250, clicks: 2)
            let secondUp = event(.leftMouseUp, x: 280, clicks: 2)
            surface.mouseDown(with: secondDown)
            surface.mouseDragged(with: event(.leftMouseDragged, x: 260, clicks: 2))
            surface.mouseUp(with: secondUp)
            require(beginnings == [screen(secondDown)] && releases == [screen(secondUp)], "second-click drag positions")
            require(actions == ["begin", "move", "end"], "second-click drag")
            actions.removeAll()
            surface.mouseDown(with: event(.leftMouseDown, x: 250, clicks: 2))
            surface.mouseUp(with: event(.leftMouseUp, x: 250, clicks: 2))
            require(actions == ["maximize"], "double click")
            actions.removeAll()
            surface.mouseDown(with: event(.leftMouseDown, x: 250, y: 28, clicks: 2))
            surface.mouseUp(with: event(.leftMouseUp, x: 250, y: 28, clicks: 2))
            require(actions == ["vertical"], "top-edge double click")
            passed += 1
            print("CASE gesture \(titleSurface)")
        }
        print("RESULT gesture passed=\(passed) total=\(passed)")
    }
}
