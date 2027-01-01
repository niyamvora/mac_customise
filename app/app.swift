// The Themes app: its window. What you click here is only picked, and nothing changes on the Mac before "Put on this Mac". Only "Refresh", "Remove theme" and the "again" buttons act at once.
import SwiftUI
import UniformTypeIdentifiers

@main enum Main {
    @MainActor static func main() {
        let a = CommandLine.arguments
        switch (a.count, a.dropFirst().first) { case (2, "--check"): check(); case (3, "--icon"): icon(a[2]); case (4, "--look"): look(a[2], a[3]); default: Themes.main() }
    }
}
struct Themes: App {
    @NSApplicationDelegateAdaptor(Delegate.self) private var delegate
    @StateObject private var model = Model()
    var body: some Scene {
        Window("Themes", id: "themes") {
            Root().environmentObject(model).frame(minWidth: 960, minHeight: 620).task { delegate.model = model; await model.start() }
        }.defaultSize(width: 1240, height: 860)
    }
}
final class Delegate: NSObject, NSApplicationDelegate {
    weak var model: Model?
    func applicationDidBecomeActive(_ n: Notification) { model?.cameBack() }
    func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
        guard model?.changing == true else { return .terminateNow }
        let a = NSAlert(); a.messageText = "Your Mac is still being changed"; a.informativeText = "Themes can quit as soon as that is done. It only takes a moment."; a.runModal()
        return .terminateCancel
    }
}

// MARK: the window
struct Root: View {
    @EnvironmentObject var model: Model
    @AppStorage("page") private var page = "mac"   // these two are kept, because macOS may quit the app and open it again to give it a permission
    @AppStorage("part") private var part = Part.wallpaper
    @State private var hour = Hour.now
    var body: some View {
        NavigationSplitView { Sidebar(page: Binding { page } set: { page = $0 ?? page }).navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280) } detail: {
            if model.loaded, model.shown.isEmpty { Lost() } else if !model.loaded { ProgressView() } else {
                Page(page: page, part: $part, hour: $hour).safeAreaInset(edge: .bottom, spacing: 0) { Bar() }
            }
        }.sheet(isPresented: $model.asking) { Permission() }
            .confirmationDialog("Remove the theme?", isPresented: $model.removing) { Button("Remove theme", role: .destructive) { model.takeOff() } } message: { Text("Your wallpaper, app icons, folders and colours go back to how they were before. The widgets go too, and forget their places and your Practice sign-in. Pictures and fonts of your own stay. You can put a theme on again whenever you like.") }
            .confirmationDialog("Take everything off and remove Themes?", isPresented: $model.leaving) { Button("Remove", role: .destructive) { model.leave() } } message: { Text("Your Mac goes back to how it was before, and the app goes to the Trash. Your own pictures in Pictures › Themes stay.") }
    }
}
struct Page: View {
    @EnvironmentObject var model: Model
    let page: String?; @Binding var part: Part; @Binding var hour: Hour
    var body: some View {
        ScrollView { Group { if let t = model.theme(page) { ThemePage(theme: t, hour: $hour) } else { MacPage(part: $part, hour: $hour) } }.frame(maxWidth: .infinity) }   // all of the window scrolls, however wide it is
            .background { Glow(setup: model.theme(page).map { t in var s = model.pick; s.takeAll(of: t); return s } ?? model.pick, hour: hour) }.navigationTitle(model.theme(page)?.title ?? "This Mac")
    }
}
/// The colours of the wallpaper, faintly, behind everything.
struct Glow: View {
    let setup: Setup, hour: Hour
    var body: some View { Color(nsColor: .windowBackgroundColor).overlay(alignment: .top) { Walls(setup: setup, hour: hour, px: Pics.soft).frame(height: 420).clipped().opacity(0.3).mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)) }.ignoresSafeArea() }
}
struct Lost: View {
    var body: some View { ContentUnavailableView("The themes are gone", systemImage: "folder.badge.questionmark", description: Text("They were in \(repo.path). If you have moved that folder, run `install` in it once more.")) }
}
struct Sidebar: View {
    @EnvironmentObject var model: Model
    @Binding var page: String?
    var body: some View {
        List(selection: $page) {
            Label("This Mac", systemImage: "laptopcomputer").tag("mac")
            Section("Themes") {
                ForEach(model.shown) { t in
                    let uses = Part.allCases.filter { model.now.on[$0] == t.id }.count
                    HStack(spacing: 10) {
                        Pic(t.paintings.first, px: 200).frame(width: 52, height: 34).clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) { Text(t.title); if uses > 0 { Text(uses == 1 ? "1 part on" : "\(uses) parts on").font(.caption).foregroundStyle(.secondary) } }
                    }.padding(.vertical, 3).tag(t.id)
                }
            }
        }.listStyle(.sidebar).safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 12) {
                if !model.news.isEmpty { News() }
                Button { NSWorkspace.shared.open(repo.appending(path: "themes")) } label: { Text("A new folder in \(Text("themes").underline()) shows up here by itself.").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading) }.buttonStyle(.plain)
            }.padding(14)
        }
    }
}
/// There is something newer on GitHub. Nothing happens before you click.
struct News: View {
    @EnvironmentObject var model: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("There is an update", systemImage: "arrow.down.circle.fill").fontWeight(.medium)
            Text(model.news.prefix(2).joined(separator: "\n") + (model.news.count > 2 ? "\nand \(model.news.count - 2) more" : "")).font(.caption).foregroundStyle(.secondary).lineLimit(6).help(model.news.joined(separator: "\n"))
            Button("Update") { model.update() }.disabled(model.busy != nil)
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
/// What is about to change, and what a script is doing. Otherwise what is on, with the buttons to bring it back and to take it off.
struct Bar: View {
    @EnvironmentObject var model: Model
    @State private var details = false
    var body: some View {
        let list = model.changes, on = model.shown.filter { model.now.on.values.contains($0.id) }.map(\.title).joined(separator: ", ")
        Group {
            if let busy = model.busy { HStack(spacing: 12) { ProgressView().controlSize(.small); Text(busy).lineLimit(1).truncationMode(.middle).contentTransition(.opacity); Spacer() } }
            else if let t = model.trouble {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange); Text(t.contains("\n") ? "Something did not work." : t).lineLimit(2); Spacer()
                    if t.contains("\n") { Button("What happened?") { details = true }.popover(isPresented: $details) { ScrollView { Text(t).font(.callout.monospaced()).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(16) }.frame(width: 560, height: 280) } }
                    Button("OK") { model.trouble = nil }
                }
            } else if !list.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(list.map { "\($0.title): \(model.name(model.pick, $0))" }.joined(separator: "   ")).fontWeight(.medium).lineLimit(2)
                        if list.contains(.apps) || list.contains(.folders) || list.contains(.desktop) { Text(list.contains(.apps) ? "Finder and the Dock start again for a moment." : "Finder starts again for a moment.").font(.callout).foregroundStyle(.secondary) }
                    }
                    Spacer(); Button("Undo") { withAnimation { model.undo() } }
                    Button("Put on this Mac") { model.putOn() }.buttonStyle(.borderedProminent).keyboardShortcut(.return, modifiers: .command).help("⌘ Return")   // not Return alone, which also ends a search for a font
                }.controlSize(.large)
            } else if model.done { HStack(spacing: 10) { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green); Text("Done. Your Mac has what you picked."); Spacer() } }
            else if !on.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) { Text("On now: \(on)").fontWeight(.medium); Text("Widgets or icons gone? Refresh brings them back. Finder and the Dock start again for a moment.").font(.callout).foregroundStyle(.secondary) }.lineLimit(2)
                    Spacer(); Button("Refresh", systemImage: "arrow.clockwise") { model.renew() }; Button("Remove theme", systemImage: "arrow.uturn.backward") { model.removing = true }
                }.controlSize(.large)
            }
        }.padding(.horizontal, 22).padding(.vertical, 13).frame(maxWidth: .infinity).background(.bar).overlay(alignment: .top) { Color(nsColor: .separatorColor).frame(height: 1) }
            .opacity(model.busy != nil || model.trouble != nil || !list.isEmpty || model.done || !on.isEmpty ? 1 : 0)
    }
}

// MARK: this Mac
struct MacPage: View {
    @EnvironmentObject var model: Model
    @Binding var part: Part; @Binding var hour: Hour
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top, spacing: 28) {
                VStack(spacing: 14) { Laptop { Desk(setup: model.pick, hour: hour, front: part) }; Hours(hour: $hour) }.frame(maxWidth: 700)
                Mix(part: $part).frame(width: 286)
            }
            Shelf(part: part)
        }.padding(26).frame(maxWidth: 1120)
    }
}
struct Laptop<V: View>: View {
    @ViewBuilder let screen: V
    var body: some View {
        VStack(spacing: 0) {
            Scaled { screen }.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous)).padding(8).background(.black, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Color(0x8A8D93), lineWidth: 1)).padding(.horizontal, 26)
            UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9, style: .continuous).fill(LinearGradient(colors: [Color(0xD5D7DB), Color(0x9B9EA5)], startPoint: .top, endPoint: .bottom)).frame(height: 11)
                .overlay(alignment: .top) { UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6).fill(Color(0x8A8D93)).frame(width: 92, height: 5) }
        }.shadow(color: .black.opacity(0.28), radius: 18, y: 10).accessibilityElement().accessibilityLabel("A picture of your Mac with what you have picked")
    }
}
struct Hours: View {
    @Binding var hour: Hour
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Hour.allCases) { h in
                Button { withAnimation(.easeInOut(duration: 0.7)) { hour = h } } label: { Label(h.name, systemImage: h.symbol).font(.callout).padding(.horizontal, 11).padding(.vertical, 5).background(Color.primary.opacity(hour == h ? 0.1 : 0), in: Capsule()).contentShape(Capsule()) }
                    .buttonStyle(.plain).foregroundStyle(hour == h ? .primary : .secondary).accessibilityAddTraits(hour == h ? .isSelected : [])
            }
        }
    }
}
/// The parts, and where each one comes from.
struct Mix: View {
    @EnvironmentObject var model: Model
    @Binding var part: Part
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Part.allCases) { p in
                let new = model.changes.contains(p)
                Button { withAnimation(.easeInOut(duration: 0.3)) { part = p } } label: {
                    HStack(spacing: 11) {
                        Art(choice: model.choice(p), few: true).frame(width: 58, height: 38).clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.primary.opacity(0.13)))
                        VStack(alignment: .leading, spacing: 1) { Text(p.title).fontWeight(.medium); Text(model.name(model.pick, p)).font(.callout).foregroundStyle(new ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary)).lineLimit(1) }
                        Spacer(minLength: 0)
                        if new { Circle().fill(.tint).frame(width: 8, height: 8).accessibilityLabel("not on your Mac yet") }
                    }.padding(.horizontal, 9).padding(.vertical, 6).background(Color.primary.opacity(part == p ? 0.09 : 0), in: RoundedRectangle(cornerRadius: 11, style: .continuous)).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(part == p ? .isSelected : [])
            }
            Menu("Take all of it from") {
                ForEach(model.shown) { t in Button(t.title) { withAnimation { model.pick.takeAll(of: t) } }.disabled(t.tooNew != nil) }
                Divider(); Button("Nothing: everything as it was") { withAnimation { model.pick.on = [:] } }
                Divider(); Button("Remove Themes from this Mac…") { model.leaving = true }.disabled(model.busy != nil)
            }.fixedSize().padding(.top, 10).padding(.leading, 9)
        }
    }
}

/// One thing that a part can be: a theme's, one of its colour themes for VS Code, or your own.
struct Choice: Identifiable, Equatable {
    let part: Part, theme: Theme?, look: Theme.Look?
    var id: String { "\(part.rawValue) \(theme?.id ?? "") \(look?.id ?? "")" }
    var title: String { look?.id ?? theme?.title ?? part.mine }
    func on(_ s: Setup) -> Bool { s.on[part] == theme?.id && (look == nil || s.look == look?.id) }
    func put(into s: inout Setup) { s.on[part] = theme?.id; if let look { s.look = look.id } }
}
extension Model {
    /// What is picked for this part.
    func choice(_ p: Part) -> Choice { let t = theme(pick.on[p]); return Choice(part: p, theme: t, look: p == .code ? t?.looks.first { $0.id == pick.look } : nil) }
    func choices(_ p: Part) -> [Choice] {
        themes.filter { $0.parts.contains(p) }.flatMap { t in p == .code ? t.looks.map { Choice(part: p, theme: t, look: $0) } : [Choice(part: p, theme: t, look: nil)] } + [Choice(part: p, theme: nil, look: nil)]
    }
}
struct Shelf: View {
    @EnvironmentObject var model: Model
    let part: Part
    @State private var adding = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) { Text(part.title).font(.title2.bold()); Text(part.about).foregroundStyle(.secondary) }
            if part == .fonts { FontShelf() } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 196, maximum: 250), spacing: 16)], alignment: .leading, spacing: 16) {
                    ForEach(model.choices(part)) { c in
                        Card(choice: c) { if c.theme?.id == "yours", model.pictures.isEmpty { adding = true } else { withAnimation(.easeInOut(duration: 0.4)) { c.put(into: &model.pick) } } }
                    }
                }
            }
            if let why = Shelf.again[part], model.now.on[part] != nil, model.pick.on[part] == model.now.on[part] {
                HStack(spacing: 10) { Button(part == .wallpaper ? "Put it on again" : "Put them on again") { model.again(part) }.disabled(model.busy != nil); Text(why).font(.callout).foregroundStyle(.secondary) }
            }
            switch part {
            case .wallpaper: YourPictures(adding: $adding)
            case .widgets: if let t = model.theme(model.pick.on[.widgets]), t.widgets.count > 1 { WidgetShelf(theme: t) }
            default: EmptyView()
            }
        }
    }
    /// What can get lost although it is on, and how.
    private static let again: [Part: String] = [.wallpaper: "If you use several desktops (Spaces). macOS only changes the one in front, so do this on each of them.",
                                                .apps: "If some have their old icon again, for example after an update.", .folders: "If some have gone, for example after a restart with Google Drive."]
}
struct Card: View {
    @EnvironmentObject var model: Model
    let choice: Choice, act: () -> Void
    var body: some View {
        let on = choice.on(model.pick), here = choice.on(model.now), shape = RoundedRectangle(cornerRadius: 13, style: .continuous), no = choice.theme?.tooNew
        let from = choice.look == nil ? nil : choice.theme?.title, note = no ?? (here ? from.map { "\($0), on now" } ?? "On now" : from ?? " ")
        Button(action: act) {
            VStack(alignment: .leading, spacing: 8) {
                Art(choice: choice).clipShape(shape).overlay(shape.strokeBorder(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.13)), lineWidth: on ? 3 : 1))
                    .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark.circle.fill").font(.system(size: 21)).symbolRenderingMode(.palette).foregroundStyle(.white, .tint).padding(9) } }
                VStack(alignment: .leading, spacing: 1) { Text(choice.title).fontWeight(.medium).lineLimit(1); Text(note).font(.caption).foregroundStyle(.secondary) }.padding(.leading, 3)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(no != nil).opacity(no == nil ? 1 : 0.5).accessibilityElement(children: .ignore).accessibilityLabel(choice.title).accessibilityValue(note).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}
/// The picture on a card: what you get. `few` is for the list of parts, where it is very small.
struct Art: View {
    @EnvironmentObject var model: Model
    let choice: Choice; var few = false
    var body: some View {
        let t = choice.theme
        Color.clear.aspectRatio(1512 / 982, contentMode: .fit).overlay {
            switch choice.part {
            case .wallpaper:
                if t?.id == "yours", model.pictures.isEmpty { VStack(spacing: 7) { Image(systemName: "plus").font(.title2); Text("Add some") }.foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.primary.opacity(0.05)) }
                else if let t { Slices(paintings: few ? t.painting(at: Hour.noon.rawValue).map { [$0] } ?? [] : t.paintings) } else if let own = model.own { Pic(own, px: 700) } else { Walls(setup: Setup(), hour: .noon) }
            case .apps: Sheet(count: few ? 2 : 8, columns: few ? 2 : 4, theme: t) { i in if AppsWindow.apps.indices.contains(i) { AppIcon(app: AppsWindow.apps[i], theme: t) } }
            case .folders: Sheet(count: few ? 2 : 6, columns: few ? 2 : 3, theme: t) { i in if FolderIcon.all.indices.contains(i) { FolderIcon(theme: t, path: FolderIcon.all[i]) } }
            case .widgets, .desktop: Scaled { Desk(setup: with(choice), hour: .noon, plain: choice.part == .widgets) }
            case .code where t == nil, .terminal where t == nil:   // no picture of colours that we don't know
                Image(systemName: "paintpalette").font(.system(size: few ? 15 : 28)).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.primary.opacity(0.06))
            case .code: Scaled(size: CGSize(width: 1180, height: 766)) { CodeWindow(look: choice.look, icons: t?.fileIcons, fonts: model.pick.fonts) }
            case .terminal: Scaled(size: CGSize(width: 800, height: 520)) { TerminalWindow(look: t?.looks.first) }
            case .fonts: Text("Aa").font(model.pick.fonts.code.isEmpty ? .system(size: 17, design: .monospaced) : .custom(model.pick.fonts.code, fixedSize: 17)).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.primary.opacity(0.06))
            }
        }.clipped()
    }
    private func with(_ c: Choice) -> Setup { var s = model.pick; c.put(into: &s); if c.part == .desktop { s.on[.widgets] = nil }; return s }
}
/// All the paintings of a wallpaper next to each other, a slice of each.
struct Slices: View {
    let paintings: [Theme.Painting]
    var body: some View {
        let some = Array(paintings.prefix(4))
        GeometryReader { g in HStack(spacing: 1.5) { ForEach(some, id: \.minute) { p in Pic(p, px: 700).frame(width: max(0, (g.size.width - 1.5 * CGFloat(some.count - 1)) / CGFloat(some.count)), height: g.size.height).clipped() } } }
    }
}
struct Sheet<V: View>: View {
    let count, columns: Int, theme: Theme?
    @ViewBuilder let item: (Int) -> V
    var body: some View {
        ZStack {
            if let p = theme?.paintings.first { Pic(p, px: Pics.soft).overlay(.black.opacity(0.12)) } else { Color.primary.opacity(0.06) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: columns > 2 ? 6 : 1), count: columns), spacing: 8) { ForEach(0..<count, id: \.self) { i in item(i).aspectRatio(1, contentMode: .fit) } }.padding(.horizontal, columns > 2 ? 13 : 2)
        }
    }
}

// MARK: your own pictures, widgets and fonts
struct YourPictures: View {
    @EnvironmentObject var model: Model
    @Binding var adding: Bool
    @State private var over = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) { Text("Your pictures").font(.headline); Spacer(); Button("Add pictures…", systemImage: "plus") { adding = true } }
            if model.pictures.isEmpty {
                Text("Drop your pictures here").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 74)
            } else {
                ScrollView(.horizontal) { HStack(spacing: 10) { ForEach(model.pictures, id: \.self) { Picture(file: $0) } }.padding(.bottom, 4) }
            }
            Text("Pick \(Text("Your pictures").bold()) above to see them one after the other through the day. With a theme's wallpaper, the painting switch among its widgets brings them up too, after the theme's own paintings. They are copies in Pictures › Themes, so your originals stay where they are.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.padding(16).background(Color.primary.opacity(over ? 0.1 : 0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: over ? 2 : 1, dash: over ? [] : [5, 4])).foregroundStyle(over ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.16))))
            .dropDestination(for: URL.self) { list, _ in model.add(pictures: list); return true } isTargeted: { over = $0 }
            .fileImporter(isPresented: $adding, allowedContentTypes: [.image], allowsMultipleSelection: true) { if case .success(let list) = $0 { model.add(pictures: list) } }
    }
}
struct Picture: View {
    @EnvironmentObject var model: Model
    let file: URL
    @State private var hover = false
    var body: some View {
        Pic(file, px: 320).frame(width: 128, height: 83).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(alignment: .topTrailing) { Button("Remove", systemImage: "xmark.circle.fill") { model.remove(picture: file) }.labelStyle(.iconOnly).buttonStyle(.plain).font(.title3).symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.6)).padding(5).opacity(hover ? 1 : 0) }
            .onHover { hover = $0 }.help(file.lastPathComponent).contextMenu { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }; Button("Move to Trash", role: .destructive) { model.remove(picture: file) } }
            .accessibilityElement(children: .combine).accessibilityLabel(file.deletingPathExtension().lastPathComponent)
    }
}
struct WidgetShelf: View {
    @EnvironmentObject var model: Model
    let theme: Theme
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Which ones").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], alignment: .leading, spacing: 12) {
                ForEach(theme.widgets) { w in
                    let on = !model.pick.hidden[theme.id, default: []].contains(w.id), p = theme.painting(at: Hour.noon.rawValue)
                    Button { model.pick.hidden[theme.id, default: []].formSymmetricDifference([w.id]) } label: {
                        VStack(spacing: 9) {
                            Pic(p.map { Widgets.picture(theme, w, $0) }, px: 400).aspectRatio(w.frame.width / w.frame.height, contentMode: .fit).frame(height: 58).opacity(on ? 1 : 0.3).saturation(on ? 1 : 0)
                            Label(w.label, systemImage: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? .primary : .secondary)
                        }.padding(12).frame(maxWidth: .infinity).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(w.label).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
    }
}
struct FontShelf: View {
    @EnvironmentObject var model: Model
    @State private var adding = false
    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            FontList(title: "Code", family: model.pick.fonts.code, size: model.pick.fonts.codeSize, usual: 12, code: true) { f in model.font { $0.code = f } } resize: { s in model.font { $0.codeSize = s } }
            FontList(title: "Chat", family: model.pick.fonts.chat, size: model.pick.fonts.chatSize, usual: 13, code: false) { f in model.font { $0.chat = f } } resize: { s in model.font { $0.chatSize = s } }
            VStack(alignment: .leading, spacing: 10) {
                Button("Add fonts…", systemImage: "plus") { adding = true }
                Text("They go into your fonts folder, so every app can use them. VS Code finds a new one after you quit and reopen it.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if model.now.on[.fonts] != nil { Button("Back to the ones from before") { model.pick.on[.fonts] = nil }.disabled(model.pick.on[.fonts] == nil) }
            }.frame(width: 210)
        }.fileImporter(isPresented: $adding, allowedContentTypes: [.font], allowsMultipleSelection: true) { if case .success(let list) = $0 { model.add(fonts: list) } }
    }
}
struct FontList: View {
    let title, family: String, size, usual: Int, code: Bool, choose: (String) -> Void, resize: (Int) -> Void
    @State private var search = ""
    /// Those in which every letter is as wide as the next, for code.
    private static let even: Set<String> = Set(NSFontManager.shared.availableFontFamilies.filter { f in
        f.localizedCaseInsensitiveContains("mono") || (NSFontManager.shared.availableMembers(ofFontFamily: f)?.first?[3] as? UInt).map { NSFontTraitMask(rawValue: $0).contains(.fixedPitchFontMask) } == true })
    var body: some View {
        let all = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }, some = search.isEmpty ? (code ? all.filter { FontList.even.contains($0) || $0.localizedCaseInsensitiveContains("mono") || $0 == family } : all) : all.filter { $0.localizedCaseInsensitiveContains(search) }
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text(title).font(.headline); Spacer(); Stepper("\(size == 0 ? usual : size) pt", value: Binding { size == 0 ? usual : size } set: { resize(min(max($0, 6), 72)) }).monospacedDigit() }
            TextField("Search all fonts", text: $search).textFieldStyle(.roundedBorder)
            ScrollViewReader { scroll in
                List(some, id: \.self, selection: Binding<String?> { family } set: { if let f = $0 { choose(f) } }) { f in Text(f).font(.custom(f, size: 14)).lineLimit(1).frame(height: 22).listRowSeparator(.hidden) }
                    .listStyle(.bordered(alternatesRowBackgrounds: false)).frame(height: 226).task { scroll.scrollTo(family, anchor: .center) }
            }
        }
    }
}

// MARK: one theme, with everything it has
struct ThemePage: View {
    @EnvironmentObject var model: Model
    let theme: Theme; @Binding var hour: Hour
    var body: some View {
        var all = model.pick; let _ = all.takeAll(of: theme)
        VStack(alignment: .leading, spacing: 34) {
            HStack(alignment: .center, spacing: 34) {
                VStack(spacing: 14) { Laptop { Desk(setup: all, hour: hour) }; Hours(hour: $hour) }.frame(maxWidth: 600)
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) { Text(theme.title).font(.system(size: 38, weight: .heavy, design: .rounded)); Text(theme.about).font(.title3).foregroundStyle(.secondary) }
                    VStack(alignment: .leading, spacing: 7) { ForEach(theme.parts) { p in HStack(alignment: .firstTextBaseline, spacing: 9) { Image(systemName: p.symbol).frame(width: 22); Text(counted(p)) } } }.foregroundStyle(.secondary)
                    if let no = theme.tooNew { Label(no, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    else if all == model.pick { Label(model.changes.isEmpty ? "All of it is on" : "All of it is picked", systemImage: "checkmark.circle.fill").foregroundStyle(.tint) }
                    else { Button("Use all of it") { withAnimation { model.pick = all } }.buttonStyle(.borderedProminent).controlSize(.large) }
                }.frame(minWidth: 230, alignment: .leading)
            }
            ForEach(theme.parts) { p in
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(p.title).font(.title2.bold()); Text(p == .wallpaper ? "macOS changes them by itself, through the day." : p.about).foregroundStyle(.secondary).lineLimit(1); Spacer()
                        if model.pick.on[p] == theme.id { Label(model.now.on[p] == theme.id ? "On now" : "Picked", systemImage: "checkmark.circle.fill").foregroundStyle(.tint) }
                        else { Button("Use") { withAnimation { Choice(part: p, theme: theme, look: p == .code ? theme.looks.first : nil).put(into: &model.pick) } }.disabled(theme.tooNew != nil) }
                    }
                    Inside(theme: theme, part: p)
                }
            }
        }.padding(26).frame(maxWidth: 1120)
    }
    private func counted(_ p: Part) -> String {
        switch p {
        case .wallpaper: "\(theme.paintings.count) paintings for the day"
        case .apps: "\(Inside.signs(theme).count) app icons"
        case .folders: "\(FolderIcon.all.count) folder icons"
        case .widgets: theme.widgets.isEmpty ? "Widgets" : "Widgets: \(theme.widgets.map(\.label).joined(separator: ", "))"
        case .code: "VS Code: \(theme.looks.map(\.id).joined(separator: ", "))"
        case .terminal: "Terminal colours"
        case .desktop, .fonts: p.title
        }
    }
}
struct Inside: View {
    let theme: Theme, part: Part
    @EnvironmentObject var model: Model
    static func signs(_ t: Theme) -> [URL] { ((try? files.contentsOfDirectory(at: t.file("icons/mac"), includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []).filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() } }
    var body: some View {
        switch part {
        case .wallpaper:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                ForEach(theme.paintings, id: \.minute) { p in
                    VStack(alignment: .leading, spacing: 6) { Color.clear.aspectRatio(1512 / 982, contentMode: .fit).overlay { Pic(p, px: 700) }.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)); Text("from \(Calendar.current.date(bySettingHour: p.minute / 60, minute: p.minute % 60, second: 0, of: .now)!.formatted(date: .omitted, time: .shortened))").font(.callout).foregroundStyle(.secondary) }
                }
            }
        case .apps: icons(76, Inside.signs(theme).map { ($0.deletingPathExtension().lastPathComponent, $0) })
        case .folders: icons(84, FolderIcon.all.map { (($0 as NSString).lastPathComponent, theme.file("macbook/build/icons/folders/\($0.replacingOccurrences(of: "/", with: "_")).png")) })
        case .widgets:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14)], spacing: 14) {
                ForEach(theme.widgets) { w in
                    let p = theme.painting(at: Hour.noon.rawValue)
                    Pic(p.map { Widgets.picture(theme, w, $0) }, px: 700).aspectRatio(w.frame.width / w.frame.height, contentMode: .fit).frame(maxWidth: w.frame.width * 0.66, maxHeight: 112).frame(maxWidth: .infinity, minHeight: 150)
                        .background { Pic(p, px: Pics.soft) }.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)).accessibilityLabel(w.label)
                }
            }
        case .code:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 360), spacing: 18)], spacing: 18) {
                ForEach(theme.looks) { l in
                    let c = Choice(part: .code, theme: theme, look: l), on = c.on(model.pick)
                    VStack(alignment: .leading, spacing: 8) {
                        Scaled(size: CGSize(width: 1180, height: 700)) { CodeWindow(look: l, icons: theme.fileIcons, fonts: model.pick.fonts) }.clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        Button { withAnimation { c.put(into: &model.pick) } } label: { Label(l.id, systemImage: on ? "checkmark.circle.fill" : "circle") }.buttonStyle(.plain).foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary)).disabled(theme.tooNew != nil)
                    }
                }
            }
            if let set = theme.fileIcons { FileIcons(set: set, look: theme.looks.first) }
        case .terminal: Scaled(size: CGSize(width: 860, height: 460)) { TerminalWindow(look: theme.looks.first) }.clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous)).frame(maxWidth: 520)
        case .desktop, .fonts: EmptyView()
        }
    }
    private func icons(_ side: CGFloat, _ list: [(String, URL)]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: side + 14), spacing: 8)], spacing: 14) {
            ForEach(list, id: \.1) { name, file in VStack(spacing: 5) { Pic(file, px: 180).frame(width: side, height: side); Text(name).font(.caption).foregroundStyle(.secondary).lineLimit(1) }.accessibilityElement(children: .ignore).accessibilityLabel(name) }
        }
    }
}

// MARK: what macOS wants to know first
struct Permission: View {
    @EnvironmentObject var model: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Let Themes change the icons of your apps", systemImage: "lock.open.fill").font(.title3.bold())
            Text("macOS wants you to allow this once. In System Settings, under Privacy & Security and then App Management, switch on Themes, and come back here. If macOS wants to quit Themes for it, let it: what you have picked is still there afterwards.").fixedSize(horizontal: false, vertical: true)
            HStack { Button("Cancel", role: .cancel) { model.asking = false }.keyboardShortcut(.cancelAction); Spacer(); Button("Skip the app icons") { model.skipApps() }; Button("Open System Settings") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!) }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction) }
        }.padding(22).frame(width: 520)
    }
}

// MARK: check
func need(_ ok: Bool, _ why: String) { if !ok { print("check failed: \(why)"); exit(1) } }
/// `--check` tests the thinking.
@MainActor func check() {
    let t = Theme("harbor", facts: "title\tHarbor\nabout\tBoats\nneeds\t26\nchip\tarm64\nparts\twallpaper apps code nonsense\nid\tlocal.harbor.widgets\npainting\t6:00\t/a b.png\t150,0,2328\npainting\t19:30\t/n.png\t\nlook\tHarbor Day\ndrawn\n")
    need(t.title == "Harbor" && t.parts == [.wallpaper, .apps, .code] && t.paintings.map(\.minute) == [360, 1170] && t.paintings[0].crop?.width == 2328 && t.paintings[1].crop == nil && t.look == "Harbor Day" && t.drawn, "`theme info` is read wrongly")
    need(t.painting(at: 100)?.minute == 1170 && t.painting(at: 400)?.minute == 360, "in the small hours it should still be last night's painting")
    var now = Setup(on: [.wallpaper: "a", .widgets: "a", .code: "a", .desktop: "a"], look: "A Night", hidden: ["a": ["clock"]], fonts: Fonts(code: "Menlo", codeSize: 12)), pick = now
    need(steps(now, pick).isEmpty, "without a change there is nothing to do")
    pick.on[.wallpaper] = "b"; pick.on[.apps] = "b"; pick.on[.desktop] = nil; pick.look = "A Day"; pick.hidden["a"] = []; pick.fonts.codeSize = 14; pick.on[.fonts] = "yours"
    need(steps(now, pick) == [Step(script: "uninstall", args: ["desktop"]), Step(script: "themes/a/macbook/theme", args: ["hide"]), Step(script: "install", args: ["wallpaper=b", "apps=b"]), Step(script: "themes/a/macbook/theme", args: ["look", "A Day"]), Step(script: "shared/fonts.zsh", args: ["code-size=14"])], "the wrong commands for a mixture: \(steps(now, pick))")
    need(steps(now, now, again: [.wallpaper]) == [Step(script: "install", args: ["wallpaper=a"])] && steps(now, pick).filter(\.apps).count == 1, "a part that goes on again needs its command, and only app icons need a permission")
    need((try? JSONDecoder().decode(Setup.self, from: JSONEncoder().encode(pick))) == pick, "what you have picked would not come back after a restart")
    now.on[.code] = nil; now.look = "Mine"; need(steps(now, now).isEmpty, "colours of your own are nobody's business")
    let d = files.temporaryDirectory.appending(path: "themes-check-\(getpid())"), a = d.appending(path: "a/sea.jpg"), into = d.appending(path: "b")
    try! files.createDirectory(at: a.deletingLastPathComponent(), withIntermediateDirectories: true); try! "one".write(to: a, atomically: true, encoding: .utf8)
    let one = try! copy(a, into: into), same = try! copy(a, into: into); try! "two".write(to: a, atomically: true, encoding: .utf8); let two = try! copy(a, into: into)
    need(one == same && two.lastPathComponent == "sea 2.jpg" && text(one) == "one" && text(two) == "two", "a picture with a name that is taken should not replace the other one"); try? files.removeItem(at: d)

    let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
    Task {
        let model = Model(); need((try? unpack()) != nil, "what the app brings does not fit into \(repo.path)"); await model.refresh()
        need(!model.shown.isEmpty, "no themes in \(repo.path)")
        for t in model.themes { need(t.id == "yours" || (!t.title.isEmpty && !t.paintings.isEmpty && t.paintings.allSatisfy { files.fileExists(atPath: $0.file.path) } && t.parts.contains(.code) == !t.looks.isEmpty), "\(t.id): something is missing") }
        if ProcessInfo.processInfo.environment["CHECK"] != nil { await trial(model) }
        print("check passed"); exit(0)
    }
    app.run()
}
/// In the pretend home of shared/check.zsh: puts a mixture on, as the button does, and takes it off again.
@MainActor func trial(_ model: Model) async {
    func until(_ what: String, _ ok: () -> Bool) async { for _ in 0..<1200 { if ok() { return }; try? await Task.sleep(for: .milliseconds(100)) }; need(false, "\(what): not done after two minutes") }
    func put(_ what: String, by button: (() -> Void)? = nil) async {
        if let button { button() } else { model.putOn() }; need(!model.asking, "\(what): it thinks that it may not change apps"); await until(what) { !model.changing }
        need(model.trouble == nil && model.changes.isEmpty, "\(what): \(model.changes) not on. \(model.trouble ?? "")")
    }
    let first = model.shown.first!, last = model.shown.last!, picture = files.temporaryDirectory.appending(path: "sea.png"); try? files.copyItem(at: last.paintings[0].file, to: picture)
    model.add(pictures: [picture]); await until("adding a picture") { !model.pictures.isEmpty && model.pick.on[.wallpaper] != nil }
    need(model.pick.on[.wallpaper] == "yours", "pictures you add should be picked if no theme's wallpaper is on")
    for p in [Part.apps, .folders, .widgets] { model.pick.on[p] = last.id }; model.pick.on[.code] = first.id; model.pick.look = first.looks.last!.id; model.font { $0.code = "Menlo" }
    await put("a mixture"); need(model.now.on == [.wallpaper: "yours", .apps: last.id, .folders: last.id, .widgets: last.id, .code: first.id, .fonts: "yours"] && model.now.look == first.looks.last!.id && model.now.fonts.code == "Menlo", "the mixture is not on: \(model.now)")
    try? files.removeItem(at: model.pictures[0]); try? files.copyItem(at: picture, to: yourFolder.appending(path: "other.png")); await model.refresh()
    need(model.changes == [.wallpaper], "other pictures should be offered as a change"); await put("other pictures")
    let was = model.now, agent = URL.libraryDirectory.appending(path: "LaunchAgents/\(last.widgetsID).plist"); need(files.fileExists(atPath: agent.path), "the widgets have no \(agent.path)"); try? files.removeItem(at: agent)
    model.now.hidden[last.id] = Set(last.widgets.map(\.id)); model.pick = model.now   // as if all of them had been hidden
    await put("Refresh") { model.renew(); need(model.pick.hidden[last.id] == [], "Refresh should show the widgets if all of them are hidden") }
    need(model.now == was && files.fileExists(atPath: agent.path), "Refresh should bring the widgets back and change nothing else: \(model.now)")
    await put("Remove theme") { model.takeOff() }; need(model.now.on == [.wallpaper: "yours", .fonts: "yours"], "Remove theme should only leave your own pictures and fonts: \(model.now.on)")
    model.pick.on = [:]; await put("everything off"); need(model.now.on.isEmpty, "still on: \(model.now.on)")
}
/// `--look <folder> dark|light` draws every page into the folder. Nothing shows on the screen.
@MainActor func look(_ dir: String, _ tag: String) {
    let app = NSApplication.shared; app.setActivationPolicy(.prohibited); Pics.wait = true
    func shot(_ name: String, _ width: Double, _ height: Double, _ view: some View) async {
        let host = NSHostingView(rootView: view.frame(width: width, height: height).background(Color(nsColor: .windowBackgroundColor))), w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: .borderless, backing: .buffered, defer: false)
        w.appearance = NSAppearance(named: tag == "dark" ? .darkAqua : .aqua); w.contentView = host; host.layoutSubtreeIfNeeded(); try? await Task.sleep(for: .milliseconds(150)); host.layoutSubtreeIfNeeded()
        let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!; host.cacheDisplay(in: host.bounds, to: rep)
        try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.9])!.write(to: URL(fileURLWithPath: "\(dir)/\(name)-\(tag).jpg"))
    }
    Task {
        let model = Model(); _ = try? unpack(); await model.refresh(); try! files.createDirectory(atPath: dir, withIntermediateDirectories: true)
        @MainActor func page(_ id: String, _ part: Part) -> some View {
            HStack(spacing: 0) { Sidebar(page: .constant(id)).frame(width: 220); Page(page: id, part: .constant(part), hour: .constant(.noon)).safeAreaInset(edge: .bottom, spacing: 0) { Bar() } }.environmentObject(model)
        }
        for p in Part.allCases { await shot("mac-\(p.rawValue)", 1240, 1000, page("mac", p)) }
        for t in model.shown { await shot("theme-\(t.id)", 1240, 3500, page(t.id, .wallpaper)) }
        // the line at the bottom in all its states, the question, and what is new
        let bars = (0..<5).map { _ in let m = Model(); m.themes = model.themes; m.now = model.now; m.pick = model.now; return m }
        bars[0].pick.takeAll(of: model.shown.last!); bars[0].pick.on[.wallpaper] = nil; bars[1].busy = "wallpaper: on"; bars[2].trouble = "one line\nand another"; bars[3].done = true
        bars[4].now.on = [.widgets: model.shown.first!.id]; bars[4].pick = bars[4].now
        model.news = ["Kamkhoi: VS Code colours for night and day, and file icons with a pup in every folder", "The widgets use less power", "A third one"]
        await shot("bar", 1000, 900, HStack(alignment: .top, spacing: 30) { Sidebar(page: .constant("mac")).frame(width: 220); VStack(spacing: 30) { ForEach(0..<5) { Bar().environmentObject(bars[$0]) }; Permission() } }.environmentObject(model))
        exit(0)
    }
    app.run()
}
