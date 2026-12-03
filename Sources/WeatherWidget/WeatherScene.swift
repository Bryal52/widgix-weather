import SwiftUI
import WeatherCore

/// A drawn sky behind the weather, in the same flat anime style as the calendar backgrounds:
/// time of day (night / dawn / day / dusk, from the real sunrise and sunset) × weather
/// (clouds, rain, storm, snow, fog), with hills at the bottom.
/// `frame` moves it: widgets can't animate continuously, so the timeline has one drawing a minute
/// (frame 0, 1, 2…) and macOS cross-fades between them — snow and rain drift down, clouds float,
/// stars twinkle.
struct WeatherScene: View {
    let kind: WeatherKind
    let phase: DayPhase
    var frame: Int = 0

    var body: some View {
        Canvas { ctx, size in
            var rng = SeededRandom(seed: UInt64(kind.rawValue.hashValue & 0xFFFF) &+ UInt64(phase.rawValue.count) &* 977)
            drawSky(ctx, size)
            if phase == .night && overcast < 0.6 { drawStars(ctx, size, &rng) }
            drawLight(ctx, size)
            drawClouds(ctx, size, &rng)
            drawHills(ctx, size)
            drawWeather(ctx, size, &rng)
        }
    }

    // MARK: palette

    /// How much the weather greys the sky.
    private var overcast: Double {
        switch kind {
        case .clear, .mainlyClear: 0
        case .partlyCloudy: 0.15
        case .snow: 0.45
        case .drizzle: 0.5
        case .cloudy: 0.55
        case .fog: 0.6
        case .rain: 0.65
        case .heavyRain: 0.75
        case .thunder: 0.8
        }
    }

    private var skyColors: [Color] { skyHex.map { Color(hex: $0) } }

    /// How bright the sky is where the text sits (the upper two thirds), for picking text colour.
    static func brightness(kind: WeatherKind, phase: DayPhase) -> Double {
        let sky = WeatherScene(kind: kind, phase: phase).skyHex
        return Brightness.of(colors: Array(sky.prefix(2)))
    }

    var skyHex: [UInt32] {
        let base: [UInt32] = switch phase {
        case .night: [0x0A1330, 0x1C2A5A, 0x34407A]
        case .dawn: [0x3B4C8E, 0xC97A9E, 0xFFC28A]
        case .day: [0x2A78DA, 0x5FA6EC, 0xA9D6F7]
        case .dusk: [0x2B1A4C, 0xB4497A, 0xF4934F]
        }
        let grey: UInt32 = kind == .snow
            ? (phase == .night ? 0x3A465C : 0xB9C7D8)
            : (phase == .night ? 0x232933 : 0x6B7686)
        return base.map { mix($0, grey, overcast) }
    }

    private var cloudColors: (light: Color, shade: Color) {
        let (l, s): (UInt32, UInt32) = switch phase {
        case .night: (0x56628A, 0x262D4A)
        case .dawn: (0xFFD8DC, 0xB28AAE)
        case .day: (0xFFFFFF, 0xCFDCEB)
        case .dusk: (0xFFBE96, 0x8C4C72)
        }
        let dark = kind == .rain || kind == .heavyRain || kind == .thunder || kind == .drizzle
        let g: UInt32 = phase == .night ? 0x1E232C : 0x59616E
        return (Color(hex: dark ? mix(l, g, 0.6) : l), Color(hex: dark ? mix(s, g, 0.7) : s))
    }

    private func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func ch(_ v: UInt32, _ s: UInt32) -> Double { Double((v >> s) & 0xFF) }
        func m(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * (1 - t) + ch(b, s) * t).rounded()) << s }
        return m(16) | m(8) | m(0)
    }

    // MARK: layers

    private func drawSky(_ ctx: GraphicsContext, _ s: CGSize) {
        ctx.fill(Path(CGRect(origin: .zero, size: s)),
                 with: .linearGradient(Gradient(colors: skyColors), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
    }

    private func drawStars(_ ctx: GraphicsContext, _ s: CGSize, _ r: inout SeededRandom) {
        for i in 0..<70 {
            let d = r.next() * 1.8 + 0.6
            let rect = CGRect(x: r.next() * s.width, y: r.next() * s.height * 0.65, width: d, height: d)
            let base = 0.35 + r.next() * 0.6
            let twinkle = (i + frame) % 5 == 0 ? 0.25 : 1.0          // a few stars dim each minute
            ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(base * twinkle)))
        }
    }

    /// Sun high by day, low and big at dawn/dusk (half behind the hills), crescent moon at night.
    private func drawLight(_ ctx: GraphicsContext, _ s: CGSize) {
        guard overcast < 0.6 else { return }          // rain, storm: no sun or moon through the clouds
        let fade = 1 - overcast
        let unit = min(s.width, s.height)
        switch phase {
        case .night:
            let c = CGPoint(x: s.width * 0.82, y: s.height * 0.26), r = unit * 0.11
            glow(ctx, c, r, Color(hex: 0xC9D6FF), 0.18 * fade)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF5D8).opacity(fade)))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.55, y: c.y - r * 1.2, width: r * 2, height: r * 2)), with: .color(skyColors[0]))
        case .day:
            let c = CGPoint(x: s.width * 0.82, y: s.height * 0.24), r = unit * 0.12
            glow(ctx, c, r, Color(hex: 0xFFE9A8), 0.22 * fade)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF3C4).opacity(fade)))
        case .dawn, .dusk:
            let c = CGPoint(x: s.width * (phase == .dawn ? 0.7 : 0.8), y: s.height * 0.8), r = unit * 0.2   // right: the text is on the left
            glow(ctx, c, r, Color(hex: phase == .dawn ? 0xFFD3A0 : 0xFFA060), 0.2 * fade)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                     with: .color(Color(hex: phase == .dawn ? 0xFFE7B8 : 0xFFD08A).opacity(fade)))
        }
    }

    private func glow(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ color: Color, _ a: Double) {
        for i in stride(from: 5, through: 1, by: -1) {
            let rr = r * (1 + CGFloat(i) * 0.55)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)), with: .color(color.opacity(a)))
        }
    }

    private func drawClouds(_ ctx: GraphicsContext, _ s: CGSize, _ r: inout SeededRandom) {
        let count: Int = switch kind {
        case .clear: 0
        case .mainlyClear: 1
        case .partlyCloudy, .fog: 2
        case .snow: 3
        case .cloudy, .drizzle: 4
        case .rain, .heavyRain, .thunder: 5
        }
        let (light, shade) = cloudColors
        let unit = min(s.width, s.height)
        for i in 0..<count {
            let start = s.width * (count == 1 ? 0.3 : 0.08 + CGFloat(i) / CGFloat(max(count - 1, 1)) * 0.84) + (r.next() - 0.5) * 30
            // Float right a few points a minute, wrapping around.
            let span = s.width * 1.4
            let x = (start + CGFloat(frame) * 5 + span).truncatingRemainder(dividingBy: span) - s.width * 0.2
            // Tall pane (4×2): keep clouds in the top strip, above the big temperature.
            let y = s.height > 250 ? s.height * (0.04 + r.next() * 0.1) : s.height * (0.18 + r.next() * 0.28)
            let size = unit * (0.13 + r.next() * 0.08) * (count >= 4 ? 1.15 : 1) * (s.height > 250 ? 0.6 : 1)
            cloud(ctx, CGPoint(x: x, y: y), size, light, shade)
        }
    }

    /// Anime cumulus: puffs lit from the top, a flat shaded base.
    private func cloud(_ ctx: GraphicsContext, _ c: CGPoint, _ s: CGFloat, _ light: Color, _ shade: Color) {
        let puffs: [(CGFloat, CGFloat, CGFloat)] = [(0, 0, 1), (0.95, 0.15, 0.78), (-0.95, 0.18, 0.72), (0.45, -0.55, 0.82),
                                                     (-0.45, -0.45, 0.7), (1.65, 0.35, 0.55), (-1.6, 0.38, 0.5)]
        for (dx, dy, k) in puffs {
            let rr = s * k
            let rect = CGRect(x: c.x + dx * s - rr, y: c.y + dy * s - rr, width: rr * 2, height: rr * 2)
            ctx.fill(Path(ellipseIn: rect), with: .linearGradient(Gradient(colors: [light, shade]),
                                                                  startPoint: CGPoint(x: rect.midX, y: rect.minY),
                                                                  endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
        }
    }

    private func drawHills(_ ctx: GraphicsContext, _ s: CGSize) {
        let far: UInt32, near: UInt32
        switch phase {
        case .night: (far, near) = (0x161C3C, 0x0C1028)
        case .dawn: (far, near) = (0x5A4A7E, 0x34284F)
        case .day: (far, near) = (kind == .snow ? 0xD6E0EA : 0x4F8A64, kind == .snow ? 0xB4C2D2 : 0x356B4C)
        case .dusk: (far, near) = (0x4A2448, 0x2A1430)
        }
        for (base, amp, col, phaseShift, freq) in [(0.86, 0.06, far, 0.6, 1.3), (0.93, 0.05, near, 2.1, 1.9)] as [(CGFloat, CGFloat, UInt32, CGFloat, CGFloat)] {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: s.height))
            var x: CGFloat = 0
            while x <= s.width + 6 {
                let t = x / s.width * .pi * 2 * freq + phaseShift
                p.addLine(to: CGPoint(x: x, y: s.height * base - s.height * amp * (0.6 * sin(t) + 0.4 * sin(t * 2.3 + 1))))
                x += 6
            }
            p.addLine(to: CGPoint(x: s.width, y: s.height)); p.closeSubpath()
            ctx.fill(p, with: .color(Color(hex: mix(col, phase == .night ? 0x000000 : 0x6B7686, overcast * 0.4))))
        }
    }

    private func drawWeather(_ ctx: GraphicsContext, _ s: CGSize, _ r: inout SeededRandom) {
        switch kind {
        case .drizzle, .rain, .heavyRain, .thunder:
            let n = kind == .drizzle ? 45 : kind == .rain ? 70 : 120
            let len: CGFloat = kind == .drizzle ? 6 : 13
            let color = Color.white.opacity(kind == .drizzle ? 0.35 : 0.45)
            for _ in 0..<n {
                let fall = CGFloat(frame) * len * 1.7
                let y = (r.next() * s.height + fall).truncatingRemainder(dividingBy: s.height)
                let x = r.next() * (s.width + 40) - 20 - fall * 0.35
                var p = Path(); p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x - len * 0.35, y: y + len))
                ctx.stroke(p, with: .color(color), lineWidth: kind == .heavyRain ? 1.6 : 1.2)
            }
            if kind == .thunder && frame % 3 == 0 {          // the flash comes and goes
                var bolt = Path()
                let x0 = s.width * 0.62, y0 = s.height * 0.3
                bolt.move(to: CGPoint(x: x0, y: y0))
                for (dx, dy) in [(-14.0, 26.0), (10.0, 4.0), (-12.0, 30.0), (9.0, 3.0), (-16.0, 34.0)] {
                    bolt.addLine(to: CGPoint(x: bolt.currentPoint!.x + dx, y: bolt.currentPoint!.y + dy))
                }
                ctx.stroke(bolt, with: .color(Color(hex: 0xFFF3B0).opacity(0.5)), lineWidth: 6)
                ctx.stroke(bolt, with: .color(Color(hex: 0xFFFBE0)), lineWidth: 2.2)
            }
        case .snow:
            for i in 0..<80 {
                let d = 1.5 + r.next() * 3.5
                let fall = CGFloat(frame) * (4 + d * 1.5)          // bigger flakes fall faster
                let y = (r.next() * s.height + fall).truncatingRemainder(dividingBy: s.height)
                let x = r.next() * s.width + sin(CGFloat(frame + i) * 0.7) * 4
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)),
                         with: .color(.white.opacity(0.55 + r.next() * 0.4)))
            }
        case .fog:
            for i in 0..<4 {
                let y = s.height * (0.35 + CGFloat(i) * 0.15)
                let slide = sin(CGFloat(frame) * 0.4 + CGFloat(i)) * 14
                ctx.fill(Path(roundedRect: CGRect(x: -20 + r.next() * 40 + slide, y: y, width: s.width * (0.7 + r.next() * 0.4), height: s.height * 0.07),
                              cornerRadius: s.height * 0.035),
                         with: .color(.white.opacity(0.22)))
            }
        default: break
        }
    }
}

/// Same picture every time for the same weather (WidgetKit redraws often; it shouldn't flicker).
struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) % 10_000) / 10_000
    }
}
