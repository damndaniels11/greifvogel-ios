import SwiftUI

/// Alles, was der Spieler an der Bedienung aendern kann. Bleibt gespeichert
final class Einstellungen: ObservableObject {
    static let da = Einstellungen()
    struct Werte: Codable, Equatable {
        var fps = false, karte = true, ziele = true, werte = true, umgekehrt = false, umschauen = true, zeitlupe = false
        var gross: Double = 1, deckung: Double = 1, stick: Double = 1, schau: Double = 1
        /// Aus frueheren Fassungen: eine gemeinsame Verschiebung und Groesse je Element fuer Flug und Ansitz. Gilt nur noch, solange auf einer Seite nichts Eigenes eingestellt ist
        var orte: [String: [Double]] = [:], groessen: [String: Double] = [:]
        /// Je Seite ("flug." oder "sitz.") und Element: fester Platz, von seiner Bildschirmecke aus gemessen in Anteilen der Bildschirmhoehe, und eigene Groesse. "alle" ist die Groesse aller Knoepfe der Seite
        var plaetze: [String: [Double]] = [:], masse: [String: Double] = [:]
        /// Seiten, auf denen die alten gemeinsamen Werte nicht mehr gelten
        var ohneAlt: [String] = []
        init() {}
        /// Fehlende Angaben aus frueheren Fassungen bekommen ihren Ausgangswert, statt alles zu verwerfen
        init(from d: Decoder) throws {
            let c = try d.container(keyedBy: CodingKeys.self); func b(_ k: CodingKeys, _ v: Bool) -> Bool { (try? c.decode(Bool.self, forKey: k)) ?? v }; func z(_ k: CodingKeys) -> Double { (try? c.decode(Double.self, forKey: k)) ?? 1 }
            fps = b(.fps, false); karte = b(.karte, true); ziele = b(.ziele, true); werte = b(.werte, true); umgekehrt = b(.umgekehrt, false); umschauen = b(.umschauen, true); zeitlupe = b(.zeitlupe, false); gross = z(.gross); deckung = z(.deckung); stick = z(.stick); schau = z(.schau)
            orte = (try? c.decode([String: [Double]].self, forKey: .orte)) ?? [:]; groessen = (try? c.decode([String: Double].self, forKey: .groessen)) ?? [:]; plaetze = (try? c.decode([String: [Double]].self, forKey: .plaetze)) ?? [:]; masse = (try? c.decode([String: Double].self, forKey: .masse)) ?? [:]; ohneAlt = (try? c.decode([String].self, forKey: .ohneAlt)) ?? []
        }
    }
    @Published var w: Werte { didSet { if let d = try? JSONEncoder().encode(w) { UserDefaults.standard.set(d, forKey: "bedienung") } } }
    /// Gerade werden Knoepfe verschoben; `sitzen`: gezeigt werden die Knoepfe fuer den Ansitz
    @Published var bearbeiten = false
    @Published var sitzen = false
    /// Angetipptes Element, dessen Groesse der Regler gerade aendert
    @Published var wahl: String? = nil
    static func seite(_ sitzt: Bool) -> String { sitzt ? "sitz." : "flug." }
    /// `alt`: unter welchem Namen das Element in frueheren Fassungen gespeichert war
    func groesse(_ id: String, _ sitzt: Bool, alt: String? = nil) -> Double { let s = Einstellungen.seite(sitzt); return w.masse[s + id] ?? (w.ohneAlt.contains(s) ? nil : w.groessen[alt ?? id]) ?? 1 }
    /// Platz eines Elements, von seiner Ecke aus; `standard` gilt, solange es nicht verschoben wurde
    func platz(_ id: String, _ sitzt: Bool, alt: String? = nil, _ standard: CGSize, _ h: CGFloat) -> CGSize {
        let s = Einstellungen.seite(sitzt); if let p = w.plaetze[s + id], p.count == 2 { return CGSize(width: p[0] * h, height: p[1] * h) }
        guard !w.ohneAlt.contains(s), let o = w.orte[alt ?? id], o.count == 2 else { return standard }; return CGSize(width: standard.width + o[0] * h, height: standard.height + o[1] * h)
    }
    /// Groesse der Knoepfe einer Seite, vor der eigenen Groesse eines einzelnen Knopfs
    func knopfmass(_ sitzt: Bool) -> Double { w.gross * (w.masse[Einstellungen.seite(sitzt) + "alle"] ?? 1) }
    private func leere(_ s: String) { w.plaetze = w.plaetze.filter { !$0.key.hasPrefix(s) }; w.masse = w.masse.filter { !$0.key.hasPrefix(s) } }
    /// Setzt nur die gezeigte Seite zurueck
    func zuruecksetzen(_ sitzt: Bool) { let s = Einstellungen.seite(sitzt); leere(s); if !w.ohneAlt.contains(s) { w.ohneAlt.append(s) }; wahl = nil }
    /// Uebernimmt die Anordnung der anderen Seite: gleiche Elemente liegen danach gleich
    func uebernimm(_ sitzt: Bool) {
        let s = Einstellungen.seite(sitzt), a = Einstellungen.seite(!sitzt); leere(s); w.ohneAlt.removeAll { $0 == s }; if w.ohneAlt.contains(a) { w.ohneAlt.append(s) }
        for (k, v) in w.plaetze where k.hasPrefix(a) { w.plaetze[s + k.dropFirst(5)] = v }; for (k, v) in w.masse where k.hasPrefix(a) { w.masse[s + k.dropFirst(5)] = v }; wahl = nil
    }
    private init() { w = UserDefaults.standard.data(forKey: "bedienung").flatMap { try? JSONDecoder().decode(Werte.self, from: $0) } ?? Werte() }
}

/// Ob gerade die Knoepfe fuer den Ansitz gelten, und wie gross die Flaeche der Anzeige ist
private struct SitzSchluessel: EnvironmentKey { static let defaultValue = false }
private struct FlaecheSchluessel: EnvironmentKey { static let defaultValue = CGSize(width: 1366, height: 1024) }
extension EnvironmentValues {
    var imSitzen: Bool { get { self[SitzSchluessel.self] } set { self[SitzSchluessel.self] = newValue } }
    var flaeche: CGSize { get { self[FlaecheSchluessel.self] } set { self[FlaecheSchluessel.self] = newValue } }
}
/// Stellt ein Bedienelement an seinen eigenen festen Platz. Kein Element schiebt ein anderes: weder wenn es groesser wird, noch wenn es erscheint oder verschwindet.
/// Im Bearbeitungsmodus laesst es sich ziehen und antippen. `standard`: Abstand von der Ecke, bei `mittig` gemessen zur Mitte des Elements
struct Versetzbar: ViewModifier {
    let id: String, alt: String, ecke: Alignment, standard: CGSize, mittig: Bool, skaliert: Bool
    @ObservedObject private var e = Einstellungen.da; @Environment(\.imSitzen) private var sitzt; @Environment(\.flaeche) private var flaeche; @State private var anfang: CGSize? = nil
    init(_ id: String, alt: String? = nil, ecke: Alignment, standard: CGSize, mittig: Bool = false, skaliert: Bool = true) { self.id = id; self.alt = alt ?? id; self.ecke = ecke; self.standard = standard; self.mittig = mittig; self.skaliert = skaliert }
    private var hoehe: CGFloat { max(1, flaeche.height) }
    private func ziehe(_ d: DragGesture.Value) {
        if e.wahl != id { e.wahl = id }; let a = anfang ?? e.platz(id, sitzt, alt: alt, standard, hoehe); if anfang == nil { anfang = a }
        if abs(d.translation.width) + abs(d.translation.height) > 3 { e.w.plaetze[Einstellungen.seite(sitzt) + id] = [Double((a.width + d.translation.width) / hoehe), Double((a.height + d.translation.height) / hoehe)] }
    }
    @ViewBuilder private var rahmen: some View {
        if e.bearbeiten {
            let gewaehlt = e.wahl == id, f: Color = gewaehlt ? .green : .yellow
            RoundedRectangle(cornerRadius: 12).strokeBorder(f, style: StrokeStyle(lineWidth: gewaehlt ? 3 : 1.5, dash: gewaehlt ? [] : [6, 4])).background(f.opacity(0.12)).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { ziehe($0) }.onEnded { _ in anfang = nil })
        }
    }
    private var anker: UnitPoint { mittig ? .center : ecke == .topLeading ? .topLeading : ecke == .topTrailing ? .topTrailing : ecke == .top ? .top : ecke == .bottomLeading ? .bottomLeading : .bottomTrailing }
    func body(content: Content) -> some View {
        let p = e.platz(id, sitzt, alt: alt, standard, hoehe), g = skaliert ? e.groesse(id, sitzt, alt: alt) : 1, fertig = content.allowsHitTesting(!e.bearbeiten).overlay { rahmen }.scaleEffect(g, anchor: anker)
        if mittig { fertig.fixedSize().position(x: min(flaeche.width - 34, max(34, (ecke == .bottomTrailing ? flaeche.width : 0) + p.width)), y: min(flaeche.height - 34, max(34, flaeche.height + p.height))) }
        else { fertig.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: ecke).offset(p) }
    }
}
extension View {
    /// Anzeige an einer Bildschirmecke
    func anzeige(_ id: String, _ ecke: Alignment, _ x: CGFloat, _ y: CGFloat) -> some View { modifier(Versetzbar(id, ecke: ecke, standard: CGSize(width: x, height: y))) }
}

/// Leiste beim Verschieben: Flug oder Ansitz, Groesse eines Elements oder aller Knoepfe, zuruecksetzen, fertig
struct Bearbeitungsleiste: View {
    @ObservedObject var e = Einstellungen.da; let fertig: () -> Void
    private static let namen = ["stick": "Joystick", "werte": "Energie und Tempo", "karte": "Rundkarte", "ziele": "Aufgaben", "fps": "fps-Anzeige", "uhr": "Uhr", "fokus": "Zielanzeige", "stoss": "Stoß", "klatschen": "Klatschen", "zeit": "Bis Abend", "raffen": "Zeit raffen", "spaehen": "Spähen", "ruetteln": "Rütteln"]
    private var einzel: Binding<Double> { Binding(get: { e.wahl.map { e.groesse($0, e.sitzen) } ?? e.groesse("alle", e.sitzen) }, set: { v in e.w.masse[Einstellungen.seite(e.sitzen) + (e.wahl ?? "alle")] = v }) }
    private func zeile(_ t: String, _ w: Binding<Double>, _ r: ClosedRange<Double>) -> some View { HStack(spacing: 12) { Text(t).frame(width: 230, alignment: .leading); Slider(value: w, in: r).frame(width: 220); Text("\(Int(w.wrappedValue * 100)) %").monospacedDigit().frame(width: 54, alignment: .trailing) }.font(.subheadline) }
    var body: some View {
        VStack(spacing: 12) {
            Text("Ziehen verschiebt. Antippen wählt ein Element, dann ändert der Regler nur dessen Größe").font(.headline)
            Text(e.sitzen ? "Das hier gilt nur im Sitzen. Der Flug bleibt, wie er ist." : "Das hier gilt nur im Flug. Das Sitzen bleibt, wie es ist.").font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 16) {
                Picker("Knöpfe", selection: $e.sitzen) { Text("Im Flug").tag(false); Text("Im Sitzen").tag(true) }.pickerStyle(.segmented).frame(width: 220).onChange(of: e.sitzen) { _, _ in e.wahl = nil }
                Button("Auswahl aufheben") { e.wahl = nil }.buttonStyle(.bordered).disabled(e.wahl == nil)
                Button(e.sitzen ? "Wie im Flug" : "Wie im Sitzen") { e.uebernimm(e.sitzen) }.buttonStyle(.bordered)
                Button("Zurücksetzen") { e.zuruecksetzen(e.sitzen) }.buttonStyle(.bordered)
                Button("Fertig") { e.wahl = nil; fertig() }.buttonStyle(.borderedProminent)
            }
            zeile(e.wahl.map { "Größe: " + (Bearbeitungsleiste.namen[$0] ?? $0) } ?? (e.sitzen ? "Größe: Knöpfe im Sitzen" : "Größe: Knöpfe im Flug"), einzel, 0.5...2.2)
            zeile("Deckkraft", $e.w.deckung, 0.25...1)
        }.padding(18).background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 18)).foregroundStyle(.white)
    }
}

struct Einstellungsbild: View {
    @ObservedObject var s: Szene; @ObservedObject var e = Einstellungen.da; let verschieben: () -> Void, zu: () -> Void
    @AppStorage("jahrlaeuft") private var jahr = true
    @State private var quellen = false
    private static let rufe: String = Bundle.main.url(forResource: "rufe_quellen", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    private static let modelle: String = Bundle.main.url(forResource: "modelle_quellen", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    private func kopf(_ t: String) -> some View { Text(t).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 8) }
    private func regler(_ t: String, _ w: Binding<Double>, _ r: ClosedRange<Double>) -> some View { HStack { Text(t); Spacer(); Slider(value: w, in: r).frame(width: 240); Text("\(Int(w.wrappedValue * 100)) %").monospacedDigit().frame(width: 56, alignment: .trailing) } }
    var body: some View {
        ZStack {
            Color.black.opacity(0.74)
            if quellen {
                VStack(alignment: .leading, spacing: 14) {
                    HStack { Text("Quellen").font(.system(size: 28, weight: .semibold, design: .serif)); Spacer(); Button("Zurück") { quellen = false }.buttonStyle(.borderedProminent) }
                    Text("Die Rufe sind echte Aufnahmen, geschnitten und entrauscht. Freie Lizenzen, teils nur für nichtkommerzielle Nutzung.").font(.footnote).foregroundStyle(.secondary)
                    ScrollView { VStack(alignment: .leading, spacing: 12) { Text("Tonaufnahmen").font(.headline); Text(Einstellungsbild.rufe).font(.caption); Text("Modelle und Karte").font(.headline); Text(Einstellungsbild.modelle).font(.caption) }.frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 560)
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
                Toggle("Zeitlupe im Augenblick des Zugriffs", isOn: $e.w.zeitlupe)
                kopf("JAHRESZEIT")
                HStack { Text("Jetzt im Revier"); Spacer(); Picker("Jahreszeit", selection: Binding(get: { s.jahreszeit }, set: { n in if let z = Startbild.zeiten.first(where: { $0.0 == n }) { s.stelleJahr(z.2) } })) { ForEach(Startbild.zeiten, id: \.0) { Text($0.0).tag($0.0) } }.pickerStyle(.segmented).frame(width: 360) }
                Toggle("Jahreszeit läuft weiter: nach jeder Nacht sind fünf Tage vergangen", isOn: $jahr).onChange(of: jahr) { s.jahrLaeuft(jahr) }
                kopf("STEUERUNG")
                regler("Empfindlichkeit des Sticks", $e.w.stick, 0.5...1.6); Toggle("Hoch und runter vertauschen (Stick nach unten = steigen)", isOn: $e.w.umgekehrt)
                Toggle("Mit dem rechten Daumen umschauen (rechts über den Bildschirm wischen)", isOn: $e.w.umschauen); if e.w.umschauen { regler("Empfindlichkeit beim Umschauen", $e.w.schau, 0.4...2) }
                HStack { Text("Tonaufnahmen, Modelle und Karte"); Spacer(); Button("Quellen ansehen") { quellen = true }.buttonStyle(.bordered) }
            }.frame(width: 660).tint(.yellow)
            }
        }.foregroundStyle(.white)
    }
}
