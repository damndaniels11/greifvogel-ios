import Foundation

/// Was eine Art verbaut, in der Reihenfolge des Bauens. Falken und die meisten Eulen bauen nicht: sie scharren eine Mulde oder beziehen ein altes Kraehennest
struct Bauplan {
    let stoffe: [(art: TierArt, zahl: Int)], radius: Float, dick: Float
    var summe: Int { stoffe.reduce(0) { $0 + $1.zahl } }
    /// Welcher Stoff als Naechstes gebraucht wird, wenn `n` Teile verbaut sind
    func stoff(_ n: Int) -> TierArt? { var k = n; for s in stoffe { if k < s.zahl { return s.art }; k -= s.zahl }; return nil }
    static let alle: [String: Bauplan] = [
        "maeusebussard": Bauplan(stoffe: [(.ast, 6), (.gruen, 2)], radius: 0.36, dick: 1), "wespenbussard": Bauplan(stoffe: [(.ast, 4), (.gruen, 4)], radius: 0.33, dick: 0.9),
        "rotmilan": Bauplan(stoffe: [(.ast, 5), (.fetzen, 3)], radius: 0.38, dick: 1), "schwarzmilan": Bauplan(stoffe: [(.ast, 5), (.fetzen, 3)], radius: 0.38, dick: 1),
        "habicht": Bauplan(stoffe: [(.ast, 7), (.gruen, 2)], radius: 0.46, dick: 1.15), "sperber": Bauplan(stoffe: [(.ast, 7)], radius: 0.21, dick: 0.5),
        "fischadler": Bauplan(stoffe: [(.ast, 8), (.halm, 2)], radius: 0.58, dick: 1.5), "rohrweihe": Bauplan(stoffe: [(.halm, 7)], radius: 0.34, dick: 1),
        "kornweihe": Bauplan(stoffe: [(.halm, 6)], radius: 0.24, dick: 0.8), "wiesenweihe": Bauplan(stoffe: [(.halm, 5)], radius: 0.18, dick: 0.7), "sumpfohreule": Bauplan(stoffe: [(.halm, 4)], radius: 0.20, dick: 0.6)
    ]
    static let name: [TierArt: (ein: String, viele: String, wo: String)] = [
        .ast: ("einen Ast", "Äste", "Brich im Baum einen dürren Ast ab oder greif Fallholz im Wald"), .gruen: ("einen grünen Zweig", "grüne Zweige", "Brich einen belaubten Zweig aus einer Krone"),
        .halm: ("ein Bündel Halme", "Halme", "Rupf Halme im hohen Gras oder am Ufer"), .fetzen: ("einen Fetzen", "Lumpen und Papier", "Milane polstern mit Lumpen: such an Wegen und Feldern")]
}

/// Nestbau: Platz waehlen, Stoff holen, eintragen, verbauen
final class Nest {
    let ort: V3, plan: Bauplan?, art: Art
    /// Verbaute Teile; ohne Bauplan zaehlt das Scharren der Mulde
    private(set) var teile = 0, mulde: Float = 0, alt: Bool
    private var hilft: Float = -1
    init(ort: V3, art: Art, alt: Bool, teile: Int = 0, mulde: Float = 0) { self.ort = ort; self.art = art; self.alt = alt; self.teile = teile; self.mulde = mulde; plan = alt ? nil : Bauplan.alle[art.id] }
    var braucht: TierArt? { plan?.stoff(teile) }
    var fertig: Bool { plan.map { teile >= $0.summe } ?? (mulde >= 1) }
    /// Hoehlen und Kaesten sind fertig, wie sie sind
    var ohneMulde: Bool { plan == nil && !alt && (art.brut == .hoehle || art.brut == .obstbaum) }
    var stand: String { guard let p = plan else { return mulde >= 1 ? "" : "Mulde \(Int(mulde * 100)) %" }; if fertig { return "" }; var k = teile; for s in p.stoffe { if k < s.zahl { return "\(Bauplan.name[s.art]!.viele) \(k)/\(s.zahl)" }; k -= s.zahl }; return "" }
    func lege() { teile += 1; hilft = 16 }
    func scharre(_ dt: Float) { mulde = min(1, mulde + dt) }
    /// Ist das Paar zusammen, traegt auch der Partner ein
    func partner(_ dt: Float, da: Bool) -> Bool { guard hilft > 0, da, plan != nil, !fertig else { return false }; hilft -= dt; if hilft <= 0 { teile += 1; return true }; return false }
}

extension Spiel {
    /// Kann hier gerade gesammelt werden? Aeste am Baum, Halme am Boden
    var sammelbar: TierArt? {
        guard getragen == nil, flug.lage != .flug, let n = nest, let b = n.braucht, laenge(n.ort - flug.pos) > 2 else { return nil }; let hier = welt.boden(flug.pos.x, -flug.pos.z)
        switch b {
        case .ast, .gruen: return flug.lage == .ansitz ? (sitzt == .ast ? b : nil) : b == .ast && (hier == .wald || hier == .gebuesch) ? b : nil
        case .halm: return flug.lage == .boden && [.wiese, .acker, .sonst, .gebuesch, .obst].contains(hier) ? b : nil
        default: return nil }
    }
    var amNest: Bool { nest.map { laenge($0.ort - flug.pos) < 1.6 && flug.lage != .flug } ?? false }
    /// Abbrechen, rupfen oder scharren: dauert einen Augenblick, der Vogel zieht mit dem Schnabel
    func sammeln() {
        guard arbeit <= 0 else { return }
        if amNest, let n = nest, n.plan == nil, !n.fertig { arbeit = 2.2; arbeitArt = nil; return }
        guard let b = sammelbar else { melde(nest?.braucht.map { Bauplan.name[$0]!.wo } ?? "Hier gibt es nichts zu sammeln"); return }; arbeit = b == .gruen || b == .ast ? 1.7 : 1.1; arbeitArt = b
    }
    func arbeiten(_ dt: Float) {
        if let n = nest {
            natur.stoffe = n.braucht.map { [$0] } ?? []
            if n.partner(dt, da: balz.gepaart && laenge(balz.vogel.pos - n.ort) < 260) { melde("Dein Partner hat auch \(Bauplan.name[n.plan!.stoff(n.teile - 1)!]!.ein) eingetragen"); nestFertig() }
        }
        // Mit Nistmaterial am Nest gelandet: einbauen
        if amNest, let n = nest, let i = getragen, Tierdaten.stoff.contains(natur.tiere[i].art), natur.tiere[i].art == n.braucht { bauZeit += dt; if bauZeit > 1.3 { bauZeit = 0; getragen = nil; natur.neu(i, flug.pos); n.lege(); ereignis += 1; melde(n.fertig ? "" : "Verbaut. Noch: " + n.stand); nestFertig() } } else { bauZeit = 0 }
        guard arbeit > 0 else { return }; if flug.lage == .flug { arbeit = 0; return }; arbeit -= dt
        if arbeitArt == nil { nest?.scharre(dt / 6.6); if arbeit <= 0 { nestFertig() }; return }
        guard arbeit <= 0, let b = arbeitArt, let i = natur.tiere.indices.first(where: { natur.tiere[$0].art == b && $0 != fokus }) else { return }
        natur.tiere[i].aktiv = true; natur.tiere[i].tun = .gefangen; natur.tiere[i].x = flug.pos.x; natur.tiere[i].n = -flug.pos.z; natur.tiere[i].y = flug.pos.y; getragen = i; ereignis += 1; melde("Du hast \(Bauplan.name[b]!.ein) – bring ihn zum Nest".replacingOccurrences(of: "ihn", with: b == .halm ? "es" : "ihn"))
    }
    private func nestFertig() {
        guard let n = nest, n.fertig, !nestGemeldet else { return }; nestGemeldet = true; ereignis += 1; natur.stoffe = []
        melde(n.plan == nil ? (n.alt ? "Das alte Krähennest gehört jetzt euch" : "Die Mulde ist fertig – hier könnt ihr brüten") : "Das Nest ist fertig!")
    }
    /// Lässt Nistmaterial oder Beute fallen
    func fallenlassen() { guard let i = getragen else { return }; getragen = nil; natur.neu(i, flug.pos); melde("Fallen gelassen") }
}
