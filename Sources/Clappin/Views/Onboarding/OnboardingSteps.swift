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
            if let sym = label.last, label.hasPrefix("Right ") || label.hasPrefix("Left ") {
                let name = ["⌘": "command", "⌥": "option", "⌃": "control", "⇧": "shift"][String(sym)] ?? ""
                let side = label.hasPrefix("Right") ? "right" : "left"
                return KeyFace(corner: String(sym), caption: "\(side) \(name)", units: 1.7)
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
    /// Just the glyph, no legends. For small keys inside sentences.
    var compact = false

    private var face: KeyFace {
        let f = KeyFace.of(label)
        guard compact else { return f }
        let glyph = f.main ?? (f.corner == "globe" ? "fn" : f.corner) ?? f.caption ?? label
        return KeyFace(main: glyph, units: glyph.count > 1 ? (glyph == "space" ? 2.4 : 1.25) : 1)
    }

    var body: some View {
        let f = face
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
    var compact = false

    var body: some View {
        let units = max(keys.map { compact ? 1.0 : KeyFace.of($0).units }.reduce(0, +), 0.1)
        let gapUnits = 0.14 * CGFloat(max(keys.count - 1, 0))
        let h = min(maxHeight, maxWidth / (units + gapUnits))
        HStack(spacing: h * 0.14) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, k in KeyCap(label: k, height: h, pressed: pressed, onDark: onDark, compact: compact) }
        }
    }
}

// MARK: - 1 Welcome

struct WelcomeStep: View {
    var body: some View {
        HStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 22) {
                (Text("Speak as usual. ").foregroundColor(Theme.cream) + Text("Get coached tonight.").foregroundColor(Theme.mark))
                    .font(.sora(60, .bold)).tracking(-2.2).lineSpacing(-2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Dictate your prompts, emails and messages in any app. Clappin types the cleaned-up version for you, remembers your slips, and trains you on them when the day ends.")
                    .font(.inter(18)).lineSpacing(5).foregroundStyle(Theme.cream.opacity(0.88))
                    .frame(maxWidth: 560, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 12) {
                    flow(1, "Speak as you normally do", "Hold your shortcut in any app")
                    flow(2, "It lands in your input box", "Cleaned, with no fillers")
                    flow(3, "Train on your own mistakes", "A short session when the day ends")
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: 620, alignment: .leading)
            MascotView(pose: .achiever, size: 380)
        }
        .padding(.horizontal, 80)
    }

    private func flow(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Text("\(number)").font(.sora(14, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                .frame(width: 28, height: 28).background(Circle().fill(Theme.mark))
            (Text(title).font(.sora(16, .semibold)).foregroundColor(Theme.cream)
             + Text("   " + detail).font(.inter(14)).foregroundColor(Theme.cream.opacity(0.7)))
        }
    }
}

// MARK: - 2 How it works
//
// Three numbered steps, in the order they happen:
//   1 talk in any app, 2 the cleaned line lands there, 3 a short session, whenever the day is done.

struct HowItWorksStep: View {
    private let apps: [(icon: String, name: String)] = [
        ("chatgpt", "ChatGPT"), ("claude", "Claude"), ("cursor", "Cursor"), ("vscode", "VS Code"),
        ("slack", "Slack"), ("gmail", "Gmail"), ("mail", "Mail"), ("zoom", "Zoom"),
        ("messages", "Messages"), ("notes", "Notes"), ("chrome", "Chrome"), ("safari", "Safari")
    ]

    var body: some View {
        VStack(spacing: 26) {
            VStack(spacing: 8) {
                Text("How Clappin works").font(.sora(40, .bold)).tracking(-1.2).foregroundStyle(Theme.deep)
                Text("Speak as usual all day. Clappin captures it and cleans it as you work, then trains you on your own mistakes when the day ends.")
                    .font(.inter(16)).foregroundStyle(Theme.mute)
            }
            HStack(alignment: .center, spacing: 0) {
                talkCard
                HowArrow()
                promptCard
                HowArrow()
                eveningCard
            }
            .frame(maxWidth: 1140)
            .frame(height: 452)
        }
        .frame(maxWidth: .infinity)
    }

    // 1. Talk in any app
    private var talkCard: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                LogoGrid(apps: apps)
                Text("Works wherever you can type")
                    .font(.inter(13, .medium)).foregroundStyle(Theme.deep.opacity(0.55))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.tint)
            HowCaption(number: 1, label: "ALL DAY", title: "Speak as you normally do",
                       detail: "Prompts, emails, messages. Hold your shortcut in any app and talk.")
        }
        .howCard()
    }

    // 2. Cleaned as you speak
    private var promptCard: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                Text(spoken)
                    .font(.inter(15, .medium)).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.panel))
                Text("3 fillers trimmed")
                    .font(.inter(12, .semibold)).foregroundStyle(Theme.markInk)
                    .padding(.horizontal, 11).frame(height: 24)
                    .background(Capsule().fill(Theme.peach))
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ArtImage(name: "app-claude").frame(width: 16, height: 16)
                        Text("Lands in Claude").font(.inter(12, .medium)).foregroundStyle(Theme.soft)
                    }
                    Text("Can you write an email to Priya about the deck?")
                        .font(.inter(16, .semibold)).foregroundStyle(Theme.cream)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.deep))
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .background(Theme.side)
            HowCaption(number: 2, label: "AS YOU SPEAK", title: "It lands in your input box",
                       detail: "Clappin captures it, trims the fillers and fixes the slips, then types it where your cursor is.")
        }
        .howCard()
    }

    private var spoken: AttributedString {
        var text = AttributedString("So basically, can you maybe write an email to Priya like, about the deck")
        text.foregroundColor = Theme.ink
        for phrase in ["So basically,", "maybe", "like,"] {
            if let range = text.range(of: phrase) { text[range].foregroundColor = Theme.mark }
        }
        return text
    }

    // 3. Coaching, once the day is done. Same split as the other cards: a coloured body, then a light footer.
    private let coaching: [(icon: String, title: String, detail: String)] = [
        ("icon-pronunciation", "Improve pronunciation", "Words you trip on, said again out loud"),
        ("icon-grammar", "Grammar insights", "Slips like “I am wanting”"),
        ("icon-filler-words", "Filler words", "“basically” and “like”, and how often"),
        ("icon-pace", "Pace", "When you rush, and where to slow down")
    ]

    private var eveningCard: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                ForEach(coaching, id: \.title) { item in
                    HStack(spacing: 12) {
                        BrandIcon(name: item.icon, size: 24)
                            .frame(width: 38, height: 38)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.panel))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.sora(14.5, .semibold)).foregroundStyle(Theme.cream)
                            Text(item.detail).font(.inter(12.5)).foregroundStyle(Theme.cream.opacity(0.68)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.06)))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .background(Theme.deep)
            HowCaption(number: 3, label: "WHEN THE DAY ENDS", title: "Train on what you got wrong",
                       detail: "A short session built from the mistakes you actually made today.")
        }
        .howCard()
    }
}

/// 12 real app icons. One rests in an amber glow at a time, and its name shows underneath.
private struct LogoGrid: View {
    let apps: [(icon: String, name: String)]
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        TimelineView(.animation(paused: snapshot)) { tl in
            let dwell = 1.35
            let x = snapshot ? 5.0 : tl.date.timeIntervalSinceReferenceDate / dwell
            let active = Int(x) % apps.count
            VStack(spacing: 12) {
                VStack(spacing: 10) {
                    ForEach(0..<(apps.count / 4), id: \.self) { row in
                        HStack(spacing: 10) {
                            ForEach(0..<4, id: \.self) { col in
                                let i = row * 4 + col
                                AppTile(name: apps[i].icon, lit: i == active)
                            }
                        }
                    }
                }
                SpeakingWave(time: tl.date.timeIntervalSinceReferenceDate, still: snapshot)
            }
            .animation(.easeInOut(duration: 0.45), value: active)
        }
    }
}

/// A small audio wave: you are speaking into whichever app is lit.
private struct SpeakingWave: View {
    let time: Double
    let still: Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<19, id: \.self) { i in
                let edge = 1 - abs(Double(i) - 9) / 10          // taller in the middle
                let live = (sin(time * 7 + Double(i) * 0.9) * 0.5 + 0.5) * (sin(time * 2.6 + Double(i) * 0.4) * 0.3 + 0.7)
                let level = still ? [0.35, 0.6, 0.45, 0.85, 0.55, 0.95, 0.7, 0.4, 0.8, 1, 0.75, 0.45, 0.9, 0.6, 0.85, 0.5, 0.7, 0.4, 0.3][i] : live
                Capsule().fill(Theme.mark)
                    .frame(width: 4, height: 5 + CGFloat(level * edge) * 24)
            }
        }
        .frame(height: 30)
    }
}

private struct AppTile: View {
    let name: String
    var lit = false
    var body: some View {
        ArtImage(name: "app-\(name)")
            .frame(width: 28, height: 28)
            .frame(width: 50, height: 50)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.panel))
            .shadow(color: Theme.deep.opacity(0.08), radius: 6, y: 2)
            .background(
                Circle().fill(Theme.mark.opacity(lit ? 0.55 : 0))
                    .frame(width: 62, height: 62)
                    .blur(radius: 8)
            )
            .scaleEffect(lit ? 1.08 : 1)
            .opacity(lit ? 1 : 0.62)
    }
}

private struct HowArrow: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.deep.opacity(0.35))
            .frame(width: 30)
    }
}

private struct HowCaption: View {
    let number: Int
    let label: String
    let title: String
    let detail: String
    var onDark = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("\(number)").font(.sora(14, .bold))
                    .foregroundStyle(onDark ? Color(hex: 0x1E2A24) : Theme.cream)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(onDark ? Theme.mark : Theme.deep))
                Text(label).font(.inter(11.5, .bold)).tracking(1.0)
                    .foregroundStyle(onDark ? Theme.mark : Theme.primary)
            }
            Text(title).font(.sora(19, .bold)).foregroundStyle(onDark ? Theme.cream : Theme.deep).padding(.top, 12)
            Text(detail).font(.inter(13.5)).lineSpacing(2)
                .foregroundStyle(onDark ? Theme.cream.opacity(0.68) : Theme.mute)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 5)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(onDark ? Color.clear : Theme.panel)
    }
}

private extension View {
    func howCard() -> some View {
        self.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: Theme.deep.opacity(0.06), radius: 16, y: 8)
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
    @State private var hovering = false

    private var trains: String { goal.skills.isEmpty ? "Chosen from your own words" : goal.skills.map(\.rawValue).joined(separator: " · ") }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    BrandIcon(name: goal.icon, size: 32)
                    Text(goal.label).font(.sora(15.5, .bold)).foregroundStyle(Theme.deep).lineLimit(1).minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    // Always there, so every card reads as pickable: an empty ring, or the order you picked it in.
                    ZStack {
                        Circle().strokeBorder(hovering ? Theme.deep.opacity(0.5) : Theme.mute.opacity(0.32), lineWidth: 1.6)
                            .opacity(rank == nil ? 1 : 0)
                        Circle().fill(Theme.mark).opacity(rank == nil ? 0 : 1)
                        if let rank {
                            Text("\(rank + 1)").font(.sora(12.5, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                        } else {
                            Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                                .foregroundStyle(hovering ? Theme.deep.opacity(0.7) : Theme.mute.opacity(0.5))
                        }
                    }
                    .frame(width: 24, height: 24)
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
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(rank != nil ? Color(hex: 0xFFF1DF) : Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(rank != nil ? Theme.mark : (hovering ? Theme.deep.opacity(0.22) : Theme.line), lineWidth: rank != nil ? 2 : 1))
            .shadow(color: rank != nil ? Theme.mark.opacity(0.18) : Theme.shadow, radius: hovering ? 12 : 8, y: hovering ? 6 : 4)
            .offset(y: hovering && rank == nil ? -2 : 0)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { inside in
            hovering = inside
            if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .animation(.easeOut(duration: 0.2), value: rank)
    }
}

/// A slim strip with three fixed slots, so the layout never jumps when goals are picked.
struct FocusPlan: View {
    let profile: Profile

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Your focus plan")
                Text("Three keeps practice short.").font(.inter(11.5)).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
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

// MARK: - Accent

/// Which English to hear when Clappin says a word out loud. Three choices, each with a preview.
struct AccentStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 30) {
            StepHeader(title: "Which English should Clapp speak?",
                       subtitle: "When you tap \u{201C}Hear it\u{201D} on a word or sentence, this is the voice you will hear. You can change it anytime in Settings.")
            HStack(alignment: .top, spacing: 18) {
                ForEach(Accent.allCases) { accent in card(accent) }
            }
            .frame(maxWidth: 860)
            Text("Voices are the ones on your Mac, so nothing is sent anywhere.")
                .font(.inter(13)).foregroundStyle(Theme.mute)
        }
        .padding(.horizontal, 48)
    }

    private func card(_ accent: Accent) -> some View {
        let selected = state.profile.accent == accent
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(accent.label).font(.sora(20, .bold)).foregroundStyle(Theme.deep)
                Spacer(minLength: 0)
                ZStack {
                    Circle().strokeBorder(Theme.mute.opacity(0.35), lineWidth: 1.6).opacity(selected ? 0 : 1)
                    Circle().fill(Theme.mark).opacity(selected ? 1 : 0)
                    if selected { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Color(hex: 0x1E2A24)) }
                }
                .frame(width: 24, height: 24)
            }
            Text(accent.detail).font(.inter(13.5)).foregroundStyle(Theme.mute)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button {
                state.profile.accent = accent
                state.player.accent = accent
                state.player.say(accent.sample)
            } label: {
                Label("Hear it", systemImage: "speaker.wave.2")
            }
            .buttonStyle(.pill(.chip))
        }
        .padding(20).frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(selected ? Color(hex: 0xFFF1DF) : Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(selected ? Theme.mark : Theme.line, lineWidth: selected ? 2 : 1))
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture { state.profile.accent = accent }
    }
}

// MARK: - 5 Shortcut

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
                row("icon-record", "Microphone and speech", "So Clappin can hear and transcribe you, only while you hold your shortcut.", state.micState) {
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
    @State private var showHelp = false
    @FocusState private var focused: Bool

    private var p: Profile { state.profile }
    private var holding: Bool { state.isListening }

    var body: some View {
        VStack(spacing: 36) {
            StepHeader(title: "Hold \(p.shortcutSpoken) and say something.",
                       subtitle: "Let go when you're done. Clappin writes what it heard, right here.", onDark: true)
            ShortcutKeys(keys: p.shortcutKeys, maxHeight: 84, maxWidth: 440, pressed: holding, onDark: true)
            heard
            status
        }
        .focusable().focused($focused).focusEffectDisabled()
        .onAppear { focused = true; state.configureHotkey() }
        .onKeyPress(.space, phases: [.down, .up]) { press in
            // Space also works on this screen, so you can test the microphone even before the shortcut is set up.
            if press.phase == .down { state.beginListening() } else if press.phase == .up { state.endListening() }
            return .handled
        }
    }

    private var heard: some View {
        VStack(spacing: 10) {
            Group {
                switch state.voice {
                case .listening:
                    if state.liveTranscript.isEmpty { LiveWaveform(speech: state.speech) }
                    else { Text(state.liveTranscript).foregroundStyle(Theme.ink) }
                case .processing:
                    Text(state.liveTranscript.isEmpty ? "Listening…" : state.liveTranscript).foregroundStyle(Theme.ink.opacity(0.6))
                case .heard(let text):
                    Text(text).foregroundStyle(Theme.ink)
                case .empty:
                    Text("Didn't catch anything. Hold, speak, then let go.").foregroundStyle(Theme.markInk)
                case .blocked(let why):
                    VStack(spacing: 10) {
                        Text(why).foregroundStyle(Theme.markInk)
                        if state.micState != .granted { Button("Allow microphone") { state.requestMic() }.buttonStyle(.pill(.primary, minWidth: 0)) }
                    }
                case .idle:
                    Text("Your words will appear here.").foregroundStyle(Theme.mute)
                }
            }
            .font(.inter(19, .medium)).multilineTextAlignment(.center).frame(minHeight: 56)
            cleanedLine
        }
        .padding(.horizontal, 32).padding(.vertical, 22).frame(width: 600)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.panel))
    }

    /// The line Clapp would send on: the model's cleaned version of the last thing you said.
    @ViewBuilder private var cleanedLine: some View {
        if let s = state.sentences.latest, case .heard = state.voice {
            VStack(spacing: 4) {
                Text("CLEANED").font(.inter(10.5, .bold)).tracking(1.1).foregroundStyle(Theme.primary)
                if let cleaned = s.cleaned {
                    Text(cleaned).font(.inter(16, .semibold)).foregroundStyle(Theme.deep).multilineTextAlignment(.center)
                } else if let err = s.cleanError {
                    Text(err).font(.inter(12.5)).foregroundStyle(Theme.markInk).multilineTextAlignment(.center)
                } else {
                    Text(state.canTidy ? "Cleaning…" : "Turn on online help in Settings to clean it up.")
                        .font(.inter(13)).foregroundStyle(Theme.mute)
                }
            }
            .padding(.top, 6)
        }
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
                if p.shortcut == .fn { tip("Set \"Press 🌐 key to\" to Do Nothing in Keyboard settings, or macOS takes fn. Some external keyboards don't send fn to the Mac at all. Use another key there.") }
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
}

/// Follows the microphone: low bars while you are quiet, taller as you speak louder.
struct LiveWaveform: View {
    @ObservedObject var speech: SpeechService
    var body: some View { Waveform(active: true, level: speech.level) }
}

struct Waveform: View {
    let active: Bool
    /// Live loudness from 0 to 1. When given, the bars follow it and rest low in silence.
    var level: Double? = nil
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        TimelineView(.animation(paused: snapshot || !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let strength = level.map { 0.06 + 0.94 * pow($0, 0.8) } ?? 1
            HStack(spacing: 5) {
                ForEach(0..<28, id: \.self) { i in
                    let shape = (sin(t * 7 + Double(i) * 0.7) * 0.5 + 0.5) * (sin(t * 3 + Double(i) * 0.3) * 0.3 + 0.7)
                    let wave = active ? shape * strength : 0.08
                    Capsule().fill(active ? Theme.mark : Theme.mute.opacity(0.35))
                        .frame(width: 5, height: 6 + CGFloat(wave) * 40)
                }
            }
            .frame(height: 48)
        }
    }
}

// MARK: - 8 Talk volume

/// How much you talk in a day. It sets how long a session runs. Rough is fine: real numbers replace it later.
struct TalkStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 34) {
            StepHeader(title: "How much do you talk in a day?",
                       subtitle: "For scale: 100 words is about one short email, so 1,000 words is about ten. A rough guess is fine. Clappin adjusts it once it sees your real numbers.",
                       onDark: true)
            HStack(spacing: 12) {
                ForEach(TalkVolume.allCases) { v in card(v) }
            }
            .frame(maxWidth: 760)
            consequence
        }
        .padding(.horizontal, 48)
    }

    /// What the pick means in plain terms: when the first session opens, and the daily floor after that.
    private var consequence: some View {
        let v = state.profile.talkVolume
        return Text(v.map {
            "Your first session opens after about \($0.unlockWords.formatted()) words, around \($0.unlockWords / 100) emails' worth. "
            + "After that, Clappin needs about \($0.dailyMinimumWords) words a day to build a session worth doing."
        } ?? " ")
        .font(.inter(14, .medium)).foregroundStyle(Theme.cream.opacity(0.85))
        .multilineTextAlignment(.center).lineSpacing(3)
        .frame(maxWidth: 560, minHeight: 44)
    }

    private func card(_ v: TalkVolume) -> some View {
        let on = state.profile.talkVolume == v
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return Button { state.profile.talkVolume = v } label: {
            VStack(spacing: 10) {
                Text(v.label).font(.inter(16, .semibold))
                Text(v.detail).font(.inter(12.5)).multilineTextAlignment(.center).opacity(0.75)
            }
            .foregroundStyle(on ? Color(hex: 0x1E2A24) : Theme.cream)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity).frame(height: 112)
            .background(shape.fill(on ? Theme.mark : Theme.cream.opacity(0.12)))
            .overlay(shape.strokeBorder(on ? Theme.mark : Theme.cream.opacity(0.25), lineWidth: on ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - 9 Session time

/// Asked late, on its own screen, so it isn't missed and the goals screen doesn't scroll.
struct SessionStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 34) {
            StepHeader(title: "When should your session happen?",
                       subtitle: "Clappin collects your day as you talk, then coaches you at the time that fits your routine.",
                       onDark: true)
            SessionTimePicker(selection: $state.profile.sessionTime, onDark: true)
            HStack(spacing: 8) {
                Image(systemName: "gearshape").font(.system(size: 12, weight: .semibold))
                Text("You can change this anytime in Settings.").font(.inter(14, .medium))
            }
            .foregroundStyle(Theme.cream.opacity(0.8))
        }
        .padding(.horizontal, 48)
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
                row("Voice", OB.accent) {
                    Text("\(p.accent.label) English").font(.inter(14.5)).foregroundColor(Theme.cream)
                }
                divider
                row("Shortcut", OB.shortcut) {
                    Text("Hold \(p.shortcutSpoken)").font(.inter(14.5)).foregroundColor(Theme.cream)
                }
                divider
                row("Talking", OB.talk) {
                    Text(p.talkVolume.map { "\($0.label) · \($0.detail)" } ?? "Not picked yet")
                        .font(.inter(14.5)).foregroundColor(p.talkVolume == nil ? Theme.mark : Theme.cream)
                }
                divider
                row("Session", OB.session) {
                    Text(p.sessionTime.map { "\($0.label) · \($0.detail)" } ?? "Not picked yet")
                        .font(.inter(14.5)).foregroundColor(p.sessionTime == nil ? Theme.mark : Theme.cream)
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
            onlineHelp
        }
    }

    /// The one choice that sends anything off this Mac, shown here so it is never a surprise. On for a new install.
    private var onlineHelp: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Online help").font(.sora(15, .semibold)).foregroundColor(Theme.cream)
                Text("Scores your pronunciation sound by sound and tidies your sentences, with no key needed. It sends a practice recording, and the text of a sentence, to Clappin's server. Change it any time in Settings.")
                    .font(.inter(12.5)).lineSpacing(2).foregroundColor(Theme.cream.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: $state.profile.onlineHelp).labelsHidden().toggleStyle(.switch).tint(Theme.mark)
        }
        .padding(.horizontal, 26).padding(.vertical, 16).frame(width: 720)
        .glassPanel()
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
