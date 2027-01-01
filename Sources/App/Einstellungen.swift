import SwiftUI

/// Alles, was der Spieler an der Bedienung aendern kann. Bleibt gespeichert
final class Einstellungen: ObservableObject {
    static let da = Einstellungen()
    struct Werte: Codable, Equatable {
        var fps = false, karte = true, ziele = true, werte = true, umgekehrt = false, umschauen = true
        var gross: Double = 1, deckung: Double = 1, stick: Double = 1, schau: Double = 1
        /// Verschiebung je Bedienelement, als Anteil der Bildschirmhoehe
        var orte: [String: [Double]] = [:]
        /// Eigene Groesse einzelner Elemente, 1 = normal
        var groessen: [String: Double] = [:]
        init() {}
        /// Fehlende Angaben aus frueheren Fassungen bekommen ihren Ausgangswert, statt alles zu verwerfen
        init(from d: Decoder) throws {
            let c = try d.container(keyedBy: CodingKeys.self); func b(_ k: CodingKeys, _ v: Bool) -> Bool { (try? c.decode(Bool.self, forKey: k)) ?? v }; func z(_ k: CodingKeys) -> Double { (try? c.decode(Double.self, forKey: k)) ?? 1 }
            fps = b(.fps, false); karte = b(.karte, true); ziele = b(.ziele, true); werte = b(.werte, true); umgekehrt = b(.umgekehrt, false); umschauen = b(.umschauen, true); gross = z(.gross); deckung = z(.deckung); stick = z(.stick); schau = z(.schau)
            orte = (try? c.decode([String: [Double]].self, forKey: .orte)) ?? [:]; groessen = (try? c.decode([String: Double].self, forKey: .groessen)) ?? [:]
        }
    }
    @Published var w: Werte { didSet { if let d = try? JSONEncoder().encode(w) { UserDefaults.standard.set(d, forKey: "bedienung") } } }
    /// Gerade werden Knoepfe verschoben; `sitzen`: gezeigt werden die Knoepfe fuer den Ansitz
    @Published var bearbeiten = false
    @Published var sitzen = false
    /// Angetipptes Element, dessen Groesse der Regler gerade aendert
    @Published var wahl: String? = nil
    func groesse(_ id: String) -> Double { w.groessen[id] ?? 1 }
    private init() { w = UserDefaults.standard.data(forKey: "bedienung").flatMap { try? JSONDecoder().decode(Werte.self, from: $0) } ?? Werte() }
    func ort(_ id: String, _ h: CGFloat) -> CGSize { let o = w.orte[id] ?? [0, 0]; return CGSize(width: o[0] * h, height: o[1] * h) }
}

/// Macht ein Bedienelement im Bearbeitungsmodus verschiebbar und einzeln in der Groesse aenderbar. `skaliert`: das Element wird hier vergroessert, sonst kuemmert es sich selbst darum
struct Versetzbar: ViewModifier {
    let id: String, skaliert: Bool; @ObservedObject private var e = Einstellungen.da; @State private var anfang: [Double]? = nil
    init(id: String, skaliert: Bool) { self.id = id; self.skaliert = skaliert }
    private var hoehe: CGFloat { UIScreen.main.bounds.height }
    private func ziehe(_ d: DragGesture.Value) {
        if e.wahl != id { e.wahl = id }; let a = anfang ?? (e.w.orte[id] ?? [0, 0]); if anfang == nil { anfang = a }
        if abs(d.translation.width) + abs(d.translation.height) > 3 { e.w.orte[id] = [a[0] + d.translation.width / hoehe, a[1] + d.translation.height / hoehe] }
    }
    @ViewBuilder private var rahmen: some View {
        if e.bearbeiten {
            let gewaehlt = e.wahl == id, f: Color = gewaehlt ? .green : .yellow
            RoundedRectangle(cornerRadius: 12).strokeBorder(f, style: StrokeStyle(lineWidth: gewaehlt ? 3 : 1.5, dash: gewaehlt ? [] : [6, 4])).background(f.opacity(0.12)).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { ziehe($0) }.onEnded { _ in anfang = nil })
        }
    }
    func body(content: Content) -> some View { content.allowsHitTesting(!e.bearbeiten).overlay { rahmen }.scaleEffect(skaliert ? e.groesse(id) : 1).offset(e.ort(id, hoehe)) }
}
extension View { func versetzbar(_ id: String, skaliert: Bool = true) -> some View { modifier(Versetzbar(id: id, skaliert: skaliert)) } }

/// Leiste beim Verschieben: Flug oder Ansitz, Groesse eines Elements oder aller Knoepfe, zuruecksetzen, fertig
struct Bearbeitungsleiste: View {
    @ObservedObject var e = Einstellungen.da; let fertig: () -> Void
    private static let namen = ["stick": "Joystick", "werte": "Energie und Tempo", "karte": "Rundkarte", "ziele": "Aufgaben", "fps": "fps-Anzeige", "uhr": "Uhr"]
    private var einzel: Binding<Double> { Binding(get: { e.wahl.map { e.groesse($0) } ?? e.w.gross }, set: { v in if let w = e.wahl { e.w.groessen[w] = v } else { e.w.gross = v } }) }
    private func zeile(_ t: String, _ w: Binding<Double>, _ r: ClosedRange<Double>) -> some View { HStack(spacing: 12) { Text(t).frame(width: 230, alignment: .leading); Slider(value: w, in: r).frame(width: 220); Text("\(Int(w.wrappedValue * 100)) %").monospacedDigit().frame(width: 54, alignment: .trailing) }.font(.subheadline) }
    var body: some View {
        VStack(spacing: 12) {
            Text("Ziehen verschiebt. Antippen wählt ein Element, dann ändert der Regler nur dessen Größe").font(.headline)
            HStack(spacing: 16) {
                Picker("Knöpfe", selection: $e.sitzen) { Text("Im Flug").tag(false); Text("Im Sitzen").tag(true) }.pickerStyle(.segmented).frame(width: 220)
                Button("Auswahl aufheben") { e.wahl = nil }.buttonStyle(.bordered).disabled(e.wahl == nil)
                Button("Zurücksetzen") { e.w.orte = [:]; e.w.groessen = [:]; e.w.gross = 1; e.w.deckung = 1; e.wahl = nil }.buttonStyle(.bordered)
                Button("Fertig") { e.wahl = nil; fertig() }.buttonStyle(.borderedProminent)
            }
            zeile(e.wahl.map { "Größe: " + (Bearbeitungsleiste.namen[$0] ?? $0) } ?? "Größe: alle Knöpfe", einzel, 0.5...2.2)
            zeile("Deckkraft", $e.w.deckung, 0.25...1)
        }.padding(18).background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 18)).foregroundStyle(.white)
    }
}

struct Einstellungsbild: View {
    @ObservedObject var s: Szene; @ObservedObject var e = Einstellungen.da; let verschieben: () -> Void, zu: () -> Void
    @State private var quellen = false
    private static let rufe: String = Bundle.main.url(forResource: "rufe_quellen", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    private func kopf(_ t: String) -> some View { Text(t).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 8) }
    private func regler(_ t: String, _ w: Binding<Double>, _ r: ClosedRange<Double>) -> some View { HStack { Text(t); Spacer(); Slider(value: w, in: r).frame(width: 240); Text("\(Int(w.wrappedValue * 100)) %").monospacedDigit().frame(width: 56, alignment: .trailing) } }
    var body: some View {
        ZStack {
            Color.black.opacity(0.74)
            if quellen {
                VStack(alignment: .leading, spacing: 14) {
                    HStack { Text("Quellen der Tonaufnahmen").font(.system(size: 28, weight: .semibold, design: .serif)); Spacer(); Button("Zurück") { quellen = false }.buttonStyle(.borderedProminent) }
                    Text("Die Rufe sind echte Aufnahmen, geschnitten und entrauscht. Freie Lizenzen, teils nur für nichtkommerzielle Nutzung.").font(.footnote).foregroundStyle(.secondary)
                    ScrollView { Text(Einstellungsbild.rufe).font(.caption).frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 560)
                }.frame(width: 720).tint(.yellow)
            } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack { Text("Einstellungen").font(.system(size: 32, weight: .semibold, design: .serif)); Spacer(); Button("Fertig", action: zu).buttonStyle(.borderedProminent) }
                kopf("BILD")
                HStack { Text("Bildrate"); Spacer(); Picker("Bildrate", selection: $s.bilderZiel) { Text("60 fps").tag(60); Text("120 fps").tag(120) }.pickerStyle(.segmented).frame(width: 200) }
                Toggle("fps im Spiel anzeigen", isOn: $e.w.fps)
                kopf("ANZEIGE")
                Toggle("Rundkarte", isOn: $e.w.karte); Toggle("Energie, Ausdauer und Tempo", isOn: $e.w.werte); Toggle("Aufgaben", isOn: $e.w.ziele)
                regler("Größe aller Knöpfe", $e.w.gross, 0.5...2.2); regler("Deckkraft der Knöpfe", $e.w.deckung, 0.25...1)
                HStack { Text("Lage und Größe jedes Knopfs, des Joysticks und der Anzeigen"); Spacer(); Button("Anpassen", action: verschieben).buttonStyle(.bordered) }
                kopf("STEUERUNG")
                regler("Empfindlichkeit des Sticks", $e.w.stick, 0.5...1.6); Toggle("Hoch und runter vertauschen (Stick nach unten = steigen)", isOn: $e.w.umgekehrt)
                Toggle("Mit dem rechten Daumen umschauen (rechts über den Bildschirm wischen)", isOn: $e.w.umschauen); if e.w.umschauen { regler("Empfindlichkeit beim Umschauen", $e.w.schau, 0.4...2) }
                HStack { Text("Tonaufnahmen"); Spacer(); Button("Quellen ansehen") { quellen = true }.buttonStyle(.bordered) }
            }.frame(width: 660).tint(.yellow)
            }
        }.foregroundStyle(.white)
    }
}
