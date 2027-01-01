import SceneKit
import UIKit

/// Farbe des Luftbilds an einem Ort, damit Gras und Boden zusammenpassen
final class Luftbild {
    private let b = 1100, h = 800; private var d: [UInt8]
    init(_ bild: UIImage) {
        d = [UInt8](repeating: 90, count: 1100 * 800 * 4)
        if let c = bild.cgImage { d.withUnsafeMutableBytes { p in if let k = CGContext(data: p.baseAddress, width: 1100, height: 800, bitsPerComponent: 8, bytesPerRow: 4400, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) { k.draw(c, in: CGRect(x: 0, y: 0, width: 1100, height: 800)) } } }
    }
    func farbe(_ x: Float, _ n: Float) -> SIMD3<Float> {
        let i = min(b - 1, max(0, Int(x / 10))), j = min(h - 1, max(0, Int((1 - n / Welt.tiefe) * Float(h)))), o = (j * b + i) * 4
        func l(_ k: Int) -> Float { pow(Float(d[o + k]) / 255, 2.2) }
        return SIMD3(l(0), l(1), l(2))
    }
}

/// Baut das sichtbare Revier: Gelaende, Haeuser, Wald, Gras
final class Revier {
    let welt: Welt, wurzel = SCNNode()
    typealias Baum = (p: V3, art: Int, s: Float)
    private var baumListe: [[Baum]] = Array(repeating: [], count: 44 * 32)
    private var baumKnoten: [Int: SCNNode] = [:], nahKnoten: [SCNNode] = [], nahArt: [Int] = [], formen: [SCNGeometry] = [], sitz: [V3] = []
    private var kronen: [(SCNNode, SIMD2<Float>)] = [], haeuser: [(SCNNode, SIMD2<Float>)] = []
    private var gras: [SIMD3<Int32>: SCNNode] = [:]
    private let werk = DispatchQueue(label: "revier", qos: .userInitiated), schloss = NSLock(), luft: Luftbild
    private var inArbeit = Set<Int>(), grasInArbeit = Set<SIMD3<Int32>>(), letzte = V3(-9999, 0, 0)
    let baumStoff = SCNMaterial(), grasStoff = SCNMaterial(), kronenStoff = SCNMaterial(), hausStoff = SCNMaterial(), bodenStoff = SCNMaterial(), nahStoff = SCNMaterial(), rindeStoff = SCNMaterial(); private(set) var grasStoffe: [SCNMaterial] = []
    let linien: Linien
    private var kurz: [Bool] = []                                 // beweidete Flaechen mit abgefressenem Gras
    /// Breite und Hoehe der zehn Baumformen in Metern: Eiche, Buche, Eiche, Buche, Buche, Fichte, Kiefer, Obst, Obst, Weissdorn
    static let mass: [SIMD2<Float>] = [/*MASS*/SIMD2(13.91, 19.64), SIMD2(12.69, 21.81), SIMD2(14.34, 17.85), SIMD2(13.51, 23.37), SIMD2(10.72, 15.84), SIMD2(7.88, 22.00), SIMD2(7.85, 18.82), SIMD2(5.31, 5.51), SIMD2(4.92, 4.68), SIMD2(5.18, 4.50)/*ENDE*/]
    static let waldradius: Float = 1400
    /// Wird bei niedriger Bildrate vom Spiel gesenkt
    var dichte: Float = 1, nahZahl = 56

    static let rauschen = """
    #pragma declaration
    float gv_hash(float2 p) { p = fract(p * float2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
    float gv_noise(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(gv_hash(i), gv_hash(i + float2(1, 0)), f.x), mix(gv_hash(i + float2(0, 1)), gv_hash(i + float2(1, 1)), f.x), f.y); }

    """
    static let alphaSchnitt = "#pragma body\nif (_output.color.a < 0.42) { discard_fragment(); }\n_output.color.a = 1.0;"

    private func textur(_ m: SCNMaterial, _ name: String, _ bild: String, _ typ: String = "jpg") {
        let p = SCNMaterialProperty(contents: Lader.bild(bild, typ)); p.mipFilter = .linear; p.minificationFilter = .linear; p.wrapS = .repeat; p.wrapT = .repeat; p.maxAnisotropy = 8; m.setValue(p, forKey: name)
    }

    init(welt: Welt, weiden: [Weide]) {
        self.welt = welt; linien = Linien(welt); kurz = [Bool](repeating: false, count: welt.lx * welt.ly)
        for w in weiden where w.zahl > 0 { let r = Int(w.r / 4) + 1, mi = Int(w.mitte.x / 4), mj = Int(w.mitte.y / 4); for j in max(0, mj - r)...min(welt.ly - 1, mj + r) { for i in max(0, mi - r)...min(welt.lx - 1, mi + r) where w.enthaelt(Float(i) * 4 + 2, Float(j) * 4 + 2) { kurz[j * welt.lx + i] = true } } }
        let bild = Lader.bild("boden"); luft = Luftbild(bild)
        for m in [baumStoff, grasStoff, kronenStoff, hausStoff, bodenStoff, nahStoff, rindeStoff] { m.lightingModel = .lambert; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8 }
        // Boden: Luftbildfarbe, nah mit echter Oberflaeche je nach Landnutzung (Wiese, Acker, Laubstreu, Weg)
        bodenStoff.diffuse.contents = bild; bodenStoff.diffuse.wrapS = .clamp; bodenStoff.diffuse.wrapT = .clamp
        textur(bodenStoff, "tWiese", "d_wiese"); textur(bodenStoff, "tAcker", "d_acker"); textur(bodenStoff, "tWald", "d_wald"); textur(bodenStoff, "tWeg", "d_weg"); textur(bodenStoff, "tMisch", "mischung", "png")
        bodenStoff.shaderModifiers = [.surface: """
        #pragma arguments
        texture2d<float> tWiese;
        texture2d<float> tAcker;
        texture2d<float> tWald;
        texture2d<float> tWeg;
        texture2d<float> tMisch;
        """ + "\n" + Revier.rauschen + """
        #pragma body
        constexpr sampler ks(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
        constexpr sampler kc(filter::linear, address::clamp_to_edge);
        float3 wp = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float dist = length(_surface.position);
        float3 m = tMisch.sample(kc, _surface.diffuseTexcoord).rgb;
        float rest = clamp(1.0 - m.r - m.g - m.b, 0.0, 1.0);
        float2 p = wp.xz, q = float2(p.x * 0.82 + p.y * 0.57, p.y * 0.82 - p.x * 0.57);
        float3 a = tWiese.sample(ks, p / 2.3).rgb * m.r + tAcker.sample(ks, p / 2.9).rgb * m.g + tWald.sample(ks, p / 2.1).rgb * m.b + tWeg.sample(ks, p / 2.5).rgb * rest;
        float3 b = tWiese.sample(ks, q / 13.0).rgb * m.r + tAcker.sample(ks, q / 15.0).rgb * m.g + tWald.sample(ks, q / 11.0).rgb * m.b + tWeg.sample(ks, q / 17.0).rgb * rest;
        float nah = 1.0 - smoothstep(35.0, 260.0, dist), mittel = 1.0 - smoothstep(250.0, 1400.0, dist);
        _surface.diffuse.rgb *= mix(float3(1.0), a * 2.0, nah) * mix(float3(1.0), b * 2.0, mittel * 0.55) * (1.0 + mittel * 0.35 * (gv_noise(p / 31.0) - 0.5));
        """]
        // Ferne Baeume als gebackene Ansichten; rund um den Vogel verschwinden sie zugunsten der voll modellierten
        baumStoff.diffuse.contents = Lader.bild("baum", "png"); baumStoff.isDoubleSided = true; baumStoff.blendMode = .replace
        for k in ["nahX", "nahZ", "nahR"] { baumStoff.setValue(NSNumber(value: Float(0)), forKey: k) }
        baumStoff.shaderModifiers = [.geometry: """
        #pragma arguments
        float nahX;
        float nahZ;
        float nahR;
        #pragma body
        float2 gvMitte = _geometry.position.xz - (_geometry.color.rg - 0.5) * 40.0;
        if (distance(gvMitte, float2(nahX, nahZ)) < nahR) { _geometry.position = float4(gvMitte.x, -900.0, gvMitte.y, 1.0); }
        float3 gvK = scn_frame.inverseViewTransform[3].xyz - float3(gvMitte.x, _geometry.position.y, gvMitte.y);
        if (_geometry.normal.y > 0.995) {
            // Draufsicht nur, wenn man wirklich von oben schaut
            if (abs(gvK.y) < length(gvK) * 0.40) { _geometry.position = float4(gvMitte.x, -900.0, gvMitte.y, 1.0); }
        } else {
            // Seitenansicht dreht sich zum Betrachter, so gibt es keine gekreuzten Flaechen
            float2 gvR = normalize(gvK.xz + float2(0.0001, 0.0)); float gvS = step(0.5, fract(_geometry.texcoords[0].x * 10.0)) * 2.0 - 1.0;
            _geometry.position.xz = gvMitte + float2(gvR.y, -gvR.x) * gvS * length(_geometry.position.xz - gvMitte);
        }
        _geometry.color = float4(float3(_geometry.color.b), 1.0);
        """, .fragment: Revier.alphaSchnitt]
        // Gras im Wind
        grasStoff.diffuse.contents = Lader.bild("gras", "png"); grasStoff.diffuse.wrapS = .repeat; grasStoff.diffuse.wrapT = .clamp; grasStoff.isDoubleSided = true; grasStoff.blendMode = .replace
        grasStoffe = (0..<3).map { i in
            let m = grasStoff.copy() as! SCNMaterial, r = Revier.ringe[i], aussen = r.zelle * Float(r.r)
            m.shaderModifiers = [.geometry: """
            #pragma body
            float gvH = _geometry.normal.x; _geometry.normal = float3(0.0, 1.0, 0.0);
            float gvT = scn_frame.time;
            float3 gvK = scn_frame.inverseViewTransform[3].xyz; float gvD = distance(gvK.xz, _geometry.position.xz);
            float gvW = 1.0 - smoothstep(\(aussen * 0.72), \(aussen * 0.97), gvD);
            _geometry.position.y -= gvH * (1.0 - gvW) + 0.03 * (1.0 - gvW);
            float gvB = sin(gvT * 1.5 + _geometry.position.x * 0.35 + _geometry.position.z * 0.22) * 0.6 + sin(gvT * 3.7 + _geometry.position.x * 1.9 + _geometry.position.z * 1.3) * 0.25;
            float gvS = step(0.01, gvH); _geometry.position.x += gvB * 0.045 * gvS; _geometry.position.z -= gvB * 0.030 * gvS;
            """, .surface: "#pragma body\n_surface.normal = normalize((scn_frame.viewTransform * float4(0.0, 1.0, 0.0, 0.0)).xyz);", .fragment: "#pragma body\nif (_output.color.a < 0.38 || length(_surface.position) < 0.55) { discard_fragment(); }\n_output.color.a = 1.0;"]; return m
        }
        // Kronendach der Ferne: von oben gebackenes Waldstueck
        kronenStoff.isDoubleSided = true; kronenStoff.diffuse.contents = Lader.bild("dach"); kronenStoff.diffuse.wrapS = .repeat; kronenStoff.diffuse.wrapT = .repeat
        // Nahe Baeume: Zweigkarten und Rinde
        nahStoff.isDoubleSided = true; nahStoff.diffuse.contents = Lader.bild("zweig", "png"); nahStoff.blendMode = .replace
        nahStoff.shaderModifiers = [.geometry: """
        #pragma body
        float gvT = scn_frame.time;
        float3 gvW = (scn_node.modelTransform * float4(_geometry.position.xyz, 1.0)).xyz;
        _geometry.position.y += sin(gvT * 2.1 + gvW.x * 0.9 + gvW.z * 0.7) * 0.018; _geometry.position.x += sin(gvT * 1.3 + gvW.y * 0.4 + gvW.z * 0.5) * 0.028;
        """, .fragment: Revier.rauschen + """
        #pragma body
        float gvD = length(_surface.position);
        float gvF = smoothstep(0.9, 2.6, gvD);
        // Sicht auf den Vogel freihalten: Laub zwischen Kamera und Vogel loest sich auf
        float gvS = length(_surface.position.xy + float2(0.0, 0.05)) / max(0.1, -_surface.position.z);
        if (gvD < 3.1) { gvF *= smoothstep(0.30, 0.62, gvS); }
        if (_output.color.a < 0.40 || gv_hash(floor(_surface.diffuseTexcoord * 2600.0)) > gvF) { discard_fragment(); }
        _output.color.a = 1.0;
        """]
        rindeStoff.diffuse.contents = Lader.bild("rinde"); rindeStoff.diffuse.wrapS = .repeat; rindeStoff.diffuse.wrapT = .repeat; rindeStoff.isDoubleSided = true
        // Haeuser: Putz, Klinker, Dachpfannen, echte Fenster. uv.y kodiert die Flaechenart (0 Wand, 200 Dach, 400 Flachdach, 600 Putz ohne Fenster, 800 Solar, 1000 Holz, 1200 Blech, 1400 Glas)
        hausStoff.isDoubleSided = true; hausStoff.diffuse.contents = Lader.bild("weiss", "png"); hausStoff.diffuse.wrapS = .repeat; hausStoff.diffuse.wrapT = .repeat
        hausStoff.emission.contents = UIColor(white: 0.5, alpha: 1); for k in ["nacht", "spaet"] { hausStoff.setValue(NSNumber(value: Float(0)), forKey: k) }; textur(hausStoff, "tFenster", "fenster", "png"); textur(hausStoff, "tZiegel", "d_ziegel"); textur(hausStoff, "tPutz", "d_putz"); textur(hausStoff, "tStein", "d_stein")
        hausStoff.shaderModifiers = [.surface: """
        #pragma arguments
        texture2d<float> tFenster;
        texture2d<float> tZiegel;
        texture2d<float> tPutz;
        texture2d<float> tStein;
        float nacht;
        float spaet;
        """ + "\n" + Revier.rauschen + """
        #pragma body
        constexpr sampler ks(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
        constexpr sampler kc(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(8));
        float3 wp = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float3 wn = (scn_frame.inverseViewTransform * float4(_surface.geometryNormal, 0.0)).xyz;
        float2 uv = _surface.diffuseTexcoord; float3 c = _surface.diffuse.rgb; _surface.emission = float4(0.0, 0.0, 0.0, 1.0);
        float lage = wp.x * wn.z - wp.z * wn.x;
        if (uv.y < 100.0 || uv.y > 500.0 && uv.y < 700.0) {
            float stein = step(1.45, c.r / max(c.g, 0.01));
            c *= mix(tPutz.sample(ks, float2(lage, wp.y) / 3.0).rgb, tStein.sample(ks, float2(lage, -wp.y) / 1.3).rgb, stein) * 2.0;
            c *= 0.90 + 0.16 * gv_noise(float2(lage * 0.35, wp.y * 0.5));
            if (uv.y < 100.0) {
                if (uv.y < 0.16) { c *= 0.66; }
                float2 zelle = floor(uv), f = fract(uv); float z = gv_hash(zelle + floor(wn.xz * 7.0) * 3.0 + 11.0);
                float feld = uv.x < 0.0 ? 9.0 : zelle.y < 0.5 ? (z < 0.16 ? 6.0 : z < 0.34 ? 7.0 : z < 0.56 ? 0.0 : z < 0.70 ? 3.0 : z < 0.82 ? 1.0 : z < 0.90 ? 5.0 : 9.0) : (z < 0.30 ? 0.0 : z < 0.48 ? 1.0 : z < 0.58 ? 2.0 : z < 0.70 ? 3.0 : z < 0.80 ? 4.0 : z < 0.87 ? 5.0 : 9.0);
                if (feld < 8.5) {
                    float2 g = float2(1.0 / 8.0, 1.0);
                    float4 w = tFenster.sample(kc, float2((feld + clamp(f.x, 0.02, 0.98)) / 8.0, clamp(1.0 - f.y, 0.01, 0.99)), gradient2d(dfdx(uv) * g, dfdy(uv) * g));
                    c = mix(c, w.rgb, w.a);
                    // Nachts brennt hinter einem Teil der Fenster Licht
                    float an = step(mix(0.58, 0.95, spaet), gv_hash(zelle * 3.0 + floor(wp.xz / 9.0) + 5.0)), lw = dot(w.rgb, float3(0.33)), glas = smoothstep(0.07, 0.15, lw) * (1.0 - smoothstep(0.50, 0.66, lw)) * step(w.r * 0.97, w.b);
                    _surface.emission.rgb = mix(float3(1.0, 0.50, 0.18), float3(1.0, 0.72, 0.42), gv_hash(zelle + 41.0)) * (w.a * glas * an * nacht * (0.25 + 1.1 * lw));
                }
            }
        } else if (uv.y < 300.0) {
            c *= tZiegel.sample(ks, float2(uv.x, uv.y - 200.0) / 2.1).rgb * 2.0; c *= 0.80 + 0.36 * gv_noise(wp.xz * 0.6 + wp.y);
        } else if (uv.y < 500.0) {
            c *= 0.82 + 0.30 * gv_noise(wp.xz * 0.9);
        } else if (uv.y > 1300.0) {
            float2 k = abs(fract(float2(uv.x / 0.62, (uv.y - 1400.0) / 0.9)) - 0.5); c = mix(float3(0.30, 0.38, 0.38), float3(0.55), step(0.455, max(k.x, k.y))); c *= 0.8 + 0.4 * gv_noise(wp.xz * 0.7);
        } else if (uv.y > 1100.0) {
            // Trapezblech und Wellplatten: Rippen, verwittert
            float r = 0.5 + 0.5 * sin(uv.x * 34.9); float weit = smoothstep(90.0, 25.0, length(_surface.position)); c *= mix(0.86, 0.66 + 0.42 * r, weit); c *= 0.74 + 0.5 * gv_noise(float2(uv.x * 0.8, uv.y * 0.35)) ; c = mix(c, c * float3(0.72, 0.80, 0.62), 0.5 * smoothstep(0.55, 0.9, gv_noise(wp.xz * 0.5 + 9.0)));
        } else if (uv.y > 900.0) {
            // Bretterwand: senkrechte Bretter mit Fugen und Maserung
            float b = uv.x / 0.155, i = floor(b), f = fract(b); float weit = smoothstep(70.0, 20.0, length(_surface.position));
            float mas = gv_noise(float2(uv.x * 42.0, uv.y * 1.6 + i * 3.0)) * 0.6 + gv_noise(float2(uv.x * 110.0, uv.y * 3.0)) * 0.4; c *= 0.72 + 0.50 * gv_hash(float2(i, 3.0)) * weit + 0.22 * mas; c *= mix(0.85, smoothstep(0.0, 0.07, min(f, 1.0 - f)) * 0.75 + 0.25, weit); c *= 0.72 + 0.28 * smoothstep(1000.0, 1000.9, uv.y);
        } else {
            float2 f = abs(fract(float2(uv.x / 1.05, (uv.y - 800.0) / 1.7)) - 0.5), k = abs(fract(float2(uv.x / 0.175, (uv.y - 800.0) / 0.17)) - 0.5);
            c = mix(float3(0.012, 0.018, 0.040), float3(0.05, 0.06, 0.09), step(0.46, max(k.x, k.y))); c = mix(c, float3(0.35), step(0.485, max(f.x, f.y)));
        }
        _surface.diffuse.rgb = c;
        """]
    }

    /// Einmaliger Aufbau (im Hintergrund aufrufen)
    func baue(_ fort: @escaping (Float, String) -> Void) {
        fort(0.05, "Gelände wird geformt"); gelaende()
        fort(0.45, "Häuser werden gebaut"); hausbau()
        fort(0.62, "Zäune werden gezogen"); linien.baue(wurzel)
        fort(0.70, "Wald wächst"); nahbaeume(); wald(); kronendach()
        fort(1, "Bereit")
    }

    private func gelaende() {
        var teile = [SCNNode?](repeating: nil, count: 88)
        let w = welt, stoff = bodenStoff, l = NSLock()
        DispatchQueue.concurrentPerform(iterations: 88) { c in
            let x0 = Float(c % 11) * 1000, n0 = Float(c / 11) * 1000
            func netz(_ schritt: Float, _ schuerze: Float) -> SCNGeometry {
                var m = Netz(); let k = Int(1000 / schritt)
                for j in -1...(k + 1) { for i in -1...(k + 1) {
                    let ci = min(max(i, 0), k), cj = min(max(j, 0), k), x = x0 + Float(ci) * schritt, n = n0 + Float(cj) * schritt, rand = ci != i || cj != j
                    m.p.append(V3(x, w.hoehe(x, n) - (rand ? schuerze : 0), -n)); m.n.append(w.normale(x, n)); m.uv.append(SIMD2(x / Welt.breite, 1 - n / Welt.tiefe))
                } }
                let b = k + 3
                for j in 0..<(b - 1) { for i in 0..<(b - 1) { let a = UInt32(j * b + i); m.i += [a, a + 1, a + UInt32(b) + 1, a, a + UInt32(b) + 1, a + UInt32(b)] } }
                return m.geometrie(stoff)
            }
            let g = netz(10, 3); g.levelsOfDetail = [SCNLevelOfDetail(geometry: netz(40, 14), worldSpaceDistance: 1900)]
            let n = SCNNode(geometry: g); n.castsShadow = false; l.lock(); teile[c] = n; l.unlock()
        }
        teile.compactMap { $0 }.forEach(wurzel.addChildNode)
    }

    private func hausbau() {
        let roh = Lader.roh("haus"); var l = Leser(roh); let kopf = l.feld(UInt32.self, 704)
        for c in 0..<352 {
            let nq = Int(kopf[c * 2]), nt = Int(kopf[c * 2 + 1]), z0 = l.feld(Float.self, 1)[0]
            let bytes = l.feld(UInt8.self, nq * 36 + nt * 27); if nq + nt == 0 { continue }
            let ox = Float(c % 22) * 500 + 250, on = Float(c / 22) * 500 + 250; var m = Netz(); m.p.reserveCapacity(nq * 4 + nt * 3)
            func punkt(_ i: Int) -> V3 {
                func s(_ k: Int) -> Float { Float(Int16(bitPattern: UInt16(bytes[i + k]) | UInt16(bytes[i + k + 1]) << 8)) / 50 }
                return V3(ox + s(0), z0 + s(4), -(on + s(2)))
            }
            func kreuz(_ a: V3, _ b: V3) -> V3 { V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
            func flaeche(_ i: Int, _ k: Int) {
                let q = (0..<k).map { punkt(i + $0 * 9) }; var nn = norm(kreuz(q[1] - q[0], q[2] - q[0])); if nn.y < -0.02 { nn = -nn }
                func lin(_ v: UInt8) -> Float { pow(Float(v) / 255, 2.2) }
                let f = SIMD4<Float>(lin(bytes[i + 6]), lin(bytes[i + 7]), lin(bytes[i + 8]), 1), e = UInt32(m.p.count)
                let y0 = q.map { $0.y }.min()!, y1 = q.map { $0.y }.max()!, art = Int(bytes[i + 15])
                if art > 0 {
                    // Scheune, Huette, Garage, Glas: eigene Oberflaechen, nie Fenster
                    let basis: Float = [0, 1000, 1200, 1400, 600][min(4, art)]; let quer = abs(nn.y) < 0.1 ? norm(V3(q[1].x - q[0].x, 0, q[1].z - q[0].z)) : norm(V3(nn.z, 0, -nn.x) + V3(0.0001, 0, 0)), ab = kreuz(nn, quer)
                    for p in q { let d = p - q[0]; m.uv.append(SIMD2((p * quer).sum() - (q[0] * quer).sum() + streu(i, c) * 7, basis + klemme(abs(nn.y) < 0.1 ? p.y - y0 : abs((d * ab).sum()), 0, 90) * (art == 4 ? 0 : 1))) }
                } else if abs(nn.y) < 0.1, k == 4 {
                    // Wand: ganze Geschosse und Fensterachsen, damit nichts angeschnitten wird
                    let d = q[1] - q[0], L = laenge(V3(d.x, 0, d.z)), e0 = norm(V3(d.x, 0, d.z)), ach = (L / 3.0).rounded(), st = max(1, ((y1 - y0 - 0.5) / 2.8).rounded())
                    for p in q { let t = ((p - q[0]) * e0).sum() / max(L, 0.01); m.uv.append(SIMD2(L < 1.7 ? -1 : klemme(t, 0, 1) * max(1, ach) * 0.9999, klemme((p.y - y0) / max(0.1, y1 - y0), 0, 1) * st * 0.9999)) }
                } else if abs(nn.y) < 0.1 { for _ in q { m.uv.append(SIMD2(0, 600)) } } else if nn.y < 0.985 {
                    let quer = norm(V3(nn.z, 0, -nn.x)), ab = kreuz(nn, quer); for p in q { m.uv.append(SIMD2((p * quer).sum() - (q[0] * quer).sum(), 200 + 40 + klemme(abs(((p - q[0]) * ab).sum()), 0, 50) * (y1 - p.y > 0.05 ? 1 : 0))) }
                } else { for _ in q { m.uv.append(SIMD2(0, 400)) } }
                m.p += q; for _ in 0..<k { m.n.append(nn); m.f.append(f) }
                m.i += k == 4 ? [e, e + 1, e + 2, e, e + 2, e + 3] : [e, e + 1, e + 2]
                guard art == 0, k == 4, nn.y > 0.4, nn.y < 0.96 else { return }
                let zu = streu(Int(q[0].x * 3), Int(q[0].z * 3)), un = (q[0] + q[1]) / 2, ob = (q[2] + q[3]) / 2, br = q[1] - q[0], B = laenge(br), H = laenge(ob - un)
                if B < 5 || H < 3 { return }
                let ex = norm(br), ey = norm(ob - un), mi = (un + ob) / 2
                if nn.z > 0.25, zu < 0.20 {                               // Solaranlage auf Suedseiten
                    let b2 = B * 0.34, h2 = min(H * 0.34, 2.6), o = mi + nn * 0.10; m.viereck(o - ex * b2 - ey * h2, o + ex * b2 - ey * h2, o + ex * b2 + ey * h2, o - ex * b2 + ey * h2, nn, [SIMD2(0, 800), SIMD2(b2 * 2, 800), SIMD2(b2 * 2, 800 + h2 * 2), SIMD2(0, 800 + h2 * 2)], SIMD4(1, 1, 1, 1))
                } else if zu > 0.45, zu < 0.80 {                          // Schornstein nahe am First
                    let o = ob - ey * 0.9 + ex * (B * (zu - 0.62)), r: Float = 0.30, u = o.y - 0.7, t = ob.y + 0.75, cs = [V3(-r, 0, -r), V3(r, 0, -r), V3(r, 0, r), V3(-r, 0, r)], fa = SIMD4<Float>(0.20, 0.085, 0.06, 1)
                    for s in 0..<4 { let a = o + cs[s], b = o + cs[(s + 1) % 4]; m.viereck(V3(a.x, u, a.z), V3(b.x, u, b.z), V3(b.x, t, b.z), V3(a.x, t, a.z), norm(cs[s] + cs[(s + 1) % 4]), [SIMD2(0, 600), SIMD2(0, 600), SIMD2(0, 600), SIMD2(0, 600)], fa) }
                    m.viereck(o + cs[0] + V3(0, t - o.y, 0), o + cs[1] + V3(0, t - o.y, 0), o + cs[2] + V3(0, t - o.y, 0), o + cs[3] + V3(0, t - o.y, 0), V3(0, 1, 0), [SIMD2(0, 400), SIMD2(0, 400), SIMD2(0, 400), SIMD2(0, 400)], SIMD4(0.03, 0.03, 0.03, 1))
                }
            }
            for i in 0..<nq { flaeche(i * 36, 4) }; for i in 0..<nt { flaeche(nq * 36 + i * 27, 3) }
            let n = SCNNode(geometry: m.geometrie(hausStoff)); wurzel.addChildNode(n); haeuser.append((n, SIMD2(ox, on)))
        }
    }

    private func wald() {
        var l = Leser(Lader.roh("baum")); let zahl = l.feld(UInt32.self, 44 * 32)
        for c in 0..<(44 * 32) {
            let k = Int(zahl[c]), a = l.feld(UInt16.self, k * 3)
            baumListe[c] = (0..<k).map { i in let x = Float(a[i * 3]) / 5, n = Float(a[i * 3 + 1]) / 5; return (V3(x, welt.hoehe(x, n) - 0.2, -n), min(9, Int(a[i * 3 + 2] & 255)), Float(a[i * 3 + 2] >> 8) / 100) }
        }
    }
    private func waldstueck(_ c: Int) -> SCNNode {
        var m = Netz(); let b: Float = 1 / 10, z: Float = 1 / 3, r0: Float = 0.0015
        for (i, t) in baumListe[c].enumerated() {
            let mass = Revier.mass[t.art], s = max(mass.x, mass.y) * 1.02 * t.s, h = mass.y * t.s, w = streu(c, i) * 3.1416, u0 = Float(t.art) * b + r0, u1 = u0 + b - 2 * r0, hell = 1.05 + 0.48 * streu(i, c)
            func karte(_ q: [V3], _ nn: V3, _ reihe: Float) {
                let k = UInt32(m.p.count); m.p += q; m.uv += [SIMD2(u0, (reihe + 1) * z - r0), SIMD2(u1, (reihe + 1) * z - r0), SIMD2(u1, reihe * z + r0), SIMD2(u0, reihe * z + r0)]
                for p in q { m.n.append(nn); m.f.append(SIMD4((p.x - t.p.x) / 40 + 0.5, (p.z - t.p.z) / 40 + 0.5, hell, 1)) }
                m.i += [k, k + 1, k + 2, k, k + 2, k + 3]
            }
            let d = V3(s / 2, 0, 0), u = V3(0, s, 0), o = t.p + V3(0, h / 2 - s / 2, 0)
            karte([o - d, o + d, o + d + u, o - d + u], norm(V3(0.14, 1, 0.14)), Float(i % 2))
            if mass.y > 3 {
                let r = mass.x * 0.51 * t.s, e = V3(cos(w), 0, sin(w)) * r, g = V3(-sin(w), 0, cos(w)) * r, o = t.p + V3(0, h * (t.art == 5 ? 0.33 : t.art == 6 ? 0.78 : 0.70), 0)
                karte([o - e - g, o + e - g, o + e + g, o - e + g], V3(0, 1, 0), 2)
            }
        }
        return SCNNode(geometry: m.geometrie(baumStoff))
    }
    private func kronendach() {
        var l = Leser(Lader.roh("krone")); let k = l.u32(), a = l.feld(UInt16.self, k * 2); var da = Set<Int>(); for i in 0..<k { da.insert(Int(a[i * 2 + 1]) * 1000 + Int(a[i * 2])) }
        var netze: [Int: Netz] = [:]
        // 10-m-Raster mit buckeligen Kronen
        func ecke(_ i: Int, _ j: Int) -> V3 { let x = Float(i) * 10, n = Float(j) * 10; return V3(x + (streu(i, j + 7) - 0.5) * 5, welt.hoehe(x, n) + 12.5 + 7.5 * streu(i, j), -n + (streu(i + 9, j) - 0.5) * 5) }
        func uv(_ p: V3) -> SIMD2<Float> { SIMD2(p.x / 80, p.z / 80) }
        for q in 0..<k {
            let i = Int(a[q * 2]), j = Int(a[q * 2 + 1]), c = (j / 25) * 22 + i / 25, v = 1.05 + 0.34 * streu(i / 3, j / 3)
            for s in 0..<4 {
                let x = i * 2 + s % 2, y = j * 2 + s / 2, e = [ecke(x, y), ecke(x + 1, y), ecke(x + 1, y + 1), ecke(x, y + 1)]
                let d1 = e[2] - e[0], d2 = e[1] - e[3]; var nn = norm(V3(d1.y * d2.z - d1.z * d2.y, d1.z * d2.x - d1.x * d2.z, d1.x * d2.y - d1.y * d2.x)); if nn.y < 0 { nn = -nn }
                netze[c, default: Netz()].viereck(e[0], e[1], e[2], e[3], norm(nn + V3(0, 0.5, 0)), e.map(uv), SIMD4(v, v, v, 1))
            }
            let rand = [(0, -1, [(0, 0), (1, 0), (2, 0)]), (1, 0, [(2, 0), (2, 1), (2, 2)]), (0, 1, [(2, 2), (1, 2), (0, 2)]), (-1, 0, [(0, 2), (0, 1), (0, 0)])]
            for (dx, dy, pts) in rand where !da.contains((j + dy) * 1000 + i + dx) {
                for t in 0..<2 {
                    let p = ecke(i * 2 + pts[t].0, j * 2 + pts[t].1), r = ecke(i * 2 + pts[t + 1].0, j * 2 + pts[t + 1].1); let t0 = V3(Float(dx) * 1.5, -12.5, Float(-dy) * 1.5), u0: Float = (p.x + p.z) / 80, u1: Float = u0 + 0.13
                    netze[c, default: Netz()].viereck(p + t0, r + t0, r, p, norm(V3(Float(dx), 0.6, Float(-dy))), [SIMD2(u0, 0.20), SIMD2(u1, 0.20), SIMD2(u1, 0.04), SIMD2(u0, 0.04)], SIMD4(0.72 * v, 0.72 * v, 0.72 * v, 1))
                }
            }
        }
        for (c, m) in netze { let n = SCNNode(geometry: m.geometrie(kronenStoff)); n.castsShadow = false; wurzel.addChildNode(n); kronen.append((n, SIMD2(Float(c % 22) * 500 + 250, Float(c / 22) * 500 + 250))) }
    }
    /// Voll modellierte Baeume fuer die naechste Umgebung: Astwerk mit Rinde, Zweige nach Art
    private func nahbaeume() {
        var l = Leser(Lader.roh("baumform")); var kopf: [(Int, Int, SIMD3<Float>, V3)] = []
        for _ in 0..<10 { let a = l.u32(), b = l.u32(), f = l.feld(Float.self, 6); kopf.append((a, b, SIMD3(f[0], f[1], f[2]), V3(f[3], f[5], -f[4]))) }
        let rinde: [SIMD3<Float>] = [SIMD3(0.27, 0.24, 0.20), SIMD3(0.40, 0.40, 0.37), SIMD3(0.27, 0.24, 0.20), SIMD3(0.40, 0.40, 0.37), SIMD3(0.36, 0.36, 0.33), SIMD3(0.24, 0.18, 0.14), SIMD3(0.52, 0.27, 0.14), SIMD3(0.30, 0.26, 0.21), SIMD3(0.30, 0.26, 0.21), SIMD3(0.24, 0.21, 0.18)]
        for k in 0..<10 {
            let (nz, nr, ton, si) = kopf[k], a = l.feld(Float.self, (nz + nr) * 36); sitz.append(si)
            func netz(_ takt: Int, _ gross: Float) -> SCNGeometry {
                var m = Netz(), blatt: [UInt32] = [], holz: [UInt32] = []
                for q in 0..<(nz + nr) where q >= nz || q % takt == 0 {
                    let e = UInt32(m.p.count); var mi = V3(0, 0, 0)
                    if q < nz { for v in 0..<4 { let o = (q * 4 + v) * 9; mi += V3(a[o], a[o + 2], -a[o + 1]) / 4 } }
                    for v in 0..<4 {
                        let o = (q * 4 + v) * 9; var p = V3(a[o], a[o + 2], -a[o + 1]); if q < nz { p = mi + (p - mi) * gross }
                        m.p.append(p); m.n.append(norm(V3(a[o + 3], a[o + 5], -a[o + 4]) + V3(0, q < nz ? 0.45 : 0, 0))); m.uv.append(SIMD2(a[o + 6], a[o + 7]))
                        let f = q < nz ? ton * (1.7 * a[o + 8]) : rinde[k]; m.f.append(SIMD4(f, 1))
                    }
                    if q < nz { blatt += [e, e + 1, e + 2, e, e + 2, e + 3] } else { holz += [e, e + 1, e + 2, e, e + 2, e + 3] }
                }
                let g = SCNGeometry(sources: [Netz.quelle(m.p, .vertex, 3), Netz.quelle(m.n, .normal, 3), Netz.quelle(m.uv, .texcoord, 2), Netz.quelle(m.f, .color, 4)], elements: [SCNGeometryElement(indices: blatt, primitiveType: .triangles), SCNGeometryElement(indices: holz, primitiveType: .triangles)])
                g.materials = [nahStoff, rindeStoff]; return g
            }
            let g = netz(1, 1); g.levelsOfDetail = [SCNLevelOfDetail(geometry: netz(2, 1.36), worldSpaceDistance: 26), SCNLevelOfDetail(geometry: netz(4, 1.85), worldSpaceDistance: 52)]; formen.append(g)
        }
        for _ in 0..<56 { let n = SCNNode(); n.isHidden = true; wurzel.addChildNode(n); nahKnoten.append(n); nahArt.append(-1) }
    }
    private func drehung(_ t: Baum) -> Float { streu(Int(t.p.x * 5), Int(t.p.z * 5)) * 6.28 }

    private func baeume(um p: V3, _ r: Float) -> [Baum] {
        var a: [Baum] = []
        let i0 = max(0, Int((p.x - r) / 250)), i1 = min(43, Int((p.x + r) / 250)), j0 = max(0, Int((-p.z - r) / 250)), j1 = min(31, Int((-p.z + r) / 250))
        guard i0 <= i1, j0 <= j1 else { return a }
        for j in j0...j1 { for i in i0...i1 { for t in baumListe[j * 44 + i] { let d = t.p - p; if d.x * d.x + d.z * d.z < r * r { a.append(t) } } } }
        return a
    }
    /// Landeplaetze im Umkreis: Baumwipfel, Zaunpfaehle, Hochsitze, Masten; bei Eulen auch Aeste im Inneren der Krone
    func sitze(_ p: V3, _ r: Float, innen: Bool) -> [V3] {
        var a = linien.sitze(p, min(r, 60))
        let b = baeume(um: p, r).filter { Revier.mass[$0.art].y * $0.s > 5 }.map { t -> (Float, Baum) in (laenge(t.p - p), t) }.sorted { $0.0 < $1.0 }.prefix(18)
        for (_, t) in b {
            let s = sitz[t.art] * t.s, w = drehung(t); a.append(t.p + V3(s.x * cos(w) + s.z * sin(w), s.y + 0.02, -s.x * sin(w) + s.z * cos(w)))
            if innen { let h = Revier.mass[t.art].y * t.s, q = V3(sin(w), 0, cos(w)); a.append(t.p + q * 0.75 + V3(0, h * (t.art == 5 ? 0.45 : 0.60), 0)) }
        }
        return a
    }
    /// Deckung an einem Sitzplatz: dicht belaubte Kronen und Nachbarbaeume verstecken, Pfaehle und Wipfel nicht
    func laub(_ p: V3) -> Float {
        var d: Float = 0
        for t in baeume(um: p, 14) {
            let m = Revier.mass[t.art] * t.s, q = V3(p.x - t.p.x, 0, p.z - t.p.z), ab = laenge(q), h = (p.y - t.p.y) / m.y, dicht: Float = [0.70, 0.78, 0.70, 0.78, 0.72, 1.0, 0.72, 0.40, 0.40, 0.55][t.art]
            if ab < m.x * 0.5 { d = max(d, dicht * weich(0.98, 0.74, h) * weich(0.10, 0.28, h)) }; d += 0.045 * weich(14, 5, ab) * weich(1.05, 0.8, h)
        }
        return klemme(d, 0, 1)
    }
    /// Kurzer Ast unter dem Vogel, wenn er im Inneren der Krone sitzt
    lazy var ast: SCNNode = { let n = SCNNode(), c = SCNCylinder(radius: 0.035, height: 1.9); c.radialSegmentCount = 9; c.materials = [rindeStoff]; n.geometry = c; n.isHidden = true; wurzel.addChildNode(n); return n }()
    func zeigeAst(_ p: V3?) {
        guard let p = p, let t = baeume(um: p, 2.2).min(by: { laenge(V3($0.p.x - p.x, 0, $0.p.z - p.z)) < laenge(V3($1.p.x - p.x, 0, $1.p.z - p.z)) }) else { ast.isHidden = true; return }
        let q = norm(V3(p.x - t.p.x, 0, p.z - t.p.z)); ast.simdPosition = p - q * 0.10 - V3(0, 0.035, 0); ast.simdOrientation = simd_quatf(from: [0, 1, 0], to: norm(q + V3(0, 0.06, 0))); ast.isHidden = false
    }

    /// Haelt Wald, Haeuser und Gras rund um den Vogel aktuell. Aufruf aus der Renderschleife.
    func aktualisiere(_ p: V3, agl: Float, vor: V3 = V3(0, 0, 0)) {
        graeser(p, agl, vor); linien.aktualisiere(p)
        guard laenge(p - letzte) > 4 else { return }; letzte = p
        let q = SIMD2(p.x, -p.z), radius = Revier.waldradius
        func abstand(_ m: SIMD2<Float>) -> Float { let d = m - q; return (d * d).sum().squareRoot() }
        for (n, m) in haeuser { n.isHidden = abstand(m) > 4300 }
        for (n, m) in kronen { n.isHidden = abstand(m) < radius - 380 }
        var soll = Set<Int>()
        for j in 0..<32 { for i in 0..<44 where abstand(SIMD2(Float(i) * 250 + 125, Float(j) * 250 + 125)) < radius && !baumListe[j * 44 + i].isEmpty { soll.insert(j * 44 + i) } }
        for (c, n) in baumKnoten where !soll.contains(c) { n.removeFromParentNode(); baumKnoten[c] = nil }
        for c in soll where baumKnoten[c] == nil {
            schloss.lock(); let neu = inArbeit.insert(c).inserted; schloss.unlock(); if !neu { continue }
            werk.async { [self] in let n = waldstueck(c); SCNTransaction.begin(); wurzel.addChildNode(n); SCNTransaction.commit(); schloss.lock(); fertig.append((c, n)); schloss.unlock() }
        }
        schloss.lock(); for (c, n) in fertig { if let alt = baumKnoten[c] { alt.removeFromParentNode() }; baumKnoten[c] = n; inArbeit.remove(c) }; fertig.removeAll()
schloss.unlock()
        // Nahbaeume: die naechsten voll modelliert, genau diese fehlen in der Fernansicht
        let sortiert = baeume(um: p, 95).map { t -> (Float, Baum) in let d = t.p - p; return ((d.x * d.x + d.z * d.z).squareRoot(), t) }.sorted { $0.0 < $1.0 }, nah = sortiert.prefix(min(nahZahl, nahKnoten.count))
        let grenze = sortiert.count > nah.count ? (nah.last!.0 + sortiert[nah.count].0) / 2 : 95
        for (w, k) in [(p.x, "nahX"), (p.z, "nahZ"), (grenze, "nahR")] { baumStoff.setValue(NSNumber(value: w), forKey: k) }
        for (k, n) in nahKnoten.enumerated() {
            if k < nah.count { let t = nah[k].1; if nahArt[k] != t.art { n.geometry = formen[t.art]; nahArt[k] = t.art }; n.simdPosition = t.p; n.simdScale = V3(repeating: t.s); n.simdEulerAngles = V3(0, drehung(t), 0); n.isHidden = false } else { n.isHidden = true }
        }
    }
    /// Gras in drei Ringen, in Flugrichtung vorausgebaut. Jeder Ring waechst am Rand weich aus dem Boden
    static let ringe: [(zelle: Float, r: Int32, hoch: Float)] = [(6, 4, 45), (16, 5, 95), (42, 4, 150)]
    private func graeser(_ p: V3, _ agl: Float, _ vor: V3) {
        schloss.lock(); let neu = grasFertig; grasFertig.removeAll(); schloss.unlock()
        for (k, n) in neu { grasInArbeit.remove(k); if gras[k] == nil { gras[k] = n; wurzel.addChildNode(n) } }
        let q = SIMD2(p.x + vor.x, -(p.z + vor.z)); if neu.isEmpty, laenge(V3(q.x - grasOrt.x, 0, q.y - grasOrt.y)) < 2, abs(agl - grasHoch) < 4 { return }; grasOrt = q; grasHoch = agl
        var liste: [(Float, SIMD3<Int32>)] = []
        for (i, r) in Revier.ringe.enumerated() where agl < r.hoch {
            let gx = Int32((q.x / r.zelle).rounded(.down)), gn = Int32((q.y / r.zelle).rounded(.down))
            for a in -r.r...r.r { for b in -r.r...r.r { let k = SIMD3(gx + a, gn + b, Int32(i)); if gras[k] == nil, !grasInArbeit.contains(k) { liste.append((Float(a * a + b * b) * r.zelle * r.zelle, k)) } } }
        }
        // Erst weit ausserhalb wegraeumen, damit beim Kreisen nichts doppelt gebaut wird
        for (k, n) in gras { let r = Revier.ringe[Int(k.z)], dx = (Float(k.x) + 0.5) * r.zelle - q.x, dn = (Float(k.y) + 0.5) * r.zelle - q.y, w = (Float(r.r) + 2.6) * r.zelle; if max(abs(dx), abs(dn)) > w || agl > r.hoch + 25 { n.removeFromParentNode(); gras[k] = nil } }
        for (_, k) in liste.sorted(by: { $0.0 < $1.0 }).prefix(90) { grasInArbeit.insert(k); grasWerk.addOperation { [weak self] in guard let s = self else { return }; let n = s.grasstueck(k); s.schloss.lock(); s.grasFertig.append((k, n)); s.schloss.unlock() } }
    }
    /// Beim Start alles rund um den Vogel fertig bauen
    func graeserVorab(_ p: V3) { for _ in 0..<5 { graeser(p, 5, V3(0, 0, 0)); grasWerk.waitUntilAllOperationsAreFinished(); grasOrt = [-9999, 0] }; graeser(p, 5, V3(0, 0, 0)) }
    private var grasOrt = SIMD2<Float>(-9999, 0), grasHoch: Float = 0
    private let grasWerk: OperationQueue = { let q = OperationQueue(); q.maxConcurrentOperationCount = 3; q.qualityOfService = .userInitiated; return q }()
    private var fertig: [(Int, SCNNode)] = [], grasFertig: [(SIMD3<Int32>, SCNNode)] = []
    private func grasstueck(_ k: SIMD3<Int32>) -> SCNNode {
        var m = Netz(); let kx = Int(k.x), kn = Int(k.y), nah = k.z == 0, fern = k.z == 2, g: Float = Revier.ringe[Int(k.z)].zelle, saat = Int(k.z) * 5000
        let mittel = SIMD3<Float>(0.118, 0.150, 0.044)
        for i in 0..<Int(Float(nah ? 640 : fern ? 1000 : 900) * dichte) {
            let x = (Float(kx) + streu(kx * 977 + i, kn + saat)) * g, n = (Float(kn) + streu(kx + saat, kn * 977 + i)) * g, b = welt.boden(x, n), z = streu(i * 31 + saat, kx * 7 + kn)
            var art = 0, gr: Float = 0.75, busch = false
            let f = luft.farbe(x, n), gruen = f.y / max(0.002, (f.x + f.z) * 0.5), hoch = sin(x * 0.045) + cos(n * 0.061 + x * 0.02)
            switch b {
            case .wiese, .obst: art = hoch > 0.75 ? 1 : 0; gr = art == 1 ? 1.15 : 0.85; if z > 0.985 { art = 2 }
            case .sonst: art = z < 0.55 ? 1 : 2; gr = 1.05
            case .gebuesch: art = z < 0.3 ? 1 : 2; gr = 1.35
            case .acker: if gruen > 1.30 { art = 3; gr = 1.20 } else if z < 0.30 { art = z < 0.2 ? 0 : 2; gr = 0.6; busch = true } else { continue }
            case .siedlung: if z > 0.6 { continue }; gr = 0.42
            case .wald: if z > 0.13 { continue }; art = 2; gr = 0.9
            default: continue
            }
            let beweidet = b != .wald && kurz[min(welt.ly - 1, max(0, Int(n / 4))) * welt.lx + min(welt.lx - 1, max(0, Int(x / 4)))], hoehe: Float = beweidet ? (z > 0.93 ? 0.55 : 0.26) : b == .wiese || b == .obst ? 0.72 : 1; gr *= 0.75 + 0.5 * streu(i, kx + kn); if !nah { gr *= fern ? 1.55 : 1.25 }
            let w = streu(i * 7, kx + saat) * 6.283, o = V3(x, welt.hoehe(x, n) - 0.015, -n), d = V3(cos(w), 0, sin(w)) * (0.5 * gr), h = V3(0, 0.5 * gr * hoehe, 0), kipp = V3(-sin(w), 0, cos(w)) * (0.10 * gr * (z - 0.5))
            var t = f / mittel; t = t.clamped(lowerBound: SIMD3(repeating: 0.45), upperBound: SIMD3(repeating: 2.4)); let grau = (t.x + t.y + t.z) / 3; t = (t * 0.55 + SIMD3(repeating: grau) * 0.45) * SIMD3(0.90, 1.10, 0.80) * (b == .wald ? 0.8 : b == .acker ? 1.45 : 1.42) * (0.85 + 0.3 * streu(i, kn * 3))
            let s = Float(art % 2) * 0.5, r = Float(art / 2) * 0.5, u0 = s + 0.002, u1 = s + 0.498, um = z > 0.5
            if !busch, art != 3 {                                      // Wiese: viele schmale Bueschel statt langer Streifen, sonst sieht man von oben Kanten
                let br: Float = nah ? 0.16 : fern ? 0.44 : 0.24, a0 = s + 0.004 + (0.49 - br) * streu(i * 3, kn + saat), a1 = a0 + br, e = d * (br * 2)
                m.viereck(o - e, o + e, o + e + h + kipp, o - e + h + kipp, V3(0, 1, 0), [SIMD2(um ? a1 : a0, r + 0.497), SIMD2(um ? a0 : a1, r + 0.497), SIMD2(um ? a0 : a1, r + 0.003), SIMD2(um ? a1 : a0, r + 0.003)], SIMD4(t, 1)); continue
            }
            if busch {                                                  // einzelne Kraeuter auf offenem Boden: schmaler Ausschnitt, gekreuzt
                let a0 = s + 0.01 + 0.38 * streu(i * 3, kn), a1 = a0 + 0.10
                for q in 0..<2 { let e = (q == 0 ? d : V3(-d.z, 0, d.x)) * 0.20; m.viereck(o - e, o + e, o + e + h, o - e + h, V3(0, 1, 0), [SIMD2(a0, r + 0.497), SIMD2(a1, r + 0.497), SIMD2(a1, r + 0.003), SIMD2(a0, r + 0.003)], SIMD4(t, 1)) }
                continue
            }
            m.viereck(o - d, o + d, o + d + h + kipp, o - d + h + kipp, V3(0, 1, 0), [SIMD2(um ? u1 : u0, r + 0.497), SIMD2(um ? u0 : u1, r + 0.497), SIMD2(um ? u0 : u1, r + 0.003), SIMD2(um ? u1 : u0, r + 0.003)], SIMD4(t, 1))
        }
        // Ecken 2 und 3 jedes Vierecks sind die Spitzen: ihre Hoehe wandert in die Normale, der Shader laesst sie am Ringrand wachsen
        for q in stride(from: 0, to: m.p.count - 3, by: 4) { let h = m.p[q + 2].y - m.p[q + 1].y; m.n[q] = V3(0, 1, 0); m.n[q + 1] = V3(0, 1, 0); m.n[q + 2] = V3(h, 1, 0); m.n[q + 3] = V3(h, 1, 0) }
        let n = SCNNode(); if !m.p.isEmpty { n.geometry = m.geometrie(grasStoffe[Int(k.z)]) }; n.castsShadow = false; return n
    }
}

extension Revier {
    /// Abends gehen Fenster und Laternen an
    func nacht(_ n: Float, stunde h: Float) { hausStoff.setValue(NSNumber(value: n), forKey: "nacht"); hausStoff.setValue(NSNumber(value: h > 12 ? weich(22.5, 24, h) : weich(5.8, 4.6, h)), forKey: "spaet"); linien.nacht(n) }
    func grasLeeren() { dichte = 0; for (_, n) in gras { n.removeFromParentNode() }; gras.removeAll() }
}
