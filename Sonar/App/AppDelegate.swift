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
            guard event.isDown, !event.isRepeat,
                  let fraction = KeyLayout.position(forKeyCode: event.keyCode) else { return }
            self?.touchBar.effectView.ping(atFraction: fraction)
        }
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
