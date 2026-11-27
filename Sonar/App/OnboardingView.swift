import SwiftUI

struct OnboardingView: View {
    let granted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Welcome to Sonar").font(.title.bold())
            Text("Sonar pings the Touch Bar above each key you press, in any app. To know which key was pressed, macOS requires Input Monitoring permission.")
            VStack(alignment: .leading, spacing: 6) {
                Label("Listen-only: Sonar can never block, change or inject keystrokes.", systemImage: "ear")
                Label("Only the key's position is used. Typed text is never stored, logged or sent.", systemImage: "lock")
                Label("No network access at all. Nothing is drawn in password fields.", systemImage: "wifi.slash")
            }
            .font(.callout)
            Divider()
            if granted {
                Label("Permission granted. Sonar is running in the menu bar.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Text("Click below, then turn on Sonar in System Settings → Privacy & Security → Input Monitoring. Sonar starts automatically once it's on; you may need to relaunch it if macOS asks.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Grant Input Monitoring…") { Permissions.request() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}
