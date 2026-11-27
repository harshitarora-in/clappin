#!/usr/bin/env swift
// Slices the brand icon grid (6 columns x 4 rows) into individual transparent PNGs.
// Usage: swift scripts/slice_icons.swift <grid.png> <outDir>
import AppKit

let names = [
    "record", "playback", "feedback", "improve", "goals", "daily-plan",
    "progress", "achievements", "lessons", "practice", "quick-tip", "saved",
    "listen", "repeat", "pronunciation", "grammar", "filler-words", "pace",
    "ai-coach", "practice-ai", "role-play", "assignments", "reminders", "settings"
]
// Glyph centres measured on the 1536x1024 source (top-left origin).
let xs: [CGFloat] = [166, 411, 650, 891, 1131, 1376]
let ys: [CGFloat] = [160, 380, 612, 842]
let box: CGFloat = 176

let args = CommandLine.arguments
guard args.count == 3, let src = NSImage(contentsOfFile: args[1]),
      let cg = src.cgImage(forProposedRect: nil, context: nil, hints: nil) else { print("usage"); exit(1) }
try? FileManager.default.createDirectory(atPath: args[2], withIntermediateDirectories: true)

func process(_ crop: CGImage, bottomCut: Int = 0) -> CGImage {
    let w = crop.width, h = crop.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
    // Some labels sit too close to their glyph to separate automatically; cut them off by row.
    if bottomCut > 0 { for yy in (h - bottomCut)..<h { for x in 0..<w { for c in 0..<4 { px[(yy * w + x) * 4 + c] = 255 } } } }
    // Background = near-white/cream. Flood fill from the border, soft edge by distance.
    func bgDistance(_ i: Int) -> Int {
        let r = Int(px[i]), g = Int(px[i + 1]), b = Int(px[i + 2])
        return max(0, 250 - r) + max(0, 244 - g) + max(0, 236 - b) // 0 for pure background cream
    }
    var seen = [Bool](repeating: false, count: w * h)
    var stack: [Int] = []
    for x in 0..<w { stack.append(x); stack.append((h - 1) * w + x) }
    for y in 0..<h { stack.append(y * w); stack.append(y * w + w - 1) }
    while let p = stack.popLast() {
        if seen[p] { continue }
        seen[p] = true
        let d = bgDistance(p * 4)
        if d > 70 { continue }                       // glyph pixel: stop
        px[p * 4 + 3] = UInt8(min(255, max(0, d * 255 / 70)))
        for c in 0..<3 { px[p * 4 + c] = UInt8(Int(px[p * 4 + c]) * Int(px[p * 4 + 3]) / 255) }
        let x = p % w, y = p / w
        if x > 0 { stack.append(p - 1) }; if x < w - 1 { stack.append(p + 1) }
        if y > 0 { stack.append(p - w) }; if y < h - 1 { stack.append(p + w) }
    }
    // Drop the text label under the glyph: the last small cluster of rows (<= 34px tall) below another cluster.
    var rowInk = [Int](repeating: 0, count: h)
    for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 40 { rowInk[y] += 1 } }
    var clusters: [(start: Int, end: Int)] = []
    var y = 0
    while y < h {
        if rowInk[y] == 0 { y += 1; continue }
        var end = y, gap = 0, last = y
        while end < h && gap < 4 { if rowInk[end] > 0 { gap = 0; last = end } else { gap += 1 }; end += 1 }
        clusters.append((y, last)); y = end
    }
    guard let first = clusters.first, var lastKept = clusters.last else { return ctx.makeImage()! }
    var keep = clusters.count
    while keep > 1, clusters[keep - 1].end - clusters[keep - 1].start < 34 { keep -= 1 }
    lastKept = clusters[keep - 1]
    let best = (start: first.start, end: lastKept.end)
    for yy in 0..<h where yy < best.start || yy > best.end { for x in 0..<w { for c in 0..<4 { px[(yy * w + x) * 4 + c] = 0 } } }
    var minX = w, maxX = 0
    for yy in best.start...best.end { for x in 0..<w where px[(yy * w + x) * 4 + 3] > 40 { minX = min(minX, x); maxX = max(maxX, x) } }
    let side = max(maxX - minX + 1, best.end - best.start + 1) + 16
    let out = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let full = ctx.makeImage()!
    let glyph = full.cropping(to: CGRect(x: minX, y: best.start, width: maxX - minX + 1, height: best.end - best.start + 1))!
    out.draw(glyph, in: CGRect(x: (side - glyph.width) / 2, y: (side - glyph.height) / 2, width: glyph.width, height: glyph.height))
    return out.makeImage()!
}

for (row, y) in ys.enumerated() {
    for (col, x) in xs.enumerated() {
        let rect = CGRect(x: x - box / 2, y: y - box / 2, width: box, height: box)
        guard let crop = cg.cropping(to: rect) else { continue }
        let name = names[row * 6 + col]
        let out = process(crop, bottomCut: ["goals", "daily-plan"].contains(name) ? 62 : 0)
        let rep = NSBitmapImageRep(cgImage: out)
        try? rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(args[2])/icon-\(name).png"))
    }
}
print("sliced \(names.count) icons")
