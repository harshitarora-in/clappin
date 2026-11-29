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
    /// Set by the demo-data notice, so Settings opens scrolled to the Demo card.
    @Published var focusDemoCard = false
    @Published var onboardingStep: Int

    @Published var isListening = false
    @Published var isPaused = false
    @Published var micState: PermissionState = .unknown
    @Published var shortcutState: PermissionState = .unknown
    @Published var notificationState: PermissionState = .unknown
    @Published var accessibilityState: PermissionState = .unknown
    @Published var hotkeyStatus: HotkeyStatus = .off
    @Published var lastKeyEvent = "No key events seen yet"
    @Published var shortcutAvailability: [ShortcutChoice: Bool] = [.fn: true, .ctrlOptSpace: true, .custom: true]
    /// True once the system-wide listener has actually seen the key. Proof it works in every app.
    @Published var voice: VoiceStatus = .idle
    /// The coaching session that is open, if any. While it is open, holds are judged by the session.
    @Published var session: SessionRunner?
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
    /// Says words and sentences out loud in lessons.
    let player = SoundPlayer()
    /// When the shortcut went down, and how long it was held for the sentence being saved.
    private var heldSince: Date?
    private var heldFor: Double?
    private var releasedAt: Date?
    private var pillWatchdog: Task<Void, Never>?
    private lazy var pill = ListeningPillController(speech: speech)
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
        speech.vocabulary = PersonalDictionary.all(profile)
        player.accent = profile.accent

        $profile.dropFirst().sink { [weak self] p in
            if let data = try? JSONEncoder().encode(p) { UserDefaults.standard.set(data, forKey: "clappin.profile.v1") }
            if p.shortcut != self?.lastShortcut || p.customShortcut != self?.lastCustom { self?.configureHotkey() }
            self?.speech.vocabulary = PersonalDictionary.all(p)
            self?.player.accent = p.accent
            self?.updateReminder(p)
        }.store(in: &bag)
        $onboardingStep.dropFirst().sink { UserDefaults.standard.set($0, forKey: "clappin.onboardingStep.v3") }
            .store(in: &bag)

        hotkey.onDiagnostic = { [weak self] text in
            DispatchQueue.main.async { self?.lastKeyEvent = text + " at " + Date.now.formatted(date: .omitted, time: .standard) }
        }
        speech.$liveText.sink { [weak self] t in self?.liveTranscript = t }.store(in: &bag)
        // Screens that read saved sentences refresh when a new one lands.
        sentences.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        speech.onFinal = { [weak self] text in
            guard let self else { return }
            let cloud = self.pendingCloud
            let seconds = self.pendingSeconds
            self.pendingCloud = nil
            self.pendingSeconds = nil
            self.record(text, seconds: seconds, cloud: cloud)
        }
        hotkey.onSystemWideSeen = { [weak self] in self?.systemWideSeen = true }
        hotkey.onPress = { [weak self] in self?.beginListening() }
        hotkey.onRelease = { [weak self] in self?.endListening() }
        configureHotkey()
        Task { await refreshPermissions() }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            self?.backfillIssues()
        }
    }

    /// Sentences saved before issue-finding existed get checked once, so Wrap-up has real results straight away.
    private func backfillIssues() {
        for s in sentences.today where s.issues == nil {
            if let cleaned = s.cleaned { checkForIssues(s.id, said: s.said, cleaned: cleaned) }
        }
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
        accessibilityState = TextInserter.isAllowed ? .granted : .unknown
        notificationState = await Permissions.notifications()
        updateReminder()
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
    func requestNotifications() {
        Task {
            notificationState = await Permissions.requestNotifications()
            updateReminder()
        }
    }

    /// Rewrites the daily reminder from the latest numbers. Pass a profile when called from a change that hasn't landed yet.
    func updateReminder(_ newProfile: Profile? = nil) {
        let p = newProfile ?? profile
        let today = sentences.todayWords, total = sentences.totalWords
        Task { await Reminders.reschedule(profile: p, todayWords: today, totalWords: total) }
    }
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
    /// The app that was in front when the shortcut went down. The paste goes back there.
    private var typeTarget: pid_t?

    func beginListening() {
        guard !isPaused, !isListening else { return }
        if let session, !session.acceptsSpeech { return }   // lessons, recaps and the summary: holds do nothing
        player.stop()                                        // so the microphone doesn't hear the Mac's own voice
        isListening = true
        heldSince = Date()
        let front = NSWorkspace.shared.frontmostApplication
        let ours = ProcessInfo.processInfo.processIdentifier
        typeTarget = (session == nil && profile.onboarded && profile.typeIntoApps && front?.processIdentifier != ours) ? front?.processIdentifier : nil
        session?.beginHold()
        if let problem = speech.start() { voice = .blocked(problem) } else { voice = .listening }
        pillWatchdog?.cancel()
        if profile.onboarded && profile.showPill { pill.show() }
    }

    /// Saves what was said, then types it where the shortcut was used. The cloud result wins. If it isn't
    /// ready or failed, the on-device text is used and cleaned by the text model, so dictation never stalls.
    private func record(_ appleText: String, seconds: Double?, cloud: Task<(heard: String, clean: String)?, Never>?) {
        if let session {
            // Inside a session the hold is an answer to the drill: nothing is typed or saved as a sentence.
            voice = .idle
            finishPill()
            let confidence = speech.lastConfidence
            let analysis = pendingDelivery
            pendingDelivery = nil
            let sound = startSoundCheck(session.wantsSound)
            if sound == nil, session.wantsSound != nil { AzureSpeech.log("no recording copy for this try, so nothing was scored") }
            Task {
                let check = await sound?.value
                session.receive(appleText, confidence: confidence, delivery: await analysis?.value,
                                stress: check?.stress, pronunciation: check?.pronunciation, emphasis: check?.emphasis)
            }
            return
        }
        let analysis = pendingDelivery
        pendingDelivery = nil
        // Words the recogniser was unsure of, noted now because the next hold clears them.
        let unsure = speech.lastConfidence.filter { $0.value > 0 && $0.value < 0.5 && $0.key.count >= 4 }.map(\.key)
        let target = typeTarget
        typeTarget = nil
        let released = releasedAt
        let kept = keptAudio
        keptAudio = nil
        Task { [weak self] in
            guard let self else { return }
            defer { self.finishPill() }
            let result = await cloud?.value
            let words = PersonalDictionary.personal(self.profile)
            let cloudHeard = result?.heard ?? ""
            let heard = PersonalDictionary.correct(cloudHeard.isEmpty ? appleText : cloudHeard, personal: words)
            guard !heard.isEmpty else {
                self.voice = .empty
                if let kept { try? FileManager.default.removeItem(at: kept) }
                return
            }
            self.voice = .heard(heard)
            self.profile.shortcutTested = true
            let id = self.sentences.add(said: heard, seconds: seconds)
            self.sentences.setUnclear(id, unsure)
            self.updateReminder()
            if let kept { Self.fileKeptRecording(kept, as: id) }

            var output = heard
            if let clean = result?.clean, !clean.isEmpty {
                output = PersonalDictionary.correct(clean, personal: words)
                self.sentences.setCleaned(id, output)
            } else if self.ai.hasKey {
                do {
                    let clean = try await self.ai.cleanUp(heard, timeout: target == nil ? 30 : 8)
                    if !clean.isEmpty {
                        output = PersonalDictionary.correct(clean, personal: words)
                        self.sentences.setCleaned(id, output)
                    }
                } catch {
                    self.sentences.setError(id, error.localizedDescription)
                }
            } else if self.profile.onlineHelp {
                // No key of the user's own: Clappin's online helper tidies the text. It never sees the recording.
                do {
                    let clean = try await Platform.cleanUp(heard, timeout: target == nil ? 15 : 8)
                    if !clean.isEmpty {
                        output = PersonalDictionary.correct(clean, personal: words)
                        self.sentences.setCleaned(id, output)
                    }
                } catch {
                    self.sentences.setError(id, error.localizedDescription)
                }
            }
            if let released {
                self.sentences.setRun(id, engine: self.ai.engine.rawValue, latency: Date().timeIntervalSince(released),
                                      detail: self.ai.lastRunDetail)
            }
            self.checkForIssues(id, said: heard, cleaned: output)
            if let target { await self.typeIntoFrontApp(output, pid: target) }
            // Pace, pauses and pitch of this recording, measured on this Mac. Saved with the sentence.
            if var stats = await analysis?.value {
                stats.words = DemoTranscript.wordCount(heard)
                self.sentences.setDelivery(id, stats)
            }
        }
    }

    /// Looks for grammar and wording slips in the background. It never delays the typing, and it is skipped when
    /// the sentence is short or nothing was changed. Training is built from what this finds.
    private func checkForIssues(_ id: UUID, said: String, cleaned: String) {
        guard ai.hasKey, said != cleaned, said.split(whereSeparator: \.isWhitespace).count >= 6 else { return }
        Task { [weak self] in
            guard let self, let issues = try? await self.ai.findIssues(said: said, cleaned: cleaned) else { return }
            self.sentences.setIssues(id, issues)
        }
    }

    // MARK: Test recordings (developer only)

    /// A copy of the latest recording, taken before the temporary file is deleted. Named after its sentence once known.
    private var keptAudio: URL?

    private static var recordingsFolder: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Clappin/Recordings", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func keepCopy(of url: URL) -> URL? {
        let copy = recordingsFolder.appendingPathComponent("pending-\(UUID().uuidString).wav")
        return (try? FileManager.default.copyItem(at: url, to: copy)) != nil ? copy : nil
    }

    private static func fileKeptRecording(_ url: URL, as id: UUID) {
        let target = recordingsFolder.appendingPathComponent("\(id.uuidString).wav")
        try? FileManager.default.moveItem(at: url, to: target)
    }

    /// Hides the pill once the text has been typed, unless a new hold has already started.
    private func finishPill() {
        pillWatchdog?.cancel()
        if !isListening { pill.hide() }
    }

    private var askedForAccessibility = false

    private func typeIntoFrontApp(_ text: String, pid: pid_t) async {
        if !TextInserter.isAllowed && !askedForAccessibility {
            askedForAccessibility = true
            TextInserter.requestAccess()
        }
        await TextInserter.activate(pid)
        _ = await TextInserter.insert(text, afterPaste: { [weak self] in self?.finishPill() })
        accessibilityState = TextInserter.isAllowed ? .granted : .unknown
    }

    /// Settings button for the Accessibility permission, which lets Clappin press Cmd+V for you.
    func requestAccessibility() {
        TextInserter.requestAccess()
        Task {
            for _ in 0..<90 {
                try? await Task.sleep(for: .seconds(1))
                if TextInserter.isAllowed { accessibilityState = .granted; return }
            }
        }
    }

    /// Pace, pauses and pitch for the hold that is being finished. Consumed by `record(_:seconds:cloud:)`.
    private var pendingDelivery: Task<DeliveryStats?, Never>?

    /// Measures the recording on this Mac, from a copy, so the original can still be sent and deleted as before.
    /// Dictation is measured when it is long enough to say anything. In a session, only for delivery talks.
    private func startDeliveryAnalysis(_ url: URL?) -> Task<DeliveryStats?, Never>? {
        guard let url else { return nil }
        let wanted = session == nil ? (heldFor ?? 0) >= 4 : session?.wantsDelivery == true
        guard wanted else { return nil }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("clappin-delivery-\(UUID().uuidString).wav")
        guard (try? FileManager.default.copyItem(at: url, to: copy)) != nil else { return nil }
        return Task.detached(priority: .utility) {
            defer { try? FileManager.default.removeItem(at: copy) }
            return DeliveryAnalyzer.analyze(url: copy)
        }
    }

    /// A copy of the recording kept for a moment, so the stress of a word can be measured once the recogniser has
    /// said where the word is.
    private var pendingSoundAudio: URL?

    private func keepAudioForSound(_ url: URL?) {
        if let old = pendingSoundAudio { try? FileManager.default.removeItem(at: old) }
        pendingSoundAudio = nil
        guard let url, session?.wantsSound != nil else { return }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("clappin-sound-\(UUID().uuidString).wav")
        if (try? FileManager.default.copyItem(at: url, to: copy)) != nil { pendingSoundAudio = copy }
    }

    /// Why Azure didn't score the last try, in plain words. Nil when it worked or wasn't set up.
    @Published var azureNote: String?

    /// A sentence can be tidied: with the user's own OpenRouter key, or through Clappin's online helper.
    var canTidy: Bool { ai.hasKey || profile.onlineHelp }

    static func azureMessage(_ error: Error) -> String? {
        switch error as? AzureSpeech.Failure {
        case .notConfigured?: return nil
        case .noSpeech?: return "The sound check didn't hear speech in that try."
        case .http(let code)? where code == 401 || code == 403:
            return "The sound check key was rejected (\(code)). Check AZURE_SPEECH_KEY and AZURE_SPEECH_REGION in .env.local, then rebuild."
        case .http(let code)? where code == 429:
            return "The sound check's free quota for this month is used up, or the service is busy (429)."
        case .http(let code)?: return "The sound check returned an error (\(code)). Using the on-device check."
        case .platform(let code)?:
            return Platform.friendly(code, fallback: "Couldn't reach the sound check.") + " Using the on-device check."
        case .badResponse?, nil: return "Couldn't reach the sound check. Using the on-device check."
        }
    }

    /// What the sound check found for one try: where the weight fell, and how Azure scored the sounds.
    struct SoundCheck {
        var stress: StressResult?
        var pronunciation: AzureSpeech.Result?
        var emphasis: [WordEmphasis]?
    }

    /// Checks one try of a pronunciation drill, on this Mac and with Azure when a key is set. The copy is deleted after.
    private func startSoundCheck(_ word: SoundWord?) -> Task<SoundCheck, Never>? {
        guard let audio = pendingSoundAudio else { return nil }
        pendingSoundAudio = nil
        guard let word else { try? FileManager.default.removeItem(at: audio); return nil }
        let timing = speech.lastWords.first { $0.word == word.word }
        let timed = speech.lastWords.map { TimedWord(word: $0.word, start: $0.start, duration: $0.duration) }
        // Azure scores against exactly what the user was asked to say: the word, or the sentence it sits in.
        let reference = session?.currentRep?.target ?? word.word
        return Task {
            defer { try? FileManager.default.removeItem(at: audio) }
            let stress = await Task.detached(priority: .userInitiated) { () -> StressResult? in
                guard let timing else { return nil }
                return StressAnalyzer.check(url: audio, start: timing.start, duration: timing.duration, word: word)
            }.value
            // Which words of the sentence were stressed, and which were not. Only means something for a sentence.
            let emphasis = await Task.detached(priority: .userInitiated) { () -> [WordEmphasis]? in
                timed.count >= 3 ? EmphasisAnalyzer.analyze(url: audio, words: timed) : nil
            }.value
            var pronunciation: AzureSpeech.Result?
            let online = self.profile.onlineHelp
            if !AzureSpeech.isConfigured && !online { AzureSpeech.log("not configured: no key in dev.env, and online help is off") }
            if AzureSpeech.isConfigured || online {
                do {
                    let result = try await AzureSpeech.assess(audio, reference: reference, online: online)
                    pronunciation = result
                    let scored = result.words.map { w in
                        "\(w.word) \(Int(w.accuracy)) \(w.error) [" + w.phonemes.map { "\($0.phoneme):\(Int($0.accuracy))" }.joined(separator: " ") + "]"
                    }.joined(separator: "; ")
                    AzureSpeech.log("ok reference=\"\(reference)\" azureHeard=\"\(result.recognized)\" accuracy=\(Int(result.accuracy)) words: \(scored)")
                    self.azureNote = nil
                } catch {
                    AzureSpeech.log("failed reference=\"\(reference)\" error=\(error)")
                    self.azureNote = Self.azureMessage(error)
                }
            }
            return SoundCheck(stress: stress, pronunciation: pronunciation, emphasis: emphasis)
        }
    }

    /// Cloud transcription for the hold that is being finished. Consumed by `record(_:seconds:cloud:)`.
    private var pendingCloud: Task<(heard: String, clean: String)?, Never>?
    private var pendingSeconds: Double?

    func endListening() {
        guard isListening else { return }
        isListening = false
        heldFor = heldSince.map { Date().timeIntervalSince($0) }
        heldSince = nil
        releasedAt = Date()
        guard voice == .listening else { pill.hide(); return }
        voice = .processing
        pill.showWorking()
        session?.endHold()
        // Safety net: never leave the pill up if something stalls.
        pillWatchdog?.cancel()
        pillWatchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(40))
            guard !Task.isCancelled else { return }
            self?.finishPill()
        }
        speech.stop()
        pendingSeconds = heldFor
        pendingDelivery = startDeliveryAnalysis(speech.lastAudioURL)
        keepAudioForSound(speech.lastAudioURL)
        if session != nil {
            // Session holds are judged on the on-device text. Nothing is sent to the cloud or kept.
            if let url = speech.lastAudioURL { try? FileManager.default.removeItem(at: url) }
            pendingCloud = nil
        } else {
            pendingCloud = startCloud(speech.lastAudioURL)
        }
    }

    // MARK: Coaching session

    /// Where today's session stands. Saved on this Mac, and starts over each day.
    @Published private(set) var sessionProgress: SessionProgress = {
        if let data = UserDefaults.standard.data(forKey: "clappin.sessionProgress.v1"),
           let saved = try? JSONDecoder().decode(SessionProgress.self, from: data),
           saved.day == SessionProgress.dayKey() { return saved }
        return .today()
    }()

    private func updateProgress(_ change: (inout SessionProgress) -> Void) {
        var next = sessionProgress.day == SessionProgress.dayKey() ? sessionProgress : .today()
        change(&next)
        sessionProgress = next
        if let data = try? JSONEncoder().encode(next) { UserDefaults.standard.set(data, forKey: "clappin.sessionProgress.v1") }
    }

    /// What the start button should offer, from what the user already did today.
    var sessionOffer: SessionOffer {
        let progress = sessionProgress.day == SessionProgress.dayKey() ? sessionProgress : .today()
        return SessionOffer(drills: CoachingPlan.drills(from: sentences.items), progress: progress)
    }

    private func watch(_ runner: SessionRunner) {
        runner.onEvent = { [weak self] event in
            guard let self else { return }
            switch event {
            case .started:
                if runner.isDaily { self.updateProgress { $0.started = true; $0.finished = false } }
            case .drillFinished(let id, let passed):
                if passed {
                    self.updateProgress { $0.passed.insert(id) }
                    self.profile.everPassedDrill = true
                }
            case .reachedSummary:
                if runner.isDaily { self.updateProgress { $0.finished = true } }
            }
        }
    }

    /// Opens today's session from the slips in your sentences. Picks up where the user left off, or retries what they missed.
    func startSession(returnTo: Screen = .wrapup) {
        let offer = sessionOffer
        if offer.kind == .done { updateProgress { $0 = .today() } }
        let runner = SessionRunner(drills: offer.drills, shortcutSpoken: profile.shortcutSpoken, returnTo: returnTo,
                                   lessonFor: { [weak self] in self?.lesson(for: $0) })
        watch(runner)
        // Resuming or retrying skips the overview. They have seen it already.
        if offer.kind == .resume || offer.kind == .retry { runner.start() }
        session = runner
        prepareLessons(for: offer.drills)
    }

    /// Practises one exercise on its own, from the Practice screen. It starts on the lesson for that drill.
    func practise(_ drill: Drill, returnTo: Screen = .practice) {
        let runner = SessionRunner(drills: [drill], shortcutSpoken: profile.shortcutSpoken,
                                   title: "Practice", returnTo: returnTo, isDaily: false,
                                   lessonFor: { [weak self] in self?.lesson(for: $0) })
        watch(runner)
        runner.start()
        session = runner
        prepareLessons(for: [drill])
    }

    // MARK: Lessons

    /// Lessons the model wrote for slips that have no hand-written one. Saved on this Mac so each is written once.
    @Published private(set) var lessons: [String: Lesson] = {
        guard let data = UserDefaults.standard.data(forKey: "clappin.lessons.v1"),
              let saved = try? JSONDecoder().decode([String: Lesson].self, from: data) else { return [:] }
        return saved
    }()
    /// Pattern ids whose lesson is being written right now.
    @Published private(set) var lessonsLoading: Set<String> = []

    /// What a drill teaches. Nil only for a slip whose lesson has not been written yet.
    func lesson(for drill: Drill) -> Lesson? {
        switch drill {
        case .fix(let pattern): LessonLibrary.curated(pattern.id) ?? lessons[pattern.id]
        case .filler(let word, _, _): LessonLibrary.filler(word)
        case .say, .vocab, .delivery: nil
        }
    }

    /// Starts writing any lesson that is missing, so it is ready by the time the drill opens.
    func prepareLessons(for drills: [Drill]) {
        guard ai.hasKey else { return }
        for drill in drills {
            guard case .fix(let pattern) = drill, lesson(for: drill) == nil, !lessonsLoading.contains(pattern.id) else { continue }
            lessonsLoading.insert(pattern.id)
            Task { [weak self] in
                guard let self else { return }
                if let lesson = try? await self.ai.lesson(for: pattern) {
                    self.lessons[pattern.id] = lesson
                    if let data = try? JSONEncoder().encode(self.lessons) { UserDefaults.standard.set(data, forKey: "clappin.lessons.v1") }
                }
                self.lessonsLoading.remove(pattern.id)
            }
        }
    }

    func endSession() {
        session = nil
    }

    /// Sends the recording to the cloud model straight away, so it is working while the on-device text settles.
    /// The temporary file is deleted once it has been read.
    private func startCloud(_ url: URL?) -> Task<(heard: String, clean: String)?, Never>? {
        let vocabulary = PersonalDictionary.all(profile) + ["Q3", "deck"]
        guard let url else { return nil }
        guard ai.hasKey else {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        keptAudio = (AIService.isDeveloper && ai.keepRecordings) ? Self.keepCopy(of: url) : nil
        let ai = self.ai
        let cleaner = ai.engine.cleaner
        return Task {
            defer { try? FileManager.default.removeItem(at: url) }
            guard let wav = try? Data(contentsOf: url), !wav.isEmpty else { return nil }
            return try? await ai.transcribeAndClean(wav: wav, vocabulary: vocabulary, cleaner: cleaner)
        }
    }

    // MARK: Demo transcripts (developer testing)

    struct DemoProgress: Equatable {
        var done: Int
        var total: Int
        var failed = 0
    }

    private struct DemoResult: Sendable {
        let id: UUID
        let cleaned: String?
        let issues: [Issue]?
        let failed: Bool
    }

    /// Set while demo entries are being cleaned and checked for slips.
    @Published private(set) var demoProgress: DemoProgress?
    /// The last thing the demo import has to say, shown under its buttons.
    @Published private(set) var demoNote: String?
    private var demoTask: Task<Void, Never>?

    /// Adds a transcript as if it had just been dictated, then cleans it and looks for slips, the same way dictation does.
    /// This lets a session be tried without speaking first.
    func importDemo(_ text: String) {
        // A cap keeps one careless import from sending thousands of calls.
        var budget = 6000
        let entries = DemoTranscript.parse(text).prefix { entry in
            budget -= DemoTranscript.wordCount(entry)
            return budget >= 0
        }.map { $0 }
        guard !entries.isEmpty else {
            demoNote = "No sentences found in that text."
            return
        }
        let added = sentences.importDemo(entries)
        updateReminder()
        let words = added.reduce(0) { $0 + DemoTranscript.wordCount($1.said) }
        guard ai.hasKey else {
            demoNote = AIService.isDeveloper
                ? "Added \(added.count) entries (\(words.formatted()) words). Add an OpenRouter key to find slips."
                : "Added \(added.count) entries (\(words.formatted()) words)."
            return
        }
        demoNote = "Added \(added.count) entries (\(words.formatted()) words)."
        analysePendingDemo()
    }

    /// Cleans and checks every demo entry that has not been checked yet, four at a time.
    func analysePendingDemo() {
        guard demoTask == nil, ai.hasKey else { return }
        let jobs = sentences.demoItems.filter { $0.issues == nil }.reversed().map { (id: $0.id, said: $0.said) }
        guard !jobs.isEmpty else { return }
        let total = jobs.count
        let ai = self.ai
        let model = ai.engine.cleaner ?? AIService.insightModel
        demoProgress = DemoProgress(done: 0, total: total)
        demoTask = Task { [weak self] in
            await withTaskGroup(of: DemoResult.self) { group in
                var next = 0
                while next < min(4, total) {
                    let job = jobs[next]
                    next += 1
                    group.addTask { await Self.analyse(job, ai: ai, model: model) }
                }
                while let result = await group.next() {
                    self?.applyDemo(result)
                    if !Task.isCancelled, next < total {
                        let job = jobs[next]
                        next += 1
                        group.addTask { await Self.analyse(job, ai: ai, model: model) }
                    }
                }
            }
            self?.finishDemo()
        }
    }

    nonisolated private static func analyse(_ job: (id: UUID, said: String), ai: AIService, model: String) async -> DemoResult {
        do {
            let cleaned = try await ai.cleanUp(job.said, model: model, timeout: 45)
            let text = cleaned.isEmpty ? job.said : cleaned
            var issues: [Issue] = []
            if DemoTranscript.wordCount(job.said) >= 6, text != job.said {
                issues = try await ai.findIssues(said: job.said, cleaned: text)
            }
            return DemoResult(id: job.id, cleaned: text, issues: issues, failed: false)
        } catch {
            return DemoResult(id: job.id, cleaned: nil, issues: nil, failed: true)
        }
    }

    private func applyDemo(_ result: DemoResult) {
        if let cleaned = result.cleaned { sentences.setCleaned(result.id, cleaned) }
        if let issues = result.issues { sentences.setIssues(result.id, issues) }
        guard var progress = demoProgress else { return }
        progress.done += 1
        if result.failed { progress.failed += 1 }
        demoProgress = progress
    }

    private func finishDemo() {
        let failed = demoProgress?.failed ?? 0
        let slips = sentences.demoItems.reduce(0) { $0 + ($1.issues?.count ?? 0) }
        let cancelled = demoTask?.isCancelled ?? false
        demoProgress = nil
        demoTask = nil
        if sentences.demoItems.isEmpty {
            demoNote = nil
        } else if cancelled {
            demoNote = "Stopped. Use Check again to finish."
        } else if failed > 0 {
            demoNote = "Found \(slips) slips. \(failed) entries could not be checked. Use Check again."
        } else {
            demoNote = "Done. Found \(slips) slips across \(sentences.demoItems.count) entries."
        }
    }

    func stopDemo() { demoTask?.cancel() }

    /// Removes imported demo entries. Real dictation is not touched.
    func removeDemo() {
        demoTask?.cancel()
        sentences.removeDemo()
        demoNote = nil
        updateReminder()
    }

    /// Bumps each time onboarding finishes, so the celebration plays once.
    @Published private(set) var celebrateToken = 0

    func finishOnboarding() {
        profile.onboarded = true
        screen = .today
        celebrateToken += 1
        ClapSound.play()
    }

    func resetOnboarding() {
        profile = Profile()
        onboardingStep = 0
    }
}
