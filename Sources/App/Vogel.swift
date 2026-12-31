import SceneKit
import UIKit

/// Vogel aus dem Museumsscan: Koerpernetz plus Federkarten, beide am selben Fluegelskelett
final class Vogel {
    let knoten = SCNNode()
    private let modell = SCNNode(), schwanz = SCNNode(), beine = SCNNode()
    private var arme: [SCNNode] = [], haende: [SCNNode] = []
    private struct Gelenk { let sg: Float, s: SIMD3<Float>, w: SIMD3<Float>, psi: Float, th: Float }
    private let gelenke = [Gelenk(sg: 1, s: [0.135, -0.05, 0.41], w: [0.287, -0.19, 0.47], psi: 20, th: 12), Gelenk(sg: -1, s: [-0.065, -0.03, 0.41], w: [-0.23, -0.07, 0.47], psi: 40, th: 20)]
    private static let daten = Lader.roh("vogel"), farbe = Lader.bild("vogel_farbe"), relief = Lader.bild("vogel_normal"), feder = Lader.bild("feder", "png")

    init() {
        // Modellraum (x, y hinten, z oben) -> SceneKit (Blick nach -z)
        modell.simdOrientation = simd_quatf(angle: .pi, axis: [0, 1, 0]) * simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        let mitte = SCNNode(); mitte.simdPosition = [-0.036, -0.05, -0.33]; modell.addChildNode(mitte); knoten.addChildNode(modell)
        for g in gelenke { let a = SCNNode(), h = SCNNode(); a.simdPosition = g.s; h.simdPosition = g.w - g.s; mitte.addChildNode(a); a.addChildNode(h); arme.append(a); haende.append(h) }
        schwanz.simdPosition = [0.04, 0.27, 0.33]; beine.simdPosition = [0, 0, 0.21]; mitte.addChildNode(schwanz); mitte.addChildNode(beine)
        let rumpf = SCNNode(); mitte.addChildNode(rumpf)
        let knochen = [rumpf, arme[0], haende[0], arme[1], haende[1], schwanz, beine]
        let orte: [SIMD3<Float>] = [[0, 0, 0], gelenke[0].s, gelenke[0].w, gelenke[1].s, gelenke[1].w, schwanz.simdPosition, beine.simdPosition]
        let invers = orte.map { NSValue(scnMatrix4: SCNMatrix4MakeTranslation(-$0.x, -$0.y, -$0.z)) }

        var l = Leser(Vogel.daten); let np = l.u32(), ni = l.u32(), nf = l.u32(), na = l.u32()
        func haut(_ x: [Float], _ g: SCNGeometry, _ n: Int) -> SCNNode {
            var gew: [Float] = [], idx: [UInt16] = []; gew.reserveCapacity(n * 4); idx.reserveCapacity(n * 4)
            for i in 0..<n {
                let arm = x[i * 5], hand = min(x[i * 5 + 1], arm), links = x[i * 5 + 2] > 0.5, t = x[i * 5 + 3], b = x[i * 5 + 4] * (1 - arm)
                let rest = max(0, 1 - arm - t - b), dritte: (Float, UInt16) = t >= b ? (t, 5) : (b, 6), summe = max(1e-4, rest + arm + dritte.0)
                gew += [rest / summe, (arm - hand) / summe, hand / summe, dritte.0 / summe]; idx += [0, links ? 1 : 3, links ? 2 : 4, dritte.1]
            }
            let gq = gew.withUnsafeBytes { SCNGeometrySource(data: Data($0), semantic: .boneWeights, vectorCount: n, usesFloatComponents: true, componentsPerVector: 4, bytesPerComponent: 4, dataOffset: 0, dataStride: 16) }
            let iq = idx.withUnsafeBytes { SCNGeometrySource(data: Data($0), semantic: .boneIndices, vectorCount: n, usesFloatComponents: false, componentsPerVector: 4, bytesPerComponent: 2, dataOffset: 0, dataStride: 8) }
            let k = SCNNode(geometry: g); k.skinner = SCNSkinner(baseGeometry: g, bones: knochen, boneInverseBindTransforms: invers, boneWeights: gq, boneIndices: iq); mitte.addChildNode(k); return k
        }
        func roh(_ a: [Float], _ s: SCNGeometrySource.Semantic, _ k: Int) -> SCNGeometrySource { a.withUnsafeBytes { SCNGeometrySource(data: Data($0), semantic: s, vectorCount: a.count / k, usesFloatComponents: true, componentsPerVector: k, bytesPerComponent: 4, dataOffset: 0, dataStride: 4 * k) } }
        let p = l.feld(Float.self, np * 3), n = l.feld(Float.self, np * 3); var u = l.feld(Float.self, np * 2); let x = l.feld(Float.self, np * 5), i = l.feld(UInt32.self, ni)
        for k in 0..<np { u[k * 2 + 1] = 1 - u[k * 2 + 1] }
        let g = SCNGeometry(sources: [roh(p, .vertex, 3), roh(n, .normal, 3), roh(u, .texcoord, 2)], elements: [SCNGeometryElement(indices: i, primitiveType: .triangles)])
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = Vogel.farbe; m.normal.contents = Vogel.relief; m.normal.intensity = 0.8; m.roughness.contents = NSNumber(value: 0.8); m.metalness.contents = NSNumber(value: 0); m.isDoubleSided = true; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8
        g.materials = [m]; _ = haut(x, g, np)
        let fp = l.feld(Float.self, nf * 3), fn = l.feld(Float.self, nf * 3), fu = l.feld(Float.self, nf * 2), fx = l.feld(Float.self, nf * 5); var fc = l.feld(Float.self, nf * 3); for k in fc.indices { fc[k] = min(1.6, pow(fc[k], 2.2) * 1.12) }
        var fi: [UInt32] = []; for q in 0..<UInt32(nf / 4) { let e = q * 4; fi += [e, e + 1, e + 2, e, e + 2, e + 3] }
        let fg = SCNGeometry(sources: [roh(fp, .vertex, 3), roh(fn, .normal, 3), roh(fu, .texcoord, 2), roh(fc, .color, 3)], elements: [SCNGeometryElement(indices: fi, primitiveType: .triangles)])
        let fm = SCNMaterial(); fm.lightingModel = .physicallyBased; fm.diffuse.contents = Vogel.feder; fm.roughness.contents = NSNumber(value: 0.85); fm.metalness.contents = NSNumber(value: 0); fm.isDoubleSided = true; fm.diffuse.mipFilter = .linear; fm.blendMode = .replace
        fm.shaderModifiers = [.fragment: Revier.alphaSchnitt]; fg.materials = [fm]; haut(fx, fg, nf).castsShadow = false
        let auge = l.feld(Float.self, na * 3)
        for k in 0..<na { let s = SCNSphere(radius: 0.0074); let am = SCNMaterial(); am.lightingModel = .physicallyBased; am.diffuse.contents = UIColor(red: 0.10, green: 0.05, blue: 0.02, alpha: 1); am.roughness.contents = NSNumber(value: 0.08); am.metalness.contents = NSNumber(value: 0); s.materials = [am]; let a = SCNNode(geometry: s); a.simdPosition = [auge[k * 3] - 0.0035, auge[k * 3 + 1] + 0.0042, auge[k * 3 + 2]]; mitte.addChildNode(a) }
    }

    /// Fluegelhaltung aus dem Flugzustand
    func haltung(_ f: Flug, zeit: Float) {
        let g: Float = .pi / 180, a = 2 * Float.pi * f.schlagPhase, k = f.schlagKraft * (1 - f.angelegt), tuck = f.angelegt, sitz: Float = f.lage == .flug ? 0 : 1
        let auf = max(0, -sin(a + 0.35)), gl = 1 - k
        var ths = k * 32 * cos(a) + 7 * gl + 4 * k + sin(zeit * 1.3) * 0.8 * gl, thh = k * 24 * cos(a - 1) - 2 * k + 6 * gl
        var fold = k * 0.75 * auf + tuck * 0.95, sweep = tuck * 24, tw = k * (-9 * sin(a))
        let bremse = f.faenge * (1 - sitz); ths += bremse * 24; fold -= bremse * 0.7; sweep -= bremse * 18; tw -= bremse * 14
        if sitz > 0 { ths = -46; thh = -26; fold = 1.25; sweep = 52; tw = 4 }
        for (i, q) in gelenke.enumerated() {
            let asym = f.quer * 5 * q.sg
            haende[i].simdOrientation = simd_quatf(angle: -q.sg * (q.th + thh) * g, axis: [0, 1, 0]) * simd_quatf(angle: -q.sg * (q.psi - 34 * fold) * g, axis: [0, 0, 1])
            arme[i].simdOrientation = simd_quatf(angle: -q.sg * (ths + asym) * g, axis: [0, 1, 0]) * simd_quatf(angle: tw * g, axis: [1, 0, 0]) * simd_quatf(angle: q.sg * sweep * g, axis: [0, 0, 1])
        }
        schwanz.simdOrientation = simd_quatf(angle: f.quer * 0.35, axis: [0, 1, 0]) * simd_quatf(angle: -bremse * 0.24, axis: [1, 0, 0])
        // Beine im Flug eingezogen, beim Stoss vorgestreckt
        let raus = max(f.faenge, sitz); beine.simdPosition = [0, misch(0.10, 0, raus), misch(0.255, 0.21, raus)]; beine.simdScale = SIMD3(repeating: misch(0.35, 1, raus))
        let nick = f.gamma * 0.85 - 0.12 * gl + bremse * 0.35 + sitz * 0.55
        knoten.simdOrientation = simd_quatf(angle: -f.kurs, axis: [0, 1, 0]) * simd_quatf(angle: nick, axis: [1, 0, 0]) * simd_quatf(angle: -f.quer * 1.05, axis: [0, 0, 1])
        knoten.simdPosition = f.pos + SIMD3(0, k * 0.03 * cos(a + .pi), 0)
    }
}
