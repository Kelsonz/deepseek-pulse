import Foundation
import CoreGraphics

let args = CommandLine.arguments
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
if args.count >= 2, args[1] == "list" {
    for window in windows {
        let owner = window[kCGWindowOwnerName as String] as? String ?? "?"
        let name = window[kCGWindowName as String] as? String ?? ""
        let layer = window[kCGWindowLayer as String] as? Int ?? -1
        if owner.lowercased().contains("deepseek") || name.lowercased().contains("deepseek") {
            let number = window[kCGWindowNumber as String] as? Int ?? -1
            print("id=\(number) owner=\(owner) name=\(name) layer=\(layer) bounds=\(window[kCGWindowBounds as String] ?? "?")")
        }
    }
} else if args.count >= 4, args[1] == "move", let x = Double(args[2]), let y = Double(args[3]) {
    CGWarpMouseCursorPosition(CGPoint(x: x, y: y))
    print("moved \(x),\(y)")
} else if args.count >= 7, args[1] == "path",
          let x1 = Double(args[2]), let y1 = Double(args[3]),
          let x2 = Double(args[4]), let y2 = Double(args[5]),
          let ms = Int(args[6]) {
    let start = Date()
    let duration = max(0.2, Double(ms) / 1000.0)
    while true {
        let t = min(1.0, Date().timeIntervalSince(start) / duration)
        let x = x1 + (x2 - x1) * t
        let y = y1 + (y2 - y1) * t + sin(t * .pi * 4) * 14
        let point = CGPoint(x: x, y: y)
        CGWarpMouseCursorPosition(point)
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
                mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
        if t >= 1.0 { break }
        usleep(8_000)
    }
    print("path done")
} else if args.count >= 4, args[1] == "hover", let x = Double(args[2]), let y = Double(args[3]) {
    let point = CGPoint(x: x, y: y)
    CGWarpMouseCursorPosition(point)
    usleep(80_000)
    CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
            mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
    print("hovered \(x),\(y)")
} else if args.count >= 4, args[1] == "click", let x = Double(args[2]), let y = Double(args[3]) {
    let point = CGPoint(x: x, y: y)
    CGWarpMouseCursorPosition(point)
    usleep(120_000)
    let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
    let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
    down?.post(tap: .cghidEventTap)
    usleep(60_000)
    up?.post(tap: .cghidEventTap)
    print("clicked \(x),\(y)")
} else if args.count >= 4, args[1] == "doubleclick", let x = Double(args[2]), let y = Double(args[3]) {
    let point = CGPoint(x: x, y: y)
    CGWarpMouseCursorPosition(point)
    usleep(120_000)
    for click in 1...2 {
        let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
        down?.setIntegerValueField(.mouseEventClickState, value: Int64(click))
        up?.setIntegerValueField(.mouseEventClickState, value: Int64(click))
        down?.post(tap: .cghidEventTap)
        usleep(55_000)
        up?.post(tap: .cghidEventTap)
        usleep(55_000)
    }
    print("doubleclicked \(x),\(y)")
} else if args.count >= 5, args[1] == "scroll",
          let x = Double(args[2]), let y = Double(args[3]), let amount = Int32(args[4]) {
    let point = CGPoint(x: x, y: y)
    CGWarpMouseCursorPosition(point)
    usleep(100_000)
    let event = CGEvent(
        scrollWheelEvent2Source: nil,
        units: .pixel,
        wheelCount: 1,
        wheel1: amount,
        wheel2: 0,
        wheel3: 0
    )
    event?.post(tap: .cghidEventTap)
    print("scrolled \(amount) at \(x),\(y)")
} else if args.count >= 6, args[1] == "drag",
          let x1 = Double(args[2]), let y1 = Double(args[3]),
          let x2 = Double(args[4]), let y2 = Double(args[5]) {
    let start = CGPoint(x: x1, y: y1)
    CGWarpMouseCursorPosition(start)
    usleep(120_000)
    CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: start, mouseButton: .left)?
        .post(tap: .cghidEventTap)
    usleep(80_000)
    for step in 1...12 {
        let t = Double(step) / 12.0
        let point = CGPoint(x: x1 + (x2 - x1) * t, y: y1 + (y2 - y1) * t)
        CGEvent(mouseEventSource: nil, mouseType: .leftMouseDragged, mouseCursorPosition: point, mouseButton: .left)?
            .post(tap: .cghidEventTap)
        usleep(25_000)
    }
    CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: CGPoint(x: x2, y: y2), mouseButton: .left)?
        .post(tap: .cghidEventTap)
    usleep(150_000)
    print("dragged \(x1),\(y1) -> \(x2),\(y2) left=\(CGEventSource.buttonState(.combinedSessionState, button: .left))")
} else if args.count >= 2, args[1] == "id" {
    for window in windows {
        let owner = window[kCGWindowOwnerName as String] as? String ?? ""
        if owner == "DeepSeek Pulse" {
            let number = window[kCGWindowNumber as String] as? Int ?? -1
            let bounds = window[kCGWindowBounds as String] as? [String: Any] ?? [:]
            print("\(number) \(bounds["Width"] ?? 0) \(bounds["Height"] ?? 0)")
        }
    }
} else if args.count >= 2, args[1] == "find" {
    for window in windows {
        let owner = window[kCGWindowOwnerName as String] as? String ?? ""
        if owner.lowercased().contains("deepseekpulse") || owner == "DeepSeek Pulse" {
            print(window[kCGWindowBounds as String] ?? "?")
        }
    }
}
