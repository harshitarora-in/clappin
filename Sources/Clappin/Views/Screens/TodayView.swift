import SwiftUI

struct TodayView: View {
    @EnvironmentObject var state: AppState

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }

    private var shortcutReady: Bool {
        !state.profile.shortcutNeedsPermission || state.shortcutState == .granted
    }

    @Environment(\.isSnapshot) private var isSnapshot

    private var content: some View {
        VStack(alignment: .leading, spacing: 28) {
            DemoNotice(store: state.sentences)
            hero
            guideCard
            HStack(alignment: .top, spacing: 24) {
                goalsCard
                todayCard
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 36).padding(.vertical, 32)
        .frame(maxWidth: 1180)
    }

    var body: some View {
        if isSnapshot { content.frame(maxHeight: .infinity, alignment: .top) }
        else { ScrollView { content.frame(maxWidth: .infinity).thinScrollbar() } }
    }

    private var hero: some View {
        ZStack(alignment: .leading) {
            ArtImage(name: "bg-spotlight").scaledToFill().frame(maxWidth: .infinity).frame(height: 280).clipped()
            LinearGradient(colors: [Theme.deep.opacity(0.9), .clear], startPoint: .leading, endPoint: .trailing)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 12) {
                    Eyebrow(text: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)), onDark: true)
                    (Text("\(greeting), ").foregroundColor(Theme.cream) + Text(state.profile.name).foregroundColor(Theme.mark) + Text(".").foregroundColor(Theme.cream))
                        .font(.sora(38, .bold)).tracking(-1).lineLimit(1)
                    Text(stats.sentences == 0 ? "Nothing captured yet today."
                         : "\(stats.sentences) \(stats.sentences == 1 ? "sentence" : "sentences") captured today.")
                        .font(.inter(16)).foregroundStyle(Theme.cream.opacity(0.9)).lineLimit(1)
                    heroAction.padding(.top, 4)
                }
                Spacer()
                MascotView(pose: .achiever, size: 220).padding(.trailing, 24)
            }
            .padding(.leading, 40)
        }
        .frame(height: 280)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .shadow(color: Theme.shadow, radius: 16, y: 12)
    }

    private var holdWord: String {
        guard let first = state.profile.shortcutKeys.first else { return "Hold" }
        if first.hasPrefix("Right ") { return "Hold right" }
        if first.hasPrefix("Left ") { return "Hold left" }
        return "Hold"
    }

    @ViewBuilder private var heroAction: some View {
        if shortcutReady {
            HStack(spacing: 10) {
                Text(holdWord).font(.inter(16)).foregroundStyle(Theme.cream.opacity(0.9))
                ShortcutKeys(keys: state.profile.shortcutKeys, maxHeight: 28, maxWidth: 160, onDark: true, compact: true)
                Text("and say anything to get started.").font(.inter(16)).foregroundStyle(Theme.cream.opacity(0.9))
            }
            .lineLimit(1)
        } else {
            Button("Allow your shortcut") { state.screen = .settings }.buttonStyle(.pill(.amber))
        }
    }

    // MARK: Cards (same anatomy: eyebrow, then rows of the same height)

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(text: "Your goals")
                Spacer()
                Button("Edit") { state.screen = .settings }
                    .buttonStyle(.plain).font(.inter(12.5, .semibold)).foregroundStyle(Theme.primary)
            }
            if state.profile.goals.isEmpty { goalPicker } else { goalRows }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card(padding: 26)
    }

    private var goalRows: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(state.profile.goals.enumerated()), id: \.element) { i, g in
                HStack(spacing: 14) {
                    BrandIcon(name: g.icon, size: 34)
                        .frame(width: 48, height: 48).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.peach))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(g == .custom && !state.profile.customGoal.isEmpty ? state.profile.customGoal : g.label)
                            .font(.sora(15, .semibold)).foregroundStyle(Theme.deep).lineLimit(1)
                        Text(g.skills.isEmpty ? "Chosen from your words" : g.skills.map(\.rawValue).joined(separator: " · "))
                            .font(.inter(12.5)).foregroundStyle(Theme.mute).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if i == 0 {
                        Text("Main focus").font(.inter(11, .bold)).foregroundStyle(Theme.markInk).lineLimit(1)
                            .padding(.horizontal, 10).frame(height: 24).background(Capsule().fill(Theme.peach))
                    }
                }
            }
        }
    }

    /// Profiles saved before goals were asked for have none. Instead of an empty card, let them pick right here.
    private var goalPicker: some View {
        let goals = GoalID.allCases.filter { $0 != .custom }
        return VStack(alignment: .leading, spacing: 14) {
            Text("Pick what you are working on. Your first pick is your main focus, and it shapes your sessions.")
                .font(.inter(13)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(Array(stride(from: 0, to: goals.count, by: 2)), id: \.self) { i in
                    GridRow {
                        goalPick(goals[i])
                        if i + 1 < goals.count { goalPick(goals[i + 1]) } else { Color.clear.frame(height: 34) }
                    }
                }
            }
        }
    }

    private func goalPick(_ goal: GoalID) -> some View {
        Button { state.profile.goals.append(goal) } label: {
            Text(goal.label).font(.inter(13, .semibold)).foregroundStyle(Theme.deep).lineLimit(1).minimumScaleFactor(0.85)
                .padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: 34)
                .background(Capsule().fill(Theme.side))
        }
        .buttonStyle(.plain)
    }

    private var stats: DayStats { DayStats(state.sentences.today) }

    /// One line of the Get started checklist. Each step is ticked by what the person has actually done.
    private struct GuideStep: Identifiable {
        let id: Int
        let title: String
        let detail: String
        let button: String
        let done: Bool
        let amber: Bool
        let action: () -> Void
    }

    /// A sentence the person actually said. Sample entries don't count.
    private var heardYou: Bool { state.sentences.items.contains { $0.demo != true } }

    private var guideSteps: [GuideStep] {
        let shortcutOK = shortcutReady
        return [
            GuideStep(id: 0, title: "Pick what you are working on", detail: "Your first goal becomes your main focus.",
                      button: "Pick goals", done: !state.profile.goals.isEmpty, amber: true,
                      action: { state.screen = .settings }),
            GuideStep(id: 1, title: "Say one sentence out loud",
                      detail: !heardYou ? (shortcutOK ? "Hold \(state.profile.shortcutSpoken) in any app, speak, then let go." : "Clappin needs your shortcut before it can listen.") : "Clappin heard you.",
                      button: shortcutOK ? "Start a session" : "Allow your shortcut",
                      done: heardYou, amber: true,
                      action: { if shortcutOK { state.startSession(returnTo: .today) } else { state.screen = .settings } }),
            GuideStep(id: 2, title: "Pass one drill", detail: "Practice has short drills. Get 75% right to pass one.",
                      button: "Open Practice", done: state.profile.everPassedDrill, amber: true,
                      action: { state.screen = .practice })
        ]
    }

    @ViewBuilder private var guideCard: some View {
        let steps = guideSteps
        if !state.profile.guideHidden && steps.contains(where: { !$0.done }) {
            let next = steps.firstIndex(where: { !$0.done })
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: "Get started")
                        Text("\(steps.filter(\.done).count) of \(steps.count) done")
                            .font(.sora(20, .bold)).foregroundStyle(Theme.deep)
                    }
                    Spacer()
                    Button("Hide this") { state.profile.guideHidden = true }
                        .buttonStyle(.plain).font(.inter(12.5, .semibold)).foregroundStyle(Theme.primary)
                }
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(step.done ? Theme.primary : (i == next ? Theme.mark : Theme.side))
                            Text(step.done ? "\u{2713}" : "\(i + 1)").font(.inter(13, .bold))
                                .foregroundStyle(step.done || i == next ? Color.white : Theme.deep)
                        }
                        .frame(width: 30, height: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(step.title).font(.sora(15, .semibold))
                                .foregroundStyle(step.done ? Theme.mute : Theme.deep).strikethrough(step.done)
                            Text(step.detail).font(.inter(12.5)).foregroundStyle(Theme.mute).lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        if !step.done {
                            Button(step.button, action: step.action)
                                .buttonStyle(.pill(i == next ? .amber : .outline))
                        }
                    }
                }
            }
            .card(padding: 26)
        }
    }
    private var streak: Streak { Streak(state.sentences.items) }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Eyebrow(text: "Today so far")
            HStack(spacing: 0) {
                stat("\(stats.sentences)", "Sentences")
                stat(stats.seconds > 0 ? stats.clock : "0:00", "Time spoken")
                stat("\(stats.words)", "Words")
            }
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack(spacing: 10) {
                Image(systemName: "flame.fill").font(.system(size: 20))
                    .foregroundStyle(streak.current > 0 ? Theme.mark : Theme.mute.opacity(0.45)).frame(width: 28)
                Text(streak.line).font(.inter(13.5)).foregroundStyle(Theme.mute).lineLimit(1).minimumScaleFactor(0.85)
            }
            HStack(spacing: 10) {
                BrandIcon(name: "icon-daily-plan", size: 28)
                Text("Your wrap-up arrives at \(state.profile.reminderHour > 12 ? state.profile.reminderHour - 12 : state.profile.reminderHour) \(state.profile.reminderHour >= 12 ? "pm" : "am").")
                    .font(.inter(13.5)).foregroundStyle(Theme.mute).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card(Theme.tint.opacity(0.7), padding: 26)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.sora(34, .bold)).foregroundStyle(Theme.deep).monospacedDigit()
            Text(label).font(.inter(12.5)).foregroundStyle(Theme.mute).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
