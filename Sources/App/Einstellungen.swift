import SwiftUI

/// Alles, was der Spieler an der Bedienung aendern kann. Bleibt gespeichert
final class Einstellungen: ObservableObject {
    static let da = Einstellungen()
    struct Werte: Codable, Equatable {
        var fps = false, karte = true, ziele = true, werte = true, umgekehrt = false
        var gross: Double = 1, deckung: Double = 1, stick: Double = 1
        /// Verschiebung je Bedienelement, als Anteil der Bildschirmhoehe
        var orte: [String: [Double]] = [:]
    }
    @Published var w: Werte { didSet { if let d = try? JSONEncoder().encode(w) { UserDefaults.standard.set(d, forKey: "bedienung") } } }
    /// Gerade werden Knoepfe verschoben; `sitzen`: gezeigt werden die Knoepfe fuer den Ansitz
    @Published var bearbeiten = false
    @Published var sitzen = false
    private init() { w = UserDefaults.standard.data(forKey: "bedienung").flatMap { try? JSONDecoder().decode(Werte.self, from: $0) } ?? Werte() }
    func ort(_ id: String, _ h: CGFloat) -> CGSize { let o = w.orte[id] ?? [0, 0]; return CGSize(width: o[0] * h, height: o[1] * h) }
}

/// Macht ein Bedienelement im Bearbeitungsmodus verschiebbar
struct Versetzbar: ViewModifier {
    let id: String; @ObservedObject private var e = Einstellungen.da; @State private var anfang: [Double]? = nil
    private var hoehe: CGFloat { UIScreen.main.bounds.height }
    func body(content: Content) -> some View {
        content.allowsHitTesting(!e.bearbeiten).overlay {
            if e.bearbeiten {
                RoundedRectangle(cornerRadius: 12).strokeBorder(.yellow, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])).background(Color.yellow.opacity(0.10)).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { d in
                        let a = anfang ?? (e.w.orte[id] ?? [0, 0]); if anfang == nil { anfang = a }; e.w.orte[id] = [a[0] + d.translation.width / hoehe, a[1] + d.translation.height / hoehe]
                    }.onEnded { _ in anfang = nil })
            }
        }.offset(e.ort(id, hoehe))
    }
}
extension View { func versetzbar(_ id: String) -> some View { modifier(Versetzbar(id: id)) } }

/// Leiste beim Verschieben: Flug oder Ansitz, Groesse, zuruecksetzen, fertig
struct Bearbeitungsleiste: View {
    @ObservedObject var e = Einstellungen.da; let fertig: () -> Void
    var body: some View {
        VStack(spacing: 12) {
            Text("Zieh jedes Element dorthin, wo du es haben willst").font(.headline)
            HStack(spacing: 16) {
                Picker("Knöpfe", selection: $e.sitzen) { Text("Im Flug").tag(false); Text("Im Sitzen").tag(true) }.pickerStyle(.segmented).frame(width: 220)
                Button("Zurücksetzen") { e.w.orte = [:]; e.w.gross = 1; e.w.deckung = 1 }.buttonStyle(.bordered)
                Button("Fertig", action: fertig).buttonStyle(.borderedProminent)
            }
            HStack(spacing: 12) { Text("Größe"); Slider(value: $e.w.gross, in: 0.7...1.5).frame(width: 170); Text("Deckkraft"); Slider(value: $e.w.deckung, in: 0.25...1).frame(width: 170) }.font(.subheadline)
        }.padding(18).background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 18)).foregroundStyle(.white)
    }
}

struct Einstellungsbild: View {
    @ObservedObject var s: Szene; @ObservedObject var e = Einstellungen.da; let verschieben: () -> Void, zu: () -> Void
    private func kopf(_ t: String) -> some View { Text(t).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 8) }
    private func regler(_ t: String, _ w: Binding<Double>, _ r: ClosedRange<Double>) -> some View { HStack { Text(t); Spacer(); Slider(value: w, in: r).frame(width: 240); Text("\(Int(w.wrappedValue * 100)) %").monospacedDigit().frame(width: 56, alignment: .trailing) } }
    var body: some View {
        ZStack {
            Color.black.opacity(0.74)
            VStack(alignment: .leading, spacing: 12) {
                HStack { Text("Einstellungen").font(.system(size: 32, weight: .semibold, design: .serif)); Spacer(); Button("Fertig", action: zu).buttonStyle(.borderedProminent) }
                kopf("BILD")
                HStack { Text("Bildrate"); Spacer(); Picker("Bildrate", selection: $s.bilderZiel) { Text("60 fps").tag(60); Text("120 fps").tag(120) }.pickerStyle(.segmented).frame(width: 200) }
                Toggle("fps im Spiel anzeigen", isOn: $e.w.fps)
                kopf("ANZEIGE")
                Toggle("Rundkarte", isOn: $e.w.karte); Toggle("Energie, Ausdauer und Tempo", isOn: $e.w.werte); Toggle("Aufgaben", isOn: $e.w.ziele)
                regler("Größe der Knöpfe", $e.w.gross, 0.7...1.5); regler("Deckkraft der Knöpfe", $e.w.deckung, 0.25...1)
                HStack { Text("Lage der Knöpfe, des Sticks und der Anzeigen"); Spacer(); Button("Verschieben", action: verschieben).buttonStyle(.bordered) }
                kopf("STEUERUNG")
                regler("Empfindlichkeit des Sticks", $e.w.stick, 0.5...1.6); Toggle("Hoch und runter vertauschen (Stick nach unten = steigen)", isOn: $e.w.umgekehrt)
            }.frame(width: 620).tint(.yellow)
        }.foregroundStyle(.white)
    }
}
