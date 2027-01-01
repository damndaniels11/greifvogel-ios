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
        if tex == "uhu_farbe" { stoff.diffuse.contents = Lader.bild("uhu_farbe", "png"); stoff.shaderModifiers = [.fragment: Revier.alphaSchnitt] } else if !tex.isEmpty { stoff.diffuse.contents = Lader.bild("t_" + tex); } else { stoff.diffuse.contents = Lader.bild("weiss", "png") }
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
        else { let t = i == 1 ? "float3(0.20, 0.15, 0.13)" : i == 2 ? "float3(1.75, 1.95, 2.15)" : "float3(1.05, 0.62, 0.36)"; m.shaderModifiers = [.surface: "#pragma body\n_surface.diffuse.rgb *= \(t);"] }
        let a = clips.map { $0.map { g -> SCNGeometry in let k = g.copy() as! SCNGeometry; k.materials = [m]; return k } }; abarten[i] = a; return a
    }
}

/// Stellt alle Tiere der Tierwelt dar
final class Tierdarsteller {
    private var gestalt: [String: Tiergestalt] = [:], knoten: [SCNNode] = [], maus: SCNGeometry, wurzel: SCNNode
    private static let boden: [TierArt: String] = [.kaninchen: "kaninchen", .hase: "hase", .reh: "reh", .rehbock: "rehbock", .fuchs: "fuchs", .iltis: "iltis", .schaf: "schaf", .kuh: "kuh", .pferd: "pferd", .kraehe: "kraehe", .taube: "taube", .star: "star", .fasan: "fasan", .kroete: "kroete", .ente: "ente", .reiher: "reiher", .rotkehlchen: "rotkehlchen"]
    private static let flug: [TierArt: String] = [.kraehe: "kraehe_flug", .taube: "taube_flug", .star: "star_flug", .fasan: "fasan_flug", .ente: "ente_flug", .reiher: "reiher_flug", .rotkehlchen: "rotkehlchen_flug", .bussard: "bussard", .milan: "milan", .turmfalke: "turmfalke", .wanderfalke: "wanderfalke", .kauz: "kauz", .schleiereule: "schleiereule"]
    /// Schrittlaenge Gehen und Rennen, Sichtweite
    private static let mass: [TierArt: (Float, Float, Float)] = [.kaninchen: (0.45, 1.3, 320), .hase: (0.6, 2.4, 420), .reh: (1.0, 3.3, 800), .rehbock: (1.0, 3.3, 800), .fuchs: (0.75, 1.7, 600), .iltis: (0.34, 0.8, 300), .schaf: (0.85, 1.6, 800), .kuh: (1.5, 2.6, 1200), .pferd: (1.75, 3.2, 1200), .kraehe: (0.26, 0.3, 600), .taube: (0.2, 0.3, 500), .star: (0.1, 0.15, 350), .fasan: (0.35, 0.8, 450), .kroete: (0.05, 0.08, 120), .ente: (0.25, 0.3, 500), .reiher: (0.6, 0.8, 800), .rotkehlchen: (0.07, 0.1, 200)]

    init(_ w: SCNNode, maus m: SCNGeometry) {
        maus = m; wurzel = w; var l = Leser(Lader.roh("tiere")); for _ in 0..<l.u32() { let g = Tiergestalt(&l); gestalt[g.name] = g }
    }
    /// Alle Netze einmal vorab an die Grafikkarte geben, damit beim ersten Auftauchen nichts ruckelt
    var alleNetze: [SCNGeometry] { gestalt.values.flatMap { $0.clips.compactMap { $0.first } } }
    private func bild(_ n: Int, _ t: Float) -> Int { let f = t - t.rounded(.down); return min(n - 1, Int(f * Float(n))) }

    func stelle(_ tiere: [Tier], _ auge: V3, zeit: Float, fang: V3, kurs: Float) {
        while knoten.count < tiere.count { let k = SCNNode(); k.isHidden = true; wurzel.addChildNode(k); knoten.append(k) }
        for (i, t) in tiere.enumerated() {
            let k = knoten[i]; if !t.aktiv || t.tun == .imBau { if !k.isHidden { k.isHidden = true }; continue }
            let klein = t.art == .feldmaus || t.art == .waldmaus, d = laenge(t.ort - auge), weit: Float = klein ? 190 : Tierdarsteller.mass[t.art]?.2 ?? 1500
            if d > weit && t.tun != .gefangen { if !k.isHidden { k.isHidden = true }; continue }; if k.isHidden { k.isHidden = false }
            let eigen = Float(t.id % 89) / 89; var g: SCNGeometry?, hub: Float = 0
            if t.tun == .gefangen { k.simdPosition = fang + V3(0, klein ? -0.03 : -0.06, 0); k.simdOrientation = simd_quatf(angle: -kurs + 1.2, axis: [0, 1, 0]) * simd_quatf(angle: klein ? 0.3 : 1.35, axis: [0, 0, 1]) }
            if klein { g = maus; if t.tun != .gefangen { hub = t.tempo > 0 ? abs(sin(zeit * 17 + Float(i))) * 0.012 : 0 } }
            else if t.tun == .fliegt || t.tun == .hasst || t.tun == .kreist, let n = Tierdarsteller.flug[t.art], let f = gestalt[n] { g = t.schlag > 0.45 || f.clips.count < 2 ? f.clips[0][bild(f.clips[0].count, t.phase)] : f.clips[1][0] }
            else if let n = Tierdarsteller.boden[t.art], let f = gestalt[n] {
                let farbschlag = t.art == .kuh ? max(0, t.weide) % 3 : t.art == .pferd ? t.id % 4 : 0, c = farbschlag == 0 ? f.clips : f.abart(farbschlag), m = Tierdarsteller.mass[t.art]!
                if t.tun == .gefangen { g = c[1][0] }
                else if t.tempo > 0.08 { let rennt = c.count > 3 && t.tempo > max(2, Tierdaten.alle[t.art]!.gehen * 2.2), q = c[rennt ? 3 : 2]; g = q[bild(q.count, t.phase / (rennt ? m.1 : m.0) + eigen)] }
                else if t.tun == .erstarrt || t.tun == .sitzt { g = c[1][bild(c[1].count, zeit / 4.5 + eigen)] }
                else { let vogel = Tierdaten.alle[t.art]!.fliegt > 0, p = zeit / (vogel ? 1.5 + eigen : 3.4 + eigen) + eigen * 7, ruht = vogel && Int(p) % 3 == 2; g = ruht ? c[1][bild(c[1].count, p)] : c[0][bild(c[0].count, p)] }
            }
            if let n = g, k.geometry !== n { k.geometry = n }
            if t.tun != .gefangen {
                let gr: Float = t.art == .kaninchen ? 0.78 + 0.16 * eigen : 0.93 + 0.14 * eigen; k.simdScale = V3(repeating: gr)
                k.simdPosition = [t.x, t.y + hub + (klein ? 0.004 : 0), -t.n]; k.simdOrientation = simd_quatf(angle: -t.blick, axis: [0, 1, 0]) * simd_quatf(angle: t.neig, axis: [1, 0, 0]) * simd_quatf(angle: -t.quer, axis: [0, 0, 1])
            }
            let s = d < 90; if k.castsShadow != s { k.castsShadow = s }
        }
    }
}
