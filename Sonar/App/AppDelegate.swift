import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "Show on Touch Bar", action: nil, keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let keyTap = KeyTap()
    private let touchBar = SystemTouchBar()
    private let prefs = Preferences.shared
    private var onboardingWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()

    private static let calibrationShiftKey = CGEventFlags.maskShift

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        touchBar.onToggle = { [weak self] in self?.updateToggleItem() }
        touchBar.installControlStripButton()
        touchBar.show()
        updateToggleItem()

        keyTap.onKey = { [weak self] event in self?.handle(event) }
        prefs.onNudge = { [weak self] code in
            guard let fraction = KeyLayout.position(forKeyCode: code) else { return }
            self?.touchBar.effectView.previewPing(atFraction: fraction)
        }
        prefs.$effectStyle.receive(on: DispatchQueue.main)
            .sink { [weak self] style in self?.keyTap.wantsCharacter = style == .letterPop }
            .store(in: &cancellables)
        prefs.$isPaused.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.touchBar.represent()
            }
        }

        // Event-driven: re-check permission when the user returns from System Settings.
        NotificationCenter.default.addObserver(
            self, selector: #selector(refresh), name: NSApplication.didBecomeActiveNotification, object: nil)
        refresh()
        if !Permissions.inputMonitoringGranted { showOnboarding() }
    }

    private func handle(_ event: KeyEvent) {
        if prefs.calibrating, event.isDown, calibrate(event) { return }
        touchBar.effectView.handle(event)
    }

    /// Returns true when the key was consumed as a nudge.
    private func calibrate(_ event: KeyEvent) -> Bool {
        let direction: Double
        switch event.keyCode {
        case KeyLayout.leftArrowKeyCode: direction = -1
        case KeyLayout.rightArrowKeyCode: direction = 1
        default:
            if KeyLayout.position(forKeyCode: event.keyCode) != nil { prefs.lastKeyCode = event.keyCode }
            return false
        }
        guard let code = prefs.lastKeyCode else { return true }
        let step = event.flags.contains(Self.calibrationShiftKey) ? PreferenceRange.coarseNudgePoints : PreferenceRange.nudgePoints
        prefs.nudge(code, byPoints: direction * step)
        return true
    }

    private func buildMenu() {
        statusItem.button?.image = NSImage(
            systemSymbolName: "dot.radiowaves.left.and.right", accessibilityDescription: "Sonar")
        let menu = NSMenu()
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        toggleItem.action = #selector(toggleTouchBar)
        toggleItem.target = self
        menu.addItem(toggleItem)
        pauseItem.action = #selector(togglePause)
        pauseItem.target = self
        menu.addItem(pauseItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Permissions…", action: #selector(showOnboarding), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Sonar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc private func refresh() {
        if Permissions.inputMonitoringGranted && !prefs.isPaused { keyTap.start() } else { keyTap.stop() }
        statusLine.title = prefs.isPaused ? "Paused"
            : keyTap.isRunning ? "Listening for keys" : "Needs Input Monitoring permission"
        pauseItem.title = prefs.isPaused ? "Resume" : "Pause"
        if let window = onboardingWindow {
            window.contentViewController = NSHostingController(
                rootView: OnboardingView(granted: Permissions.inputMonitoringGranted))
        }
    }

    @objc private func togglePause() { prefs.isPaused.toggle() }

    @objc private func toggleTouchBar() {
        touchBar.toggle()
        updateToggleItem()
    }

    private func updateToggleItem() {
        toggleItem.state = touchBar.isShown ? .on : .off
    }

    @objc private func showSettings() {
        settingsWindow = present(settingsWindow, title: "Sonar Settings", content: SettingsView())
    }

    @objc private func showOnboarding() {
        onboardingWindow = present(
            onboardingWindow, title: "Sonar", content: OnboardingView(granted: Permissions.inputMonitoringGranted))
    }

    private func present<Content: View>(_ existing: NSWindow?, title: String, content: Content) -> NSWindow {
        let window = existing ?? {
            let window = NSWindow(contentViewController: NSHostingController(rootView: content))
            window.title = title
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            return window
        }()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        return window
    }
}
