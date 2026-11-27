import Foundation
import IOKit.ps

/// Battery saver trigger. Purely notification-driven: no polling.
final class PowerMonitor: ObservableObject {
    static let shared = PowerMonitor()

    @Published private(set) var onBattery = false
    @Published private(set) var lowPowerMode = false

    var isSaving: Bool { Preferences.shared.batterySaver && (onBattery || lowPowerMode) }

    private init() {
        refresh()
        NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        let callback: IOPowerSourceCallbackType = { context in
            Unmanaged<PowerMonitor>.fromOpaque(context!).takeUnretainedValue().refresh()
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
    }

    private func refresh() {
        lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        onBattery = source == kIOPSBatteryPowerValue
    }
}
