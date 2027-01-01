import SceneKit
import UIKit
import Metal
import simd

/// Was sich alle Voegel einer Art teilen: Gefieder, Farben, Augen
final class Vogelform {
    let id: String, art: Art, g: Gefieder, elemente: [SCNGeometryElement], stoffe: [SCNMaterial], auge: SCNMaterial, zahl: Int
    private let tex: MTLBuffer, farb: MTLBuffer
    private static var lager: [String: Vogelform] = [:]; private static let schloss = NSLock()
    /// `fein`: volle Zeichnung fuer den gespielten Vogel, sonst halbe Aufloesung
    static func fuer(_ id: String, fein: Bool) -> Vogelform {
        let k = id + (fein ? "+" : ""); schloss.lock(); let da = lager[k]; schloss.unlock(); if let f = da { return f }
        let f = Vogelform(id, fein); schloss.lock(); if fein { for q in lager.keys where q.hasSuffix("+") { lager[q] = nil } }; lager[k] = f; schloss.unlock(); return f
    }
    private init(_ i: String, _ fein: Bool) {
        id = i; art = Art.mit(i); g = Gefieder(Lader.roh("v_" + i)); let n = g.ecke.count, k = g.leib.count; zahl = n + k
        tex = Grafik.puffer(zahl * 8); farb = Grafik.puffer(zahl * 16); let t = tex.contents().bindMemory(to: SIMD2<Float>.self, capacity: zahl), f = farb.contents().bindMemory(to: SIMD3<Float>.self, capacity: zahl)
        for v in 0..<n { t[v] = g.uv[v]; f[v] = g.farbe[v] }
        // Leib: linke Haelfte des Texturraums ist das Federblatt, rechte die Koerperhaut
        var haut = [Bool](repeating: false, count: k); for v in 0..<k { var u = g.leibUV[v]; u.x *= 2; if u.x >= 0.99999 { u.x -= 1; haut[v] = true }; t[n + v] = u; f[n + v] = g.leibF[v] }
        var a = g.dreiecke, b: [UInt32] = []; var q = 0; while q < g.leibD.count { let d = [g.leibD[q], g.leibD[q + 1], g.leibD[q + 2]], e = d.map { $0 + UInt32(n) }; if haut[Int(d[0])] && haut[Int(d[1])] && haut[Int(d[2])] { b += e } else { a += e }; q += 3 }
        elemente = [Ecken.element(a), Ecken.element(b)]
        stoffe = ["v_", "l_"].map { v in
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = fein ? Lader.bild(v + i) : Lader.halb(v + i); m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.roughness.contents = NSNumber(value: 0.74); m.metalness.contents = NSNumber(value: 0); m.isDoubleSided = false; return m
        }
        // Auge: Farbringe vom Pol nach aussen, glaenzend wie nass
        auge = SCNMaterial(); auge.lightingModel = .physicallyBased; auge.roughness.contents = NSNumber(value: 0.06); auge.metalness.contents = NSNumber(value: 0); auge.diffuse.contents = Vogelform.iris(art)
    }
    private static let irisfarbe: [String: (UInt32, UInt32?)] = ["wanderfalke": (0x2A1A10, 0xE8B81C), "baumfalke": (0x26170E, 0xE6B41C), "turmfalke": (0x26170E, 0xE6B41C), "merlin": (0x26170E, 0xE0AC22), "habicht": (0xE8901C, nil), "sperber": (0xF0A01E, nil), "maeusebussard": (0x4A2F1A, nil), "raufussbussard": (0x5A3A20, nil), "wespenbussard": (0xF0C020, nil), "rotmilan": (0xD9CFA0, nil), "schwarzmilan": (0x8A7A5A, nil), "rohrweihe": (0xE8C030, nil), "kornweihe": (0xF0CC2A, nil), "wiesenweihe": (0xF2CE2C, nil), "seeadler": (0xE6D68A, nil), "steinadler": (0xA8702A, nil), "schreiadler": (0xC89A3C, nil), "fischadler": (0xF0C424, nil), "uhu": (0xF07A10, nil), "waldkauz": (0x120C0A, nil), "waldohreule": (0xF2881A, nil), "schleiereule": (0x0E0A0C, nil), "steinkauz": (0xF4D02A, nil), "sumpfohreule": (0xF6D42C, nil), "raufusskauz": (0xF4D028, nil), "sperlingskauz": (0xF2CC26, nil), "habichtskauz": (0x1A100C, nil)]
    private static func iris(_ a: Art) -> UIImage {
        let (f, ring) = irisfarbe[a.id] ?? (0x3A2414, nil); func c(_ h: UInt32, _ k: CGFloat = 1) -> UIColor { UIColor(red: CGFloat(h >> 16 & 255) / 255 * k, green: CGFloat(h >> 8 & 255) / 255 * k, blue: CGFloat(h & 255) / 255 * k, alpha: 1) }
        let pup: CGFloat = a.eule ? 0.36 : 0.34, H: CGFloat = 256
        return UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256)).image { k in
            let g = k.cgContext; func band(_ r0: CGFloat, _ r1: CGFloat, _ f: UIColor) { g.setFillColor(f.cgColor); g.fill(CGRect(x: 0, y: r0 * H / 2, width: 256, height: (r1 - r0) * H / 2 + 1)) }
            band(0, 2, c(0x120E0C)); for i in 0..<10 { let t = CGFloat(i) / 10; band(pup + (0.72 - pup) * t, 0.72, c(f, 1.0 - 0.42 * t * t)) }
            for i in 0..<64 { g.setFillColor(c(f, i % 3 == 0 ? 0.62 : 1.18).withAlphaComponent(0.20).cgColor); g.fill(CGRect(x: CGFloat(i) * 4, y: pup * H / 2, width: 1.6, height: (0.66 - pup) * H / 2)) }
            band(0.72, 0.80, c(0x120E0C)); if let r = ring { band(0.80, 1.05, c(r)) }; band(0, pup, c(0x040303))
        }
    }
    fileprivate func quellen(_ b: MTLBuffer) -> [SCNGeometrySource] {
        [SCNGeometrySource(buffer: b, vertexFormat: .float3, semantic: .vertex, vertexCount: zahl, dataOffset: 0, dataStride: 16), SCNGeometrySource(buffer: b, vertexFormat: .float3, semantic: .normal, vertexCount: zahl, dataOffset: zahl * 16, dataStride: 16),
         SCNGeometrySource(buffer: tex, vertexFormat: .float2, semantic: .texcoord, vertexCount: zahl, dataOffset: 0, dataStride: 8), SCNGeometrySource(buffer: farb, vertexFormat: .float3, semantic: .color, vertexCount: zahl, dataOffset: 0, dataStride: 16)]
    }
}

/// Ein Vogel in der Szene. Jede Feder wird je Bild im Spielkern gestellt und direkt in den Grafikspeicher geschrieben
final class Vogel {
    let knoten = SCNNode(), form: Vogelform; var bewegung: Bewegung
    private var puffer: [MTLBuffer] = [], koerper: [SCNGeometry] = [], stand = 0, augen: [SCNNode] = [], kopfLage = matrix_identity_float4x4
    /// `bilder`: Zahl der Wechselpuffer; still sitzende Voegel brauchen nur einen
    init(_ f: Vogelform, sitzt: Bool, saat: UInt64 = 7, bilder: Int = 4) {
        form = f; bewegung = Bewegung(f.art, sitzt: sitzt, saat: saat); let w = f.g.m.spann * 1.6 + 0.3
        for _ in 0..<bilder { let b = Grafik.puffer(f.zahl * 32); puffer.append(b); koerper.append(Ecken.koerper(f.quellen(b), f.elemente, f.stoffe, V3(-w, -w, -w), V3(w, w, w))) }
        for _ in 0..<2 { let s = SCNSphere(radius: CGFloat(f.g.m.augeR)); s.segmentCount = 20; s.materials = [f.auge]; let n = SCNNode(geometry: s); n.castsShadow = false; knoten.addChildNode(n); augen.append(n) }
    }
    /// Rechnet die Haltung aus; darf auf einem Nebenfaden laufen, solange `zeige` danach kommt
    func rechne(_ h: Haltung) {
        stand = (stand + 1) % puffer.count; let g = form.g, n = g.ecke.count, p = puffer[stand].contents().bindMemory(to: SIMD3<Float>.self, capacity: form.zahl * 2), q = p + form.zahl
        g.stelle(h, p, q); let b = g.knochen(h); kopfLage = b[2]
        g.leib.withUnsafeBufferPointer { l in g.leibN.withUnsafeBufferPointer { ln in g.leibK.withUnsafeBufferPointer { k in g.leibG.withUnsafeBufferPointer { w in
            for i in 0..<l.count {
                let a = b[Int(k[i].x)], v = SIMD4<Float>(l[i], 1), r = SIMD4<Float>(ln[i], 0), t = w[i]
                if t < 0.004 { let x = a * v, y = a * r; p[n + i] = SIMD3(x.x, x.y, x.z); q[n + i] = SIMD3(y.x, y.y, y.z) }
                else { let c = b[Int(k[i].y)], x = a * v * (1 - t) + c * v * t, y = a * r * (1 - t) + c * r * t; p[n + i] = SIMD3(x.x, x.y, x.z); q[n + i] = simd_normalize(SIMD3(y.x, y.y, y.z)) }
            }
        } } } }
    }
    func zeige(_ gr: Float = 1) {
        if knoten.geometry !== koerper[stand] { knoten.geometry = koerper[stand] }
        knoten.simdPosition = bewegung.ort; knoten.simdOrientation = bewegung.lage; if knoten.simdScale.x != gr { knoten.simdScale = V3(repeating: gr) }
        for (i, n) in augen.enumerated() {
            let s = V3(i == 0 ? 1 : -1, 1, 1), m = form.g.m, p = kopfLage * SIMD4<Float>(m.auge * s, 1), d = kopfLage * SIMD4<Float>(m.augeVorn * s, 0)
            n.simdPosition = SIMD3(p.x, p.y, p.z); n.simdOrientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(SIMD3(d.x, d.y, d.z)))
        }
    }
}
