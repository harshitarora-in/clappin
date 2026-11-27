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
            hero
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
        else { ScrollView { content } }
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
                    Text("Nothing captured yet today.").font(.inter(16)).foregroundStyle(Theme.cream.opacity(0.9)).lineLimit(1)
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
            Eyebrow(text: "Your goals")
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
                if state.profile.goals.isEmpty { Text("No goals yet.").font(.inter(13)).foregroundStyle(Theme.mute) }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card(padding: 26)
    }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Eyebrow(text: "Today so far")
            HStack(spacing: 0) {
                stat("0", "Conversations")
                stat("0", "Minutes")
                stat("0", "Words")
            }
            Rectangle().fill(Theme.line).frame(height: 1)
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
