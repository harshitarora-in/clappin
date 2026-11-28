import SwiftUI

struct MainShell: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if let session = state.session {
                // A session takes the whole window. The only way out is Exit, so nothing underneath can be clicked.
                SessionView(runner: session)
            } else {
                HStack(spacing: 0) {
                    SidebarView().frame(width: 256)
                    VStack(spacing: 0) {
                        ToolbarView()
                        Group {
                            switch state.screen {
                            case .today: TodayView()
                            case .wrapup: WrapUpView(store: state.sentences)
                            case .practice: PracticeView(store: state.sentences)
                            case .progress: ProgressScreen(store: state.sentences)
                            case .profile: PlaceholderScreen(title: "How you communicate", blurb: "Eight dimensions, from pronunciation to pace.")
                            case .settings: SettingsView()
                            }
                        }
                        .id(state.screen)
                        .transition(.opacity)
                    }
                    .background(Theme.cream)
                }
            }
        }
        .background(Theme.cream)
        .animation(.easeOut(duration: 0.25), value: state.screen)
        .animation(.easeOut(duration: 0.25), value: state.session != nil)
        .ignoresSafeArea(.container, edges: .top)
        .overlay { ClapCelebration(token: state.celebrateToken) }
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
                    let on = state.screen == s
                    Button { state.screen = s } label: {
                        HStack(spacing: 12) {
                            BrandIcon(name: s.brandIcon, size: 22)
                                .frame(width: 34, height: 34)
                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(on ? Theme.cream : Theme.panel))
                            Text(s.title).font(.sora(14, on ? .semibold : .medium)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(on ? Theme.cream : Theme.ink)
                        .padding(.leading, 7).padding(.trailing, 14).frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? Theme.deep : .clear))
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
            ListeningCard()
            Text(AppVersion.label)
                .font(.inter(11)).foregroundStyle(Theme.mute)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10).padding(.horizontal, 6)
        }
        .padding(.horizontal, 14).padding(.bottom, 16)
        .background(Theme.side)
    }
}

struct ListeningCard: View {
    @EnvironmentObject var state: AppState

    private var ready: Bool {
        state.micState == .granted && (!state.profile.shortcutNeedsPermission || state.shortcutState == .granted)
    }
    private var title: String { state.isPaused ? "Paused" : (state.isListening ? "Listening" : (ready ? "Ready" : "Set up needed")) }
    private var detail: String {
        if state.isPaused { return "Shortcut is off" }
        return ready ? "Hold \(state.profile.shortcutSpoken) to talk" : "Needs permission"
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
        HStack(spacing: 16) {
            Text(state.screen.title).font(.sora(18, .semibold)).foregroundStyle(Theme.deep)
            Spacer(minLength: 16)
            SessionChip()
        }
        .padding(.horizontal, 36).frame(height: 76)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

}

extension Screen {
    /// Brand icon sliced from the icon grid.
    var brandIcon: String {
        switch self {
        case .today: "icon-daily-plan"
        case .wrapup: "icon-feedback"
        case .practice: "icon-practice"
        case .progress: "icon-progress"
        case .profile: "icon-goals"
        case .settings: "icon-settings"
        }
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
