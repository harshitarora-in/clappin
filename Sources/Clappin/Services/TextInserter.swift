import AppKit
import ApplicationServices

/// Types text into whatever app and field has the cursor, the way a dictation tool does.
/// It puts the text on the clipboard, presses Cmd+V, then puts your old clipboard back.
/// Pressing keys for you needs the Accessibility permission.
enum TextInserter {
    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt the first time. Afterwards the user has to use System Settings.
    @discardableResult
    static func requestAccess() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        let ok = AXIsProcessTrustedWithOptions(options)
        if !ok { Permissions.openSettings("Privacy_Accessibility") }
        return ok
    }

    /// Returns true if the text was pasted. When it can't press keys, the text is left on the clipboard instead.
    @MainActor
    @discardableResult
    static func insert(_ text: String, afterPaste: () -> Void = {}) async -> Bool {
        let pasteboard = NSPasteboard.general
        let saved = snapshot(pasteboard)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        // Tells clipboard managers to ignore this temporary copy.
        pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        let ours = pasteboard.changeCount

        guard isAllowed else { afterPaste(); return false }   // text stays on the clipboard so Cmd+V still works

        await pressPaste()
        afterPaste()

        // Give the other app a moment to read the clipboard, then restore it, unless you copied something since.
        try? await Task.sleep(for: .milliseconds(1200))
        if pasteboard.changeCount == ours { restore(saved, to: pasteboard) }
        return true
    }

    /// Brings the app that was in front when you started talking back to the front, so the paste lands there
    /// even if Clappin came forward while the sentence was being cleaned.
    static func activate(_ pid: pid_t) async {
        guard pid != ProcessInfo.processInfo.processIdentifier,
              let app = NSRunningApplication(processIdentifier: pid) else { return }
        app.activate(options: [.activateIgnoringOtherApps])
        try? await Task.sleep(for: .milliseconds(180))
    }

    /// A real Command-down, V, Command-up. Setting the Command flag on V alone is ignored by many apps.
    private static func pressPaste() async {
        let source = CGEventSource(stateID: .hidSystemState)
        source?.localEventsSuppressionInterval = 0
        func key(_ code: CGKeyCode, _ down: Bool, flags: CGEventFlags = []) {
            let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
        let command: CGKeyCode = 55   // left ⌘, so it doesn't collide with a Right ⌘ shortcut
        let v: CGKeyCode = 9
        key(command, true)
        try? await Task.sleep(for: .milliseconds(25))
        key(v, true, flags: .maskCommand)
        try? await Task.sleep(for: .milliseconds(25))
        key(v, false, flags: .maskCommand)
        try? await Task.sleep(for: .milliseconds(25))
        key(command, false)
    }

    private static func snapshot(_ pasteboard: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            var copy: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types { if let data = item.data(forType: type) { copy[type] = data } }
            return copy
        }
    }

    private static func restore(_ items: [[NSPasteboard.PasteboardType: Data]], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }
        let restored: [NSPasteboardItem] = items.map { entry in
            let item = NSPasteboardItem()
            for (type, data) in entry { item.setData(data, forType: type) }
            return item
        }
        pasteboard.writeObjects(restored)
    }
}
