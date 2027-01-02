import Foundation
#if canImport(simd)
import simd
#endif

public typealias V3 = SIMD3<Float>
@inline(__always) func laenge(_ v: V3) -> Float { (v * v).sum().squareRoot() }
@inline(__always) func norm(_ v: V3) -> V3 { let l = laenge(v); return l > 1e-6 ? v / l : V3(0, 0, 0) }
@inline(__always) func misch(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
@inline(__always) func klemme(_ x: Float, _ a: Float, _ b: Float) -> Float { min(max(x, a), b) }
@inline(__always) func weich(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = klemme((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }

/// Kleiner, reproduzierbarer Zufallsgenerator
struct Zufall: RandomNumberGenerator {
    var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
    mutating func f(_ a: Float, _ b: Float) -> Float { a + (b - a) * Float(next() >> 40) / Float(1 << 24) }
}

/// Leser fuer die gebackenen Rohdaten
struct Leser {
    let d: Data; var p = 0
    init(_ d: Data) { self.d = d }
    mutating func feld<T>(_ t: T.Type, _ n: Int) -> [T] {
        let bytes = n * MemoryLayout<T>.stride
        precondition(p + bytes <= d.count, "Datei zu kurz")
        var a = [T](unsafeUninitializedCapacity: n) { _, c in c = n }
        a.withUnsafeMutableBytes { z in d.withUnsafeBytes { q in z.copyMemory(from: UnsafeRawBufferPointer(rebasing: q[p..<(p + bytes)])) } }
        p += bytes; return a
    }
    mutating func u32() -> Int { Int(feld(UInt32.self, 1)[0]) }
}

/// Ein Platz zum Aufsitzen: Oberkante eines Astes, Pfahls, Simses oder Balkens. `kurs`: Blickrichtung quer zum Ast, falls er eine vorgibt
struct Sitz {
    enum Ort { case ast, pfahl, dach, turm, scheune, kasten, falken, nische, hoehle, boden, nest }
    var p: V3, kurs: Float? = nil, ort = Ort.ast
}

enum Boden: UInt8 { case sonst = 0, wald, wasser, obst, acker, wiese, gebuesch, siedlung, weg, haus, kahl }

/// Reales Gelaende 11 x 8 km um Brenig. x = Ost, y = Hoehe, z = -Nord (SceneKit). Ursprung: Suedwestecke.
final class Welt {
    static let breite: Float = 11000, tiefe: Float = 8000
    let nx: Int, ny: Int, h: [UInt16], lx: Int, ly: Int, land: [UInt8]
    let wind = V3(2.2, 0, -1.2)
    /// Dachflaechen, damit Voegel auf Haeusern landen koennen und nicht hindurchfliegen
    var gebaeude: Gebaeude? = nil, bauten: Bauten? = nil
    private(set) var thermik: [(x: Float, n: Float, r: Float, w: Float)] = []

    init(hoehe: Data, land l: Data) {
        var a = Leser(hoehe); nx = a.u32(); ny = a.u32(); h = a.feld(UInt16.self, nx * ny)
        var b = Leser(l); lx = b.u32(); ly = b.u32(); land = b.feld(UInt8.self, lx * ly)
        // Thermik entsteht ueber Aeckern und Ortschaften, die sich schneller aufheizen als Wald und Wiese
        var z = Zufall(77)
        while thermik.count < 90 {
            let x = z.f(300, 10700), n = z.f(300, 7700); let b = boden(x, n)
            if b == .acker || b == .siedlung || (b == .wiese && z.f(0, 1) < 0.25) { thermik.append((x, n, z.f(55, 105), z.f(1.7, 3.6))) }
        }
    }
    func hoehe(_ x: Float, _ n: Float) -> Float {
        let fx = klemme(x / 4, 0, Float(nx) - 1.001), fy = klemme(n / 4, 0, Float(ny) - 1.001)
        let i = Int(fx), j = Int(fy), u = fx - Float(i), v = fy - Float(j)
        // Genau die Dreiecke des sichtbaren Gelaendes (Diagonale von Suedwest nach Nordost), sonst steht der Vogel an Steilhaengen im Boden
        let a = Float(h[j * nx + i]) / 256, c = Float(h[(j + 1) * nx + i + 1]) / 256
        if u > v { let b = Float(h[j * nx + i + 1]) / 256; return a + u * (b - a) + v * (c - b) }
        let b = Float(h[(j + 1) * nx + i]) / 256; return a + v * (b - a) + u * (c - b)
    }
    /// Oberflaeche unter einem Vogel in Hoehe y: Dach, wenn er darueber ist, in einer offenen Scheune ihr Boden, sonst das Gelaende
    func grund(_ x: Float, _ n: Float, _ y: Float) -> Float {
        let h = hoehe(x, n); guard let d = gebaeude?.dach(x, n) else { return h }
        if let s = bauten?.scheune(x, n) { let q = s.lokal(x, n); if y < s.unterDach(q) + 0.1 { return max(h, abs(q.x) < s.L && abs(q.y) < s.B ? s.boden : h) } }
        // Tuerme, Masten und Scheunen haben mehrere Stockwerke: dort zaehlt die Flaeche unter dem Vogel
        if let g = gebaeude, g.istFein(x, n) { return max(h, g.tritt(x, n, h - 1, y + 0.35) ?? h) }
        return d < y + 1.3 ? max(h, d) : h
    }
    /// Steckt ein Punkt in einem Gebaeude? Offene Scheunen sind innen frei, nur ihre Waende halten auf
    func innen(_ x: Float, _ n: Float, _ y: Float) -> Bool {
        guard let d = gebaeude?.dach(x, n), y < d - 1.3, y > hoehe(x, n) - 1 else { return false }
        if let s = bauten?.scheune(x, n) { let q = s.lokal(x, n); if y > s.unterDach(q) { return false }; if abs(q.x) < s.L - 0.30, abs(q.y) < s.B - 0.30 { return false }; if q.x > 0, abs(q.y) < s.torB / 2 - 0.15, y < s.z0 + s.torH { return false }; if abs(q.x) > s.L + 0.1 || abs(q.y) > s.B + 0.1 { return false } }
        return true
    }
    func boden(_ x: Float, _ n: Float) -> Boden {
        let i = Int(x / 4), j = Int(n / 4)
        guard i >= 0, j >= 0, i < lx, j < ly else { return .sonst }
        return Boden(rawValue: land[j * lx + i]) ?? .sonst
    }
    /// Freie Sicht ueber das Gelaende zwischen zwei Punkten
    func sicht(_ a: V3, _ b: V3) -> Bool { for k in 1..<8 { let p = a + (b - a) * (Float(k) / 8); if hoehe(p.x, -p.z) > p.y + 0.5 { return false } }; return true }
    func normale(_ x: Float, _ n: Float) -> V3 {
        let e: Float = 10; return norm(V3(hoehe(x - e, n) - hoehe(x + e, n), 2 * e, -(hoehe(x, n - e) - hoehe(x, n + e))))
    }
    /// Vertikale Luftbewegung: Thermikschlauch mit Absinken am Rand, dazu Hangaufwind am Vorgebirge
    func aufwind(_ p: V3, tag: Float) -> Float {
        let g = hoehe(p.x, -p.z), ag = p.y - g; var w: Float = 0
        if tag > 0.05 {
            for t in thermik {
                let drift = ag * 0.18, dx = p.x - t.x - wind.x * drift, dn = -p.z - t.n + wind.z * drift
                if abs(dx) > 260 || abs(dn) > 260 { continue }
                let q = (dx * dx + dn * dn) / (t.r * t.r)
                w += t.w * tag * (1 - 0.55 * q) * exp(-q) * weich(8, 90, ag) * (1 - weich(520, 760, ag))
            }
        }
        let nrm = normale(p.x, -p.z), luv = -(wind.x * nrm.x + wind.z * nrm.z)
        return w + max(0, luv) * 2.2 * exp(-ag / 70)
    }
    static func offen(_ b: Boden) -> Bool { b == .wiese || b == .acker || b == .obst || b == .sonst || b == .gebuesch }
}

/// Scheune mit offenem Tor: Mitte, Richtung zum Tor, halbe Laenge und Breite, Hoehen, Torbreite und -hoehe, Anflugbrett des Eulenkastens
struct Scheune {
    let c: SIMD2<Float>, e: SIMD2<Float>, L, B, boden, traufe, first, torB, torH, z0: Float, kasten: V3
    func lokal(_ x: Float, _ n: Float) -> SIMD2<Float> { let d = SIMD2(x, n) - c; return SIMD2(d.x * e.x + d.y * e.y, -d.x * e.y + d.y * e.x) }
    func unterDach(_ q: SIMD2<Float>) -> Float { traufe + (first - traufe) * (1 - min(1.1, abs(q.y) / B)) - 0.08 }
    /// Punkt auf der Achse durch das Tor, `a` Meter vor (positiv) oder hinter der Torwand
    func achse(_ a: Float, _ h: Float) -> V3 { let p = c + e * (L + a); return V3(p.x, z0 + h, -p.y) }
    func drin(_ p: V3) -> Bool { let q = lokal(p.x, -p.z); return abs(q.x) < L && abs(q.y) < B && p.y < unterDach(q) + 0.1 }
}
/// Baumhoehle: Platz am unteren Rand des Lochs, Blick nach draussen, dazu der Baum, in dem sie liegt
struct Hoehle {
    let p: V3, kurs: Float, form: Int, baum: V3, dreh: Float, s: Float
    /// Alte Obstbaeume (7, 8) fuer den Steinkauz, Buchen (1, 3) mit Schwarzspechthoehlen, Kiefern und Fichten (5, 6) mit Buntspechthoehlen
    func passt(_ art: String) -> Bool { switch art { case "steinkauz": return form >= 7; case "waldkauz", "habichtskauz": return form == 1 || form == 3; case "sperlingskauz", "raufusskauz": return form < 7; default: return false } }
    /// Je Baumform: Mitte des Stamms in Lochhoehe, Halbmesser, Richtung zur freien Seite in Grad, halbe Hoehe des Lochs
    static let bau: [Int: (c: V3, r: Float, w: Float, loch: Float)] = [1: (V3(-0.043, 5.5, -0.848), 0.230, 217, 0.085), 3: (V3(0.077, 6.5, 0.382), 0.250, 45, 0.085), 5: (V3(0, 7.0, 0), 0.215, 352, 0.040), 6: (V3(-0.024, 7.0, -0.106), 0.174, 277, 0.040), 7: (V3(0.131, 1.55, 0.103), 0.205, 275, 0.060), 8: (V3(0.136, 1.30, -0.006), 0.195, 75, 0.060)]
    /// Nur wenige alte Baeume haben eine Hoehle; immer dieselben
    static func an(_ p: V3, form: Int, s: Float, dreh: Float, wurf: Float) -> Hoehle? {
        guard let b = bau[form] else { return nil }; let alt: Float = form >= 7 ? 1.15 : form >= 5 ? 1.10 : 0.92, selten: Float = form >= 7 ? 0.085 : form >= 5 ? 0.020 : 0.0045; guard s > alt, wurf < selten else { return nil }
        let w = b.w * .pi / 180, o = V3(cos(w), 0, -sin(w)), q = b.c + o * (b.r + 0.030) - V3(0, b.loch * 0.92, 0), c = cos(dreh), n = sin(dreh); func um(_ v: V3) -> V3 { V3(v.x * c + v.z * n, v.y, v.z * c - v.x * n) }
        let a = um(o); return Hoehle(p: p + um(q) * s, kurs: atan2(a.x, -a.z), form: form, baum: p, dreh: dreh, s: s)
    }
}
/// Laufweg auf einer schmalen Kante
struct Steg {
    let p: [V3], ort: Sitz.Ort
    /// Naechster Punkt: Abstand, Ort, Richtung der Kante
    func naechster(_ q: V3) -> (d: Float, p: V3, r: V3) {
        var b: (Float, V3, V3) = (1e9, q, V3(0, 0, 1)); for i in 0..<(p.count - 1) { let a = p[i], e = p[i + 1] - a, l = max(1e-6, (e * e).sum()), t = klemme(((q - a) * e).sum() / l, 0, 1), c = a + e * t, d = laenge(c - q); if d < b.0 { b = (d, c, e / l.squareRoot()) } }; return b
    }
}
extension Steg {
    /// Alle Abschnitte in Reichweite: Abstand, Ort darauf, Richtung, freie Strecke vorwaerts und rueckwaerts
    func abschnitte(_ q: V3, _ r: Float) -> [(d: Float, p: V3, r: V3, vor: Float, zurueck: Float)] {
        (0..<(p.count - 1)).compactMap { i in let a = p[i], e = p[i + 1] - a, l = laenge(e); if l < 0.01 { return nil }; let t = klemme(((q - a) * e).sum() / (l * l), 0, 1), c = a + e * t, d = laenge(c - q); return d < r ? (d, c, e / l, (1 - t) * l, t * l) : nil }
    }
}
/// Offene Schallluke am Kirchturm: Sims aussen, Sims innen, Anflugbrett des Eulenkastens dahinter
struct Luke {
    let aussen, innen, brett: V3
    var hinaus: V3 { let d = aussen - innen; return norm(V3(d.x, 0, d.z)) }
    /// Liegt ein Punkt in der Glockenstube hinter der Luke?
    func drin(_ p: V3) -> Bool { let d = p - innen, h = hinaus, t = -(d * h).sum(), q = abs(d.x * h.z - d.z * h.x); return t > -0.25 && t < laenge(brett - innen) + 1.5 && q < 4 && d.y > -1.2 && d.y < 3.5 }
}
/// Offene Scheunen und die Sitzplaetze an Bauten: Turmsimse, Schallluken, Balken, Eulenkaesten
final class Bauten {
    let scheunen: [Scheune]; private var fach: [Int: [Int]] = [:], plaetze: [Int: [Sitz]] = [:]
    /// Schmale Laufwege: Gelaender, Balken, Kanten
    private(set) var stege: [Steg] = []; private var stegFach: [Int: [Int]] = [:]
    /// Offene Schallluken, hinter denen ein Schleiereulenkasten steht
    private(set) var luken: [Luke] = []
    /// Falkenkaesten an Masten und Eulenkaesten, um sie auf der Karte zu finden
    private(set) var kaesten: [Sitz] = []
    /// Simse in den Steilwaenden der Sandgruben
    private(set) var nischen: [Sitz] = []
    /// 16-m-Felder, in denen der Vogel zwischen Waenden, Stufen und Balken laeuft
    private(set) var fein: Set<Int32> = []
    init(_ d: Data) {
        var l = Leser(d); let a = l.u32(), b = l.u32(), s = l.feld(Float.self, a * 15), p = l.feld(Float.self, b * 5)
        scheunen = (0..<a).map { i in let q = { (k: Int) in s[i * 15 + k] }; return Scheune(c: SIMD2(q(0), q(1)), e: SIMD2(q(2), q(3)), L: q(4), B: q(5), boden: q(6), traufe: q(7), first: q(8), torB: q(9), torH: q(10), z0: q(11), kasten: V3(q(12), q(14), -q(13))) }
        for (i, q) in scheunen.enumerated() { let r = q.L + q.B; for j in Int((q.c.y - r) / 64)...Int((q.c.y + r) / 64) { for k in Int((q.c.x - r) / 64)...Int((q.c.x + r) / 64) { fach[j * 1000 + k, default: []].append(i) } } }
        for i in 0..<b { let q = { (k: Int) in p[i * 5 + k] }; plaetze[Int(q(1) / 64) * 1000 + Int(q(0) / 64), default: []].append(Sitz(p: V3(q(0), q(2), -q(1)), kurs: q(3) > 8 ? nil : q(3), ort: Bauten.ort(Int(q(4))))) }
        kaesten = plaetze.values.flatMap { $0 }.filter { $0.ort == .kasten || $0.ort == .falken }
        nischen = plaetze.values.flatMap { $0 }.filter { $0.ort == .nische }.sorted { $0.p.x < $1.p.x }
        let z = l.u32(); for i in 0..<z {
            let ring = l.u32() == 1, o = Bauten.ort(l.u32()), m = l.u32(), f = l.feld(Float.self, m * 3); var k = (0..<m).map { V3(f[$0 * 3], f[$0 * 3 + 2], -f[$0 * 3 + 1]) }; if ring { k.append(k[0]) }
            stege.append(Steg(p: k, ort: o)); var da: Set<Int> = []
            for a in k.indices.dropLast() { let t = Int(laenge(k[a + 1] - k[a]) / 4) + 1; for j in 0...t { let q = k[a] + (k[a + 1] - k[a]) * (Float(j) / Float(t)); da.insert(Int(-q.z / 16) * 1000 + Int(q.x / 16)); for dx: Float in [-3, 3] { for dn: Float in [-3, 3] { fein.insert(Int32((-q.z + dn) / 16) * 1000 + Int32((q.x + dx) / 16)) } } } }
            for c in da { stegFach[c, default: []].append(i) }
            // Der Weg von der offenen Luke zum Kasten hat sieben Punkte: Sims aussen, Sims innen, Boden, ..., Anflugbrett, Kasten
            if m == 7, o == .kasten { luken.append(Luke(aussen: k[0], innen: k[1], brett: k[5])) }
        }
    }
    private static func ort(_ i: Int) -> Sitz.Ort { [3: .turm, 4: .scheune, 5: .kasten, 6: .falken, 7: .nische][i] ?? .dach }
    func stege(um p: V3, _ r: Float) -> [Steg] { var da: Set<Int> = []; for j in Int((-p.z - r) / 16)...Int((-p.z + r) / 16) { for i in Int((p.x - r) / 16)...Int((p.x + r) / 16) { for k in stegFach[j * 1000 + i] ?? [] { da.insert(k) } } }; return da.sorted().map { stege[$0] } }
    /// Die Luke, durch die es zu diesem Platz in der Glockenstube geht
    func luke(_ p: V3) -> Luke? { luken.first { $0.drin(p) } }
    func scheune(_ x: Float, _ n: Float) -> Scheune? { for i in fach[Int(n / 64) * 1000 + Int(x / 64)] ?? [] { let q = scheunen[i].lokal(x, n); if abs(q.x) < scheunen[i].L + 1, abs(q.y) < scheunen[i].B + 1 { return scheunen[i] } }; return nil }
    func naechste(_ p: V3, _ r: Float) -> Scheune? { let q = SIMD2(p.x, -p.z); return scheunen.map { s -> (Float, Scheune) in let d = s.c - q; return ((d * d).sum().squareRoot(), s) }.filter { $0.0 < r }.min { $0.0 < $1.0 }?.1 }
    func sitze(_ p: V3, _ r: Float) -> [Sitz] {
        var a: [Sitz] = []; let n = -p.z; for j in Int(max(0, n - r) / 64)...Int(max(0, n + r) / 64) { for i in Int(max(0, p.x - r) / 64)...Int(max(0, p.x + r) / 64) { for s in plaetze[j * 1000 + i] ?? [] where laenge(s.p - p) < r { a.append(s) } } }; return a
    }
}

/// Dachflaechen aus haus.bin in einem 16-m-Raster
final class Gebaeude {
    private var fach: [Int32: [Int32]] = [:], eck: [(V3, V3, V3)] = []
    /// Nur in den feinen Feldern: kleine Trittflaechen (Dreieck) und Waende (Strecke x, n mit Unter- und Oberkante)
    private var tritte: [Int32: [(V3, V3, V3)]] = [:], waende: [Int32: [(SIMD2<Float>, SIMD2<Float>, Float, Float)]] = [:]; private let fein: Set<Int32>
    init(_ roh: Data, fein f0: Set<Int32> = []) {
        fein = f0
        var l = Leser(roh); let kopf = l.feld(UInt32.self, 704)
        for c in 0..<352 {
            let nq = Int(kopf[c * 2]), nt = Int(kopf[c * 2 + 1]), z0 = l.feld(Float.self, 1)[0], b = l.feld(UInt8.self, nq * 36 + nt * 27); if nq + nt == 0 { continue }
            let ox = Float(c % 22) * 500 + 250, on = Float(c / 22) * 500 + 250
            func punkt(_ i: Int) -> V3 { func s(_ k: Int) -> Float { Float(Int16(bitPattern: UInt16(b[i + k]) | UInt16(b[i + k + 1]) << 8)) / 50 }; return V3(ox + s(0), z0 + s(4), on + s(2)) }   // x, Hoehe, Nord
            func nimm(_ p: V3, _ q: V3, _ r: V3) {
                let fl = (q.x - p.x) * (r.z - p.z) - (q.z - p.z) * (r.x - p.x)
                if !fein.isEmpty, abs(fl) < 0.6 || fein.contains(Int32(p.z / 16) * 1000 + Int32(p.x / 16)) { nimmFein(p, q, r, fl) }
                if abs(fl) < 0.6 { return }      // Wand oder Stufe
                let k = Int32(eck.count); eck.append((p, q, r)); let x0 = min(p.x, q.x, r.x), x1 = max(p.x, q.x, r.x), n0 = min(p.z, q.z, r.z), n1 = max(p.z, q.z, r.z)
                for j in Int32(n0 / 16)...Int32(n1 / 16) { for i in Int32(x0 / 16)...Int32(x1 / 16) { fach[j * 1000 + i, default: []].append(k) } }
            }
            for i in 0..<nq { let q = (0..<4).map { punkt(i * 36 + $0 * 9) }; nimm(q[0], q[1], q[2]); nimm(q[0], q[2], q[3]) }
            for i in 0..<nt { let q = (0..<3).map { punkt(nq * 36 + i * 27 + $0 * 9) }; nimm(q[0], q[1], q[2]) }
        }
    }
    var flaechen: Int { eck.count }
    private func felder(_ p: V3, _ q: V3, _ r: V3) -> [Int32] { let x0 = min(p.x, q.x, r.x), x1 = max(p.x, q.x, r.x), n0 = min(p.z, q.z, r.z), n1 = max(p.z, q.z, r.z); var a: [Int32] = []; for j in Int32(n0 / 16)...Int32(n1 / 16) { for i in Int32(x0 / 16)...Int32(x1 / 16) where fein.contains(j * 1000 + i) { a.append(j * 1000 + i) } }; return a }
    private func nimmFein(_ p: V3, _ q: V3, _ r: V3, _ fl: Float) {
        let c = simd_cross(q - p, r - p), a = laenge(c), f = felder(p, q, r); if f.isEmpty || a < 0.004 { return }
        if abs(fl) > a * 0.5 { for k in f { tritte[k, default: []].append((p, q, r)) }; return }; if abs(fl) > a * 0.2 { return }
        // Die laengste waagerechte Ausdehnung der Wand
        let e = [(p, q), (q, r), (r, p)].max { a, b in let u = a.1 - a.0, v = b.1 - b.0; return u.x * u.x + u.z * u.z < v.x * v.x + v.z * v.z }!; let u = min(p.y, q.y, r.y), o = max(p.y, q.y, r.y); for k in f { waende[k, default: []].append((SIMD2(e.0.x, e.0.z), SIMD2(e.1.x, e.1.z), u, o)) }
    }
    func istFein(_ x: Float, _ n: Float) -> Bool { fein.contains(Int32(n / 16) * 1000 + Int32(x / 16)) }
    private static func hoehe(_ t: (V3, V3, V3), _ x: Float, _ n: Float) -> Float? {
        let (a, b, c) = t, d = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z), u = ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (n - c.z)) / d, v = ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (n - c.z)) / d
        return u >= -0.01 && v >= -0.01 && u + v <= 1.01 ? u * a.y + v * b.y + (1 - u - v) * c.y : nil
    }
    /// Hoechste Trittflaeche zwischen `u` und `o`: Dach, Boden, Stufe, Sims
    func tritt(_ x: Float, _ n: Float, _ u: Float, _ o: Float) -> Float? {
        let k = Int32(n / 16) * 1000 + Int32(x / 16); var h: Float? = nil; for i in fach[k] ?? [] { if let y = Gebaeude.hoehe(eck[Int(i)], x, n), y > u, y < o { h = max(h ?? y, y) } }; for t in tritte[k] ?? [] { if let y = Gebaeude.hoehe(t, x, n), y > u, y < o { h = max(h ?? y, y) } }; return h
    }
    /// Erste Wand auf der Strecke von a nach b, als Anteil 0...1. Nur in den feinen Feldern
    func wand(_ a: V3, _ b: V3) -> Float? {
        let p = SIMD2(a.x, -a.z), d = SIMD2(b.x - a.x, a.z - b.z); var t0: Float? = nil, da: Set<Int32> = []
        for s in 0...4 { let q = p + d * (Float(s) / 4), k = Int32(q.y / 16) * 1000 + Int32(q.x / 16); if !da.insert(k).inserted { continue }
            for (u, v, lo, hi) in waende[k] ?? [] { let e = v - u, c = d.x * e.y - d.y * e.x; if abs(c) < 1e-7 { continue }; let w = u - p, t = (w.x * e.y - w.y * e.x) / c, r = (w.x * d.y - w.y * d.x) / c; if t < 0 || t > 1 || r < -0.001 || r > 1.001 { continue }; let y = a.y + (b.y - a.y) * t; if y > lo, y < hi { t0 = min(t0 ?? t, t) } } }
        return t0
    }
    func dach(_ x: Float, _ n: Float) -> Float? {
        guard let f = fach[Int32(n / 16) * 1000 + Int32(x / 16)] else { return nil }; var h: Float? = nil
        for k in f {
            let (a, b, c) = eck[Int(k)], d = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z), u = ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (n - c.z)) / d, v = ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (n - c.z)) / d
            if u >= -0.01, v >= -0.01, u + v <= 1.01 { let y = u * a.y + v * b.y + (1 - u - v) * c.y; h = max(h ?? y, y) }
        }
        return h
    }
}
