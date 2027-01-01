import SceneKit
import SwiftUI

struct Marke: Identifiable { let id: Int; let x: CGFloat, y: CGFloat, groesse: CGFloat, art: Int }

/// Verbindet Spielkern, SceneKit und Anzeige
final class Szene: NSObject, ObservableObject, SCNSceneRendererDelegate {
    @Published var bereit = false
    @Published var fortschritt: Float = 0
    @Published var ladeText = "Revier wird geladen"
    @Published var tempo = 0
    @Published var hoehe = 0
    @Published var steigen: Float = 0
    @Published var puste: Float = 1
    @Published var energie: Float = 1
    @Published var meldung = ""
    @Published var lage = Lage.flug
    @Published var traegt = false
    @Published var marken: [Marke] = []
    @Published var ziele: [Ziel] = []
    @Published var kurs: Float = 0
    @Published var abend = false
    @Published var balz: Float = 0
    @Published var ort = SIMD2<Float>(0, 0)
    @Published var ruettelt = false
    @Published var partnerOrt = SIMD2<Float>(0, 0)
    @Published var horstOrt: SIMD2<Float>? = nil
    let szene = SCNScene(), kamera = SCNNode()
    var spiel: Spiel!, revier: Revier!, steuer = Steuer(), pause = false
    private var vogel: Vogel!, partner: Vogel!, maeuse: [SCNNode] = [], sonne = SCNNode(), letzteZeit: TimeInterval = 0, zeit: Float = 0, anzeigeZeit: TimeInterval = 0
    private var kamPos = V3(0, 0, 0), kamBlick = V3(0, 0, 0), kamFov: Float = 60, rueckweg = false
    let ton = Ton()
    weak var sicht: SCNView?
    let demo: Int? = { let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-demo"), i + 1 < a.count { return Int(a[i + 1]) }; return nil }()

    override init() {
        super.init()
        let c = SCNCamera(); c.zNear = 0.12; c.zFar = 14000; c.fieldOfView = 60; c.wantsHDR = true; c.exposureOffset = 0.15; c.bloomIntensity = 0.12; c.bloomThreshold = 0.95; c.contrast = 0.06; c.saturation = 1.06; c.motionBlurIntensity = 0
        kamera.camera = c; szene.rootNode.addChildNode(kamera)
        let l = SCNLight(); l.type = .directional; l.castsShadow = true; l.shadowMode = .deferred; l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowCascadeCount = 3; l.maximumShadowDistance = 220; l.shadowSampleCount = 8; l.shadowRadius = 2; l.shadowColor = UIColor(white: 0, alpha: 0.55); l.shadowBias = 2
        sonne.light = l; szene.rootNode.addChildNode(sonne)
        let um = SCNNode(); um.light = SCNLight(); um.light!.type = .ambient; um.light!.color = UIColor(red: 0.74, green: 0.76, blue: 0.79, alpha: 1); um.light!.intensity = 560; um.name = "umgebung"; szene.rootNode.addChildNode(um)
        licht(abend: false)
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let w = Welt(hoehe: Lader.roh("hoehe"), land: Lader.roh("land")), r = Revier(welt: w)
            r.baue { p, t in DispatchQueue.main.async { self.fortschritt = p * 0.9; self.ladeText = t } }
            let v = Vogel(), p = Vogel(), s = Spiel(welt: w); s.baumwipfel = { [weak r] a, b in r?.wipfel(a, b) }
            var l = Leser(Lader.roh("maus")); let np = l.u32(), ni = l.u32(), a = l.feld(Float.self, np * 3), n = l.feld(Float.self, np * 3), u = l.feld(Float.self, np * 2), fe = l.feld(Float.self, np * 3), i = l.feld(UInt32.self, ni); var m = Netz()
            for k in 0..<np { m.p.append([a[k * 3], a[k * 3 + 2], -a[k * 3 + 1]]); m.n.append([n[k * 3], n[k * 3 + 2], -n[k * 3 + 1]]); m.uv.append([u[k * 2], 1 - u[k * 2 + 1]]); m.f.append([fe[k * 3], fe[k * 3 + 1], fe[k * 3 + 2], 1]) }; m.i = i
            let mm = SCNMaterial(); mm.lightingModel = .physicallyBased; mm.diffuse.contents = Lader.bild("maus"); mm.roughness.contents = NSNumber(value: 0.75); mm.metalness.contents = NSNumber(value: 0); let mg = m.geometrie(mm)
            DispatchQueue.main.async { [self] in
                revier = r; spiel = s; vogel = v; partner = p; szene.rootNode.addChildNode(r.wurzel); szene.rootNode.addChildNode(v.knoten); szene.rootNode.addChildNode(p.knoten)
                for _ in s.maeuse { let k = SCNNode(geometry: mg); k.isHidden = true; szene.rootNode.addChildNode(k); maeuse.append(k) }
                stelleDemo(); let f = s.flug; kamPos = f.pos - f.richtung * 2.7 + [0, 0.8, 0]; kamBlick = f.pos; r.aktualisiere(f.pos, agl: s.hoeheUeberGrund); ziele = s.ziele; pause = demo == nil; bereit = true; ton.start()
            }
        }
    }
    func licht(abend: Bool) {
        self.abend = abend; let b = Lader.bild(abend ? "himmel_abend" : "himmel_tag"); szene.background.contents = b; szene.lightingEnvironment.contents = b; szene.lightingEnvironment.intensity = abend ? 0.9 : 1.25
        // Sonnenrichtung aus dem Himmelsbild (u, v)
        let u: Float = abend ? 0.600 : 0.595, v: Float = abend ? 0.394 : 0.234, el = (0.5 - v) * .pi, az = (u - 0.5) * 2 * .pi, d = V3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
        sonne.simdPosition = d * 100; sonne.simdLook(at: [0, 0, 0]); sonne.light!.intensity = abend ? 900 : 1350; sonne.light!.color = abend ? UIColor(red: 1, green: 0.78, blue: 0.55, alpha: 1) : UIColor(red: 1, green: 0.95, blue: 0.86, alpha: 1)
        szene.fogStartDistance = 500; szene.fogEndDistance = abend ? 9000 : 11000; szene.fogDensityExponent = 1.1; szene.fogColor = abend ? UIColor(red: 0.80, green: 0.70, blue: 0.62, alpha: 1) : UIColor(red: 0.70, green: 0.77, blue: 0.86, alpha: 1)
        spiel?.tag = abend ? 0.35 : 1
    }
    private func stelleDemo() {
        guard let d = demo else { return }
        let w = spiel.welt
        switch d {
        case 1: spiel.flug.schlagKraft = 1; steuer.schlag = true
        case 2: let m = spiel.maeuse[0]; spiel.flug.pos = V3(m.x - 5, w.hoehe(m.x, m.n) + 5, -(m.n - 6)); spiel.flug.kurs = atan2(5, 6); spiel.flug.gamma = -0.5; steuer.stoss = true; steuer.y = 0.1
        case 3: spiel.flug.pos = V3(5230, w.hoehe(5230, 2850) + 22, -2850); spiel.flug.kurs = -1.4
        case 5: let p = V3(5230, w.hoehe(5230, 2850) + 20, -2850); if let b = revier.wipfel(p, 60) { spiel.flug.pos = b + V3(-0.047, 0.177, 0.037); spiel.flug.lage = .ansitz; spiel.flug.v = 0; spiel.flug.kurs = 0.9 }
        case 4: licht(abend: true); spiel.flug.pos.y += 60
        case 6, 7: spiel.flug.schlagKraft = 1; spiel.flug.schlagWeite = 0.95; spiel.flug.schlagPhase = d == 6 ? 0.98 : 0.66; spiel.flug.pos.y += 20
        case 8: let m = spiel.maeuse[0]; spiel.flug.pos = V3(m.x - 8, w.hoehe(m.x - 8, m.n - 9) + 2.2, -(m.n - 9)); spiel.flug.kurs = atan2(8, 9); spiel.flug.v = 12
        case 9: spiel.flug.pos = V3(5390, w.hoehe(5390, 3990) + 13, -3990); spiel.flug.kurs = 1.1
        case 12: let m = spiel.maeuse[0]; spiel.flug.pos = V3(m.x - 1.2, w.hoehe(m.x, m.n) + 1.0, -(m.n - 1.2)); spiel.flug.kurs = 0.78; maeuse.first?.isHidden = false
        case 11: spiel.flug.pos.y -= 45; steuer.schlag = true; steuer.x = 0.25; steuer.y = -0.05
        case 10: spiel.flug.pos = V3(5300, w.hoehe(5300, 3640) + 1.9, -3640); spiel.flug.kurs = 0.5; spiel.flug.v = 11
        default: break
        }
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime t: TimeInterval) {
        guard let s = spiel, bereit else { letzteZeit = t; return }
        let dt = pause ? 0 : Float(min(0.05, max(0, t - letzteZeit))); letzteZeit = t
        zeit += dt; s.steuer = steuer; if dt > 0, demo == nil { regle(dt) }
        if demo == 11 { bilder += 1; if t - bildZeit > 5 { print("BILDRATE \(Double(bilder) / max(0.1, t - bildZeit)) Ort \(s.flug.pos) v \(s.flug.v) Hoehe \(s.hoeheUeberGrund)"); bilder = 0; bildZeit = t } }
        let halt = demo != nil && demo != 11 && zeit > (demo == 2 ? 0.55 : demo == 6 || demo == 7 ? 0.02 : 1.2)
        if !halt && dt > 0 { let n = max(1, Int((dt / 0.0125).rounded(.up))); for _ in 0..<n { s.schritt(dt / Float(n)) } }
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        vogel.haltung(s.flug, zeit: zeit); partner.haltung(s.partner, zeit: zeit + 3)
        for (i, m) in s.maeuse.enumerated() {
            let k = maeuse[i], d = laenge(V3(m.x, m.y, -m.n) - s.flug.pos)
            k.isHidden = !(m.aktiv && m.tun != .imBau && d < 170)
            if m.tun == .gefangen { k.simdPosition = s.fang + V3(0, -0.03, 0); k.simdEulerAngles = [0.3, -s.flug.kurs + 1.2, 0] } else { let huepf = m.tempo > 0 ? abs(sin(zeit * 17 + Float(i))) * 0.012 : 0; k.simdPosition = [m.x, m.y + 0.004 + huepf, -m.n]; k.simdEulerAngles = [0, -m.blick, 0] }
        }
        kameraFuehren(dt, s); SCNTransaction.commit()
        revier.aktualisiere(s.flug.pos, agl: s.hoeheUeberGrund); ton.mische(s.flug)
        if t - anzeigeZeit > 0.066 { anzeigeZeit = t; zeige(s, renderer) }
    }
    private var bilder = 0, bildZeit: TimeInterval = 0
    private var mittelDt: Float = 1 / 60, ruhe: Float = 6, stufe = 0
    /// Senkt schrittweise Aufloesung, Gras und Nahbaeume, falls das Geraet nicht mitkommt
    private func regle(_ dt: Float) {
        mittelDt += (dt - mittelDt) * 0.03; ruhe -= dt
        guard ruhe < 0, mittelDt > 1 / 34, stufe < 3 else { return }
        stufe += 1; ruhe = 4; mittelDt = 1 / 60; revier.dichte = [1, 0.7, 0.45, 0.3][stufe]; revier.nahZahl = [56, 40, 26, 16][stufe]; let st = stufe
        DispatchQueue.main.async { [self] in
            if let v = sicht { v.contentScaleFactor = min(v.contentScaleFactor, [3, 1.7, 1.4, 1.1][st]) }
            sonne.light?.maximumShadowDistance = [220, 160, 110, 70][st]; if st >= 2 { sonne.light?.shadowSampleCount = 4; sicht?.antialiasingMode = .none }
        }
    }
    private func kameraFuehren(_ dt: Float, _ s: Spiel) {
        let f = s.flug, w = s.welt; let vor = V3(sin(f.kurs), 0, -cos(f.kurs)), k = 1 - exp(-dt * 6)
        var ziel: V3, blick: V3, fov: Float
        switch f.lage {
        case .flug:
            let r = f.richtung; let ab = misch(2.55, 2.15, f.angelegt)
            ziel = f.pos - norm(vor * 0.75 + r * 0.45) * ab + V3(0, misch(0.80, 0.66, f.angelegt), 0); blick = f.pos + r * 5 + V3(0, 0.15, 0); fov = 60 + f.angelegt * 14
            if f.ruetteln > 0.05 { let q = weich(0.2, 0.9, f.ruetteln); ziel = ziel * (1 - q) + (f.pos - vor * 1.8 + V3(0, 1.15, 0)) * q; blick = blick * (1 - q) + (f.pos + vor * 16 - V3(0, max(6, s.hoeheUeberGrund * 0.62), 0)) * q; fov = misch(fov, 40, q) }
        default: ziel = f.pos - vor * 1.35 + V3(cos(f.kurs), 0, sin(f.kurs)) * 0.75 + V3(0, 0.36, 0); blick = f.pos + vor * 3 + V3(0, 0.05, 0); fov = 56
        }
        kamPos += (f.pos - letztePos) * (f.lage == .flug ? 1 : 0); letztePos = f.pos
        kamPos += (ziel - kamPos) * k; kamBlick += (blick - kamBlick) * (1 - exp(-dt * 10)); kamFov += (fov - kamFov) * k
        kamPos.y = max(kamPos.y, w.hoehe(kamPos.x, -kamPos.z) + 0.22)
        if demo == 2 { let q = f.pos + V3(cos(f.kurs), 0.05, sin(f.kurs)) * 2.1; kamPos = [q.x, max(q.y, w.hoehe(q.x, -q.z) + 0.3), q.z]; kamBlick = f.pos }
        if demo == 6 || demo == 7 || demo == 5 { let q = f.pos + V3(cos(f.kurs), 0.10, sin(f.kurs)) * (demo == 6 ? 1.0 : 1.5) + vor * (demo == 6 ? -2.0 : 1.3); kamPos = q; kamBlick = f.pos }
        if demo == 12 { let m = s.maeuse[0], q = V3(m.x + cos(m.blick) * 0.24, 0, -m.n + sin(m.blick) * 0.24); kamPos = [q.x, w.hoehe(q.x, -q.z) + 0.10, q.z]; kamBlick = V3(m.x, m.y + 0.01, -m.n); kamFov = 50 }
        kamera.simdPosition = kamPos; kamera.simdLook(at: kamBlick, up: norm(V3(0, 1, 0) + V3(cos(f.kurs), 0, sin(f.kurs)) * f.quer * 0.22), localFront: [0, 0, -1]); kamera.camera!.fieldOfView = CGFloat(kamFov)
    }
    private var letztePos = V3(0, 0, 0)
    private func zeige(_ s: Spiel, _ r: SCNSceneRenderer) {
        let f = s.flug; var ma: [Marke] = []; let b = r.currentViewport
        // Bewegungssehen: nur Maeuse, die sich ruehren, fallen dem Vogel auf
        if s.getragen == nil && (f.ruetteln > 0.4 || f.angelegt > 0.4 || f.lage == .ansitz || s.hoeheUeberGrund < 40) {
            for m in s.maeuse where m.aktiv && m.tun != .imBau && m.tun != .gefangen {
                let p = V3(m.x, m.y + 0.05, -m.n), d = laenge(p - f.pos); if d > 130 || (m.tempo == 0 && d > 45) { continue }
                let q = r.projectPoint(SCNVector3(p.x, p.y, p.z)); if q.z > 0, q.z < 1, q.x > 0, q.y > 0, CGFloat(q.x) < b.width, CGFloat(q.y) < b.height { ma.append(Marke(id: m.id, x: CGFloat(q.x), y: CGFloat(q.y), groesse: CGFloat(klemme(900 / d, 14, 60)), art: m.tun == .flieht ? 1 : 0)) }
            }
        }
        let z = s.ziele, me = s.meldungZeit > 0 ? s.meldung : ""
        DispatchQueue.main.async { [self] in
            tempo = Int(f.v * 3.6); hoehe = Int(s.hoeheUeberGrund); steigen = f.steigen; puste = s.puste; energie = s.energie; meldung = me; if lage != f.lage { lage = f.lage }; traegt = s.getragen != nil; marken = ma; ziele = z; kurs = f.kurs; balz = s.gepaart ? 0 : s.balz; ort = [f.pos.x, -f.pos.z]; partnerOrt = [s.partner.pos.x, -s.partner.pos.z]; horstOrt = s.horst.map { [$0.x, -$0.z] }; ruettelt = f.ruetteln > 0.3
        }
    }
}
