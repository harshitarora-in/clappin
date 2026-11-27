import AppKit
import Carbon.HIToolbox

/// Listens for the next key press and turns it into a `CustomShortcut`.
/// Accepts: a key with ⌘/⌥/⌃ held, a function key (F1–F20), or a lone right-side modifier / fn.
@MainActor
final class ShortcutRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    /// Modifiers currently held, shown live while recording.
    @Published private(set) var heldKeys: [String] = []
    /// A short reason when the last press can't be used.
    @Published private(set) var problem: String?

    var onCapture: ((CustomShortcut) -> Void)?

    private var monitor: Any?
    private var loneModifier: UInt16?
    private var sawKeyWhileHeld = false

    func start() {
        stop()
        isRecording = true; problem = nil; heldKeys = []
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            // Swallow everything while recording so Space or Return don't also trigger buttons.
            self.handle(event)
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil; isRecording = false; heldKeys = []; loneModifier = nil; sawKeyWhileHeld = false
    }

    // MARK: Handling

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .keyDown:
            guard !event.isARepeat else { return }
            sawKeyWhileHeld = true
            handleKey(event)
        case .flagsChanged:
            handleFlags(event)
        default: break
        }
    }

    private func handleKey(_ event: NSEvent) {
        let code = event.keyCode
        if code == 53 { stop(); return }  // Esc cancels

        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let hasMain = !flags.intersection([.command, .option, .control]).isEmpty
        let isFunctionKey = Self.functionKeys[code] != nil

        guard hasMain || isFunctionKey else {
            problem = "Hold ⌘, ⌥ or ⌃ with it, or use an F key."
            return
        }
        if flags.contains(.command), [12, 13, 4, 46, 48, 49].contains(code) {  // ⌘Q W H M Tab Space
            problem = "macOS already uses that one. Try another."
            return
        }
        var mods: UInt32 = 0
        var labels: [String] = []
        if flags.contains(.control) { mods |= UInt32(controlKey); labels.append("⌃") }
        if flags.contains(.option) { mods |= UInt32(optionKey); labels.append("⌥") }
        if flags.contains(.shift) { mods |= UInt32(shiftKey); labels.append("⇧") }
        if flags.contains(.command) { mods |= UInt32(cmdKey); labels.append("⌘") }
        labels.append(Self.name(for: event))
        finish(CustomShortcut(keyCode: code, carbonModifiers: mods, keys: labels, modifierOnly: false))
    }

    private func handleFlags(_ event: NSEvent) {
        let code = event.keyCode
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift, .function])
        heldKeys = Self.symbols(for: flags)
        guard let info = ModifierKey.flags(for: code) else { return }
        let down = flags.contains(info.ns)

        if down {
            loneModifier = flags == info.ns ? code : nil
            sawKeyWhileHeld = false
            return
        }
        // Released: a lone modifier press counts only if nothing else was pressed in between.
        guard loneModifier == code, !sawKeyWhileHeld else { loneModifier = nil; return }
        loneModifier = nil
        switch code {
        case 63:
            finish(CustomShortcut(keyCode: 63, carbonModifiers: 0, keys: ["fn"], modifierOnly: true))
        case 54, 61, 62:
            let sym = code == 54 ? "⌘" : (code == 61 ? "⌥" : "⌃")
            finish(CustomShortcut(keyCode: code, carbonModifiers: 0, keys: ["Right \(sym)"], modifierOnly: true))
        case 56, 60:
            problem = "Shift is used for typing. Try another key."
        default:
            problem = "Pick the right-hand one, like Right ⌘. The left ones are used all day."
        }
    }

    private func finish(_ shortcut: CustomShortcut) {
        stop()
        onCapture?(shortcut)
    }

    // MARK: Names

    private static let functionKeys: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10",
        103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20"
    ]

    private static func name(for event: NSEvent) -> String {
        if let f = functionKeys[event.keyCode] { return f }
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Delete: return "Delete"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default: return (event.charactersIgnoringModifiers ?? "?").uppercased()
        }
    }

    private static func symbols(for flags: NSEvent.ModifierFlags) -> [String] {
        var out: [String] = []
        if flags.contains(.function) { out.append("fn") }
        if flags.contains(.control) { out.append("⌃") }
        if flags.contains(.option) { out.append("⌥") }
        if flags.contains(.shift) { out.append("⇧") }
        if flags.contains(.command) { out.append("⌘") }
        return out
    }
}
