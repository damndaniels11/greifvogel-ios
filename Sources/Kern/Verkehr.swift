import Foundation
#if canImport(simd)
import simd
#endif

/// Punkt auf der Karte: Ost, Nord
typealias V2 = SIMD2<Float>
@inline(__always) func laenge(_ v: V2) -> Float { (v * v).sum().squareRoot() }
@inline(__always) func norm(_ v: V2) -> V2 { let l = laenge(v); return l > 1e-6 ? v / l : V2(0, 1) }

/// Ein Wegstueck zwischen zwei Kreuzungen. Arten: 0 Autobahn, 1 Bundes-, 2 Landes-, 3 Kreisstrasse, 4 Ortsverbindung, 5 Wohnstrasse, 6 Spielstrasse, 7 Zufahrt, 8 Feldweg, 9 Pfad, 10 Fussweg, 11 Bahn eines Treckers im Acker
struct Strasse {
    let a: Int, b: Int, art: Int, ein: Bool, tempo: Float, breite: Float, p: [V2], s: [Float]
    var L: Float { s[s.count - 1] }
    init(_ a: Int, _ b: Int, _ art: Int, _ ein: Bool, _ tempo: Float, _ breite: Float, _ p: [V2]) {
        self.a = a; self.b = b; self.art = art; self.ein = ein; self.tempo = tempo; self.breite = breite; self.p = p
        var w: [Float] = [0]; w.reserveCapacity(p.count); for i in 1..<p.count { w.append(w[i - 1] + laenge(p[i] - p[i - 1])) }; s = w
    }
    /// Ort und Richtung nach `q` Metern vom Anfang
    func ort(_ q: Float) -> (p: V2, r: V2) {
        var lo = 0, hi = s.count - 1; while hi - lo > 1 { let m = (lo + hi) / 2; if s[m] <= q { lo = m } else { hi = m } }
        let d = p[hi] - p[lo], l = max(s[hi] - s[lo], 1e-4); return (p[lo] + d * klemme((q - s[lo]) / l, 0, 1), d / l)
    }
}
/// Ein Wegstueck in Fahrtrichtung
struct Spur: Hashable { var k: Int, vor: Bool }

final class Strassennetz {
    static let z: Float = 200
    let knoten: [V2], kanten: [Strasse], ab: [[Spur]], gitter: [Int: [Int]]
    /// Spuren, auf denen man weiterkommt, ohne in einer Sackgasse zu enden: fuer Autos und fuer Trecker
    private(set) var auto: Set<Spur> = [], trecker: Set<Spur> = []
    static func fach(_ p: V2) -> Int { Int(p.y / z) * 1000 + Int(p.x / z) }
    init(_ d: Data) {
        var l = Leser(d); let nk = l.u32(), ne = l.u32(), k = l.feld(Float.self, nk * 2); knoten = (0..<nk).map { V2(k[$0 * 2], k[$0 * 2 + 1]) }; var e: [Strasse] = [], w = [[Spur]](repeating: [], count: nk), g: [Int: [Int]] = [:]; e.reserveCapacity(ne)
        for i in 0..<ne {
            let q = l.feld(UInt32.self, 5), f = l.feld(Float.self, 2), n = Int(q[4]), c = l.feld(Float.self, n * 2), t = Strasse(Int(q[0]), Int(q[1]), Int(q[2]), q[3] == 1, f[0], f[1], (0..<n).map { V2(c[$0 * 2], c[$0 * 2 + 1]) }); e.append(t)
            w[t.a].append(Spur(k: i, vor: true)); if !t.ein || t.art > 7 { w[t.b].append(Spur(k: i, vor: false)) }
            var da = Set<Int>(), x: Float = 0; while x <= t.L { da.insert(Strassennetz.fach(t.ort(x).p)); x += 60 }; da.insert(Strassennetz.fach(t.p[t.p.count - 1])); for f in da { g[f, default: []].append(i) }
        }
        kanten = e; ab = w; gitter = g; auto = gangbar { $0 <= 6 }; trecker = gangbar { $0 >= 3 && $0 <= 5 || $0 == 8 }
    }
    func ende(_ q: Spur) -> Int { q.vor ? kanten[q.k].b : kanten[q.k].a }
    func anfang(_ q: Spur) -> Int { q.vor ? kanten[q.k].a : kanten[q.k].b }
    /// Am Kartenrand fuehrt die Strasse aus dem Revier hinaus
    func ausgang(_ k: Int) -> Bool { let p = knoten[k]; return p.x < 260 || p.y < 260 || p.x > Welt.breite - 260 || p.y > Welt.tiefe - 260 }
    private func gangbar(_ erlaubt: (Int) -> Bool) -> Set<Spur> {
        var da = Set<Spur>(); for (i, e) in kanten.enumerated() where erlaubt(e.art) { da.insert(Spur(k: i, vor: true)); if !e.ein { da.insert(Spur(k: i, vor: false)) } }
        var neu = true; while neu { neu = false; for q in da { let n = ende(q); if ausgang(n) { continue }; if !ab[n].contains(where: { $0.k != q.k && da.contains($0) }) { da.remove(q); neu = true } } }; return da
    }
    func nah(_ p: V2, _ r: Float) -> Set<Int> { var a = Set<Int>(); let k = Int(r / Strassennetz.z) + 1, x = Int(p.x / Strassennetz.z), y = Int(p.y / Strassennetz.z); for j in (y - k)...(y + k) { for i in (x - k)...(x + k) where i >= 0 && j >= 0 { a.formUnion(gitter[j * 1000 + i] ?? []) } }; return a }
    /// Seite, auf der in einer Wohnstrasse geparkt wird, in Richtung der Kante gesehen: +1 rechts, -1 links, 0 gar nicht
    func parkseite(_ k: Int) -> Float { let e = kanten[k]; guard e.art == 5 || e.art == 6, e.L > 32 else { return 0 }; let r = Strassennetz.wurf(k, 3); return r < 0.18 ? 0 : r < 0.59 ? 1 : -1 }
    static func wurf(_ a: Int, _ b: Int) -> Float { var h = UInt32(truncatingIfNeeded: a &* 374761393 &+ b &* 668265263); h = (h ^ (h >> 13)) &* 1274126177; return Float((h ^ (h >> 16)) & 0xFFFF) / 65536 }
}

/// Wer unterwegs ist: Auto, Trecker mit oder ohne Anhaenger, Fussgaenger
struct Fahrt {
    enum Art { case auto, trecker, mensch }
    var art = Art.auto, aktiv = false, plan: [Spur] = [], s: Float = 0, v: Float = 0, soll: Float = 0, eile: Float = 1, id = 0
    /// Vorder- und Hinterachse, Achse des Anhaengers
    var vorn = V2(0, 0), hinten = V2(0, 0), karre = V2(0, 0), ziel = V2(0, 0), rest = V2(0, 0)
    var modell = 0, farbe = 0, kurs: Float = 0, phase: Float = 0, steht: Float = 0, takt: Float = 0, luecke: Float = 999, vorV: Float = 0, seite: Float = 1, zuZweit = false, bremst = false, gespann = false, eigen: Strasse? = nil, wartet: Float = 0
    /// Radstand
    var achse: Float { art == .auto ? (modell == 0 ? 2.547 : 2.684) : modell == 0 ? 2.506 : 2.83 }
}
struct Parkplatz { var p: V2, kurs: Float, modell: Int, farbe: Int }

/// Verkehr rund um den Vogel: Autos, Trecker und Fussgaenger auf den echten Wegen. Weiter weg gibt es sie nicht; wer hinausfaehrt, macht Platz fuer neue
final class Verkehr {
    let netz: Strassennetz, welt: Welt; private(set) var fahrten: [Fahrt] = [], parkt: [Parkplatz] = []
    private var z: Zufall, nahe: [Int] = [], mitteAlt = V2(-9999, 0), parkAlt = V2(-9999, 0), belegt: [Int: [(id: Int, von: Spur, nach: Spur, bis: Float)]] = [:], uhr: Float = 0, pause: Float = 0, lfd = 0, sollAutos: Float = 0, sollLeute: Float = 0, gewichtA: [Float] = [], gewichtM: [Float] = [], gewichtT: [Float] = []
    static let weit: Float = 1000, weitMensch: Float = 430
    /// Autos je Kilometer zur Hauptverkehrszeit
    private static let autoDichte: [Float] = [22, 9, 7, 4.2, 0.9, 0.55, 0.3, 0, 0, 0, 0]
    /// Fussgaenger je Kilometer an einem schoenen Nachmittag
    private static let leuteDichte: [Float] = [0, 0, 0, 0.5, 0.5, 1.0, 1.6, 0, 0.55, 0.45, 1.3]
    init(netz: Strassennetz, welt: Welt, saat: UInt64 = 5) { self.netz = netz; self.welt = welt; z = Zufall(saat) }

    private static func kurve(_ h: Float, _ k: [(Float, Float)]) -> Float { for i in 1..<k.count where h <= k[i].0 { let a = k[i - 1], b = k[i]; return misch(a.1, b.1, (h - a.0) / max(0.01, b.0 - a.0)) }; return k[k.count - 1].1 }
    static func autozeit(_ h: Float) -> Float { kurve(h, [(0, 0.06), (4.5, 0.04), (6, 0.35), (7.5, 1), (9, 0.75), (14, 0.7), (16.5, 1.05), (18, 0.95), (20, 0.5), (22, 0.22), (24, 0.06)]) }
    static func fusszeit(_ h: Float) -> Float { kurve(h, [(0, 0.02), (5, 0.02), (7, 0.45), (10, 0.9), (15, 1), (18.5, 1), (20.5, 0.55), (22, 0.12), (24, 0.02)]) }
    static func feldzeit(_ h: Float) -> Float { kurve(h, [(0, 0), (6.4, 0), (7.5, 1), (19.5, 1), (20.8, 0), (24, 0)]) }

    private func strasse(_ f: Fahrt, _ i: Int) -> Strasse { f.eigen ?? netz.kanten[f.plan[i].k] }
    private func vorwaerts(_ f: Fahrt, _ i: Int) -> Bool { f.eigen != nil || f.plan[i].vor }
    /// Abstand nach rechts von der Wegmitte
    /// Fahrende Autos und Trecker um einen Ort, mit Tempo
    func nahe(_ p: V3, _ r: Float) -> [(V3, Float)] { fahrten.compactMap { f in guard f.aktiv, f.art != .mensch else { return nil }; let m = (f.vorn + f.hinten) * 0.5; if abs(m.x - p.x) > r || abs(m.y + p.z) > r { return nil }; return (V3(m.x, welt.hoehe(m.x, m.y) + 0.8, -m.y), f.v) } }
    private func quer(_ f: Fahrt, _ i: Int) -> Float {
        let e = strasse(f, i), vor = vorwaerts(f, i); if e.art == 11 { return 0 }; let park = f.eigen != nil ? 0 : netz.parkseite(f.plan[i].k) * (vor ? 1 : -1)
        switch f.art {
        case .mensch: if e.art >= 8 { return f.seite * min(0.5, e.breite * 0.2) }; return (park != 0 ? -park : f.seite) * (e.breite / 2 + 0.9)
        case .trecker: return e.art == 8 ? 0 : min(1.5, e.breite / 4) - park * 0.9
        case .auto: if e.ein { return e.art == 0 ? (f.seite > 0 ? 1.9 : -1.9) : 0 }; return min(1.75, e.breite / 4) * (park != 0 ? 0.74 : 1) - park * 0.9 }
    }
    /// Ort und Richtung `ds` Meter voraus auf dem geplanten Weg
    private func punkt(_ f: Fahrt, _ ds: Float) -> (p: V2, r: V2) {
        var q = f.s + ds, i = 0; while i + 1 < f.plan.count, q > strasse(f, i).L { q -= strasse(f, i).L; i += 1 }
        let e = strasse(f, i), vor = vorwaerts(f, i); var (p, r) = e.ort(klemme(vor ? q : e.L - q, 0, e.L)); if !vor { r = -r }; let o = quer(f, i); return (p + V2(r.y, -r.x) * o, r)
    }
    private func erlaubt(_ q: Spur, _ a: Fahrt.Art) -> Bool { switch a { case .auto: return netz.auto.contains(q); case .trecker: return netz.trecker.contains(q); case .mensch: return Verkehr.leuteDichte[netz.kanten[q.k].art] > 0 } }
    /// Den Weg bis mindestens `bis` Meter voraus festlegen
    private func plane(_ f: inout Fahrt, _ bis: Float) {
        guard f.eigen == nil else { return }; var l = -f.s; for q in f.plan { l += netz.kanten[q.k].L }
        while l < bis {
            let q = f.plan[f.plan.count - 1], n = netz.ende(q); if f.art != .mensch, netz.ausgang(n) { return }; let e = netz.kanten[q.k], r0 = q.vor ? e.ort(e.L).r : -e.ort(0).r; var wahl: [(Spur, Float)] = [], summe: Float = 0
            for w in netz.ab[n] where w.k != q.k && erlaubt(w, f.art) { let t = netz.kanten[w.k], r = w.vor ? t.ort(0).r : -t.ort(t.L).r, c = (r * r0).sum(); if f.art != .mensch, c < -0.75 { continue }; var g: Float = f.art == .mensch ? 1 : 0.25 + 2 * max(0, c) * max(0, c) + (t.art == e.art ? 0.6 : 0); g *= f.art == .auto ? 0.15 + Verkehr.autoDichte[t.art] * 0.25 : f.art == .mensch ? Verkehr.leuteDichte[t.art] : t.art == 8 ? 1.5 : 0.6; wahl.append((w, g)); summe += g }
            guard !wahl.isEmpty else { if f.art == .mensch { f.plan.append(Spur(k: q.k, vor: !q.vor)); l += e.L; continue }; return }
            var x = z.f(0, summe), w = wahl[0].0; for (a, g) in wahl { w = a; x -= g; if x <= 0 { break } }; f.plan.append(w); l += netz.kanten[w.k].L; if f.plan.count > 24 { return }
        }
    }

    /// Umgebung neu sichten: Wege in Reichweite, wie viel dort los ist, parkende Autos
    private func sichte(_ m: V2, _ h: Float) {
        if laenge(m - mitteAlt) > 90 { mitteAlt = m; nahe = netz.nah(m, Verkehr.weit).sorted() }
        gewichtA = []; gewichtM = []; gewichtT = []; var a: Float = 0, b: Float = 0
        for k in nahe { let e = netz.kanten[k], p = e.ort(e.L / 2).p, d = laenge(p - m), km = e.L / 1000, frei = netz.auto.contains(Spur(k: k, vor: true)), wa = frei && d < Verkehr.weit ? km * Verkehr.autoDichte[e.art] : 0
            let wm = d < Verkehr.weitMensch ? km * Verkehr.leuteDichte[e.art] * (welt.boden(p.x, p.y) == .wald ? 0.3 : 1) : 0; gewichtA.append(wa); gewichtM.append(wm); gewichtT.append(netz.trecker.contains(Spur(k: k, vor: true)) && e.art == 8 && d < Verkehr.weit ? km * (welt.boden(p.x, p.y) == .wald ? 0.1 : 1) : 0); a += wa; b += wm }
        sollAutos = min(58, a * Verkehr.autozeit(h)); sollLeute = min(22, b * Verkehr.fusszeit(h))
        if laenge(m - parkAlt) > 50 { parkAlt = m; parkt = []; for k in nahe { stelleAb(k, m) } }
    }
    private func stelleAb(_ k: Int, _ m: V2) {
        let e = netz.kanten[k], s = netz.parkseite(k); guard s != 0 else { return }; var q: Float = 11, i = 0
        while q < e.L - 11 {
            let w = Strassennetz.wurf(k * 64 + i, 11); i += 1; defer { q += 6.3 + 1.2 * Strassennetz.wurf(k * 64 + i, 7) }; if w > 0.30 { continue }; let (p, r) = e.ort(q); if laenge(p - m) > 420 { continue }
            let r2 = e.ort(q + 2).r, r1 = e.ort(q - 2).r; if (r1 * r2).sum() < 0.985 { continue }; let o = p + V2(r.y, -r.x) * (s * (e.breite / 2 - 0.12)); if welt.gebaeude?.dach(o.x, o.y) != nil { continue }
            // Geparkt wird meist in Fahrtrichtung der eigenen Seite
            let um = (s > 0) != (Strassennetz.wurf(k * 64 + i, 5) < 0.14), t = um ? r : -r; parkt.append(Parkplatz(p: o + V2(r.y, -r.x) * (0.16 * (Strassennetz.wurf(i, k) - 0.5)), kurs: atan2(t.x, t.y) + 0.03 * (Strassennetz.wurf(k, i) - 0.5), modell: Strassennetz.wurf(k + i, 21) < 0.56 ? 0 : 1, farbe: Int(Strassennetz.wurf(k + 7 * i, 31) * 64)))
        }
    }
    private func waehle(_ g: [Float]) -> Int? { let s = g.reduce(0, +); guard s > 0 else { return nil }; var x = z.f(0, s); for (i, w) in g.enumerated() where w > 0 { x -= w; if x <= 0 { return nahe[i] } }; return nil }
    private func setze(_ art: Fahrt.Art, _ m: V2, _ nahAb: Float) {
        guard let k = waehle(art == .auto ? gewichtA : art == .mensch ? gewichtM : gewichtT) else { return }; let e = netz.kanten[k]; var q = Spur(k: k, vor: z.f(0, 1) < 0.5); if !erlaubt(q, art) { q.vor.toggle(); if !erlaubt(q, art) { return } }
        var f = Fahrt(); f.art = art; f.plan = [q]; f.s = z.f(0, e.L); f.seite = z.f(0, 1) < (e.art == 0 ? 0.68 : 0.5) ? 1 : -1; let d = laenge(punkt(f, 0).p - m); if d < nahAb || d > (art == .mensch ? Verkehr.weitMensch : Verkehr.weit) { return }
        f.eile = z.f(0.9, 1.1); f.modell = art == .auto ? (z.f(0, 1) < 0.56 ? 0 : 1) : art == .mensch ? Int(z.f(0, 3.999)) : Int(z.f(0, 1.999)); f.farbe = Int(z.f(0, 63.99)); f.zuZweit = art == .mensch && z.f(0, 1) < 0.28; f.gespann = art == .trecker && z.f(0, 1) < 0.55; if art == .mensch { f.eile = f.zuZweit ? z.f(1.05, 1.25) : z.f(1.15, 1.55) }
        plane(&f, 100); stelle(f, art == .mensch ? f.eile : min(e.tempo, art == .trecker ? 6 : 99) * 0.8)
    }
    /// Auf den Weg bringen, wenn dort Platz ist
    private func stelle(_ g: Fahrt, _ v: Float) {
        var f = g; lfd += 1; f.id = lfd; f.aktiv = true; f.v = v; f.soll = v; let (p, r) = punkt(f, 0); for o in fahrten where o.aktiv && o.art != .mensch && laenge(o.vorn - p) < (f.art == .mensch ? 4 : 16 + v) { return }
        f.ziel = f.art == .mensch ? p : (p + punkt(f, 3).p) * 0.5; f.vorn = f.ziel; f.hinten = f.vorn - r * f.achse; f.karre = f.hinten - r * 4.7; f.kurs = atan2(r.x, r.y); f.phase = z.f(0, 1); if let i = fahrten.firstIndex(where: { !$0.aktiv }) { fahrten[i] = f } else { fahrten.append(f) }
    }
    /// Feldarbeit: lange Bahnen quer ueber einen Acker, am Ende im Bogen zurueck
    private func feldarbeit(_ m: V2) {
        for _ in 0..<14 {
            let w = z.f(0, 6.283), d = z.f(90, 650), c = m + V2(sin(w), cos(w)) * d; guard c.x > 200, c.y > 200, c.x < Welt.breite - 200, c.y < Welt.tiefe - 200, welt.boden(c.x, c.y) == .acker else { continue }
            func lauf(_ p: V2, _ r: V2, _ n: Float) -> Float { var q: Float = 0; while q < n { let x = p + r * (q + 4); if welt.boden(x.x, x.y) != .acker { break }; q += 4 }; return q }
            var best: (L: Float, r: V2) = (0, V2(0, 1)); for i in 0..<12 { let a = Float(i) * .pi / 12, r = V2(sin(a), cos(a)), l = lauf(c, r, 260) + lauf(c, -r, 260); if l > best.L { best = (l, r) } }; guard best.L > 110 else { continue }
            let r = best.r, o = V2(r.y, -r.x), breit: Float = 9; var bahn: [V2] = [], hin = true, reihen = 0; var seite = -min(lauf(c, -o, 90), 72) + 8; let bis = min(lauf(c, o, 90), 72) - 8
            while seite < bis {
                let s = c + o * seite; guard welt.boden(s.x, s.y) == .acker else { seite += breit; continue }; let a = lauf(s, -r, 260) - 9, b = lauf(s, r, 260) - 9; if a + b < 40 { seite += breit; continue }
                let p0 = s - r * a, p1 = s + r * b, (u, v) = hin ? (p0, p1) : (p1, p0)
                if let l = bahn.last { // Wendebogen am Feldrand
                    let t = hin ? -r : r, h = breit / 2, x0 = ((l - s) * t).sum(), x1 = ((u - s) * t).sum(), x = max(x0, x1), mi = s - o * h + t * x; for i in 0...8 { let w = Float(i) / 8 * .pi; bahn.append(mi - o * (h * cos(w)) + t * (h * sin(w))) } }
                bahn += [u, v]; hin.toggle(); reihen += 1; seite += breit
            }
            guard reihen >= 3 else { continue }; var rein: [V2] = [bahn[0]]; for p in bahn.dropFirst() where laenge(p - rein[rein.count - 1]) > 0.3 { rein.append(p) }
            var f = Fahrt(); f.art = .trecker; f.eigen = Strasse(0, 0, 11, true, 2.6, 3, rein); f.plan = [Spur(k: 0, vor: true)]; f.s = z.f(0, f.eigen!.L * 0.5); f.modell = Int(z.f(0, 1.999)); f.eile = 1; stelle(f, 2.3); return
        }
    }

    /// `vogel`: der gespielte Vogel, falls er tief ueber dem Boden ist; Autos bremsen fuer ihn, Spaziergaenger bleiben stehen
    func schritt(_ dt: Float, mitte: V3, stunde: Float, vogel: V3? = nil, sitzt: Bool = false) {
        guard dt > 0 else { return }; let m = V2(mitte.x, -mitte.z); uhr += dt; pause -= dt; let erst = lfd == 0 || laenge(m - mitteAlt) > 900
        if pause < 0 { pause = 0.35; sichte(m, stunde); var n = [0, 0, 0, 0]; for f in fahrten where f.aktiv { n[f.art == .auto ? 0 : f.art == .mensch ? 1 : f.eigen == nil ? 2 : 3] += 1 }
            let feld = Verkehr.feldzeit(stunde); for _ in 0..<(erst ? 160 : 5) { if Float(n[0]) + 0.5 < sollAutos { let a = lfd; setze(.auto, m, erst ? 60 : 420); n[0] += lfd - a } }; for _ in 0..<(erst ? 60 : 3) { if Float(n[1]) + 0.5 < sollLeute { let a = lfd; setze(.mensch, m, erst ? 25 : 170); n[1] += lfd - a } }
            if feld > 0.5 { if n[2] < 2 { setze(.trecker, m, erst ? 120 : 420) }; if n[3] < 2 { feldarbeit(m) } }; for (k, v) in belegt { let b = v.filter { $0.bis > uhr }; belegt[k] = b.isEmpty ? nil : b }
            // Wird es ruhiger, verschwinden Ueberzaehlige ausser Sicht
            if Float(n[0]) > sollAutos + 2, let i = fahrten.indices.filter({ fahrten[$0].aktiv && fahrten[$0].art == .auto }).max(by: { laenge(fahrten[$0].vorn - m) < laenge(fahrten[$1].vorn - m) }), laenge(fahrten[i].vorn - m) > 500 { fahrten[i].aktiv = false }
            if Float(n[1]) > sollLeute + 1, let i = fahrten.indices.filter({ fahrten[$0].aktiv && fahrten[$0].art == .mensch }).max(by: { laenge(fahrten[$0].vorn - m) < laenge(fahrten[$1].vorn - m) }), laenge(fahrten[i].vorn - m) > 200 { fahrten[i].aktiv = false } }
        for i in fahrten.indices where fahrten[i].aktiv { var f = fahrten[i]; if f.art == .mensch { gehe(&f, dt, vogel, sitzt) } else { fahre(&f, i, dt, vogel) }; let d = laenge(f.vorn - m); if d > (f.art == .mensch ? Verkehr.weitMensch + 90 : Verkehr.weit + 120) { f.aktiv = false }; fahrten[i] = f }
    }
    private func fahre(_ f: inout Fahrt, _ i: Int, _ dt: Float, _ vogel: V3?) {
        f.takt -= dt; if f.takt < 0 { f.takt = 0.12 + 0.08 * z.f(0, 1); plane(&f, 110); schau(&f, i, vogel) }; f.luecke -= (f.v - f.vorV) * dt
        let ab: Float = f.art == .auto ? 1.9 : 0.9, soll = max(0.3, f.soll), lu = max(0.3, f.luecke), sicher: Float = 2.0 + f.v * 1.25 + f.v * (f.v - f.vorV) / 4.2, q = f.v / soll; var a = ab * (1 - q * q * q * q); if f.v > soll { a = -2.2 * min(1, (f.v - soll) * 0.6 + 0.15) }; if f.luecke < 150 { let w = max(0, sicher) / lu; a = min(a, ab * (1 - q * q) - ab * w * w) }; a = klemme(a, -7, ab); f.v = max(0, f.v + a * dt); f.bremst = a < -0.7 || f.v < 0.15; f.wartet = f.v < 0.2 ? f.wartet + dt : 0
        f.s += f.v * dt; while f.s > strasse(f, 0).L { if f.eigen != nil { f.s = strasse(f, 0).L; f.soll = 0; f.v = 0; if f.wartet > 20 { f.aktiv = false }; break }; if f.plan.count < 2 { f.aktiv = false; return }; f.s -= strasse(f, 0).L; f.plan.removeFirst() }
        let t = (punkt(f, 0).p + punkt(f, 3).p) * 0.5; ruecke(&f, t, dt, 2.6); let r = norm(f.vorn - f.hinten); f.hinten = f.vorn - r * f.achse; f.kurs = atan2(r.x, r.y); f.phase += f.v * dt
        if f.gespann { let h = f.hinten - r * 0.95, k = norm(h - f.karre); f.karre = h - k * 3.85 }
    }
    /// Spruenge des Zielpunkts an Kreuzungen auf die naechsten Meter verteilen
    private func ruecke(_ f: inout Fahrt, _ t: V2, _ dt: Float, _ weg: Float) {
        let d = t - f.ziel, w = f.v * dt; if laenge(d) > w * 1.6 + 0.03 { f.rest -= d - norm(d) * w }; f.ziel = t; if f.art == .mensch { let l = laenge(f.rest); if l > 0 { f.rest *= max(0, 1 - max(w, 0.001) / l) } } else { f.rest *= exp(-(w / weg + dt * 0.02)) }; f.vorn = t + f.rest
    }
    /// Vorausschau: Kurven, Vordermann, Kreuzungen, Leute und Voegel auf der Fahrbahn
    private func schau(_ f: inout Fahrt, _ i: Int, _ vogel: V3?) {
        let e = strasse(f, 0), hoechst: Float = f.art == .trecker ? (e.art == 11 ? 2.6 : e.art == 8 ? 5.6 : 8.5) : 99; var v = min(e.tempo, hoechst) * f.eile; let quert: Float = f.art == .auto ? 2.3 : 1.2
        var r0 = punkt(f, 0).r, d0: Float = 0; for d in [3, 7, 12, 18, 26, 36, 50, 70] as [Float] { let r = punkt(f, d).r, c = klemme((r * r0).sum(), -1, 1), w = acos(c); if w > 0.03 { let R = max(4, (d - d0 + 2) / w), vk = (quert * R).squareRoot(); v = min(v, (vk * vk + 2 * 1.7 * max(0, d0 - 1)).squareRoot()) }; r0 = r; d0 = d }
        if f.eigen == nil { var l = -f.s; for (k, q) in f.plan.enumerated() { let t = netz.kanten[q.k]; if k > 0 { let vt = min(t.tempo, hoechst) * f.eile; v = min(v, (vt * vt + 2 * 1.5 * max(0, l)).squareRoot()) }; l += t.L; if l > 120 { break } } }
        f.soll = v; f.luecke = 999; f.vorV = 0; let lang: Float = f.gespann ? 8.5 : 1.3
        // Wer faehrt auf meinem Weg vor mir?
        if f.eigen == nil { var l = -f.s; for q in f.plan { for (j, o) in fahrten.enumerated() where j != i && o.aktiv && o.art != .mensch && o.eigen == nil && o.plan[0] == q && (netz.kanten[q.k].art != 0 || o.seite == f.seite) { let d = l + o.s - o.achse - (o.gespann ? 7.5 : 0.9) - 0.9; if l + o.s > 0.05, d < f.luecke { f.luecke = d; f.vorV = o.v } }; l += netz.kanten[q.k].L; if l > 130 { break } } }
        _ = lang; let brems = f.v * f.v / 3.6 + 7, r = norm(f.vorn - f.hinten)
        func halte(_ d: Float) { if d < f.luecke { f.luecke = d; f.vorV = 0 } }
        for o in fahrten where o.aktiv && o.art == .mensch { let d = o.vorn - f.vorn, l = (d * r).sum(); if l > 0.5, l < brems + 6, abs(d.x * r.y - d.y * r.x) < 1.35 { halte(l - 2.2) } }
        if let b = vogel { let d = V2(b.x, -b.z) - f.vorn, l = (d * r).sum(); if l > 0.5, l < brems + 8, abs(d.x * r.y - d.y * r.x) < 1.7 { halte(l - 2.5) } }
        // Kreuzung: wer zuerst nah genug ist, hat sie fuer sich; Gegenverkehr und wer vom selben Weg kommt, stoeren nicht
        if f.eigen == nil, f.plan.count > 1 { var l = strasse(f, 0).L - f.s, k = 0; while k + 1 < f.plan.count, l < brems + 3 {
            let n = netz.ende(f.plan[k]), von = f.plan[k], nach = f.plan[k + 1]; if netz.ab[n].count > 2 { let b = belegt[n] ?? []; if !b.contains(where: { $0.id == f.id }) { if f.wartet < 14, b.contains(where: { $0.von != von && $0.nach.k != von.k && $0.bis > uhr }) { halte(l - 4.5); break } else { belegt[n, default: []].append((f.id, von, nach, uhr + 2.5 + l / max(3, f.v))) } } }
            k += 1; l += strasse(f, k).L } }
    }
    private func gehe(_ f: inout Fahrt, _ dt: Float, _ vogel: V3?, _ sitzt: Bool) {
        f.takt -= dt; if f.takt < 0 { f.takt = 0.5; plane(&f, 6); if f.steht <= 0, z.f(0, 1) < 0.006 { f.steht = z.f(5, 22) }; if let b = vogel, sitzt { let d = laenge(V2(b.x, -b.z) - f.vorn); if d < 16 { f.steht = max(f.steht, 2.5); f.takt = 0.3; let w = V2(b.x, -b.z) - f.vorn; f.kurs += drehe(f.kurs, atan2(w.x, w.y)) * 0.35 } } }
        if f.steht > 0 { f.steht -= dt; f.v = max(0, f.v - dt * 2.5); if f.v <= 0 { return } } else { f.v = min(f.eile, f.v + dt * 1.5) }
        // Wer die Strassenseite wechselt, geht erst hinueber
        f.s += f.v * dt * (laenge(f.rest) > 0.5 ? 0.25 : 1); while f.s > strasse(f, 0).L { if f.plan.count < 2 { f.aktiv = false; return }; f.s -= strasse(f, 0).L; f.plan.removeFirst() }
        let alt = f.vorn, t = punkt(f, 0).p; ruecke(&f, t, dt, 1.6); let w = f.vorn - alt, l = laenge(w); if l > 1e-5 { f.kurs += drehe(f.kurs, atan2(w.x, w.y)) * min(1, dt * 6) }; f.phase += l
    }
    private func drehe(_ a: Float, _ b: Float) -> Float { var d = b - a; while d > .pi { d -= 2 * .pi }; while d < -.pi { d += 2 * .pi }; return d }
}
