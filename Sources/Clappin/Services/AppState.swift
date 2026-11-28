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

/// What the last hold-to-talk produced. Drives the Try it screen and, later, the pill.
enum VoiceStatus: Equatable {
    case idle, listening, processing
    case heard(String)
    case empty
    case blocked(String)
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
    @Published var shortcutAvailability: [ShortcutChoice: Bool] = [.fn: true, .ctrlOptSpace: true, .custom: true]
    /// True once the system-wide listener has actually seen the key. Proof it works in every app.
    @Published var voice: VoiceStatus = .idle
    /// Words recognised so far while the shortcut is held.
    @Published var liveTranscript = ""
    @Published var systemWideSeen = false
    /// The user pressed Allow for the Shortcut permission at least once this session.
    @Published var askedForShortcut = false
    /// Was Input Monitoring already granted when this process started? If not, a later grant needs a relaunch.
    private let shortcutGrantedAtLaunch = Permissions.shortcut() == .granted

    let hotkey = HotkeyManager()
    let speech = SpeechService()
    let ai = AIService()
    let sentences = SentenceStore()
    private let pill = ListeningPillController()
    private var bag = Set<AnyCancellable>()
    private var lastShortcut: ShortcutChoice?
    private var lastCustom: CustomShortcut?

    init() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: "clappin.profile.v1"), let p = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = p
        } else {
            profile = Profile()
        }
        onboardingStep = d.integer(forKey: "clappin.onboardingStep.v3")

        $profile.dropFirst().sink { [weak self] p in
            if let data = try? JSONEncoder().encode(p) { UserDefaults.standard.set(data, forKey: "clappin.profile.v1") }
            if p.shortcut != self?.lastShortcut || p.customShortcut != self?.lastCustom { self?.configureHotkey() }
        }.store(in: &bag)
        $onboardingStep.dropFirst().sink { UserDefaults.standard.set($0, forKey: "clappin.onboardingStep.v3") }
            .store(in: &bag)

        hotkey.onDiagnostic = { [weak self] text in
            DispatchQueue.main.async { self?.lastKeyEvent = text + " at " + Date.now.formatted(date: .omitted, time: .standard) }
        }
        speech.$liveText.sink { [weak self] t in self?.liveTranscript = t }.store(in: &bag)
        speech.onFinal = { [weak self] text in
            guard let self else { return }
            self.voice = text.isEmpty ? .empty : .heard(text)
            if !text.isEmpty {
                self.profile.shortcutTested = true
                self.record(text)
            }
        }
        hotkey.onSystemWideSeen = { [weak self] in self?.systemWideSeen = true }
        hotkey.onPress = { [weak self] in self?.beginListening() }
        hotkey.onRelease = { [weak self] in self?.endListening() }
        configureHotkey()
        Task { await refreshPermissions() }
    }

    func configureHotkey() {
        lastShortcut = profile.shortcut
        lastCustom = profile.customShortcut
        systemWideSeen = false
        var status = hotkey.configure(profile.shortcut, custom: profile.customShortcut)
        if profile.shortcutNeedsPermission, status == .global, !shortcutGrantedAtLaunch { status = .needsRestart }
        hotkeyStatus = status
    }

    /// Which built-in combos are free right now? (Other apps can own them.)
    func probeShortcuts() {
        let current = profile
        let free = hotkey.probe(keyCode: 49, modifiers: UInt32(4096 | 2048)) { [weak self] in
            self?.hotkey.configure(current.shortcut, custom: current.customShortcut)
        }
        shortcutAvailability[.ctrlOptSpace] = free
        hotkeyStatus = hotkey.status
        if profile.shortcutNeedsPermission, hotkeyStatus == .global, !shortcutGrantedAtLaunch { hotkeyStatus = .needsRestart }
    }

    func refreshPermissions() async {
        micState = Permissions.voice()
        shortcutState = Permissions.shortcut()
        notificationState = await Permissions.notifications()
        // Re-evaluate: granting Input Monitoring upgrades `fn` from in-app-only to global.
        if profile.shortcutNeedsPermission, hotkeyStatus != .global, hotkeyStatus != .needsRestart { configureHotkey() }
    }

    /// Permissions this setup actually needs. The Shortcut (Input Monitoring) one is only needed for `fn`.
    var neededPermissions: [PermissionState] {
        var list = [micState, notificationState]
        if profile.shortcutNeedsPermission { list.insert(shortcutState, at: 1) }
        return list
    }
    var grantedCount: Int { neededPermissions.filter { $0 == .granted }.count }
    var neededCount: Int { neededPermissions.count }

    func requestMic() { Task { micState = await Permissions.requestVoice() } }
    func requestNotifications() { Task { notificationState = await Permissions.requestNotifications() } }
    func requestShortcut() {
        askedForShortcut = true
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
        // Start the new copy only after this one has fully quit, so macOS can't just re-activate the old process.
        let path = Bundle.main.bundleURL.path.replacingOccurrences(of: "'", with: "'\\''")
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 0.8; /usr/bin/open -n '\(path)'"]
        try? task.run()
        NSApp.terminate(nil)
    }

    // MARK: Listening

    /// Hold-to-talk began: start the microphone and live transcription.
    func beginListening() {
        guard !isPaused, !isListening else { return }
        isListening = true
        if let problem = speech.start() { voice = .blocked(problem) } else { voice = .listening }
        if profile.onboarded { pill.show() }
    }

    /// Saves what was said, then asks the model for the cleaned line. Only text leaves the Mac, and only if a key is saved.
    private func record(_ text: String) {
        let id = sentences.add(said: text)
        guard ai.hasKey else { return }
        Task { [weak self] in
            guard let self else { return }
            do {
                self.sentences.setCleaned(id, try await self.ai.cleanUp(text))
            } catch {
                self.sentences.setError(id, error.localizedDescription)
            }
        }
    }

    func endListening() {
        guard isListening else { return }
        isListening = false
        pill.hide()
        if voice == .listening { voice = .processing; speech.stop() }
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
