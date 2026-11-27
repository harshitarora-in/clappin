import SwiftUI
import AppKit

/// Dev tool: `Clappin.app/Contents/MacOS/Clappin --snapshot <dir>` renders key screens to PNGs and exits.
/// Lets us review UI without Screen Recording permission. Never runs in normal launches.
@MainActor
enum Snapshot {
    static var outDir: String? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--snapshot"), a.indices.contains(i + 1) else { return nil }
        return a[i + 1]
    }

    static func run(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        FontLoader.registerAll()

        let state = AppState()
        state.profile = Profile(name: "Harshit", goals: [.pitch, .fillers], customGoal: "",
                                wheres: [.ai, .email, .calls], otherWhere: "", feedbackLanguage: .hinglish,
                                speakAs: .hinglish, reminderHour: 19, shortcutTested: true, onboarded: false)

        for step in 0...8 {
            state.onboardingStep = step
            render(OnboardingView().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/onboarding-\(step + 1).png")
        }
        if CommandLine.arguments.contains("--debug-parts") {
            let bg = Theme.cream
            render(AppsCard().padding(40).background(bg), to: "\(dir)/dbg-apps.png")
            render(ClappNode(showBadge: true).padding(40).background(bg), to: "\(dir)/dbg-clapp.png")
            render(WrapUpCard().padding(40).background(bg), to: "\(dir)/dbg-wrap.png")
            render(HStack(spacing: 0) { FlowConnector(on: true) }.frame(width: 300).padding(40).background(bg).environment(\.isSnapshot, true), to: "\(dir)/dbg-conn.png")
        }
        state.profile.onboarded = true
        for s in [Screen.today, .settings] {
            state.screen = s
            render(MainShell().environmentObject(state), to: "\(dir)/\(s.rawValue).png")
        }
        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        print("snapshots written to \(dir)")
        exit(0)
    }

    private static func render<V: View>(_ view: V, to path: String) {
        let r = ImageRenderer(content: view.frame(width: 1280, height: 800))
        r.scale = 1
        guard let cg = r.cgImage else { print("render failed: \(path)"); return }
        let rep = NSBitmapImageRep(cgImage: cg)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
