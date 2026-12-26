// What the desktop widgets of every theme share: which painting is on show, the slow change to another one, and windows that belong to the desktop.
// Compiled together with a theme's src/widgets.swift, which brings `Phase` (at least name, painting and start), `phases` in the order of the day, `blendTime` and the widgets.
import SwiftUI

extension Color { init(_ h: Int) { self.init(.sRGB, red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) } }

// MARK: time of day
struct Moment {
    let date: Date, now, prev, next: Phase, progress: Double, look: Phase   // look = the painting on show, normally `now`
    init(_ date: Date, look: Phase? = nil) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date), m = c.hour! * 60 + c.minute!, n = phases.count
        let i = phases.lastIndex { $0.start <= m } ?? n - 1   // before the first one it is still last night
        now = phases[i]; prev = phases[(i + n - 1) % n]; next = phases[(i + 1) % n]; self.date = date; self.look = look ?? now
        let day = 1440, length = (next.start - now.start + day) % day
        progress = Double((m - now.start + day) % day) / Double(length)
    }
}
func clock(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }   // follows the Mac's 12/24-hour setting

func nextChange(after d: Date) -> Date { phases.map { Calendar.current.nextDate(after: d, matching: DateComponents(hour: $0.start / 60, minute: $0.start % 60), matchingPolicy: .nextTime)! }.min()! }

/// The painting on show. Follows the schedule; `flip` steps ahead, and the next scheduled change puts it back.
final class Sky: ObservableObject {
    @Published private(set) var pick: Phase?   // nil = on schedule
    var paint: (Phase, Bool) -> Void = { _, _ in }   // painting to show, true = back on schedule
    private let store = UserDefaults.standard
    func start() {
        pick = phases.first { $0.name == store.string(forKey: "pick") }
        tick(); Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.tick() }.tolerance = 5
    }
    private func tick() { if pick != nil, Date() >= store.object(forKey: "until") as? Date ?? .distantPast { set(nil) } }
    func flip() { let now = Moment(Date()).now, next = phases[(phases.firstIndex(of: pick ?? now)! + 1) % phases.count]; set(next == now ? nil : next) }
    private func set(_ p: Phase?) {
        store.set(p?.name, forKey: "pick"); store.set(nextChange(after: Date()), forKey: "until")   // survives a restart
        withAnimation(.easeInOut(duration: blendTime)) { pick = p }
        paint(p ?? Moment(Date()).now, p == nil)
    }
}
/// Redraws a widget on the minute, and when the painting is switched.
struct Live<V: View>: View {
    @ObservedObject var sky: Sky
    var every = 60.0
    let make: (Moment) -> V
    var body: some View { let look = sky.pick; TimelineView(.periodic(from: Calendar.current.startOfDay(for: .now), by: every)) { make(Moment($0.date, look: look)) } }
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
    func show(_ p: Phase, scheduled: Bool) {
        let still = Bundle.main.resourceURL!.appending(path: "paintings/\(p.painting).heic"), day = (try? String(contentsOf: URL.applicationSupportDirectory.appending(path: "\(appName)/wallpaper"), encoding: .utf8)) ?? ""   // left there by `theme on wallpaper`
        let file = scheduled && FileManager.default.fileExists(atPath: day) ? URL(fileURLWithPath: day) : still
        blend(to: still) {
            for s in NSScreen.screens { try? NSWorkspace.shared.setDesktopImageURL(file, for: s, options: [:]) }
        }
    }
    /// The colours of one painting slowly turn into the next; `set` then swaps the real wallpaper underneath and the copy goes away.
    private func blend(to file: URL, then set: @escaping () -> Void) {
        wantsLayer = true
        guard let root = layer, let img = NSImage(contentsOf: file) else { set(); return }
        let pic = CALayer(); pic.frame = bounds; pic.contents = img; pic.contentsGravity = .resizeAspectFill; pic.masksToBounds = true
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            self?.inFront {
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
        return check(a[2])
    }
    let delegate = make(); app.delegate = delegate; app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
