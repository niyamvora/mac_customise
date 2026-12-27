// The Themes app: what there is to choose from, what is on this Mac, and the way from one to the other.
// The app changes nothing itself. It runs `install`, `uninstall`, `theme` and `fonts.zsh`, so everything it does can be done in Terminal too, and undone.
import SwiftUI

let repo = URL(fileURLWithPath: Bundle.main.object(forInfoDictionaryKey: "Repo") as? String ?? "/nowhere")
let state = URL.applicationSupportDirectory.appending(path: "mac_customise"), files = FileManager.default
func text(_ u: URL) -> String { (try? String(contentsOf: u, encoding: .utf8)) ?? "" }
func json(_ u: URL) -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(contentsOf: u))) as? [String: Any] ?? [:] }

/// The parts of a theme, named like in the scripts, and the fonts, which belong to none.
enum Part: String, CaseIterable, Identifiable, Codable {
    case wallpaper, apps, folders, widgets, code, terminal, desktop, fonts
    var id: Part { self }
    var title: String { ["Wallpaper", "App icons", "Folder icons", "Widgets", "VS Code", "Terminal", "Clean desktop", "Fonts"][place] }
    var symbol: String { ["photo", "square.grid.3x3.fill", "folder.fill", "clock.fill", "chevron.left.forwardslash.chevron.right", "terminal.fill", "menubar.dock.rectangle", "textformat"][place] }
    /// The choice that is no theme's: how it was before.
    var mine: String { ["Your own wallpaper", "The apps' own icons", "Plain folders", "No widgets", "Your own colours", "Your own colours", "Files on the desktop", "Your own fonts"][place] }
    var about: String {
        ["Paintings that change with the time of day, pictures you add, or the wallpaper you had before.",
         "An icon for every app, in the colours of the theme.",
         "For the folders in your home and on your desktop. Nothing is moved or renamed.",
         "They sit on the desktop, behind your windows. Drag them where you want them.",
         "Colours and file icons. Your fonts and sizes stay as they are.",
         "Colours for new Terminal windows.",
         "Hides the files on your desktop. They are still in the Desktop folder.",
         "For VS Code. No theme ever changes them, only you."][place]
    }
    private var place: Int { Part.allCases.firstIndex(of: self)! }
}

/// One folder in `themes`, as its `theme info` describes it.
struct Theme: Identifiable, Equatable {
    struct Painting: Equatable { let minute: Int, file: URL, crop: CGRect? }
    struct Widget: Equatable, Identifiable { let id, label: String, frame: CGRect }   // on a 1512x982 screen
    struct Look: Equatable, Identifiable { let id: String, file: URL }   // a colour theme for VS Code
    let id: String
    var title = "", about = "", needs = 0, chip = "", parts: [Part] = [], widgetsID = "", paintings: [Painting] = [], widgets: [Widget] = [], looks: [Look] = [], fileIcons: URL?, look = "", drawn = false

    init(_ id: String, facts: String, in themes: URL = repo.appending(path: "themes")) {
        self.id = id
        for f in facts.split(separator: "\n").map({ $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }) {
            switch (f[0], f.count) {
            case ("title", 2): title = f[1]
            case ("about", 2): about = f[1]
            case ("needs", 2): needs = Int(f[1]) ?? 0
            case ("chip", 2): chip = f[1]
            case ("parts", 2): let has = f[1].split(separator: " ").map(String.init); parts = Part.allCases.filter { has.contains($0.rawValue) }
            case ("id", 2): widgetsID = f[1]
            case ("look", 2): look = f[1]
            case ("drawn", _): drawn = true
            case ("painting", 4):
                let t = f[1].split(separator: ":").compactMap { Int($0) }, c = f[3].split(separator: ",").compactMap { Double($0) }
                if t.count == 2 { paintings.append(Painting(minute: t[0] * 60 + t[1], file: URL(fileURLWithPath: f[2]), crop: c.count == 3 ? CGRect(x: c[0], y: c[1], width: c[2], height: c[2] * 982 / 1512) : nil)) }
            default: break
            }
        }
        let mac = themes.appending(path: "\(id)/macbook"), code = mac.appending(path: "vscode")
        widgets = text(mac.appending(path: "build/preview/widgets.txt")).split(separator: "\n").compactMap { line in
            let f = line.split(separator: "|").map(String.init), n = f.dropFirst(2).compactMap { Double($0) }
            return n.count == 4 ? Widget(id: f[0], label: f[1], frame: CGRect(x: n[0], y: n[1], width: n[2], height: n[3])) : nil
        }
        if parts.contains(.code), let has = json(code.appending(path: "package.json"))["contributes"] as? [String: Any] {
            looks = (has["themes"] as? [[String: String]] ?? []).compactMap { l in l["label"].flatMap { label in l["path"].map { Look(id: label, file: code.appending(path: $0).standardized) } } }
            fileIcons = (has["iconThemes"] as? [[String: String]])?.first?["path"].map { code.appending(path: $0).standardized }
        }
    }
    static func all() async -> [Theme] {
        var list: [Theme] = []
        for id in ((try? files.contentsOfDirectory(atPath: repo.appending(path: "themes").path)) ?? []).sorted() where files.isExecutableFile(atPath: repo.appending(path: "themes/\(id)/macbook/theme").path) {
            let r = await run("themes/\(id)/macbook/theme", ["info"]); if r.ok { list.append(Theme(id, facts: r.said)) }
        }
        return list
    }
    func painting(at minute: Int) -> Painting? { paintings.last { $0.minute <= minute } ?? paintings.last }
    func file(_ path: String) -> URL { repo.appending(path: "themes/\(id)/\(path)") }
    /// Why it can't go on this Mac, if it can't.
    var tooNew: String? {
        if ProcessInfo.processInfo.operatingSystemVersion.majorVersion < needs { return "Needs macOS \(needs)" }
        #if !arch(arm64)
        if chip == "arm64" { return "Needs an Apple chip" }
        #endif
        return nil
    }
}

struct Fonts: Equatable, Codable { var code = "", codeSize = 0, chat = "", chatSize = 0 }
/// Which theme each part comes from. A part that is missing is as it was before any theme.
struct Setup: Equatable, Codable {
    var on: [Part: String] = [:], look = "", hidden: [String: Set<String>] = [:], fonts = Fonts()   // hidden = the widgets that don't show, for each theme
    func same(_ p: Part, as o: Setup) -> Bool {
        guard on[p] == o.on[p] else { return false }
        guard let t = on[p] else { return true }
        return p == .code ? look == o.look : p == .fonts ? fonts == o.fonts : p == .widgets ? hidden[t, default: []] == o.hidden[t, default: []] : true
    }
    mutating func take(_ p: Part, from o: Setup) {
        on[p] = o.on[p]
        if p == .code { look = o.look } else if p == .fonts { fonts = o.fonts } else if p == .widgets { hidden = o.hidden }
    }
    /// What `install <theme>` does: all it has goes on, and of the rest only VS Code and the fonts stay.
    mutating func takeAll(of t: Theme) {
        for p in Part.allCases where p != .fonts { if t.parts.contains(p) { on[p] = t.id } else if p != .code { on[p] = nil } }
        if let l = t.looks.first, !t.looks.contains(where: { $0.id == look }) { look = l.id }
    }
}

struct Step: Equatable { let script: String, args: [String]; var apps: Bool { args.contains { $0 == "apps" || $0.hasPrefix("apps=") } } }
/// The commands that make `now` into `pick`. `again` are parts that go on once more although nothing about them has changed.
func steps(_ now: Setup, _ pick: Setup, again: Set<Part> = []) -> [Step] {
    let new = Part.allCases.filter { !pick.same($0, as: now) || again.contains($0) }, off = new.filter { pick.on[$0] == nil }, on = new.filter { pick.on[$0] != nil }
    var all: [Step] = []
    if !off.isEmpty { all.append(Step(script: "uninstall", args: off.map(\.rawValue))) }
    if on.contains(.widgets), let t = pick.on[.widgets], pick.hidden[t, default: []] != now.hidden[t, default: []] { all.append(Step(script: "themes/\(t)/macbook/theme", args: ["hide"] + pick.hidden[t, default: []].sorted())) }   // first, so that they start only once
    let put = on.filter { $0 != .fonts && (pick.on[$0] != now.on[$0] || again.contains($0)) }
    if !put.isEmpty { all.append(Step(script: "install", args: put.map { "\($0.rawValue)=\(pick.on[$0]!)" })) }
    if on.contains(.code), let t = pick.on[.code], !pick.look.isEmpty { all.append(Step(script: "themes/\(t)/macbook/theme", args: ["look", pick.look])) }
    if on.contains(.fonts) {
        let a = now.fonts, b = pick.fonts
        let args = [("code", a.code, b.code), ("chat", a.chat, b.chat), ("code-size", "\(a.codeSize)", "\(b.codeSize)"), ("chat-size", "\(a.chatSize)", "\(b.chatSize)")].filter { $1 != $2 }.map { "\($0)=\($2)" }
        if !args.isEmpty { all.append(Step(script: "shared/fonts.zsh", args: args)) }
    }
    return all
}

/// Runs one of the scripts, hands over every line as it comes, and all of it at the end.
func run(_ script: String, _ args: [String] = [], password: String? = nil, line: @escaping @MainActor (String) -> Void = { _ in }) async -> (ok: Bool, said: String) {
    let p = Process(), out = Pipe(); var said = ""
    p.executableURL = script.hasPrefix("/") ? URL(fileURLWithPath: script) : repo.appending(path: script); p.arguments = args; p.standardOutput = out; p.standardError = out
    if let password {
        let input = Pipe(); p.standardInput = input; p.environment = ProcessInfo.processInfo.environment.merging(["PASSWORD_ON_STDIN": "1"]) { $1 }
        input.fileHandleForWriting.write(Data((password + "\n").utf8)); try? input.fileHandleForWriting.close()
    } else { p.standardInput = FileHandle.nullDevice }
    let end = AsyncStream<Int32> { c in p.terminationHandler = { c.yield($0.terminationStatus); c.finish() } }   // not waitUntilExit: called from here it sometimes sleeps for ever, although the script has ended
    do { try p.run(); for try await l in out.fileHandleForReading.bytes.lines { said += l + "\n"; await line(l) } } catch { return (false, error.localizedDescription) }
    return (await end.first { _ in true } == 0, said)
}

// MARK: your own pictures and fonts
let yourFolder = URL.picturesDirectory.appending(path: "Themes")
/// The same endings as in themes/yours/macbook/theme and shared/desk.swift.
let endings: Set = ["jpg", "jpeg", "png", "heic", "heif", "webp", "avif", "tif", "tiff", "gif", "bmp"]
func yourPictures() -> [URL] {
    ((try? files.contentsOfDirectory(at: yourFolder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []).filter { endings.contains($0.pathExtension.lowercased()) }
        .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
}
/// Copies a file into a folder without ever replacing one: "beach 2.jpg" if there is another beach.jpg. The same file a second time stays one.
func copy(_ file: URL, into folder: URL) throws -> URL {
    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    let name = file.deletingPathExtension().lastPathComponent, end = file.pathExtension.isEmpty ? "" : "." + file.pathExtension
    var to = folder.appending(path: name + end), n = 2
    while files.fileExists(atPath: to.path) {
        if files.contentsEqual(atPath: file.path, andPath: to.path) { return to }
        to = folder.appending(path: "\(name) \(n)\(end)"); n += 1
    }
    try files.copyItem(at: file, to: to); return to
}

// MARK: the app's memory
@MainActor final class Model: ObservableObject {
    @Published var themes: [Theme] = []
    @Published var now = Setup()   // what is on this Mac
    @Published var pick = Setup() { didSet { if loaded, pick != oldValue { keep() } } }   // what you want. Before `loaded`, what was kept last time is still to be read
    @Published var again: Set<Part> = []   // what goes on once more
    @Published var pictures: [URL] = []   // your own
    @Published var busy: String?   // what a script is saying right now
    @Published var trouble: String?   // what one said that didn't work
    @Published var changing = false   // it is one that changes this Mac, so the app has to stay until it is through
    @Published var done = false
    @Published var ask: Ask?
    @Published private(set) var loaded = false
    enum Ask: Identifiable { case permission, password([String]); var id: String { if case .permission = self { "permission" } else { "password" } } }

    func theme(_ id: String?) -> Theme? { themes.first { $0.id == id } }
    /// The themes themselves. Your own pictures are only a wallpaper.
    var shown: [Theme] { themes.filter { $0.id != "yours" } }
    var changes: [Part] { Part.allCases.filter { !pick.same($0, as: now) || again.contains($0) } }
    func name(_ s: Setup, _ p: Part) -> String {
        switch (p, s.on[p]) {
        case (.fonts, _?): [s.fonts.code, s.fonts.chat].filter { !$0.isEmpty }.joined(separator: ", ")
        case (.code, _?) where !s.look.isEmpty: s.look
        case (.code, nil) where now.on[.code] == nil && !now.look.isEmpty: now.look   // the colours you have without a theme
        case (_, let id?): theme(id)?.title ?? id.capitalized
        case (_, nil): p.mine
        }
    }

    // MARK: reading
    func start() async {
        await refresh()
        if let d = UserDefaults.standard.data(forKey: "pick"), var kept = try? JSONDecoder().decode(Setup.self, from: d) {   // macOS may have asked to restart the app in between
            for (p, id) in kept.on where p != .fonts && theme(id) == nil { kept.take(p, from: now) }   // that theme is gone
            pick = kept
        }
        loaded = true; keep(); Pics.ahead(shown.flatMap(\.paintings))
        for t in shown where !t.drawn && t.tooNew == nil { draw(t.id) }
    }
    /// Looks again at everything. What you have picked and not put on yet stays picked.
    func refresh() async {
        themes = await Theme.all(); pictures = yourPictures(); let new = await read()
        var p = pick; for x in Part.allCases where p.same(x, as: now) { p.take(x, from: new) }
        now = new; pick = p; if loaded { keep() }   // what has just gone on is no longer a wish
        // pictures came or went since your own were made into a wallpaper
        let day = text(state.appending(path: "wallpaper")).split(separator: "\n").dropFirst(2).map { ($0 as NSString).lastPathComponent }
        if now.on[.wallpaper] == "yours", pick.on[.wallpaper] == "yours", let y = theme("yours"), !y.paintings.isEmpty, Set(day) != Set(y.paintings.map(\.file.lastPathComponent)) { again.insert(.wallpaper) } else { again.remove(.wallpaper) }
    }
    private func read() async -> Setup {
        var s = Setup()
        for p in Part.allCases { let t = text(state.appending(path: "on/\(p.rawValue)")).trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty { s.on[p] = p == .fonts ? "yours" : t } }
        let note = text(state.appending(path: "wallpaper"))
        if !note.isEmpty, let w = desktopPicture, !w.path.hasPrefix(yourFolder.path + "/"), !note.contains(w.path) { s.on[.wallpaper] = nil }   // you have chosen another one in System Settings since
        s.look = themes.first { !$0.look.isEmpty }?.look ?? ""
        for t in themes where !t.widgetsID.isEmpty { CFPreferencesAppSynchronize(t.widgetsID as CFString); s.hidden[t.id] = Set(CFPreferencesCopyAppValue("hidden" as CFString, t.widgetsID as CFString) as? [String] ?? []) }
        for f in await run("shared/fonts.zsh").said.split(separator: "\n").map({ $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }) where f.count == 3 {
            if f[0] == "code" { s.fonts.code = f[1]; s.fonts.codeSize = Int(f[2]) ?? 0 } else { s.fonts.chat = f[1]; s.fonts.chatSize = Int(f[2]) ?? 0 }
        }
        return s
    }
    var desktopPicture: URL? { NSScreen.screens.first.flatMap { NSWorkspace.shared.desktopImageURL(for: $0) } }
    /// Your own wallpaper: the one on the desktop, or the one from before a theme.
    var own: URL? {
        let before = text(state.appending(path: "previous-wallpaper")).trimmingCharacters(in: .whitespacesAndNewlines)
        let u = now.on[.wallpaper] == nil ? desktopPicture : before.isEmpty ? nil : URL(fileURLWithPath: before)
        let asks = ["Desktop", "Documents", "Downloads", "Library/Mobile Documents"].map { URL.homeDirectory.appending(path: $0).path + "/" } + ["/Volumes/"]   // macOS would ask you about these, only for a small picture
        return u.flatMap { u in asks.contains { u.path.hasPrefix($0) } || !files.fileExists(atPath: u.path) ? nil : u }
    }
    private func keep() { if changes.isEmpty { UserDefaults.standard.removeObject(forKey: "pick") } else { UserDefaults.standard.set(try? JSONEncoder().encode(pick), forKey: "pick") } }

    // MARK: choosing
    func undo() { pick = now; again = []; trouble = nil }
    func font(_ change: (inout Fonts) -> Void) { change(&pick.fonts); pick.on[.fonts] = pick.fonts == now.fonts ? now.on[.fonts] : "yours" }
    func add(pictures list: [URL]) {
        var no: [String] = []
        for u in list {
            let read = u.startAccessingSecurityScopedResource(); defer { if read { u.stopAccessingSecurityScopedResource() } }
            if endings.contains(u.pathExtension.lowercased()), let s = CGImageSourceCreateWithURL(u as CFURL, nil), CGImageSourceGetStatus(s) == .statusComplete, (try? copy(u, into: yourFolder)) != nil { continue }
            no.append(u.lastPathComponent)
        }
        if !no.isEmpty { trouble = "Not a picture that works as a wallpaper: \(no.joined(separator: ", "))" }
        Task { await refresh(); if now.on[.wallpaper] == nil, pick.on[.wallpaper] == nil, no.count < list.count { pick.on[.wallpaper] = "yours" } }
    }
    func remove(picture u: URL) {
        do { try files.trashItem(at: u, resultingItemURL: nil) } catch { trouble = error.localizedDescription }
        Task { await refresh(); if pictures.isEmpty, pick.on[.wallpaper] == "yours" { pick.on[.wallpaper] = nil } }
    }
    func add(fonts list: [URL]) {
        for u in list {
            let read = u.startAccessingSecurityScopedResource(); defer { if read { u.stopAccessingSecurityScopedResource() } }
            if let to = try? copy(u, into: .libraryDirectory.appending(path: "Fonts")) { CTFontManagerRegisterFontsForURL(to as CFURL, .process, nil) } else { trouble = "Could not add \(u.lastPathComponent)" }
        }
        objectWillChange.send()
    }

    // MARK: doing. One thing after the other, because two scripts in the same folder would get in each other's way
    private var last: Task<Void, Never>?
    private func queue(_ job: @escaping @MainActor () async -> Void) { let before = last; last = Task { await before?.value; await job() } }
    private func draw(_ id: String) {   // a theme that is new here, or has changed: its widgets and folder icons can only be shown once they are drawn
        queue { [self] in
            busy = "Drawing \(theme(id)?.title ?? id)…"
            let r = await run("themes/\(id)/macbook/theme", ["build"]) { self.busy = $0 }
            if !r.ok { trouble = r.said }
            await refresh(); busy = nil
        }
    }
    /// Asks for what macOS wants to know first, and then puts everything on that has been picked.
    func putOn() {
        let list = steps(now, pick, again: again); guard !list.isEmpty else { return }
        if list.contains(where: \.apps) {
            guard Model.mayChangeApps() else { ask = .permission; return }
            let theirs = Model.theirs(only: pick.on[.apps] == nil); guard theirs.isEmpty else { ask = .password(theirs); return }
        }
        go(list, password: nil)
    }
    func putOn(password: String?) { ask = nil; go(steps(now, pick, again: again), password: password) }
    func again(_ p: Part) { again.insert(p); putOn() }
    func skipApps() { ask = nil; pick.take(.apps, from: now); again.remove(.apps); putOn() }
    /// Back from System Settings.
    func cameBack() { if case .permission = ask, Model.mayChangeApps() { ask = nil; putOn() } else if busy == nil, loaded { Task { await refresh() } } }
    private func go(_ list: [Step], password: String?) {
        let want = pick; trouble = nil; done = false; changing = true; busy = "Starting…"
        queue { [self] in
            var ok = true, said = ""
            for s in list {
                let r = await run(s.script, s.args, password: s.apps ? password : nil) { self.busy = $0 }
                ok = ok && r.ok; said += r.said
            }
            again = []; await refresh(); busy = nil; changing = false
            // a part that could not go on says why, and is still missing afterwards
            if ok, Part.allCases.allSatisfy({ want.same($0, as: now) }) { done = true; Task { try? await Task.sleep(for: .seconds(4)); done = false } } else { trouble = said }
        }
    }

    // MARK: what macOS wants to know before app icons can change
    private static func apps() -> [(url: URL, mine: Bool)] {
        ((try? files.contentsOfDirectory(at: URL(fileURLWithPath: "/Applications"), includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "app" }.compactMap { u in
            guard let a = try? files.attributesOfItem(atPath: u.path), a[.type] as? FileAttributeType == .typeDirectory, let owner = a[.ownerAccountID] as? Int else { return nil }
            return (u, owner == Int(getuid()))
        }
    }
    /// The only way to find out is to try: a folder goes into one of your apps and out again.
    private static func mayChangeApps() -> Bool {
        guard let one = apps().first(where: \.mine)?.url.appending(path: ".probe") else { return true }
        try? files.removeItem(at: one)
        do { try files.createDirectory(at: one, withIntermediateDirectories: false); try files.removeItem(at: one); return true } catch { return false }
    }
    /// Apps from the App Store and from installers. Only an administrator may change them.
    private static func theirs(only ours: Bool) -> [String] {
        let list = Set(text(state.appending(path: "icons.txt")).split(separator: "\n").map(String.init))
        return apps().filter { !$0.mine && (!ours || list.contains($0.url.path)) }.map { $0.url.deletingPathExtension().lastPathComponent }.sorted()
    }
    static func right(_ password: String) async -> Bool { await run("/usr/bin/sudo", ["-k", "-S", "-v", "-p", ""], password: password).ok }
}
