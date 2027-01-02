import Foundation

/// Lebenslauf und Sammlung: was der Vogel erlebt und der Spieler gefunden hat. Bleibt ueber alle Arten und Spielstarts erhalten
struct Chronik: Codable {
    struct Fundfeder: Codable { var zahl = 0, ort = "", tag = "" }
    var beute: [String: Int] = [:], junge = 0, bruten = 0, ausgeflogen = 0, kilometer: Float = 0, hoechstes: Float = 0, schnellstes: Float = 0, tage = 0, zuege = 0
    /// Schluessel: Art und Feder, zum Beispiel "uhu.P7"
    var federn: [String: Fundfeder] = [:], rupfungen: [String: Int] = [:], gewoelle: [String: Int] = [:], schaedel: [String: Int] = [:]
    func hat(_ art: String, _ feder: String) -> Bool { federn["\(art).\(feder)"] != nil }
    func zahl(_ art: String) -> Int { federn.keys.reduce(0) { $0 + ($1.hasPrefix(art + ".") ? 1 : 0) } }
    mutating func feder(_ art: String, _ n: String, ort: String, tag: String) -> Bool { let k = "\(art).\(n)", neu = federn[k] == nil; var f = federn[k] ?? Fundfeder(zahl: 0, ort: ort, tag: tag); f.zahl += 1; federn[k] = f; return neu }
}

/// Was vom Spiel einer Art gespeichert wird: Datum, Nest, Paar, Brut, Depots
struct Spielstand: Codable {
    var jahr = 0, jahrtag: Float = 121, energie: Float = 0.72, gepaart = false, nest: [Float]? = nil, teile = 0, mulde: Float = 0, alt = false, familie: Familie? = nil, ausgebruetet = -1, depots: [Depot] = [], maus = 0
}

/// Versteckte Beute
struct Depot: Codable { var x: Float, y: Float, z: Float, art: Int, kg: Float, seit: Float; var ort: V3 { V3(x, y, z) } }

/// Was auf dem Boden liegt und gefunden werden kann: Mauserfedern und Gewoelle
struct Fund { enum Was { case feder(String), gewoelle([TierArt: Int]) }; var ort: V3, art: String, was: Was, blick: Float, gesehen = false; let schluessel: Int }

extension Spiel {
    // MARK: Maeusejahre
    /// Feldmausjahre schwanken in Wellen von drei bis vier Jahren: schlecht, mittel, Massenvermehrung, Zusammenbruch
    static let mauskurve: [(Float, String)] = [(0.55, "wenige Mäuse"), (1.0, "normales Mäusejahr"), (1.75, "Mäusejahr: sehr viele Mäuse"), (0.35, "Zusammenbruch: kaum Mäuse")]
    var maeuse: Float { Spiel.mauskurve[(lauf.jahr + mausstart) % 4].0 }
    var maustext: String { Spiel.mauskurve[(lauf.jahr + mausstart) % 4].1 }

    // MARK: Alles, was nebenher geschieht
    func leben(_ dt: Float) {
        natur.jahrtag = lauf.jahrtag; natur.maeuse = maeuse; natur.frost = wetter.grad < 0 || wetter.schneedecke > 0.5; let h = dt * 24 / Tageslauf.dauer * lauf.raffung
        chronik.kilometer += flug.lage == .flug ? flug.v * dt / 1000 : 0; chronik.hoechstes = max(chronik.hoechstes, hoeheUeberGrund); chronik.schnellstes = max(chronik.schnellstes, flug.v)
        if lauf.jahr != altJahr { altJahr = lauf.jahr; melde("Ein neues Jahr beginnt: " + maustext) }
        speien(dt, h); mausern(h); finden(dt); diebe(dt); gefahren(dt, h); zugzeit()
    }

    // MARK: Gewoelle
    /// Merkt sich die Mahlzeit: Knochen und Fell kommen Stunden spaeter als Gewoelle wieder heraus
    func verschlungen(_ t: Tier) { chronik.beute[t.name, default: 0] += 1; if [.regenwurm, .wabe, .libelle, .wespe, .fisch, .aas].contains(t.art) { return }; magen[t.art, default: 0] += 1; magenzeit = 0; if t.vogel != nil || Tierdaten.federn.contains(t.art) { chronik.rupfungen[t.name, default: 0] += 1 } }
    private func speien(_ dt: Float, _ h: Float) {
        if speit > 0 { speit -= dt; if speit <= 0 { speit = 0 } else if speit < 0.9, !gespien { gespien = true; gespieen += 1; for (a, n) in magen { chronik.schaedel[Tierdaten.alle[a]!.name, default: 0] += n }; let inhalt = Spiel.liste(magen); chronik.gewoelle[art.id, default: 0] += 1; magen = [:]; melde(art.eule ? "Gewölle ausgewürgt: " + inhalt : "Speiballen ausgewürgt: " + inhalt) }; return }
        guard !magen.isEmpty else { return }; magenzeit += h; if magenzeit > 6.5, flug.lage != .flug, mahl == nil, getragen == nil, lauf.raffung <= 1, arbeit <= 0 { speit = 3.4; gespien = false }
    }
    static func liste(_ m: [TierArt: Int]) -> String { m.sorted { $0.value > $1.value }.map { "\($0.value)× \(Tierdaten.alle[$0.key]!.name)" }.joined(separator: ", ") }
    /// Wie weit der Vogel beim Auswuergen den Kopf vorstreckt, 0 ... 1
    var wuergen: Float { speit > 0 ? weich(3.4, 2.6, speit) * weich(0, 0.5, speit) * (0.75 + 0.25 * sin(speit * 9)) : 0 }

    // MARK: Mauser
    /// Falken beginnen mit P4 und mausern nach beiden Seiten, alle anderen von innen nach aussen
    private var mauserfolge: [String] {
        let falke = art.latein.hasPrefix("Falco"), p = falke ? [4, 5, 3, 6, 7, 2, 8, 9, 1, 10] : Array(1...10), n = Federmass.alle[art.id]!.s.count; var a: [String] = []; let r = [1, 2, 3, 6, 4, 5], s = [1, 5, 11, 2, 6, 12, 3, 7, 13, 4, 8, 14, 9, 10, 15, 16, 17].filter { $0 <= n }
        for i in 0..<max(10, s.count) { if i < 10 { a.append("P\(p[i])") }; if i < s.count { a.append("S\(s[i])") }; if i >= 3, i - 3 < 6 { a.append("R\(r[i - 3])") } }; return a
    }
    var mausert: Bool { lauf.jahrtag > 145 && lauf.jahrtag < 285 }
    private func mausern(_ h: Float) {
        guard mausert, flug.lage != .boden || mahl == nil else { return }; mauserzeit -= h; guard mauserzeit < 0 else { return }; mauserzeit = 5 + Float(lauf.tage % 3); let l = mauserfolge, n = l[mauserstand % l.count]; mauserstand += 1
        _ = chronik.feder(art.id, n, ort: "eigene Mauser", tag: lauf.datum); verloren = (verloren.nr + 1, n); melde("Mauser: du verlierst die \(Federmass.wort(n)) (\(Int(Federmass.lang(art.id, n))) mm)")
    }

    // MARK: Funde unter Schlafplaetzen
    private func finden(_ dt: Float) {
        fundUhr -= dt; if fundUhr < 0 { fundUhr = 2.5; sucheFunde() }
        for i in funde.indices { let d = laenge(funde[i].ort - flug.pos); if !funde[i].gesehen, d < (flug.lage == .flug ? 38 : 30) { funde[i].gesehen = true; if meldungZeit <= 0 { if case .feder = funde[i].was { melde("Da unten liegt eine Feder") } else { melde("Unter dem Baum liegt ein Gewölle") } } } }
        guard flug.lage == .boden, let i = funde.indices.first(where: { laenge(funde[$0].ort - flug.pos + V3(0, art.steh, 0)) < 0.9 + art.steh }) else { return }; let f = funde.remove(at: i); abgesucht.insert(f.schluessel); ereignis += 1; let wer = Art.mit(f.art).name
        switch f.was {
        case .feder(let n): let neu = chronik.feder(f.art, n, ort: ortsname, tag: lauf.datum); melde("\(neu ? "Neu in der Sammlung" : "Mauserfeder"): \(wer), \(Federmass.wort(n)), \(Int(Federmass.lang(f.art, n))) mm")
        case .gewoelle(let m): chronik.gewoelle[f.art, default: 0] += 1; for (a, k) in m { chronik.schaedel[Tierdaten.alle[a]!.name, default: 0] += k }; melde("Gewölle vom \(wer): \(Spiel.liste(m))")
        }
    }
    private var ortsname: String { let b = welt.boden(flug.pos.x, -flug.pos.z); return b == .wald ? "im Wald" : b == .obst ? "in der Obstwiese" : b == .acker ? "am Feldrand" : b == .siedlung ? "im Ort" : "auf der Wiese" }
    private func sucheFunde() {
        funde.removeAll { laenge($0.ort - flug.pos) > 420 }; guard funde.count < 10, let rv = natur.reviere else { return }; let woche = Int(lauf.jahrtag / 20) + lauf.jahr * 19
        for (i, b) in rv.bewohner.enumerated() where b.leer <= 0 {
            let s = b.schlaf.p; if hypot(s.x - flug.pos.x, s.z - flug.pos.z) > 320 { continue }; let k = i * 1000 + woche; if abgesucht.contains(k) || funde.contains(where: { $0.schluessel == k }) { continue }
            var z = Zufall(UInt64(k &* 2654435761 & 0xffffffff) | 1); _ = z.f(0, 1); let a = Art.mit(b.art), mauser = lauf.jahrtag > 145 && lauf.jahrtag < 290, wurf = z.f(0, 1); guard wurf < (mauser ? 0.75 : 0.35) else { abgesucht.insert(k); continue }
            let w = z.f(0, 6.283), r = z.f(0.6, 4.5), x = s.x + sin(w) * r, n = -s.z + cos(w) * r, y = welt.hoehe(x, n); guard ![.haus, .wasser].contains(welt.boden(x, n)) else { continue }; var was: Fund.Was
            if a.eule && (!mauser || z.f(0, 1) < 0.4) { let l = a.beute.filter { ![.regenwurm, .sgreif].contains($0) }; var m: [TierArt: Int] = [:]; for _ in 0..<Int(z.f(1, a.masse > 0.25 ? 5.9 : 3)) { m[l[min(l.count - 1, Int(z.f(0, 1) * z.f(0, 1) * Float(l.count)))], default: 0] += 1 }; was = .gewoelle(m) } else { guard mauser || z.f(0, 1) < 0.3 else { continue }; let l = Federmass.federn(b.art); was = .feder(l[Int(z.f(0, Float(l.count) - 0.01))].name) }
            funde.append(Fund(ort: V3(x, y, -n), art: b.art, was: was, blick: z.f(0, 6.28), schluessel: k)); if funde.count >= 10 { break }
        }
    }

    // MARK: Beutedepots
    var kannVerstecken: Bool { traegtBeute && flug.lage == .ansitz && !amNest && mahl.map { $0.frass < 0.05 && $0.rupf < 0.3 } ?? true && !depots.contains { laenge($0.ort - flug.pos) < 1 } }
    var depotNah: Int? { getragen == nil && flug.lage != .flug ? depots.indices.first { laenge(depots[$0].ort - flug.pos + V3(0, art.steh, 0)) < 1.2 } : nil }
    func verstecken() {
        guard kannVerstecken, let i = getragen else { return }; if depots.count >= 6 { melde("Mehr als sechs Verstecke merkst du dir nicht"); return }; let t = natur.tiere[i], p = flug.pos - V3(0, art.steh, 0); depots.append(Depot(x: p.x, y: p.y, z: p.z, art: t.art.rawValue, kg: t.kg, seit: Float(lauf.tage) + lauf.stunde / 24))
        getragen = nil; mahl = nil; natur.neu(i, flug.pos); ereignis += 1; melde("\(t.name) versteckt. Das Depot steht auf der Karte")
    }
    func depotHolen() {
        guard let k = depotNah else { return }; let d = depots.remove(at: k), a = TierArt(rawValue: d.art)!, frisch = Float(lauf.tage) + lauf.stunde / 24 - d.seit, haelt: Float = wetter.grad < 1 ? 9 : wetter.grad > 16 ? 1.6 : 3
        if frisch > haelt { melde("Das Depot ist verdorben"); return }; guard let i = natur.tiere.indices.first(where: { natur.tiere[$0].art == a && $0 != fokus && natur.tiere[$0].jung == -1 && natur.tiere[$0].bewohner == nil }) else { melde("Das Depot ist leer"); return }
        natur.tiere[i].aktiv = true; greife(i); natur.tiere[i].x = flug.pos.x; natur.tiere[i].n = -flug.pos.z; natur.tiere[i].y = flug.pos.y; melde("\(natur.tiere[i].name) aus dem Versteck geholt")
    }

    // MARK: Beutediebe
    static let diebe: Set<String> = ["rotmilan", "schwarzmilan", "maeusebussard", "habicht", "wanderfalke"]
    private func diebe(_ dt: Float) {
        if let i = natur.dieb { let t = natur.tiere[i]
            if t.tun != .stiehlt { natur.dieb = nil } else if !traegtBeute || flug.lage == .flug && laenge(t.ort - flug.pos) > 60 { natur.tiere[i].zeit = -1 }
            else if laenge(t.ort - flug.pos) < 1.3 + art.steh, let b = getragen { natur.tiere[i].traegt = natur.tiere[b].art; getragen = nil; mahl = nil; luftmahlEnde(); natur.neu(b, flug.pos); natur.tiere[i].zeit = -1; ereignis += 1; melde("\(t.name) hat dir die Beute abgejagt") }
            return
        }
        // Wer lange offen frisst, faellt auf
        guard let m = mahl, let g = getragen, natur.tiere[g].kg > 0.015, lauf.licht > 0.35, flug.lage != .flug, deckung < 0.5, !geborgen, m.frass < 0.7 else { diebzeit = 5; return }; diebzeit -= dt; guard diebzeit < 0 else { return }; diebzeit = 3
        guard wuerfeln(0, 1) < 0.22, let s = natur.greifSlots.filter({ k in let t = natur.tiere[k]; return t.aktiv && (t.tun == .kreist || t.tun == .sitzt) && Spiel.diebe.contains(t.vogel ?? "") && t.vogel != art.id && Art.mit(t.vogel!).masse > art.masse * 0.75 && laenge(t.ort - flug.pos) < 420 && welt.sicht(t.ort, flug.pos) }).min(by: { laenge(natur.tiere[$0].ort - flug.pos) < laenge(natur.tiere[$1].ort - flug.pos) }) else { return }
        natur.dieb = s; if natur.tiere[s].tun == .sitzt { natur.tiere[s].y += Art.mit(natur.tiere[s].vogel!).steh }; natur.tiere[s].tun = .stiehlt; natur.tiere[s].zeit = 24; ereignis += 1; melde("\(natur.tiere[s].name) im Anflug – er will deine Beute! Nimm sie mit und flieg")
    }
    /// Einem anderen Greif die Beute abjagen: dicht heranfliegen genuegt
    func abjagen() {
        guard getragen == nil, flug.lage == .flug, flug.v > 7, zugriff == nil, let s = natur.greifSlots.first(where: { k in let t = natur.tiere[k]; return t.aktiv && t.traegt != nil && t.tun != .gefangen && laenge(t.ort - flug.pos) < reichweite * 1.15 }), let a = natur.tiere[s].traegt, let i = natur.tiere.indices.first(where: { natur.tiere[$0].art == a && $0 != fokus && natur.tiere[$0].tun != .gefangen && natur.tiere[$0].jung == -1 }) else { return }
        let wer = natur.tiere[s].name; natur.tiere[s].traegt = nil; natur.verjage(s, flug.pos); if Art.mit(natur.tiere[s].vogel!).masse > art.masse * 2.2 { melde("\(wer) ist zu stark und lässt nicht los"); return }
        natur.tiere[i].aktiv = true; greife(i); gefangen += 1; ereignis += 1; melde("Du jagst dem \(wer == "Kornweihe" || wer == "Rohrweihe" || wer == "Wiesenweihe" ? "anderen Greif" : wer) die Beute ab")
    }

    // MARK: Gefahren
    private func gefahren(_ dt: Float, _ h: Float) {
        verletzt = max(0, verletzt - h / (flug.lage == .flug ? 40 : 14)); schutz = max(0, schutz - dt); defer { letzterOrt = flug.pos; altPrall = flug.prall }; guard flug.lage == .flug, schutz <= 0 else { return }
        // Fensterscheiben spiegeln Himmel und Baeume: wer schnell auf ein Haus zufliegt, prallt dagegen
        if flug.prall != altPrall, flug.prallV > 8.5, welt.boden(flug.pos.x, -flug.pos.z) != .wald { treffe(0.25 + 0.03 * (flug.prallV - 8), "Gegen eine Fensterscheibe geflogen – du siehst Sterne"); return }
        if hoeheUeberGrund > 5, hoeheUeberGrund < 32, laenge(flug.pos - letzterOrt) < 5, leitung(letzterOrt, flug.pos) { let blind = lauf.licht < 0.25 && !art.eule || wetter.nebel > 0.5; treffe(blind || flug.v > 16 ? 0.5 : 0.28, "Eine Stromleitung! Die Drähte sieht man erst spät. Flieg höher darüber"); flug.quer = 0.9; return }
        if hoeheUeberGrund < 2.6, let a = autos(flug.pos).first(where: { q in let d = q.0 - flug.pos; return hypot(d.x, d.z) < 2.0 && abs(d.y) < 2.2 && q.1 > 6 }) { treffe(0.45 + a.1 * 0.03, "Von einem Auto erfasst! Über Straßen musst du hoch genug fliegen") }
    }
    private func treffe(_ s: Float, _ t: String) {
        schutz = 4; verletzt = min(1, verletzt + s); ereignis += 1; if let i = getragen { getragen = nil; mahl = nil; natur.neu(i, flug.pos) }; puste = 0.1
        if verletzt >= 0.98 { neuanfang("\(t). Du hast es nicht überlebt. Ein neuer \(art.name) übernimmt dein Revier"); verletzt = 0 } else { flug.hochziehen(); flug.v = max(art.vMin * 0.9, flug.v * 0.45); melde(t + ". Ruh dich aus, bis du wieder Kraft hast"); meldungZeit = 6 }
    }

    // MARK: Zug
    /// Zugvoegel: Tag der Abreise und der Rueckkehr
    static let zug: [String: (ab: Float, an: Float, aus: String, km: Float)] = ["wespenbussard": (238, 128, "aus den Regenwäldern Westafrikas", 6400), "schwarzmilan": (222, 92, "aus der Sahelzone", 5200), "baumfalke": (255, 118, "aus dem südlichen Afrika", 9000), "fischadler": (258, 96, "von der Küste Westafrikas", 5600), "wiesenweihe": (236, 118, "aus der Sahelzone", 5400), "rohrweihe": (262, 88, "aus Westafrika", 4800)]
    /// Jetzt waere die Zeit, aufzubrechen
    var zugunruhe: Bool { guard let z = Spiel.zug[art.id] else { return false }; return (lauf.jahrtag >= z.ab || lauf.jahrtag < z.an - 12) && familie == nil }
    private func zugzeit() { guard zugunruhe, zugtag != lauf.tage, meldungZeit <= 0, lauf.licht > 0.3 else { return }; zugtag = lauf.tage; melde("Zugunruhe: die anderen sind schon fort und die Nahrung wird knapp. Im Flug kannst du „Ziehen“") }
    func ziehen() {
        guard zugunruhe, let z = Spiel.zug[art.id] else { return }; if lauf.jahrtag >= z.ab { lauf.jahr += 1 }; lauf.jahrtag = z.an; lauf.tage += 1; lauf.stunde = lauf.aufgang + 3; chronik.zuege += 1; chronik.kilometer += z.km * 2; energie = 0.45; puste = 1; gefieder = 0; verletzt = 0; magen = [:]; depots = []
        wetter = Wetter.beginn(lauf, saat: lauf.tage); flug.pos = V3(klemme(flug.pos.x, 2500, Welt.breite - 2500), 0, -900); flug.pos.y = welt.hoehe(flug.pos.x, 900) + 220; flug.kurs = 0; flug.gamma = 0; flug.v = art.vReise; natur.leere(); ereignis += 1; gezogen += 1
        melde("Zurück \(z.aus): \(Int(z.km)) km hin und \(Int(z.km)) km zurück. Es ist der \(lauf.datum)"); meldungZeit = 8
    }

    // MARK: Speichern
    var spielstand: Spielstand {
        get { var s = Spielstand(); s.jahr = lauf.jahr; s.jahrtag = lauf.jahrtag; s.energie = energie; s.gepaart = balz.gepaart; if let n = nest { s.nest = [n.ort.x, n.ort.y, n.ort.z]; s.teile = n.teile; s.mulde = n.mulde; s.alt = n.alt }; s.familie = familie; s.ausgebruetet = ausgebruetet; s.depots = depots; s.maus = mausstart; return s }
        set(s) { lauf.jahr = s.jahr; altJahr = s.jahr; energie = max(0.3, s.energie); mausstart = s.maus; if s.gepaart { balz.verpaare() }; if let n = s.nest, n.count == 3 { nest = Nest(ort: V3(n[0], n[1], n[2]), art: art, alt: s.alt, teile: s.teile, mulde: s.mulde); nestGemeldet = nest!.fertig }; familie = s.familie; ausgebruetet = s.ausgebruetet; depots = s.depots }
    }
}
