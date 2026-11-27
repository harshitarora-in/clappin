// Extracts real app icons to Resources/Images/app-<name>.png so onboarding shows the correct brand logos.
// Usage: swift scripts/extract_app_icons.swift
import AppKit

let apps: [(String, String)] = [
    ("chatgpt", "/Applications/ChatGPT.app"), ("claude", "/Applications/Claude.app"),
    ("slack", "/Applications/Slack.app"), ("zoom", "/Applications/zoom.us.app"),
    ("mail", "/System/Applications/Mail.app"), ("notes", "/System/Applications/Notes.app"),
    ("cursor", "/Applications/Cursor.app"), ("chrome", "/Applications/Google Chrome.app"),
    ("messages", "/System/Applications/Messages.app"), ("vscode", "/Applications/Visual Studio Code.app"),
    ("facetime", "/System/Applications/FaceTime.app"), ("safari", "/Applications/Safari.app"), ("obsidian", "/Applications/Obsidian.app"),
    ("calendar", "/System/Applications/Calendar.app"), ("gmail", "\(NSHomeDirectory())/Applications/Chrome Apps.localized/Gmail.app")
]
let px = 512
for (name, path) in apps {
    guard FileManager.default.fileExists(atPath: path) else { print("missing \(name)"); continue }
    let icon = NSWorkspace.shared.icon(forFile: path)
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    icon.draw(in: NSRect(x: 0, y: 0, width: px, height: px), from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "Resources/Images/app-\(name).png"))
    print("ok \(name)")
}
