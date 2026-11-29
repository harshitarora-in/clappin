import SwiftUI

/// Today's sentences, counted and shown. Every number comes from what was actually saved.
struct WrapUpView: View {
    @ObservedObject var store: SentenceStore
    @EnvironmentObject var state: AppState
    @Environment(\.isSnapshot) private var isSnapshot

    private var today: [Sentence] { store.today }
    private var stats: DayStats { DayStats(today) }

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
            if today.isEmpty {
                emptyState
            } else {
                statRow
                HStack(alignment: .top, spacing: 24) {
                    fillersCard.frame(width: 340)
                    sentencesCard.frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 36).padding(.vertical, 32)
        .frame(maxWidth: 1180, alignment: .leading)
        .frame(maxWidth: .infinity)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            Text("Daily Wrap-up").font(.sora(34, .bold)).tracking(-1).foregroundStyle(Theme.deep)
            Text(today.isEmpty
                 ? "Nothing captured yet today. Hold your shortcut and say something."
                 : "Your day in words. Fillers and slips from what you actually said.")
                .font(.inter(15)).foregroundStyle(Theme.mute)
            if !CoachingPlan.drills(from: store.items).isEmpty {
                Button(state.sessionOffer.button) { state.startSession() }
                    .buttonStyle(.pill(.primary, minWidth: 220))
                    .padding(.top, 10)
            }
        }
    }

    private var emptyState: some View {
        HStack(spacing: 22) {
            MascotView(pose: .listening, size: 120)
            VStack(alignment: .leading, spacing: 6) {
                Text("No sentences yet").font(.sora(18, .bold)).foregroundStyle(Theme.deep)
                Text("Hold \(state.profile.shortcutSpoken) in any app and speak. Your wrap-up fills in here.")
                    .font(.inter(14)).foregroundStyle(Theme.mute)
            }
        }
        .card(padding: 28)
    }

    private var statRow: some View {
        HStack(spacing: 0) {
            stat("\(stats.sentences)", "Sentences")
            stat("\(stats.words)", "Words")
            stat(stats.seconds > 0 ? stats.clock : "—", "Time spoken")
            stat(stats.pace.map { "\($0)" } ?? "—", "Words a minute")
            stat("\(stats.fillerTotal)", "Fillers")
        }
        .card(padding: 22)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.sora(30, .bold)).foregroundStyle(Theme.deep).monospacedDigit()
            Text(label).font(.inter(12.5)).foregroundStyle(Theme.mute).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var fillersCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Eyebrow(text: "Filler words today")
            if stats.fillerCounts.isEmpty {
                Text("None caught today. Clappin flags English fillers.")
                    .font(.inter(13.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            } else {
                let top = stats.fillerCounts.first?.count ?? 1
                ForEach(Array(stats.fillerCounts.prefix(8).enumerated()), id: \.offset) { _, f in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("“\(f.word)”").font(.inter(14, .semibold)).foregroundStyle(Theme.deep)
                            Spacer()
                            Text("\(f.count)×").font(.inter(13, .semibold)).foregroundStyle(Theme.markInk).monospacedDigit()
                        }
                        Capsule().fill(Theme.peach).frame(height: 6)
                            .overlay(alignment: .leading) {
                                GeometryReader { g in
                                    Capsule().fill(Theme.mark).frame(width: g.size.width * CGFloat(f.count) / CGFloat(top))
                                }
                            }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 24)
    }

    private var sentencesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "What you said")
            VStack(spacing: 10) {
                ForEach(today) { s in sentenceRow(s) }
            }
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 24)
    }

    private func sentenceRow(_ s: Sentence) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(highlighted(s))
                .font(.inter(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            if let cleaned = s.cleaned {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12)).foregroundStyle(Theme.primary)
                    Text(cleaned).font(.inter(14, .semibold)).foregroundStyle(Theme.deep).fixedSize(horizontal: false, vertical: true)
                }
            } else if let err = s.cleanError {
                Text(err).font(.inter(12)).foregroundStyle(Theme.markInk).fixedSize(horizontal: false, vertical: true)
            } else if state.canTidy {
                Text("Cleaning…").font(.inter(12)).foregroundStyle(Theme.mute)
            } else {
                Text("Turn on online help in Settings to clean this up.").font(.inter(12)).foregroundStyle(Theme.mute)
            }
            if let issues = s.issues, !issues.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(issues) { issue in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(issue.kind.label.uppercased())
                                .font(.inter(10, .bold)).tracking(0.8).foregroundStyle(Theme.markInk)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Capsule().fill(Theme.peach))
                            Text("\(issue.said)  \u{2192}  \(issue.better)")
                                .font(.inter(13)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            if AIService.isDeveloper, let engine = s.engine, let latency = s.latency {
                let name = CleanupEngine(rawValue: engine)?.label ?? engine
                Text("\(name) · \(String(format: "%.1f", latency)) s from key release" + (s.detail.map { " · \($0)" } ?? ""))
                    .font(.inter(11, .semibold)).foregroundStyle(Theme.mute)
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.side.opacity(0.7)))
    }

    /// The sentence with each filler marked in amber, so you can see what was counted.
    private func highlighted(_ s: Sentence) -> AttributedString {
        var a = AttributedString(s.said)
        for f in s.fillers {
            if let r = a.range(of: f, options: [.caseInsensitive]) { a[r].backgroundColor = Theme.mark.opacity(0.28) }
        }
        return a
    }
}
