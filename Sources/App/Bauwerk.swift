import Metal
import simd

/// Nester, Nistmaterial, Wespen und Waben: aus einzelnen Aesten, Halmen und Zellen gebaut
enum Bauwerk {
    private static var fertig: [String: Tiergestalt] = [:]
    private static let nullen: [SIMD2<Float>] = Array(repeating: SIMD2(0, 0), count: 4)
    private static let rinde = Grafik.bild("rinde")
    private static func merke(_ n: String, _ tafel: MTLTexture? = nil, _ b: () -> Netz) -> Tiergestalt { if let g = fertig[n] { return g }; let g = Tiergestalt(n, b(), tafel: tafel); fertig[n] = g; return g }
    private static func farbe(_ r: Float, _ g: Float, _ b: Float, _ k: Float = 1) -> SIMD4<Float> { SIMD4(r * k, g * k, b * k, 1) }

    /// Gebogener, sich verjuengender Zweig von `a` in Richtung `d`
    private static func zweig(_ m: inout Netz, _ a: V3, _ d: V3, _ lang: Float, _ dick: Float, _ f: SIMD4<Float>, _ z: inout Zufall, seiten: Int = 2, kanten: Int = 5, glieder: Int = 3) {
        let q = abs(d.y) > 0.9 ? V3(1, 0, 0) : V3(0, 1, 0), s = norm(simd_cross(d, q)), o = simd_cross(s, d), krumm = V3(z.f(-1, 1), z.f(-0.5, 0.5), z.f(-1, 1)) * lang * 0.10, e0 = UInt32(m.p.count), u0 = z.f(0, 1)
        func ort(_ t: Float) -> V3 { a + d * (lang * t) + krumm * (4 * t * (1 - t)) }
        for i in 0...glieder { let t = Float(i) / Float(glieder), r = dick * (1 - 0.62 * t), c = ort(t), hell = 0.80 + 0.4 * z.f(0, 1); for k in 0..<kanten { let w = Float(k) / Float(kanten) * 6.2832, n = s * cos(w) + o * sin(w); m.p.append(c + n * r); m.n.append(n); m.uv.append(SIMD2(u0 + Float(k) / Float(kanten) * 0.25, t * lang * 1.6)); m.f.append(f * SIMD4(hell, hell, hell, 1)) } }
        let K = UInt32(kanten); for i in 0..<UInt32(glieder) { for k in 0..<K { let p = e0 + i * K + k, r = e0 + i * K + (k + 1) % K; m.i += [p, r, r + K, p, r + K, p + K] } }
        for _ in 0..<seiten { let t = z.f(0.25, 0.9), w = z.f(0, 6.283), h = norm(d * z.f(0.6, 1.2) + (s * cos(w) + o * sin(w)) * 0.8); zweig(&m, ort(t), h, lang * z.f(0.14, 0.34), dick * 0.5, f, &z, seiten: 0, kanten: 3, glieder: 2) }
    }
    private static func blatt(_ m: inout Netz, _ p: V3, _ d: V3, _ lang: Float, _ f: SIMD4<Float>, _ z: inout Zufall) {
        let s = norm(simd_cross(d, V3(z.f(-0.4, 0.4), 1, z.f(-0.4, 0.4)))) * lang * 0.33, n = norm(simd_cross(s, d)), m1 = p + d * lang * 0.45; let k = UInt32(m.p.count)
        let hub: V3 = n * (lang * 0.05), q0: V3 = m1 + s + hub, q1: V3 = p + d * lang, q2: V3 = m1 - s + hub, ecken: [V3] = [p, q0, q1, q2], hell: [Float] = [0.8, 1, 1.15, 1]
        for e in 0..<4 { m.p.append(ecken[e]); m.n.append(n); m.uv.append(SIMD2(0, 0)); m.f.append(f * SIMD4(hell[e], hell[e], hell[e], 1)) }; m.i += [k, k + 1, k + 2, k, k + 2, k + 3]
    }
    private static func halme(_ m: inout Netz, _ zahl: Int, _ z: inout Zufall, _ ort: (Int, inout Zufall) -> (V3, V3, Float)) {
        for i in 0..<zahl { let (p, d, l) = ort(i, &z), g = z.f(0.7, 1.2), f = z.f(0, 1) < 0.25 ? farbe(0.20, 0.25, 0.08, g) : farbe(0.44, 0.35, 0.17, g); zweig(&m, p, d, l, 0.0022, f, &z, seiten: 0, kanten: 3, glieder: 3) }
    }
    private static func lappen(_ m: inout Netz, _ p: V3, _ g: Float, _ f: SIMD4<Float>, _ z: inout Zufall) {
        let w = z.f(0, 6.283), c = cos(w), s = sin(w), n = 5; var h: [V3] = []; for i in 0..<n { for j in 0..<n { let x = (Float(i) / 4 - 0.5) * g, y = (Float(j) / 4 - 0.5) * g * 0.7; let a: Float = x * c - y * s, b: Float = x * s + y * c; h.append(p + V3(a, z.f(0, 0.22) * g, b)) } }
        for i in 0..<(n - 1) { for j in 0..<(n - 1) { let a = h[i * n + j], b = h[i * n + j + 1], e = h[(i + 1) * n + j + 1], d = h[(i + 1) * n + j]; var nn = norm(simd_cross(b - a, d - a)); if nn.y < 0 { nn = -nn }; m.viereck(a, b, e, d, nn, nullen, f) } }
    }

    // MARK: Nest
    /// Nest mit `teile` verbauten Teilen. Der Vogel steht in der Mulde bei y = 0
    static func nest(_ art: String, _ plan: Bauplan, _ teile: Int, boden: Bool) -> [Tiergestalt] {
        guard teile > 0 else { return [] }; let R = plan.radius, tief = boden ? R * 0.10 : R * 0.62; var n = 0, holz = Netz(), weich = Netz(), z = Zufall(UInt64(art.count * 31 + 7)), zHolz = 0; let aeste = plan.stoffe.filter { $0.art == .ast || $0.art == .halm }.reduce(0) { $0 + $1.zahl }
        for s in plan.stoffe { for _ in 0..<s.zahl { guard n < teile else { break }; n += 1
            switch s.art {
            case .ast, .halm:
                let u0 = Float(zHolz) / Float(aeste), u1 = Float(zHolz + 1) / Float(aeste); zHolz += 1; let menge = s.art == .halm ? (boden ? 46 : 26) : R < 0.25 ? 20 : 22
                for _ in 0..<menge {
                    // Von unten nach oben: erst der Sockel, dann der Kranz um die Mulde
                    let t: Float = z.f(u0, u1), oben = t > 0.45, r: Float = oben ? R * z.f(0.62, 1.0) : R * z.f(0.10, 0.92), w: Float = z.f(0, 6.283); var y: Float = -tief + (tief + R * 0.24) * t; if !oben { y -= 0.01 }; if boden { y += 0.01 }
                    let quer: Float = w + 1.571 + z.f(-0.6, 0.6), d: V3 = norm(V3(cos(quer), z.f(-0.16, 0.16), sin(quer))), l: Float = R * (s.art == .halm ? z.f(0.9, 1.5) : z.f(0.9, 2.0)), m0 = V3(cos(w) * r, y, sin(w) * r), p: V3 = m0 - d * (l * 0.5)
                    if s.art == .halm { halme(&weich, 1, &z) { _, _ in (p, d, l) } } else { let g = z.f(0.65, 1.15); let dick: Float = 0.0052 * plan.dick * z.f(0.7, 1.5) * (R < 0.25 ? 0.7 : 1); zweig(&holz, p, d, l, dick, farbe(0.62, 0.52, 0.42, g), &z, seiten: 1, kanten: 4, glieder: 3) }
                }
            case .gruen: for _ in 0..<9 { let w = z.f(0, 6.283), r = R * z.f(0.05, 0.72), y: Float = 0.005 + 0.10 * r + z.f(0, 0.02), p = V3(cos(w) * r, y, sin(w) * r), d = norm(V3(z.f(-1, 1), z.f(-0.05, 0.3), z.f(-1, 1))); for _ in 0..<4 { let richt = V3(z.f(-0.8, 0.8), 0.1, z.f(-0.8, 0.8)); blatt(&weich, p, norm(d + richt), z.f(0.045, 0.075), farbe(0.10, 0.22, 0.045, z.f(0.7, 1.35)), &z) } }
            default: for _ in 0..<2 { let w = z.f(0, 6.283), r = R * z.f(0.1, 0.8); lappen(&weich, V3(cos(w) * r, 0.01 + 0.12 * r, sin(w) * r), z.f(0.09, 0.17), lumpen(z.f(0, 1)), &z) }
            } } }
        var a: [Tiergestalt] = []; if !holz.p.isEmpty { a.append(merke("nesth_\(art)_\(teile)", rinde) { holz }) }; if !weich.p.isEmpty { a.append(merke("nestw_\(art)_\(teile)") { weich }) }; return a
    }
    private static func lumpen(_ u: Float) -> SIMD4<Float> { u < 0.4 ? farbe(0.66, 0.66, 0.62) : u < 0.6 ? farbe(0.10, 0.16, 0.34) : u < 0.78 ? farbe(0.45, 0.36, 0.24) : u < 0.9 ? farbe(0.42, 0.07, 0.05) : farbe(0.10, 0.28, 0.16) }
    /// Verwittertes Kraehennest vom Vorjahr
    static let altnest: [Tiergestalt] = nest("alt", Bauplan(stoffe: [(.ast, 8), (.halm, 1)], radius: 0.24, dick: 0.8), 9, boden: false)
    /// Weiche Auskleidung der fertigen Nestmulde aus feinen Halmen, Wurzeln und Rindenbast; Halbmesser 1
    static let polster: Tiergestalt = merke("polster") {
        var m = Netz(), z = Zufall(77); let n = 24, e = UInt32(0); for i in 0..<6 { for j in 0..<n { let t: Float = Float(i) / 5, w: Float = Float(j) / Float(n) * 6.2832, y: Float = -0.05 + 0.13 * t * t; m.p.append(V3(cos(w) * t, y, sin(w) * t)); m.n.append(norm(V3(-cos(w) * t * 0.5, 1, -sin(w) * t * 0.5))); m.uv.append(SIMD2(0, 0)); m.f.append(farbe(0.20, 0.155, 0.095, z.f(0.7, 1.2))) } }
        for i in 0..<5 { for j in 0..<n { let a = e + UInt32(i * n + j), b = e + UInt32(i * n + (j + 1) % n), c = UInt32(n); m.i += [a, b, b + c, a, b + c, a + c] } }
        for _ in 0..<420 { let r = z.f(0, 1).squareRoot() * 0.96, w = z.f(0, 6.2832), q = w + 1.57 + z.f(-0.8, 0.8), d = norm(V3(cos(q), z.f(-0.06, 0.10), sin(q))), g = z.f(0.65, 1.25), l = z.f(0.25, 0.7), p = V3(cos(w) * r, -0.04 + 0.13 * r * r + z.f(0, 0.03), sin(w) * r) - d * (l * 0.5); zweig(&m, p, d, l, 0.0085, z.f(0, 1) < 0.3 ? farbe(0.20, 0.13, 0.075, g) : farbe(0.42, 0.34, 0.19, g), &z, seiten: 0, kanten: 3, glieder: 3) }; return m
    }
    /// Gescharrte Mulde mit etwas Kies und Erde am Rand
    static let mulde: Tiergestalt = merke("mulde") {
        var m = Netz(), z = Zufall(4); let n = 20; for i in 0..<7 { for j in 0..<n { let r: Float = Float(i) * 0.030, w: Float = Float(j) / Float(n) * 6.2832, hoch: [Float] = [0.006, 0.006, 0.008, 0.016, 0.026, 0.014, 0.001], y: Float = hoch[i] + z.f(0, 0.004), neig: Float = i < 4 ? -0.5 : 0.5; m.p.append(V3(cos(w) * r, y, sin(w) * r)); m.n.append(norm(V3(cos(w) * neig, 1, sin(w) * neig))); m.uv.append(SIMD2(0, 0)); m.f.append(farbe(0.24, 0.18, 0.11, (i < 3 ? 0.62 : 1) * z.f(0.8, 1.2))) } }
        for i in 0..<6 { for j in 0..<n { let a = UInt32(i * n + j), b = UInt32(i * n + (j + 1) % n), c = UInt32(n); m.i += [a, b, b + c, a, b + c, a + c] } }; return m
    }

    // MARK: Nistmaterial
    static func stoff(_ a: TierArt) -> Tiergestalt {
        switch a {
        case .ast: return merke("ast", rinde) { var m = Netz(), z = Zufall(12); zweig(&m, V3(-0.24, 0.006, 0), V3(1, 0.04, 0), 0.50, 0.0068, farbe(0.58, 0.50, 0.41), &z, seiten: 5, kanten: 6, glieder: 5); return m }
        case .gruen: return merke("gruenzweig") { var m = Netz(), z = Zufall(21); zweig(&m, V3(-0.17, 0.006, 0), V3(1, 0.05, 0), 0.36, 0.0045, farbe(0.13, 0.10, 0.06), &z, seiten: 4, kanten: 5, glieder: 4); for i in 0..<26 { let t: Float = 0.12 + 0.86 * Float(i) / 25, s: Float = i % 2 == 0 ? 1 : -1, d = norm(V3(0.7, z.f(-0.25, 0.35), s * z.f(0.5, 1.1))); blatt(&m, V3(-0.17 + 0.36 * t, 0.012, 0), d, z.f(0.05, 0.085), farbe(0.10, 0.23, 0.045, z.f(0.7, 1.3)), &z) }; return m }
        case .halm: return merke("halmbuendel") { var m = Netz(), z = Zufall(33); halme(&m, 26, &z) { _, z in let a = V3(-0.17 + z.f(-0.03, 0.03), z.f(0.002, 0.03), z.f(-0.03, 0.03)), d = norm(V3(1, z.f(-0.06, 0.16), z.f(-0.22, 0.22))); return (a, d, z.f(0.26, 0.38)) }; return m }
        default: return merke("lumpen") { var m = Netz(), z = Zufall(9); lappen(&m, V3(0, 0.01, 0), 0.20, farbe(0.68, 0.68, 0.64), &z); lappen(&m, V3(0.04, 0.02, 0.05), 0.12, farbe(0.12, 0.18, 0.36), &z); return m } }
    }

    // MARK: Wespen
    static let wespe: Tiergestalt = merke("wespe") {
        var m = Netz(); let gelb = farbe(0.72, 0.47, 0.03), schwarz = farbe(0.018, 0.015, 0.012)
        func ei(_ c: V3, _ r: V3, _ teile: Int, _ f: (Float) -> SIMD4<Float>) { let k = 8, e = UInt32(m.p.count); for i in 0...teile { let t = Float(i) / Float(teile), w = t * 3.1416; for j in 0..<k { let u = Float(j) / Float(k) * 6.2832, n = V3(sin(w) * cos(u), sin(w) * sin(u), -cos(w)); m.p.append(c + n * r); m.n.append(norm(n / r)); m.uv.append(SIMD2(0, 0)); m.f.append(f(t)) } }; for i in 0..<UInt32(teile) { for j in 0..<UInt32(k) { let a = e + i * 8 + j, b = e + i * 8 + (j + 1) % 8; m.i += [a, b, b + 8, a, b + 8, a + 8] } } }
        ei(V3(0, 0, -0.0062), V3(0.0019, 0.0019, 0.0013), 5) { $0 < 0.45 ? gelb : schwarz }; ei(V3(0, 0.0003, -0.0026), V3(0.0022, 0.0022, 0.0027), 6) { $0 > 0.3 && $0 < 0.4 ? gelb : schwarz }; ei(V3(0, -0.0004, 0.0044), V3(0.0023, 0.0023, 0.0044), 12) { Int($0 * 12) % 2 == 0 ? gelb : schwarz }
        for s: Float in [1, -1] { for (z0, w, l) in [(Float(-0.0030), Float(0.35), Float(0.012)), (-0.0018, 0.75, 0.008)] { let o = V3(s * 0.0014, 0.0020, z0), d = norm(V3(s, 0.35, w)), q = V3(0, 0, 0.0017), a: V3 = o - q * 0.3, b: V3 = o + d * l - q * 0.5, c: V3 = o + d * l + q; m.viereck(a, b, c, o + q, V3(0, 1, 0), nullen, farbe(0.52, 0.46, 0.36)) }
            for (i, z0) in [Float(-0.0038), -0.0024, -0.0010].enumerated() { let o = V3(s * 0.0014, -0.0016, z0), d = norm(V3(s * 0.5, -1, 0.3 * Float(i) - 0.1)), q = V3(0, 0, 0.0003), u: V3 = o + d * 0.006; m.viereck(o - q, u - q, u + q, o + q, V3(s, 0, 0), nullen, gelb) } }
        return m
    }
    private static func waben(_ m: inout Netz, _ mitte: V3, _ R: Float, _ z: inout Zufall, kipp: Float = 0) {
        let c: Float = 0.0052; for i in -14...14 { for j in -14...14 { let x = Float(i) * c * 1.732 + (j % 2 == 0 ? 0 : c * 0.866), y = Float(j) * c * 1.5; if x * x + y * y > R * R * z.f(0.8, 1.05) { continue }
            let p: V3 = mitte + V3(x, x * kipp, y), deckel = z.f(0, 1) < 0.35, papier = farbe(0.27, 0.235, 0.18, z.f(0.8, 1.15)), dunkel = farbe(0.07, 0.055, 0.04), e = UInt32(m.p.count), auf = V3(0, 1, 0)
            let radien: [Float] = [1, 0.80, deckel ? 0.4 : 0.72, 1], hoehen: [Float] = [0.018, 0.0188, deckel ? 0.0215 : 0.006, 0], toene = [papier, papier, deckel ? farbe(0.42, 0.38, 0.30) : dunkel, papier * SIMD4(0.6, 0.6, 0.6, 1)]
            for k in 0..<6 { let w = Float(k) * 1.0472 + 0.5236, q = V3(cos(w), 0, sin(w)) * c; for l in 0..<4 { m.p.append(p + q * radien[l] + V3(0, hoehen[l], 0)); m.n.append(radien[l] == 1 ? norm(q + auf * 0.004) : auf); m.uv.append(SIMD2(0, 0)); m.f.append(toene[l]) } }
            let larve = z.f(0, 1) < 0.6; m.p.append(p + V3(0, deckel ? 0.0225 : 0.008, 0)); m.n.append(auf); m.uv.append(SIMD2(0, 0)); m.f.append(deckel ? farbe(0.46, 0.42, 0.34) : larve ? farbe(0.50, 0.45, 0.32) : dunkel)
            for k in 0..<UInt32(6) { let a = e + k * 4, b = e + ((k + 1) % 6) * 4; m.i += [a, b, b + 1, a, b + 1, a + 1, a + 1, b + 1, b + 2, a + 1, b + 2, a + 2, a + 2, b + 2, e + 24, a + 3, b + 3, b, a + 3, b, a] } } }
    }
    static let wabe: Tiergestalt = merke("wabe") { var m = Netz(), z = Zufall(5); waben(&m, V3(0, -0.01, 0), 0.062, &z); return m }
/// Hoehle am Stamm der Baumform: Wulst aus ueberwallter Rinde um ein dunkles Loch. Alte Obstbaeume bekommen dazu einen dicken, knorrigen Stamm
    static func hoehle(_ form: Int) -> Tiergestalt { merke("hoehle\(form)", rinde) {
        let b = Hoehle.bau[form]!, w = b.w * .pi / 180, o = V3(cos(w), 0, -sin(w)), q = V3(-o.z, 0, o.x), ry = b.loch, rx = b.loch * 0.80; var m = Netz(), z = Zufall(UInt64(40 + form)); let ton: [Int: V3] = [1: V3(0.40, 0.40, 0.37), 3: V3(0.40, 0.40, 0.37), 5: V3(0.24, 0.18, 0.14), 6: V3(0.52, 0.27, 0.14), 7: V3(0.30, 0.26, 0.21), 8: V3(0.30, 0.26, 0.21)], t0 = ton[form]!
        func tiefe(_ x: Float) -> Float { let r = b.r * 1.01; return max(0, r * r - x * x).squareRoot() }
        if form >= 7 {
            // Stamm: am Fuss breit, unregelmaessig gerippt, am Loch angeschwollen, oben in Aststuempfen endend
            let K = 22, J = 13, hoch = b.c.y * 1.42, e = UInt32(m.p.count)
            func stamm(_ t: Float, _ a: Float) -> V3 { let y = hoch * t, mitte = V3(b.c.x, 0, b.c.z) * min(1, y / b.c.y), fuss: Float = 0.11 * exp(-y * 5), wulst: Float = 0.018 * exp(-pow((y - b.c.y) * 4, 2)), oben: Float = t > 0.90 ? 1 - pow((t - 0.90) / 0.10, 2) * 0.55 : 1; let rippe: Float = 1 + 0.07 * sin(a * 3 + y * 1.1) + 0.045 * sin(a * 5 - y * 2.3 + 1) + 0.03 * sin(a * 9 + y * 4) * (0.5 + 0.5 * sin(y * 7)); let nah = cos(a + w), glatt = max(0, nah) * exp(-pow((y - b.c.y) * 5, 2)), r = (b.r * 0.98 + fuss + wulst) * (rippe + (1 - rippe) * glatt) * oben; return mitte + V3(cos(a) * r, y, sin(a) * r) }
            for j in 0...J { for k in 0...K { let t = Float(j) / Float(J), a = Float(k) / Float(K) * 6.2832, p = stamm(t, a), da = stamm(t, a + 0.05) - stamm(t, a - 0.05), dt = stamm(min(1, t + 0.02), a) - stamm(max(0, t - 0.02), a); var n = norm(simd_cross(dt, da)); if n.x * cos(a) + n.z * sin(a) < 0 { n = -n }; let h = z.f(0.82, 1.15); m.p.append(p); m.n.append(n); m.uv.append(SIMD2(Float(k) / Float(K) * 1.0, p.y * 0.9)); m.f.append(SIMD4(t0 * h, 1)) } }
            let c = UInt32(K + 1); for j in 0..<UInt32(J) { for k in 0..<UInt32(K) { let a = e + j * c + k; m.i += [a, a + 1, a + c + 1, a, a + c + 1, a + c] } }
            let kopf = UInt32(m.p.count), sp = V3(b.c.x, hoch + 0.03, b.c.z); m.p.append(sp); m.n.append(V3(0, 1, 0)); m.uv.append(SIMD2(0.5, 0.5)); m.f.append(SIMD4(t0 * 0.7, 1)); for k in 0..<UInt32(K) { let a = e + UInt32(J) * c + k; m.i += [a, a + 1, kopf] }
            for k in 0..<4 { let a = Float(k) * 1.7 + 0.4, d = norm(V3(cos(a), 0.9, sin(a))); zweig(&m, V3(b.c.x, hoch * (0.80 + 0.05 * Float(k)), b.c.z) + V3(cos(a), 0, sin(a)) * b.r * 0.5, d, z.f(0.35, 0.8), z.f(0.055, 0.085), SIMD4(t0, 1), &z, seiten: 1, kanten: 8, glieder: 4) }
        }
        // Loch: dunkle Scheibe knapp vor der Rinde, nach unten etwas heller, weil dort Licht hineinfaellt
        let e1 = UInt32(m.p.count), R = 5, W = 24; for i in 0...R { for k in 0..<W { let a = Float(k) / Float(W) * 6.2832, t = Float(i) / Float(R), x = cos(a) * rx * t, y = sin(a) * ry * t, hell: Float = t > 0.85 ? 0.10 : 0.012 + 0.035 * max(0, -sin(a)) * t; m.p.append(b.c + q * x + V3(0, y, 0) + o * (tiefe(x) + 0.006)); m.n.append(o); m.uv.append(SIMD2(0.1 + x, 0.1 + y)); m.f.append(SIMD4(V3(0.5, 0.36, 0.24) * hell, 1)) } }
        for i in 0..<UInt32(R) { for k in 0..<UInt32(W) { let a = e1 + i * UInt32(W) + k, c = e1 + i * UInt32(W) + (k + 1) % UInt32(W), d = UInt32(W); m.i += [a, c, c + d, a, c + d, a + d] } }
        // Ueberwallung: ein unregelmaessiger Wulst
        let e2 = UInt32(m.p.count), T = 7; for k in 0..<W { let a = Float(k) / Float(W) * 6.2832, dick = ry * (0.30 + 0.06 * sin(a * 3 + 1) + 0.05 * sin(a * 5)) ; for j in 0..<T { let v = Float(j) / Float(T - 1) * 3.1416, aus = 1 + (dick / ry) * (1 - cos(v)) * 0.62, x = cos(a) * rx * aus, y = sin(a) * ry * aus, h = sin(v) * dick * 0.62, nn = norm(o * sin(v) + (q * cos(a) + V3(0, sin(a), 0)) * -cos(v)), hell = z.f(0.85, 1.12) * (j < 2 ? 0.45 : 1); m.p.append(b.c + q * x + V3(0, y, 0) + o * (tiefe(x) + h - 0.002)); m.n.append(nn); m.uv.append(SIMD2(Float(k) / Float(W) * 0.8, Float(j) * 0.03)); m.f.append(SIMD4(t0 * (1.12 * hell), 1)) } }
        for k in 0..<UInt32(W) { for j in 0..<UInt32(T - 1) { let a = e2 + k * UInt32(T) + j, c = e2 + ((k + 1) % UInt32(W)) * UInt32(T) + j; m.i += [a, c, c + 1, a, c + 1, a + 1] } }
        return m } }
    private static func papier(_ m: inout Netz, _ c: V3, _ r: V3, _ von: Float, _ z: inout Zufall) {
        let k = 20, T = 14, e = UInt32(m.p.count); for i in 0...T { let w = von + (3.1416 - von) * Float(i) / Float(T); for j in 0..<k { let u: Float = Float(j) / Float(k) * 6.2832, n = V3(sin(w) * cos(u), cos(w), sin(w) * sin(u)), beule: Float = 1 + 0.05 * sin(u * 3 + w * 4) + z.f(-0.015, 0.015), welle: Float = sin(u * 4) * 1.6, streif: Float = 0.5 + 0.5 * sin(w * 26 + welle); m.p.append(c + n * r * beule); m.n.append(norm(n / r)); m.uv.append(SIMD2(0, 0)); m.f.append(misch4(farbe(0.33, 0.29, 0.22), farbe(0.17, 0.145, 0.11), streif)) } }
        for i in 0..<UInt32(T) { for j in 0..<UInt32(k) { let a = e + i * 20 + j, b = e + i * 20 + (j + 1) % 20; m.i += [a, b, b + 20, a, b + 20, a + 20] } }
    }
    private static func misch4(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ t: Float) -> SIMD4<Float> { a + (b - a) * t }
    /// Ein Streifen Fleisch im Schnabel
    static let bissen: Tiergestalt = merke("bissen", rinde) { var m = Netz(), z = Zufall(3); for k in 0..<4 { zweig(&m, V3(Float(k) * 0.0025 - 0.004, 0, 0), norm(V3(z.f(-0.25, 0.25), -1, z.f(-0.3, 0.3))), z.f(0.018, 0.034), 0.0032, farbe(0.60, 0.085, 0.060, z.f(0.8, 1.25)), &z, seiten: 0, kanten: 5, glieder: 4) }; return m }
    /// Haengendes Papiernest unter dem Scheunendach
    static let papiernest: Tiergestalt = merke("papiernest") { var m = Netz(), z = Zufall(8); papier(&m, V3(0, -0.20, 0), V3(0.14, 0.20, 0.14), 0.05, &z); return m }
    /// Erdnest: 0 nur das Flugloch im Boden, 1 bis 4 immer weiter aufgegraben, bis Papierhuelle und Waben frei liegen
    static let erdnest: [Tiergestalt] = (0..<5).map { st in merke("erdnest\(st)", Grafik.bild("d_acker")) {
        var m = Netz(), z = Zufall(UInt64(50 + st)); let loch: Float = [0.020, 0.07, 0.11, 0.15, 0.18][st], rand: Float = [0.045, 0.16, 0.24, 0.31, 0.36][st], hoch: Float = [0.006, 0.014, 0.022, 0.028, 0.032][st], n = 30
        for i in 0..<9 { for j in 0..<n {
            let t: Float = Float(i) / 8, w: Float = Float(j) / Float(n) * 6.2832, beule: Float = 1 + 0.16 * sin(w * 2 + 1) + 0.10 * sin(w * 5 + 2), r: Float = rand * t * beule, innen = r < loch, q: Float = min(1, (r - loch) / max(0.01, rand - loch)), y: Float = innen ? 0.004 : hoch * sin(q * 3.1416) + 0.004, ton: Float = innen ? 0.16 + 0.2 * r / loch : 1, neig: Float = r < (loch + rand) / 2 ? -0.7 : 0.7
            m.p.append(V3(cos(w) * r, i == 8 ? -0.02 : y * z.f(0.5, 1.5), sin(w) * r)); m.n.append(norm(V3(cos(w) * neig, 1.6, sin(w) * neig))); m.uv.append(SIMD2(cos(w) * r * 2.6, sin(w) * r * 2.6)); m.f.append(farbe(0.34, 0.27, 0.19, z.f(0.7, 1.25) * ton))
        } }
        for i in 0..<8 { for j in 0..<n { let a = UInt32(i * n + j), b = UInt32(i * n + (j + 1) % n), c = UInt32(n); m.i += [a, b, b + c, a, b + c, a + c] } }
        for _ in 0..<(st * 46) { let w = z.f(0, 6.283), r = rand * z.f(0.55, 1.5), g = z.f(0.003, 0.014), p = V3(cos(w) * r, g * 0.4, sin(w) * r), e = UInt32(m.p.count); for q in [V3(1, 0, 0), V3(0, 0, 1), V3(-1, 0, 0), V3(0, 0, -1), V3(0.1, 0.9, 0)] { m.p.append(p + q * g); m.n.append(norm(q + V3(0, 0.3, 0))); m.uv.append(SIMD2(0, 0)); m.f.append(farbe(0.20, 0.135, 0.08, z.f(0.7, 1.3))) }; m.i += [e, e + 1, e + 4, e + 1, e + 2, e + 4, e + 2, e + 3, e + 4, e + 3, e, e + 4] }
        if st == 2 || st == 3 { papier(&m, V3(0, -0.05, 0), V3(0.11, 0.10, 0.11), st == 2 ? 0.02 : 0.55, &z) }; if st >= 3 { waben(&m, V3(0, st == 3 ? 0.012 : 0.0, 0), st == 3 ? 0.055 : 0.085, &z) }; if st == 4 { waben(&m, V3(0.20, 0.012, 0.11), 0.045, &z, kipp: 0.25); for _ in 0..<7 { let w = z.f(0, 6.283), r = z.f(0.1, 0.32); lappen(&m, V3(cos(w) * r, 0.012, sin(w) * r), 0.06, farbe(0.44, 0.39, 0.31, z.f(0.8, 1.1)), &z) } }
        return m } }
}
