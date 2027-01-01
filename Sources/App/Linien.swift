import SceneKit
import UIKit

/// Zaeune, Tore, Mauern, Hochsitze, Laternen und Freileitungen. Pfaehle dienen als Ansitz
final class Linien {
    private let welt: Welt; private var feld: [Int: [(V3, V3, Int)]] = [:], pfahl: [Int: [V3]] = [:], hoch: [V3] = [], lampe: [V3] = [], knoten: [Int: SCNNode] = [:], lichter: [(SCNNode, V3)] = []
    private var wurzel: SCNNode!, inArbeit = Set<Int>(), fertig: [(Int, SCNNode)] = []; private let schloss = NSLock(), werk = DispatchQueue(label: "linien", qos: .userInitiated)
    let stoff = SCNMaterial(), draht = SCNMaterial(), gitter = SCNMaterial(), schein = SCNMaterial(), lampenStoff = SCNMaterial()
    static let z: Float = 125, sicht: Float = 620
    private func fach(_ x: Float, _ n: Float) -> Int { Int(n / Linien.z) * 1000 + Int(x / Linien.z) }

    init(_ w: Welt) {
        welt = w; var l = Leser(Lader.roh("linien")); let a = l.u32(), b = l.u32(), c = l.u32(), s = l.feld(Float.self, a * 5), h = l.feld(Float.self, b * 2), t = l.feld(Float.self, c * 2); var da = Set<SIMD2<Int32>>()
        func p(_ x: Float, _ n: Float) -> V3 { V3(x, w.hoehe(x, n), -n) }
        for i in 0..<a {
            let q = (0..<5).map { s[i * 5 + $0] }, u = p(q[0], q[1]), v = p(q[2], q[3]), art = Int(q[4]), k = fach((q[0] + q[2]) / 2, (q[1] + q[3]) / 2); feld[k, default: []].append((u, v, art))
            if art < 2 || art == 4 || art >= 5 { for e in [u, v] where da.insert(SIMD2(Int32(e.x * 3), Int32(e.z * 3))).inserted { pfahl[fach(e.x, -e.z), default: []].append(e + V3(0, art == 5 ? 8.0 : art == 6 ? 27 : art == 1 ? 1.36 : 1.30, 0)) } }
        }
        hoch = (0..<b).map { p(h[$0 * 2], h[$0 * 2 + 1]) }; lampe = (0..<c).map { p(t[$0 * 2], t[$0 * 2 + 1]) }
        for e in hoch { pfahl[fach(e.x, -e.z), default: []].append(e + V3(0.55, 5.42, 0.55)) }
        for m in [stoff, draht, gitter, lampenStoff] { m.lightingModel = .lambert; m.isDoubleSided = true; m.diffuse.contents = Lader.bild("weiss", "png") }
        // Holz: uv.x zaehlt Maserung, uv.y laeuft laengs; Grau und Moos kommen aus dem Rauschen
        stoff.shaderModifiers = [.surface: Revier.rauschen + """
        #pragma body
        float2 uv = _surface.diffuseTexcoord; float n = gv_noise(float2(uv.x * 9.0, uv.y * 1.3)) * 0.6 + gv_noise(float2(uv.x * 31.0, uv.y * 3.1)) * 0.4;
        _surface.diffuse.rgb *= 0.62 + 0.72 * n; _surface.diffuse.rgb = mix(_surface.diffuse.rgb, _surface.diffuse.rgb * float3(0.70, 0.86, 0.52), smoothstep(0.55, 0.85, gv_noise(uv * 0.9 + 3.0)) * 0.6);
        """]
        // Draht: beide Ecken liegen uebereinander und werden je nach Abstand auf gut einen Bildpunkt gespreizt
        draht.shaderModifiers = [.geometry: """
        #pragma body
        float3 gvK = scn_frame.inverseViewTransform[3].xyz; float gvD = distance(gvK, _geometry.position.xyz);
        _geometry.position.y += sign(_geometry.normal.y) * clamp(gvD * 0.00042, 0.0016, 0.035); _geometry.normal = float3(0.0, 1.0, 0.0);
        """, .fragment: "#pragma body\nfloat gvD = length(_surface.position); if (gvD > 60.0 && fract(sin(dot(floor(_surface.position.xy * 40.0 + _surface.diffuseTexcoord.x), float2(12.9, 78.2))) * 43758.5) > 60.0 / gvD) { discard_fragment(); }"]
        gitter.blendMode = .replace; gitter.shaderModifiers = [.fragment: """
        #pragma body
        float2 gvU = _surface.diffuseTexcoord, gvQ = abs(fract(float2(gvU.x + gvU.y, gvU.x - gvU.y) / 0.11) - 0.5); float gvD = length(_surface.position);
        if (max(gvQ.x, gvQ.y) < 0.5 - clamp(0.035 + gvD * 0.0025, 0.035, 0.16) || gvD > 130.0) { discard_fragment(); }
        """]
        lampenStoff.emission.contents = UIColor(white: 0.5, alpha: 1); lampenStoff.setValue(NSNumber(value: Float(0)), forKey: "nacht"); lampenStoff.shaderModifiers = [.surface: "#pragma arguments\nfloat nacht;\n#pragma body\n_surface.emission = float4(0.0, 0.0, 0.0, 1.0); if (_surface.diffuseTexcoord.y > 50.0) { _surface.emission.rgb = float3(1.0, 0.72, 0.40) * nacht * 2.2; }"]
        schein.lightingModel = .constant; schein.blendMode = .add; schein.writesToDepthBuffer = false; schein.isDoubleSided = true; schein.diffuse.contents = UIColor.white; schein.setValue(NSNumber(value: Float(0)), forKey: "nacht")
        schein.shaderModifiers = [.fragment: "#pragma arguments\nfloat nacht;\n#pragma body\nfloat gvR = length(_surface.diffuseTexcoord); float gvS = _surface.diffuseTexcoord.y > 10.0 ? 0.0 : pow(max(0.0, 1.0 - gvR), 2.2); _output.color = float4(float3(1.0, 0.66, 0.34) * gvS * nacht * 0.34, 1.0);"]
    }
    private static let holz = SIMD4<Float>(0.215, 0.165, 0.115, 1), hell = SIMD4<Float>(0.40, 0.34, 0.26, 1), stahl = SIMD4<Float>(0.30, 0.32, 0.33, 1)
    /// Balken von a nach b mit rechteckigem Querschnitt
    private func balken(_ m: inout Netz, _ a: V3, _ b: V3, _ br: Float, _ h: Float, _ f: SIMD4<Float>, oben: V3 = V3(0, 1, 0), uvx: Float = 0, deckel: Bool = true) {
        func kreuz(_ u: V3, _ v: V3) -> V3 { let x: Float = u.y * v.z - u.z * v.y, y: Float = u.z * v.x - u.x * v.z, z: Float = u.x * v.y - u.y * v.x; return V3(x, y, z) }
        let d: V3 = norm(b - a), s: V3 = norm(kreuz(d, oben)), o: V3 = norm(kreuz(s, d)), sb: V3 = s * (br / 2), oh: V3 = o * (h / 2), e: [V3] = [sb - oh, sb + oh, oh - sb, V3(0, 0, 0) - sb - oh], L = laenge(b - a), n: [V3] = [s, o, V3(0, 0, 0) - s, V3(0, 0, 0) - o]
        for k in 0..<4 { let p = e[k], q = e[(k + 1) % 4]; m.viereck(a + p, b + p, b + q, a + q, n[k], [SIMD2(uvx, 0), SIMD2(uvx, L), SIMD2(uvx + 0.12, L), SIMD2(uvx + 0.12, 0)], f) }
        if deckel { m.viereck(b + e[0], b + e[1], b + e[2], b + e[3], d, [SIMD2(uvx, 0), SIMD2(uvx + 0.1, 0), SIMD2(uvx + 0.1, 0.1), SIMD2(uvx, 0.1)], f) }
    }
    private func leine(_ m: inout Netz, _ a: V3, _ b: V3, _ f: SIMD4<Float>) { let k = UInt32(m.p.count); m.p += [a, b, b, a]; m.n += [V3(0, -1, 0), V3(0, -1, 0), V3(0, 1, 0), V3(0, 1, 0)]; let u = a.x; m.uv += [SIMD2(u, 0), SIMD2(u, 1), SIMD2(u, 1), SIMD2(u, 0)]; m.f += [f, f, f, f]; m.i += [k, k + 1, k + 2, k, k + 2, k + 3] }

    private func stueck(_ c: Int) -> SCNNode {
        var h = Netz(), d = Netz(), g = Netz(), da = Set<SIMD2<Int32>>(); let auf = V3(0, 1, 0)
        for (i, (a, b, art)) in (feld[c] ?? []).enumerated() {
            let r = streu(i, c), q = V3(b.x - a.x, 0, b.z - a.z), e = norm(q), s = V3(-e.z, 0, e.x)
            func pfosten(_ p: V3, _ h0: Float, _ dick: Float, _ f: SIMD4<Float>) { if da.insert(SIMD2(Int32(p.x * 3), Int32(p.z * 3))).inserted { let w = streu(Int(p.x * 9), Int(p.z * 9)), neig = V3((w - 0.5) * 0.07, 0, (streu(Int(p.z * 7), 3) - 0.5) * 0.07); balken(&h, p - V3(0, 0.25, 0), p + neig + V3(0, h0, 0), dick, dick, f * (0.75 + 0.5 * w), oben: e, uvx: w * 9) } }
            switch art {
            case 0:
                pfosten(a, 1.27, 0.105, Linien.holz * 1.25); pfosten(b, 1.27, 0.105, Linien.holz * 1.25)
                for y in [0.42, 0.80, 1.14] as [Float] { leine(&d, a + V3(0, y, 0) + s * 0.055, b + V3(0, y + (r - 0.5) * 0.03, 0) + s * 0.055, SIMD4(0.24, 0.25, 0.25, 1)) }
            case 1:
                pfosten(a, 1.34, 0.13, Linien.hell); pfosten(b, 1.34, 0.13, Linien.hell)
                for (k, y) in ([0.45, 0.85, 1.22] as [Float]).enumerated() { let j = (streu(i, k) - 0.5) * 0.03; balken(&h, a + V3(0, y + j, 0) + s * 0.08, b + V3(0, y - j, 0) + s * 0.08, 0.028, 0.125, Linien.hell * (0.85 + 0.3 * streu(k, i)), oben: auf, uvx: r * 9 + Float(k), deckel: false) }
            case 2:
                let L = laenge(q), n = max(1, Int((L / 2.5).rounded())); for k in 0...n { let p = a + (b - a) * (Float(k) / Float(n)); pfosten(p, 1.55, 0.05, Linien.stahl) }
                g.viereck(a + V3(0, 0.05, 0), b + V3(0, 0.05, 0), b + V3(0, 1.5, 0), a + V3(0, 1.5, 0), s, [SIMD2(0, 0), SIMD2(L, 0), SIMD2(L, 1.45), SIMD2(0, 1.45)], SIMD4(0.20, 0.24, 0.22, 1))
            case 3: balken(&h, a + V3(0, 0.40, 0), b + V3(0, 0.40, 0), 0.26, 1.15, SIMD4(0.34, 0.31, 0.27, 1), uvx: r * 5)
            case 4:                                               // Weidetor aus Rohr
                pfosten(a, 1.42, 0.17, Linien.holz * 1.2); pfosten(b, 1.42, 0.17, Linien.holz * 1.2); let u = a + e * 0.14, v = b - e * 0.14, f = Linien.stahl * 1.5
                for y in [0.25, 0.48, 0.71, 0.94, 1.17] as [Float] { balken(&h, u + V3(0, y, 0), v + V3(0, y, 0), 0.035, 0.035, f, deckel: false) }; balken(&h, u + V3(0, 0.25, 0), u + V3(0, 1.17, 0), 0.04, 0.04, f, oben: e); balken(&h, v + V3(0, 0.25, 0), v + V3(0, 1.17, 0), 0.04, 0.04, f, oben: e); balken(&h, u + V3(0, 0.25, 0), v + V3(0, 1.17, 0), 0.03, 0.03, f, deckel: false)
            default:                                              // Freileitung mit Durchhang
                let gross = art == 6, hh: Float = gross ? 27 : 8
                for p in [a, b] where da.insert(SIMD2(Int32(p.x * 3), Int32(p.z * 3))).inserted {
                    if gross { for k in 0..<4 { let x: Float = k % 2 == 0 ? 2.4 : -2.4, z: Float = k < 2 ? 2.4 : -2.4; balken(&h, p + V3(x, -0.5, z), p + V3(x * 0.12, hh + 1.5, z * 0.12), 0.16, 0.16, Linien.stahl); for j in 0..<6 { let t0 = Float(j) / 6, t1 = Float(j + 1) / 6, m0 = 1 - 0.88 * t0, m1 = 1 - 0.88 * t1, x2 = k % 2 == 0 ? -x : x, z2 = k % 2 == 0 ? z : -z; balken(&h, p + V3(x * m0, t0 * hh, z * m0), p + V3(x2 * m1, t1 * hh, z2 * m1), 0.07, 0.07, Linien.stahl, deckel: false) } }; for y in [hh, hh - 5] { balken(&h, p + V3(0, y, 0) - s * 6, p + V3(0, y, 0) + s * 6, 0.22, 0.30, Linien.stahl) } }
                    else { balken(&h, p - V3(0, 0.6, 0), p + V3(0, hh, 0), 0.24, 0.24, Linien.holz); balken(&h, p + V3(0, hh - 0.3, 0) - s * 0.9, p + V3(0, hh - 0.3, 0) + s * 0.9, 0.09, 0.11, Linien.holz) }
                }
                let L = laenge(q), durch = L * 0.022, n = 10
                for w in (gross ? [-5.5, 0, 5.5] : [-0.8, 0, 0.8]) as [Float] { for y in gross ? [hh - 1, hh - 6] : [hh - 0.15] { for k in 0..<n { func o(_ t: Float) -> V3 { a + (b - a) * t + s * w + V3(0, y - durch * 4 * t * (1 - t), 0) }; leine(&d, o(Float(k) / Float(n)), o(Float(k + 1) / Float(n)), SIMD4(0.05, 0.05, 0.055, 1)) } } }
            }
        }
        let n = SCNNode(); if !h.p.isEmpty { n.addChildNode(SCNNode(geometry: h.geometrie(stoff))) }
        if !d.p.isEmpty { let k = SCNNode(geometry: d.geometrie(draht)); k.castsShadow = false; n.addChildNode(k) }; if !g.p.isEmpty { let k = SCNNode(geometry: g.geometrie(gitter)); k.castsShadow = false; n.addChildNode(k) }; return n
    }
    func baue(_ w: SCNNode) {
        wurzel = w
        // Hochsitze: vier Stangen, Leiter, Kanzel mit Dach
        var m = Netz(); let f = Linien.holz * 1.2
        for p in hoch {
            for k in 0..<4 { let x: Float = k % 2 == 0 ? 0.75 : -0.75, z: Float = k < 2 ? 0.75 : -0.75; balken(&m, p + V3(x * 1.35, -0.3, z * 1.35), p + V3(x, 5.2, z), 0.13, 0.13, f) }
            balken(&m, p + V3(-0.95, 3.3, 0), p + V3(0.95, 3.3, 0), 1.9, 0.08, f); balken(&m, p + V3(-1.1, 5.32, 0), p + V3(1.1, 5.32, 0), 2.3, 0.07, f * 0.6)
            for (a, b) in [(V3(-0.8, 3.85, 0.8), V3(0.8, 3.85, 0.8)), (V3(-0.8, 3.85, -0.8), V3(0.8, 3.85, -0.8)), (V3(0.8, 3.85, -0.8), V3(0.8, 3.85, 0.8))] { balken(&m, p + a, p + b, 0.04, 1.0, f * 1.15) }
            for x in [-0.28, 0.28] as [Float] { balken(&m, p + V3(-2.0, -0.2, x), p + V3(-0.85, 3.5, x), 0.08, 0.08, f) }; for k in 0..<10 { let t = Float(k) / 10 + 0.06, o = p + V3(-2.0 + 1.15 * t, -0.2 + 3.7 * t, 0); balken(&m, o - V3(0, 0, 0.3), o + V3(0, 0, 0.3), 0.05, 0.05, f, deckel: false) }
        }
        if !m.p.isEmpty { w.addChildNode(SCNNode(geometry: m.geometrie(stoff))) }
        // Laternen: Mast und Kopf, nachts Lichtkegel am Boden
        var faecher: [Int: [V3]] = [:]; for p in lampe { faecher[Int(-p.z / 400) * 1000 + Int(p.x / 400), default: []].append(p) }
        for (_, ps) in faecher {
            var l = Netz(), s = Netz(); var mi = V3(0, 0, 0)
            for p in ps {
                mi += p / Float(ps.count); balken(&l, p, p + V3(0, 5.2, 0), 0.10, 0.10, SIMD4(0.10, 0.12, 0.11, 1), oben: V3(1, 0, 0)); balken(&l, p + V3(-0.1, 5.2, 0), p + V3(0.65, 5.3, 0), 0.20, 0.10, SIMD4(0.14, 0.15, 0.15, 1))
                let k = p + V3(0.38, 5.13, 0); l.viereck(k + V3(-0.24, 0, -0.08), k + V3(0.24, 0, -0.08), k + V3(0.24, 0, 0.08), k + V3(-0.24, 0, 0.08), V3(0, -1, 0), [SIMD2(0, 99), SIMD2(1, 99), SIMD2(1, 99), SIMD2(0, 99)], SIMD4(0.9, 0.9, 0.85, 1))
                let R: Float = 9; func bo(_ x: Float, _ z: Float) -> V3 { V3(k.x + x, welt.hoehe(k.x + x, -(k.z + z)) + 0.07, k.z + z) }
                for i in 0..<3 { for j in 0..<3 { let g: Float = 2 * R / 3, x0 = Float(i) * g - R, x1 = x0 + g, z0 = Float(j) * g - R, z1 = z0 + g; s.viereck(bo(x0, z0), bo(x1, z0), bo(x1, z1), bo(x0, z1), V3(0, 1, 0), [SIMD2(x0 / R, z0 / R), SIMD2(x1 / R, z0 / R), SIMD2(x1 / R, z1 / R), SIMD2(x0 / R, z1 / R)]) } }
            }
            let a = SCNNode(geometry: l.geometrie(lampenStoff)), b = SCNNode(geometry: s.geometrie(schein)); b.castsShadow = false; b.renderingOrder = 50; b.isHidden = true; w.addChildNode(a); w.addChildNode(b); lichter.append((a, mi)); lichter.append((b, mi))
        }
    }
    private var nachtwert: Float = -1
    func nacht(_ n: Float) {
        if abs(n - nachtwert) < 0.01 { return }; nachtwert = n
        for m in [lampenStoff, schein] { m.setValue(NSNumber(value: n), forKey: "nacht") }
    }
    func aktualisiere(_ p: V3) {
        schloss.lock(); for (c, n) in fertig { inArbeit.remove(c); if knoten[c] == nil { knoten[c] = n; wurzel.addChildNode(n) } }; fertig.removeAll(); schloss.unlock()
        for (i, (n, m)) in lichter.enumerated() { let d = laenge(V3(m.x - p.x, 0, m.z - p.z)); n.isHidden = i % 2 == 0 ? d > 1100 : d > 1900 || nachtwert < 0.02 }
        let r = Int(Linien.sicht / Linien.z) + 1, cx = Int(p.x / Linien.z), cn = Int(-p.z / Linien.z)
        for (c, n) in knoten where abs(c % 1000 - cx) > r + 1 || abs(c / 1000 - cn) > r + 1 { n.removeFromParentNode(); knoten[c] = nil }
        for j in max(0, cn - r)...(cn + r) { for i in max(0, cx - r)...(cx + r) { let c = j * 1000 + i; if feld[c] != nil, knoten[c] == nil, inArbeit.insert(c).inserted { werk.async { [self] in let n = stueck(c); schloss.lock(); fertig.append((c, n)); schloss.unlock() } } } }
    }
    func sitze(_ p: V3, _ r: Float) -> [V3] {
        var a: [V3] = []; let k = Int(r / Linien.z) + 1, cx = Int(p.x / Linien.z), cn = Int(-p.z / Linien.z)
        for j in max(0, cn - k)...(cn + k) { for i in max(0, cx - k)...(cx + k) { for q in pfahl[j * 1000 + i] ?? [] where laenge(q - p) < r { a.append(q) } } }
        return a.sorted { laenge($0 - p) < laenge($1 - p) }.prefix(40).map { $0 }
    }
}
