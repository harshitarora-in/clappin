import SwiftUI

@main
struct ClappinApp: App {
    @StateObject private var state = AppState()

    init() {
        FontLoader.registerAll()
        NSApp?.appearance = NSAppearance(named: .aqua)   // the brand is light-only; keeps text colours predictable
        if let dir = Snapshot.outDir {
            DispatchQueue.main.async { Snapshot.run(dir) }
        }
    }

    var body: some Scene {
        Window("Clappin", id: "main") {
            RootView()
                .environmentObject(state)
                .frame(minWidth: 980, minHeight: 620)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 840)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Go") {
                ForEach(Screen.allCases) { s in
                    Button(s.title) { state.screen = s }
                        .keyboardShortcut(s.shortcut, modifiers: .command)
                }
            }
        }

        MenuBarExtra {
            MenuBarContent().environmentObject(state)
        } label: {
            Image(systemName: state.isListening ? "waveform.circle.fill" : (state.isPaused ? "pause.circle" : "waveform"))
        }
    }
}

struct MenuBarContent: View {
    @EnvironmentObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open Clappin") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Divider()
        Button(state.isPaused ? "Resume listening" : "Pause listening") { state.isPaused.toggle() }
        Text(state.isPaused ? "Paused" : "Hold fn to talk").font(.caption)
        Divider()
        Button("Quit Clappin") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if state.profile.onboarded {
                MainShell()
            } else {
                OnboardingView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: state.profile.onboarded)
        .task { await state.refreshPermissions() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await state.refreshPermissions() }
        }
    }
}
