import AppKit

extension NSTouchBarItem.Identifier {
    static let sonar = NSTouchBarItem.Identifier("dev.sonar.effects")
    static let sonarTray = NSTouchBarItem.Identifier("dev.sonar.tray")
}

/// Private DFRFoundation C functions, loaded at runtime so the app still launches on Macs without them.
private enum DFR {
    private static let handle = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_LAZY)

    static let setControlStripPresence: (@convention(c) (NSString, Bool) -> Void)? = symbol("DFRElementSetControlStripPresenceForIdentifier")
    static let setShowsCloseBox: (@convention(c) (Bool) -> Void)? = symbol("DFRSystemModalShowsCloseBoxWhenFrontMost")

    private static func symbol<T>(_ name: String) -> T? {
        guard let handle, let address = dlsym(handle, name) else { return nil }
        return unsafeBitCast(address, to: T.self)
    }
}

/// Shows the effect view on the Touch Bar over every app, plus a Control Strip button to toggle it.
final class SystemTouchBar: NSObject, NSTouchBarDelegate {
    let effectView = EffectView()
    private(set) var isShown = false
    var onToggle: (() -> Void)?

    private static let fullBarPlacement: Int64 = 1

    private lazy var bar: NSTouchBar = {
        let bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = [.sonar]
        return bar
    }()

    func installControlStripButton() {
        let button = NSButton(
            image: NSImage(systemSymbolName: "dot.radiowaves.left.and.right", accessibilityDescription: "Sonar")!,
            target: self, action: #selector(toggleFromButton))
        let item = NSCustomTouchBarItem(identifier: .sonarTray)
        item.view = button
        NSTouchBarItem.addSystemTrayItem(item)
        DFR.setControlStripPresence?(NSTouchBarItem.Identifier.sonarTray.rawValue as NSString, true)
    }

    /// The system can drop a system-modal bar (sleep, lock, another app), so re-present it when asked.
    func represent() {
        guard isShown else { return }
        isShown = false
        show()
    }

    func show() {
        guard !isShown else { return }
        DFR.setShowsCloseBox?(false)
        let tray = NSTouchBarItem.Identifier.sonarTray
        if NSTouchBar.responds(to: #selector(NSTouchBar.presentSystemModalTouchBar(_:placement:systemTrayItemIdentifier:))) {
            NSTouchBar.presentSystemModalTouchBar(bar, placement: Self.fullBarPlacement, systemTrayItemIdentifier: tray)
        } else {
            NSTouchBar.presentSystemModalFunctionBar(bar, placement: Self.fullBarPlacement, systemTrayItemIdentifier: tray)
        }
        isShown = true
    }

    func hide() {
        guard isShown else { return }
        if NSTouchBar.responds(to: #selector(NSTouchBar.dismissSystemModalTouchBar(_:))) {
            NSTouchBar.dismissSystemModalTouchBar(bar)
        } else {
            NSTouchBar.dismissSystemModalFunctionBar(bar)
        }
        isShown = false
    }

    func toggle() { isShown ? hide() : show() }

    @objc private func toggleFromButton() {
        toggle()
        onToggle?()
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == .sonar else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = effectView
        return item
    }
}
