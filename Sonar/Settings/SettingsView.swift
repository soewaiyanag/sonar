import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject private var prefs = Preferences.shared
    @ObservedObject private var power = PowerMonitor.shared
    @State private var loginError: String?

    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { SMAppService.mainApp.status == .enabled },
            set: { enabled in
                do {
                    if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    loginError = nil
                } catch {
                    loginError = error.localizedDescription
                }
            })
    }

    var body: some View {
        Form {
            Section("Effect") {
                Picker("Style", selection: $prefs.effectStyle) {
                    ForEach(EffectStyle.allCases) { Text($0.title).tag($0) }
                }
                Picker("Color theme", selection: $prefs.colorTheme) {
                    ForEach(ColorTheme.allCases) { Text($0.title).tag($0) }
                }
                if prefs.colorTheme == .neon {
                    HStack {
                        Slider(value: $prefs.neonHue, in: 0...1) { Text("Neon hue") }
                        Circle().fill(Color(hue: prefs.neonHue, saturation: 1, brightness: 1)).frame(width: 18, height: 18)
                    }
                }
                Slider(value: $prefs.effectSize, in: PreferenceRange.size) { Text("Size") }
                Slider(value: $prefs.fadeSpeed, in: PreferenceRange.fadeSpeed) { Text("Fade speed") }
            }
            Section("Battery") {
                Toggle("Battery saver", isOn: $prefs.batterySaver)
                Text(power.isSaving ? "Active now: simple Ping with fewer layers."
                     : "On battery or in Low Power Mode, Sonar switches to a simple Ping with fewer layers.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Calibration") {
                Toggle("Calibration mode", isOn: $prefs.calibrating)
                if prefs.calibrating { calibrationControls }
            }
            Section {
                Toggle("Pause Sonar", isOn: $prefs.isPaused)
                Toggle("Launch at login", isOn: launchAtLogin)
                if let loginError { Text(loginError).font(.caption).foregroundStyle(.red) }
                Button("Quit Sonar") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
    }

    @ViewBuilder private var calibrationControls: some View {
        if let code = prefs.lastKeyCode {
            let points = prefs.nudges[code, default: 0] * TouchBarMetrics.width
            Text("Key \(KeyLayout.label(forKeyCode: code)): \(points, specifier: "%+.0f") pt")
            HStack {
                Button("◀ Left") { prefs.nudge(code, byPoints: -PreferenceRange.nudgePoints) }
                Button("Right ▶") { prefs.nudge(code, byPoints: PreferenceRange.nudgePoints) }
                Button("Reset key") { prefs.resetNudge(code) }
            }
        } else {
            Text("Press a key to select it.")
        }
        Text("Arrow keys nudge the selected key; hold Shift for bigger steps.")
            .font(.caption).foregroundStyle(.secondary)
        Button("Reset all keys") { prefs.resetAllNudges() }
    }
}
