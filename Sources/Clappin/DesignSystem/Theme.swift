import SwiftUI
import AppKit

// MARK: - Colour tokens (Stage brand, from Clappin Product Spec §2)

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum Theme {
    static let deep = Color(hex: 0x0F3B2E)       // Stage Green
    static let primary = Color(hex: 0x13865B)
    static let soft = Color(hex: 0xA8D5B5)       // mint
    static let tint = Color(hex: 0xE1F1E6)
    static let cream = Color(hex: 0xFBF4EA)      // app background
    static let side = Color(hex: 0xF4EBDD)       // sidebar
    static let panel = Color(hex: 0xFFFAF3)      // cards
    static let peach = Color(hex: 0xFDEBD3)
    static let ink = Color(hex: 0x242622)
    static let mute = Color(hex: 0x62675F)
    static let mark = Color(hex: 0xF27A1A)       // Spotlight Amber
    static let markInk = Color(hex: 0xB8520A)
    static let line = Color(hex: 0x242622, opacity: 0.10)
    static let shadow = Color(hex: 0x0F3B2E, opacity: 0.07)
}

// MARK: - Fonts (Sora for display, Inter for body). Falls back to system if not registered.

enum FontLoader {
    static func registerAll() {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        else { return }
        for url in files where url.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Font {
    static func sora(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .custom("Sora", size: size).weight(weight)
    }
    static func inter(_ size: CGFloat = 13, _ weight: Font.Weight = .regular) -> Font {
        .custom("Inter", size: size).weight(weight)
    }
}

// MARK: - Bundled images

enum Art {
    private static var cache: [String: NSImage] = [:]

    static func image(_ name: String) -> NSImage? {
        if let hit = cache[name] { return hit }
        for ext in ["png", "jpg"] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Images"),
               let img = NSImage(contentsOf: url) {
                cache[name] = img
                return img
            }
        }
        return nil
    }
}

/// A bundled image by name, e.g. `ArtImage("clapp-listening")`.
struct ArtImage: View {
    let name: String
    var body: some View {
        if let img = Art.image(name) {
            Image(nsImage: img).resizable().interpolation(.high).scaledToFit()
        } else {
            Color.clear
        }
    }
}

enum Mascot: String {
    case listening = "clapp-listening"
    case presenter = "clapp-presenter"
    case coach = "clapp-coach"
    case achiever = "clapp-achiever"
}

struct MascotView: View {
    let pose: Mascot
    var size: CGFloat = 120
    var body: some View {
        ArtImage(name: pose.rawValue).frame(width: size, height: size)
    }
}

// MARK: - Components

struct Eyebrow: View {
    let text: String
    var onDark = false
    var body: some View {
        Text(text.uppercased())
            .font(.inter(11, .bold))
            .tracking(0.9)
            .foregroundStyle(onDark ? Theme.soft : Theme.primary)
    }
}

enum PillKind { case primary, amber, outline, outlineOnDark, chip, chipOnDark }

struct PillButtonStyle: ButtonStyle {
    var kind: PillKind = .primary
    var height: CGFloat = 52
    var minWidth: CGFloat = 0
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let (fg, bg, stroke): (Color, Color, Color) = {
            switch kind {
            case .primary: return (Theme.cream, Theme.deep, .clear)
            case .amber: return (Color(hex: 0x1E2A24), Theme.mark, .clear)
            case .outline: return (Theme.deep, .clear, Theme.deep.opacity(0.25))
            case .outlineOnDark: return (Theme.cream, .clear, Theme.cream.opacity(0.4))
            case .chip: return (Theme.deep, Theme.side, .clear)
            case .chipOnDark: return (Theme.cream, Theme.cream.opacity(0.14), Theme.cream.opacity(0.2))
            }
        }()
        let small = kind == .chip || kind == .chipOnDark
        configuration.label
            .font(.sora(small ? 12.5 : 15, .semibold))
            .foregroundStyle(fg)
            .padding(.horizontal, small ? 16 : 28)
            .frame(minWidth: small ? 0 : minWidth)
            .frame(height: small ? 34 : height)
            .background(Capsule().fill(bg))
            .overlay(Capsule().strokeBorder(stroke, lineWidth: 1.2))
            .opacity(enabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static func pill(_ kind: PillKind = .primary, minWidth: CGFloat = 0) -> PillButtonStyle {
        PillButtonStyle(kind: kind, minWidth: minWidth)
    }
}

struct CardModifier: ViewModifier {
    var fill: Color = Theme.panel
    var radius: CGFloat = 24
    var padding: CGFloat = 24
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .shadow(color: Theme.shadow, radius: 16, y: 12)
    }
}

extension View {
    func card(_ fill: Color = Theme.panel, radius: CGFloat = 24, padding: CGFloat = 24) -> some View {
        modifier(CardModifier(fill: fill, radius: radius, padding: padding))
    }
}

/// Wrapping row layout for chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? 600, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (i, origin) in result.origins.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                              proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxW: CGFloat = 0
        var origins: [CGPoint] = []
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > width, x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            origins.append(CGPoint(x: x, y: y))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
            maxW = max(maxW, x - spacing)
        }
        return (CGSize(width: maxW, height: y + rowH), origins)
    }
}
