import SceneKit
import UIKit

/// Baut das sichtbare Revier: Gelaende, Haeuser, Wald, Gras
final class Revier {
    let welt: Welt, wurzel = SCNNode()
    private var baumListe: [[(p: V3, art: Int, s: Float)]] = Array(repeating: [], count: 44 * 32)
    private var baumKnoten: [Int: SCNNode] = [:], nahKnoten: [SCNNode] = [], nahArt: [Int] = [], formen: [SCNGeometry] = []
    private var kronen: [(SCNNode, SIMD2<Float>)] = [], haeuser: [(SCNNode, SIMD2<Float>)] = []
    private var gras: [SIMD2<Int32>: SCNNode] = [:]
    private let werk = DispatchQueue(label: "revier", qos: .userInitiated), schloss = NSLock()
    private var inArbeit = Set<Int>(), grasInArbeit = Set<SIMD2<Int32>>(), letzte = V3(-9999, 0, 0)
    let baumStoff = SCNMaterial(), grasStoff = SCNMaterial(), kronenStoff = SCNMaterial(), hausStoff = SCNMaterial(), bodenStoff = SCNMaterial(), nahStoff = SCNMaterial()
    /// Breite und Hoehe der zehn Baumformen in Metern
    static let mass: [SIMD2<Float>] = [SIMD2(13.47, 17.87), SIMD2(11.12, 19.06), SIMD2(13.61, 16.36), SIMD2(12.0, 21.13), SIMD2(9.33, 14.1), SIMD2(8.18, 22.24), SIMD2(7.5, 18.23), SIMD2(4.67, 4.97), SIMD2(4.07, 4.06), SIMD2(4.2, 4.1)]

    static let rauschen = """
    #pragma declaration
    float gv_hash(float2 p) { p = fract(p * float2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
    float gv_noise(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(gv_hash(i), gv_hash(i + float2(1, 0)), f.x), mix(gv_hash(i + float2(0, 1)), gv_hash(i + float2(1, 1)), f.x), f.y); }

    """
    static let alphaSchnitt = "#pragma body\nif (_output.color.a < 0.42) { discard_fragment(); }\n_output.color.a = 1.0;"

    init(welt: Welt) {
        self.welt = welt
        for m in [baumStoff, grasStoff, kronenStoff, hausStoff, bodenStoff, nahStoff] { m.lightingModel = .lambert; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8 }
        bodenStoff.diffuse.contents = Lader.bild("boden"); bodenStoff.diffuse.wrapS = .clamp; bodenStoff.diffuse.wrapT = .clamp
        bodenStoff.shaderModifiers = [.surface: Revier.rauschen + """
        #pragma body
        float3 wp = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float dist = length(_surface.position);
        float nah = 1.0 - smoothstep(60.0, 420.0, dist);
        float d1 = gv_noise(wp.xz * 0.55), d2 = gv_noise(wp.xz * 3.1), d3 = gv_noise(wp.xz * 13.0);
        float s = mix(1.0, 0.56 + 0.28 * d1 + 0.34 * d2 + 0.34 * d3, nah);
        _surface.diffuse.rgb *= s;
        """]
        baumStoff.diffuse.contents = Lader.bild("baum", "png"); grasStoff.diffuse.contents = Lader.bild("gras", "png")
        for m in [baumStoff, grasStoff] { m.isDoubleSided = true; m.shaderModifiers = [.fragment: Revier.alphaSchnitt]; m.blendMode = .replace }
        grasStoff.diffuse.wrapS = .clamp; grasStoff.diffuse.wrapT = .clamp
        kronenStoff.shaderModifiers = [.surface: Revier.rauschen + """
        #pragma body
        float3 wp = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float2 c = wp.xz / 8.5; float2 i = floor(c); float best = 9.0; float id = 0.0;
        for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { float2 o = float2(x, y); float2 q = o + float2(gv_hash(i + o), gv_hash(i + o + 17.0)) - fract(c); float d = dot(q, q); if (d < best) { best = d; id = gv_hash(i + o + 5.0); } }
        float fern = smoothstep(900.0, 3000.0, length(_surface.position));
        _surface.diffuse.rgb *= mix((1.25 - best * 1.05) * (0.72 + 0.5 * id), 0.86, fern);
        """]
        nahStoff.isDoubleSided = true; nahStoff.diffuse.contents = Lader.bild("blatt", "png"); nahStoff.shaderModifiers = [.fragment: Revier.alphaSchnitt]; nahStoff.blendMode = .replace
        hausStoff.isDoubleSided = true
        hausStoff.shaderModifiers = [.surface: Revier.rauschen + """
        #pragma body
        float3 wp = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float3 wn = (scn_frame.inverseViewTransform * float4(_surface.geometryNormal, 0.0)).xyz;
        float dist = length(_surface.position);
        float wand = step(abs(wn.y), 0.1) * (1.0 - smoothstep(350.0, 900.0, dist));
        float h = wp.x * wn.z - wp.z * wn.x;
        float2 f = abs(fract(float2(h / 3.1, wp.y / 2.8)) - 0.5);
        float belegt = step(0.34, gv_hash(floor(float2(h / 3.1, wp.y / 2.8)) + 3.0));
        float fen = wand * belegt * step(f.x, 0.15) * step(f.y, 0.21) * 0.8;
        _surface.diffuse.rgb *= 0.78 + 0.34 * gv_noise(wp.xz * 0.8 + wp.y);
        _surface.diffuse.rgb = mix(_surface.diffuse.rgb, float3(0.10, 0.11, 0.12), fen);
        """]
    }

    /// Einmaliger Aufbau (im Hintergrund aufrufen)
    func baue(_ fort: @escaping (Float, String) -> Void) {
        fort(0.05, "Gelände wird geformt"); gelaende()
        fort(0.45, "Häuser werden gebaut"); hausbau()
        fort(0.70, "Wald wächst"); wald(); kronendach(); nahbaeume()
        fort(1, "Bereit")
    }

    private func gelaende() {
        var teile = [SCNNode?](repeating: nil, count: 88)
        let w = welt, stoff = bodenStoff, l = NSLock()
        DispatchQueue.concurrentPerform(iterations: 88) { c in
            let x0 = Float(c % 11) * 1000, n0 = Float(c / 11) * 1000
            func netz(_ schritt: Float, _ schuerze: Float) -> SCNGeometry {
                var m = Netz(); let k = Int(1000 / schritt)
                for j in -1...(k + 1) { for i in -1...(k + 1) {
                    let ci = min(max(i, 0), k), cj = min(max(j, 0), k), x = x0 + Float(ci) * schritt, n = n0 + Float(cj) * schritt, rand = ci != i || cj != j
                    m.p.append(V3(x, w.hoehe(x, n) - (rand ? schuerze : 0), -n)); m.n.append(w.normale(x, n)); m.uv.append(SIMD2(x / Welt.breite, 1 - n / Welt.tiefe))
                } }
                let b = k + 3
                for j in 0..<(b - 1) { for i in 0..<(b - 1) { let a = UInt32(j * b + i); m.i += [a, a + 1, a + UInt32(b) + 1, a, a + UInt32(b) + 1, a + UInt32(b)] } }
                return m.geometrie(stoff)
            }
            let g = netz(10, 3); g.levelsOfDetail = [SCNLevelOfDetail(geometry: netz(40, 14), worldSpaceDistance: 1900)]
            let n = SCNNode(geometry: g); n.castsShadow = false; l.lock(); teile[c] = n; l.unlock()
        }
        teile.compactMap { $0 }.forEach(wurzel.addChildNode)
    }

    private func hausbau() {
        let roh = Lader.roh("haus"); var l = Leser(roh); let kopf = l.feld(UInt32.self, 704)
        for c in 0..<352 {
            let nq = Int(kopf[c * 2]), nt = Int(kopf[c * 2 + 1]), z0 = l.feld(Float.self, 1)[0]
            let bytes = l.feld(UInt8.self, nq * 36 + nt * 27); if nq + nt == 0 { continue }
            let ox = Float(c % 22) * 500 + 250, on = Float(c / 22) * 500 + 250; var m = Netz(); m.p.reserveCapacity(nq * 4 + nt * 3)
            func punkt(_ i: Int) -> V3 {
                func s(_ k: Int) -> Float { Float(Int16(bitPattern: UInt16(bytes[i + k]) | UInt16(bytes[i + k + 1]) << 8)) / 50 }
                return V3(ox + s(0), z0 + s(4), -(on + s(2)))
            }
            func flaeche(_ i: Int, _ k: Int) {
                let q = (0..<k).map { punkt(i + $0 * 9) }; let a = q[1] - q[0], b = q[2] - q[0]
                var nn = norm(V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)); if nn.y < -0.02 { nn = -nn }
                func lin(_ v: UInt8) -> Float { pow(Float(v) / 255, 2.2) }
                let f = SIMD4<Float>(lin(bytes[i + 6]), lin(bytes[i + 7]), lin(bytes[i + 8]), 1), e = UInt32(m.p.count)
                m.p += q; for _ in 0..<k { m.n.append(nn); m.f.append(f) }
                m.i += k == 4 ? [e, e + 1, e + 2, e, e + 2, e + 3] : [e, e + 1, e + 2]
            }
            for i in 0..<nq { flaeche(i * 36, 4) }; for i in 0..<nt { flaeche(nq * 36 + i * 27, 3) }
            let n = SCNNode(geometry: m.geometrie(hausStoff)); wurzel.addChildNode(n); haeuser.append((n, SIMD2(ox, on)))
        }
    }

    private func wald() {
        var l = Leser(Lader.roh("baum")); let zahl = l.feld(UInt32.self, 44 * 32)
        for c in 0..<(44 * 32) {
            let k = Int(zahl[c]), a = l.feld(UInt16.self, k * 3)
            baumListe[c] = (0..<k).map { i in let x = Float(a[i * 3]) / 5, n = Float(a[i * 3 + 1]) / 5; return (V3(x, welt.hoehe(x, n) - 0.2, -n), Int(a[i * 3 + 2] & 255), Float(a[i * 3 + 2] >> 8) / 100) }
        }
    }
    private func waldstueck(_ c: Int) -> SCNNode {
        var m = Netz(); let b: Float = 1 / 10
        for (i, t) in baumListe[c].enumerated() {
            let mass = Revier.mass[t.art], s = max(mass.x, mass.y) * 1.02 * t.s, h = mass.y * t.s, w = streu(c, i) * 3.1416, u0 = Float(t.art) * b + 0.002, u1 = u0 + b - 0.004
            for q in 0..<2 {
                let a = w + Float(q) * 1.5708, d = V3(cos(a), 0, sin(a)) * (s / 2), u = V3(0, s, 0), o = t.p + V3(0, h / 2 - s / 2, 0)
                m.viereck(o - d, o + d, o + d + u, o - d + u, norm(V3(-sin(a) * 0.35, 1, cos(a) * 0.35)), [SIMD2(u0, 0.498), SIMD2(u1, 0.498), SIMD2(u1, 0.002), SIMD2(u0, 0.002)])
            }
            if mass.y > 3 {
                let r = mass.x * 0.52 * t.s, e = V3(cos(w), 0, sin(w)) * r, g = V3(-sin(w), 0, cos(w)) * r, o = t.p + V3(0, h * (t.art == 5 || t.art == 6 ? 0.35 : 0.70), 0)
                m.viereck(o - e - g, o + e - g, o + e + g, o - e + g, V3(0, 1, 0), [SIMD2(u0, 0.998), SIMD2(u1, 0.998), SIMD2(u1, 0.502), SIMD2(u0, 0.502)])
            }
        }
        let n = SCNNode(geometry: m.geometrie(baumStoff)); return n
    }
    private func kronendach() {
        var l = Leser(Lader.roh("krone")); let k = l.u32(), a = l.feld(UInt16.self, k * 2); var da = Set<Int>(); for i in 0..<k { da.insert(Int(a[i * 2 + 1]) * 1000 + Int(a[i * 2])) }
        var netze: [Int: Netz] = [:]
        func ecke(_ i: Int, _ j: Int) -> V3 { let x = Float(i) * 20, n = Float(j) * 20; return V3(x, welt.hoehe(x, n) + 11.5 + 4.5 * streu(i, j), -n) }
        for q in 0..<k {
            let i = Int(a[q * 2]), j = Int(a[q * 2 + 1]), c = (j / 25) * 22 + i / 25, e = [ecke(i, j), ecke(i + 1, j), ecke(i + 1, j + 1), ecke(i, j + 1)], v = streu(i, j)
            let f = SIMD4<Float>(0.052 + 0.018 * v, 0.088 + 0.022 * v, 0.022, 1)
            netze[c, default: Netz()].viereck(e[0], e[1], e[2], e[3], V3(0, 1, 0), [], f)
            for (s, (dx, dy)) in [(0, -1), (1, 0), (0, 1), (-1, 0)].enumerated() where !da.contains((j + dy) * 1000 + i + dx) {
                let p = e[s], r = e[(s + 1) % 4], t = V3(0, -9.5, 0); netze[c, default: Netz()].viereck(p + t, r + t, r, p, norm(V3(Float(dx), 0.5, Float(-dy))), [], f * SIMD4(0.7, 0.7, 0.7, 1))
            }
        }
        kronenStoff.isDoubleSided = true
        for (c, m) in netze { let n = SCNNode(geometry: m.geometrie(kronenStoff)); n.castsShadow = false; wurzel.addChildNode(n); kronen.append((n, SIMD2(Float(c % 22) * 500 + 250, Float(c / 22) * 500 + 250))) }
    }
    /// Voll modellierte Baeume fuer die naechste Umgebung
    private func nahbaeume() {
        var l = Leser(Lader.roh("baumform")); let zahl = l.feld(UInt32.self, 10)
        for k in 0..<10 {
            let nq = Int(zahl[k]), a = l.feld(Float.self, nq * 32); var m = Netz(); m.p.reserveCapacity(nq * 4)
            for v in 0..<(nq * 4) {
                let o = v * 8; m.p.append(V3(a[o], a[o + 2], -a[o + 1])); m.n.append(norm(V3(a[o + 3], a[o + 5], -a[o + 4]) + V3(0, 0.35, 0)))
                let r = a[o + 6], t = a[o + 7]; m.uv.append(r < 0 ? SIMD2(0.5, 0.5) : [SIMD2<Float>(0, 0), SIMD2(1, 0), SIMD2(1, 1), SIMD2(0, 1)][v % 4])
                if r < 0 { m.f.append(SIMD4(0.085, 0.066, 0.05, 1)) } else {
                    let g: SIMD3<Float> = (k == 5 || k == 6) ? SIMD3(0.030, 0.062, 0.018) : k >= 7 ? SIMD3(0.16, 0.24, 0.045) : SIMD3(0.105, 0.17, 0.030)
                    let q = g * (0.35 + 0.95 * t) * (1.0 + 0.5 * r); m.f.append(SIMD4(q, 1))
                }
            }
            for q in 0..<nq { let e = UInt32(q * 4); m.i += [e, e + 1, e + 2, e, e + 2, e + 3] }
            formen.append(m.geometrie(nahStoff))
        }
        for _ in 0..<34 { let n = SCNNode(); n.isHidden = true; wurzel.addChildNode(n); nahKnoten.append(n); nahArt.append(-1) }
    }

    private func baeume(um p: V3, _ r: Float) -> [(p: V3, art: Int, s: Float)] {
        var a: [(p: V3, art: Int, s: Float)] = []
        let i0 = max(0, Int((p.x - r) / 250)), i1 = min(43, Int((p.x + r) / 250)), j0 = max(0, Int((-p.z - r) / 250)), j1 = min(31, Int((-p.z + r) / 250))
        guard i0 <= i1, j0 <= j1 else { return a }
        for j in j0...j1 { for i in i0...i1 { for t in baumListe[j * 44 + i] { let d = t.p - p; if d.x * d.x + d.z * d.z < r * r { a.append(t) } } } }
        return a
    }
    /// Naechster Baumwipfel, auf dem der Vogel landen kann
    func wipfel(_ p: V3, _ r: Float) -> V3? {
        var best: V3?, bd = r
        for t in baeume(um: p, r) where Revier.mass[t.art].y * t.s > 6 { let w = t.p + V3(0, Revier.mass[t.art].y * t.s * 0.965, 0), d = laenge(w - p); if d < bd { bd = d; best = w } }
        return best
    }

    /// Haelt Wald, Haeuser und Gras rund um den Vogel aktuell. Aufruf aus der Renderschleife.
    func aktualisiere(_ p: V3, agl: Float) {
        guard laenge(p - letzte) > 6 else { return }; letzte = p
        let q = SIMD2(p.x, -p.z), radius: Float = 950
        func abstand(_ m: SIMD2<Float>) -> Float { let d = m - q; return (d * d).sum().squareRoot() }
        for (n, m) in haeuser { n.isHidden = abstand(m) > 4300 }
        for (n, m) in kronen { n.isHidden = abstand(m) < radius - 380 }
        var soll = Set<Int>()
        for j in 0..<32 { for i in 0..<44 where abstand(SIMD2(Float(i) * 250 + 125, Float(j) * 250 + 125)) < radius && !baumListe[j * 44 + i].isEmpty { soll.insert(j * 44 + i) } }
        for (c, n) in baumKnoten where !soll.contains(c) { n.removeFromParentNode(); baumKnoten[c] = nil }
        for c in soll where baumKnoten[c] == nil {
            schloss.lock(); let neu = inArbeit.insert(c).inserted; schloss.unlock(); if !neu { continue }
            werk.async { [self] in let n = waldstueck(c); SCNTransaction.begin(); wurzel.addChildNode(n); SCNTransaction.commit(); schloss.lock(); fertig.append((c, n)); schloss.unlock() }
        }
        schloss.lock(); for (c, n) in fertig { if let alt = baumKnoten[c] { alt.removeFromParentNode() }; baumKnoten[c] = n; inArbeit.remove(c) }; fertig.removeAll()
        for (k, n) in grasFertig { gras[k] = n; grasInArbeit.remove(k) }; grasFertig.removeAll(); schloss.unlock()
        // Nahbaeume
        let nah = baeume(um: p, 70).sorted { laenge($0.p - p) < laenge($1.p - p) }.prefix(nahKnoten.count)
        for (k, n) in nahKnoten.enumerated() {
            if k < nah.count { let t = nah[k]; if nahArt[k] != t.art { n.geometry = formen[t.art]; nahArt[k] = t.art }; n.simdPosition = t.p; n.simdScale = V3(repeating: t.s); n.simdEulerAngles = V3(0, streu(Int(t.p.x * 5), Int(t.p.z * 5)) * 6.28, 0); n.isHidden = false } else { n.isHidden = true }
        }
        // Gras nur in Bodennaehe
        var grasSoll = Set<SIMD2<Int32>>()
        if agl < 45 { let gx = Int32(q.x / 9), gn = Int32(q.y / 9); for a in -4...4 { for b in -4...4 { grasSoll.insert(SIMD2(gx + Int32(a), gn + Int32(b))) } } }
        for (k, n) in gras where !grasSoll.contains(k) { n.removeFromParentNode(); gras[k] = nil }
        for k in grasSoll where gras[k] == nil && !grasInArbeit.contains(k) {
            grasInArbeit.insert(k); werk.async { [self] in let n = grasstueck(k); wurzel.addChildNode(n); schloss.lock(); grasFertig.append((k, n)); schloss.unlock() }
        }
    }
    private var fertig: [(Int, SCNNode)] = [], grasFertig: [(SIMD2<Int32>, SCNNode)] = []
    private func grasstueck(_ k: SIMD2<Int32>) -> SCNNode {
        var m = Netz(); let kx = Int(k.x), kn = Int(k.y)
        for i in 0..<620 {
            let x = (Float(kx) + streu(kx * 977 + i, kn)) * 9, n = (Float(kn) + streu(kx, kn * 977 + i)) * 9, b = welt.boden(x, n)
            guard b == .wiese || b == .sonst || b == .obst || b == .gebuesch || (b == .acker && i % 5 == 0) else { continue }
            let s = 0.10 + 0.15 * streu(i, kx + kn), w = streu(i * 7, kx) * 3.14, o = V3(x, welt.hoehe(x, n) - 0.02, -n), v = 1.7 + 0.9 * streu(i, kn * 3)
            for q in 0..<2 { let a = w + Float(q) * 1.57, d = V3(cos(a), 0, sin(a)) * s; m.viereck(o - d, o + d, o + d + V3(0, s * 1.5, 0), o - d + V3(0, s * 1.5, 0), V3(0, 1, 0), [SIMD2(0, 1), SIMD2(1, 1), SIMD2(1, 0), SIMD2(0, 0)], SIMD4(v, v, v * 0.9, 1)) }
        }
        let n = SCNNode(); if !m.p.isEmpty { n.geometry = m.geometrie(grasStoff) }; n.castsShadow = false; return n
    }
}
