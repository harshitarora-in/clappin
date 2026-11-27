import SwiftUI

/// Minimal for now (permissions + reset). The full 7-section Settings page lands with the settings milestone.
struct SettingsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings").font(.sora(28, .bold)).foregroundStyle(Theme.deep)
                VStack(alignment: .leading, spacing: 0) {
                    PermissionRow(title: "Microphone and speech", detail: "Clappin listens and transcribes only while you hold your shortcut.",
                                  state: state.micState) {
                        state.micState == .denied ? Permissions.openSettings("Privacy_Microphone") : state.requestMic()
                    }
                    Divider()
                    PermissionRow(title: "Shortcut (Input Monitoring)", detail: "Lets modifier-key shortcuts such as fn work in every app.",
                                  state: state.shortcutState) { state.requestShortcut() }
                    Divider()
                    PermissionRow(title: "Notifications", detail: "Only for your evening wrap-up.",
                                  state: state.notificationState) {
                        state.notificationState == .denied ? Permissions.openSettings("Privacy_Notifications") : state.requestNotifications()
                    }
                }
                .card(padding: 8)

                Button("Run onboarding again") { state.resetOnboarding() }.buttonStyle(.pill(.outline))
            }
            .padding(32).frame(maxWidth: 720, alignment: .leading)
        }
    }
}

struct PermissionRow: View {
    let title: String
    let detail: String
    let state: PermissionState
    let action: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                Text(detail).font(.inter(12.5)).foregroundStyle(Theme.mute)
            }
            Spacer()
            if state == .granted {
                Label("Allowed", systemImage: "checkmark.circle.fill").font(.inter(12.5, .semibold)).foregroundStyle(Theme.primary)
            } else {
                Button(state == .denied ? "Open Settings" : "Allow", action: action).buttonStyle(.pill(.chip))
            }
        }
        .padding(16)
    }
}
