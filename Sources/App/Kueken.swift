import Metal
import simd

/// Eier, Dunenjunge, Federn und Gewoelle: aus vielen kleinen Flaumbuescheln gebaut, Blickrichtung -z
enum Kueken {
    private static var fertig: [String: Tiergestalt] = [:]
    private static func merke(_ n: String, _ b: () -> Netz) -> Tiergestalt { if let g = fertig[n] { return g }; let g = Tiergestalt(n, b()); fertig[n] = g; return g }
    private static func farbe(_ r: Float, _ g: Float, _ b: Float) -> SIMD4<Float> { SIMD4(r, g, b, 1) }
    /// Rueckenfarbe der wachsenden Federn und Grundton der Mauserfedern
    private static let mantel: [String: V3] = ["habicht": V3(0.17, 0.13, 0.10), "sperber": V3(0.17, 0.12, 0.09), "wanderfalke": V3(0.11, 0.09, 0.085), "baumfalke": V3(0.10, 0.085, 0.08), "turmfalke": V3(0.34, 0.17, 0.08), "merlin": V3(0.16, 0.12, 0.10), "rotmilan": V3(0.30, 0.14, 0.07), "schleiereule": V3(0.48, 0.33, 0.15), "uhu": V3(0.30, 0.20, 0.10), "waldohreule": V3(0.27, 0.19, 0.11), "sumpfohreule": V3(0.33, 0.24, 0.14), "steinkauz": V3(0.22, 0.16, 0.11), "fischadler": V3(0.11, 0.08, 0.06), "kornweihe": V3(0.24, 0.17, 0.11), "wiesenweihe": V3(0.28, 0.16, 0.09)]
    private static func ton(_ a: String) -> V3 { mantel[a] ?? V3(0.18, 0.125, 0.085) }
    private static let iris: [String: V3] = ["uhu": V3(0.85, 0.30, 0.02), "waldohreule": V3(0.85, 0.34, 0.02), "sumpfohreule": V3(0.80, 0.60, 0.05), "steinkauz": V3(0.75, 0.65, 0.08), "raufusskauz": V3(0.78, 0.62, 0.05), "sperlingskauz": V3(0.75, 0.62, 0.05)]

    /// Kugelige Form mit glatter Oberflaeche
    private static func ball(_ m: inout Netz, _ c: V3, _ r: V3, _ T: Int, _ K: Int, _ f: (V3) -> SIMD4<Float>) {
        let e = UInt32(m.p.count); for i in 0...T { let w = Float(i) / Float(T) * 3.14159; for k in 0..<K { let u = Float(k) / Float(K) * 6.28318, n = V3(sin(w) * cos(u), cos(w), sin(w) * sin(u)); m.p.append(c + n * r); m.n.append(norm(n / r)); m.uv.append(SIMD2(0, 0)); m.f.append(f(n)) } }
        let s = UInt32(K); for i in 0..<UInt32(T) { for k in 0..<s { let a = e + i * s + k, b = e + i * s + (k + 1) % s; m.i += [a, b, b + s, a, b + s, a + s] } }
    }
    /// Flaum: Bueschel aus je drei schmalen Dreiecken, die wie Dunen nach unten hinten fallen
    private static func flaum(_ m: inout Netz, _ c: V3, _ r: V3, _ zahl: Int, _ lang: Float, _ z: inout Zufall, _ f: (V3) -> V3?) {
        for _ in 0..<zahl {
            let y = z.f(-1, 1), u = z.f(0, 6.2832), q = (1 - y * y).squareRoot(), n = V3(q * cos(u), y, q * sin(u)); guard let t = f(n) else { continue }; let p = c + n * r, nn = norm(n / r), fall = norm(V3(0, -1, 0.25) - nn * (V3(0, -1, 0.25) * nn).sum() + V3(z.f(-0.3, 0.3), z.f(-0.3, 0.3), z.f(-0.3, 0.3)))
            let d = norm(nn * z.f(0.45, 0.9) + fall * 0.9), s = norm(simd_cross(d, nn) + V3(0.001, 0, 0)), l = lang * z.f(0.65, 1.25), br = l * 0.20, hell = z.f(0.84, 1.12)
            for k in 0..<3 { let a = Float(k - 1), d2 = norm(d + s * (a * 0.34) + nn * z.f(-0.12, 0.12)), e = UInt32(m.p.count), w: V3 = s * br; m.p += [p + s * (a * br * 1.1) - w, p + s * (a * br * 1.1) + w, p + d2 * l]; let n2 = norm(nn * 0.8 + d2 * 0.25 + V3(0, 0.15, 0)); m.n += [nn, nn, n2]; m.uv += [SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0)]; let t0 = t * hell; m.f += [SIMD4(t0 * 0.80, 1), SIMD4(t0 * 0.80, 1), SIMD4(t0 * 1.06, 1)]; m.i += [e, e + 1, e + 2] }
        }
    }
    /// Eine wachsende Schwungfeder: schmales, leicht gewoelbtes Blatt
    private static func kiel(_ m: inout Netz, _ a: V3, _ b: V3, _ br: Float, _ n: V3, _ f: V3) {
        let d = b - a, s = norm(simd_cross(d, n)) * br, e = UInt32(m.p.count); let p: [V3] = [a - s * 0.4, a + s * 0.4, a + d * 0.6 - s, a + d * 0.6 + s, b]; m.p += p; for k in 0..<5 { m.n.append(n); m.uv.append(SIMD2(0, 0)); m.f.append(SIMD4(f * (k < 2 ? 0.8 : k == 4 ? 1.5 : 1), 1)) }; m.i += [e, e + 1, e + 3, e, e + 3, e + 2, e + 2, e + 3, e + 4]
    }
    private static func dune(_ d: Brutdaten.Dune, _ st: Int) -> V3 { switch d { case .weiss: return st == 0 ? V3(0.80, 0.79, 0.76) : V3(0.72, 0.70, 0.66); case .grau: return st == 0 ? V3(0.66, 0.63, 0.58) : V3(0.50, 0.46, 0.41); case .creme: return st == 0 ? V3(0.76, 0.69, 0.56) : V3(0.62, 0.50, 0.34); case .braun: return st == 0 ? V3(0.50, 0.40, 0.28) : V3(0.34, 0.25, 0.17) } }

    /// Rumpf, Hoehe des ganzen Vogels 1. `st`: 0 reines Dunenkleid, 1 mit spriessenden Schwingen
    static func rumpf(_ a: Art, _ st: Int) -> Tiergestalt { merke("kueken_r_\(a.id)_\(st)") {
        var m = Netz(), z = Zufall(UInt64(a.id.count * 77 + st + 3)); let D = dune(Brutdaten.alle[a.id]!.dune, st), T = ton(a.id), c = V3(0, 0.335, 0.05), r = V3(0.235, 0.300, 0.265), baendert = a.eule && st == 1 && a.id != "schleiereule"
        ball(&m, c, r, 14, 18) { _ in SIMD4(D * 0.80, 1) }
        flaum(&m, c, r, st == 0 ? 1100 : 950, st == 0 ? 0.085 : 0.095, &z) { n in
            if st == 1, n.z > 0.15, n.y > -0.15, abs(n.x) > 0.15 { return z2(n) < 0.72 ? T * (0.8 + 0.5 * z2(n * 3)) : D }
            if baendert { return sin(n.y * 21 + n.x * 2) > 0.35 ? D * 0.62 : D }; return n.y < -0.75 ? nil : D * (n.z < 0 ? 1.04 : 0.97)
        }
        // Stummelfluegel
        for s: Float in [-1, 1] {
            let w = V3(s * 0.225, 0.36, 0.06); flaum(&m, w, V3(0.055, 0.15, 0.13), 170, 0.075, &z) { _ in st == 1 ? T * 1.0 : D }
            if st == 1 { for k in 0..<9 { let t = Float(k) / 8; kiel(&m, V3(s * (0.235 - 0.03 * t), 0.40 - 0.10 * t, 0.02 + 0.10 * t), V3(s * (0.215 - 0.07 * t), 0.13 + 0.05 * t, 0.26 + 0.10 * t), 0.022, norm(V3(s, 0.2, 0.25)), T * (0.55 + 0.08 * Float(k % 2))) } }
            // Laufe und Zehen: die Kueken sitzen auf den Fersen
            let haut = a.eule ? D * 0.9 : V3(0.72, 0.58, 0.20); ball(&m, V3(s * 0.10, 0.035, -0.06), V3(0.030, 0.030, 0.10), 6, 8) { _ in SIMD4(haut, 1) }
            for k in -1...1 { let b = V3(s * 0.10 + Float(k) * 0.045, 0.012, -0.215); ball(&m, (V3(s * 0.10, 0.02, -0.14) + b) * 0.5, V3(0.014, 0.013, 0.055), 5, 6) { _ in SIMD4(haut * 0.95, 1) }; ball(&m, b + V3(0, 0, -0.012), V3(0.006, 0.007, 0.018), 4, 5) { _ in farbe(0.05, 0.045, 0.04) } }
        }
        if st == 1 { for k in -2...2 { kiel(&m, V3(Float(k) * 0.02, 0.17, 0.27), V3(Float(k) * 0.035, 0.05, 0.38), 0.026, norm(V3(0, 0.6, 0.5)), T * 0.62) } }
        return m } }
    private static func z2(_ n: V3) -> Float { let v = sin(n.x * 12.9 + n.y * 78.2 + n.z * 37.7) * 43758.5; return v - v.rounded(.down) }
    /// Kopf; der Ursprung liegt im Halsgelenk bei (0, 0,56, -0,03)
    static func kopf(_ a: Art, _ st: Int, offen: Bool) -> Tiergestalt { merke("kueken_k_\(a.id)_\(st)_\(offen)") {
        var m = Netz(), z = Zufall(UInt64(a.id.count * 31 + st + 9)); let D = dune(Brutdaten.alle[a.id]!.dune, st), T = ton(a.id), eule = a.eule, R: Float = st == 0 ? 0.190 : 0.172, c = V3(0, 0.155, -0.065), r = V3(R * (eule ? 1.10 : 0.94), R * 0.98, R), dunkel = a.id == "waldohreule" || a.id == "sumpfohreule" || a.id == "uhu"
        ball(&m, c, r, 12, 16) { _ in SIMD4(D * 0.82, 1) }; flaum(&m, V3(0, 0.02, 0), V3(0.13, 0.12, 0.13), 200, 0.08, &z) { _ in D }
        flaum(&m, c, r, 620, 0.058, &z) { n in
            // Um Schnabel und Augen kurz lassen
            if n.z < -0.70, abs(n.x) < 0.62, n.y > -0.50, n.y < 0.48 { return nil }; if st == 1, n.z > 0.0, n.y > 0.2 { return z2(n) < 0.5 ? T : D }; if dunkel, n.z < -0.45, abs(n.x) < 0.95, n.y > -0.4, n.y < 0.5 { return V3(0.13, 0.10, 0.08) }; return D
        }
        if eule { for s: Float in [-1, 1] { let g = V3(s * 0.082, 0.165, -0.065 - R * 0.70); ball(&m, g, V3(0.088, 0.096, 0.052), 8, 12) { _ in SIMD4(dunkel ? V3(0.16, 0.12, 0.09) : a.id == "schleiereule" ? V3(0.86, 0.84, 0.80) : D * 0.86, 1) } } }
        // Augen: bei Eulen nach vorn, bei Greifen seitlich und dunkel mit heller Haut
        for s: Float in [-1, 1] {
            let p = eule ? V3(s * 0.080, 0.172, -0.065 - R * 0.90) : V3(s * 0.118, 0.172, -0.065 - R * 0.66), ro: Float = eule ? 0.036 : 0.027, ir = iris[a.id] ?? (a.id == "habicht" || a.id == "sperber" ? V3(0.30, 0.33, 0.36) : V3(0.035, 0.022, 0.015)), vor = eule ? V3(s * 0.16, 0, -1) : norm(V3(s * 0.85, 0.05, -0.62))
            ball(&m, p, V3(ro * 1.22, ro * 1.18, ro * 0.9), 6, 10) { _ in SIMD4(eule ? V3(0.10, 0.08, 0.07) : V3(0.42, 0.40, 0.30), 1) }; ball(&m, p + vor * ro * 0.35, V3(ro, ro, ro * 0.86), 8, 12) { n in let q = (n * norm(vor)).sum(); return SIMD4(q > 0.80 ? V3(0.008, 0.008, 0.009) : ir, 1) }; ball(&m, p + vor * ro * 1.16 + V3(-0.006, 0.012, 0), V3(0.0055, 0.0055, 0.0055), 4, 5) { _ in farbe(0.95, 0.95, 0.95) }
        }
        // Schnabel: Wachshaut, gebogener Oberschnabel, Unterschnabel; offen mit rosa Rachen
        let b = V3(0, eule ? 0.118 : 0.130, -0.065 - R * 0.90), wachs = eule ? V3(0.55, 0.46, 0.42) : V3(0.66, 0.60, 0.34), horn = a.id == "schleiereule" || a.id == "waldkauz" ? V3(0.72, 0.62, 0.48) : V3(0.10, 0.10, 0.11); ball(&m, b + V3(0, 0.010, 0.012), V3(0.034, 0.030, 0.036), 6, 10) { _ in SIMD4(wachs, 1) }
        for k in 0..<7 { let t = Float(k) / 6, q = b + V3(0, 0.006 - 0.052 * t * t, -0.012 - 0.050 * sin(t * 1.45)); ball(&m, q, V3(0.021, 0.021, 0.020) * (1 - 0.72 * t), 5, 8) { _ in SIMD4(horn * (1 - 0.3 * t), 1) } }
        let u: Float = offen ? 0.62 : 0.06; for k in 0..<5 { let t = Float(k) / 4, q = b + V3(0, -0.018 - sin(u) * 0.056 * t, 0.006 - cos(u) * 0.046 * t); ball(&m, q, V3(0.017, 0.009, 0.014) * (1 - 0.45 * t), 5, 8) { n in offen && n.y > 0.1 ? farbe(0.72, 0.28, 0.27) : SIMD4(horn * 1.1, 1) } }
        if offen { ball(&m, b + V3(0, -0.018, -0.006), V3(0.017, 0.017, 0.018), 6, 8) { _ in farbe(0.60, 0.16, 0.17) } }
        return m } }
    /// Ei, Laenge 1 in z-Richtung
    static func ei(_ f: Brutdaten.Ei, _ nr: Int) -> Tiergestalt { merke("ei_\(f.rawValue)_\(nr)") {
        var m = Netz(), z = Zufall(UInt64(f.rawValue * 9 + nr + 1)); let T = 26, K = 30, e = UInt32(m.p.count); var fl: [(V3, Float, Float)] = []; if f != .weiss { for _ in 0..<(f == .rotbraun ? 130 : 46) { let n = norm(V3(z.f(-1, 1), z.f(-1, 1), z.f(-1.0, 1.6))); fl.append((n, z.f(0.03, f == .rotbraun ? 0.22 : 0.15), z.f(0.3, 1))) } }
        let grund = f == .weiss ? V3(0.80, 0.79, 0.75) : f == .gefleckt ? V3(0.74, 0.71, 0.64) : V3(0.66, 0.40, 0.25), fleck = f == .rotbraun ? V3(0.34, 0.10, 0.04) : V3(0.33, 0.18, 0.10)
        for i in 0...T { let w = Float(i) / Float(T) * 3.14159; for k in 0..<K { let u = Float(k) / Float(K) * 6.28318, n = V3(sin(w) * cos(u), sin(w) * sin(u), cos(w)), dick: Float = 0.395 * (1 - 0.10 * cos(w)); var d: Float = 0; for q in fl { let x = laenge(n - q.0) / q.1; if x < 1 { d = max(d, (1 - x * x) * q.2 * 1.6) } }; m.p.append(V3(n.x * dick, n.y * dick, n.z * 0.5)); m.n.append(norm(V3(n.x / dick, n.y / dick, n.z / 0.5))); m.uv.append(SIMD2(0, 0)); m.f.append(SIMD4(grund + (fleck - grund) * min(1, d), 1)) } }
        let s = UInt32(K); for i in 0..<UInt32(T) { for k in 0..<s { let a = e + i * s + k, b = e + i * s + (k + 1) % s; m.i += [a, b, b + s, a, b + s, a + s] } }; return m } }
    /// Schwungfeder auf dem Boden, Laenge 1 in z-Richtung, leicht gewoelbt
    static func feder(_ art: String) -> Tiergestalt { merke("feder_" + art) {
        var m = Netz(), z = Zufall(7); let T = ton(art) * 1.05, hell = V3(0.62, 0.57, 0.49), N = 40, e = UInt32(m.p.count)
        for i in 0...N { let t = Float(i) / Float(N), br: Float = weich(-0.02, 0.18, t) * (1 - weich(0.80, 1.02, t)).squareRoot(), y: Float = 0.006 + 0.035 * sin(t * 3.14), bo: Float = 0.05 * 4 * t * (1 - t); for (q, w) in [(-1, Float(0.045)), (0, 0), (1, 0.085)] as [(Int, Float)] { let band = sin(t * 34) > 0.35 ? Float(0.55) : 1, f = q == 1 ? T + (hell - T) * 0.55 : T; m.p.append(V3(Float(q) * w * br + bo, y - abs(Float(q)) * 0.012, 0.5 - 0.17 - t * 0.83)); m.n.append(norm(V3(Float(q) * 0.3, 1, 0))); m.uv.append(SIMD2(0, 0)); m.f.append(SIMD4(f * (band * z.f(0.92, 1.08)), 1)) } }
        for i in 0..<UInt32(N) { for q in 0..<UInt32(2) { let a = e + i * 3 + q; m.i += [a, a + 1, a + 4, a, a + 4, a + 3] } }
        ball(&m, V3(0.01, 0.014, 0.40), V3(0.006, 0.006, 0.11), 5, 6) { _ in farbe(0.74, 0.68, 0.56) }; for k in 0..<12 { let t = Float(k) / 11; ball(&m, V3(0.05 * 4 * t * (1 - t), 0.010 + 0.035 * sin(t * 3.14), 0.33 - t * 0.80), V3(0.0045, 0.0045, 0.042) * (1 - 0.6 * t), 3, 5) { _ in farbe(0.58, 0.51, 0.40) } }
        return m } }
    /// Gewoelle, Laenge 1: grauer Filz mit Knochen und Schaedeln
    static let gewoelle: Tiergestalt = merke("gewoelle") {
        var m = Netz(), z = Zufall(19); let g = V3(0.19, 0.175, 0.16); ball(&m, V3(0, 0.20, 0), V3(0.21, 0.19, 0.48), 12, 14) { n in SIMD4(g * (0.8 + 0.3 * z2(n)), 1) }; flaum(&m, V3(0, 0.20, 0), V3(0.21, 0.19, 0.48), 420, 0.075, &z) { n in g * (0.75 + 0.6 * z2(n * 2)) }
        for _ in 0..<13 { let u = z.f(0, 6.28), w = z.f(-0.40, 0.40), p = V3(cos(u) * 0.20, 0.20 + abs(sin(u)) * 0.19, w); ball(&m, p, V3(0.012, 0.012, z.f(0.05, 0.12)), 4, 6) { _ in farbe(0.72, 0.68, 0.58) } }; ball(&m, V3(0.10, 0.33, -0.18), V3(0.055, 0.045, 0.095), 6, 8) { _ in farbe(0.70, 0.65, 0.54) }; return m
    }
}
extension Tierdarsteller {
    /// Stellt etwas Festes mit beliebiger Drehung ins Revier
    func lege(_ g: Tiergestalt, _ ort: V3, _ lage: simd_quatf, _ gross: Float) { frei.append((g, ort, lage, gross)) }
}
