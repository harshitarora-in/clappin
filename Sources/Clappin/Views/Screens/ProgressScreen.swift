import SwiftUI
import Charts

/// Progress from your own sentences only. Charts for the last two weeks once there is enough speech to say anything fair,
/// then one short list of what to work on. Locked until the user's unlock number of words.
struct ProgressScreen: View {
    @ObservedObject var store: SentenceStore
    @EnvironmentObject private var state: AppState
    @Environment(\.isSnapshot) private var isSnapshot

    private var goal: Int { state.profile.unlockWords }
    private var total: Int { store.totalWords }
    private var days: [DayPoint] { ProgressData.days(store.items) }
    private var drills: [Drill] { CoachingPlan.drills(from: store.items) }
    private var insights: [Insight] { InsightEngine.build(from: store.items) }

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
            if drills.isEmpty { prepCard } else { sessionCard }
            if total < goal { lockedCard }
            if total >= InsightEngine.minimumWords { chartGrid }
            if !insights.isEmpty { workOnSection }
        }
        .padding(.horizontal, 36).padding(.vertical, 32)
        .frame(maxWidth: 1180, alignment: .leading)
        .frame(maxWidth: .infinity)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Progress")
            Text("How you're talking").font(.sora(34, .bold)).tracking(-1).foregroundStyle(Theme.deep)
            Text("Built only from what you actually said. Counted from English fillers only.")
                .font(.inter(15)).foregroundStyle(Theme.mute)
        }
    }

    // MARK: Session

    /// Today's session, ready to start, resume or retry, with the words it is built from.
    private var sessionCard: some View {
        let offer = state.sessionOffer
        let today = store.todayWords
        let minimum = state.profile.dailyMinimumWords
        return HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Text("TODAY'S SESSION").font(.inter(10.5, .bold)).tracking(1).foregroundStyle(Theme.mark)
                Text(offer.headline)
                    .font(.sora(22, .bold)).foregroundStyle(Theme.cream)
                Text(offer.detail)
                    .font(.inter(13)).foregroundStyle(Theme.cream.opacity(0.75))
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Text("\(today.formatted()) of \(minimum.formatted()) words today.")
                    .font(.inter(12)).foregroundStyle(Theme.cream.opacity(0.6))
            }
            Spacer(minLength: 12)
            Button(offer.shortButton) { state.startSession(returnTo: .progress) }
                .buttonStyle(.pill(.amber, minWidth: 170))
        }
        .padding(26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.deep))
    }

    /// What the onboarding answers mean in practice, and how close today is to a prepared session.
    private var prepCard: some View {
        let minimum = state.profile.dailyMinimumWords
        let today = store.todayWords
        let ready = today >= minimum
        return HStack(alignment: .center, spacing: 22) {
            Image(systemName: ready ? "checkmark.seal.fill" : "waveform")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(ready ? Theme.primary : Theme.mark)
            VStack(alignment: .leading, spacing: 6) {
                Text(ready ? "Today's session is ready to prepare" : "Talk a little more to prepare today's session")
                    .font(.sora(17, .bold)).foregroundStyle(Theme.deep)
                Text("\(today.formatted()) of \(minimum.formatted()) words today. Each session is built from your own speech, so it needs at least \(minimum.formatted()) words a day to teach you something.")
                    .font(.inter(13.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card(padding: 24)
    }

    private var lockedCard: some View {
        HStack(alignment: .center, spacing: 28) {
            MascotView(pose: .listening, size: 110)
            VStack(alignment: .leading, spacing: 12) {
                Text("Unlocks at \(goal.formatted()) words").font(.sora(20, .bold)).foregroundStyle(Theme.deep)
                Text("That's about \(goal / 100) short emails. Keep talking through your day, and at \(goal.formatted()) words your session opens and your first numbers appear here.")
                    .font(.inter(14)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                bar(Double(total) / Double(goal))
                    .frame(maxWidth: 420)
                Text("\(total.formatted()) of \(goal.formatted()) words")
                    .font(.inter(12.5, .semibold)).foregroundStyle(Theme.markInk).monospacedDigit()
            }
        }
        .card(padding: 28)
    }

    private func bar(_ value: Double) -> some View {
        Capsule().fill(Theme.peach).frame(height: 8)
            .overlay(alignment: .leading) {
                GeometryReader { g in
                    Capsule().fill(Theme.mark).frame(width: g.size.width * CGFloat(min(max(value, 0), 1)))
                }
            }
    }

    // MARK: Charts

    private var chartGrid: some View {
        let columns = [GridItem(.flexible(), spacing: 18, alignment: .top), GridItem(.flexible(), spacing: 18, alignment: .top)]
        return VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "The last 14 days")
            LazyVGrid(columns: columns, spacing: 18) {
                wordsChart
                fillerChart
                paceChart
                topFillersChart
            }
            if AIService.isDeveloper, store.demoItems.count > 0 {
                Text("Includes \(store.demoItems.count) demo entries.").font(.inter(12)).foregroundStyle(Theme.mute)
            }
        }
    }

    private func chartCard<Plot: View>(_ title: String, _ figure: String, _ caption: String, tint: Color = Theme.deep,
                                       @ViewBuilder chart: () -> Plot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(.inter(10.5, .bold)).tracking(1).foregroundStyle(Theme.mute)
            Text(figure).font(.sora(26, .bold)).foregroundStyle(tint).monospacedDigit()
            Text(caption).font(.inter(12.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            chart().frame(height: 150).padding(.top, 10)
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
    }

    private var dayAxis: some AxisContent {
        AxisMarks(values: days.enumerated().filter { $0.offset % 3 == 1 }.map(\.element.day)) { _ in
            AxisValueLabel(format: .dateTime.day().month(.abbreviated), anchor: .top)
                .font(.inter(10.5)).foregroundStyle(Theme.mute)
        }
    }

    private func valueAxis(_ values: [Int]? = nil) -> some AxisContent {
        AxisMarks(position: .leading, values: values.map { AxisMarkValues.automatic(desiredCount: $0.count) } ?? .automatic(desiredCount: 4)) { _ in
            AxisGridLine().foregroundStyle(Theme.line)
            AxisValueLabel().font(.inter(10.5)).foregroundStyle(Theme.mute)
        }
    }

    private var domain: ClosedRange<Date> { (days.first?.day ?? .now)...(days.last?.day ?? .now) }

    private var wordsChart: some View {
        let minimum = state.profile.dailyMinimumWords
        let week = days.suffix(7).reduce(0) { $0 + $1.words }
        return chartCard("Words spoken", week.formatted(),
                         "in the last 7 days. The dashed line is your daily minimum of \(minimum.formatted()).") {
            Chart {
                ForEach(days) { point in
                    BarMark(x: .value("Day", point.day, unit: .day), y: .value("Words", point.words))
                        .foregroundStyle(point.words >= minimum ? Theme.primary : Theme.soft)
                        .cornerRadius(3)
                }
                RuleMark(y: .value("Minimum", minimum))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Theme.mark)
            }
            .chartXScale(range: .plotDimension(padding: 10))
            .chartXAxis { dayAxis }
            .chartYAxis { valueAxis() }
        }
    }

    private var fillerChart: some View {
        let measured = days.compactMap { point in point.per100.map { (day: point.day, value: $0) } }
        let latest = measured.last?.value
        let caption: String = {
            guard let first = measured.first?.value, let latest, measured.count >= 2 else {
                return "Fillers per 100 words, each day. Lower is better."
            }
            if abs(latest - first) < 0.3 { return "About the same as at the start. The dashed line is a good target: 2." }
            return latest < first
                ? "Down from \(String(format: "%.1f", first)) at the start. Keep it going."
                : "Up from \(String(format: "%.1f", first)) at the start. Worth a look."
        }()
        let tint: Color = (latest ?? 0) < 2 ? Theme.primary : ((latest ?? 0) >= 4 ? Theme.markInk : Theme.deep)
        let top = max(6, ceil((measured.map(\.value).max() ?? 6) + 1))
        return chartCard("Fillers", latest.map { String(format: "%.1f per 100 words", $0) } ?? "Not enough yet", caption, tint: tint) {
            Chart {
                ForEach(Array(measured.enumerated()), id: \.offset) { _, entry in
                    AreaMark(x: .value("Day", entry.day, unit: .day), y: .value("Per 100", entry.value))
                        .foregroundStyle(Theme.mark.opacity(0.12)).interpolationMethod(.monotone)
                    LineMark(x: .value("Day", entry.day, unit: .day), y: .value("Per 100", entry.value))
                        .foregroundStyle(Theme.mark).interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    PointMark(x: .value("Day", entry.day, unit: .day), y: .value("Per 100", entry.value))
                        .foregroundStyle(Theme.mark).symbolSize(28)
                }
                RuleMark(y: .value("Target", 2))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Theme.primary)
            }
            .chartXScale(domain: domain, range: .plotDimension(padding: 10))
            .chartXAxis { dayAxis }
            .chartYScale(domain: 0...top)
            .chartYAxis { valueAxis() }
        }
    }

    private var paceChart: some View {
        let measured = days.compactMap { point in point.pace.map { (day: point.day, value: $0) } }
        let latest = measured.last?.value
        let caption: String = {
            guard let latest else { return "Words a minute on days you were timed. The green band is a comfortable 120 to 170." }
            if latest < 120 { return "A little slow. Most listeners are comfortable between 120 and 170." }
            if latest > 170 { return "A little fast. Slow down so each word lands." }
            return "In the comfortable band of 120 to 170."
        }()
        return chartCard("Pace", latest.map { "\($0) words a minute" } ?? "Not enough yet", caption) {
            Chart {
                RectangleMark(xStart: .value("From", domain.lowerBound), xEnd: .value("To", domain.upperBound),
                              yStart: .value("Low", 120), yEnd: .value("High", 170))
                    .foregroundStyle(Theme.tint)
                ForEach(Array(measured.enumerated()), id: \.offset) { _, entry in
                    LineMark(x: .value("Day", entry.day, unit: .day), y: .value("Pace", entry.value))
                        .foregroundStyle(Theme.primary).interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    PointMark(x: .value("Day", entry.day, unit: .day), y: .value("Pace", entry.value))
                        .foregroundStyle(Theme.primary).symbolSize(28)
                }
            }
            .chartXScale(domain: domain, range: .plotDimension(padding: 10))
            .chartXAxis { dayAxis }
            .chartYScale(domain: 80...220)
            .chartYAxis { valueAxis([100, 140, 180, 220]) }
        }
    }

    private var topFillersChart: some View {
        let stats = DayStats(store.items)
        let counts = Array(stats.fillerCounts.prefix(5))
        let top = counts.first
        return chartCard("Most common fillers",
                         top.map { "\u{201C}\($0.word)\u{201D}" } ?? "None caught",
                         top.map { "\($0.count) \($0.count == 1 ? "time" : "times"). \(stats.fillerTotal) fillers in all." }
                            ?? "No English fillers in your words so far.") {
            Chart(counts, id: \.word) { entry in
                BarMark(x: .value("Count", entry.count), y: .value("Filler", entry.word))
                    .foregroundStyle(entry.word == top?.word ? Theme.mark : Theme.soft)
                    .cornerRadius(3)
                    .annotation(position: .trailing) {
                        Text("\(entry.count)").font(.inter(11, .semibold)).foregroundStyle(Theme.mute)
                    }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading) { _ in AxisValueLabel().font(.inter(12)).foregroundStyle(Theme.ink) }
            }
        }
    }

    // MARK: Work on next

    /// The findings, as one list instead of a card each.
    private var workOnSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "What to work on")
            VStack(spacing: 0) {
                ForEach(Array(insights.enumerated()), id: \.element.id) { index, insight in
                    if index > 0 { Divider().overlay(Theme.line) }
                    insightRow(insight)
                }
            }
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        }
    }

    private func insightRow(_ insight: Insight) -> some View {
        let tint: Color = insight.tone == .good ? Theme.primary : (insight.tone == .watch ? Theme.mark : Theme.mute)
        return HStack(alignment: .center, spacing: 16) {
            Image(systemName: insight.symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(Circle().fill(tint.opacity(0.12)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(insight.label.uppercased()).font(.inter(10, .bold)).tracking(0.9).foregroundStyle(tint).lineLimit(1)
                    Text(insight.headline).font(.inter(14.5, .semibold)).foregroundStyle(Theme.deep).lineLimit(1)
                }
                Text(insight.detail).font(.inter(12.5)).foregroundStyle(Theme.mute)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if let drill = insight.drill {
                Button(insight.action) { state.practise(drill, returnTo: .progress) }
                    .buttonStyle(.pill(.chip, minWidth: 120))
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
    }
}
