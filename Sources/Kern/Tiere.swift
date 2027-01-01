import Foundation

enum TierArt: Int, CaseIterable { case feldmaus, waldmaus, kaninchen, hase, reh, rehbock, fuchs, iltis, schaf, kuh, pferd, kraehe, taube, star, fasan, kroete, ente, reiher, rotkehlchen, bussard, milan, turmfalke, wanderfalke, kauz, schleiereule }

struct Tierdaten {
    var name: String, zahl: Int, gruppe = 1, innen: Float = 30, aussen: Float = 320
    var gehen: Float = 0.8, rennen: Float = 4, flucht: Float = 0, fliegt: Float = 0      // m/s; Fluchtabstand in m; Fluggeschwindigkeit
    var tag: Float = 1, nacht: Float = 1                                                // Anteil, der dann unterwegs ist
    var raum: Set<Boden> = [.wiese, .sonst], energie: Float = 0, auffall: Float = 1     // Naehrwert als Beute; wie weit sie zu sehen ist
    static let alle: [TierArt: Tierdaten] = [
        .feldmaus: Tierdaten(name: "Feldmaus", zahl: 56, innen: 15, aussen: 250, gehen: 0.75, rennen: 2.1, tag: 0.95, nacht: 0.6, raum: [.wiese, .sonst, .acker, .obst], energie: 0.12),
        .waldmaus: Tierdaten(name: "Waldmaus", zahl: 16, innen: 15, aussen: 220, gehen: 0.9, rennen: 2.5, tag: 0, nacht: 1, raum: [.wald, .gebuesch, .obst, .sonst], energie: 0.12),
        .kaninchen: Tierdaten(name: "Jungkaninchen", zahl: 2, gruppe: 4, innen: 40, aussen: 330, gehen: 0.7, rennen: 7, flucht: 16, tag: 0.5, nacht: 1, raum: [.wiese, .obst, .gebuesch, .sonst], energie: 0.55, auffall: 1.9),
        .hase: Tierdaten(name: "Feldhase", zahl: 4, innen: 60, aussen: 420, gehen: 0.9, rennen: 14, flucht: 14, tag: 0.5, nacht: 1, raum: [.acker, .wiese, .sonst], auffall: 2.2),
        .reh: Tierdaten(name: "Reh", zahl: 2, gruppe: 3, innen: 90, aussen: 520, gehen: 0.9, rennen: 11, flucht: 13, tag: 0.5, nacht: 1, raum: [.wiese, .acker, .wald, .sonst], auffall: 4),
        .rehbock: Tierdaten(name: "Rehbock", zahl: 1, innen: 90, aussen: 520, gehen: 0.9, rennen: 11, flucht: 13, tag: 0.6, nacht: 1, raum: [.wiese, .acker, .wald, .sonst], auffall: 4),
        .fuchs: Tierdaten(name: "Rotfuchs", zahl: 2, innen: 90, aussen: 420, gehen: 1.5, rennen: 9, flucht: 9, tag: 0.3, nacht: 1, raum: [.wiese, .acker, .wald, .obst, .sonst, .gebuesch], auffall: 3),
        .iltis: Tierdaten(name: "Iltis", zahl: 1, innen: 60, aussen: 300, gehen: 1.1, rennen: 5, flucht: 8, tag: 0, nacht: 1, raum: [.wiese, .gebuesch, .obst, .sonst], auffall: 1.8),
        .kraehe: Tierdaten(name: "Rabenkrähe", zahl: 3, gruppe: 4, innen: 50, aussen: 420, gehen: 0.45, rennen: 1, flucht: 11, fliegt: 12, nacht: 0, raum: [.acker, .wiese, .sonst], auffall: 2),
        .taube: Tierdaten(name: "Ringeltaube", zahl: 2, gruppe: 5, innen: 50, aussen: 420, gehen: 0.35, rennen: 1, flucht: 24, fliegt: 16, nacht: 0, raum: [.acker, .wiese, .obst], energie: 0.5, auffall: 1.8),
        .star: Tierdaten(name: "Star", zahl: 2, gruppe: 14, innen: 50, aussen: 380, gehen: 0.4, rennen: 1, flucht: 20, fliegt: 15, nacht: 0, raum: [.wiese, .obst], energie: 0.22, auffall: 1.3),
        .fasan: Tierdaten(name: "Fasan", zahl: 2, innen: 50, aussen: 380, gehen: 0.6, rennen: 4, flucht: 10, fliegt: 13, nacht: 0, raum: [.acker, .wiese, .gebuesch, .sonst], auffall: 2.2),
        .kroete: Tierdaten(name: "Erdkröte", zahl: 9, innen: 15, aussen: 180, gehen: 0.12, rennen: 0.3, tag: 0, nacht: 1, raum: [.wald, .wiese, .obst, .gebuesch, .sonst], energie: 0.10, auffall: 0.9),
        .ente: Tierdaten(name: "Stockente", zahl: 1, gruppe: 4, innen: 40, aussen: 600, gehen: 0.35, rennen: 1, flucht: 16, fliegt: 17, raum: [.wasser], auffall: 2),
        .reiher: Tierdaten(name: "Graureiher", zahl: 1, innen: 70, aussen: 500, gehen: 0.3, rennen: 1, flucht: 26, fliegt: 11, nacht: 0.4, raum: [.wiese, .wasser], auffall: 3),
        .rotkehlchen: Tierdaten(name: "Rotkehlchen", zahl: 5, innen: 12, aussen: 160, gehen: 0.3, rennen: 1, flucht: 9, fliegt: 8, nacht: 0, raum: [.gebuesch, .obst, .wald, .siedlung], energie: 0.10, auffall: 0.9),
        .schaf: Tierdaten(name: "Schaf", zahl: 0, gehen: 0.5, auffall: 3), .kuh: Tierdaten(name: "Kuh", zahl: 0, gehen: 0.6, auffall: 5), .pferd: Tierdaten(name: "Pferd", zahl: 0, gehen: 1.0, rennen: 8, auffall: 5),
        .bussard: Tierdaten(name: "Mäusebussard", zahl: 2, fliegt: 10.5, nacht: 0, auffall: 4), .milan: Tierdaten(name: "Rotmilan", zahl: 1, fliegt: 10, nacht: 0, auffall: 4), .turmfalke: Tierdaten(name: "Turmfalke", zahl: 1, fliegt: 9, nacht: 0, auffall: 3), .wanderfalke: Tierdaten(name: "Wanderfalke", zahl: 1, fliegt: 15, nacht: 0, auffall: 3),
        .kauz: Tierdaten(name: "Waldkauz", zahl: 1, fliegt: 7.5, tag: 0, auffall: 3), .schleiereule: Tierdaten(name: "Schleiereule", zahl: 1, fliegt: 6.5, tag: 0, auffall: 3)
    ]
    static func beute(_ jaeger: Art) -> Set<TierArt> {
        switch jaeger.id {
        case "waldkauz": return [.feldmaus, .waldmaus, .kroete, .rotkehlchen, .star]
        case "uhu": return [.feldmaus, .waldmaus, .kaninchen, .taube, .kroete, .kraehe]
        default: return [.feldmaus, .waldmaus, .kaninchen, .star]
        }
    }
}

struct Tier {
    enum Tun { case frisst, laeuft, erstarrt, flieht, imBau, gefangen, fliegt, sitzt, kreist, hasst }
    var art: TierArt, id: Int, gruppe = 0
    var x: Float = 0, n: Float = 0, y: Float = 0, blick: Float = 0, neig: Float = 0, quer: Float = 0
    var tun = Tun.frisst, zeit: Float = 0, bau: (Float, Float) = (0, 0), tempo: Float = 0, phase: Float = 0, schlag: Float = 0
    var aktiv = false, gesehen: Float = 0, blind: Float = 0, ziel = V3(0, 0, 0), weide = -1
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
    private var z = Zufall(4242), naechste = 1, zeit: Float = 0, weidePruef: Float = 0
    init(welt: Welt, weiden: [Weide]) {
        self.welt = welt; self.weiden = weiden
        var g = 1
        for a in TierArt.allCases { let d = Tierdaten.alle[a]!; for _ in 0..<d.zahl { for _ in 0..<d.gruppe { tiere.append(Tier(art: a, id: naechste, gruppe: d.gruppe > 1 ? g : 0)); naechste += 1 }; g += 1 } }
        for a in [TierArt.kuh, .pferd, .schaf] { for _ in 0..<(a == .schaf ? 14 : 12) { tiere.append(Tier(art: a, id: naechste)); naechste += 1 } }      // Vorrat, wird auf nahe Weiden verteilt
    }
    private func anteil(_ d: Tierdaten, _ licht: Float) -> Float { misch(d.nacht, d.tag, licht) }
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
        let d = Tierdaten.alle[t.art]!; t.aktiv = false; t.gesehen = 0; t.blind = 0; t.zeit = z.f(0.5, 5); t.neig = 0; t.quer = 0; t.id = naechste; naechste += 1
        if t.art.rawValue >= TierArt.bussard.rawValue {                        // Greife und Eulen in der Luft
            let w = z.f(0, 6.28), r = z.f(160, 420); t.x = um.x + sin(w) * r; t.n = -um.z + cos(w) * r; t.bau = (t.x, t.n); t.tun = .kreist; t.phase = z.f(0, 6.28); t.tempo = d.fliegt
            t.y = welt.hoehe(t.x, t.n) + (t.art == .kauz || t.art == .schleiereule ? 5 : z.f(50, 130)); t.aktiv = true; t.gruppe = 0; return
        }
        var r0 = erst ? max(d.innen, 12) : max(d.innen, d.aussen * 0.45), um2 = um, r1 = d.aussen
        if t.gruppe > 0, let g = gruppenZiel[t.gruppe], laenge(V3(g.x - um.x, 0, g.z - um.z)) < d.aussen * 1.25 { um2 = g; r0 = 0.5; r1 = t.art == .star ? 9 : t.art == .reh ? 16 : 12 }
        guard let p = platz(t.art, um2, r0, r1) else { t.zeit = z.f(2, 6); return }
        if t.gruppe > 0, r0 > 1 { gruppenZiel[t.gruppe] = V3(p.0, 0, -p.1) }
        t.x = p.0; t.n = p.1; t.y = welt.hoehe(t.x, t.n); t.blick = z.f(0, 6.28); t.tun = .frisst; t.tempo = 0; t.aktiv = true
        t.bau = t.art == .feldmaus || t.art == .waldmaus ? (t.x + z.f(-5, 5), t.n + z.f(-5, 5)) : (t.x, t.n)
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
        zeit += dt; weidePruef -= dt; if weidePruef < 0 { weidePruef = 1.5; beweiden(f.pos) }
        for i in tiere.indices { bewege(&tiere[i], dt, f, jaeger, licht, hassen && deckung < 0.6) }
    }
    private func auf(_ t: inout Tier, _ weg: V3) {                            // Schwarm fliegt auf
        let w = atan2(weg.x, -weg.z) + z.f(-0.7, 0.7), r = z.f(110, 240); var p = V3(t.x + sin(w) * r, 0, -(t.n + cos(w) * r))
        if let q = platz(t.art, p, 0, 70) { p = V3(q.0, 0, -q.1) }
        p.x = klemme(p.x, 200, Welt.breite - 200); p.z = klemme(p.z, -(Welt.tiefe - 200), -200)
        if t.gruppe > 0 { if let g = gruppenZiel[t.gruppe], laenge(V3(g.x - t.x, 0, g.z + t.n)) > 90 { p = g } else { gruppenZiel[t.gruppe] = p } }
        let s: Float = t.art == .star ? 7 : 11
        t.tun = .fliegt; t.ziel = V3(p.x + z.f(-s, s), 0, p.z + z.f(-s, s)); t.tempo = max(t.tempo, 3); t.zeit = z.f(0, 0.5); t.neig = 0.4; t.blick = atan2(t.ziel.x - t.x, -t.ziel.z - t.n) + z.f(-0.5, 0.5)
    }
    private func bewege(_ t: inout Tier, _ dt: Float, _ f: Flug, _ jaeger: Art, _ licht: Float, _ hassen: Bool) {
        if t.tun == .gefangen { return }
        let d = Tierdaten.alle[t.art]!, dx = t.x - f.pos.x, dn = t.n + f.pos.z, d2 = (dx * dx + dn * dn).squareRoot(); t.zeit -= dt
        if t.weide < 0 {
            let wach = anteil(d, licht) > Float(t.id % 97) / 97, weg = d2 > max(d.aussen, 300) * 1.35
            if !t.aktiv { if t.art == .kuh || t.art == .pferd || t.art == .schaf { return }; if t.zeit < 0 { if wach { setze(&t, f.pos, erst: zeit < 1) } else { t.zeit = 4; t.id = naechste; naechste += 1 } }; return }
            if weg || (!wach && d2 > 70) { t.aktiv = false; t.gesehen = 0; t.zeit = z.f(0.2, 2); return }
        } else if !t.aktiv { return }
        let ag = f.pos.y - t.y, ab = (d2 * d2 + ag * ag).squareRoot(), fern = (f.lage == .flug ? 1 : 0) * Float(1)
        switch t.art {
        case .feldmaus, .waldmaus, .kroete: maus(&t, dt, d, d2, ab, f, jaeger)
        case .bussard, .milan, .turmfalke, .wanderfalke, .kauz, .schleiereule: kreise(&t, dt, d, f)
        default:
            if t.tun == .hasst { hass(&t, dt, d, f, hassen); return }
            if t.tun == .fliegt { fliege(&t, dt, d, f); return }
            if hassen, t.art == .kraehe, d2 < 260, t.zeit < 2 { t.tun = .hasst; t.tempo = 5; t.neig = 0.4; t.phase = z.f(0, 6.28); return }
            // Flucht: nah und schnell anfliegende Greife scheuchen auf, hohe Kreiser nicht
            if d.flucht > 0, t.tun != .flieht, fern > 0, ab < d.flucht * (0.55 + 0.45 * min(1.4, f.v / 12 + f.leistung * 0.35)) * (0.45 + 0.55 * jaeger.leise) {
                if d.fliegt > 0 { auf(&t, norm(V3(dx, 0, -dn))) } else { t.tun = .flieht; t.zeit = z.f(3, 6); t.blick = atan2(dx, dn) + z.f(-0.6, 0.6) }
                return
            }
            switch t.tun {
            case .frisst: t.tempo += (0 - t.tempo) * min(1, dt * 4); if t.zeit < 0 { t.tun = z.f(0, 1) < 0.25 ? .erstarrt : .laeuft; t.zeit = t.tun == .laeuft ? z.f(1.5, 6) : z.f(1.5, 4); if t.tun == .laeuft { t.ziel.x = t.blick + z.f(-1.3, 1.3) } }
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
        let hoch: Float = t.art == .fasan ? 7 : t.art == .rotkehlchen ? 3 : 17 + 5 * sin(Float(t.id)), ziel = g + min(hoch, L * 0.32) + 0.1, e = winkel(atan2(dx, dn) - t.blick)
        let w = klemme(e * 1.6, -1.8, 1.8); t.blick += w * dt; t.quer += (w * 0.55 - t.quer) * min(1, dt * 5)
        t.tempo += ((L < 9 ? max(2.5, L * 0.8) : d.fliegt) - t.tempo) * min(1, dt * 1.8)
        let st = klemme((ziel - t.y) * 0.9, -4.5, 5); t.y += st * dt; t.neig += (atan2(st, max(t.tempo, 3)) - t.neig) * min(1, dt * 4)
        t.x += sin(t.blick) * t.tempo * dt; t.n += cos(t.blick) * t.tempo * dt
        let gleit = st < -1.2 && L > 12; t.schlag += ((gleit ? 0 : 1) - t.schlag) * min(1, dt * 6); t.phase += dt * takt(t.art)
        if L < 1.5 || (L < 6 && t.y < g + 0.3) { t.tun = .frisst; t.y = welt.hoehe(t.x, t.n); t.tempo = 0; t.neig = 0; t.quer = 0; t.zeit = z.f(2, 8); t.bau = (t.x, t.n) }
    }
    private func takt(_ a: TierArt) -> Float { switch a { case .star, .rotkehlchen: return 9; case .taube: return 5.5; case .kraehe: return 3.9; case .reiher: return 2.3; case .fasan, .ente: return 8; case .turmfalke: return 5.5; case .wanderfalke: return 5; case .kauz: return 3.6; case .schleiereule: return 3.8; default: return 2.6 } }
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
    func neu(_ i: Int, _ um: V3) { tiere[i].tun = .frisst; tiere[i].aktiv = false; tiere[i].gesehen = 0; tiere[i].zeit = z.f(6, 16) }
}
