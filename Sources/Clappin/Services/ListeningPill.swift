import SwiftUI
import AppKit

/// Floating "Listening" pill shown while the shortcut is held. Never steals focus.
@MainActor
final class ListeningPillController {
    private var panel: NSPanel?

    func show() {
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 220, height: 52),
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
            p.isFloatingPanel = true
            p.level = .statusBar
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.ignoresMouseEvents = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            p.contentView = NSHostingView(rootView: ListeningPillView())
            panel = p
        }
        guard let panel, let screen = NSScreen.main else { return }
        let f = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: f.midX - panel.frame.width / 2, y: f.minY + 48))
        panel.orderFrontRegardless()
    }

    func hide() { panel?.orderOut(nil) }
}

struct ListeningPillView: View {
    @State private var phase = false

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(Theme.mark).frame(width: 10, height: 10)
                .scaleEffect(phase ? 1.25 : 0.85)
            Text("Listening")
                .font(.sora(14, .semibold)).foregroundStyle(Theme.cream)
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule().fill(Theme.soft)
                        .frame(width: 3, height: phase ? CGFloat([14, 8, 18, 10, 15][i]) : CGFloat([6, 14, 8, 16, 7][i]))
                        .animation(.easeInOut(duration: 0.45).repeatForever().delay(Double(i) * 0.08), value: phase)
                }
            }
        }
        .padding(.horizontal, 22).frame(width: 220, height: 52)
        .background(Capsule().fill(Theme.deep))
        .overlay(Capsule().strokeBorder(Theme.cream.opacity(0.18), lineWidth: 1))
        .onAppear { withAnimation(.easeInOut(duration: 0.6).repeatForever()) { phase = true } }
    }
}
