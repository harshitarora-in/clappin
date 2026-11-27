import AVFoundation
import AppKit
import CoreGraphics
import UserNotifications

enum PermissionState { case unknown, granted, denied }

/// Real macOS permission checks.
/// Note: the global `fn` shortcut is a listen-only event tap, which macOS gates behind
/// **Input Monitoring** (not Accessibility). The onboarding copy says "Shortcut".
enum Permissions {
    static func microphone() -> PermissionState {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: .granted
        case .notDetermined: .unknown
        default: .denied
        }
    }

    static func requestMicrophone() async -> PermissionState {
        await AVCaptureDevice.requestAccess(for: .audio) ? .granted : .denied
    }

    static func shortcut() -> PermissionState {
        CGPreflightListenEventAccess() ? .granted : .unknown
    }

    /// Triggers the system prompt the first time; afterwards the user must use System Settings.
    @discardableResult
    static func requestShortcut() -> Bool {
        let ok = CGRequestListenEventAccess()
        if !ok { openSettings("Privacy_ListenEvent") }
        return ok
    }

    static func notifications() async -> PermissionState {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        switch s.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return .granted
        case .notDetermined: return .unknown
        default: return .denied
        }
    }

    static func requestNotifications() async -> PermissionState {
        let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        return ok ? .granted : .denied
    }

    static func openSettings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}
