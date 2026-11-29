import SwiftUI

/// Today's coaching session, shown over the main column. An overview, then for each drill a short lesson,
/// a few tries and a recap, then a summary of what to remember.
struct SessionView: View {
    @EnvironmentObject var state: AppState
    @ObservedObject var runner: SessionRunner
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            stepList
                .frame(width: 260)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Theme.side.opacity(0.6))
            Group {
                if isSnapshot { page }
                else { ScrollView { page.thinScrollbar() } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.cream)
    }

    private var page: some View {
        content
            .frame(maxWidth: 700, alignment: .topLeading)
            .padding(.horizontal, 40).padding(.vertical, 36)
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: Step list

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(text: runner.title)
                .padding(.bottom, 14)
            stepRow(title: "Overview", detail: nil, done: runner.step != .overview, current: runner.step == .overview)
            ForEach(Array(runner.drills.enumerated()), id: \.element.id) { index, drill in
                stepRow(title: drill.title, detail: drill.kindLabel,
                        done: runner.passed.contains(drill.id) || runner.score[drill.id] != nil,
                        current: runner.step == .drill(index))
            }
            stepRow(title: "Summary", detail: nil, done: false, current: runner.step == .summary)
            Spacer(minLength: 0)
            Button { state.player.stop(); state.endSession() } label: {
                Text("Exit session").font(.inter(13, .semibold)).foregroundStyle(Theme.deep)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 4)
        }
        .padding(.horizontal, 22).padding(.top, 46).padding(.bottom, 30)
    }

    private func stepRow(title: String, detail: String?, done: Bool, current: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : (current ? "circle.inset.filled" : "circle"))
                .font(.system(size: 13))
                .foregroundStyle(done ? Theme.primary : (current ? Theme.mark : Theme.mute))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.inter(13.5, current ? .semibold : .medium)).foregroundStyle(current ? Theme.deep : Theme.ink)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail).font(.inter(11)).foregroundStyle(Theme.mute)
                }
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(current ? Theme.panel : .clear))
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        switch runner.step {
        case .overview: overview
        case .drill(let index): drillPage(index)
        case .summary: summary
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .bottom, spacing: 18) {
                MascotView(pose: .coach, size: 130)
                coachLine("Each one starts with a short lesson from your own words, so you know why it went wrong. Then you try it out loud.")
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("\(runner.drills.count) \(runner.drills.count == 1 ? "thing" : "things") from your words")
                    .font(.sora(30, .bold)).tracking(-0.8).foregroundStyle(Theme.deep)
                Text("About two minutes each. You can hear every sentence before you say it.")
                    .font(.inter(15)).foregroundStyle(Theme.mute)
            }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(runner.drills) { drill in
                    HStack(spacing: 12) {
                        tag(drill.kindLabel)
                        Text(drill.title).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep)
                    }
                }
            }
            .padding(20).frame(maxWidth: 520, alignment: .leading)
            .card(padding: 0)
            Button("Start") { runner.start() }
                .buttonStyle(.pill(.primary, minWidth: 180))
                .disabled(runner.drills.isEmpty)
            if runner.drills.isEmpty {
                Text("Nothing to practise yet. Keep talking, and Clappin will find the things that repeat.")
                    .font(.inter(13)).foregroundStyle(Theme.mute)
            }
        }
    }

    private func drillPage(_ index: Int) -> some View {
        let drill = runner.drills[index]
        return VStack(alignment: .leading, spacing: 20) {
            switch runner.phase {
            case .lesson:
                Eyebrow(text: "Drill \(index + 1) of \(runner.drills.count) · \(drill.kindLabel) · Lesson")
            case .rep:
                Eyebrow(text: "Drill \(index + 1) of \(runner.drills.count) · Try \(runner.repNumber) of \(runner.reps.count)")
            case .recap:
                Eyebrow(text: "Drill \(index + 1) of \(runner.drills.count) · Remember")
            }
            Text(drill.title).font(.sora(30, .bold)).tracking(-0.8).foregroundStyle(Theme.deep)
                .fixedSize(horizontal: false, vertical: true)

            switch runner.phase {
            case .lesson: lessonPage(drill)
            case .rep: repPage(drill)
            case .recap: recapPage(drill)
            }
        }
    }

    // MARK: Lesson

    @ViewBuilder
    private func lessonPage(_ drill: Drill) -> some View {
        switch drill {
        case .fix(let pattern): fixLesson(pattern, drill)
        case .filler(let word, let times, let words): fillerLesson(word, times, words, drill)
        case .say(let word, let uses, let unclear): soundLesson(word, uses, unclear)
        case .vocab(let word, let uses, let sample): vocabLesson(word, uses, sample)
        case .delivery(let topic): deliveryLesson(topic)
        }
    }

    private func fixLesson(_ pattern: Pattern, _ drill: Drill) -> some View {
        let lesson = state.lesson(for: drill)
        let loading = lesson == nil && state.lessonsLoading.contains(pattern.id)
        return VStack(alignment: .leading, spacing: 18) {
            coachLine(pattern.count > 1
                      ? "This came up in \(pattern.count) of your sentences. Here is the idea, then you try."
                      : "This came up in what you said. Here is the idea, then you try.")
            if let example = pattern.examples.first { yourWords(example) }
            if let lesson {
                ideaCard(lesson)
                if !lesson.examples.isEmpty { examplesCard(lesson.examples) }
            } else if loading {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Writing your lesson…").font(.inter(14)).foregroundStyle(Theme.mute)
                }
                .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.panel))
            }
            HStack(spacing: 12) {
                Button("Got it, let me try") { runner.next() }
                    .buttonStyle(.pill(.primary, minWidth: 200))
                    .disabled(loading)
                skipButton
            }
        }
    }

    private func fillerLesson(_ word: String, _ times: Int, _ words: Int, _ drill: Drill) -> some View {
        let lesson = state.lesson(for: drill) ?? LessonLibrary.filler(word)
        return VStack(alignment: .leading, spacing: 18) {
            coachLine("You said \u{201C}\(word)\u{201D} \(times) \(times == 1 ? "time" : "times") in \(words.formatted()) words. That is the filler you use most.")
            ideaCard(lesson)
            examplesCard(lesson.examples)
            HStack(spacing: 12) {
                Button("Got it, let me try") { runner.next() }
                    .buttonStyle(.pill(.primary, minWidth: 200))
                skipButton
            }
        }
    }

    private func soundLesson(_ word: String, _ uses: Int, _ unclear: Int) -> some View {
        let sound = PronunciationLibrary.word(word)
        return VStack(alignment: .leading, spacing: 18) {
            coachLine(unclear > 0
                      ? "You said this \(uses) \(uses == 1 ? "time" : "times"), and Clappin wasn't sure of it \(unclear) of those. Listen first, then say it."
                      : "You said this \(uses) \(uses == 1 ? "time" : "times"). It is a word many people say a little off. Listen first, then say it.")
            if let sound { soundCard(sound) }
            HStack(spacing: 12) {
                Button("Got it, let me try") { runner.next() }
                    .buttonStyle(.pill(.primary, minWidth: 200))
                skipButton
            }
        }
    }

    private func soundCard(_ sound: SoundWord) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(sound.word).font(.sora(34, .bold)).foregroundStyle(Theme.deep)
            respelling(sound)
            HStack(spacing: 10) {
                SpeakButton(player: state.player, text: sound.word)
                SpeakButton(player: state.player, text: sound.word, slow: true)
            }
            Divider()
            label("HOW TO SAY IT", tint: Theme.primary)
            Text(sound.tip).font(.inter(14.5)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            label("IN A SENTENCE", tint: Theme.mute)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(sound.sentence).font(.inter(14.5)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                SpeakButton(player: state.player, text: sound.sentence)
            }
            alternativesSection(sound)
        }
        .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    /// Easier words that do the same job, for emails and meetings, each with a sentence to hear.
    @ViewBuilder private func alternativesSection(_ sound: SoundWord) -> some View {
        let alternatives = PronunciationLibrary.alternatives(for: sound.word)
        if !alternatives.isEmpty {
            Divider()
            label("SAY IT ANOTHER WAY", tint: Theme.primary)
            Text("Same idea, easier to say. Use these in your emails and meetings whenever \u{201C}\(sound.word)\u{201D} feels like a stumble.")
                .font(.inter(13.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            ForEach(alternatives, id: \.word) { alt in
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        (Text(alt.word).font(.sora(15, .bold)).foregroundColor(Theme.deep)
                         + Text("   " + alt.meaning).font(.inter(12.5)).foregroundColor(Theme.mute))
                        Text(alt.example).font(.inter(14.5)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    SpeakButton(player: state.player, text: alt.example)
                }
            }
        }
    }

    /// Syllables separated by dots, with the stressed one in amber.
    private func respelling(_ sound: SoundWord) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(sound.syllables.enumerated()), id: \.offset) { index, syllable in
                if index > 0 { Text("\u{00B7}").foregroundStyle(Theme.mute) }
                let stressed = SoundWord.isStressed(syllable)
                Text(stressed ? syllable : syllable.lowercased())
                    .font(.sora(22, stressed ? .bold : .medium))
                    .foregroundStyle(stressed ? Theme.mark : Theme.deep)
            }
        }
    }

    private func yourWords(_ example: Pattern.Example) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            label("FROM YOUR OWN WORDS", tint: Theme.mute)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.mark)
                Text("\u{201C}\(example.said)\u{201D}").font(.inter(16)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.primary)
                Text(example.better).font(.sora(19, .semibold)).foregroundStyle(Theme.deep)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                SpeakButton(player: state.player, text: example.better)
            }
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    private func ideaCard(_ lesson: Lesson) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            lessonBlock("THE RULE", lesson.rule, tint: Theme.primary)
            if !lesson.why.isEmpty { lessonBlock("WHY IT SLIPS", lesson.why, tint: Theme.mute) }
            if !lesson.trick.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    label("HOW TO REMEMBER", tint: Theme.markInk)
                    Text(lesson.trick).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.peach))
            }
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    private func lessonBlock(_ title: String, _ text: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            label(title, tint: tint)
            Text(text).font(.inter(14.5)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func examplesCard(_ examples: [Lesson.Example]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            label("MORE EXAMPLES", tint: Theme.mute)
            ForEach(Array(examples.enumerated()), id: \.offset) { _, example in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.mark)
                        Text(example.wrong).font(.inter(14)).foregroundStyle(Theme.mute).strikethrough(true, color: Theme.mark.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.primary)
                        Text(example.right).font(.inter(14, .semibold)).foregroundStyle(Theme.deep)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        SpeakButton(player: state.player, text: example.right, compact: true)
                    }
                }
            }
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    // MARK: Tries

    private func repPage(_ drill: Drill) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            if let rep = runner.currentRep {
                switch drill {
                case .fix: fixPrompt(rep, drill)
                case .filler(let word, _, _): fillerPrompt(word)
                case .say(let word, _, _): soundPrompt(rep, word)
                case .vocab(let word, _, _): vocabPrompt(rep, word)
                case .delivery(let topic): deliveryPrompt(topic)
                }
            }
            feedbackCard(drill)
            if runner.needsRetry { retryFooter }
            if runner.canImprove { improveFooter }
            HStack(spacing: 12) {
                SkipDrillButton { state.player.stop(); runner.skip() }
                    .padding(.leading, -14)   // the icon lines up with the content above
                if case .delivery = drill, runner.repDone {
                    Button("Try again") { runner.retry() }.buttonStyle(.pill(.chip))
                }
                Spacer(minLength: 0)
                Button(runner.repNumber < runner.reps.count ? "Next" : "Finish") { runner.next() }
                    .buttonStyle(.pill(.primary, minWidth: 160))
                    .disabled(!runner.canAdvance)
            }
            if !runner.canAdvance, runner.feedback != .listening, runner.feedback != .checking {
                Text("Next opens when you get this one, or after the answer is shown. You can also skip the drill.")
                    .font(.inter(12.5)).foregroundStyle(Theme.mute)
            }
        }
    }

    private func fixPrompt(_ rep: SessionRunner.Rep, _ drill: Drill) -> some View {
        var missed = Set<Int>()
        if case .heard(let text, let passed) = runner.feedback, !passed {
            missed = CoachingPlan.missedWords(heard: text, target: rep.target)
        }
        return VStack(alignment: .leading, spacing: 16) {
            label(rep.label.uppercased(), tint: Theme.mute)
            if let said = rep.said {
                VStack(alignment: .leading, spacing: 6) {
                    label("YOU SAID", tint: Theme.mute)
                    Text("\u{201C}\(said)\u{201D}").font(.inter(16)).foregroundStyle(Theme.mute)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                label("SAY IT LIKE THIS", tint: Theme.primary)
                Text(highlighted(rep.target, missed: missed)).font(.sora(24, .semibold)).foregroundStyle(Theme.deep)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    SpeakButton(player: state.player, text: rep.target)
                    SpeakButton(player: state.player, text: rep.target, slow: true)
                }
            }
            if !missed.isEmpty, let lesson = state.lesson(for: drill), !lesson.trick.isEmpty {
                Text("Remember: \(lesson.trick)").font(.inter(13.5, .semibold)).foregroundStyle(Theme.markInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    private func fillerPrompt(_ word: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Talk for about 30 seconds about your day. Try to skip \u{201C}\(word)\u{201D}.")
                .font(.inter(17)).foregroundStyle(Theme.ink)
            coachLine("Hold \(runner.shortcutSpoken) while you talk, then let go. I will count it for you. Use a quiet pause where you would say it.")
        }
        .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    private func soundPrompt(_ rep: SessionRunner.Rep, _ word: String) -> some View {
        let sound = PronunciationLibrary.word(word)
        return VStack(alignment: .leading, spacing: 16) {
            label(rep.label.uppercased(), tint: Theme.mute)
            if rep.focus != nil, rep.target != word {
                Text(highlightedWord(rep.target, word: word)).font(.sora(22, .semibold)).foregroundStyle(Theme.deep)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(word).font(.sora(34, .bold)).foregroundStyle(Theme.deep)
            }
            if let sound { respelling(sound) }
            HStack(spacing: 10) {
                SpeakButton(player: state.player, text: rep.target)
                SpeakButton(player: state.player, text: rep.target, slow: true)
            }
            let alternatives = runner.misses > 0 ? PronunciationLibrary.alternatives(for: word) : []
            if !alternatives.isEmpty {
                Text("Or say it another way: " + alternatives.map(\.word).joined(separator: ", "))
                    .font(.inter(13.5, .semibold)).foregroundStyle(Theme.primary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    private func feedbackCard(_ drill: Drill) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            switch runner.feedback {
            case .none:
                if runner.improving, let best = runner.best {
                    Text("Hold \(runner.shortcutSpoken) and say it again.").font(.inter(14, .semibold)).foregroundStyle(Theme.deep)
                    Text("Your best so far is \(best) of 100, and it still counts.").font(.inter(13)).foregroundStyle(Theme.mute)
                } else {
                    Text("Hold \(runner.shortcutSpoken) and speak.").font(.inter(14)).foregroundStyle(Theme.mute)
                }
            case .listening:
                HStack(spacing: 10) {
                    Circle().fill(Theme.mark).frame(width: 9, height: 9)
                    Text("Listening…").font(.inter(14, .semibold)).foregroundStyle(Theme.deep)
                }
                if !state.liveTranscript.isEmpty {
                    Text(state.liveTranscript).font(.inter(14)).foregroundStyle(Theme.ink)
                }
            case .checking:
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(isSoundDrill(drill) ? "Checking how it sounds…" : "Checking…")
                        .font(.inter(14, .semibold)).foregroundStyle(Theme.deep)
                }
                if !state.liveTranscript.isEmpty {
                    Text(state.liveTranscript).font(.inter(14)).foregroundStyle(Theme.mute)
                }
            case .nothingHeard:
                Text("I didn't catch that. Try once more.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
            case .heard(let text, let passed):
                Text("You said: \u{201C}\(text)\u{201D}").font(.inter(14)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if passed {
                    Text("That's it.").font(.inter(14, .semibold)).foregroundStyle(Theme.primary)
                    if case .fix = drill, let rule = state.lesson(for: drill)?.trick, !rule.isEmpty {
                        Text(rule).font(.inter(13)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                    }
                } else if runner.revealed {
                    Text("Here is the fix, with the part to watch in orange. Let's move on, and listen for it next time.")
                        .font(.inter(14, .semibold)).foregroundStyle(Theme.markInk).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Close. The part to watch is in orange. Try once more.")
                        .font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
                }
            case .filler(let count, let words):
                Text("You said the filler \(count) \(count == 1 ? "time" : "times") in \(words) words.")
                    .font(.inter(14, .semibold)).foregroundStyle(Theme.deep)
                Text(count == 0 ? "Clean. Keep that up." : "Next time, take a quiet breath where you would say it.")
                    .font(.inter(14)).foregroundStyle(Theme.ink)
            case .tooShort:
                Text("That was too short to measure.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
                Text("Hold \(runner.shortcutSpoken) and talk for about 30 seconds, then let go.")
                    .font(.inter(14)).foregroundStyle(Theme.ink)
            case .delivery(let stats):
                deliveryResult(stats)
            case .vocab(let heard, let outcome):
                Text("You said: \u{201C}\(heard)\u{201D}").font(.inter(14)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                switch outcome {
                case .swapped(let word):
                    Text("Nice. \u{201C}\(word)\u{201D} is a sharper choice.").font(.inter(14, .semibold)).foregroundStyle(Theme.primary)
                case .cut:
                    Text("Good. It works without it, and it sounds cleaner.").font(.inter(14, .semibold)).foregroundStyle(Theme.primary)
                case .missed:
                    Text(runner.revealed ? "Let's move on. Try one of those swaps in your next email."
                                         : "I didn't hear a swap. Pick one from the list and say the whole sentence again.")
                        .font(.inter(14, .semibold)).foregroundStyle(Theme.markInk).fixedSize(horizontal: false, vertical: true)
                }
            case .sound(let heard, let outcome, let stress, let detail, let prosody, let emphasis):
                soundFeedback(heard: heard, outcome: outcome, stress: stress, detail: detail)
                rhythmCard(detail == nil && outcome == .wrong ? nil : prosody, emphasis: detail == nil && outcome == .wrong ? nil : emphasis)
                if let note = state.azureNote {
                    Text(note).font(.inter(12.5)).foregroundStyle(Theme.markInk).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 96, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.panel))
    }

    private func isSoundDrill(_ drill: Drill) -> Bool {
        if case .say = drill { return true }
        return false
    }

    /// After a pass with room to improve: go again for a higher score. The pass already counts.
    private var improveFooter: some View {
        HStack(spacing: 14) {
            Button {
                state.player.stop()
                runner.improve()
            } label: {
                Label("Try for a higher score", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.pill(.chip))
            Text("or hold \(runner.shortcutSpoken) and say it again. Your best score counts.")
                .font(.inter(13)).foregroundStyle(Theme.mute)
        }
    }

    /// After a try that didn't pass: a clear way to go again, and how many tries are left.
    private var retryFooter: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Button {
                    state.player.stop()
                    runner.tryAgain()
                } label: {
                    Label("Try again", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.pill(.primary, minWidth: 150))
                Text("or hold \(runner.shortcutSpoken) and say it again")
                    .font(.inter(13)).foregroundStyle(Theme.mute)
            }
            if !runner.revealed {
                let left = runner.triesLeft
                Text(left == 1 ? "1 more try, then I will show the answer and we move on."
                               : "\(left) more tries, then I will show the answer and we move on.")
                    .font(.inter(12.5)).foregroundStyle(Theme.mute)
            }
        }
    }

    /// What was heard, when it is a different word from the one asked for. Nil when it is the same word or nothing.
    private func differentWord(_ heard: String) -> String? {
        let target = runner.currentRep?.focus ?? runner.currentRep?.target ?? ""
        let said = CoachingPlan.tokens(heard).joined(separator: " ")
        let asked = CoachingPlan.tokens(target).joined(separator: " ")
        guard !said.isEmpty, said != asked else { return nil }
        return heard.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    /// What was heard, and how the weight fell inside the word.
    @ViewBuilder
    private func soundFeedback(heard: String, outcome: PronunciationPlan.Outcome, stress: StressResult?,
                               detail: AzureSpeech.WordScore?) -> some View {
        let word = runner.wantsSound
        let beats = word?.syllables ?? []
        let right = stress.map { beats.indices.contains($0.expectedStress - 1) ? beats[$0.expectedStress - 1].uppercased() : "" } ?? ""
        switch outcome {
        case .wrong:
            if detail != nil {
                // The word was found, so it was the sounds that weren't clear yet.
                Text("The word is there, but the sounds weren't clear enough yet.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let other = differentWord(heard) {
                let target = runner.currentRep?.focus ?? runner.currentRep?.target ?? ""
                Text("That was a different word.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
                Text("I heard \u{201C}\(other)\u{201D}. The word is \u{201C}\(target)\u{201D}.")
                    .font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            } else {
                // Nothing came through clearly, or the same word came through but couldn't be scored. Not a different word.
                Text("I couldn't make that word out.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
                Text("Hold the key, say it a little closer to the mic and clearly, then let go.")
                    .font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            }
            Text(runner.revealed ? "Let's move on. Listen to it a few times today."
                                 : "Listen once more with \u{201C}Slowly\u{201D}, then try again.")
                .font(.inter(14)).foregroundStyle(Theme.ink)
            azureDetail(detail)
        case .unsure:
            Text("I got the word, but not clearly.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
            Text("Say it a little slower, and give the capital beat more weight.").font(.inter(14)).foregroundStyle(Theme.ink)
            stressStrip(word: word, stress: stress)
        case .clear:
            switch stress?.verdict {
            case .right?:
                Text("Clear, and the weight is on the right beat.").font(.inter(14, .semibold)).foregroundStyle(Theme.primary)
            case .wrong(let heardBeat)?:
                let said = beats.indices.contains(heardBeat - 1) ? beats[heardBeat - 1].uppercased() : "beat \(heardBeat)"
                Text("The letters are right, but the weight fell on \u{201C}\(said)\u{201D}.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text(runner.revealed ? "Let's move on. Listen to where the weight sits, and say it that way today."
                                     : "It belongs on \u{201C}\(right)\u{201D}. Say that beat louder and a little higher, and keep the others short and soft.")
                    .font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            case .flat?:
                Text("The letters are right, but every beat had the same weight.").font(.inter(14, .semibold)).foregroundStyle(Theme.markInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text(runner.revealed ? "Let's move on. Listen to how one beat stands out, and copy that."
                                     : "English lifts one beat, \u{201C}\(right)\u{201D}. Say it louder and a little higher, and let the rest go quick and quiet.")
                    .font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            case .unclear?, nil:
                Text("Clear. That's it.").font(.inter(14, .semibold)).foregroundStyle(Theme.primary)
                Text("I couldn't measure the weight on the beats this time. Listen to the word once more and copy where it sits.")
                    .font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            }
            stressStrip(word: word, stress: stress)
            azureDetail(detail)
        }
    }

    /// How clear the word was out of 100, and the sounds that cost the most, with where and how to fix each.
    @ViewBuilder
    private func azureDetail(_ detail: AzureSpeech.WordScore?) -> some View {
        if let detail {
            let score = Int(detail.accuracy.rounded())
            let insights = SoundCoach.insights(for: detail)
            VStack(alignment: .leading, spacing: 12) {
                clarityMeter(score)
                Text(SoundCoach.headline(score: score, insights: insights))
                    .font(.inter(14, .semibold)).foregroundStyle(Theme.deep)
                ForEach(insights) { insight in insightRow(insight) }
            }
            .padding(.top, 8)
        }
    }

    /// Which words of the sentence to push, which to keep quick, and what the rhythm score says about the whole phrase.
    /// Only for a sentence: a single word has no rhythm to judge.
    @ViewBuilder
    private func rhythmCard(_ prosody: AzureSpeech.Prosody?, emphasis: [WordEmphasis]?) -> some View {
        let sentence = runner.currentRep?.target ?? ""
        if sentence.contains(" "), prosody != nil || emphasis != nil {
            let score = prosody.map { Int($0.score.rounded()) }
            let pushes = (emphasis ?? []).filter { $0.role == .push }
            let quick = (emphasis ?? []).filter { $0.role == .quick }
            let focus = runner.currentRep?.focus ?? ""
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Rhythm and stress").font(.inter(12.5, .bold)).foregroundStyle(Theme.deep)
                    if let score {
                        Text("\(score) of 100").font(.inter(12.5, .semibold))
                            .foregroundStyle(score >= 75 ? Theme.primary : Theme.markInk)
                    }
                    Spacer(minLength: 0)
                }
                if let score {
                    Text(SoundCoach.prosodyHeadline(score)).font(.inter(13.5, .semibold)).foregroundStyle(Theme.deep)
                }
                if let emphasis, !emphasis.isEmpty {
                    Text(stressedSentence(sentence, emphasis: emphasis))
                        .font(.inter(16)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                    if !pushes.isEmpty {
                        instruction("Push", pushes.map(\.word), tint: Theme.markInk,
                                    tail: "Say these louder and a little longer than the rest.")
                    } else if !focus.isEmpty {
                        instruction("Push", [focus], tint: Theme.markInk,
                                    tail: "The stress was even across the sentence. Make this the loudest word.")
                    }
                    if !quick.isEmpty {
                        instruction("Keep quick", quick.map(\.word), tint: Theme.mute,
                                    tail: "Small words go soft and fast, so the stressed words stand out.")
                    }
                } else {
                    Text("I couldn't tell which word stood out this time. Say it again, a little more clearly.")
                        .font(.inter(13)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                }
                if let prosody {
                    ForEach(SoundCoach.prosodyAdvice(prosody), id: \.self) { line in
                        Text(line).font(.inter(13)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.side))
            .padding(.top, 6)
        }
    }

    private func instruction(_ label: String, _ words: [String], tint: Color, tail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(label.uppercased()).font(.inter(10, .bold)).tracking(0.8).foregroundStyle(tint)
                Text(words.map { "\u{201C}\($0)\u{201D}" }.joined(separator: ", "))
                    .font(.inter(13.5, .bold)).foregroundStyle(Theme.deep)
            }
            Text(tail).font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The sentence with the words to push in amber and underlined, and the small words that go quick in grey.
    private func stressedSentence(_ sentence: String, emphasis: [WordEmphasis]) -> AttributedString {
        let roles = Dictionary(emphasis.map { (CoachingPlan.tokens($0.word).joined(), $0.role) }, uniquingKeysWith: { first, _ in first })
        var out = AttributedString()
        let words = sentence.split(whereSeparator: \.isWhitespace).map(String.init)
        for (index, item) in words.enumerated() {
            var piece = AttributedString(item)
            switch roles[CoachingPlan.tokens(item).joined()] {
            case .push?:
                piece.foregroundColor = Theme.markInk
                piece.font = .inter(16, .bold)
                piece.underlineStyle = .single
            case .quick?:
                piece.foregroundColor = Theme.mute
            default:
                piece.foregroundColor = Theme.ink
            }
            out += piece
            if index < words.count - 1 { out += AttributedString(" ") }
        }
        return out
    }

    /// A bar to 100, with the pass mark marked.
    private func clarityMeter(_ score: Int) -> some View {
        let passing = score >= SessionRunner.passMark
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Clarity").font(.inter(12.5, .bold)).foregroundStyle(Theme.deep)
                Text("\(score) of 100").font(.inter(12.5, .semibold)).foregroundStyle(passing ? Theme.primary : Theme.markInk)
                Spacer(minLength: 0)
                Text("Pass mark \(SessionRunner.passMark)").font(.inter(11.5)).foregroundStyle(Theme.mute)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.side)
                    Capsule().fill(passing ? Theme.primary : Theme.mark)
                        .frame(width: geo.size.width * CGFloat(min(max(score, 0), 100)) / 100)
                    Rectangle().fill(Theme.deep.opacity(0.55)).frame(width: 2)
                        .offset(x: geo.size.width * CGFloat(SessionRunner.passMark) / 100)
                }
            }
            .frame(height: 8)
        }
    }

    private func insightRow(_ insight: SoundInsight) -> some View {
        let tint: Color = insight.level == .slightlyOff ? Theme.mute : Theme.markInk
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(insight.sound).font(.inter(13.5, .bold)).foregroundStyle(Theme.deep)
                Text(insight.level.label).font(.inter(11.5, .semibold)).foregroundStyle(tint)
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Text(insight.example).font(.inter(12)).foregroundStyle(Theme.mute)
                    SpeakButton(player: state.player, text: insight.example, compact: true)
                }
            }
            Text("\(insight.place.prefix(1).uppercased() + insight.place.dropFirst()). \(insight.how)")
                .font(.inter(13)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.side))
    }

    /// The beats of the word, with a bar for how much weight each one got and the right beat marked.
    @ViewBuilder
    private func stressStrip(word: SoundWord?, stress: StressResult?) -> some View {
        if let word, let stress, stress.beatsHeard == stress.beatsExpected, stress.weights.count == word.syllables.count {
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(word.syllables.enumerated()), id: \.offset) { index, beat in
                    let target = index == stress.expectedStress - 1
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(target ? Theme.primary : Theme.mute.opacity(0.45))
                            .frame(width: 34, height: CGFloat(10 + 46 * stress.weights[index]))
                        Text(beat.lowercased()).font(.inter(12, target ? .bold : .medium))
                            .foregroundStyle(target ? Theme.deep : Theme.mute)
                    }
                }
            }
            .padding(.top, 4)
            Text("Bars: how much weight each beat got in your voice. Green is where it belongs. Measured on this Mac.")
                .font(.inter(11.5)).foregroundStyle(Theme.mute)
        }
    }

    // MARK: Recap

    private func recapPage(_ drill: Drill) -> some View {
        let result = runner.score[drill.id]
        let isLast = { () -> Bool in
            if case .drill(let index) = runner.step { return index + 1 >= runner.drills.count }
            return true
        }()
        return VStack(alignment: .leading, spacing: 18) {
            if let average = runner.drillScore[drill.id] {
                coachLine(average >= SessionRunner.passMark
                          ? "Your clarity averaged \(average) of 100. That passes. The tips below will take it higher."
                          : "Your clarity averaged \(average) of 100. You need \(SessionRunner.passMark) to pass this one. Use the tips and try again.")
            } else if let result {
                coachLine(result.right == result.of
                          ? "All \(result.of) right. Nice."
                          : "You got \(result.right) of \(result.of). That is fine. The idea matters more than the score.")
            }
            VStack(alignment: .leading, spacing: 16) {
                label("TAKE THIS WITH YOU", tint: Theme.primary)
                rememberBody(drill)
            }
            .padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 0)
            Button(isLast ? "See summary" : "Next drill") { runner.next() }
                .buttonStyle(.pill(.primary, minWidth: 200))
        }
    }

    /// The rule and the trick for one drill. Used in the recap and the summary.
    @ViewBuilder
    private func rememberBody(_ drill: Drill) -> some View {
        switch drill {
        case .fix(let pattern):
            if let lesson = state.lesson(for: drill) {
                Text(lesson.rule).font(.inter(14.5)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                if !lesson.trick.isEmpty {
                    Text(lesson.trick).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep).fixedSize(horizontal: false, vertical: true)
                }
                if let example = lesson.examples.first {
                    Text("\(example.wrong)  \u{2192}  \(example.right)").font(.inter(13.5)).foregroundStyle(Theme.mute)
                }
            } else if let example = pattern.examples.first {
                Text("\(example.said)  \u{2192}  \(example.better)").font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep)
            }
        case .filler(let word, _, _):
            Text(LessonLibrary.filler(word).trick).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep)
                .fixedSize(horizontal: false, vertical: true)
        case .say(let word, _, _):
            if let sound = PronunciationLibrary.word(word) {
                respelling(sound)
                Text(sound.tip).font(.inter(14.5)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    SpeakButton(player: state.player, text: sound.word)
                    SpeakButton(player: state.player, text: sound.word, slow: true)
                }
                let alternatives = PronunciationLibrary.alternatives(for: sound.word)
                if !alternatives.isEmpty {
                    Text("Or say it another way: " + alternatives.map(\.word).joined(separator: ", "))
                        .font(.inter(13.5, .semibold)).foregroundStyle(Theme.primary).fixedSize(horizontal: false, vertical: true)
                }
            }
        case .vocab(let word, _, _):
            if let entry = VocabLibrary.entry(word) {
                Text(entry.tip).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep).fixedSize(horizontal: false, vertical: true)
                ForEach(entry.swaps.prefix(3), id: \.word) { swap in
                    Text("\(swap.word): \(swap.example)").font(.inter(13.5)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .delivery:
            if let stats = runner.lastDelivery {
                let watch = DeliveryCoach.review(stats).filter { $0.tone == .watch }
                if watch.isEmpty {
                    Text("Steady, clear delivery. Keep it up.").font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep)
                } else {
                    ForEach(watch.prefix(2)) { finding in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(finding.label).font(.inter(14, .bold)).foregroundStyle(Theme.deep)
                            Text(finding.advice).font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                Text("Talk for about 30 seconds to hear how you sound.").font(.inter(14.5)).foregroundStyle(Theme.ink)
            }
        }
    }

    // MARK: Summary

    private var summary: some View {
        let total = runner.drills.count
        let done = runner.drills.filter { runner.passed.contains($0.id) }.count
        let name = state.profile.name
        let eyebrow: String, title: String, line: String
        if done == total {
            eyebrow = "Done for today"
            title = "Nice work, \(name)."
            line = total == 1 ? "You passed it. Here is what to remember until next time."
                              : "You passed all \(total). Here is what to remember until next time."
        } else if done == 0 {
            eyebrow = "Not there yet"
            title = "This needs another go, \(name)."
            line = total == 1 ? "That one didn't pass this time. That is normal for a tricky one. Read what to remember, then try again."
                              : "None passed this time. That is normal for tricky ones. Read what to remember, then try again."
        } else {
            eyebrow = "Good start"
            title = "\(done) of \(total) passed, \(name)."
            line = "The rest need another go. Read what to remember, then try those again."
        }
        return VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .bottom, spacing: 18) {
                MascotView(pose: .coach, size: 130)
                coachLine(line)
            }
            Eyebrow(text: eyebrow)
            Text(title).font(.sora(30, .bold)).tracking(-0.8).foregroundStyle(Theme.deep)
            VStack(alignment: .leading, spacing: 18) {
                ForEach(runner.drills) { drill in
                    let passed = runner.passed.contains(drill.id)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Image(systemName: passed ? "checkmark.circle.fill" : "arrow.counterclockwise.circle")
                                .foregroundStyle(passed ? Theme.primary : Theme.mark)
                            Text(drill.title).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep)
                            Text(passed ? "Passed" : "Needs practice").font(.inter(12, .semibold))
                                .foregroundStyle(passed ? Theme.primary : Theme.markInk)
                            if let average = runner.drillScore[drill.id] {
                                Text("Clarity \(average) of 100 \u{00B7} pass mark \(SessionRunner.passMark)").font(.inter(12)).foregroundStyle(Theme.mute)
                            } else if let result = runner.score[drill.id] {
                                Text("\(result.right) of \(result.of) tries right \u{00B7} needs \(SessionRunner.passMark)%").font(.inter(12)).foregroundStyle(Theme.mute)
                            }
                            Spacer(minLength: 8)
                            if !passed {
                                Button("Try again") {
                                    state.player.stop()
                                    state.practise(drill, returnTo: runner.returnTo)
                                }
                                .buttonStyle(.pill(.chip))
                            }
                        }
                        rememberBody(drill).padding(.leading, 26)
                    }
                    if drill != runner.drills.last { Divider() }
                }
            }
            .padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 0)
            Button("Back to \(runner.returnTo.title)") {
                state.player.stop()
                state.endSession()
                state.screen = runner.returnTo
            }
            .buttonStyle(.pill(.primary, minWidth: 200))
        }
    }

    // MARK: Vocabulary

    private func vocabLesson(_ word: String, _ uses: Int, _ sample: String) -> some View {
        let entry = VocabLibrary.entry(word)
        let marked = entry?.highlight(in: sample) ?? []
        return VStack(alignment: .leading, spacing: 18) {
            coachLine("You said \u{201C}\(word)\u{201D} \(uses) \(uses == 1 ? "time" : "times"). It is not wrong, but sharper words make you sound more precise.")
            VStack(alignment: .leading, spacing: 10) {
                label("FROM YOUR OWN WORDS", tint: Theme.mute)
                Text(highlighted(sample, missed: marked)).font(.inter(16)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 0)
            if let entry { swapsCard(entry) }
            HStack(spacing: 12) {
                Button("Got it, let me try") { runner.next() }
                    .buttonStyle(.pill(.primary, minWidth: 200))
                skipButton
            }
        }
    }

    private func swapsCard(_ entry: VocabEntry) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            lessonBlock("WHY SWAP IT", entry.why, tint: Theme.primary)
            VStack(alignment: .leading, spacing: 12) {
                label("TRY INSTEAD", tint: Theme.mute)
                ForEach(entry.swaps, id: \.word) { swap in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text(swap.word).font(.inter(15, .bold)).foregroundStyle(Theme.deep)
                                Text(swap.meaning).font(.inter(12.5)).foregroundStyle(Theme.mute)
                            }
                            Text(swap.example).font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        SpeakButton(player: state.player, text: swap.example, compact: true)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                label("HOW TO REMEMBER", tint: Theme.markInk)
                Text(entry.tip).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.peach))
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    private func vocabPrompt(_ rep: SessionRunner.Rep, _ word: String) -> some View {
        let entry = VocabLibrary.entry(word)
        let marked = entry?.highlight(in: rep.target) ?? []
        return VStack(alignment: .leading, spacing: 16) {
            label(rep.label.uppercased(), tint: Theme.mute)
            Text("Say this, but swap \u{201C}\(word)\u{201D} for a sharper word:").font(.inter(14.5)).foregroundStyle(Theme.ink)
            Text(highlighted(rep.target, missed: marked)).font(.sora(22, .semibold)).foregroundStyle(Theme.deep)
                .fixedSize(horizontal: false, vertical: true)
            if let entry {
                FlowLayout(spacing: 8) {
                    ForEach(entry.swaps, id: \.word) { swap in
                        Text(swap.word).font(.inter(12.5, .semibold)).foregroundStyle(Theme.deep)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Capsule().fill(Theme.side))
                    }
                }
                if entry.cuttable {
                    Text("Or leave it out, if the sentence still works.").font(.inter(13)).foregroundStyle(Theme.mute)
                }
            }
        }
        .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    // MARK: Delivery

    private func deliveryLesson(_ topic: String) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            coachLine("This one is about how you sound, not what you say. I measure it on this Mac. The recording is not sent anywhere or saved.")
            VStack(alignment: .leading, spacing: 16) {
                label("WHAT I LISTEN FOR", tint: Theme.primary)
                listenRow("Pace", "About 120 to 170 words a minute is easy to follow. Slower for the big points, never rushed.")
                listenRow("Pauses", "A short pause at the end of each thought lets it land. Long gaps in the middle of a sentence lose people.")
                listenRow("Pitch", "A voice that moves up and down keeps people listening. A flat one sounds unsure or bored.")
                listenRow("Sentence endings", "A statement that ends going up sounds like a question. Let your voice step down when you are sure.")
                listenRow("Energy", "Keep your voice strong to the last word, so the ending doesn't fade.")
            }
            .padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 0)
            VStack(alignment: .leading, spacing: 6) {
                label("YOUR TOPIC", tint: Theme.markInk)
                Text(topic).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.peach))
            HStack(spacing: 12) {
                Button("Got it, let me try") { runner.next() }
                    .buttonStyle(.pill(.primary, minWidth: 200))
                skipButton
            }
        }
    }

    private func listenRow(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.inter(14, .bold)).foregroundStyle(Theme.deep)
            Text(text).font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func deliveryPrompt(_ topic: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            label("TALK ABOUT", tint: Theme.mute)
            Text(topic).font(.sora(22, .semibold)).foregroundStyle(Theme.deep).fixedSize(horizontal: false, vertical: true)
            coachLine("Hold \(runner.shortcutSpoken) and talk for about 30 seconds, then let go. Speak the way you normally would.")
        }
        .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 0)
    }

    private func deliveryResult(_ stats: DeliveryStats) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            DeliveryChart(stats: stats)
            ForEach(DeliveryCoach.review(stats)) { finding in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: finding.tone == .good ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(finding.tone == .good ? Theme.primary : Theme.mark)
                        Text(finding.label).font(.inter(14, .bold)).foregroundStyle(Theme.deep)
                        Text(finding.headline).font(.inter(13)).foregroundStyle(Theme.mute)
                    }
                    Text(finding.advice).font(.inter(13.5)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true).padding(.leading, 24)
                }
            }
        }
    }

    // MARK: Pieces

    /// Beside the main button on every lesson page, so it is never lost under it.
    private var skipButton: some View {
        SkipDrillButton { state.player.stop(); runner.skip() }
    }

    private func label(_ text: String, tint: Color) -> some View {
        Text(text).font(.inter(10.5, .bold)).tracking(1).foregroundStyle(tint)
    }

    private func tag(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.inter(10, .bold)).tracking(0.8).foregroundStyle(Theme.markInk)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Capsule().fill(Theme.peach))
    }

    /// The sentence, with the words that were missed marked in amber.
    private func highlighted(_ text: String, missed: Set<Int>) -> AttributedString {
        var out = AttributedString()
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        for (index, word) in words.enumerated() {
            var piece = AttributedString(word + (index < words.count - 1 ? " " : ""))
            if missed.contains(index) {
                piece.foregroundColor = Theme.markInk
                piece.backgroundColor = Theme.mark.opacity(0.25)
            }
            out += piece
        }
        return out
    }

    /// The sentence with one word in amber, so it is clear which word is being practised.
    private func highlightedWord(_ text: String, word: String) -> AttributedString {
        var out = AttributedString()
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        for (index, item) in words.enumerated() {
            var piece = AttributedString(item + (index < words.count - 1 ? " " : ""))
            if CoachingPlan.tokens(item).joined() == word.lowercased() {
                piece.foregroundColor = Theme.markInk
                piece.backgroundColor = Theme.mark.opacity(0.25)
            }
            out += piece
        }
        return out
    }

    private func coachLine(_ text: String) -> some View {
        Text(text)
            .font(.inter(14.5)).foregroundStyle(Theme.ink)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.panel))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Plays a word or sentence in the Mac's voice. Shows a stop icon while it plays.
struct SpeakButton: View {
    @ObservedObject var player: SoundPlayer
    let text: String
    var slow = false
    var compact = false

    var body: some View {
        let on = player.playing == SoundPlayer.key(text, slow: slow)
        Button { on ? player.stop() : player.say(text, slow: slow) } label: {
            HStack(spacing: 6) {
                Image(systemName: on ? "stop.fill" : (slow ? "tortoise.fill" : "speaker.wave.2.fill")).font(.system(size: 11))
                if !compact { Text(slow ? "Slowly" : "Hear it") }
            }
            .font(.inter(12.5, .semibold)).foregroundStyle(Theme.deep)
            .padding(.horizontal, compact ? 10 : 14).frame(height: 30)
            .background(Capsule().fill(Theme.side))
        }
        .buttonStyle(.plain)
        .help(slow ? "Hear it slowly" : "Hear it")
    }
}

/// One recording drawn as two rows: when you were speaking, and how your pitch moved.
struct DeliveryChart: View {
    let stats: DeliveryStats

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let count = max(stats.activity.count, 1)
                let width = geo.size.width / CGFloat(count)
                HStack(spacing: 0) {
                    ForEach(Array(stats.activity.enumerated()), id: \.offset) { _, speaking in
                        Rectangle().fill(speaking ? Theme.primary : Theme.mark.opacity(0.35))
                            .frame(width: width, height: speaking ? 14 : 6)
                            .frame(height: 14, alignment: .center)
                    }
                }
            }
            .frame(height: 14)
            GeometryReader { geo in
                Path { path in
                    let count = max(stats.contour.count - 1, 1)
                    var pen = false
                    for (index, value) in stats.contour.enumerated() {
                        guard let value else { pen = false; continue }
                        let x = geo.size.width * CGFloat(index) / CGFloat(count)
                        let y = geo.size.height / 2 - CGFloat(max(-9, min(9, value))) / 9 * geo.size.height / 2
                        if pen { path.addLine(to: CGPoint(x: x, y: y)) } else { path.move(to: CGPoint(x: x, y: y)); pen = true }
                    }
                }
                .stroke(Theme.deep, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            .frame(height: 56)
            HStack {
                Text("Green: speaking. Amber: pauses.").font(.inter(11)).foregroundStyle(Theme.mute)
                Spacer()
                Text("Line: how your pitch moved").font(.inter(11)).foregroundStyle(Theme.mute)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.side.opacity(0.7)))
    }
}


/// "Skip drill": a quiet action that reads as optional next to the main button, with a comfortable target and a hover state.
struct SkipDrillButton: View {
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "forward.end.fill").font(.system(size: 11, weight: .bold))
                Text("Skip drill").font(.inter(14, .semibold))
            }
            .foregroundStyle(hovering ? Theme.deep : Theme.mute)
            .padding(.horizontal, 14).frame(minHeight: 40)
            .background(Capsule().fill(Theme.deep.opacity(hovering ? 0.08 : 0)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel("Skip this drill")
    }
}
