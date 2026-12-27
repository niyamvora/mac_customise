// What the desktop widgets of every theme share: which painting is on show, the slow change to another one, windows that belong to the desktop, and widgets that you can move, resize and hide.
// Compiled together with a theme's src/widgets.swift, which brings `Phase` (at least name, painting and start), `phases` in the order of the day, `blendTime`, the colours `ink`, `paper` and `yellow`, the widgets, and `homes`: where they sit.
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
/// One of Apple's symbols, as text: an Image of it gets blurred in a widget that you have made bigger.
func symbol(_ name: String) -> Text { Text(Image(systemName: name)) }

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

/// Says how much bigger its content is shown than it was drawn, so that text and lines are drawn again at that size instead of being stretched.
final class Panel: NSPanel {
    var scale = 1.0 { didSet {
        func tell(_ v: NSView) { v.viewDidChangeBackingProperties(); v.subviews.forEach(tell) }
        if scale != oldValue, let contentView { tell(contentView) }
    } }
    override var backingScaleFactor: CGFloat { super.backingScaleFactor * scale }
}
func desktopPanel(_ name: String, _ view: NSView, _ size: NSSize) -> Panel {
    let p = Panel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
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

// MARK: widgets
/// How big you made a widget: 1 is the size it was drawn for, which is `base` in points.
final class Zoom: ObservableObject { @Published var k = 1.0; @Published var base: NSSize? }
struct Zoomed<V: View>: View {
    @ObservedObject var zoom: Zoom
    let view: V
    var body: some View { view.scaleEffect(zoom.k, anchor: .topLeading).frame(width: zoom.base.map { $0.width * zoom.k }, height: zoom.base.map { $0.height * zoom.k }, alignment: .topLeading) }
}
/// Takes the first click too, and has a right-click menu.
class ClickThroughHost<V: View>: NSHostingView<V> {
    var rightClick: (() -> NSMenu)?
    override func menu(for event: NSEvent) -> NSMenu? { rightClick?() ?? super.menu(for: event) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
final class Item: NSMenuItem {
    private let act: () -> Void
    init(_ title: String, ticked: Bool = false, _ act: @escaping () -> Void) { self.act = act; super.init(title: title, action: #selector(run), keyEquivalent: ""); target = self; state = ticked ? .on : .off }
    required init(coder: NSCoder) { fatalError() }
    @objc private func run() { act() }
}

/// A side or a corner of a widget. It lights up under the pointer, and pulling it makes the widget bigger or smaller.
/// Eight small views and not one over everything: where they are, the widget can't be dragged to another place.
final class Grip: NSView {
    let x, y: Int   // -1 = left or bottom, 1 = right or top, 0 = the middle of a side
    unowned let widget: Widget
    var pointer = { NSEvent.mouseLocation }   // not the event's own place, because the window moves along
    private var from: (pointer: NSPoint, frame: NSRect)?
    private(set) var hover = false { didSet { needsDisplay = true } }
    init(_ x: Int, _ y: Int, _ widget: Widget) { self.x = x; self.y = y; self.widget = widget; super.init(frame: .zero); clipsToBounds = true }
    required init?(coder: NSCoder) { fatalError() }
    func place(in b: NSRect) {
        let small = min(1, widget.k), corner = 20 * small   // a small widget has small ones, or they would lie over its buttons
        func span(_ d: Int, _ length: Double, _ across: Int) -> (Double, Double) {
            let thick = across == 0 ? 8 * small : corner
            return d < 0 ? (0, thick) : d > 0 ? (length - thick, thick) : (corner, max(0, length - 2 * corner))
        }
        let (l, w) = span(x, b.width, y), (u, h) = span(y, b.height, x)
        frame = NSRect(x: l, y: u, width: w, height: h)
    }
    override var mouseDownCanMoveWindow: Bool { false }
    override func menu(for event: NSEvent) -> NSMenu? { widget.host.menu(for: event) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea); addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
        hover = window.map { bounds.contains(convert($0.mouseLocationOutsideOfEventStream, from: nil)) } ?? false   // when it has moved away from under the pointer, no mouseExited comes
    }
    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    override func mouseDown(with event: NSEvent) { from = (pointer(), widget.panel.frame); needsDisplay = true }
    override func mouseDragged(with event: NSEvent) {
        guard let from else { return }
        let p = pointer(), room = (widget.panel.screen ?? NSScreen.main)?.visibleFrame.size ?? from.frame.size
        widget.panel.setFrame(widget.fit(widget.pulled(from.frame, x, y, by: NSSize(width: p.x - from.pointer.x, height: p.y - from.pointer.y), room: room), from.frame, x, y), display: true)
    }
    override func mouseUp(with event: NSEvent) { from = nil; needsDisplay = true; widget.keep() }
    override func draw(_ dirty: NSRect) {
        NSColor.black.withAlphaComponent(0.01).setFill(); bounds.fill()   // fully clear pixels would let the pointer fall through
        guard hover || from != nil, let all = superview?.bounds else { return }
        let r = 18 * widget.k, rim = NSBezierPath(roundedRect: all.insetBy(dx: 2.5, dy: 2.5).offsetBy(dx: -frame.minX, dy: -frame.minY), xRadius: r, yRadius: r)
        NSColor(yellow).setStroke(); rim.lineWidth = 5; rim.stroke()   // only the part of it that is in here shows
    }
}

/// A widget in a window of its own, with the place and the size that you gave it.
final class Widget {
    let name, label: String, panel: Panel, host: NSView, zoom = Zoom(), home: () -> NSPoint
    private(set) var grips: [Grip] = []
    private let base: NSSize, store: UserDefaults?   // without one it remembers nothing, for the check
    var arrived: () -> Void = {}, extras: () -> [NSMenuItem] = { [] }   // the pointer has come to it; what else is in its menu
    var k: Double { zoom.k }
    /// Keeps the grips at the rim while the window changes, and knows when the pointer comes, also while another app is in front.
    private final class Box: NSView {
        var placed: () -> Void = {}, arrived: () -> Void = {}
        override func layout() { super.layout(); placed() }
        override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); placed() }
        override func updateTrackingAreas() { trackingAreas.forEach(removeTrackingArea); addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self)) }
        override func mouseEntered(with event: NSEvent) { arrived() }
        override func mouseExited(with event: NSEvent) {}
    }

    init<V: View>(_ name: String, _ label: String, _ view: V, in make: (Zoomed<V>) -> ClickThroughHost<Zoomed<V>>, store: UserDefaults? = .standard, home: @escaping (NSSize) -> NSPoint) {
        let host = make(Zoomed(zoom: zoom, view: view)), size = host.fittingSize, box = Box(frame: NSRect(origin: .zero, size: size))
        host.sizingOptions = []; host.frame = box.bounds; host.autoresizingMask = [.width, .height]; box.addSubview(host)
        self.name = name; self.label = label; self.host = host; self.store = store; base = size; panel = desktopPanel(name, box, size); self.home = { home(size) }
        for (x, y) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)] { let g = Grip(x, y, self); grips.append(g); box.addSubview(g) }
        box.placed = { [weak self, unowned box] in self?.grips.forEach { $0.place(in: box.bounds) } }; box.placed(); box.arrived = { [weak self] in self?.arrived() }
        zoom.base = size; panel.isMovableByWindowBackground = true
        guard let store else { return }
        panel.setFrame(fit((store.dictionary(forKey: "sizes")?[name] as? Double).map { min(max($0, Widget.least), Widget.most) } ?? 1, panel.frame, 1, -1), display: false)
        settle(panel, name, home: self.home())
        panel.setFrame(fit(k, panel.frame, 1, -1), display: false)   // the place that macOS remembers comes with the size it had then, and an update can have drawn the widget taller since
    }
    static let least = 0.6, most = 3.0
    /// How big it gets when a side or a corner is pulled by `d`. A side follows the pointer, a corner the way that was pulled further. It keeps its shape, stays on a screen with that much room, and stops for a moment at the size it was drawn for.
    func pulled(_ f: NSRect, _ x: Int, _ y: Int, by d: NSSize, room: NSSize) -> Double {
        let across = (f.width + Double(x) * d.width) / base.width, up = (f.height + Double(y) * d.height) / base.height, was = f.width / base.width
        let k = x == 0 ? up : y == 0 ? across : abs(across - was) > abs(up - was) ? across : up
        let most = max(Widget.least, min(Widget.most, room.width / base.width, room.height / base.height))
        return abs(k - 1) < 0.04 ? min(1, most) : min(max(k, Widget.least), most)
    }
    /// Draws it at that size and says where its window has to be. The side or corner across from the one that is pulled stays where it is; from a side that is its top or its left.
    func fit(_ k: Double, _ f: NSRect, _ x: Int, _ y: Int) -> NSRect {
        zoom.k = k; panel.scale = k
        let w = (base.width * k).rounded(), h = (base.height * k).rounded()
        return NSRect(x: x < 0 ? f.maxX - w : f.minX, y: y > 0 ? f.minY : f.maxY - h, width: w, height: h)
    }
    /// Remembers the size. macOS does that for the place.
    func keep() { var all = store?.dictionary(forKey: "sizes") ?? [:]; all[name] = k == 1 ? nil : k; store?.set(all, forKey: "sizes") }
    func reset() { _ = fit(1, panel.frame, 1, -1); keep(); panel.setFrame(NSRect(origin: home(), size: base), display: true) }
}

/// The widgets on the desktop, which of them show, and their menu. The theme's App builds on it.
class Desk: NSObject {
    typealias Homes = [(name: String, label: String, at: (NSRect, NSSize) -> NSPoint)]
    private(set) var panels: [Widget] = []
    var screen: NSScreen { NSScreen.screens.first ?? NSScreen.main! }

    @discardableResult func add<V: View>(_ name: String, _ view: V, in make: (Zoomed<V>) -> ClickThroughHost<Zoomed<V>> = { ClickThroughHost(rootView: $0) }) -> Widget {
        let (_, label, at) = homes.first { $0.name == name }!
        let w = Widget(name, label, view, in: { [unowned self] in let h = make($0); h.rightClick = { [unowned self] in menu(on: name) }; return h }) { [unowned self] in at(screen.visibleFrame, $0) }
        panels.append(w); return w
    }
    var hidden: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "hidden") ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: "hidden"); refresh() }
    }
    /// Has it something to show right now?
    func ready(_ name: String) -> Bool { true }
    func refresh() {
        for w in panels {
            let on = !hidden.contains(w.name) && ready(w.name)
            if on != w.panel.isVisible { if on { w.panel.orderFront(nil) } else { w.panel.orderOut(nil) } }
        }
    }
    /// The right-click menu: hide this one, or tick any of them on and off. A theme can have it on the bare wallpaper and in the painting too, so that hidden widgets can always come back.
    func menu(on name: String? = nil) -> NSMenu {
        let m = NSMenu()
        if let w = panels.first(where: { $0.name == name }) { w.extras().forEach(m.addItem); m.addItem(Item("Hide \(w.label)") { [unowned self] in hidden.insert(w.name) }); m.addItem(.separator()) }
        for w in panels { m.addItem(Item(w.label, ticked: !hidden.contains(w.name)) { [unowned self] in hidden.formSymmetricDifference([w.name]) }) }
        m.addItem(.separator())
        if hidden.isEmpty { m.addItem(Item("Hide All") { [unowned self] in hidden = Set(panels.map(\.name)) }) } else { m.addItem(Item("Show All") { [unowned self] in hidden = [] }) }
        m.addItem(Item("Reset Places and Sizes") { [unowned self] in panels.forEach { $0.reset() } })
        return m
    }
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
/// Pulls every side and corner of a widget that is never shown.
@MainActor func checkSizes() {
    let w = Widget("check", "Check", Color.clear.frame(width: 200, height: 100), in: { ClickThroughHost(rootView: $0) }, store: nil) { _ in NSPoint(x: 7, y: 9) }, start = NSRect(x: 100, y: 100, width: 200, height: 100)
    func pull(_ x: Int, _ y: Int, _ dx: Double, _ dy: Double) -> NSRect {
        _ = w.fit(1, start, 1, -1); w.panel.setFrame(start, display: false)
        let g = w.grips.first { $0.x == x && $0.y == y }!, e = NSEvent.mouseEvent(with: .leftMouseDragged, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        g.pointer = { NSPoint(x: 500, y: 500) }; g.mouseDown(with: e)
        for part in [0.5, 1] { g.pointer = { NSPoint(x: 500 + dx * part, y: 500 + dy * part) }; g.mouseDragged(with: e) }
        g.mouseUp(with: e); return w.panel.frame
    }
    for (x, y, dx, dy, want, why) in [(1, 0, 100.0, 40.0, NSRect(x: 100, y: 50, width: 300, height: 150), "the right side should follow the pointer, with the top left corner staying"),
                                      (-1, 0, -100, 0, NSRect(x: 0, y: 50, width: 300, height: 150), "the left side should follow the pointer"),
                                      (0, 1, 0, 50, NSRect(x: 100, y: 100, width: 300, height: 150), "the top should follow the pointer, with the bottom staying"),
                                      (0, -1, 0, -50, NSRect(x: 100, y: 50, width: 300, height: 150), "the bottom should follow the pointer"),
                                      (1, -1, 100, -10, NSRect(x: 100, y: 50, width: 300, height: 150), "a corner should follow the way that was pulled further"),
                                      (-1, 1, 60, -4, NSRect(x: 160, y: 100, width: 140, height: 70), "a corner should make it smaller too"),
                                      (1, 0, -190, 0, NSRect(x: 100, y: 140, width: 120, height: 60), "it should not get too small to grab"),
                                      (1, 0, 5, 0, start, "it should stop at the size it was drawn for")] {
        let got = pull(x, y, dx, dy); need(got == want, "\(why): \(got)")
    }
    let huge = w.pulled(start, 1, 0, by: NSSize(width: 9000, height: 0), room: NSSize(width: 400, height: 900)); need(huge == 2, "it should fit on the screen: \(huge)")
    _ = pull(1, 0, 100, 0); need(w.panel.backingScaleFactor / w.k == NSPanel().backingScaleFactor && w.host.frame.size == NSSize(width: 300, height: 150), "what is in it should be drawn again at its size")
    let held = w.grips.map(\.frame); need(held.allSatisfy { NSRect(x: 0, y: 0, width: 300, height: 150).contains($0) } && !held.indices.contains { i in held.indices.contains { $0 > i && held[$0].intersects(held[i]) } }, "the grips should sit at the rim, side by side: \(held)")
    let g = w.grips[1], e = NSEvent.mouseEvent(with: .mouseMoved, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!
    w.panel.setFrameOrigin(NSPoint(x: -9000, y: 0)); g.mouseEntered(with: e); let lit = g.hover; g.updateTrackingAreas(); need(lit && !g.hover, "a side should not stay lit when the pointer is somewhere else")
    w.reset(); need(w.panel.frame == NSRect(x: 7, y: 9, width: 200, height: 100) && w.k == 1, "it should go back to its place and size")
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
        checkSizes(); return check(a[2])
    }
    wall = Wall.read()
    if let wall, wall.theme != "yours", wall.stops.count == phases.count { for i in phases.indices { phases[i].start = wall.stops[i].start! } }   // the day goes by the wallpaper that is on
    let delegate = make(); app.delegate = delegate; app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
