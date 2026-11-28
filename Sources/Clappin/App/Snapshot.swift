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
        // Snapshots write settings while they run. Put the real ones back at the end.
        let savedDefaults = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]

        let state = AppState()
        state.profile = Profile(name: "Harshit", goals: [.pitch, .fillers], customGoal: "",
                                wheres: [], otherWhere: "", feedbackLanguage: .hinglish,
                                speakAs: .hinglish, reminderHour: 19, shortcutTested: true, onboarded: false)

        state.profile.sessionTime = .evening
        state.profile.talkVolume = .moderate
        for step in 0...OB.last {
            state.onboardingStep = step
            render(OnboardingView().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/onboarding-\(step + 1).png")
        }
        render(HowItWorksStep().environment(\.isSnapshot, true).frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.cream), to: "\(dir)/how.png")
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
        // A profile saved before goals were asked for: Today offers the picker instead of an empty card.
        let savedGoals = state.profile.goals
        state.profile.goals = []
        state.screen = .today
        render(MainShell().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/today-no-goals.png")
        state.profile.goals = savedGoals
        // Settings scrolls (ScrollView doesn't render offscreen), so draw the AI card on its own.
        render(AISettingsCard(ai: state.ai).padding(40).frame(width: 720).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Theme.cream), to: "\(dir)/ai-card.png")
        // Daily Wrap-up with a day of sample sentences (preview store: never written to disk).
        let samples: [(String, String?, Double)] = [
            ("So basically, the numbers look good.", "The numbers look good.", 4.2),
            ("I am wanting you to, like, write the email.", "Write a clear email I can send.", 6.8),
            ("We can maybe schedule the call tomorrow.", "Let's schedule the call for tomorrow.", 4.1),
            ("Um, can you fix the login bug?", "Can you fix the login bug?", 3.0)
        ]
        let previewItems = samples.enumerated().map { i, s in
            Sentence(id: UUID(), at: Date().addingTimeInterval(Double(-i * 300)), said: s.0, seconds: s.2,
                     cleaned: s.1, fillers: Fillers.found(in: s.0), cleanError: nil)
        }
        render(WrapUpView(store: SentenceStore(preview: previewItems)).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/wrapup.png")
        // Practice, with slips that repeat, and again with nothing to practise.
        func slip(_ said: String, _ better: String, _ rule: String) -> Issue { Issue(kind: .grammar, said: said, better: better, rule: rule) }
        let practiceRows: [(String, [Issue])] = [
            ("Um, there is less people on the team now, basically.", [slip("less people", "fewer people", "Fewer or less")]),
            ("Uh, we have less bugs this month, actually.", [slip("less bugs", "fewer bugs", "Fewer or less")]),
            ("We have less meetings now, you know.", [slip("less meetings", "fewer meetings", "Fewer or less")]),
            ("Ravi and me is going to review it, basically.", [slip("Ravi and me is", "Ravi and I are", "Subject and verb agreement")]),
            ("The team are happy, but he don't like it, actually.", [slip("he don't", "he doesn't", "Subject and verb agreement")]),
            ("The informations in the dashboard is old, um.", [slip("The informations", "The information", "Uncountable nouns")])
        ]
        let practiceItems = practiceRows.enumerated().map { i, row in
            Sentence(id: UUID(), at: Date().addingTimeInterval(Double(-i * 60)), said: row.0, seconds: 5,
                     cleaned: row.0, fillers: Fillers.found(in: row.0), cleanError: nil, issues: row.1)
        }
        render(PracticeView(store: SentenceStore(preview: practiceItems)).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/practice.png")
        render(PracticeView(store: SentenceStore(preview: [])).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/practice-empty.png")
        render(DemoDataCard().environmentObject(state).padding(40).frame(width: 720).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Theme.cream), to: "\(dir)/demo-card.png")
        // Progress with insights, from a demo day of sentences.
        let sample = DemoTranscript.parse(DemoTranscript.sample)
        let measured = DeliveryStats(duration: 14, span: 12.5, speaking: 9.5, pauseCount: 3, longPauseCount: 0, longestPause: 0.8,
                                     pauseShare: 0.2, pitchRange: 3.2, endingsChecked: 4, risingEnds: 3, fade: -2, level: -24, words: 32)
        let progressItems = sample.enumerated().map { i, text -> Sentence in
            var s = Sentence(id: UUID(), at: Date().addingTimeInterval(Double(-(i % 12) * 86_400 - i * 20)), said: text,
                             seconds: DemoTranscript.seconds(for: text), cleaned: text, fillers: Fillers.found(in: text),
                             cleanError: nil, issues: [], demo: true)
            if i % 9 == 0 { s.delivery = measured }
            if let row = practiceRows.first(where: { text.hasPrefix($0.0.prefix(12)) }) { s.issues = row.1 }
            if i % 7 == 1 { s.issues = [slip("less people", "fewer people", "Fewer or less")] }
            if i % 11 == 3 { s.issues = [slip("Ravi and me is", "Ravi and I are", "Subject and verb agreement")] }
            return s
        }
        render(ProgressScreen(store: SentenceStore(preview: progressItems)).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/progress.png")
        // Vocabulary and delivery drills.
        let more = SessionRunner(drills: [.vocab(word: "good", uses: 6, sample: "The meeting was good and the plan looks fine."),
                                          .delivery(topic: CoachingPlan.deliveryTopics[0])],
                                 shortcutSpoken: "Right ⌘", lessonFor: { state.lesson(for: $0) })
        func shot2(_ name: String) {
            render(SessionView(runner: more).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/\(name).png")
        }
        more.start()
        shot2("vocab-lesson")
        more.next()
        more.receive("The meeting was good and the plan looks fine")
        shot2("vocab-miss")
        more.receive("The meeting was productive and the plan looks fine")
        more.skip()
        shot2("delivery-lesson")
        more.next()
        var stats = measured
        stats.words = 32
        stats.activity = (0..<50).map { i in ![12, 13, 14, 30, 31].contains(i) }
        stats.contour = (0..<50).map { i in ([12, 13, 14, 30, 31].contains(i)) ? nil : 3 * sin(Double(i) / 4) }
        more.receive("Today I worked on the onboarding flow and talked to three customers about the pricing page and what they want", delivery: stats)
        shot2("delivery-result")
        state.screen = .today
        state.profile.customShortcut = CustomShortcut(keyCode: 54, carbonModifiers: 0, keys: ["Right ⌘"], modifierOnly: true)
        state.profile.shortcut = .custom
        state.shortcutState = .granted
        render(MainShell().environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/today-ready.png")
        // The finish-line celebration, one frame 1.4s in, over the Today screen.
        state.screen = .today
        render(ZStack {
            MainShell().environmentObject(state).environment(\.isSnapshot, true)
            ClapScene(t: 1.4, duration: ClapCelebration.duration)
        }, to: "\(dir)/clap.png")
        // Coaching session: overview, a drill after a miss, and the summary.
        let agreement = Pattern(id: "agreement", title: "Subject and verb agreement", kind: .grammar,
                                examples: [.init(said: "Me and Ravi is handling", better: "Ravi and I are handling",
                                                 sentence: "Me and Ravi is handling the vendor call.")], count: 4)
        let fewer = Pattern(id: "fewer-less", title: "Fewer or less", kind: .grammar,
                            examples: [.init(said: "there's less people on it", better: "there are fewer people on it",
                                             sentence: "there's less people on it than last week.")], count: 4)
        let runner = SessionRunner(drills: [.fix(agreement), .fix(fewer), .filler(word: "uh", timesBefore: 6, wordsBefore: 240),
                                            .say(word: "particularly", uses: 5, unclear: 2)],
                                   shortcutSpoken: "Right ⌘", lessonFor: { state.lesson(for: $0) })
        func shot(_ name: String) {
            render(SessionView(runner: runner).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/\(name).png")
        }
        shot("session-overview")
        runner.start()
        shot("session-lesson")
        runner.next()
        runner.receive("Me and Ravi is handling")
        shot("session-drill")
        runner.receive("Ravi and I are handling")
        runner.next()
        runner.receive("Ravi and I are reviewing the plan")
        runner.next()
        runner.receive("She doesn't have time this week")
        runner.next()
        shot("session-recap")
        runner.skip(); runner.skip(); runner.skip()
        shot("session-sound-lesson")
        runner.next()
        runner.receive("particle he", confidence: ["particle": 0.4])
        shot("session-sound-drill")
        runner.receive("analysis", pronunciation: AzureSpeech.Result(recognized: "Analysis.", accuracy: 0, completeness: 0, words: [
            .init(word: "particularly", accuracy: 0, error: "Omission", phonemes: [])]))
        shot("session-sound-wrongword")
        runner.tryAgain()
        runner.receive("particularly", stress: StressResult(verdict: .wrong(heard: 3), beatsHeard: 5, beatsExpected: 5, expectedStress: 2,
                                                            weights: [0.3, 0.5, 1.0, 0.45, 0.25]))
        shot("session-sound-stress")
        let scored = AzureSpeech.Result(recognized: "particularly", accuracy: 88, completeness: 100, words: [
            .init(word: "particularly", accuracy: 88, error: "None", phonemes: [
                .init(phoneme: "p", accuracy: 96), .init(phoneme: "er", accuracy: 58), .init(phoneme: "t", accuracy: 90),
                .init(phoneme: "ih", accuracy: 82), .init(phoneme: "k", accuracy: 95), .init(phoneme: "y", accuracy: 70),
                .init(phoneme: "ax", accuracy: 92), .init(phoneme: "l", accuracy: 64), .init(phoneme: "iy", accuracy: 97)])],
            prosody: .init(score: 72, monotone: true, unexpectedBreaks: [], missingBreaks: []))
        runner.receive("particularly", pronunciation: scored)
        shot("session-sound-pass")
        runner.skip()
        shot("session-summary")
        // The case from the screenshot: Azure heard nothing, and the on-device text said the same word.
        let unheard = SessionRunner(drills: [.say(word: "wednesday", uses: 2, unclear: 0)], shortcutSpoken: "Right ⌘",
                                    lessonFor: { state.lesson(for: $0) })
        unheard.start(); unheard.next()
        unheard.receive("Wednesday", pronunciation: AzureSpeech.Result(recognized: ".", accuracy: 0, completeness: 0, words: [
            .init(word: "wednesday", accuracy: 0, error: "Omission", phonemes: [])]))
        render(SessionView(runner: unheard).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/session-sound-unheard.png")
        // A sentence try: which words to push, which to keep quick, and the rhythm score.
        unheard.tryAgain()
        unheard.receive("Wednesday", pronunciation: AzureSpeech.Result(recognized: "Wednesday.", accuracy: 96, completeness: 100, words: [
            .init(word: "Wednesday", accuracy: 96, error: "None", phonemes: [.init(phoneme: "w", accuracy: 95)])]))
        unheard.next()
        let sentenceScore = AzureSpeech.Result(recognized: "Let's meet on Wednesday morning.", accuracy: 95, completeness: 100, words: [
            .init(word: "Wednesday", accuracy: 97, error: "None", phonemes: [.init(phoneme: "w", accuracy: 96)])],
            prosody: .init(score: 77, monotone: false, unexpectedBreaks: [], missingBreaks: []))
        let emphasis: [WordEmphasis] = [
            WordEmphasis(id: 0, word: "Let's", weight: 0.8, role: .fine),
            WordEmphasis(id: 1, word: "meet", weight: 0.05, role: .push),
            WordEmphasis(id: 2, word: "on", weight: 0.95, role: .quick),
            WordEmphasis(id: 3, word: "Wednesday", weight: 0.3, role: .push),
            WordEmphasis(id: 4, word: "morning", weight: 0.9, role: .fine)]
        unheard.receive("Let's meet on Wednesday morning", pronunciation: sentenceScore, emphasis: emphasis)
        render(SessionView(runner: unheard).environmentObject(state).environment(\.isSnapshot, true), to: "\(dir)/session-sound-sentence.png")
        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        UserDefaults.standard.setPersistentDomain(savedDefaults, forName: Bundle.main.bundleIdentifier ?? "")
        print("snapshots written to \(dir)")
        exit(0)
    }

    private static func render<V: View>(_ view: V, to path: String) {
        let tall = path.hasSuffix("session-sound-pass.png") || path.hasSuffix("progress.png") || path.hasSuffix("session-sound-sentence.png")
        let r = ImageRenderer(content: view.frame(width: 1280, height: tall ? 1500 : 800))
        r.scale = 1
        guard let cg = r.cgImage else { print("render failed: \(path)"); return }
        let rep = NSBitmapImageRep(cgImage: cg)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
