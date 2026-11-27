import AppKit
import Carbon.HIToolbox
import CoreGraphics

enum HotkeyStatus: Equatable {
    case off
    /// Works everywhere on the Mac.
    case global
    /// `fn` chosen but Input Monitoring isn't active yet: only works while Clappin is the front app.
    case insideAppOnly
}

/// Global hold-to-talk. Three shortcuts:
/// - `fn`: a listen-only CGEventTap on `flagsChanged` (key code 63). Needs Input Monitoring.
///   A local NSEvent monitor also catches it while Clappin is in front, with no permission at all.
/// - `⌥ Space` / `⌃⌥ L`: Carbon hot keys. Need no permission and report both press and release.
final class HotkeyManager {
    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?
    private(set) var status: HotkeyStatus = .off
    private(set) var choice: ShortcutChoice = .fn

    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private var localMonitor: Any?
    private var hotKeyRef: EventHotKeyRef?
    private var carbonHandler: EventHandlerRef?
    private var isDown = false

    // MARK: Configure

    /// (Re)configures for the chosen shortcut. Safe to call repeatedly, e.g. after a permission changes.
    @discardableResult
    func configure(_ choice: ShortcutChoice) -> HotkeyStatus {
        teardown()
        self.choice = choice
        switch choice {
        case .fn:
            installLocalMonitor()
            status = installTap() ? .global : .insideAppOnly
        case .optionSpace:
            status = registerCarbon(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey)) ? .global : .off
        case .ctrlOptL:
            status = registerCarbon(keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(controlKey | optionKey)) ? .global : .off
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
        status = .off
    }

    // MARK: fn

    private func installLocalMonitor() {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            if event.keyCode == 63 { self?.set(down: event.modifierFlags.contains(.function)) }
            return event
        }
    }

    private func installTap() -> Bool {
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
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
        guard type == .flagsChanged, event.getIntegerValueField(.keyboardEventKeycode) == 63 else { return }
        set(down: event.flags.contains(.maskSecondaryFn))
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
            me.set(down: GetEventKind(event) == UInt32(kEventHotKeyPressed))
            return noErr
        }
        guard InstallEventHandler(GetApplicationEventTarget(), handler, 2, &types,
                                  Unmanaged.passUnretained(self).toOpaque(), &carbonHandler) == noErr else { return false }
        let id = EventHotKeyID(signature: OSType(0x434C4150), id: 1) // 'CLAP'
        return RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &hotKeyRef) == noErr
    }

    // MARK: Shared

    fileprivate func set(down: Bool) {
        guard down != isDown else { return }
        isDown = down
        if Thread.isMainThread { down ? onPress?() : onRelease?() }
        else { DispatchQueue.main.async { [weak self] in down ? self?.onPress?() : self?.onRelease?() } }
    }
}
