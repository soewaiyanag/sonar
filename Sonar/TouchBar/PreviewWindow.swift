import AppKit
import SwiftUI

extension NSTouchBarItem.Identifier {
    static let sonar = NSTouchBarItem.Identifier("dev.sonar.effects")
}

/// Temporary host for milestone 2: the Touch Bar only shows while this window is frontmost.
/// Milestone 3 replaces it with a system-wide Touch Bar.
final class PreviewWindow: NSWindow, NSTouchBarDelegate {
    let effectView = EffectView()

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 360, height: 120),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Sonar Touch Bar Preview"
        isReleasedWhenClosed = false
        contentViewController = NSHostingController(
            rootView: Text("Keep this window in front and type. Pings appear on the Touch Bar.").padding(24))
    }

    override func makeTouchBar() -> NSTouchBar? {
        let bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = [.sonar]
        return bar
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == .sonar else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = effectView
        return item
    }
}
