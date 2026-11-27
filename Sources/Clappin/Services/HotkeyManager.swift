import AppKit
import Carbon.HIToolbox
import CoreGraphics

enum HotkeyStatus: Equatable {
    case off
    /// Works everywhere on the Mac.
    case global
    /// A modifier-style key (fn, Right ⌘…) was chosen but Input Monitoring isn't active yet: only works while Clappin is in front.
    case insideAppOnly
    /// Input Monitoring was granted while Clappin was running. macOS only applies it after a relaunch.
    case needsRestart
}

/// Modifier keys that can act as a hold-to-talk key on their own.
enum ModifierKey {
    /// key code -> (event flag, NSEvent flag)
    static func flags(for keyCode: UInt16) -> (cg: CGEventFlags, ns: NSEvent.ModifierFlags)? {
        switch keyCode {
        case 63: (.maskSecondaryFn, .function)
        case 54, 55: (.maskCommand, .command)
        case 58, 61: (.maskAlternate, .option)
        case 59, 62: (.maskControl, .control)
        case 56, 60: (.maskShift, .shift)
        default: nil
        }
    }
}

/// Global hold-to-talk. Two kinds of shortcut:
/// - **Key combos** (⌃⌥ Space, ⌘ K, F5…): Carbon hot keys. Need no permission and report both press and release.
/// - **A lone modifier key** (fn, Right ⌘…): a listen-only CGEventTap on `flagsChanged`. Needs Input Monitoring.
///   A local NSEvent monitor also catches it while Clappin is in front, with no permission at all.
final class HotkeyManager {
    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?
    /// Human-readable trace of the last key events seen (for the "Not working?" panel).
    var onDiagnostic: ((String) -> Void)?
    /// Called when the system-wide listener (not just the in-app one) saw the key. Proof that it works everywhere.
    var onSystemWideSeen: (() -> Void)?
    private(set) var status: HotkeyStatus = .off

    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private var localMonitor: Any?
    private var hotKeyRef: EventHotKeyRef?
    private var carbonHandler: EventHandlerRef?
    private var isDown = false

    private var watchKeyCode: UInt16 = 63
    private var watchCG: CGEventFlags = .maskSecondaryFn
    private var watchNS: NSEvent.ModifierFlags = .function
    private var watchName = "fn"
    /// Lone ⌘ ⌥ ⌃ ⇧ are held all day for normal shortcuts, so they only count as "talk" after a short hold with no other key.
    private var chordGuard = false
    private var rawDown = false
    private var chordBroken = false
    private var pending: DispatchWorkItem?
    private static let holdDelay = 0.28

    // MARK: Configure

    /// (Re)configures for the chosen shortcut. Safe to call repeatedly, e.g. after a permission changes.
    @discardableResult
    func configure(_ choice: ShortcutChoice, custom: CustomShortcut?) -> HotkeyStatus {
        teardown()
        switch choice {
        case .fn:
            status = watchModifier(keyCode: 63, name: "fn")
        case .ctrlOptSpace:
            status = registerCarbon(keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey | optionKey)) ? .global : .off
        case .custom:
            guard let custom else { status = .off; return status }
            if custom.modifierOnly {
                status = watchModifier(keyCode: custom.keyCode, name: custom.keys.joined(separator: " "))
            } else {
                status = registerCarbon(keyCode: UInt32(custom.keyCode), modifiers: custom.carbonModifiers) ? .global : .off
            }
        }
        return status
    }

    func teardown() {
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil; tapSource = nil
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        localMonitor = nil
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
        if let carbonHandler { RemoveEventHandler(carbonHandler) }
        carbonHandler = nil
        isDown = false
        rawDown = false; chordBroken = false
        pending?.cancel(); pending = nil
        status = .off
    }

    // MARK: Lone modifier keys (fn, Right ⌘…)

    private func watchModifier(keyCode: UInt16, name: String) -> HotkeyStatus {
        guard let f = ModifierKey.flags(for: keyCode) else { return .off }
        watchKeyCode = keyCode; watchCG = f.cg; watchNS = f.ns; watchName = name
        chordGuard = keyCode != 63
        installLocalMonitor()
        return installTap() ? .global : .insideAppOnly
    }

    private func installLocalMonitor() {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown { self.otherKeyPressed(); return event }
            guard event.keyCode == self.watchKeyCode else { return event }
            let down = event.modifierFlags.contains(self.watchNS)
            self.onDiagnostic?("In-app listener saw \(self.watchName) \(down ? "down" : "up")")
            self.modifier(down: down)
            return event
        }
    }

    private func installTap() -> Bool {
        let mask = CGEventMask((1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.keyDown.rawValue))
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            if let refcon {
                Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue().handleTap(type, event)
            }
            return Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        tap = port
        tapSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), tapSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    fileprivate func handleTap(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        if type == .keyDown { DispatchQueue.main.async { [weak self] in self?.otherKeyPressed() }; return }
        guard type == .flagsChanged, event.getIntegerValueField(.keyboardEventKeycode) == Int64(watchKeyCode) else { return }
        let down = event.flags.contains(watchCG)
        onDiagnostic?("System-wide listener saw \(watchName) \(down ? "down" : "up")")
        DispatchQueue.main.async { [weak self] in
            self?.onSystemWideSeen?()
            self?.modifier(down: down)
        }
    }

    /// The watched modifier went down or up. Applies the chord guard for ⌘ ⌥ ⌃ ⇧.
    private func modifier(down: Bool) {
        guard down != rawDown else { return }
        rawDown = down
        pending?.cancel(); pending = nil
        guard chordGuard else { set(down: down); return }
        if down {
            chordBroken = false
            let work = DispatchWorkItem { [weak self] in
                guard let self, self.rawDown, !self.chordBroken else { return }
                self.set(down: true)
            }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.holdDelay, execute: work)
        } else {
            set(down: false)
        }
    }

    /// Any other key while the modifier is held means it's part of a normal shortcut (⌘C…), not "talk".
    private func otherKeyPressed() {
        guard chordGuard, rawDown, !isDown else { return }
        chordBroken = true
        pending?.cancel(); pending = nil
    }

    // MARK: Carbon hot keys

    private func registerCarbon(keyCode: UInt32, modifiers: UInt32) -> Bool {
        var types = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]
        let handler: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return noErr }
            let me = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            let down = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            me.onDiagnostic?("Hot key \(down ? "down" : "up")")
            me.set(down: down)
            return noErr
        }
        guard InstallEventHandler(GetApplicationEventTarget(), handler, 2, &types,
                                  Unmanaged.passUnretained(self).toOpaque(), &carbonHandler) == noErr else { return false }
        let id = EventHotKeyID(signature: OSType(0x434C4150), id: 1) // 'CLAP'
        return RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &hotKeyRef) == noErr
    }

    // MARK: Availability

    /// Can this key combo be registered right now? Other apps can own it (ChatGPT owns ⌥ Space, for example).
    /// Temporarily releases our own registration while probing, then restores it.
    func probe(keyCode: UInt32, modifiers: UInt32, restore: () -> Void) -> Bool {
        teardown()
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x434C4151), id: 99)
        let ok = RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr
        if let ref { UnregisterEventHotKey(ref) }
        restore()
        return ok
    }

    // MARK: Shared

    fileprivate func set(down: Bool) {
        guard down != isDown else { return }
        isDown = down
        if Thread.isMainThread { down ? onPress?() : onRelease?() }
        else { DispatchQueue.main.async { [weak self] in down ? self?.onPress?() : self?.onRelease?() } }
    }
}
