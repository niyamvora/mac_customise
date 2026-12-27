// The sign on Kamkhoi's desktop: the pup at a window. A click brings the next painting, and the pup ducks and comes up in another mood. Compiled together with ../../../shared/desk.swift.
// Kamkhoi                              run
// Kamkhoi --check <folder> <time>…     test, and draw the sign for every painting
import SwiftUI

let ink = Color(0x2A2E35), paper = Color(0xFBF3E0), yellow = Color(0xF4AC45), blendTime = 1.5   // seconds for one painting to turn into the next: they are different scenes, so not too slowly

/// The starts have to match the times in `paintings` in the theme script; the build checks it. `sun` is where it stands, measured from the middle of the window.
struct Phase: Equatable { let name, painting: String; var start: Int; let mood: String, sky, light: Color, sun: CGSize }
var phases = [Phase(name: "Morning", painting: "morning", start: 6 * 60, mood: "awake", sky: Color(0xF6DDB4), light: yellow, sun: CGSize(width: -53, height: 6)),
              Phase(name: "Afternoon", painting: "general", start: 11 * 60, mood: "asleep", sky: Color(0xA9C8D8), light: yellow, sun: CGSize(width: 0, height: -17)),
              Phase(name: "Evening", painting: "evening", start: 17 * 60 + 15, mood: "happy", sky: Color(0xEB9A78), light: Color(0xE1604C), sun: CGSize(width: 53, height: 11)),
              Phase(name: "Night", painting: "night", start: 21 * 60, mood: "asleep", sky: Color(0x34415F), light: Color(0xE1604C), sun: CGSize(width: 60, height: 60))]

func picture(_ name: String) -> NSImage { NSImage(contentsOf: Bundle.main.resourceURL!.appending(path: "pup/\(name).png")) ?? NSImage() }
let pup = Dictionary(uniqueKeysWithValues: ["awake", "asleep", "happy", "paws"].map { ($0, picture($0)) })

struct WindowSign: View {
    let m: Moment, flip: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    /// One of the drawings from icons/look.swift. They are 1024 wide and meet the window's edge at 430.
    private func drawing(_ name: String) -> some View { Image(nsImage: pup[name]!).resizable().interpolation(.high).frame(width: 138, height: 138).offset(y: 69 - 58) }
    var body: some View {
        let p = m.look, night = p.name == "Night", name = m.yours ? "Your picture" : p.name, shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        VStack(spacing: 0) {
            Color.clear.frame(height: 68).overlay {
                ZStack {
                    p.sky
                    ForEach(0..<4) { s in Circle().fill(paper).frame(width: 3, height: 3).offset(x: [-28.0, 49, 58, 41][s], y: [-24.0, -19, -3, 9][s]) }.opacity(night ? 1 : 0)
                    Circle().fill(p.light).overlay(Circle().strokeBorder(ink, lineWidth: 2.5)).frame(width: 23, height: 23).offset(p.sun)
                    Circle().fill(paper).overlay(Circle().fill(Color(0xE3CD9C)).frame(width: 6, height: 6).offset(x: 3, y: -2)).overlay(Circle().strokeBorder(ink, lineWidth: 2.5)).frame(width: 21, height: 21).offset(x: night ? -52 : -70, y: night ? -13 : 60)
                }.animation(calm ? nil : .spring(duration: 1.1, bounce: 0.2), value: p.name)
            }.overlay(alignment: .bottom) {
                ZStack {
                    ForEach(["awake", "asleep", "happy"], id: \.self) { mood in
                        let up = mood == p.mood
                        drawing(mood).offset(y: up ? 0 : 72).animation(calm ? nil : up ? .spring(duration: 0.6, bounce: 0.35).delay(0.2) : .easeIn(duration: 0.2), value: p.name)
                    }
                }.frame(height: 0)
            }.clipped()
            VStack(spacing: -1) {
                Text(name).font(.system(size: 14, weight: .heavy, design: .rounded))
                Text("until \(clock(nextChange(after: m.date)))").font(.system(size: 10.5, weight: .semibold, design: .rounded)).opacity(0.7)
            }.animation(.easeInOut(duration: 0.3), value: name).padding(.top, 11).frame(width: 150, height: 50).background(paper)
                .overlay(alignment: .top) { ink.frame(height: 3).overlay { drawing("paws").offset(y: -2.5) }.transaction { $0.animation = nil } }
        }.frame(width: 150).clipShape(shape).overlay(shape.strokeBorder(ink, lineWidth: 3)).foregroundStyle(ink)
            .accessibilityElement().accessibilityLabel("Next painting").accessibilityValue(name).accessibilityAddTraits(.isButton).accessibilityAction(.default, flip)
    }
}

/// The widgets, and where they sit until you drag them somewhere else.
let homes: Desk.Homes = [("sign", "Painting switch", { s, z in NSPoint(x: s.minX + 48, y: s.maxY - 24 - z.height) }),
                         ("practice", "Practice", { s, z in NSPoint(x: s.minX + 48, y: s.maxY - 24 - 118 - 14 - z.height) })]
let forest = PracticeLook(accent: Color(0x3D6655), corner: 22)   // the park's fence
/// All of the sign is one button, and it can be dragged to another place.
final class SignHost<V: View>: ClickThroughHost<V> {
    var click: () -> Void = {}
    private var grip = NSPoint.zero, dragged = false
    override var mouseDownCanMoveWindow: Bool { false }   // it moves the window itself, to tell a drag from a click
    override func mouseDown(with e: NSEvent) { grip = e.locationInWindow; dragged = false }
    override func mouseDragged(with e: NSEvent) {
        let x = e.locationInWindow.x - grip.x, y = e.locationInWindow.y - grip.y
        guard let w = window, dragged || hypot(x, y) > 4 else { return }
        dragged = true; w.setFrameOrigin(NSPoint(x: w.frame.minX + x, y: w.frame.minY + y))
    }
    override func mouseUp(with e: NSEvent) { if !dragged { click() } }
}

final class App: Desk, NSApplicationDelegate {
    // ponytail: main screen only; one sign and one backdrop for every NSScreen if an external display needs them
    let sky = Sky(), wallpaper = Backdrop(), practice = Practice()
    var over: NSPanel?
    func applicationDidFinishLaunching(_ n: Notification) {
        add("sign", Live(sky: sky) { [sky] in WindowSign(m: $0, flip: sky.flip) }, in: { [sky] in let h = SignHost(rootView: $0); h.click = sky.flip; return h })
        practice.live(in: add("practice", PracticeSign(p: practice, look: forest)))
        let over = desktopPanel("wallpaper", wallpaper, screen.frame.size); self.over = over
        over.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) - 1); over.ignoresMouseEvents = true   // under Finder's icons, and the clicks are Finder's too
        let fit = { [unowned self] in over.setFrame(screen.frame, display: true) }; fit()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in fit() }
        over.orderFront(nil); refresh()
        sky.paint = wallpaper.show; sky.start()
    }
}

@MainActor func check(_ dir: String) {
    for (name, image) in pup { need(image.size.width > 0, "the picture of the pup called \(name) is missing") }
    // a click counts, a drag only moves the sign. The panel stays out of sight
    let host = SignHost(rootView: paper.frame(width: 150, height: 112)), p = desktopPanel("test", host, host.fittingSize)
    var clicks = 0; host.click = { clicks += 1 }
    func mouse(_ kind: NSEvent.EventType, _ x: Double, _ y: Double) -> NSEvent { NSEvent.mouseEvent(with: kind, location: NSPoint(x: x, y: y), modifierFlags: [], timestamp: 0, windowNumber: p.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
    host.mouseDown(with: mouse(.leftMouseDown, 50, 50)); host.mouseDragged(with: mouse(.leftMouseDragged, 51, 52)); host.mouseUp(with: mouse(.leftMouseUp, 51, 52))
    need(clicks == 1 && p.frame.origin == .zero, "a click with a shaky hand should count and leave the sign where it is")
    host.mouseDown(with: mouse(.leftMouseDown, 50, 50)); host.mouseDragged(with: mouse(.leftMouseDragged, 80, 40)); host.mouseUp(with: mouse(.leftMouseUp, 50, 50))
    need(clicks == 1 && p.frame.origin == NSPoint(x: 30, y: -10), "a drag should move the sign and not count as a click")
    let noon = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 14, minute: 5))!
    checkPractice()
    for p in phases { png(WindowSign(m: Moment(noon, look: p), flip: {}), "\(dir)/\(p.painting)-sign.png"); for page in practicePages() { png(PracticeSign(p: page.p, look: forest), "\(dir)/\(p.painting)-practice\(page.name).png") } }
    png(WindowSign(m: Moment(noon, yours: true), flip: {}), "\(dir)/yours-sign.png")
    list(homes, dir)
    print("check passed")
}

@main enum Main { @MainActor static func main() { launch(App(), check: check) } }
