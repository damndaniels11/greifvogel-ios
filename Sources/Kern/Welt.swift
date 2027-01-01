import Foundation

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
    enum Ort { case ast, pfahl, dach, turm, scheune, kasten, boden, nest }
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
/// Offene Scheunen und die Sitzplaetze an Bauten: Turmsimse, Schallluken, Balken, Eulenkaesten
final class Bauten {
    let scheunen: [Scheune]; private var fach: [Int: [Int]] = [:], plaetze: [Int: [Sitz]] = [:]
    init(_ d: Data) {
        var l = Leser(d); let a = l.u32(), b = l.u32(), s = l.feld(Float.self, a * 15), p = l.feld(Float.self, b * 5)
        scheunen = (0..<a).map { i in let q = { (k: Int) in s[i * 15 + k] }; return Scheune(c: SIMD2(q(0), q(1)), e: SIMD2(q(2), q(3)), L: q(4), B: q(5), boden: q(6), traufe: q(7), first: q(8), torB: q(9), torH: q(10), z0: q(11), kasten: V3(q(12), q(14), -q(13))) }
        for (i, q) in scheunen.enumerated() { let r = q.L + q.B; for j in Int((q.c.y - r) / 64)...Int((q.c.y + r) / 64) { for k in Int((q.c.x - r) / 64)...Int((q.c.x + r) / 64) { fach[j * 1000 + k, default: []].append(i) } } }
        for i in 0..<b { let q = { (k: Int) in p[i * 5 + k] }; plaetze[Int(q(1) / 64) * 1000 + Int(q(0) / 64), default: []].append(Sitz(p: V3(q(0), q(2), -q(1)), kurs: q(3) > 8 ? nil : q(3), ort: [3: .turm, 4: .scheune, 5: .kasten][Int(q(4))] ?? .dach)) }
    }
    func scheune(_ x: Float, _ n: Float) -> Scheune? { for i in fach[Int(n / 64) * 1000 + Int(x / 64)] ?? [] { let q = scheunen[i].lokal(x, n); if abs(q.x) < scheunen[i].L + 1, abs(q.y) < scheunen[i].B + 1 { return scheunen[i] } }; return nil }
    func naechste(_ p: V3, _ r: Float) -> Scheune? { let q = SIMD2(p.x, -p.z); return scheunen.map { s -> (Float, Scheune) in let d = s.c - q; return ((d * d).sum().squareRoot(), s) }.filter { $0.0 < r }.min { $0.0 < $1.0 }?.1 }
    func sitze(_ p: V3, _ r: Float) -> [Sitz] {
        var a: [Sitz] = []; let n = -p.z; for j in Int(max(0, n - r) / 64)...Int(max(0, n + r) / 64) { for i in Int(max(0, p.x - r) / 64)...Int(max(0, p.x + r) / 64) { for s in plaetze[j * 1000 + i] ?? [] where laenge(s.p - p) < r { a.append(s) } } }; return a
    }
}

/// Dachflaechen aus haus.bin in einem 16-m-Raster
final class Gebaeude {
    private var fach: [Int32: [Int32]] = [:], eck: [(V3, V3, V3)] = []
    init(_ roh: Data) {
        var l = Leser(roh); let kopf = l.feld(UInt32.self, 704)
        for c in 0..<352 {
            let nq = Int(kopf[c * 2]), nt = Int(kopf[c * 2 + 1]), z0 = l.feld(Float.self, 1)[0], b = l.feld(UInt8.self, nq * 36 + nt * 27); if nq + nt == 0 { continue }
            let ox = Float(c % 22) * 500 + 250, on = Float(c / 22) * 500 + 250
            func punkt(_ i: Int) -> V3 { func s(_ k: Int) -> Float { Float(Int16(bitPattern: UInt16(b[i + k]) | UInt16(b[i + k + 1]) << 8)) / 50 }; return V3(ox + s(0), z0 + s(4), on + s(2)) }   // x, Hoehe, Nord
            func nimm(_ p: V3, _ q: V3, _ r: V3) {
                let fl = (q.x - p.x) * (r.z - p.z) - (q.z - p.z) * (r.x - p.x); if abs(fl) < 0.6 { return }      // Wand
                let k = Int32(eck.count); eck.append((p, q, r)); let x0 = min(p.x, q.x, r.x), x1 = max(p.x, q.x, r.x), n0 = min(p.z, q.z, r.z), n1 = max(p.z, q.z, r.z)
                for j in Int32(n0 / 16)...Int32(n1 / 16) { for i in Int32(x0 / 16)...Int32(x1 / 16) { fach[j * 1000 + i, default: []].append(k) } }
            }
            for i in 0..<nq { let q = (0..<4).map { punkt(i * 36 + $0 * 9) }; nimm(q[0], q[1], q[2]); nimm(q[0], q[2], q[3]) }
            for i in 0..<nt { let q = (0..<3).map { punkt(nq * 36 + i * 27 + $0 * 9) }; nimm(q[0], q[1], q[2]) }
        }
    }
    var flaechen: Int { eck.count }
    func dach(_ x: Float, _ n: Float) -> Float? {
        guard let f = fach[Int32(n / 16) * 1000 + Int32(x / 16)] else { return nil }; var h: Float? = nil
        for k in f {
            let (a, b, c) = eck[Int(k)], d = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z), u = ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (n - c.z)) / d, v = ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (n - c.z)) / d
            if u >= -0.01, v >= -0.01, u + v <= 1.01 { let y = u * a.y + v * b.y + (1 - u - v) * c.y; h = max(h ?? y, y) }
        }
        return h
    }
}
