// Kamakura's look: a shop sign for every app, a painted tram for every folder. Compiled with ../../../shared/icons.swift, which does the rest.
import AppKit

let ink = hex(0x2A2E35), cream = hex(0xF4E6BC), paper = hex(0xF8F1E3), yellow = hex(0xF0A530), red = hex(0xCF4A3C), blue = hex(0x3F62A6)
let palette: [String: CGColor] = [
    "green": hex(0x2F7D5B), "forest": hex(0x23604A), "cream": cream, "paper": paper, "yellow": yellow, "red": red, "blue": blue,
    "sky": hex(0xA9C8D8), "sage": hex(0x93AE84), "blush": hex(0xEFC4B2), "brick": hex(0xA9523F), "grey": hex(0xB4B0A8),
    "night": hex(0x28375C), "ink": hex(0x3A3F48)]

let emblem = "ph-tram"                  // on folders that have no symbol of their own
let packIcon = ["green", "ph-tram"]     // the Android pack's own icon

func diagonals(_ colors: [CGColor], width: CGFloat, in r: CGRect, on c: CGContext) {
    var x = r.minX - r.height, i = 0
    while x < r.maxX {
        c.setFillColor(colors[i % colors.count])
        c.addLines(between: [CGPoint(x: x, y: r.maxY), CGPoint(x: x + r.height, y: r.minY),
                             CGPoint(x: x + r.height + width, y: r.minY), CGPoint(x: x + width, y: r.maxY)])
        c.fillPath(); x += width; i += 1
    }
}

// MARK: apps — a shop sign: flat colour, window glare, a shaded kerb, ink line.
func appIcon(_ color: String, _ name: String) -> CGImage {
    let base = colour(color)
    return canvas { c in
        let r = CGRect(x: 111, y: 111, width: 802, height: 802), shape = rounded(r, 186)
        c.saveGState(); c.addPath(shape); c.clip()
        c.setFillColor(base); c.fill(r)
        c.setFillColor(CGColor(gray: 1, alpha: isLight(base) ? 0.38 : 0.13))
        for (x, w) in [(330.0, 210.0), (585.0, 60.0)] {   // glare, as on the barber's windows
            c.addLines(between: [CGPoint(x: x, y: 111), CGPoint(x: x + w, y: 111), CGPoint(x: x + w - 470, y: 913), CGPoint(x: x - 470, y: 913)]); c.fillPath()
        }
        c.setFillColor(ink.copy(alpha: 0.16)!); c.fill(CGRect(x: 111, y: 838, width: 802, height: 75))
        c.restoreGState()
        glyph(name, in: CGRect(x: 292, y: 270, width: 440, height: 440).offsetBy(dx: 0, dy: 6),
              fill: isLight(base) ? ink : paper, line: isLight(base) ? 0 : 15, on: c)
        inkStroke(shape, 22, on: c)
    }
}

// MARK: folders — painted like the tram, emblem on its round headboard. Yellow is the crossing gate, stripes the barber's pole.
let folderStyles = ["green", "yellow", "stripes", "sky", "brick", "night", "sage", "blush"]
func folderIcon(_ style: String, _ name: String) -> CGImage {
    let looks: [String: (body: String, band: CGColor, badge: CGColor)] = [
        "green": ("green", cream, cream), "yellow": ("yellow", yellow, paper), "stripes": ("paper", paper, paper), "sky": ("sky", paper, paper),
        "brick": ("brick", cream, cream), "night": ("night", yellow, cream), "sage": ("sage", cream, paper), "blush": ("blush", paper, paper)]
    guard let look = looks[style] else { fatalError("no folder style called '\(style)'") }
    let body = colour(look.body)
    return canvas { c in
        let back = CGMutablePath()   // rear board with tab
        back.addPath(rounded(CGRect(x: 82, y: 268, width: 860, height: 560), 64))
        let tab = rounded(CGRect(x: 82, y: 176, width: 372, height: 260), 60)
        let rear = back.union(tab)
        c.setFillColor(body); c.addPath(rear); c.fillPath()
        c.setFillColor(ink.copy(alpha: 0.28)!); c.addPath(rear); c.fillPath()
        inkStroke(rear, 22, on: c)

        let sheet = rounded(CGRect(x: 140, y: 300, width: 744, height: 300), 30)
        c.setFillColor(paper); c.addPath(sheet); c.fillPath(); inkStroke(sheet, 16, on: c)

        let f = CGRect(x: 62, y: 372, width: 900, height: 486), front = rounded(f, 70)
        c.saveGState(); c.addPath(front); c.clip()
        c.setFillColor(body); c.fill(f)
        let band = CGRect(x: f.minX, y: 560, width: f.width, height: 118)
        switch style {
        case "yellow": diagonals([yellow, ink], width: 92, in: band, on: c)
        case "stripes": diagonals([red, paper, blue, paper], width: 58, in: band, on: c)
        default:
            c.setFillColor(look.band); c.fill(band)
            c.setFillColor(style == "night" ? cream : yellow); c.fill(CGRect(x: f.minX, y: band.maxY + 26, width: f.width, height: 12))
        }
        c.setStrokeColor(ink); c.setLineWidth(12)
        for y in [band.minY, band.maxY] { c.move(to: CGPoint(x: f.minX, y: y)); c.addLine(to: CGPoint(x: f.maxX, y: y)) }
        c.strokePath()
        c.setFillColor(CGColor(gray: 1, alpha: 0.22)); c.fill(CGRect(x: f.minX, y: f.minY, width: f.width, height: 34))
        c.setFillColor(ink.copy(alpha: 0.16)!); c.fill(CGRect(x: f.minX, y: 806, width: f.width, height: 60))
        c.restoreGState()
        inkStroke(front, 22, on: c)

        let badge = CGRect(x: 512 - 150, y: 619 - 150, width: 300, height: 300)
        c.setFillColor(look.badge); c.fillEllipse(in: badge)
        inkStroke(CGPath(ellipseIn: badge, transform: nil), 20, on: c)
        glyph(name, in: badge.insetBy(dx: 62, dy: 62), fill: ink, line: 0, on: c)
    }
}

// MARK: cans, for the vending machine
let extras: [String: [Drawing]] = ["cans": apps.filter { $0.count > 3 && !$0[3].isEmpty }.map { r in (r[0], { canIcon(r[1], r[2]) }) }]
func canIcon(_ color: String, _ name: String) -> CGImage {
    let base = colour(color)
    return canvas { c in
        let can = CGMutablePath()
        can.addLines(between: [(342, 150), (682, 150), (742, 232), (742, 830), (690, 896), (334, 896), (282, 830), (282, 232)].map { CGPoint(x: $0.0, y: $0.1) }); can.closeSubpath()
        c.saveGState(); c.addPath(can); c.clip()
        c.setFillColor(base); c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
        c.setFillColor(palette["grey"]!); c.fill(CGRect(x: 0, y: 0, width: 1024, height: 226)); c.fill(CGRect(x: 0, y: 838, width: 1024, height: 90))
        c.setFillColor(CGColor(gray: 1, alpha: isLight(base) ? 0.45 : 0.18)); c.fill(CGRect(x: 320, y: 226, width: 44, height: 612))
        c.setFillColor(ink.copy(alpha: 0.15)!); c.fill(CGRect(x: 668, y: 150, width: 80, height: 760))
        c.setFillColor(isLight(base) ? ink : cream); c.fill(CGRect(x: 282, y: 772, width: 460, height: 14))
        c.setStrokeColor(ink); c.setLineWidth(16)
        for y in [228.0, 836] { c.move(to: CGPoint(x: 282, y: y)); c.addLine(to: CGPoint(x: 742, y: y)) }
        c.strokePath(); c.restoreGState()
        inkStroke(can, 24, on: c)
        let lid = CGPath(ellipseIn: CGRect(x: 350, y: 122, width: 324, height: 54), transform: nil)
        c.setFillColor(paper); c.addPath(lid); c.fillPath(); inkStroke(lid, 20, on: c)
        glyph(name, in: CGRect(x: 367, y: 352, width: 290, height: 290), fill: isLight(base) ? ink : paper, line: isLight(base) ? 0 : 13, on: c)
    }
}
