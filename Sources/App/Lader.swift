import simd
import UIKit
import Metal

enum Grafik {
    static let geraet: MTLDevice = MTLCreateSystemDefaultDevice()!
    static let reihe: MTLCommandQueue = geraet.makeCommandQueue()!
    static func folge(_ i: [UInt32]) -> MTLBuffer { let b = puffer(i.count * 4); i.withUnsafeBytes { b.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }; return b }
    /// Bilddatei als Textur mit allen Verkleinerungen
    static func bild(_ name: String, _ typ: String = "jpg", srgb: Bool = true, schicht: (MTLTexture, Int)? = nil) -> MTLTexture {
        let c = Lader.bild(name, typ).cgImage!, w = c.width, h = c.height; var d = [UInt8](repeating: 0, count: w * h * 4)
        d.withUnsafeMutableBytes { p in let k = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; k.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h)) }
        // Farbe unter durchsichtigen Stellen zurueckrechnen, sonst entstehen dunkle Saeume
        if typ == "png" { for i in stride(from: 0, to: d.count, by: 4) { let a = Int(d[i + 3]); if a > 0, a < 255 { for k in 0..<3 { d[i + k] = UInt8(min(255, Int(d[i + k]) * 255 / a)) } } } }
        if let (t, s) = schicht { d.withUnsafeBytes { t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, slice: s, withBytes: $0.baseAddress!, bytesPerRow: w * 4, bytesPerImage: 0) }; return t }
        return d.withUnsafeBytes { textur($0.baseAddress!, w, h, srgb ? .rgba8Unorm_srgb : .rgba8Unorm, 4) }
    }
    /// Federtafel: Farbe als Foto, Umriss der Federn als eigene Graustufenkarte
    static func tafel(_ farbe: String, _ umriss: String, halb: Bool) -> MTLTexture {
        let c = Lader.bild(farbe).cgImage!, w = c.width / (halb ? 2 : 1), h = c.height / (halb ? 2 : 1); var d = [UInt8](repeating: 255, count: w * h * 4)
        d.withUnsafeMutableBytes { p in let k = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!; k.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h)) }
        if let a = Lader.vielleicht(umriss, "png")?.cgImage { var g = [UInt8](repeating: 255, count: w * h); g.withUnsafeMutableBytes { p in let k = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!; k.draw(a, in: CGRect(x: 0, y: 0, width: w, height: h)) }; for i in 0..<(w * h) { d[i * 4 + 3] = g[i] } } else { for i in 0..<(w * h) { d[i * 4 + 3] = 255 } }
        return d.withUnsafeBytes { textur($0.baseAddress!, w, h, .rgba8Unorm_srgb, 4) }
    }
    static func stapel(_ namen: [String], _ seite: Int) -> MTLTexture {
        let t = MTLTextureDescriptor(); t.textureType = .type2DArray; t.pixelFormat = .rgba8Unorm_srgb; t.width = seite; t.height = seite; t.arrayLength = namen.count; t.mipmapLevelCount = Int(log2(Double(seite))) + 1; t.usage = .shaderRead; let x = geraet.makeTexture(descriptor: t)!
        for (i, n) in namen.enumerated() { _ = bild(n, schicht: (x, i)) }; stufen(x); return x
    }
    static func stufen(_ x: MTLTexture) { if let c = reihe.makeCommandBuffer(), let e = c.makeBlitCommandEncoder() { e.generateMipmaps(for: x); e.endEncoding(); c.commit() } }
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
        stufen(x); return x
    }
    /// Ganzzahlige Karte ohne Verkleinerungen
    static func karte(_ d: UnsafeRawPointer, _ w: Int, _ h: Int, _ f: MTLPixelFormat, _ jePunkt: Int) -> MTLTexture { let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: w, height: h, mipmapped: false); t.usage = .shaderRead; let x = geraet.makeTexture(descriptor: t)!; x.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: d, bytesPerRow: w * jePunkt); return x }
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
    static func vielleicht(_ name: String, _ typ: String) -> UIImage? { Bundle.main.path(forResource: name, ofType: typ).flatMap { UIImage(contentsOfFile: $0) } }
}

/// Ecke fester Bauten und Baeume: Ort, Normale mit Flaechenart, Textur, Farbe (28 Byte, wie HausEcke und FormEcke in Programme.metal)
struct Ecke { var x: Float, y: Float, z: Float, nx: Int8, ny: Int8, nz: Int8, art: Int8, u: Float, v: Float, r: UInt8, g: UInt8, b: UInt8, a: UInt8 }

/// Sammelt Vierecke und legt sie in den Grafikspeicher
struct Netz {
    var p: [V3] = [], n: [V3] = [], uv: [SIMD2<Float>] = [], f: [SIMD4<Float>] = [], i: [UInt32] = [], arten: [Int8] = []
    /// Flaechenart der folgenden Ecken
    var art: Int8 = 0
    mutating func viereck(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ nn: V3, _ u: [SIMD2<Float>] = [], _ farbe: SIMD4<Float>? = nil) {
        let k = UInt32(p.count); p += [a, b, c, d]; n += [nn, nn, nn, nn]; uv += u.isEmpty ? [SIMD2(0, 0), SIMD2(1, 0), SIMD2(1, 1), SIMD2(0, 1)] : u; let q = farbe ?? SIMD4(1, 1, 1, 1); f += [q, q, q, q]; arten += [art, art, art, art]; i += [k, k + 1, k + 2, k, k + 2, k + 3]
    }
    /// Farben liegen als Wurzel vor, damit dunkle Toene genug Stufen haben
    func teil(nachGroesse: Bool = false) -> Netzteil? {
        guard !p.isEmpty, !i.isEmpty else { return nil }; var folge = i, stufen = [i.count, i.count, i.count]
        if nachGroesse {
            var t: [[UInt32]] = [[], [], []]; var k = 0; while k < i.count { let a = p[Int(i[k])], b = p[Int(i[k + 1])], c = p[Int(i[k + 2])], f = laenge(simd_cross(b - a, c - a)) * 0.5, s = f > 2.2 || (k < i.count && arten[Int(i[k])] >= 15) ? 0 : f > 0.45 ? 1 : 2; t[s].append(i[k]); t[s].append(i[k + 1]); t[s].append(i[k + 2]); k += 3 }
            folge = t[0] + t[1] + t[2]; stufen = [t[0].count, t[0].count + t[1].count, folge.count]
        }
        let e = Grafik.puffer(p.count * 28), q = e.contents().bindMemory(to: Ecke.self, capacity: p.count); var lo = V3(repeating: 1e9), hi = V3(repeating: -1e9)
        for k in p.indices { let a = p[k], m = norm(n[k]) * 127, c = f[k]; func w(_ x: Float) -> UInt8 { UInt8(klemme(max(x, 0).squareRoot() * 255, 0, 255)) }; q[k] = Ecke(x: a.x, y: a.y, z: a.z, nx: Int8(klemme(m.x, -127, 127)), ny: Int8(klemme(m.y, -127, 127)), nz: Int8(klemme(m.z, -127, 127)), art: k < arten.count ? arten[k] : 0, u: uv[k].x, v: uv[k].y, r: w(c.x), g: w(c.y), b: w(c.z), a: w(c.w)); lo = pointwiseMin(lo, a); hi = pointwiseMax(hi, a) }
        return Netzteil(ecken: e, folge: Grafik.folge(folge), zahl: i.count, lo: lo, hi: hi, stufen: stufen)
    }
}
/// `stufen`: wie viele Ecken fuer grobe, mittlere und volle Feinheit zu zeichnen sind, wenn nach Groesse geordnet wurde
struct Netzteil { let ecken: MTLBuffer, folge: MTLBuffer, zahl: Int, lo: V3, hi: V3, stufen: [Int]; var mitte: V3 { (lo + hi) * 0.5 } }

func streu(_ a: Int, _ b: Int) -> Float { var h = UInt32(truncatingIfNeeded: a &* 374761393 &+ b &* 668265263); h = (h ^ (h >> 13)) &* 1274126177; return Float((h ^ (h >> 16)) & 0xFFFF) / 65535 }
