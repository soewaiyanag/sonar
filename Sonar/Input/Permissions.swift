import AppKit
import CoreGraphics

enum Permissions {
    private static let inputMonitoringPane =
        "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"

    static var inputMonitoringGranted: Bool { CGPreflightListenEventAccess() }

    static func request() {
        CGRequestListenEventAccess()
        openSystemSettings()
    }

    static func openSystemSettings() {
        if let url = URL(string: inputMonitoringPane) { NSWorkspace.shared.open(url) }
    }
}
