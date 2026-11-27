import CoreGraphics
import Carbon.HIToolbox

struct KeyEvent {
    let keyCode: Int
    let isDown: Bool
    let flags: CGEventFlags
    let isRepeat: Bool
}

/// Privacy: the tap is `.listenOnly` (cannot block or alter events) and only ever reads the
/// virtual keycode and modifier flags. It never reads the typed character.
final class KeyTap {
    var onKey: ((KeyEvent) -> Void)?

    private var port: CFMachPort?
    private var source: CFRunLoopSource?

    private static let mask: CGEventMask =
        (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)

    var isRunning: Bool { port != nil }

    @discardableResult
    func start() -> Bool {
        guard port == nil else { return true }
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            let tap = Unmanaged<KeyTap>.fromOpaque(refcon!).takeUnretainedValue()
            tap.handle(type: type, event: event)
            return Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: Self.mask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }

        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.port = port
        self.source = source
        return true
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port { CFMachPortInvalidate(port) }
        port = nil
        source = nil
    }

    private func handle(type: CGEventType, event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
        case .keyDown, .keyUp:
            guard !IsSecureEventInputEnabled() else { return }
            let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            onKey?(KeyEvent(keyCode: code, isDown: type == .keyDown, flags: event.flags, isRepeat: isRepeat))
        default:
            break
        }
    }
}
