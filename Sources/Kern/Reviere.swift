import Foundation

/// Ein Greif oder eine Eule mit festem Revier: bleibt das ganze Spiel ueber derselbe Vogel
struct Bewohner {
    let art: String, paar: Int, weib: Bool, heim: Sitz, jagd: Float
    /// Schlafplatz: das Weibchen am Brutplatz, das Maennchen in der Naehe
    var schlaf: Sitz
    /// Sekunden, bis ein Nachfolger das leere Revier besetzt
    var leer: Float = 0, slot: Int? = nil, warte: Float = 0
}

/// Wie viele Paare im Kartenausschnitt (11 x 8 km, 88 km2) leben, wie weit ihre Brutplaetze mindestens auseinander liegen und wie weit sie jagen.
/// Geschaetzt nach ueblichen Siedlungsdichten fuer Kottenforst, Vorgebirge und Rheinebene, nicht gezaehlt
struct Bestand {
    var paare: Int, gaeste = 0, abstand: Float, jagd: Float
    static let alle: [String: Bestand] = [
        "maeusebussard": Bestand(paare: 36, abstand: 850, jagd: 700), "turmfalke": Bestand(paare: 20, abstand: 800, jagd: 900), "habicht": Bestand(paare: 3, abstand: 2600, jagd: 1800), "sperber": Bestand(paare: 8, abstand: 1700, jagd: 1100),
        "rotmilan": Bestand(paare: 3, abstand: 2400, jagd: 2200), "schwarzmilan": Bestand(paare: 1, abstand: 2400, jagd: 2200), "wespenbussard": Bestand(paare: 2, abstand: 3000, jagd: 1800), "wanderfalke": Bestand(paare: 1, abstand: 5000, jagd: 2600),
        "baumfalke": Bestand(paare: 2, abstand: 3000, jagd: 1800), "rohrweihe": Bestand(paare: 1, abstand: 3000, jagd: 1800), "kornweihe": Bestand(paare: 0, gaeste: 1, abstand: 0, jagd: 1800), "wiesenweihe": Bestand(paare: 0, gaeste: 1, abstand: 0, jagd: 1800), "merlin": Bestand(paare: 0, gaeste: 1, abstand: 0, jagd: 1800), "fischadler": Bestand(paare: 0, gaeste: 1, abstand: 0, jagd: 1500),
        "uhu": Bestand(paare: 2, abstand: 4000, jagd: 1900), "waldkauz": Bestand(paare: 24, abstand: 700, jagd: 450), "waldohreule": Bestand(paare: 9, abstand: 1100, jagd: 800), "schleiereule": Bestand(paare: 6, abstand: 1300, jagd: 1000), "steinkauz": Bestand(paare: 18, abstand: 380, jagd: 280),
        "sperlingskauz": Bestand(paare: 1, abstand: 2000, jagd: 700), "raufusskauz": Bestand(paare: 1, abstand: 2000, jagd: 800), "sumpfohreule": Bestand(paare: 0, gaeste: 1, abstand: 0, jagd: 1400), "habichtskauz": Bestand(paare: 0, gaeste: 1, abstand: 0, jagd: 1200)]
    /// Welche anderen Greife und Eulen eine Art schlaegt. Beim Uhu alle ausser dem Fischadler
    static func greifbeute(_ id: String) -> Set<String> {
        switch id {
        case "uhu": return Set(Art.alle.map { $0.id }).subtracting(["uhu", "fischadler"])
        case "wanderfalke": return ["maeusebussard", "habicht", "turmfalke", "sperber"]
        case "habicht": return ["sperber", "turmfalke", "waldohreule", "steinkauz", "maeusebussard"]
        case "waldkauz": return ["steinkauz", "sperlingskauz", "raufusskauz"]
        default: return []
        }
    }
}

/// Verteilt alle Paare einmal ueber die Karte, jedes an einen Brutplatz, der zu seiner Art passt
final class Reviere {
    private(set) var bewohner: [Bewohner] = []
    private let welt: Welt; private var z = Zufall(5151)
    init(_ w: Welt, spieler: Art, start: V3, hoehlen: [Hoehle], baum: (V3, Float) -> [Sitz]) {
        welt = w; var paar = 0
        for a in Art.alle {
            guard let b = Bestand.alle[a.id] else { continue }; z = Zufall(UInt64(a.id.utf8.reduce(11) { $0 &* 31 &+ Int($1) } & 0xffffff))
            var orte = plaetze(a, b, hoehlen, baum)
            // Der Spieler ist selbst eines dieser Tiere und bekommt das naechste Revier; sein Partner kommt ueber die Balz
            if a.id == spieler.id { if orte.isEmpty { continue }; let i = orte.indices.min { flach(orte[$0].p, start) < flach(orte[$1].p, start) }!; orte.remove(at: i) }
            for o in orte { for weib in [true, false] { paar += weib ? 1 : 0; bewohner.append(Bewohner(art: a.id, paar: paar, weib: weib, heim: o, jagd: b.jagd, schlaf: weib ? o : nebenan(a, o, baum))) } }
            if a.id != spieler.id { for _ in 0..<b.gaeste { if let q = irgendwo(a) { paar += 1; bewohner.append(Bewohner(art: a.id, paar: paar, weib: z.f(0, 1) < 0.5, heim: q, jagd: b.jagd, schlaf: nebenan(a, q, baum))) } } }
        }
    }
    private func flach(_ a: V3, _ b: V3) -> Float { let d = a - b; return (d.x * d.x + d.z * d.z).squareRoot() }
    func zahl(_ id: String) -> Int { bewohner.filter { $0.art == id }.count }
    /// Wohnt an diesem Kasten oder in dieser Hoehle schon jemand?
    func besetzt(_ p: V3) -> String? { bewohner.first { $0.leer <= 0 && [.kasten, .falken, .hoehle].contains($0.heim.ort) && laenge($0.heim.p - p) < 2.5 }?.art }
    func setze(_ i: Int, _ f: (inout Bewohner) -> Void) { f(&bewohner[i]) }

    /// Anteile der Landschaft in Ringen um einen Ort
    private func umfeld(_ x: Float, _ n: Float) -> (wald: Float, nahWald: Float, offen: Float, haus: Float, wasser: Float, obst: Float, steil: Float) {
        var r: (Float, Float, Float, Float, Float, Float, Float) = (0, 0, 0, 0, 0, 0, 0); let h = welt.hoehe(x, n)
        for i in 0..<40 { let w = Float(i) * 0.7854 + Float(i / 8) * 0.3, d: Float = [18, 50, 110, 200, 320][i / 8], a = x + sin(w) * d, b = n + cos(w) * d, g = welt.boden(a, b); switch g { case .wald: r.0 += 1; if i < 16 { r.1 += 1 }; case .wiese, .acker: r.2 += 1; case .haus, .siedlung: r.3 += 1; case .wasser: r.4 += 1; case .obst: r.5 += 1; r.2 += 0.7; default: break }; if i < 16 { r.6 = max(r.6, abs(welt.hoehe(a, b) - h) / d) } }
        return (r.0 / 40, r.1 / 16, r.2 / 40, r.3 / 40, r.4 / 40, r.5 / 40, r.6)
    }
    private func note(_ a: Art, _ x: Float, _ n: Float) -> Float {
        let u = umfeld(x, n), hier = welt.boden(x, n)
        switch a.id {
        case "maeusebussard": return hier == .wald || hier == .gebuesch ? u.nahWald * 0.5 + u.offen * 1.1 - u.haus * 2 : -1
        case "habicht", "wespenbussard": return hier == .wald ? u.wald * 1.2 - u.haus * 3 : -1
        case "sperber": return hier == .wald ? u.nahWald * 0.6 + u.haus * 0.6 + u.offen * 0.3 : -1
        case "rotmilan", "schwarzmilan": return hier == .wald ? u.offen * 1.4 - u.haus * 2 + u.wasser * (a.id == "schwarzmilan" ? 3 : 0) : -1
        case "baumfalke", "waldohreule": return hier == .wald || hier == .gebuesch ? u.offen * 1.5 - u.haus : -1
        case "rohrweihe": return hier == .wasser ? -1 : u.wasser * 3 + u.offen * 0.5 - u.haus
        case "uhu": return u.steil > 0.28 ? u.steil * 1.5 + u.offen * 0.5 - u.haus * 2 : -1
        case "sperlingskauz", "raufusskauz": return u.wald
        default: return u.offen - u.haus
        }
    }
    private func plaetze(_ a: Art, _ b: Bestand, _ hoehlen: [Hoehle], _ baum: (V3, Float) -> [Sitz]) -> [Sitz] {
        var w: [(Float, Sitz)] = []; guard b.paare > 0 else { return [] }; let k = welt.bauten
        func geeignet(_ p: V3) -> Bool { p.x > 250 && p.x < Welt.breite - 250 && -p.z > 250 && -p.z < Welt.tiefe - 250 }
        switch a.id {
        case "wanderfalke": w = (k?.kaesten ?? []).filter { $0.ort == .falken }.prefix(1).map { (1, $0) }
        case "schleiereule": w = (k?.kaesten ?? []).filter { $0.ort == .kasten && geeignet($0.p) }.map { (note(a, $0.p.x, -$0.p.z) + z.f(0, 0.5), $0) }
        case "turmfalke": for s in k?.scheunen ?? [] { let q = s.achse(-s.L, s.traufe - s.z0 + 0.12); if geeignet(q) { w.append((note(a, q.x, -q.z) + z.f(0, 0.5), Sitz(p: q, ort: .scheune))) } }; for l in k?.luken ?? [] where geeignet(l.aussen) { w.append((0.7 + z.f(0, 0.6), Sitz(p: l.aussen, ort: .turm))) }
        case "steinkauz", "waldkauz", "sperlingskauz", "raufusskauz": for h in hoehlen where h.passt(a.id) && geeignet(h.p) && !(a.id != "waldkauz" && a.id != "steinkauz" && h.form < 5) { w.append((note(a, h.p.x, -h.p.z) * (a.id == "waldkauz" ? 0.3 : 1) + z.f(0, 0.6), Sitz(p: h.p, kurs: h.kurs, ort: .hoehle))) }
        case "uhu":
            // Ein Paar bruetet in der Quarzsandgrube Brenig, das zweite an der besten Steilkante weit weg davon
            var beste: [(Float, Float, Float)] = []; for _ in 0..<2600 { let x = z.f(500, Welt.breite - 500), n = z.f(500, Welt.tiefe - 500), q = note(a, x, n); if q > 0 { beste.append((q, x, n)) } }
            if let n = k?.nischen.first(where: { $0.p.x < 6550 }) { w.append((10, n)) }
            var brenig: (Float, Float, Float)? = nil; for _ in 0..<600 { let x = z.f(6200, 6800), n = z.f(3350, 3750), q = note(a, x, n); if q > brenig?.0 ?? -9 { brenig = (q, x, n) } }
            if let q = brenig { w.append((9, Sitz(p: V3(q.1, welt.hoehe(q.1, q.2), -q.2), ort: .boden))) }; for q in beste { w.append((q.0, Sitz(p: V3(q.1, welt.hoehe(q.1, q.2), -q.2), ort: .boden))) }
        default:
            for _ in 0..<(b.paare * 60 + 300) { let x = z.f(300, Welt.breite - 300), n = z.f(300, Welt.tiefe - 300), q = note(a, x, n); if q > 0 { w.append((q + z.f(0, 0.35), Sitz(p: V3(x, welt.hoehe(x, n), -n), ort: .boden))) } }
        }
        // Ohne Baumhoehlen (Rechentest) oder wenn es zu wenige gibt, tut es ein Baum im passenden Wald
        if w.isEmpty { for _ in 0..<600 { let x = z.f(300, Welt.breite - 300), n = z.f(300, Welt.tiefe - 300), q = note(a, x, n); if q > 0 { w.append((q, Sitz(p: V3(x, welt.hoehe(x, n), -n), ort: .boden))) } } }
        var aus: [Sitz] = []; for (_, s) in w.sorted(by: { $0.0 > $1.0 }) { if aus.count >= b.paare { break }; if aus.contains(where: { flach($0.p, s.p) < b.abstand }) { continue }; var q = s
            if q.ort == .boden, a.brut != .acker, a.brut != .roehricht, a.brut != .fels { guard let t = ast(q.p, 26, baum) else { continue }; q = t }; aus.append(q) }
        return aus
    }
    private func ast(_ p: V3, _ r: Float, _ baum: (V3, Float) -> [Sitz]) -> Sitz? { let l = baum(V3(p.x, welt.hoehe(p.x, -p.z) + 9, p.z), r); guard !l.isEmpty else { return nil }; return l[Int(z.f(0, Float(l.count) - 0.01))] }
    private func nebenan(_ a: Art, _ o: Sitz, _ baum: (V3, Float) -> [Sitz]) -> Sitz {
        if o.ort == .kasten || o.ort == .scheune, let s = welt.bauten?.sitze(o.p, 14).filter({ $0.ort == .scheune || $0.ort == .turm }).min(by: { abs(laenge($0.p - o.p) - 4) < abs(laenge($1.p - o.p) - 4) }) { return s }
        if a.brut == .acker || a.brut == .roehricht { let x = o.p.x + z.f(-60, 60), n = -o.p.z + z.f(-60, 60); return Sitz(p: V3(x, welt.hoehe(x, n), -n), ort: .boden) }
        for r: Float in [25, 50, 90, 160, 260] { for _ in 0..<5 { let w = z.f(0, 6.283); if let q = ast(o.p + V3(sin(w) * r, 0, cos(w) * r), 20, baum) { return q } } }; return o
    }
    private func irgendwo(_ a: Art) -> Sitz? { var best: (Float, V3)? = nil; for _ in 0..<200 { let x = z.f(700, Welt.breite - 700), n = z.f(700, Welt.tiefe - 700), u = umfeld(x, n), q = a.id == "fischadler" ? u.wasser * 4 : a.id == "habichtskauz" ? u.wald : u.offen - u.haus * 2; if q > best?.0 ?? 0 { best = (q, V3(x, welt.hoehe(x, n), -n)) } }; return best.map { Sitz(p: $0.1, ort: .boden) } }
}

/// Alle Greife und Eulen rund um den Spieler: sitzen, jagen, ruetteln, schlafen, und der Uhu greift an
extension Tierwelt {
    static let greifplaetze = 14
    func besiedle(_ start: V3) { reviere = Reviere(welt, spieler: spieler, start: start, hoehlen: hoehlen, baum: baumSitze) }
    /// Tagaktive jagen bei Licht, Eulen bei Nacht; Steinkauz, Sperlingskauz und Sumpfohreule auch in der Daemmerung und am Tag
    private func wach(_ a: Art) -> Bool { switch a.id { case "sperlingskauz", "sumpfohreule": return licht > 0.05; case "steinkauz": return licht < 0.75; default: return a.eule ? licht < 0.22 : licht > 0.25 } }
    private func platzFuer(_ b: Bewohner, _ um: V3, _ r0: Float, _ r1: Float, _ meide: V3) -> Sitz? {
        for _ in 0..<7 {
            let w = zufall(0, 6.283), r = zufall(r0, r1), x = klemme(um.x + sin(w) * r, 200, Welt.breite - 200), n = klemme(-um.z + cos(w) * r, 200, Welt.tiefe - 200), h = b.heim.p; if (x - h.x) * (x - h.x) + (n + h.z) * (n + h.z) > b.jagd * b.jagd { continue }; if hypot(x - meide.x, n + meide.z) < 60 { continue }
            let hoch: Float = b.art == "steinkauz" ? 3 : 9, l = ansitze(V3(x, welt.hoehe(x, n) + hoch, -n), 22).filter { $0.ort == .ast || $0.ort == .pfahl }; if l.isEmpty { continue }; return l[Int(zufall(0, Float(l.count) - 0.01))]
        }; return nil
    }
    /// Wer in der Naehe wohnt, erscheint; wer weit weg ist, macht seinen Platz frei
    func greifeVerteilen(_ um: V3, _ dt: Float) {
        guard let rv = reviere else { return }; greifUhr -= dt; for i in rv.bewohner.indices where rv.bewohner[i].leer > 0 { rv.setze(i) { $0.leer -= dt } }; guard greifUhr < 0 else { return }; let neu = greifUhr < -50; greifUhr = 0.4
        for s in greifSlots { let t = tiere[s]; guard let b = t.bewohner else { continue }; let d = hypot(t.x - um.x, t.n + um.z); if t.tun != .gefangen, t.tun != .uebergeben, d > 1300 { tiere[s].aktiv = false; tiere[s].bewohner = nil; rv.setze(b) { $0.slot = nil; $0.warte = 6 } } }
        var frei = greifSlots.filter { tiere[$0].bewohner == nil && tiere[$0].tun != .gefangen && tiere[$0].tun != .uebergeben }; if frei.isEmpty { return }
        for i in rv.bewohner.indices {
            let b = rv.bewohner[i]; if b.slot != nil || b.leer > 0 || !anwesend(b.art) { continue }; if b.warte > 0, !neu { rv.setze(i) { $0.warte -= 0.4 }; continue }; let d = hypot(b.heim.p.x - um.x, b.heim.p.z - um.z); if d > b.jagd + 900 { continue }
            let a = Art.mit(b.art), munter = wach(a); var p = b.schlaf, tun = Tier.Tun.schlaeft
            if munter {
                // Irgendwo im eigenen Revier; liegt das gerade ausser Sichtweite, bleibt er unsichtbar
                let w = zufall(0, 6.283), r = zufall(0, 1).squareRoot() * b.jagd, x = klemme(b.heim.p.x + sin(w) * r, 300, Welt.breite - 300), n = klemme(-b.heim.p.z + cos(w) * r, 300, Welt.tiefe - 300), e = hypot(x - um.x, n + um.z); if e > 1000 || (e < 140 && !neu) { rv.setze(i) { $0.warte = zufall(5, 14) }; continue }
                let m = V3(x, welt.hoehe(x, n), -n); if zufall(0, 1) < Tierwelt.sitzanteil(a), let q = platzFuer(b, m, 0, 90, um) { p = q; tun = .sitzt } else { p = Sitz(p: m); tun = .kreist }
            } else if laenge(p.p - um) > 1000 || (laenge(p.p - um) < 45 && !neu) { rv.setze(i) { $0.warte = 4 }; continue }
            guard let s = frei.popLast() else { return }; rv.setze(i) { $0.slot = s }; var t = Tier(art: .sgreif, id: nummer()); t.vogel = b.art; t.bewohner = i; t.aktiv = true; t.x = p.p.x; t.n = -p.p.z; t.y = p.p.y; t.blick = p.kurs ?? zufall(0, 6.283); t.tun = tun; t.zeit = zufall(10, 60); t.phase = zufall(0, 1)
            if tun == .kreist { t.y += Tierwelt.flughoehe(a, t.id); t.bau = (t.x, t.n); t.tempo = a.vReise; if a.beute.contains(.feldmaus), zufall(0, 1) < 0.14 { t.traegt = .feldmaus } } ; tiere[s] = t
        }
    }
    static func sitzanteil(_ a: Art) -> Float { switch a.id { case "rotmilan", "schwarzmilan", "rohrweihe", "kornweihe", "wiesenweihe", "sumpfohreule": return 0.15; case "turmfalke": return 0.4; case "habicht", "sperber": return 0.85; case "maeusebussard", "wanderfalke", "uhu": return 0.65; case "schleiereule", "waldohreule": return 0.35; default: return a.eule ? 0.8 : 0.5 } }
    static func flughoehe(_ a: Art, _ id: Int) -> Float { switch a.id { case "rohrweihe", "kornweihe", "wiesenweihe", "sumpfohreule": return 4; case "schleiereule", "waldohreule": return 4.5; case "turmfalke": return 22; case "habicht", "sperber", "merlin": return 16; default: return a.eule ? 7 : 70 + Float(id % 7) * 9 } }

    func losZu(_ t: inout Tier, _ s: Sitz, _ st: Float) { t.ziel = s.p + V3(0, st, 0); t.zielKurs = s.kurs; if t.tun == .sitzt || t.tun == .schlaeft { t.y += st; t.tempo = 3; t.neig = 0.2; t.blick = atan2(t.ziel.x - t.x, -t.ziel.z - t.n) }; t.tun = .fliegt; t.zeit = 60; t.schlag = 1 }
    func greifSchritt(_ t: inout Tier, _ dt: Float, _ f: Flug, _ jaeger: Art) {
        guard t.aktiv, let bi = t.bewohner, let rv = reviere, t.tun != .gefangen, t.tun != .uebergeben else { return }; let b = rv.bewohner[bi], a = Art.mit(b.art), st = a.steh, munter = wach(a); t.zeit -= dt
        let hin = f.pos - t.ort, ab = laenge(hin), feind = Bestand.greifbeute(jaeger.id).contains(b.art)
        switch t.tun {
        case .schlaeft:
            // Fluegelschlag und Tempo wecken ihn; dann fliegt er in einen anderen Baum
            let laut = (1.2 + 8.5 * f.leistung + 0.10 * f.v) * jaeger.leise; t.schlag = f.lage == .flug && ab < laut ? t.schlag + dt / (0.35 + 0.05 * Float(t.id % 9)) : max(0, t.schlag - dt); t.tempo = 0
            if t.schlag > 1 || (munter && t.zeit < 0) { if t.schlag > 1 || ab > 25 { if let q = platzFuer(b, t.ort, 60, 180, f.pos) { losZu(&t, q, st) } else { kreisen(&t, a) } } else { t.tun = .sitzt; t.zeit = zufall(8, 20) }; t.schlag = 0 } else if t.zeit < 0 { t.zeit = 5 }
        case .sitzt:
            t.tempo = 0; t.schlag = 0; if a.id == "uhu", uhuSchlaegtZu(&t, f, jaeger, ab) { return }
            let scheu: Float = feind ? 16 : 7; if f.lage == .flug, ab < scheu * (0.5 + 0.6 * f.leistung + 0.03 * f.v) { if let q = platzFuer(b, t.ort, 80, 240, f.pos) { losZu(&t, q, st) } else { kreisen(&t, a) }; return }
            guard t.zeit < 0 else { return }; if !munter { if laenge(b.schlaf.p - t.ort) < 1.5 { t.tun = .schlaeft; t.zeit = 20 } else { losZu(&t, b.schlaf, st) }; return }
            if zufall(0, 1) < Tierwelt.sitzanteil(a), let q = platzFuer(b, t.ort, 50, 260, f.pos) { losZu(&t, q, st) } else { kreisen(&t, a) }
        case .fliegt:
            zielflug(&t, dt, a, munter)
        case .ruettelt:
            t.tempo += (0.2 - t.tempo) * min(1, dt * 3); t.schlag = 1; t.phase += dt * a.taktLangsam * 1.14; t.quer *= 1 - min(1, dt * 4); t.neig = 0; t.blick += winkel(atan2(-welt.wind.x, welt.wind.z) - t.blick) * min(1, dt * 2); t.y += (welt.hoehe(t.x, t.n) + 15 + 3 * sin(Float(t.id)) - t.y) * min(1, dt * 0.5); if t.zeit < 0 { t.tun = .kreist; t.zeit = zufall(7, 14); t.bau = (klemme(t.x + zufall(-70, 70), 300, Welt.breite - 300), klemme(t.n + zufall(-70, 70), 300, Welt.tiefe - 300)) }
        case .angreift: uhuAngriff(&t, dt, f, a)
        case .stiehlt: diebflug(&t, dt, f, a)
        default:
            if a.id == "uhu", uhuSchlaegtZu(&t, f, jaeger, ab) { return }; suchflug(&t, dt, a, b, f, feind, ab, munter)
        }
    }
    func zielflug(_ t: inout Tier, _ dt: Float, _ a: Art, _ munter: Bool) {
        let st = a.steh
            // Zielflug zum Ansitz: unten herum anfliegen und zuletzt hochziehen
            let d = t.ziel - t.ort, L = laenge(d), e = winkel(atan2(d.x, -d.z) - t.blick), eng = 1.6 + 7 / max(1, L * 0.35); t.blick += klemme(e * (1.5 + eng * 0.5), -eng, eng) * dt; t.quer += (klemme(e, -0.9, 0.9) * weich(1, 6, L) - t.quer) * min(1, dt * 5)
            let soll: Float = L < 12 ? max(2.2, 1.6 + L * 0.72) : a.vReise; t.tempo += (soll - t.tempo) * min(1, dt * 2.5); let tief: Float = L > 9 ? min(3, L * 0.07) : 0, g = welt.hoehe(t.x, t.n), vy = klemme((d.y - tief) / max(0.25, L / max(2, t.tempo)), -5, 4)
            let flach = max(0, t.tempo * t.tempo - vy * vy).squareRoot() * max(0.15, cos(e)); if L < 3 { let q = d / max(L, 0.01) * t.tempo; t.x += q.x * dt; t.n -= q.z * dt; t.y = max(t.y + q.y * dt, welt.hoehe(t.x, t.n) + 0.05) } else { t.x += sin(t.blick) * flach * dt; t.n += cos(t.blick) * flach * dt; t.y = max(g + 0.8, t.y + vy * dt) }; t.neig += (atan2(vy, max(t.tempo, 3)) - t.neig) * min(1, dt * 4); t.schlag += ((vy < -1 && L > 15 ? 0 : 1) - t.schlag) * min(1, dt * 5); t.phase += dt * a.takt
            if L < 0.25 || (L < 1 && t.zeit < 0) { t.x = t.ziel.x; t.n = -t.ziel.z; t.y = t.ziel.y - st; t.tun = munter ? .sitzt : .schlaeft; t.tempo = 0; t.quer = 0; t.neig = 0; t.schlag = 0; t.traegt = nil; t.zeit = zufall(20, 90); if let k = t.zielKurs { t.blick = abs(winkel(k - t.blick)) < 1.6 ? k : k + .pi } } else if t.zeit < 0 { t.zeit = 20; t.y += 3 }
    }
    /// Nach einem Fehlgriff sucht der Greif das Weite
    func verjage(_ i: Int, _ vor: V3) { guard let b = tiere[i].bewohner, let rv = reviere else { return }; let w = rv.bewohner[b], a = Art.mit(w.art); if let q = platzFuer(w, tiere[i].ort, 120, 320, vor) { losZu(&tiere[i], q, a.steh) } else { kreisen(&tiere[i], a) } }
    /// Fliegt geradewegs auf den fressenden Spieler zu; danach mit oder ohne Beute davon
    private func diebflug(_ t: inout Tier, _ dt: Float, _ f: Flug, _ a: Art) {
        if t.zeit < 0 { kreisen(&t, a); t.bau = (t.x + sin(t.blick) * 200, t.n + cos(t.blick) * 200); return }
        let d = f.pos + V3(0, 0.3, 0) - t.ort, L = laenge(d), e = winkel(atan2(d.x, -d.z) - t.blick), w = klemme(e * 3, -2.4, 2.4); t.phase += dt * a.takt; t.blick += w * dt; t.quer += (klemme(w * 0.5, -0.8, 0.8) - t.quer) * min(1, dt * 4); let soll: Float = L < 14 ? 7 + L * 0.4 : a.vReise * 1.25; t.tempo += (soll - t.tempo) * min(1, dt * 1.5)
        let vy = klemme(d.y * 1.2, -7, 5), g = welt.hoehe(t.x, t.n); t.x += sin(t.blick) * t.tempo * dt; t.n += cos(t.blick) * t.tempo * dt; t.y = max(g + 0.5, t.y + vy * dt); t.neig += (atan2(vy, max(3, t.tempo)) - t.neig) * min(1, dt * 4); t.schlag = L > 30 ? 1 : 0.6
    }
    private func kreisen(_ t: inout Tier, _ a: Art) { if t.tun == .sitzt || t.tun == .schlaeft { t.y += a.steh; t.tempo = 4 }; t.tun = .kreist; t.zeit = zufall(25, 70); t.bau = (t.x + zufall(-60, 60), t.n + zufall(-60, 60)); t.schlag = 1 }
    private func suchflug(_ t: inout Tier, _ dt: Float, _ a: Art, _ b: Bewohner, _ f: Flug, _ feind: Bool, _ ab: Float, _ munter: Bool) {
        let niedrig = Tierwelt.flughoehe(a, t.id), segelt = niedrig > 60, R: Float = segelt ? 48 : a.ruettelt ? 30 : 38, v = a.vReise * (segelt ? 0.95 : 0.9), w = v / R; t.phase += dt * a.takt
        if t.zeit < 0 {
            if !munter { losZu(&t, b.schlaf, a.steh); return }; if a.ruettelt, a.id == "turmfalke" || a.id == "maeusebussard" && t.id % 3 == 0, !segelt || t.y - welt.hoehe(t.x, t.n) < 45, welt.boden(t.x, t.n) == .wiese || welt.boden(t.x, t.n) == .acker { t.tun = .ruettelt; t.zeit = zufall(5, 13); return }
            if zufall(0, 1) < Tierwelt.sitzanteil(a), let q = platzFuer(b, t.ort, 40, 300, f.pos) { losZu(&t, q, a.steh); return }
            // Der Uhu sucht sein Revier gezielt nach anderen Eulen und Greifen ab: manchmal kommt er dem Spieler nahe
            if a.id == "uhu", zufall(0, 1) < 0.35, hypot(f.pos.x - b.heim.p.x, f.pos.z - b.heim.p.z) < b.jagd, Bestand.greifbeute("uhu").contains(spieler.id) { t.zeit = zufall(20, 45); let w = zufall(0, 6.283), r = zufall(60, 220); t.bau = (klemme(f.pos.x + sin(w) * r, 300, Welt.breite - 300), klemme(-f.pos.z + cos(w) * r, 300, Welt.tiefe - 300)); return }
            t.zeit = zufall(12, 30); let s: Float = segelt ? 150 : 110; var q = SIMD2(t.bau.0 + zufall(-s, s), t.bau.1 + zufall(-s, s)); let h = SIMD2(b.heim.p.x, -b.heim.p.z), e = q - h, l = (e * e).sum().squareRoot(); if l > b.jagd { q = h + e * (b.jagd / l) }; t.bau = (klemme(q.x, 300, Welt.breite - 300), klemme(q.y, 300, Welt.tiefe - 300))
        }
        let dx = t.bau.0 - t.x, dn = t.bau.1 - t.n, L = max(0.1, (dx * dx + dn * dn).squareRoot()), tang = atan2(dx, dn) - .pi / 2 * klemme(R / L, 0, 1) * (L < R ? 1 + (R - L) / R * 0.5 : 1); var e = klemme(winkel(tang - t.blick) * 1.4, -w * 1.9, w * 1.9)
        // Ein Jaeger dicht dahinter: wegkippen
        if feind, ab < 26, f.lage == .flug { e += (t.id % 2 == 0 ? 1 : -1) * 1.3 * weich(26, 8, ab); t.y -= 2.5 * dt * weich(20, 6, ab) }
        t.blick += e * dt; t.quer += (klemme(e * v / Flug.g, -0.85, 0.85) - t.quer) * min(1, dt * 2); t.tempo += (v - t.tempo) * min(1, dt); t.x += sin(t.blick) * t.tempo * dt; t.n += cos(t.blick) * t.tempo * dt
        let g = welt.hoehe(t.x, t.n), ueber: Float = welt.boden(t.x, t.n) == .wald && niedrig < 25 ? 27 : welt.boden(t.x, t.n) == .haus || welt.boden(t.x, t.n) == .siedlung ? max(niedrig, 15) : niedrig + (segelt ? 30 * sin(uhr * 0.05 + Float(t.id) * 1.3) : niedrig * 0.2 * sin(uhr * 0.4 + Float(t.id))), sv = klemme((g + ueber - t.y) * 0.5, -2.5, 3); t.y = max(g + 1.2, t.y + sv * dt); t.neig += (sv * 0.07 - t.neig) * min(1, dt * 2)
        let an: Float = segelt ? (sin(uhr * 0.33 + Float(t.id) * 2) > 0.82 || sv > 1.5 ? 1 : 0) : sin(uhr * 0.8 + Float(t.id)) > -0.35 || sv > 1 ? 1 : 0; t.schlag += (an - t.schlag) * min(1, dt * 4)
    }

    // MARK: Der Uhu als Feind
    private func uhuSchlaegtZu(_ t: inout Tier, _ f: Flug, _ jaeger: Art, _ ab: Float) -> Bool {
        uhuRuhe -= 1 / 60; guard licht < 0.25, uhuRuhe < 0, ab < 230, Bestand.greifbeute("uhu").contains(jaeger.id), f.lage == .flug || tarnung < 0.45, zufall(0, 1) < 0.004 * (f.lage == .flug ? 1 : 0.5) else { return false }
        if t.tun == .sitzt { t.y += Art.mit("uhu").steh }; t.tun = .angreift; t.zeit = 16; t.muede = 0; t.tempo = max(t.tempo, 6); t.schlag = 1; angriffe += 1; return true
    }
    /// Verfolgt den Spieler, dreht aber traeger als dieser. Nach drei Fehlgriffen oder in dichter Deckung gibt er auf
    private func uhuAngriff(_ t: inout Tier, _ dt: Float, _ f: Flug, _ a: Art) {
        let vor = f.lage == .flug ? f.richtung * f.v * 0.25 : V3(0, 0, 0), d = f.pos + vor - t.ort, L = laenge(d), e = winkel(atan2(d.x, -d.z) - t.blick); t.phase += dt * a.takt * 1.15; t.muede = max(0, t.muede - dt)
        let dreh: Float = t.muede > 0 ? 0.25 : L < 8 ? 1.5 : 2.2, w = klemme(e * 3, -dreh, dreh); t.blick += w * dt; t.quer += (klemme(w * 0.6, -0.9, 0.9) - t.quer) * min(1, dt * 5); t.tempo += (15.5 - t.tempo) * min(1, dt * 1.6)
        let vy = klemme(d.y * 1.6, -8, 5), g = welt.hoehe(t.x, t.n); t.x += sin(t.blick) * t.tempo * dt; t.n += cos(t.blick) * t.tempo * dt; t.y = max(g + 0.5, t.y + vy * dt); t.neig += (atan2(vy, t.tempo) - t.neig) * min(1, dt * 5); t.schlag = 1
        if laenge(f.pos - t.ort) < 1.5, t.muede <= 0 { t.muede = 1.6; t.gruppe += 1; let aus: Float = f.lage != .flug ? 0.95 : misch(0.75, 0.10, weich(0.40, 0.95, abs(f.quer))); if zufall(0, 1) < aus { treffer = true; t.zeit = -1 } }
        if t.zeit < 0 || t.gruppe >= 3 || L > 260 || tarnung > 0.6 || licht > 0.3 { t.gruppe = 0; uhuRuhe = 75; t.tun = .kreist; t.zeit = 4; t.bau = (t.x, t.n); angriffEnde += treffer ? 0 : 1 }
    }
}
