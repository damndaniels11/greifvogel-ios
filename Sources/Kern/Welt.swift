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

enum Boden: UInt8 { case sonst = 0, wald, wasser, obst, acker, wiese, gebuesch, siedlung, weg, haus }

/// Reales Gelaende 11 x 8 km um Brenig. x = Ost, y = Hoehe, z = -Nord (SceneKit). Ursprung: Suedwestecke.
final class Welt {
    static let breite: Float = 11000, tiefe: Float = 8000
    let nx: Int, ny: Int, h: [UInt16], lx: Int, ly: Int, land: [UInt8]
    let wind = V3(2.2, 0, -1.2)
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
        let fx = klemme(x / 10, 0, Float(nx) - 1.001), fy = klemme(n / 10, 0, Float(ny) - 1.001)
        let i = Int(fx), j = Int(fy), u = fx - Float(i), v = fy - Float(j)
        func q(_ i: Int, _ j: Int) -> Float { Float(h[j * nx + i]) / 256 }
        return misch(misch(q(i, j), q(i + 1, j), u), misch(q(i, j + 1), q(i + 1, j + 1), u), v)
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
