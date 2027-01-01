import SceneKit
import UIKit
import Metal

enum Grafik {
    static let geraet: MTLDevice = MTLCreateSystemDefaultDevice()!
    static let reihe: MTLCommandQueue = geraet.makeCommandQueue()!
    static func puffer(_ bytes: Int) -> MTLBuffer { geraet.makeBuffer(length: max(16, bytes), options: .storageModeShared)! }
    /// Textur aus einer ASTC-Datei mit allen Mipstufen: Kopf Breite, Hoehe, Blockgroesse, Stufen
    static func astc(_ name: String) -> MTLTexture? {
        guard geraet.supportsFamily(.apple2) else { return nil }
        let d = Lader.roh(name); var l = Leser(d); let w = l.u32(), h = l.u32(), b = l.u32(), n = l.u32()
        #if targetEnvironment(simulator)
        let grenze = 8192
        #else
        let grenze = geraet.supportsFamily(.apple3) ? 16384 : 8192
        #endif
        var weg = 0; while max(w, h) >> weg > grenze { weg += 1 }                  // zu grosse Stufen auslassen
        let t = MTLTextureDescriptor(); t.pixelFormat = .astc_10x10_srgb; t.width = w >> weg; t.height = h >> weg; t.mipmapLevelCount = n - weg; t.usage = .shaderRead
        guard b == 10, let x = geraet.makeTexture(descriptor: t) else { return nil }; var o = 16
        d.withUnsafeBytes { p in for s in 0..<n { let sw = max(1, w >> s), sh = max(1, h >> s), zeile = (sw + b - 1) / b * 16; if s >= weg { x.replace(region: MTLRegionMake2D(0, 0, sw, sh), mipmapLevel: s - weg, withBytes: p.baseAddress! + o, bytesPerRow: zeile) }; o += zeile * ((sh + b - 1) / b) } }
        return x
    }
    static func textur(_ d: UnsafeRawPointer, _ w: Int, _ h: Int, _ f: MTLPixelFormat, _ jePunkt: Int) -> MTLTexture {
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: w, height: h, mipmapped: true); t.usage = .shaderRead; let x = geraet.makeTexture(descriptor: t)!
        x.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: d, bytesPerRow: w * jePunkt)
        if let c = reihe.makeCommandBuffer(), let e = c.makeBlitCommandEncoder() { e.generateMipmaps(for: x); e.endEncoding(); c.commit() }; return x
    }
    /// Rohdaten mit Kopf Breite, Hoehe
    static func rohtextur(_ d: Data, _ f: MTLPixelFormat, _ jePunkt: Int) -> MTLTexture { var l = Leser(d); let w = l.u32(), h = l.u32(); return d.withUnsafeBytes { textur($0.baseAddress! + 8, w, h, f, jePunkt) } }
}

enum Lader {
    static func roh(_ name: String) -> Data {
        guard let u = Bundle.main.url(forResource: name, withExtension: "bin"), let d = try? Data(contentsOf: u, options: .alwaysMapped),
              let r = try? (d.subdata(in: 4..<d.count) as NSData).decompressed(using: .zlib) else { fatalError("Datei fehlt: \(name)") }
        return r as Data
    }
    static func bild(_ name: String, _ typ: String = "jpg") -> UIImage {
        guard let p = Bundle.main.path(forResource: name, ofType: typ), let b = UIImage(contentsOfFile: p) else { fatalError("Bild fehlt: \(name)") }
        return b
    }
    /// Verkleinerte Fassung fuer entfernte Voegel
    static func halb(_ name: String) -> UIImage { let b = bild(name); return b.preparingThumbnail(of: CGSize(width: b.size.width * b.scale / 2, height: b.size.height * b.scale / 2)) ?? b }
}

/// Eckpunkte im Grafikspeicher: Ort, Normale, Texturort, Farbe dicht gepackt (44 Byte). Kein Umkopieren beim ersten Zeichnen
final class Ecken {
    static let schritt = 44
    let puffer: MTLBuffer, zahl: Int, f: UnsafeMutablePointer<Float>
    init(_ n: Int) { zahl = n; puffer = Grafik.puffer(n * Ecken.schritt); f = puffer.contents().bindMemory(to: Float.self, capacity: max(4, n * 11)) }
    @inline(__always) func setze(_ i: Int, _ p: V3, _ n: V3, _ u: SIMD2<Float>, _ c: V3) { let q = f + i * 11; q[0] = p.x; q[1] = p.y; q[2] = p.z; q[3] = n.x; q[4] = n.y; q[5] = n.z; q[6] = u.x; q[7] = u.y; q[8] = c.x; q[9] = c.y; q[10] = c.z }
    lazy var quellen: [SCNGeometrySource] = {
        func q(_ s: SCNGeometrySource.Semantic, _ f: MTLVertexFormat, _ o: Int) -> SCNGeometrySource { SCNGeometrySource(buffer: puffer, vertexFormat: f, semantic: s, vertexCount: zahl, dataOffset: o, dataStride: Ecken.schritt) }
        return [q(.vertex, .float3, 0), q(.normal, .float3, 12), q(.texcoord, .float2, 24), q(.color, .float3, 32)]
    }()
    static func element(_ i: [UInt32]) -> SCNGeometryElement {
        let b = Grafik.puffer(i.count * 4); i.withUnsafeBytes { if let q = $0.baseAddress { b.contents().copyMemory(from: q, byteCount: i.count * 4) } }
        return SCNGeometryElement(buffer: b, primitiveType: .triangles, primitiveCount: i.count / 3, bytesPerIndex: 4)
    }
    /// Gemeinsame Reihenfolge fuer lauter Vierecke
    static func vierecke(_ n: Int, takt: Int = 1, je: Int = 1) -> SCNGeometryElement {
        var a: [UInt32] = []; a.reserveCapacity(n * 6 / takt); for k in 0..<n where (k / je) % takt == 0 { let e = UInt32(k * 4); a += [e, e + 1, e + 2, e, e + 2, e + 3] }; return element(a)
    }
    static func koerper(_ q: [SCNGeometrySource], _ e: [SCNGeometryElement], _ m: [SCNMaterial], _ lo: V3, _ hi: V3) -> SCNGeometry {
        let g = SCNGeometry(sources: q, elements: e); g.materials = m; g.boundingBox = (min: SCNVector3(lo.x, lo.y, lo.z), max: SCNVector3(hi.x, hi.y, hi.z)); return g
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
    func ecken() -> (Ecken, V3, V3) {
        let e = Ecken(p.count); var lo = V3(repeating: 1e9), hi = V3(repeating: -1e9); let hatU = uv.count == p.count, hatF = f.count == p.count
        for k in p.indices { let c = hatF ? f[k] : SIMD4(1, 1, 1, 1); e.setze(k, p[k], n[k], hatU ? uv[k] : SIMD2(0, 0), V3(c.x, c.y, c.z)); lo = pointwiseMin(lo, p[k]); hi = pointwiseMax(hi, p[k]) }
        return (e, lo, hi)
    }
    func geometrie(_ m: SCNMaterial, rand: Float = 0.2) -> SCNGeometry { let (e, lo, hi) = ecken(); return Ecken.koerper(e.quellen, [Ecken.element(i)], [m], lo - V3(repeating: rand), hi + V3(repeating: rand)) }
}
func streu(_ a: Int, _ b: Int) -> Float { var h = UInt32(truncatingIfNeeded: a &* 374761393 &+ b &* 668265263); h = (h ^ (h >> 13)) &* 1274126177; return Float((h ^ (h >> 16)) & 0xFFFF) / 65535 }
