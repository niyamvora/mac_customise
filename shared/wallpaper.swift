// Turns a theme's paintings into one wallpaper that macOS itself changes through the day, and sets it.
// usage: wallpaper build <out.heic> <minutes> <time>=<picture> …    the paintings in the order of the day, starting in the morning.
//                                                                   <minutes>: how long one slowly turns into the next (0 = at once, for different scenes)
//        wallpaper still <out.heic> <picture>                       one painting on its own
//        wallpaper set <file>                                       puts it on the desktop and confirms that macOS took it
//        wallpaper now                                              the file that is on the desktop
// <picture> is file.png@left,top,width: the part of it that is shown, in its own pixels. The height follows from the screen's shape.
//           With nothing after the @ it is as much as fits, from the middle.
import AppKit
import ImageIO

let args = Array(CommandLine.arguments.dropFirst()), ws = NSWorkspace.shared
let W = 3024, H = 1964   // a MacBook Pro's screen. Others show a little less at the edges

func load(_ picture: String) -> CGImage {
    let at = picture.lastIndex(of: "@") ?? picture.endIndex, file = String(picture[..<at]), n = picture[at...].dropFirst().split(separator: ",").compactMap { Int($0) }
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: file) as CFURL, nil), var all = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("This is not a picture that macOS can read: \(file)"); exit(1) }
    let part: CGRect
    if n.count == 3 { part = CGRect(x: n[0], y: n[1], width: n[2], height: Int((Double(n[2] * H) / Double(W)).rounded())) } else {
        // a photo, which can lie on its side and be far bigger than any screen. The thumbnail stands upright
        all = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 2 * W] as CFDictionary) ?? all
        let k = min(Double(all.width) / Double(W), Double(all.height) / Double(H)), w = (Double(W) * k).rounded(.down), h = (Double(H) * k).rounded(.down)
        part = CGRect(x: ((Double(all.width) - w) / 2).rounded(.down), y: ((Double(all.height) - h) / 2).rounded(.down), width: w, height: h)
    }
    precondition(CGRect(x: 0, y: 0, width: all.width, height: all.height).contains(part), "\(picture): that part reaches past the edge of the picture")
    return all.cropping(to: part)!
}
/// `to` painted over `from`.
func frame(_ from: CGImage, _ to: CGImage, _ mix: CGFloat) -> CGImage {
    let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high
    let r = CGRect(x: 0, y: 0, width: W, height: H)
    c.draw(from, in: r); c.setAlpha(mix); c.draw(to, in: r)
    return c.makeImage()!
}
func write(_ images: [CGImage], _ meta: CGImageMetadata? = nil, to file: String) {
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: file) as CFURL, "public.heic" as CFString, images.count, nil)!
    for (i, img) in images.enumerated() { CGImageDestinationAddImageAndMetadata(d, img, i == 0 ? meta : nil, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary) }
    guard CGImageDestinationFinalize(d) else { fatalError("could not write \(file)") }
}

switch (args.first, args.count) {
case ("build", 4...):
    let blend = Int(args[2])!, steps = blend > 0 ? 4 : 1   // three mixtures, then the painting itself
    let stops = args[3...].map { a in let p = a.split(separator: "=", maxSplits: 1), t = p[0].split(separator: ":").map { Int($0)! }; return (minute: t[0] * 60 + t[1], art: load(String(p[1]))) }
    precondition(zip(stops, stops.dropFirst()).allSatisfy { $0.minute < $1.minute } && stops[0].minute >= blend && stops.last!.minute < 1440, "the times have to run from morning to night")
    // NSDictionary and not Dictionary: that one shuffles its keys, and the same paintings have to give the same file every time
    var images: [CGImage] = [], times: [NSDictionary] = [], full: [Int] = [], prev = stops.last!.art
    for (minute, art) in stops {
        for step in 1...steps {
            times.append(["i": images.count, "t": Double(minute - (steps - step) * blend / 3) / 1440])
            images.append(frame(prev, art, CGFloat(step) / CGFloat(steps)))
        }
        full.append(images.count - 1); prev = art
    }
    times.append(["i": full.last!, "t": 0.0])   // midnight still shows the last one
    times.sort { ($0["t"] as! Double) < ($1["t"] as! Double) }
    let noon = full[stops.lastIndex { $0.minute <= 720 } ?? 0]
    let plist = try! PropertyListSerialization.data(fromPropertyList: ["ti": times, "ap": ["l": noon, "d": full.last!] as NSDictionary] as NSDictionary, format: .binary, options: 0)
    let meta = CGImageMetadataCreateMutable()
    CGImageMetadataRegisterNamespaceForPrefix(meta, "http://ns.apple.com/namespace/1.0/" as CFString, "apple_desktop" as CFString, nil)
    CGImageMetadataSetValueWithPath(meta, nil, "apple_desktop:h24" as CFString, plist.base64EncodedString() as CFString)
    write(images, images.count > 1 ? meta : nil, to: args[1])   // a single picture has no times
    print("\(images.count) frames -> \(args[1])")
case ("still", 3): let art = load(args[2]); write([frame(art, art, 1)], to: args[1])
case ("now", 1): print(NSScreen.main.flatMap { ws.desktopImageURL(for: $0)?.path } ?? "")
case ("set", 2):   // System Events' "set picture" reports success but does nothing on macOS 26
    let file = URL(fileURLWithPath: args[1])
    // macOS keeps a wallpaper for every screen and changes only the one in front, so behind a full-screen app wait for the desktop.
    NSApplication.shared.setActivationPolicy(.accessory)
    let desk = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false), end = Date() + 60
    desk.collectionBehavior = [.stationary, .fullScreenNone]; desk.alphaValue = 0; desk.orderFront(nil); RunLoop.main.run(until: Date() + 0.3)
    if !desk.isOnActiveSpace { print("A full-screen app is in front. Swipe to your desktop within a minute and its wallpaper changes.") }
    while !desk.isOnActiveSpace { guard Date() < end else { exit(1) }; RunLoop.main.run(until: Date() + 0.3) }
    for s in NSScreen.screens { try ws.setDesktopImageURL(file, for: s, options: [:]) }
    RunLoop.main.run(until: Date() + 1.5)
    exit(NSScreen.screens.allSatisfy { ws.desktopImageURL(for: $0)?.path == file.path } ? 0 : 1)
default: print("usage: wallpaper build <out.heic> <minutes> <time>=<file.png>@<left>,<top>,<width> … | still <out.heic> <picture> | set <file> | now"); exit(2)
}
