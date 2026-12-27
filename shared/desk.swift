// What the desktop widgets of every theme share: which painting is on show, the slow change to another one, and windows that belong to the desktop.
// Compiled together with a theme's src/widgets.swift, which brings `Phase` (at least name, painting and start), `phases` in the order of the day, `blendTime` and the widgets.
// `painting` is the picture's name without .png, as in `paintings` in the theme script.
import SwiftUI

extension Color { init(_ h: Int) { self.init(.sRGB, red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) } }

// MARK: time of day
struct Moment {
    let date: Date, now, prev, next: Phase, progress: Double, look: Phase, yours: Bool   // look = the painting on show, normally `now`; yours = one of your own pictures is on show
    init(_ date: Date, look: Phase? = nil, yours: Bool = false) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date), m = c.hour! * 60 + c.minute!, n = phases.count
        let i = phases.lastIndex { $0.start <= m } ?? n - 1   // before the first one it is still last night
        now = phases[i]; prev = phases[(i + n - 1) % n]; next = phases[(i + 1) % n]; self.date = date; self.look = look ?? now; self.yours = yours
        let day = 1440, length = (next.start - now.start + day) % day
        progress = Double((m - now.start + day) % day) / Double(length)
    }
}
func clock(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }   // follows the Mac's 12/24-hour setting

/// When the day brings the next painting.
func nextChange(after d: Date) -> Date { (wall?.stops.compactMap(\.start) ?? phases.map(\.start)).map { Calendar.current.nextDate(after: d, matching: DateComponents(hour: $0 / 60, minute: $0 % 60), matchingPolicy: .nextTime)! }.min()! }

// MARK: the wallpaper
/// A picture that the sign can bring up. `start` is the minute at which the day brings it by itself. Your own have none.
struct Stop: Equatable { let file: URL, start: Int? }

/// The wallpaper that is on, if it is one of ours. It can come from another theme than the widgets, so `theme on wallpaper` leaves a note about it:
/// its theme, the file that macOS changes with the clock, and time=picture for each painting.
struct Wall {
    let theme: String, day: URL, stops: [Stop]
    init?(note: String) {
        let l = note.split(separator: "\n").map(String.init); guard l.count > 2 else { return nil }
        theme = l[0]; day = URL(fileURLWithPath: l[1])
        stops = l.dropFirst(2).compactMap { s in
            let p = s.split(separator: "=", maxSplits: 1), t = p[0].split(separator: ":").compactMap { Int($0) }
            return p.count == 2 && t.count == 2 ? Stop(file: URL(fileURLWithPath: String(p[1])), start: t[0] * 60 + t[1]) : nil
        }
        if stops.isEmpty { return nil }
    }
    static func read() -> Wall? { (try? String(contentsOf: URL.applicationSupportDirectory.appending(path: "mac_customise/wallpaper"), encoding: .utf8)).flatMap(Wall.init) }
}
/// nil = the wallpaper is yours alone, and nothing here ever touches it. Read once, because `theme on wallpaper` starts the widgets again.
var wall: Wall?
/// Is it the one of the theme that these widgets belong to?
var ours: Bool { wall != nil && wall?.theme == Bundle.main.object(forInfoDictionaryKey: "Theme") as? String }

/// The pictures you added in the Themes app, or put there yourself. themes/yours/macbook/theme makes a wallpaper of them and knows the same endings.
let yourFolder = URL.picturesDirectory.appending(path: "Themes")
func yourPictures() -> [URL] {
    ((try? FileManager.default.contentsOfDirectory(at: yourFolder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? [])
        .filter { ["jpg", "jpeg", "png", "heic", "heif", "webp", "avif", "tif", "tiff", "gif", "bmp"].contains($0.pathExtension.lowercased()) }
        .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
}
extension URL { var isYours: Bool { path.hasPrefix(yourFolder.path + "/") } }

/// The painting on show. Follows the schedule; `flip` steps ahead, first through the paintings of the wallpaper that is on and then through your own pictures. The next scheduled change puts it back.
final class Sky: ObservableObject {
    @Published private(set) var pick: Stop? {   // nil = on schedule. Then macOS changes the wallpaper by itself, and nothing here has to look at the clock
        didSet {
            guard (pick == nil) != (timer == nil) else { return }
            timer?.invalidate(); timer = pick == nil ? nil : .scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.tick() }; timer?.tolerance = 10
        }
    }
    var paint: (URL, Bool) -> Void = { _, _ in }   // picture to show, true = back on schedule
    private var timer: Timer?
    private let store = UserDefaults.standard
    /// Is one of your own pictures on show?
    var yours: Bool { pick?.file.isYours ?? (wall?.theme == "yours") }
    /// The time of day that the picked painting belongs to. Your own pictures belong to none.
    var look: Phase? { yours ? nil : pick?.start.map { s in phases.last { $0.start <= s } ?? phases.last! } }
    private var all: [Stop] {
        guard let wall else { return phases.map { Stop(file: URL(fileURLWithPath: "/\($0.painting)"), start: $0.start) } }   // only the widgets change
        return wall.stops + yourPictures().filter { p in !wall.stops.contains { $0.file.path == p.path } }.map { Stop(file: $0, start: nil) }
    }
    static func due(_ all: [Stop], _ minute: Int) -> Stop { let day = all.filter { $0.start != nil }; return day.last { $0.start! <= minute } ?? day.last! }
    static func next(_ pick: Stop?, _ all: [Stop], _ minute: Int) -> Stop? {
        let due = due(all, minute), next = all[((all.firstIndex(of: pick ?? due) ?? -1) + 1) % all.count]
        return next == due ? nil : next
    }
    private var minute: Int { let c = Calendar.current.dateComponents([.hour, .minute], from: Date()); return c.hour! * 60 + c.minute! }

    func start() {
        let kept = store.string(forKey: "pick"); pick = all.first { $0.file.path == kept }
        if kept != nil, pick == nil { set(nil) }   // that picture is gone
        tick()
    }
    private func tick() { if pick != nil, Date() >= store.object(forKey: "until") as? Date ?? .distantPast { set(nil) } }
    func flip() { set(Sky.next(pick, all, minute)) }
    private func set(_ s: Stop?) {
        store.set(s?.file.path, forKey: "pick"); store.set(nextChange(after: Date()), forKey: "until")   // survives a restart
        withAnimation(.easeInOut(duration: blendTime)) { pick = s }
        paint((s ?? Sky.due(all, minute)).file, s == nil)
    }
}
/// Redraws a widget on the minute, and when the painting is switched.
struct Live<V: View>: View {
    @ObservedObject var sky: Sky
    var every = 60.0
    let make: (Moment) -> V
    var body: some View { let look = sky.look, yours = sky.yours; TimelineView(.periodic(from: Calendar.current.startOfDay(for: .now), by: every)) { make(Moment($0.date, look: look, yours: yours)) } }
}

// MARK: windows
let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? ""

func desktopPanel(_ name: String, _ view: NSView, _ size: NSSize) -> NSPanel {
    let p = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    p.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)   // above desktop icons, below every window
    p.collectionBehavior = [.stationary, .ignoresCycle, .fullScreenNone]   // on the desktop only. On every screen, macOS slides them away with the screen you leave and pops them back at the end
    p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.hidesOnDeactivate = false
    p.title = "\(appName) \(name)"; p.contentView = view
    return p
}
/// Puts it where you dragged it last time, or at home if that is not on a screen any more.
func settle(_ p: NSPanel, _ name: String, home: NSPoint) {
    p.setFrameOrigin(home)
    p.setFrameAutosaveName(name)   // remembers where you drag it
    if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(p.frame) }) { p.setFrameOrigin(home) }
}

/// Lies over the wallpaper, see-through except while one painting turns into another.
class Backdrop: NSView {
    /// Is it still one of our pictures? You may have chosen another wallpaper in System Settings since, and that one stays.
    func untouched(_ screen: NSScreen? = nil) -> Bool {
        guard let wall, let screen = screen ?? window?.screen, let now = NSWorkspace.shared.desktopImageURL(for: screen) else { return false }
        return now.isYours || ([wall.day] + wall.stops.map(\.file)).contains { $0.path == now.path }
    }
    /// The colours of one painting slowly turn into the next. Then the real wallpaper underneath is swapped and the copy goes away.
    func show(_ file: URL, scheduled: Bool) {
        guard let wall, window?.isOnActiveSpace == false || untouched() else { return }   // behind a full-screen app it can't tell yet
        let set = { [self] in for s in NSScreen.screens where untouched(s) { try? NSWorkspace.shared.setDesktopImageURL(scheduled ? wall.day : file, for: s, options: [:]) } }
        wantsLayer = true
        guard let root = layer, let img = NSImage(contentsOf: file) else { set(); return }
        let pic = CALayer(); pic.frame = bounds; pic.contents = img; pic.contentsGravity = .resizeAspectFill; pic.masksToBounds = true
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            self?.inFront {
                guard self?.untouched() == true else { return pic.removeFromSuperlayer() }
                set()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {   // macOS takes a moment to fade its own
                    CATransaction.begin(); CATransaction.setAnimationDuration(blendTime); CATransaction.setCompletionBlock { pic.removeFromSuperlayer() }
                    pic.opacity = 0   // out of sight, unless the wait for the desktop outlasted this time of day
                    CATransaction.commit()
                }
            }
        }
        root.addSublayer(pic)
        let fade = CABasicAnimation(keyPath: "opacity"); fade.fromValue = 0; fade.duration = blendTime; fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pic.add(fade, forKey: nil)
        CATransaction.commit()
    }
    /// macOS keeps a wallpaper for every screen and changes only the one in front, so behind a full-screen app this waits for the desktop to come back.
    private func inFront(_ act: @escaping () -> Void) {
        guard let window, !window.isOnActiveSpace else { return act() }
        let center = NSWorkspace.shared.notificationCenter
        var seen: NSObjectProtocol?
        seen = center.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in
            guard window.isOnActiveSpace, let s = seen else { return }
            center.removeObserver(s); seen = nil; act()
        }
    }
}

// MARK: start
/// `precondition` keeps its message to itself in an optimised build.
func need(_ ok: Bool, _ why: String) { if !ok { print("check failed: \(why)"); exit(1) } }
@MainActor func png<V: View>(_ v: V, _ file: String) {
    let r = ImageRenderer(content: v); r.scale = 2
    try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
}
/// For the Themes app: which widgets there are and where they sit on a 1512x982 screen, from its top left. `at` gives the place in the part below the menu bar.
/// Their pictures are next to it, as painting-name.png.
@MainActor func list(_ widgets: [(name: String, label: String, at: (NSRect, NSSize) -> NSPoint)], _ dir: String) {
    let lines = widgets.map { w in
        let i = NSImageRep(contentsOfFile: "\(dir)/\(phases[0].painting)-\(w.name).png"); need(i != nil, "no picture of the widget '\(w.name)'")
        let z = NSSize(width: i!.pixelsWide / 2, height: i!.pixelsHigh / 2), p = w.at(NSRect(x: 0, y: 0, width: 1512, height: 949), z)
        return "\(w.name)|\(w.label)|\(Int(p.x))|\(Int(982 - p.y - z.height))|\(Int(z.width))|\(Int(z.height))"
    }
    try! (lines.joined(separator: "\n") + "\n").write(toFile: "\(dir)/widgets.txt", atomically: true, encoding: .utf8)
}
/// `--check <folder> <time>…` tests the day against the wallpaper's times, then lets the theme test and draw its own things. Anything else runs the app.
@MainActor func launch(_ make: @autoclosure () -> NSApplicationDelegate, check: (String) -> Void) {
    let a = CommandLine.arguments, app = NSApplication.shared
    if a.count > 2, a[1] == "--check" {
        need(phases.map { String(format: "%d:%02d", $0.start / 60, $0.start % 60) } == Array(a.dropFirst(3)), "`phases` in src/widgets.swift and `paintings` in theme have different times")
        for (i, p) in phases.enumerated() {
            let on = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: p.start / 60, minute: p.start % 60))!, m = Moment(on), next = Calendar.current.dateComponents([.hour, .minute], from: nextChange(after: on))
            need(m.now == p && m.progress == 0 && Moment(on - 60).now == m.prev && Moment(on - 60).progress > 0.98 && m.prev == phases[(i + phases.count - 1) % phases.count], "\(p.name) should start at \(clock(on))")
            need(next.hour! * 60 + next.minute! == m.next.start, "a painting picked during \(p.name) should last until \(m.next.name)")
            need(NSImage(contentsOf: Bundle.main.resourceURL!.appending(path: "paintings/\(p.painting).heic")) != nil, "missing painting: \(p.painting)")
        }
        let w = Wall(note: "harbor\n/a b.heic\n6:00=/m.heic\n19:30=/n=1.heic\n"), day = w?.stops ?? [], mine = Stop(file: URL(fileURLWithPath: "/mine.jpg"), start: nil), all = day + [mine]
        need(w?.theme == "harbor" && w?.day.path == "/a b.heic" && day.map(\.start) == [360, 1170] && day.last?.file.path == "/n=1.heic" && Wall(note: "harbor\n") == nil, "the note about the wallpaper is read wrongly")
        // from the morning: evening, yours, and back on schedule. From the evening: yours, morning, and back. In the small hours it is still evening
        need(Sky.next(nil, all, 400) == day[1] && Sky.next(day[1], all, 400) == mine && Sky.next(mine, all, 400) == nil && Sky.next(nil, all, 1200) == mine && Sky.next(mine, all, 1200) == day[0] && Sky.next(day[0], all, 1200) == nil, "a click on the sign should go through all paintings and your own")
        need(Sky.due(all, 100) == day[1] && Sky.next(nil, [day[0]], 400) == nil && Sky.next(Stop(file: URL(fileURLWithPath: "/gone.jpg"), start: nil), all, 1200) == day[0], "a click on the sign should cope with one picture and with one that is gone")
        return check(a[2])
    }
    wall = Wall.read()
    if let wall, wall.theme != "yours", wall.stops.count == phases.count { for i in phases.indices { phases[i].start = wall.stops[i].start! } }   // the day goes by the wallpaper that is on
    let delegate = make(); app.delegate = delegate; app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
