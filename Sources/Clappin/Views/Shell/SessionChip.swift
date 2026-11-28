import SwiftUI
import AppKit

/// The header's session status. A progress ring around a clap that fills as you talk,
/// floats a "+N" each time you add words, and opens Progress when clicked.
///
/// Before the session unlocks it counts toward the user's unlock number. After that it tracks today's words
/// against their daily minimum, so every session has enough of their own speech to work with.
struct SessionChip: View {
    @EnvironmentObject var state: AppState
    @State private var hovering = false
    @State private var popText: String?
    @State private var popLifted = false
    @State private var clapPulse = false

    private var total: Int { state.sentences.totalWords }
    private var today: Int { state.sentences.todayWords }
    private var unlockGoal: Int { state.profile.unlockWords }
    private var dailyMinimum: Int { state.profile.dailyMinimumWords }

    private var unlocked: Bool { total >= unlockGoal }
    private var dailyReady: Bool { unlocked && today >= dailyMinimum }

    /// What the ring is counting right now, and what it counts toward.
    private var current: Int { unlocked ? today : total }
    private var target: Int { unlocked ? dailyMinimum : unlockGoal }
    private var progress: Double { min(1, Double(current) / Double(max(target, 1))) }
    private var timeName: String { state.profile.sessionTime?.label.lowercased() ?? "" }

    var body: some View {
        Button { state.screen = .progress } label: { chip }
            .buttonStyle(.plain)
            .onHover { inside in
                hovering = inside
                if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            .onChange(of: current) { old, new in if new > old { pop(new - old) } }
            .help(helpText)
    }

    private var chip: some View {
        HStack(spacing: 11) {
            ring
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.inter(13, .semibold)).foregroundStyle(Theme.deep).monospacedDigit()
                Text(subtitle).font(.inter(11)).foregroundStyle(hovering ? Theme.markInk : Theme.mute)
            }
            .frame(width: 188, alignment: .leading)
            .lineLimit(1)
        }
        .padding(.leading, 8).padding(.trailing, 18).frame(height: 46)
        .background(Capsule().fill(hovering ? Theme.panel : Theme.side))
        .overlay(Capsule().strokeBorder(hovering ? Theme.mark.opacity(0.85) : Theme.line, lineWidth: 1))
        .overlay(alignment: .topLeading) { floatingWords }
        .scaleEffect(hovering ? 1.03 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: hovering)
    }

    private var title: String {
        if dailyReady { return state.profile.sessionTime.map { "Session · \($0.label)" } ?? "Session ready" }
        return "\(current.formatted()) / \(target.formatted()) words" + (unlocked ? " today" : "")
    }

    private var subtitle: String {
        if hovering { return dailyReady ? "See your progress" : "Tap to see your progress" }
        if dailyReady { return "Ready. Clapp has enough to work with." }
        let session = timeName.isEmpty ? "session" : "\(timeName) session"
        return unlocked ? "to prepare your \(session)" : "to unlock your \(session)"
    }

    private var helpText: String {
        unlocked
            ? "Clappin needs about \(dailyMinimum.formatted()) words from you each day to prepare a session worth doing."
            : "Keep talking through your day. Your first session unlocks at \(unlockGoal.formatted()) words."
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(Theme.peach, lineWidth: 3)
            Circle().trim(from: 0, to: progress)
                .stroke(Theme.mark, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.8, dampingFraction: 0.8), value: progress)
            Text("👏")
                .font(.system(size: 15))
                .saturation(dailyReady ? 1 : 0)
                .opacity(dailyReady ? 1 : 0.55)
                .scaleEffect(dailyReady && clapPulse ? 1.14 : 1)
        }
        .frame(width: 32, height: 32)
        .onAppear { if dailyReady { startPulse() } }
        .onChange(of: dailyReady) { _, now in if now { startPulse() } else { clapPulse = false } }
    }

    private func startPulse() {
        withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) { clapPulse = true }
    }

    /// A "+12" that rises off the ring each time words are added.
    @ViewBuilder private var floatingWords: some View {
        if let popText {
            Text(popText)
                .font(.inter(12, .bold)).foregroundStyle(Theme.markInk)
                .offset(x: 14, y: popLifted ? -24 : -4)
                .opacity(popLifted ? 0 : 1)
        }
    }

    private func pop(_ added: Int) {
        popLifted = false
        popText = "+\(added)"
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 1.0)) { popLifted = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { popText = nil }
    }
}
