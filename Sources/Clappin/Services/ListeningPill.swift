import SwiftUI
import AppKit

/// What the pill is doing: following your voice while the shortcut is held, then showing it is working until the text lands.
final class PillModel: ObservableObject {
    @Published var working = false
}

/// Floating pill shown while the shortcut is held and until the text has been typed. Never steals focus.
@MainActor
final class ListeningPillController {
    private var panel: NSPanel?
    private let speech: SpeechService
    private let model = PillModel()

    init(speech: SpeechService) { self.speech = speech }

    var isVisible: Bool { panel?.isVisible == true }

    func show() {
        ensurePanel()
        model.working = false
        panel?.setContentSize(NSSize(width: 240, height: 56))
        panel?.contentView = NSHostingView(rootView: ListeningPillView(speech: speech, model: model))
        place(width: 240)
    }

    /// The shortcut was released. Keep the pill up, with a working cue, until `hide()` is called after the paste.
    func showWorking() {
        guard isVisible else { return }
        model.working = true
    }

    private func ensurePanel() {
        guard panel == nil else { return }
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 240, height: 56),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .statusBar
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel = p
    }

    private func place(width: CGFloat) {
        guard let panel, let screen = NSScreen.main else { return }
        let f = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: f.midX - width / 2, y: f.minY + 48))
        panel.orderFrontRegardless()
    }

    func hide() { panel?.orderOut(nil) }
}
struct ListeningPillView: View {
    @ObservedObject var speech: SpeechService
    @ObservedObject var model: PillModel

    var body: some View {
        Group {
            if model.working { WorkingDots() } else { ThreadWave(level: speech.level) }
        }
            .frame(width: 84, height: 22)
            .padding(.horizontal, 26).frame(height: 40)
            .background(Capsule().fill(Theme.deep))
            .frame(width: 240, height: 56)
    }
}

/// Three dots that pulse in turn while Clappin hears, cleans and types the sentence.
private struct WorkingDots: View {
    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 9) {
                ForEach(0..<3, id: \.self) { i in
                    let pulse = 0.5 + 0.5 * sin(t * 6 - Double(i) * 0.9)
                    Circle()
                        .fill(Theme.mark)
                        .frame(width: 7, height: 7)
                        .scaleEffect(0.7 + 0.4 * pulse)
                        .opacity(0.35 + 0.65 * pulse)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// One thin, smooth line that swells in the middle and tapers at both ends. Its height follows your voice:
/// nearly flat in silence, taller the louder you speak.
private struct ThreadWave: View {
    let level: Double

    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let steps = 60
                let mid = size.height / 2
                var path = Path()
                for i in 0...steps {
                    let u = Double(i) / Double(steps)
                    let x = size.width * CGFloat(u)
                    let envelope = sin(u * .pi)
                    let wiggle = sin(u * 8 + t * 5.5) * 0.65 + sin(u * 3.2 - t * 3.1) * 0.35
                    let strength = 0.05 + 0.95 * pow(level, 0.8)       // 0.05 keeps a faint line while you are quiet
                    let y = mid + CGFloat(wiggle * envelope * strength) * size.height * 0.46
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(path, with: .color(Theme.mark), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
