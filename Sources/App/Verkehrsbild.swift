import Foundation
import Metal
import simd

/// Masse eines Fahrzeugs im Modell (es schaut nach -z): Achsen und Raeder (Mitte in z, Halbmesser, Umdrehungen je Umlauf), ab welchem Abstand von der Mitte die Raeder beginnen
struct Fahrwerk {
    struct Rad { var z: Float, r: Float, mal: Float }
    var vorn: Float, raeder: [Rad], innen: Float, umlauf: Float
    static let bilder = 24
    static let alle: [String: Fahrwerk] = [
        "auto_kompakt": Fahrwerk(vorn: 1.156, raeder: [Rad(z: -1.156, r: 0.306, mal: 1), Rad(z: 1.391, r: 0.306, mal: 1)], innen: 0.63, umlauf: 1.92),
        "auto_suv": Fahrwerk(vorn: 1.382, raeder: [Rad(z: -1.382, r: 0.334, mal: 1), Rad(z: 1.301, r: 0.334, mal: 1)], innen: 0.625, umlauf: 2.10),
        "trecker_rot": Fahrwerk(vorn: 1.581, raeder: [Rad(z: -1.581, r: 0.631, mal: 1), Rad(z: 0.925, r: 0.842, mal: 1)], innen: 0.66, umlauf: 4.6),
        "trecker_blau": Fahrwerk(vorn: 1.588, raeder: [Rad(z: -1.588, r: 0.519, mal: 2), Rad(z: 1.242, r: 0.859, mal: 1)], innen: 0.77, umlauf: 5.4),
        "anhaenger": Fahrwerk(vorn: -1.02, raeder: [Rad(z: 1.02, r: 0.414, mal: 1)], innen: 1.39, umlauf: 2.60)]
    /// Lagen mit gedrehten Raedern; die Karosserie bleibt stehen
    static func rollt(_ n: String, _ p: [V3]) -> [[V3]]? {
        guard let f = alle[n] else { return nil }; var wer: [(Int, Rad)] = []; for (i, q) in p.enumerated() where abs(q.x) > f.innen { for r in f.raeder { let y = q.y - r.r, z = q.z - r.z; if y * y + z * z < (r.r + 0.012) * (r.r + 0.012) { wer.append((i, r)); break } } }
        return (0..<bilder).map { b in var q = p; for (i, r) in wer { let w = Float(b) / Float(bilder) * 6.28319 * r.mal, y = p[i].y - r.r, z = p[i].z - r.z; q[i].y = r.r + y * cos(w) + z * sin(w); q[i].z = r.z + z * cos(w) - y * sin(w) }; return q }
    }
}

/// Zeichnet Autos, Trecker und Fussgaenger, nachts mit Licht
final class Verkehrsbild: Zeichenbar {
    private struct TierI { var m: simd_float4x4, ton: SIMD4<Float>, mix: SIMD4<Float> }
    private struct Eintrag { var ort: V3, lage: simd_quatf, bild: (Int, Int, Float), ton: SIMD4<Float> }
    private var gestalt: [String: Tiergestalt] = [:], liste: [String: [Eintrag]] = [:], fertig: [(g: Tiergestalt, b: MTLBuffer, o: Int, weg: [Float], fern: Bool)] = [], lichter: [(ort: V3, vor: V3, rechts: V3, auto: Bool, bremst: Bool, nr: Int)] = [], schein: (b: MTLBuffer, o: Int, n: Int)? = nil
    let welt: Welt; var nacht: Float = 0
    /// Geraeusche fuer den Ton: Rollen der Reifen und Dieselmotor, je mit Seite
    private(set) var rollen = SIMD2<Float>(0, 0), diesel = SIMD2<Float>(0, 0)
    private static let autos = ["auto_kompakt", "auto_suv"], trecker = ["trecker_rot", "trecker_blau"], leute = ["mann", "frau1", "frau2", "frau3"], schritt: [Float] = [1.62, 1.69, 1.67, 1.53]
    /// Lackfarben, wie sie auf deutschen Strassen vorkommen: viel Grau, Schwarz und Weiss
    private static let lack: [V3] = { let w: [(V3, Int)] = [(V3(0.030, 0.032, 0.035), 15), (V3(0.10, 0.105, 0.11), 12), (V3(0.30, 0.31, 0.32), 9), (V3(0.66, 0.66, 0.64), 12), (V3(0.022, 0.050, 0.135), 6), (V3(0.24, 0.020, 0.018), 4), (V3(0.05, 0.09, 0.14), 2), (V3(0.022, 0.055, 0.035), 1), (V3(0.27, 0.22, 0.15), 1), (V3(0.42, 0.11, 0.02), 1), (V3(0.05, 0.16, 0.20), 1)]; return w.flatMap { Array(repeating: $0.0, count: $0.1) } }()
    private static let hemd: [V3] = [V3(0.55, 0.55, 0.53), V3(0.05, 0.10, 0.24), V3(0.28, 0.03, 0.03), V3(0.07, 0.08, 0.09), V3(0.10, 0.20, 0.10), V3(0.45, 0.30, 0.10), V3(0.22, 0.30, 0.42), V3(0.34, 0.15, 0.22), V3(0.12, 0.10, 0.08), V3(0.50, 0.42, 0.30), V3(0.04, 0.16, 0.19), V3(0.30, 0.31, 0.32)]
    init(welt: Welt) { self.welt = welt; var l = Leser(Lader.roh("verkehr")); for _ in 0..<l.u32() { let g = Tiergestalt(&l); gestalt[g.name] = g }; gestalt["grubber"] = Verkehrsbild.grubber() }
    /// Grubber fuer die Feldarbeit, drei Meter breit: Rahmen, Zinken in drei Reihen, Walze. Haengt fest hinter der Hinterachse; -z ist vorn
    private static func grubber() -> Tiergestalt {
        var m = Netz(); let blau = SIMD4<Float>(0.02, 0.07, 0.20, 1), stahl = SIMD4<Float>(0.10, 0.095, 0.085, 1), erde = SIMD4<Float>(0.16, 0.12, 0.08, 1)
        func kasten(_ a: V3, _ b: V3, _ f: SIMD4<Float>) {
            let e = [V3(a.x, a.y, a.z), V3(b.x, a.y, a.z), V3(b.x, b.y, a.z), V3(a.x, b.y, a.z), V3(a.x, a.y, b.z), V3(b.x, a.y, b.z), V3(b.x, b.y, b.z), V3(a.x, b.y, b.z)]
            for (q, n) in [([1, 0, 3, 2], V3(0, 0, -1)), ([4, 5, 6, 7], V3(0, 0, 1)), ([0, 4, 7, 3], V3(-1, 0, 0)), ([5, 1, 2, 6], V3(1, 0, 0)), ([3, 7, 6, 2], V3(0, 1, 0)), ([0, 1, 5, 4], V3(0, -1, 0))] as [([Int], V3)] { m.viereck(e[q[0]], e[q[1]], e[q[2]], e[q[3]], n, [SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0)], f) }
        }
        for z in [0.0, 0.55, 1.10] as [Float] { kasten(V3(-1.45, 0.62, z), V3(1.45, 0.72, z + 0.10), blau) }; for x in [-1.1, -0.35, 0.35, 1.1] as [Float] { kasten(V3(x - 0.05, 0.70, 0), V3(x + 0.05, 0.79, 1.75), blau) }
        kasten(V3(-0.42, 0.70, -0.05), V3(-0.34, 1.32, 0.05), blau); kasten(V3(0.34, 0.70, -0.05), V3(0.42, 1.32, 0.05), blau); kasten(V3(-0.42, 1.24, -0.05), V3(0.42, 1.34, 0.05), blau); for x in [-0.38, 0.38] as [Float] { kasten(V3(x - 0.03, 0.58, -0.75), V3(x + 0.03, 0.66, 0), stahl) }; kasten(V3(-0.03, 1.22, -0.75), V3(0.03, 1.28, 0), stahl)
        for (r, z) in ([0.02, 0.57, 1.12] as [Float]).enumerated() { var x: Float = -1.35 + Float(r) * 0.25; while x < 1.42 { kasten(V3(x - 0.025, 0.10, z), V3(x + 0.025, 0.64, z + 0.06), stahl); kasten(V3(x - 0.06, -0.06, z - 0.14), V3(x + 0.06, 0.12, z + 0.05), stahl * 1.5); x += 0.75 } }
        for k in 0..<12 { let w = Float(k) / 12 * 6.283, c = V3(0, 0.27 + cos(w) * 0.24, 1.85 + sin(w) * 0.24); kasten(c - V3(1.42, 0.02, 0.02), c + V3(1.42, 0.02, 0.02), erde) }; for x in [-1.42, 1.42] as [Float] { kasten(V3(x - 0.03, 0.20, 1.60), V3(x + 0.03, 0.76, 1.90), blau) }
        return Tiergestalt("grubber", m)
    }
    private static func farbe(_ i: Int) -> V3 { lack[abs(i) % lack.count] }

    /// Alles fuer dieses Bild aufstellen
    func stelle(_ v: Verkehr, _ auge: V3, kurs: Float, stunde: Float, nacht: Float) {
        self.nacht = nacht; for k in liste.keys { liste[k]!.removeAll(keepingCapacity: true) }; lichter.removeAll(keepingCapacity: true); let an: Float = nacht > 0.25 ? 0.9 : 0; var lr = SIMD2<Float>(0, 0), ld = SIMD2<Float>(0, 0)
        func hin(_ n: String, _ e: Eintrag) { liste[n, default: []].append(e) }
        func lage(_ p: V2, _ r: V2, _ vorn: Float, _ hinten: Float) -> (V3, simd_quatf, V3, V3) {
            let a = p + r * vorn, b = p - r * hinten, s = V2(r.y, -r.x), ya = welt.hoehe(a.x, a.y), yb = welt.hoehe(b.x, b.y), m = (ya * hinten + yb * vorn) / (vorn + hinten), l = p + s * 0.8, q = p - s * 0.8, rollt = atan2(welt.hoehe(q.x, q.y) - welt.hoehe(l.x, l.y), 1.6), nick = atan2(ya - yb, vorn + hinten)
            let d = simd_quatf(angle: -atan2(r.x, r.y), axis: [0, 1, 0]) * simd_quatf(angle: nick, axis: [1, 0, 0]) * simd_quatf(angle: -rollt * 0.9, axis: [0, 0, 1]); return (V3(p.x, m + 0.03, -p.y), d, d.act(V3(0, 0, -1)), d.act(V3(1, 0, 0)))
        }
        for (i, f) in v.fahrten.enumerated() where f.aktiv {
            let d = laenge(V3(f.vorn.x, auge.y, -f.vorn.y) - auge)
            switch f.art {
            case .mensch:
                if d > 520 { continue }; let r = V2(sin(f.kurs), cos(f.kurs)), s = V2(r.y, -r.x)
                for k in 0..<(f.zuZweit ? 2 : 1) { let n = (f.modell + k * 2 + (k == 1 && f.farbe % 2 == 0 ? 1 : 0)) % 4, p = f.vorn + s * (f.zuZweit ? (k == 0 ? 0.36 : -0.36) : 0), g = gestalt[Verkehrsbild.leute[n]]!, geht = f.v > 0.12, t = f.phase / Verkehrsbild.schritt[n] + Float(k) * 0.37
                    hin(g.name, Eintrag(ort: V3(p.x, welt.hoehe(p.x, p.y) + 0.02, -p.y), lage: simd_quatf(angle: -f.kurs, axis: [0, 1, 0]), bild: geht ? g.lage(0, t) : g.lage(1, 0), ton: SIMD4(Verkehrsbild.hemd[(f.farbe + k * 5) % 12], Float((f.farbe / 3 + k) % 6) * 100 + (n == 2 ? 10 : 0)))) }
            case .auto, .trecker:
                let n = f.art == .auto ? Verkehrsbild.autos[f.modell % 2] : Verkehrsbild.trecker[f.modell % 2], w = Fahrwerk.alle[n]!, r = V2(sin(f.kurs), cos(f.kurs)), g = gestalt[n]!, (o, l, vor, re) = lage(f.vorn - r * w.vorn, r, w.vorn, f.achse - w.vorn)
                hin(n, Eintrag(ort: o, lage: l, bild: g.lage(f.v > 0.05 ? 1 : 1, f.phase / w.umlauf), ton: SIMD4(f.art == .auto ? Verkehrsbild.farbe(f.farbe) : [V3(0.025, 0.085, 0.26), V3(0.035, 0.13, 0.045), V3(0.28, 0.03, 0.02)][f.farbe % 3], an + (f.bremst ? 1000 : 0) + (n == "trecker_rot" ? 10 : 0))))
                if an > 0, d < 1000 { lichter.append((o, vor, re, f.art == .auto, f.bremst, f.modell % 2)) }
                // Im Acker zieht er den Grubber
                if f.eigen != nil { hin("grubber", Eintrag(ort: o + l.act(V3(0, 0, w.raeder[1].z + 1.45)), lage: l, bild: (0, 0, 0), ton: SIMD4(1, 1, 1, 10))) }
                if f.gespann { let h = f.hinten - r * 0.95, k = norm(h - f.karre), a = Fahrwerk.alle["anhaenger"]!, (o, l, _, _) = lage(f.karre, k, 2.2, 1.0); hin("anhaenger", Eintrag(ort: o + l.act(V3(0, 0, -1.02)), lage: l, bild: gestalt["anhaenger"]!.lage(1, f.phase / a.umlauf), ton: SIMD4(1, 1, 1, 10))) }
                if d < 260 { let L = max(5, laenge(o - auge)), seite = sin(atan2(o.x - auge.x, -(o.z - auge.z)) - kurs) * min(1, L / 10); if f.art == .auto { let s = pow(f.v / 14, 1.4) * pow(9 / (9 + L), 1.25); lr += SIMD2(s, s * seite) } else { let s = (0.5 + 0.5 * min(1, f.v / 5)) * pow(10 / (10 + L), 1.15); ld += SIMD2(s, s * seite) } }
            }
            _ = i
        }
        for p in v.parkt where laenge(V3(p.p.x, auge.y, -p.p.y) - auge) < 400 { let n = Verkehrsbild.autos[p.modell], r = V2(sin(p.kurs), cos(p.kurs)), (o, l, _, _) = lage(p.p, r, 1.3, 1.3); hin(n, Eintrag(ort: o, lage: l, bild: (0, 0, 0), ton: SIMD4(Verkehrsbild.farbe(p.farbe), 0))) }
        rollen = SIMD2(min(1, lr.x), lr.x > 0 ? lr.y / lr.x : 0); diesel = SIMD2(min(1, ld.x), ld.x > 0 ? ld.y / ld.x : 0)
    }
    func bereite(_ z: Zeichner, _ b: Blick) {
        fertig.removeAll(keepingCapacity: true)
        for (n, l) in liste where !l.isEmpty {
            let g = gestalt[n]!, grenze = max(26, g.gross * 14); var a: [(Float, TierI)] = [], w: [(Float, TierI)] = []
            for e in l { let d = laenge(e.ort - b.ort); if d > 30, !b.sieht(e.ort - V3(3, 1, 3), e.ort + V3(3, 3.5, 3)) { continue }; var m = simd_float4x4(e.lage); m.columns.3 = SIMD4(e.ort - b.ort, 1); let t = TierI(m: m, ton: e.ton, mix: SIMD4(Float(e.bild.0), Float(e.bild.1), e.bild.2, g.massstab)); if d < grenze { a.append((d, t)) } else { w.append((d, t)) } }
            for (q, fern) in [(a, false), (w, true)] where !q.isEmpty { let s = q.sorted { $0.0 < $1.0 }, r = z.ring.lege(s.map { $0.1 }); fertig.append((g, r.b, r.o, s.map { $0.0 }, fern)) }
        }
        schein = nil; if nacht > 0.25, !lichter.isEmpty { leuchte(z, b) }
    }
    /// Lichtkegel auf der Strasse und der Schein der Lampen selbst
    private func leuchte(_ z: Zeichner, _ b: Blick) {
        var e: [Ecke] = []; e.reserveCapacity(lichter.count * 100)
        func lege(_ p: V3, _ u: Float, _ v: Float, _ f: V3, _ kraft: Float) { func w(_ x: Float) -> UInt8 { UInt8(klemme(x.squareRoot() * 255, 0, 255)) }; e.append(Ecke(x: p.x, y: p.y, z: p.z, nx: 0, ny: 127, nz: 0, art: 0, u: u, v: v, r: w(f.x), g: w(f.y), b: w(f.z), a: UInt8(klemme(255 - kraft * 31.9, 0, 255)))) }
        func kugel(_ p: V3, _ r: Float, _ f: V3, _ k: Float) { let q = p + norm(b.ort - p) * 0.3, x = b.rechts * r, y = b.hoch * r; for (u, v) in [(-1, -1), (1, -1), (1, 1), (-1, -1), (1, 1), (-1, 1)] as [(Float, Float)] { lege(q + x * u + y * v, u, v, f, k) } }
        let weiss = V3(1, 0.90, 0.74), rot = V3(1, 0.05, 0.02)
        for l in lichter {
            let d = laenge(l.ort - b.ort), hin = norm(b.ort - l.ort), vorn = (hin * l.vor).sum(), L: Float = l.auto ? 1.84 : 2.1, h: Float = l.auto ? 0.70 : 1.3, s: Float = l.auto ? 0.64 : 0.3
            for k in [-1, 1] as [Float] {
                if vorn > 0.05 { let st = pow(vorn, 1.5); kugel(l.ort + l.vor * L + l.rechts * (s * k) + V3(0, h, 0), 0.17 + d * 0.0062, weiss, 1.0 + 4.5 * st) }
                if vorn < 0.1 { kugel(l.ort - l.vor * L + l.rechts * (s * k * 1.05) + V3(0, h + 0.12, 0), (l.bremst ? 0.20 : 0.13) + d * 0.0032, rot, l.bremst ? 3.5 : 1.2) }
            }
            guard d < 420 else { continue }; let n = 6, r = V3(l.rechts.x, 0, l.rechts.z), v = V3(l.vor.x, 0, l.vor.z)
            func bo(_ i: Int, _ x: Float) -> (V3, Float, Float) { let t = Float(i) / Float(n), q = 2.2 + 27 * t, br = 1.5 + 0.17 * q, p = l.ort + v * q + r * (x * br * 1.25); return (V3(p.x, welt.hoehe(p.x, -p.z) + 0.08, p.z), x, (t - 0.30) * (t < 0.30 ? 2.2 : 1.43)) }
            let quer: [Float] = [-1, -0.34, 0.34, 1]; for i in 0..<n { for k in 0..<3 { let A = bo(i, quer[k]), B = bo(i, quer[k + 1]), C = bo(i + 1, quer[k + 1]), D = bo(i + 1, quer[k]); for q in [A, B, C, A, C, D] { lege(q.0, q.1, q.2, weiss, 0.9) } } }
        }
        let r = z.ring.lege(e); schein = (r.b, r.o, e.count)
    }
    private func zeichne(_ e: MTLRenderCommandEncoder, _ f: (g: Tiergestalt, b: MTLBuffer, o: Int, weg: [Float], fern: Bool), _ zahl: Int) { guard zahl > 0 else { return }; var n = UInt32(f.g.eckZahl); e.setVertexBuffer(f.g.ecken, offset: 0, index: 1); e.setVertexBuffer(f.b, offset: f.o, index: 4); e.setVertexBytes(&n, length: 4, index: 5); e.drawIndexedPrimitives(type: .triangle, indexCount: f.fern ? f.g.zahlFern : f.g.zahl, indexType: .uint32, indexBuffer: f.fern ? f.g.folgeFern : f.g.folge, indexBufferOffset: 0, instanceCount: zahl) }
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) { let weit: Float = stufe == 0 ? 16 : stufe == 1 ? 46 : 110; var erst = true; for f in fertig where f.weg[0] < weit { if erst { z.nimmSchatten(e, "vs_tier_s"); erst = false }; zeichne(e, f, f.weg.firstIndex { $0 >= weit } ?? f.weg.count) } }
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) { guard !fertig.isEmpty else { return }; z.nimm(e, "vs_tier", "fs_fahrzeug", .voll); z.setzeSchatten(e, 1); for f in fertig { e.setVertexBuffer(f.g.uv, offset: 0, index: 2); e.setVertexBuffer(f.g.farbe, offset: 0, index: 3); e.setFragmentTexture(f.g.tafel, index: 0); zeichne(e, f, f.weg.count) } }
    /// Nach allem anderen: Licht wird nur aufgehellt
    func scheine(_ z: Zeichner, _ e: MTLRenderCommandEncoder) { guard let s = schein else { return }; z.nimm(e, "vs_schein", "fs_schein", .glanz); e.setVertexBuffer(s.b, offset: s.o, index: 1); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: s.n) }
}
