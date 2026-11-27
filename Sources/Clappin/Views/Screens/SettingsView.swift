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

                AISettingsCard(ai: state.ai)

                Button("Run onboarding again") { state.resetOnboarding() }.buttonStyle(.pill(.outline))
            }
            .padding(32).frame(maxWidth: 720, alignment: .leading)
        }
    }
}

/// OpenRouter key + model. Lets us try different models without touching code.
struct AISettingsCard: View {
    @ObservedObject var ai: AIService
    @State private var keyDraft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text("AI coach").font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                Text("Uses OpenRouter. Only text is sent, never audio. Your key stays in the macOS Keychain.")
                    .font(.inter(12.5)).foregroundStyle(Theme.mute)
            }

            VStack(alignment: .leading, spacing: 8) {
                label("OpenRouter key")
                if ai.hasKey {
                    HStack {
                        Label("Key saved", systemImage: "checkmark.circle.fill")
                            .font(.inter(12.5, .semibold)).foregroundStyle(Theme.primary)
                        Spacer()
                        Button("Remove") { ai.removeKey() }.buttonStyle(.pill(.chip))
                    }
                } else {
                    HStack(spacing: 10) {
                        SecureField("", text: $keyDraft, prompt: Text("sk-or-…").foregroundColor(Theme.mute.opacity(0.6)))
                            .textFieldStyle(.plain).font(.inter(14)).foregroundColor(Theme.deep)
                            .padding(.horizontal, 14).frame(height: 38)
                            .background(Capsule().fill(Theme.side))
                        Button("Save") { ai.saveKey(keyDraft); keyDraft = "" }
                            .buttonStyle(.pill(.chip)).disabled(keyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                label("Model")
                HStack(spacing: 10) {
                    TextField("", text: $ai.model, prompt: Text("provider/model").foregroundColor(Theme.mute.opacity(0.6)))
                        .textFieldStyle(.plain).font(.inter(14)).foregroundColor(Theme.deep)
                        .padding(.horizontal, 14).frame(height: 38)
                        .background(Capsule().fill(Theme.side))
                    Menu("Presets") {
                        ForEach(AIService.presets, id: \.slug) { p in Button(p.label) { ai.model = p.slug } }
                    }
                    .menuStyle(.button).fixedSize()
                }
            }

            HStack(alignment: .top, spacing: 14) {
                Button(ai.test == .running ? "Testing…" : "Test it") { Task { await ai.runTest() } }
                    .buttonStyle(.pill(.chip)).disabled(!ai.hasKey || ai.test == .running)
                switch ai.test {
                case .ok(let text):
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Cleaned").font(.inter(10.5, .bold)).tracking(1).foregroundStyle(Theme.primary)
                        Text(text).font(.inter(13, .medium)).foregroundStyle(Theme.deep).fixedSize(horizontal: false, vertical: true)
                    }
                case .failed(let message):
                    Text(message).font(.inter(12.5)).foregroundStyle(Theme.markInk).fixedSize(horizontal: false, vertical: true)
                default:
                    Text(ai.hasKey ? "Sends one sample sentence." : "Add a key to test.")
                        .font(.inter(12.5)).foregroundStyle(Theme.mute).padding(.top, 8)
                }
                Spacer(minLength: 0)
            }
        }
        .card(padding: 22)
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased()).font(.inter(10.5, .bold)).tracking(1).foregroundStyle(Theme.primary)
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
