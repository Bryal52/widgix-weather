// swift tools/make-month-backgrounds.swift Resources/MonthBackgrounds
// Draws the calendar backgrounds: 12 months × 4 times of day (night, dawn, day, dusk) = 48 pictures,
// MM-phase.jpg, in a flat anime-landscape style (no characters). Each month has its landscape
// (01 snowy pines · 02 birches · 03 tulips · 04 sakura · 05 meadow · 06 sea · 07 sunflowers · 08 field
// with Perseids at night · 09 golden field · 10 red maples · 11 misty lake · 12 snowy village); the time
// of day sets the sky, the light (sun / low sun / moon and stars) and a colour grade over the land.
import AppKit

// Drawn at 1400×1000 for clean lines, saved at 1000×714: enough for the widget at 2×, quicker to decode.
let W: CGFloat = 1400, H: CGFloat = 1000
let saveW = 1000, saveH = 714
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "MonthBackgrounds")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func c(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
var seed: UInt64 = 1
func rnd() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat((seed >> 33) % 10_000) / 10_000 }

func sky(_ hexes: [UInt32], _ locs: [CGFloat]) {
    NSGradient(colors: hexes.map { c($0) }, atLocations: locs, colorSpace: .sRGB)!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -90)
}
func fill(_ p: NSBezierPath, _ col: NSColor) { col.setFill(); p.fill() }
func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSBezierPath { NSBezierPath(ovalIn: NSRect(x: x - w / 2, y: y - h / 2, width: w, height: h)) }

func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ light: NSColor, _ shade: NSColor) {
    for (dx, dy, r) in [(0, 0, 1), (0.9, -0.1, 0.8), (-0.9, -0.15, 0.75), (0.45, 0.55, 0.85), (-0.4, 0.5, 0.7), (1.6, -0.3, 0.55), (-1.6, -0.35, 0.5)] as [(CGFloat, CGFloat, CGFloat)] {
        let rr = s * r
        NSGradient(starting: light, ending: shade)!.draw(in: NSBezierPath(ovalIn: NSRect(x: x + dx * s - rr, y: y + dy * s - rr, width: rr * 2, height: rr * 2)), angle: -90)
    }
}
func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ core: NSColor, _ halo: NSColor) {
    for i in stride(from: 6, through: 1, by: -1) { fill(oval(x, y, r * 2 * (1 + CGFloat(i) * 0.6), r * 2 * (1 + CGFloat(i) * 0.6)), halo.withAlphaComponent(0.06)) }
    fill(oval(x, y, r * 2, r * 2), core)
}
func ridge(_ base: CGFloat, _ amp: CGFloat, _ col: NSColor, _ ph: CGFloat, _ freq: CGFloat = 1.3) {
    let p = NSBezierPath(); p.move(to: .zero)
    var x: CGFloat = 0
    while x <= W { let t = x / W * .pi * 2 * freq + ph; p.line(to: NSPoint(x: x, y: base + amp * (0.6 * sin(t) + 0.4 * sin(t * 2.3 + 1)))); x += 8 }
    p.line(to: NSPoint(x: W, y: 0)); p.close(); fill(p, col)
}
func pine(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ col: NSColor, snow: Bool = false) {
    fill(NSBezierPath(rect: NSRect(x: x - h * 0.03, y: y, width: h * 0.06, height: h * 0.15)), c(0x3A2A22))
    for k in 0..<3 {
        let w = h * (0.55 - CGFloat(k) * 0.13), by = y + h * (0.12 + CGFloat(k) * 0.24)
        let p = NSBezierPath(); p.move(to: NSPoint(x: x - w / 2, y: by)); p.line(to: NSPoint(x: x + w / 2, y: by)); p.line(to: NSPoint(x: x, y: by + h * 0.42)); p.close()
        fill(p, col)
        if snow {
            let s = NSBezierPath(); s.move(to: NSPoint(x: x - w * 0.2, y: by + h * 0.28)); s.line(to: NSPoint(x: x + w * 0.2, y: by + h * 0.28)); s.line(to: NSPoint(x: x, y: by + h * 0.42)); s.close()
            fill(s, .white)
        }
    }
}
func roundTree(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, trunk: NSColor, crown: [NSColor]) {
    fill(NSBezierPath(rect: NSRect(x: x - h * 0.035, y: y, width: h * 0.07, height: h * 0.45)), trunk)
    for (i, (dx, dy, r)) in ([(0, 0.62, 0.32), (-0.2, 0.52, 0.22), (0.2, 0.5, 0.24), (0.05, 0.8, 0.22)] as [(CGFloat, CGFloat, CGFloat)]).enumerated() {
        fill(oval(x + dx * h, y + dy * h, r * 2 * h, r * 2 * h), crown[i % crown.count])
    }
}
func flakes(_ n: Int, _ col: NSColor = .white) { for _ in 0..<n { let d = 2 + rnd() * 6; fill(oval(rnd() * W, rnd() * H, d, d), col.withAlphaComponent(0.6 + rnd() * 0.4)) } }
func stars(_ n: Int, above: CGFloat) { for _ in 0..<n { let d = 1 + rnd() * 2.4; fill(oval(rnd() * W, above + rnd() * (H - above), d, d), NSColor.white.withAlphaComponent(0.4 + rnd() * 0.6)) } }
func flower(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ petal: NSColor, _ core: NSColor) {
    for k in 0..<5 { let a = CGFloat(k) * 1.2566; fill(oval(x + cos(a) * r, y + sin(a) * r, r * 1.3, r * 1.3), petal) }
    fill(oval(x, y, r, r), core)
}
func house(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ wall: NSColor, _ roof: NSColor, lit: NSColor) {
    fill(NSBezierPath(rect: NSRect(x: x, y: y, width: w, height: w * 0.7)), wall)
    let r = NSBezierPath(); r.move(to: NSPoint(x: x - w * 0.1, y: y + w * 0.7)); r.line(to: NSPoint(x: x + w * 1.1, y: y + w * 0.7)); r.line(to: NSPoint(x: x + w / 2, y: y + w * 1.1)); r.close(); fill(r, roof)
    fill(NSBezierPath(rect: NSRect(x: x + w * 0.2, y: y + w * 0.25, width: w * 0.22, height: w * 0.22)), lit)
    fill(NSBezierPath(rect: NSRect(x: x + w * 0.58, y: y + w * 0.25, width: w * 0.22, height: w * 0.22)), lit)
}
func leaf(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ a: CGFloat, _ col: NSColor) {
    let t = NSAffineTransform(); t.translateX(by: x, yBy: y); t.rotate(byRadians: a)
    let p = NSBezierPath(ovalIn: NSRect(x: -s, y: -s * 0.45, width: s * 2, height: s * 0.9)); p.transform(using: t as AffineTransform); fill(p, col)
}

func save(_ name: String, _ draw: () -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    let small = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: saveW, pixelsHigh: saveH, bitsPerSample: 8, samplesPerPixel: 4,
                                 hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: small)
    NSGraphicsContext.current?.imageInterpolation = .high
    NSImage(cgImage: rep.cgImage!, size: NSSize(width: W, height: H)).draw(in: NSRect(x: 0, y: 0, width: saveW, height: saveH))
    NSGraphicsContext.restoreGraphicsState()
    try! small.representation(using: .jpeg, properties: [.compressionFactor: 0.82])!.write(to: out.appendingPathComponent(name + ".jpg"))
    print("drew", name)
}


enum Phase: String, CaseIterable { case night, dawn, day, dusk }

/// Sky for a time of day; by day each month keeps its own sky.
func phaseSky(_ ph: Phase, day: [UInt32], overcast: Bool = false) {
    if overcast {      // grey skies stay grey: only a hint of colour at dawn and dusk
        switch ph {
        case .day: sky(day, [0, 0.6, 1])
        case .dawn: sky([0x4A4C66, 0x857A8E, 0xB39C9E], [0, 0.55, 1])
        case .dusk: sky([0x3A3346, 0x7B6070, 0xA47F72], [0, 0.55, 1])
        case .night: sky([0x12161F, 0x222A38, 0x353F50], [0, 0.6, 1])
        }
        return
    }
    switch ph {
    case .day: sky(day, [0, 0.6, 1])
    case .dawn: sky([0x3B4C8E, 0xC97A9E, 0xFFC28A], [0, 0.55, 1])
    case .dusk: sky([0x2B1A4C, 0xB4497A, 0xF4934F], [0, 0.55, 1])
    case .night: sky([0x0A1330, 0x1C2A5A, 0x34407A], [0, 0.6, 1])
    }
}

/// Sun, low sun or moon + stars, drawn before the land (so hills and trees stand in front).
func light(_ ph: Phase, overcast: Bool) {
    guard !overcast else { if ph == .night { stars(40, above: 700) }; return }
    switch ph {
    case .day: glow(1100, 820, 60, c(0xFFF3C4), c(0xFFE7A0))
    case .dawn: glow(300, 380, 90, c(0xFFE3B0), c(0xFFC890))
    case .dusk: glow(1080, 380, 110, c(0xFFD08A), c(0xFF9A5A))
    case .night:
        stars(220, above: 420)
        glow(1100, 820, 52, c(0xFFF6DC), c(0xC9D6FF))
    }
}

/// Colour grade over the land so it belongs to the sky: blue shadow at night, pink at dawn, warm at dusk.
func grade(_ ph: Phase) {
    let (col, a): (UInt32, CGFloat) = switch ph {
    case .day: (0xFFFFFF, 0)
    case .dawn: (0xFF9EB0, 0.16)
    case .dusk: (0xFF7A3A, 0.2)
    case .night: (0x0E1636, 0.55)
    }
    guard a > 0 else { return }
    fill(NSBezierPath(rect: NSRect(x: 0, y: 0, width: W, height: H)), c(col, a))
}

// ── December helpers ──────────────────────────────────────────────────────────
/// Things that shine (windows, lamps, tree lights) are drawn after the time-of-day shade, so they glow at night.
var lightsPass: [(Phase) -> Void] = []
func glowLevel(_ ph: Phase) -> CGFloat { switch ph { case .night: 1; case .dusk: 0.85; case .dawn: 0.6; case .day: 0.05 } }
func softGlow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: NSColor, _ a: CGFloat) {
    // Smooth (roughly quadratic) falloff: no visible disc edge.
    NSGradient(colors: [1, 0.62, 0.34, 0.15, 0.05, 0].map { col.withAlphaComponent(a * $0) }, atLocations: [0, 0.15, 0.35, 0.55, 0.78, 1], colorSpace: .sRGB)!
        .draw(in: oval(x, y, r * 2, r * 2), relativeCenterPosition: .zero)
}
func poly(_ pts: [NSPoint]) -> NSBezierPath { let p = NSBezierPath(); p.move(to: pts[0]); pts.dropFirst().forEach { p.line(to: $0) }; p.close(); return p }
func lerp(_ a: NSPoint, _ b: NSPoint, _ t: CGFloat) -> NSPoint { NSPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }

func mountains(_ base: CGFloat, _ peaks: [(CGFloat, CGFloat)], _ rock: NSColor, _ rockShade: NSColor, _ snow: NSColor, _ snowShade: NSColor) {
    var pts: [NSPoint] = [NSPoint(x: -40, y: base)]
    for (i, (x, h)) in peaks.enumerated() {
        pts.append(NSPoint(x: x, y: base + h))
        if i < peaks.count - 1 {
            let n = peaks[i + 1]
            pts.append(NSPoint(x: (x + n.0) / 2 + (rnd() - 0.5) * 40, y: base + min(h, n.1) * (0.25 + rnd() * 0.2)))
        }
    }
    pts.append(NSPoint(x: W + 40, y: base))
    fill(poly([NSPoint(x: -40, y: 0)] + pts + [NSPoint(x: W + 40, y: 0)]), rock)
    for i in stride(from: 1, to: pts.count - 1, by: 2) {
        let top = pts[i], l = pts[i - 1], r = pts[i + 1]
        fill(poly([top, r, NSPoint(x: top.x + (r.x - top.x) * 0.15, y: base)]), rockShade)        // shaded face
        let L = lerp(top, l, 0.4), R = lerp(top, r, 0.4)
        let z1 = lerp(R, L, 0.25), z2 = lerp(R, L, 0.5), z3 = lerp(R, L, 0.75)
        fill(poly([top, R, NSPoint(x: z1.x, y: z1.y - 22), NSPoint(x: z2.x, y: z2.y + 4), NSPoint(x: z3.x, y: z3.y - 26), L]), snow)
        fill(poly([top, R, NSPoint(x: z1.x, y: z1.y - 22), NSPoint(x: z2.x, y: z2.y + 4)]), snowShade)
    }
}

func aurora() {
    for k in 0..<3 {
        let y0 = 690 + CGFloat(k) * 70, ph = CGFloat(k) * 1.7
        let p = NSBezierPath(); p.move(to: NSPoint(x: -50, y: y0))
        for x in stride(from: -50 as CGFloat, through: W + 50, by: 25) { p.line(to: NSPoint(x: x, y: y0 + sin(x / 230 + ph) * 55)) }
        for x in stride(from: W + 50, through: -50 as CGFloat, by: -25) { p.line(to: NSPoint(x: x, y: y0 + 150 + sin(x / 230 + ph) * 55 + sin(x / 90) * 18)) }
        p.close()
        NSGradient(colors: [c(0x5CF2B5, 0.32), c(0x5CF2B5, 0.12), c(0x8A7DFF, 0)], atLocations: [0, 0.4, 1], colorSpace: .sRGB)!.draw(in: p, angle: 90)
    }
}

func snowPine(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ lit: NSColor, _ dark: NSColor, tiers: Int = 5, snow: NSColor = .white) {
    fill(NSBezierPath(rect: NSRect(x: x - h * 0.025, y: y, width: h * 0.05, height: h * 0.14)), c(0x3A2A22))
    for k in 0..<tiers {
        let t = CGFloat(k) / CGFloat(tiers)
        let w = h * 0.68 * (1 - t * 0.75), by = y + h * 0.1 + t * h * 0.66, top = by + h * (0.36 - t * 0.08)
        fill(poly([NSPoint(x: x - w / 2, y: by), NSPoint(x: x, y: by - h * 0.025), NSPoint(x: x, y: top)]), lit)
        fill(poly([NSPoint(x: x + w / 2, y: by), NSPoint(x: x, y: by - h * 0.025), NSPoint(x: x, y: top)]), dark)
        let band = NSBezierPath(); band.move(to: NSPoint(x: x - w / 2 - 2, y: by))
        band.curve(to: NSPoint(x: x + w / 2 + 2, y: by), controlPoint1: NSPoint(x: x - w * 0.2, y: by + h * 0.08), controlPoint2: NSPoint(x: x + w * 0.2, y: by + h * 0.08))
        band.close(); fill(band, snow)
        for s in 0..<4 { fill(oval(x - w * 0.36 + CGFloat(s) * w * 0.24, by + 1, w * 0.17, h * 0.028), snow) }
        if k == tiers - 1 { fill(poly([NSPoint(x: x - w * 0.12, y: top - h * 0.08), NSPoint(x: x + w * 0.12, y: top - h * 0.08), NSPoint(x: x, y: top)]), snow) }
    }
}

/// A log cottage with a snowy roof, chimney, icicles, a door with a wreath; returns its window frames.
func cottage(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, wall: UInt32, roof: UInt32) -> [NSRect] {
    let h = w * 0.62
    fill(NSBezierPath(rect: NSRect(x: x, y: y, width: w, height: h)), c(wall))
    fill(NSBezierPath(rect: NSRect(x: x + w * 0.72, y: y, width: w * 0.28, height: h)), c(0x000000, 0.16))
    for k in 1..<7 { fill(NSBezierPath(rect: NSRect(x: x, y: y + CGFloat(k) * h / 7, width: w, height: 2)), c(0x000000, 0.13)) }
    // chimney
    let cx = x + w * 0.72
    fill(NSBezierPath(rect: NSRect(x: cx, y: y + h + w * 0.1, width: w * 0.11, height: w * 0.32)), c(0x7A4B3A))
    fill(NSBezierPath(rect: NSRect(x: cx + w * 0.07, y: y + h + w * 0.1, width: w * 0.04, height: w * 0.32)), c(0x000000, 0.18))
    fill(NSBezierPath(roundedRect: NSRect(x: cx - 4, y: y + h + w * 0.4, width: w * 0.11 + 8, height: w * 0.05), xRadius: 6, yRadius: 6), .white)
    // roof, thick snow on it, drips and icicles
    let apex = NSPoint(x: x + w / 2, y: y + h + w * 0.46)
    fill(poly([NSPoint(x: x - w * 0.12, y: y + h - 6), NSPoint(x: x + w * 1.12, y: y + h - 6), apex]), c(roof))
    fill(poly([NSPoint(x: x - w * 0.14, y: y + h + 4), NSPoint(x: x + w * 1.14, y: y + h + 4), NSPoint(x: apex.x, y: apex.y + w * 0.05)]), .white)
    fill(poly([NSPoint(x: x + w / 2, y: y + h + 4), NSPoint(x: x + w * 1.14, y: y + h + 4), NSPoint(x: apex.x, y: apex.y + w * 0.05)]), c(0xD8E2F0))
    for k in 0..<9 { let px = x - w * 0.1 + CGFloat(k) * w * 0.15; fill(oval(px, y + h + 3, w * 0.12, w * 0.06), k > 4 ? c(0xD8E2F0) : .white) }
    for k in 0..<11 where k % 3 != 1 {
        let px = x - w * 0.06 + CGFloat(k) * w * 0.11, l = w * (0.04 + rnd() * 0.06)
        fill(poly([NSPoint(x: px - 3, y: y + h - 4), NSPoint(x: px + 3, y: y + h - 4), NSPoint(x: px, y: y + h - 4 - l)]), c(0xE8F2FF, 0.9))
    }
    // door with a wreath
    let door = NSRect(x: x + w * 0.42, y: y, width: w * 0.17, height: h * 0.62)
    fill(NSBezierPath(rect: door.insetBy(dx: -3, dy: 0)), c(0xF0E4D0)); fill(NSBezierPath(rect: door), c(0x5A3426))
    let wr = NSBezierPath(ovalIn: NSRect(x: door.midX - w * 0.045, y: door.maxY - w * 0.13, width: w * 0.09, height: w * 0.09)); wr.lineWidth = w * 0.022; c(0x2E7A44).setStroke(); wr.stroke()
    fill(oval(door.midX, door.maxY - w * 0.13, w * 0.035, w * 0.025), c(0xD7263D))
    // windows: frame now, light later
    var wins: [NSRect] = []
    for wx in [x + w * 0.1, x + w * 0.68] {
        let r = NSRect(x: wx, y: y + h * 0.36, width: w * 0.2, height: w * 0.22)
        fill(NSBezierPath(rect: r.insetBy(dx: -4, dy: -4)), c(0xF0E4D0))
        fill(NSBezierPath(roundedRect: NSRect(x: r.minX - 8, y: r.minY - 10, width: r.width + 16, height: 10), xRadius: 5, yRadius: 5), .white)
        wins.append(r)
    }
    return wins
}
func windowLight(_ r: NSRect) {
    lightsPass.append { ph in
        softGlow(r.midX, r.midY, r.width * 1.9, c(0xFFC765), 0.55 * glowLevel(ph))
        NSGradient(colors: [c(0xFFE9AE), c(0xFFB44A)])!.draw(in: NSBezierPath(rect: r), angle: -90)
        fill(NSBezierPath(rect: NSRect(x: r.midX - 2, y: r.minY, width: 4, height: r.height)), c(0x6B4A3A))
        fill(NSBezierPath(rect: NSRect(x: r.minX, y: r.midY - 2, width: r.width, height: 4)), c(0x6B4A3A))
    }
}
func smoke(_ x: CGFloat, _ y: CGFloat) {
    for k in 0..<7 { let t = CGFloat(k); fill(oval(x + t * 14 + sin(t) * 10, y + t * 26, 22 + t * 7, 18 + t * 6), NSColor.white.withAlphaComponent(0.4 - t * 0.05)) }
}
func stringLights(_ a: NSPoint, _ b: NSPoint, sag: CGFloat) {
    func at(_ t: CGFloat) -> NSPoint { NSPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t - sag * 4 * t * (1 - t)) }
    let wire = NSBezierPath(); wire.lineWidth = 2; wire.move(to: a)
    for k in 1...30 { wire.line(to: at(CGFloat(k) / 30)) }
    c(0x2B2B33).setStroke(); wire.stroke()
    let cols = [c(0xFF5A5A), c(0xFFD84A), c(0x6ADCFF), c(0x7CF08A), c(0xFF8AD8)]
    lightsPass.append { ph in
        for k in 1..<14 { let p = at(CGFloat(k) / 14); let col = cols[k % cols.count]
            softGlow(p.x, p.y - 6, 18, col, 0.6 * glowLevel(ph)); fill(oval(p.x, p.y - 6, 9, 12), col) }
    }
}
func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> NSBezierPath {
    poly((0..<10).map { i in let a = CGFloat(i) * .pi / 5 + .pi / 2, rr = i % 2 == 0 ? r : r * 0.45
        return NSPoint(x: x + cos(a) * rr, y: y + sin(a) * rr) })
}
func christmasTree(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat) {
    snowPine(x, y, h, c(0x2F7350), c(0x1E5238), tiers: 6)
    // gold bead garlands across the tiers
    for k in 0..<5 {
        let t = (CGFloat(k) + 0.6) / 6, yy = y + h * 0.1 + t * h * 0.66 + h * 0.05, w = h * 0.68 * (1 - t * 0.75) * 0.8
        for s in 0...12 { let u = CGFloat(s) / 12; fill(oval(x - w / 2 + w * u, yy + (u - 0.5) * h * 0.06 - 14 * 4 * u * (1 - u), 6, 6), c(0xF2C14E)) }
    }
    var balls: [(NSPoint, NSColor)] = []
    let cols = [c(0xE0344A), c(0x3C7DFF), c(0xF2C14E), c(0xF3F3F3), c(0xB04CE0)]
    for k in 0..<30 {
        let fy = 0.12 + rnd() * 0.68, half = h * 0.32 * (1 - (fy - 0.1) / 0.85)
        balls.append((NSPoint(x: x + (rnd() * 2 - 1) * half * 0.85, y: y + fy * h), cols[k % cols.count]))
    }
    let topY = y + h * 0.1 + 5.0 / 6.0 * h * 0.66 + h * (0.36 - 5.0 / 6.0 * 0.08)
    lightsPass.append { ph in
        for (p, col) in balls {
            softGlow(p.x, p.y, 16, col, 0.5 * glowLevel(ph))
            fill(oval(p.x, p.y, 15, 15), col); fill(oval(p.x - 3, p.y + 3, 5, 5), NSColor.white.withAlphaComponent(0.8))
        }
        softGlow(x, topY + 6, 90, c(0xFFE680), 0.75 * max(glowLevel(ph), 0.45))
        fill(star(x, topY + 6, 30), c(0xFFD84A)); fill(star(x, topY + 6, 16), c(0xFFF3B0))
    }
}
func fence(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat) {
    fill(NSBezierPath(rect: NSRect(x: x0, y: y + 14, width: x1 - x0, height: 6)), c(0x6B4A3A))
    fill(NSBezierPath(rect: NSRect(x: x0, y: y + 32, width: x1 - x0, height: 6)), c(0x6B4A3A))
    fill(NSBezierPath(roundedRect: NSRect(x: x0, y: y + 37, width: x1 - x0, height: 5), xRadius: 2.5, yRadius: 2.5), .white)
    for px in stride(from: x0, through: x1, by: 34) {
        fill(NSBezierPath(rect: NSRect(x: px, y: y, width: 9, height: 50)), c(0x7A5440))
        fill(oval(px + 4.5, y + 51, 15, 9), .white)
    }
}
func lampPost(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat) {
    fill(NSBezierPath(rect: NSRect(x: x - 4, y: y, width: 8, height: h)), c(0x2B2F3A))
    fill(NSBezierPath(rect: NSRect(x: x - 14, y: y + h, width: 28, height: 34)), c(0x2B2F3A))
    fill(poly([NSPoint(x: x - 20, y: y + h + 34), NSPoint(x: x + 20, y: y + h + 34), NSPoint(x: x, y: y + h + 52)]), c(0x2B2F3A))
    fill(oval(x, y + h + 50, 30, 12), .white)
    lightsPass.append { ph in
        softGlow(x, y + h + 17, 120, c(0xFFD48A), 0.7 * glowLevel(ph))
        fill(NSBezierPath(rect: NSRect(x: x - 9, y: y + h + 5, width: 18, height: 24)), c(0xFFF0C0))
    }
}
func snowman(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
    fill(oval(x + s * 0.2, y + 4, s * 2.6, s * 0.5), c(0x9FB2D0, 0.5))
    var cy = y + s
    for (i, r) in [s, s * 0.72, s * 0.5].enumerated() {
        if i > 0 { cy += r * 1.65 }
        fill(oval(x, cy, r * 2, r * 2), c(0xCFDAEA))
        fill(oval(x - r * 0.1, cy + r * 0.1, r * 1.8, r * 1.8), .white)
    }
    let head = cy, hr = s * 0.5
    fill(oval(x - hr * 0.35, head + hr * 0.15, 6, 6), c(0x222222)); fill(oval(x + hr * 0.25, head + hr * 0.15, 6, 6), c(0x222222))
    fill(poly([NSPoint(x: x, y: head + 4), NSPoint(x: x, y: head - 6), NSPoint(x: x + hr * 0.9, y: head - 4)]), c(0xF28A2E))
    let midY = y + s * 2 + s * 0.72 * 0.65
    for k in 0..<3 { fill(oval(x - 2, midY + s * 0.3 - CGFloat(k) * s * 0.28, 6, 6), c(0x222222)) }
    fill(NSBezierPath(roundedRect: NSRect(x: x - hr * 0.95, y: head - hr * 0.95, width: hr * 1.9, height: hr * 0.3), xRadius: 6, yRadius: 6), c(0xD7263D))
    fill(NSBezierPath(rect: NSRect(x: x + hr * 0.3, y: head - hr * 1.6, width: hr * 0.28, height: hr * 0.75)), c(0xD7263D))
    for side in [-1.0, 1.0] as [CGFloat] {
        let a = NSBezierPath(); a.lineWidth = 4; a.lineCapStyle = .round
        a.move(to: NSPoint(x: x + side * s * 0.6, y: midY)); a.line(to: NSPoint(x: x + side * s * 1.4, y: midY + s * 0.55))
        a.move(to: NSPoint(x: x + side * s * 1.2, y: midY + s * 0.42)); a.line(to: NSPoint(x: x + side * s * 1.35, y: midY + s * 0.75))
        c(0x5A3B2A).setStroke(); a.stroke()
    }
    fill(NSBezierPath(rect: NSRect(x: x - hr * 0.95, y: head + hr * 0.75, width: hr * 1.9, height: 6)), c(0x222222))
    fill(NSBezierPath(rect: NSRect(x: x - hr * 0.6, y: head + hr * 0.75, width: hr * 1.2, height: hr * 0.9)), c(0x222222))
    fill(NSBezierPath(rect: NSRect(x: x - hr * 0.6, y: head + hr * 0.95, width: hr * 1.2, height: 6)), c(0xD7263D))
    fill(oval(x, head + hr * 1.65, hr * 1.3, 8), .white)
}
func sparkles(_ n: Int) {
    for _ in 0..<n { let x = rnd() * W, y = rnd() * 130, r = 3 + rnd() * 5
        fill(poly([NSPoint(x: x - r, y: y), NSPoint(x: x, y: y + r * 0.25), NSPoint(x: x + r, y: y), NSPoint(x: x, y: y - r * 0.25)]), NSColor.white.withAlphaComponent(0.9))
        fill(poly([NSPoint(x: x, y: y - r), NSPoint(x: x + r * 0.25, y: y), NSPoint(x: x, y: y + r), NSPoint(x: x - r * 0.25, y: y)]), NSColor.white.withAlphaComponent(0.9)) }
}

struct Month { let day: [UInt32]; let overcast: Bool; let land: (Phase) -> Void }

let months: [Month] = [
    Month(day: [0x8FB8E6, 0xC8DDF2, 0xEEF4FA], overcast: false) { _ in      // 01 snowy pines
        seed = 101
        ridge(260, 40, c(0xDDE6F2), 0.4); ridge(170, 30, c(0xF2F6FB), 2.1)
        for (x, h) in [(160, 330), (300, 260), (1180, 360), (1300, 280), (980, 220)] as [(CGFloat, CGFloat)] { pine(x, 150, h, c(0x1C3A3A), snow: true) }
        flakes(200)
    },
    Month(day: [0x8FB4D9, 0xC9DCEF, 0xEEF3F8], overcast: false) { _ in      // 02 birches in snow
        seed = 102
        cloud(1000, 760, 80, .white, c(0xDCE6F1))
        ridge(240, 35, c(0xFFFFFF), 0.9); ridge(140, 25, c(0xE9EFF6), 2.5)
        for x in stride(from: 120 as CGFloat, to: 1380, by: 190) {
            let h = 520 + rnd() * 200
            fill(NSBezierPath(rect: NSRect(x: x, y: 140, width: 22, height: h)), c(0xF4F1EA))
            for k in 0..<7 { fill(NSBezierPath(rect: NSRect(x: x, y: 180 + CGFloat(k) * h / 8 + rnd() * 20, width: 10 + rnd() * 12, height: 6)), c(0x2B2B2B)) }
        }
        flakes(120)
    },
    Month(day: [0x4F95E0, 0x9CCBF3, 0xE5F3FF], overcast: false) { _ in      // 03 tulips
        seed = 103
        cloud(380, 760, 90, .white, c(0xD9E7F5))
        ridge(420, 50, c(0x7FC27A), 0.5); ridge(300, 40, c(0x5FAE5F), 2.0)
        for _ in 0..<260 { let y = 30 + rnd() * 270; flower(rnd() * W, y, 6 + (300 - y) / 40, [c(0xF0506A), c(0xFFB13B), c(0xF57FB0), c(0xFFFFFF)][Int(rnd() * 4) % 4], c(0xFFE38A)) }
    },
    Month(day: [0x87BEEA, 0xCFE5F7, 0xFDE6EF], overcast: false) { _ in      // 04 sakura
        seed = 104
        ridge(230, 60, c(0x8CC98A), 1.1)
        let trunk = NSBezierPath(); trunk.lineWidth = 34; trunk.lineCapStyle = .round
        trunk.move(to: NSPoint(x: 700, y: 260)); trunk.curve(to: NSPoint(x: 680, y: 620), controlPoint1: NSPoint(x: 740, y: 400), controlPoint2: NSPoint(x: 640, y: 520))
        c(0x5A3A30).setStroke(); trunk.stroke()
        for _ in 0..<70 { fill(oval(700 + (rnd() - 0.5) * 760, 640 + (rnd() - 0.5) * 300, 90 + rnd() * 90, 80 + rnd() * 70), [c(0xF9C4D6), c(0xF5AFC8), c(0xFFDCE8)][Int(rnd() * 3) % 3]) }
        for _ in 0..<120 { leaf(rnd() * W, rnd() * 500, 7, rnd() * 6, c(0xF7A8C4, 0.9)) }
    },
    Month(day: [0x2F7FDF, 0x6FB0EE, 0xBFE0FA], overcast: false) { _ in      // 05 meadow
        seed = 105
        cloud(420, 640, 140, .white, c(0xCADCF0)); cloud(1080, 760, 100, .white, c(0xD2E2F3))
        ridge(300, 45, c(0x58B24E), 0.8); ridge(180, 35, c(0x3E9A3C), 2.6)
        for _ in 0..<160 { flower(rnd() * W, rnd() * 260, 5, c(0xFFE14D), c(0xF2B705)) }
        roundTree(1230, 180, 360, trunk: c(0x5A3B2A), crown: [c(0x3F9A45), c(0x53B058), c(0x2F8239)])
    },
    Month(day: [0x1E78D8, 0x5DB1EE, 0xBDE6FB], overcast: false) { ph in     // 06 sea
        seed = 106
        cloud(320, 800, 70, .white, c(0xD3E5F5))
        fill(NSBezierPath(rect: NSRect(x: 0, y: 200, width: W, height: 260)), c(0x1F8FC7))
        for k in 0..<18 { fill(NSBezierPath(rect: NSRect(x: rnd() * W, y: 230 + CGFloat(k) * 12, width: 60 + rnd() * 140, height: 3)), NSColor.white.withAlphaComponent(0.5)) }
        ridge(190, 25, c(0xF2D9A0), 1.4)
        guard ph != .night else { return }
        for k in 0..<4 {
            let g = NSBezierPath(); g.lineWidth = 5; let x = 600 + CGFloat(k) * 90, y = 760 + CGFloat(k % 2) * 40
            g.move(to: NSPoint(x: x - 24, y: y)); g.curve(to: NSPoint(x: x, y: y - 6), controlPoint1: NSPoint(x: x - 14, y: y + 12), controlPoint2: NSPoint(x: x - 6, y: y + 8))
            g.curve(to: NSPoint(x: x + 24, y: y), controlPoint1: NSPoint(x: x + 6, y: y + 8), controlPoint2: NSPoint(x: x + 14, y: y + 12))
            c(0xFFFFFF).setStroke(); g.stroke()
        }
    },
    Month(day: [0x1A6CD6, 0x4FA3EC, 0x9FD3F8], overcast: false) { _ in      // 07 sunflowers
        seed = 107
        cloud(700, 720, 170, .white, c(0xC8DAEE))
        ridge(260, 25, c(0x4E9A3A), 0.3)
        for _ in 0..<120 {
            let y = 40 + rnd() * 230, s = 10 + (270 - y) / 9, x = rnd() * W
            fill(NSBezierPath(rect: NSRect(x: x - 2, y: y - s * 2, width: 4, height: s * 2)), c(0x3D7A2A))
            for k in 0..<10 { let a = CGFloat(k) * 0.628; fill(oval(x + cos(a) * s * 0.8, y + sin(a) * s * 0.8, s * 0.9, s * 0.9), c(0xFFC21A)) }
            fill(oval(x, y, s, s), c(0x6B3E12))
        }
    },
    Month(day: [0x3E86D8, 0x86C1EF, 0xD6ECFA], overcast: false) { ph in     // 08 field; Perseids at night
        seed = 108
        if ph == .night {
            for k in 0..<60 { fill(oval(200 + CGFloat(k) * 18 + rnd() * 40, 950 - CGFloat(k) * 9 + rnd() * 60, 60 + rnd() * 80, 30 + rnd() * 40), NSColor.white.withAlphaComponent(0.035)) }
            for k in 0..<5 {
                let s = NSBezierPath(); s.lineWidth = 3; s.lineCapStyle = .round
                let x = 300 + CGFloat(k) * 200, y = 900 - CGFloat(k % 3) * 80
                s.move(to: NSPoint(x: x, y: y)); s.line(to: NSPoint(x: x + 150, y: y - 70)); NSColor.white.withAlphaComponent(0.85).setStroke(); s.stroke()
            }
        } else {
            cloud(400, 760, 80, .white, c(0xD3E3F2)); cloud(950, 700, 60, .white, c(0xD3E3F2))
        }
        ridge(220, 35, c(0x4E8A45), 0.7); ridge(130, 25, c(0x3A6E34), 2.4)
    },
    Month(day: [0x5C8ED6, 0xA6CBEE, 0xF6E3B8], overcast: false) { _ in      // 09 golden field
        seed = 109
        ridge(330, 40, c(0xC9A646), 0.6); ridge(200, 30, c(0xB8902F), 2.3)
        roundTree(260, 200, 380, trunk: c(0x4E3424), crown: [c(0xE0B13A), c(0xC9982A), c(0x9FA83A)])
        roundTree(1250, 230, 300, trunk: c(0x4E3424), crown: [c(0xD9A12E), c(0xE8C04A), c(0xB58A22)])
    },
    Month(day: [0x5C82C4, 0xA9C4E6, 0xF4DCC0], overcast: false) { _ in      // 10 red maples
        seed = 110
        ridge(260, 40, c(0x9A6B3C), 0.9); ridge(160, 30, c(0x7A4F2A), 2.2)
        for (x, h) in [(220, 420), (520, 340), (900, 400), (1220, 360)] as [(CGFloat, CGFloat)] {
            roundTree(x, 150, h, trunk: c(0x4A2F22), crown: [c(0xD9452B), c(0xF07A2A), c(0xB8321E), c(0xF2A33A)])
        }
        for _ in 0..<140 { leaf(rnd() * W, rnd() * H, 9 + rnd() * 6, rnd() * 6, [c(0xE0502D), c(0xF39A2E), c(0xC9351E)][Int(rnd() * 3) % 3]) }
    },
    Month(day: [0x5D6B7E, 0x8F9AA8, 0xC4CBD3], overcast: true) { _ in       // 11 misty lake, rain
        seed = 111
        fill(NSBezierPath(rect: NSRect(x: 0, y: 0, width: W, height: 330)), c(0x6E7C8C))
        ridge(330, 30, c(0x4A5563), 1.2)
        for x in stride(from: 160 as CGFloat, to: 1380, by: 260) {
            let t = NSBezierPath(); t.lineWidth = 10; t.move(to: NSPoint(x: x, y: 330)); t.line(to: NSPoint(x: x, y: 640)); c(0x2E343C).setStroke(); t.stroke()
            for k in 0..<6 { let b = NSBezierPath(); b.lineWidth = 4; let y = 430 + CGFloat(k) * 35; b.move(to: NSPoint(x: x, y: y)); b.line(to: NSPoint(x: x + (k % 2 == 0 ? 70 : -70), y: y + 60)); b.stroke() }
        }
        for k in 0..<5 { fill(NSBezierPath(roundedRect: NSRect(x: -40 + rnd() * 200, y: 300 + CGFloat(k) * 70, width: 900 + rnd() * 400, height: 40), xRadius: 20, yRadius: 20), NSColor.white.withAlphaComponent(0.18)) }
        for _ in 0..<220 { let x = rnd() * W, y = rnd() * H; let r = NSBezierPath(); r.lineWidth = 1.5; r.move(to: NSPoint(x: x, y: y)); r.line(to: NSPoint(x: x - 6, y: y - 22)); NSColor.white.withAlphaComponent(0.35).setStroke(); r.stroke() }
    },
    Month(day: [0x7FA6D6, 0xBCD3EE, 0xF3E3EA], overcast: false) { ph in     // 12 snowy village at Christmas
        seed = 112
        if ph == .night { aurora() }
        // Far snowy mountains, a little mist, then the forest line.
        mountains(500, [(90, 170), (340, 280), (590, 200), (870, 320), (1130, 230), (1350, 290)], c(0x93A8C8), c(0x7C93B8), c(0xF5F8FD), c(0xD6E0EF))
        NSGradient(colors: [c(0xFFFFFF, 0), c(0xFFFFFF, 0.35)])!.draw(in: NSRect(x: 0, y: 380, width: W, height: 220), angle: -90)
        mountains(420, [(10, 130), (250, 180), (520, 120), (770, 200), (1040, 150), (1310, 190)], c(0x7189AF), c(0x5E7699), c(0xEEF3FA), c(0xC9D5E8))
        ridge(365, 14, c(0xE4EBF6), 0.8)
        for _ in 0..<80 { let h = 60 + rnd() * 80; snowPine(rnd() * W, 340 + rnd() * 34, h, c(0x35596A), c(0x284A5A), tiers: 3) }
        ridge(300, 18, c(0xDCE5F2), 2.0)
        // Back houses, the snowy yard, front houses.
        let back = [cottage(430, 262, 150, wall: 0x8A5A44, roof: 0x5A3A34), cottage(1000, 268, 140, wall: 0x7E5240, roof: 0x4E3530)]
        smoke(430 + 150 * 0.775, 262 + 150 * 1.04); smoke(1000 + 140 * 0.775, 268 + 140 * 1.04)
        ridge(240, 16, c(0xE9EFF8), 1.3)
        let front = [cottage(110, 190, 230, wall: 0x9A6248, roof: 0x6A3C34), cottage(1110, 190, 225, wall: 0x8C5A42, roof: 0x5E3830)]
        smoke(110 + 230 * 0.775, 190 + 230 * 1.04); smoke(1110 + 225 * 0.775, 190 + 225 * 1.04)
        for w in (back + front).joined() { windowLight(w) }
        // Garlands from the houses to the tree.
        stringLights(NSPoint(x: 345, y: 360), NSPoint(x: 640, y: 470), sag: 60)
        stringLights(NSPoint(x: 760, y: 470), NSPoint(x: 1105, y: 360), sag: 60)
        // The big tree in the middle.
        christmasTree(700, 150, 540)
        fence(380, 600, 175); fence(820, 1080, 175)
        lampPost(372, 150, 210); lampPost(1050, 150, 210)
        // Foreground drifts with blue shadows, a snowman, sparkles and falling snow.
        ridge(150, 16, c(0xD3DEEE), 0.4); ridge(124, 18, c(0xF8FBFF), 1.1)
        snowman(905, 92, 46)
        if ph == .day || ph == .dawn { sparkles(60) }
        for _ in 0..<16 { let d = 18 + rnd() * 34; fill(oval(rnd() * W, rnd() * H, d, d), NSColor.white.withAlphaComponent(0.1 + rnd() * 0.16)) }
        flakes(170)
    },
]

let only = ProcessInfo.processInfo.environment["ONLY"].flatMap(Int.init)   // ONLY=12 → redraw just December
for (i, m) in months.enumerated() where only == nil || only == i + 1 {
    for ph in Phase.allCases {
        save(String(format: "%02d-", i + 1) + ph.rawValue) {
            phaseSky(ph, day: m.day, overcast: m.overcast)
            seed = UInt64(900 + i)
            light(ph, overcast: m.overcast)
            m.land(ph)
            grade(ph)
            lightsPass.forEach { $0(ph) }; lightsPass = []
        }
    }
}
