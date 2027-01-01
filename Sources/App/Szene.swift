import SceneKit
import SwiftUI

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
    @Published var ziele: [Ziel] = []
    @Published var kurs: Float = 0
    @Published var balz: Float = 0
    @Published var ort = SIMD2<Float>(0, 0)
    @Published var ruettelt = false
    @Published var partnerOrt: SIMD2<Float>? = nil
    @Published var horstOrt: SIMD2<Float>? = nil
    @Published var artId = "raufuss"
    @Published var uhr = ""
    @Published var tageszeit = ""
    @Published var licht: Float = 1
    @Published var deckung: Float = 0
    @Published var hassen: Float = 0
    @Published var gehasst = false
    @Published var raffung: Float = 1
    @Published var fokusText: String? = nil
    @Published var beuteDa = false
    @Published var stoesst = false
    @Published var bildrate = 0
    let szene = SCNScene(), kamera = SCNNode()
    var spiel: Spiel!, revier: Revier!, steuer = Steuer(), pause = false
    private var vogel: Vogel!, partner: Vogel!, himmel: Himmel!, tiere: Tierdarsteller!, weiden: [Weide] = [], marken: [SCNNode] = [], markenAlpha: [Int: Float] = [:], letzteZeit: TimeInterval = 0, zeit: Float = 0, anzeigeZeit: TimeInterval = 0
    private var kamPos = V3(0, 0, 0), kamBlick = V3(0, 0, 0), kamFov: Float = 60, letztePos = V3(0, 0, 0)
    private var tipp: CGPoint? = nil, schau = SIMD2<Float>(0, 0)
    let ton = Ton()
    weak var sicht: SCNView?
    let demo: Int? = { let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-demo"), i + 1 < a.count { return Int(a[i + 1]) }; return nil }()
    /// 60 oder 120 Bilder je Sekunde, bleibt gespeichert
    @Published var bilderZiel: Int = UserDefaults.standard.integer(forKey: "bilder") == 120 ? 120 : 60 { didSet { UserDefaults.standard.set(bilderZiel, forKey: "bilder"); sicht?.preferredFramesPerSecond = bilderZiel; stufe = 0; ruhe = 4; stufeSetzen(0) } }
    static let arten: [Art] = [.raufuss, .uhu]

    override init() {
        super.init()
        let c = SCNCamera(); c.zNear = 0.12; c.zFar = 14000; c.fieldOfView = 60; c.wantsHDR = true; c.wantsExposureAdaptation = false; c.exposureOffset = 0.15; c.bloomIntensity = 0.12; c.bloomThreshold = 0.95; c.contrast = 0.06; c.saturation = 1.06; c.motionBlurIntensity = 0
        kamera.camera = c; szene.rootNode.addChildNode(kamera); himmel = Himmel(szene)
        for i in 0..<16 {
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = Szene.markenBild(i == 0); m.writesToDepthBuffer = false; m.readsFromDepthBuffer = false; m.blendMode = .alpha; m.isDoubleSided = true
            let p = SCNPlane(width: 1, height: 1); p.materials = [m]; let n = SCNNode(geometry: p); n.constraints = [SCNBillboardConstraint()]; n.renderingOrder = 2000; n.isHidden = true; n.castsShadow = false; szene.rootNode.addChildNode(n); marken.append(n)
        }
        let wahl = Szene.arten.first { $0.id == (demo.map { [5, 6, 7, 17, 24].contains($0) ? "uhu" : "raufuss" } ?? UserDefaults.standard.string(forKey: "art") ?? "raufuss") } ?? .raufuss
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let w = Welt(hoehe: Lader.roh("hoehe"), land: Lader.roh("land")), wd = Weide.lies(Lader.roh("zaun")), r = Revier(welt: w, weiden: wd); weiden = wd
            r.baue { p, t in DispatchQueue.main.async { self.fortschritt = p * 0.8; self.ladeText = t } }
            DispatchQueue.main.async { self.ladeText = "Tiere kommen ins Revier" }
            var l = Leser(Lader.roh("maus")); let np = l.u32(), ni = l.u32(), a = l.feld(Float.self, np * 3), n = l.feld(Float.self, np * 3), u = l.feld(Float.self, np * 2), fe = l.feld(Float.self, np * 3), i = l.feld(UInt32.self, ni); var m = Netz()
            for k in 0..<np { m.p.append([a[k * 3], a[k * 3 + 2], -a[k * 3 + 1]]); m.n.append([n[k * 3], n[k * 3 + 2], -n[k * 3 + 1]]); m.uv.append([u[k * 2], 1 - u[k * 2 + 1]]); m.f.append([fe[k * 3], fe[k * 3 + 1], fe[k * 3 + 2], 1]) }; m.i = i
            let mm = SCNMaterial(); mm.lightingModel = .physicallyBased; mm.diffuse.contents = Lader.bild("maus"); mm.roughness.contents = NSNumber(value: 0.75); mm.metalness.contents = NSNumber(value: 0); let mg = m.geometrie(mm), wurzel = SCNNode(), td = Tierdarsteller(wurzel, maus: mg)
            DispatchQueue.main.async { self.fortschritt = 0.93; self.ladeText = "Gras wächst" }
            let s = neuesSpiel(w, r, wahl), v = Vogel(VogelBau.fuer(wahl)), p = Vogel(VogelBau.fuer(wahl))
            r.graeserVorab(s.flug.pos)
            DispatchQueue.main.async { [self] in
                revier = r; tiere = td; szene.rootNode.addChildNode(r.wurzel); szene.rootNode.addChildNode(wurzel); einsetzen(s, v, p); stelleDemo(); kameraSetzen(); r.aktualisiere(s.flug.pos, agl: s.hoeheUeberGrund); pause = demo == nil; bereit = true; ton.start()
            }
        }
    }
    private func neuesSpiel(_ w: Welt, _ r: Revier, _ a: Art) -> Spiel {
        let s = Spiel(welt: w, art: a, weiden: weiden), innen = a.nachtaktiv; s.sitze = { [weak r] p, d in r?.sitze(p, d, innen: innen) ?? [] }; s.laub = { [weak r] p in r?.laub(p) ?? 0 }; return s
    }
    private func einsetzen(_ s: Spiel, _ v: Vogel, _ p: Vogel) {
        vogel?.knoten.removeFromParentNode(); partner?.knoten.removeFromParentNode(); spiel = s; vogel = v; partner = p; szene.rootNode.addChildNode(v.knoten); szene.rootNode.addChildNode(p.knoten); ziele = s.ziele; artId = s.art.id; markenAlpha = [:]; steuer = Steuer()
    }
    private func kameraSetzen() { let f = spiel.flug; kamPos = f.pos - f.richtung * 2.7 * gross + [0, 0.8 * gross, 0]; kamBlick = f.pos; letztePos = f.pos }
    private var gross: Float { spiel.art.spannweite / 1.36 }
    /// Art wechseln: neues Spiel im selben Revier
    func waehle(_ id: String) {
        guard bereit, id != artId, let a = Szene.arten.first(where: { $0.id == id }) else { return }
        bereit = false; ladeText = a.name + " wird vorbereitet"; fortschritt = 0.95; UserDefaults.standard.set(id, forKey: "art"); let r = revier!
        DispatchQueue.global(qos: .userInitiated).async { [self] in let s = neuesSpiel(r.welt, r, a), v = Vogel(VogelBau.fuer(a)), p = Vogel(VogelBau.fuer(a)); DispatchQueue.main.async { [self] in einsetzen(s, v, p); kameraSetzen(); bereit = true } }
    }
    static func markenBild(_ fokus: Bool) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { k in
            let c = k.cgContext; c.setLineCap(.round)
            for (farbe, breite) in [(UIColor(white: 0, alpha: 0.55), fokus ? CGFloat(13) : 9), (fokus ? UIColor(red: 1, green: 0.80, blue: 0.25, alpha: 1) : UIColor(white: 1, alpha: 0.95), fokus ? CGFloat(7) : 4)] {
                c.setStrokeColor(farbe.cgColor); c.setLineWidth(breite)
                if fokus { for (x, y) in [(20.0, 20.0), (108, 20), (108, 108), (20, 108)] as [(CGFloat, CGFloat)] { let dx: CGFloat = x < 64 ? 26 : -26, dy: CGFloat = y < 64 ? 26 : -26; c.move(to: CGPoint(x: x + dx, y: y)); c.addLine(to: CGPoint(x: x, y: y)); c.addLine(to: CGPoint(x: x, y: y + dy)); c.strokePath() } }
                else { c.move(to: CGPoint(x: 40, y: 22)); c.addLine(to: CGPoint(x: 64, y: 44)); c.addLine(to: CGPoint(x: 88, y: 22)); c.strokePath() }
            }
        }
    }

    // MARK: Demo-Ansichten fuer Kontrollbilder
    private func stelleDemo() {
        guard let d = demo else { return }
        let w = spiel.welt, s = spiel!
        // Tierschau auf der naechsten Weide
        let wm = weiden.filter { $0.zahl > 0 && $0.r > 30 && $0.enthaelt($0.mitte.x, $0.mitte.y, rand: 12) }.min { hypot($0.mitte.x - 5150, $0.mitte.y - 3250) < hypot($1.mitte.x - 5150, $1.mitte.y - 3250) }?.mitte ?? SIMD2(5150, 3250), bx = wm.x, bn = wm.y; schau = wm
        func hin(_ x: Float, _ n: Float, _ h: Float, _ k: Float) { s.flug.pos = V3(x, w.hoehe(x, n) + h, -n); s.flug.kurs = k }
        func setze(_ a: TierArt, _ i: Int, _ x: Float, _ n: Float, _ blick: Float, _ tun: Tier.Tun, hoch: Float = 0) {
            let q = s.natur.tiere.indices.filter { s.natur.tiere[$0].art == a }; guard i < q.count else { return }; let k = q[i]
            s.natur.tiere[k].x = x; s.natur.tiere[k].n = n; s.natur.tiere[k].y = w.hoehe(x, n) + hoch; s.natur.tiere[k].blick = blick; s.natur.tiere[k].tun = tun; s.natur.tiere[k].zeit = 99; s.natur.tiere[k].aktiv = true; s.natur.tiere[k].schlag = 1; s.natur.tiere[k].gruppe = 0; s.natur.tiere[k].phase = Float(i) * 0.23 + Float(a.rawValue) * 0.37; s.natur.tiere[k].bau = (x, n)
        }
        switch d {
        case 1: hin(5150, 3250, 0.19, 0.55); s.flug.lage = .boden; s.flug.abheben(s.art)
        case 2: hin(5150, 3250, 24, 0.55); s.lauf.stunde = 9.5; steuer.ruettel = true
        case 3: hin(5810, 2890, 15, 0.5); s.lauf.stunde = 10
        case 4: s.lauf.stunde = 20.55; hin(5300, 3050, 70, -1.2)
        case 5: s.lauf.stunde = 20.3; hin(5230, 2850, 20, 0.9); if let b = s.sitze(s.flug.pos, 60).max(by: { revier.laub($0) < revier.laub($1) }) { s.flug.pos = b + V3(0, s.art.steh, 0); s.flug.lage = .ansitz; s.flug.v = 0; s.deckung = revier.laub(b) }
        case 6: s.lauf.stunde = 23.3; hin(5330, 3120, 9, 0.4); steuer.schlag = true
        case 7, 17: s.lauf.stunde = 10.5; hin(5150, 3250, 30, 0.55); s.flug.schlagKraft = d == 7 ? 0 : 1; s.flug.schlagPhase = 0.02
        case 10: hin(5560, 3120, 5, 0.3); s.lauf.stunde = 9.5
        case 11: hin(5150, 3250, 25, 0.55); steuer.schlag = true; steuer.x = 0.25; steuer.y = -0.05
        case 12: hin(5150, 3250, 14, 0.55); setze(.feldmaus, 0, 5150 + 8, 3250 + 14, 1.2, .frisst); s.natur.tiere[0].gesehen = 1; s.fokus = 0
        case 13: s.lauf.stunde = 22.1; hin(5390, 3960, 15, 1.1)
        case 21: s.lauf.stunde = 0.4; hin(5230, 3180, 22, 3.1)
        case 14: hin(5150, 3250, 45, 0.55); for (i, a) in [TierArt.bussard, .milan, .turmfalke, .wanderfalke].enumerated() { setze(a, 0, 5150 + 2 + Float(i) * 2.4, 3250 + 9 - Float(i) * 0.9, 1.9, .kreist, hoch: 45.3) }
        case 15: hin(bx, bn, 1.0, 0); for (i, e) in ([(.kuh, -3.6), (.pferd, -0.9), (.reh, 1.1), (.rehbock, 2.5), (.schaf, 3.9), (.fuchs, 5.2)] as [(TierArt, Float)]).enumerated() { setze(e.0, 0, bx + e.1, bn + 6.5, 1.35, i % 2 == 0 ? .frisst : .erstarrt) }; for i in s.natur.tiere.indices where s.natur.tiere[i].weide < 0 && [.kuh, .pferd, .schaf].contains(s.natur.tiere[i].art) { s.natur.tiere[i].weide = -1 }
        case 16: hin(bx, bn, 0.6, 0); for (i, e) in ([(.hase, -1.9), (.kaninchen, -1.15), (.iltis, -0.55), (.fasan, 0.2), (.kraehe, 1.0), (.taube, 1.5), (.star, 1.9), (.ente, 2.5)] as [(TierArt, Float)]).enumerated() { setze(e.0, 0, bx + e.1, bn + 3.1, i % 2 == 0 ? 1.4 : -1.3, .erstarrt) }; setze(.kraehe, 1, bx - 1, bn + 5, 1.3, .fliegt, hoch: 1.5); setze(.taube, 1, bx + 0.5, bn + 5, 1.3, .fliegt, hoch: 1.6); setze(.reiher, 0, bx + 3.2, bn + 4.5, -1.3, .erstarrt)
        case 18: hin(5150, 3250, 1.2, 0.55); s.flug.v = 11
        case 22: hin(5150, 3250, 24, 0.55); s.lauf.stunde = 9.5
        case 23: hin(5150, 3250, 14, 0.55)
        case 24: hin(5230, 3120, 20, 0.4); s.lauf.stunde = 9
        case 19: s.lauf.stunde = 21.25; hin(5480, 3720, 24, 0.5)
        case 20: s.lauf.stunde = 12.5; hin(5230, 3180, 22, 0.35)
        default: break
        }
        revier.aktualisiere(s.flug.pos, agl: s.hoeheUeberGrund); revier.graeserVorab(s.flug.pos)
    }

    // MARK: Schleife
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime t: TimeInterval) {
        guard let s = spiel, bereit else { letzteZeit = t; return }
        let roh = t - letzteZeit, dt = pause ? 0 : Float(min(0.05, max(0, roh))); letzteZeit = t
        zeit += dt; s.steuer = steuer; if roh > 0, roh < 1 { mittel += (Float(roh) - mittel) * 0.04 }; if dt > 0, demo == nil { regle(dt) }
        if demo == 11 { bilder += 1; if t - bildZeit > 5 { print("BILDRATE \(Double(bilder) / max(0.1, t - bildZeit)) Ort \(s.flug.pos) v \(s.flug.v) Hoehe \(s.hoeheUeberGrund)"); bilder = 0; bildZeit = t } }
        let halt = demo != nil && demo != 11 && zeit > ([1: 2.6, 2: 2.4, 6: 1.4, 14: 0.05, 15: 0.03, 16: 0.03, 17: 0.02, 22: 99, 23: 99, 24: 99][demo!] ?? 1.1)
        if demo == 23 || demo == 24 { if zeit > 1, !gemeldet { gemeldet = true; s.ansitzOderStart(); print("ANFLUG", s.meldung) }; if s.flug.lage == .ansitz, bilder == 0 { bilder = 1; print("GELANDET nach \(zeit) s, \(s.hoeheUeberGrund) m hoch, Deckung \(s.deckung)", s.meldung) } }
        if demo == 22 { if s.fokus == nil, !s.stoesst, s.getragen == nil, zeit > 1 { s.fokusWechseln() }; steuer.stoss = s.fokus != nil && zeit > 2 && !s.stoesst; steuer.ruettel = zeit < 2 && s.getragen == nil; if s.gefangen > bilder { bilder = s.gefangen; print("FANG \(s.gefangen) nach \(zeit) s: \(s.meldung), \(s.versuche) Stoesse") }; if s.flug.lage == .boden, s.getragen == nil { s.ansitzOderStart(); print("ABFLUG bei \(zeit) s") }; if s.hoeheUeberGrund < 12, !s.stoesst { steuer.schlag = true; steuer.y = -0.3 } else { steuer.schlag = false; steuer.y = 0 } }
        if !halt && dt > 0 { let n = max(1, Int((dt / 0.0125).rounded(.up))); for _ in 0..<n { s.schritt(dt / Float(n)) } }
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        vogel.haltung(s.flug, zeit: zeit); let da = s.partnerDa; partner.knoten.isHidden = !da; if da { partner.haltung(s.partner, zeit: zeit + 3) }
        kameraFuehren(dt, s); himmel.stelle(s.lauf, kamera: kamera, eule: s.art.nachtaktiv, zeit: zeit); revier.nacht(himmel.nacht, stunde: s.lauf.stunde)
        tiere.stelle(s.natur.tiere, kamPos, zeit: zeit, fang: s.flug.fang, kurs: s.flug.kurs); markiere(s, renderer, dt)
        let verdeckt = s.flug.lage == .ansitz && s.deckung > 0.35; if verdeckt != astDa { astDa = verdeckt; revier.zeigeAst(verdeckt ? s.flug.pos - V3(0, s.art.steh, 0) : nil) }
        SCNTransaction.commit()
        revier.aktualisiere(s.flug.pos, agl: s.hoeheUeberGrund, vor: V3(s.flug.richtung.x, 0, s.flug.richtung.z) * min(26, s.flug.v * 1.5)); ton.mische(s.flug); if dt > 0 { ton.stimmen(s, dt) }
        if t - anzeigeZeit > 0.066 { anzeigeZeit = t; zeige(s) }
    }
    private var bilder = 0, bildZeit: TimeInterval = 0, astDa = false, gemeldet = false
    private var mittel: Float = 1 / 60, ruhe: Float = 6, stufe = 0
    /// Senkt schrittweise Aufloesung, Gras und Nahbaeume, falls das Geraet die gewaehlte Bildrate nicht haelt
    private func regle(_ dt: Float) {
        ruhe -= dt; let grenze: Float = bilderZiel == 120 ? 1 / 88 : 1 / 50
        guard ruhe < 0, mittel > grenze, stufe < 4 else { return }
        stufe += 1; ruhe = 3.5; mittel = 1 / Float(bilderZiel); stufeSetzen(stufe)
    }
    private func stufeSetzen(_ st: Int) {
        guard let r = revier else { return }
        r.dichte = [1, 0.75, 0.55, 0.38, 0.25][st]; r.nahZahl = [56, 42, 30, 20, 14][st]
        DispatchQueue.main.async { [self] in
            if let v = sicht { v.contentScaleFactor = min(UIScreen.main.scale, [3, 1.7, 1.45, 1.2, 1.0][st]); v.antialiasingMode = st >= 2 ? .none : .multisampling2X }
            himmel.licht.light?.maximumShadowDistance = [220, 170, 120, 80, 50][st]; himmel.licht.light?.shadowSampleCount = st >= 2 ? 4 : 8
        }
    }
    /// Markierungen sitzen als Schilder direkt im Raum am Tier, bei jedem Bild an der richtigen Stelle
    private func markiere(_ s: Spiel, _ r: SCNSceneRenderer, _ dt: Float) {
        let f = s.flug, liste = s.getragen == nil ? s.entdeckt : [], fk = s.fokus, maß = tan(kamFov * .pi / 360)
        if let p = tipp { tipp = nil; var best: (CGFloat, Int)? = nil; for i in liste { let o = s.natur.tiere[i].ort, q = r.projectPoint(SCNVector3(o.x, o.y + 0.1, o.z)); if q.z > 0, q.z < 1 { let d = hypot(CGFloat(q.x) - p.x, CGFloat(q.y) - p.y); if d < 75, d < best?.0 ?? 999 { best = (d, s.natur.tiere[i].id) } } }; if let b = best { s.fokussiere(id: b.1) } }
        var naechste = 1
        var schwarm: [TierArt: Int] = [:]
        for i in liste.sorted(by: { laenge(s.natur.tiere[$0].ort - f.pos) < laenge(s.natur.tiere[$1].ort - f.pos) }) {
            let t = s.natur.tiere[i], ist = i == fk; if !ist && naechste >= marken.count { continue }; if !ist { schwarm[t.art, default: 0] += 1; if schwarm[t.art]! > ([.star, .taube, .kraehe].contains(t.art) ? 2 : 8) { continue } }
            let al = min(1, (markenAlpha[t.id] ?? 0) + dt * 3); markenAlpha[t.id] = al
            let n = marken[ist ? 0 : naechste]; if !ist { naechste += 1 }
            let d = laenge(t.ort - kamPos), g = max(ist ? 0.34 : 0.22, d * maß * (ist ? 0.088 : 0.058)); n.simdPosition = t.ort + V3(0, ist ? 0.05 : 0.05 + g * 0.42, 0); n.simdScale = V3(repeating: g); n.opacity = CGFloat(al) * (ist ? 1 : 0.8); n.isHidden = false
        }
        if fk == nil || s.getragen != nil { marken[0].isHidden = true }; for k in naechste..<marken.count { marken[k].isHidden = true }
        if markenAlpha.count > 60 { let l = Set(liste.map { s.natur.tiere[$0].id }); markenAlpha = markenAlpha.filter { l.contains($0.key) } }
    }
    private func kameraFuehren(_ dt: Float, _ s: Spiel) {
        let f = s.flug, w = s.welt, gr = gross; let vor = V3(sin(f.kurs), 0, -cos(f.kurs)), k = 1 - exp(-dt * 6)
        var ziel: V3, blick: V3, fov: Float
        let beute = s.fokus.map { s.natur.tiere[$0].ort }
        switch f.lage {
        case .flug:
            let r = f.richtung; let ab = misch(2.55, 2.15, f.angelegt) * gr
            let hint: V3 = norm(vor * 0.75 + r * 0.45) * ab, hoch: Float = misch(0.80, 0.66, f.angelegt) * gr; ziel = f.pos - hint; ziel.y += hoch; blick = f.pos + r * 5; blick.y += 0.15; fov = 60 + f.angelegt * 10 + weich(14, 30, f.v) * 8
            if f.ruetteln > 0.05 { let q = weich(0.2, 0.9, f.ruetteln); var zr: V3 = f.pos - vor * (1.8 * gr); zr.y += 1.15 * gr; var br: V3 = f.pos + vor * 16; br.y -= max(6, s.hoeheUeberGrund * 0.62); ziel += (zr - ziel) * q; blick += (br - blick) * q; fov = misch(fov, 42, q) }
            // Mit Fokus schwenkt der Blick zur Beute, der Vogel bleibt im Bild
            if let b = beute { let d = b - f.pos, e = abs(winkel(atan2(d.x, -d.z) - f.kurs)), q = weich(1.3, 0.5, e) * (s.stoesst ? 0.75 : misch(0.42, 0.7, f.ruetteln)); let weit: Float = max(6, min(laenge(d), 30)), zb: V3 = f.pos + norm(d) * weit; blick += (zb - blick) * q; ziel.y += 0.42 * gr * weich(1.3, 0.5, e) }
        default:
            let seite = V3(cos(f.kurs), 0, sin(f.kurs)); ziel = f.pos - vor * (1.35 * gr); ziel += seite * (0.75 * gr); ziel.y += 0.36 * gr; blick = f.pos + vor * 3; blick.y += 0.05; fov = 56; if let b = beute { let zb: V3 = f.pos + norm(b - f.pos) * 3; blick = (blick + zb) * 0.5 }
        }
        kamPos += (f.pos - letztePos) * (f.lage == .flug ? 1 : 0); letztePos = f.pos
        kamPos += (ziel - kamPos) * k; kamBlick += (f.pos - letzterBlick); letzterBlick = f.pos; kamBlick += (blick - kamBlick) * (1 - exp(-dt * 9)); kamFov += (fov - kamFov) * k
        kamPos.y = max(kamPos.y, w.hoehe(kamPos.x, -kamPos.z) + 0.22)
        switch demo {
        case 1: let q = f.pos + V3(cos(f.kurs), 0.05, sin(f.kurs)) * 2.3 - vor * 0.6; kamPos = [q.x, max(q.y, w.hoehe(q.x, -q.z) + 0.4), q.z]; kamBlick = f.pos
        case 5: kamPos = f.pos + vor * 1.5 + V3(cos(f.kurs), 0.05, sin(f.kurs)) * 0.9 + V3(0, 0.1, 0); kamBlick = f.pos + V3(0, 0.08, 0)
        case 7: kamPos = f.pos + vor * 1.9 + V3(cos(f.kurs), 0, sin(f.kurs)) * 1.1 + V3(0, -0.15, 0); kamBlick = f.pos
        case 14: kamPos = f.pos + V3(1, -1.6, 0); kamBlick = f.pos + V3(5.5, 1.0, -8); kamFov = 50
        case 15: let g = w.hoehe(schau.x, schau.y + 3); kamPos = V3(schau.x + 0.6, g + 1.5, -schau.y - 0.6); kamBlick = V3(schau.x + 0.8, g + 0.65, -schau.y - 6.5); kamFov = 60; vogel.knoten.isHidden = true
        case 21: kamBlick = kamPos + norm(s.lauf.mond + V3(0, -0.18, 0)) * 10
        case 16: let g = w.hoehe(schau.x, schau.y + 2); kamPos = V3(schau.x + 0.3, g + 0.75, -schau.y - 0.3); kamBlick = V3(schau.x + 0.3, g + 0.25, -schau.y - 3.1); kamFov = 58; vogel.knoten.isHidden = true
        default: break
        }
        kamera.simdPosition = kamPos; kamera.simdLook(at: kamBlick, up: norm(V3(0, 1, 0) + V3(cos(f.kurs), 0, sin(f.kurs)) * f.quer * 0.20), localFront: [0, 0, -1]); kamera.camera!.fieldOfView = CGFloat(kamFov)
    }
    private var letzterBlick = V3(0, 0, 0)
    func tippe(_ p: CGPoint) { tipp = p }
    private func zeige(_ s: Spiel) {
        let f = s.flug, z = s.ziele, me = s.meldungZeit > 0 ? s.meldung : "", ft = s.fokus.map { i -> String in let t = s.natur.tiere[i]; return "\(Tierdaten.alle[t.art]!.name) · \(Int(laenge(t.ort - f.pos))) m" }, da = !s.entdeckt.isEmpty, rate = Int((1 / max(0.002, mittel)).rounded())
        DispatchQueue.main.async { [self] in
            tempo = Int(f.v * 3.6); hoehe = max(0, Int(s.hoeheUeberGrund)); steigen = f.steigen; puste = s.puste; energie = s.energie; if meldung != me { meldung = me }; if lage != f.lage { lage = f.lage }; traegt = s.getragen != nil; ziele = z; kurs = f.kurs; balz = s.gepaart ? 0 : s.balz; ort = [f.pos.x, -f.pos.z]
            partnerOrt = s.partnerDa ? [s.partner.pos.x, -s.partner.pos.z] : nil; horstOrt = s.horst.map { [$0.x, -$0.z] }; ruettelt = f.ruetteln > 0.3; uhr = s.lauf.uhr; tageszeit = s.lauf.name; licht = s.lauf.licht; deckung = s.deckung; hassen = s.hassen; gehasst = s.gehasst; raffung = s.lauf.raffung; fokusText = ft; beuteDa = da; stoesst = s.stoesst; bildrate = rate
        }
    }
}
