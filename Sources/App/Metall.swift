import UIKit
import Metal
import QuartzCore
import simd

/// Gemeinsame Werte eines Bildes, Aufbau wie `Rahmen` in Programme.metal
struct Rahmen {
    var sicht = matrix_identity_float4x4, s0 = matrix_identity_float4x4, s1 = matrix_identity_float4x4, s2 = matrix_identity_float4x4
    var kamera = SIMD4<Float>(0, 0, 0, 0), rechts = SIMD4<Float>(1, 0, 0, 1), hoch = SIMD4<Float>(0, 1, 0, 1), vor = SIMD4<Float>(0, 0, -1, 1000)
    var licht = SIMD4<Float>(0, 1, 0, 0), lichtFarbe = SIMD4<Float>(1, 1, 1, 1), umOben = SIMD4<Float>(1, 1, 1, 1), umUnten = SIMD4<Float>(1, 1, 1, 0), nebel = SIMD4<Float>(1, 1, 1, 0)
    var zenit = SIMD4<Float>(repeating: 0), rand = SIMD4<Float>(repeating: 0), glut = SIMD4<Float>(repeating: 0), wolke = SIMD4<Float>(repeating: 0), wolkenSchatten = SIMD4<Float>(repeating: 0), sonne = SIMD4<Float>(0, 1, 0, 1), mond = SIMD4<Float>(0, -1, 0, 0)
    var stufen = SIMD4<Float>(10, 50, 200, 900), vogel = SIMD4<Float>(0, 0, -3, 0), baum = SIMD4<Float>(60, 12, 1, 1)
    var jahr = SIMD4<Float>(1, 0, 0, 0), wetter = SIMD4<Float>(0, 0, 0, 0), luft = SIMD4<Float>(0, 0, 0, 9)
}

/// Kamera eines Bildes: Lage, Sichtkegel, Umrechnung zwischen Bild und Raum
struct Blick {
    var ort = V3(0, 0, 0), rechts = V3(1, 0, 0), hoch = V3(0, 1, 0), vor = V3(0, 0, -1), tx: Float = 1, ty: Float = 1
    static let nah: Float = 0.10
    /// `fov`: senkrechter Bildwinkel in Grad
    init(ort: V3, ziel: V3, auf: V3, fov: Float, seiten: Float) { self.ort = ort; vor = norm(ziel - ort); rechts = norm(simd_cross(vor, auf)); hoch = simd_cross(rechts, vor); ty = tan(fov * .pi / 360); tx = ty * seiten }
    /// Umgekehrte Tiefe mit unendlicher Ferne, bezogen auf die Kamera
    var matrix: simd_float4x4 {
        let r: V3 = rechts / tx, h: V3 = hoch / ty, a = SIMD4<Float>(r.x, h.x, 0, vor.x), b = SIMD4<Float>(r.y, h.y, 0, vor.y), c = SIMD4<Float>(r.z, h.z, 0, vor.z), d = SIMD4<Float>(0, 0, Blick.nah, 0); return simd_float4x4([a, b, c, d])
    }
    /// Quader im Sichtkegel?
    func sieht(_ lo: V3, _ hi: V3) -> Bool {
        let m = (lo + hi) * 0.5 - ort, h = (hi - lo) * 0.5
        func drin(_ n: V3) -> Bool { let a: Float = (m * n).sum(), q = V3(abs(n.x), abs(n.y), abs(n.z)); return a + (q * h).sum() > 0 }
        return drin(vor) && drin(vor * tx + rechts) && drin(vor * tx - rechts) && drin(vor * ty + hoch) && drin(vor * ty - hoch)
    }
    /// Bildpunkt (0...1, oben links 0) eines Ortes, nil hinter der Kamera
    func bild(_ p: V3) -> SIMD2<Float>? { let d = p - ort, t = (d * vor).sum(); return t < 0.05 ? nil : SIMD2(0.5 + 0.5 * (d * rechts).sum() / t / tx, 0.5 - 0.5 * (d * hoch).sum() / t / ty) }
    func strahl(_ q: SIMD2<Float>) -> V3 { norm(vor + rechts * ((q.x * 2 - 1) * tx) + hoch * ((1 - q.y * 2) * ty)) }
}

/// Fuellt je Bild wechselnde Daten in einen Ringspeicher
final class Ring {
    private let puffer: [MTLBuffer]; private var n = 0, o = 0; let groesse: Int
    init(_ bytes: Int) { groesse = bytes; puffer = (0..<Zeichner.bilder).map { _ in Grafik.puffer(bytes) } }
    func naechstes() { n = (n + 1) % puffer.count; o = 0 }
    func leihe(_ bytes: Int) -> (b: MTLBuffer, o: Int, p: UnsafeMutableRawPointer) { let a = o; if a + bytes > groesse { let zusatz = Grafik.puffer(bytes); return (b: zusatz, o: 0, p: zusatz.contents()) }; o = (o + bytes + 255) / 256 * 256; return (puffer[n], a, puffer[n].contents() + a) }
    func lege<T>(_ a: [T]) -> (b: MTLBuffer, o: Int) { let r = leihe(max(16, a.count * MemoryLayout<T>.stride)); a.withUnsafeBytes { q in if q.count > 0 { r.p.copyMemory(from: q.baseAddress!, byteCount: q.count) } }; return (r.b, r.o) }
}

/// Was gezeichnet wird, in Reihenfolge. Jeder Teil kennt Schatten und Bild
protocol Zeichenbar: AnyObject {
    /// Vorbereiten vor den Zeichengaengen: aussortieren, Ring fuellen
    func bereite(_ z: Zeichner, _ b: Blick)
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int)
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder)
}

/// Die Zeichenmaschine: drei Schattenkarten, ein Bildgang mit vierfacher Kantenglaettung direkt in den Bildschirm
final class Zeichner {
    static let bilder = 3, schattenSeite = 2048
    enum Art { case voll, schnitt, himmel, ueber, glanz, luft }
    /// Hoehe der Talsohle je 250-m-Feld; liegt hinter dem Rahmen im selben Speicher
    var tal = [Float](repeating: 0, count: 1408)
    let ring = Ring(12 << 20); private(set) var rahmen = Rahmen(), rahmenOrt: (b: MTLBuffer, o: Int)!, schattenMatrix: [simd_float4x4] = []
    private var wege: [String: MTLRenderPipelineState] = [:]; private let buch: MTLLibrary, schattenTex: MTLTexture; private var farbe: MTLTexture?, tiefe: MTLTexture?
    private let tiefSchreibt: MTLDepthStencilState, tiefHimmel: MTLDepthStencilState, tiefLiest: MTLDepthStencilState, tiefImmer: MTLDepthStencilState, tiefSchatten: MTLDepthStencilState; private let sperre = DispatchSemaphore(value: Zeichner.bilder)
    /// Rechenzeit der Grafikkarte fuer das letzte Bild in Millisekunden
    private(set) var grafikzeit: Float = 0; let riegel = NSLock()
    var schattenAn = true, zaehler = 0

    init() {
        let g = Grafik.geraet; buch = g.makeDefaultLibrary()!
        func tief(_ f: MTLCompareFunction, _ s: Bool) -> MTLDepthStencilState { let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = f; d.isDepthWriteEnabled = s; return g.makeDepthStencilState(descriptor: d)! }
        tiefSchreibt = tief(.greater, true); tiefHimmel = tief(.greaterEqual, false); tiefLiest = tief(.greater, false); tiefImmer = tief(.always, false); tiefSchatten = tief(.lessEqual, true)
        let t = MTLTextureDescriptor(); t.textureType = .type2DArray; t.pixelFormat = .depth32Float; t.width = Zeichner.schattenSeite; t.height = Zeichner.schattenSeite; t.arrayLength = 3; t.usage = [.renderTarget, .shaderRead]; t.storageMode = .private; schattenTex = g.makeTexture(descriptor: t)!
        // Alle Zeichenwege vorab uebersetzen, damit im Flug nichts stockt
        for (v, f, a) in [("vs_boden", "fs_boden", Art.voll), ("vs_haus", "fs_haus", .voll), ("vs_fernbaum", "fs_fernbaum", .schnitt), ("vs_laub", "fs_blatt", .schnitt), ("vs_nahbaum", "fs_rinde", .voll), ("vs_gras", "fs_gras", .schnitt), ("vs_linie", "fs_linie", .schnitt), ("vs_schein", "fs_schein", .glanz), ("vs_luft", "fs_luft", .luft), ("vs_luft", "fs_strahl", .glanz), ("vs_vogel", "fs_vogel", .schnitt), ("vs_auge", "fs_auge", .voll), ("vs_tier", "fs_tier", .voll), ("vs_tier", "fs_fahrzeug", .voll), ("vs_himmel", "fs_himmel", .himmel), ("vs_marke", "fs_marke", .ueber)] { _ = weg(v, f, a) }
        for (v, f) in [("vs_haus_s", ""), ("vs_nahbaum_s", ""), ("vs_nahbaum_s", "fs_blatt_s"), ("vs_vogel_s", "fs_blatt_s"), ("vs_tier_s", "")] { _ = schattenweg(v, f) }
    }
    /// Uebersetzt einen Zeichenweg. Geht das nicht, steht der Grund im Startprotokoll, bevor die App endet
    private func uebersetze(_ d: MTLRenderPipelineDescriptor) -> MTLRenderPipelineState {
        do { return try Grafik.geraet.makeRenderPipelineState(descriptor: d) } catch { Startspur.setze("Zeichenweg \(d.label ?? "?"): \(error.localizedDescription)"); fatalError("Zeichenweg \(d.label ?? "?"): \(error)") }
    }
    private func weg(_ v: String, _ f: String, _ a: Art) -> MTLRenderPipelineState {
        if let w = wege[v + f] { return w }; let d = MTLRenderPipelineDescriptor(); d.label = v + f; d.vertexFunction = buch.makeFunction(name: v); d.fragmentFunction = buch.makeFunction(name: f); d.rasterSampleCount = 4; d.depthAttachmentPixelFormat = .depth32Float; d.isAlphaToCoverageEnabled = a == .schnitt
        let c = d.colorAttachments[0]!; c.pixelFormat = .bgra8Unorm_srgb
        if a == .ueber || a == .glanz || a == .luft { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = a != .glanz ? .sourceAlpha : .one; c.destinationRGBBlendFactor = a != .glanz ? .oneMinusSourceAlpha : .one; c.sourceAlphaBlendFactor = .zero; c.destinationAlphaBlendFactor = .one }
        let w = uebersetze(d); wege[v + f] = w; return w
    }
    private func schattenweg(_ v: String, _ f: String) -> MTLRenderPipelineState {
        if let w = wege[v + f] { return w }; let d = MTLRenderPipelineDescriptor(); d.label = v + f; d.vertexFunction = buch.makeFunction(name: v); if !f.isEmpty { d.fragmentFunction = buch.makeFunction(name: f) }; d.depthAttachmentPixelFormat = .depth32Float; d.rasterSampleCount = 1
        let w = uebersetze(d); wege[v + f] = w; return w
    }
    /// Zeichenweg fuer den Bildgang waehlen
    func nimm(_ e: MTLRenderCommandEncoder, _ v: String, _ f: String, _ a: Art) { e.setRenderPipelineState(weg(v, f, a)); e.setDepthStencilState(a == .himmel ? tiefHimmel : a == .glanz || a == .luft ? tiefLiest : a == .ueber ? tiefImmer : tiefSchreibt) }
    func nimmSchatten(_ e: MTLRenderCommandEncoder, _ v: String, _ f: String = "") { e.setRenderPipelineState(schattenweg(v, f)) }
    /// Schattenkarte fuer Shader, die das Licht schon an der Ecke rechnen
    func setzeEckschatten(_ e: MTLRenderCommandEncoder, _ platz: Int) { e.setVertexTexture(schattenTex, index: platz) }
    func setzeSchatten(_ e: MTLRenderCommandEncoder, _ platz: Int) { e.setFragmentTexture(schattenTex, index: platz) }

    private func ziele(_ w: Int, _ h: Int) {
        if let f = farbe, f.width == w, f.height == h { return }
        func t(_ p: MTLPixelFormat) -> MTLTexture { let d = MTLTextureDescriptor(); d.textureType = .type2DMultisample; d.pixelFormat = p; d.width = w; d.height = h; d.sampleCount = 4; d.usage = .renderTarget
            #if targetEnvironment(simulator)
            d.storageMode = .private
            #else
            d.storageMode = .memoryless
            #endif
            return Grafik.geraet.makeTexture(descriptor: d)! }
        farbe = t(.bgra8Unorm_srgb); tiefe = t(.depth32Float)
    }
    /// Lichtmatrix einer Schattenkarte um einen Mittelpunkt (bezogen auf die Kamera), auf ganze Schattenpunkte gerundet, damit nichts flimmert
    private func lichtmatrix(_ l: V3, _ mitte: V3, _ r: Float, _ kam: V3) -> simd_float4x4 {
        let s = norm(simd_cross(abs(l.y) > 0.99 ? V3(1, 0, 0) : V3(0, 1, 0), l)), o = simd_cross(l, s), punkt = 2 * r / Float(Zeichner.schattenSeite)
        // Raster haengt an der Welt, nicht an der Kamera
        func rast(_ a: V3) -> Float { let fx: Double = Double(kam.x) * Double(a.x), fy: Double = Double(kam.y) * Double(a.y), fz: Double = Double(kam.z) * Double(a.z), fest: Double = fx + fy + fz, w: Double = fest + Double((mitte * a).sum()), q = (w / Double(punkt)).rounded() * Double(punkt); return Float(q - fest) }
        let tief: Float = max(160, r * 3), mx = rast(s), my = rast(o), mz = (mitte * l).sum()
        let a: V3 = s / r, b: V3 = o / r, c: V3 = l / (-2 * tief), t = SIMD4<Float>(-mx / r, -my / r, 0.5 + mz / (2 * tief), 1); return simd_float4x4([SIMD4<Float>(a.x, b.x, c.x, 0), SIMD4<Float>(a.y, b.y, c.y, 0), SIMD4<Float>(a.z, b.z, c.z, 0), t])
    }
    /// Fuer Kontrollbilder: alle Karten in jedem Bild neu
    var alleSchatten = false
    private var schattenFest: [simd_float4x4] = [], schattenOrt: [V3] = []
    /// Vor jedem Bild aufrufen: wartet, bis die Grafikkarte einen Speicherplatz frei hat
    func warte() { sperre.wait(); ring.naechstes() }
    /// Ein ganzes Bild. `hole` liefert das Bildschirmziel erst, wenn es gebraucht wird
    func bild(_ b: Blick, _ roh: Rahmen, _ teile: [Zeichenbar], breite: Int, hoehe: Int, hole: () -> MTLTexture?, zeige: (MTLCommandBuffer) -> Void) {
        zaehler += 1; ziele(breite, hoehe); var r = roh; let l = V3(r.licht.x, r.licht.y, r.licht.z), st = r.stufen
        r.sicht = b.matrix; r.kamera = SIMD4(b.ort.x, b.ort.y, b.ort.z, roh.kamera.w); r.rechts = SIMD4(b.rechts.x, b.rechts.y, b.rechts.z, b.tx); r.hoch = SIMD4(b.hoch.x, b.hoch.y, b.hoch.z, b.ty); r.vor = SIMD4(b.vor.x, b.vor.y, b.vor.z, Float(hoehe))
        func mitte(_ a: Float, _ e: Float) -> (V3, Float) { let m = (a + e) / 2, q = (b.tx * b.tx + b.ty * b.ty).squareRoot() * e, h = (e - a) / 2; return (b.vor * m, (h * h + q * q).squareRoot()) }
        // Die erste Karte liegt eng um den Vogel, damit jede Feder Schatten wirft
        let v = V3(roh.vogel.x, roh.vogel.y, roh.vogel.z), nah = min(st.x, 9); let (m1, r1) = mitte(0, st.y), (m2, r2) = mitte(0, st.z)
        // Die weiteren Karten halten zwei und vier Bilder lang; dazwischen wandert nur ihre Lage mit der Kamera mit
        let frisch = [true, zaehler % 2 == 0 || schattenOrt.count < 3 || alleSchatten, zaehler % 4 == 1 || schattenOrt.count < 3 || alleSchatten], neu = [lichtmatrix(l, v * 0.9, nah * 0.72, b.ort), lichtmatrix(l, m1, min(r1, st.y * 1.05), b.ort), lichtmatrix(l, m2, min(r2, st.z * 1.05), b.ort)]
        if schattenOrt.count < 3 { schattenOrt = [b.ort, b.ort, b.ort]; schattenFest = neu }; for k in 0..<3 { if frisch[k] || laenge(b.ort - schattenOrt[k]) > 12 { schattenFest[k] = neu[k]; schattenOrt[k] = b.ort } }
        schattenMatrix = (0..<3).map { k in let d = b.ort - schattenOrt[k]; var t = matrix_identity_float4x4; t.columns.3 = SIMD4(d.x, d.y, d.z, 1); return schattenFest[k] * t }; r.s0 = schattenMatrix[0]; r.s1 = schattenMatrix[1]; r.s2 = schattenMatrix[2]; r.stufen.x = laenge(v) + nah * 0.55
        rahmen = r; let gr = MemoryLayout<Rahmen>.stride, ro = ring.leihe(gr + 5632); withUnsafeBytes(of: &r) { ro.p.copyMemory(from: $0.baseAddress!, byteCount: gr) }; tal.withUnsafeBytes { (ro.p + gr).copyMemory(from: $0.baseAddress!, byteCount: 5632) }; rahmenOrt = (ro.b, ro.o); for t in teile { t.bereite(self, b) }
        guard let c = Grafik.reihe.makeCommandBuffer() else { sperre.signal(); return }
        for k in 0..<3 where schattenOrt[k] == b.ort || frisch[k] {
            let d = MTLRenderPassDescriptor(); d.depthAttachment.texture = schattenTex; d.depthAttachment.slice = k; d.depthAttachment.loadAction = .clear; d.depthAttachment.clearDepth = 1; d.depthAttachment.storeAction = .store
            guard let e = c.makeRenderCommandEncoder(descriptor: d) else { continue }; e.setDepthStencilState(tiefSchatten); e.setDepthBias(1.5, slopeScale: 2.0, clamp: 0.01); e.setVertexBuffer(rahmenOrt.b, offset: rahmenOrt.o, index: 0); var m = schattenMatrix[k]; e.setVertexBytes(&m, length: 64, index: 3); if schattenAn { for t in teile { t.schatten(self, e, k) } }; e.endEncoding()
        }
        guard let z = hole() else { c.addCompletedHandler { [sperre] _ in sperre.signal() }; c.commit(); return }
        let d = MTLRenderPassDescriptor(), a = d.colorAttachments[0]!; a.texture = farbe; a.resolveTexture = z; a.loadAction = .dontCare; a.storeAction = .multisampleResolve; d.depthAttachment.texture = tiefe; d.depthAttachment.loadAction = .clear; d.depthAttachment.clearDepth = 0; d.depthAttachment.storeAction = .dontCare
        if let e = c.makeRenderCommandEncoder(descriptor: d) { e.setVertexBuffer(rahmenOrt.b, offset: rahmenOrt.o, index: 0); e.setFragmentBuffer(rahmenOrt.b, offset: rahmenOrt.o, index: 0); for t in teile { t.male(self, e) }; e.endEncoding() }
        zeige(c); c.addCompletedHandler { [weak self, sperre] q in let ms = Float((q.gpuEndTime - q.gpuStartTime) * 1000); if let s = self, ms > 0, ms < 500 { s.riegel.lock(); s.grafikzeit += (ms - s.grafikzeit) * 0.06; s.riegel.unlock() }; sperre.signal() }; c.commit()
    }
    func grafikzeitLesen() -> Float { riegel.lock(); defer { riegel.unlock() }; return grafikzeit }
}
