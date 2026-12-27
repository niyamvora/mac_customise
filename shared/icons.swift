// Draws a theme's icons and puts them on apps and folders. Compiled together with the theme's icons/look.swift, which brings
// palette, ink, appIcon, folderStyles, folderIcon, emblem, extras and packIcon.
// usage: icons build | android | apply folders|apps <record> | revert folders|apps <record>     (run from a theme's macbook/ or android/)
import AppKit
import SwiftUI

let shared = "../../../shared/"

// MARK: drawing tools for the looks
func hex(_ h: Int) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
func isLight(_ c: CGColor) -> Bool { let p = c.components!; return p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11 > 0.58 }
func rounded(_ r: CGRect, _ radius: CGFloat) -> CGPath { RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: r).cgPath }
typealias Drawing = (name: String, draw: () -> CGImage)
func colour(_ name: String) -> CGColor { guard let c = palette[name] else { fatalError("no colour called '\(name)'") }; return c }

/// 1024pt canvas, origin top-left.
func canvas(_ draw: (CGContext) -> Void) -> CGImage {
    let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: 1024); c.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
    draw(c)
    return c.makeImage()!
}

func inkStroke(_ p: CGPath, _ w: CGFloat, on c: CGContext) {
    c.setStrokeColor(ink); c.setLineWidth(w); c.setLineJoin(.round); c.setLineCap(.round); c.addPath(p); c.strokePath()
}

let lettering: NSFont = {   // an open font, because Apple's may not be shipped in an Android pack
    let d = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: shared + "MPLUSRounded1c-Black.ttf") as CFURL) as? [NSFontDescriptor]
    return NSFont(descriptor: d!.first!, size: 100)!
}()
let wordmarks: Set = ["aliexpress", "zomato", "googlepay", "grab", "zalo", "uber", "paytm", "taobao"]   // wide and short, so they may use more of the sign
/// The glyph as a flat silhouette filling `box`, ringed by an ink line. "app:<path>" is that app's own icon instead, as it is.
func glyph(_ name: String, in box: CGRect, fill: CGColor, line: CGFloat, on c: CGContext) {
    if name.hasPrefix("app:") {
        let path = String(name.dropFirst(4))
        guard let own = ownIcon(path) else { return glyph("text:" + ((path as NSString).lastPathComponent as NSString).deletingPathExtension.prefix(2), in: box, fill: fill, line: line, on: c) }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        return own.draw(in: box.insetBy(dx: box.width * -0.16, dy: box.height * -0.16), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
    func silhouette(_ color: CGColor) -> CGImage {
        canvas { g in
            if name.hasPrefix("text:") {
                let text = String(name.dropFirst(5)), one = NSAttributedString(string: text, attributes: [.font: lettering.withSize(100)]).size().width / 100
                let s = NSAttributedString(string: text, attributes: [.font: lettering.withSize(min(box.height * 1.05, box.width * 1.32 / one)), .foregroundColor: NSColor.black])
                let z = s.size()
                s.draw(at: CGPoint(x: box.midX - z.width / 2, y: box.midY - z.height / 2))
            } else {
                let svg = shared + "glyphs/\(name).svg"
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
/// The icon an app came with, not one it got from a theme.
func ownIcon(_ app: String) -> NSImage? {
    let b = Bundle(path: app)
    for key in ["CFBundleIconFile", "CFBundleIconName"] { if let n = b?.object(forInfoDictionaryKey: key) as? String, let i = b?.image(forResource: n) { return i } }
    return hasIcon(app) ? nil : NSWorkspace.shared.icon(forFile: app)
}

// MARK: the lists
func rows(_ file: String) -> [[String]] {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fatalError("run from macbook/: \(file) not found") }
    return text.split(separator: "\n").filter { !$0.hasPrefix("#") }.map {
        let r = $0.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        precondition(r.count >= 3, "\(file): expected 'a | b | c' in: \($0)")
        return r
    }
}
let apps = rows(shared + "apps.txt"), folders = rows(shared + "folders.txt"), fm = FileManager.default
/// Always the same choice for the same name.
func pick(_ from: [String], for name: String) -> String { from[name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % from.count] }

struct Job { let target: String, draw: () -> CGImage }
func jobs(_ kind: String) -> [Job] {
    if kind == "apps" {   // every app there is: drawn as listed, or its own icon on a light sign
        let listed = Dictionary(uniqueKeysWithValues: apps.map { ($0[0], $0) })
        return ((try? fm.contentsOfDirectory(atPath: "/Applications")) ?? []).filter { $0.hasSuffix(".app") && $0 != "Themes.app" }.map { file in   // ours looks the same with every theme
            let name = String(file.dropLast(4)), r = listed[name] ?? [name, pick(["paper", "cream", "sky", "sage", "blush", "grey"], for: name), "app:/Applications/" + file]
            return Job(target: "/Applications/" + file) { appIcon(r[1], r[2]) }
        }
    }
    let known = Set(folders.map { ($0[0] as NSString).expandingTildeInPath })
    return folders.flatMap { r -> [Job] in
        let path = (r[0] as NSString).expandingTildeInPath
        guard path.hasSuffix("/*") else { return [Job(target: path) { folderIcon(r[1], r[2]) }] }
        let parent = String(path.dropLast(2))   // the others in there. Not projects under git, where the icon would turn up as a new file
        return ((try? fm.contentsOfDirectory(atPath: parent)) ?? []).map { parent + "/" + $0 }
            .filter { !($0 as NSString).lastPathComponent.hasPrefix(".") && !known.contains($0) && !fm.fileExists(atPath: $0 + "/.git") && !NSWorkspace.shared.isFilePackage(atPath: $0) }
            .map { p in Job(target: p) { folderIcon(pick(folderStyles, for: p), emblem) } }
    }
}

// MARK: commands
func hasIcon(_ path: String) -> Bool { fm.fileExists(atPath: path + "/Icon\r") }
/// Is it mine? nil = nobody can change it, because it is no real folder: links lead into the sealed system.
func mine(_ path: String) -> Bool? {
    guard let a = try? fm.attributesOfItem(atPath: path), a[.type] as? FileAttributeType == .typeDirectory, let owner = a[.ownerAccountID] as? Int else { return nil }
    return owner == Int(getuid())
}
/// Changes the icon of apps that belong to the administrator, see helper.swift. Only there once you have typed your password.
let helper = "/Library/PrivilegedHelperTools/local.mac-customise.icons", helps = fm.isExecutableFile(atPath: helper)
func may(_ path: String) -> Bool { mine(path) ?? false || mine(path) == false && helps && path.hasPrefix("/Applications/") }
/// Gives an app or a folder this icon, or takes the one off that it has.
func set(_ icon: CGImage?, on path: String) -> Bool {
    let icon = icon.map { NSImage(cgImage: $0, size: NSSize(width: 1024, height: 1024)) }
    if mine(path) == true { return NSWorkspace.shared.setIcon(icon, forFile: path) }
    var said = Data(((path as NSString).lastPathComponent + "\n").utf8)
    if let icon {   // macOS puts it on a folder of ours first, in all its sizes, and the helper only copies that
        let d = fm.temporaryDirectory.appending(path: "icon-\(getpid())"); defer { try? fm.removeItem(at: d) }
        guard (try? fm.createDirectory(at: d, withIntermediateDirectories: true)) != nil, NSWorkspace.shared.setIcon(icon, forFile: d.path), let made = try? Data(contentsOf: d.appending(path: "Icon\r/..namedfork/rsrc")), !made.isEmpty else { return false }
        said += made
    }
    let p = Process(), to = Pipe(); p.executableURL = URL(fileURLWithPath: "/usr/bin/env"); p.arguments = ["sudo", "-n", helper]; p.standardInput = to; p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return false }
    try? to.fileHandleForWriting.write(contentsOf: said); try? to.fileHandleForWriting.close()
    p.waitUntilExit(); return p.terminationStatus == 0
}
func png(_ i: CGImage) -> Data { NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])! }
func short(_ paths: [String]) -> String { paths.map { (($0 as NSString).lastPathComponent as NSString).deletingPathExtension }.sorted().joined(separator: ", ") }

@main enum Icons {
    static func main() throws {
        signal(SIGPIPE, SIG_IGN)   // sudo may end before it has read an icon
        let a = Array(CommandLine.arguments.dropFirst())
        switch a.first {
        case "build":
            func save(_ kind: String, _ list: [Drawing]) throws {
                try fm.createDirectory(atPath: "build/icons/\(kind)", withIntermediateDirectories: true)
                DispatchQueue.concurrentPerform(iterations: list.count) { n in try! png(list[n].draw()).write(to: URL(fileURLWithPath: "build/icons/\(kind)/\(list[n].name).png")) }
                print("\(kind): \(list.count) icons")
            }
            try save("folders", folders.filter { !$0[0].hasSuffix("/*") }.map { r in (r[0].replacingOccurrences(of: "/", with: "_"), { folderIcon(r[1], r[2]) }) })
            try save("apps", apps.map { r in (r[0], { appIcon(r[1], r[2]) }) })
            for (kind, list) in extras { try save(kind, list) }
        case "android":   // the same signs without the Mac's margin; drawable names come from the package
            // plus three of its own: the pack's icon, and the blank sign, light and dark, for folders and for apps missing from the list
            let list = rows("../icons/android.txt") + [["pack_icon", ""] + packIcon, ["pack_blank", "", "paper", "text: "], ["pack_blank_night", "", "night", "text: "]]
            try fm.createDirectory(atPath: "../icons/android", withIntermediateDirectories: true)
            DispatchQueue.concurrentPerform(iterations: list.count) { n in
                let r = list[n], small = CGContext(data: nil, width: 288, height: 288, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                small.interpolationQuality = .high; small.draw(appIcon(r[2], r[3]).cropping(to: CGRect(x: 96, y: 96, width: 832, height: 832))!, in: CGRect(x: 0, y: 0, width: 288, height: 288))
                try! png(small.makeImage()!).write(to: URL(fileURLWithPath: "../icons/android/\(r[0].split(separator: "/")[0].lowercased().replacingOccurrences(of: ".", with: "_")).png"))
            }
            print("android: \(list.count - 3) icons")
        case "apply" where a.count == 3:   // the record lists what carries one of our icons, a path on each line
            var ours = record(a[2]), kept: [String] = [], refused: [String] = [], done = 0
            for j in jobs(a[1]) where may(j.target) {
                if hasIcon(j.target), !ours.contains(j.target) { kept.append(j.target); continue }   // somebody chose that icon
                if set(j.draw(), on: j.target) { ours.insert(j.target); done += 1 } else { refused.append(j.target) }
            }
            try save(ours, a[2])
            print("\(a[1]): \(done) icons on" + (kept.isEmpty ? "" : ". Left alone, because they had an icon of their own: \(short(kept))") + (refused.isEmpty ? "" : ". macOS refused: \(short(refused))"))
        case "revert" where a.count == 3:
            var ours = record(a[2]), refused: [String] = []
            for p in ours where p.hasSuffix(".app") == (a[1] == "apps") {
                if !fm.fileExists(atPath: p) { ours.remove(p) } else if may(p) { if set(nil, on: p) { ours.remove(p) } else { refused.append(p) } }
            }
            try save(ours, a[2])
            print("\(a[1]): icons off" + (refused.isEmpty ? "" : ". macOS refused: \(short(refused))"))
            if !refused.isEmpty { exit(3) }
        default: print("usage: icons build | android | apply folders|apps <record> | revert folders|apps <record>"); exit(2)
        }
    }
    static func record(_ file: String) -> Set<String> { Set(((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)) }
    static func save(_ paths: Set<String>, _ file: String) throws { try (paths.sorted().joined(separator: "\n") + "\n").write(toFile: file, atomically: true, encoding: .utf8) }
}
