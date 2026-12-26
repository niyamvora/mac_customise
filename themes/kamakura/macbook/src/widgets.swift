// Desktop widgets that sit between the wallpaper and your windows, plus the vending machine launcher.
// widgets                      run
// widgets --check <dir>        assert the schedule and render every widget at four times of day
import AppKit
import AVFoundation
import CoreLocation
import IOKit.ps
import SwiftUI

extension Color { init(_ h: Int) { self.init(.sRGB, red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) } }
let ink = Color(0x2A2E35), cream = Color(0xF4E6BC), paper = Color(0xF8F1E3), yellow = Color(0xF0A530)
let red = Color(0xCF4A3C), green = Color(0x2F7D5B), night = Color(0x28375C)

// MARK: time of day. Starts match the wallpaper's schedule in wallpaper.swift.
struct Phase: Equatable { let name, kanji, symbol: String; let start: Int; var painting: String { name == "Afternoon" ? "general" : name.lowercased() } }
let phases = [Phase(name: "Morning", kanji: "朝", symbol: "sunrise.fill", start: 6 * 60),
              Phase(name: "Afternoon", kanji: "昼", symbol: "sun.max.fill", start: 11 * 60),
              Phase(name: "Evening", kanji: "夕方", symbol: "sunset.fill", start: 17 * 60 + 15),
              Phase(name: "Night", kanji: "夜", symbol: "moon.stars.fill", start: 19 * 60 + 30)]

struct Moment {
    let date: Date, now, prev, next: Phase, progress: Double, look: Phase   // look = the painting on show, normally `now`
    init(_ date: Date, look: Phase? = nil) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date), m = c.hour! * 60 + c.minute!
        let i = phases.lastIndex { $0.start <= m } ?? 3   // before 6:00 is still last night
        now = phases[i]; prev = phases[(i + 3) % 4]; next = phases[(i + 1) % 4]; self.date = date; self.look = look ?? now
        let day = 1440, length = (next.start - now.start + day) % day
        progress = Double((m - now.start + day) % day) / Double(length)
    }
    var dark: Bool { look.name == "Night" }
    var board: Color { dark ? night : paper }
    var text: Color { dark ? cream : ink }
}

func nextChange(after d: Date) -> Date { phases.map { Calendar.current.nextDate(after: d, matching: DateComponents(hour: $0.start / 60, minute: $0.start % 60), matchingPolicy: .nextTime)! }.min()! }

/// The painting on show. Follows the schedule; the switch on the weather sign steps ahead, and the next scheduled change puts it back.
let blendTime = 4.0   // seconds for one painting to turn into the next
final class Sky: ObservableObject {
    @Published private(set) var pick: Phase?   // nil = on schedule
    var paint: (Phase, Bool) -> Void = { _, _ in }   // painting to show, true = back on schedule
    private let store = UserDefaults.standard
    func start() {
        pick = phases.first { $0.name == store.string(forKey: "pick") }
        tick(); Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.tick() }.tolerance = 5
    }
    private func tick() { if pick != nil, Date() >= store.object(forKey: "until") as? Date ?? .distantPast { set(nil) } }
    func flip() { let now = Moment(Date()).now, next = phases[(phases.firstIndex(of: pick ?? now)! + 1) % 4]; set(next == now ? nil : next) }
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

func clock(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }   // follows the Mac's 12/24-hour setting

struct Board: ViewModifier {
    let m: Moment
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content.background(m.board).clipShape(shape).overlay(shape.strokeBorder(ink, lineWidth: 3)).foregroundStyle(m.text)
    }
}

// MARK: 1. station name board: the clock is the station, the tram marker runs to the next time of day
struct StationSign: View {
    let m: Moment
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: m.now.symbol).font(.system(size: 24, weight: .bold)).foregroundStyle(ink)
                    .frame(width: 54, height: 54).background(m.dark ? cream : yellow, in: Circle()).overlay(Circle().strokeBorder(ink, lineWidth: 3))
                VStack(alignment: .leading, spacing: -4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(clock(m.date).filter { !$0.isLetter }.trimmingCharacters(in: .whitespaces)).font(.system(size: 54, weight: .heavy, design: .rounded).monospacedDigit())
                        Text(clock(m.date).filter(\.isLetter))   // AM/PM, empty on 24-hour Macs
                            .font(.system(size: 20, weight: .heavy, design: .rounded)).opacity(0.8)
                    }.fixedSize()
                    Text("\(m.now.kanji)  \(m.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))").font(.system(size: 14, weight: .semibold, design: .rounded)).opacity(0.8)
                }
                Spacer(minLength: 0)
            }.padding(.horizontal, 20).frame(height: 116)
            ZStack {
                green
                GeometryReader { g in
                    let x = 24 + (g.size.width - 48) * m.progress
                    Capsule().fill(cream).frame(width: g.size.width - 40, height: 4).position(x: g.size.width / 2, y: 13)
                    RoundedRectangle(cornerRadius: 4).fill(yellow).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(ink, lineWidth: 2))
                        .frame(width: 24, height: 13).position(x: x, y: 13)
                }
                HStack {
                    Text("◀ \(m.prev.name)"); Spacer()
                    Text("\(m.next.name) \(clock(Calendar.current.startOfDay(for: m.date) + Double(m.next.start * 60))) ▶")
                }.font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(paper).padding(.horizontal, 20).padding(.top, 20)
            }.frame(height: 52).overlay(alignment: .top) { ink.frame(height: 3) }
        }.frame(width: 372).modifier(Board(m: m)).accessibilityElement(children: .combine)
    }
}

// MARK: 2. battery tram: ten windows, one lit per 10%; pantograph goes up when plugged in
struct Battery {
    var percent = 100, plugged = true
    static func read() -> Battery? {
        let blob = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        for s in IOPSCopyPowerSourcesList(blob).takeRetainedValue() as [CFTypeRef] {
            guard let d = IOPSGetPowerSourceDescription(blob, s)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType, let p = d[kIOPSCurrentCapacityKey] as? Int else { continue }
            return Battery(percent: p, plugged: d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}

struct BatteryTram: View {
    let m: Moment, b: Battery
    var body: some View {
        Canvas { c, _ in
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ fill: Color, _ line: CGFloat = 2.5) {
                let p = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous)
                c.fill(p, with: .color(fill)); if line > 0 { c.stroke(p, with: .color(ink), lineWidth: line) }
            }
            func line(_ pts: [CGPoint], _ w: CGFloat, _ color: Color = ink) {
                var p = Path(); p.addLines(pts); c.stroke(p, with: .color(color), style: .init(lineWidth: w, lineCap: .round, lineJoin: .round))
            }
            let wire = m.dark ? cream.opacity(0.7) : ink
            line([CGPoint(x: 3, y: 14), CGPoint(x: 369, y: 14)], 1.5, wire)
            line(b.plugged ? [CGPoint(x: 168, y: 34), CGPoint(x: 182, y: 25), CGPoint(x: 170, y: 15)] : [CGPoint(x: 168, y: 34), CGPoint(x: 190, y: 30), CGPoint(x: 172, y: 28)], 3, wire)
            line(b.plugged ? [CGPoint(x: 158, y: 15), CGPoint(x: 182, y: 15)] : [CGPoint(x: 160, y: 28), CGPoint(x: 184, y: 28)], 3, wire)
            for x in [62.0, 96, 262, 296] { box(x, 84, 16, 16, 8, Color(0x6E7078)) }
            line([CGPoint(x: 3, y: 102), CGPoint(x: 369, y: 102)], 3, m.dark ? cream.opacity(0.7) : Color(0x7A5A48))
            box(22, 33, 328, 56, 13, green)                                    // body
            c.fill(Path(CGRect(x: 23.5, y: 45, width: 325, height: 24)), with: .color(cream))
            c.fill(Path(CGRect(x: 23.5, y: 74, width: 325, height: 2)), with: .color(yellow))
            let lit = Int((Double(b.percent) / 10).rounded(.up)), low = b.percent <= 20
            for i in 0..<10 { box(36 + CGFloat(i) * 23, 47, 18, 20, 4, i < lit ? (low ? red : yellow) : Color(0x59606B), 2) }
            box(272, 41, 68, 28, 6, ink, 0)                                    // destination sign
            c.draw(Text("\(b.percent)%").font(.system(size: 18, weight: .heavy, design: .rounded).monospacedDigit()).foregroundColor(low ? Color(0xFF8A75) : yellow), at: CGPoint(x: 306, y: 55))
            box(336, 76, 9, 7, 3, b.plugged ? yellow : paper, 1.5)
        }
        .frame(width: 372, height: 112).modifier(Board(m: m))
        .accessibilityElement().accessibilityLabel("Battery \(b.percent) percent, \(b.plugged ? "plugged in" : "on battery")")
    }
}

// MARK: 3. calendar: today is the red crossing lamp
struct MonthCard: View {
    let m: Moment
    var body: some View {
        let cal = Calendar.current, today = cal.component(.day, from: m.date)
        let first = cal.date(from: cal.dateComponents([.year, .month], from: m.date))!
        let blanks = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let days = cal.range(of: .day, in: .month, for: m.date)!.count
        let names = (0..<7).map { cal.veryShortStandaloneWeekdaySymbols[($0 + cal.firstWeekday - 1) % 7] }
        VStack(spacing: 0) {
            HStack { Text(m.date, format: .dateTime.month(.wide)); Spacer(); Text("\(cal.component(.month, from: m.date))月") }
                .font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(paper).padding(.horizontal, 16)
                .frame(height: 38).background(green).overlay(alignment: .bottom) { ink.frame(height: 3) }
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow { ForEach(0..<7, id: \.self) { Text(names[$0]).opacity(0.6).frame(width: 27, height: 20) } }
                ForEach(0..<6, id: \.self) { w in
                    GridRow {
                        ForEach(0..<7, id: \.self) { d in
                            let n = w * 7 + d - blanks + 1
                            Text((1...days).contains(n) ? "\(n)" : " ").foregroundStyle(n == today ? paper : m.text)
                                .frame(width: 27, height: 20)
                                .background { if n == today { Circle().fill(red).overlay(Circle().strokeBorder(ink, lineWidth: 2)).frame(width: 23, height: 23) } }
                        }
                    }
                }
            }.font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit()).padding(.top, 5).padding(.bottom, 7)
        }.frame(width: 212, height: 190).modifier(Board(m: m)).accessibilityElement().accessibilityLabel(m.date.formatted(date: .complete, time: .omitted))
    }
}

// MARK: 4. weather. Nothing is sent until you click it; then only a position rounded to about 11 km goes to open-meteo.com
struct Forecast: Decodable {
    struct Now: Decodable { let temperature_2m: Double, weather_code: Int, is_day: Int }
    struct Day: Decodable { let temperature_2m_max: [Double], temperature_2m_min: [Double] }
    let current: Now, daily: Day
    var look: (symbol: String, text: String) {
        let day = current.is_day == 1
        switch current.weather_code {
        case 0: return (day ? "sun.max.fill" : "moon.stars.fill", "Clear")
        case 1, 2: return (day ? "cloud.sun.fill" : "cloud.moon.fill", "Partly cloudy")
        case 3: return ("cloud.fill", "Cloudy")
        case 45, 48: return ("cloud.fog.fill", "Fog")
        case 71...77, 85, 86: return ("cloud.snow.fill", "Snow")
        case 95...: return ("cloud.bolt.rain.fill", "Thunderstorm")
        case 51...57: return ("cloud.drizzle.fill", "Drizzle")
        default: return ("cloud.rain.fill", "Rain")
        }
    }
}

final class Weather: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var forecast: Forecast?
    @Published var note = "Click for weather"
    private let place = CLLocationManager()
    private var timer: Timer?
    func start() {
        place.delegate = self; place.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        refresh()   // the "authorization changed" callback does not arrive at launch when started at login
        timer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in self?.refresh() }
    }
    func refresh() { if place.authorizationStatus == .authorizedAlways { place.requestLocation() } }
    func tapped() {
        switch place.authorizationStatus {
        case .notDetermined: place.requestWhenInUseAuthorization()
        case .authorizedAlways: refresh()
        default: NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
        }
    }
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        if m.authorizationStatus == .denied || m.authorizationStatus == .restricted { note = "Location is off" }
        refresh()
    }
    func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { if forecast == nil { note = "Can't find location" } }
    func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        guard let c = l.last?.coordinate else { return }
        let url = URL(string: String(format: "https://api.open-meteo.com/v1/forecast?latitude=%.1f&longitude=%.1f&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min&forecast_days=1&timezone=auto", c.latitude, c.longitude))!
        URLSession.shared.dataTask(with: url) { data, _, _ in
            let f = data.flatMap { try? JSONDecoder().decode(Forecast.self, from: $0) }
            DispatchQueue.main.async { if let f { self.forecast = f } else if self.forecast == nil { self.note = "Weather offline" } }
        }.resume()
    }
}
func degrees(_ c: Double) -> String { Measurement(value: c, unit: UnitTemperature.celsius).formatted(.measurement(width: .narrow, usage: .weather, hidesScaleName: true, numberFormatStyle: .number.precision(.fractionLength(0)))) }

struct WeatherSign: View {
    let m: Moment, f: Forecast?, note: String, tap: () -> Void, flip: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            SkySwitch(look: m.look, flip: flip)
            Button(action: tap) {
                VStack(alignment: .leading, spacing: 0) {
                    if let f {
                        HStack(spacing: 7) {
                            Text(degrees(f.current.temperature_2m)).font(.system(size: 34, weight: .heavy, design: .rounded).monospacedDigit())
                            Image(systemName: f.look.symbol).font(.system(size: 17, weight: .bold))
                        }
                        Text("\(f.look.text)  ↑\(degrees(f.daily.temperature_2m_max.first ?? 0)) ↓\(degrees(f.daily.temperature_2m_min.first ?? 0))").font(.system(size: 12, weight: .semibold, design: .rounded)).opacity(0.8).lineLimit(1).minimumScaleFactor(0.8)
                    } else {
                        Text(note).font(.system(size: 14, weight: .heavy, design: .rounded))
                        Text("Uses your rough location").font(.system(size: 11, weight: .semibold, design: .rounded)).opacity(0.7)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.padding(.horizontal, 14).frame(width: 264, height: 90).modifier(Board(m: m))
    }
}
/// A small window on the bay: the sun crosses, sinks into the sea, and the moon comes up. Click for the next painting.
struct SkySwitch: View {
    let look: Phase, flip: () -> Void
    var body: some View {
        let i = phases.firstIndex(of: look)!
        let sun = [CGSize(width: -17, height: 5), CGSize(width: 0, height: -7), CGSize(width: 17, height: 6), CGSize(width: 24, height: 40)][i]
        Button(action: flip) {
            ZStack {
                [Color(0xF6D9C0), Color(0xA9C8D8), Color(0xE98F5E), night][i]
                ForEach(0..<4) { s in Circle().fill(cream).frame(width: 3, height: 3).offset(x: [-20.0, 19, -9, 24][s], y: [-6.0, -11, -14, 1][s]) }.opacity(i == 3 ? 1 : 0)
                Capsule().fill(paper).frame(width: 20, height: 6).offset(x: [14.0, -17, -16, -46][i], y: [-9.0, -3, -10, -10][i])
                Circle().fill(i == 2 ? red : yellow).overlay(Circle().strokeBorder(ink, lineWidth: 2.5)).frame(width: 22, height: 22).offset(sun)
                Circle().fill(cream).overlay(Circle().fill(Color(0xD9C48F)).frame(width: 6, height: 6).offset(x: 3, y: -2)).overlay(Circle().strokeBorder(ink, lineWidth: 2.5)).frame(width: 20, height: 20).offset(x: i == 3 ? 2 : -20, y: i == 3 ? -5 : 40)
                ZStack(alignment: .top) { i == 3 ? Color(0x1B2745) : Color(0x4F8A8B); ink.frame(height: 2.5) }.frame(height: 14).offset(y: 18)
            }.frame(width: 74, height: 46).clipShape(Capsule()).overlay(Capsule().strokeBorder(i == 3 ? cream.opacity(0.85) : ink, lineWidth: 3)).contentShape(Capsule())
                .animation(.spring(duration: 1.1, bounce: 0.25), value: i)
        }.buttonStyle(.plain).accessibilityLabel("Next time of day").accessibilityValue(look.name)
    }
}

// MARK: 5. now playing: the barber pole turns while Spotify or Music plays. Hidden when neither is open.
final class NowPlaying: ObservableObject {
    @Published var title = ""
    @Published var artist = ""
    @Published var app = ""
    @Published var playing = false
    @Published var visible = true
    var changed: () -> Void = {}
    func start() {
        for (name, app) in [("com.spotify.client.PlaybackStateChanged", "Spotify"), ("com.apple.Music.playerInfo", "Music")] {
            DistributedNotificationCenter.default().addObserver(forName: .init(name), object: nil, queue: .main) { [weak self] n in
                guard let self, let i = n.userInfo else { return }
                let state = i["Player State"] as? String
                title = i["Name"] as? String ?? ""; artist = i["Artist"] as? String ?? ""
                playing = state == "Playing"; self.app = state == "Stopped" || title.isEmpty ? "" : app
                changed()
            }
        }
    }
    func toggle() {   // macOS asks once whether Tanaka may control the player
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); p.arguments = ["-e", "tell application \"\(app)\" to playpause"]; try? p.run()
    }
}

struct BarberPole: View {
    let turning: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 12, paused: !turning)) { t in
            Canvas { c, z in
                let shift = turning ? t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2) / 2 * 48 : 0
                for (i, color) in (0..<12).map({ ($0, [Color(0xCF4A3C), paper, Color(0x3F62A6), paper][$0 % 4]) }) {
                    let y = CGFloat(i) * 12 - 48 + shift
                    var p = Path(); p.addLines([CGPoint(x: 0, y: y + 14), CGPoint(x: z.width, y: y), CGPoint(x: z.width, y: y + 12), CGPoint(x: 0, y: y + 26)]); p.closeSubpath()
                    c.fill(p, with: .color(color))
                }
            }
        }.frame(width: 20, height: 52).clipShape(RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(ink, lineWidth: 2.5))
    }
}

struct PlayingSign: View {
    let m: Moment, title: String, artist: String, playing: Bool, turning: Bool, tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 12) {
                BarberPole(turning: turning)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 14, weight: .heavy, design: .rounded))
                    Text(artist).font(.system(size: 12, weight: .semibold, design: .rounded)).opacity(0.75)
                }.lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: playing ? "pause.fill" : "play.fill").font(.system(size: 14, weight: .bold))
            }.padding(.horizontal, 16).frame(width: 264, height: 74).contentShape(Rectangle())
        }.buttonStyle(.plain).modifier(Board(m: m)).accessibilityLabel("\(playing ? "Pause" : "Play") \(title), \(artist)")
    }
}

// MARK: 6. vending machine: apps are cans, folders are lockers underneath
struct Slot: Identifiable { let id: String, label: String, icon: NSImage? }
struct Locker: Identifiable { let id: String; var icon: NSImage?; var members: [Slot] }
struct Stock { var cans: [Slot] = [], lockers: [Locker] = [] }

func loadStock(_ dir: URL) -> Stock {
    func rows(_ file: String) -> [[String]] {
        ((try? String(contentsOf: dir.appending(path: file), encoding: .utf8)) ?? "").split(separator: "\n").filter { !$0.hasPrefix("#") }
            .map { $0.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) } }.filter { $0.count > 3 && !$0[3].isEmpty }
    }
    var stock = Stock()
    stock.cans = rows("apps.txt").compactMap { r in
        ["/Applications", "/System/Applications", "/System/Applications/Utilities"].map { "\($0)/\(r[0]).app" }.first { FileManager.default.fileExists(atPath: $0) }
            .map { Slot(id: $0, label: r[3], icon: NSImage(contentsOf: dir.appending(path: "cans/\(r[0]).png"))) }
    }
    for r in rows("folders.txt") {
        let icon = NSImage(contentsOf: dir.appending(path: "folders/\(r[0].replacingOccurrences(of: "/", with: "_")).png"))
        let i = stock.lockers.firstIndex { $0.id == r[3] } ?? { stock.lockers.append(Locker(id: r[3], icon: icon, members: [])); return stock.lockers.count - 1 }()
        if !r[0].hasPrefix("@") { stock.lockers[i].members.append(Slot(id: (r[0] as NSString).expandingTildeInPath, label: (r[0] as NSString).lastPathComponent, icon: icon)) }
    }
    stock.lockers.removeAll { $0.members.isEmpty }   // a group whose folders this Mac doesn't have
    return stock
}

struct Door: View {
    let label: String, icon: NSImage?, count: Int, action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                if let icon { Image(nsImage: icon).resizable().interpolation(.high).frame(width: 52, height: 52).offset(y: hover ? -3 : 0) }
                Text(label).font(.system(size: 10.5, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity).frame(height: 78)
            .background(hover ? yellow.opacity(0.5) : ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(ink, lineWidth: 1.5))
            .overlay(alignment: .topTrailing) {
                if count > 1 { Text("\(count)").font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(paper).padding(.horizontal, 5).padding(.vertical, 1).background(red, in: Capsule()).overlay(Capsule().strokeBorder(ink, lineWidth: 1.5)).offset(x: 4, y: -5) }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hover = $0 }.animation(.easeOut(duration: 0.12), value: hover)
        .accessibilityLabel(count > 1 ? "\(label), \(count) folders" : "Open \(label)")
    }
}

struct Can: View {
    let s: Slot, running: Bool, dropped: Bool, action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Group { if let i = s.icon { Image(nsImage: i).resizable().interpolation(.high).frame(width: 138, height: 138) } }
                    .frame(width: 66, height: 108).clipped()
                    .offset(y: dropped ? 90 : hover ? -5 : 0).opacity(dropped ? 0 : 1)
                HStack(spacing: 4) {
                    Circle().fill(running ? Color(0x4FC07F) : Color(0x59606B)).frame(width: 6, height: 6)
                    Text(s.label).font(.system(size: 10.5, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8)
                }.foregroundStyle(cream).padding(.horizontal, 7).frame(width: 86, height: 20).background(hover ? green : ink, in: Capsule())
            }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hover = $0 }.animation(.easeOut(duration: 0.12), value: hover).animation(.easeIn(duration: 0.22), value: dropped)
        .accessibilityLabel("\(s.label)\(running ? ", running" : "")")
    }
}

struct Machine: View {
    let m: Moment, stock: Stock, running: Set<String>, open: (String) -> Void
    @State var group: String?
    @State private var dropped: String?
    var body: some View {
        let glass = m.dark ? Color(0xF6EBC4) : Color(0xCFE3E6)
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("TANAKA").font(.system(size: 22, weight: .black, design: .rounded)); Text("自動販売機").font(.system(size: 13, weight: .bold)).opacity(0.85)
                Spacer(); Text("esc to close").font(.system(size: 12, weight: .bold, design: .rounded)).opacity(0.8)
            }.foregroundStyle(paper).padding(.horizontal, 22).frame(height: 48).background(green).overlay(alignment: .bottom) { ink.frame(height: 3) }
            ZStack(alignment: .top) {
                glass
                Path { p in for (x, w) in [(260.0, 120.0), (410, 34)] { p.addLines([CGPoint(x: x, y: 0), CGPoint(x: x + w, y: 0), CGPoint(x: x + w - 250, y: 452), CGPoint(x: x - 250, y: 452)]); p.closeSubpath() } }.fill(.white.opacity(0.35))
                if let g = stock.lockers.first(where: { $0.id == group }) {
                    VStack(alignment: .leading, spacing: 14) {
                        Button { group = nil } label: { Label(g.id, systemImage: "chevron.left").font(.system(size: 17, weight: .heavy, design: .rounded)).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Back to apps")
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 12) {
                            ForEach(g.members) { f in Door(label: f.label, icon: f.icon, count: 1) { open(f.id) } }
                        }
                    }.padding(20)
                } else {
                    VStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { row in
                            HStack(spacing: 0) {
                                ForEach(stock.cans.dropFirst(row * 6).prefix(6)) { s in
                                    Can(s: s, running: running.contains(s.id), dropped: dropped == s.id) {
                                        dropped = s.id; DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { open(s.id) }
                                    }
                                }
                            }.frame(height: 150).overlay(alignment: .bottom) { ink.opacity(0.25).frame(height: 2) }
                        }
                    }.padding(.horizontal, 12)
                }
            }.frame(height: 452).clipped().overlay(alignment: .bottom) { ink.frame(height: 3) }
            HStack(spacing: 8) {
                ForEach(stock.lockers) { l in Door(label: l.id, icon: l.icon, count: l.members.count) { if l.members.count > 1 { group = l.id } else if let f = l.members.first { open(f.id) } } }
            }.padding(14)
        }
        .foregroundStyle(ink).frame(width: 640).background(Color(0xEADFC0))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(ink, lineWidth: 4))
    }
}

/// The visible way in: a sign on the desktop with the first three cans on it.
struct VendingSign: View {
    let m: Moment, cans: [Slot], tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 14) {
                HStack(spacing: -3) {
                    ForEach(cans.prefix(3)) { s in if let i = s.icon { Image(nsImage: i).resizable().interpolation(.high).frame(width: 66, height: 66).frame(width: 31, height: 52).clipped() } }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Apps & folders").font(.system(size: 15, weight: .heavy, design: .rounded))
                    Text("自動販売機").font(.system(size: 11, weight: .semibold)).opacity(0.75)
                }
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .black)).foregroundStyle(paper).frame(width: 26, height: 26).background(green, in: Circle()).overlay(Circle().strokeBorder(ink, lineWidth: 2))
            }.padding(.horizontal, 16).frame(height: 74).contentShape(Rectangle())
        }.buttonStyle(.plain).fixedSize().modifier(Board(m: m)).accessibilityLabel("Open apps and folders")
    }
}

// MARK: 7. tram alarm: a timetable sign calls the tram, and the painting plays it
/// Part of a clip's own sound, brought up to `peak`: the clips are recorded quietly.
func sound(of clip: String, _ from: Double, _ to: Double, peak: Float) throws -> AVAudioPlayer {
    let f = try AVAudioFile(forReading: Bundle.main.resourceURL!.appending(path: "train_\(clip).mp4")), rate = f.processingFormat.sampleRate, n = AVAudioFrameCount((to - from) * rate)
    guard let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: n), let ch = b.floatChannelData else { throw CocoaError(.fileReadCorruptFile) }
    f.framePosition = AVAudioFramePosition(from * rate); try f.read(into: b, frameCount: n)
    let all = (0..<Int(b.format.channelCount)).map { UnsafeMutableBufferPointer(start: ch[$0], count: Int(b.frameLength)) }
    let top = all.flatMap { $0 }.reduce(Float(0.001)) { max($0, abs($1)) }
    for c in all { for i in c.indices { c[i] *= peak / top } }
    let wav = URL.temporaryDirectory.appending(path: "tanaka-\(UUID()).wav"); defer { try? FileManager.default.removeItem(at: wav) }
    try { try AVAudioFile(forWriting: wav, settings: b.format.settings.filter { $0.key != AVLinearPCMIsNonInterleaved }).write(from: b) }()   // closed, so complete, before it is read back
    return try AVAudioPlayer(data: Data(contentsOf: wav))
}
/// One step on the sign's wheels: hours by 60, minutes to the next 5.
func turned(_ minute: Int, by d: Int) -> Int {
    let off = minute % 5, to = abs(d) == 60 || off == 0 ? minute + d : d > 0 ? minute - off + 5 : minute - off
    return (to + 1440) % 1440
}

final class Tram: ObservableObject {
    enum Place { case away, coming, here, leaving }
    @Published private(set) var place = Place.away { didSet { moved(place) } }
    @Published private(set) var alarm: Date? { didSet { store.set(alarm, forKey: "alarm"); wait() } }
    @Published private(set) var dial = UserDefaults.standard.object(forKey: "dial") as? Int ?? 18 * 60 { didSet { store.set(dial, forKey: "dial") } }   // minute of the day on the sign
    var moved: (Place) -> Void = { _ in }, evening: () -> Bool = { true }   // is the evening painting on show?
    private let view: NSView, store = UserDefaults.standard
    private var timer: Timer?, awake: NSObjectProtocol?, sounds: [AVAudioPlayer] = [], dismissed = false
    init(on view: NSView) { self.view = view }

    func start() {
        alarm = store.object(forKey: "alarm") as? Date   // survives a restart
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.wait() }
    }
    func turn(_ d: Int) { dial = turned(dial, by: d); set() }
    func toggle() { if alarm == nil { set() } else { alarm = nil } }
    func call(_ minutes: Double) {
        guard minutes > 0 else { return ring() }
        let d = Date() + minutes * 60, c = Calendar.current.dateComponents([.hour, .minute], from: d)
        dial = c.hour! * 60 + c.minute!; alarm = d
    }
    /// Sends a waiting tram on its way. While it is still rolling in, only silences it; it then leaves without waiting.
    func dismiss() { if place != .here { sounds.forEach { $0.volume = 0 } }; dismissed = true }

    private func set() { alarm = Calendar.current.nextDate(after: Date(), matching: DateComponents(hour: dial / 60, minute: dial % 60), matchingPolicy: .nextTime) }
    private func wait() {
        timer?.invalidate(); timer = nil
        if let awake { ProcessInfo.processInfo.endActivity(awake) }; awake = nil
        guard let alarm else { return }
        guard alarm > Date() - 600 else { self.alarm = nil; return }   // the Mac slept through it
        // Keeps the Mac from dozing off during a short countdown; for a longer one it only keeps this app on time.
        awake = ProcessInfo.processInfo.beginActivity(options: alarm < Date() + 1800 ? .userInitiated : .userInitiatedAllowingIdleSystemSleep, reason: "Tram alarm")
        let t = Timer(fire: max(alarm, Date()), interval: 0, repeats: false) { [weak self] _ in self?.alarm = nil; self?.ring() }
        RunLoop.main.add(t, forMode: .common); timer = t
    }
    private func ring() {
        guard place == .away else { return }
        place = .coming; dismissed = false
        let on = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "The tram is coming")
        Task { @MainActor in await play(); sounds = []; place = .away; ProcessInfo.processInfo.endActivity(on) }
    }

    /// A clip rolls the tram in to where the painting has it, the painting stands in while it waits, a second clip takes it away.
    /// Clips and painting meet at the same spot (src/clips.swift sees to that), so the swaps are over in a split second and don't show.
    /// ponytail: always the evening scene, at any time of day; give each painting its own clips when they exist
    @MainActor private func play() async {
        let crop = CGRect(x: 150, y: 0, width: 2328, height: 1512)   // the part of a 2688x1512 painting that is on the wallpaper, as in wallpaper.swift
        let res = Bundle.main.resourceURL!, swap = 0.12
        func still(_ n: String) -> CGImage? { NSImage(contentsOf: res.appending(path: "paintings/\(n).heic"))?.cgImage(forProposedRect: nil, context: nil, hints: nil) }
        func pic(_ i: CGImage?, _ lens: CGPoint? = nil) -> CALayer {
            let l = CALayer(); l.contents = i; l.frame = crop
            if let lens { let m = CAShapeLayer(); m.path = CGPath(ellipseIn: CGRect(x: lens.x - 38, y: lens.y - 38, width: 76, height: 76), transform: nil); m.bounds = crop; m.anchorPoint = .zero; m.position = .zero; m.shadowOpacity = 1; m.shadowOffset = .zero; m.shadowRadius = 7; l.mask = m }
            return l
        }
        func fade(_ l: CALayer, to o: Float, _ s: Double) { CATransaction.begin(); CATransaction.setAnimationDuration(s); l.opacity = o; CATransaction.commit() }
        func nap(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }

        let clips = ["coming", "leaving"].map { AVURLAsset(url: res.appending(path: "clips/\($0).mov")) }, players = clips.map { AVPlayer(playerItem: AVPlayerItem(asset: $0)) }
        let films = players.map { p in p.actionAtItemEnd = .pause; let l = AVPlayerLayer(player: p); l.videoGravity = .resize; l.frame = CGRect(x: 0, y: 0, width: 2688, height: 1512); return l }
        let empty = still("evening"), stopped = still("tram"), waiting = pic(stopped)
        // The clips flash the lamps unevenly and the painting has both lit, so one steady flash in time with the bell runs over everything.
        let lenses = [CGPoint(x: 1570, y: 584), CGPoint(x: 1699, y: 550)], dark = lenses.map { pic(empty, $0) }, red = lenses.map { pic(stopped, $0) }
        for (i, l) in red.enumerated() { let a = CAKeyframeAnimation(keyPath: "opacity"); a.values = [1 - i, i]; a.keyTimes = [0, 0.5, 1]; a.calculationMode = .discrete; a.duration = 0.927; a.repeatCount = .infinity; l.opacity = 0; l.add(a, forKey: nil) }

        let stage = CALayer(); stage.isGeometryFlipped = true; stage.masksToBounds = true; stage.zPosition = 1   // above a blend, if the time of day changes meanwhile
        stage.bounds = crop; stage.position = CGPoint(x: view.bounds.midX, y: view.bounds.midY); stage.opacity = 0
        stage.setAffineTransform(CGAffineTransform(scaleX: view.bounds.width / crop.width, y: view.bounds.height / crop.height))
        for l in films + [waiting] { l.opacity = 0 }
        for l in [pic(empty), films[0], waiting, films[1]] + dark + red { stage.addSublayer(l) }
        view.wantsLayer = true; view.layer?.addSublayer(stage); CATransaction.flush()

        // The bell rings all through both clips; its last four clean strokes make a loop. At other times of day it rings alone while the evening blends in.
        let lead = evening() ? 0 : 1.854
        let before = try? sound(of: "coming", 7.707, 9.561, peak: 0.4), rolling = try? sound(of: "coming", 0.561, 9.561, peak: 0.9), bell = try? sound(of: "coming", 7.707, 9.561, peak: 0.4), going = try? sound(of: "leaving", 0.985, 8.6, peak: 0.6)
        bell?.numberOfLoops = -1; sounds = [before, rolling, bell, going].compactMap { $0 }; sounds.forEach { $0.prepareToPlay() }
        let start = (rolling?.deviceCurrentTime ?? 0) + 0.1
        if lead > 0 { before?.play(atTime: start) }; rolling?.play(atTime: start + lead); bell?.play(atTime: start + lead + 9)
        fade(stage, to: 1, max(lead, swap)); await nap(max(lead, swap))

        players[0].play(); fade(films[0], to: 1, swap)
        await nap((try? await clips[0].load(.duration).seconds) ?? 5.6)
        fade(waiting, to: 1, swap); place = .here
        for _ in 0..<480 where !dismissed { await nap(0.25) }   // two minutes
        place = .leaving
        rolling?.stop(); bell?.stop(); going?.play()
        players[1].play(); fade(films[1], to: 1, swap); await nap(1)
        for l in [films[0], waiting] { fade(l, to: 0, 0) }   // out of sight behind the second clip
        await nap(((try? await clips[1].load(.duration).seconds) ?? 7.6) - 1.2)
        for l in red { l.removeAllAnimations() }; fade(films[1], to: 0, 0.2); going?.setVolume(0, fadeDuration: 0.8); await nap(0.8)
        fade(stage, to: 0, max(lead, swap)); await nap(max(lead, swap))
        stage.removeFromSuperlayer()
    }
}

struct Timetable: View {
    let m: Moment, place: Tram.Place, alarm: Date?, dial: Int
    var call: (Double) -> Void = { _ in }, turn: (Int) -> Void = { _ in }, toggle: () -> Void = {}, dismiss: () -> Void = {}
    private func pill(_ text: String, _ label: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(text).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(paper).fixedSize().padding(.horizontal, 6).frame(height: 24)
                .background(green, in: Capsule()).overlay(Capsule().strokeBorder(ink, lineWidth: 2)).contentShape(Capsule())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
    private func wheel(_ text: String, _ step: Int, _ unit: String) -> some View {
        func arrow(_ d: Int) -> some View {
            Button { turn(d * step) } label: { Image(systemName: d > 0 ? "chevron.up" : "chevron.down").font(.system(size: 9, weight: .black)).frame(width: 26, height: 17).contentShape(Rectangle()) }
                .buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(d > 0 ? "Later, \(unit)" : "Earlier, \(unit)")
        }
        return VStack(spacing: 0) { arrow(1); Text(text).font(.system(size: 19, weight: .heavy, design: .rounded)).monospacedDigit().fixedSize(); arrow(-1) }
    }
    var body: some View {
        let t = Calendar.current.date(bySettingHour: dial / 60, minute: dial % 60, second: 0, of: m.date) ?? m.date
        Group {
            if place == .away {
                HStack(spacing: 8) {
                    HStack(spacing: 0) {
                        wheel(String(clock(t).prefix(while: \.isNumber)), 60, "hours")
                        Text(":").font(.system(size: 19, weight: .heavy, design: .rounded))
                        wheel(String(format: "%02d", dial % 60), 5, "minutes")
                        Text(clock(t).filter(\.isLetter)).font(.system(size: 9, weight: .heavy, design: .rounded)).fixedSize()   // AM or PM; empty on a 24-hour Mac
                    }
                    Button(action: toggle) {
                        Image(systemName: alarm == nil ? "bell.slash.fill" : "bell.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(alarm == nil ? m.text : ink).frame(width: 28, height: 28)
                            .background(alarm == nil ? .clear : yellow, in: Circle()).overlay(Circle().strokeBorder(alarm == nil ? m.text.opacity(0.5) : ink, lineWidth: 2)).contentShape(Circle())
                    }.buttonStyle(.plain).accessibilityLabel("Tram alarm").accessibilityValue(alarm == nil ? "Off" : "On, \(clock(t))")
                    VStack(alignment: .leading, spacing: 6) {
                        // the sign redraws every 10 s, so its idea of now is up to 10 s old
                        let left = alarm.map { max(1, Int((($0.timeIntervalSince(m.date) - 10) / 60).rounded(.up))) }
                        Text(left.map { "Tram in " + Duration.seconds($0 * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow)) } ?? "Call the tram").font(.system(size: 13, weight: .heavy, design: .rounded)).lineLimit(1)
                        HStack(spacing: 3) {
                            pill("Now", "Call the tram now") { call(0) }
                            ForEach([5, 10, 25], id: \.self) { n in pill("\(n)", "Tram in \(n) minutes") { call(Double(n)) } }
                            Text("min").font(.system(size: 9, weight: .heavy, design: .rounded)).fixedSize()
                        }
                    }
                }
            } else {
                HStack(spacing: 12) {
                    TimelineView(.periodic(from: .now, by: 0.4635)) { t in
                        let i = Int(t.date.timeIntervalSinceReferenceDate / 0.4635) % 2
                        HStack(spacing: 4) { ForEach(0..<2) { Circle().fill($0 == i ? Color(0xE8402F) : Color(0x5A2A26)).overlay(Circle().strokeBorder(ink, lineWidth: 2.5)).frame(width: 22, height: 22) } }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(place == .coming ? "Tram coming" : place == .here ? "The tram is here" : "Tram leaving").font(.system(size: 14, weight: .heavy, design: .rounded))
                        Text(place == .coming ? "電車がきます" : place == .here ? "停車中" : "発車します").font(.system(size: 11, weight: .semibold)).opacity(0.75)
                    }.fixedSize()
                    Spacer(minLength: 0)
                    pill(place == .here ? "Let it go" : "Quiet", place == .here ? "Let the tram go" : "Silence the tram", dismiss)
                }.padding(.horizontal, 4)
            }
        }.padding(.horizontal, 12).frame(width: 284, height: 80).modifier(Board(m: m))
    }
}

/// An invisible button over something in the painting. Plain AppKit so hover works while another app is active.
final class Hotspot: NSView {
    let label: String, action: () -> Void
    var rightClick: (() -> NSMenu)?
    override func menu(for event: NSEvent) -> NSMenu? { rightClick?() }
    private var hover = false { didSet { needsDisplay = true } }
    init(_ label: String, _ action: @escaping () -> Void) { self.label = label; self.action = action; super.init(frame: .zero); setAccessibilityElement(true); setAccessibilityRole(.button); setAccessibilityLabel(label) }
    required init?(coder: NSCoder) { fatalError() }
    override func updateTrackingAreas() { trackingAreas.forEach(removeTrackingArea); addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self)) }
    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { action() }
    override func accessibilityPerformPress() -> Bool { action(); return true }
    override func draw(_ dirty: NSRect) {
        let p = NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 3), xRadius: 10, yRadius: 10)
        NSColor(yellow).withAlphaComponent(hover ? 0.22 : 0.01).setFill(); p.fill()   // fully clear pixels would let clicks fall through
        guard hover else { return }
        NSColor(yellow).setStroke(); p.lineWidth = 4; p.stroke()
        let t = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .heavy), .foregroundColor: NSColor(paper)])
        let z = t.size(), box = NSRect(x: bounds.midX - z.width / 2 - 8, y: bounds.midY - 11, width: z.width + 16, height: 22)
        NSColor(ink).setFill(); NSBezierPath(roundedRect: box, xRadius: 11, yRadius: 11).fill()
        t.draw(at: NSPoint(x: box.minX + 8, y: box.midY - z.height / 2))
    }
}

// MARK: windows
final class ClickThroughHost<V: View>: NSHostingView<V> {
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
final class MachinePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }   // Esc
    override func resignKey() { super.resignKey(); orderOut(nil) }
    private var watch: [Any] = []
    /// Shows it until the next click outside: `global` sees clicks in other apps, `local` those on our own widgets. That click only closes.
    func open() {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        watch = [NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in self?.orderOut(nil) },
                 NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] e in guard let self, e.window !== self else { return e }; orderOut(nil); return nil }].compactMap { $0 }
        makeKeyAndOrderFront(nil)
    }
    override func orderOut(_ sender: Any?) { watch.forEach(NSEvent.removeMonitor); watch = []; super.orderOut(sender) }
}
/// Bare wallpaper. Finder's desktop is off (it would bring the loose icons back), so a click here does what macOS did: show the desktop, and again to bring the windows back.
final class Wallpaper: NSView {
    var rightClick: (() -> NSMenu)?
    override func menu(for event: NSEvent) -> NSMenu? { rightClick?() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { showDesktop() }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { "Show desktop" }
    override func accessibilityPerformPress() -> Bool { showDesktop(); return true }
    /// The colours of one painting slowly turn into the next; `set` then swaps the real wallpaper underneath and the copy goes away.
    func blend(to file: URL, then set: @escaping () -> Void) {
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
    func showDesktop() {   // follows System Settings > Desktop & Dock > "Click wallpaper to show desktop"
        guard UserDefaults(suiteName: "com.apple.WindowManager")?.object(forKey: "EnableStandardClickToShowDesktop") as? Bool != false else { return }
        let c = NSWorkspace.OpenConfiguration(); c.arguments = ["1"]; c.activates = false   // 1 = show desktop. macOS kills it if run directly
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Mission Control.app"), configuration: c)
    }
}

final class App: NSObject, NSApplicationDelegate {
    var panels: [(name: String, label: String, panel: NSPanel, home: () -> NSPoint)] = [], hotspots: [(panel: NSPanel, art: NSRect)] = []
    let sky = Sky(), wallpaper = Wallpaper(), weather = Weather(), music = NowPlaying(), stock = loadStock(Bundle.main.resourceURL!)
    lazy var tram = Tram(on: wallpaper)
    var machine: MachinePanel?
    var screen: NSScreen { NSScreen.screens.first ?? NSScreen.main! }

    func desktopPanel(_ name: String, _ view: NSView, _ size: NSSize) -> NSPanel {
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)   // above desktop icons, below every window
        p.collectionBehavior = [.stationary, .ignoresCycle, .fullScreenNone]   // on the desktop only. On every screen, macOS slides them away with the screen you leave and pops them back at the end
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.hidesOnDeactivate = false
        p.title = "Tanaka \(name)"; p.contentView = view
        return p
    }
    @discardableResult func add<V: View>(_ name: String, _ label: String, _ view: V, at origin: @escaping (NSRect, NSSize) -> NSPoint) -> NSPanel {
        let host = ClickThroughHost(rootView: view)
        host.rightClick = { [unowned self] in menu(on: name) }
        let size = host.fittingSize, p = desktopPanel(name, host, size)
        let home = { [unowned self] in origin(screen.visibleFrame, size) }
        p.isMovableByWindowBackground = true
        p.setFrameOrigin(home())
        p.setFrameAutosaveName(name)   // remembers where you drag it
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(p.frame) }) { p.setFrameOrigin(home()) }
        panels.append((name, label, p, home))
        return p
    }
    func reset() { for w in panels { w.panel.setFrameOrigin(w.home()) } }

    // MARK: which widgets show
    var hidden: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "hidden") ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: "hidden"); refresh() }
    }
    func refresh() {
        for w in panels {
            let on = !hidden.contains(w.name) && (w.name != "playing" || !music.app.isEmpty)
            if on != w.panel.isVisible { if on { w.panel.orderFront(nil) } else { w.panel.orderOut(nil) } }
        }
    }
    /// The right-click menu: hide this one, or tick any of them on and off. It is also on the bare wallpaper and in the painting, so that hidden widgets can always come back.
    func menu(on name: String? = nil) -> NSMenu {
        let m = NSMenu()
        if let w = panels.first(where: { $0.name == name }) { m.addItem(Item("Hide \(w.label)") { [unowned self] in hidden.insert(w.name) }); m.addItem(.separator()) }
        for w in panels { m.addItem(Item(w.label, ticked: !hidden.contains(w.name)) { [unowned self] in hidden.formSymmetricDifference([w.name]) }) }
        m.addItem(.separator())
        if hidden.isEmpty { m.addItem(Item("Hide All") { [unowned self] in hidden = Set(panels.map(\.name)) }) } else { m.addItem(Item("Show All") { [unowned self] in hidden = [] }) }
        m.addItem(Item("Reset Positions") { [unowned self] in reset() })
        return m
    }

    /// `art` is in points on the 1512x982 painting, from its top left. The painting fills the screen, centred, like macOS draws it.
    @discardableResult func hotspot(_ label: String, _ art: NSRect, hidden: Bool = false, _ action: @escaping () -> Void) -> NSPanel {
        let spot = Hotspot(label, action), p = desktopPanel(label, spot, art.size)
        spot.rightClick = { [unowned self] in menu() }
        hotspots.append((p, art)); if !hidden { p.orderFront(nil) }; return p
    }
    func placeHotspots() {
        let f = screen.frame, k = max(f.width / 1512, f.height / 982)
        for (p, a) in hotspots { p.setFrame(NSRect(x: f.midX + (a.minX - 756) * k, y: f.midY + (491 - a.maxY) * k, width: a.width * k, height: a.height * k), display: true) }
    }

    func showMachine() {
        if let old = machine, old.isVisible { old.orderOut(nil); return }
        let running = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.path })
        let host = ClickThroughHost(rootView: Machine(m: Moment(Date(), look: sky.pick), stock: stock, running: running) { [weak self] path in
            self?.machine?.orderOut(nil)
            if !NSWorkspace.shared.open(URL(fileURLWithPath: path)) { NSSound.beep() }
        })
        let size = host.fittingSize, p = MachinePanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .floating; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]; p.isReleasedWhenClosed = false
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true; p.hidesOnDeactivate = false; p.title = "Tanaka machine"; p.contentView = host
        let f = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? screen).visibleFrame
        p.setFrameOrigin(NSPoint(x: f.midX - size.width / 2, y: f.midY - size.height / 2))
        p.open(); machine = p
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        let left = 96.0, gap = 14.0
        add("clock", "Clock", Live(sky: sky) { StationSign(m: $0) }) { s, z in NSPoint(x: s.minX + left, y: s.maxY - 20 - z.height) }
        add("calendar", "Calendar", Live(sky: sky) { MonthCard(m: $0) }) { s, z in NSPoint(x: s.minX + left + 372 + gap, y: s.maxY - 20 - z.height) }
        if Battery.read() != nil {
            add("tram", "Battery", Live(sky: sky, every: 10) { BatteryTram(m: $0, b: Battery.read() ?? Battery()) }) { s, z in NSPoint(x: s.minX + left, y: s.maxY - 20 - 168 - gap - z.height) }
        }
        struct LiveWeather: View { @ObservedObject var w: Weather; let sky: Sky; var body: some View { Live(sky: sky) { WeatherSign(m: $0, f: w.forecast, note: w.note, tap: w.tapped, flip: sky.flip) } } }
        struct LivePlaying: View { @ObservedObject var p: NowPlaying; let sky: Sky; var body: some View { Live(sky: sky) { PlayingSign(m: $0, title: p.title, artist: p.artist, playing: p.playing, turning: p.playing && p.visible, tap: p.toggle) } } }
        add("weather", "Weather", LiveWeather(w: weather, sky: sky)) { s, z in NSPoint(x: s.maxX - 48 - z.width, y: s.maxY - 20 - z.height) }
        add("vending", "Apps & Folders", Live(sky: sky) { [unowned self] in VendingSign(m: $0, cans: stock.cans, tap: showMachine) }) { s, z in NSPoint(x: s.minX + left + 372 + gap + 212 + gap, y: s.maxY - 20 - z.height) }
        struct LiveTimetable: View { @ObservedObject var t: Tram; let sky: Sky; var body: some View { Live(sky: sky, every: 10) { Timetable(m: $0, place: t.place, alarm: t.alarm, dial: t.dial, call: t.call, turn: t.turn, toggle: t.toggle, dismiss: t.dismiss) } } }
        let table = add("timetable", "Tram Alarm", LiveTimetable(t: tram, sky: sky)) { s, z in NSPoint(x: s.minX + left + 372 + gap + 212 + gap, y: s.maxY - 20 - 74 - gap - z.height) }
        let sign = add("playing", "Now Playing", LivePlaying(p: music, sky: sky)) { s, z in NSPoint(x: s.maxX - 48 - z.width, y: s.maxY - 20 - 90 - gap - z.height) }
        music.changed = { [unowned self] in refresh() }
        NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: sign, queue: .main) { [unowned self] _ in music.visible = sign.occlusionState.contains(.visible) }
        refresh(); weather.start(); music.start()

        wallpaper.rightClick = { [unowned self] in menu() }
        hotspot("Apps", NSRect(x: 1240, y: 505, width: 110, height: 298)) { [unowned self] in showMachine() }
        hotspot("Trash", NSRect(x: 1122, y: 720, width: 110, height: 140)) { NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash")) }
        let stop = hotspot("Let it go", NSRect(x: 157, y: 415, width: 480, height: 330), hidden: true) { [unowned self] in tram.dismiss() }
        // While it rings, a copy of the sign comes up in the same place above your windows, full-screen ones too, so you can always stop it.
        let alert = desktopPanel("alarm", ClickThroughHost(rootView: LiveTimetable(t: tram, sky: sky)), table.frame.size)
        alert.level = .floating; alert.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        tram.evening = { [unowned self] in Moment(Date(), look: sky.pick).look.name == "Evening" }
        tram.moved = { p in
            if p == .coming { alert.setFrameOrigin(table.frame.origin); alert.orderFront(nil) } else if p != .here { alert.orderOut(nil) }
            if p == .here { stop.orderFront(nil) } else { stop.orderOut(nil) }
        }
        // ponytail: main screen only, like the hotspots; add one per NSScreen if an external display needs it
        let whole = NSRect(x: 0, y: 0, width: 1512, height: 982), bare = desktopPanel("wallpaper", wallpaper, whole.size)
        bare.level = NSWindow.Level(bare.level.rawValue - 1)
        bare.ignoresMouseEvents = UserDefaults(suiteName: "com.apple.finder")?.object(forKey: "CreateDesktop") as? Bool != false   // leave clicks to Finder while it draws the desktop
        hotspots.append((bare, whole)); bare.orderFront(nil)
        sky.paint = { [unowned self] p, scheduled in
            let still = Bundle.main.resourceURL!.appending(path: "paintings/\(p.painting).heic"), day = (try? String(contentsOf: URL.applicationSupportDirectory.appending(path: "Tanaka/wallpaper"), encoding: .utf8)) ?? ""   // left there by `theme on wallpaper`
            let file = scheduled && FileManager.default.fileExists(atPath: day) ? URL(fileURLWithPath: day) : still
            wallpaper.blend(to: still) {
                for s in NSScreen.screens { try? NSWorkspace.shared.setDesktopImageURL(file, for: s, options: [:]) }
            }
        }
        placeHotspots(); sky.start(); tram.start()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [unowned self] _ in placeHotspots() }
    }
}

@MainActor func check(_ dir: String) {
    func at(_ h: Int, _ min: Int) -> Moment { Moment(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: h, minute: min))!) }
    for (h, min, want) in [(0, 0, "Night"), (5, 59, "Night"), (6, 0, "Morning"), (10, 59, "Morning"), (11, 0, "Afternoon"), (17, 14, "Afternoon"), (17, 15, "Evening"), (19, 30, "Night")] {
        precondition(at(h, min).now.name == want, "\(h):\(min) should be \(want), got \(at(h, min).now.name)")
    }
    for (h, min, want) in [(1, 0, 360), (14, 5, 1035), (17, 15, 1170), (20, 0, 360)] {   // a switched painting lasts until the next change
        let d = Calendar.current.dateComponents([.hour, .minute], from: nextChange(after: at(h, min).date)); precondition(d.hour! * 60 + d.minute! == want, "after \(h):\(min) the next change should be at minute \(want)")
    }
    for p in phases { precondition(NSImage(contentsOf: Bundle.main.resourceURL!.appending(path: "paintings/\(p.painting).heic")) != nil, "missing painting: \(p.painting)") }
    for (from, by, want) in [(1435, 5, 0), (0, -5, 1435), (30, -60, 1410), (1390, 60, 10), (1123, 5, 1125), (1123, -5, 1120)] { precondition(turned(from, by: by) == want, "\(from) turned by \(by) should be \(want)") }
    for (clip, from, to) in [("coming", 0.561, 9.561), ("leaving", 0.985, 8.6)] { let s = try! sound(of: clip, from, to, peak: 0.5); precondition(abs(s.duration - (to - from)) < 0.1, "train_\(clip).mp4 is shorter than the tram alarm expects") }
    for f in ["paintings/tram.heic", "clips/coming.mov", "clips/leaving.mov"] { precondition(FileManager.default.fileExists(atPath: Bundle.main.resourceURL!.appending(path: f).path), "missing: \(f)") }
    precondition(at(19, 30).progress == 0 && abs(at(0, 45).progress - 0.5) < 0.001, "night must run across midnight")
    let stock = loadStock(Bundle.main.resourceURL!)
    precondition(!stock.cans.isEmpty && stock.cans.allSatisfy { $0.icon != nil }, "a can is missing its picture")
    precondition(!stock.lockers.isEmpty && stock.lockers.allSatisfy { $0.icon != nil && !$0.members.isEmpty && $0.members.allSatisfy { $0.icon != nil } }, "a locker is empty or missing its icon")
    let sky = try! JSONDecoder().decode(Forecast.self, from: Data(#"{"current":{"time":"x","temperature_2m":24.6,"weather_code":2,"is_day":1},"daily":{"temperature_2m_max":[29.1],"temperature_2m_min":[17.8]}}"#.utf8))
    precondition(sky.look.text == "Partly cloudy")
    func save<V: View>(_ v: V, _ name: String) {
        let r = ImageRenderer(content: v); r.scale = 2
        try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }
    for (tag, m, b) in [("morning", at(8, 20), Battery(percent: 64, plugged: false)), ("general", at(14, 5), Battery(percent: 100, plugged: true)), ("evening", at(18, 10), Battery(percent: 41, plugged: true)), ("night", at(22, 47), Battery(percent: 14, plugged: false))] {
        save(StationSign(m: m), "\(tag)-clock"); save(MonthCard(m: m), "\(tag)-calendar"); save(BatteryTram(m: m, b: b), "\(tag)-tram"); save(WeatherSign(m: m, f: sky, note: "", tap: {}, flip: {}), "\(tag)-weather")
        save(PlayingSign(m: m, title: "Plastic Love", artist: "Mariya Takeuchi", playing: true, turning: false, tap: {}), "\(tag)-playing")
        save(VendingSign(m: m, cans: stock.cans, tap: {}), "\(tag)-vending")
        for (name, place, alarm) in [("off", Tram.Place.away, nil), ("set", .away, m.date + 95 * 60), ("coming", .coming, nil), ("here", .here, nil)] { save(Timetable(m: m, place: place, alarm: alarm, dial: 22 * 60 + 40), "\(tag)-timetable-\(name)") }
        save(Machine(m: m, stock: stock, running: Set(stock.cans.prefix(4).map(\.id)), open: { _ in }), "\(tag)-machine")
    }
    save(WeatherSign(m: at(14, 5), f: nil, note: "Click for weather", tap: {}, flip: {}), "weather-off")
    save(Machine(m: at(14, 5), stock: stock, running: [], open: { _ in }, group: "Research"), "machine-research")
    print("check passed")
}

let app = NSApplication.shared
if CommandLine.arguments.count > 2, CommandLine.arguments[1] == "--check" {
    MainActor.assumeIsolated { check(CommandLine.arguments[2]) }
} else {
    let delegate = App()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
