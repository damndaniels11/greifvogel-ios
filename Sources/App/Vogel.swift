import SceneKit
import UIKit

/// Haltung der Schwingen in Grad. Gleiche Groessen und Reihenfolge wie im Blender-Skelett (rig.py)
struct Haltung {
    var ext: Float = 1, dih: Float = 5, hub: Float = 3, inc: Float = 0, sweep: Float = 0, dreh: Float = 0
    static func misch(_ a: Haltung, _ b: Haltung, _ t: Float) -> Haltung {
        func m(_ x: Float, _ y: Float) -> Float { x + (y - x) * t }
        return Haltung(ext: m(a.ext, b.ext), dih: m(a.dih, b.dih), hub: m(a.hub, b.hub), inc: m(a.inc, b.inc), sweep: m(a.sweep, b.sweep), dreh: m(a.dreh, b.dreh))
    }
    /// Ruderschlag: Arm fuehrt, Hand haengt nach, der Fluegel zieht sich beim Aufschlag zusammen. Abschlag 56 % der Periode
    static func schlag(_ phase: Float) -> Haltung {
        let a = 2 * Float.pi * (phase - phase.rounded(.down)), f = a - 0.06 * .pi * (1 - cos(a)), c = cos(f), s = sin(f), z = pow((1 - sin(f - 0.30)) / 2, 2.4)
        return Haltung(ext: 1 - 0.50 * z, dih: 3 + 31 * c, hub: -10 + 17 * s + 7 * c, inc: 1 + 7 * s, sweep: 5 * c - 2 * s, dreh: 9 * s)
    }
    static func koerperhub(_ phase: Float) -> Float { let a = 2 * Float.pi * (phase - phase.rounded(.down)); return -0.028 * sin(a - 0.06 * .pi * (1 - cos(a))) }
}

/// Bauplan einer spielbaren Art: Gelenke im Modellraum (x links, y hinten, z oben), Beinhaltungen, Dateien
struct VogelBau {
    struct Gelenk { let sg: Float, s: SIMD3<Float>, w: SIMD3<Float>, hand: Float, arm: Float, inc: Float, th: Float, d0: Float }
    typealias Bein = (Float, Float, Float)                         // Drehung in Grad, Verschiebung nach hinten und oben
    var datei: String, farbe: (String, String), relief: String, massstab: Float, mitte: SIMD3<Float>, gelenke: [Gelenk], huefte: [SIMD3<Float>], schwanz: SIMD3<Float>, kopf: SIMD3<Float>
    var e0: Float = 0                                              // Streckung, in der das Modell vorliegt
    var flug: [Bein], griff: [Bein], stand: [Bein], sitzNick: Float, flugNick: Float, falt = false, federHell: Float = 1.28, auge: Float = 0.0074
    static let raufuss = VogelBau(datei: "vogel", farbe: ("vogel_farbe", "jpg"), relief: "vogel_normal", massstab: 0.76, mitte: [0.036, 0.05, 0.33],
        gelenke: [Gelenk(sg: 1, s: [0.120, -0.05, 0.40], w: [0.287, -0.19, 0.47], hand: 66, arm: 27, inc: 9, th: 17, d0: -19), Gelenk(sg: -1, s: [-0.050, -0.03, 0.40], w: [-0.23, -0.07, 0.47], hand: 66, arm: 10, inc: 12, th: 24, d0: -19)],
        huefte: [[0.072, -0.115, 0.205], [-0.085, 0.035, 0.205]], schwanz: [0.04, 0.27, 0.33], kopf: [0.055, -0.165, 0.385], flug: [(108, 0.11, 0.02), (84, 0.03, 0.02)], griff: [(-12, 0, 0), (-46, 0, 0)], stand: [(82, 0.11, 0), (52, 0, 0)], sitzNick: 52, flugNick: -8)
    static let uhu = VogelBau(datei: "uhu", farbe: ("uhu_farbe", "png"), relief: "uhu_normal", massstab: 1, mitte: [0, 0.05, 0.42],
        gelenke: [Gelenk(sg: 1, s: [0.105, -0.03, 0.47], w: [0.44, -0.095, 0.58], hand: 62, arm: 30, inc: 0, th: 4, d0: -17), Gelenk(sg: -1, s: [-0.105, -0.03, 0.47], w: [-0.44, -0.095, 0.58], hand: 62, arm: 30, inc: 0, th: 4, d0: -17)],
        huefte: [[0.065, 0.15, 0.31], [-0.065, 0.15, 0.31]], schwanz: [0, 0.27, 0.40], kopf: [0, -0.085, 0.425], e0: 1, flug: [(74, 0.065, 0.025), (74, 0.065, 0.025)], griff: [(-62, 0, 0), (-62, 0, 0)], stand: [(0, 0, 0), (0, 0, 0)], sitzNick: 44, flugNick: -3, falt: true, federHell: 1.05)
    static func fuer(_ a: Art) -> VogelBau { a.id == "uhu" ? .uhu : .raufuss }
}

/// Spielbarer Vogel: Koerpernetz plus Federkarten, beide am selben Fluegelskelett
final class Vogel {
    let knoten = SCNNode(), bau: VogelBau
    private let modell = SCNNode(), schwanz = SCNNode(), beine = [SCNNode(), SCNNode()], kopf = SCNNode()
    private var gelenke: [VogelBau.Gelenk] { bau.gelenke }
    private var huefte: [SIMD3<Float>] { bau.huefte }
    /// Je Seite: halbe Schulterdrehung, ganze Schulterdrehung, drei Stufen der Handschwinge. So faechert der Fluegel auf, statt zu knicken
    private var halb: [SCNNode] = [], arme: [SCNNode] = [], haende: [[SCNNode]] = []
    private var blickSoll = SIMD2<Float>(0, 0), blickIst = SIMD2<Float>(0, 0), blickZeit: Float = 0, letzteZeit: Float = 0, sitzIst: Float = 0, faltIst: Float = 0
    private var faltform: SCNMorpher?
    private static let feder = Lader.bild("feder", "png")

    init(_ bauplan: VogelBau) {
        bau = bauplan
        // Modellraum (x, y hinten, z oben) -> SceneKit (Blick nach -z)
        modell.simdOrientation = simd_quatf(angle: .pi, axis: [0, 1, 0]) * simd_quatf(angle: -.pi / 2, axis: [1, 0, 0]); knoten.simdScale = SIMD3(repeating: bau.massstab)
        let mitte = SCNNode(); mitte.simdPosition = -bau.mitte; modell.addChildNode(mitte); knoten.addChildNode(modell)
        for g in gelenke {
            let b = SCNNode(), a = SCNNode(); b.simdPosition = g.s; a.simdPosition = g.s; mitte.addChildNode(b); mitte.addChildNode(a); halb.append(b); arme.append(a)
            haende.append((0..<3).map { _ in let h = SCNNode(); h.simdPosition = g.w - g.s; a.addChildNode(h); return h })
        }
        schwanz.simdPosition = bau.schwanz; kopf.simdPosition = bau.kopf; for (k, b) in beine.enumerated() { b.simdPosition = huefte[k] }; for n in [schwanz, kopf] + beine { mitte.addChildNode(n) }
        let rumpf = SCNNode(); mitte.addChildNode(rumpf)
        // 0 Rumpf, 1...5 links, 6...10 rechts, 11 Schwanz, 12 und 13 Beine, 14 Kopf
        var knochen = [rumpf], orte: [SIMD3<Float>] = [[0, 0, 0]]
        for (i, g) in gelenke.enumerated() { knochen += [halb[i], arme[i]] + haende[i]; orte += [g.s, g.s, g.w, g.w, g.w] }
        knochen += [schwanz, beine[0], beine[1], kopf]; orte += [schwanz.simdPosition, huefte[0], huefte[1], kopf.simdPosition]
        let invers = orte.map { NSValue(scnMatrix4: SCNMatrix4MakeTranslation(-$0.x, -$0.y, -$0.z)) }

        var l = Leser(Lader.roh(bau.datei)); let np = l.u32(), ni = l.u32(), nf = l.u32(), na = l.u32()
        func haut(_ x: [Float], _ g: SCNGeometry, _ n: Int) -> SCNNode {
            var gew: [Float] = [], idx: [UInt16] = []; gew.reserveCapacity(n * 4); idx.reserveCapacity(n * 4)
            for i in 0..<n {
                let w = x[i * 7], h = x[i * 7 + 1], o: UInt16 = x[i * 7 + 2] > 0.5 ? 1 : 6, neben: [(Float, UInt16)] = [(x[i * 7 + 3], 11), (x[i * 7 + 4], 12), (x[i * 7 + 5], 13), (x[i * 7 + 6], 14)]
                var e: [(Float, UInt16)] = []
                if w <= 0.5 {
                    let d = neben.max { $0.0 < $1.0 }!; e = [(max(0, 1 - 2 * w - d.0), 0), (2 * w, o), d]
                } else {
                    let a = 2 * w - 1, q = klemme(h / w, 0, 1) * 3, k = min(2, Int(q)), t = q - Float(k)
                    e = [(2 * (1 - w), o), (a * (1 - t), o + 1 + UInt16(k)), (a * t, o + 2 + UInt16(k))]
                }
                while e.count < 4 { e.append((0, 0)) }
                let summe = max(1e-4, e.reduce(0) { $0 + $1.0 }); gew += e.map { $0.0 / summe }; idx += e.map { $0.1 }
            }
            let gq = gew.withUnsafeBytes { SCNGeometrySource(data: Data($0), semantic: .boneWeights, vectorCount: n, usesFloatComponents: true, componentsPerVector: 4, bytesPerComponent: 4, dataOffset: 0, dataStride: 16) }
            let iq = idx.withUnsafeBytes { SCNGeometrySource(data: Data($0), semantic: .boneIndices, vectorCount: n, usesFloatComponents: false, componentsPerVector: 4, bytesPerComponent: 2, dataOffset: 0, dataStride: 8) }
            let k = SCNNode(geometry: g); k.skinner = SCNSkinner(baseGeometry: g, bones: knochen, boneInverseBindTransforms: invers, boneWeights: gq, boneIndices: iq); mitte.addChildNode(k); return k
        }
        func roh(_ a: [Float], _ s: SCNGeometrySource.Semantic, _ k: Int) -> SCNGeometrySource { a.withUnsafeBytes { SCNGeometrySource(data: Data($0), semantic: s, vectorCount: a.count / k, usesFloatComponents: true, componentsPerVector: k, bytesPerComponent: 4, dataOffset: 0, dataStride: 4 * k) } }
        let p = l.feld(Float.self, np * 3), n = l.feld(Float.self, np * 3); var u = l.feld(Float.self, np * 2); let x = l.feld(Float.self, np * 7), i = l.feld(UInt32.self, ni)
        for k in 0..<np { u[k * 2 + 1] = 1 - u[k * 2 + 1] }
        let g = SCNGeometry(sources: [roh(p, .vertex, 3), roh(n, .normal, 3), roh(u, .texcoord, 2)], elements: [SCNGeometryElement(indices: i, primitiveType: .triangles)])
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = Lader.bild(bau.farbe.0, bau.farbe.1); m.normal.contents = Lader.bild(bau.relief); m.normal.intensity = 0.8; m.roughness.contents = NSNumber(value: 0.8); m.metalness.contents = NSNumber(value: 0); m.isDoubleSided = true; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8
        if bau.farbe.1 == "png" { m.blendMode = .replace; m.shaderModifiers = [.fragment: Revier.alphaSchnitt] }
        g.materials = [m]; let leib = haut(x, g, np)
        let fp = l.feld(Float.self, nf * 3), fn = l.feld(Float.self, nf * 3), fu = l.feld(Float.self, nf * 2), fx = l.feld(Float.self, nf * 7); var fc = l.feld(Float.self, nf * 3); for k in fc.indices { fc[k] = min(1.6, pow(fc[k], 2.2) * bau.federHell) }
        var fi: [UInt32] = []; for q in 0..<UInt32(nf / 4) { let e = q * 4; fi += [e, e + 1, e + 2, e, e + 2, e + 3] }
        let fg = SCNGeometry(sources: [roh(fp, .vertex, 3), roh(fn, .normal, 3), roh(fu, .texcoord, 2), roh(fc, .color, 3)], elements: [SCNGeometryElement(indices: fi, primitiveType: .triangles)])
        let fm = SCNMaterial(); fm.lightingModel = .physicallyBased; fm.diffuse.contents = Vogel.feder; fm.roughness.contents = NSNumber(value: 0.85); fm.metalness.contents = NSNumber(value: 0); fm.isDoubleSided = true; fm.diffuse.mipFilter = .linear; fm.blendMode = .replace
        fm.shaderModifiers = [.fragment: Revier.alphaSchnitt]; fg.materials = [fm]; haut(fx, fg, nf).castsShadow = false
        if bau.falt {                                               // Form mit angelegten Fluegeln
            let q = l.feld(Float.self, np * 3), qn = l.feld(Float.self, np * 3), ziel = SCNGeometry(sources: [roh(q, .vertex, 3), roh(qn, .normal, 3)], elements: g.elements); ziel.materials = [m]
            let f = SCNMorpher(); f.calculationMode = .normalized; f.targets = [ziel]; leib.morpher = f; faltform = f
        }
        let auge = l.feld(Float.self, na * 3)
        for k in 0..<na { let s = SCNSphere(radius: CGFloat(bau.auge)); let am = SCNMaterial(); am.lightingModel = .physicallyBased; am.diffuse.contents = UIColor(red: 0.10, green: 0.05, blue: 0.02, alpha: 1); am.roughness.contents = NSNumber(value: 0.08); am.metalness.contents = NSNumber(value: 0); s.materials = [am]; let a = SCNNode(geometry: s); a.simdPosition = SIMD3(auge[k * 3] - 0.0035, auge[k * 3 + 1] + 0.0042, auge[k * 3 + 2]) - kopf.simdPosition; kopf.addChildNode(a) }
    }

    private func stelle(_ i: Int, _ h: Haltung) {
        let g: Float = .pi / 180, q = gelenke[i], e = h.ext - bau.e0
        func dreh(_ y: Float, _ x: Float, _ z: Float) -> simd_quatf { simd_quatf(angle: y * g, axis: [0, 1, 0]) * simd_quatf(angle: x * g, axis: [1, 0, 0]) * simd_quatf(angle: z * g, axis: [0, 0, 1]) }
        let hub = -q.sg * (q.d0 * h.ext + h.dih), inc = q.inc * (0.35 + 0.65 * h.ext) + h.inc, pfeil = q.sg * (q.arm * e + h.sweep)
        halb[i].simdOrientation = dreh(hub / 2, inc / 2, pfeil / 2); arme[i].simdOrientation = dreh(hub, inc, pfeil)
        for k in 0..<3 { let b = Float(k + 1) / 3; haende[i][k].simdOrientation = dreh(-q.sg * (q.th * e + h.hub) * b, h.dreh * b, -q.sg * q.hand * e * b) }
    }

    /// Haltung aus dem Flugzustand
    func haltung(_ f: Flug, zeit: Float) {
        let dt = klemme(zeit - letzteZeit, 0, 0.1); letzteZeit = zeit
        sitzIst += ((f.lage == .flug ? 0 : 1) - sitzIst) * (1 - exp(-dt * 11)); if abs(sitzIst - (f.lage == .flug ? 0 : 1)) < 0.004 { sitzIst = f.lage == .flug ? 0 : 1 }
        let sitz = sitzIst, k = f.schlagKraft * f.schlagWeite * (1 - f.angelegt), gl = 1 - min(1, k), g: Float = .pi / 180
        // Gleiten: schnell heisst angewinkelt, langsam heisst voll gestreckt; kleine Ausgleichsbewegungen im Wind
        let eil = weich(12.5, 22, f.v)
        let gleit = Haltung(ext: 1 - 0.30 * eil, dih: 6 - 3 * eil + sin(zeit * 2.1) * 0.8 + sin(zeit * 0.73 + 1) * 0.9, hub: 3 - 4 * eil + sin(zeit * 2.9 + 1) * 1.3, inc: 0, sweep: 5 * eil)
        var h = Haltung.misch(gleit, Haltung.schlag(f.schlagPhase), k)
        h = Haltung.misch(h, Haltung(ext: 0.14, dih: 6, hub: -5, inc: 0, sweep: 12), f.angelegt)
        let bremse = max(f.faenge, f.bremse) * (1 - sitz); h = Haltung.misch(h, Haltung(ext: 0.95, dih: 34, hub: 8, inc: -14, sweep: -8, dreh: -6), bremse)
        if let m = faltform { faltIst += (max(sitz, f.angelegt * 0.88) - faltIst) * (1 - exp(-dt * 12)); m.setWeight(CGFloat(faltIst), forTargetAt: 0) }
        for (i, q) in gelenke.enumerated() {
            var a = h; a.dih += f.quer * 4 * q.sg * (1 - f.angelegt); a.inc -= f.rollen * 6 * q.sg; a.ext -= max(0, -f.quer * q.sg) * 0.12
            if faltform != nil { a = Haltung.misch(a, Haltung(ext: 1, dih: -q.d0, hub: 0, inc: 0, sweep: 0), faltIst) }
            else if sitz > 0 { a = Haltung.misch(a, q.sg > 0 ? Haltung(ext: -0.5, dih: -26, hub: -16, inc: 0, sweep: 34) : Haltung(ext: -0.22, dih: -28, hub: -16, inc: 0, sweep: 34), sitz) }
            stelle(i, a)
        }
        // Schwanz: steuert mit, faechert beim langsamen Kreisen und Bremsen auf
        let faecher = misch(misch(misch(1.22, 0.80, weich(9, 15, f.v)), 1.35, max(bremse, f.ruetteln)), 0.62, sitz)
        schwanz.simdOrientation = simd_quatf(angle: f.quer * 0.30 + f.rollen * 0.25, axis: [0, 1, 0]) * simd_quatf(angle: -max(bremse * 0.30, f.ruetteln * 0.26) * (1 - sitz), axis: [1, 0, 0]); schwanz.simdScale = [faecher, 1, 1]
        // Beine: im Flug unter den Schwanz geklappt, beim Stoss vorgestreckt, im Sitzen senkrecht unter dem Koerper
        for k in 0..<2 {
            let u = bau.flug[k], r = bau.griff[k], t = bau.stand[k], z = f.faenge, a = (misch(misch(u.0, r.0, z), t.0, sitz), misch(misch(u.1, r.1, z), t.1, sitz), misch(misch(u.2, r.2, z), t.2, sitz))
            beine[k].simdOrientation = simd_quatf(angle: a.0 * g, axis: [1, 0, 0]); beine[k].simdPosition = huefte[k] + SIMD3(0, a.1, a.2)
        }
        let ruettel = f.ruetteln * (1 - sitz), nick = misch(f.gamma * 0.85 + bau.flugNick * g + bremse * 0.50 + ruettel * 0.42 + k * (1 - weich(7, 11, f.v)) * 0.30, bau.sitzNick * g, sitz)
        // Der Kopf bleibt ruhig: er gleicht Schraeglage und Nicken aus und schaut in die Kurve
        blickZeit -= dt; if blickZeit <= 0 { blickZeit = sitz > 0.5 ? Float.random(in: 0.7...3.2) : Float.random(in: 1.2...4); blickSoll = sitz > 0.5 ? [Float.random(in: -1.15...1.15) * (bau.falt ? 1.5 : 1), Float.random(in: -0.30...0.22)] : [Float.random(in: -0.22...0.22), Float.random(in: -0.12...0.02)] }
        blickIst += (blickSoll - blickIst) * (1 - exp(-dt * 13))
        let kopfNick = klemme(-(nick + 8 * g) * misch(0.75, 0.80, sitz) + blickIst.y - ruettel * 0.55, -1.05, 0.5), kopfGier = blickIst.x + f.quer * 0.30, kopfRoll = f.quer * 0.55
        kopf.simdOrientation = simd_quatf(angle: -kopfGier, axis: [0, 0, 1]) * simd_quatf(angle: -kopfNick, axis: [1, 0, 0]) * simd_quatf(angle: kopfRoll, axis: [0, 1, 0])
        knoten.simdOrientation = simd_quatf(angle: -f.kurs, axis: [0, 1, 0]) * simd_quatf(angle: nick, axis: [1, 0, 0]) * simd_quatf(angle: -f.quer * 1.05, axis: [0, 0, 1])
        knoten.simdPosition = f.pos + SIMD3(0, k * Haltung.koerperhub(f.schlagPhase) * bau.massstab, 0)
    }
}
