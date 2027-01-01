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

/// Federn aus der Rupfung: Sie fliegen beim Zupfen auf, schaukeln mit dem Wind zu Boden und bleiben dort liegen
final class Federflug {
    private struct Feder { var g: Tiergestalt, p: V3, v: V3, lage: simd_quatf, kreisel: V3, sink: Float, gross: Float, ton: SIMD4<Float>, phase: Float, boden: Float, ruht = false }
    /// Was liegen bleibt: Fluegel und Gerippe grosser Beute
    struct Rest { var g: Tiergestalt, bild: (Int, Int, Float), ort: V3, lage: simd_quatf, gross: Float, ton: SIMD4<Float> }
    /// Bueschel im Schnabel: bewegt sich mit ihm, bis der Vogel es wegschleudert
    private var gehalten: [(f: Feder, weg: V3)] = []
    private var federn: [Feder] = [], satz: [String: [(g: Tiergestalt, l: Float)]] = [:], z = Zufall(909); private(set) var reste: [Rest] = []
    private static let daune: Tiergestalt = {
        // Eine Dune: wirre, weiche Strahlen um einen kurzen Kiel
        var m = Netz(); var q = Zufall(5); let f = SIMD4<Float>(0.40, 0.40, 0.41, 1); for k in 0..<72 {
            // Jeder Strahl biegt sich in drei Gliedern; aussen nur noch ein Hauch
            let w = Float(k) * 2.39996 + q.f(-0.3, 0.3), L = q.f(0.008, 0.017), kr = q.f(-1.4, 1.4), hebt = q.f(-0.2, 1.3); var p = V3(0, 0, q.f(-0.003, 0.003)), d = norm(V3(cos(w), hebt, sin(w)))
            for g in 0..<3 { let s = norm(V3(-d.z, 0.35, d.x)) * (0.00042 - 0.00012 * Float(g)), e = p + d * L / 3, t = f * (1 - 0.14 * Float(g)); m.viereck(p - s, p + s, e + s * 0.72, e - s * 0.72, V3(0, 1, 0), [], SIMD4(t.x, t.y, t.z, 1)); p = e; let c = cos(kr * 0.55), n = sin(kr * 0.55); d = norm(V3(d.x * c - d.z * n, d.y - 0.30, d.x * n + d.z * c)) }
        }
        return Tiergestalt("daune", m)
    }()
    /// Vier Federn der Beute: aus dem Bauplan der Greife und Eulen, sonst aus der Flugtextur der Art. `l` ist die Laenge
    private func schnitt(_ t: Tier, _ flug: Tiergestalt?) -> [(g: Tiergestalt, l: Float)] {
        let id = t.vogel ?? Tierdarsteller.greifart[t.art], name = id ?? "\(t.art)"; if let s = satz[name] { return s }; var r: [(g: Tiergestalt, l: Float)] = []
        if let id = id {
            let form = Vogelform.fuer(id, fein: false), g = form.g; func suche(_ art: Float, _ anteil: Float) -> Int? { let l = g.federn.indices.filter { g.federn[$0].art == art && g.federn[$0].seite > 0 }.sorted { g.federn[$0].len > g.federn[$1].len }; return l.isEmpty ? nil : l[min(l.count - 1, Int(Float(l.count) * anteil))] }
            for (k, w) in [suche(0, 0.02), suche(0, 0.16), suche(2, 0.3), suche(0, 0.55), suche(0, 0.8)].enumerated() {
                guard let f = w else { continue }; let q = g.federn[f]; var nr: [UInt32: UInt32] = [:], m = Netz()
                for e in stride(from: 0, to: g.dreiecke.count, by: 3) where Int(g.ecke[Int(g.dreiecke[e])]) == f { for d in 0..<3 { let a = g.dreiecke[e + d]; if nr[a] == nil { nr[a] = UInt32(m.p.count); let v = g.lage[Int(a)]; m.p.append(V3(v.y, v.z + 0.06 * q.len * v.x * (1 - v.x) * 4, (v.x - 0.5) * q.len)); m.n.append(V3(0, 1, 0)); m.uv.append(g.uv[Int(a)]); m.f.append(SIMD4(g.farbe[Int(a)], 1)) }; m.i.append(nr[a]!) } }
                if m.p.count > 3 { r.append((Tiergestalt("feder_\(name)_\(k)", m, tafel: form.tafel), q.len)) }
            }
        } else if let f = flug {
            // Im unteren Rand der Flugtextur liegen einzelne Federn, Kiel links
            let laenge: Float = [.taube: 0.17, .star: 0.075, .rotkehlchen: 0.055, .sperling: 0.06, .lerche: 0.078, .kraehe: 0.24, .ente: 0.17, .reiher: 0.30, .fasan: 0.19, .schwalbe: 0.09][t.art] ?? 0.1
            for (k, u) in [SIMD4<Float>(0.088, 0.908, 0.338, 0.962), SIMD4(0.378, 0.912, 0.632, 0.968), SIMD4(0.688, 0.905, 0.944, 0.964)].enumerated() {
                var m = Netz(); let n = 6, L: Float = 1, B = L * (u.w - u.y) / (u.z - u.x); for j in 0...n { let t = Float(j) / Float(n); for s: Float in [-1, 1] { m.p.append(V3(s * B * 0.5, 0.055 * t * (1 - t) * 4 + (s * s) * -0.006, (t - 0.5) * L)); m.n.append(V3(0, 1, 0)); m.uv.append(SIMD2(u.x + (u.z - u.x) * t, s < 0 ? u.y : u.w)); m.f.append(SIMD4(1, 1, 1, 1)) } }
                for j in 0..<n { let a = UInt32(j * 2); m.i += [a, a + 1, a + 3, a, a + 3, a + 2] }; r.append((Tiergestalt("feder_\(name)_\(k)", m, tafel: f.tafel), laenge))
            }
        }
        satz[name] = r; return r
    }
    /// Der Schnabel reisst ein Bueschel aus: Kleingefieder und Dunen, ab und zu eine Schwungfeder. Es steckt im Schnabel, bis `wirf` es freigibt
    func packe(_ t: Tier, _ flug: Tiergestalt?, kurs: Float, ton: SIMD4<Float>) {
        let s = schnitt(t, flug), greif = t.vogel != nil || Tierdarsteller.greifart[t.art] != nil, koerper: Float = klemme(pow(t.kg / 0.5, 0.33), 0.35, 1.5); var n = 4 + Int(z.f(0, 3.99)); if t.kg < 0.05 { n -= 1 }; gehalten = []
        for _ in 0..<n {
            // Die Kiele stecken im Schnabel, die Fahnen stehen nach vorn und zu den Seiten ab
            let was = z.f(0, 1), ab = simd_quatf(angle: z.f(-1.0, 1.0), axis: [0, 1, 0]) * simd_quatf(angle: z.f(-0.7, 0.35), axis: [1, 0, 0]) * simd_quatf(angle: z.f(-1.2, 1.2), axis: [0, 0, 1])
            if was < 0.45 || s.isEmpty { let g = z.f(0.7, 1.3) * koerper; gehalten.append((Feder(g: Federflug.daune, p: V3(0, 0, 0), v: V3(0, 0, 0), lage: ab, kreisel: V3(z.f(-3, 3), z.f(-3, 3), z.f(-3, 3)), sink: z.f(0.22, 0.36), gross: g, ton: SIMD4(1, 1, 1, 0), phase: z.f(0, 6), boden: 0), V3(z.f(-0.010, 0.010), z.f(-0.008, 0.004), -0.008) * koerper)) }
            else {
                let gr = was > 0.84, f = gr ? s[Int(z.f(0, Float(min(3, s.count)) - 0.01))] : s[s.count - 1 - Int(z.f(0, Float(min(2, s.count)) - 0.01))], klein: Float = greif ? 1 : f.l * z.f(0.24, 0.42), mass: Float = gr ? (greif ? 1 : f.l * z.f(0.8, 1.05)) : klein, lang: Float = greif ? f.l : mass
                gehalten.append((Feder(g: f.g, p: V3(0, 0, 0), v: V3(0, 0, 0), lage: ab, kreisel: V3(z.f(-5, 5), z.f(-4, 4), z.f(-5, 5)), sink: gr ? z.f(0.65, 1.0) : z.f(0.35, 0.6), gross: mass, ton: ton, phase: z.f(0, 6), boden: 0), ab.act(V3(0, 0, -lang * 0.42))))
            }
        }
    }
    /// Haelt das Bueschel am Schnabel
    func halte(_ ort: V3, kurs: Float) { let q = simd_quatf(angle: -kurs, axis: [0, 1, 0]); for i in gehalten.indices { gehalten[i].f.p = ort + q.act(gehalten[i].weg); halteLage = q } }
    private var halteLage = simd_quatf(angle: 0, axis: [0, 1, 0])
    /// Kopfschuetteln: das Bueschel loest sich und treibt zur Seite davon
    func wirf(kurs: Float, seite: Float, welt: Welt) {
        for (f0, _) in gehalten { var f = f0; f.lage = halteLage * f.lage; let w = kurs + seite * z.f(0.7, 1.7) + z.f(-0.3, 0.3), v = z.f(0.35, 1.0); f.v = V3(sin(w) * v, z.f(-0.05, 0.35), -cos(w) * v); f.boden = welt.grund(f.p.x, -f.p.z, f.p.y); federn.append(f) }; gehalten = []
        if federn.count > 900 { federn.removeFirst(federn.count - 900) }
    }
    func leereSchnabel() { gehalten = [] }
    func lasse(_ r: Rest) { reste.append(r); if reste.count > 14 { reste.removeFirst() } }
    func schritt(_ dt: Float, wind: V3, welt: Welt) {
        guard dt > 0 else { return }
        for i in federn.indices where !federn[i].ruht {
            var f = federn[i]; f.phase += dt * 3.1; let h = max(0, f.p.y - f.boden), luft = wind * (0.18 + 0.5 * weich(0.2, 5, h)) + V3(sin(f.phase) * 0.35, 0, cos(f.phase * 0.8 + 1) * 0.35); let ziel = V3(luft.x, -f.sink * (1 + 0.35 * sin(f.phase * 1.7)), luft.z); f.v += (ziel - f.v) * min(1, dt * 3.4); f.p += f.v * dt
            let w = laenge(f.kreisel); if w > 0.01 { f.lage = simd_quatf(angle: w * dt, axis: f.kreisel / w) * f.lage; let n = 1 / (f.lage.real * f.lage.real + (f.lage.imag * f.lage.imag).sum()).squareRoot(); f.lage = simd_quatf(ix: f.lage.imag.x * n, iy: f.lage.imag.y * n, iz: f.lage.imag.z * n, r: f.lage.real * n) }
            if h < 0.6 || Int(f.phase * 8) % 4 == 0 { f.boden = welt.grund(f.p.x, -f.p.z, f.p.y + 0.3) }
            if f.p.y < f.boden + 0.02 { f.p.y = f.boden + z.f(0.012, 0.05); let v = f.lage.act(V3(0, 0, 1)), dreh = atan2(v.x, v.z); f.lage = simd_quatf(angle: dreh, axis: [0, 1, 0]) * simd_quatf(angle: z.f(-0.16, 0.16), axis: [1, 0, 0]) * simd_quatf(angle: z.f(-0.2, 0.2) + (z.f(0, 1) < 0.3 ? .pi : 0), axis: [0, 0, 1]); f.ruht = true }
            federn[i] = f
        }
    }
    /// Alles, was in der Naehe zu sehen ist
    func zeige(_ auge: V3, _ leg: (Tiergestalt, V3, simd_quatf, Float, (Int, Int, Float), SIMD4<Float>) -> Void) {
        for (f, _) in gehalten where laenge(f.p - auge) < 40 { leg(f.g, f.p, halteLage * f.lage, f.gross, (0, 0, 0), f.ton) }
        for f in federn where laenge(f.p - auge) < 70 { leg(f.g, f.p, f.lage, f.gross, (0, 0, 0), f.ton) }; for r in reste where laenge(r.ort - auge) < 250 { leg(r.g, r.ort, r.lage, r.gross, r.bild, r.ton) }
    }
}
