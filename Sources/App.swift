import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let store = PulseStore()
    private var compactPanel: WidgetPanel!
    private var detailPanel: WidgetPanel!
    private var compactClickCatcher: CompactClickCatcher!
    private var statusItem: NSStatusItem!
    private var statusMenu: NSMenu!
    private var developerMenu: NSMenu!
    private var keyMonitor: Any?
    private var hasPositioned = false
    private var previousApp: NSRunningApplication?
    private var lastStatusClickPoint: NSPoint?
    private var compactHidden = UserDefaults.standard.bool(forKey: DefaultsKey.compactHidden)
    private var compactHovered = true

    private enum DefaultsKey {
        static let anchorX = "deepseekPulse.anchorX"
        static let anchorY = "deepseekPulse.anchorY"
        static let compactHidden = "deepseekPulse.compactHidden"
    }

    private func debugPanel(_ message: @autoclosure () -> String) {
        guard ProcessInfo.processInfo.environment["PULSE_DEBUG_PANEL"] == "1" else { return }
        print("[panel] \(message())")
        fflush(stdout)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildCompactPanel()
        buildDetailPanel()
        buildStatusItem()
        HotReloadController.shared.start()

        store.onAppearanceChange = { [weak self] mode in
            self?.applyAppearance(mode)
        }
        store.onLanguageChange = { [weak self] _ in
            self?.refreshMenuTexts()
        }
        store.onCloseDetail = { [weak self] in
            self?.closeDetail(restoreFocus: true)
        }
        applyAppearance(store.appearance)

        if CommandLine.arguments.contains("--light") {
            store.appearance = .light
        } else if CommandLine.arguments.contains("--dark") {
            store.appearance = .dark
        }

        if !compactHidden {
            compactPanel.orderFrontRegardless()
        }
        store.start()
        updateClockInterval()

        if CommandLine.arguments.contains("--price-tab") {
        }

        let wantsDetail = CommandLine.arguments.contains("--detail")
            || CommandLine.arguments.contains("--expanded")
            || CommandLine.arguments.contains("--settings")
        if wantsDetail {
            showDetail(openSettings: CommandLine.arguments.contains("--settings"))
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53, self.detailPanel.isVisible {
                self.closeDetail(restoreFocus: true)
                return nil
            }
            return event
        }

    }

    func applicationWillTerminate(_ notification: Notification) {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !compactHidden {
            compactPanel.orderFrontRegardless()
        }
        showDetail()
        return true
    }

    // MARK: - Compact panel

    private func buildCompactPanel() {
        let size = CGSize(
            width: WidgetLayout.compactWidth(expanded: store.compactExpanded),
            height: WidgetLayout.compactHeight(expanded: store.compactExpanded)
        )
        let panel = makePanel(size: size, keyOnlyIfNeeded: true)
        panel.isMovableByWindowBackground = false
        panel.delegate = self

        let container = NSView(frame: NSRect(origin: .zero, size: size))
        container.autoresizingMask = [.width, .height]
        container.wantsLayer = true

        let hostingView = NSHostingView(
            rootView: WidgetView(store: store, presentation: .compact)
        )
        hostingView.frame = container.bounds
        hostingView.autoresizingMask = [.width, .height]
        container.addSubview(hostingView)

        let clickCatcher = CompactClickCatcher(frame: container.bounds)
        clickCatcher.autoresizingMask = [.width, .height]
        clickCatcher.toolTip = "拖动移动位置；双击切换完整 / 极简信息"
        clickCatcher.onClick = { [weak self] in
            guard let self, self.detailPanel.isVisible else { return }
            self.closeDetail(restoreFocus: false)
        }
        clickCatcher.pointerTracker = store.pointer
        clickCatcher.onHoverChange = { [weak self] inside in
            self?.setCompactHovered(inside)
        }
        clickCatcher.onDoubleClick = { [weak self] in
            self?.toggleCompactExpanded()
        }
        container.addSubview(clickCatcher)

        panel.contentView = container
        compactPanel = panel
        compactClickCatcher = clickCatcher
        panel.alphaValue = 1
        positionCompactPanel()
        scheduleCompactHoverFade()
    }

    private func makePanel(size: CGSize, keyOnlyIfNeeded: Bool) -> WidgetPanel {
        let panel = WidgetPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle,
        ]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.becomesKeyOnlyIfNeeded = keyOnlyIfNeeded
        panel.title = "DeepSeek Pulse"
        return panel
    }

    private func positionCompactPanel() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let size = CGSize(
            width: WidgetLayout.compactWidth(expanded: store.compactExpanded),
            height: WidgetLayout.compactHeight(expanded: store.compactExpanded)
        )
        let visible = screen.visibleFrame
        let defaultOrigin = NSPoint(
            x: visible.maxX - size.width - 18,
            y: visible.maxY - size.height - 14
        )

        let defaults = UserDefaults.standard
        var origin = defaultOrigin
        if defaults.object(forKey: DefaultsKey.anchorX) != nil,
           defaults.object(forKey: DefaultsKey.anchorY) != nil {
            let anchorX = CGFloat(defaults.double(forKey: DefaultsKey.anchorX))
            let anchorY = CGFloat(defaults.double(forKey: DefaultsKey.anchorY))
            origin = NSPoint(x: anchorX - size.width, y: anchorY - size.height)
        }

        var frame = NSRect(origin: origin, size: size)
        frame = clamped(frame, to: visible)
        compactPanel.setFrame(frame, display: false)
        hasPositioned = true
    }

    private func setCompactHovered(_ inside: Bool) {
        guard compactHovered != inside else { return }
        compactHovered = inside
        guard let compactPanel, compactPanel.isVisible else { return }
        setCompactAlpha(inside ? 1 : 0.45, animated: true)
    }

    private func setCompactAlpha(_ value: CGFloat, animated: Bool) {
        guard let compactPanel else { return }
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.24
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                compactPanel.animator().alphaValue = value
            }
        } else {
            compactPanel.alphaValue = value
        }
    }

    private func scheduleCompactHoverFade() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self, self.compactPanel.isVisible else { return }
            guard !self.compactPanel.frame.contains(NSEvent.mouseLocation) else { return }
            self.setCompactHovered(false)
        }
    }

    private func updateCompactPanelSize() {
        let size = CGSize(
            width: WidgetLayout.compactWidth(expanded: store.compactExpanded),
            height: WidgetLayout.compactHeight(expanded: store.compactExpanded)
        )
        let old = compactPanel.frame
        guard abs(old.width - size.width) > 0.5 || abs(old.height - size.height) > 0.5 else { return }

        // Keep the top-right corner anchored: minimal mode shrinks toward the
        // right edge instead of moving away from it.
        var frame = NSRect(
            x: old.maxX - size.width,
            y: old.maxY - size.height,
            width: size.width,
            height: size.height
        )
        if let screen = compactPanel.screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            if frame.minX < visible.minX {
                frame.origin.x = visible.minX
            }
            if frame.maxX > visible.maxX {
                frame.origin.x = visible.maxX - size.width
            }
            if frame.minY < visible.minY {
                frame.origin.y = visible.minY
            }
            if frame.maxY > visible.maxY {
                frame.origin.y = visible.maxY - size.height
            }
        }
        compactPanel.setFrame(frame, display: true)
        compactPanel.contentView?.frame = NSRect(origin: .zero, size: size)
        compactPanel.contentView?.needsLayout = true
        compactPanel.contentView?.layoutSubtreeIfNeeded()
    }

    func windowDidMove(_ notification: Notification) {
        guard hasPositioned,
              let window = notification.object as? NSWindow,
              window === compactPanel else { return }
        let frame = compactPanel.frame
        let defaults = UserDefaults.standard
        defaults.set(Double(frame.maxX), forKey: DefaultsKey.anchorX)
        defaults.set(Double(frame.maxY), forKey: DefaultsKey.anchorY)
    }

    private func clamped(_ frame: NSRect, to visible: NSRect) -> NSRect {
        var next = frame
        if next.maxX > visible.maxX {
            next.origin.x = visible.maxX - next.width
        }
        if next.minX < visible.minX {
            next.origin.x = visible.minX
        }
        if next.maxY > visible.maxY {
            next.origin.y = visible.maxY - next.height
        }
        if next.minY < visible.minY {
            next.origin.y = visible.minY
        }
        return next
    }

    // MARK: - Detail panel

    private func buildDetailPanel() {
        let size = WidgetLayout.detailSize
        let panel = makePanel(size: size, keyOnlyIfNeeded: false)
        panel.delegate = self
        panel.alphaValue = 0

        let hostingView = NSHostingView(
            rootView: WidgetView(store: store, presentation: .detail)
        )
        hostingView.frame = NSRect(origin: .zero, size: size)
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView

        detailPanel = panel
    }

    private func positionDetailPanel() {
        let size = WidgetLayout.detailSize
        guard let screen = statusItem?.button?.window?.screen
            ?? NSScreen.main
            ?? NSScreen.screens.first
        else { return }
        let visible = screen.visibleFrame

        var centerX = compactPanel.frame.maxX - size.width / 2
        var topY = visible.maxY - 6
        if let clickPoint = lastStatusClickPoint,
           clickPoint.y > visible.maxY - 2 {
            centerX = clickPoint.x
            topY = clickPoint.y - 4
        }

        let x = min(
            max(centerX - size.width / 2, visible.minX + 8),
            visible.maxX - size.width - 8
        )
        let y = max(topY - size.height, visible.minY + 8)
        detailPanel.setFrame(
            NSRect(x: x, y: y, width: size.width, height: size.height),
            display: true
        )
    }

    /// The compact header needs 1 s ticks for the final minute of a pricing
    /// period; the rest of the time 5 s is enough and avoids timer churn.
    private func updateClockInterval() {
        if detailPanel?.isVisible == true {
            store.setClockInterval(1)
            return
        }
        let needsSeconds = !store.compactExpanded && compactPanel?.isVisible == true
        store.setClockInterval(needsSeconds ? 1 : 5)
    }

    private func showDetail(openSettings: Bool = false) {
        debugPanel("showDetail settings=\(openSettings) visible=\(detailPanel.isVisible)")
        store.setClockInterval(1)
        if openSettings {
            store.openSettings()
        } else if !detailPanel.isVisible {
            store.closeSettings()
        }

        if detailPanel.isVisible {
            store.isDetailVisible = true
            if openSettings { store.openSettings() }
            detailPanel.makeKey()
            return
        }

        previousApp = NSWorkspace.shared.frontmostApplication
        positionDetailPanel()
        detailPanel.alphaValue = 0
        NSApp.activate(ignoringOtherApps: true)
        detailPanel.makeKeyAndOrderFront(nil)
        store.isDetailVisible = true

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(
                controlPoints: 0.20, 0.9, 0.25, 1
            )
            detailPanel.animator().alphaValue = 1
        }
    }

    private func closeDetail(restoreFocus: Bool) {
        debugPanel("closeDetail restore=\(restoreFocus) visible=\(detailPanel.isVisible)")
        guard detailPanel.isVisible else { return }
        detailPanel.orderOut(nil)
        detailPanel.alphaValue = 0
        store.isDetailVisible = false
        updateClockInterval()
        store.closeSettings()
        if restoreFocus, let previousApp,
           previousApp.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp.activate(options: [])
        }
        previousApp = nil
    }

    private func toggleDetail() {
        if detailPanel.isVisible {
            closeDetail(restoreFocus: true)
        } else {
            showDetail()
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              window === detailPanel,
              detailPanel.isVisible else { return }

        debugPanel("resign event=\(String(describing: NSApp.currentEvent?.type)) eventWindow=\(String(describing: NSApp.currentEvent?.window)) buttonWindow=\(String(describing: statusItem?.button?.window)) mouse=\(NSEvent.mouseLocation)")

        // Clicking our own status item must not count as "clicked elsewhere":
        // otherwise the panel would close here and the click would reopen it,
        // making the icon impossible to use as a toggle.
        if let button = statusItem?.button, let buttonWindow = button.window {
            let frame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            if frame.insetBy(dx: -8, dy: -8).contains(NSEvent.mouseLocation) {
                return
            }
        }
        if let buttonWindow = statusItem?.button?.window,
           NSApp.currentEvent?.window === buttonWindow {
            return
        }

        closeDetail(restoreFocus: false)
    }

    private func applyAppearance(_ mode: AppearanceMode) {
        compactPanel?.appearance = mode.nsAppearance
        detailPanel?.appearance = mode.nsAppearance
    }

    // MARK: - Status item

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(
                systemSymbolName: "water.waves",
                accessibilityDescription: "DeepSeek Pulse"
            )
            image?.isTemplate = true
            button.image = image
            button.toolTip = "DeepSeek Pulse"
        }

        let menu = NSMenu()
        menu.delegate = self

        let detailItem = NSMenuItem(
            title: L("打开详情"),
            action: #selector(toggleDetailFromMenu),
            keyEquivalent: ""
        )
        detailItem.tag = 1
        detailItem.target = self
        menu.addItem(detailItem)

        let compactItem = NSMenuItem(
            title: L("显示缩略窗"),
            action: #selector(toggleCompactFromMenu),
            keyEquivalent: ""
        )
        compactItem.tag = 2
        compactItem.target = self
        compactItem.state = compactPanel.isVisible ? .on : .off
        menu.addItem(compactItem)

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(
            title: L("立即刷新"),
            action: #selector(refreshNow),
            keyEquivalent: "r"
        )
        refreshItem.tag = 3
        refreshItem.target = self
        menu.addItem(refreshItem)

        let appearanceItem = NSMenuItem(title: L("外观"), action: nil, keyEquivalent: "")
        let appearanceMenu = NSMenu(title: L("外观"))
        for mode in AppearanceMode.allCases {
            let item = NSMenuItem(
                title: mode.label,
                action: #selector(setAppearanceFromMenu(_:)),
                keyEquivalent: ""
            )
            item.representedObject = mode.rawValue
            item.target = self
            appearanceMenu.addItem(item)
        }
        appearanceItem.submenu = appearanceMenu
        appearanceItem.tag = 4
        menu.addItem(appearanceItem)

        let developerItem = NSMenuItem(title: L("开发"), action: nil, keyEquivalent: "")
        developerItem.tag = 11
        let devMenu = NSMenu(title: L("开发"))
        developerMenu = devMenu

        let reloadItem = NSMenuItem(
            title: L("重新载入最新构建"),
            action: #selector(reloadLatestBuild),
            keyEquivalent: ""
        )
        reloadItem.tag = 6
        reloadItem.target = self
        devMenu.addItem(reloadItem)

        let autoReloadItem = NSMenuItem(
            title: L("自动热更新"),
            action: #selector(toggleAutoHotReload),
            keyEquivalent: ""
        )
        autoReloadItem.tag = 7
        autoReloadItem.target = self
        autoReloadItem.state = HotReloadController.shared.autoEnabled ? .on : .off
        devMenu.addItem(autoReloadItem)

        developerItem.submenu = devMenu
        menu.addItem(developerItem)

        let settingsItem = NSMenuItem(
            title: L("设置…"),
            action: #selector(openSettingsFromMenu),
            keyEquivalent: ","
        )
        settingsItem.tag = 5
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: L("退出 DeepSeek Pulse"),
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusMenu = menu
        statusItem = item

        // Left click toggles the detail panel; right click (or Control-click)
        // opens the context menu. Attaching the menu directly would swallow the
        // click and always re-show the panel instead of closing it.
        if let button = item.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        debugPanel("statusItemClicked event=\(String(describing: event?.type)) detail=\(detailPanel.isVisible) key=\(detailPanel.isKeyWindow)")
        let isSecondaryClick = event?.type == .rightMouseUp
            || event?.type == .rightMouseDown
            || (event?.modifierFlags.contains(.control) ?? false)

        if isSecondaryClick {
            // Use the system status-menu path so the menu always opens below
            // the item with its full height; popUp(at:) can anchor it above
            // the menu bar and force a scroll arrow.
            statusItem.menu = statusMenu
            defer { statusItem.menu = nil }
            sender.performClick(nil)
            return
        }

        lastStatusClickPoint = NSEvent.mouseLocation
        toggleDetail()
    }

    private func refreshMenuTexts() {
        guard let menu = statusMenu else { return }
        menu.item(withTag: 1)?.title = L(detailPanel.isVisible ? "关闭详情" : "打开详情")
        menu.item(withTag: 2)?.title = L("显示缩略窗")
        menu.item(withTag: 2)?.state = compactPanel.isVisible ? .on : .off
        menu.item(withTag: 3)?.title = L("立即刷新")
        menu.item(withTag: 11)?.title = L("开发")
        developerMenu?.item(withTag: 6)?.title = L("重新载入最新构建")
        developerMenu?.item(withTag: 7)?.title = L("自动热更新")
        developerMenu?.item(withTag: 7)?.state = HotReloadController.shared.autoEnabled ? .on : .off
        if let appearanceItem = menu.item(withTag: 4) {
            appearanceItem.title = L("外观")
            appearanceItem.submenu?.title = L("外观")
            appearanceItem.submenu?.items.forEach { $0.title = L($0.representedObject.flatMap { ($0 as? String).flatMap(AppearanceMode.init(rawValue:))?.label } ?? "") }
        }
        menu.item(withTag: 5)?.title = L("设置…")
        if let last = menu.items.last {
            last.title = L("退出 DeepSeek Pulse")
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if let detailItem = menu.item(withTag: 1) {
            detailItem.title = detailPanel.isVisible ? L("关闭详情") : L("打开详情")
        }
        if let compactItem = menu.item(withTag: 2) {
            compactItem.state = compactPanel.isVisible ? .on : .off
        }
        if let refreshItem = menu.item(withTag: 3) {
            refreshItem.isEnabled = !store.isLoading
        }
        if let autoItem = developerMenu?.item(withTag: 7) {
            autoItem.state = HotReloadController.shared.autoEnabled ? .on : .off
        }
        if let appearanceItem = menu.item(withTag: 4), let submenu = appearanceItem.submenu {
            for item in submenu.items {
                let mode = (item.representedObject as? String).flatMap(AppearanceMode.init(rawValue:))
                item.state = mode == store.appearance ? .on : .off
            }
        }
    }

    @objc private func toggleDetailFromMenu() {
        toggleDetail()
    }

    @objc private func toggleCompactFromMenu() {
        setCompactHidden(compactPanel.isVisible)
    }

    private func toggleCompactExpanded() {
        store.compactExpanded.toggle()
        updateCompactPanelSize()
        updateClockInterval()
    }

    private func setCompactHidden(_ hidden: Bool) {
        compactHidden = hidden
        UserDefaults.standard.set(hidden, forKey: DefaultsKey.compactHidden)
        if hidden {
            closeDetail(restoreFocus: false)
            store.pointer.clear()
            compactPanel.orderOut(nil)
        } else {
            compactHovered = true
            compactPanel.alphaValue = 1
            compactPanel.orderFrontRegardless()
            scheduleCompactHoverFade()
        }
        updateClockInterval()
        refreshMenuTexts()
    }

    @objc private func refreshNow() {
        store.refresh(force: true)
    }

    @objc private func reloadLatestBuild() {
        HotReloadController.shared.reloadNow()
    }

    @objc private func toggleAutoHotReload() {
        HotReloadController.shared.autoEnabled.toggle()
        developerMenu?.item(withTag: 7)?.state = HotReloadController.shared.autoEnabled ? .on : .off
    }

    @objc private func setAppearanceFromMenu(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = AppearanceMode(rawValue: raw) else { return }
        store.appearance = mode
    }

    @objc private func openSettingsFromMenu() {
        showDetail(openSettings: true)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

final class WidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Handles drag-to-move and click-to-open for the compact desktop widget.
final class CompactClickCatcher: NSView {
    var onClick: (() -> Void)?
    var onDoubleClick: (() -> Void)?
    var onHoverChange: ((Bool) -> Void)?
    var pointerTracker: PointerTracker?

    private var mouseStart: NSPoint?
    private var windowStart: NSPoint?
    private var dragged = false
    private var pointerTrackingArea: NSTrackingArea?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.acceptsMouseMovedEvents = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let pointerTrackingArea {
            removeTrackingArea(pointerTrackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        pointerTrackingArea = area
    }

    private func reportPointer(_ event: NSEvent) {
        guard let pointerTracker else { return }
        let point = convert(event.locationInWindow, from: nil)
        pointerTracker.update(CGPoint(x: point.x, y: bounds.height - point.y))
    }

    override func mouseEntered(with event: NSEvent) {
        reportPointer(event)
        onHoverChange?(true)
    }

    override func mouseMoved(with event: NSEvent) {
        reportPointer(event)
    }

    override func mouseExited(with event: NSEvent) {
        pointerTracker?.clear()
        onHoverChange?(false)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        reportPointer(event)
        guard let window else { return }
        mouseStart = NSEvent.mouseLocation
        windowStart = window.frame.origin
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        reportPointer(event)
        guard let window, let mouseStart, let windowStart else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x - mouseStart.x
        let dy = current.y - mouseStart.y
        if abs(dx) > 3 || abs(dy) > 3 {
            dragged = true
        }
        guard dragged else { return }

        var frame = window.frame
        frame.origin = NSPoint(x: windowStart.x + dx, y: windowStart.y + dy)
        if let screen = window.screen ?? NSScreen.main {
            frame = clamped(frame, to: screen.visibleFrame)
        }
        window.setFrameOrigin(frame.origin)
    }

    override func mouseUp(with event: NSEvent) {
        if !dragged {
            if event.clickCount >= 2 {
                onDoubleClick?()
            } else {
                onClick?()
            }
        }
        mouseStart = nil
        windowStart = nil
        dragged = false
    }

    private func clamped(_ frame: NSRect, to visible: NSRect) -> NSRect {
        var next = frame
        if next.maxX > visible.maxX {
            next.origin.x = visible.maxX - next.width
        }
        if next.minX < visible.minX {
            next.origin.x = visible.minX
        }
        if next.maxY > visible.maxY {
            next.origin.y = visible.maxY - next.height
        }
        if next.minY < visible.minY {
            next.origin.y = visible.minY
        }
        return next
    }
}
