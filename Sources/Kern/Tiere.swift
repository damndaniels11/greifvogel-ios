import Foundation

enum TierArt: Int, CaseIterable { case feldmaus, waldmaus, kaninchen, hase, reh, rehbock, fuchs, iltis, schaf, kuh, pferd, kraehe, taube, star, fasan, kroete, ente, reiher, rotkehlchen, ratte, igel, hoernchen, sperling, lerche, schwalbe, libelle, fisch, regenwurm, wespennest, aas, wespe, wabe, ast, gruen, halm, fetzen, sgreif, sbussard, sturmfalke, swaldohreule, bussard, milan, turmfalke, wanderfalke, kauz, schleiereule }

struct Tierdaten {
    var name: String, zahl: Int, gruppe = 1, innen: Float = 30, aussen: Float = 320
    var gehen: Float = 0.8, rennen: Float = 4, flucht: Float = 0, fliegt: Float = 0      // m/s; Fluchtabstand in m; Fluggeschwindigkeit
    var tag: Float = 1, nacht: Float = 1                                                // Anteil, der dann unterwegs ist
    var raum: Set<Boden> = [.wiese, .sonst], kg: Float = 1, auffall: Float = 1     // Gewicht; wie weit sie zu sehen ist
    static let alle: [TierArt: Tierdaten] = [
        .feldmaus: Tierdaten(name: "Feldmaus", zahl: 96, innen: 15, aussen: 250, gehen: 0.75, rennen: 2.1, tag: 0.95, nacht: 0.6, raum: [.wiese, .sonst, .acker, .obst], kg: 0.022),
        .waldmaus: Tierdaten(name: "Waldmaus", zahl: 27, innen: 15, aussen: 220, gehen: 0.9, rennen: 2.5, tag: 0, nacht: 1, raum: [.wald, .gebuesch, .obst, .sonst], kg: 0.02),
        .kaninchen: Tierdaten(name: "Jungkaninchen", zahl: 2, gruppe: 4, innen: 40, aussen: 330, gehen: 0.7, rennen: 7, flucht: 16, tag: 0.5, nacht: 1, raum: [.wiese, .obst, .gebuesch, .sonst], kg: 0.38, auffall: 1.9),
        .hase: Tierdaten(name: "Feldhase", zahl: 4, innen: 60, aussen: 420, gehen: 0.9, rennen: 14, flucht: 14, tag: 0.5, nacht: 1, raum: [.acker, .wiese, .sonst], kg: 3.2, auffall: 2.2),
        .reh: Tierdaten(name: "Reh", zahl: 2, gruppe: 3, innen: 90, aussen: 520, gehen: 0.9, rennen: 11, flucht: 13, tag: 0.5, nacht: 1, raum: [.wiese, .acker, .wald, .sonst], kg: 20, auffall: 4),
        .rehbock: Tierdaten(name: "Rehbock", zahl: 1, innen: 90, aussen: 520, gehen: 0.9, rennen: 11, flucht: 13, tag: 0.6, nacht: 1, raum: [.wiese, .acker, .wald, .sonst], kg: 22, auffall: 4),
        .fuchs: Tierdaten(name: "Rotfuchs", zahl: 2, innen: 90, aussen: 420, gehen: 1.5, rennen: 9, flucht: 9, tag: 0.3, nacht: 1, raum: [.wiese, .acker, .wald, .obst, .sonst, .gebuesch], kg: 6, auffall: 3),
        .iltis: Tierdaten(name: "Iltis", zahl: 1, innen: 60, aussen: 300, gehen: 1.1, rennen: 5, flucht: 8, tag: 0, nacht: 1, raum: [.wiese, .gebuesch, .obst, .sonst], kg: 1.1, auffall: 1.8),
        .kraehe: Tierdaten(name: "Rabenkrähe", zahl: 3, gruppe: 4, innen: 50, aussen: 420, gehen: 0.45, rennen: 1, flucht: 11, fliegt: 10.5, nacht: 1, raum: [.acker, .wiese, .sonst], kg: 0.5, auffall: 2),
        .taube: Tierdaten(name: "Ringeltaube", zahl: 2, gruppe: 5, innen: 50, aussen: 420, gehen: 0.35, rennen: 1, flucht: 24, fliegt: 14, nacht: 1, raum: [.acker, .wiese, .obst], kg: 0.5, auffall: 1.8),
        .star: Tierdaten(name: "Star", zahl: 2, gruppe: 14, innen: 50, aussen: 380, gehen: 0.4, rennen: 1, flucht: 20, fliegt: 12, nacht: 0, raum: [.wiese, .obst], kg: 0.08, auffall: 1.3),
        .fasan: Tierdaten(name: "Fasan", zahl: 2, innen: 50, aussen: 380, gehen: 0.6, rennen: 4, flucht: 10, fliegt: 11.5, nacht: 0, raum: [.acker, .wiese, .gebuesch, .sonst], kg: 1.2, auffall: 2.2),
        .kroete: Tierdaten(name: "Erdkröte", zahl: 9, innen: 15, aussen: 180, gehen: 0.12, rennen: 0.3, tag: 0, nacht: 1, raum: [.wald, .wiese, .obst, .gebuesch, .sonst], kg: 0.05, auffall: 0.9),
        .ente: Tierdaten(name: "Stockente", zahl: 1, gruppe: 4, innen: 40, aussen: 600, gehen: 0.35, rennen: 1, flucht: 16, fliegt: 15, raum: [.wasser], kg: 1.05, auffall: 2),
        .reiher: Tierdaten(name: "Graureiher", zahl: 1, innen: 70, aussen: 500, gehen: 0.3, rennen: 1, flucht: 26, fliegt: 10, nacht: 0.4, raum: [.wiese, .wasser], kg: 1.5, auffall: 3),
        .rotkehlchen: Tierdaten(name: "Rotkehlchen", zahl: 5, innen: 12, aussen: 160, gehen: 0.3, rennen: 1, flucht: 9, fliegt: 8, nacht: 0, raum: [.gebuesch, .obst, .wald, .siedlung], kg: 0.017, auffall: 0.9),
        .ratte: Tierdaten(name: "Wanderratte", zahl: 4, innen: 20, aussen: 260, gehen: 0.8, rennen: 3.2, flucht: 5, tag: 0.1, nacht: 1, raum: [.siedlung, .gebuesch, .sonst, .wiese, .acker], kg: 0.28, auffall: 1.3),
        .igel: Tierdaten(name: "Igel", zahl: 5, innen: 25, aussen: 300, gehen: 0.35, rennen: 0.9, tag: 0, nacht: 1, raum: [.wiese, .obst, .gebuesch, .siedlung, .sonst], kg: 0.8, auffall: 1.7),
        .hoernchen: Tierdaten(name: "Eichhörnchen", zahl: 3, innen: 25, aussen: 260, gehen: 1.2, rennen: 5, flucht: 9, nacht: 0, raum: [.wald, .obst, .gebuesch], kg: 0.33, auffall: 1.5),
        .sperling: Tierdaten(name: "Feldsperling", zahl: 3, gruppe: 7, innen: 25, aussen: 260, gehen: 0.3, rennen: 1, flucht: 12, fliegt: 9, nacht: 0, raum: [.gebuesch, .siedlung, .obst, .acker], kg: 0.026, auffall: 1.1),
        .lerche: Tierdaten(name: "Feldlerche", zahl: 6, innen: 40, aussen: 380, gehen: 0.35, rennen: 1, flucht: 13, fliegt: 9, nacht: 0, raum: [.acker, .wiese], kg: 0.036, auffall: 1.3),
        .schwalbe: Tierdaten(name: "Rauchschwalbe", zahl: 1, gruppe: 9, innen: 50, aussen: 420, fliegt: 9.5, nacht: 0, raum: [.wiese, .acker, .siedlung, .wasser, .sonst, .obst], kg: 0.019, auffall: 1.5),
        .libelle: Tierdaten(name: "Großlibelle", zahl: 5, innen: 20, aussen: 200, fliegt: 4.5, nacht: 0, raum: [.wiese, .wasser, .gebuesch, .sonst], kg: 0.006, auffall: 0.9),
        .fisch: Tierdaten(name: "Rotauge", zahl: 9, innen: 20, aussen: 620, gehen: 0.35, rennen: 1.4, raum: [.wasser], kg: 0.35, auffall: 1.6),
        .regenwurm: Tierdaten(name: "Regenwurm", zahl: 9, innen: 10, aussen: 120, gehen: 0.003, tag: 0.25, nacht: 1, raum: [.wiese, .acker, .obst], kg: 0.008, auffall: 0.45),
        .wespennest: Tierdaten(name: "Wespennest", zahl: 4, innen: 50, aussen: 420, gehen: 0, nacht: 0.5, raum: [.wiese, .obst, .gebuesch, .wald, .sonst], kg: 0.25, auffall: 0.62),
        // Wespen fliegen zwischen Futterplatz und Nest hin und her; wer ihnen folgt, findet das Nest
        .wespe: Tierdaten(name: "Wespe", zahl: 16, innen: 15, aussen: 560, fliegt: 5.5, nacht: 0, raum: [.wiese, .obst, .gebuesch, .wald, .sonst], kg: 0.0001, auffall: 1.0),
        .wabe: Tierdaten(name: "Wespenwabe", zahl: 0, gehen: 0, kg: 0.14, auffall: 1),
        // Nistmaterial: liegt als Fallholz im Wald oder steht als duerrer Ast im Baum. Nur da, solange der Vogel baut
        .ast: Tierdaten(name: "Dürrer Ast", zahl: 9, innen: 18, aussen: 210, gehen: 0, raum: [.wald, .gebuesch, .obst], kg: 0.05, auffall: 1.5), .gruen: Tierdaten(name: "Grüner Zweig", zahl: 5, innen: 18, aussen: 210, gehen: 0, raum: [.wald, .gebuesch, .obst], kg: 0.05, auffall: 1.4),
        .halm: Tierdaten(name: "Halme", zahl: 7, innen: 14, aussen: 190, gehen: 0, raum: [.wiese, .acker, .sonst], kg: 0.02, auffall: 1.3), .fetzen: Tierdaten(name: "Lumpen", zahl: 7, innen: 20, aussen: 260, gehen: 0, raum: [.acker, .wiese, .sonst, .weg], kg: 0.03, auffall: 1.9),
        .aas: Tierdaten(name: "Aas", zahl: 2, innen: 90, aussen: 480, gehen: 0, raum: [.acker, .wiese, .sonst], kg: 0.9, auffall: 3.6),
        // Alle uebrigen Greife und Eulen am Schlafplatz: gibt es nur, wenn der Uhu jagt
        .sgreif: Tierdaten(name: "Greifvogel", zahl: 0, innen: 90, aussen: 620, flucht: 9, fliegt: 9.5, tag: 0, nacht: 1, raum: [.wald, .gebuesch], kg: 0.5, auffall: 2.2),
        .sbussard: Tierdaten(name: "Mäusebussard am Schlafplatz", zahl: 0, innen: 90, aussen: 380, flucht: 9, fliegt: 10.5, tag: 0, nacht: 1, raum: [.wald, .gebuesch], kg: 0.85, auffall: 2.4),
        .sturmfalke: Tierdaten(name: "Turmfalke am Schlafplatz", zahl: 0, innen: 70, aussen: 340, flucht: 9, fliegt: 9, tag: 0, nacht: 1, raum: [.wald, .gebuesch], kg: 0.2, auffall: 1.9),
        .swaldohreule: Tierdaten(name: "Waldohreule", zahl: 0, innen: 70, aussen: 340, flucht: 11, fliegt: 7.5, tag: 0, nacht: 1, raum: [.wald, .gebuesch], kg: 0.28, auffall: 1.9),
        .schaf: Tierdaten(name: "Schaf", zahl: 0, gehen: 0.5, kg: 70, auffall: 3), .kuh: Tierdaten(name: "Kuh", zahl: 0, gehen: 0.6, kg: 650, auffall: 5), .pferd: Tierdaten(name: "Pferd", zahl: 0, gehen: 1.0, rennen: 8, kg: 500, auffall: 5),
        .bussard: Tierdaten(name: "Mäusebussard", zahl: 0, fliegt: 10.5, nacht: 0, kg: 0.9, auffall: 4), .milan: Tierdaten(name: "Rotmilan", zahl: 0, fliegt: 10, nacht: 0, kg: 1, auffall: 4), .turmfalke: Tierdaten(name: "Turmfalke", zahl: 0, fliegt: 9, nacht: 0, kg: 0.2, auffall: 3), .wanderfalke: Tierdaten(name: "Wanderfalke", zahl: 0, fliegt: 15, nacht: 0, kg: 0.8, auffall: 3),
        .kauz: Tierdaten(name: "Waldkauz", zahl: 0, fliegt: 7.5, tag: 0, kg: 0.48, auffall: 3), .schleiereule: Tierdaten(name: "Schleiereule", zahl: 0, fliegt: 6.5, tag: 1, kg: 0.31, auffall: 3)
    ]
    /// Voegel, die nachts auf einem Schlafbaum sitzen
    static let schlaefer: Set<TierArt> = [.taube, .kraehe, .sbussard, .sturmfalke, .swaldohreule, .sgreif]
    static let uhuBeute = ["habicht", "sperber", "rotmilan", "schwarzmilan", "wespenbussard", "wanderfalke", "baumfalke", "merlin", "waldkauz", "steinkauz", "raufusskauz", "sperlingskauz", "habichtskauz", "rohrweihe", "kornweihe", "wiesenweihe", "sumpfohreule"]
    static let still: Set<TierArt> = [.regenwurm, .wespennest, .aas]
    static let stoff: Set<TierArt> = [.ast, .gruen, .halm, .fetzen]
    /// Diese Beute traegt Federn und wird vor dem Fressen gerupft
    static let federn: Set<TierArt> = [.taube, .star, .rotkehlchen, .sperling, .lerche, .kraehe, .ente, .reiher, .fasan, .schwalbe, .bussard, .milan, .turmfalke, .wanderfalke, .kauz, .schleiereule, .sbussard, .sturmfalke, .swaldohreule, .sgreif]
    static let dauerflug: Set<TierArt> = [.schwalbe, .libelle]
}

struct Tier {
    enum Tun { case frisst, laeuft, erstarrt, flieht, imBau, gefangen, fliegt, sitzt, kreist, hasst, schlaeft, singt, uebergeben, ruettelt, angreift, stiehlt }
    var art: TierArt, id: Int, gruppe = 0
    /// Bei Greifen und Eulen am Schlafplatz die genaue Art
    var vogel: String? = nil, bewohner: Int? = nil, zielKurs: Float? = nil
    /// Eigenes Junges des Spielers: seine Kennzahl, sonst -1 (-2: freier Platz)
    var jung = -1
    /// Beute, die ein anderer Greif gerade in den Faengen traegt
    var traegt: TierArt? = nil
    var name: String { vogel.map { Art.mit($0).name } ?? Tierdaten.alle[art]!.name }
    var kg: Float { vogel.map { Art.mit($0).masse } ?? Tierdaten.alle[art]!.kg }
    var x: Float = 0, n: Float = 0, y: Float = 0, blick: Float = 0, neig: Float = 0, quer: Float = 0
    var tun = Tun.frisst, zeit: Float = 0, bau: (Float, Float) = (0, 0), tempo: Float = 0, phase: Float = 0, schlag: Float = 0
    var aktiv = false, gesehen: Float = 0, blind: Float = 0, muede: Float = 0, ziel = V3(0, 0, 0), weide = -1
    var ort: V3 { V3(x, y, -n) }
}

/// Eingezaeunte Weide mit Vieh, aus den Wiesenflaechen der Karte
struct Weide {
    var vieh: TierArt, zahl: Int, ecken: [SIMD2<Float>], mitte: SIMD2<Float>, r: Float
    func enthaelt(_ x: Float, _ n: Float, rand: Float = 0) -> Bool {
        var drin = false, j = ecken.count - 1, nah = Float(1e9)
        for i in ecken.indices {
            let a = ecken[i], b = ecken[j]
            if (a.y > n) != (b.y > n), x < (b.x - a.x) * (n - a.y) / (b.y - a.y) + a.x { drin.toggle() }
            if rand > 0 { let d = b - a, l = max((d * d).sum(), 0.001), t = klemme(((SIMD2(x, n) - a) * d).sum() / l, 0, 1), q = a + d * t - SIMD2(x, n); nah = min(nah, (q * q).sum()) }
            j = i
        }
        return drin && (rand == 0 || nah > rand * rand)
    }
    /// zaun.bin: je Weide Art, Zahl, Eckenzahl, Punkte
    static func lies(_ d: Data) -> [Weide] {
        var l = Leser(d), a: [Weide] = []
        for _ in 0..<l.u32() {
            let v = l.u32(), z = l.u32(), k = l.u32(), f = l.feld(Float.self, k * 2), e: [SIMD2<Float>] = (0..<k).map { SIMD2<Float>(f[$0 * 2], f[$0 * 2 + 1]) }
            var m = SIMD2<Float>(0, 0); for q in e { m += q }; m /= Float(max(1, k)); var r: Float = 0; for q in e { let d = q - m; r = max(r, (d * d).sum().squareRoot()) }
            a.append(Weide(vieh: [TierArt.kuh, .pferd, .schaf, .kuh][min(3, v)], zahl: v == 3 ? 0 : z, ecken: e, mitte: m, r: r))
        }
        return a
    }
}

/// Alle Tiere rund um den Spieler: Lebensraum, Tageszeit, Flucht, Schwarm, Hassen
final class Tierwelt {
    let welt: Welt, weiden: [Weide]
    var tiere: [Tier] = [], gruppenZiel: [Int: V3] = [:], rufe: [(TierArt, V3)] = []
    private var z = Zufall(4242), naechste = 1, zeit: Float = 0, weidePruef: Float = 0, aufbruch: [Int: Float] = [:], schlafOrt: [Int: [Sitz]] = [:], belegt: [SIMD3<Int32>: Int] = [:]
    private static func fach(_ p: V3) -> SIMD3<Int32> { SIMD3(Int32((p.x * 3).rounded()), Int32((p.y * 3).rounded()), Int32((p.z * 3).rounded())) }
    /// Sitzplaetze in Baeumen um einen Ort; danach richten sich die Schlafbaeume
    var baumSitze: (V3, Float) -> [Sitz] = { _, _ in [] }
    private(set) var licht: Float = 1
    /// Welches Nistmaterial gerade gebraucht wird, und wo die Wespennester liegen
    private var sgreifDa = 0
    var stoffe: Set<TierArt> = [], nester: [(Int, V3)] = [], jagtWespen = false
    /// Feste Reviere aller Greife und Eulen; die naechsten von ihnen belegen die Plaetze in `greifSlots`
    var reviere: Reviere? = nil, hoehlen: [Hoehle] = [], ansitze: (V3, Float) -> [Sitz] = { _, _ in [] }, greifUhr: Float = -99, greifSlots: [Int] = []; let spieler: Art
    /// Angriffe des Uhus auf den Spieler: Zaehler fuer Beginn und Abbruch, ein Treffer, und wie gut der Spieler gerade versteckt ist
    var angriffe = 0, angriffEnde = 0, treffer = false, tarnung: Float = 0, uhuRuhe: Float = 20
    func zufall(_ a: Float, _ b: Float) -> Float { z.f(a, b) }
    func nummer() -> Int { naechste += 1; return naechste - 1 }
    var uhr: Float { zeit }
    init(welt: Welt, weiden: [Weide], spieler: Art) {
        self.welt = welt; self.weiden = weiden; self.spieler = spieler
        var g = 1
        for a in TierArt.allCases { let d = Tierdaten.alle[a]!; for _ in 0..<d.zahl { for _ in 0..<d.gruppe { tiere.append(Tier(art: a, id: naechste, gruppe: d.gruppe > 1 ? g : 0)); naechste += 1 }; g += 1 } }
        for _ in 0..<Tierwelt.greifplaetze { greifSlots.append(tiere.count); tiere.append(Tier(art: .sgreif, id: naechste)); naechste += 1 }
        for a in [TierArt.kuh, .pferd, .schaf] { for _ in 0..<(a == .schaf ? 14 : 12) { tiere.append(Tier(art: a, id: naechste)); naechste += 1 } }      // Vorrat, wird auf nahe Weiden verteilt
    }
    /// Jahreszeit, Maeusejahr und Frost bestimmen, wer unterwegs ist; `dieb`: wer es gerade auf die Beute des Spielers abgesehen hat
    var jahrtag: Float = 121, maeuse: Float = 1, frost = false, dieb: Int? = nil
    /// Zugvoegel, Insekten, Lurche und Igel fehlen im Winter, Maeuse schwanken von Jahr zu Jahr und sind im Herbst am haeufigsten
    private func anteil(_ a: TierArt, _ d: Tierdaten, _ licht: Float) -> Float {
        let t = jahrtag, w = misch(d.nacht, d.tag, licht); func zeit(_ von: Float, _ bis: Float) -> Float { t > von && t < bis ? w : -1 }
        switch a {
        case .schwalbe: return zeit(100, 268); case .libelle: return zeit(138, 285); case .wespe, .wespennest, .wabe: return zeit(100, 285); case .kroete: return frost ? -1 : zeit(66, 300); case .igel: return zeit(82, 318); case .star: return zeit(46, 330); case .lerche: return zeit(38, 312); case .regenwurm: return frost ? -1 : w
        case .kuh, .schaf: return w
        case .feldmaus, .waldmaus: return w * min(1, maeuse * 0.60 * (0.82 + 0.28 * sin(2 * .pi * (t - 170) / 365)))
        default: return w }
    }
    /// Ob eine Greif- oder Eulenart zu dieser Jahreszeit im Revier ist
    func anwesend(_ id: String) -> Bool {
        if let z = Spiel.zug[id], id != "fischadler" { return jahrtag > z.an - 6 && jahrtag < z.ab + 8 }
        switch id { case "merlin", "kornweihe", "sumpfohreule": return jahrtag > 265 || jahrtag < 112; case "fischadler": return jahrtag > 80 && jahrtag < 130 || jahrtag > 222 && jahrtag < 290; default: return true }
    }
    /// Alles neu verteilen, etwa nach der Rueckkehr aus dem Winterquartier
    func leere() { for i in tiere.indices where tiere[i].tun != .gefangen && tiere[i].weide < 0 { if let b = tiere[i].bewohner { reviere?.setze(b) { $0.slot = nil; $0.warte = 0 } }; tiere[i].bewohner = nil; tiere[i].aktiv = false; tiere[i].gesehen = 0; tiere[i].zeit = 0 }; dieb = nil; greifUhr = -99 }
    private func platz(_ a: TierArt, _ um: V3, _ r0: Float, _ r1: Float) -> (Float, Float)? {
        let d = Tierdaten.alle[a]!
        for _ in 0..<40 {
            let w = z.f(0, 2 * .pi), r = (z.f(r0 * r0, r1 * r1)).squareRoot(), x = um.x + sin(w) * r, n = -um.z + cos(w) * r, b = welt.boden(x, n)
            if x < 150 || n < 150 || x > Welt.breite - 150 || n > Welt.tiefe - 150 { continue }
            if d.raum.contains(b), a != .feldmaus || b != .acker || z.f(0, 1) < 0.15 { return (x, n) }
        }
        return nil
    }
    private func setze(_ t: inout Tier, _ um: V3, erst: Bool) {
        if t.tun == .schlaeft { belegt[Tierwelt.fach(t.ort)] = nil }; let d = Tierdaten.alle[t.art]!; t.aktiv = false; t.gesehen = 0; t.blind = 0; t.muede = 0; t.zeit = z.f(0.5, 5); t.neig = 0; t.quer = 0; t.id = naechste; naechste += 1
        // Tagsueber sitzt die Schleiereule an ihrem Kasten in der naechsten offenen Scheune
        if t.art == .schleiereule, licht > 0.2 { guard let s = welt.bauten?.naechste(um, 700) else { t.zeit = 12; return }; t.x = s.kasten.x; t.n = -s.kasten.z; t.y = s.kasten.y; t.blick = atan2(s.e.x, s.e.y); t.tun = .schlaeft; t.tempo = 0; t.gruppe = 0; t.aktiv = true; t.zeit = 30; return }
        if t.art.rawValue >= TierArt.bussard.rawValue {                        // Greife und Eulen in der Luft
            let w = z.f(0, 6.28), r = z.f(320, 760); t.x = um.x + sin(w) * r; t.n = -um.z + cos(w) * r; t.bau = (t.x, t.n); t.tun = .kreist; t.phase = z.f(0, 6.28); t.tempo = d.fliegt
            t.y = welt.hoehe(t.x, t.n) + (t.art == .kauz || t.art == .schleiereule ? 5 : z.f(50, 130)); t.aktiv = true; t.gruppe = 0; return
        }
        if licht < 0.22, Tierdaten.schlaefer.contains(t.art), !(t.art == .kraehe && t.id % 4 == 0) { schlafplatz(&t, um); return }
        if Tierdaten.stoff.contains(t.art), !stoffe.contains(t.art) { t.zeit = 1.5; return }
        if t.art == .wespe { guard !nester.isEmpty else { t.zeit = 3; return }; let q = nester[t.id % nester.count].1, w = z.f(0, 6.283), r = z.f(5, 110); t.bau = (q.x, -q.z); t.x = q.x + sin(w) * r; t.n = -q.z + cos(w) * r; t.y = welt.hoehe(t.x, t.n) + z.f(0.6, 2.4); t.gruppe = Int(z.f(0, 1.99)); t.ziel = V3(t.x + z.f(-60, 60), 0, -t.n + z.f(-60, 60)); t.tempo = 4; t.tun = .fliegt; t.aktiv = true; return }
        // Zwei von drei Aesten sitzen noch als duerres Holz im Baum
        if t.art == .ast || t.art == .gruen, t.art == .gruen || t.id % 3 > 0 { let w = z.f(0, 6.283), r = z.f(25, 170), x = klemme(um.x + sin(w) * r, 200, Welt.breite - 200), n = klemme(-um.z + cos(w) * r, 200, Welt.tiefe - 200); let l = baumSitze(V3(x, welt.hoehe(x, n) + 10, -n), 16); guard !l.isEmpty else { t.zeit = z.f(0.2, 0.8); return }; let q = l[Int(z.f(0, Float(l.count) - 0.01))]; t.x = q.p.x; t.n = -q.p.z; t.y = q.p.y; t.blick = q.kurs ?? 0; t.neig = 0.5; t.tun = .frisst; t.tempo = 0; t.aktiv = true; return }
        if t.art == .sbussard || t.art == .sturmfalke || t.art == .swaldohreule || t.art == .sgreif { t.zeit = 8; return }
        var r0 = erst ? max(d.innen, 12) : max(d.innen, d.aussen * 0.45), um2 = um, r1 = d.aussen
        if t.gruppe > 0, let g = gruppenZiel[t.gruppe], laenge(V3(g.x - um.x, 0, g.z - um.z)) < d.aussen * 1.25 { um2 = g; r0 = 0.5; r1 = t.art == .star ? 9 : t.art == .reh ? 16 : 12 }
        guard let p = platz(t.art, um2, r0, r1) else { t.zeit = z.f(2, 6); return }
        if t.gruppe > 0, r0 > 1 { gruppenZiel[t.gruppe] = V3(p.0, 0, -p.1) }
        t.x = p.0; t.n = p.1; t.y = welt.hoehe(t.x, t.n); t.blick = z.f(0, 6.28); t.tun = .frisst; t.tempo = 0; t.aktiv = true
        t.bau = t.art == .feldmaus || t.art == .waldmaus ? (t.x + z.f(-5, 5), t.n + z.f(-5, 5)) : (t.x, t.n)
    }
    /// Schlafbaum: die Gruppe teilt sich benachbarte Aeste in einer Baumgruppe
    private func schlafplatz(_ t: inout Tier, _ um: V3) {
        let g = t.gruppe > 0 ? t.gruppe : t.vogel != nil ? 3000 + Tierdaten.uhuBeute.firstIndex(of: t.vogel!)! : 1000 + t.art.rawValue * 10 + t.id % 2
        if let v = t.vogel {
            // Nicht mehr als fuenf auf einmal im Umkreis; Weihen und Sumpfohreulen schlafen am Boden in Feld und Wiese
            guard sgreifDa < 5 else { t.zeit = z.f(10, 40); return }
            if Art.mit(v).brut == .acker || Art.mit(v).brut == .roehricht { guard let p = platz(.lerche, um, 90, 420) else { t.zeit = 5; return }; sgreifDa += 1; t.x = p.0; t.n = p.1; t.y = welt.hoehe(t.x, t.n); t.blick = z.f(0, 6.283); t.tun = .schlaeft; t.tempo = 0; t.aktiv = true; t.bau = (t.x, t.n); t.zeit = z.f(20, 60); return }
        }
        var liste = (schlafOrt[g] ?? []).filter { laenge($0.p - um) < 420 }
        if liste.isEmpty {
            for _ in 0..<14 {
                let w = z.f(0, 6.283), r = z.f(70, 290), x = klemme(um.x + sin(w) * r, 200, Welt.breite - 200), n = klemme(-um.z + cos(w) * r, 200, Welt.tiefe - 200), b = welt.boden(x, n); if b != .wald && b != .gebuesch && b != .obst { continue }
                liste = baumSitze(V3(x, welt.hoehe(x, n) + 8, -n), 26).filter { $0.p.y > welt.hoehe($0.p.x, -$0.p.z) + 4 }; if liste.count >= 3 { break } else { liste = [] }
            }
            schlafOrt[g] = liste
        }
        guard !liste.isEmpty else { t.zeit = z.f(3, 8); return }
        // Jeder Vogel bekommt seinen eigenen echten Ast
        let frei = liste.filter { belegt[Tierwelt.fach($0.p)] == nil }; guard !frei.isEmpty else { t.zeit = z.f(6, 14); return }
        let q = frei[Int(z.f(0, Float(frei.count) - 0.01))], p = q.p; belegt[Tierwelt.fach(p)] = t.id; if t.vogel != nil { sgreifDa += 1 }
        t.x = p.x; t.n = -p.z; t.y = p.y; t.blick = q.kurs ?? z.f(0, 6.283); t.tun = .schlaeft; t.tempo = 0; t.aktiv = true; t.bau = (t.x, t.n); t.zeit = z.f(20, 60)
    }
    /// Kuehe, Pferde und Schafe auf die naechsten Weiden verteilen
    private func beweiden(_ um: V3) {
        let p = SIMD2(um.x, -um.z), nah = weiden.indices.filter { weiden[$0].zahl > 0 }.map { i -> (Float, Int) in let d = weiden[i].mitte - p; return ((d * d).sum().squareRoot() - weiden[i].r, i) }.filter { $0.0 < 420 }.sorted { $0.0 < $1.0 }
        var offen: [TierArt: [Int]] = [:]
        for (_, i) in nah.reversed() { offen[weiden[i].vieh, default: []].append(i) }
        for a in [TierArt.kuh, .pferd, .schaf] {
            let idx = tiere.indices.filter { tiere[$0].art == a }, liste = (offen[a] ?? []).reversed(); var soll: [Int] = []
            for i in liste { for _ in 0..<weiden[i].zahl where soll.count < idx.count { soll.append(i) } }
            var rest = soll; var frei: [Int] = []
            for k in idx { if let q = rest.firstIndex(of: tiere[k].weide) { rest.remove(at: q) } else { frei.append(k) } }
            for k in frei {
                guard let w = rest.popLast() else { tiere[k].aktiv = false; tiere[k].weide = -1; continue }
                let W = weiden[w]; tiere[k].weide = w; tiere[k].aktiv = false
                for _ in 0..<60 { let x = W.mitte.x + z.f(-W.r, W.r), n = W.mitte.y + z.f(-W.r, W.r); if W.enthaelt(x, n, rand: 3) { tiere[k].x = x; tiere[k].n = n; tiere[k].y = welt.hoehe(x, n); tiere[k].blick = z.f(0, 6.28); tiere[k].tun = .frisst; tiere[k].zeit = z.f(1, 12); tiere[k].aktiv = true; break } }
            }
        }
    }
    func schritt(_ dt: Float, _ f: Flug, _ jaeger: Art, licht: Float, hassen: Bool, deckung: Float) {
        zeit += dt; self.licht = licht; weidePruef -= dt; if weidePruef < 0 { weidePruef = 1.5; beweiden(f.pos) }
        nester.removeAll(keepingCapacity: true); sgreifDa = tiere.reduce(0) { $0 + ($1.vogel != nil && $1.aktiv ? 1 : 0) }; for (i, t) in tiere.enumerated() where t.art == .wespennest && t.aktiv && t.tun != .gefangen { nester.append((i, t.ort)) }
        if reviere == nil { besiedle(f.pos) }; tarnung = f.lage == .flug ? 0 : deckung; greifeVerteilen(f.pos, dt)
        for i in tiere.indices { if tiere[i].art == .sgreif { greifSchritt(&tiere[i], dt, f, jaeger) } else { bewege(&tiere[i], dt, f, jaeger, licht, hassen && deckung < 0.6) } }
    }
    private func auf(_ t: inout Tier, _ weg: V3) {                            // Schwarm fliegt auf
        let w = atan2(weg.x, -weg.z) + z.f(-0.7, 0.7), r = z.f(110, 240); var p = V3(t.x + sin(w) * r, 0, -(t.n + cos(w) * r))
        if let q = platz(t.art, p, 0, 70) { p = V3(q.0, 0, -q.1) }
        p.x = klemme(p.x, 200, Welt.breite - 200); p.z = klemme(p.z, -(Welt.tiefe - 200), -200)
        if t.gruppe > 0 { if let g = gruppenZiel[t.gruppe], laenge(V3(g.x - t.x, 0, g.z + t.n)) > 90 { p = g } else { gruppenZiel[t.gruppe] = p } }
        let s: Float = t.art == .star ? 7 : 11
        if t.gruppe > 0 { aufbruch[t.gruppe] = zeit }; if t.tun == .schlaeft { belegt[Tierwelt.fach(t.ort)] = nil; let g = t.gruppe > 0 ? t.gruppe : t.vogel != nil ? 3000 + Tierdaten.uhuBeute.firstIndex(of: t.vogel!)! : 1000 + t.art.rawValue * 10 + t.id % 2; schlafOrt[g] = nil }
        t.tun = .fliegt; t.ziel = V3(p.x + z.f(-s, s), 0, p.z + z.f(-s, s)); t.tempo = max(t.tempo, 3); t.zeit = z.f(0, 0.5); t.neig = 0.4; t.blick = atan2(t.ziel.x - t.x, -t.ziel.z - t.n) + z.f(-0.5, 0.5)
    }
    private func bewege(_ t: inout Tier, _ dt: Float, _ f: Flug, _ jaeger: Art, _ licht: Float, _ hassen: Bool) {
        if t.tun == .gefangen || t.tun == .uebergeben { return }
        let d = Tierdaten.alle[t.art]!, dx = t.x - f.pos.x, dn = t.n + f.pos.z, d2 = (dx * dx + dn * dn).squareRoot(); t.zeit -= dt
        if t.weide < 0 {
            let wach = anteil(t.art, d, licht) > Float(t.id % 97) / 97, weg = d2 > (t.tun == .kreist || t.art == .schleiereule ? 1100 : max(d.aussen, 300) * 1.35)
            if !t.aktiv { if t.art == .kuh || t.art == .pferd || t.art == .schaf { return }; if t.zeit < 0 { if wach { setze(&t, f.pos, erst: zeit < 1) } else { t.zeit = 4; t.id = naechste; naechste += 1 } }; return }
            if weg || (!wach && d2 > 70) { t.aktiv = false; t.gesehen = 0; t.zeit = z.f(0.2, 2); return }
        } else if !t.aktiv { return }
        let ag = f.pos.y - t.y, ab = (d2 * d2 + ag * ag).squareRoot(), fern = (f.lage == .flug ? 1 : 0) * Float(1)
        switch t.art {
        case .feldmaus, .waldmaus, .kroete: maus(&t, dt, d, d2, ab, f, jaeger)
        case .regenwurm, .wespennest, .aas: t.tempo = 0; t.tun = .frisst
        case .ast, .gruen, .halm, .fetzen: t.tempo = 0; t.tun = .frisst; if !stoffe.contains(t.art) { t.aktiv = false; t.zeit = 2 }
        case .wabe: t.tempo = 0
        case .wespe: wespe(&t, dt, d); t.y = max(t.y, welt.hoehe(t.x, t.n) + 0.05)
        case .schwalbe, .libelle: schwirre(&t, dt, d, f, ab)
        case .fisch:
            t.blick += sin(zeit * 0.7 + Float(t.id) * 2.1) * 0.5 * dt; let nah = ab < 7 && f.leistung > 0.2; t.tempo += ((nah ? d.rennen : d.gehen) - t.tempo) * min(1, dt * 2); t.phase += t.tempo * dt
            let nx = t.x + sin(t.blick) * t.tempo * dt, nn = t.n + cos(t.blick) * t.tempo * dt; if welt.boden(nx + sin(t.blick) * 4, nn + cos(t.blick) * 4) == .wasser { t.x = nx; t.n = nn } else { t.blick += 1.6 * dt }; t.y = welt.hoehe(t.x, t.n) - 0.04 + 0.05 * sin(zeit * 0.5 + Float(t.id)); t.tun = .laeuft
        case .igel:
            // Igel laeuft unbeirrt und rollt sich bei Gefahr ein
            if ab < 7 * jaeger.leise, f.lage == .flug { t.tun = .erstarrt; t.zeit = 3; t.tempo = 0 } else if t.zeit < 0 { t.tun = t.tun == .laeuft ? .frisst : .laeuft; t.zeit = z.f(2, 7); t.blick += z.f(-0.9, 0.9) }
            if t.tun == .laeuft { t.tempo += (d.gehen - t.tempo) * min(1, dt * 3) } else { t.tempo *= 1 - min(1, dt * 5) }
            let nx = t.x + sin(t.blick) * t.tempo * dt, nn = t.n + cos(t.blick) * t.tempo * dt, b = welt.boden(nx + sin(t.blick), nn + cos(t.blick)); if b != .haus && b != .wasser { t.x = nx; t.n = nn } else { t.blick += 1.2 }; t.y = welt.hoehe(t.x, t.n); t.phase += t.tempo * dt
        case .schleiereule where t.tun == .schlaeft: if licht < 0.12 { t.tun = .kreist; t.bau = (t.x, t.n); t.zeit = 20; t.phase = 0; if let s = welt.bauten?.scheune(t.x, t.n) { let p = s.achse(8, 4); t.x = p.x; t.n = -p.z; t.y = p.y; t.blick = atan2(s.e.x, s.e.y) } }
        case .bussard, .milan, .turmfalke, .wanderfalke, .kauz, .schleiereule: kreise(&t, dt, d, f)
        default:
            if t.tun == .schlaeft {
                // Schlafende Voegel merken erst spaet etwas, Fluegelschlag und Tempo wecken sie; fliegt einer ab, folgen die anderen
                let laut = (1.2 + 8.5 * f.leistung + 0.10 * f.v) * jaeger.leise, wach = licht > 0.4, unruhe = t.gruppe > 0 && zeit - (aufbruch[t.gruppe] ?? -99) < 1.4 && Int(zeit * 7 + Float(t.id)) % 5 == 0
                t.schlag = f.lage == .flug && ab < laut ? t.schlag + dt / (0.35 + 0.05 * Float(t.id % 9)) : max(0, t.schlag - dt)
                if wach || unruhe || t.schlag > 1 { t.schlag = 0; auf(&t, norm(V3(dx, 0, -dn))) }; return
            }
            if licht < 0.2, d2 > 80, t.tun == .frisst || t.tun == .laeuft, Tierdaten.schlaefer.contains(t.art), !(t.art == .kraehe && t.id % 4 == 0) { schlafplatz(&t, f.pos); return }      // Abends geht es zum Schlafbaum
            if t.art == .lerche { if singe(&t, dt) { return } }
            if t.tun == .hasst { hass(&t, dt, d, f, hassen); return }
            if t.tun == .fliegt { fliege(&t, dt, d, f); return }
            if hassen, t.art == .kraehe, d2 < 260, t.zeit < 2 { t.tun = .hasst; t.tempo = 5; t.neig = 0.4; t.phase = z.f(0, 6.28); return }
            // Flucht: nah und schnell anfliegende Greife scheuchen auf, hohe Kreiser nicht
            if d.flucht > 0, t.tun != .flieht, fern > 0, ab < d.flucht * (0.55 + 0.45 * min(1.4, f.v / 12 + f.leistung * 0.35)) * (0.45 + 0.55 * jaeger.leise) {
                if d.fliegt > 0 { auf(&t, norm(V3(dx, 0, -dn))) } else { t.tun = .flieht; t.zeit = z.f(3, 6); t.blick = atan2(dx, dn) + z.f(-0.6, 0.6) }
                return
            }
            switch t.tun {
            case .frisst: t.tempo += (0 - t.tempo) * min(1, dt * 4)
                // Voegel wechseln von sich aus den Platz, der Schwarm zieht mit
                if d.fliegt > 0, t.gruppe > 0, (t.zeit < 0 && z.f(0, 1) < 0.05) || (zeit - (aufbruch[t.gruppe] ?? -99) < 1.2 && z.f(0, 1) < dt * 5) { let w = z.f(0, 6.283); auf(&t, V3(sin(w), 0, cos(w))); return }
                if t.zeit < 0 { t.tun = z.f(0, 1) < 0.25 ? .erstarrt : .laeuft; t.zeit = t.tun == .laeuft ? z.f(1.5, 6) : z.f(1.5, 4); if t.tun == .laeuft { t.ziel.x = t.blick + z.f(-1.3, 1.3) } }
            case .erstarrt: t.tempo = 0; if t.zeit < 0 { t.tun = .frisst; t.zeit = z.f(4, 16) }          // sichert mit erhobenem Kopf
            case .laeuft: t.tempo += (d.gehen - t.tempo) * min(1, dt * 3); t.blick += klemme(winkel(t.ziel.x - t.blick), -1, 1) * dt * 1.6; if t.zeit < 0 { t.tun = .frisst; t.zeit = z.f(4, 18) }
            case .flieht: t.tempo += (d.rennen - t.tempo) * min(1, dt * 3.5); if t.art == .hase { t.blick += sin(zeit * 3.1 + Float(t.id)) * 1.3 * dt }; if t.zeit < 0 { t.tun = .erstarrt; t.zeit = z.f(2, 5) }
            default: t.tun = .frisst
            }
            if t.tempo > 0.01 {
                let nx = t.x + sin(t.blick) * t.tempo * dt, nn = t.n + cos(t.blick) * t.tempo * dt, vor = 1.2 + t.tempo * 0.5, px = nx + sin(t.blick) * vor, pn = nn + cos(t.blick) * vor
                let frei = t.weide >= 0 ? weiden[t.weide].enthaelt(px, pn, rand: 1.6) : { let b = welt.boden(px, pn); return d.raum.contains(b) || (t.tun == .flieht && b != .haus && b != .wasser && b != .siedlung) }()
                if frei { t.x = nx; t.n = nn } else { let s: Float = t.id % 2 == 0 ? 1 : -1; t.blick += s * (t.tun == .flieht ? 5 : 1.8) * dt; t.ziel.x = t.blick + s * 0.8; t.tempo *= 1 - min(1, dt * 2) }
                t.phase += t.tempo * dt
            }
            t.y = welt.hoehe(t.x, t.n); t.neig += (atan2(welt.hoehe(t.x + sin(t.blick), t.n + cos(t.blick)) - t.y, 1) - t.neig) * min(1, dt * 4)
        }
    }
    private func maus(_ m: inout Tier, _ dt: Float, _ d: Tierdaten, _ d2: Float, _ ab: Float, _ f: Flug, _ jaeger: Art) {
        // Eine Maus bemerkt den Vogel spaet: Fluegelschlaege und flacher Anflug verraten ihn, der steile Stoss kommt fast ohne Warnung
        let flach = 1 - klemme(-f.gamma / 1.0, 0, 1), merkt = f.lage == .flug ? (4.3 + 12 * f.leistung + 5 * flach * min(1, f.v / 10)) * jaeger.leise * (0.7 + 1.1 * (Float(m.id) * 0.618034).truncatingRemainder(dividingBy: 1)) : 0
        if ab < merkt, m.tun != .flieht, m.tun != .imBau, m.art != .kroete {
            if m.tun == .erstarrt { if m.zeit < 0 { m.tun = .flieht } } else { m.tun = .erstarrt; m.zeit = z.f(0.25, 0.75) }
        }
        switch m.tun {
        case .frisst: m.tempo = 0; if m.zeit < 0 { m.tun = .laeuft; m.blick += z.f(-1.6, 1.6); m.zeit = z.f(0.4, 1.8) }
        case .laeuft: m.tempo = d.gehen; if m.zeit < 0 { m.tun = .frisst; m.zeit = z.f(1.5, 7) }
        case .erstarrt: m.tempo = 0; if m.zeit < -1.5 { m.tun = .frisst; m.zeit = 2 }
        case .flieht:
            let bx = m.bau.0 - m.x, bn = m.bau.1 - m.n, b = (bx * bx + bn * bn).squareRoot()
            if b < 0.3 { m.tun = .imBau; m.zeit = z.f(7, 16); m.tempo = 0; m.gesehen = 0 } else { m.blick = atan2(bx, bn); m.tempo = d.rennen }
        case .imBau: m.tempo = 0; if m.zeit < 0, d2 > 18 || f.pos.y - m.y > 18 || f.lage == .ansitz { m.tun = .frisst; m.zeit = z.f(1, 4) }
        default: m.tun = .frisst
        }
        m.x += sin(m.blick) * m.tempo * dt; m.n += cos(m.blick) * m.tempo * dt; m.y = welt.hoehe(m.x, m.n); m.phase += m.tempo * dt
    }
    private func fliege(_ t: inout Tier, _ dt: Float, _ d: Tierdaten, _ f: Flug) {
        let dx = t.ziel.x - t.x, dn = -t.ziel.z - t.n, L = (dx * dx + dn * dn).squareRoot(), g = welt.hoehe(t.x, t.n)
        let grund: Float = t.art == .fasan ? 7 : t.art == .rotkehlchen || t.art == .sperling ? 4 : t.art == .lerche ? 9 : t.art == .taube ? 34 : t.art == .kraehe ? 26 : 22, hoch = grund + grund * 0.25 * sin(Float(t.gruppe > 0 ? t.gruppe : t.id) * 2.3) + Float(t.id % 5) * 0.5, ziel = g + min(hoch, L * 0.32) + 0.1, e = winkel(atan2(dx, dn) - t.blick)
        let w = klemme(e * 1.6, -1.8, 1.8); t.blick += w * dt; t.quer += (w * 0.55 - t.quer) * min(1, dt * 5)
        // Ein Greif dicht dahinter: Haken schlagen und beschleunigen
        let hin = t.ort - f.pos, nah = f.lage == .flug ? laenge(hin) : 999; if nah < 17, L > 12 { t.blick += (t.id % 2 == 0 ? 1 : -1) * sin(zeit * 2.4 + Float(t.id)) * 2.1 * dt; t.y -= 1.6 * dt * weich(17, 6, nah) }
        // Auf der Flucht kurz schneller, dann geht ihm die Kraft aus
        t.muede = nah < 34 ? t.muede + dt : max(0, t.muede - dt * 0.5); let eile: Float = nah < 34 ? misch(1.12, 0.86, weich(3, 9, t.muede)) : 1
        t.tempo += ((L < 9 ? max(2.5, L * 0.8) : d.fliegt * eile) - t.tempo) * min(1, dt * 1.8)
        let st = klemme((ziel - t.y) * 0.9, -4.5, 5); t.y = max(t.y + st * dt, g + 0.2); t.neig += (atan2(st, max(t.tempo, 3)) - t.neig) * min(1, dt * 4)
        t.x += sin(t.blick) * t.tempo * dt; t.n += cos(t.blick) * t.tempo * dt
        let gleit = st < -1.2 && L > 12; t.schlag += ((gleit ? 0 : 1) - t.schlag) * min(1, dt * 6); t.phase += dt * takt(t.art)
        if L < 1.5 || (L < 6 && t.y < g + 0.3) { t.tun = .frisst; t.y = welt.hoehe(t.x, t.n); t.tempo = 0; t.neig = 0; t.quer = 0; t.zeit = z.f(2, 8); t.bau = (t.x, t.n) }
    }
    /// Schwalben jagen in weiten Schleifen, Libellen patrouillieren ruckartig
    private func schwirre(_ t: inout Tier, _ dt: Float, _ d: Tierdaten, _ f: Flug, _ ab: Float) {
        t.tun = .fliegt; let klein = t.art == .libelle, R: Float = klein ? 9 : 48
        if t.zeit < 0 { t.zeit = klein ? z.f(0.4, 1.6) : z.f(0.9, 2.6); let w = z.f(0, 6.283), r = z.f(0.2, 1) * R; t.ziel = V3(t.bau.0 + sin(w) * r, klein ? z.f(1.0, 4) : z.f(2, 19), -(t.bau.1 + cos(w) * r)); if !klein, z.f(0, 1) < 0.1 { t.bau = (klemme(t.bau.0 + z.f(-50, 50), 300, Welt.breite - 300), klemme(t.bau.1 + z.f(-50, 50), 300, Welt.tiefe - 300)) } }
        let e = winkel(atan2(t.ziel.x - t.x, -t.ziel.z - t.n) - t.blick), flucht: Float = ab < 12 && f.lage == .flug ? 1.18 : 1, w = klemme(e * 2.6, klein ? -5 : -3, klein ? 5 : 3) * flucht
        t.blick += w * dt; t.quer += (klemme(w * 0.45, -1.1, 1.1) - t.quer) * min(1, dt * 7); t.tempo += (d.fliegt * flucht - t.tempo) * min(1, dt * 2)
        let g = welt.hoehe(t.x, t.n), st = klemme((g + t.ziel.y - t.y) * 1.4, -5, 5); t.y = max(g + 0.5, t.y + st * dt); t.neig += (atan2(st, max(t.tempo, 3)) - t.neig) * min(1, dt * 5)
        t.x += sin(t.blick) * t.tempo * dt; t.n += cos(t.blick) * t.tempo * dt; t.schlag += ((st > -1 && Int(zeit * 1.3 + Float(t.id)) % 3 > 0 ? 1 : 0) - t.schlag) * min(1, dt * 8); t.phase += dt * takt(t.art)
    }
    /// Wespe: schnurgerade heim zum Nest, hinaus in alle Richtungen; im Nest ist sie kurz verschwunden
    private func wespe(_ t: inout Tier, _ dt: Float, _ d: Tierdaten) {
        if t.tun == .imBau { if t.zeit < 0 { t.tun = .fliegt; t.gruppe = 0; let w = z.f(0, 6.283), r = z.f(35, 120); t.ziel = V3(t.x + sin(w) * r, 0, -(t.n + cos(w) * r)); t.y = welt.hoehe(t.x, t.n) + 0.1; t.blick = w }; return }
        t.tun = .fliegt; let heim = t.gruppe == 1, zx = heim ? t.bau.0 : t.ziel.x, zn = heim ? t.bau.1 : -t.ziel.z, dx = zx - t.x, dn = zn - t.n, L = (dx * dx + dn * dn).squareRoot(), g = welt.hoehe(t.x, t.n)
        // Am Futterplatz kurz suchen, dann heim
        if !heim, L < 1.5 { if t.zeit < -90 { t.zeit = z.f(3, 9) } else if t.zeit < 0 { t.gruppe = 1; if !nester.contains(where: { abs($0.1.x - t.bau.0) < 1 && abs(-$0.1.z - t.bau.1) < 1 }) { t.aktiv = false; t.zeit = 1; return } } else { t.ziel = V3(t.x + z.f(-2, 2), 0, -t.n + z.f(-2, 2)) } } else if !heim, t.zeit < 0 { t.zeit = -99 }
        if heim, L < 0.25 { t.tun = .imBau; t.zeit = z.f(2, 7); t.tempo = 0; t.y = g; return }
        let e = winkel(atan2(dx, dn) - t.blick); t.blick += klemme(e * 5, -6, 6) * dt; t.tempo += (min(heim ? 6.0 : 4.6, 0.6 + L * 1.6) - t.tempo) * min(1, dt * 3)
        t.x += (sin(t.blick) * t.tempo + 0.35 * sin(zeit * 9 + Float(t.id))) * dt; t.n += (cos(t.blick) * t.tempo + 0.35 * cos(zeit * 8 + Float(t.id) * 2)) * dt
        let soll = g + min(1.5 + 0.6 * sin(Float(t.id) * 1.7), 0.08 + L * 0.22) + 0.12 * sin(zeit * 5 + Float(t.id)); t.y += (soll - t.y) * min(1, dt * 2.5); t.neig = 0
    }
    /// Feldlerche: steigt singend senkrecht auf, haengt minutenlang in der Luft und faellt herab
    private func singe(_ t: inout Tier, _ dt: Float) -> Bool {
        if t.tun == .frisst, t.zeit < 0, licht > 0.5, z.f(0, 1) < 0.22 { t.tun = .singt; t.zeit = z.f(35, 80); t.schlag = 1 }
        guard t.tun == .singt else { return false }
        let g = welt.hoehe(t.x, t.n), oben = t.zeit > 0, soll = oben ? g + 48 + 9 * sin(Float(t.id)) : g, st = klemme((soll - t.y) * 0.5, -7, 3.4); t.y += st * dt; t.phase += dt * 11; t.blick += 0.25 * dt; t.neig = 0.25; t.tempo = 0.8; t.x += sin(t.blick) * 0.8 * dt; t.n += cos(t.blick) * 0.8 * dt
        if !oben, t.y < g + 0.15 { t.tun = .frisst; t.y = g; t.zeit = z.f(5, 20); t.neig = 0; t.tempo = 0 }; return true
    }
    private func takt(_ a: TierArt) -> Float { switch a { case .schwalbe: return 6.5; case .libelle: return 20; case .sperling, .lerche: return 11; case .sbussard, .sgreif: return 2.9; case .sturmfalke: return 5; case .swaldohreule: return 3.4; case .star, .rotkehlchen: return 9; case .taube: return 5.5; case .kraehe: return 3.9; case .reiher: return 2.3; case .fasan, .ente: return 8; case .turmfalke: return 5.5; case .wanderfalke: return 5; case .kauz: return 3.6; case .schleiereule: return 3.8; default: return 2.6 } }
    /// Hassen: Kraehen bedraengen einen Greif oder eine offen sitzende Eule mit Scheinangriffen
    private func hass(_ t: inout Tier, _ dt: Float, _ d: Tierdaten, _ f: Flug, _ an: Bool) {
        t.phase += dt * takt(t.art); let w = zeit * 1.15 + Float(t.id) * 2.1, stoss = max(0, sin(zeit * 0.9 + Float(t.id) * 1.7)), r = 7 - 5.6 * stoss
        let p = f.pos + V3(cos(w) * r, 2.6 - 2.2 * stoss + 0.5 * sin(w * 2), sin(w) * r), q = p - t.ort, L = laenge(q), v = min(L * 2.2, max(13, f.v + 5))
        if L > 0.01 { let r = q / L; t.x += r.x * v * dt; t.y += r.y * v * dt; t.n -= r.z * v * dt; let e = winkel(atan2(r.x, -r.z) - t.blick); t.blick += e * min(1, dt * 6); t.quer += (klemme(e, -0.9, 0.9) - t.quer) * min(1, dt * 5); t.neig += (klemme(r.y, -0.7, 0.7) - t.neig) * min(1, dt * 4) }
        t.y = max(t.y, welt.hoehe(t.x, t.n) + 0.6); t.tempo = v; t.schlag += (1 - t.schlag) * min(1, dt * 5)
        if !an || L > 320 { auf(&t, norm(t.ort - f.pos)) }
    }
    private func kreise(_ t: inout Tier, _ dt: Float, _ d: Tierdaten, _ f: Flug) {
        let eule = t.art == .kauz || t.art == .schleiereule, R: Float = eule ? 34 : t.art == .turmfalke ? 26 : 48, w = d.fliegt / R; t.phase += dt * takt(t.art)
        if t.zeit < 0 { t.zeit = z.f(14, 32); t.bau = (klemme(t.bau.0 + z.f(-130, 130), 300, Welt.breite - 300), klemme(t.bau.1 + z.f(-130, 130), 300, Welt.tiefe - 300)) }
        let dx = t.bau.0 - t.x, dn = t.bau.1 - t.n, L = max(0.1, (dx * dx + dn * dn).squareRoot()), tang = atan2(dx, dn) - .pi / 2 * klemme(R / L, 0, 1) * (L < R ? 1 + (R - L) / R * 0.5 : 1)
        let e = klemme(winkel(tang - t.blick) * 1.4, -w * 1.9, w * 1.9); t.blick += e * dt; t.quer += (klemme(e * d.fliegt / Flug.g, -0.75, 0.75) - t.quer) * min(1, dt * 2)
        t.x += sin(t.blick) * d.fliegt * dt; t.n += cos(t.blick) * d.fliegt * dt
        let g = welt.hoehe(t.x, t.n), soll: Float = eule ? g + (welt.boden(t.x, t.n) == .wald ? 26 : 4.5 + sin(zeit * 0.4 + Float(t.id))) : g + 70 + 34 * sin(zeit * 0.05 + Float(t.id) * 1.3), st = klemme((soll - t.y) * 0.5, -2.5, 2.5); t.y += st * dt; t.neig += (st * 0.07 - t.neig) * min(1, dt * 2)
        let an: Float = eule ? (sin(zeit * 0.8 + Float(t.id)) > -0.3 ? 1 : 0) : (sin(zeit * 0.33 + Float(t.id) * 2) > 0.82 ? 1 : 0); t.schlag += (an - t.schlag) * min(1, dt * 4); t.tempo = d.fliegt
        _ = f
    }
    func aufscheuchen(_ i: Int, _ weg: V3) { auf(&tiere[i], weg) }
    func neu(_ i: Int, _ um: V3) { if tiere[i].art == .sgreif { if let b = tiere[i].bewohner { reviere?.setze(b) { $0.leer = 1500; $0.slot = nil } }; tiere[i].bewohner = nil; tiere[i].tun = .sitzt; tiere[i].aktiv = false; tiere[i].gesehen = 0; return }; if tiere[i].art == .wabe { tiere[i].art = .wespennest }; tiere[i].schlag = 0; tiere[i].tun = .frisst; tiere[i].aktiv = false; tiere[i].gesehen = 0; tiere[i].zeit = z.f(6, 16) }
}
