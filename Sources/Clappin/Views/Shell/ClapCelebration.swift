import SwiftUI
import AppKit

/// Plays the bundled crowd-clapping clip. Source: Mixkit "Small crowd clapping", trimmed to 3.4s.
@MainActor
enum ClapSound {
    private static var player: NSSound?

    static func play() {
        guard let url = Bundle.main.url(forResource: "clap", withExtension: "wav"),
              let sound = NSSound(contentsOf: url, byReference: true) else { return }
        player = sound
        sound.play()
    }
}

/// The finish-line moment: the whole window dims, a big clap pulses in the middle,
/// and claps shoot up from both bottom corners. No bounce, no confetti. Never blocks clicks.
struct ClapCelebration: View {
    /// Changes each time onboarding finishes, which triggers one celebration.
    let token: Int
    @State private var startedAt: Date?
    @Environment(\.isSnapshot) private var snapshot

    static let duration = 3.6

    var body: some View {
        ZStack {
            if let startedAt {
                TimelineView(.animation) { tl in
                    ClapScene(t: tl.date.timeIntervalSince(startedAt), duration: Self.duration)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onChange(of: token) { _, _ in start() }
    }

    private func start() {
        guard !snapshot else { return }
        let mine = Date()
        startedAt = mine
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.duration + 0.1))
            if startedAt == mine { startedAt = nil }   // a newer run keeps its own timer
        }
    }
}

/// One frame of the celebration at time `t` seconds. Pure function of time, so it is easy to preview.
struct ClapScene: View {
    let t: Double
    let duration: Double

    private struct Spark {
        let fromLeft: Bool
        let angle: Double      // radians from straight up, leaning toward the middle
        let reach: Double      // fraction of the window height it travels
        let delay: Double
        let life: Double
        let size: CGFloat
        let spin: Double       // degrees turned over its life
    }

    private static let sparks: [Spark] = {
        var rng = SeededRandom(seed: 11)
        return (0..<44).map { i in
            Spark(fromLeft: i % 2 == 0,
                  angle: rng.next(in: 0.10...0.75),
                  reach: rng.next(in: 0.55...1.0),
                  delay: Double(i / 2) * 0.06 + rng.next(in: 0...0.08),
                  life: rng.next(in: 1.5...2.1),
                  size: CGFloat(rng.next(in: 26...48)),
                  spin: rng.next(in: -50...50))
        }
    }()

    /// 0 to 1 fade in, hold, fade out.
    private var envelope: Double { max(0, min(1, min(t / 0.25, (duration - t) / 0.7))) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.deep.opacity(0.52 * envelope)
                ForEach(Array(Self.sparks.enumerated()), id: \.offset) { _, s in
                    spark(s, geo.size)
                }
                center
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    @ViewBuilder private func spark(_ s: Spark, _ size: CGSize) -> some View {
        let u = (t - s.delay) / s.life
        if u > 0 && u < 1 {
            let p = 1 - pow(1 - u, 3)                        // fast launch, soft stop
            let dir: Double = s.fromLeft ? 1 : -1
            let originX = s.fromLeft ? 44.0 : Double(size.width) - 44
            let dist = Double(size.height) * s.reach
            let x = originX + dir * sin(s.angle) * dist * p * 0.9
            let y = Double(size.height) - 20 - cos(s.angle) * dist * p + Double(size.height) * 0.10 * u * u
            let alpha = u < 0.08 ? u / 0.08 : (u > 0.6 ? max(0, 1 - (u - 0.6) / 0.4) : 1)
            Text("👏")
                .font(.system(size: s.size))
                .rotationEffect(.degrees(s.spin * u))
                .opacity(alpha)
                .position(x: x, y: y)
        }
    }

    private var center: some View {
        let beat = pow(abs(sin(t * .pi * 3.0)), 8)           // about three claps a second
        return VStack(spacing: 18) {
            Text("👏")
                .font(.system(size: 150))
                .scaleEffect(1 + 0.16 * beat)
                .rotationEffect(.degrees(sin(t * .pi * 3.0) * 6))
            Text("Your day starts now")
                .font(.sora(26, .bold)).foregroundStyle(Theme.cream)
        }
        .scaleEffect(0.8 + 0.2 * min(1, t / 0.35))
        .opacity(envelope)
    }
}

/// Same sequence every run, so the celebration always looks the same.
private struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next(in range: ClosedRange<Double>) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let unit = Double(state >> 11) / Double(1 << 53)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }
}
