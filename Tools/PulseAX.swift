import Cocoa
import ApplicationServices

// Tiny accessibility driver for UI checks.
// Usage: pulse-ax <pid> windows | press | menu

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
        return nil
    }
    return value
}

func elements(_ value: CFTypeRef?) -> [AXUIElement] {
    guard let value, CFGetTypeID(value) == CFArrayGetTypeID() else { return [] }
    let array = value as! CFArray
    var result: [AXUIElement] = []
    for index in 0..<CFArrayGetCount(array) {
        if let item = CFArrayGetValueAtIndex(array, index) {
            result.append(unsafeBitCast(item, to: AXUIElement.self))
        }
    }
    return result
}

func windowList(pid: pid_t) -> [(String, CGSize, CGPoint)] {
    let app = AXUIElementCreateApplication(pid)
    var rows: [(String, CGSize, CGPoint)] = []
    for window in elements(attribute(app, kAXWindowsAttribute as String)) {
        let title = (attribute(window, kAXTitleAttribute as String) as? String) ?? ""
        var size = CGSize.zero
        var origin = CGPoint.zero
        if let raw = attribute(window, kAXSizeAttribute as String),
           CFGetTypeID(raw) == AXValueGetTypeID() {
            AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), .cgSize, &size)
        }
        if let raw = attribute(window, kAXPositionAttribute as String),
           CFGetTypeID(raw) == AXValueGetTypeID() {
            AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), .cgPoint, &origin)
        }
        rows.append((title, size, origin))
    }
    return rows
}

func extrasMenuBarItem(pid: pid_t) -> AXUIElement? {
    let app = AXUIElementCreateApplication(pid)
    guard let rawBar = attribute(app, kAXExtrasMenuBarAttribute as String) else {
        return nil
    }
    let bar = unsafeBitCast(rawBar, to: AXUIElement.self)
    return elements(attribute(bar, kAXChildrenAttribute as String)).first
}

func statusItemFrame(pid: pid_t) -> CGRect? {
    guard let item = extrasMenuBarItem(pid: pid) else { return nil }
    var point = CGPoint.zero
    var size = CGSize.zero
    if let raw = attribute(item, kAXPositionAttribute as String),
       CFGetTypeID(raw) == AXValueGetTypeID() {
        AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), .cgPoint, &point)
    }
    if let raw = attribute(item, kAXSizeAttribute as String),
       CFGetTypeID(raw) == AXValueGetTypeID() {
        AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), .cgSize, &size)
    }
    guard size.width > 0, size.height > 0 else { return nil }
    return CGRect(origin: point, size: size)
}

let arguments = CommandLine.arguments
guard arguments.count >= 3, let pid = pid_t(arguments[1]) else {
    FileHandle.standardError.write("usage: pulse-ax <pid> windows|press|menu\n".data(using: .utf8)!)
    exit(2)
}

switch arguments[2] {
case "windows":
    for (index, window) in windowList(pid: pid).enumerated() {
        print("\(index)\t\(Int(window.2.x)),\(Int(window.2.y))\t\(Int(window.1.width))x\(Int(window.1.height))\t\(window.0)")
    }
case "press":
    guard let item = extrasMenuBarItem(pid: pid) else {
        FileHandle.standardError.write("status item not found\n".data(using: .utf8)!)
        exit(1)
    }
    let result = AXUIElementPerformAction(item, kAXPressAction as CFString)
    print("press=\(result.rawValue)")
case "menu":
    guard let item = extrasMenuBarItem(pid: pid) else {
        FileHandle.standardError.write("status item not found\n".data(using: .utf8)!)
        exit(1)
    }
    let result = AXUIElementPerformAction(item, kAXShowMenuAction as CFString)
    print("menu=\(result.rawValue)")
case "rclick":
    guard let frame = statusItemFrame(pid: pid) else {
        FileHandle.standardError.write("status item frame not found\n".data(using: .utf8)!)
        exit(1)
    }
    let point = CGPoint(x: frame.midX, y: frame.midY)
    CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
            mouseCursorPosition: point, mouseButton: .right)?.post(tap: .cghidEventTap)
    usleep(80_000)
    CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown,
            mouseCursorPosition: point, mouseButton: .right)?.post(tap: .cghidEventTap)
    usleep(120_000)
    CGEvent(mouseEventSource: nil, mouseType: .rightMouseUp,
            mouseCursorPosition: point, mouseButton: .right)?.post(tap: .cghidEventTap)
    print("rclick at \(Int(point.x)),\(Int(point.y))")
case "escape":
    for down in [true, false] {
        CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: down)?.post(tap: .cghidEventTap)
        usleep(60_000)
    }
    print("escape sent")
case "cgwindows":
    guard let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else {
        exit(1)
    }
    for window in list {
        guard let owner = window[kCGWindowOwnerPID as String] as? Int, owner == Int(pid) else { continue }
        let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? -1
        let name = window[kCGWindowName as String] as? String ?? ""
        let bounds = window[kCGWindowBounds as String] as? [String: Any] ?? [:]
        let width = (bounds["Width"] as? NSNumber)?.intValue ?? 0
        let height = (bounds["Height"] as? NSNumber)?.intValue ?? 0
        print("layer=\(layer)\t\(width)x\(height)\t\(name)")
    }
case "frame":
    guard let frame = statusItemFrame(pid: pid) else {
        FileHandle.standardError.write("status item frame not found\n".data(using: .utf8)!)
        exit(1)
    }
    print("\(frame.origin.x) \(frame.origin.y) \(frame.size.width) \(frame.size.height)")
case "tree":
    func walk(_ element: AXUIElement, _ depth: Int) {
        let role = (attribute(element, kAXRoleAttribute as String) as? String) ?? ""
        let title = (attribute(element, kAXTitleAttribute as String) as? String) ?? ""
        let desc = (attribute(element, kAXDescriptionAttribute as String) as? String) ?? ""
        var pos = CGPoint.zero
        var size = CGSize.zero
        if let raw = attribute(element, kAXPositionAttribute as String), CFGetTypeID(raw) == AXValueGetTypeID() {
            AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), .cgPoint, &pos)
        }
        if let raw = attribute(element, kAXSizeAttribute as String), CFGetTypeID(raw) == AXValueGetTypeID() {
            AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), .cgSize, &size)
        }
        if depth < 7 {
            print("\(String(repeating: "  ", count: depth))\(role) title=\(title) desc=\(desc) pos=\(Int(pos.x)),\(Int(pos.y)) size=\(Int(size.width))x\(Int(size.height))")
        }
        for child in elements(attribute(element, kAXChildrenAttribute as String)) {
            walk(child, depth + 1)
        }
    }
    let app = AXUIElementCreateApplication(pid)
    for window in elements(attribute(app, kAXWindowsAttribute as String)) {
        walk(window, 0)
    }
case "trust":
    print("trusted=\(AXIsProcessTrusted())")
default:
    FileHandle.standardError.write("unknown command\n".data(using: .utf8)!)
    exit(2)
}
