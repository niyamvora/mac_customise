// Draws and applies the icon set.  usage: icons build | android | apply folders|apps | revert folders|apps   (run from macbook/ or android/)
import AppKit
import SwiftUI

func hex(_ h: Int) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
let ink = hex(0x2A2E35), cream = hex(0xF4E6BC), paper = hex(0xF8F1E3), yellow = hex(0xF0A530), red = hex(0xCF4A3C), blue = hex(0x3F62A6)
let palette: [String: CGColor] = [
    "green": hex(0x2F7D5B), "forest": hex(0x23604A), "cream": cream, "paper": paper, "yellow": yellow, "red": red, "blue": blue,
    "sky": hex(0xA9C8D8), "sage": hex(0x93AE84), "blush": hex(0xEFC4B2), "brick": hex(0xA9523F), "grey": hex(0xB4B0A8),
    "night": hex(0x28375C), "ink": hex(0x3A3F48)]

func isLight(_ c: CGColor) -> Bool { let p = c.components!; return p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11 > 0.58 }
func rounded(_ r: CGRect, _ radius: CGFloat) -> CGPath { RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: r).cgPath }

/// 1024pt canvas, origin top-left.
func canvas(_ draw: (CGContext) -> Void) -> CGImage {
    let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: 1024); c.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
    draw(c)
    return c.makeImage()!
}

let lettering: NSFont = {   // an open font, because Apple's may not be shipped in an Android pack
    let d = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: "../icons/MPLUSRounded1c-Black.ttf") as CFURL) as? [NSFontDescriptor]
    return NSFont(descriptor: d!.first!, size: 100)!
}()
let wordmarks: Set = ["aliexpress", "zomato", "googlepay", "grab", "zalo", "uber", "paytm", "taobao"]   // wide and short, so they may use more of the sign
/// The glyph as a flat silhouette filling `box`, ringed by an ink line.
func glyph(_ name: String, in box: CGRect, fill: CGColor, line: CGFloat, on c: CGContext) {
    func silhouette(_ color: CGColor) -> CGImage {
        canvas { g in
            if name.hasPrefix("text:") {
                let text = String(name.dropFirst(5)), one = NSAttributedString(string: text, attributes: [.font: lettering.withSize(100)]).size().width / 100
                let s = NSAttributedString(string: text, attributes: [.font: lettering.withSize(min(box.height * 1.05, box.width * 1.32 / one)), .foregroundColor: NSColor.black])
                let z = s.size()
                s.draw(at: CGPoint(x: box.midX - z.width / 2, y: box.midY - z.height / 2))
            } else {
                let svg = "../icons/glyphs/\(name).svg"
                guard let img = FileManager.default.fileExists(atPath: svg) ? NSImage(contentsOfFile: svg)
                    : NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                        .withSymbolConfiguration(.init(pointSize: 400, weight: .bold)) else { fatalError("no glyph called '\(name)'") }
                let k = min(box.width / img.size.width, box.height / img.size.height) * (name.hasPrefix("ph-") ? 1.18 : wordmarks.contains(name) ? 1.32 : 1)   // Phosphor draws inside a margin
                let w = img.size.width * k, h = img.size.height * k
                img.draw(in: CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h),
                         from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            }
            g.setBlendMode(.sourceIn); g.setFillColor(color); g.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
        }
    }
    func stamp(_ i: CGImage, _ dx: CGFloat, _ dy: CGFloat) {
        c.saveGState(); c.translateBy(x: dx, y: 1024 + dy); c.scaleBy(x: 1, y: -1)
        c.draw(i, in: CGRect(x: 0, y: 0, width: 1024, height: 1024)); c.restoreGState()
    }
    if line > 0 {
        let edge = silhouette(ink)
        for a in stride(from: 0.0, to: 2 * .pi, by: .pi / 20) { stamp(edge, cos(a) * line, sin(a) * line) }
    }
    stamp(silhouette(fill), 0, 0)
}

func diagonals(_ colors: [CGColor], width: CGFloat, in r: CGRect, on c: CGContext) {
    var x = r.minX - r.height, i = 0
    while x < r.maxX {
        c.setFillColor(colors[i % colors.count])
        c.addLines(between: [CGPoint(x: x, y: r.maxY), CGPoint(x: x + r.height, y: r.minY),
                             CGPoint(x: x + r.height + width, y: r.minY), CGPoint(x: x + width, y: r.maxY)])
        c.fillPath(); x += width; i += 1
    }
}

func inkStroke(_ p: CGPath, _ w: CGFloat, on c: CGContext) {
    c.setStrokeColor(ink); c.setLineWidth(w); c.setLineJoin(.round); c.setLineCap(.round); c.addPath(p); c.strokePath()
}

// MARK: apps — a shop sign: flat colour, window glare, a shaded kerb, ink line.
func appIcon(_ color: String, _ name: String) -> CGImage {
    guard let base = palette[color] else { fatalError("no colour called '\(color)'") }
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

// MARK: folders — painted like the tram, emblem on its round headboard.
func folderIcon(_ style: String, _ name: String) -> CGImage {
    let looks: [String: (body: String, band: CGColor, badge: CGColor)] = [
        "tram": ("green", cream, cream), "crossing": ("yellow", yellow, paper), "barber": ("paper", paper, paper), "sky": ("sky", paper, paper),
        "brick": ("brick", cream, cream), "night": ("night", yellow, cream), "sage": ("sage", cream, paper), "blush": ("blush", paper, paper)]
    guard let look = looks[style], let body = palette[look.body] else { fatalError("no folder style called '\(style)'") }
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
        case "crossing": diagonals([yellow, ink], width: 92, in: band, on: c)
        case "barber": diagonals([red, paper, blue, paper], width: 58, in: band, on: c)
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
func canIcon(_ color: String, _ name: String) -> CGImage {
    guard let base = palette[color] else { fatalError("no colour called '\(color)'") }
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

// MARK: config + commands
func rows(_ file: String) -> [[String]] {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fatalError("run from macbook/: \(file) not found") }
    return text.split(separator: "\n").filter { !$0.hasPrefix("#") }.map {
        let r = $0.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        precondition(r.count >= 3, "\(file): expected 'a | b | c' in: \($0)")
        return r
    }
}
/// Mine to change: exists, is not a link into the sealed system, and under sudo only what the normal run could not reach.
func reachable(_ path: String) -> Bool {
    guard let a = try? FileManager.default.attributesOfItem(atPath: path), a[.type] as? FileAttributeType == .typeDirectory else { return false }
    return getuid() != 0 || a[.ownerAccountID] as? Int == 0
}
struct Job { let target: String, png: String, draw: () -> CGImage }
func jobs(_ kind: String) -> [Job] {
    if kind == "cans" { return rows("../icons/mac.txt").filter { $0.count > 3 && !$0[3].isEmpty }.map { r in Job(target: "", png: "build/icons/cans/\(r[0]).png") { canIcon(r[1], r[2]) } } }
    return kind == "folders"
        ? rows("folders.txt").map { r in Job(target: (r[0] as NSString).expandingTildeInPath, png: "build/icons/folders/\(r[0].replacingOccurrences(of: "/", with: "_")).png") { folderIcon(r[1], r[2]) } }
        : rows("../icons/mac.txt").map { r in Job(target: "/Applications/\(r[0]).app", png: "../icons/mac/\(r[0]).png") { appIcon(r[1], r[2]) } }
}

let a = CommandLine.arguments
func png(_ i: CGImage) -> Data { NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])! }
switch a.dropFirst().first {
case "android":   // the same signs without the Mac's margin; drawable names come from the package
    // plus two of its own: the pack's icon, and the blank sign that apps missing from the list are placed on
    let list = rows("../icons/android.txt") + [["pack_icon", "", "green", "ph-tram"], ["pack_blank", "", "paper", "text: "]]; _ = lettering
    try! FileManager.default.createDirectory(atPath: "../icons/android", withIntermediateDirectories: true)
    DispatchQueue.concurrentPerform(iterations: list.count) { n in
        let r = list[n], small = CGContext(data: nil, width: 288, height: 288, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        small.interpolationQuality = .high; small.draw(appIcon(r[2], r[3]).cropping(to: CGRect(x: 96, y: 96, width: 832, height: 832))!, in: CGRect(x: 0, y: 0, width: 288, height: 288))
        try! png(small.makeImage()!).write(to: URL(fileURLWithPath: "../icons/android/\(r[0].split(separator: "/")[0].lowercased().replacingOccurrences(of: ".", with: "_")).png"))
    }
    print("android: \(list.count - 2) icons")
case "build":
    for kind in ["folders", "apps", "cans"] {
        try! FileManager.default.createDirectory(atPath: kind == "apps" ? "../icons/mac" : "build/icons/\(kind)", withIntermediateDirectories: true)
        for j in jobs(kind) { try! png(j.draw()).write(to: URL(fileURLWithPath: j.png)) }
        print("\(kind): \(jobs(kind).count) icons")
    }
    for j in jobs("folders") where j.target.hasPrefix("/") && !FileManager.default.fileExists(atPath: j.target) { print("warning: folders.txt lists a folder that does not exist: \(j.target)") }
case "apply" where a.count > 2, "revert" where a.count > 2:
    var skipped: [String] = []
    for j in jobs(a[2]) where reachable(j.target) {
        let ok = NSWorkspace.shared.setIcon(a[1] == "apply" ? NSImage(contentsOfFile: j.png) : nil, forFile: j.target)
        if !ok { skipped.append((j.target as NSString).lastPathComponent) }
    }
    print("\(a[1]) \(a[2]): " + (skipped.isEmpty ? "all done" : "done; \(skipped.count) belong to the system administrator, run this with sudo to change them: \(skipped.joined(separator: ", "))"))
default: print("usage: icons build | android | apply folders|apps | revert folders|apps"); exit(2)
}
