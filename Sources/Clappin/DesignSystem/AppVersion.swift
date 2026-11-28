import Foundation

/// Which build is running. The version comes from Info.plist, and the build stamp (yyyyMMdd.HHmm) is written
/// by `scripts/build_app.sh`, so every build shows when it was made.
enum AppVersion {
    static var short: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    /// "28 Nov 2026, 16:59", or "unstamped build" when the app wasn't built by the script.
    static var builtAt: String {
        let stamp = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let parse = DateFormatter()
        parse.dateFormat = "yyyyMMdd.HHmm"
        parse.locale = Locale(identifier: "en_US_POSIX")
        guard let date = parse.date(from: stamp) else { return "unstamped build" }
        let show = DateFormatter()
        show.dateFormat = "d MMM yyyy, HH:mm"
        show.locale = Locale(identifier: "en_US_POSIX")
        return show.string(from: date)
    }

    /// "Version 0.1.0 · built 28 Nov 2026, 16:59"
    static var label: String { "Version \(short) · built \(builtAt)" }
}
