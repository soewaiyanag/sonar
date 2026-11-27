import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let keyTap = KeyTap()
    private var onboardingWindow: NSWindow?
    private let touchBar = SystemTouchBar()
    private let toggleItem = NSMenuItem(title: "Show on Touch Bar", action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        touchBar.onToggle = { [weak self] in self?.updateToggleItem() }
        touchBar.installControlStripButton()
        touchBar.show()
        updateToggleItem()
        keyTap.onKey = { [weak self] event in
            self?.touchBar.effectView.handle(event, style: Preferences.effectStyle)
        }
        keyTap.wantsCharacter = Preferences.effectStyle == .letterPop
        // Event-driven: re-check permission when the user returns from System Settings.
        NotificationCenter.default.addObserver(
            self, selector: #selector(refresh), name: NSApplication.didBecomeActiveNotification, object: nil)
        refresh()
        if !keyTap.isRunning { showOnboarding() }
    }

    private func buildMenu() {
        statusItem.button?.image = NSImage(
            systemSymbolName: "dot.radiowaves.left.and.right", accessibilityDescription: "Sonar")
        let menu = NSMenu()
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        toggleItem.action = #selector(toggleTouchBar)
        toggleItem.target = self
        menu.addItem(toggleItem)
        let styleMenu = NSMenu()
        for style in EffectStyle.allCases {
            let item = NSMenuItem(title: style.title, action: #selector(selectStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style
            item.state = style == Preferences.effectStyle ? .on : .off
            styleMenu.addItem(item)
        }
        let styleItem = NSMenuItem(title: "Effect", action: nil, keyEquivalent: "")
        styleItem.submenu = styleMenu
        menu.addItem(styleItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Permissions…", action: #selector(showOnboarding), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Sonar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc private func refresh() {
        if Permissions.inputMonitoringGranted { keyTap.start() } else { keyTap.stop() }
        statusLine.title = keyTap.isRunning ? "Listening for keys" : "Needs Input Monitoring permission"
        if let window = onboardingWindow {
            window.contentViewController = NSHostingController(rootView: OnboardingView(granted: keyTap.isRunning))
        }
    }

    @objc private func toggleTouchBar() {
        touchBar.toggle()
        updateToggleItem()
    }

    @objc private func selectStyle(_ sender: NSMenuItem) {
        guard let style = sender.representedObject as? EffectStyle else { return }
        Preferences.effectStyle = style
        keyTap.wantsCharacter = style == .letterPop
        sender.menu?.items.forEach { $0.state = $0 == sender ? .on : .off }
    }

    private func updateToggleItem() {
        toggleItem.state = touchBar.isShown ? .on : .off
    }

    @objc private func showOnboarding() {
        if onboardingWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(
                rootView: OnboardingView(granted: keyTap.isRunning)))
            window.title = "Sonar"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            onboardingWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        onboardingWindow?.center()
        onboardingWindow?.makeKeyAndOrderFront(nil)
    }
}
