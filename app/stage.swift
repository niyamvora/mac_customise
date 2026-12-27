// The small Mac that shows what you have picked, and the windows in it. All of it is drawn at its real size and then shrunk.
import SwiftUI

extension Color {
    init(_ h: Int) { self.init(.sRGB, red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
    /// "#RRGGBB" or "#RRGGBBAA", as in VS Code's themes.
    init?(hex: String?) {
        guard let s = hex?.dropFirst(), let n = Int(s, radix: 16), s.count == 6 || s.count == 8 else { return nil }
        self = s.count == 6 ? Color(n) : Color(n >> 8).opacity(Double(n & 255) / 255)
    }
}

// MARK: pictures
/// Pictures from files, read small and away from the main thread, and kept.
enum Pics {
    private static let kept = { let c = NSCache<NSString, CGImage>(); c.totalCostLimit = 200 << 20; return c }()   // 200 MB, however many themes there are. What goes is read again when it shows
    static let full = 1500, soft = 48   // two sizes: for the small desktop, and only the colours, for what lies behind something
    nonisolated(unsafe) static var wait = false   // --check draws once and can't come back later
    static func key(_ f: URL, _ crop: CGRect?, _ px: Int) -> String {
        let date = (try? files.attributesOfItem(atPath: f.path))?[.modificationDate] as? Date   // a theme that is drawn again has new pictures under the old names
        return "\(f.path)|\(crop?.debugDescription ?? "")|\(px)|\(date?.timeIntervalSince1970 ?? 0)"
    }
    static func have(_ key: String) -> CGImage? { kept.object(forKey: key as NSString) }
    @discardableResult static func load(_ f: URL, _ crop: CGRect?, _ px: Int, _ key: String) -> CGImage? {
        if let i = have(key) { return i }
        guard let src = CGImageSourceCreateWithURL(f as CFURL, nil), let all = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any], let w = all[kCGImagePropertyPixelWidth] as? Double, let h = all[kCGImagePropertyPixelHeight] as? Double else { return nil }
        let bigger = crop.map { max(w, h) / $0.width } ?? 1   // only a part of it is shown, so all of it has to be read that much larger
        guard var i = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: Double(px) * bigger] as CFDictionary) else { return nil }
        if let c = crop { let k = Double(i.width) / w; i = i.cropping(to: CGRect(x: c.minX * k, y: c.minY * k, width: c.width * k, height: c.height * k)) ?? i }
        if px == soft { let c = CIImage(cgImage: i); i = CIContext().createCGImage(c.clampedToExtent().applyingGaussianBlur(sigma: 4), from: c.extent) ?? i }
        kept.setObject(i, forKey: key as NSString, cost: i.bytesPerRow * i.height); return i
    }
    /// Reads a theme's paintings ahead, so that a click on another time of day fades straight into the next one.
    static func ahead(_ list: [Theme.Painting]) { Task.detached(priority: .utility) { for p in list { load(p.file, p.crop, full, key(p.file, p.crop, full)) } } }
    /// The icon an app came with, not one it got from a theme. The same way as in shared/icons.swift.
    @MainActor static func own(_ app: URL) -> NSImage {
        if let i = icons[app] { return i }
        let b = Bundle(url: app), names = ["CFBundleIconFile", "CFBundleIconName"].compactMap { b?.object(forInfoDictionaryKey: $0) as? String }
        var i = names.lazy.compactMap { b?.image(forResource: $0) }.first ?? NSWorkspace.shared.icon(forFile: app.path)
        if let good = i.representations.filter({ $0.pixelsWide >= 200 }).min(by: { $0.pixelsWide < $1.pixelsWide }) { i = NSImage(size: NSSize(width: 128, height: 128)); i.addRepresentation(good) }   // Notion's is drawn from its smallest size otherwise
        icons[app] = i; return i
    }
    @MainActor private static var icons: [URL: NSImage] = [:]
    @MainActor static func svg(_ f: URL) -> NSImage { if let i = icons[f] { return i }; let i = NSImage(contentsOf: f) ?? NSImage(); icons[f] = i; return i }
}
struct Pic: View {
    let file: URL?, px: Int; var crop: CGRect?
    @State private var image: CGImage?
    init(_ file: URL?, px: Int, crop: CGRect? = nil) { self.file = file; self.px = px; self.crop = crop }
    var body: some View {
        let key = file.map { Pics.key($0, crop, px) } ?? ""
        let i = Pics.have(key) ?? (Pics.wait ? file.flatMap { Pics.load($0, crop, px, key) } : image)
        ZStack { if let i { Image(decorative: i, scale: 1).resizable().interpolation(.high).aspectRatio(contentMode: .fill).transition(.opacity) } else { Color.primary.opacity(0.06) } }
            .task(id: key) { guard let file else { return }; let (c, p) = (crop, px); image = await Task.detached(priority: .userInitiated) { Pics.load(file, c, p, key) }.value }
    }
}
extension Pic { init(_ p: Theme.Painting?, px: Int) { self.init(p?.file, px: px, crop: p?.crop) } }

/// Draws at real size and shrinks to the room there is.
struct Scaled<V: View>: View {
    var size = CGSize(width: 1512, height: 982)
    @ViewBuilder let content: V
    var body: some View {
        Color.clear.aspectRatio(size.width / size.height, contentMode: .fit).overlay {
            GeometryReader { g in content.frame(width: size.width, height: size.height).clipped().scaleEffect(g.size.width / size.width, anchor: .topLeading).frame(width: g.size.width, height: g.size.height, alignment: .topLeading) }
        }
    }
}

// MARK: the desktop
/// The times of day that the small Mac can show.
enum Hour: Int, CaseIterable, Identifiable {
    case morning = 480, noon = 780, evening = 1110, night = 1320
    var id: Int { rawValue }
    var name: String { ["Morning", "Midday", "Evening", "Night"][Hour.allCases.firstIndex(of: self)!] }
    var symbol: String { ["sunrise.fill", "sun.max.fill", "sunset.fill", "moon.stars.fill"][Hour.allCases.firstIndex(of: self)!] }
    static var now: Hour { let h = Calendar.current.component(.hour, from: Date()); return h < 6 || h >= 20 ? .night : h < 11 ? .morning : h < 17 ? .noon : .evening }
}

/// The desktop as it will be with `setup`. `front` is the part you are looking at: its window comes to the front.
struct Desk: View {
    @EnvironmentObject var model: Model
    let setup: Setup, hour: Hour; var front: Part?, plain = false   // plain = without menu bar and Dock, for very small pictures
    var body: some View {
        ZStack(alignment: .topLeading) {
            Walls(setup: setup, hour: hour).frame(width: 1512, height: 982).clipped()
            if setup.on[.desktop] == nil, !plain {
                let on = setup.on[.widgets], corner = model.theme(on)?.widgets.filter { !setup.hidden[on!, default: []].contains($0.id) && $0.frame.maxX > 1362 }.map(\.frame.maxY).max() ?? 0
                LooseFiles(theme: model.theme(setup.on[.folders]), top: max(262, corner + 17))
            }
            Widgets(theme: model.theme(setup.on[.widgets]), hidden: setup.hidden[setup.on[.widgets] ?? "", default: []], hour: hour, yours: setup.on[.wallpaper] == "yours")
            if !plain {
                ZStack { window }.frame(width: 1512, height: 860).offset(y: 40)
                MenuBar(hour: hour)
                Dock(theme: model.theme(setup.on[.apps])).frame(width: 1512).offset(y: 982 - 98)
            }
        }.frame(width: 1512, height: 982, alignment: .topLeading)
    }
    @ViewBuilder private var window: some View {
        let code = model.theme(setup.on[.code])
        switch front {
        case .apps: AppsWindow(theme: model.theme(setup.on[.apps])).frame(width: 1080, height: 640).transition(.window)
        case .folders: FinderWindow(theme: model.theme(setup.on[.folders])).frame(width: 980, height: 560).transition(.window)
        case .code, .fonts: CodeWindow(look: code?.looks.first { $0.id == setup.look } ?? code?.looks.first, icons: code?.fileIcons, fonts: setup.fonts).frame(width: 1180, height: 740).transition(.window)
        case .terminal: TerminalWindow(look: model.theme(setup.on[.terminal])?.looks.first).frame(width: 860, height: 520).transition(.window)
        default: EmptyView()
        }
    }
}
extension AnyTransition { static var window: AnyTransition { .scale(scale: 0.96).combined(with: .opacity) } }

struct Walls: View {
    @EnvironmentObject var model: Model
    let setup: Setup, hour: Hour; var px = Pics.full
    var body: some View {
        let p = model.theme(setup.on[.wallpaper])?.painting(at: hour.rawValue)
        ZStack {
            if let p { Pic(p, px: px).id(p.file).transition(.opacity) }
            else if setup.on[.wallpaper] == nil, let own = model.own { Pic(own, px: px).id(own).transition(.opacity) }
            else { LinearGradient(colors: [Color(0x5B7DB1), Color(0x8FA9C9), Color(0xD8C3B0)], startPoint: .top, endPoint: .bottom) }
        }
    }
}
/// The pictures of a theme's widgets, which it takes of itself when it is built, at the places they have on a real desktop.
struct Widgets: View {
    let theme: Theme?, hidden: Set<String>, hour: Hour; var yours = false
    var body: some View {
        if let theme, let p = theme.painting(at: hour.rawValue) {
            ForEach(theme.widgets.filter { !hidden.contains($0.id) }) { w in
                Pic(Widgets.picture(theme, w, p, yours), px: Int(w.frame.width * 1.4)).frame(width: w.frame.width, height: w.frame.height).offset(x: w.frame.minX, y: w.frame.minY)
            }
        }
    }
    static func picture(_ t: Theme, _ w: Theme.Widget, _ p: Theme.Painting, _ yours: Bool = false) -> URL {
        let mine = t.file("macbook/build/preview/yours-\(w.id).png")   // the sign says so when one of your own pictures is on
        return yours && files.fileExists(atPath: mine.path) ? mine : t.file("macbook/build/preview/\(p.file.deletingPathExtension().lastPathComponent)-\(w.id).png")
    }
}
struct MenuBar: View {
    let hour: Hour
    var body: some View {
        HStack(spacing: 22) {
            Image(systemName: "apple.logo").font(.system(size: 17)); Text("Finder").bold(); ForEach(["File", "Edit", "View", "Go", "Window", "Help"], id: \.self) { Text($0) }
            Spacer(); Image(systemName: "wifi"); Image(systemName: "battery.75percent"); Text(["8:00", "13:00", "18:30", "22:00"][Hour.allCases.firstIndex(of: hour)!])
        }.font(.system(size: 15, weight: .medium)).foregroundStyle(.white).shadow(color: .black.opacity(0.5), radius: 3).padding(.horizontal, 20).frame(width: 1512, height: 33).background(.black.opacity(0.18))
    }
}
struct Dock: View {
    let theme: Theme?
    /// What is in your own Dock.
    static let apps: [URL] = (UserDefaults(suiteName: "com.apple.dock")?.array(forKey: "persistent-apps") ?? []).compactMap { a in
        (((a as? [String: Any])?["tile-data"] as? [String: Any])?["file-data"] as? [String: Any])?["_CFURLString"] as? String
    }.compactMap(URL.init(string:)).filter { files.fileExists(atPath: $0.path) }
    var body: some View {
        HStack(spacing: 10) {
            ForEach([URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")] + Dock.apps.prefix(16), id: \.self) { AppIcon(app: $0, theme: theme).frame(width: 66, height: 66) }
        }.padding(.horizontal, 12).padding(.vertical, 9).background(.white.opacity(0.28), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.35)))
    }
}
/// An app with the sign that the theme has for it, or with its own icon.
struct AppIcon: View {
    let app: URL, theme: Theme?
    var body: some View {
        let sign = theme?.file("icons/mac/\(app.deletingPathExtension().lastPathComponent).png")
        if let sign, app.path.hasPrefix("/Applications/"), files.fileExists(atPath: sign.path) { Pic(sign, px: 160) } else { Image(nsImage: Pics.own(app)).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
    }
}
struct FolderIcon: View {
    let theme: Theme?, path: String   // as in shared/folders.txt, like ~/Desktop/Work
    var body: some View {
        if let theme { Pic(theme.file("macbook/build/icons/folders/\(path.replacingOccurrences(of: "/", with: "_")).png"), px: 200) }
        else { Image(nsImage: NSWorkspace.shared.icon(for: .folder)).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
    }
    /// The folders that the list names, those in your home first. (Its @ lines stand for groups in the machine, its * lines for all the others.)
    @MainActor static let all: [String] = {
        let all = text(repo.appending(path: "shared/folders.txt")).split(separator: "\n").filter { $0.hasPrefix("~") }.map { $0.split(separator: "|")[0].trimmingCharacters(in: .whitespaces) }.filter { !$0.hasSuffix("/*") }
        return all.filter { !$0.dropFirst(2).contains("/") } + all.filter { $0.dropFirst(2).contains("/") }
    }()
}
/// Files and folders that lie on the desktop, until a theme clears it. They start below the widgets in the corner.
struct LooseFiles: View {
    let theme: Theme?, top: Double
    var body: some View {
        VStack(spacing: 18) {
            let there = FolderIcon.all.filter { $0.hasPrefix("~/Desktop/") }
            ForEach((there.isEmpty ? FolderIcon.all : there).prefix(Int((878 - top) / 116)), id: \.self) { f in   // as many as fit above the Dock. The list of a download has none on the desktop
                VStack(spacing: 4) { FolderIcon(theme: theme, path: f).frame(width: 76, height: 76); Text((f as NSString).lastPathComponent).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).shadow(color: .black, radius: 2).lineLimit(1) }.frame(width: 130)
            }
        }.offset(x: 1512 - 150, y: top)
    }
}

// MARK: windows
struct Lights: View { var body: some View { HStack(spacing: 9) { ForEach([0xFF5F57, 0xFEBC2E, 0x28C840], id: \.self) { Circle().fill(Color($0)).frame(width: 14, height: 14) } } } }
struct Frame: ViewModifier {
    func body(content: Content) -> some View {
        content.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.16))).shadow(color: .black.opacity(0.45), radius: 34, y: 18)
    }
}
struct AppsWindow: View {
    let theme: Theme?
    /// Your apps: first those in the Dock, then those with a sign of their own, then the rest.
    @MainActor static let apps: [URL] = {
        let signs = Set(text(repo.appending(path: "shared/apps.txt")).split(separator: "\n").map { $0.split(separator: "|")[0].trimmingCharacters(in: .whitespaces) }), dock = Set(Dock.apps.map(\.lastPathComponent))
        let all = ((try? files.contentsOfDirectory(at: URL(fileURLWithPath: "/Applications"), includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []).filter { $0.pathExtension == "app" }.sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() }
        let rank = Dictionary(grouping: all) { dock.contains($0.lastPathComponent) ? 0 : signs.contains($0.deletingPathExtension().lastPathComponent) ? 1 : 2 }
        return (0...2).flatMap { rank[$0] ?? [] }
    }()
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(130), spacing: 14), count: 7), spacing: 20) {
            ForEach(AppsWindow.apps.prefix(28), id: \.self) { a in
                VStack(spacing: 6) { AppIcon(app: a, theme: theme).frame(width: 96, height: 96); Text(a.deletingPathExtension().lastPathComponent).font(.system(size: 14, weight: .medium)).lineLimit(1) }
            }
        }.padding(26).frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.white).background(Color(0x1C2030)).modifier(Frame())
    }
}
struct FinderWindow: View {
    let theme: Theme?
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 15) {
                Lights().padding(.bottom, 10)
                ForEach([("clock", "Recents"), ("app.badge", "Applications"), ("menubar.dock.rectangle", "Desktop"), ("doc", "Documents"), ("arrow.down.circle", "Downloads"), ("house", "Home")], id: \.1) { Label($1, systemImage: $0) }
                Spacer()
            }.font(.system(size: 16)).padding(18).frame(width: 210, alignment: .leading).background(Color(0x23252B))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(130), spacing: 12), count: 5), spacing: 14) {
                ForEach(FolderIcon.all.prefix(15), id: \.self) { f in
                    VStack(spacing: 2) { FolderIcon(theme: theme, path: f).frame(width: 112, height: 112); Text((f as NSString).lastPathComponent).font(.system(size: 15)).lineLimit(1) }
                }
            }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(0x2B2D33))
        }.foregroundStyle(Color(0xE9E9EC)).modifier(Frame())
    }
}

/// The colours of a VS Code theme, or VS Code's own dark ones if it is not from a theme.
struct Palette {
    private let colours: [String: Any], rules: [(scopes: [String], hex: String)]
    init(_ look: Theme.Look?) {
        let d = look.map { json($0.file) } ?? [:]; colours = d["colors"] as? [String: Any] ?? [:]
        rules = (d["tokenColors"] as? [[String: Any]] ?? []).compactMap { r in
            guard let hex = (r["settings"] as? [String: Any])?["foreground"] as? String else { return nil }
            return (r["scope"] as? [String] ?? (r["scope"] as? String).map { [$0] } ?? [], hex)
        }
    }
    @MainActor private static var kept: [URL?: Palette] = [:]
    @MainActor static func of(_ look: Theme.Look?) -> Palette { if let p = kept[look?.file] { return p }; let p = Palette(look); kept[look?.file] = p; return p }   // ponytail: a changed colour shows after the app is opened again
    func callAsFunction(_ name: String) -> Color { Color(hex: colours[name] as? String) ?? Color(Palette.plain[name] ?? 0xCCCCCC) }
    func token(_ scope: String) -> Color { Color(hex: rules.first { $0.scopes.contains(scope) }?.hex) ?? Color(Palette.plain[scope] ?? 0xCCCCCC) }
    private static let plain = ["editor.background": 0x1F1F1F, "sideBar.background": 0x181818, "activityBar.background": 0x181818, "titleBar.activeBackground": 0x181818, "editorGroupHeader.tabsBackground": 0x181818, "tab.activeBackground": 0x1F1F1F, "tab.inactiveBackground": 0x181818, "tab.activeBorderTop": 0x0078D4,
                                "activityBar.activeBorder": 0x0078D4, "activityBarBadge.background": 0x0078D4, "statusBar.background": 0x181818, "sideBar.border": 0x2B2B2B, "list.activeSelectionBackground": 0x04395E, "editorLineNumber.foreground": 0x6E7681, "editor.lineHighlightBackground": 0x282828, "button.background": 0x0078D4, "input.background": 0x313131,
                                "terminal.background": 0x181818, "terminal.ansiGreen": 0x0DBC79, "terminal.ansiBlue": 0x2472C8, "terminal.ansiYellow": 0xE5E510, "terminal.ansiCyan": 0x11A8CD, "terminal.ansiMagenta": 0xBC3FBC,
                                "comment": 0x6A9955, "string": 0xCE9178, "constant.numeric": 0xB5CEA8, "keyword": 0xC586C0, "entity.name.function": 0xDCDCAA, "entity.name.type": 0x4EC9B0, "variable.parameter": 0x9CDCFE, "variable": 0x9CDCFE, "support.type.property-name": 0x9CDCFE]
}
struct CodeWindow: View {
    let look: Theme.Look?, icons: URL?, fonts: Fonts
    private static let code: [[(String, String)]] = [
        [("comment", "// The last tram leaves when the lamps go on")],
        [("keyword", "import"), ("", " { "), ("entity.name.type", "Tram"), ("", " } "), ("keyword", "from"), ("string", " \"./tram\"")],
        [],
        [("keyword", "export function"), ("entity.name.function", " timetable"), ("", "("), ("variable.parameter", "stops"), ("", ": "), ("entity.name.type", "Stop"), ("", "[]) {")],
        [("keyword", "  const"), ("", " first = "), ("keyword", "new"), ("entity.name.type", " Tram"), ("", "("), ("string", "\"sea line\""), ("", ", "), ("constant.numeric", "6.5"), ("", ")")],
        [("keyword", "  for"), ("", " ("), ("keyword", "const"), ("", " stop "), ("keyword", "of"), ("", " stops) {")],
        [("", "    first."), ("entity.name.function", "visit"), ("", "(stop, { "), ("support.type.property-name", "wait"), ("", ": "), ("constant.numeric", "40"), ("", " })")],
        [("", "  }")],
        [("keyword", "  return"), ("", " first."), ("entity.name.function", "arrives"), ("", "() "), ("keyword.operator", "=>"), ("constant.numeric", " 1957")],
        [("", "}")]]
    private static let tree = [(0, "src", true), (1, "tram.ts", false), (1, "timetable.ts", false), (1, "App.tsx", false), (1, "sea.css", false), (0, "tests", true), (0, "docs", true), (0, "public", true), (0, "package.json", false), (0, "Dockerfile", false), (0, "main.py", false), (0, "README.md", false), (0, "logo.svg", false)]
    var body: some View {
        let c = Palette.of(look), size = CGFloat(fonts.codeSize == 0 ? 12 : fonts.codeSize) * 1.35, line = size * 1.62
        VStack(spacing: 0) {
            ZStack { Text("sea-line").font(.system(size: 14)); HStack { Lights(); Spacer() }.padding(.horizontal, 16) }.frame(height: 42).background(c("titleBar.activeBackground")).foregroundStyle(c("titleBar.activeForeground"))
            HStack(spacing: 0) {
                VStack(spacing: 26) {
                    ForEach(Array(["doc.on.doc", "magnifyingglass", "arrow.triangle.branch", "ladybug", "square.grid.2x2"].enumerated()), id: \.0) { i, s in
                        Image(systemName: s).font(.system(size: 21)).foregroundStyle(c("activityBar.foreground").opacity(i == 0 ? 1 : 0.55)).frame(width: 58, height: 28)
                            .overlay(alignment: .leading) { if i == 0 { c("activityBar.activeBorder").frame(width: 3) } }
                            .overlay(alignment: .topTrailing) { if i == 2 { Text("4").font(.system(size: 11, weight: .bold)).foregroundStyle(c("activityBarBadge.foreground")).padding(4).background(c("activityBarBadge.background"), in: Circle()).offset(x: -8, y: 8) } }
                    }
                    Spacer()
                }.padding(.top, 16).background(c("activityBar.background"))
                VStack(alignment: .leading, spacing: 0) {
                    Text("EXPLORER").font(.system(size: 12, weight: .medium)).opacity(0.75).padding(.leading, 18).frame(height: 40)
                    ForEach(CodeWindow.tree, id: \.1) { depth, name, folder in
                        HStack(spacing: 7) { FileIcon(name: name, folder: folder, set: icons, light: c.isLight).frame(width: 20, height: 20); Text(name).font(.system(size: 15)) }
                            .padding(.leading, 18 + CGFloat(depth) * 16).frame(maxWidth: .infinity, minHeight: 29, alignment: .leading).background(name == "timetable.ts" ? c("list.activeSelectionBackground") : .clear)
                    }
                    Spacer(minLength: 0)
                }.frame(width: 236).foregroundStyle(c("sideBar.foreground")).background(c("sideBar.background")).overlay(alignment: .trailing) { c("sideBar.border").frame(width: 1) }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(["timetable.ts", "sea.css"], id: \.self) { n in
                            let on = n == "timetable.ts"
                            HStack(spacing: 7) { FileIcon(name: n, folder: false, set: icons, light: c.isLight).frame(width: 18, height: 18); Text(n).font(.system(size: 14)) }.padding(.horizontal, 16).frame(height: 42)
                                .foregroundStyle(c(on ? "tab.activeForeground" : "tab.inactiveForeground")).background(c(on ? "tab.activeBackground" : "tab.inactiveBackground")).overlay(alignment: .top) { if on { c("tab.activeBorderTop").frame(height: 2) } }
                        }
                        Spacer(minLength: 0)
                    }.background(c("editorGroupHeader.tabsBackground"))
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(CodeWindow.code.enumerated()), id: \.0) { i, parts in
                            HStack(spacing: 0) {
                                Text("\(i + 1)").foregroundStyle(c(i == 4 ? "editorLineNumber.activeForeground" : "editorLineNumber.foreground")).frame(width: 46, alignment: .trailing).padding(.trailing, 20)
                                parts.reduce(Text("")) { $0 + Text($1.1).foregroundColor($1.0.isEmpty ? c("editor.foreground") : c.token($1.0)) }.lineLimit(1).fixedSize()
                                Spacer(minLength: 0)
                            }.frame(height: line).background(i == 4 ? c("editor.lineHighlightBackground") : .clear)
                        }
                        Spacer(minLength: 0)
                    }.font(fonts.code.isEmpty ? .system(size: size, design: .monospaced) : .custom(fonts.code, fixedSize: size)).padding(.top, 14).background(c("editor.background")).clipped()
                }
                chat(c)
            }
            HStack(spacing: 18) { Label("main", systemImage: "arrow.triangle.branch"); Label("0", systemImage: "xmark.circle"); Spacer(); Text("Ln 5, Col 12"); Text("TypeScript") }.font(.system(size: 13)).padding(.horizontal, 14).frame(height: 28).foregroundStyle(c("statusBar.foreground")).background(c("statusBar.background"))
        }.background(c("editor.background")).modifier(Frame())
    }
    private func chat(_ c: Palette) -> some View {
        let size = CGFloat(fonts.chatSize == 0 ? 13 : fonts.chatSize) * 1.2
        return VStack(alignment: .leading, spacing: 14) {
            Text("CHAT").font(.system(size: 12, weight: .medium)).opacity(0.75).frame(height: 26)
            Text("When does the last tram leave?").padding(11).background(c("input.background"), in: RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(c("sideBar.border")))
            Text("At half past six, once the lamps along the sea are lit. I added it to the timetable.").lineSpacing(4)
            Spacer(minLength: 0)
            HStack { Text("Ask anything").opacity(0.5); Spacer(); Image(systemName: "arrow.up").font(.system(size: 13, weight: .bold)).foregroundStyle(c("button.foreground")).padding(6).background(c("button.background"), in: Circle()) }
                .padding(10).background(c("input.background"), in: RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(c("sideBar.border")))
        }.font(fonts.chat.isEmpty ? .system(size: size) : .custom(fonts.chat, fixedSize: size)).padding(14).frame(width: 264).frame(maxHeight: .infinity).foregroundStyle(c("sideBar.foreground")).background(c("sideBar.background")).overlay(alignment: .leading) { c("sideBar.border").frame(width: 1) }
    }
}
extension Palette { var isLight: Bool { let n = Int((colour("editor.background") ?? "#000000").dropFirst().prefix(6), radix: 16) ?? 0; return (n >> 16) + (n >> 8 & 255) + (n & 255) > 384 }
    private func colour(_ n: String) -> String? { colours[n] as? String } }

/// The icon a file gets in VS Code: by its whole name, else by its ending.
struct FileIcon: View {
    let name: String, folder: Bool, set: URL?, light: Bool
    @MainActor private static var kept: [URL: [String: Any]] = [:]
    var body: some View {
        if let set, let f = file(set) { Image(nsImage: Pics.svg(f)).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
        else { Image(systemName: folder ? "chevron.right" : "doc.text").font(.system(size: folder ? 12 : 14)).foregroundStyle(.secondary) }
    }
    private func file(_ set: URL) -> URL? {
        let all = FileIcon.kept[set] ?? json(set); FileIcon.kept[set] = all
        let d = light ? all.merging(all["light"] as? [String: Any] ?? [:]) { $1 } : all, end = name.split(separator: ".", maxSplits: 1).last.map(String.init) ?? ""
        let id = folder ? (d["folderNames"] as? [String: String])?[name] ?? d["folder"] as? String : (d["fileNames"] as? [String: String])?[name] ?? (d["fileNames"] as? [String: String])?[name.lowercased()] ?? (d["fileExtensions"] as? [String: String])?[end] ?? d["file"] as? String
        return id.flatMap { ((all["iconDefinitions"] as? [String: [String: Any]])?[$0]?["iconPath"] as? String).map { set.deletingLastPathComponent().appending(path: $0).standardized } }
    }
}
/// All the file icons of a theme, on the colour they have behind them in VS Code. (Its lighter doubles and the open folders are left out.)
struct FileIcons: View {
    let set: URL, look: Theme.Look?
    var body: some View {
        let all = (json(set)["iconDefinitions"] as? [String: [String: Any]] ?? [:]).filter { !$0.key.hasSuffix("-light") && !$0.key.hasSuffix("-open") }.compactMapValues { $0["iconPath"] as? String }.sorted { $0.key < $1.key }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 34), spacing: 8)], spacing: 12) {
            ForEach(all, id: \.key) { name, path in Image(nsImage: Pics.svg(set.deletingLastPathComponent().appending(path: path).standardized)).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(width: 28, height: 28).help(name) }
        }.padding(16).background(Palette.of(look)("sideBar.background"), in: RoundedRectangle(cornerRadius: 14, style: .continuous)).accessibilityElement(children: .ignore).accessibilityLabel("\(all.count) file icons")
    }
}
struct TerminalWindow: View {
    let look: Theme.Look?
    var body: some View {
        let c = Palette.of(look), ink = look == nil ? Color(0xE6E6E6) : c("terminal.foreground"), back = look == nil ? Color(0x1E1E1E) : c("terminal.background")
        func t(_ s: String, _ n: String = "") -> Text { Text(s).foregroundColor(n.isEmpty ? ink : c("terminal.\(n)")) }
        return VStack(alignment: .leading, spacing: 0) {
            ZStack { Text("sea-line: zsh").font(.system(size: 14, weight: .medium)).opacity(0.7); HStack { Lights(); Spacer() }.padding(.horizontal, 16) }.frame(height: 40).background(.white.opacity(0.06))
            VStack(alignment: .leading, spacing: 9) {
                t("sea-line ", "ansiCyan") + t("main ", "ansiYellow") + t("% ls")
                t("docs   public   src   tests", "ansiBlue") + t("   Dockerfile   README.md   package.json")
                t("sea-line ", "ansiCyan") + t("main ", "ansiYellow") + t("% git log --oneline")
                t("a71b445 ", "ansiYellow") + t("A sign that switches the paintings")
                t("7453787 ", "ansiYellow") + t("Lamps along the platform")
                t("sea-line ", "ansiCyan") + t("main ", "ansiYellow") + t("% npm test")
                t("✓ 45 checks passed", "ansiGreen")
                HStack(spacing: 0) { t("sea-line ", "ansiCyan") + t("main ", "ansiYellow") + t("% "); ink.opacity(0.8).frame(width: 11, height: 22) }
            }.font(.system(size: 18, design: .monospaced)).padding(22)
            Spacer(minLength: 0)
        }.foregroundStyle(ink).background(back).modifier(Frame())
    }
}
