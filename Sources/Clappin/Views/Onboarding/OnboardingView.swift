import SwiftUI

/// Step indices. Permissions come before Try it so the shortcut can really work when you test it.
enum OB {
    static let welcome = 0, how = 1, name = 2, goals = 3, accent = 4
    static let shortcut = 5, permissions = 6, tryIt = 7, talk = 8, session = 9, review = 10
    static let last = 10
    static let darkSteps: Set<Int> = [welcome, tryIt, talk, session, review]
}

private struct SnapshotKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var isSnapshot: Bool {
        get { self[SnapshotKey.self] }
        set { self[SnapshotKey.self] = newValue }
    }
}

/// 11 steps in 4 groups (Intro, About you, Set up, Review). See Clappin Product Spec §4.
struct OnboardingView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.isSnapshot) private var snapshot
    @State private var returnToReview = false
    @State private var nudge = 0
    @State private var warn = false
    private let groups = ["Intro", "About you", "Set up", "Review"]
    private let groupOfStep = [0, 0, 1, 1, 1, 2, 2, 2, 2, 2, 3]

    private var step: Int { min(max(state.onboardingStep, 0), OB.last) }
    private var dark: Bool { OB.darkSteps.contains(step) }
    private var p: Profile { state.profile }

    private var background: Color {
        switch step {
        case OB.welcome, OB.tryIt, OB.talk, OB.session, OB.review: Theme.deep
        case OB.name: Theme.tint
        case OB.goals, OB.permissions: Theme.peach
        case OB.accent: Theme.tint
        case OB.shortcut: Theme.cream
        default: Theme.cream
        }
    }

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            backdrop.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                scrollingContent
                footer
            }
        }
        .animation(snapshot ? nil : .easeInOut(duration: 0.4), value: step)
        .ignoresSafeArea(.container, edges: .top)
    }

    @ViewBuilder private var backdrop: some View {
        switch step {
        case OB.welcome:
            ArtImage(name: "bg-spotlight").scaledToFill()
            LinearGradient(colors: [Theme.deep.opacity(0.85), Theme.deep.opacity(0.2)], startPoint: .leading, endPoint: .trailing)
        case OB.tryIt, OB.talk, OB.session:
            ArtImage(name: "bg-glow").scaledToFill()
            Theme.deep.opacity(0.25)
        case OB.review:
            ArtImage(name: "bg-waves").scaledToFill()
            Theme.deep.opacity(0.18)
        default: Color.clear
        }
    }

    // MARK: Layout pieces

    private var header: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(groups.indices, id: \.self) { g in
                    let current = groupOfStep[step] == g, done = groupOfStep[step] > g
                    HStack(spacing: 7) {
                        if done { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)) }
                        else if current { Circle().fill(Theme.mark).frame(width: 6, height: 6) }
                        Text(groups[g]).font(.inter(12.5, .semibold))
                    }
                    .foregroundStyle(current ? Theme.deep : (dark ? Theme.cream.opacity(0.8) : Theme.mute))
                    .padding(.horizontal, 15).frame(height: 32)
                    .background(Capsule().fill(current ? Theme.cream : .clear))
                    .overlay(Capsule().strokeBorder(current ? .clear : (dark ? Theme.cream.opacity(0.28) : Theme.line)))
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill((dark ? Theme.cream : Theme.deep).opacity(0.12))
                    Capsule().fill(Theme.mark).frame(width: geo.size.width * CGFloat(step + 1) / CGFloat(OB.last + 1))
                }
            }
            .frame(width: 320, height: 4)
        }
        .padding(.top, 36).padding(.bottom, 8)
    }

    @ViewBuilder private var scrollingContent: some View {
        if snapshot {
            content.id(step).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            GeometryReader { geo in
                ScrollView {
                    content.id(step)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                        .transition(.opacity)
                        .thinScrollbar()
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    /// Centred navigation: hint above, Back and the main button side by side under the content.
    private var footer: some View {
        VStack(spacing: 14) {
            Text(hint.isEmpty ? " " : hint).font(.inter(13.5, .medium))
                .foregroundStyle(warn ? Theme.markInk : (dark ? Theme.cream.opacity(0.8) : Theme.mute))
                .offset(x: warn ? CGFloat(sin(Double(nudge) * 2.0)) * 5 : 0)
            HStack(spacing: 12) {
                if step > 0 || returnToReview {
                    Button(returnToReview ? "Back to review" : "Back") { back() }
                        .buttonStyle(.pill(dark ? .outlineOnDark : .outline))
                }
                Button(ctaLabel) { next() }
                    .buttonStyle(.pill(dark ? .amber : .primary, minWidth: 200))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8).padding(.bottom, 36)
    }

    @ViewBuilder private var content: some View {
        switch step {
        case OB.welcome: WelcomeStep()
        case OB.how: HowItWorksStep()
        case OB.name: NameStep()
        case OB.goals: GoalsStep(nudge: triggerNudge)
        case OB.accent: AccentStep()
        case OB.shortcut: ShortcutStep()
        case OB.permissions: PermissionsStep()
        case OB.tryIt: TryItStep()
        case OB.talk: TalkStep()
        case OB.session: SessionStep()
        default: ReviewStep(edit: edit)
        }
    }

    // MARK: Validation / navigation

    private var blank: (String) -> Bool { { $0.trimmingCharacters(in: .whitespaces).isEmpty } }

    private var valid: Bool {
        switch step {
        case OB.name: !blank(p.name)
        case OB.goals: !p.goals.isEmpty && (!p.goals.contains(.custom) || !blank(p.customGoal))
        case OB.talk: p.talkVolume != nil
        case OB.session: p.sessionTime != nil
        default: true
        }
    }

    private var hint: String {
        switch step {
        case OB.welcome: return "About 2 minutes"
        case OB.how: return ""
        case OB.name: return valid ? "" : "Type your name to continue"
        case OB.goals:
            if p.goals.isEmpty { return "Pick at least one goal" }
            if p.goals.contains(.custom) && blank(p.customGoal) { return "Describe your own goal in a few words" }
            return p.goals.count == 3 ? "3 of 3 picked. Tap one to swap it out." : "\(p.goals.count) of 3 picked"
        case OB.accent: return "Tap Hear it on each to compare"
        case OB.shortcut: return "You can change this anytime in Settings"
        case OB.permissions: return "\(state.grantedCount) of \(state.neededCount) allowed"
        case OB.tryIt: return p.shortcutTested ? "That worked." : "Optional. You can skip this."
        case OB.talk: return p.talkVolume == nil ? "Pick one to continue" : ""
        case OB.session: return p.sessionTime == nil ? "Pick a time to continue" : ""
        default: return ""
        }
    }

    private var ctaLabel: String {
        if returnToReview { return "Save changes" }
        switch step {
        case OB.welcome: return "Get started"
        case OB.how: return "Continue"
        case OB.permissions: return state.grantedCount == state.neededCount ? "Continue" : "Skip for now"
        case OB.tryIt: return p.shortcutTested ? "Continue" : "Skip for now"
        case OB.review: return "Open Clappin"
        default: return "Continue"
        }
    }

    private func triggerNudge() {
        warn = true
        withAnimation(.linear(duration: 0.4)) { nudge += 6 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { warn = false }
    }

    private func next() {
        guard valid else { triggerNudge(); return }
        warn = false
        if returnToReview { returnToReview = false; state.onboardingStep = OB.review; return }
        if step == OB.review { state.finishOnboarding(); return }
        state.onboardingStep = step + 1
    }

    private func back() {
        warn = false
        if returnToReview { returnToReview = false; state.onboardingStep = OB.review; return }
        state.onboardingStep = max(0, step - 1)
    }

    private func edit(_ target: Int) { returnToReview = true; state.onboardingStep = target }
}

// MARK: - Shared bits

struct StepHeader: View {
    let title: String
    var subtitle: String? = nil
    var onDark = false
    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.sora(40, .bold)).tracking(-1.3)
                .foregroundStyle(onDark ? Theme.cream : Theme.deep).multilineTextAlignment(.center)
            if let subtitle {
                Text(subtitle).font(.inter(17)).lineSpacing(3)
                    .foregroundStyle(onDark ? Theme.cream.opacity(0.85) : Theme.mute)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 720)
            }
        }
    }
}

struct Bubble: View {
    let title: String
    let detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.sora(17, .semibold)).foregroundStyle(Theme.deep)
            Text(detail).font(.inter(14)).foregroundStyle(Theme.mute)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .background(UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: 6, bottomTrailingRadius: 24, topTrailingRadius: 24, style: .continuous).fill(Theme.panel))
        .shadow(color: Theme.shadow, radius: 12, y: 6)
    }
}

extension View {
    /// Frosted "liquid glass" panel for dark backgrounds. Works on every supported macOS version.
    func glassPanel(radius: CGFloat = 30) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(shape.fill(Color.black.opacity(0.28)))
            .background(shape.fill(LinearGradient(colors: [Theme.cream.opacity(0.10), Theme.cream.opacity(0.02)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Theme.cream.opacity(0.55), Theme.cream.opacity(0.06), Theme.cream.opacity(0.22)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 30, y: 16)
    }
}
