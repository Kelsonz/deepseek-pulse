import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

guard let screen = NSScreen.main else { exit(1) }
let window = NSWindow(
    contentRect: screen.frame,
    styleMask: [.borderless],
    backing: .buffered,
    defer: false
)
window.level = NSWindow.Level(rawValue: 1)
window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
window.ignoresMouseEvents = true
window.isOpaque = true
window.backgroundColor = .black
window.hasShadow = false

let image = NSImage(contentsOfFile: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Tools/demo-backdrop.png")
let imageView = NSImageView(frame: screen.frame)
imageView.image = image
imageView.imageScaling = .scaleAxesIndependently
window.contentView = imageView
window.orderFrontRegardless()
app.run()
