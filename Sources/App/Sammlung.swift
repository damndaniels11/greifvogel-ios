import SwiftUI

/// Lage jeder Feder auf den Tafeln ft_<art>.jpg, in Anteilen des Bildes
struct Federtafel: Decodable {
    let w: Int, h: Int, f: [String: [Double]]
    static let alle: [String: Federtafel] = {
        guard let u = Bundle.main.url(forResource: "tafeln", withExtension: "json"), let d = try? Data(contentsOf: u), let t = try? JSONDecoder().decode([String: Federtafel].self, from: d) else { return [:] }
        return t
    }()
}

/// Ladebild: eine zufaellige Federtafel mit einem Satz zur Art
struct Ladebild: View {
    @ObservedObject var s: Szene
    private static let saetze: [String: [String]] = [
        "maeusebussard": ["Kein Greifvogel bei uns ist so verschieden gefärbt: Mäusebussarde gibt es von fast weiß bis fast schwarz."], "wespenbussard": ["Kurze, schuppenartige Federn schützen das Gesicht des Wespenbussards vor Stichen."],
        "rotmilan": ["Mehr als die Hälfte aller Rotmilane der Welt brütet in Deutschland."], "schwarzmilan": ["Der Schwarzmilan verbringt den Winter in Afrika und kommt im März zurück."],
        "habicht": ["Habichte rupfen ihre Beute gern an festen Plätzen im Wald. Dort liegen auch ihre Mauserfedern."], "sperber": ["Beim Sperber ist das Weibchen fast doppelt so schwer wie das Männchen."],
        "wanderfalke": ["Im Steilstoß wird der Wanderfalke über 300 Kilometer pro Stunde schnell."], "baumfalke": ["Der Baumfalke fängt Libellen und frisst sie im Weiterfliegen."],
        "turmfalke": ["Beim Rütteln steht der Kopf des Turmfalken still, während Flügel und Körper ausgleichen."], "merlin": ["Der Merlin ist der kleinste Falke Europas."],
        "rohrweihe": ["Rohrweihen gleiten mit V-förmig gehobenen Flügeln über das Schilf."], "kornweihe": ["Die Kornweihe hat einen Gesichtsschleier wie eine Eule und hört Mäuse im Gras."], "wiesenweihe": ["Wiesenweihen brüten heute oft mitten im Getreide."],
        "fischadler": ["Der Fischadler kann eine Zehe nach hinten drehen, damit ihm kein Fisch entgleitet."], "uhu": ["Der Uhu ist die größte Eule Europas. Seine Federohren haben mit dem Hören nichts zu tun."],
        "waldkauz": ["Das bekannte „Kuwitt“ ruft meist das Weibchen des Waldkauzes, das lange Heulen das Männchen."], "waldohreule": ["Im Winter schlafen manchmal Dutzende Waldohreulen gemeinsam in einem Baum."],
        "schleiereule": ["Die Schleiereule fängt Mäuse in völliger Dunkelheit, allein nach Gehör."], "steinkauz": ["Der Steinkauz braucht alte Obstbäume mit Höhlen und kurzes Gras davor."], "sumpfohreule": ["Die Sumpfohreule jagt oft am Tag und brütet am Boden."],
        "raufusskauz": ["Die Ohröffnungen des Raufußkauzes sitzen verschieden hoch. So hört er, wie weit unten eine Maus läuft."], "sperlingskauz": ["Der Sperlingskauz legt sich für den Winter Vorräte in Baumhöhlen an."], "habichtskauz": ["Der Habichtskauz war in Deutschland ausgestorben und lebt heute wieder im Bayerischen Wald."]
    ]
    private static let art: String = saetze.keys.sorted().randomElement() ?? "uhu"
    var body: some View {
        let a = Art.mit(Ladebild.art), laengste = Federmass.federn(a.id).max { $0.lang < $1.lang }
        ZStack {
            Color(red: 0.935, green: 0.905, blue: 0.845)
            Image(uiImage: Lader.bild("ft_" + a.id)).resizable().scaledToFill().opacity(0.96)
            LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: UnitPoint(x: 0.5, y: 0.45), endPoint: .bottom)
            VStack(alignment: .leading, spacing: 10) {
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 12) { Text(a.name).font(.system(size: 30, weight: .semibold, design: .serif)); Text(a.latein).font(.system(size: 18, design: .serif)).italic().foregroundStyle(.white.opacity(0.75)) }
                Text(Ladebild.saetze[a.id]?.first ?? "").font(.title3).frame(maxWidth: 760, alignment: .leading)
                if let f = laengste { Text("Längste Feder: \(Federmass.wort(f.name)), \(Int(f.lang)) mm").font(.subheadline).foregroundStyle(.white.opacity(0.75)) }
                HStack(spacing: 16) { ProgressView(value: min(1, Double(s.fortschritt))).frame(width: 320).tint(.white); Text(s.ladeText).font(.footnote).foregroundStyle(.white.opacity(0.75)) }.padding(.top, 10)
                if let t = Startspur.voriger { Text("Der vorige Start endete bei: \(t)").font(.caption2).foregroundStyle(.orange) }
            }.padding(.horizontal, 48).padding(.bottom, 40).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(.white)
        }.clipped()
    }
}

/// Die Sammlung: Federn jeder Art auf ihrer Tafel, Gewoelle und Lebenslauf
struct Sammlungsbild: View {
    let chronik: Chronik, start: String, maus: String, zu: () -> Void
    @State private var seite = 0
    @State private var art = ""
    private static let papier = Color(red: 0.935, green: 0.905, blue: 0.845), tinte = Color(red: 0.24, green: 0.19, blue: 0.14)
    private var wahl: String { art.isEmpty ? start : art }
    var body: some View {
        ZStack {
            Sammlungsbild.papier.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Text("Sammlung").font(.system(size: 30, weight: .semibold, design: .serif)); Spacer()
                    Picker("Seite", selection: $seite) { Text("Federn").tag(0); Text("Gewölle").tag(1); Text("Lebenslauf").tag(2) }.pickerStyle(.segmented).frame(width: 380); Spacer()
                    Button(action: zu) { Image(systemName: "xmark").font(.headline).padding(12).background(Sammlungsbild.tinte.opacity(0.10), in: Circle()) }
                }.padding(.horizontal, 36).padding(.top, 22).padding(.bottom, 12)
                if seite == 0 { federn } else if seite == 1 { gewoelle } else { lebenslauf }
            }
        }.foregroundStyle(Sammlungsbild.tinte).environment(\.colorScheme, .light)
    }
    private var federn: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Art.alle, id: \.id) { a in
                        Button { art = a.id } label: { zeile(a) }.buttonStyle(.plain)
                    }
                }.padding(.leading, 28).padding(.trailing, 12).padding(.bottom, 30)
            }.frame(width: 250)
            VStack(spacing: 10) {
                tafel(wahl)
                Text(chronik.zahl(wahl) == 0 ? "Noch keine Feder. Mauserfedern liegen von Juni bis Oktober unter Schlafbäumen und Brutplätzen." : "Tippe auf eine Feder, um zu sehen, wo du sie gefunden hast.").font(.system(.footnote, design: .serif)).foregroundStyle(Sammlungsbild.tinte.opacity(0.7))
            }.padding(.trailing, 30).padding(.bottom, 20).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func zeile(_ a: Art) -> some View {
        let n = chronik.zahl(a.id), alle = Federmass.federn(a.id).count, an = a.id == wahl
        return HStack { Text(a.name).font(.system(size: 16, weight: an ? .semibold : .regular, design: .serif)); Spacer(); Text("\(n)/\(alle)").font(.system(size: 13, design: .serif)).monospacedDigit().foregroundStyle(Sammlungsbild.tinte.opacity(n > 0 ? 0.9 : 0.4)) }.padding(.horizontal, 12).padding(.vertical, 7).background(Sammlungsbild.tinte.opacity(an ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
    }
    @State private var gewaehlt: String? = nil
    private func tafel(_ id: String) -> some View {
        let t = Federtafel.alle[id], seiten = CGFloat(t?.w ?? 2000) / CGFloat(t?.h ?? 1300)
        return Image(uiImage: Lader.bild("ft_" + id)).resizable().aspectRatio(seiten, contentMode: .fit).overlay(GeometryReader { g in
            ZStack(alignment: .topLeading) {
                ForEach(Array((t?.f ?? [:]).keys.sorted()), id: \.self) { n in feld(id, n, t!.f[n]!, g.size) }
                if let n = gewaehlt, let q = chronik.federn["\(id).\(n)"] { hinweis(id, n, q).position(x: g.size.width / 2, y: g.size.height - 24) }
            }
        }).onChange(of: id) { gewaehlt = nil }
    }
    /// Was noch fehlt, liegt als blasser Umriss unter Papier
    private func feld(_ id: String, _ n: String, _ r: [Double], _ g: CGSize) -> some View {
        let hat = chronik.hat(id, n), b = CGFloat(r[2]) * g.width, h = CGFloat(r[3]) * g.height, x = CGFloat(r[0]) * g.width, y = CGFloat(r[1]) * g.height
        return Rectangle().fill(Sammlungsbild.papier.opacity(hat ? 0.001 : 0.86)).frame(width: b, height: h).contentShape(Rectangle()).onTapGesture { gewaehlt = hat ? n : nil }.offset(x: x, y: y)
    }
    private func hinweis(_ id: String, _ n: String, _ q: Chronik.Fundfeder) -> some View {
        Text("\(Federmass.wort(n)) · \(Int(Federmass.lang(id, n))) mm · \(q.ort), \(q.tag)" + (q.zahl > 1 ? " · \(q.zahl) Stück" : "")).font(.system(size: 15, design: .serif)).padding(.horizontal, 16).padding(.vertical, 8).background(Sammlungsbild.papier, in: Capsule()).overlay(Capsule().stroke(Sammlungsbild.tinte.opacity(0.4), lineWidth: 1))
    }
    private func paare(_ d: [String: Int]) -> [(String, Int)] { d.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map { ($0.key, $0.value) } }
    private func liste(_ titel: String, _ l: [(String, String)], leer: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titel).font(.system(size: 20, weight: .semibold, design: .serif)).padding(.bottom, 4)
            if l.isEmpty { Text(leer).font(.system(.subheadline, design: .serif)).foregroundStyle(Sammlungsbild.tinte.opacity(0.6)) }
            ForEach(Array(l.enumerated()), id: \.offset) { _, z in HStack { Text(z.0); Spacer(); Text(z.1).monospacedDigit() }.font(.system(size: 16, design: .serif)); Divider() }
        }.frame(width: 340, alignment: .leading)
    }
    private var gewoelle: some View {
        ScrollView { HStack(alignment: .top, spacing: 70) {
            liste("Gewölle", paare(chronik.gewoelle).map { (Art.mit($0.0).name, "\($0.1)") }, leer: "Gewölle liegen unter den Schlafplätzen der Eulen. Dein eigener Vogel würgt ein paar Stunden nach der Mahlzeit eins aus.")
            liste("Schädel darin", paare(chronik.schaedel).map { ($0.0, "\($0.1)") }, leer: "Noch nichts bestimmt.")
            liste("Rupfungen", paare(chronik.rupfungen).map { ($0.0, "\($0.1)") }, leer: "Noch kein Vogel gerupft.")
        }.padding(40).frame(maxWidth: .infinity) }
    }
    private var lebenslauf: some View {
        let c = chronik, werte: [(String, String)] = [("Geflogen", "\(Int(c.kilometer)) km"), ("Höchster Flug über Grund", "\(Int(c.hoechstes)) m"), ("Schnellster Flug", "\(Int(c.schnellstes * 3.6)) km/h"), ("Winter in Afrika", "\(c.zuege)"), ("Mäuse in diesem Jahr", maus)]
        let brut: [(String, String)] = [("Erfolgreiche Bruten", "\(c.bruten)"), ("Junge geschlüpft", "\(c.junge)"), ("Junge ausgeflogen", "\(c.ausgeflogen)"), ("Verschiedene Federn", "\(c.federn.count) von \(Art.alle.reduce(0) { $0 + Federmass.federn($1.id).count })")]
        return ScrollView { HStack(alignment: .top, spacing: 70) { liste("Unterwegs", werte, leer: ""); liste("Familie und Sammlung", brut, leer: ""); liste("Beute", paare(c.beute).map { ($0.0, "\($0.1)") }, leer: "Noch nichts gefangen.") }.padding(40).frame(maxWidth: .infinity) }
    }
}
