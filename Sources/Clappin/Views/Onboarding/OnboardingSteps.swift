import SwiftUI
import AppKit

// MARK: - 1 Welcome

struct WelcomeStep: View {
    private let points: [(String, String)] = [
        ("mic", "Listens only when you hold a key. Never in the background."),
        ("lock.shield", "Audio is analysed on your Mac, then deleted."),
        ("text.quote", "Practice is built from your own sentences, every evening."),
        ("character.bubble", "Made for Hinglish. Mixing Hindi and English is never a mistake.")
    ]

    var body: some View {
        HStack(spacing: 48) {
            VStack(alignment: .leading, spacing: 22) {
                ArtImage(name: "logo-mark").frame(width: 58, height: 58).padding(10)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.cream))
                (Text("Your voice deserves a ").foregroundColor(Theme.cream) + Text("stage.").foregroundColor(Theme.mark))
                    .font(.sora(56, .bold)).tracking(-2).lineSpacing(0)
                Text("Clappin is a speaking coach that lives on your Mac. It learns how you really speak at work, spots the habits holding you back, and gives you a 7-minute practice every evening.")
                    .font(.inter(18)).lineSpacing(4).foregroundStyle(Theme.cream.opacity(0.88))
                    .frame(maxWidth: 500, alignment: .leading)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(points, id: \.0) { symbol, text in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.mark)
                                .frame(width: 28, height: 28).background(Circle().fill(Theme.cream.opacity(0.12)))
                            Text(text).font(.inter(14.5)).foregroundStyle(Theme.cream.opacity(0.92))
                                .frame(maxWidth: 460, alignment: .leading)
                        }
                    }
                }
            }
            MascotView(pose: .achiever, size: 360)
        }
        .padding(.horizontal, 72)
    }
}

// MARK: - 2 How it works

struct HowItWorksStep: View {
    @Binding var beat: Int
    @Environment(\.isSnapshot) private var snapshot

    private let beats: [(tab: String, title: String, body: String)] = [
        ("You talk", "You talk, like always.",
         "Chat with AI, dictate emails, join calls. When you want Clappin to listen, hold your shortcut. That's it."),
        ("Clapp notices", "Clapp notices your patterns.",
         "Filler words, repeated grammar slips, tricky words and rambling answers, across every conversation."),
        ("You practise", "Every evening, seven minutes.",
         "A short wrap-up of your day, then practice built from your own sentences.")
    ]

    var body: some View {
        VStack(spacing: 36) {
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { i in
                    Button { withAnimation(.spring(duration: 0.45)) { beat = i } } label: {
                        HStack(spacing: 8) {
                            Text("\(i + 1)").opacity(0.55)
                            Text(beats[i].tab)
                        }
                        .font(.sora(13.5, .semibold))
                        .foregroundStyle(beat == i ? Theme.cream : (i < beat ? Theme.deep : Theme.deep.opacity(0.55)))
                        .padding(.horizontal, 18).frame(height: 38)
                        .background(Capsule().fill(beat == i ? Theme.deep : .clear))
                    }.buttonStyle(.plain)
                }
            }
            .padding(4).background(Capsule().fill(Theme.deep.opacity(0.07)))

            HStack(spacing: 0) {
                AppsCard()
                FlowConnector(on: beat >= 1)
                ClappNode(showBadge: beat >= 1).opacity(beat >= 1 || snapshot ? 1 : 0.3).scaleEffect(beat >= 1 ? 1 : 0.9)
                FlowConnector(on: beat >= 2)
                WrapUpCard().opacity(beat >= 2 || snapshot ? 1 : 0.3).scaleEffect(beat >= 2 ? 1 : 0.92)
            }
            .frame(maxWidth: 900)
            .animation(.spring(duration: 0.5), value: beat)

            VStack(spacing: 10) {
                Text(beats[beat].title).font(.sora(34, .bold)).tracking(-1).foregroundStyle(Theme.deep)
                Text(beats[beat].body).font(.inter(17)).lineSpacing(3).foregroundStyle(Theme.mute)
                    .multilineTextAlignment(.center).frame(maxWidth: 560)
            }
            .id(beat).transition(.opacity)
        }
        .padding(.horizontal, 40)
    }
}

/// Real icons of the apps the user already has, so the idea feels concrete. Falls back to a symbol tile.
struct AppTile: View {
    let name: String
    let bundleID: String
    let symbol: String
    let tint: Color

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
        VStack(spacing: 6) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().interpolation(.high).scaledToFit()
                } else {
                    Image(systemName: symbol).font(.system(size: 22, weight: .medium)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint))
                }
            }
            .frame(width: 54, height: 54)
            Text(name).font(.inter(11.5, .medium)).foregroundStyle(Theme.mute).lineLimit(1)
        }
        .frame(width: 66)
    }
}

struct AppsCard: View {
    @Environment(\.isSnapshot) private var snapshot
    var body: some View {
        VStack(spacing: 16) {
            Grid(horizontalSpacing: 14, verticalSpacing: 14) {
                GridRow {
                    AppTile(name: "ChatGPT", bundleID: "com.openai.chat", symbol: "bubble.left.and.bubble.right.fill", tint: Color(hex: 0x10A37F))
                    AppTile(name: "Claude", bundleID: "com.anthropic.claudefordesktop", symbol: "sparkle", tint: Color(hex: 0xD97757))
                    AppTile(name: "Mail", bundleID: "com.apple.mail", symbol: "envelope.fill", tint: Color(hex: 0x2F7BF6))
                }
                GridRow {
                    AppTile(name: "Slack", bundleID: "com.tinyspeck.slackmacgap", symbol: "number", tint: Color(hex: 0x4A154B))
                    AppTile(name: "Zoom", bundleID: "us.zoom.xos", symbol: "video.fill", tint: Color(hex: 0x2D8CFF))
                    AppTile(name: "Notes", bundleID: "com.apple.Notes", symbol: "note.text", tint: Color(hex: 0xF5C542))
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "mic.fill").font(.system(size: 11, weight: .bold))
                Text("You speak").font(.sora(14, .semibold))
            }
            .foregroundStyle(Theme.deep)
            .padding(.horizontal, 16).frame(height: 34).background(Capsule().fill(Theme.peach))
        }
        .padding(22).background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.panel))
        .shadow(color: Theme.shadow, radius: 20, y: 14)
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

struct ClappNode: View {
    let showBadge: Bool
    var body: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                Circle().fill(Theme.deep).frame(width: 150, height: 150)
                    .overlay(MascotView(pose: .listening, size: 118))
                if showBadge {
                    Text("4 patterns").font(.sora(12.5, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                        .padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(Theme.mark))
                        .offset(x: 26, y: -4)
                }
            }
            Text("Clapp notices").font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
        }
    }
}

struct WrapUpCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("7:00 pm").font(.inter(12)).foregroundStyle(Theme.cream.opacity(0.75))
            Text("Your day in words").font(.sora(19, .semibold)).foregroundStyle(Theme.cream)
            VStack(alignment: .leading, spacing: 6) {
                Label("What went well", systemImage: "hands.clap").font(.inter(12.5))
                Label("3 things to work on", systemImage: "target").font(.inter(12.5))
            }.foregroundStyle(Theme.cream.opacity(0.85)).labelStyle(.titleAndIcon)
            Text("Practise · 7 min").font(.sora(12.5, .bold)).foregroundStyle(Color(hex: 0x1E2A24))
                .padding(.horizontal, 12).padding(.vertical, 7).background(Capsule().fill(Theme.mark))
        }
        .padding(22).frame(width: 214, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.deep))
        .shadow(color: Theme.shadow, radius: 20, y: 14)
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

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 4)

    var body: some View {
        VStack(spacing: 20) {
            StepHeader(title: "What do you want to get better at?",
                       subtitle: "Pick up to three, most important first. Each one tells Clapp which skills to watch.")
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(GoalID.allCases) { g in card(g) }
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

    private func card(_ g: GoalID) -> some View {
        let rank = state.profile.goals.firstIndex(of: g)
        return Button { toggle(g) } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: g.symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.deep)
                        .frame(width: 36, height: 36).background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.peach))
                    Spacer()
                    if let rank {
                        Text("\(rank + 1)").font(.sora(13, .bold)).foregroundStyle(Theme.ink)
                            .frame(width: 26, height: 26).background(Circle().fill(Theme.mark))
                    }
                }
                Text(g.label).font(.sora(15, .semibold)).foregroundStyle(Theme.deep).multilineTextAlignment(.leading)
                Text(g.sub).font(.inter(12.5)).foregroundStyle(Theme.mute).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                if g.skills.isEmpty {
                    Text("Clapp reads your words and decides").font(.inter(11)).foregroundStyle(Theme.mute)
                } else {
                    FlowLayout(spacing: 5) {
                        ForEach(g.skills, id: \.self) { s in
                            Text(s.rawValue).font(.inter(10.5, .semibold)).foregroundStyle(Theme.primary)
                                .padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(Theme.tint))
                        }
                    }
                }
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(rank != nil ? Theme.mark : .clear, lineWidth: 2))
        }.buttonStyle(.plain)
    }

    private func toggle(_ g: GoalID) {
        if let i = state.profile.goals.firstIndex(of: g) { state.profile.goals.remove(at: i) }
        else if state.profile.goals.count >= 3 { nudge() }
        else { state.profile.goals.append(g) }
    }
}

/// Shows the user what their picks mean: which skills Clapp will watch, with the first pick as the main focus.
struct FocusPlan: View {
    let profile: Profile

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Eyebrow(text: "Your focus plan")
                Spacer()
                Text("Three keeps your evenings short. You can change this anytime.")
                    .font(.inter(12)).foregroundStyle(Theme.mute)
            }
            if profile.goals.isEmpty {
                Text("Pick a goal to see what Clapp will watch for.").font(.inter(14)).foregroundStyle(Theme.mute)
            } else {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(Array(profile.goals.enumerated()), id: \.element) { i, g in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(i == 0 ? "MAIN FOCUS" : "ALSO WORKING ON").font(.inter(10, .bold)).tracking(0.8)
                                .foregroundStyle(i == 0 ? Theme.markInk : Theme.mute)
                            Text(g == .custom && !profile.customGoal.isEmpty ? profile.customGoal : g.label)
                                .font(.sora(14, .semibold)).foregroundStyle(Theme.deep)
                            Text(g.skills.isEmpty ? "Clapp decides from your words" : g.skills.map(\.rawValue).joined(separator: " · "))
                                .font(.inter(12)).foregroundStyle(Theme.mute)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(0..<(3 - profile.goals.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
                }
            }
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel.opacity(0.75)))
    }
}

// MARK: - 5 Where

struct WhereStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(title: "Where do you speak during the day?",
                       subtitle: "Pick every place that applies. Clappin pays closer attention there.")
            FlowLayout(spacing: 12) {
                ForEach(WhereID.allCases) { w in
                    let on = state.profile.wheres.contains(w)
                    Button {
                        if on { state.profile.wheres.removeAll { $0 == w } } else { state.profile.wheres.append(w) }
                    } label: {
                        Label(w.label, systemImage: w.symbol).font(.sora(15, .semibold))
                            .foregroundStyle(on ? Theme.cream : Theme.deep)
                            .padding(.horizontal, 22).frame(height: 52)
                            .background(Capsule().fill(on ? Theme.deep : Theme.panel))
                            .shadow(color: Theme.shadow, radius: 8, y: 4)
                    }.buttonStyle(.plain)
                }
            }
            .frame(maxWidth: 700)
            if state.profile.wheres.contains(.other) {
                TextField("", text: $state.profile.otherWhere, prompt: Text("Where else?").foregroundColor(Theme.mute.opacity(0.6)))
                    .textFieldStyle(.plain).font(.inter(15)).foregroundColor(Theme.deep).tint(Theme.mark)
                    .padding(.horizontal, 20).frame(width: 360, height: 48).background(Capsule().fill(Theme.panel))
            }
        }
    }
}

// MARK: - 6 Feedback language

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

// MARK: - 7 Permissions

struct PermissionsStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(title: "Three quick permissions.",
                       subtitle: "Tap Allow on each and confirm in macOS. Clappin hears nothing until you press your shortcut.")
            VStack(spacing: 14) {
                row("mic", "Microphone", "So Clappin can hear you, only while you hold your shortcut.", state.micState) {
                    state.micState == .denied ? Permissions.openSettings("Privacy_Microphone") : state.requestMic()
                }
                row("keyboard", "Shortcut", "Lets the fn key work in every app. macOS calls this Input Monitoring.", state.shortcutState) {
                    state.requestShortcut()
                }
                if state.shortcutState == .granted && state.profile.shortcut == .fn && state.hotkeyStatus != .global {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.clockwise.circle.fill").foregroundStyle(Theme.markInk)
                        Text("macOS needs Clappin to restart before fn works everywhere.").font(.inter(13.5)).foregroundStyle(Theme.ink)
                        Spacer()
                        Button("Restart Clappin") { state.relaunch() }.buttonStyle(.pill(.chip))
                    }
                    .padding(14).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.cream))
                }
                row("bell", "Notifications", "Only for your evening wrap-up.", state.notificationState) {
                    state.notificationState == .denied ? Permissions.openSettings("Privacy_Notifications") : state.requestNotifications()
                }
            }
            .frame(width: 660)
        }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String, _ s: PermissionState, action: @escaping () -> Void) -> some View {
        HStack(spacing: 16) {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium)).foregroundStyle(Theme.deep)
                .frame(width: 50, height: 50).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.peach))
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
    @State private var typed = ""
    @State private var holding = false
    @State private var tooShort = false
    @State private var typingTask: Task<Void, Never>?
    @FocusState private var focused: Bool
    private let sentence = "So basically, I'll send the deck to Priya tomorrow."

    private var choice: ShortcutChoice { state.profile.shortcut }

    var body: some View {
        VStack(spacing: 24) {
            StepHeader(title: "Hold \(choice == .fn ? "fn" : choice.keys.joined(separator: " ")). Say anything.",
                       subtitle: "Press and hold your shortcut, say a sentence, then let go. Clappin hears nothing until you press.",
                       onDark: true)

            // Shortcut picker
            HStack(spacing: 10) {
                ForEach(ShortcutChoice.allCases) { c in
                    Button { state.profile.shortcut = c; typed = ""; tooShort = false } label: {
                        Text(c.keys.joined(separator: " ")).font(.sora(13.5, .semibold))
                            .foregroundStyle(choice == c ? Theme.deep : Theme.cream)
                            .padding(.horizontal, 18).frame(height: 38)
                            .background(Capsule().fill(choice == c ? Theme.cream : Theme.cream.opacity(0.14)))
                    }.buttonStyle(.plain)
                }
            }

            // Key
            HStack(spacing: 8) {
                ForEach(choice.keys, id: \.self) { k in
                    Text(k).font(.sora(k.count > 1 ? 26 : 34, .bold))
                        .foregroundStyle(holding ? Theme.deep : Theme.cream)
                        .frame(minWidth: 96).frame(height: 96).padding(.horizontal, 10)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(holding ? Theme.mark : Theme.cream.opacity(0.16)))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.cream.opacity(0.35)))
                }
            }
            .scaleEffect(holding ? 0.97 : 1).animation(.spring(duration: 0.25), value: holding)

            // Live result
            VStack(spacing: 8) {
                Text(typed.isEmpty ? (holding ? "Listening…" : "Your words appear here") : typed)
                    .font(.inter(18, .medium)).foregroundStyle(typed.isEmpty ? Theme.mute : Theme.ink).frame(minHeight: 26)
                if state.profile.shortcutTested && !holding {
                    Label("Got it. Clapp heard you.", systemImage: "checkmark.circle.fill")
                        .font(.inter(14, .semibold)).foregroundStyle(Theme.primary)
                } else if tooShort {
                    Text("A bit too short. Hold a little longer and try again.").font(.inter(14)).foregroundStyle(Theme.markInk)
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 18).frame(width: 600)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.panel))

            statusNote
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

    @ViewBuilder private var statusNote: some View {
        VStack(spacing: 6) {
            switch (choice, state.hotkeyStatus) {
            case (_, .off):
                note("That shortcut is already used by another app. Pick a different one above.", warn: true)
            case (.fn, .insideAppOnly):
                note("fn works only inside Clappin for now. To use it in every app, go back and allow Shortcut. Or pick a shortcut above that needs no permission.", warn: true)
            default:
                note("Works in every app.", warn: false)
            }
            if choice == .fn {
                HStack(spacing: 6) {
                    Text("If fn opens emoji or dictation, set \"Press 🌐 key to\" to Do Nothing.")
                    Button("Open Keyboard settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") { NSWorkspace.shared.open(url) }
                    }.buttonStyle(.link).foregroundStyle(Theme.mark)
                }
                .font(.inter(12.5)).foregroundStyle(Theme.cream.opacity(0.75))
            }
            Text("You can also hold Space on this screen.").font(.inter(12.5)).foregroundStyle(Theme.cream.opacity(0.6))
        }
        .frame(maxWidth: 620)
    }

    private func note(_ text: String, warn: Bool) -> some View {
        Text(text).font(.inter(13.5, .medium)).multilineTextAlignment(.center)
            .foregroundStyle(warn ? Theme.mark : Theme.soft)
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
                row("Where you speak", OB.places) {
                    Text(p.wheres.map { $0 == .other && !p.otherWhere.isEmpty ? p.otherWhere : $0.label }.joined(separator: ", "))
                        .font(.inter(14.5)).foregroundColor(Theme.cream).lineLimit(2)
                }
                divider
                row("Clapp explains in", OB.language) { Text(p.feedbackLanguage.rawValue).font(.inter(14.5)).foregroundColor(Theme.cream) }
                divider
                row("Permissions", OB.permissions, button: "Fix") {
                    Text("\(state.grantedCount) of 3 allowed").font(.inter(14.5))
                        .foregroundColor(state.grantedCount == 3 ? Theme.cream : Theme.mark)
                }
                divider
                row("Shortcut", OB.tryIt, button: p.shortcutTested ? "Edit" : "Try") {
                    Text("\(p.shortcut.keys.joined(separator: " ")) · \(p.shortcutTested ? "tested" : "not tried yet")").font(.inter(14.5))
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
