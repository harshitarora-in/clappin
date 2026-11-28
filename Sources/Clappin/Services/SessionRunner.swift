import Foundation

/// Runs one coaching session: an overview, then for each drill a short lesson, a few tries and a recap, then a summary.
/// Holds of the shortcut inside a try are judged here instead of being typed into another app, and they are not saved as sentences.
@MainActor
final class SessionRunner: ObservableObject {
    enum Step: Equatable {
        case overview
        case drill(Int)
        case summary
    }

    /// Where we are inside one drill.
    enum Phase: Equatable {
        case lesson
        case rep(Int)
        case recap
    }

    enum Feedback: Equatable {
        case none
        case listening
        /// The hold has ended and the try is being scored.
        case checking
        case nothingHeard
        case heard(String, passed: Bool)
        case filler(count: Int, words: Int)
        case sound(heard: String, outcome: PronunciationPlan.Outcome, stress: StressResult?, detail: AzureSpeech.WordScore?,
                   prosody: AzureSpeech.Prosody?, emphasis: [WordEmphasis]?)
        case vocab(heard: String, outcome: VocabPlan.Outcome)
        case delivery(DeliveryStats)
        /// A delivery try that was too short to measure.
        case tooShort
    }

    /// One thing to say out loud.
    struct Rep: Equatable {
        /// The sentence or word to say. Empty for a free-talk drill.
        let target: String
        /// What the user said last time, for their own sentence.
        let said: String?
        let label: String
        /// For a word drill, the word to listen for inside `target`.
        var focus: String?
    }

    /// Misses before the answer is shown, so nobody gets stuck on one try.
    static let missesBeforeAnswer = 2

    let drills: [Drill]
    let shortcutSpoken: String
    /// Shown above the step list, and where "Back" goes at the end.
    let title: String
    let returnTo: Screen
    /// True for the daily session. A single exercise from Practice doesn't change where the day's session stands.
    let isDaily: Bool
    /// What happened, so the app can remember where the day's session stands.
    enum Event { case started, drillFinished(id: String, passed: Bool), reachedSummary }
    var onEvent: ((Event) -> Void)?
    private let lessonFor: (Drill) -> Lesson?

    @Published private(set) var step: Step = .overview
    @Published private(set) var phase: Phase = .lesson
    @Published private(set) var feedback: Feedback = .none
    @Published private(set) var misses = 0
    /// True once the answer has been shown for the current try.
    @Published private(set) var revealed = false
    /// The current try was done correctly.
    @Published private(set) var repDone = false
    @Published private(set) var reps: [Rep] = []
    /// Drill ids the user got through well enough (at least half the tries right).
    @Published private(set) var passed: Set<String> = []
    /// Tries done right per drill, to show in the summary.
    @Published private(set) var score: [String: (right: Int, of: Int)] = [:]
    /// The last measured delivery talk, kept for the recap and summary after the try is reset.
    @Published private(set) var lastDelivery: DeliveryStats?
    /// The pass mark for a drill: pronunciation needs an average clarity of this or more, other drills need this share of tries right.
    nonisolated static let passMark = 75
    /// The user passed this try and is going again for a higher score. The earlier pass still counts.
    @Published private(set) var improving = false
    /// Best clarity score so far for the current try, when the sound check scored it.
    @Published private(set) var best: Int?
    /// Average clarity per pronunciation drill, once it is done.
    @Published private(set) var drillScore: [String: Int] = [:]
    private var repBest: [Int: Int] = [:]
    private var matched = 0

    init(drills: [Drill], shortcutSpoken: String, title: String = "Today's session", returnTo: Screen = .wrapup,
         isDaily: Bool = true, lessonFor: @escaping (Drill) -> Lesson? = { _ in nil }) {
        self.drills = drills
        self.shortcutSpoken = shortcutSpoken
        self.title = title
        self.returnTo = returnTo
        self.isDaily = isDaily
        self.lessonFor = lessonFor
    }

    var currentDrill: Drill? {
        if case .drill(let index) = step, drills.indices.contains(index) { return drills[index] }
        return nil
    }

    var currentRep: Rep? {
        if case .rep(let index) = phase, reps.indices.contains(index) { return reps[index] }
        return nil
    }

    private var currentRepIndex: Int? {
        if case .rep(let index) = phase { return index }
        return nil
    }

    var repNumber: Int {
        if case .rep(let index) = phase { return index + 1 }
        return 0
    }

    func lesson(for drill: Drill) -> Lesson? { lessonFor(drill) }

    /// True while a delivery talk is open, so the recording is measured for pace, pauses and pitch.
    var wantsDelivery: Bool {
        guard currentRep != nil, let drill = currentDrill else { return false }
        if case .delivery = drill { return true }
        return false
    }

    /// The word whose stress should be measured on this try, for a pronunciation drill.
    var wantsSound: SoundWord? {
        guard let rep = currentRep, let drill = currentDrill, case .say = drill else { return nil }
        return PronunciationLibrary.word(rep.focus ?? rep.target)
    }

    /// Holds only count while a try is open. Everywhere else the shortcut does nothing.
    var acceptsSpeech: Bool { currentRep != nil }

    var canAdvance: Bool {
        switch phase {
        case .lesson, .recap: true
        case .rep: repDone || revealed
        }
    }

    func start() {
        step = drills.isEmpty ? .summary : .drill(0)
        enterDrill()
        onEvent?(.started)
    }

    func beginHold() {
        guard currentRep != nil, !repDone || improving else { return }
        feedback = .listening
    }

    /// The shortcut was released: the try is now being scored.
    func endHold() {
        if feedback == .listening { feedback = .checking }
    }

    /// The try passed, and a higher score is possible. Only offered when the sound check scored it.
    var canImprove: Bool {
        guard repDone, !improving, let drill = currentDrill, case .say = drill, let best else { return false }
        return best < 95
    }

    /// Goes again after a pass, for a higher score. The earlier pass still counts.
    func improve() {
        guard canImprove else { return }
        improving = true
        feedback = .none
    }

    /// Clears the last result so the card is ready again. Misses are kept, so the answer still shows after two.
    func tryAgain() {
        guard currentRep != nil, !repDone else { return }
        feedback = .none
    }

    /// The last try didn't pass and the user can go again.
    var needsRetry: Bool {
        guard currentRep != nil, !repDone else { return false }
        switch feedback {
        case .nothingHeard, .tooShort: return true
        case .heard(_, let passed): return !passed
        case .sound, .vocab: return true
        case .none, .listening, .checking, .filler, .delivery: return false
        }
    }

    /// Tries left before the answer is shown and the user moves on.
    var triesLeft: Int { max(0, Self.missesBeforeAnswer - misses) }

    /// The text of one hold, after release, with how sure the recogniser was of each word.
    func receive(_ heard: String, confidence: [String: Float] = [:], delivery: DeliveryStats? = nil, stress: StressResult? = nil,
                 pronunciation: AzureSpeech.Result? = nil, emphasis: [WordEmphasis]? = nil) {
        guard let drill = currentDrill, let rep = currentRep, !repDone || improving else { return }
        let text = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            feedback = .nothingHeard
            return
        }
        switch drill {
        case .fix:
            if CoachingPlan.matches(heard: text, target: rep.target) {
                matched += 1
                repDone = true
                feedback = .heard(text, passed: true)
            } else {
                miss()
                feedback = .heard(text, passed: false)
            }
        case .filler(let word, _, _):
            let words = CoachingPlan.tokens(text).count
            let count = Fillers.found(in: text).filter { $0 == word.lowercased() }.count
            matched += 1
            repDone = true
            feedback = .filler(count: count, words: words)
        case .say:
            let word = rep.focus ?? rep.target
            // With a sound score, the sounds decide. Without one, fall back to what the recogniser heard.
            var detail = pronunciation?.word(word)
            // What was heard comes from the sound check only, never from the on-device text, so the two can't disagree.
            var spoken = text
            if let pronunciation {
                let said = pronunciation.recognized.trimmingCharacters(in: .whitespacesAndNewlines)
                let heardWord = CoachingPlan.tokens(said).joined(separator: " ")
                let targetWord = CoachingPlan.tokens(word).joined(separator: " ")
                if detail == nil || detail?.error == "Omission" {
                    // No score for the word. Either nothing came through, or the word was the same and couldn't be scored.
                    // Only a different word is named as one.
                    detail = nil
                    spoken = (heardWord.isEmpty || heardWord == targetWord) ? "" : said
                }
            }
            let outcome = pronunciation != nil
                ? PronunciationPlan.judge(detail)
                : PronunciationPlan.judge(heard: text, target: word, confidence: confidence)
            if let detail, let index = currentRepIndex {
                let score = Int(detail.accuracy.rounded())
                repBest[index] = max(repBest[index] ?? 0, score)
                best = repBest[index]
            }
            // The right letters aren't enough: the weight has to fall on the right beat too.
            var stressOK = true
            switch stress?.verdict {
            case .wrong?, .flat?: stressOK = false
            default: break
            }
            feedback = .sound(heard: spoken, outcome: outcome, stress: stress, detail: detail, prosody: pronunciation?.prosody, emphasis: emphasis)
            if improving {
                // Going again for a better score. The pass already counts, so a worse try doesn't undo it.
                improving = false
                return
            }
            if outcome == .clear, stressOK {
                matched += 1
                repDone = true
            } else {
                miss()
            }
        case .vocab(let word, _, _):
            guard let entry = VocabLibrary.entry(word) else { return }
            let outcome = VocabPlan.judge(heard: text, entry: entry, target: rep.target)
            if outcome == .missed { miss() } else { matched += 1; repDone = true }
            feedback = .vocab(heard: text, outcome: outcome)
        case .delivery:
            guard let stats = delivery, DeliveryCoach.enough(stats) else {
                feedback = .tooShort
                return
            }
            var measured = stats
            measured.words = CoachingPlan.tokens(text).count
            lastDelivery = measured
            matched += 1
            repDone = true
            feedback = .delivery(measured)
        }
    }

    /// Lets the user try the same exercise again, for a delivery talk.
    func retry() {
        guard currentRep != nil else { return }
        if repDone { matched = max(0, matched - 1) }
        resetRep()
    }

    private func miss() {
        misses += 1
        if misses >= Self.missesBeforeAnswer { revealed = true }
    }

    /// Moves forward: from the lesson into the tries, between tries, into the recap, then to the next drill.
    func next() {
        guard canAdvance else { return }
        switch phase {
        case .lesson:
            beginPractice()
        case .rep(let index):
            if index + 1 < reps.count {
                phase = .rep(index + 1)
                resetRep()
            } else {
                finishDrill()
            }
        case .recap:
            moveOn()
        }
    }

    /// Leaves the current drill without finishing it.
    func skip() {
        guard case .drill = step else { return }
        moveOn()
    }

    private func enterDrill() {
        phase = .lesson
        reps = []
        repBest = [:]
        matched = 0
        resetRep()
    }

    private func beginPractice() {
        guard let drill = currentDrill else { return }
        reps = buildReps(drill)
        repBest = [:]
        matched = 0
        if reps.isEmpty { finishDrill(); return }
        phase = .rep(0)
        resetRep()
    }

    private func finishDrill() {
        guard let drill = currentDrill else { return }
        score[drill.id] = (matched, reps.count)
        if case .say = drill, !reps.isEmpty, repBest.count == reps.count {
            // Pronunciation is judged on clarity: the average best score over the tries must reach the pass mark.
            let average = repBest.values.reduce(0, +) / reps.count
            drillScore[drill.id] = average
            if average >= Self.passMark { passed.insert(drill.id) }
        } else if matched > 0, matched * 100 >= Self.passMark * max(reps.count, 1) {
            passed.insert(drill.id)
        }
        phase = .recap
        feedback = .none
        onEvent?(.drillFinished(id: drill.id, passed: passed.contains(drill.id)))
    }

    private func moveOn() {
        guard case .drill(let index) = step else { return }
        step = index + 1 < drills.count ? .drill(index + 1) : .summary
        enterDrill()
        if step == .summary { onEvent?(.reachedSummary) }
    }

    private func resetRep() {
        misses = 0
        revealed = false
        repDone = false
        improving = false
        best = currentRepIndex.flatMap { repBest[$0] }
        feedback = .none
    }

    private func buildReps(_ drill: Drill) -> [Rep] {
        switch drill {
        case .fix(let pattern):
            var list: [Rep] = []
            if let example = pattern.examples.first {
                list.append(Rep(target: example.better, said: example.said, label: "Your sentence"))
            }
            for sentence in (lessonFor(drill)?.practice ?? []).prefix(2) {
                list.append(Rep(target: sentence, said: nil, label: "Another one"))
            }
            return list
        case .filler:
            return [Rep(target: "", said: nil, label: "Talk")]
        case .say(let word, _, _):
            let sentence = PronunciationLibrary.word(word)?.sentence ?? word
            return [Rep(target: word, said: nil, label: "The word", focus: word),
                    Rep(target: sentence, said: nil, label: "In a sentence", focus: word)]
        case .vocab(let word, _, let sample):
            var list = [Rep(target: sample, said: nil, label: "Your sentence", focus: word)]
            for sentence in (VocabLibrary.entry(word)?.clozes ?? []).prefix(2) {
                list.append(Rep(target: sentence, said: nil, label: "Another one", focus: word))
            }
            return list
        case .delivery(let topic):
            return [Rep(target: topic, said: nil, label: "Talk")]
        }
    }
}
