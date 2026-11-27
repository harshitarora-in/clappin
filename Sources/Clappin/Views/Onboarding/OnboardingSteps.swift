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
//
// The point of this screen: Clappin is a *speaking* coach. It listens to how you talk across your day (not a text fixer),
// shows what it noticed, then trains your voice out loud in the evening.
// Two layouts, same story and components:
//   stage   (default): one live product moment on a dark stage.
//   collage: staggered cards beside the steps.
// Switch with: open build/Clappin.app --args --how=collage   (or --how=stage)

enum HowVariant: String {
    case stage, collage
    static var current: HowVariant {
        if let arg = CommandLine.arguments.first(where: { $0.hasPrefix("--how=") }),
           let v = HowVariant(rawValue: String(arg.dropFirst(6))) {
            UserDefaults.standard.set(v.rawValue, forKey: "clappin.howVariant")
            return v
        }
        return HowVariant(rawValue: UserDefaults.standard.string(forKey: "clappin.howVariant") ?? "") ?? .stage
    }
}

struct HowItWorksStep: View {
    @Binding var beat: Int
    var variant: HowVariant = .current
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        Group {
            switch variant {
            case .stage: HowStage(beat: beat)
            case .collage: HowCollage(beat: beat)
            }
        }
        .animation(.spring(duration: 0.55, bounce: 0.1), value: beat)
        .task {
            // Plays once on its own. Next / Back still step through it.
            guard !snapshot, beat == 0 else { return }
            try? await Task.sleep(for: .seconds(5.4)); if beat == 0 { beat = 1 }
            try? await Task.sleep(for: .seconds(4.2)); if beat == 1 { beat = 2 }
        }
    }
}

// MARK: Shared story content

enum HowStory {
    enum Mark { case none, filler, grammar }

    /// What the user said out loud, with what Clapp notices marked.
    static let spoken: [(word: String, mark: Mark)] = [
        ("So", .filler), ("basically,", .filler), ("I", .grammar), ("am", .grammar), ("wanting", .grammar), ("you", .none), ("to", .none),
        ("maybe", .filler), ("write", .none), ("an", .none), ("email", .none), ("to", .none), ("Priya,", .none), ("like,", .filler),
        ("about", .none), ("the", .none), ("deck.", .none)
    ]

    static let fillerColor = Theme.mark
    static let grammarColor = Color(hex: 0xD9453A)

    struct Insight { let icon: String; let title: String; let detail: String; let legend: Color? }
    static let insights: [Insight] = [
        Insight(icon: "icon-filler-words", title: "Filler words", detail: "So, basically, maybe, like", legend: fillerColor),
        Insight(icon: "icon-grammar", title: "Grammar", detail: "“I am wanting” → “I want”", legend: grammarColor),
        Insight(icon: "icon-pace", title: "Pace", detail: "172 words a minute, a touch fast", legend: nil),
        Insight(icon: "icon-quick-tip", title: "Clarity", detail: "Lead with the ask", legend: nil)
    ]

    static let session = ["Say it without “basically”", "“I want”, not “I am wanting”", "Lead with the ask"]
    static let steps = ["Talk in any app", "Clapp notices how you speak", "Practise out loud each evening"]
    static let pill = ["Listening · hold your shortcut", "Noticed 4 fillers, 1 grammar slip", "Tonight: 7 minutes, out loud"]
    static let logos = ["chatgpt", "claude", "cursor", "vscode", "slack", "gmail", "mail", "zoom", "facetime", "messages", "notes", "chrome"]
}

/// A real app icon (extracted from the installed app), so the logos are always correct.
struct AppIcon: View {
    let name: String
    var size: CGFloat = 44
    var body: some View {
        ArtImage(name: "app-\(name)").frame(width: size, height: size)
            .shadow(color: .black.opacity(0.25), radius: size * 0.1, y: size * 0.06)
    }
}

/// A Dock-style bar of the apps people already use. A light moves across it and each icon swells as it passes.
struct LogoDock: View {
    var size: CGFloat = 42
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        TimelineView(.animation(paused: snapshot)) { tl in
            let n = Double(HowStory.logos.count)
            let t = tl.date.timeIntervalSinceReferenceDate
            let pos = snapshot ? 4.2 : (t * 2.2).truncatingRemainder(dividingBy: n + 5) - 2.5
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(Array(HowStory.logos.enumerated()), id: \.offset) { i, name in
                    let lift = max(0, 1 - abs(Double(i) - pos) / 1.7)
                    AppIcon(name: name, size: size)
                        .scaleEffect(1 + 0.32 * lift, anchor: .bottom)
                        .offset(y: -6 * lift)
                }
            }
            .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 10)
            .background(Capsule().fill(Color.white.opacity(0.1)))
            .overlay(Capsule().strokeBorder(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                                                           startPoint: .top, endPoint: .bottom), lineWidth: 1))
        }
    }
}

/// A grid of the same logos for the collage layout.
struct LogoGrid: View {
    var size: CGFloat = 38
    var body: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            ForEach(0..<3, id: \.self) { r in
                GridRow { ForEach(0..<4, id: \.self) { c in AppIcon(name: HowStory.logos[r * 4 + c], size: size) } }
            }
        }
    }
}

/// The words the user said, with fillers and grammar slips highlighted once Clapp has "noticed" them.
struct SpokenText: View {
    let noticed: Bool
    var fontSize: CGFloat = 15
    /// How many words have been spoken so far.
    let shown: Int

    var body: some View {
        FlowLayout(spacing: 4) {
            ForEach(Array(HowStory.spoken.enumerated()), id: \.offset) { i, w in
                let color: Color? = w.mark == .filler ? HowStory.fillerColor : (w.mark == .grammar ? HowStory.grammarColor : nil)
                Text(w.word).font(.inter(fontSize, .medium)).foregroundStyle(Theme.ink.opacity(0.88))
                    .padding(.horizontal, 3).padding(.vertical, 1)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill((noticed ? color : nil)?.opacity(w.mark == .grammar ? 0.3 : 0.26) ?? .clear))
                    .animation(.easeInOut(duration: 0.35).delay(noticed ? Double(i) * 0.035 : 0), value: noticed)
                    .opacity(i < shown ? 1 : 0)
            }
        }
    }
}

/// Types the words in one by one. Static in snapshots.
@MainActor
final class SpeechDemo: ObservableObject {
    @Published var shown = 0
    private var task: Task<Void, Never>?
    func run(beat: Int, instant: Bool) {
        task?.cancel()
        if instant || beat >= 1 { shown = HowStory.spoken.count; return }
        shown = 0
        task = Task {
            try? await Task.sleep(for: .seconds(0.9))
            for i in 1...HowStory.spoken.count {
                try? await Task.sleep(for: .milliseconds(190))
                if Task.isCancelled { return }
                shown = i
            }
        }
    }
}

/// A small live waveform.
struct MiniWave: View {
    var active = true
    @Environment(\.isSnapshot) private var snapshot
    var body: some View {
        TimelineView(.animation(paused: snapshot || !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<26, id: \.self) { i in
                    let w = active ? (sin(t * 6 + Double(i) * 0.8) * 0.5 + 0.5) * (sin(t * 2.4 + Double(i) * 0.35) * 0.3 + 0.7) : 0.1
                    Capsule().fill(Theme.mark).frame(width: 3, height: 4 + CGFloat(w) * 16)
                }
            }
            .frame(height: 22)
        }
    }
}

/// The window where the user is speaking (any app: here a chat with an AI).
struct SpeakingWindow: View {
    let beat: Int
    @StateObject private var demo = SpeechDemo()
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                ForEach([0xFF5F57, 0xFEBC2E, 0x28C840], id: \.self) { c in Circle().fill(Color(hex: UInt32(c))).frame(width: 11, height: 11) }
                Spacer()
                AppIcon(name: "chatgpt", size: 18).shadow(radius: 0)
                Text("ChatGPT").font(.inter(12.5, .semibold)).foregroundStyle(Color(hex: 0x4C4A44))
                Spacer()
                Color.clear.frame(width: 47, height: 1)
            }
            .padding(.horizontal, 16).frame(height: 38)
            .background(Color(hex: 0xF1E8D8))

            VStack(alignment: .leading, spacing: 0) {
                SpokenText(noticed: beat >= 1, fontSize: 16, shown: snapshot ? HowStory.spoken.count : demo.shown)
                    .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
                Spacer(minLength: 8)
                Group {
                    if beat == 0 {
                        HStack(spacing: 10) {
                            MiniWave()
                            Text("You're speaking").font(.inter(12, .medium)).foregroundStyle(Theme.mute)
                        }
                    } else {
                        Label("Hindi words are never marked wrong", systemImage: "checkmark.circle.fill")
                            .font(.inter(12, .medium)).foregroundStyle(Theme.primary)
                    }
                }
                .frame(height: 24, alignment: .leading)
            }
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 14)
            .frame(maxHeight: .infinity)
            .background(Theme.panel)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 26, y: 14)
        .task(id: beat) { demo.run(beat: beat, instant: snapshot) }
    }
}

/// One thing Clapp watches. Greyed until it has "noticed" something.
struct InsightRow: View {
    let insight: HowStory.Insight
    let lit: Bool
    var compact = false

    var body: some View {
        HStack(spacing: 12) {
            BrandIcon(name: insight.icon, size: compact ? 20 : 24)
                .frame(width: compact ? 32 : 36, height: compact ? 32 : 36)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.peach))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if let c = insight.legend { Circle().fill(c).frame(width: 7, height: 7) }
                    Text(insight.title).font(.sora(compact ? 12.5 : 13.5, .semibold)).foregroundStyle(Theme.deep)
                }
                Text(lit ? insight.detail : "Listening…").font(.inter(compact ? 11.5 : 12)).foregroundStyle(Theme.mute)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
        }
        .frame(height: compact ? 34 : 40)
        .opacity(lit ? 1 : 0.4)
    }
}

struct InsightsPanel: View {
    let beat: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(HowStory.insights.enumerated()), id: \.offset) { i, ins in
                InsightRow(insight: ins, lit: beat >= 1)
                    .animation(.easeOut(duration: 0.4).delay(beat >= 1 ? 0.25 + Double(i) * 0.14 : 0), value: beat)
            }
        }
    }
}

/// The evening session: the user speaks every answer.
struct SessionCard: View {
    var dark = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("TONIGHT · 7 PM").font(.inter(10.5, .bold)).tracking(1.1).foregroundStyle(dark ? Theme.mark : Theme.markInk)
                Spacer()
                Text("7 min").font(.inter(12, .semibold)).foregroundStyle(dark ? Theme.soft : Theme.mute)
            }
            Text("Say it out loud").font(.sora(20, .bold)).foregroundStyle(dark ? Theme.cream : Theme.deep)
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array(HowStory.session.enumerated()), id: \.offset) { _, t in
                    HStack(spacing: 10) {
                        Image(systemName: "mic.fill").font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(dark ? Theme.deep : Theme.primary)
                            .frame(width: 24, height: 24).background(Circle().fill(dark ? Theme.soft : Theme.tint))
                        Text(t).font(.inter(13, .medium)).foregroundStyle(dark ? Theme.cream.opacity(0.95) : Theme.ink)
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(dark ? Theme.deep : Theme.panel))
        .shadow(color: .black.opacity(dark ? 0.3 : 0.2), radius: 22, y: 12)
    }
}

/// The floating pill from the real product, telling the story in one line.
struct StoryPill: View {
    let beat: Int
    private var dot: Color { beat == 0 ? Theme.mark : Theme.soft }
    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(dot).frame(width: 12, height: 12)
                .overlay(Circle().strokeBorder(dot.opacity(0.35), lineWidth: 5).frame(width: 22, height: 22))
            Text(HowStory.pill[min(beat, 2)]).font(.inter(13.5, .semibold)).foregroundStyle(.white).id(beat)
                .transition(.opacity.combined(with: .offset(y: 4)))
        }
        .padding(.horizontal, 20).frame(height: 46)
        .background(Capsule().fill(Color(hex: 0x1B1D1B)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12)))
        .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
    }
}

/// Three nodes on one line, lit up as the story advances.
struct StoryLine: View {
    let beat: Int
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(0..<3, id: \.self) { i in
                VStack(spacing: 10) {
                    HStack(spacing: 0) {
                        Rectangle().fill(i == 0 ? .clear : (beat >= i ? Theme.deep : Theme.deep.opacity(0.12))).frame(height: 2)
                        Circle().fill(beat >= i ? (i == 2 ? Theme.mark : Theme.deep) : Theme.side).frame(width: 14, height: 14)
                            .overlay(Circle().strokeBorder(Theme.mark.opacity(beat == i ? 0.35 : 0), lineWidth: 6).frame(width: 24, height: 24))
                        Rectangle().fill(i == 2 ? .clear : (beat > i ? Theme.deep : Theme.deep.opacity(0.12))).frame(height: 2)
                    }
                    .frame(height: 24)
                    Text(HowStory.steps[i]).font(.inter(14, beat == i ? .semibold : .medium))
                        .foregroundStyle(beat >= i ? Theme.deep : Theme.mute).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: Layout A: stage

struct HowStage: View {
    let beat: Int

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                Text("How Clappin works").font(.sora(38, .bold)).tracking(-1.3).foregroundStyle(Theme.deep)
                Text("Not a text fixer. Clappin coaches how you speak, then trains your voice every evening.")
                    .font(.inter(16.5)).foregroundStyle(Theme.mute)
            }
            ZStack {
                RoundedRectangle(cornerRadius: 36, style: .continuous).fill(Theme.deep)
                RadialGradient(colors: [Theme.mark.opacity(0.2), .clear], center: .topTrailing, startRadius: 0, endRadius: 460)
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))

                VStack(spacing: 0) {
                    VStack(spacing: 8) {
                        LogoDock(size: 42)
                        Text("Works in every app you already use").font(.inter(12, .medium)).foregroundStyle(Theme.soft)
                    }
                    .padding(.top, 22)

                    HStack(alignment: .top, spacing: 18) {
                        SpeakingWindow(beat: beat).frame(width: 480, height: 206)
                        ZStack {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("WHAT CLAPP NOTICES").font(.inter(10.5, .bold)).tracking(1.1).foregroundStyle(Theme.primary)
                                InsightsPanel(beat: beat)
                            }
                            .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel))
                            .shadow(color: .black.opacity(0.2), radius: 20, y: 10)
                            .opacity(beat >= 2 ? 0 : 1).scaleEffect(beat >= 2 ? 0.96 : 1)

                            SessionCard().frame(maxHeight: .infinity)
                                .opacity(beat >= 2 ? 1 : 0).offset(y: beat >= 2 ? 0 : 14).rotationEffect(.degrees(beat >= 2 ? 1.2 : 0))
                        }
                        .frame(width: 330, height: 206)
                    }
                    .padding(.top, 16)

                    Spacer(minLength: 0)
                    StoryPill(beat: beat).padding(.bottom, 20)
                }
            }
            .frame(width: 900, height: 408)
            StoryLine(beat: beat).frame(width: 780)
        }
    }
}

// MARK: Layout B: collage

struct HowCollage: View {
    let beat: Int
    @StateObject private var demo = SpeechDemo()
    @Environment(\.isSnapshot) private var snapshot

    var body: some View {
        HStack(spacing: 52) {
            VStack(alignment: .leading, spacing: 26) {
                Text("How Clappin\nworks").font(.sora(46, .bold)).tracking(-1.6).foregroundStyle(Theme.deep)
                Text("Not a text fixer. Clappin coaches how you speak, then trains your voice every evening.")
                    .font(.inter(15)).lineSpacing(3).foregroundStyle(Theme.mute).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(0..<3, id: \.self) { i in
                        HStack(spacing: 14) {
                            Text("\(i + 1)").font(.sora(13, .bold)).foregroundStyle(beat >= i ? Theme.cream : Theme.mute)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(beat >= i ? (i == 2 ? Theme.mark : Theme.deep) : Theme.side))
                            Text(HowStory.steps[i]).font(.inter(15.5, beat == i ? .semibold : .regular))
                                .foregroundStyle(beat >= i ? Theme.deep : Theme.mute)
                        }
                    }
                }
            }
            .frame(width: 320, alignment: .leading)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 40, style: .continuous).fill(Theme.tint)

                VStack(alignment: .leading, spacing: 12) {
                    Text("ANY APP").font(.inter(10.5, .bold)).tracking(1.2).foregroundStyle(Theme.mute)
                    LogoGrid(size: 38)
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel))
                .shadow(color: Theme.deep.opacity(0.15), radius: 18, y: 10)
                .rotationEffect(.degrees(-3))
                .offset(x: 24, y: 22)

                VStack(alignment: .leading, spacing: 10) {
                    Text("AS YOU SPEAK").font(.inter(10.5, .bold)).tracking(1.2).foregroundStyle(Theme.mute)
                    SpokenText(noticed: beat >= 1, fontSize: 13, shown: snapshot ? HowStory.spoken.count : demo.shown)
                    Rectangle().fill(Theme.line).frame(height: 1)
                    ForEach(Array(HowStory.insights.prefix(3).enumerated()), id: \.offset) { _, ins in
                        InsightRow(insight: ins, lit: beat >= 1, compact: true)
                    }
                }
                .padding(20).frame(width: 360, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel))
                .shadow(color: Theme.deep.opacity(0.18), radius: 22, y: 12)
                .offset(x: 150, y: 236)

                SessionCard(dark: true).frame(width: 268).rotationEffect(.degrees(3))
                    .offset(x: 330, y: 26)
                    .opacity(beat >= 2 ? 1 : 0).offset(y: beat >= 2 ? 0 : -16)
            }
            .frame(width: 640, height: 500)
            .task(id: beat) { demo.run(beat: beat, instant: snapshot) }
        }
        .padding(.horizontal, 40)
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
                    if state.liveTranscript.isEmpty { Waveform(active: true) }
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
