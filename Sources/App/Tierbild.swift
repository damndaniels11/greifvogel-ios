import SceneKit
import UIKit

/// Eine Tiergestalt als Daumenkino: je Bewegung eine Folge fertiger Netze, die sich alle Tiere der Art teilen
final class Tiergestalt {
    let name: String; var clips: [[SCNGeometry]] = []
    let stoff = SCNMaterial(); private var abarten: [Int: [[SCNGeometry]]] = [:]
    init(_ l: inout Leser) {
        func text(_ l: inout Leser) -> String { let n = l.u32(), b = l.feld(UInt8.self, 24); return String(decoding: b[0..<n], as: UTF8.self) }
        name = text(&l); let tex = text(&l), nv = l.u32(), ni = l.u32(), nc = l.u32(), sk = l.feld(Float.self, 1)[0], bilder = (0..<nc).map { _ in l.u32() }
        let idx = l.feld(UInt32.self, ni), weld = l.feld(UInt32.self, nv); var uv = l.feld(Float.self, nv * 2); let col = l.feld(Float.self, nv * 3); for k in 0..<nv { uv[k * 2 + 1] = 1 - uv[k * 2 + 1] }
        stoff.lightingModel = .lambert; stoff.isDoubleSided = true; stoff.diffuse.mipFilter = .linear; stoff.diffuse.maxAnisotropy = 4
        if !tex.isEmpty { stoff.diffuse.contents = Lader.bild("t_" + tex); } else { stoff.diffuse.contents = Lader.bild("weiss", "png") }
        func roh(_ a: [Float], _ s: SCNGeometrySource.Semantic, _ k: Int, _ n: Int) -> SCNGeometrySource { a.withUnsafeBytes { SCNGeometrySource(data: Data($0), semantic: s, vectorCount: n, usesFloatComponents: true, componentsPerVector: k, bytesPerComponent: 4, dataOffset: 0, dataStride: 4 * k) } }
        let qu = roh(uv, .texcoord, 2, nv), qc = roh(col, .color, 3, nv), el = SCNGeometryElement(indices: idx, primitiveType: .triangles), nw = Int(weld.max() ?? 0) + 1
        for n in bilder {
            var c: [SCNGeometry] = []
            for _ in 0..<n {
                let q = l.feld(Int16.self, nv * 3); var p = [Float](repeating: 0, count: nv * 3); for k in p.indices { p[k] = Float(q[k]) * sk }
                var nn = [V3](repeating: V3(0, 0, 0), count: nw)
                var t = 0; while t < ni {
                    let a = Int(idx[t]), b = Int(idx[t + 1]), d = Int(idx[t + 2]), pa = V3(p[a * 3], p[a * 3 + 1], p[a * 3 + 2]), e = V3(p[b * 3], p[b * 3 + 1], p[b * 3 + 2]) - pa, f = V3(p[d * 3], p[d * 3 + 1], p[d * 3 + 2]) - pa
                    let m = V3(e.y * f.z - e.z * f.y, e.z * f.x - e.x * f.z, e.x * f.y - e.y * f.x); nn[Int(weld[a])] += m; nn[Int(weld[b])] += m; nn[Int(weld[d])] += m; t += 3
                }
                var no = [Float](repeating: 0, count: nv * 3); for k in 0..<nv { let m = norm(nn[Int(weld[k])]); no[k * 3] = m.x; no[k * 3 + 1] = m.y; no[k * 3 + 2] = m.z }
                let g = SCNGeometry(sources: [roh(p, .vertex, 3, nv), roh(no, .normal, 3, nv), qu, qc], elements: [el]); g.materials = [stoff]; c.append(g)
            }
            clips.append(c)
        }
    }
    /// Farbschlaege einer Art (Rappe, Schimmel, schwarzbunte Kuh)
    func abart(_ i: Int) -> [[SCNGeometry]] {
        if i == 0 { return clips }; if let a = abarten[i] { return a }
        let m = stoff.copy() as! SCNMaterial
        if name == "kuh" { m.shaderModifiers = [.surface: i == 1 ? "#pragma body\nfloat gvB = smoothstep(1.25, 1.7, _surface.diffuse.r / max(_surface.diffuse.b, 0.01)); _surface.diffuse.rgb = mix(_surface.diffuse.rgb, float3(0.018, 0.016, 0.015) + _surface.diffuse.ggg * 0.12, gvB);" : "#pragma body\n_surface.diffuse.rgb = float3(0.30, 0.155, 0.06) * (0.5 + 1.1 * dot(_surface.diffuse.rgb, float3(0.33)));"] }
        else if name.hasPrefix("rotkehlchen") { let t = i == 1 ? "float3(0.34, 0.215, 0.12)" : "float3(0.40, 0.30, 0.18)"; m.shaderModifiers = [.surface: "#pragma body\nfloat gvL = dot(_surface.diffuse.rgb, float3(0.33)); _surface.diffuse.rgb = \(t) * (0.35 + 2.2 * gvL) * (0.75 + 0.5 * step(0.5, fract(_surface.diffuseTexcoord.x * 37.0)));"] }
        else { let t = i == 1 ? "float3(0.20, 0.15, 0.13)" : i == 2 ? "float3(1.75, 1.95, 2.15)" : "float3(1.05, 0.62, 0.36)"; m.shaderModifiers = [.surface: "#pragma body\n_surface.diffuse.rgb *= \(t);"] }
        let a = clips.map { $0.map { g -> SCNGeometry in let k = g.copy() as! SCNGeometry; k.materials = [m]; return k } }; abarten[i] = a; return a
    }
}

/// Stellt alle Tiere der Tierwelt dar
final class Tierdarsteller {
    private var gestalt: [String: Tiergestalt] = [:], knoten: [SCNNode] = [], eigenbau: [TierArt: SCNGeometry] = [:], wurzel: SCNNode, bild = 0
    private var greife: [Int: Vogel] = [:], zweige: [Int: SCNNode] = [:]
    private lazy var zweigform: SCNGeometry = { let c = SCNCylinder(radius: 0.016, height: 0.85), m = SCNMaterial(); m.lightingModel = .lambert; m.diffuse.contents = Lader.bild("rinde"); c.radialSegmentCount = 8; c.materials = [m]; return c }()
    /// Schlafende Voegel sitzen auf einem kurzen Seitenzweig
    private func zweig(_ i: Int, _ t: Tier, _ d: Float) {
        let an = t.aktiv && t.tun == .schlaeft && d < 90; guard an || zweige[i] != nil else { return }
        let k = zweige[i] ?? { let n = SCNNode(geometry: zweigform); wurzel.addChildNode(n); zweige[i] = n; return n }(); if k.isHidden == an { k.isHidden = !an }
        if an { k.simdPosition = t.ort - V3(0, 0.014, 0); k.simdOrientation = simd_quatf(angle: -t.blick, axis: [0, 1, 0]) * simd_quatf(angle: 1.52, axis: [0, 0, 1]) }
    }
    private static let boden: [TierArt: String] = [.kaninchen: "kaninchen", .hase: "hase", .reh: "reh", .rehbock: "rehbock", .fuchs: "fuchs", .iltis: "iltis", .schaf: "schaf", .kuh: "kuh", .pferd: "pferd", .kraehe: "kraehe", .taube: "taube", .star: "star", .fasan: "fasan", .kroete: "kroete", .ente: "ente", .reiher: "reiher", .rotkehlchen: "rotkehlchen", .sperling: "rotkehlchen", .lerche: "rotkehlchen", .ratte: "ratte", .igel: "igel", .hoernchen: "hoernchen", .fisch: "fisch", .aas: "hase", .schwalbe: "schwalbe_flug"]
    private static let flug: [TierArt: String] = [.kraehe: "kraehe_flug", .taube: "taube_flug", .star: "star_flug", .fasan: "fasan_flug", .ente: "ente_flug", .reiher: "reiher_flug", .rotkehlchen: "rotkehlchen_flug", .sperling: "rotkehlchen_flug", .lerche: "rotkehlchen_flug", .schwalbe: "schwalbe_flug"]
    /// Greife und Eulen werden Feder fuer Feder gebaut wie der gespielte Vogel
    static let greifart: [TierArt: String] = [.bussard: "maeusebussard", .milan: "rotmilan", .turmfalke: "turmfalke", .wanderfalke: "wanderfalke", .kauz: "waldkauz", .schleiereule: "schleiereule", .sbussard: "maeusebussard", .sturmfalke: "turmfalke", .swaldohreule: "waldohreule"]
    /// Schrittlaenge Gehen und Rennen, Sichtweite
    private static let mass: [TierArt: (Float, Float, Float)] = [.kaninchen: (0.45, 1.3, 320), .hase: (0.6, 2.4, 420), .reh: (1.0, 3.3, 800), .rehbock: (1.0, 3.3, 800), .fuchs: (0.75, 1.7, 600), .iltis: (0.34, 0.8, 300), .schaf: (0.85, 1.6, 800), .kuh: (1.5, 2.6, 1200), .pferd: (1.75, 3.2, 1200), .kraehe: (0.26, 0.3, 600), .taube: (0.2, 0.3, 500), .star: (0.1, 0.15, 350), .fasan: (0.35, 0.8, 450), .kroete: (0.05, 0.08, 120), .ente: (0.25, 0.3, 500), .reiher: (0.6, 0.8, 800), .rotkehlchen: (0.07, 0.1, 200), .sperling: (0.07, 0.1, 260), .lerche: (0.1, 0.16, 300), .ratte: (0.16, 0.5, 260), .igel: (0.13, 0.2, 280), .hoernchen: (0.45, 0.8, 320), .fisch: (0.3, 0.5, 260), .aas: (1, 1, 600), .schwalbe: (1, 1, 450), .libelle: (1, 1, 110), .regenwurm: (1, 1, 70), .wespennest: (1, 1, 220)]

    init(_ w: SCNNode, maus m: SCNGeometry) {
        wurzel = w; var l = Leser(Lader.roh("tiere")); for _ in 0..<l.u32() { let g = Tiergestalt(&l); gestalt[g.name] = g }
        eigenbau = [.feldmaus: m, .waldmaus: m, .libelle: Tierdarsteller.libelle(), .regenwurm: Tierdarsteller.wurm(), .wespennest: Tierdarsteller.nest()]
    }
    /// Greife der Tierwelt schon beim Laden anlegen
    func greifeAnlegen(_ tiere: [Tier]) {
        for (i, t) in tiere.enumerated() { if let a = Tierdarsteller.greifart[t.art], greife[i] == nil { let schlafend = Tierdaten.schlaefer.contains(t.art), v = Vogel(Vogelform.fuer(a, fein: false), sitzt: schlafend, saat: UInt64(i + 3), bilder: 3); v.knoten.isHidden = true; var f = Flug(pos: V3(0, 0, 0), kurs: 0); f.lage = schlafend ? .ansitz : .flug; v.rechne(v.bewegung.schritt(f, 0.01)); v.zeige(); wurzel.addChildNode(v.knoten); greife[i] = v } }
    }
    private static func stoff(_ rau: Float = 0.5) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = Lader.bild("weiss", "png"); m.roughness.contents = NSNumber(value: rau); m.metalness.contents = NSNumber(value: 0); m.isDoubleSided = true; return m }
    private static func rohr(_ m: inout Netz, _ p: [V3], _ r: [Float], _ f: (Int) -> SIMD4<Float>) {
        let k = 7; for (i, q) in p.enumerated() { let d = norm(p[min(p.count - 1, i + 1)] - p[max(0, i - 1)]), s = norm(V3(d.z, 0.001, -d.x)), o = V3(s.y * d.z - s.z * d.y, s.z * d.x - s.x * d.z, s.x * d.y - s.y * d.x); for j in 0..<k { let w = Float(j) / Float(k) * 6.2832, n = s * cos(w) + o * sin(w); m.p.append(q + n * r[i]); m.n.append(n); m.uv.append(SIMD2(0, 0)); m.f.append(f(i)) } }
        for i in 0..<(p.count - 1) { for j in 0..<k { let a = UInt32(i * k + j), b = UInt32(i * k + (j + 1) % k), c = UInt32(k), e = UInt32(m.p.count - p.count * k); m.i += [e + a, e + b, e + b + c, e + a, e + b + c, e + a + c] } }
    }
    private static func libelle() -> SCNGeometry {
        var m = Netz(); let blau = SIMD4<Float>(0.05, 0.22, 0.42, 1), gruen = SIMD4<Float>(0.08, 0.26, 0.10, 1)
        rohr(&m, (0..<12).map { V3(0, 0, -0.030 + Float($0) * 0.0068) }, [0.0018, 0.0042, 0.0045, 0.0050, 0.0050, 0.0026, 0.0020, 0.0019, 0.0019, 0.0020, 0.0022, 0.0008]) { $0 < 5 ? gruen : $0 % 2 == 0 ? blau : SIMD4(0.02, 0.03, 0.04, 1) }
        for s: Float in [1, -1] { for (z, w) in [(Float(-0.013), Float(-0.10)), (-0.006, 0.14)] { let o = V3(0, 0.004, z), d = norm(V3(s, 0.16, w)), q = V3(0, 0, 0.0052); m.viereck(o - q * 0.3, o + d * 0.046 - q, o + d * 0.048 + q * 0.6, o + q, V3(0, 1, 0), [SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0)], SIMD4(0.55, 0.60, 0.62, 1)) } }
        return m.geometrie(stoff(0.3))
    }
    private static func wurm() -> SCNGeometry {
        var m = Netz(); rohr(&m, (0..<16).map { let t = Float($0) / 15; return V3(sin(t * 5) * 0.016, 0.0035, (t - 0.5) * 0.12) }, (0..<16).map { $0 == 0 || $0 == 15 ? 0.0010 : 0.0032 }) { i in let g: Float = i == 4 || i == 5 ? 1.35 : 0.9 + 0.1 * Float(i % 2); return SIMD4(0.36 * g, 0.17 * g, 0.14 * g, 1) }; return m.geometrie(stoff(0.25))
    }
    /// Erdnest: aufgeworfener Huegel mit Flugloch und schwirrenden Wespen
    private static func nest() -> SCNGeometry {
        var m = Netz(); let n = 18; func h(_ r: Float, _ w: Float) -> Float { 0.10 * max(0, 1 - r * r / 0.10) - 0.10 * max(0, 1 - r / 0.045) + 0.010 * sin(w * 5 + r * 60) }
        for i in 0..<9 { for j in 0..<n { let r = Float(i) * 0.042, w = Float(j) / Float(n) * 6.2832; m.p.append(V3(cos(w) * r, h(r, w), sin(w) * r)); m.n.append(norm(V3(cos(w) * 0.5, 1, sin(w) * 0.5))); m.uv.append(SIMD2(0, 0)); let g = 0.7 + 0.5 * streu(i, j), t: Float = r < 0.03 ? 0.12 : 1; m.f.append(SIMD4(0.17 * g * t, 0.115 * g * t, 0.070 * g * t, 1)) } }
        for i in 0..<8 { for j in 0..<n { let a = UInt32(i * n + j), b = UInt32(i * n + (j + 1) % n), c = UInt32(n); m.i += [a, b, b + c, a, b + c, a + c] } }
        for i in 0..<14 { let o = V3((streu(i, 1) - 0.5) * 0.5, 0.05 + 0.35 * streu(i, 2), (streu(i, 3) - 0.5) * 0.5); m.viereck(o, o + V3(0.014, 0, 0.002), o + V3(0.014, 0.005, 0.002), o + V3(0, 0.005, 0), V3(0, 1, 0), [SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0)], i % 2 == 0 ? SIMD4(0.62, 0.42, 0.03, 1) : SIMD4(0.03, 0.025, 0.02, 1)) }
        return m.geometrie(stoff(0.9))
    }
    /// Alle Netze einmal vorab an die Grafikkarte geben, damit beim ersten Auftauchen nichts ruckelt
    var alleNetze: [SCNGeometry] { gestalt.values.flatMap { $0.clips.flatMap { $0 } } + Array(eigenbau.values) }
    private func bild(_ n: Int, _ t: Float) -> Int { let f = t - t.rounded(.down); return min(n - 1, Int(f * Float(n))) }

    /// Gefangene Beute haengt an den Faengen `fang` des Vogels mit Kurs `kurs`
    func stelle(_ tiere: [Tier], _ auge: V3, zeit: Float, dt: Float, fang: V3, kurs: Float, blick: V3) {
        while knoten.count < tiere.count { let k = SCNNode(); k.isHidden = true; wurzel.addChildNode(k); knoten.append(k) }
        bild &+= 1; var arbeit: [(Vogel, Haltung)] = []
        for (i, t) in tiere.enumerated() {
            if Tierdaten.schlaefer.contains(t.art) { zweig(i, t, laenge(t.ort - auge)) }
            if let v = greife[i] { greif(i, t, v, auge, dt, fang, kurs, blick, &arbeit); continue }
            let k = knoten[i]; if !t.aktiv || t.tun == .imBau { if !k.isHidden { k.isHidden = true }; continue }
            let klein = t.art == .feldmaus || t.art == .waldmaus, d = laenge(t.ort - auge), weit: Float = klein ? 190 : Tierdarsteller.mass[t.art]?.2 ?? 1500, haengt = t.tun == .gefangen || t.tun == .uebergeben
            if d > weit && !haengt { if !k.isHidden { k.isHidden = true }; continue }; if k.isHidden { k.isHidden = false }
            let eigen = Float(t.id % 89) / 89; var g: SCNGeometry? = nil, hub: Float = 0
            if haengt { let p = t.tun == .gefangen ? fang : t.ort; k.simdPosition = p + V3(0, klein ? -0.03 : t.art == .igel ? -0.05 : -0.06, 0); k.simdOrientation = simd_quatf(angle: -kurs + (t.art == .fisch ? 0 : 1.2), axis: [0, 1, 0]) * simd_quatf(angle: klein || t.art == .fisch ? 0.3 : 1.35, axis: [0, 0, 1]) }
            if let e = eigenbau[t.art] { g = e; if klein, !haengt { hub = t.tempo > 0 ? abs(sin(zeit * 17 + Float(i))) * 0.012 : 0 }; if t.art == .wespennest { hub = 0.01 } }
            else if t.tun == .fliegt || t.tun == .hasst || t.tun == .kreist || t.tun == .singt, let n = Tierdarsteller.flug[t.art], let f = gestalt[n] { let c = t.art == .sperling ? f.abart(1) : t.art == .lerche ? f.abart(2) : f.clips; g = t.schlag > 0.45 || c.count < 2 ? c[0][bild(c[0].count, t.phase)] : c[1][0] }
            else if let n = Tierdarsteller.boden[t.art], let f = gestalt[n] {
                let farbschlag = t.art == .kuh ? max(0, t.weide) % 3 : t.art == .pferd ? t.id % 4 : t.art == .sperling ? 1 : t.art == .lerche ? 2 : 0, c = farbschlag == 0 ? f.clips : f.abart(farbschlag), m = Tierdarsteller.mass[t.art]!
                if haengt || t.tun == .schlaeft || t.art == .aas { g = c[1][0] }
                else if t.art == .fisch { g = c[0][bild(c[0].count, zeit * (0.8 + t.tempo) + eigen)] }
                else if t.tempo > 0.08 { let rennt = c.count > 3 && t.tempo > max(t.art == .igel ? 0.6 : 2, Tierdaten.alle[t.art]!.gehen * 2.2), q = c[rennt ? 3 : min(2, c.count - 1)]; g = q[bild(q.count, t.phase / (rennt ? m.1 : m.0) + eigen)] }
                else if t.tun == .erstarrt || t.tun == .sitzt { g = c[1][bild(c[1].count, zeit / 4.5 + eigen)] }
                else { let vogel = Tierdaten.alle[t.art]!.fliegt > 0, p = zeit / (vogel ? 1.5 + eigen : 3.4 + eigen) + eigen * 7, ruht = vogel && Int(p) % 3 == 2; g = ruht ? c[1][bild(c[1].count, p)] : c[0][bild(c[0].count, p)] }
            }
            if let n = g, k.geometry !== n { k.geometry = n }
            let gr: Float = t.art == .kaninchen ? 0.78 + 0.16 * eigen : t.art == .sperling ? 1.05 : t.art == .lerche ? 1.25 : t.art == .waldmaus ? 1.05 : t.art == .wespennest ? 0.62 : 0.93 + 0.14 * eigen; if k.simdScale.x != gr { k.simdScale = V3(repeating: gr) }
            if !haengt {
                k.simdPosition = [t.x, t.y + hub + (klein ? 0.004 : t.art == .aas ? 0.045 : 0), -t.n]; k.simdOrientation = simd_quatf(angle: -t.blick, axis: [0, 1, 0]) * simd_quatf(angle: t.neig, axis: [1, 0, 0]) * simd_quatf(angle: t.art == .aas ? 1.5 : -t.quer, axis: [0, 0, 1])
            }
            let s = d < 70; if k.castsShadow != s { k.castsShadow = s }
        }
        if arbeit.count == 1 { arbeit[0].0.rechne(arbeit[0].1) } else if arbeit.count > 1 { let a = arbeit; DispatchQueue.concurrentPerform(iterations: a.count) { a[$0].0.rechne(a[$0].1) } }
        for (i, v) in greife where !v.knoten.isHidden { v.zeige(tiere[i].tun == .gefangen ? 0.98 : 1) }
    }
    private func greif(_ i: Int, _ t: Tier, _ v: Vogel, _ auge: V3, _ dt: Float, _ fang: V3, _ kurs: Float, _ blick: V3, _ arbeit: inout [(Vogel, Haltung)]) {
        let d = laenge(t.ort - auge), aus = !t.aktiv || (d > 1500 && t.tun != .gefangen); if v.knoten.isHidden != aus { v.knoten.isHidden = aus }; if aus { return }
        var f = Flug(pos: t.ort, kurs: t.blick); f.steh = v.form.art.steh; f.v = t.tempo; f.quer = t.quer; f.gamma = t.neig; f.schlagPhase = t.phase; f.schlagKraft = t.tun == .kreist || t.tun == .fliegt ? t.schlag : 0; f.schlagWeite = 0.85
        switch t.tun {
        case .schlaeft: f.lage = .ansitz; f.pos.y += f.steh
        case .gefangen, .uebergeben: f.lage = .ansitz; f.pos = t.tun == .gefangen ? fang - V3(0, 0.08, 0) : t.ort; f.kurs = kurs + 0.6
        default: f.lage = .flug }
        let takt = t.tun == .schlaeft ? (d < 40 ? 2 : 12) : d < 70 ? 1 : d < 250 ? 2 : 5, h = v.bewegung.schritt(f, dt, erregt: t.schlag > 0.2 && t.tun == .schlaeft ? 1 : 0, ziel: t.tun == .schlaeft && t.schlag > 0.2 ? blick : nil)
        if (bild + i) % takt == 0 || v.knoten.geometry == nil { arbeit.append((v, h)) }; let s = d < 90; if v.knoten.castsShadow != s { v.knoten.castsShadow = s }
    }
}
