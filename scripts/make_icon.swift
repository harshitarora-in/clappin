#!/usr/bin/env swift
// Turns the designer's app icon PNG (black corners, no alpha) into a transparent
// 1024x1024 PNG by flood-filling near-black pixels connected to the image border.
// Usage: swift scripts/make_icon.swift <input.png> <output.png>
import AppKit

let args = CommandLine.arguments
guard args.count == 3, let src = NSImage(contentsOfFile: args[1]),
      let cg = src.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    print("usage: make_icon <in> <out>"); exit(1)
}
let w = cg.width, h = cg.height
var px = [UInt8](repeating: 0, count: w * h * 4)
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

func isBlack(_ i: Int) -> Bool { Int(px[i]) + Int(px[i + 1]) + Int(px[i + 2]) < 36 }

var visited = [Bool](repeating: false, count: w * h)
var stack: [Int] = []
for x in 0..<w { stack.append(x); stack.append((h - 1) * w + x) }
for y in 0..<h { stack.append(y * w); stack.append(y * w + w - 1) }
while let p = stack.popLast() {
    if visited[p] { continue }
    visited[p] = true
    if !isBlack(p * 4) { continue }
    px[p * 4 + 3] = 0; px[p * 4] = 0; px[p * 4 + 1] = 0; px[p * 4 + 2] = 0
    let x = p % w, y = p / w
    if x > 0 { stack.append(p - 1) }
    if x < w - 1 { stack.append(p + 1) }
    if y > 0 { stack.append(p - w) }
    if y < h - 1 { stack.append(p + w) }
}
// Erode the edge by 2px so no dark fringe survives, softening alpha on the rim.
var alpha = (0..<(w * h)).map { px[$0 * 4 + 3] }
for _ in 0..<2 {
    var next = alpha
    for y in 1..<(h - 1) { for x in 1..<(w - 1) {
        let i = y * w + x
        if alpha[i] == 255 && (alpha[i - 1] == 0 || alpha[i + 1] == 0 || alpha[i - w] == 0 || alpha[i + w] == 0) {
            next[i] = 120
        } else if alpha[i] == 120 && (alpha[i - 1] == 0 || alpha[i + 1] == 0 || alpha[i - w] == 0 || alpha[i + w] == 0) {
            next[i] = 0
        }
    } }
    alpha = next
}
for i in 0..<(w * h) {
    let a = alpha[i]
    px[i * 4 + 3] = a
    if a == 0 { px[i * 4] = 0; px[i * 4 + 1] = 0; px[i * 4 + 2] = 0 }
    else if a < 255 { for c in 0..<3 { px[i * 4 + c] = UInt8(Int(px[i * 4 + c]) * Int(a) / 255) } }
}
let out = ctx.makeImage()!
// Trim to content bounds with a small margin, then fit into a 1024 canvas (Apple icon grid: ~824 content).
var minX = w, minY = h, maxX = 0, maxY = 0
for y in 0..<h { for x in 0..<w where alpha[y * w + x] > 0 {
    minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
} }
let crop = out.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))!
let size = 1024
let oc = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                   space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
oc.interpolationQuality = .high
let content: CGFloat = 832
oc.draw(crop, in: CGRect(x: (CGFloat(size) - content) / 2, y: (CGFloat(size) - content) / 2, width: content, height: content))
let rep = NSBitmapImageRep(cgImage: oc.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
print("wrote \(args[2]) from crop \(maxX - minX + 1)x\(maxY - minY + 1)")
