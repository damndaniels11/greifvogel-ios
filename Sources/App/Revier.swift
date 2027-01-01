import SceneKit
import UIKit

/// Farbe des Luftbilds an einem Ort, damit Gras und Boden zusammenpassen
final class Luftbild {
    private let b = 2750, h = 2000; private var d: [UInt8]
    init(_ bild: UIImage) {
        d = [UInt8](repeating: 90, count: 2750 * 2000 * 4)
        if let c = bild.cgImage { d.withUnsafeMutableBytes { p in if let k = CGContext(data: p.baseAddress, width: 2750, height: 2000, bitsPerComponent: 8, bytesPerRow: 11000, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) { k.draw(c, in: CGRect(x: 0, y: 0, width: 2750, height: 2000)) } } }
    }
    private static let linear: [Float] = (0..<256).map { pow(Float($0) / 255, 2.2) }
    func farbe(_ x: Float, _ n: Float) -> SIMD3<Float> {
        let i = min(b - 1, max(0, Int(x / 4))), j = min(h - 1, max(0, h - 1 - Int(n / 4))), o = (j * b + i) * 4
        return SIMD3(Luftbild.linear[Int(d[o])], Luftbild.linear[Int(d[o + 1])], Luftbild.linear[Int(d[o + 2])])
    }
}

/// Baut das sichtbare Revier: Gelaende, Haeuser, Wald, Gras
final class Revier {
    let welt: Welt, wurzel = SCNNode()
    typealias Baum = (p: V3, art: Int, s: Float, ton: V3)
    private var baumListe: [[Baum]] = Array(repeating: [], count: 44 * 32)
    private var nahKnoten: [SCNNode] = [], nahArt: [Int] = [], formen: [SCNGeometry] = [], sitz: [V3] = []
    private let hausDaten = Lader.roh("haus")
    var gebaeude: Gebaeude { Gebaeude(hausDaten) }
    private var fern: [(SCNNode, SIMD2<Float>, Float)] = []               // Teile, die ab einer Entfernung ruhen
    private let schloss = NSLock(), luft: Luftbild
    private var letzte = V3(-9999, 0, 0)
    let baumStoff = SCNMaterial(), grasStoff = SCNMaterial(), hausStoff = SCNMaterial(), bodenStoff = SCNMaterial(), nahStoff = SCNMaterial(), rindeStoff = SCNMaterial(); private(set) var grasStoffe: [SCNMaterial] = []
    let linien: Linien
    private let land4: Data                                       // je 4 m: Wiese, Acker, Wald, Grashoehe
    /// Breite und Hoehe der zehn Baumformen in Metern: Eiche, Buche, Eiche, Buche, Buche, Fichte, Kiefer, Obst, Obst, Weissdorn
    static let mass: [SIMD2<Float>] = [/*MASS*/SIMD2(13.91, 19.64), SIMD2(12.69, 21.81), SIMD2(14.34, 17.85), SIMD2(13.51, 23.37), SIMD2(10.72, 15.84), SIMD2(7.88, 22.00), SIMD2(7.85, 18.82), SIMD2(5.31, 5.51), SIMD2(4.92, 4.68), SIMD2(5.18, 4.50)/*ENDE*/]
    /// Wird bei niedriger Bildrate vom Spiel gesenkt
    var dichte: Float = 1, nahZahl = 64

    static let rauschen = """
    #pragma declaration
    float gv_hash(float2 p) { p = fract(p * float2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
    float gv_noise(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(gv_hash(i), gv_hash(i + float2(1, 0)), f.x), mix(gv_hash(i + float2(0, 1)), gv_hash(i + float2(1, 1)), f.x), f.y); }

    """
    /// Nur fuer Kontrolllaeufe: laesst Teile des Bodenprogramms weg
    static let bodenStufe: Int = { let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-boden"), i + 1 < a.count { return Int(a[i + 1]) ?? 0 }; return 0 }()
    static let alphaSchnitt = "#pragma body\nif (_output.color.a < 0.42) { discard_fragment(); }\n_output.color.a = 1.0;"

    private func textur(_ m: SCNMaterial, _ name: String, _ bild: String, _ typ: String = "jpg") {
        let p = SCNMaterialProperty(contents: Lader.bild(bild, typ)); p.mipFilter = .linear; p.minificationFilter = .linear; p.wrapS = .repeat; p.wrapT = .repeat; p.maxAnisotropy = 8; m.setValue(p, forKey: name)
    }

    private func karte(_ m: SCNMaterial, _ name: String, _ t: Any) { let p = SCNMaterialProperty(contents: t); p.mipFilter = .linear; p.minificationFilter = .linear; p.wrapS = .clamp; p.wrapT = .clamp; p.maxAnisotropy = 8; m.setValue(p, forKey: name) }

    init(welt: Welt) {
        self.welt = welt; linien = Linien(welt); land4 = Lader.roh("land4"); let bild = Lader.bild("boden"); luft = Luftbild(bild)
        for m in [baumStoff, grasStoff, hausStoff, bodenStoff, nahStoff, rindeStoff] { m.lightingModel = .lambert; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8 }
        // Boden: amtliches Luftbild in 1 m, rund um Brenig in 50 cm; nah kommt die echte Oberflaeche dazu, Wege aus der Karte
        bodenStoff.diffuse.contents = UIColor.white
        let gross = Grafik.astc("luft"), klein = Grafik.astc("luftnah"); print("LUFTBILD", gross != nil, klein != nil); karte(bodenStoff, "tLuft", gross ?? bild); karte(bodenStoff, "tNah", klein ?? bild); bodenStoff.setValue(NSNumber(value: Float(klein != nil ? 1 : 0)), forKey: "fein")
        // Hoechstens acht eigene Texturen je Material: die Wasserflaechen kommen in den freien vierten Kanal der Landkarte
        var land = [UInt8](land4.dropFirst(8)); for j in 0..<welt.ly { for i in 0..<welt.lx { land[((welt.ly - 1 - j) * welt.lx + i) * 4 + 3] = welt.land[j * welt.lx + i] == Boden.wasser.rawValue ? 255 : 0 } }
        karte(bodenStoff, "tLand", land.withUnsafeBytes { Grafik.textur($0.baseAddress!, welt.lx, welt.ly, .rgba8Unorm, 4) }); karte(bodenStoff, "tBahn", Grafik.rohtextur(Lader.roh("weg"), .rg8Unorm, 2))
        bodenStoff.emission.contents = UIColor(white: 0.5, alpha: 1); for k in ["hOben", "hRand", "hSonne"] { bodenStoff.setValue(NSValue(scnVector3: SCNVector3(0.2, 0.4, 0.7)), forKey: k) }
        textur(bodenStoff, "tWiese", "d_wiese"); textur(bodenStoff, "tAcker", "d_acker"); textur(bodenStoff, "tWald", "d_wald"); textur(bodenStoff, "tWeg", "d_weg")
        bodenStoff.shaderModifiers = [.surface: """
        #pragma arguments
        texture2d<float> tLuft;
        texture2d<float> tNah;
        texture2d<float> tLand;
        texture2d<float> tBahn;
        texture2d<float> tWiese;
        texture2d<float> tAcker;
        texture2d<float> tWald;
        texture2d<float> tWeg;
        float fein;
        float3 hOben;
        float3 hRand;
        float3 hSonne;
        """ + "\n" + Revier.rauschen + """
        #pragma body
        constexpr sampler ks(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
        constexpr sampler kc(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(8));
        float3 wp = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float dist = length(_surface.position);
        float2 uv = float2(wp.x / 11000.0, 1.0 + wp.z / 8000.0);
        float2 un = float2((wp.x - 4400.0) / 2800.0, (5000.0 + wp.z) / 2400.0);
        float3 luft = tLuft.sample(kc, uv).rgb;
        float3 nahbild = tNah.sample(kc, un).rgb;
        float rn = min(min(un.x, 1.0 - un.x), min(un.y, 1.0 - un.y));
        luft = mix(luft, nahbild, smoothstep(0.0, 0.03, rn) * fein);
        luft *= float3(1.10, 1.04, 0.80);
        luft = luft * 1.16 / (1.0 + 0.85 * dot(luft, float3(0.3, 0.6, 0.1)));
        float4 m = tLand.sample(kc, uv);
        float2 bahn = tBahn.sample(kc, uv).rg;
        float rest = clamp(1.0 - m.r - m.g - m.b, 0.0, 1.0);
        float2 p = wp.xz;
        float2 q = float2(p.x * 0.82 + p.y * 0.57, p.y * 0.82 - p.x * 0.57);
        float3 wegA = tWeg.sample(ks, p / 2.5).rgb;
        float3 wegB = tWeg.sample(ks, q / 17.0).rgb;
        float3 a = tWiese.sample(ks, p / 2.3).rgb * m.r + tAcker.sample(ks, p / 2.9).rgb * m.g + tWald.sample(ks, p / 2.1).rgb * m.b + wegA * rest;
        float3 b = tWiese.sample(ks, q / 13.0).rgb * m.r + tAcker.sample(ks, q / 15.0).rgb * m.g + tWald.sample(ks, q / 11.0).rgb * m.b + wegB * rest;
        float nah = 1.0 - smoothstep(25.0, 190.0, dist);
        float mittel = 1.0 - smoothstep(150.0, 700.0, dist);
        float3 farbe = luft * mix(float3(1.0), a * 2.0, nah * 0.72) * mix(float3(1.0), b * 2.0, mittel * 0.38);
        farbe *= 1.0 + mittel * 0.20 * (gv_noise(p / 23.0) - 0.5);
        """ + (Revier.bodenStufe > 1 ? "" : """
        float rand = bahn.r * 16.0 - 6.0;
        float breit = 0.10 + dist * 0.0035;
        float strasse = smoothstep(-breit, breit, rand) * (1.0 - smoothstep(350.0, 1100.0, dist)) * step(rand, 9.9);
        float teer = smoothstep(0.45, 0.55, bahn.g);
        float hell = dot(luft, float3(0.3, 0.5, 0.2));
        float korn = 0.80 + 0.40 * gv_noise(p * 9.0) * nah + 0.20 * (1.0 - nah);
        float3 asphalt = mix(float3(hell) * 1.1, float3(0.155, 0.155, 0.160), 0.60) * korn * (0.92 + 0.16 * gv_noise(p * 0.45));
        float strich = smoothstep(0.10, 0.16, rand) * (1.0 - smoothstep(0.26, 0.32, rand)) * step(0.88, bahn.g) * (1.0 - smoothstep(60.0, 220.0, dist));
        asphalt = mix(asphalt, float3(0.62), strich * 0.75);
        float3 schotter = mix(luft, float3(0.30, 0.245, 0.175), 0.45) * mix(float3(1.0), wegA * 2.0, nah);
        farbe = mix(farbe, mix(schotter, asphalt, teer), strasse * 0.90);
        """) + """
        """ + (Revier.bodenStufe > 0 ? "" : """
        _surface.emission = float4(0.0, 0.0, 0.0, 1.0);
        float nass = smoothstep(0.35, 0.65, m.a);
        if (nass > 0.01) {
            // Wasser: Wellen kippen die Flaeche, flach gesehen spiegelt sich der Himmel
            float3 auge = normalize(scn_frame.inverseViewTransform[3].xyz - wp);
            float zt = scn_frame.time;
            float2 w1 = p * 0.9 + float2(zt * 0.55, zt * 0.32);
            float2 w2 = p * 2.3 - float2(zt * 0.40, zt * 0.75);
            float ruhig = 1.0 / (1.0 + dist * 0.012);
            float3 wn = normalize(float3((gv_noise(w1) - 0.5) * 0.34 * ruhig + (gv_noise(w2) - 0.5) * 0.20 * ruhig, 1.0, (gv_noise(w1 + 37.0) - 0.5) * 0.34 * ruhig + (gv_noise(w2 + 19.0) - 0.5) * 0.20 * ruhig));
            float fres = 0.03 + 0.97 * pow(1.0 - max(dot(wn, auge), 0.0), 5.0);
            float3 spiegel = reflect(-auge, wn);
            spiegel.y = abs(spiegel.y);
            float3 himmel = mix(hRand, hOben, pow(spiegel.y, 0.5));
            himmel += float3(1.0, 0.86, 0.66) * pow(max(dot(spiegel, hSonne), 0.0), 420.0) * 5.0 * step(0.0, hSonne.y);
            farbe = mix(farbe, luft * 0.55, nass);
            _surface.emission.rgb = himmel * fres * nass;
        }
        """) + """
        _surface.diffuse = float4(farbe, 1.0);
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
        float gvArt = step(0.75, _geometry.normal.y);
        float2 gvAb = _geometry.normal.xz * 20.0;
        float3 gvFuss = float3(_geometry.position.x - gvAb.x, _geometry.position.y, _geometry.position.z);
        float gvHoch = gvAb.y;
        gvFuss.y -= gvHoch;
        float3 gvK = scn_frame.inverseViewTransform[3].xyz - gvFuss - float3(0.0, 7.0, 0.0);
        float3 gvD = normalize(gvK);
        float3 gvR = normalize(float3(gvD.z + 0.0001, 0.0, -gvD.x));
        float gvGrenze = 0.50 + 0.20 * fract(gvFuss.x * 0.731 + gvFuss.z * 0.377);
        float gvOben = step(gvGrenze, gvD.y);
        float3 gvU = cross(gvD, gvR);
        float3 gvSteil = normalize(float3(0.0, 1.0, 0.0) - gvD * gvD.y * 0.75);
        float3 gvP = gvArt > 0.5 ? gvFuss + gvR * gvAb.x + gvU * gvHoch : gvFuss + gvR * gvAb.x + gvSteil * gvHoch;
        if (abs(gvArt - gvOben) > 0.5) { gvP.y = -900.0; }
        if (distance(gvFuss.xz, float2(nahX, nahZ)) < nahR) { gvP.y = -900.0; }
        _geometry.position.xyz = gvP;
        _geometry.normal = float3(0.0, 1.0, 0.0);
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

    /// Einmaliger Aufbau der ganzen Karte (im Hintergrund aufrufen). Danach wird nichts mehr nachgeladen
    func baue(_ fort: @escaping (Float, String) -> Void) {
        fort(0.10, "Gelände wird geformt"); gelaende()
        fort(0.30, "32.000 Häuser werden gebaut"); hausbau()
        fort(0.50, "Zäune und Leitungen werden gezogen"); linien.baue(wurzel)
        fort(0.65, "400.000 Bäume wachsen"); nahbaeume(); wald()
        fort(0.90, "Gras wächst"); grasAnlegen()
    }

    private func gelaende() {
        let w = welt, stufen: [(schritt: Int, schuerze: Float)] = [(1, 2), (2, 4), (5, 9), (12, 22)], K = 125      // Vielfache von 4 m auf 500 m
        // Gemeinsame Dreiecke je Stufe
        let linienJe = stufen.map { s -> [Int] in var a = Array(stride(from: 0, to: K, by: s.schritt)); a.append(K); return a }
        let elemente = linienJe.map { l -> SCNGeometryElement in let b = l.count + 2; var i: [UInt32] = []; for j in 0..<(b - 1) { for k in 0..<(b - 1) { let a = UInt32(j * b + k), c = UInt32(b); i += [a, a + 1, a + c + 1, a, a + c + 1, a + c] } }; return Ecken.element(i) }
        var teile = [SCNNode?](repeating: nil, count: 352); let l = NSLock(), stoff = bodenStoff
        DispatchQueue.concurrentPerform(iterations: 352) { c in
            let i0 = (c % 22) * 125, j0 = (c / 22) * 125; var lo: Float = 1e9, hi: Float = -1e9
            @inline(__always) func h(_ i: Int, _ j: Int) -> Float { Float(w.h[min(w.ny - 1, max(0, j)) * w.nx + min(w.nx - 1, max(0, i))]) / 256 }
            func netz(_ s: Int) -> [SCNGeometrySource] {
                let li = linienJe[s], b = li.count + 2, puffer = Grafik.puffer(b * b * 32), f = puffer.contents().bindMemory(to: Float.self, capacity: b * b * 8), e = max(1, stufen[s].schritt); var o = 0
                for j in -1...li.count { for i in -1...li.count {
                    let ci = li[min(max(i, 0), li.count - 1)], cj = li[min(max(j, 0), li.count - 1)], rand = i < 0 || j < 0 || i == li.count || j == li.count, gi = i0 + ci, gj = j0 + cj, y = h(gi, gj), d = Float(e) * 8, nn = norm(V3(h(gi - e, gj) - h(gi + e, gj), d, -(h(gi, gj - e) - h(gi, gj + e))))
                    lo = min(lo, y); hi = max(hi, y); f[o] = Float(gi) * 4; f[o + 1] = y - (rand ? stufen[s].schuerze : 0); f[o + 2] = -Float(gj) * 4; f[o + 3] = nn.x; f[o + 4] = nn.y; f[o + 5] = nn.z; f[o + 6] = Float(gi) * 4 / Welt.breite; f[o + 7] = 1 - Float(gj) * 4 / Welt.tiefe; o += 8
                } }
                return [SCNGeometrySource(buffer: puffer, vertexFormat: .float3, semantic: .vertex, vertexCount: b * b, dataOffset: 0, dataStride: 32), SCNGeometrySource(buffer: puffer, vertexFormat: .float3, semantic: .normal, vertexCount: b * b, dataOffset: 12, dataStride: 32), SCNGeometrySource(buffer: puffer, vertexFormat: .float2, semantic: .texcoord, vertexCount: b * b, dataOffset: 24, dataStride: 32)]
            }
            let q = (0..<stufen.count).map(netz), a = V3(Float(i0) * 4, lo - 24, -Float(j0) * 4 - 500), z = V3(Float(i0) * 4 + 500, hi + 1, -Float(j0) * 4), g = q.enumerated().map { Ecken.koerper($1, [elemente[$0]], [stoff], a, z) }
            g[0].levelsOfDetail = [SCNLevelOfDetail(geometry: g[1], worldSpaceDistance: 620), SCNLevelOfDetail(geometry: g[2], worldSpaceDistance: 1500), SCNLevelOfDetail(geometry: g[3], worldSpaceDistance: 4200)]
            let n = SCNNode(geometry: g[0]); n.castsShadow = false; l.lock(); teile[c] = n; l.unlock()
        }
        teile.compactMap { $0 }.forEach(wurzel.addChildNode)
    }

    private func hausbau() {
        let roh = hausDaten; var l = Leser(roh); let kopf = l.feld(UInt32.self, 704); var anfang = [Int](repeating: 0, count: 352), o = 704 * 4; for c in 0..<352 { anfang[c] = o; o += 4 + Int(kopf[c * 2]) * 36 + Int(kopf[c * 2 + 1]) * 27 }
        var teile = [SCNNode?](repeating: nil, count: 352); let riegel = NSLock()
        DispatchQueue.concurrentPerform(iterations: 352) { [self] c in
            let nq = Int(kopf[c * 2]), nt = Int(kopf[c * 2 + 1]); if nq + nt == 0 { return }; var l = Leser(roh); l.p = anfang[c]; let z0 = l.feld(Float.self, 1)[0]
            let bytes = l.feld(UInt8.self, nq * 36 + nt * 27)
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
                    let quer = norm(V3(nn.z, 0, -nn.x)), steil = max(0.05, (1 - nn.y * nn.y).squareRoot()); for p in q { m.uv.append(SIMD2((p * quer).sum() - (q[0] * quer).sum(), 200 + klemme((y1 - p.y) / steil, 0, 90))) }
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
            let n = SCNNode(geometry: m.geometrie(hausStoff)); riegel.lock(); teile[c] = n; riegel.unlock()
        }
        for (c, n) in teile.enumerated() { if let n = n { wurzel.addChildNode(n); fern.append((n, SIMD2(Float(c % 22) * 500 + 250, Float(c / 22) * 500 + 250), 6200)) } }
    }

    private func wald() {
        do {
            var l = Leser(Lader.roh("baum")); let zahl = l.feld(UInt32.self, 44 * 32), N = Int(zahl.reduce(0, +)), x = l.feld(UInt16.self, N), y = l.feld(UInt16.self, N), a = l.feld(UInt8.self, N), s = l.feld(UInt8.self, N), t = l.feld(UInt8.self, N * 3); var k = 0
            for c in 0..<(44 * 32) { baumListe[c] = (k..<(k + Int(zahl[c]))).map { i in let px = Float(x[i]) / 5, n = Float(y[i]) / 5; return (V3(px, welt.hoehe(px, n) - 0.2, -n), min(9, Int(a[i])), Float(s[i]) / 100, V3(Float(t[i * 3]), Float(t[i * 3 + 1]), Float(t[i * 3 + 2])) / 100) }; k += Int(zahl[c]) }
        }
        let meiste = baumListe.map { $0.count }.max() ?? 1, liste = baumListe, stoff = baumStoff; var teile = [SCNNode?](repeating: nil, count: liste.count); let riegel = NSLock()
        // Seiten- und Draufsicht jedes Baums liegen hintereinander; ferne Stufen lassen Draufsichten und dann Baeume weg
        func reihenfolge(_ n: Int, _ art: Int) -> SCNGeometryElement {
            var i: [UInt32] = []; for k in 0..<n { let t = k; if art == 2 && t % 2 == 1 || art == 3 && t % 4 > 0 { continue }; for q in 0..<(art < 2 ? 2 : 1) { let e = UInt32(k * 8 + q * 4); i += [e, e + 1, e + 2, e, e + 2, e + 3] } }; return Ecken.element(i)
        }
        _ = meiste
        DispatchQueue.concurrentPerform(iterations: liste.count) { c in
            let b = liste[c]; if b.isEmpty { return }; let e = Ecken(b.count * 8), w: Float = 1 / 10, z: Float = 1 / 3, r0: Float = 0.0015; var lo = V3(repeating: 1e9), hi = V3(repeating: -1e9)
            for (i, t) in b.enumerated() {
                let mass = Revier.mass[t.art], s = max(mass.x, mass.y) * 1.02 * t.s, h = mass.y * t.s, d = streu(c, i) * 3.1416, u0 = Float(t.art) * w + r0, u1 = u0 + w - 2 * r0, nadel = t.art == 5 || t.art == 6, grau = (t.ton.x + t.ton.y + t.ton.z) / 3, ton = (nadel ? V3(1.02, 1.12, 0.80) * (grau * 1.95) : t.ton * V3(1.15, 1.10, 0.90)) * (1 + 0.24 * streu(i, c)); var k = i * 8
                // Ecke = Bezugspunkt + quer + hoch; die Abstaende stehen in der Normale und werden im Shader zum Betrachter gedreht
                func karte(_ o: V3, _ q: [SIMD2<Float>], _ art: Float, _ reihe: Float) { let u = [SIMD2(u0, (reihe + 1) * z - r0), SIMD2(u1, (reihe + 1) * z - r0), SIMD2(u1, reihe * z + r0), SIMD2(u0, reihe * z + r0)]; for v in 0..<4 { e.setze(k, o + V3(q[v].x, q[v].y, 0), V3(q[v].x / 20, art, q[v].y / 20), u[v], ton); k += 1 } }
                let x = s / 2, y = h / 2 - s / 2; karte(t.p, [SIMD2(-x, y), SIMD2(x, y), SIMD2(x, y + s), SIMD2(-x, y + s)], 0.5, Float(i % 2)); _ = d
                let r = mass.x * 0.53 * t.s; karte(t.p + V3(0, h * (t.art == 5 ? 0.45 : t.art == 6 ? 0.74 : mass.y > 3 ? 0.62 : 0.5), 0), [SIMD2(-r, -r), SIMD2(r, -r), SIMD2(r, r), SIMD2(-r, r)], 1, 2); lo = pointwiseMin(lo, t.p - V3(x, 1, x)); hi = pointwiseMax(hi, t.p + V3(x, h + 1, x))
            }
            let g = (0..<4).map { Ecken.koerper(e.quellen, [reihenfolge(b.count, $0)], [stoff], lo, hi) }
            g[0].levelsOfDetail = [SCNLevelOfDetail(geometry: g[1], worldSpaceDistance: 2200), SCNLevelOfDetail(geometry: g[2], worldSpaceDistance: 4000), SCNLevelOfDetail(geometry: g[3], worldSpaceDistance: 6800)]
            let n = SCNNode(geometry: g[0]); n.castsShadow = false; riegel.lock(); teile[c] = n; riegel.unlock()      // Ihre Schatten stehen schon im Luftbild
        }
        teile.compactMap { $0 }.forEach(wurzel.addChildNode)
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
                        let f = q < nz ? ton * (1.7 * a[o + 8]) : rinde[k]; m.f.append(SIMD4(f * (k == 5 || k == 6 ? V3(1.20, 1.32, 0.94) : V3(1.62, 1.55, 1.34)), 1))
                    }
                    if q < nz { blatt += [e, e + 1, e + 2, e, e + 2, e + 3] } else { holz += [e, e + 1, e + 2, e, e + 2, e + 3] }
                }
                let (e, lo, hi) = m.ecken(); return Ecken.koerper(e.quellen, [Ecken.element(blatt), Ecken.element(holz)], [nahStoff, rindeStoff], lo, hi)
            }
            let g = netz(1, 1); g.levelsOfDetail = [SCNLevelOfDetail(geometry: netz(2, 1.36), worldSpaceDistance: 34)]; formen.append(g)
        }
        for _ in 0..<64 { let n = SCNNode(); n.isHidden = true; wurzel.addChildNode(n); nahKnoten.append(n); nahArt.append(-1) }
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
    /// Richtung vom Stamm weg, wenn ein Sitzplatz dicht am Stamm liegt
    func auswaerts(_ p: V3) -> Float? { guard let t = baeume(um: p, 1.6).filter({ $0.p.y + Revier.mass[$0.art].y * $0.s * 0.9 > p.y }).min(by: { hypot($0.p.x - p.x, $0.p.z - p.z) < hypot($1.p.x - p.x, $1.p.z - p.z) }) else { return nil }; return atan2(p.x - t.p.x, -(p.z - t.p.z)) }
    /// Aeste fuer schlafende Voegel: im oberen Drittel neben dem Stamm, nur in hohen Baeumen
    func schlafaeste(_ p: V3, _ r: Float) -> [V3] {
        baeume(um: p, r).filter { Revier.mass[$0.art].y * $0.s > 8 }.prefix(14).flatMap { t -> [V3] in let h = Revier.mass[t.art].y * t.s, w = drehung(t) + 1.7; return [V3(sin(w), 0, cos(w)) * 0.9 + V3(0, h * 0.72, 0), V3(-sin(w), 0, -cos(w)) * 0.7 + V3(0, h * 0.60, 0)].map { t.p + $0 } }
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

    /// Rueckt nur noch Nahbaeume und Gras mit; alles andere steht fest im Speicher. Aufruf aus der Renderschleife
    func aktualisiere(_ p: V3, agl: Float, vor: V3 = V3(0, 0, 0)) {
        graeser(p, agl, vor)
        guard laenge(p - letzte) > 4 else { return }; letzte = p; linien.aktualisiere(p)
        let q = SIMD2(p.x, -p.z); func abstand(_ m: SIMD2<Float>) -> Float { let d = m - q; return (d * d).sum().squareRoot() }
        for (n, m, r) in fern { let aus = abstand(m) > r; if n.isHidden != aus { n.isHidden = aus } }
        // Nahbaeume: die naechsten voll modelliert, genau diese fehlen in der Fernansicht
        let sortiert = baeume(um: p, 52).map { t -> (Float, Baum) in let d = t.p - p; return ((d.x * d.x + d.z * d.z).squareRoot(), t) }.sorted { $0.0 < $1.0 }, nah = sortiert.prefix(min(nahZahl, nahKnoten.count))
        let grenze = sortiert.count > nah.count ? (nah.last!.0 + sortiert[nah.count].0) / 2 : 52
        for (w, k) in [(p.x, "nahX"), (p.z, "nahZ"), (grenze, "nahR")] { baumStoff.setValue(NSNumber(value: w), forKey: k) }
        for (k, n) in nahKnoten.enumerated() {
            if k < nah.count { let t = nah[k].1; if nahArt[k] != t.art { n.geometry = formen[t.art]; nahArt[k] = t.art }; n.simdPosition = t.p; n.simdScale = V3(repeating: t.s); n.simdEulerAngles = V3(0, drehung(t), 0); if n.isHidden { n.isHidden = false } } else if !n.isHidden { n.isHidden = true }
        }
    }

    // MARK: Gras
    /// Gras in drei Ringen. Alle Stuecke liegen von Anfang an im Speicher; beim Weiterfliegen wandern die hintersten nach vorn und werden im Hintergrund neu beschrieben
    static let ringe: [(zelle: Float, r: Int32, hoch: Float, zahl: Int)] = [(6, 5, 45, 760), (16, 5, 95, 950), (42, 4, 150, 1050)]
    private final class Stueck { let knoten = SCNNode(); var ecken: Ecken!, ort = SIMD2<Int32>(Int32.max, 0), neu: SIMD2<Int32>? = nil, geo: SCNGeometry!, lo = V3(0, 0, 0), hi = V3(0, 0, 0) }
    private var stuecke: [[Stueck]] = [], grasFertig: [(Int, Stueck)] = [], grasOffen = 0
    private let grasWerk: OperationQueue = { let q = OperationQueue(); q.maxConcurrentOperationCount = 2; q.qualityOfService = .userInitiated; return q }()
    private func grasAnlegen() {
        for (i, r) in Revier.ringe.enumerated() {
            let el = Ecken.vierecke(r.zahl), seite = Int(r.r) * 2 + 1
            stuecke.append((0..<(seite * seite)).map { _ in let s = Stueck(); s.ecken = Ecken(r.zahl * 4); s.geo = Ecken.koerper(s.ecken.quellen, [el], [grasStoffe[i]], V3(0, 0, 0), V3(1, 1, 1)); s.knoten.geometry = s.geo; s.knoten.castsShadow = false; s.knoten.isHidden = true; wurzel.addChildNode(s.knoten); return s })
        }
    }
    private func graeser(_ p: V3, _ agl: Float, _ vor: V3) {
        schloss.lock(); let neu = grasFertig; grasFertig.removeAll(); schloss.unlock()
        for (i, s) in neu { s.ort = s.neu!; s.neu = nil; grasOffen -= 1; s.geo.boundingBox = (min: SCNVector3(s.lo.x, s.lo.y, s.lo.z), max: SCNVector3(s.hi.x, s.hi.y, s.hi.z)); s.knoten.isHidden = agl > Revier.ringe[i].hoch + 20 }
        let q = SIMD2(p.x + vor.x, -(p.z + vor.z)); if neu.isEmpty, hypot(q.x - grasOrt.x, q.y - grasOrt.y) < 1.5, abs(agl - grasHoch) < 4 { return }; grasOrt = q; grasHoch = agl
        for (i, r) in Revier.ringe.enumerated() {
            let aus = agl > r.hoch + 20; if aus { for s in stuecke[i] where !s.knoten.isHidden { s.knoten.isHidden = true }; continue }
            let gx = Int32((q.x / r.zelle).rounded(.down)), gn = Int32((q.y / r.zelle).rounded(.down)), b = r.r * 2 + 1
            for (k, s) in stuecke[i].enumerated() {
                // Jede Zelle hat ihr festes Fach (Ringadresse), so wandert immer genau das hinterste Stueck nach vorn
                let fx = Int32(k) % b, fn = Int32(k) / b; func nah(_ m: Int32, _ f: Int32) -> Int32 { let u = m - r.r; var d = (f - u) % b; if d < 0 { d += b }; return u + d }
                let z = SIMD2(nah(gx, fx), nah(gn, fn)); if s.ort == z { if s.knoten.isHidden, s.neu == nil { s.knoten.isHidden = false }; continue }; if s.neu != nil { continue }
                s.neu = z; s.ort = SIMD2(Int32.max, 0); s.knoten.isHidden = true; grasOffen += 1
                grasWerk.addOperation { [weak self] in guard let t = self else { return }; t.saee(s, i, z); t.schloss.lock(); t.grasFertig.append((i, s)); t.schloss.unlock() }
            }
        }
    }
    /// Beim Start alles rund um den Vogel fertig bauen
    func graeserVorab(_ p: V3) { grasOrt = SIMD2(-9999, 0); graeser(p, 5, V3(0, 0, 0)); grasWerk.waitUntilAllOperationsAreFinished(); grasOrt = SIMD2(-9999, 0); graeser(p, 5, V3(0, 0, 0)) }
    private var grasOrt = SIMD2<Float>(-9999, 0), grasHoch: Float = 0
    private func saee(_ s: Stueck, _ ring: Int, _ z0: SIMD2<Int32>) {
        let kx = Int(z0.x), kn = Int(z0.y), nah = ring == 0, fern = ring == 2, g = Revier.ringe[ring].zelle, zahl = Revier.ringe[ring].zahl, saat = ring * 5000, e = s.ecken!, mittel = SIMD3<Float>(0.118, 0.150, 0.044); var k = 0, lo = V3(repeating: 1e9), hi = V3(repeating: -1e9)
        func halm(_ a: V3, _ b: V3, _ h: V3, _ u: [SIMD2<Float>], _ t: V3) { let q = [a, b, b + h, a + h], w = h.y; for v in 0..<4 { e.setze(k, q[v], V3(v < 2 ? 0 : w, 1, 0), u[v], t); k += 1 }; lo = pointwiseMin(lo, pointwiseMin(a, b)); hi = pointwiseMax(hi, pointwiseMax(a + h, b + h)) }
        let soll = Int(Float(zahl) * dichte)
        land4.withUnsafeBytes { (ld: UnsafeRawBufferPointer) in
            for i in 0..<soll where k + 8 <= zahl * 4 {
                let x = (Float(kx) + streu(kx * 977 + i, kn + saat)) * g, n = (Float(kn) + streu(kx + saat, kn * 977 + i)) * g, b = welt.boden(x, n), z = streu(i * 31 + saat, kx * 7 + kn)
                if x < 4 || n < 4 || x > Welt.breite - 8 || n > Welt.tiefe - 8 { continue }
                let lo4 = 8 + ((1999 - Int(n / 4)) * 2750 + Int(x / 4)) * 4, wuchs = Float(ld[lo4 + 3]) / 255; var art = 0, gr: Float = 0.75, busch = false
                let f = luft.farbe(x, n), gruen = f.y / max(0.002, (f.x + f.z) * 0.5), hoch = sin(x * 0.045) + cos(n * 0.061 + x * 0.02)
                switch b {
                case .wiese, .obst: art = hoch > 0.75 ? 1 : 0; gr = art == 1 ? 1.15 : 0.85; if z > 0.985 { art = 2 }
                case .sonst: art = z < 0.55 ? 1 : 2; gr = 1.05
                case .gebuesch: art = z < 0.3 ? 1 : 2; gr = 1.35
                case .acker: if gruen > 1.26 { art = 3; gr = 1.20 } else if z < 0.30 { art = z < 0.2 ? 0 : 2; gr = 0.6; busch = true } else { continue }
                case .siedlung: if z > 0.6 || gruen < 1.12 { continue }; gr = 0.42
                case .wald: if z > 0.13 { continue }; art = 2; gr = 0.9
                case .kahl: if z > 0.05 { continue }; art = 2; gr = 0.5; busch = true
                default: continue
                }
                let beweidet = b != .wald && b != .acker && wuchs < 0.40, hoehe: Float = beweidet ? (z > 0.93 ? 0.55 : 0.26) : b == .wiese || b == .obst ? 0.72 : 1; gr *= 0.75 + 0.5 * streu(i, kx + kn); if !nah { gr *= fern ? 1.55 : 1.25 }
                let w = streu(i * 7, kx + saat) * 6.283, o = V3(x, welt.hoehe(x, n) - 0.015, -n), d = V3(cos(w), 0, sin(w)) * (0.5 * gr), kipp = V3(-sin(w), 0, cos(w)) * (0.10 * gr * (z - 0.5)), h = V3(0, 0.5 * gr * hoehe, 0)
                let fb = f * V3(1.10, 1.04, 0.80), fh = fb.x * 0.3 + fb.y * 0.6 + fb.z * 0.1; var t = fb * (1.16 / (1 + 0.85 * fh)) / mittel; t = t.clamped(lowerBound: SIMD3(repeating: 0.40), upperBound: SIMD3(repeating: 2.6)); let grau = (t.x + t.y + t.z) / 3; t = (t * 0.72 + SIMD3(repeating: grau) * 0.28) * (b == .wald ? 0.9 : 1.34) * (0.85 + 0.3 * streu(i, kn * 3))
                let sp = Float(art % 2) * 0.5, r = Float(art / 2) * 0.5, u0 = sp + 0.002, u1 = sp + 0.498, um = z > 0.5
                if !busch, art != 3 {                                  // Wiese: viele schmale Bueschel statt langer Streifen, sonst sieht man von oben Kanten
                    let br: Float = nah ? 0.16 : fern ? 0.44 : 0.24, a0 = sp + 0.004 + (0.49 - br) * streu(i * 3, kn + saat), a1 = a0 + br, q = d * (br * 2)
                    halm(o - q, o + q, h + kipp, [SIMD2(um ? a1 : a0, r + 0.497), SIMD2(um ? a0 : a1, r + 0.497), SIMD2(um ? a0 : a1, r + 0.003), SIMD2(um ? a1 : a0, r + 0.003)], t)
                } else if busch {                                      // einzelne Kraeuter auf offenem Boden: schmaler Ausschnitt, gekreuzt
                    let a0 = sp + 0.01 + 0.38 * streu(i * 3, kn), a1 = a0 + 0.10
                    for q in 0..<2 { let v = (q == 0 ? d : V3(-d.z, 0, d.x)) * 0.20; halm(o - v, o + v, h, [SIMD2(a0, r + 0.497), SIMD2(a1, r + 0.497), SIMD2(a1, r + 0.003), SIMD2(a0, r + 0.003)], t) }
                } else { halm(o - d, o + d, h + kipp, [SIMD2(um ? u1 : u0, r + 0.497), SIMD2(um ? u0 : u1, r + 0.497), SIMD2(um ? u0 : u1, r + 0.003), SIMD2(um ? u1 : u0, r + 0.003)], t) }
            }
        }
        if k == 0 { lo = V3(0, -900, 0); hi = V3(1, -899, 1) }; while k < zahl * 4 { e.setze(k, V3(lo.x, -900, lo.z), V3(0, 1, 0), SIMD2(0, 0), V3(0, 0, 0)); k += 1 }; s.lo = lo - V3(0.3, 0.2, 0.3); s.hi = hi + V3(0.3, 0.2, 0.3)
    }
}

extension Revier {
    /// Himmelsfarben fuer die Spiegelung im Wasser
    func himmel(_ oben: V3, _ rand: V3, _ sonne: V3) { for (k, v) in [("hOben", oben), ("hRand", rand), ("hSonne", sonne)] { bodenStoff.setValue(NSValue(scnVector3: SCNVector3(v.x, v.y, v.z)), forKey: k) } }
    /// Abends gehen Fenster und Laternen an
    func nacht(_ n: Float, stunde h: Float) { hausStoff.setValue(NSNumber(value: n), forKey: "nacht"); hausStoff.setValue(NSNumber(value: h > 12 ? weich(22.5, 24, h) : weich(5.8, 4.6, h)), forKey: "spaet"); linien.nacht(n) }
}
