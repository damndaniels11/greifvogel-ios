import UIKit
import Metal
import simd

/// Das sichtbare Revier: Gelaende, Haeuser, Baeume, Gras, Zaeune. Alles liegt vom Start an im Grafikspeicher, je Bild werden nur Listen sichtbarer Teile geschrieben
final class Landschaft: Zeichenbar {
    let welt: Welt, linien: Linien
    struct Baum { var p: V3, art: Int, s: Float, farbe: UInt32, rang: Float }
    private struct BaumI { var x: Float, y: Float, z: Float, s: Float, f: UInt32 }
    private struct NahI { var ort: SIMD4<Float>, ton: SIMD4<Float>, vor: SIMD4<Float> }
    private struct Kachel { var ort: SIMD2<Float>, schritt: Float, nah: Float, fern: Float, a: Float = 0, b: Float = 0, c: Float = 0 }
    private struct GrasRing { var kachel: Float, weite: Float, zahl: Float, gross: Float, breit: Float, hoch: Float, saat: Float, x: Float = 0 }
    /// Breite und Hoehe der zehn Baumformen in Metern: Eiche, Buche, Eiche, Buche, Buche, Fichte, Kiefer, Obst, Obst, Weissdorn
    static let mass: [SIMD2<Float>] = [SIMD2(13.91, 19.64), SIMD2(12.69, 21.81), SIMD2(14.34, 17.85), SIMD2(13.51, 23.37), SIMD2(10.72, 15.84), SIMD2(7.88, 22.00), SIMD2(7.85, 18.82), SIMD2(5.31, 5.51), SIMD2(4.92, 4.68), SIMD2(5.18, 4.50)]
    /// Guete: Reichweite der voll gezeichneten Baeume und Dichte des Grases
    var nahWeite: Float = 58, nahZahl = 150, grasDichte: Float = 1

    // Gelaende
    private(set) var hoeheTex: MTLTexture!
    private var normalTex: MTLTexture!, luft: MTLTexture!, luftNah: MTLTexture!, land: MTLTexture!, bahn: MTLTexture!, artTex: MTLTexture!, wuchsTex: MTLTexture!, boden: [MTLTexture] = [], gitter: MTLBuffer!
    private var spannen: [[SIMD2<Float>]] = []; private static let w0 = SIMD2<Int>(-8192, -8192), stufen = 6, radius: Float = 560
    private var kacheln: (b: MTLBuffer, o: Int)!, kachelZahl = 0
    // Haeuser
    private var haus: [Netzteil?] = [], hausSicht: [(Int, SIMD4<Float>, Int)] = [], waende: MTLTexture!, fenster: MTLTexture!
    // Baeume
    private var baeume: [[Baum]] = Array(repeating: [], count: 44 * 32), baumPuffer: MTLBuffer!, baumAnfang: [Int] = [], baumHoehe: [SIMD2<Float>] = [], baumSicht: [(Int, Int, SIMD4<Float>)] = [], baumTex: MTLTexture!, zweigTex: MTLTexture!, rindeTex: MTLTexture!
    /// Drei Feinheiten je Baum: alle Blaetter und Zweige, halb so viele groessere Blaetter, ein Viertel
    private struct Form { var ecken: MTLBuffer, blatt: [(MTLBuffer, Int)], holz: [(MTLBuffer, Int)], hoch: Float, breit: Float, sortiert: [[MTLBuffer]] = [] }
    /// Eng anliegende Vierecke um die 16 Zweige der Blatttextur, als Anteile ihrer Kachel: drei Viertel jeder Blattflaeche waeren sonst leer und trotzdem zu rechnen
    private static let zuschnitt: [[SIMD2<Float>]] = [[SIMD2(0.253, 1.015), SIMD2(0.261, 0.116), SIMD2(0.710, 0.064), SIMD2(0.856, 0.962)], [SIMD2(0.507, 1.006), SIMD2(0.080, 0.255), SIMD2(0.711, 0.021), SIMD2(0.811, 0.768)], [SIMD2(0.836, 0.961), SIMD2(0.246, 1.014), SIMD2(0.393, 0.135), SIMD2(0.884, 0.072)], [SIMD2(0.644, 1.016), SIMD2(0.186, 0.937), SIMD2(0.291, 0.076), SIMD2(0.905, 0.075)], [SIMD2(0.244, 0.982), SIMD2(0.166, 0.104), SIMD2(0.799, -0.015), SIMD2(0.805, 1.001)], [SIMD2(0.686, 1.014), SIMD2(0.200, 0.963), SIMD2(0.058, 0.027), SIMD2(0.790, 0.056)], [SIMD2(0.746, 1.016), SIMD2(0.102, 0.951), SIMD2(0.249, 0.003), SIMD2(0.901, 0.061)], [SIMD2(0.834, 1.013), SIMD2(0.135, 0.966), SIMD2(0.325, 0.131), SIMD2(0.875, -0.014)], [SIMD2(0.066, 0.964), SIMD2(0.303, 0.024), SIMD2(0.646, -0.014), SIMD2(0.908, 1.014)], [SIMD2(0.045, 0.975), SIMD2(0.431, 0.062), SIMD2(0.745, 0.037), SIMD2(0.927, 1.007)], [SIMD2(0.424, 1.015), SIMD2(0.032, 0.041), SIMD2(0.468, -0.016), SIMD2(0.651, 0.946)], [SIMD2(0.502, 1.015), SIMD2(0.213, 0.190), SIMD2(0.882, -0.016), SIMD2(0.886, 0.264)], [SIMD2(0.785, 0.644), SIMD2(0.486, 1.002), SIMD2(0.154, 0.190), SIMD2(0.801, 0.079)], [SIMD2(0.554, 1.014), SIMD2(0.090, 0.210), SIMD2(0.509, 0.094), SIMD2(0.875, 0.535)], [SIMD2(0.468, 1.000), SIMD2(0.019, 0.339), SIMD2(0.632, -0.016), SIMD2(0.782, 0.533)], [SIMD2(0.525, 1.015), SIMD2(0.267, 0.548), SIMD2(0.498, -0.006), SIMD2(0.938, 0.342)]]
    /// Blickrichtungen, fuer die das Laub jedes Baums von vorn nach hinten geordnet bereitliegt: was vorn steht, erspart der Grafikkarte alles dahinter
    private static let blickwinkel: [V3] = (0..<8).map { let w = Float($0) * .pi / 4; return V3(sin(w), 0, -cos(w)) } + [V3(0, -1, 0), V3(0, 1, 0)]
    private var formen: [Form] = [], nah: [(art: Int, fein: Int, richt: Int, b: MTLBuffer, o: Int, n: Int)] = [], nahSchatten: [[(art: Int, b: MTLBuffer, o: Int, n: Int)]] = [[], [], []], nahOrt = V3(-9999, 0, 0), nahAlle: [(d: Float, art: Int, i: NahI)] = [], nahGrenze: Float = 60, plaetze: [[SIMD3<Float>]] = [], richtung: [[SIMD3<Float>]] = []
    // Gras
    private var grasTex: MTLTexture!, gras: [(ring: GrasRing, b: MTLBuffer, o: Int, kacheln: Int)] = []
    private static let ringe = [GrasRing(kachel: 6, weite: 32, zahl: 800, gross: 1, breit: 0.16, hoch: 48, saat: 11), GrasRing(kachel: 16, weite: 88, zahl: 1000, gross: 1.25, breit: 0.24, hoch: 110, saat: 5003), GrasRing(kachel: 42, weite: 190, zahl: 1150, gross: 1.6, breit: 0.44, hoch: 190, saat: 90001), GrasRing(kachel: 96, weite: 420, zahl: 1300, gross: 2.7, breit: 0.48, hoch: 300, saat: 700001)]
    private let roh: (haus: Data, land4: Data); private var rapsTex: MTLTexture!, kahlTex: MTLTexture!, zweigKahl: MTLTexture!, bluetenTex: MTLTexture!

    init(welt: Welt) { self.welt = welt; roh = (Lader.roh("haus"), Lader.roh("land4")); linien = Linien(welt) }
    func gebaeude(_ fein: Set<Int32>) -> Gebaeude { Gebaeude(roh.haus, fein: fein) }

    /// Einmaliger Aufbau der ganzen Karte. Danach wird nichts mehr nachgeladen
    func baue(_ fort: @escaping (Float, String) -> Void) {
        fort(0.05, "Luftbild und Gelände"); gelaende(); fort(0.35, "32.000 Häuser werden gebaut"); hausbau(); fort(0.55, "Zäune und Leitungen werden gezogen"); linien.baue(); fort(0.70, "400.000 Bäume wachsen"); wald(); formenBauen(); fort(0.95, "Gras wächst"); grasTex = Grafik.bild("gras", "png")
    }

    // MARK: Gelaende
    private func gelaende() {
        let w = welt; hoeheTex = w.h.withUnsafeBytes { Grafik.karte($0.baseAddress!, w.nx, w.ny, .r16Uint, 2) }
        // Neigung als Textur: das Licht bleibt gleich, egal wie fein das Netz gerade ist
        var nn = [UInt8](repeating: 128, count: w.nx * w.ny * 2)
        nn.withUnsafeMutableBufferPointer { q in DispatchQueue.concurrentPerform(iterations: w.ny) { j in func h(_ i: Int, _ j: Int) -> Float { Float(w.h[min(w.ny - 1, max(0, j)) * w.nx + min(w.nx - 1, max(0, i))]) / 256 }; for i in 0..<w.nx { let n = norm(V3(h(i - 1, j) - h(i + 1, j), 8, h(i, j - 1) - h(i, j + 1))); q[(j * w.nx + i) * 2] = UInt8(klemme(n.x * 127 + 128, 0, 255)); q[(j * w.nx + i) * 2 + 1] = UInt8(klemme(n.z * 127 + 128, 0, 255)) } } }
        normalTex = nn.withUnsafeBytes { Grafik.textur($0.baseAddress!, w.nx, w.ny, .rg8Unorm, 2) }
        luft = Grafik.astc("luft") ?? Grafik.bild("boden"); luftNah = Grafik.astc("luftnah") ?? luft; print("LUFTBILD", luft.width, luftNah.width)
        // Wiese, Acker, Wald und Wasser weich verteilt; der Wuchs des Grases steht in einer eigenen Karte
        var l = [UInt8](roh.land4.dropFirst(8)), wu = [UInt8](repeating: 0, count: w.lx * w.ly); for j in 0..<w.ly { for i in 0..<w.lx { let o = (w.ly - 1 - j) * w.lx + i; wu[o] = l[o * 4 + 3]; l[o * 4 + 3] = w.land[j * w.lx + i] == Boden.wasser.rawValue ? 255 : 0 } }
        rapsTex = Grafik.rohtextur(Lader.roh("raps"), .r8Unorm, 1)
        land = l.withUnsafeBytes { Grafik.textur($0.baseAddress!, w.lx, w.ly, .rgba8Unorm, 4) }; wuchsTex = wu.withUnsafeBytes { Grafik.karte($0.baseAddress!, w.lx, w.ly, .r8Unorm, 1) }; artTex = w.land.withUnsafeBytes { Grafik.karte($0.baseAddress!, w.lx, w.ly, .r8Uint, 1) }
        bahn = Grafik.rohtextur(Lader.roh("weg"), .rg8Unorm, 2); boden = ["d_wiese", "d_acker", "d_wald", "d_weg"].map { Grafik.bild($0) }
        var i: [UInt32] = []; for j in 0..<32 { for k in 0..<32 { let a = UInt32(j * 33 + k); i += [a, a + 1, a + 34, a, a + 34, a + 33] } }; gitter = Grafik.folge(i)
        // Hoehenspanne jedes Knotens, auch fuer das gespiegelte Land jenseits des Kartenrands
        func spiegel(_ i: Int, _ n: Int) -> Int { let p = 2 * (n - 1); var k = i % p; if k < 0 { k += p }; return k < n ? k : p - k }
        let nx = 224, ny = 192; var s0 = [SIMD2<Float>](repeating: SIMD2(0, 0), count: nx * ny)
        s0.withUnsafeMutableBufferPointer { q in DispatchQueue.concurrentPerform(iterations: ny) { j in for i in 0..<nx { var lo: Float = 1e9, hi: Float = -1e9; for b in stride(from: 0, through: 32, by: 2) { for a in stride(from: 0, through: 32, by: 2) { let h = Float(w.h[spiegel(j * 32 + b + Landschaft.w0.y / 4, w.ny) * w.nx + spiegel(i * 32 + a + Landschaft.w0.x / 4, w.nx)]) / 256; lo = min(lo, h); hi = max(hi, h) } }; q[j * nx + i] = SIMD2(lo - 3, hi + 3) } } }
        spannen = [s0]; var bx = nx, by = ny; for _ in 1..<Landschaft.stufen { let v = spannen.last!; var n = [SIMD2<Float>](); let cx = bx / 2, cy = by / 2; for j in 0..<cy { for i in 0..<cx { let q = [v[j * 2 * bx + i * 2], v[j * 2 * bx + i * 2 + 1], v[(j * 2 + 1) * bx + i * 2], v[(j * 2 + 1) * bx + i * 2 + 1]]; n.append(SIMD2(q.map { $0.x }.min()!, q.map { $0.y }.max()!)) } }; spannen.append(n); bx = cx; by = cy }
    }
    private func waehleKacheln(_ b: Blick) -> [Kachel] {
        var aus: [(Float, Kachel)] = []; aus.reserveCapacity(400)
        func knoten(_ l: Int, _ i: Int, _ j: Int) {
            let g = Float(128 << l), x = Float(Landschaft.w0.x) + Float(i) * g, n = Float(Landschaft.w0.y) + Float(j) * g, h = spannen[l][j * (224 >> l) + i], lo = V3(x, h.x, -n - g), hi = V3(x + g, h.y, -n); guard b.sieht(lo, hi) else { return }
            let q = pointwiseMax(pointwiseMin(b.ort, hi), lo) - b.ort, d = laenge(q)
            if l > 0, d < Landschaft.radius * Float(1 << (l - 1)) { for a in 0..<4 { knoten(l - 1, i * 2 + a % 2, j * 2 + a / 2) }; return }
            let r = Landschaft.radius * Float(1 << l); aus.append((d, Kachel(ort: SIMD2(x, n), schritt: Float(4 << l), nah: l == Landschaft.stufen - 1 ? 1e8 : r * 0.85, fern: l == Landschaft.stufen - 1 ? 2e8 : r)))
        }
        let o = Landschaft.stufen - 1; for j in 0..<(192 >> o) { for i in 0..<(224 >> o) { knoten(o, i, j) } }
        return aus.sorted { $0.0 < $1.0 }.map { $0.1 }
    }

    // MARK: Haeuser
    private func hausbau() {
        let roh = self.roh.haus; var l = Leser(roh); let kopf = l.feld(UInt32.self, 704); var anfang = [Int](repeating: 0, count: 352), o = 704 * 4; for c in 0..<352 { anfang[c] = o; o += 4 + Int(kopf[c * 2]) * 36 + Int(kopf[c * 2 + 1]) * 27 }
        haus = [Netzteil?](repeating: nil, count: 352); let riegel = NSLock()
        DispatchQueue.concurrentPerform(iterations: 352) { [self] c in
            let nq = Int(kopf[c * 2]), nt = Int(kopf[c * 2 + 1]); if nq + nt == 0 { return }; var l = Leser(roh); l.p = anfang[c]; let z0 = l.feld(Float.self, 1)[0], bytes = l.feld(UInt8.self, nq * 36 + nt * 27), ox = Float(c % 22) * 500 + 250, on = Float(c / 22) * 500 + 250; var m = Netz(); m.p.reserveCapacity(nq * 4 + nt * 3)
            func punkt(_ i: Int) -> V3 { func s(_ k: Int) -> Float { Float(Int16(bitPattern: UInt16(bytes[i + k]) | UInt16(bytes[i + k + 1]) << 8)) / 50 }; return V3(ox + s(0), z0 + s(4), -(on + s(2))) }
            func flaeche(_ i: Int, _ k: Int) {
                let q = (0..<k).map { punkt(i + $0 * 9) }; var nn = norm(simd_cross(q[1] - q[0], q[2] - q[0])); let art = Int(bytes[i + 15]), fest = art >= 5 && art != 11; if nn.y < -0.02, !fest { nn = -nn }
                func lin(_ v: UInt8) -> Float { pow(Float(v) / 255, 2.2) }
                let f = SIMD4<Float>(lin(bytes[i + 6]), lin(bytes[i + 7]), lin(bytes[i + 8]), 1), e = UInt32(m.p.count), y0 = q.map { $0.y }.min()!, y1 = q.map { $0.y }.max()!, wand = abs(nn.y) < 0.1
                if art > 0 {
                    m.art = [0, 5, 6, 7, 3, 8, 9, 10, 11, 12, 13, 14, 15, 16][min(13, art)]; let quer = wand ? norm(V3(q[1].x - q[0].x, 0, q[1].z - q[0].z) + V3(1e-5, 0, 0)) : norm(V3(nn.z, 0, -nn.x) + V3(0.0001, 0, 0)), ab = simd_cross(nn, quer)
                    for p in q { m.uv.append(SIMD2(((p - q[0]) * quer).sum() + streu(i, c) * 7, wand ? p.y - y0 : abs(((p - q[0]) * ab).sum()))) }
                } else if wand, k == 4 {
                    // Wand: ganze Geschosse und Fensterachsen, damit nichts angeschnitten wird
                    m.art = 0; let d = q[1] - q[0], L = laenge(V3(d.x, 0, d.z)), e0 = norm(V3(d.x, 0, d.z)), ach = (L / 3.0).rounded(), st = max(1, ((y1 - y0 - 0.5) / 2.8).rounded()); for p in q { let t = ((p - q[0]) * e0).sum() / max(L, 0.01); m.uv.append(SIMD2(L < 1.7 ? -1 : klemme(t, 0, 1) * max(1, ach) * 0.9999, klemme((p.y - y0) / max(0.1, y1 - y0), 0, 1) * st * 0.9999)) }
                } else if wand { m.art = 3; for _ in q { m.uv.append(SIMD2(0, 0)) } }
                else if nn.y < 0.985 { m.art = 1; let quer = norm(V3(nn.z, 0, -nn.x)), steil = max(0.05, (1 - nn.y * nn.y).squareRoot()); for p in q { m.uv.append(SIMD2(((p - q[0]) * quer).sum(), (y1 - p.y) / steil)) } }
                else { m.art = 2; for _ in q { m.uv.append(SIMD2(0, 0)) } }
                m.p += q; if art >= 12 {
                    // Steilwand: jede Ecke traegt Ton, Kennwert und Tiefe unter der Kante
                    for v in 0..<k { let o = i + v * 9; m.n.append(nn); m.f.append(art == 13 && v == 0 ? SIMD4(f.x, Float(bytes[o + 7]) / 255, Float(bytes[o + 8]) / 255, 1) : SIMD4(art == 13 ? f.x : Float(bytes[i + 6]) / 255, Float(bytes[o + 7]) / 255, Float(bytes[o + 8]) / 255, 1)); m.arten.append(m.art) }
                } else { for _ in 0..<k { m.n.append(nn); m.f.append(f); m.arten.append(m.art) } }; m.i += k == 4 ? [e, e + 1, e + 2, e, e + 2, e + 3] : [e, e + 1, e + 2]
                if art == 0, wand, k == 4 { anbauten(&m, q, nn, y0, y1, f, i &+ c &* 7919) }
                guard art == 0, k == 4, nn.y > 0.4, nn.y < 0.96 else { return }
                let zu = streu(Int(q[0].x * 3), Int(q[0].z * 3)), un = (q[0] + q[1]) / 2, ob = (q[2] + q[3]) / 2, br = q[1] - q[0], B = laenge(br), H = laenge(ob - un); if B < 5 || H < 3 { return }; let ex = norm(br), ey = norm(ob - un), mi = (un + ob) / 2
                // Dachrinne und First
                m.art = 12; let ri = un - V3(0, 0.03, 0) + V3(nn.x, 0, nn.z) * 0.07; kasten(&m, ri - ex * B / 2, ri + ex * B / 2, 0.12, 0.10, SIMD4(0.24, 0.20, 0.17, 1)); m.art = 1; let fi = ob + V3(0, 0.05, 0); kasten(&m, fi - ex * B / 2, fi + ex * B / 2, 0.26, 0.12, f * 0.8)
                if nn.z > 0.25, zu < 0.20 { m.art = 4; let b2 = B * 0.34, h2 = min(H * 0.34, 2.6), o = mi + nn * 0.10; m.viereck(o - ex * b2 - ey * h2, o + ex * b2 - ey * h2, o + ex * b2 + ey * h2, o - ex * b2 + ey * h2, nn, [SIMD2(0, 0), SIMD2(b2 * 2, 0), SIMD2(b2 * 2, h2 * 2), SIMD2(0, h2 * 2)], SIMD4(1, 1, 1, 1)) }       // Solaranlage auf Suedseiten
                else if zu > 0.45, zu < 0.80 {                                                  // Schornstein mit Abdeckung nahe am First
                    let o = ob - ey * 0.9 + ex * (B * (zu - 0.62)), t = ob.y + 0.75; m.art = 3; pfosten(&m, V3(o.x, o.y - 0.7, o.z), t, 0.30, SIMD4(0.20, 0.085, 0.06, 1)); m.art = 2; pfosten(&m, V3(o.x, t, o.z), t + 0.07, 0.38, SIMD4(0.16, 0.16, 0.16, 1)); m.art = 10; pfosten(&m, V3(o.x, t + 0.07, o.z), t + 0.10, 0.18, SIMD4(0.02, 0.02, 0.02, 1))
                } else if zu > 0.84, B > 8, H > 4.5 {                                            // Gaube mit Fenster
                    let o: V3 = mi - ey * (H * 0.08), v: V3 = norm(V3(nn.x, 0, nn.z)), b2: Float = 1.15, tief: Float = min(H * 0.34, 2.2), oben: V3 = o + ey * tief, h0: Float = oben.y - o.y, vo: V3 = o + nn * 0.02, a: V3 = vo - ex * b2, b: V3 = vo + ex * b2, c2: V3 = b + V3(0, h0, 0), d2: V3 = a + V3(0, h0, 0)
                    m.art = 0; m.viereck(a, b, c2, d2, v, [SIMD2(0, 1), SIMD2(0.9999, 1), SIMD2(0.9999, 1.9999), SIMD2(0, 1.9999)], SIMD4(0.74, 0.72, 0.68, 1)); m.art = 1; for s in [Float(-1), 1] { let w = o + ex * b2 * s, k = UInt32(m.p.count); m.p += [w + nn * 0.02, w + V3(0, h0, 0), oben + ex * b2 * s]; m.n += [ex * s, ex * s, ex * s]; m.uv += [SIMD2(0, 0), SIMD2(0, h0), SIMD2(1, h0)]; m.f += [f, f, f]; m.arten += [1, 1, 1]; m.i += [k, k + 1, k + 2] }
                    let vv: V3 = v * 0.25, eq: V3 = ex * 0.2, r0: V3 = d2 + vv - eq, r1: V3 = c2 + vv + eq, h1: V3 = oben + V3(0, 0.30, 0) - v * 0.5; m.viereck(r0, r1, h1 + ex * (b2 + 0.2), h1 - ex * (b2 + 0.2), norm(V3(0, 1, 0) + v * 0.15), [SIMD2(0, 2), SIMD2(2.7, 2), SIMD2(2.7, 0), SIMD2(0, 0)], f)
                }
            }
            for i in 0..<nq { flaeche(i * 36, 4) }; for i in 0..<nt { flaeche(nq * 36 + i * 27, 3) }
            // Steilwaende weich schattieren: benachbarte Flaechen teilen sich die Normale ihrer gemeinsamen Ecken
            var mittel: [SIMD4<Int32>: V3] = [:]; func ecke(_ v: Int) -> SIMD4<Int32> { let p = m.p[v] * 50; return SIMD4(Int32(p.x.rounded()), Int32(p.y.rounded()), Int32(p.z.rounded()), Int32(m.arten[v])) }
            for v in m.p.indices where m.arten[v] >= 15 { mittel[ecke(v), default: V3(0, 0, 0)] += m.n[v] }; if !mittel.isEmpty { for v in m.p.indices where m.arten[v] >= 15 { m.n[v] = norm(mittel[ecke(v)]! + m.n[v] * 0.6) } }
            let t = m.teil(nachGroesse: true); riegel.lock(); haus[c] = t; riegel.unlock()
        }
        waende = Grafik.stapel(["d_putz", "d_stein", "d_ziegel"], 512); fenster = Grafik.bild("fenster", "png")
    }
    private func kasten(_ m: inout Netz, _ a: V3, _ b: V3, _ br: Float, _ h: Float, _ f: SIMD4<Float>) {
        let d = norm(b - a), s = norm(simd_cross(d, V3(0, 1, 0))) * (br / 2), o = norm(simd_cross(s, d)) * (h / 2), L = laenge(b - a); let c: [V3] = [s - o, s + o, o - s, V3(0, 0, 0) - s - o], sn = norm(s), on = norm(o), nn: [V3] = [sn, on, V3(0, 0, 0) - sn, V3(0, 0, 0) - on]
        for k in 0..<4 { let u = c[k], v = c[(k + 1) % 4]; m.viereck(a + u, b + u, b + v, a + v, nn[k], [SIMD2(0, 0), SIMD2(L, 0), SIMD2(L, br), SIMD2(0, br)], f) }
    }
    private func pfosten(_ m: inout Netz, _ u: V3, _ oben: Float, _ r: Float, _ f: SIMD4<Float>) {
        let c = [V3(-r, 0, -r), V3(r, 0, -r), V3(r, 0, r), V3(-r, 0, r)], h = V3(0, oben - u.y, 0); for s in 0..<4 { let a = u + c[s], b = u + c[(s + 1) % 4]; m.viereck(a, b, b + h, a + h, norm(c[s] + c[(s + 1) % 4]), [SIMD2(0, 0), SIMD2(2 * r, 0), SIMD2(2 * r, h.y), SIMD2(0, h.y)], f) }; m.viereck(u + c[0] + h, u + c[1] + h, u + c[2] + h, u + c[3] + h, V3(0, 1, 0), [], f)
    }
    /// Haustuer mit Stufe und Vordach, Fensterbaenke, Fallrohr: gibt den Waenden Tiefe
    private func anbauten(_ m: inout Netz, _ q: [V3], _ n: V3, _ y0: Float, _ y1: Float, _ f: SIMD4<Float>, _ saat: Int) {
        let d = q[1] - q[0], L = laenge(V3(d.x, 0, d.z)); if L < 5 || y1 - y0 < 3.2 { return }; let e = norm(V3(d.x, 0, d.z)), z = streu(saat, 17), grund = V3(q[0].x, 0, q[0].z), g = { (t: Float, y: Float, a: Float) -> V3 in grund + e * t + n * a + V3(0, y, 0) }
        m.art = 12; let t0: Float = z < 0.5 ? 0.12 : L - 0.12; kasten(&m, g(t0, y0 + 0.3, 0.07), g(t0, y1 - 0.05, 0.07) + V3(0.001, 0, 0), 0.09, 0.09, SIMD4(0.26, 0.24, 0.22, 1))
        guard z > 0.62, L > 7 else { return }; let t = L * (0.3 + 0.4 * streu(saat, 5)), b = y0 + 0.62; var o = welt.hoehe(g(t, 0, 0.6).x, -g(t, 0, 0.6).z); o = max(o, b - 0.35)
        m.art = 5; let h: Float = 2.08, fa = [SIMD4<Float>(0.16, 0.10, 0.06, 1), SIMD4(0.50, 0.50, 0.48, 1), SIMD4(0.05, 0.09, 0.07, 1), SIMD4(0.20, 0.045, 0.035, 1)][Int(z * 97) % 4]; m.viereck(g(t - 0.5, o, 0.03), g(t + 0.5, o, 0.03), g(t + 0.5, o + h, 0.03), g(t - 0.5, o + h, 0.03), n, [SIMD2(0, 0), SIMD2(1, 0), SIMD2(1, h), SIMD2(0, h)], fa)
        m.art = 2; kasten(&m, g(t - 0.85, o - 0.10, 0.45), g(t + 0.85, o - 0.10, 0.45), 0.9, 0.22, SIMD4(0.34, 0.33, 0.31, 1)); m.art = z > 0.8 ? 7 : 1; m.viereck(g(t - 0.9, o + h + 0.22, 1.05), g(t + 0.9, o + h + 0.22, 1.05), g(t + 0.9, o + h + 0.50, 0.02), g(t - 0.9, o + h + 0.50, 0.02), norm(V3(0, 1, 0) + n * 0.2), [SIMD2(0, 1), SIMD2(1.8, 1), SIMD2(1.8, 0), SIMD2(0, 0)], f * 0.5)
    }

    // MARK: Baeume
    private static func wuerfel(_ q: SIMD2<Float>) -> Float { func fr(_ x: Float) -> Float { x - x.rounded(.down) }; var p = SIMD2(fr(q.x * 0.1031), fr(q.y * 0.1030)); let d = p.x * (p.y + 33.33) + p.y * (p.x + 33.33); p += SIMD2(d, d); return fr((p.x + p.y) * p.x * 7.13) }
    private func wald() {
        var l = Leser(Lader.roh("baum")); let zahl = l.feld(UInt32.self, 44 * 32), N = Int(zahl.reduce(0, +)), x = l.feld(UInt16.self, N), y = l.feld(UInt16.self, N), a = l.feld(UInt8.self, N), s = l.feld(UInt8.self, N), t = l.feld(UInt8.self, N * 3); var k = 0, erste = [Int](); for c in 0..<(44 * 32) { erste.append(k); k += Int(zahl[c]) }
        var listen = baeume; let riegel = NSLock()
        DispatchQueue.concurrentPerform(iterations: 44 * 32) { c in
            var b = (erste[c]..<(erste[c] + Int(zahl[c]))).map { i -> Baum in let px = Float(x[i]) / 5, n = Float(y[i]) / 5, z = Landschaft.wuerfel(SIMD2(px, -n) * 0.37), r = z * 7.31 + 0.13; return Baum(p: V3(px, welt.hoehe(px, n) - (a[i] == 9 && s[i] < 72 ? 0.1 + 0.016 * Float(s[i]) : 0.2), -n), art: min(9, Int(a[i])), s: Float(s[i]) / 100, farbe: UInt32(min(9, a[i])) | UInt32(t[i * 3]) << 8 | UInt32(t[i * 3 + 1]) << 16 | UInt32(t[i * 3 + 2]) << 24, rang: r - r.rounded(.down)) }
            // Wie dicht der Bestand ist: Nachbarn im Umkreis von 9 m
            var fach: [Int: [Int]] = [:]; for (k, t) in b.enumerated() { fach[Int(t.p.x / 9) * 4096 + Int(-t.p.z / 9), default: []].append(k) }; for k in b.indices { let t = b[k], i = Int(t.p.x / 9), j = Int(-t.p.z / 9); var n = 0; for a in (i - 1)...(i + 1) { for q in (j - 1)...(j + 1) { for o in fach[a * 4096 + q] ?? [] where o != k { let d = b[o].p - t.p; if d.x * d.x + d.z * d.z < 81 { n += 1 } } } }; if Landschaft.mass[t.art].y > 10 { b[k].farbe |= UInt32(min(15, max(0, n - 1) * 4)) << 4 } }
            b.sort { $0.rang < $1.rang }; riegel.lock(); listen[c] = b; riegel.unlock()
        }
        baeume = listen; for c in listen.indices { let h = listen[c].compactMap { t in Hoehle.an(t.p, form: t.art, s: t.s, dreh: drehung(t), wurf: streu(Int(t.p.x * 7) + 31, Int(t.p.z * 7) + 11)) }; if !h.isEmpty { hoehlen[c] = h } }; baumPuffer = Grafik.puffer(N * 20); let q = baumPuffer.contents().bindMemory(to: BaumI.self, capacity: N); k = 0
        for c in baeume.indices { baumAnfang.append(k); var lo: Float = 1e9, hi: Float = -1e9; for b in baeume[c] { q[k] = BaumI(x: b.p.x, y: b.p.y, z: b.p.z, s: b.s, f: b.farbe); k += 1; lo = min(lo, b.p.y); hi = max(hi, b.p.y + Landschaft.mass[b.art].y * b.s * 1.1) }; baumHoehe.append(SIMD2(lo, hi)) }
        baumTex = Grafik.bild("baum", "png"); zweigTex = Grafik.bild("zweig", "png"); kahlTex = Grafik.rohtextur(Lader.roh("kahl"), .rg8Unorm, 2); zweigKahl = Grafik.rohtextur(Lader.roh("zweigkahl"), .rg8Unorm, 2); bluetenTex = Grafik.rohtextur(Lader.roh("bluete"), .rg8Unorm, 2); rindeTex = Grafik.bild("rinde")
    }
    private func formenBauen() {
        var l = Leser(Lader.roh("baumform")); var kopf: [(Int, Int, V3)] = []; for _ in 0..<10 { let a = l.u32(), b = l.u32(), f = l.feld(Float.self, 6); kopf.append((a, b, V3(f[0], f[1], f[2]))) }
        let rinde: [V3] = [V3(0.25, 0.22, 0.185), V3(0.30, 0.30, 0.275), V3(0.25, 0.22, 0.185), V3(0.30, 0.30, 0.275), V3(0.28, 0.28, 0.255), V3(0.24, 0.18, 0.14), V3(0.52, 0.27, 0.14), V3(0.30, 0.26, 0.21), V3(0.30, 0.26, 0.21), V3(0.24, 0.21, 0.18)]
        for k in 0..<10 {
            let (nz, nr, ton) = kopf[k], a = l.feld(Float.self, (nz + nr) * 36), n1 = nz / 2, n2 = nz / 4, n = (nz + nr + n1 + n2) * 4, e = Grafik.puffer(n * 28), q = e.contents().bindMemory(to: Ecke.self, capacity: n); var bl: [[UInt32]] = [[], [], []], ho: [[UInt32]] = [[], [], []]
            func b8(_ x: Float) -> UInt8 { UInt8(klemme(x * 127.5, 0, 255)) }; func i8(_ x: Float) -> Int8 { Int8(klemme(x * 127, -127, 127)) }
            /// Viereck `v` der Rohdaten als Viereck `z` ablegen, um `g` vergroessert
            func lege(_ v: Int, _ z: Int, _ g: Float) -> [UInt32] {
                let laub = v < nz; var m = V3(0, 0, 0); for w in 0..<4 { let o = (v * 4 + w) * 9; m += V3(a[o], a[o + 2], -a[o + 1]) * 0.25 }
                // Lage jeder neuen Ecke aus den vier alten Ecken, gewichtet nach ihrer Stelle in der Texturkachel
                var gew = [SIMD4<Float>(1, 0, 0, 0), SIMD4(0, 1, 0, 0), SIMD4(0, 0, 1, 0), SIMD4(0, 0, 0, 1)]
                if laub {
                    let us = (0..<4).map { a[(v * 4 + $0) * 9 + 6] }, vs = (0..<4).map { a[(v * 4 + $0) * 9 + 7] }, u0 = us.min()!, u1 = us.max()!, v0 = vs.min()!, v1 = vs.max()!, kachel = min(3, Int(v0 * 4 + 0.1)) * 4 + min(3, Int(u0 * 4 + 0.1)), ecken = (0..<4).map { SIMD2<Float>(us[$0] > (u0 + u1) * 0.5 ? 1 : 0, vs[$0] > (v0 + v1) * 0.5 ? 1 : 0) }
                    gew = Landschaft.zuschnitt[kachel].map { z in var g = SIMD4<Float>(0, 0, 0, 0); for w in 0..<4 { g[w] = (ecken[w].x > 0.5 ? z.x : 1 - z.x) * (ecken[w].y > 0.5 ? z.y : 1 - z.y) }; return g }
                }
                for w in 0..<4 {
                    var x = [Float](repeating: 0, count: 9); for j in 0..<4 { let o = (v * 4 + j) * 9, g = gew[w][j]; for n in 0..<9 { x[n] += a[o + n] * g } }
                    let roh = V3(x[0], x[2], -x[1]), p: V3 = m + (roh - m) * g, nn = norm(V3(x[3], x[5], -x[4]) + V3(0, laub ? 0.45 : 0, 0)), f = laub ? ton * (1.7 * x[8]) * (k == 5 || k == 6 ? V3(1.15, 1.26, 0.92) : V3(1.40, 1.36, 1.14)) : rinde[k]
                    q[z * 4 + w] = Ecke(x: p.x, y: p.y, z: p.z, nx: i8(nn.x), ny: i8(nn.y), nz: i8(nn.z), art: 0, u: x[6], v: x[7], r: b8(f.x), g: b8(f.y), b: b8(f.z), a: laub ? 255 : 0)
                }
                let e0 = UInt32(z * 4); return [e0, e0 + 1, e0 + 2, e0, e0 + 2, e0 + 3]
            }
            for v in 0..<(nz + nr) {
                let f0 = lege(v, v, 1); if v < nz { bl[0] += f0 } else { ho[0] += f0; let o = v * 36, dick = laenge(V3(a[o] - a[o + 9], a[o + 1] - a[o + 10], a[o + 2] - a[o + 11])); if dick > 0.055 { ho[1] += f0 }; if dick > (k < 7 ? 0.10 : 0.05) { ho[2] += f0 } }
            }
            for v in 0..<n1 { bl[1] += lege(v * 2, nz + nr + v, 1.28) }; for v in 0..<n2 { bl[2] += lege(v * 4 + 1, nz + nr + n1 + v, 1.62) }
            var f = Form(ecken: e, blatt: bl.map { (Grafik.folge($0), $0.count) }, holz: ho.map { (Grafik.folge($0.isEmpty ? [0, 0, 0] : $0), $0.count) }, hoch: Landschaft.mass[k].y * 1.05, breit: Landschaft.mass[k].x * 0.62)
            f.sortiert = bl.map { l in
                let blaetter = stride(from: 0, to: l.count, by: 6).map { i -> (V3, Int) in let a = q[Int(l[i])], b = q[Int(l[i + 2])]; return (V3(a.x + b.x, a.y + b.y, a.z + b.z) * 0.5, i) }
                return Landschaft.blickwinkel.map { d in Grafik.folge(blaetter.map { (($0.0 * d).sum(), $0.1) }.sorted { $0.0 < $1.0 }.flatMap { l[$0.1..<($0.1 + 6)] }) }
            }
            formen.append(f)
        }
        var s = Leser(Lader.roh("sitze")); let zahl = (0..<10).map { _ in s.u32() }; for n in zahl { let f = s.feld(Float.self, n * 6); plaetze.append((0..<n).map { V3(f[$0 * 6], f[$0 * 6 + 2], -f[$0 * 6 + 1]) }); richtung.append((0..<n).map { V3(f[$0 * 6 + 3], f[$0 * 6 + 5], -f[$0 * 6 + 4]) }) }      // richtung.y: Halbmesser des Astes
    }
    /// Baumhoehlen je Viertelkilometerfeld
    private(set) var hoehlen: [Int: [Hoehle]] = [:]
    func hoehlen(_ p: V3, _ r: Float) -> [Hoehle] {
        var a: [Hoehle] = []; let i0 = max(0, Int((p.x - r) / 250)), i1 = min(43, Int((p.x + r) / 250)), j0 = max(0, Int((-p.z - r) / 250)), j1 = min(31, Int((-p.z + r) / 250)); guard i0 <= i1, j0 <= j1 else { return a }
        for j in j0...j1 { for i in i0...i1 { for h in hoehlen[j * 44 + i] ?? [] { let d = h.p - p; if d.x * d.x + d.z * d.z < r * r { a.append(h) } } } }; return a
    }
    private func drehung(_ t: Baum) -> Float { streu(Int(t.p.x * 5), Int(t.p.z * 5)) * 6.28 }
    private func baeume(um p: V3, _ r: Float) -> [Baum] {
        var a: [Baum] = []; let i0 = max(0, Int((p.x - r) / 250)), i1 = min(43, Int((p.x + r) / 250)), j0 = max(0, Int((-p.z - r) / 250)), j1 = min(31, Int((-p.z + r) / 250)); guard i0 <= i1, j0 <= j1 else { return a }
        for j in j0...j1 { for i in i0...i1 { for t in baeume[j * 44 + i] { let d = t.p - p; if d.x * d.x + d.z * d.z < r * r { a.append(t) } } } }; return a
    }
    /// Landeplaetze im Umkreis: echte Aeste in den Kronen, Pfaehle, Masten, Turmsimse, Scheunenbalken. `kg`: schwere Voegel brauchen dickere Aeste
    func sitze(_ p: V3, _ r: Float, kg: Float) -> [Sitz] {
        var a = linien.sitze(p, min(r, 60)).map { Sitz(p: $0, ort: .pfahl) } + (welt.bauten?.sitze(p, min(r, 60)) ?? []); let dick: Float = kg > 1.4 ? 0.022 : kg > 0.5 ? 0.014 : 0.006
        for t in baeume(um: p, r + 6) { let w = drehung(t), c = cos(w), s = sin(w); for (k, q) in plaetze[t.art].enumerated() where richtung[t.art][k].y * t.s >= dick { let o = t.p + V3(q.x * c + q.z * s, q.y, q.z * c - q.x * s) * t.s; if laenge(o - p) < r { let d = richtung[t.art][k], h = V3(d.x * c + d.z * s, 0, d.z * c - d.x * s); a.append(Sitz(p: o, kurs: atan2(h.z, h.x) + (k % 2 == 0 ? 0 : .pi))) } } }
        return a
    }
    /// Aeste fuer schlafende Voegel: im oberen Teil hoher Baeume
    func schlafaeste(_ p: V3, _ r: Float) -> [Sitz] { sitze(p, r, kg: 0.6).filter { $0.ort == .ast && $0.p.y > welt.hoehe($0.p.x, -$0.p.z) + 7 } }
    private var altFach: [Int: [V3]] = [:]
    /// Alte Kraehennester in Baeumen am Feldrand, je Viertelkilometer hoechstens zwei; immer an denselben Stellen
    func altnester(_ p: V3, _ r: Float) -> [V3] {
        var a: [V3] = []; let i0 = max(0, Int((p.x - r) / 250)), i1 = min(43, Int((p.x + r) / 250)), j0 = max(0, Int((-p.z - r) / 250)), j1 = min(31, Int((-p.z + r) / 250)); guard i0 <= i1, j0 <= j1 else { return a }
        for j in j0...j1 { for i in i0...i1 { let c = j * 44 + i; if altFach[c] == nil { altFach[c] = altSuche(c) }; for q in altFach[c]! where laenge(q - p) < r { a.append(q) } } }; return a
    }
    private func altSuche(_ c: Int) -> [V3] {
        let l = baeume[c]; var a: [V3] = []; guard l.count > 3 else { return a }
        for k in 0..<30 where a.count < 2 {
            let t = l[Int(streu(c, k) * Float(l.count - 1))]; guard t.art < 7, t.art != 5, t.s > 0.6 else { continue }; var offen = 0; for w in 0..<8 { let x = t.p.x + 34 * cos(Float(w) * 0.785), n = -t.p.z + 34 * sin(Float(w) * 0.785); if Welt.offen(welt.boden(x, n)) { offen += 1 } }; guard offen >= 2 else { continue }
            let h = Landschaft.mass[t.art].y, w = drehung(t), co = cos(w), si = sin(w); var best: (Float, V3)? = nil; for (i, q) in plaetze[t.art].enumerated() where q.y > h * 0.5 && q.y < h * 0.86 && richtung[t.art][i].y * t.s > 0.018 { let r = (q.x * q.x + q.z * q.z).squareRoot(); if r < best?.0 ?? 3.5 { best = (r, t.p + V3(q.x * co + q.z * si, q.y, q.z * co - q.x * si) * t.s) } }
            if let b = best, !a.contains(where: { laenge($0 - b.1) < 60 }) { a.append(b.1) }
        }; return a
    }
    /// Deckung an einem Sitzplatz: dicht belaubte Kronen und Nachbarbaeume verstecken, Pfaehle und Wipfel nicht
    func laub(_ p: V3) -> Float {
        var d: Float = 0; for t in baeume(um: p, 14) { let m = Landschaft.mass[t.art] * t.s, q = V3(p.x - t.p.x, 0, p.z - t.p.z), ab = laenge(q), h = (p.y - t.p.y) / m.y, dicht: Float = [0.70, 0.78, 0.70, 0.78, 0.72, 1.0, 0.72, 0.40, 0.40, 0.55][t.art]; if ab < m.x * 0.5 { d = max(d, dicht * weich(0.98, 0.74, h) * weich(0.10, 0.28, h)) }; d += 0.045 * weich(14, 5, ab) * weich(1.05, 0.8, h) }; return klemme(d, 0, 1)
    }
    /// Die Baeume, die als volles Modell gezeichnet werden, nach Entfernung geordnet
    private func naheBaeume(_ p: V3) {
        guard laenge(p - nahOrt) > 1.5 else { return }; nahOrt = p; nahAlle.removeAll(keepingCapacity: true)
        var s = baeume(um: p, nahWeite).map { t -> (Float, Baum) in let d = t.p - p; return ((d.x * d.x + d.z * d.z).squareRoot(), t) }; s.sort { $0.0 < $1.0 }; if s.count > nahZahl { nahGrenze = s[nahZahl].0 - 1.5; s.removeLast(s.count - nahZahl) } else { nahGrenze = nahWeite - 1.5 }
        for (d, t) in s { let r = Float(t.farbe >> 8 & 255) / 100, g = Float(t.farbe >> 16 & 255) / 100, b = Float(t.farbe >> 24 & 255) / 100, m = (r + g + b) / 3, q = V3(1, 1, 1) * 0.45 + V3(r, g, b) / max(0.1, m) * 0.55; nahAlle.append((d, t.art, NahI(ort: SIMD4(t.p.x, t.p.y, t.p.z, t.s), ton: SIMD4(q.x, q.y, q.z, drehung(t)), vor: SIMD4(Float(t.art), Landschaft.wuerfel(SIMD2(t.p.x, t.p.z) * 0.37), 0, 0)))) }
    }
    /// Je Bild: was im Blick steht, von vorn nach hinten in drei Feinheiten; fuer die Schatten auch, was hinter der Kamera steht
    private func baumListen(_ z: Zeichner, _ b: Blick) {
        nah.removeAll(keepingCapacity: true); for k in 0..<3 { nahSchatten[k].removeAll(keepingCapacity: true) }; var gruppen: [Int: (d: Float, l: [NahI])] = [:], sch = [[NahI]](repeating: [], count: 30); let fein = min(13, nahGrenze * 0.30), mittel = min(30, nahGrenze * 0.62), licht = V3(z.rahmen.licht.x, 0, z.rahmen.licht.z), flach = min(3, laenge(licht) / max(0.2, z.rahmen.licht.y))
        for (d, a, i) in nahAlle {
            let f = formen[a], w = f.breit * i.ort.w, h = f.hoch * i.ort.w, lo = V3(i.ort.x - w, i.ort.y, i.ort.z - w), hi = V3(i.ort.x + w, i.ort.y + h, i.ort.z + w), hoch = abs(b.ort.y - i.ort.y - h * 0.5) - h * 0.5, weit = max(d - w * 0.5, hoch); if b.sieht(lo, hi) {
                // Blickrichtung zum Baum, in seine eigene Drehung umgerechnet; wer in der Krone steckt, schaut geradeaus
                let hin = V3(i.ort.x, i.ort.y + h * 0.55, i.ort.z) - b.ort, v = norm(hin + b.vor * (w * 1.3)), c = cos(i.ton.w), s = sin(i.ton.w), o = V3(v.x * c - v.z * s, v.y, v.x * s + v.z * c); var r = 0, best: Float = -2; for (k, q) in Landschaft.blickwinkel.enumerated() { let m = (q * o).sum(); if m > best { best = m; r = k } }
                let k = ((weit < fein ? 0 : weit < mittel ? 1 : 2) * 10 + a) * 10 + r; if gruppen[k] == nil { gruppen[k] = (weit, [i]) } else { gruppen[k]!.l.append(i) }
            }
            // Schatten fallen vom Licht weg: nur Baeume, deren Schatten ins Blickfeld reicht
            let s = licht / max(0.01, laenge(licht)) * (h * flach), lo2 = pointwiseMin(lo, lo - s), hi2 = pointwiseMax(hi, hi - s); if b.sieht(lo2 - V3(0, 2, 0), hi2) { if d < 15 { sch[a].append(i) }; if d < z.rahmen.stufen.y + w { sch[10 + a].append(i) }; if d > z.rahmen.stufen.y * 0.5 { sch[20 + a].append(i) } }
        }
        for (k, g) in gruppen.sorted(by: { $0.value.d < $1.value.d }) { let r = z.ring.lege(g.l); nah.append((k / 10 % 10, k / 100, k % 10, r.b, r.o, g.l.count)) }; for k in 0..<30 where !sch[k].isEmpty { let r = z.ring.lege(sch[k]); nahSchatten[k / 10].append((k % 10, r.b, r.o, sch[k].count)) }
    }

    // MARK: Zeichnen
    /// Spiegelungen, damit das Land am Kartenrand nicht endet
    private static let spiegel: [SIMD4<Float>] = [SIMD4(1, 0, 1, 0), SIMD4(-1, 0, 1, 0), SIMD4(-1, 2 * Welt.breite, 1, 0), SIMD4(1, 0, -1, 0), SIMD4(1, 0, -1, -2 * Welt.tiefe)]
    private func gespiegelt(_ lo: V3, _ hi: V3, _ s: SIMD4<Float>) -> (V3, V3) { let a = V3(lo.x * s.x + s.y, lo.y, lo.z * s.z + s.w), b = V3(hi.x * s.x + s.y, hi.y, hi.z * s.z + s.w); return (pointwiseMin(a, b), pointwiseMax(a, b)) }
    func bereite(_ z: Zeichner, _ b: Blick) {
        let k = waehleKacheln(b); kachelZahl = k.count; kacheln = z.ring.lege(k); naheBaeume(b.ort)
        // Haeuser und Baumzellen, die naechsten zuerst, damit Verdecktes gar nicht erst gerechnet wird
        var h: [(Float, Int, SIMD4<Float>, Int)] = []; hausSicht.removeAll(keepingCapacity: true); baumSicht.removeAll(keepingCapacity: true); let am = b.ort, rand: Float = 2400
        for (i, s) in Landschaft.spiegel.enumerated() {
            if i == 1 && am.x > rand || i == 2 && am.x < Welt.breite - rand || i == 3 && -am.z > rand || i == 4 && -am.z < Welt.tiefe - rand { continue }
            for (c, t) in haus.enumerated() { guard let t = t else { continue }; let (lo, hi) = gespiegelt(t.lo, t.hi, s); let d = laenge((lo + hi) * 0.5 - am); if i > 0 && d > rand * 1.4 { continue }; if b.sieht(lo, hi) { let q = laenge(pointwiseMax(pointwiseMin(am, hi), lo) - am); h.append((d, c, s, q < 110 ? 2 : q < 520 ? 1 : 0)) } }
        }
        h.sort { $0.0 < $1.0 }; hausSicht = h.map { ($0.1, $0.2, $0.3) }; var f: [(Float, Int, Int, SIMD4<Float>)] = []
        for (i, s) in Landschaft.spiegel.enumerated() {
            if i == 1 && am.x > rand || i == 2 && am.x < Welt.breite - rand || i == 3 && -am.z > rand || i == 4 && -am.z < Welt.tiefe - rand { continue }
            for c in baeume.indices where !baeume[c].isEmpty { let x = Float(c % 44) * 250, n = Float(c / 44) * 250, (lo, hi) = gespiegelt(V3(x - 7, baumHoehe[c].x, -n - 257), V3(x + 257, baumHoehe[c].y, -n + 7), s), q = pointwiseMax(pointwiseMin(am, hi), lo) - am, d = laenge(q); if i > 0 && d > rand { continue }; guard b.sieht(lo, hi) else { continue }; let anteil = misch(1, 0.42, weich(2600, 7500, d)); f.append((d, c, min(baeume[c].count, Int((Float(baeume[c].count) * (anteil / 0.93 + 0.02)).rounded(.up)) + 1), s)) }
        }
        f.sort { $0.0 < $1.0 }; baumSicht = f.map { ($0.1, $0.2, $0.3) }
        baumListen(z, b)
        // Graskacheln rund um die Kamera
        gras.removeAll(keepingCapacity: true); let agl = am.y - welt.hoehe(am.x, -am.z), q = SIMD2(am.x, -am.z)
        for var g in Landschaft.ringe where agl < g.hoch {
            g.weite *= 1 - 0.35 * weich(g.hoch * 0.5, g.hoch, agl); var liste: [SIMD2<Float>] = []; let n = Int(g.weite / g.kachel) + 1, cx = Int((q.x / g.kachel).rounded(.down)), cn = Int((q.y / g.kachel).rounded(.down)); var nahe: [(Float, SIMD2<Float>)] = []
            for j in (cn - n)...(cn + n) { for i in (cx - n)...(cx + n) { let o = SIMD2(Float(i), Float(j)) * g.kachel, m = o + SIMD2(repeating: g.kachel / 2), d = laenge(V3(m.x - q.x, 0, m.y - q.y)); if d - g.kachel * 0.71 > g.weite || o.x < 0 || o.y < 0 || o.x >= Welt.breite || o.y >= Welt.tiefe { continue }; let hh = [welt.hoehe(o.x, o.y), welt.hoehe(o.x + g.kachel, o.y), welt.hoehe(o.x, o.y + g.kachel), welt.hoehe(o.x + g.kachel, o.y + g.kachel), welt.hoehe(m.x, m.y)], lo = V3(o.x - 0.5, hh.min()! - 2, -o.y - g.kachel - 0.5), hi = V3(o.x + g.kachel + 0.5, hh.max()! + 3, -o.y + 0.5); if b.sieht(lo, hi) { nahe.append((d, o)) } } }
            nahe.sort { $0.0 < $1.0 }; liste = nahe.map { $0.1 }; if liste.isEmpty { continue }; let r = z.ring.lege(liste); gras.append((g, r.b, r.o, liste.count))
        }
        linien.bereite(z, b)
    }
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) {
        let am = V3(z.rahmen.kamera.x, z.rahmen.kamera.y, z.rahmen.kamera.z), weit = stufe == 0 ? 26 : stufe == 1 ? z.rahmen.stufen.y * 1.3 : z.rahmen.stufen.z * 1.3
        z.nimmSchatten(e, "vs_haus_s"); for t in haus { guard let t = t else { continue }; let q = pointwiseMax(pointwiseMin(am, t.hi), t.lo) - am; if laenge(q) < weit { e.setVertexBuffer(t.ecken, offset: 0, index: 1); e.drawIndexedPrimitives(type: .triangle, indexCount: t.stufen[stufe == 2 ? 0 : 1], indexType: .uint32, indexBuffer: t.folge, indexBufferOffset: 0) } }
        linien.schatten(z, e, stufe)
for blatt in [false, true] { z.nimmSchatten(e, "vs_nahbaum_s", blatt ? "fs_blatt_s" : ""); if blatt { e.setFragmentTexture(zweigTex, index: 0); e.setFragmentTexture(zweigKahl, index: 1) }; for n in nahSchatten[stufe] { let f = formen[n.art], q = blatt ? f.blatt[stufe == 0 ? 0 : stufe] : f.holz[stufe == 0 ? 0 : stufe]; if q.1 == 0 { continue }; e.setVertexBuffer(f.ecken, offset: 0, index: 1); e.setVertexBuffer(n.b, offset: n.o, index: 2); e.drawIndexedPrimitives(type: .triangle, indexCount: q.1, indexType: .uint32, indexBuffer: q.0, indexBufferOffset: 0, instanceCount: n.n) } }
    }
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) {
        // Haeuser
        z.nimm(e, "vs_haus", "fs_haus", .voll); e.setFragmentTexture(waende, index: 0); e.setFragmentTexture(fenster, index: 1); z.setzeSchatten(e, 2)
        for (c, s, fein) in hausSicht { let t = haus[c]!; var q = s; e.setVertexBytes(&q, length: 16, index: 2); e.setVertexBuffer(t.ecken, offset: 0, index: 1); e.drawIndexedPrimitives(type: .triangle, indexCount: t.stufen[fein], indexType: .uint32, indexBuffer: t.folge, indexBufferOffset: 0) }
        // Nahe Baeume von vorn nach hinten: erst alles Holz, dann das Laub. Ohne Laub sieht man auch duenne Aeste
        let kahl = z.rahmen.jahr.x < 0.7
        for blatt in [false, true] { z.nimm(e, blatt ? "vs_laub" : "vs_nahbaum", blatt ? "fs_blatt" : "fs_rinde", blatt ? .schnitt : .voll); e.setFragmentTexture(blatt ? zweigTex : rindeTex, index: 0); if blatt { z.setzeEckschatten(e, 0); e.setFragmentTexture(zweigKahl, index: 1); e.setFragmentTexture(bluetenTex, index: 2) } else { z.setzeSchatten(e, 1) }; for n in nah { let f = formen[n.art], q = blatt ? (f.sortiert[n.fein][n.richt], f.blatt[n.fein].1) : f.holz[kahl ? max(0, n.fein - 1) : n.fein]; if q.1 == 0 { continue }; e.setVertexBuffer(f.ecken, offset: 0, index: 1); e.setVertexBuffer(n.b, offset: n.o, index: 2); e.drawIndexedPrimitives(type: .triangle, indexCount: q.1, indexType: .uint32, indexBuffer: q.0, indexBufferOffset: 0, instanceCount: n.n) } }
        linien.male(z, e)
        // Gras vor dem Boden: was es verdeckt, muss der Boden nicht mehr rechnen
        if !gras.isEmpty { z.nimm(e, "vs_gras", "fs_gras", .schnitt); for (i, t) in [hoeheTex!, artTex!, wuchsTex!, luft!, luftNah!, bahn!].enumerated() { e.setVertexTexture(t, index: i) }; e.setVertexTexture(rapsTex, index: 7); e.setFragmentTexture(grasTex, index: 0); z.setzeEckschatten(e, 6); for g in gras { var r = g.ring; e.setVertexBytes(&r, length: 32, index: 1); e.setVertexBuffer(g.b, offset: g.o, index: 2); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: g.kacheln * Int(r.zahl)) } }
        // Ferne Baeume
        z.nimm(e, "vs_fernbaum", "fs_fernbaum", .schnitt); e.setVertexBuffer(baumPuffer, offset: 0, index: 1); e.setFragmentTexture(baumTex, index: 0); e.setFragmentTexture(kahlTex, index: 1); var alt = SIMD4<Float>(0, 0, 0, 0)
        for (c, n, s) in baumSicht { if s != alt { alt = s; var q = s; e.setVertexBytes(&q, length: 16, index: 2) }; e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: n, baseInstance: baumAnfang[c]) }
        // Gelaende
        z.nimm(e, "vs_boden", "fs_boden", .voll); e.setVertexBuffer(kacheln.b, offset: kacheln.o, index: 1); e.setVertexTexture(hoeheTex, index: 0); for (i, t) in ([luft, luftNah, land, bahn] + boden + [normalTex]).enumerated() { e.setFragmentTexture(t, index: i) }; z.setzeSchatten(e, 9); e.setFragmentTexture(rapsTex, index: 10)
        e.drawIndexedPrimitives(type: .triangle, indexCount: 6144, indexType: .uint32, indexBuffer: gitter, indexBufferOffset: 0, instanceCount: kachelZahl)
    }
    /// Werte fuer den Rahmen: bis wohin die Baeume voll gezeichnet werden
    var baumWerte: SIMD4<Float> { SIMD4(nahGrenze, 12, 1, grasDichte) }
}
