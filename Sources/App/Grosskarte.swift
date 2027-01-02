import SwiftUI

/// Die Revierkarte ueber den ganzen Bildschirm: ziehen verschiebt, zwei Finger zoomen. Das Spiel steht solange still
struct Grosskarte: View {
    let stand: Stand, marken: [Kartenmarke], zu: () -> Void
    private static let bild = Lader.bild("forstkarte")
    @State private var zoom: CGFloat = 2.6
    @State private var mitte: CGPoint? = nil
    @State private var zieht: CGSize = .zero
    @State private var greift: CGFloat = 1
    @State private var kaesten = true
    @State private var hoehlen = true
    @State private var reviere = true

    private static let tinte = Color(red: 0.20, green: 0.12, blue: 0.08), papier = Color(red: 0.95, green: 0.91, blue: 0.81)
    private let breite = CGFloat(Welt.breite), tiefe = CGFloat(Welt.tiefe)
    private func massstab(_ g: CGSize) -> CGFloat { max(g.width / breite, g.height / tiefe) * min(9, max(1, zoom * greift)) }
    /// Kartenmitte in Metern, so begrenzt, dass der Bildschirm immer gefuellt ist
    private func kern(_ g: CGSize) -> CGPoint {
        let m = massstab(g), c = mitte ?? CGPoint(x: CGFloat(stand.ort.x), y: CGFloat(stand.ort.y))
        let x = c.x - zieht.width / m, y = c.y + zieht.height / m, hb = g.width / 2 / m, hh = g.height / 2 / m
        return CGPoint(x: min(breite - hb, max(hb, x)), y: min(tiefe - hh, max(hh, y)))
    }
    var body: some View {
        GeometryReader { r in
            let g = r.size, m = massstab(g), c = kern(g)
            ZStack(alignment: .topLeading) {
                Image(uiImage: Grosskarte.bild).resizable().interpolation(.high).frame(width: breite * m, height: tiefe * m).offset(x: g.width / 2 - c.x * m, y: g.height / 2 - (tiefe - c.y) * m)
                Canvas { z, _ in zeichne(&z, g, m, c) }.frame(width: g.width, height: g.height).allowsHitTesting(false)
            }
            .frame(width: g.width, height: g.height, alignment: .topLeading).clipped().contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 2).onChanged { zieht = $0.translation }.onEnded { _ in mitte = kern(g); zieht = .zero }
                .simultaneously(with: MagnificationGesture().onChanged { greift = $0 }.onEnded { v in let k = kern(g); zoom = min(9, max(1, zoom * v)); greift = 1; mitte = k }))
            .overlay(alignment: .topTrailing) { leiste }
            .overlay(alignment: .bottomTrailing) { legende }
        }.background(Grosskarte.papier)
    }
    private var leiste: some View {
        HStack(spacing: 12) {
            Button { withAnimation(.easeInOut(duration: 0.3)) { mitte = nil; zoom = max(zoom, 2.6) } } label: { Label("Zu mir", systemImage: "location.fill").padding(.horizontal, 14).padding(.vertical, 10).background(Grosskarte.papier.opacity(0.92), in: Capsule()) }
            Button(action: zu) { Image(systemName: "xmark").padding(13).background(Grosskarte.papier.opacity(0.92), in: Circle()) }
        }.font(.headline).foregroundStyle(Grosskarte.tinte).padding(.top, 24).padding(.trailing, 32)
    }
    private func schalter(_ t: String, _ f: Color, _ an: Binding<Bool>) -> some View {
        Button { an.wrappedValue.toggle() } label: { HStack(spacing: 8) { Circle().fill(f.opacity(an.wrappedValue ? 1 : 0.15)).overlay(Circle().stroke(Grosskarte.tinte, lineWidth: 1)).frame(width: 13, height: 13); Text(t).strikethrough(!an.wrappedValue) } }
    }
    private func zeile(_ t: String, _ f: Color) -> some View { HStack(spacing: 8) { Circle().fill(f).overlay(Circle().stroke(Grosskarte.tinte, lineWidth: 1)).frame(width: 13, height: 13); Text(t) } }
    private var legende: some View {
        VStack(alignment: .leading, spacing: 9) {
            zeile("Dein Horst", .orange); if marken.contains(where: { $0.sorte == .depot }) { zeile("Beuteversteck", Color(red: 0.93, green: 0.45, blue: 0.62)) }; if marken.contains(where: { $0.sorte == .fund }) { zeile("Feder oder Gewölle gesehen", .white) }; if stand.partnerOrt != nil { zeile("Dein Partner", .yellow) }; zeile("Freier Brutplatz", .green)
            schalter("Nistkästen", .cyan, $kaesten); schalter("Baumhöhlen", Color(red: 0.55, green: 0.33, blue: 0.16), $hoehlen); schalter("Besetzte Reviere", Color(red: 0.72, green: 0.16, blue: 0.13), $reviere)
        }.font(.system(.subheadline, design: .serif)).foregroundStyle(Grosskarte.tinte).padding(14).background(Grosskarte.papier.opacity(0.90), in: RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Grosskarte.tinte.opacity(0.5), lineWidth: 1)).padding(.trailing, 32).padding(.bottom, 28)
    }
    private func punkt(_ z: inout GraphicsContext, _ q: CGPoint, _ r: CGFloat, _ f: Color) {
        let p = Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)); z.fill(p, with: .color(f)); z.stroke(p, with: .color(Grosskarte.tinte), lineWidth: 1.2)
    }
    private func zeichne(_ z: inout GraphicsContext, _ g: CGSize, _ m: CGFloat, _ c: CGPoint) {
        func auf(_ x: Float, _ n: Float) -> CGPoint { CGPoint(x: g.width / 2 + (CGFloat(x) - c.x) * m, y: g.height / 2 - (CGFloat(n) - c.y) * m) }
        func da(_ q: CGPoint) -> Bool { q.x > -60 && q.y > -30 && q.x < g.width + 60 && q.y < g.height + 30 }
        let nah = m > 0.45
        for k in marken {
            let q = auf(k.x, k.n); if !da(q) { continue }
            switch k.sorte {
            case .kasten, .falken: if kaesten { punkt(&z, q, 5.5, .cyan) }
            case .hoehle, .obst: if hoehlen { punkt(&z, q, nah ? 4.5 : 3, Color(red: 0.55, green: 0.33, blue: 0.16)) }
            case .depot: punkt(&z, q, 6.5, Color(red: 0.93, green: 0.45, blue: 0.62))
            case .fund: punkt(&z, q, 5, .white)
            case .revier: if reviere { punkt(&z, q, 5, Color(red: 0.72, green: 0.16, blue: 0.13)); if nah { let t = Text(k.text).font(.system(size: 13, weight: .semibold, design: .serif)).foregroundColor(Color(red: 0.50, green: 0.08, blue: 0.06)); z.draw(t, at: CGPoint(x: q.x, y: q.y - 14)) } }
            }
        }
        for b in stand.brutOrte { punkt(&z, auf(b.x, b.y), 7, .green) }
        if let h = stand.horstOrt { punkt(&z, auf(h.x, h.y), 8, .orange) }
        if let p = stand.partnerOrt { punkt(&z, auf(p.x, p.y), 7, .yellow) }
        // Der eigene Vogel: Pfeil in Flugrichtung
        let q = auf(stand.ort.x, stand.ort.y); var w = z; w.translateBy(x: q.x, y: q.y); w.rotate(by: .radians(Double(stand.kurs)))
        var p = Path(); p.move(to: CGPoint(x: 0, y: -17)); p.addLine(to: CGPoint(x: 11, y: 13)); p.addLine(to: CGPoint(x: 0, y: 6)); p.addLine(to: CGPoint(x: -11, y: 13)); p.closeSubpath()
        w.fill(p, with: .color(.white)); w.stroke(p, with: .color(.black), lineWidth: 2)
    }
}
