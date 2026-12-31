import SceneKit
import UIKit

enum Lader {
    static func roh(_ name: String) -> Data {
        guard let u = Bundle.main.url(forResource: name, withExtension: "bin"), let d = try? Data(contentsOf: u),
              let r = try? (d.subdata(in: 4..<d.count) as NSData).decompressed(using: .zlib) else { fatalError("Datei fehlt: \(name)") }
        return r as Data
    }
    static func bild(_ name: String, _ typ: String = "jpg") -> UIImage {
        guard let p = Bundle.main.path(forResource: name, ofType: typ), let b = UIImage(contentsOfFile: p) else { fatalError("Bild fehlt: \(name)") }
        return b
    }
}

/// Sammelt Eckpunkte und baut daraus SceneKit-Geometrie
struct Netz {
    var p: [SIMD3<Float>] = [], n: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], f: [SIMD4<Float>] = [], i: [UInt32] = []
    mutating func viereck(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>, _ nn: SIMD3<Float>, _ u: [SIMD2<Float>] = [], _ farbe: SIMD4<Float>? = nil) {
        let k = UInt32(p.count); p += [a, b, c, d]; n += [nn, nn, nn, nn]; uv += u
        if let q = farbe { f += [q, q, q, q] }
        i += [k, k + 1, k + 2, k, k + 2, k + 3]
    }
    static func quelle<T>(_ a: [T], _ s: SCNGeometrySource.Semantic, _ k: Int) -> SCNGeometrySource {
        let d = a.withUnsafeBytes { Data($0) }
        return SCNGeometrySource(data: d, semantic: s, vectorCount: a.count, usesFloatComponents: true, componentsPerVector: k, bytesPerComponent: 4, dataOffset: 0, dataStride: MemoryLayout<T>.stride)
    }
    func geometrie(_ m: SCNMaterial) -> SCNGeometry {
        var q = [Netz.quelle(p, .vertex, 3), Netz.quelle(n, .normal, 3)]
        if !uv.isEmpty { q.append(Netz.quelle(uv, .texcoord, 2)) }
        if !f.isEmpty { q.append(Netz.quelle(f, .color, 4)) }
        let g = SCNGeometry(sources: q, elements: [SCNGeometryElement(indices: i, primitiveType: .triangles)])
        g.materials = [m]; return g
    }
}
func streu(_ a: Int, _ b: Int) -> Float { var h = UInt32(truncatingIfNeeded: a &* 374761393 &+ b &* 668265263); h = (h ^ (h >> 13)) &* 1274126177; return Float((h ^ (h >> 16)) & 0xFFFF) / 65535 }
