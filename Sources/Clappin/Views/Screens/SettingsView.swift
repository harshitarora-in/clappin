import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

/// One scrolling page, seven sections. Every control saves the moment it changes.
struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var recorder = ShortcutRecorder()
    @State private var micName = SettingsView.currentMic()
    @State private var confirmDelete = false
    @State private var newWord = ""

    private var p: Profile { state.profile }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header
                shortcutsSection
                microphoneSection
                privacySection
                notificationsSection
                coachingSection
                dictionarySection
                accountSection
                DemoDataCard().id("demo-data")
                if AIService.isDeveloper {
                    AISettingsCard(ai: state.ai)
                }
                Text(AppVersion.label).font(.inter(12)).foregroundStyle(Theme.mute).frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(32).frame(maxWidth: 780, alignment: .leading)
            .frame(maxWidth: .infinity)   // fill the pane so the scrollbar sits at the window's right edge
            .thinScrollbar()
        }
        .onAppear {
            if state.focusDemoCard {
                state.focusDemoCard = false
                DispatchQueue.main.async { withAnimation { proxy.scrollTo("demo-data", anchor: .top) } }
            }
            recorder.onCapture = { cs in
                var s = state.profile
                if cs.keyCode == 63 && cs.modifierOnly { s.shortcut = .fn } else { s.customShortcut = cs; s.shortcut = .custom }
                state.profile = s
                state.configureHotkey()
            }
            state.probeShortcuts()
            micName = Self.currentMic()
        }
        .onDisappear { stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            micName = Self.currentMic()
        }
        .confirmationDialog("Delete every saved sentence?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete all", role: .destructive) { state.sentences.clearAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes what you said from this Mac. It can't be undone.")
        }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Settings").font(.sora(28, .bold)).foregroundStyle(Theme.deep)
            Text("Everything here saves the moment you change it.").font(.inter(14)).foregroundStyle(Theme.mute)
        }
    }

    // MARK: 1 Shortcuts

    private var shortcutsSection: some View {
        section("keyboard", "Shortcuts", "How you start and stop talking.") {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Shortcut").font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                    shortcutDetail
                }
                Spacer(minLength: 12)
                changeShortcut
            }
            .padding(16)
            Divider()
            row("Floating wave", "A small wave near the bottom of your screen while you hold the shortcut.") {
                Toggle("", isOn: $state.profile.showPill).labelsHidden().toggleStyle(.switch).tint(Theme.primary)
            }
            Divider()
            row("Type what I say", "Your cleaned-up words appear wherever your cursor is, in any app. The original stays in Clappin.") {
                Toggle("", isOn: $state.profile.typeIntoApps).labelsHidden().toggleStyle(.switch).tint(Theme.primary)
            }
            if p.typeIntoApps {
                Divider()
                PermissionRow(title: "Typing (Accessibility)", detail: "Lets Clappin type into the app you are using. Without it, your words are left on the clipboard.",
                              state: state.accessibilityState) { state.requestAccessibility() }
            }
            Divider()
            PermissionRow(title: "Shortcut (Input Monitoring)", detail: "Lets modifier-key shortcuts such as fn work in every app.",
                          state: state.shortcutState) { state.requestShortcut() }
        }
    }

    /// "Hold fn and speak." with the keys in bold. While recording, it shows what you are pressing.
    @ViewBuilder private var shortcutDetail: some View {
        if recorder.isRecording {
            Text(recorder.heldKeys.isEmpty ? "Press the key or combo you want. Esc cancels." : recorder.heldKeys.joined(separator: " "))
                .font(.inter(12.5, .semibold)).foregroundStyle(Theme.markInk)
            if let problem = recorder.problem {
                Text(problem).font(.inter(12.5)).foregroundStyle(Theme.markInk)
            }
        } else {
            (Text("Hold ").foregroundColor(Theme.mute)
             + Text(p.shortcutSpoken).fontWeight(.semibold).foregroundColor(Theme.deep)
             + Text(" and speak. Let go to stop.").foregroundColor(Theme.mute))
                .font(.inter(12.5))
        }
    }

    /// One Change button: pick a built-in shortcut or record your own.
    @ViewBuilder private var changeShortcut: some View {
        if recorder.isRecording {
            Button("Cancel") { stopRecording() }.buttonStyle(.pill(.chip))
        } else {
            Menu {
                Button("Hold fn") { state.profile.shortcut = .fn }
                    .disabled(!(state.shortcutAvailability[.fn] ?? true))
                Button("Hold ⌃ ⌥ Space") { state.profile.shortcut = .ctrlOptSpace }
                    .disabled(!(state.shortcutAvailability[.ctrlOptSpace] ?? true))
                Divider()
                Button("Record your own…") { startRecording() }
            } label: {
                Text("Change")
            }
            .menuStyle(.button).menuIndicator(.hidden)
            .buttonStyle(.pill(.chip))
            .fixedSize()
        }
    }

    private func startRecording() {
        state.hotkey.teardown()   // our own hot key would otherwise swallow the combo you're trying to record
        recorder.start()
    }

    private func stopRecording() {
        guard recorder.isRecording else { return }
        recorder.stop()
        state.configureHotkey()
    }

    // MARK: 2 Microphone

    private var microphoneSection: some View {
        section("mic", "Microphone", "What Clappin listens with.") {
            row("Input", "Clappin follows the microphone your Mac is using, so switching headphones just works.") {
                HStack(spacing: 12) {
                    Text("Auto-detect (\(micName))").font(.inter(13, .medium)).foregroundStyle(Theme.deep).lineLimit(1)
                    Button("Change") { Self.openSoundSettings() }.buttonStyle(.pill(.chip))
                }
            }
            Divider()
            PermissionRow(title: "Microphone and speech", detail: "Clappin listens and transcribes only while you hold your shortcut.",
                          state: state.micState) {
                state.micState == .denied ? Permissions.openSettings("Privacy_Microphone") : state.requestMic()
            }
        }
    }

    private static func currentMic() -> String {
        AVCaptureDevice.default(for: .audio)?.localizedName ?? "no microphone found"
    }

    private static func openSoundSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension") { NSWorkspace.shared.open(url) }
    }

    // MARK: 3 Privacy

    private var privacySection: some View {
        section("shield", "Privacy", "What leaves your Mac, and what stays.") {
            row("Your voice",
                state.ai.hasKey
                    ? "While you hold the shortcut, your recording goes to a cloud model, with your key, to be transcribed and cleaned. It is deleted from this Mac right after. Clappin keeps only the text."
                    : "While you hold the shortcut, your words are written down on this Mac. The recording never leaves it, and is deleted right after. Clappin keeps only the text.") {
                Text("Never saved").font(.inter(12.5, .semibold)).foregroundStyle(Theme.primary)
            }
            Divider()
            row("Online help",
                "Lets Clappin score pronunciation sound by sound and tidy your sentences without a key of your own. It sends a practice recording to the sound check, and the text of a sentence (never a recording) to the tidy-up. Needs internet, and has a daily limit.") {
                Toggle("", isOn: $state.profile.onlineHelp).labelsHidden().toggleStyle(.switch).tint(Theme.primary)
            }
            Divider()
            row("Your sentences", "Saved only on this Mac. \(state.sentences.items.count.formatted()) saved so far.") {
                Button("Delete all…") { confirmDelete = true }
                    .buttonStyle(.pill(.chip)).disabled(state.sentences.items.isEmpty)
            }
            Divider()
            row("Pronunciation practice",
                (AzureSpeech.isConfigured
                    ? "Your recording of a practice word or sentence is sent to Microsoft Azure to be scored, then deleted from this Mac. Everyday dictation is never sent there."
                    : state.profile.onlineHelp
                        ? "Your recording of a practice word or sentence is sent to Clappin's online sound check (Microsoft Azure) to be scored sound by sound, then deleted from this Mac. Everyday dictation is never sent there."
                        : "Scored on this Mac from the sound of your voice. Nothing is sent anywhere.")
                + (state.azureNote.map { " Last try: " + $0 } ?? "")) {
                Text(AzureSpeech.isConfigured ? "Azure" : state.profile.onlineHelp ? "Online" : "On this Mac")
                    .font(.inter(12.5, .semibold)).foregroundStyle(Theme.primary)
            }
            Divider()
            row("AI cleanup",
                state.ai.hasKey ? "On. Each sentence's recording is sent to OpenRouter, with your key, to write it down and tidy it."
                : state.profile.onlineHelp ? "On. The text of each sentence, never the recording, is sent to Clappin's online tidy-up to clean it. No key needed."
                : "Off. Nothing is sent to OpenRouter.") {
                Text(state.canTidy ? "On" : "Off")
                    .font(.inter(12.5, .semibold)).foregroundStyle(state.canTidy ? Theme.primary : Theme.mute)
            }
        }
    }

    // MARK: 5 Notifications

    private var notificationsSection: some View {
        section("bell", "Notifications", "When Clappin reminds you.") {
            row("Session reminder",
                p.sessionTime != nil ? "Sent at your session time. Change it under Coaching." : "Pick a session time under Coaching first.") {
                Text(p.sessionTime.map { "\($0.label) · \(Self.hourLabel($0.hour))" } ?? "Not set")
                    .font(.inter(13, .medium)).foregroundStyle(Theme.deep)
            }
            Divider()
            PermissionRow(title: "Notifications", detail: "Only for your session reminder.",
                          state: state.notificationState) {
                state.notificationState == .denied ? Permissions.openSettings("Privacy_Notifications") : state.requestNotifications()
            }
        }
    }

    private static func hourLabel(_ hour: Int) -> String {
        let h = hour % 12 == 0 ? 12 : hour % 12
        return "\(h) \(hour < 12 ? "am" : "pm")"
    }

    // MARK: 6 Coaching

    private var coachingSection: some View {
        section("sparkles", "Coaching", "When your session happens and how much it has to work with.") {
            SessionTimePicker(selection: $state.profile.sessionTime).padding(16)
            Divider()
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Voice for \u{201C}Hear it\u{201D}").font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                        Text("The English you hear when Clappin says a word or sentence. Using: \(SoundPlayer.describe(p.accent)).")
                            .font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    SegmentedChoice(options: Accent.allCases, label: { $0.label }, selection: accentBinding).frame(width: 300)
                }
                HStack(spacing: 10) {
                    Button { state.player.say(p.accent.sample) } label: { Label("Hear it", systemImage: "speaker.wave.2") }
                        .buttonStyle(.pill(.chip))
                    Button("Get better voices") { Self.openSpokenContent() }.buttonStyle(.pill(.chip))
                    Text("Download an Enhanced or Premium voice in System Settings, under Accessibility, Spoken Content.")
                        .font(.inter(11.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            Divider()
            row("How much you talk in a day",
                "\(volume.detail). Clappin needs about \(volume.dailyMinimumWords) words from you a day to build a session worth doing.") {
                SegmentedChoice(options: Array(TalkVolume.allCases), label: { $0.label }, selection: volumeBinding)
                    .frame(width: 340)
            }
            Divider()
            row("First session", "Opens once you've spoken \(SentenceStore.unlockWords.formatted()) words.") {
                let total = state.sentences.totalWords
                Text(total >= SentenceStore.unlockWords ? "Unlocked" : "\(total.formatted()) / \(SentenceStore.unlockWords.formatted())")
                    .font(.inter(13, .semibold)).foregroundStyle(total >= SentenceStore.unlockWords ? Theme.primary : Theme.deep)
                    .monospacedDigit()
            }
        }
    }

    private var accentBinding: Binding<Accent> {
        Binding(get: { p.accent }, set: { state.profile.accent = $0; state.player.accent = $0 })
    }

    private static func openSpokenContent() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent") { NSWorkspace.shared.open(url) }
    }

    private var volume: TalkVolume { p.talkVolume ?? .moderate }
    private var volumeBinding: Binding<TalkVolume> {
        Binding(get: { volume }, set: { state.profile.talkVolume = $0 })
    }

    // MARK: 7 Dictionary

    private var dictionarySection: some View {
        section("character.book.closed", "Dictionary", "Names and words Clappin should always spell this way.") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    TextField("Add a name or word, such as Priya", text: $newWord)
                        .textFieldStyle(.plain).font(.inter(14))
                        .padding(.horizontal, 12).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.side))
                        .onSubmit(addWord)
                    Button("Add", action: addWord)
                        .buttonStyle(.pill(.chip))
                        .disabled(newWord.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if p.dictionary.isEmpty {
                    Text("Nothing added yet. Your name is always included.")
                        .font(.inter(12.5)).foregroundStyle(Theme.mute)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8, alignment: .leading)],
                              alignment: .leading, spacing: 8) {
                        ForEach(p.dictionary, id: \.self) { word in
                            HStack(spacing: 6) {
                                Text(word).font(.inter(13, .semibold)).foregroundStyle(Theme.deep).lineLimit(1)
                                Spacer(minLength: 0)
                                Button { removeWord(word) } label: {
                                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                                }
                                .buttonStyle(.plain).foregroundStyle(Theme.mute)
                            }
                            .padding(.horizontal, 12).frame(height: 32)
                            .background(Capsule().fill(Theme.side))
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func addWord() {
        let word = newWord.trimmingCharacters(in: .whitespacesAndNewlines)
        newWord = ""
        guard !word.isEmpty, !p.dictionary.contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) else { return }
        state.profile.dictionary.append(word)
    }

    private func removeWord(_ word: String) {
        state.profile.dictionary.removeAll { $0 == word }
    }

    // MARK: 8 Account

    private var accountSection: some View {
        section("person.crop.circle", "Account", "You and what you're working on.") {
            row("Name", nil) {
                TextField("", text: $state.profile.name, prompt: Text("Your name").foregroundColor(Theme.mute.opacity(0.6)))
                    .textFieldStyle(.plain).font(.inter(14)).foregroundColor(Theme.deep).tint(Theme.mark)
                    .padding(.horizontal, 16).frame(width: 240, height: 38)
                    .background(Capsule().fill(Theme.side))
            }
            Divider()
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Goals").font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                    Text("Pick up to three. The first is your main focus.").font(.inter(12.5)).foregroundStyle(Theme.mute)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(GoalID.allCases.filter { $0 != .custom || p.goals.contains(.custom) }) { goalChip($0) }
                }
            }
            .padding(16)
            Divider()
            row("Start over", "Go through the welcome questions again. This clears your answers.") {
                Button("Run onboarding again") { state.resetOnboarding() }.buttonStyle(.pill(.outline))
            }
            Divider()
            row("Get started guide", state.profile.guideHidden ? "Hidden on Today. Bring it back any time." : "Shown on Today until you finish it.") {
                if state.profile.guideHidden {
                    Button("Show the guide") { state.profile.guideHidden = false }.buttonStyle(.pill(.outline))
                }
            }
        }
    }

    private func goalChip(_ goal: GoalID) -> some View {
        let rank = p.goals.firstIndex(of: goal)
        let label = goal == .custom && !p.customGoal.isEmpty ? p.customGoal : goal.label
        return Button { toggle(goal) } label: {
            HStack(spacing: 6) {
                if let rank { Text("\(rank + 1)").font(.sora(11, .bold)) }
                Text(label).font(.inter(13, .semibold)).lineLimit(1)
            }
            .foregroundStyle(rank == nil ? Theme.deep : Theme.cream)
            .padding(.horizontal, 14).frame(maxWidth: .infinity).frame(height: 34)
            .background(Capsule().fill(rank == nil ? Theme.side : Theme.deep))
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ goal: GoalID) {
        if let i = state.profile.goals.firstIndex(of: goal) {
            if state.profile.goals.count > 1 { state.profile.goals.remove(at: i) }   // always keep at least one
        } else if state.profile.goals.count < 3 {
            state.profile.goals.append(goal)
        }
    }

    // MARK: Building blocks

    private func section<Content: View>(_ icon: String, _ title: String, _ detail: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.primary)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.tint))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.sora(17, .bold)).foregroundStyle(Theme.deep)
                    Text(detail).font(.inter(12.5)).foregroundStyle(Theme.mute)
                }
            }
            VStack(alignment: .leading, spacing: 0) { content() }
                .card(padding: 8)
        }
    }

    private func row<Trailing: View>(_ title: String, _ detail: String?, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                if let detail {
                    Text(detail).font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            trailing()
        }
        .padding(16)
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
                Text("Uses OpenRouter. Gemini hears the audio you dictate. The text models only see text. Your key stays in the macOS Keychain.")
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
                label("Dictation engine (testing)")
                SegmentedChoice(options: CleanupEngine.allCases, label: { $0.label }, selection: $ai.engine)
Text("Gemini always hears the audio. The second name cleans the text. Each sentence is saved with its engine and timing. Dictation uses this choice, not the model below.")
                    .font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                label("Test recordings")
                HStack(spacing: 12) {
                    Toggle("", isOn: $ai.keepRecordings).labelsHidden().toggleStyle(.switch).tint(Theme.primary)
                    Text("Keep each recording on this Mac")
                        .font(.inter(13.5, .semibold)).foregroundStyle(Theme.deep)
                }
                Text("Saved in Application Support/Clappin/Recordings, named after each sentence, so models can be compared on identical audio. Off by default. Delete the folder when you finish testing.")
                    .font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                label("Model for Test it")
                HStack(spacing: 10) {
                    TextField("", text: $ai.model, prompt: Text("provider/model").foregroundColor(Theme.mute.opacity(0.6)))
                        .textFieldStyle(.plain).font(.inter(14)).foregroundColor(Theme.deep)
                        .padding(.horizontal, 14).frame(height: 38)
                        .background(Capsule().fill(Theme.side))
                    Menu("Presets") {
                        ForEach(AIService.presets, id: \.slug) { p in Button(p.label) { ai.model = p.slug } }
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                    .font(.inter(13, .semibold)).foregroundStyle(Theme.deep)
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

/// Developer testing: add a transcript instead of speaking, so Wrap-up, Practice and sessions can be tried straight away.
struct DemoDataCard: View {
    @EnvironmentObject var state: AppState
    @State private var choosing = false
    @State private var pasting = false
    @State private var pasted = ""
    @State private var fileError: String?

    private var demo: [Sentence] { state.sentences.demoItems }
    private var demoWords: Int { demo.reduce(0) { $0 + $1.words } }
    private var slips: Int { demo.reduce(0) { $0 + ($1.issues?.count ?? 0) } }
    private var unchecked: Int { demo.filter { $0.issues == nil }.count }
    private var busy: Bool { state.demoProgress != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Demo transcripts").font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                Text(AIService.isDeveloper
                     ? "Add words without speaking, to try Wrap-up, Practice and sessions. Each line becomes a sentence from today. It is cleaned with the dictation engine's text model and checked for slips, the same as real dictation. Only text is sent."
                     : "Add words without speaking, to try Wrap-up, Practice and sessions. Each line becomes a sentence from today, and its filler words are counted. Nothing is sent anywhere.")
                    .font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button("Load sample · \(sampleWords.formatted()) words") { state.importDemo(DemoTranscript.sample) }
                Button("Choose file…") { choosing = true }
                Button("Paste text…") { pasting = true }
            }
            .buttonStyle(.pill(.chip)).disabled(busy)

            if let progress = state.demoProgress {
                VStack(alignment: .leading, spacing: 8) {
                    ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1))).tint(Theme.primary)
                    HStack {
                        Text("Cleaning and checking \(progress.done) of \(progress.total)")
                            .font(.inter(12.5, .semibold)).foregroundStyle(Theme.deep).monospacedDigit()
                        Spacer()
                        Button("Stop") { state.stopDemo() }.buttonStyle(.pill(.chip))
                    }
                }
            } else if !demo.isEmpty {
                HStack(spacing: 12) {
                    Text("\(demo.count) demo entries · \(demoWords.formatted()) words · \(slips) slips found")
                        .font(.inter(12.5, .semibold)).foregroundStyle(Theme.deep)
                    Spacer()
                    if AIService.isDeveloper, unchecked > 0, state.ai.hasKey {
                        Button("Check again") { state.analysePendingDemo() }.buttonStyle(.pill(.chip))
                    }
                    Button("Remove demo data") { state.removeDemo() }.buttonStyle(.pill(.chip))
                }
            }

            if let note = fileError ?? state.demoNote {
                Text(note).font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            }
            if AIService.isDeveloper, !state.ai.hasKey {
                Text("Add an OpenRouter key above to clean the entries and find slips.")
                    .font(.inter(12.5)).foregroundStyle(Theme.markInk)
            }
        }
        .card(padding: 22)
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.plainText, .text]) { result in
            fileError = nil
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    state.importDemo(text)
                } else {
                    fileError = "That file could not be read as text."
                }
            case .failure(let error):
                fileError = error.localizedDescription
            }
        }
        .sheet(isPresented: $pasting) { pasteSheet }
    }

    private var sampleWords: Int { DemoTranscript.parse(DemoTranscript.sample).reduce(0) { $0 + DemoTranscript.wordCount($1) } }

    private var pasteSheet: some View {
        let count = DemoTranscript.parse(pasted).count
        return VStack(alignment: .leading, spacing: 14) {
            Text("Paste a transcript").font(.sora(18, .bold)).foregroundStyle(Theme.deep)
            Text("One thought per line works best. Long paragraphs are cut at the end of a sentence.")
                .font(.inter(13)).foregroundStyle(Theme.mute)
            TextEditor(text: $pasted)
                .font(.inter(13)).scrollContentBackground(.hidden)
                .padding(10).frame(minHeight: 260)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.side))
            HStack {
                Spacer()
                Button("Cancel") { pasting = false }.buttonStyle(.pill(.chip))
                Button(count == 0 ? "Add" : "Add \(count) entries") {
                    state.importDemo(pasted)
                    pasted = ""
                    pasting = false
                }
                .buttonStyle(.pill(.primary)).disabled(count == 0)
            }
        }
        .padding(24).frame(width: 580).background(Theme.cream)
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
                Text("Allowed").font(.inter(12.5, .semibold)).foregroundStyle(Theme.primary)
            } else {
                Button(state == .denied ? "Open Settings" : "Allow", action: action).buttonStyle(.pill(.chip))
            }
        }
        .padding(16)
    }
}
