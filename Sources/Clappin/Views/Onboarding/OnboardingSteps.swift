import SwiftUI
import AppKit

// MARK: - Small shared pieces

/// A brand icon sliced from the brand icon grid.
struct BrandIcon: View {
    let name: String
    var size: CGFloat = 40
    var body: some View { ArtImage(name: name).frame(width: size, height: size) }
}

/// What a key looks like: Mac keyboards put a symbol top-right and the word bottom-left on modifier keys.
struct KeyFace {
    var main: String? = nil
    var corner: String? = nil
    var caption: String? = nil
    var bigCaption = false
    var units: CGFloat = 1

    static func of(_ label: String) -> KeyFace {
        switch label {
        case "fn": return KeyFace(corner: "globe", caption: "fn", bigCaption: true, units: 1.15)
        case "⌃": return KeyFace(corner: "⌃", caption: "control", units: 1.2)
        case "⌥": return KeyFace(corner: "⌥", caption: "option", units: 1.2)
        case "⇧": return KeyFace(corner: "⇧", caption: "shift", units: 1.6)
        case "⌘": return KeyFace(corner: "⌘", caption: "command", units: 1.4)
        case "Space": return KeyFace(caption: "space", units: 2.0)
        case "Return", "Tab", "Delete": return KeyFace(caption: label.lowercased(), units: 1.6)
        default:
            if label.hasPrefix("Right "), let sym = label.last {
                let name = ["⌘": "command", "⌥": "option", "⌃": "control"][String(sym)] ?? ""
                return KeyFace(corner: String(sym), caption: "right \(name)", units: 1.7)
            }
            return KeyFace(main: label, units: 1)
        }
    }
}

/// A physical-looking key cap with a lit top face, a visible edge and real keyboard legends.
struct KeyCap: View {
    let label: String
    var height: CGFloat = 60
    var pressed = false
    var onDark = false

    var body: some View {
        let f = KeyFace.of(label)
        let w = height * f.units
        let r = height * 0.2
        let depth = height * 0.1
        let (top, edge, ink): ([Color], Color, Color) = {
            if pressed { return ([Color(hex: 0xF9964A), Theme.mark], Theme.markInk, Color(hex: 0x1E2A24)) }
            if onDark { return ([Color(hex: 0xFFFBF3), Color(hex: 0xEADDC6)], Color(hex: 0xBFAF92), Theme.deep) }
            return ([Color(hex: 0x1F6049), Theme.deep], Color(hex: 0x061F17), Theme.cream)
        }()

        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: r, style: .continuous).fill(edge).frame(width: w, height: height).offset(y: depth)
            ZStack {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(LinearGradient(colors: top, startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [Color.white.opacity(onDark ? 0.9 : 0.28), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                if let main = f.main {
                    Text(main).font(.sora(main.count > 1 ? height * 0.3 : height * 0.42, .bold)).foregroundStyle(ink)
                }
                if let corner = f.corner {
                    Group {
                        if corner == "globe" { Image(systemName: "globe").font(.system(size: height * 0.2, weight: .medium)) }
                        else { Text(corner).font(.sora(height * 0.27, .semibold)) }
                    }
                    .foregroundStyle(ink.opacity(0.85))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(height * 0.12)
                }
                if let cap = f.caption {
                    Text(cap).font(f.bigCaption ? .sora(height * 0.3, .bold) : .inter(max(height * 0.2, 9.5), .semibold))
                        .foregroundStyle(ink.opacity(f.bigCaption ? 1 : 0.85)).lineLimit(1).minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(height * 0.13)
                }
            }
            .frame(width: w, height: height)
            .offset(y: pressed ? depth * 0.85 : 0)
        }
        .frame(width: w, height: height + depth)
        .animation(.spring(duration: 0.15), value: pressed)
    }
}

/// A row of keys for a shortcut. Shrinks the keys so the whole row fits `maxWidth`.
struct ShortcutKeys: View {
    let keys: [String]
    var maxHeight: CGFloat = 60
    var maxWidth: CGFloat = 250
    var pressed = false
    var onDark = false

    var body: some View {
        let units = max(keys.map { KeyFace.of($0).units }.reduce(0, +), 0.1)
        let gapUnits = 0.14 * CGFloat(max(keys.count - 1, 0))
        let h = min(maxHeight, maxWidth / (units + gapUnits))
        HStack(spacing: h * 0.14) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, k in KeyCap(label: k, height: h, pressed: pressed, onDark: onDark) }
        }
    }
}

// MARK: - 1 Welcome

struct WelcomeStep: View {
    var body: some View {
        HStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 24) {
                (Text("Your voice deserves a ").foregroundColor(Theme.cream) + Text("stage.").foregroundColor(Theme.mark))
                    .font(.sora(70, .bold)).tracking(-2.6).lineSpacing(-2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Clappin listens while you talk through your day, then coaches you every evening.")
                    .font(.inter(20)).lineSpacing(5).foregroundStyle(Theme.cream.opacity(0.88))
                    .frame(maxWidth: 440, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 600, alignment: .leading)
            MascotView(pose: .achiever, size: 400)
        }
        .padding(.horizontal, 80)
    }
}

// MARK: - 2 How it works

struct HowItWorksStep: View {
    @Binding var beat: Int
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        VStack(spacing: 46) {
            StepHeader(title: "How Clappin works", subtitle: "It runs quietly through your day, then coaches you in the evening.")
            HStack(alignment: .top, spacing: 0) {
                HowColumn(index: 0, time: "ANY TIME", title: "Hold and talk",
                          text: "Hold your shortcut in any app. Dictate, prompt an AI, or join a call.", beat: beat) { AppIconsVisual() }
                HowColumn(index: 1, time: "AS YOU SPEAK", title: "Sharper prompts",
                          text: "Clappin trims the filler from what you say, so your prompts get clearer.", beat: beat) { PromptVisual(active: beat >= 1) }
                HowColumn(index: 2, time: "EVENING", title: "Your own session",
                          text: "Seven minutes of practice, built from your sentences of the day.", beat: beat) { SessionVisual(active: beat >= 2) }
            }
        }
        .padding(.horizontal, 40)
        .animation(.easeInOut(duration: 0.5), value: beat)
        .task {
            guard !snapshot else { return }
            try? await Task.sleep(for: .seconds(1.6)); if beat == 0 { beat = 1 }
            try? await Task.sleep(for: .seconds(2.6)); if beat == 1 { beat = 2 }
        }
    }
}

/// One column: a node on the day line, a time cue, headline, supporting line and a visual. All columns share one anatomy.
struct HowColumn<Visual: View>: View {
    let index: Int
    let time: String
    let title: String
    let text: String
    let beat: Int
    @ViewBuilder var visual: () -> Visual

    private var reached: Bool { beat >= index }
    private var evening: Bool { index == 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Circle().fill(reached ? (evening ? Theme.mark : Theme.deep) : Theme.side).frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(Theme.mark.opacity(beat == index ? 0.35 : 0), lineWidth: 6).frame(width: 24, height: 24))
                Text(time).font(.inter(11.5, .bold)).tracking(1.2)
                    .foregroundStyle(reached ? (evening ? Theme.markInk : Theme.deep) : Theme.mute)
                if index < 2 {
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.deep.opacity(0.1))
                        GeometryReader { g in Capsule().fill(Theme.deep).frame(width: beat > index ? g.size.width : 0) }
                    }
                    .frame(height: 2)
                }
            }
            .frame(height: 24)
            .padding(.bottom, 26)

            visual().frame(height: 176).frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.panel))
                .shadow(color: Theme.shadow, radius: beat == index ? 22 : 10, y: beat == index ? 12 : 5)
                .padding(.trailing, index < 2 ? 28 : 0)
                .padding(.bottom, 26)

            Text(title).font(.sora(22, .bold)).tracking(-0.4).foregroundStyle(Theme.deep).padding(.bottom, 8)
            Text(text).font(.inter(14.5)).lineSpacing(3).foregroundStyle(Theme.mute)
                .fixedSize(horizontal: false, vertical: true).frame(height: 66, alignment: .topLeading)
                .padding(.trailing, index < 2 ? 28 : 0)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .opacity(reached ? 1 : 0.4)
    }
}

/// Real icons of the apps the user already has, so it feels like their own day.
struct AppIconsVisual: View {
    private let apps: [(String, String, String, UInt32)] = [
        ("ChatGPT", "com.openai.chat", "bubble.left.and.bubble.right.fill", 0x10A37F),
        ("Claude", "com.anthropic.claudefordesktop", "sparkle", 0xD97757),
        ("Slack", "com.tinyspeck.slackmacgap", "number", 0x4A154B),
        ("Mail", "com.apple.mail", "envelope.fill", 0x2F7BF6),
        ("Zoom", "us.zoom.xos", "video.fill", 0x2D8CFF),
        ("Notes", "com.apple.Notes", "note.text", 0xF5C542)
    ]
    var body: some View {
        Grid(horizontalSpacing: 18, verticalSpacing: 18) {
            GridRow { tile(0); tile(1); tile(2) }
            GridRow { tile(3); tile(4); tile(5) }
        }
    }
    private func tile(_ i: Int) -> some View {
        AppTile(name: apps[i].0, bundleID: apps[i].1, symbol: apps[i].2, tint: Color(hex: apps[i].3), size: 48)
    }
}

/// Filler words get struck out and the clean prompt appears.
struct PromptVisual: View {
    let active: Bool
    private let words: [(String, Bool)] = [
        ("So", true), ("basically,", true), ("can", false), ("you", false), ("maybe", true),
        ("write", false), ("an", false), ("email", false), ("to", false), ("Priya", false), ("like,", true), ("about", false), ("the", false), ("deck", false)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            FlowLayout(spacing: 4) {
                ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                    Text(w.0).font(.inter(12.5, .medium))
                        .strikethrough(w.1 && active, color: Theme.markInk)
                        .foregroundStyle(w.1 && active ? Theme.mute.opacity(0.55) : Theme.ink.opacity(0.8))
                        .animation(.easeInOut(duration: 0.3).delay(0.2 + Double(i) * 0.04), value: active)
                }
            }
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack(alignment: .top, spacing: 8) {
                Circle().fill(Theme.mark).frame(width: 7, height: 7).padding(.top, 5)
                Text("Can you write an email to Priya about the deck?").font(.inter(13, .semibold)).foregroundStyle(Theme.deep)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(active ? 1 : 0.25).offset(y: active ? 0 : 4)
            .animation(.easeOut(duration: 0.45).delay(0.7), value: active)
        }
        .padding(20)
    }
}

/// The evening session card.
struct SessionVisual: View {
    let active: Bool
    private let items = ["Say it without \"basically\"", "Shorter AI prompts", "Slow down on numbers"]

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Today's session").font(.sora(14, .bold)).foregroundStyle(Theme.deep)
                Spacer()
                Text("7 pm").font(.inter(12, .semibold)).foregroundStyle(Theme.markInk)
            }
            ForEach(Array(items.enumerated()), id: \.offset) { i, t in
                HStack(spacing: 10) {
                    Text("\(i + 1)").font(.sora(11, .bold)).foregroundStyle(Theme.primary)
                        .frame(width: 22, height: 22).background(Circle().fill(Theme.tint))
                    Text(t).font(.inter(12.5, .medium)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.85)
                }
                .opacity(active ? 1 : 0.3).offset(x: active ? 0 : -6)
                .animation(.easeOut(duration: 0.4).delay(0.15 + Double(i) * 0.15), value: active)
            }
            Spacer(minLength: 0)
            Text("7 minutes, from your own sentences").font(.inter(11.5)).foregroundStyle(Theme.mute)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

/// Real icons of the apps the user already has, so the idea feels concrete. Falls back to a coloured symbol tile.
struct AppTile: View {
    let name: String
    let bundleID: String
    let symbol: String
    let tint: Color
    var size: CGFloat = 46
    var showName = false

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
            if showName { Text(name).font(.inter(10.5, .medium)).foregroundStyle(Theme.mute).lineLimit(1).minimumScaleFactor(0.8) }
        }
        .frame(width: size + 8)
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

/// Every goal card has one anatomy: icon + headline, subheading, then a labelled "Trains" line. Same height for all.
struct GoalCard: View {
    let goal: GoalID
    let rank: Int?
    let action: () -> Void

    private var trains: String { goal.skills.isEmpty ? "Chosen from your own words" : goal.skills.map(\.rawValue).joined(separator: " · ") }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    BrandIcon(name: goal.icon, size: 32)
                    Text(goal.label).font(.sora(15.5, .bold)).foregroundStyle(Theme.deep).lineLimit(1).minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    if let rank {
                        Text("\(rank + 1)").font(.sora(12.5, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                            .frame(width: 24, height: 24).background(Circle().fill(Theme.mark))
                    }
                }
                .frame(height: 32)
                Text(goal.sub).font(.inter(13)).lineSpacing(2).foregroundStyle(Theme.mute)
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36, alignment: .topLeading)
                    .padding(.top, 10)
                Rectangle().fill(Theme.line).frame(height: 1).padding(.top, 12)
                VStack(alignment: .leading, spacing: 4) {
                    Text("TRAINS").font(.inter(9.5, .bold)).tracking(1.1).foregroundStyle(Theme.primary)
                    Text(trains).font(.inter(12, .medium)).foregroundStyle(Theme.deep)
                        .lineLimit(1).minimumScaleFactor(0.78).frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, 11)
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 172, maxHeight: 172, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(rank != nil ? Theme.mark : .clear, lineWidth: 2))
            .shadow(color: Theme.shadow, radius: 8, y: 4)
        }
        .buttonStyle(.plain)
    }
}

/// A slim strip with three fixed slots, so the layout never jumps when goals are picked.
struct FocusPlan: View {
    let profile: Profile

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Your focus plan")
                Text("Three keeps your evenings short.").font(.inter(11.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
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
    @StateObject private var recorder = ShortcutRecorder()

    private var p: Profile { state.profile }

    var body: some View {
        VStack(spacing: 34) {
            StepHeader(title: "Pick your shortcut.",
                       subtitle: "Hold it to talk, let go to stop. Clappin hears nothing until you press it.")
            HStack(spacing: 18) {
                preset(.fn, title: "Hold fn", detail: "Right under your thumb. The most natural way to talk.",
                       note: .init(color: Theme.mark, text: "Needs one permission"))
                preset(.ctrlOptSpace, title: "Hold ⌃ ⌥ Space", detail: "A combo that rarely clashes with other apps.",
                       note: .init(color: Theme.primary, text: "No permission needed"))
                customCard
            }
        }
        .padding(.horizontal, 40)
        .onAppear {
            recorder.onCapture = { cs in
                var s = state.profile
                if cs.keyCode == 63 && cs.modifierOnly { s.shortcut = .fn } else { s.customShortcut = cs; s.shortcut = .custom }
                state.profile = s
                state.configureHotkey()
            }
            state.probeShortcuts()
        }
        .onDisappear { stopRecording() }
    }

    private struct Note { let color: Color; let text: String }

    // MARK: Preset cards

    private func preset(_ c: ShortcutChoice, title: String, detail: String, note: Note) -> some View {
        let free = state.shortcutAvailability[c] ?? true
        return card(selected: p.shortcut == c, enabled: free, action: { stopRecording(); state.profile.shortcut = c }) {
            ShortcutKeys(keys: c.keys, maxHeight: 60, maxWidth: 262)
        } title: { title } detail: {
            free ? detail : "Another app already uses this one."
        } note: {
            noteView(free ? note.color : Theme.markInk, free ? note.text : "In use by another app")
        }
    }

    // MARK: Custom card

    private var customCard: some View {
        let chosen = p.shortcut == .custom && p.customShortcut != nil
        return card(selected: chosen, enabled: true, action: { recorder.isRecording ? stopRecording() : startRecording() }) {
            if recorder.isRecording {
                RecordingKeys(held: recorder.heldKeys)
            } else if chosen, let cs = p.customShortcut {
                ShortcutKeys(keys: cs.keys, maxHeight: 60, maxWidth: 262)
            } else {
                GhostKey()
            }
        } title: {
            recorder.isRecording ? "Press it now" : (chosen ? "Hold \(p.shortcutSpoken)" : "Your own")
        } detail: {
            recorder.isRecording ? "Press the key or combo you want. Esc cancels."
                : (chosen ? "Your shortcut. Tap to record a different one." : "Record any key or combo and Clappin detects it.")
        } note: {
            if let problem = recorder.problem, recorder.isRecording { noteView(Theme.markInk, problem) }
            else if chosen { noteView(p.shortcutNeedsPermission ? Theme.mark : Theme.primary, p.shortcutNeedsPermission ? "Needs one permission" : "No permission needed") }
            else { noteView(Theme.mute.opacity(0.6), recorder.isRecording ? "Listening for a key…" : "Tap to record") }
        }
    }

    private func startRecording() {
        state.hotkey.teardown()   // our own hot key would otherwise swallow the combo you're trying to record
        recorder.start()
    }

    private func stopRecording() {
        guard recorder.isRecording else { return }
        recorder.stop()
        state.configureHotkey()
    }

    // MARK: Shared card anatomy: keys, headline, subheading, one note line

    private func card<K: View>(selected: Bool, enabled: Bool, action: @escaping () -> Void,
                               @ViewBuilder keys: () -> K, title: () -> String, detail: () -> String,
                               @ViewBuilder note: () -> some View) -> some View {
        let t = title(), d = detail()
        return Button(action: action) {
            VStack(spacing: 0) {
                keys().frame(height: 76)
                Text(t).font(.sora(19, .bold)).foregroundStyle(Theme.deep).lineLimit(1).padding(.top, 22)
                Text(d).font(.inter(13.5)).lineSpacing(3).multilineTextAlignment(.center).foregroundStyle(Theme.mute)
                    .fixedSize(horizontal: false, vertical: true).frame(height: 44, alignment: .top).padding(.top, 8)
                Rectangle().fill(Theme.line).frame(height: 1).padding(.top, 18)
                note().frame(height: 18).padding(.top, 14)
            }
            .padding(.horizontal, 20).padding(.top, 30).padding(.bottom, 22).frame(width: 306)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(selected ? Theme.primary : .clear, lineWidth: 3))
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 24)).foregroundStyle(Theme.primary)
                        .background(Circle().fill(Theme.panel)).padding(14)
                }
            }
            .shadow(color: Theme.shadow, radius: selected ? 22 : 12, y: selected ? 12 : 6)
            .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(.plain).disabled(!enabled)
    }

    private func noteView(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 7) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(.inter(12, .medium)).foregroundStyle(Theme.mute).lineLimit(1)
        }
    }
}

/// Empty state of the custom card: a dashed key waiting to be filled.
struct GhostKey: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.deep.opacity(0.28), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
            .frame(width: 66, height: 58)
            .overlay(Image(systemName: "plus").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.deep.opacity(0.5)))
    }
}

/// Shown while recording: a pulsing key outline, or the modifiers already held.
struct RecordingKeys: View {
    let held: [String]
    @State private var pulse = false
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        if held.isEmpty {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.mark, lineWidth: 2.5)
                .frame(width: 66, height: 58)
                .scaleEffect(pulse ? 1.07 : 0.97)
                .overlay(Text("?").font(.sora(22, .bold)).foregroundStyle(Theme.mark))
                .onAppear {
                    guard !snapshot else { return }
                    withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true }
                }
        } else {
            ShortcutKeys(keys: held, maxHeight: 60, maxWidth: 262)
        }
    }
}

// MARK: - 7 Permissions

struct PermissionsStep: View {
    @EnvironmentObject var state: AppState

    private var p: Profile { state.profile }

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(title: "Allow what Clappin needs.",
                       subtitle: p.shortcutNeedsPermission
                       ? "Three quick permissions. Tap Allow on each and confirm in macOS."
                       : "Two quick permissions. Your shortcut needs none.")
            VStack(spacing: 14) {
                row("icon-record", "Microphone", "So Clappin can hear you, only while you hold your shortcut.", state.micState) {
                    state.micState == .denied ? Permissions.openSettings("Privacy_Microphone") : state.requestMic()
                }
                if p.shortcutNeedsPermission {
                    row("icon-listen", "Shortcut",
                        state.askedForShortcut && state.shortcutState != .granted
                        ? "Already on in Settings? Switch Clappin off and on again."
                        : "Lets \(p.shortcutSpoken) work in every app. macOS calls this Input Monitoring.", state.shortcutState) {
                        state.requestShortcut()
                    }
                    if state.hotkeyStatus == .needsRestart {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.clockwise.circle.fill").font(.system(size: 20)).foregroundStyle(Theme.markInk)
                            Text("Allowed. macOS applies this after Clappin restarts. You'll land back here.")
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

// MARK: - 8 Try it (kept to what's needed: the key, what Clapp heard, one status line)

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

    private var p: Profile { state.profile }

    var body: some View {
        VStack(spacing: 36) {
            StepHeader(title: "Hold \(p.shortcutSpoken) and say something.",
                       subtitle: "Let go when you're done.", onDark: true)
            ShortcutKeys(keys: p.shortcutKeys, maxHeight: 84, maxWidth: 440, pressed: holding, onDark: true)
            heard
            status
        }
        .focusable().focused($focused).focusEffectDisabled()
        .onAppear { focused = true; state.configureHotkey() }
        .onKeyPress(.space, phases: [.down, .up]) { press in
            // Space always works on this screen, so you can see the flow even before the shortcut is set up.
            if press.phase == .down { begin() } else if press.phase == .up { end() }
            return .handled
        }
        .onChange(of: state.isListening) { _, on in on ? begin() : end() }
        .onDisappear { typingTask?.cancel() }
    }

    private var heard: some View {
        VStack(spacing: 10) {
            Group {
                if holding && typed.isEmpty { Waveform(active: true) }
                else if typed.isEmpty { Text("Your words will appear here.").foregroundStyle(Theme.mute) }
                else { Text(typed).foregroundStyle(Theme.ink) }
            }
            .font(.inter(19, .medium)).multilineTextAlignment(.center).frame(minHeight: 56)
            if tooShort { Text("A bit too short. Hold a little longer.").font(.inter(13, .medium)).foregroundStyle(Theme.markInk) }
        }
        .padding(.horizontal, 32).padding(.vertical, 22).frame(width: 600)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.panel))
    }

    @ViewBuilder private var status: some View {
        VStack(spacing: 12) {
            switch state.hotkeyStatus {
            case .global:
                Text(p.shortcutNeedsPermission && !state.systemWideSeen ? "Hold it once to check it works in every app." : "Works in every app.")
                    .font(.inter(14, .medium)).foregroundStyle(Theme.soft)
            case .needsRestart:
                HStack(spacing: 14) {
                    Text("Almost there. Restart Clappin to finish.").font(.inter(14, .medium)).foregroundStyle(Theme.cream)
                    Button("Restart Clappin") { state.relaunch() }.buttonStyle(.pill(.amber, minWidth: 0))
                }
            case .insideAppOnly:
                Text("Works only inside Clappin until Shortcut is allowed.").font(.inter(14, .medium)).foregroundStyle(Theme.mark)
            case .off:
                Text("Another app owns this shortcut. Go back and pick another.").font(.inter(14, .medium)).foregroundStyle(Theme.mark)
            }
            Button { withAnimation { showHelp.toggle() } } label: {
                Text(showHelp ? "Hide" : "Not working?").font(.inter(12.5, .semibold)).foregroundStyle(Theme.cream.opacity(0.7))
            }.buttonStyle(.plain)
            if showHelp { help }
        }
    }

    private var help: some View {
        VStack(alignment: .leading, spacing: 9) {
            tip("Space also works on this screen. If Space works but your shortcut doesn't, it's a permission.")
            if p.shortcutNeedsPermission {
                tip("Turn Clappin off and on in Privacy & Security → Input Monitoring, then restart Clappin.")
                if p.shortcut == .fn { tip("Set \"Press 🌐 key to\" to Do Nothing in Keyboard settings, or macOS takes fn.") }
            }
            tip("Last key seen: \(state.lastKeyEvent)")
            HStack(spacing: 10) {
                if p.shortcutNeedsPermission {
                    Button("Input Monitoring") { Permissions.openSettings("Privacy_ListenEvent") }.buttonStyle(.pill(.chipOnDark))
                }
                if p.shortcut == .fn {
                    Button("Keyboard settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") { NSWorkspace.shared.open(url) }
                    }.buttonStyle(.pill(.chipOnDark))
                }
                Button("Restart") { state.relaunch() }.buttonStyle(.pill(.chipOnDark))
            }
        }
        .padding(16).frame(width: 560, alignment: .leading)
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
            try? await Task.sleep(for: .milliseconds(450))
            for ch in sentence {
                try? await Task.sleep(for: .milliseconds(50))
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

struct Waveform: View {
    let active: Bool
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        TimelineView(.animation(paused: snapshot || !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<28, id: \.self) { i in
                    let wave = active ? (sin(t * 7 + Double(i) * 0.7) * 0.5 + 0.5) * (sin(t * 3 + Double(i) * 0.3) * 0.3 + 0.7) : 0.08
                    Capsule().fill(active ? Theme.mark : Theme.mute.opacity(0.35))
                        .frame(width: 5, height: 6 + CGFloat(wave) * 40)
                }
            }
            .frame(height: 48)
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
                    Text(p.goals.map { $0 == .custom && !p.customGoal.isEmpty ? p.customGoal : $0.label }.joined(separator: "  ·  "))
                        .font(.inter(14.5)).foregroundColor(Theme.cream).lineLimit(1).minimumScaleFactor(0.8)
                }
                divider
                row("Clapp explains in", OB.language) { Text(p.feedbackLanguage.rawValue).font(.inter(14.5)).foregroundColor(Theme.cream) }
                divider
                row("Shortcut", OB.shortcut) {
                    Text("Hold \(p.shortcutSpoken)").font(.inter(14.5)).foregroundColor(Theme.cream)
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
