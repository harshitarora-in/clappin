import SwiftUI

struct MainShell: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        HStack(spacing: 0) {
            SidebarView().frame(width: 256)
            VStack(spacing: 0) {
                ToolbarView()
                Group {
                    switch state.screen {
                    case .today: TodayView()
                    case .wrapup: PlaceholderScreen(title: "Daily Wrap-up", blurb: "Your day in words. Built from what you actually said.")
                    case .practice: PlaceholderScreen(title: "Practice", blurb: "Exercises made from your own sentences.")
                    case .progress: PlaceholderScreen(title: "Progress", blurb: "Filler rate, pace and more over the weeks.")
                    case .profile: PlaceholderScreen(title: "How you communicate", blurb: "Eight dimensions, from pronunciation to pace.")
                    case .settings: SettingsView()
                    }
                }
                .id(state.screen)
                .transition(.opacity)
            }
            .background(Theme.cream)
        }
        .background(Theme.cream)
        .animation(.easeOut(duration: 0.25), value: state.screen)
        .ignoresSafeArea(.container, edges: .top)
    }
}

struct SidebarView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArtImage(name: "logo-wordmark")
                .frame(height: 46, alignment: .leading)
                .padding(.top, 30).padding(.bottom, 26).padding(.horizontal, 4)

            VStack(spacing: 4) {
                ForEach(Screen.allCases) { s in
                    Button { state.screen = s } label: {
                        HStack(spacing: 12) {
                            Image(systemName: s.symbol).font(.system(size: 15, weight: .medium)).frame(width: 22)
                            Text(s.title).font(.sora(14, .medium)).lineLimit(1).fixedSize()
                            Spacer(minLength: 4)
                            Text("⌘\(String(s.shortcut.character))").font(.inter(11)).lineLimit(1)
                                .foregroundStyle(state.screen == s ? Theme.cream.opacity(0.6) : Theme.mute.opacity(0.7))
                        }
                        .foregroundStyle(state.screen == s ? Theme.cream : Theme.ink)
                        .padding(.horizontal, 16).frame(height: 44)
                        .background(Capsule().fill(state.screen == s ? Theme.deep : .clear))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
            ListeningCard()
        }
        .padding(.horizontal, 14).padding(.bottom, 16)
        .background(Theme.side)
    }
}

struct ListeningCard: View {
    @EnvironmentObject var state: AppState

    private var ready: Bool {
        state.micState == .granted && (!state.profile.shortcut.needsPermission || state.shortcutState == .granted)
    }
    private var title: String { state.isPaused ? "Paused" : (state.isListening ? "Listening" : (ready ? "Ready" : "Set up needed")) }
    private var detail: String {
        if state.isPaused { return "Shortcut is off" }
        return ready ? "Hold \(state.profile.shortcut.keys.joined(separator: " ")) to talk" : "Needs permission"
    }

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(state.isPaused ? Theme.mute : (ready ? Theme.primary : Theme.mark)).frame(width: 9, height: 9)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.sora(13.5, .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(detail).font(.inter(12)).foregroundStyle(Theme.mute).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button { state.isPaused.toggle() } label: {
                Image(systemName: state.isPaused ? "play.fill" : "pause.fill").font(.system(size: 11))
                    .frame(width: 28, height: 28).background(Circle().fill(Theme.cream))
            }.buttonStyle(.plain).foregroundStyle(Theme.deep)
        }
        .padding(.horizontal, 16).frame(height: 62)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.panel))
        .contentShape(Rectangle())
        .onTapGesture { if !ready { state.screen = .settings } }
    }
}

struct ToolbarView: View {
    @EnvironmentObject var state: AppState
    var body: some View {
        HStack {
            Text(state.screen.title).font(.sora(15, .semibold)).foregroundStyle(Theme.deep)
            Spacer()
            Button("Start today's session") {}.buttonStyle(.pill(.primary)).controlSize(.small).disabled(true)
                .help("Coming with the coaching session milestone")
        }
        .padding(.horizontal, 32).padding(.top, 14).frame(height: 62)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

struct PlaceholderScreen: View {
    let title: String
    let blurb: String
    var body: some View {
        VStack(spacing: 14) {
            MascotView(pose: .coach, size: 150)
            Text(title).font(.sora(26, .bold)).foregroundStyle(Theme.deep)
            Text(blurb).font(.inter(14)).foregroundStyle(Theme.mute)
            Text("COMING SOON").font(.inter(11, .bold)).tracking(1)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(Theme.peach)).foregroundStyle(Theme.markInk)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
