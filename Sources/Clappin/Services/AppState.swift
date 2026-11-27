import SwiftUI
import Combine

enum Screen: String, CaseIterable, Identifiable {
    case today, wrapup, practice, progress, profile, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        case .wrapup: "Daily Wrap-up"
        case .practice: "Practice"
        case .progress: "Progress"
        case .profile: "Profile"
        case .settings: "Settings"
        }
    }
    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .wrapup: "doc.text"
        case .practice: "square.stack"
        case .progress: "chart.line.uptrend.xyaxis"
        case .profile: "person.crop.circle"
        case .settings: "gearshape"
        }
    }
    var shortcut: KeyEquivalent {
        switch self {
        case .today: "1"
        case .wrapup: "2"
        case .practice: "3"
        case .progress: "4"
        case .profile: "5"
        case .settings: "6"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var profile: Profile
    @Published var screen: Screen = .today
    @Published var onboardingStep: Int

    @Published var isListening = false
    @Published var isPaused = false
    @Published var micState: PermissionState = .unknown
    @Published var shortcutState: PermissionState = .unknown
    @Published var notificationState: PermissionState = .unknown
    @Published var hotkeyStatus: HotkeyStatus = .off
    @Published var lastKeyEvent = "No key events seen yet"
    @Published var shortcutAvailability: [ShortcutChoice: Bool] = [.fn: true, .optionSpace: true, .ctrlOptL: true]
    /// Was Input Monitoring already granted when this process started? If not, a later grant needs a relaunch.
    private let shortcutGrantedAtLaunch = Permissions.shortcut() == .granted

    let hotkey = HotkeyManager()
    private let pill = ListeningPillController()
    private var bag = Set<AnyCancellable>()
    private var lastShortcut: ShortcutChoice?

    init() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: "clappin.profile.v1"), let p = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = p
        } else {
            profile = Profile()
        }
        onboardingStep = d.integer(forKey: "clappin.onboardingStep.v2")

        $profile.dropFirst().sink { [weak self] p in
            if let data = try? JSONEncoder().encode(p) { UserDefaults.standard.set(data, forKey: "clappin.profile.v1") }
            if p.shortcut != self?.lastShortcut { self?.configureHotkey() }
        }.store(in: &bag)
        $onboardingStep.dropFirst().sink { UserDefaults.standard.set($0, forKey: "clappin.onboardingStep.v2") }
            .store(in: &bag)

        hotkey.onDiagnostic = { [weak self] text in
            DispatchQueue.main.async { self?.lastKeyEvent = text + " at " + Date.now.formatted(date: .omitted, time: .standard) }
        }
        hotkey.onPress = { [weak self] in self?.beginListening() }
        hotkey.onRelease = { [weak self] in self?.endListening() }
        configureHotkey()
        Task { await refreshPermissions() }
    }

    func configureHotkey() {
        lastShortcut = profile.shortcut
        var status = hotkey.configure(profile.shortcut)
        if profile.shortcut == .fn, status == .global, !shortcutGrantedAtLaunch { status = .needsRestart }
        hotkeyStatus = status
    }

    func probeShortcuts() {
        shortcutAvailability = hotkey.probeAvailability()
        hotkeyStatus = hotkey.status
        if profile.shortcut == .fn, hotkeyStatus == .global, !shortcutGrantedAtLaunch { hotkeyStatus = .needsRestart }
    }

    func refreshPermissions() async {
        micState = Permissions.microphone()
        shortcutState = Permissions.shortcut()
        notificationState = await Permissions.notifications()
        // Re-evaluate: granting Input Monitoring upgrades `fn` from in-app-only to global.
        if profile.shortcut == .fn, hotkeyStatus != .global, hotkeyStatus != .needsRestart { configureHotkey() }
    }

    /// Permissions this setup actually needs. The Shortcut (Input Monitoring) one is only needed for `fn`.
    var neededPermissions: [PermissionState] {
        var list = [micState, notificationState]
        if profile.shortcut.needsPermission { list.insert(shortcutState, at: 1) }
        return list
    }
    var grantedCount: Int { neededPermissions.filter { $0 == .granted }.count }
    var neededCount: Int { neededPermissions.count }

    func requestMic() { Task { micState = await Permissions.requestMicrophone() } }
    func requestNotifications() { Task { notificationState = await Permissions.requestNotifications() } }
    func requestShortcut() {
        Permissions.requestShortcut()
        // The grant happens in System Settings; poll so the UI updates when it lands.
        Task {
            for _ in 0..<90 {
                try? await Task.sleep(for: .seconds(1))
                if Permissions.shortcut() == .granted { await refreshPermissions(); return }
            }
        }
    }

    /// Relaunches the app. Some macOS versions only apply a new Input Monitoring grant after a restart.
    func relaunch() {
        let url = Bundle.main.bundleURL
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-n", url.path]
        try? task.run()
        NSApp.terminate(nil)
    }

    // MARK: Listening

    /// Hold-to-talk began. Real capture and transcription plug in here (next milestone).
    func beginListening() {
        guard !isPaused else { return }
        isListening = true
        if profile.onboarded { pill.show() }
    }

    func endListening() {
        guard isListening else { return }
        isListening = false
        pill.hide()
    }

    func finishOnboarding() {
        profile.onboarded = true
        screen = .today
    }

    func resetOnboarding() {
        profile = Profile()
        onboardingStep = 0
    }
}
