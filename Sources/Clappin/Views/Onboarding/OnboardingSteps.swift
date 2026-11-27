import SwiftUI
import AppKit

// MARK: - Small shared pieces

/// A brand icon sliced from the brand icon grid.
struct BrandIcon: View {
    let name: String
    var size: CGFloat = 40
    var body: some View { ArtImage(name: name).frame(width: size, height: size) }
}

/// A physical-looking key cap.
struct KeyCap: View {
    let label: String
    var width: CGFloat = 84
    var height: CGFloat = 84
    var fontSize: CGFloat = 28
    var pressed = false
    var onDark = false

    var body: some View {
        let top = pressed ? Theme.mark : (onDark ? Theme.cream : Theme.deep)
        let side = pressed ? Theme.markInk : (onDark ? Color(hex: 0xD9CBB5) : Color(hex: 0x082A20))
        let text = pressed ? Color(hex: 0x1E2A24) : (onDark ? Theme.deep : Theme.cream)
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(side).offset(y: pressed ? 2 : 6)
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(top).offset(y: pressed ? 4 : 0)
            Text(label).font(.sora(fontSize, .bold)).foregroundStyle(text).offset(y: pressed ? 4 : 0)
        }
        .frame(width: width, height: height + 6)
        .animation(.spring(duration: 0.18), value: pressed)
    }
}

/// Keys for a shortcut choice, sized to fit a given row height.
struct ShortcutKeys: View {
    let choice: ShortcutChoice
    var scale: CGFloat = 1
    var pressed = false
    var onDark = false

    var body: some View {
        HStack(spacing: 10 * scale) {
            switch choice {
            case .fn:
                KeyCap(label: "fn", width: 96 * scale, height: 84 * scale, fontSize: 30 * scale, pressed: pressed, onDark: onDark)
            case .optionSpace:
                KeyCap(label: "⌥", width: 64 * scale, height: 64 * scale, fontSize: 26 * scale, pressed: pressed, onDark: onDark)
                KeyCap(label: "Space", width: 120 * scale, height: 64 * scale, fontSize: 18 * scale, pressed: pressed, onDark: onDark)
            case .ctrlOptL:
                KeyCap(label: "⌃", width: 60 * scale, height: 64 * scale, fontSize: 24 * scale, pressed: pressed, onDark: onDark)
                KeyCap(label: "⌥", width: 60 * scale, height: 64 * scale, fontSize: 24 * scale, pressed: pressed, onDark: onDark)
                KeyCap(label: "L", width: 60 * scale, height: 64 * scale, fontSize: 24 * scale, pressed: pressed, onDark: onDark)
            }
        }
    }
}

// MARK: - 1 Welcome

struct WelcomeStep: View {
    var body: some View {
        HStack(spacing: 56) {
            VStack(alignment: .leading, spacing: 26) {
                ArtImage(name: "logo-mark").frame(width: 58, height: 58).padding(10)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.cream))
                (Text("Your voice deserves a ").foregroundColor(Theme.cream) + Text("stage.").foregroundColor(Theme.mark))
                    .font(.sora(60, .bold)).tracking(-2.2)
                Text("A speaking coach that learns from your real day, then helps you practise every evening.")
                    .font(.inter(21)).lineSpacing(4).foregroundStyle(Theme.cream.opacity(0.9))
                    .frame(maxWidth: 480, alignment: .leading)
                HStack(spacing: 10) {
                    pill("lock.shield.fill", "Private")
                    pill("hand.tap.fill", "Passive")
                    pill("clock.fill", "7 min a day")
                }
            }
            MascotView(pose: .achiever, size: 390)
        }
        .padding(.horizontal, 72)
    }

    private func pill(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.mark)
            Text(text).font(.sora(13.5, .semibold)).foregroundStyle(Theme.cream)
        }
        .padding(.horizontal, 16).frame(height: 38)
        .background(Capsule().fill(Theme.cream.opacity(0.14)))
        .overlay(Capsule().strokeBorder(Theme.cream.opacity(0.25)))
    }
}

// MARK: - 2 How it works

struct HowItWorksStep: View {
    @Binding var beat: Int

    var body: some View {
        VStack(spacing: 34) {
            StepHeader(title: "How Clappin works", subtitle: "Three steps. No extra effort during your day.")
            HStack(alignment: .center, spacing: 0) {
                StageCard(index: 1, title: "You talk", state: state(0),
                          caption: "Hold your shortcut in any app, whenever you want Clappin to listen.") { AppLogoGrid() }
                StageLink(symbol: "mic.fill", label: "Hold your\nshortcut", on: beat >= 1)
                StageCard(index: 2, title: "Clapp notices", state: state(1),
                          caption: "Spots the patterns across all your conversations. Audio stays on your Mac.") { PatternsVisual() }
                StageLink(symbol: "bell.fill", label: "Every\nevening", on: beat >= 2)
                StageCard(index: 3, title: "You practise", state: state(2),
                          caption: "A short wrap-up, then 7 minutes of practice from your own sentences.") { WrapUpVisual() }
            }
            .animation(.spring(duration: 0.5), value: beat)
        }
        .padding(.horizontal, 32)
    }

    private func state(_ i: Int) -> StageState { beat == i ? .active : (beat > i ? .done : .upcoming) }
}

enum StageState { case active, done, upcoming }

struct StageCard<Visual: View>: View {
    let index: Int
    let title: String
    let state: StageState
    let caption: String
    @ViewBuilder var visual: () -> Visual

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Text("\(index)").font(.sora(13, .bold)).foregroundStyle(state == .upcoming ? Theme.mute : Color(hex: 0x1E2A24))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(state == .upcoming ? Theme.side : Theme.mark))
                Text(title).font(.sora(18, .bold)).foregroundStyle(Theme.deep)
            }
            visual().frame(height: 150).frame(maxWidth: .infinity)
            Text(caption).font(.inter(13.5)).lineSpacing(2).foregroundStyle(Theme.mute)
                .fixedSize(horizontal: false, vertical: true).frame(height: 56, alignment: .topLeading)
        }
        .padding(20).frame(width: 262)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
            .strokeBorder(state == .active ? Theme.mark : .clear, lineWidth: 2.5))
        .shadow(color: Theme.shadow, radius: state == .active ? 26 : 12, y: state == .active ? 16 : 6)
        .scaleEffect(state == .active ? 1.03 : 1)
        .opacity(state == .upcoming ? 0.45 : 1)
    }
}

/// The arrow between two stage cards, with a short label.
struct StageLink: View {
    let symbol: String
    let label: String
    let on: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold))
                .foregroundStyle(on ? Theme.cream : Theme.mute)
                .frame(width: 32, height: 32).background(Circle().fill(on ? Theme.deep : Theme.side))
            FlowConnector(on: on)
            Text(label).font(.inter(11.5, .medium)).multilineTextAlignment(.center)
                .foregroundStyle(on ? Theme.deep : Theme.mute).lineSpacing(1)
        }
        .frame(width: 92)
    }
}

/// Real icons of the apps the user already has, so the idea feels concrete. Falls back to a coloured symbol tile.
struct AppTile: View {
    let name: String
    let bundleID: String
    let symbol: String
    let tint: Color
    var size: CGFloat = 46

    private var icon: NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return Self.rasterized(NSWorkspace.shared.icon(forFile: url.path))
    }

    /// App icons are lazily drawn, multi-representation images. Flatten to a plain bitmap so they render reliably.
    private static func rasterized(_ icon: NSImage, px: Int = 128) -> NSImage {
        let img = NSImage(size: NSSize(width: px, height: px))
        img.lockFocus()
        icon.draw(in: NSRect(x: 0, y: 0, width: px, height: px), from: .zero, operation: .sourceOver, fraction: 1)
        img.unlockFocus()
        return img
    }

    var body: some View {
        VStack(spacing: 5) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().interpolation(.high).scaledToFit()
                } else {
                    Image(systemName: symbol).font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).fill(tint))
                }
            }
            .frame(width: size, height: size)
            Text(name).font(.inter(10.5, .medium)).foregroundStyle(Theme.mute).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(width: size + 8)
    }
}

struct AppLogoGrid: View {
    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 14) {
            GridRow {
                AppTile(name: "ChatGPT", bundleID: "com.openai.chat", symbol: "bubble.left.and.bubble.right.fill", tint: Color(hex: 0x10A37F))
                AppTile(name: "Claude", bundleID: "com.anthropic.claudefordesktop", symbol: "sparkle", tint: Color(hex: 0xD97757))
                AppTile(name: "Mail", bundleID: "com.apple.mail", symbol: "envelope.fill", tint: Color(hex: 0x2F7BF6))
                AppTile(name: "Slack", bundleID: "com.tinyspeck.slackmacgap", symbol: "number", tint: Color(hex: 0x4A154B))
            }
            GridRow {
                AppTile(name: "Zoom", bundleID: "us.zoom.xos", symbol: "video.fill", tint: Color(hex: 0x2D8CFF))
                AppTile(name: "Notes", bundleID: "com.apple.Notes", symbol: "note.text", tint: Color(hex: 0xF5C542))
                AppTile(name: "Messages", bundleID: "com.apple.MobileSMS", symbol: "message.fill", tint: Color(hex: 0x34C759))
                AppTile(name: "Chrome", bundleID: "com.google.Chrome", symbol: "globe", tint: Color(hex: 0x4285F4))
            }
        }
    }
}

struct PatternsVisual: View {
    private let chips: [(String, String)] = [
        ("icon-filler-words", "Fillers"), ("icon-grammar", "Grammar"),
        ("icon-pace", "Pace"), ("icon-pronunciation", "Words")
    ]

    var body: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                Circle().fill(Theme.deep).frame(width: 74, height: 74).overlay(MascotView(pose: .listening, size: 58))
                Text("4").font(.sora(12, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                    .frame(width: 22, height: 22).background(Circle().fill(Theme.mark)).offset(x: 6, y: -2)
            }
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow { chip(chips[0]); chip(chips[1]) }
                GridRow { chip(chips[2]); chip(chips[3]) }
            }
        }
    }

    private func chip(_ c: (String, String)) -> some View {
        HStack(spacing: 6) {
            BrandIcon(name: c.0, size: 18)
            Text(c.1).font(.inter(11.5, .semibold)).foregroundStyle(Theme.deep)
        }
        .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 30)
        .background(Capsule().fill(Theme.tint))
    }
}

struct WrapUpVisual: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Your day in words").font(.sora(13.5, .semibold)).foregroundStyle(Theme.cream)
                Spacer()
                Text("7 pm").font(.inter(11)).foregroundStyle(Theme.cream.opacity(0.7))
            }
            row("icon-achievements", "What went well")
            row("icon-goals", "3 things to work on")
            row("icon-practice", "7-minute practice")
        }
        .padding(14).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.deep))
    }

    private func row(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            BrandIcon(name: icon, size: 24)
                .padding(4).background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.cream))
            Text(text).font(.inter(12.5, .medium)).foregroundStyle(Theme.cream.opacity(0.95))
        }
    }
}

/// A track between two nodes. When `on`, it fills and a spotlight-amber dot travels along it.
struct FlowConnector: View {
    let on: Bool
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        Group {
            if snapshot { track(phase: 0.5) }
            else {
                TimelineView(.animation) { tl in
                    track(phase: CGFloat((tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.8)) / 1.8))
                }
            }
        }
        .frame(minWidth: 40, maxWidth: .infinity).frame(height: 14)
        .animation(.easeInOut(duration: 0.7), value: on)
    }

    private func track(phase: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.deep.opacity(0.1)).frame(height: 6)
                Capsule().fill(Theme.deep).frame(width: on ? geo.size.width : 0, height: 6)
                if on {
                    Circle().fill(Theme.mark).frame(width: 12, height: 12)
                        .shadow(color: Theme.mark.opacity(0.5), radius: 5)
                        .offset(x: (geo.size.width - 12) * phase)
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

// MARK: - 3 Name

struct NameStep: View {
    @EnvironmentObject var state: AppState
    @FocusState private var focused: Bool

    private var trimmed: String { state.profile.name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        VStack(spacing: 30) {
            HStack(alignment: .bottom, spacing: 14) {
                MascotView(pose: .listening, size: 130)
                Bubble(title: trimmed.isEmpty ? "Hi, I'm Clapp, your speaking coach." : "Nice to meet you, \(trimmed).",
                       detail: trimmed.isEmpty ? "I'll listen for patterns and help you practise." : "Let's set you up. It takes about two minutes.")
                    .padding(.bottom, 24)
            }
            StepHeader(title: "First, what should Clapp call you?",
                       subtitle: "Just your first name. It shows up in your daily wrap-ups.")
            TextField("", text: Binding(get: { state.profile.name }, set: { state.profile.name = String($0.prefix(24)) }),
                      prompt: Text("Your name").foregroundColor(Theme.mute.opacity(0.6)))
                .textFieldStyle(.plain)
                .font(.sora(22, .semibold)).foregroundColor(Theme.deep).tint(Theme.mark)
                .multilineTextAlignment(.center)
                .frame(width: 400, height: 64)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.panel))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(focused ? Theme.primary : Theme.line, lineWidth: focused ? 2 : 1))
                .focused($focused)
        }
        // Only auto-focus an empty field. Focusing a filled one would select (and highlight) the whole name.
        .onAppear { if trimmed.isEmpty { focused = true } }
    }
}

// MARK: - 4 Goals

struct GoalsStep: View {
    @EnvironmentObject var state: AppState
    let nudge: () -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        VStack(spacing: 22) {
            StepHeader(title: "What do you want to get better at?",
                       subtitle: "Pick up to three, most important first. Each one tells Clapp which skills to watch.")
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(GoalID.allCases) { g in GoalCard(goal: g, rank: state.profile.goals.firstIndex(of: g)) { toggle(g) } }
            }
            if state.profile.goals.contains(.custom) {
                TextField("", text: $state.profile.customGoal, prompt: Text("In a few words, what's your goal?").foregroundColor(Theme.mute.opacity(0.6)))
                    .textFieldStyle(.plain).font(.inter(15)).foregroundColor(Theme.deep).tint(Theme.mark)
                    .padding(.horizontal, 20).frame(width: 460, height: 48).background(Capsule().fill(Theme.panel))
            }
            FocusPlan(profile: state.profile)
        }
        .padding(.horizontal, 48).frame(maxWidth: 1080)
    }

    private func toggle(_ g: GoalID) {
        if let i = state.profile.goals.firstIndex(of: g) { state.profile.goals.remove(at: i) }
        else if state.profile.goals.count >= 3 { nudge() }
        else { state.profile.goals.append(g) }
    }
}

/// Every goal card has the same anatomy and the same height: icon + title, two-line description, three skills.
struct GoalCard: View {
    let goal: GoalID
    let rank: Int?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    BrandIcon(name: goal.icon, size: 34)
                    Text(goal.label).font(.sora(15, .semibold)).foregroundStyle(Theme.deep).lineLimit(1).minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    if let rank {
                        Text("\(rank + 1)").font(.sora(12.5, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                            .frame(width: 24, height: 24).background(Circle().fill(Theme.mark))
                    }
                }
                Text(goal.sub).font(.inter(12.5)).lineSpacing(1).foregroundStyle(Theme.mute)
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 34, maxHeight: 34, alignment: .topLeading)
                Rectangle().fill(Theme.line).frame(height: 1)
                skills
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 170, maxHeight: 170, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(rank != nil ? Theme.mark : .clear, lineWidth: 2))
            .shadow(color: Theme.shadow, radius: 8, y: 4)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var skills: some View {
        if goal.skills.isEmpty {
            Text("Clapp picks the skills from your own words.").font(.inter(11.5)).foregroundStyle(Theme.mute)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        } else {
            FlowLayout(spacing: 5) {
                ForEach(goal.skills, id: \.self) { s in
                    Text(s.rawValue).font(.inter(10.5, .semibold)).foregroundStyle(Theme.primary)
                        .padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(Theme.tint))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        }
    }
}

/// A slim strip with three fixed slots, so the layout never jumps when goals are picked.
struct FocusPlan: View {
    let profile: Profile

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Your focus plan")
                Text("Three keeps your evenings short.").font(.inter(11.5)).foregroundStyle(Theme.mute)
            }
            .frame(width: 150, alignment: .leading)
            ForEach(0..<3, id: \.self) { i in slot(i) }
        }
        .padding(16).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel.opacity(0.8)))
    }

    @ViewBuilder private func slot(_ i: Int) -> some View {
        if i < profile.goals.count {
            let g = profile.goals[i]
            HStack(alignment: .top, spacing: 10) {
                Text("\(i + 1)").font(.sora(12, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                    .frame(width: 24, height: 24).background(Circle().fill(i == 0 ? Theme.mark : Theme.peach))
                VStack(alignment: .leading, spacing: 2) {
                    Text(g == .custom && !profile.customGoal.isEmpty ? profile.customGoal : g.label)
                        .font(.sora(13, .semibold)).foregroundStyle(Theme.deep).lineLimit(1)
                    Text(g.skills.isEmpty ? "Chosen from your words" : g.skills.map(\.rawValue).joined(separator: " · "))
                        .font(.inter(11)).foregroundStyle(Theme.mute).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        } else {
            HStack(spacing: 10) {
                Text("\(i + 1)").font(.sora(12, .bold)).foregroundStyle(Theme.mute.opacity(0.6))
                    .frame(width: 24, height: 24).overlay(Circle().strokeBorder(Theme.mute.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3])))
                Text(i == 0 ? "Pick your main focus" : "Optional").font(.inter(12)).foregroundStyle(Theme.mute.opacity(0.8))
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        }
    }
}

// MARK: - 5 Feedback language

struct FeedbackStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(title: "How should Clapp explain feedback?",
                       subtitle: "Exercises are always in English. This is only how the tips are explained. Here is the same tip both ways.")
            HStack(spacing: 20) {
                card(.english, sample: "You said \"basically\" 18 times today. Try pausing for a moment instead. It sounds calmer.")
                card(.hinglish, sample: "Aaj aapne \"basically\" 18 baar bola. Bolne se pehle ek chhota pause lo. Isse aap zyada calm lagoge.")
            }
        }
        .padding(.horizontal, 48)
    }

    private func card(_ lang: FeedbackLanguage, sample: String) -> some View {
        let on = state.profile.feedbackLanguage == lang
        return Button { state.profile.feedbackLanguage = lang } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(lang.rawValue).font(.sora(20, .bold)).foregroundStyle(Theme.deep)
                    Spacer()
                    Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24))
                        .foregroundStyle(on ? Theme.primary : Theme.mute.opacity(0.4))
                }
                Text(sample).font(.inter(15)).lineSpacing(3).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.cream))
            }
            .padding(22).frame(width: 400)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(on ? Theme.primary : .clear, lineWidth: 2))
            .shadow(color: Theme.shadow, radius: 14, y: 8)
        }.buttonStyle(.plain)
    }
}

// MARK: - 6 Shortcut

struct ShortcutStep: View {
    @EnvironmentObject var state: AppState

    private let blurbs: [ShortcutChoice: (tag: String, text: String)] = [
        .fn: ("Most natural", "Right under your thumb. Needs one extra permission and a quick Keyboard setting."),
        .optionSpace: ("No permission", "Works straight away. Another app may already use it."),
        .ctrlOptL: ("No permission", "Works straight away and rarely clashes with other apps.")
    ]

    var body: some View {
        VStack(spacing: 30) {
            StepHeader(title: "Pick your shortcut.",
                       subtitle: "Hold it to talk, let go to stop. Clappin hears nothing until you press it.")
            HStack(spacing: 18) {
                ForEach(ShortcutChoice.allCases) { c in card(c) }
            }
        }
        .padding(.horizontal, 40)
        .onAppear { state.probeShortcuts() }
    }

    private func card(_ c: ShortcutChoice) -> some View {
        let on = state.profile.shortcut == c
        let free = state.shortcutAvailability[c] ?? true
        let info = blurbs[c]!
        return Button { state.profile.shortcut = c } label: {
            VStack(spacing: 20) {
                ShortcutKeys(choice: c, scale: 0.9).frame(height: 96)
                VStack(spacing: 8) {
                    Text(c.title).font(.sora(19, .bold)).foregroundStyle(Theme.deep)
                    Text(free ? info.text : "Another app is already using this one.")
                        .font(.inter(13.5)).lineSpacing(2).multilineTextAlignment(.center)
                        .foregroundStyle(free ? Theme.mute : Theme.markInk)
                        .fixedSize(horizontal: false, vertical: true).frame(height: 56, alignment: .top)
                }
                Text(free ? info.tag : "Taken").font(.inter(11.5, .bold))
                    .foregroundStyle(free ? Theme.primary : Theme.markInk)
                    .padding(.horizontal, 12).frame(height: 26)
                    .background(Capsule().fill(free ? Theme.tint : Theme.peach))
            }
            .padding(.horizontal, 22).padding(.vertical, 26).frame(width: 290)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(on ? Theme.primary : .clear, lineWidth: 3))
            .overlay(alignment: .topTrailing) {
                if on {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(Theme.primary)
                        .background(Circle().fill(Theme.panel)).padding(14)
                }
            }
            .shadow(color: Theme.shadow, radius: on ? 22 : 12, y: on ? 12 : 6)
            .opacity(free ? 1 : 0.55)
        }
        .buttonStyle(.plain).disabled(!free)
    }
}

// MARK: - 7 Permissions

struct PermissionsStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(title: "Allow what Clappin needs.",
                       subtitle: state.profile.shortcut.needsPermission
                       ? "Three quick permissions. Tap Allow on each and confirm in macOS."
                       : "Two quick permissions. Your shortcut needs none.")
            VStack(spacing: 14) {
                row("icon-record", "Microphone", "So Clappin can hear you, only while you hold your shortcut.", state.micState) {
                    state.micState == .denied ? Permissions.openSettings("Privacy_Microphone") : state.requestMic()
                }
                if state.profile.shortcut.needsPermission {
                    row("icon-listen", "Shortcut", "Lets the fn key work in every app. macOS calls this Input Monitoring.", state.shortcutState) {
                        state.requestShortcut()
                    }
                    if state.hotkeyStatus == .needsRestart {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.clockwise.circle.fill").font(.system(size: 20)).foregroundStyle(Theme.markInk)
                            Text("Allowed. macOS applies this only after Clappin restarts. You'll land back here.")
                                .font(.inter(13.5)).foregroundStyle(Theme.ink)
                            Spacer()
                            Button("Restart Clappin") { state.relaunch() }.buttonStyle(.pill(.primary))
                        }
                        .padding(16).background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.cream))
                    }
                }
                row("icon-reminders", "Notifications", "Only for your evening wrap-up.", state.notificationState) {
                    state.notificationState == .denied ? Permissions.openSettings("Privacy_Notifications") : state.requestNotifications()
                }
            }
            .frame(width: 680)
        }
    }

    private func row(_ icon: String, _ title: String, _ detail: String, _ s: PermissionState, action: @escaping () -> Void) -> some View {
        HStack(spacing: 16) {
            BrandIcon(name: icon, size: 30).frame(width: 54, height: 54)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.peach))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.sora(17, .semibold)).foregroundStyle(Theme.deep)
                Text(detail).font(.inter(13.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if s == .granted {
                Label("Allowed", systemImage: "checkmark.circle.fill").font(.inter(14, .semibold)).foregroundStyle(Theme.primary)
            } else {
                Button(s == .denied ? "Open Settings" : "Allow", action: action).buttonStyle(.pill(.primary))
            }
        }
        .padding(16).background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.panel))
        .shadow(color: Theme.shadow, radius: 12, y: 6)
    }
}

// MARK: - 8 Try it

struct TryItStep: View {
    @EnvironmentObject var state: AppState
    @Environment(\.isSnapshot) private var snapshot
    @State private var typed = ""
    @State private var holding = false
    @State private var tooShort = false
    @State private var showHelp = false
    @State private var typingTask: Task<Void, Never>?
    @FocusState private var focused: Bool
    private let sentence = "So basically, I'll send the deck to Priya tomorrow."

    private var choice: ShortcutChoice { state.profile.shortcut }
    private var phase: Int { holding ? 1 : (state.profile.shortcutTested ? 2 : 0) }

    var body: some View {
        VStack(spacing: 26) {
            StepHeader(title: "Hold \(choice == .fn ? "fn" : choice.keys.joined(separator: " ")). Say anything.",
                       subtitle: "Press and hold, say a sentence, then let go. This is how you'll use Clappin all day.",
                       onDark: true)
            phases

            HStack(spacing: 48) {
                ZStack {
                    if holding { PulseRings() }
                    MascotView(pose: .listening, size: 170).scaleEffect(holding ? 1.08 : 1)
                        .animation(.spring(duration: 0.3), value: holding)
                }
                .frame(width: 230, height: 230)
                VStack(spacing: 22) {
                    ShortcutKeys(choice: choice, scale: 1.05, pressed: holding, onDark: true)
                    Waveform(active: holding)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(holding ? "LISTENING" : "CLAPP HEARD").font(.inter(10.5, .bold)).tracking(1).foregroundStyle(Theme.primary)
                Text(typed.isEmpty ? "Your words will appear here." : typed)
                    .font(.inter(19, .medium)).foregroundStyle(typed.isEmpty ? Theme.mute : Theme.ink).frame(minHeight: 26, alignment: .leading)
                if tooShort { Text("A bit too short. Hold a little longer.").font(.inter(13.5)).foregroundStyle(Theme.markInk) }
            }
            .padding(.horizontal, 26).padding(.vertical, 18).frame(width: 620, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.panel))

            status
        }
        .focusable().focused($focused).focusEffectDisabled()
        .onAppear { focused = true; state.configureHotkey() }
        .onKeyPress(.space, phases: [.down, .up]) { press in
            if press.phase == .down { begin() } else if press.phase == .up { end() }
            return .handled
        }
        .onChange(of: state.isListening) { _, on in on ? begin() : end() }
        .onDisappear { typingTask?.cancel() }
    }

    private var phases: some View {
        HStack(spacing: 10) {
            ForEach(Array(["Hold", "Speak", "Let go"].enumerated()), id: \.offset) { i, label in
                let done = (state.profile.shortcutTested && !holding) || (holding && i == 0)
                let current = (!holding && !state.profile.shortcutTested && i == 0) || (holding && i == 1) || (state.profile.shortcutTested && !holding && i == 2)
                HStack(spacing: 8) {
                    if done && !current { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)) }
                    else { Text("\(i + 1)").opacity(0.7) }
                    Text(label)
                }
                .font(.sora(13, .semibold))
                .foregroundStyle(current ? Color(hex: 0x1E2A24) : Theme.cream.opacity(0.85))
                .padding(.horizontal, 16).frame(height: 34)
                .background(Capsule().fill(current ? Theme.mark : Theme.cream.opacity(0.14)))
            }
        }
    }

    @ViewBuilder private var status: some View {
        VStack(spacing: 10) {
            switch state.hotkeyStatus {
            case .global:
                Text("Works in every app. Try it now.").font(.inter(14, .medium)).foregroundStyle(Theme.soft)
            case .needsRestart:
                HStack(spacing: 12) {
                    Text("Allowed. Restart Clappin to use fn in every app. It works here already.")
                        .font(.inter(14, .medium)).foregroundStyle(Theme.cream)
                    Button("Restart Clappin") { state.relaunch() }.buttonStyle(.pill(.amber, minWidth: 0))
                }
            case .insideAppOnly:
                Text("fn works only inside Clappin until you allow Shortcut.").font(.inter(14, .medium)).foregroundStyle(Theme.mark)
            case .off:
                Text("That shortcut is used by another app. Go back and pick a different one.").font(.inter(14, .medium)).foregroundStyle(Theme.mark)
            }
            Button { withAnimation { showHelp.toggle() } } label: {
                Label(showHelp ? "Hide help" : "Not working?", systemImage: showHelp ? "chevron.up" : "questionmark.circle")
                    .font(.inter(12.5, .semibold)).foregroundStyle(Theme.cream.opacity(0.8))
            }.buttonStyle(.plain)
            if showHelp { help }
        }
        .frame(maxWidth: 640)
    }

    private var help: some View {
        VStack(alignment: .leading, spacing: 10) {
            tip("Space also works on this screen. If that works but \(choice == .fn ? "fn" : "your shortcut") doesn't, it's a permission.")
            if choice == .fn {
                tip("In System Settings → Keyboard, set \"Press 🌐 key to\" to Do Nothing. Otherwise macOS grabs fn.")
                tip("Shortcut must be on in Privacy & Security → Input Monitoring, then Clappin restarted once.")
            }
            tip("Last key seen: \(state.lastKeyEvent)")
            HStack(spacing: 10) {
                if choice == .fn {
                    Button("Keyboard settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") { NSWorkspace.shared.open(url) }
                    }.buttonStyle(.pill(.chipOnDark))
                    Button("Input Monitoring") { Permissions.openSettings("Privacy_ListenEvent") }.buttonStyle(.pill(.chipOnDark))
                }
                Button("Restart Clappin") { state.relaunch() }.buttonStyle(.pill(.chipOnDark))
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.25)))
    }

    private func tip(_ text: String) -> some View {
        Text(text).font(.inter(12.5)).foregroundStyle(Theme.cream.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
    }

    private func begin() {
        guard !holding else { return }
        holding = true; tooShort = false; typed = ""
        typingTask?.cancel()
        typingTask = Task {
            for ch in sentence {
                try? await Task.sleep(for: .milliseconds(55))
                if Task.isCancelled { return }
                typed.append(ch)
            }
        }
    }

    private func end() {
        guard holding else { return }
        holding = false
        typingTask?.cancel()
        if typed.count >= 12 { state.profile.shortcutTested = true; typed = sentence }
        else { tooShort = true; typed = "" }
    }
}

struct PulseRings: View {
    @State private var go = false
    var body: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { i in
                Circle().strokeBorder(Theme.mark.opacity(go ? 0 : 0.7), lineWidth: 3)
                    .scaleEffect(go ? 1.25 : 0.7)
                    .animation(.easeOut(duration: 1.4).repeatForever(autoreverses: false).delay(Double(i) * 0.6), value: go)
            }
        }
        .onAppear { go = true }
    }
}

struct Waveform: View {
    let active: Bool
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        TimelineView(.animation(paused: snapshot || !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<30, id: \.self) { i in
                    let wave = active ? (sin(t * 7 + Double(i) * 0.7) * 0.5 + 0.5) * (sin(t * 3 + Double(i) * 0.3) * 0.3 + 0.7) : 0.08
                    Capsule().fill(active ? Theme.mark : Theme.cream.opacity(0.35))
                        .frame(width: 5, height: 6 + CGFloat(wave) * 46)
                }
            }
            .frame(height: 56)
        }
    }
}

// MARK: - 9 Review

struct ReviewStep: View {
    @EnvironmentObject var state: AppState
    let edit: (Int) -> Void

    private var p: Profile { state.profile }

    var body: some View {
        VStack(spacing: 26) {
            VStack(spacing: 10) {
                (Text("Looks good, ").foregroundColor(Theme.cream) + Text("\(p.name)?").foregroundColor(Theme.mark))
                    .font(.sora(42, .bold)).tracking(-1.3)
                Text("Here's everything you chose. Tap Edit to change anything. It all lives in Settings later too.")
                    .font(.inter(16)).foregroundStyle(Theme.cream.opacity(0.85))
            }
            VStack(spacing: 0) {
                row("Name", OB.name) { Text(p.name).font(.sora(16, .semibold)).foregroundColor(Theme.cream) }
                divider
                row("Goals", OB.goals) {
                    HStack(spacing: 6) {
                        ForEach(Array(p.goals.enumerated()), id: \.element) { i, g in
                            Text(g == .custom && !p.customGoal.isEmpty ? p.customGoal : g.label).font(.inter(13, .semibold))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Capsule().fill(i == 0 ? Theme.primary : Theme.cream.opacity(0.16)))
                                .foregroundColor(Theme.cream)
                        }
                    }
                }
                divider
                row("Clapp explains in", OB.language) { Text(p.feedbackLanguage.rawValue).font(.inter(14.5)).foregroundColor(Theme.cream) }
                divider
                row("Shortcut", OB.shortcut) {
                    Text("Hold \(p.shortcut.keys.joined(separator: " "))").font(.inter(14.5)).foregroundColor(Theme.cream)
                }
                divider
                row("Permissions", OB.permissions, button: "Fix") {
                    Text("\(state.grantedCount) of \(state.neededCount) allowed").font(.inter(14.5))
                        .foregroundColor(state.grantedCount == state.neededCount ? Theme.cream : Theme.mark)
                }
                divider
                row("Shortcut test", OB.tryIt, button: p.shortcutTested ? "Edit" : "Try") {
                    Text(p.shortcutTested ? "Tested" : "Not tried yet").font(.inter(14.5))
                        .foregroundColor(p.shortcutTested ? Theme.cream : Theme.mark)
                }
            }
            .padding(.horizontal, 26).padding(.vertical, 6).frame(width: 720)
            .glassPanel()
        }
    }

    private var divider: some View { Rectangle().fill(Theme.cream.opacity(0.14)).frame(height: 1) }

    private func row<V: View>(_ label: String, _ step: Int, button: String = "Edit", @ViewBuilder value: () -> V) -> some View {
        HStack(spacing: 12) {
            Text(label.uppercased()).font(.inter(11.5, .bold)).tracking(0.8).foregroundStyle(Theme.soft)
                .frame(width: 160, alignment: .leading)
            value()
            Spacer(minLength: 8)
            Button(button) { edit(step) }.buttonStyle(.pill(.chipOnDark))
        }
        .padding(.vertical, 15)
    }
}
