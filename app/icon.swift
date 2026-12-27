// The app's own icon: the parts of a theme as tiles, a wallpaper, a widget, app icons and letters. It takes nothing from the themes, so it stays right when new ones come.
import SwiftUI

struct Emblem: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 186, style: .continuous)   // macOS's own shape: 824 of 1024, and a shadow
        ZStack {
            fade(0x34406F, 0x171C36)
            VStack(spacing: 30) {
                HStack(spacing: 30) { tile(388, 332, landscape); tile(224, 332, clock) }
                HStack(spacing: 30) { tile(224, 280, apps); tile(388, 280, letters) }
            }
        }.frame(width: 824, height: 824).clipShape(shape).overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 5))
            .compositingGroup().shadow(color: .black.opacity(0.3), radius: 12, y: 10).frame(width: 1024, height: 1024)
    }
    private var landscape: some View {
        ZStack(alignment: .topLeading) {
            fade(0x7A4BA0, 0xEC6A7F, 0xFFB46F, 0xFFE0A6)
            Circle().fill(Color(0xFFF3CF)).frame(width: 104, height: 104).shadow(color: Color(0xFFF3CF).opacity(0.7), radius: 26).position(x: 194, y: 168)
            Hill(tops: [0.62, 0.5, 0.66, 0.56]).fill(fade(0xC95F7C, 0x9C4675)); Hill(tops: [0.86, 0.74, 0.68, 0.84]).fill(fade(0x6B3468, 0x47254F))
        }
    }
    private var clock: some View {
        ZStack {
            fade(0xFFFFFF, 0xE8EBF3); Circle().stroke(Color(0x2B3355), lineWidth: 18).frame(width: 138, height: 138)
            Path { $0.addLines([CGPoint(x: 112, y: 122), CGPoint(x: 112, y: 166), CGPoint(x: 143, y: 184)]) }.stroke(Color(0xEC5F6F), style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
        }
    }
    private var apps: some View {
        ZStack {
            fade(0x57C09A, 0x2C8E74)
            VStack(spacing: 22) { ForEach(0..<2) { row in HStack(spacing: 22) { ForEach(0..<2) { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(row == 0 && $0 == 1 ? Color(0xFFD75E) : .white).frame(width: 62, height: 62) } } } }
        }
    }
    private var letters: some View { ZStack { fade(0xFFC65C, 0xF2913D); Text("Aa").font(.system(size: 182, weight: .heavy, design: .rounded)).foregroundStyle(.white) } }
    private func fade(_ c: Int...) -> LinearGradient { LinearGradient(colors: c.map { Color($0) }, startPoint: .top, endPoint: .bottom) }
    private func tile(_ w: Double, _ h: Double, _ art: some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: 62, style: .continuous)
        return art.frame(width: w, height: h).clipShape(shape).overlay(shape.strokeBorder(.white.opacity(0.28), lineWidth: 4)).compositingGroup().shadow(color: .black.opacity(0.28), radius: 15, y: 10)
    }
}
/// Land from one edge to the other, with its top at these heights.
struct Hill: Shape {
    let tops: [Double]
    func path(in r: CGRect) -> Path {
        let step = r.width / Double(tops.count - 1); var p = Path(), x = r.minX
        p.move(to: CGPoint(x: x, y: r.maxY)); p.addLine(to: CGPoint(x: x, y: r.height * tops[0]))
        for (a, b) in zip(tops, tops.dropFirst()) { p.addCurve(to: CGPoint(x: x + step, y: r.height * b), control1: CGPoint(x: x + step / 2, y: r.height * a), control2: CGPoint(x: x + step / 2, y: r.height * b)); x += step }
        p.addLine(to: CGPoint(x: x, y: r.maxY)); return p
    }
}

/// `--icon <file>` draws it, for `make`.
@MainActor func icon(_ file: String) {
    NSApplication.shared.setActivationPolicy(.prohibited)
    try! NSBitmapImageRep(cgImage: ImageRenderer(content: Emblem()).cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
}
