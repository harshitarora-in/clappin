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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                hero
                HStack(alignment: .top, spacing: 20) {
                    goalsCard
                    whereCard
                }
            }
            .padding(32)
        }
    }

    private var hero: some View {
        ZStack(alignment: .leading) {
            ArtImage(name: "bg-spotlight").scaledToFill().frame(maxWidth: .infinity).frame(height: 300).clipped()
            LinearGradient(colors: [Theme.deep.opacity(0.85), .clear], startPoint: .leading, endPoint: .trailing)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 14) {
                    Eyebrow(text: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)), onDark: true)
                    (Text("\(greeting), ").foregroundColor(Theme.cream) + Text(state.profile.name).foregroundColor(Theme.mark) + Text(".").foregroundColor(Theme.cream))
                        .font(.sora(36, .bold)).tracking(-1)
                    Text("Nothing captured yet today. Hold fn, say anything, and Clapp will start noticing.")
                        .font(.inter(14.5)).foregroundStyle(Theme.cream.opacity(0.85)).frame(maxWidth: 420, alignment: .leading)
                    HStack(spacing: 10) {
                        Text(state.shortcutState == .granted ? "Hold fn to talk" : "Shortcut needs permission")
                            .font(.sora(13, .semibold)).foregroundStyle(Theme.deep)
                            .padding(.horizontal, 18).frame(height: 40)
                            .background(Capsule().fill(Theme.mark))
                    }
                }
                Spacer()
                MascotView(pose: .achiever, size: 210).padding(.trailing, 20)
            }
            .padding(.leading, 36)
        }
        .frame(height: 300)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .shadow(color: Theme.shadow, radius: 16, y: 12)
    }

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Your goals")
            if state.profile.goals.isEmpty {
                Text("No goals yet.").font(.inter(13)).foregroundStyle(Theme.mute)
            }
            ForEach(Array(state.profile.goals.enumerated()), id: \.element) { i, g in
                HStack(spacing: 12) {
                    Text("\(i + 1)").font(.sora(12, .bold)).frame(width: 24, height: 24)
                        .background(Circle().fill(i == 0 ? Theme.mark : Theme.peach)).foregroundStyle(Theme.ink)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(g == .custom && !state.profile.customGoal.isEmpty ? state.profile.customGoal : g.label)
                            .font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                        Text("Baseline starts after your first few conversations").font(.inter(12)).foregroundStyle(Theme.mute)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).card()
    }

    private var whereCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Where you speak")
            FlowLayout(spacing: 8) {
                ForEach(state.profile.wheres) { w in
                    Label(w == .other && !state.profile.otherWhere.isEmpty ? state.profile.otherWhere : w.label, systemImage: w.symbol)
                        .font(.inter(12.5, .medium)).foregroundStyle(Theme.deep)
                        .padding(.horizontal, 12).padding(.vertical, 7).background(Capsule().fill(Theme.peach))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).card()
    }
}
