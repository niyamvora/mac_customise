// Writes a Terminal.app profile from the VS Code night theme, so the two always match.  usage: terminal <night.json> <out.terminal>
import AppKit
let a = CommandLine.arguments
let theme = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: a[1]))) as! [String: Any], c = theme["colors"] as! [String: String]
func pack(_ o: Any) -> Data { try! NSKeyedArchiver.archivedData(withRootObject: o, requiringSecureCoding: false) }
func color(_ k: String) -> Data {
    let h = Int(c[k]!.dropFirst().prefix(6), radix: 16)!
    return pack(NSColor(srgbRed: CGFloat(h >> 16) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1))
}
var p: [String: Any] = ["name": "Tanaka", "type": "Window Settings", "ProfileCurrentVersion": 2.07, "FontAntialias": true, "columnCount": 100, "rowCount": 28, "shellExitAction": 1,
    "Font": pack(NSFont(name: "GeistMono-Regular", size: 13) ?? .monospacedSystemFont(ofSize: 13, weight: .regular)),
    "BackgroundColor": color("editor.background"), "TextColor": color("editor.foreground"), "TextBoldColor": color("editor.foreground"),
    "CursorColor": color("editorCursor.foreground"), "SelectionColor": color("editor.selectionBackground")]
for n in ["Black", "Red", "Green", "Yellow", "Blue", "Magenta", "Cyan", "White"] {
    p["ANSI\(n)Color"] = color("terminal.ansi\(n)"); p["ANSIBright\(n)Color"] = color("terminal.ansiBright\(n)")
}
try! PropertyListSerialization.data(fromPropertyList: p, format: .xml, options: 0).write(to: URL(fileURLWithPath: a[2]))
