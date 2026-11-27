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
                                wheres: [], otherWhere: "", feedbackLanguage: .hinglish,
                                speakAs: .hinglish, reminderHour: 19, shortcutTested: true, onboarded: false)

        for step in 0...8 {
            state.onboardingStep = step
            render(OnboardingView().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/onboarding-\(step + 1).png")
        }
        for v in [HowVariant.stage, .collage] {
            for b in 0...2 {
                render(HowItWorksStep(beat: .constant(b), variant: v).environment(\.isSnapshot, true).frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.cream), to: "\(dir)/how-\(v.rawValue)-\(b).png")
            }
        }
        // Custom shortcut recorded, and the same on the Try it screen.
        state.profile.customShortcut = CustomShortcut(keyCode: 40, carbonModifiers: 256, keys: ["⌘", "K"], modifierOnly: false)
        state.profile.shortcut = .custom
        for (step, name) in [(OB.shortcut, "shortcut-custom"), (OB.tryIt, "tryit-custom")] {
            state.onboardingStep = step
            render(OnboardingView().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/\(name).png")
        }
        state.profile.shortcut = .fn
        state.profile.onboarded = true
        for s in [Screen.today, .settings] {
            state.screen = s
            render(MainShell().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/\(s.rawValue).png")
        }
        state.screen = .today
        state.profile.customShortcut = CustomShortcut(keyCode: 54, carbonModifiers: 0, keys: ["Right ⌘"], modifierOnly: true)
        state.profile.shortcut = .custom
        state.shortcutState = .granted
        render(MainShell().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/today-ready.png")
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
