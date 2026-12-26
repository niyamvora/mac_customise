// Kamkhoi's look: every app is a square pup holding up a sign, every folder has the pup sitting in it. Compiled with ../../../shared/icons.swift, which does the rest.
// All colours and patterns come from the four paintings.
import AppKit

let ink = hex(0x2A2E35), fur = hex(0xFBF3E0), coat = hex(0x424754)
let palette: [String: CGColor] = [
    "green": hex(0x4F9A80), "forest": hex(0x3D6655), "cream": hex(0xE3CD9C), "paper": fur, "yellow": hex(0xF4AC45), "red": hex(0xE1604C), "blue": hex(0x5F7BA8),   // door, park fence, tatami, fur, lamplight, blanket, awning
    "sky": hex(0x9DBBC6), "sage": hex(0xA3B585), "blush": hex(0xEBA39F), "brick": hex(0xB27B52), "grey": hex(0xB3A79A), "night": hex(0x34415F), "ink": hex(0x454A57)]   // box, floor tiles, tongue, wood, paving, jumper, coat
let emblem = "paw"                      // on folders that have no symbol of their own
let packIcon = ["yellow", "paw"]        // the Android pack's own icon
/// For the sign on the desktop, macbook/src/widgets.swift: the pup in every mood, and the paws it rests on the edge.
let extras: [String: [Drawing]] = ["pup": [Mood.awake, .asleep, .happy].map { mood in ("\(mood)", { canvas { head(mood, on: $0) } }) } + [("paws", { canvas { paw(256, 434, 0.86, on: $0); paw(768, 434, 0.86, on: $0) } })]]

// MARK: tools
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, turned deg: CGFloat = 0) -> CGPath {
    var t = CGAffineTransform(translationX: x, y: y).rotated(by: deg * .pi / 180)
    return CGPath(ellipseIn: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry), transform: &t)
}
func shape(_ points: [CGPoint]) -> CGPath { let m = CGMutablePath(); m.addLines(between: points); m.closeSubpath(); return m }
/// A smooth closed line through the points.
func soft(_ p: [CGPoint]) -> CGPath {
    let m = CGMutablePath(), n = p.count; m.move(to: p[0])
    for i in 0..<n {
        let a = p[(i + n - 1) % n], b = p[i], c = p[(i + 1) % n], d = p[(i + 2) % n]
        m.addCurve(to: c, control1: P(b.x + (c.x - a.x) / 6, b.y + (c.y - a.y) / 6), control2: P(c.x - (d.x - b.x) / 6, c.y - (d.y - b.y) / 6))
    }
    m.closeSubpath(); return m
}
func mirrored(_ p: CGPath) -> CGPath { var t = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 1024, ty: 0); return p.copy(using: &t)! }
func fill(_ p: CGPath, _ colour: CGColor, on c: CGContext) { c.setFillColor(colour); c.addPath(p); c.fillPath() }
func arc(_ a: CGPoint, _ via: CGPoint, _ b: CGPoint, _ width: CGFloat, on c: CGContext) { let m = CGMutablePath(); m.move(to: a); m.addQuadCurve(to: b, control: via); inkStroke(m, width, on: c) }
func lines(_ ys: [CGFloat], _ f: CGRect, _ width: CGFloat, _ colour: CGColor, sag: CGFloat = 0, on c: CGContext) {
    c.setStrokeColor(colour); c.setLineWidth(width); c.setLineCap(.butt)
    for y in ys { c.move(to: P(f.minX, y)); c.addCurve(to: P(f.maxX, y - sag * 0.2), control1: P(f.minX + f.width * 0.3, y + sag), control2: P(f.minX + f.width * 0.65, y + sag)) }
    c.strokePath()
}

// MARK: the pup
/// A front paw hanging over an edge at height y.
func paw(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, on c: CGContext) {
    func at(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { P(x + dx * s, y + dy * s) }
    let m = CGMutablePath(); m.move(to: at(-78, -46))
    m.addCurve(to: at(78, -46), control1: at(-40, -70), control2: at(40, -70))
    m.addCurve(to: at(104, 40), control1: at(98, -34), control2: at(106, 4))
    m.addCurve(to: at(37, 104), control1: at(104, 94), control2: at(70, 124))     // three toes
    m.addCurve(to: at(-37, 104), control1: at(20, 128), control2: at(-20, 128))
    m.addCurve(to: at(-104, 40), control1: at(-70, 124), control2: at(-104, 94))
    m.addCurve(to: at(-78, -46), control1: at(-106, 4), control2: at(-98, -34)); m.closeSubpath()
    fill(m, fur, on: c)
    c.saveGState(); c.addPath(m); c.clip(); c.setFillColor(hex(0xE8D8BC)); c.fill(CGRect(x: x - 120 * s, y: y + 84 * s, width: 240 * s, height: 60 * s)); c.restoreGState()
    inkStroke(m, 20, on: c)
    for d in [-1.0, 1.0] { arc(at(37 * d, 104), at(37 * d, 74), at(31 * d, 48), 16, on: c) }
}
/// Both, or only one.
func ears(on c: CGContext, left: Bool? = nil) {
    let ear = soft([P(268, 300), P(250, 190), P(262, 84), P(292, 52), P(336, 76), P(404, 150), P(450, 220), P(380, 330)])
    let inner = soft([P(302, 280), P(286, 200), P(292, 124), P(308, 106), P(340, 130), P(382, 190), P(396, 230), P(350, 290)])
    for flip in left.map({ [!$0] }) ?? [false, true] {
        let e = flip ? mirrored(ear) : ear
        fill(e, coat, on: c); fill(flip ? mirrored(inner) : inner, hex(0xE5AE9F), on: c); inkStroke(e, 22, on: c)
    }
}
enum Mood { case awake, asleep, happy }
/// Looking over an edge at y = 400.
func head(_ mood: Mood, on c: CGContext) {
    ears(on: c)
    let cheek = shape([P(236, 372), P(196, 384), P(228, 404), P(190, 430), P(230, 446)])
    let skull = soft([P(512, 158), P(640, 180), P(752, 268), P(800, 420), P(780, 600), P(512, 700), P(244, 600), P(224, 420), P(272, 268), P(384, 180)]).union(cheek).union(mirrored(cheek))
    let face = shape([P(512, 372), P(490, 330), P(480, 344), P(464, 300), P(452, 314), P(430, 276), P(420, 292), P(392, 272), P(384, 292), P(352, 288), P(352, 310), P(322, 320), P(332, 340),
                      P(300, 366), P(314, 380), P(280, 420), P(300, 440), P(270, 520), P(516, 800), P(516, 378)])   // the white half, with the malamute's dark peak between the brows. The halves overlap a little, or a line would show
    fill(skull, coat, on: c)
    c.saveGState(); c.addPath(skull); c.clip(); fill(face, fur, on: c); fill(mirrored(face), fur, on: c); c.restoreGState()
    inkStroke(skull, 22, on: c)
    for x in [404.0, 620.0] {
        switch mood {
        case .awake: fill(oval(x, 372, 25, 29), ink, on: c); fill(oval(x - 8, 361, 8, 10), fur, on: c)
        case .asleep: arc(P(x - 40, 362), P(x, 400), P(x + 40, 362), 18, on: c)
        case .happy: arc(P(x - 38, 388), P(x, 332), P(x + 38, 388), 18, on: c)
        }
    }
}

// MARK: apps — the pup behind a sign: ears above it, paws over its lower edge, sunlight falling across it.
func appIcon(_ color: String, _ name: String) -> CGImage {
    let base = colour(color)
    return canvas { c in
        c.saveGState(); c.translateBy(x: -78, y: 6); ears(on: c, left: true); c.restoreGState()
        c.saveGState(); c.translateBy(x: 78, y: 6); ears(on: c, left: false); c.restoreGState()
        let r = CGRect(x: 121, y: 170, width: 782, height: 722), sign = rounded(r, 176)
        c.saveGState(); c.addPath(sign); c.clip()
        c.setFillColor(base); c.fill(r)
        fill(shape([P(121, 170), P(560, 170), P(121, 634)]), CGColor(gray: 1, alpha: isLight(base) ? 0.36 : 0.13), on: c)
        c.setFillColor(ink.copy(alpha: 0.16)!); c.fill(CGRect(x: r.minX, y: r.maxY - 62, width: r.width, height: 62))
        c.restoreGState()
        glyph(name, in: CGRect(x: 307, y: 283, width: 410, height: 410), fill: isLight(base) ? ink : fur, line: isLight(base) ? 0 : 14, on: c)
        inkStroke(sign, 22, on: c)
        paw(292, 858, 1.02, on: c); paw(732, 858, 1.02, on: c)
    }
}

// MARK: folders — the pup in something from the paintings, the symbol on its name tag.
let folderStyles = ["green", "yellow", "stripes", "sky", "brick", "night", "sage", "blush", "cream"]
func folderIcon(_ style: String, _ name: String) -> CGImage {
    let looks: [String: (body: CGColor, mood: Mood)] = [
        "green": (colour("green"), .awake), "yellow": (hex(0xF4893A), .asleep), "stripes": (colour("night"), .awake), "sky": (hex(0x5C6A94), .happy), "brick": (hex(0xC08C60), .asleep),
        "night": (coat, .awake), "sage": (hex(0xF3EFD6), .asleep), "blush": (colour("blush"), .happy), "cream": (colour("cream"), .asleep)]
    guard let look = looks[style] else { fatalError("no folder style called '\(style)'") }
    return canvas { c in
        let rear = rounded(CGRect(x: 82, y: 330, width: 860, height: 520), 64).union(rounded(CGRect(x: 82, y: 246, width: 340, height: 260), 56))
        fill(rear, look.body, on: c); fill(rear, ink.copy(alpha: 0.28)!, on: c); inkStroke(rear, 22, on: c)
        c.saveGState(); c.translateBy(x: 84, y: 14); c.scaleBy(x: 0.98, y: 0.98); head(look.mood, on: c); c.restoreGState()
        let f = CGRect(x: 62, y: 430, width: 900, height: 452), front = rounded(f, 70)
        c.saveGState(); c.addPath(front); c.clip()
        c.setFillColor(look.body); c.fill(f)
        pattern(style, f, on: c)
        c.setFillColor(CGColor(gray: 1, alpha: 0.18)); c.fill(CGRect(x: f.minX, y: f.minY, width: f.width, height: 26))
        c.setFillColor(ink.copy(alpha: 0.16)!); c.fill(CGRect(x: f.minX, y: f.maxY - 52, width: f.width, height: 60))
        c.restoreGState()
        inkStroke(front, 22, on: c)
        paw(330, 434, 0.86, on: c); paw(842, 434, 0.86, on: c)
        let tag = CGPath(ellipseIn: CGRect(x: 368, y: 536, width: 288, height: 288), transform: nil), ring = CGPath(ellipseIn: CGRect(x: 478, y: 484, width: 68, height: 68), transform: nil)
        inkStroke(ring, 34, on: c); c.setStrokeColor(colour("yellow")); c.setLineWidth(12); c.addPath(ring); c.strokePath()
        fill(tag, fur, on: c); inkStroke(tag, 20, on: c)
        glyph(name, in: CGRect(x: 428, y: 596, width: 168, height: 168), fill: ink, line: 0, on: c)
    }
}
func pattern(_ style: String, _ f: CGRect, on c: CGContext) {
    func frame(_ r: CGRect, _ colour: CGColor, _ width: CGFloat) { c.setStrokeColor(colour); c.setLineWidth(width); c.stroke(r) }
    switch style {
    case "green":     // the door
        for x in [f.minX + 56, f.midX + 28] {
            let p = CGRect(x: x, y: f.minY + 66, width: f.width / 2 - 84, height: f.height - 130)
            fill(CGPath(rect: p, transform: nil), hex(0x5FA98F), on: c); frame(p, ink, 12); frame(p.insetBy(dx: 26, dy: 26), hex(0x3C7F68), 12)
        }
    case "yellow":    // the blanket
        for (dx, colour) in [(0.0, colour("red")), (230, colour("yellow")), (450, hex(0xEF8A6C)), (680, colour("yellow")), (840, colour("red"))] {
            let x = f.minX + dx
            fill(soft([P(x, f.minY - 30), P(x + 130, f.minY - 30), P(x + 60, f.minY + 130), P(x + 170, f.minY + 270), P(x + 80, f.maxY + 40), P(x - 60, f.maxY + 40), P(x + 20, f.minY + 280), P(x - 80, f.minY + 120)]), colour, on: c)
        }
    case "stripes":   // the jumper, with its knitted collar
        for y in stride(from: f.minY + 118, to: f.maxY + 40, by: 128) {
            lines([y], f, 17, hex(0xE6A08F), sag: 26, on: c); lines([y + 38], f, 20, hex(0xE8664F), sag: 26, on: c); lines([y + 57], f, 18, hex(0x4E9A78), sag: 26, on: c)
        }
        c.setFillColor(hex(0x28334C)); c.fill(CGRect(x: f.minX, y: f.minY, width: f.width, height: 74))
        c.setStrokeColor(ink); c.setLineWidth(9)
        for x in stride(from: f.minX + 24, to: f.maxX, by: 34) { c.move(to: P(x, f.minY)); c.addLine(to: P(x, f.minY + 70)) }
        c.strokePath(); lines([f.minY + 76], f, 12, ink, on: c)
    case "sky":       // the square at dusk: a string of lamps and lit windows
        arc(P(f.minX, f.minY + 56), P(f.minX + 220, f.minY + 176), P(f.midX, f.minY + 70), 10, on: c); arc(P(f.midX, f.minY + 70), P(f.maxX - 220, f.minY + 176), P(f.maxX, f.minY + 56), 10, on: c)
        for (x, y) in [(130.0, 116.0), (236, 138), (786, 138), (892, 116)] { let lamp = oval(x, f.minY + y, 22, 26); fill(lamp, hex(0xFCE9A6), on: c); inkStroke(lamp, 9, on: c) }
        for x in [104.0, 232, 714, 842] {
            let w = CGRect(x: x, y: f.minY + 236, width: 78, height: 108)
            fill(CGPath(rect: w, transform: nil), hex(0xF8C765), on: c); frame(w, ink, 10); arc(P(w.midX, w.minY), P(w.midX, w.midY), P(w.midX, w.maxY), 9, on: c)
        }
    case "brick":     // floorboards
        let dark = hex(0x6E4A30)
        lines([f.minY + 160, f.minY + 320], f, 11, dark, on: c)
        c.setStrokeColor(dark); c.setLineWidth(11)
        for (x, y) in [(260.0, 0.0), (760, 160), (300, 320)] { c.move(to: P(x, f.minY + y)); c.addLine(to: P(x, f.minY + y + 160)) }
        c.strokePath()
        for (x, y, l) in [(100.0, 96.0, 110.0), (690, 100, 200), (110, 236, 200), (806, 226, 110), (110, 372, 130), (700, 376, 190)] { lines([f.minY + y], CGRect(x: x, y: 0, width: l, height: 1), 9, hex(0xA06F47), on: c) }
    case "night":     // its own coat, white below
        var edge = [P(f.minX, f.maxY + 10), P(f.minX, f.minY + 250)], x = f.minX, up = true
        while x < f.maxX { x += 34; edge.append(P(x, f.minY + (up ? 190 : 272) + 40 * sin(x / 130))); up.toggle() }
        fill(shape(edge + [P(f.maxX, f.maxY + 10)]), fur, on: c)
    case "sage":      // the floor tiles
        let green = hex(0x7FA684)
        for row in 0..<5 {
            for k in -1..<7 {
                let x = f.minX + CGFloat(k) * 180 + (row % 2 == 0 ? 0 : 90), y = f.minY + CGFloat(row) * 124 - 20
                c.setStrokeColor(green); c.setLineWidth(19); c.setLineJoin(.round)
                c.addPath(shape([P(x - 34, y - 42), P(x + 34, y - 42), P(x + 64, y), P(x + 34, y + 42), P(x - 34, y + 42), P(x - 64, y)])); c.strokePath()
                for petal in 0..<4 { fill(oval(x + 90, y, 9, 27, turned: CGFloat(petal) * 45), green, on: c) }
            }
        }
    case "blush":     // paw prints
        for (i, p) in [P(150, 100), P(296, 318), P(730, 96), P(884, 300), P(120, 350), P(738, 372)].enumerated() {
            c.saveGState(); c.translateBy(x: p.x, y: f.minY + p.y); c.rotate(by: CGFloat(i * 23 - 40) * .pi / 180); c.scaleBy(x: 0.13, y: 0.13); c.translateBy(x: -512, y: -545)
            glyph("paw", in: CGRect(x: 112, y: 145, width: 800, height: 800), fill: hex(0xF9CFC8), line: 0, on: c); c.restoreGState()
        }
    default:          // tatami
        lines(Array(stride(from: f.minY + 14, to: f.maxY, by: 17)), f, 4, hex(0xCDB27C), on: c)
        for x in [f.minX + 92, f.maxX - 146] {
            let band = CGRect(x: x, y: f.minY - 20, width: 54, height: f.height + 40)
            fill(CGPath(rect: band, transform: nil), hex(0x7C8B5E), on: c); frame(band, ink, 10)
        }
    }
}
