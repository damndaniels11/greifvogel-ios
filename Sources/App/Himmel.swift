import Foundation
import Metal

/// Himmel mit wandernder Sonne, Mond, Sternen und beleuchteten Wolken; berechnet dazu Licht, Dunst und Belichtung
final class Himmel: Zeichenbar {
    private var wolken: MTLTexture!, letzte: Float = -99; private(set) var nacht: Float = 0, werte = Rahmen()
    func lade() { wolken = Grafik.bild("wolken", srgb: false) }
    /// Licht nach Tageszeit. `eule`: Nachtsehen hellt das Bild auf und nimmt Farbe
    func stelle(_ t: Tageslauf, eule: Bool) {
        let wert = t.stunde + Float(t.tage) * 24 + (eule ? 1000 : 0); if abs(wert - letzte) < 0.0015 { return }; letzte = wert
        let so = t.sonne, mo = t.mond, s = so.y, tagw = weich(-0.16, 0.10, s), hell = weich(-0.02, 0.35, s), rot = weich(-0.20, 0.0, s) * (1 - weich(0.05, 0.42, s)); nacht = 1 - weich(-0.14, 0.03, s)
        func m(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
        let zenit = m(m(V3(0.0025, 0.0040, 0.010), V3(0.035, 0.070, 0.19), tagw), V3(0.085, 0.215, 0.52), hell)
        let rand = m(m(V3(0.008, 0.012, 0.024), V3(0.30, 0.27, 0.31), tagw), V3(0.52, 0.66, 0.82), hell)
        let glut = V3(1.35, 0.50, 0.16) * (rot * 1.1) + V3(0.42, 0.38, 0.30) * (hell * 0.55)
        let wolke = m(m(V3(0.010, 0.012, 0.018), V3(0.72, 0.42, 0.34), weich(-0.14, 0.05, s)), V3(1.05, 1.03, 1.0), hell), schatten = m(m(V3(0.004, 0.005, 0.009), V3(0.16, 0.14, 0.20), tagw), V3(0.44, 0.48, 0.55), hell)
        werte.zenit = SIMD4(zenit, 0); werte.rand = SIMD4(rand, 0); werte.glut = SIMD4(glut, 0); werte.wolke = SIMD4(wolke, 0); werte.wolkenSchatten = SIMD4(schatten, 0); werte.sonne = SIMD4(so, tagw); werte.mond = SIMD4(mo, (t.stunde + Float(t.tage) * 24) * 0.006)
        // Gerichtetes Licht: Sonne, nach der Daemmerung der Mond
        let sonnig = s > -0.045, richt = norm(sonnig ? V3(so.x, max(so.y, 0.06), so.z) : V3(mo.x, max(mo.y, 0.12), mo.z)); var f: V3
        if sonnig { f = m(V3(1.0, 0.42, 0.16), V3(1.0, 0.92, 0.79), weich(0.0, 0.34, s)) * (1.62 * weich(-0.045, 0.26, s)) } else { f = V3(0.42, 0.55, 0.92) * ((eule ? 0.30 : 0.20) * weich(-0.02, 0.25, mo.y) * weich(-0.045, -0.16, s)) }
        werte.licht = SIMD4(richt, nacht); werte.lichtFarbe = SIMD4(f, 0.68 * pow(2, nacht * (eule ? 2.45 : 1.45) + rot * 0.45))
        let um = m(m(V3(0.30, 0.42, 0.78) * (eule ? 0.105 : 0.055), V3(0.46, 0.46, 0.62) * 0.36, tagw), V3(0.46, 0.55, 0.70) * 0.62, hell), grund = m(um * 0.55, V3(0.52, 0.48, 0.34) * 0.40, hell)
        werte.umOben = SIMD4(um, misch(1.05, eule ? 0.62 : 0.50, nacht)); werte.umUnten = SIMD4(grund, t.stunde > 12 ? weich(22.5, 24, t.stunde) : weich(5.8, 4.6, t.stunde)); werte.nebel = SIMD4(rand * 0.94 + glut * (0.10 + 0.22 * rot), misch(2.1e-4, 1.35e-4, hell))
    }
    func bereite(_ z: Zeichner, _ b: Blick) {}
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) {}
    /// Zuletzt gezeichnet: nur dort, wo nichts davor steht
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) { z.nimm(e, "vs_himmel", "fs_himmel", .himmel); e.setFragmentTexture(wolken, index: 0); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3) }
}

/// Zeichen im Raum: Beute, Blickziel, Landeplatz
final class Marken: Zeichenbar {
    struct Marke { var ort: V3, gross: Float, farbe: SIMD4<Float>, form: Float }
    var liste: [Marke] = []; private var r: (b: MTLBuffer, o: Int)?, n = 0; var linien: Linien?; weak var verkehr: Verkehrsbild?
    func bereite(_ z: Zeichner, _ b: Blick) { n = liste.count; r = n == 0 ? nil : z.ring.lege(liste.flatMap { [SIMD4($0.ort - b.ort, $0.gross), $0.farbe, SIMD4($0.form, 0, 0, 0)] }) }
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) {}
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) { linien?.scheine(z, e); verkehr?.scheine(z, e); guard let r = r else { return }; z.nimm(e, "vs_marke", "fs_marke", .ueber); e.setVertexBuffer(r.b, offset: r.o, index: 1); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: n) }
}
