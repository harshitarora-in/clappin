import SwiftUI

/// Exercises made from the slips in your own sentences. Today's session on top, then each exercise on its own.
struct PracticeView: View {
    @ObservedObject var store: SentenceStore
    @EnvironmentObject var state: AppState
    @Environment(\.isSnapshot) private var isSnapshot

    private var sessionDrills: [Drill] { CoachingPlan.drills(from: store.items) }
    private var exercises: [Drill] { CoachingPlan.practiceList(from: store.items) }

    var body: some View {
        Group {
            if isSnapshot { content }
            else { ScrollView { content.frame(maxWidth: .infinity).thinScrollbar() } }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 26) {
            DemoNotice(store: store)
            header
            if exercises.isEmpty {
                emptyState
            } else {
                sessionCard
                exerciseList
            }
            deliverySection
            comingNext
        }
        .padding(.horizontal, 36).padding(.vertical, 32)
        .frame(maxWidth: 1000, alignment: .leading)
        .frame(maxWidth: .infinity)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Made from what you said")
            Text("Practice").font(.sora(34, .bold)).tracking(-1).foregroundStyle(Theme.deep)
                Text("Every exercise comes from your own sentences. Each one explains the idea first, and you can hear it before you say it.")
                .font(.inter(15)).foregroundStyle(Theme.mute)
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        let total = store.totalWords
        let goal = state.profile.unlockWords
        return HStack(spacing: 22) {
            MascotView(pose: .coach, size: 130)
            VStack(alignment: .leading, spacing: 8) {
                Text("Nothing to practise yet").font(.sora(18, .bold)).foregroundStyle(Theme.deep)
                Text(total < goal
                     ? "Clappin needs about \(goal.formatted()) of your words to find what repeats. You are at \(total.formatted())."
                     : "Your words are in, but no slip has repeated yet. Keep talking, and exercises show up here.")
                    .font(.inter(14)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                if AIService.isDeveloper {
                    Button("Load a demo transcript") { state.screen = .settings }
                        .buttonStyle(.pill(.chip)).padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 28)
    }

    // MARK: Today's session

    private var sessionCard: some View {
        let offer = state.sessionOffer
        return HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Text("TODAY'S SESSION").font(.inter(10.5, .bold)).tracking(1).foregroundStyle(Theme.mark)
                Text(offer.headline)
                    .font(.sora(22, .bold)).foregroundStyle(Theme.cream)
                Text(offer.detail)
                    .font(.inter(13)).foregroundStyle(Theme.cream.opacity(0.75))
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Button(offer.shortButton) { state.startSession(returnTo: .practice) }
                .buttonStyle(.pill(.amber, minWidth: 170))
        }
        .padding(26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.deep))
    }

    // MARK: Exercises

    private var exerciseList: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Pick one")
            VStack(spacing: 10) {
                ForEach(exercises) { drill in row(drill) }
            }
        }
    }

    private func row(_ drill: Drill) -> some View {
        HStack(alignment: .center, spacing: 16) {
            Text(drill.kindLabel.uppercased())
                .font(.inter(10, .bold)).tracking(0.8).foregroundStyle(Theme.markInk)
                .lineLimit(1).fixedSize()
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(Theme.peach))
                .frame(width: 128, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(drill.title).font(.inter(15, .semibold)).foregroundStyle(Theme.deep)
                Text(detail(for: drill)).font(.inter(13)).foregroundStyle(Theme.mute)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if case .say(let word, _, _) = drill {
                SpeakButton(player: state.player, text: word, compact: true)
            }
            Button("Practise") { state.practise(drill) }
                .buttonStyle(.pill(.chip, minWidth: 110))
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.panel))
    }

    private func detail(for drill: Drill) -> String {
        switch drill {
        case .fix(let pattern):
            let sentences = pattern.count == 1 ? "1 sentence" : "\(pattern.count) sentences"
            guard let example = pattern.examples.first else { return sentences }
            return "\(sentences) · \u{201C}\(example.said)\u{201D} \u{2192} \u{201C}\(example.better)\u{201D}"
        case .filler(let word, let times, let words):
            return "Said \(times) \(times == 1 ? "time" : "times") in \(words.formatted()) words. Talk for 30 seconds without \u{201C}\(word)\u{201D}."
        case .vocab(let word, let uses, _):
            let swaps = VocabLibrary.entry(word)?.swaps.prefix(3).map(\.word).joined(separator: ", ") ?? ""
            return "Said \(uses) \(uses == 1 ? "time" : "times"). Try: \(swaps)."
        case .delivery:
            return "Talk for about 30 seconds and see your pace, pauses and pitch. Measured on this Mac, never uploaded."
        case .say(let word, let uses, let unclear):
            let spelling = PronunciationLibrary.word(word)?.respelling.lowercased() ?? ""
            let heard = unclear > 0 ? " Unclear \(unclear) \(unclear == 1 ? "time" : "times")." : ""
            return "\(spelling) · said \(uses) \(uses == 1 ? "time" : "times").\(heard)"
        }
    }

    // MARK: Delivery

    private var deliverySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Advanced")
            row(CoachingPlan.deliveryDrill())
        }
    }

    // MARK: Coming next

    private var comingNext: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Coming next")
            HStack(alignment: .top, spacing: 14) {
                soon("Say it shorter", "Retell a long answer in fewer words.")
                soon("Sound check on a word", "Compare how you said a word with how it should sound, sound by sound.")
            }
        }
    }

    private func soon(_ title: String, _ blurb: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.inter(15, .semibold)).foregroundStyle(Theme.deep)
                Spacer()
                Text("SOON").font(.inter(10, .bold)).tracking(0.8).foregroundStyle(Theme.mute)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Theme.side))
            }
            Text(blurb).font(.inter(13)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
    }
}
