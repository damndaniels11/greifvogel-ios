import Foundation
import simd

/// Erlegte Beute ist schlaff: Aus der lebenden Gestalt werden elf weitere Koerperlagen gerechnet, zehn haengend (sie pendeln im Fahrtwind) und eine liegend.
/// Modellraum: x rechts, y oben, z hinten. Haengend ist der Ursprung der Griff der Faenge am Ruecken, liegend der Boden darunter
enum Schlaff {
    static let bilder = 10
    /// Gekruemmte Linie: `w` gibt die Neigung an jeder Stelle, das Ergebnis Ort und Neigung nach der Strecke d
    private struct Linie {
        let s: [Float], y: [Float], a: [Float], L: Float
        init(_ laenge: Float, _ w: (Float) -> Float) {
            let n = 32, d = laenge / Float(n); var x: Float = 0, h: Float = 0, ss: [Float] = [0], ys: [Float] = [0], aa: [Float] = [w(0)]
            for i in 0..<n { let m = w((Float(i) + 0.5) * d); x += cos(m) * d; h += sin(m) * d; ss.append(x); ys.append(h); aa.append(w(Float(i + 1) * d)) }; s = ss; y = ys; a = aa; L = laenge
        }
        /// Strecke, Hoehe, Neigung
        func an(_ d: Float) -> SIMD3<Float> {
            let n = s.count - 1, t = max(0, d / L * Float(n)), i = min(n - 1, Int(t)), f = t - Float(i); let p = SIMD3(s[i], y[i], a[i]), q = SIMD3(s[i + 1], y[i + 1], a[i + 1]); return p + (q - p) * f
        }
    }
    private static func grenzen(_ p: [V3]) -> (V3, V3) { var lo = V3(repeating: 1e9), hi = V3(repeating: -1e9); for q in p { lo = pointwiseMin(lo, q); hi = pointwiseMax(hi, q) }; return (lo, hi) }

    /// Voegel, aus der Fluggestalt mit offenen Fluegeln: Fluegel klappen aus der Schulter nach unten, Hals und Kopf baumeln, der Schwanz sinkt
    static func vogel(_ p: [V3]) -> [[V3]] {
        let (lo, hi) = grenzen(p), hs = max(hi.x, -lo.x), a0 = hs * 0.11, vorn = -lo.z, oben = p.filter { abs($0.x) < a0 && abs($0.z) < vorn * 0.35 }.map { $0.y }.max() ?? hi.y, flug = hs - a0
        var sum: Float = 0, k: Float = 0; for q in p where abs(q.x) > a0 && abs(q.x) < a0 * 1.9 { sum += q.y; k += 1 }; let schulter = k > 0 ? sum / k : oben * 0.5, hals = vorn * 0.34, halsL = vorn - hals, hinten = -hi.z * 0.30
        var r: [[V3]] = []
        for b in 0...bilder {
            let liegt = b == bilder, t = liegt ? 0.6 : Float(b) / Float(bilder) * 6.2832
            // Links und rechts faellt der Fluegel verschieden weit auf
            let fl: [Linie] = [Float(0), 1].map { i in let ruhe: Float = i == 0 ? -1.34 : -1.18, zeit = t + i * 0.8; return Linie(flug, { d in
                let u = d / flug; if liegt { return (i == 0 ? 0.55 : 0.75) * weich(0, 0.10, u) * weich(0.42, 0.20, u) }
                return ruhe * weich(0, 0.16, u) + (0.10 + 0.16 * u) * sin(zeit - 2.2 * u) }) }
            let falte: [Float] = liegt ? [0.80, 0.58] : [0.84, 0.66], nacken = Linie(halsL, { d in (liegt ? 0.25 : -1.75 + 0.14 * sin(t * 1 + 1)) * weich(0, halsL * 0.42, d) })
            let fwd = nacken, seitlich = liegt ? Float(0.55) : 0.16 + 0.10 * sin(t + 0.5)
            r.append(p.map { q in
                let s = -q.z, x = abs(q.x), sg: Float = q.x < 0 ? -1 : 1, i = q.x < 0 ? 0 : 1; var o = q
                if x > a0 {
                    let d0 = x - a0, u = d0 / flug, c = fl[i].an(d0 * falte[i]), dy = (q.y - schulter) * misch(1, 0.7, weich(0, 0.2, u)), fegen = (liegt ? 0.26 : 0.15) * hs * u * u, arm = 0.06 * hs * sin(min(1, u * 1.15) * .pi), tiefe = misch(1, liegt ? 0.9 : 0.72, weich(0, 0.25, u))
                    o = V3(sg * (a0 + c.x - sin(c.z) * dy), schulter + c.y + cos(c.z) * dy, -((s - 0.02 * hs) * tiefe + 0.02 * hs + arm - fegen))
                }
                let mitte = weich(a0 * 1.5, a0 * 0.8, x)
                if s > hals, mitte > 0 {
                    let d = s - hals, c = fwd.an(d), h = q.y - oben * 0.35, n = V3(o.x + seitlich * d * weich(0, halsL * 0.6, d), oben * 0.35 + c.y + cos(c.z) * h, -(hals + c.x - sin(c.z) * h)); o += (n - o) * mitte
                } else if s < hinten, mitte > 0 {
                    let d = hinten - s, w: Float = liegt ? 0.10 : -0.50 + 0.10 * sin(t - 1.2); o.y += sin(w) * d * mitte; o.z -= (1 - cos(w)) * d * mitte
                }
                // Gegriffen wird am Ruecken; liegend zeigt der Bauch nach oben
                return liegt ? V3(-o.x, oben - o.y, o.z) : V3(o.x, o.y - oben + 0.10 * a0, o.z + vorn * 0.06)
            })
        }
        // Liegend: nichts unter dem Boden
        let tief = r[bilder].map { $0.y }.sorted()[max(0, p.count / 100)]; r[bilder] = r[bilder].map { V3($0.x, max($0.y - tief, 0.002), $0.z) }; return r
    }

    /// Saeugetiere, Kroeten, Maeuse: der Rumpf haengt ueber den Fang, vorn und hinten sinkt er ab, die Beine baumeln senkrecht. `griff`: Stelle an der Laenge (0 Schwanz, 1 Nase)
    static func saeuger(_ p: [V3], griff: Float = 0.60, vorn: Float = 1.05, hinten: Float = 0.90) -> [[V3]] {
        let (lo, hi) = grenzen(p), L = hi.z - lo.z, g = -hi.z + L * griff, nah = p.filter { abs(-$0.z - g) < L * 0.06 }, oben = nah.map { $0.y }.max() ?? hi.y, bauch = lo.y + (oben - lo.y) * 0.34, kern = (oben + bauch) * 0.5, v = -lo.z - g, h = g + hi.z
        var r: [[V3]] = []
        for b in 0...bilder {
            let liegt = b == bilder, t = Float(b) / Float(bilder) * 6.2832, wv = liegt ? 0.22 : vorn + 0.10 * sin(t), wh = liegt ? 0.34 : hinten + 0.13 * sin(t - 0.9), a = Linie(v, { d in -wv * weich(0, v * 0.75, d) }), c = Linie(h, { d in -wh * weich(0, h * 0.75, d) })
            let q: [V3] = p.map { q in
                let s = -q.z, d = s - g, x = d > 0 ? a.an(d) : c.an(-d), sg: Float = d > 0 ? 1 : -1, w = x.z * sg, ort = SIMD2(g + sg * x.x, kern + x.y); func neben(_ n: Float, _ w: Float) -> SIMD2<Float> { SIMD2(-sin(w), cos(w)) * n }
                let y = q.y - kern; var o = ort
                if q.y >= bauch { o += neben(y, w) } else { let bein = bauch - q.y, los = weich(0, (oben - bauch) * 0.5, bein) * (liegt ? 0.3 : 0.9); o += neben(bauch - kern, w) - neben(bein, w * (1 - los)) }
                return V3(q.x + (liegt ? 0 : 0.05 * abs(d) * sin(t + 0.6)), o.y, -o.x)
            }
            if liegt { let e = q.map { V3($0.y - kern, -$0.x, $0.z + g) }, tief = e.map { $0.y }.sorted()[max(0, p.count / 100)]; r.append(e.map { V3($0.x, max($0.y - tief, 0.001), $0.z) }) } else { r.append(q.map { V3($0.x, $0.y - oben + (oben - bauch) * 0.06, $0.z + g) }) }
        }
        return r
    }
    /// Welche Tiergestalt wie erschlafft. Igel rollen sich ein, Fische bleiben steif
    static func lagen(_ name: String, _ bilder: (Int) -> [V3]) -> [[V3]]? {
        switch name {
        case "kraehe_flug", "taube_flug", "star_flug", "fasan_flug", "ente_flug", "reiher_flug", "rotkehlchen_flug", "schwalbe_flug": return vogel(bilder(-1))
        case "kaninchen", "hase": return saeuger(bilder(1), griff: 0.62)
        case "iltis", "fuchs": return saeuger(bilder(1), griff: 0.60, vorn: 0.9)
        case "ratte": return saeuger(bilder(1), griff: 0.72, vorn: 1.0, hinten: 1.35)
        case "hoernchen": return saeuger(bilder(1), griff: 0.62, vorn: 0.8, hinten: 1.0)
        case "maus": return saeuger(bilder(0), griff: 0.66, vorn: 0.75, hinten: 1.25)
        case "kroete": return saeuger(bilder(1), griff: 0.5, vorn: 0.45, hinten: 0.6)
        default: return nil
        }
    }
    /// Wie dick ein erlegtes Tier unter den Fuessen liegt, in Metern
    static func dicke(_ kg: Float) -> Float { 0.088 * pow(max(0.005, kg), 1 / 3) }
}

/// Das Gewicht an den Faengen schwingt: gegen den Fahrtwind nach hinten, in Kurven nach aussen, beim Abbremsen nach vorn
struct Pendel {
    private(set) var nick: Float = 0, roll: Float = 0, phase: Float = 0; private var vn: Float = 0, vr: Float = 0, ort: V3? = nil, tempo = V3(0, 0, 0), zug = V3(0, 0, 0)
    mutating func schritt(_ p: V3, kurs: Float, haengt: Bool, _ dt: Float) {
        guard dt > 0.0005 else { return }; guard let o = ort, laenge(p - o) < 4 else { ort = p; tempo = V3(0, 0, 0); zug = tempo; return }
        let v = (p - o) / dt, a = (v - tempo) / dt; tempo += (v - tempo) * min(1, dt * 14); ort = p; zug += (V3(klemme(a.x, -25, 25), klemme(a.y, -25, 25), klemme(a.z, -25, 25)) - zug) * min(1, dt * 7)
        let vor = V3(sin(kurs), 0, -cos(kurs)), seit = V3(cos(kurs), 0, sin(kurs)), eil = laenge(tempo), zielN: Float = haengt ? klemme(-0.0019 * eil * eil - (zug * vor).sum() * 0.035, -0.85, 0.6) : 0, zielR: Float = haengt ? klemme((zug * seit).sum() * 0.05, -0.7, 0.7) : 0
        let n = max(1, Int((dt * 90).rounded(.up))), d = dt / Float(n); for _ in 0..<n { vn += (-72 * (nick - zielN) - 5.5 * vn) * d; nick += vn * d; vr += (-72 * (roll - zielR) - 5.5 * vr) * d; roll += vr * d }
        nick = klemme(nick, -1.1, 0.9); roll = klemme(roll, -0.9, 0.9); phase += dt * min(2.6, 0.20 * eil) * (haengt ? 1 : 0)
    }
}
