import Foundation
import Metal

/// Himmel mit wandernder Sonne, Mond, Sternen und beleuchteten Wolken; berechnet dazu Licht, Dunst und Belichtung
final class Himmel: Zeichenbar {
    private var wolken: MTLTexture!; private(set) var nacht: Float = 0, werte = Rahmen()
    func lade() { wolken = Grafik.bild("wolken", srgb: false) }
    /// Licht nach Tageszeit. `eule`: Nachtsehen hellt das Bild auf und nimmt Farbe
    func stelle(_ t: Tageslauf, _ w: Wetter, nass: Float, eule: Bool) {
        let so = t.sonne, mo = t.mond, s = so.y, tagw = weich(-0.16, 0.10, s), hell = weich(-0.02, 0.35, s), rot = weich(-0.20, 0.0, s) * (1 - weich(0.05, 0.42, s)); nacht = 1 - weich(-0.14, 0.03, s)
        func m(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
        let decke = w.decke, grau = { (a: V3, k: Float) -> V3 in let g = a.x * 0.3 + a.y * 0.59 + a.z * 0.11; return a + (V3(g, g, g) * V3(0.96, 1.0, 1.06) - a) * k }
        let zenit = m(m(V3(0.0025, 0.0040, 0.010), V3(0.035, 0.070, 0.19), tagw), V3(0.085, 0.215, 0.52), hell)
        let rand = m(m(V3(0.008, 0.012, 0.024), V3(0.30, 0.27, 0.31), tagw), V3(0.52, 0.66, 0.82), hell)
        let glut = V3(1.35, 0.50, 0.16) * (rot * 1.1) + V3(0.42, 0.38, 0.30) * (hell * 0.55)
        let wolke = m(m(V3(0.010, 0.012, 0.018), V3(0.72, 0.42, 0.34), weich(-0.14, 0.05, s)), V3(1.05, 1.03, 1.0), hell), schatten = m(m(V3(0.004, 0.005, 0.009), V3(0.16, 0.14, 0.20), tagw), V3(0.44, 0.48, 0.55), hell)
        werte.zenit = SIMD4(zenit, t.mondphase); werte.rand = SIMD4(grau(rand, decke * 0.8) * (1 - 0.30 * decke), nass); werte.glut = SIMD4(glut * (1 - 0.92 * decke), 0); werte.wolke = SIMD4(wolke, 0); werte.wolkenSchatten = SIMD4(schatten, 0); werte.sonne = SIMD4(so, tagw); werte.mond = SIMD4(mo, (t.stunde + Float(t.tage) * 24) * 0.006)
        // Gerichtetes Licht: Sonne, nach der Daemmerung der Mond
        let sonnig = s > -0.045, richt = norm(sonnig ? V3(so.x, max(so.y, 0.06), so.z) : V3(mo.x, max(mo.y, 0.12), mo.z)); var f: V3
        let mondhoch = weich(-0.02, 0.25, mo.y) * t.mondlicht, mondstark = max(0.38, mondhoch) * weich(-0.045, -0.16, s), truebe: Float = 1 - 0.93 * weich(0.25, 1, decke)
        if sonnig { f = m(V3(1.0, 0.42, 0.16), V3(1.0, 0.92, 0.79), weich(0.0, 0.34, s)) * (1.62 * weich(-0.045, 0.26, s)) } else { f = V3(0.42, 0.55, 0.92) * ((eule ? 0.32 : 0.22) * mondstark) }; f = f * truebe
        werte.licht = SIMD4(richt, nacht); werte.lichtFarbe = SIMD4(f, 0.68 * (1 + 0.28 * decke * hell) * (1 + 0.30 * weich(0.62, 0.25, s) * weich(0.05, 0.2, s)) * pow(2, nacht * (eule ? 2.50 : 1.95) + rot * 0.45))
        let um = m(m(V3(0.30, 0.42, 0.78) * (eule ? 0.115 : 0.072), V3(0.46, 0.46, 0.62) * 0.36, tagw), V3(0.46, 0.55, 0.70) * 0.62, hell), grund = m(um * 0.55, V3(0.52, 0.48, 0.34) * 0.40, hell)
        let offen = grau(um, decke * 0.85) * (1 + 0.30 * decke), weiss = 1 + 0.9 * w.schneedecke * hell
        let unten: V3 = grau(grund, 0.8 * w.schneedecke) * (weiss * (1 - 0.25 * decke)); werte.umOben = SIMD4(offen, misch(1.05, eule ? 0.62 : 0.50, nacht)); werte.umUnten = SIMD4(unten, t.stunde > 12 ? weich(22.5, 24, t.stunde) : weich(5.8, 4.6, t.stunde)); let n0: V3 = grau(rand, decke * 0.85) * (0.94 - 0.28 * decke), n1: V3 = glut * ((0.10 + 0.22 * rot) * (1 - decke)), dicht: Float = 1 + 0.8 * decke + 5 * w.regen + 7 * w.schnee; werte.nebel = SIMD4(n0 + n1, misch(2.1e-4, 1.35e-4, hell) * dicht)
        let a = t.aufgang, tau = weich(a - 0.4, a + 0.3, t.stunde) * weich(a + 3.4, a + 1.6, t.stunde) * (1 - weich(0.3, 0.7, decke))
        werte.jahr = SIMD4(t.laub, t.herbst, t.bluete, t.raps); werte.wetter = SIMD4(w.schneedecke, w.naesse, w.nebel, t.maigruen); werte.luft = SIMD4(t.gras, decke, tau, 9)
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

/// Regen, Schnee, fallendes Laub, Lichtstrahlen im Wald und Spinnweben im Tau. Die Grafikkarte wuerfelt alles selbst
final class Luftbild: Zeichenbar {
    private struct Sorte { var art: SIMD4<Float>, zug: SIMD4<Float> }
    private var liste: [(s: Sorte, n: Int, strahl: Bool)] = []; var hoehe: MTLTexture?
    /// `wald`: wie viel Wald um die Kamera steht, `tief`: Hoehe der Kamera ueber Grund
    func stelle(_ t: Tageslauf, _ w: Wetter, wind: V3, wald: Float, tief: Float, sonne: Float, tau: Float) {
        liste.removeAll(keepingCapacity: true); func dazu(_ a: Float, _ n: Int, _ kasten: Float, _ stark: Float, _ zug: V3, _ raster: Float = 0) { if n > 0 { liste.append((Sorte(art: SIMD4(a, Float(n), kasten, stark), zug: SIMD4(zug, raster)), n, a == 3)) } }
        let fall = weich(0.02, 0.30, t.laub) * weich(1, 0.80, t.laub) * (t.jahrtag > 200 ? 1 : 0) * wald
        dazu(2, Int(300 * fall * (0.5 + w.wind)), 20, 1, wind * (0.3 + 0.9 * w.wind) - V3(0, 1.1, 0))
        let schraeg = weich(0.06, 0.20, sonne) * weich(0.85, 0.50, sonne) * (1 - weich(0.2, 0.7, w.decke)); if wald > 0.35, tief < 30, schraeg > 0.02 { let dunst: Float = 0.35 + 1.2 * w.nebel + 0.4 * tau, dach: Float = 0.3 + 0.7 * t.laub; dazu(3, 169, 13, schraeg * 0.75 * wald * dunst * dach, V3(0, 0, 0), 3.3) }
        if tau > 0.05, tief < 9, w.schneedecke < 0.1 { dazu(4, 225, 15, tau * (t.herbst > 0.1 || t.jahrtag > 230 ? 1 : 0.55), V3(0, 0, 0), 1.9) }
        dazu(0, Int(5600 * w.regen), 17, 1, wind * (0.4 + 2.6 * w.wind) - V3(0, 9.2, 0)); dazu(1, Int(5200 * w.schnee), 15, 1, wind * (0.2 + 1.6 * w.wind) - V3(0, 1.25, 0))
    }
    func bereite(_ z: Zeichner, _ b: Blick) {}
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) {}
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) {
        guard let h = hoehe else { return }
        for l in liste { z.nimm(e, "vs_luft", l.strahl ? "fs_strahl" : "fs_luft", l.strahl ? .glanz : .luft); var s = l.s; e.setVertexBytes(&s, length: 32, index: 1); e.setVertexTexture(h, index: 0); z.setzeEckschatten(e, 1); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: l.n) }
    }
}
