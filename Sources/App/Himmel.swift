import SceneKit
import UIKit

/// Himmel mit wandernder Sonne, Mond, Sternen und beleuchteten Wolken; stellt dazu Licht, Nebel und Belichtung ein
final class Himmel {
    let kuppel = SCNNode(), licht = SCNNode(), umgebung = SCNNode()
    private let stoff = SCNMaterial(); private weak var szene: SCNScene?; private var letzte: Float = -99
    private(set) var nacht: Float = 0, oben = V3(0.1, 0.2, 0.5), rand = V3(0.5, 0.6, 0.8), sonne = V3(0, 1, 0), stand = 0

    init(_ s: SCNScene) {
        szene = s
        stoff.lightingModel = .constant; stoff.isDoubleSided = true; stoff.writesToDepthBuffer = false; stoff.readsFromDepthBuffer = false; stoff.diffuse.contents = UIColor.white
        let p = SCNMaterialProperty(contents: Lader.bild("wolken")); p.wrapS = .repeat; p.wrapT = .clamp; p.minificationFilter = .linear; p.mipFilter = .linear; stoff.setValue(p, forKey: "tWolken")
        for k in ["sonne", "mond", "zenit", "rand", "glut", "wolke", "schatten"] { stoff.setValue(NSValue(scnVector3: SCNVector3(0, 1, 0)), forKey: k) }; for k in ["tagwert", "drift"] { stoff.setValue(NSNumber(value: Float(0)), forKey: k) }
        stoff.shaderModifiers = [.surface: """
        #pragma arguments
        texture2d<float> tWolken;
        float3 sonne;
        float3 mond;
        float3 zenit;
        float3 rand;
        float3 glut;
        float3 wolke;
        float3 schatten;
        float tagwert;
        float drift;

        """ + Revier.rauschen + """
        #pragma body
        constexpr sampler kw(filter::linear, mip_filter::linear, s_address::repeat, t_address::clamp_to_edge);
        float3 d = normalize((scn_frame.inverseViewTransform * float4(normalize(_surface.position), 0.0)).xyz);
        float hoch = max(d.y, 0.0), cs = dot(d, sonne), nacht = 1.0 - tagwert;
        float3 c = mix(rand, zenit, pow(hoch, 0.48));
        float flach = exp(-hoch * 5.5), hin = max(cs, 0.0);
        c += glut * (flach * pow(0.5 + 0.5 * cs, 3.0) * 0.9 + pow(hin, 24.0) * 0.55 + pow(hin, 260.0) * 1.3);
        // Sterne: funkeln nur nachts, am Horizont schwaecher
        if (nacht > 0.02) {
            float2 sp = float2(atan2(d.x, -d.z) * 110.0 * max(0.15, sqrt(1.0 - d.y * d.y)), d.y * 125.0); float2 sz = floor(sp), sf = fract(sp) - 0.5; float h = gv_hash(sz + 7.0);
            float2 o = float2(gv_hash(sz + 31.0), gv_hash(sz + 57.0)) - 0.5; float r = length(sf - o * 0.7);
            c += float3(0.85, 0.92, 1.1) * step(0.90, h) * (0.15 + 3.0 * pow(gv_hash(sz + 91.0), 9.0)) * smoothstep(0.13, 0.02, r) * nacht * smoothstep(0.02, 0.25, d.y) * 0.42;
        }
        // Mond mit dunklen Meeren
        float cm = dot(d, mond);
        if (cm > 0.99 && mond.y > -0.05) {
            float3 mx = normalize(cross(float3(0.0, 1.0, 0.0), mond)), my = cross(mond, mx); float2 q = float2(dot(d, mx), dot(d, my)) / 0.0092; float r2 = dot(q, q);
            float meer = gv_noise(q * 1.7 + 4.0) * 0.6 + gv_noise(q * 3.9 + 9.0) * 0.4; float3 mc = float3(1.0, 0.96, 0.88) * (0.72 + 0.5 * smoothstep(0.35, 0.65, meer)) * smoothstep(-1.3, -0.3, q.x + 0.55 * sqrt(max(0.0, 1.0 - q.y * q.y)));
            c = mix(c, c + mc * mix(0.85, 0.30, tagwert), smoothstep(1.05, 0.92, r2));
        }
        c += float3(0.55, 0.62, 0.80) * pow(max(cm, 0.0), 220.0) * 0.10 * nacht * step(0.0, mond.y);
        // Wolken: Lichtkante zur Sonne, Unterseite im Schatten
        float2 uv = float2(atan2(d.x, -d.z) / 6.28318 + 0.5 + drift, 1.0 - asin(clamp(d.y, 0.0, 1.0)) / 1.5708);
        float2 w = pow(tWolken.sample(kw, uv, level(0.0)).rg, float2(0.4545));
        float3 wc = mix(schatten, wolke, smoothstep(0.15, 0.95, w.y)) + glut * pow(hin, 5.0) * 0.55 * (1.0 - 0.5 * w.x);
        float3 wm = float3(0.10, 0.12, 0.17) * (0.35 + w.y) * (0.25 + pow(max(cm, 0.0), 6.0)) * step(0.0, mond.y) * nacht;
        c = mix(c, wc + wm, w.x * 0.92);
        // Sonnenscheibe, von Wolken gedaempft
        c += float3(1.0, 0.88, 0.70) * smoothstep(0.99986, 0.99992, cs) * 9.0 * (1.0 - w.x * 0.9) * step(-0.02, sonne.y);
        _surface.diffuse = float4(c, 1.0);
        """]
        let g = SCNSphere(radius: 320); g.segmentCount = 40; g.materials = [stoff]; kuppel.geometry = g; kuppel.renderingOrder = -1000; kuppel.castsShadow = false; s.rootNode.addChildNode(kuppel)
        let l = SCNLight(); l.type = .directional; l.castsShadow = true; l.shadowMode = .deferred; l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowCascadeCount = 3; l.maximumShadowDistance = 220; l.shadowSampleCount = 8; l.shadowRadius = 2; l.shadowColor = UIColor(white: 0, alpha: 0.55); l.shadowBias = 2; l.automaticallyAdjustsShadowProjection = true
        licht.light = l; s.rootNode.addChildNode(licht)
        umgebung.light = SCNLight(); umgebung.light!.type = .ambient; s.rootNode.addChildNode(umgebung)
        s.lightingEnvironment.contents = Lader.bild("himmel_tag"); s.fogStartDistance = 420; s.fogEndDistance = 10500; s.fogDensityExponent = 1.1; s.background.contents = UIColor.black
    }
    private static func m(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
    private static func farbe(_ c: V3) -> UIColor { func s(_ x: Float) -> CGFloat { CGFloat(pow(klemme(x, 0, 1), 1 / 2.2)) }; return UIColor(red: s(c.x), green: s(c.y), blue: s(c.z), alpha: 1) }

    /// Licht nach Tageszeit. `eule`: Nachtsehen hellt das Bild auf und nimmt Farbe
    func stelle(_ t: Tageslauf, kamera: SCNNode, eule: Bool, zeit: Float) {
        kuppel.simdPosition = kamera.simdPosition
        let wert = t.stunde + Float(t.tage) * 24; if abs(wert - letzte) < 0.0015 { return }; letzte = wert
        let so = t.sonne, mo = t.mond, s = so.y, tagw = weich(-0.16, 0.10, s), hell = weich(-0.02, 0.35, s), rot = weich(-0.20, 0.0, s) * (1 - weich(0.05, 0.42, s)); nacht = 1 - weich(-0.14, 0.03, s)
        let m = Himmel.m
        let zenit = m(m(V3(0.0025, 0.0040, 0.010), V3(0.035, 0.070, 0.19), tagw), V3(0.085, 0.215, 0.52), hell)
        let rand = m(m(V3(0.008, 0.012, 0.024), V3(0.30, 0.27, 0.31), tagw), V3(0.52, 0.66, 0.82), hell)
        let glut = V3(1.35, 0.50, 0.16) * (rot * 1.1) + V3(0.42, 0.38, 0.30) * (hell * 0.55)
        let wolke = m(m(V3(0.010, 0.012, 0.018), V3(0.72, 0.42, 0.34), weich(-0.14, 0.05, s)), V3(1.05, 1.03, 1.0), hell), schatten = m(m(V3(0.004, 0.005, 0.009), V3(0.16, 0.14, 0.20), tagw), V3(0.44, 0.48, 0.55), hell)
        self.oben = zenit; self.rand = rand * 0.9 + glut * 0.15; sonne = so; stand += 1
        func setze(_ k: String, _ v: V3) { stoff.setValue(NSValue(scnVector3: SCNVector3(v.x, v.y, v.z)), forKey: k) }
        setze("sonne", so); setze("mond", mo); setze("zenit", zenit); setze("rand", rand); setze("glut", glut); setze("wolke", wolke); setze("schatten", schatten)
        stoff.setValue(NSNumber(value: tagw), forKey: "tagwert"); stoff.setValue(NSNumber(value: wert * 0.006), forKey: "drift")
        // Gerichtetes Licht: Sonne, nach der Daemmerung der Mond
        let l = licht.light!, sonnig = s > -0.045, richt = sonnig ? V3(so.x, max(so.y, 0.06), so.z) : V3(mo.x, max(mo.y, 0.12), mo.z)
        licht.simdPosition = norm(richt) * 100; licht.simdLook(at: [0, 0, 0], up: [0, 1, 0], localFront: [0, 0, -1])
        if sonnig { l.intensity = CGFloat(1380 * weich(-0.045, 0.26, s)); l.color = Himmel.farbe(m(V3(1.0, 0.42, 0.16), V3(1.0, 0.92, 0.80), weich(0.0, 0.34, s))) } else { l.intensity = CGFloat((eule ? 150 : 105) * weich(-0.02, 0.25, mo.y) * weich(-0.045, -0.16, s)); l.color = Himmel.farbe(V3(0.42, 0.55, 0.92)) }
        let u = umgebung.light!; u.intensity = CGFloat(misch(misch(eule ? 42 : 26, 330, tagw), 560, hell)); u.color = Himmel.farbe(m(m(V3(0.30, 0.42, 0.78), V3(0.46, 0.46, 0.62), tagw), V3(0.51, 0.54, 0.59), hell))
        if let z = szene { z.lightingEnvironment.intensity = CGFloat(misch(misch(0.04, 0.30, tagw), 1.2, hell)); z.fogColor = Himmel.farbe(rand * 0.96 + glut * (0.10 + 0.22 * rot)); z.fogEndDistance = CGFloat(misch(7500, 10500, hell)) }
        if let c = kamera.camera { c.exposureOffset = CGFloat(0.15 + nacht * (eule ? 2.45 : 1.45) + rot * 0.45); c.saturation = CGFloat(misch(1.06, eule ? 0.62 : 0.50, nacht)); c.bloomIntensity = CGFloat(0.12 + nacht * 0.25) }
    }
}
