// Builds one time-of-day HEIC from the four paintings.  usage: wallpaper <picDir> <out.heic>
// Sets a wallpaper and confirms macOS took it.           usage: wallpaper set <file>
import AppKit
import ImageIO

let args = CommandLine.arguments
guard args.count == 3 else { print("usage: wallpaper <picDir> <out.heic> | wallpaper set <file>"); exit(2) }
if args[1] == "set" {   // System Events' "set picture" reports success but does nothing on macOS 26
    let file = URL(fileURLWithPath: args[2]), ws = NSWorkspace.shared
    // macOS keeps a wallpaper for every screen and changes only the one in front, so behind a full-screen app wait for the desktop.
    NSApplication.shared.setActivationPolicy(.accessory)
    let desk = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false), end = Date() + 60
    desk.collectionBehavior = [.stationary, .fullScreenNone]; desk.alphaValue = 0; desk.orderFront(nil); RunLoop.main.run(until: Date() + 0.3)
    if !desk.isOnActiveSpace { print("A full-screen app is in front. Swipe to your desktop within a minute and its wallpaper changes.") }
    while !desk.isOnActiveSpace { guard Date() < end else { exit(1) }; RunLoop.main.run(until: Date() + 0.3) }
    for s in NSScreen.screens { try ws.setDesktopImageURL(file, for: s, options: [:]) }
    RunLoop.main.run(until: Date() + 1.5)
    exit(NSScreen.screens.allSatisfy { ws.desktopImageURL(for: $0)?.path == file.path } ? 0 : 1)
}
let names = ["night", "morning", "general", "evening", "tram"]
// The evening track is empty until the tram alarm calls the tram. To keep the tram in it, put "evening" in place of "evening_empty".
let files = ["night", "morning", "general", "evening_empty", "evening"]
// Crop to the MacBook's 3024x1964 shape. x=150 keeps the left utility pole whole.
let crop = CGRect(x: 150, y: 0, width: 2328, height: 1512)
let W = 3024, H = 1964

let art: [CGImage] = files.map { n in
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(args[1])/\(n).png") as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!.cropping(to: crop)!
}

// (minute of day the picture has fully arrived, painting). Keep in step with phases in widgets.swift.
let stops = [(6 * 60, 1), (11 * 60, 2), (17 * 60 + 15, 3), (19 * 60 + 30, 0)]

func frame(_ from: Int, _ to: Int, _ mix: CGFloat) -> CGImage {
    let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high
    let r = CGRect(x: 0, y: 0, width: W, height: H)
    c.draw(art[from], in: r)
    c.setAlpha(mix)
    c.draw(art[to], in: r)
    return c.makeImage()!
}

var images: [CGImage] = [], times: [[String: Any]] = [], full: [Int: Int] = [:]
var prev = 0
for (minute, pic) in stops {
    for step in 1...4 {   // three blends 15 min apart, then the painting itself
        times.append(["i": images.count, "t": Double(minute - (4 - step) * 15) / 1440])
        if step == 4 { full[pic] = images.count }
        images.append(frame(prev, pic, CGFloat(step) / 4))
    }
    prev = pic
}
times.append(["i": full[0]!, "t": 0.0])   // midnight is still night
times.sort { ($0["t"] as! Double) < ($1["t"] as! Double) }
assert(times.count == 17 && times.allSatisfy { (0..<1).contains($0["t"] as! Double) })

let plist = try! PropertyListSerialization.data(
    fromPropertyList: ["ti": times, "ap": ["l": full[2]!, "d": full[0]!]], format: .binary, options: 0)
let meta = CGImageMetadataCreateMutable()
CGImageMetadataRegisterNamespaceForPrefix(meta, "http://ns.apple.com/namespace/1.0/" as CFString, "apple_desktop" as CFString, nil)
CGImageMetadataSetValueWithPath(meta, nil, "apple_desktop:h24" as CFString, plist.base64EncodedString() as CFString)

let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, "public.heic" as CFString, images.count, nil)!
let q = [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary
for (i, img) in images.enumerated() { CGImageDestinationAddImageAndMetadata(dest, img, i == 0 ? meta : nil, q) }
guard CGImageDestinationFinalize(dest) else { fatalError("could not write \(args[2])") }
// The four stills, for the switch on the weather sign, and the evening with the tram waiting, for the tram alarm.
let stills = URL(fileURLWithPath: args[2]).deletingLastPathComponent().appending(path: "paintings")
try FileManager.default.createDirectory(at: stills, withIntermediateDirectories: true)
for (pic, still) in full.map({ ($0, images[$1]) }) + [(4, frame(4, 4, 1))] {
    let d = CGImageDestinationCreateWithURL(stills.appending(path: "\(names[pic]).heic") as CFURL, "public.heic" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, still, q); guard CGImageDestinationFinalize(d) else { fatalError("could not write \(names[pic]).heic") }
}
print("\(images.count) frames -> \(args[2])")
