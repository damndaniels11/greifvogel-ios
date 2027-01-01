import SceneKit
import SwiftUI

/// Alles, was die Anzeige braucht, in einem Wert: aendert sich nichts, wird nichts neu gezeichnet
struct Stand: Equatable {
    var tempo = 0, hoehe = 0, steigen: Float = 0, puste: Float = 1, energie: Float = 1, meldung = "", lage = Lage.flug, traegt = false, ziele: [Ziel] = []
    var kurs: Float = 0, ort = SIMD2<Float>(0, 0), ruettelt = false, partnerOrt: SIMD2<Float>? = nil, horstOrt: SIMD2<Float>? = nil, uhr = "", tageszeit = "", licht: Float = 1, deckung: Float = 0, hassen: Float = 0, gehasst = false, raffung: Float = 1
    var fokusText: String? = nil, beuteDa = false, bildrate = 0, uebergabe = false, klatschen = false, gepaart = false, horstDa = false, lauscht = false, landbar = false, abfliegen = false, stoss = false
}

/// Verbindet Spielkern, SceneKit und Anzeige
final class Szene: NSObject, ObservableObject, SCNSceneRendererDelegate {
    @Published var bereit = false
    @Published var fortschritt: Float = 0
    @Published var ladeText = "Revier wird geladen"
    @Published var artId = "maeusebussard"
    @Published var artLaedt = false
    @Published var stand = Stand()
    let szene = SCNScene(), kamera = SCNNode()
    var spiel: Spiel!, revier: Revier!, steuer = Steuer(), pause = false
    /// Startbild: der gewaehlte Vogel sitzt auf einem Pfahl und die Kamera umkreist ihn
    var vorschau = true
    private var vogel: Vogel!, partner: Vogel!, himmel: Himmel!, tiere: Tierdarsteller!, weiden: [Weide] = [], marken: [SCNNode] = [], landeRing = SCNNode(), markenAlpha: [Int: Float] = [:], letzteZeit: TimeInterval = 0, zeit: Float = 0, anzeigeZeit: TimeInterval = 0
    private var kamPos = V3(0, 0, 0), kamBlick = V3(0, 0, 0), kamFov: Float = 60, letztePos = V3(0, 0, 0), letzterBlick = V3(0, 0, 0), himmelStand = -1, erregt: Float = 0
    private var schau = SIMD2<Float>(0, 0), tipp: CGPoint? = nil, landeZiel: V3? = nil, landeZeit: Float = 0, astDa = false, pfahl = V3(0, 0, 0), warm = 0
    let ton = Ton()
    weak var sicht: SCNView? { didSet { if let v = sicht, !wartet.isEmpty { let w = wartet; wartet = []; v.prepare(w) { [weak self] _ in DispatchQueue.main.async { self?.vorbereitet = true } } } } }
    private var wartet: [Any] = [], vorbereitet = false
    let demo: String? = { let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-demo"), i + 1 < a.count { return a[i + 1] }; return nil }()
    /// 60 oder 120 Bilder je Sekunde, bleibt gespeichert
    @Published var bilderZiel: Int = UserDefaults.standard.object(forKey: "bilder") == nil ? (UIScreen.main.maximumFramesPerSecond > 60 ? 120 : 60) : UserDefaults.standard.integer(forKey: "bilder") { didSet { UserDefaults.standard.set(bilderZiel, forKey: "bilder"); sicht?.preferredFramesPerSecond = bilderZiel; stufe = gemerkteStufe; ruhe = 4; stufeSetzen(stufe) } }
    /// Zuletzt gefundene Guetestufe je Bildrate; 120 Bilder beginnen mit leicht verringerter Aufloesung
    private var gemerkteStufe: Int { get { let k = "stufe\(bilderZiel)b"; return UserDefaults.standard.object(forKey: k) == nil ? (bilderZiel == 120 ? 1 : 0) : UserDefaults.standard.integer(forKey: k) } set { UserDefaults.standard.set(newValue, forKey: "stufe\(bilderZiel)b") } }

    override init() {
        super.init()
        let c = SCNCamera(); c.zNear = 0.12; c.zFar = 14000; c.fieldOfView = 60; c.wantsHDR = true; c.wantsExposureAdaptation = false; c.exposureOffset = 0.15; c.bloomIntensity = 0.12; c.bloomThreshold = 0.95; c.contrast = 0.06; c.saturation = 1.06; c.motionBlurIntensity = 0
        kamera.camera = c; szene.rootNode.addChildNode(kamera); himmel = Himmel(szene)
        func schild(_ bild: UIImage) -> SCNNode {
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = bild; m.writesToDepthBuffer = false; m.readsFromDepthBuffer = false; m.blendMode = .alpha; m.isDoubleSided = true
            let p = SCNPlane(width: 1, height: 1); p.materials = [m]; let n = SCNNode(geometry: p); n.constraints = [SCNBillboardConstraint()]; n.renderingOrder = 2000; n.isHidden = true; n.castsShadow = false; szene.rootNode.addChildNode(n); return n
        }
        for i in 0..<16 { marken.append(schild(Szene.markenBild(i == 0))) }; landeRing = schild(Szene.ringBild())
        let gemerkt = UserDefaults.standard.string(forKey: "art") ?? "maeusebussard", wahl = Art.mit(demo != nil ? "maeusebussard" : gemerkt)
        DispatchQueue.global(qos: .userInitiated).async { [self] in lade(wahl) }
    }
    private func melde(_ p: Float, _ t: String) { DispatchQueue.main.async { self.fortschritt = p; self.ladeText = t } }
    private func lade(_ wahl: Art) {
        let t0 = Date(), w = Welt(hoehe: Lader.roh("hoehe"), land: Lader.roh("land")), wd = Weide.lies(Lader.roh("zaun")), r = Revier(welt: w); weiden = wd
        melde(0.06, "Luftbild liegt bereit"); print("LADE Luftbild \(Date().timeIntervalSince(t0))"); w.gebaeude = r.gebaeude; r.baue { p, t in print("LADE", t, Date().timeIntervalSince(t0)); self.melde(0.06 + p * 0.62, t) }
        melde(0.70, "Tiere kommen ins Revier")
        var l = Leser(Lader.roh("maus")); let np = l.u32(), ni = l.u32(), a = l.feld(Float.self, np * 3), n = l.feld(Float.self, np * 3), u = l.feld(Float.self, np * 2), fe = l.feld(Float.self, np * 3), i = l.feld(UInt32.self, ni); var m = Netz()
        for k in 0..<np { m.p.append([a[k * 3], a[k * 3 + 2], -a[k * 3 + 1]]); m.n.append([n[k * 3], n[k * 3 + 2], -n[k * 3 + 1]]); m.uv.append([u[k * 2], 1 - u[k * 2 + 1]]); m.f.append([fe[k * 3], fe[k * 3 + 1], fe[k * 3 + 2], 1]) }; m.i = i
        let mm = SCNMaterial(); mm.lightingModel = .physicallyBased; mm.diffuse.contents = Lader.bild("maus"); mm.roughness.contents = NSNumber(value: 0.75); mm.metalness.contents = NSNumber(value: 0)
        let wurzel = SCNNode(), td = Tierdarsteller(wurzel, maus: m.geometrie(mm, rand: 0.01)); melde(0.76, "Federn werden sortiert")
        let s = neuesSpiel(w, r, wahl); td.greifeAnlegen(s.natur.tiere); let form = Vogelform.fuer(wahl.id, fein: true), v = Vogel(form, sitzt: true), p = Vogel(form, sitzt: false, saat: 23); r.graeserVorab(s.flug.pos); print("LADE fertig", Date().timeIntervalSince(t0)); melde(0.88, "Alles geht in den Grafikspeicher")
        DispatchQueue.main.async { [self] in
            revier = r; tiere = td; szene.rootNode.addChildNode(r.wurzel); szene.rootNode.addChildNode(wurzel); einsetzen(s, v, p); kameraSetzen(); r.aktualisiere(s.flug.pos, agl: s.hoeheUeberGrund); pause = demo == nil
            // Erst alles auf die Grafikkarte, dann ein paar Bilder in jede Richtung, damit im Flug nichts mehr nachgeladen wird
            let alles: [Any] = [r.wurzel, wurzel, v.knoten, p.knoten] + td.alleNetze; if let si = sicht { si.prepare(alles) { [weak self] _ in DispatchQueue.main.async { self?.vorbereitet = true } } } else { wartet = alles }
        }
    }
    private func neuesSpiel(_ w: Welt, _ r: Revier, _ a: Art) -> Spiel {
        let s = Spiel(welt: w, art: a, weiden: weiden), innen = a.eule; s.sitze = { [weak r] p, d in r?.sitze(p, d, innen: innen) ?? [] }; s.natur.baumSitze = { [weak r] p, d in r?.schlafaeste(p, d) ?? [] }; s.laub = { [weak r] p in r?.laub(p) ?? 0 }; s.auswaerts = { [weak r] p in r?.auswaerts(p) }; return s
    }
    private func einsetzen(_ s: Spiel, _ v: Vogel, _ p: Vogel) {
        vogel?.knoten.removeFromParentNode(); partner?.knoten.removeFromParentNode(); spiel = s; vogel = v; partner = p; szene.rootNode.addChildNode(v.knoten); szene.rootNode.addChildNode(p.knoten); artId = s.art.id; markenAlpha = [:]; steuer = Steuer(); landeZiel = nil
        let f = s.flug.pos; pfahl = revier.linien.sitze(f, 240).first { $0.y - s.welt.hoehe($0.x, -$0.z) < 2 } ?? V3(f.x, s.welt.hoehe(f.x, -f.z), f.z)
    }
    private func kameraSetzen() { let f = spiel.flug; kamPos = f.pos - f.richtung * 2.7 * gross + [0, 0.8 * gross, 0]; kamBlick = f.pos; letztePos = f.pos; letzterBlick = f.pos }
    private var gross: Float { 0.16 + spiel.art.spannweite / 1.46 }
    /// Art wechseln: neues Spiel im selben Revier
    func waehle(_ id: String) {
        guard bereit, id != artId, !artLaedt else { return }; let a = Art.mit(id), r = revier!; artLaedt = true; if demo == nil { UserDefaults.standard.set(id, forKey: "art") }
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let s = neuesSpiel(r.welt, r, a), form = Vogelform.fuer(a.id, fein: true), v = Vogel(form, sitzt: true), p = Vogel(form, sitzt: false, saat: 23); tiere.greifeAnlegen(s.natur.tiere)
            DispatchQueue.main.async { [self] in
                let los = { [self] in einsetzen(s, v, p); revier.aktualisiere(s.flug.pos, agl: s.hoeheUeberGrund); kameraSetzen(); artLaedt = false }
                if let si = sicht { si.prepare([v.knoten, p.knoten]) { _ in DispatchQueue.main.async(execute: los) } } else { los() }
            }
        }
    }
    func losfliegen() { vorschau = false; pause = false; kameraSetzen() }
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
    static func ringBild() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { k in
            let c = k.cgContext; for (f, b) in [(UIColor(white: 0, alpha: 0.5), CGFloat(11)), (UIColor(red: 0.55, green: 0.95, blue: 0.70, alpha: 1), 6)] { c.setStrokeColor(f.cgColor); c.setLineWidth(b); c.strokeEllipse(in: CGRect(x: 18, y: 18, width: 92, height: 92)) }
            c.setFillColor(UIColor(red: 0.55, green: 0.95, blue: 0.70, alpha: 1).cgColor); c.fillEllipse(in: CGRect(x: 57, y: 57, width: 14, height: 14))
        }
    }

    // MARK: Schleife
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime t: TimeInterval) {
        guard let s = spiel, tiere != nil, vogel != nil else { letzteZeit = t; return }
        let roh = t - letzteZeit; letzteZeit = t
        if !bereit { aufwaermen(s); return }
        let dt = pause ? 0 : Float(min(0.05, max(0, roh))), echt = Float(min(0.05, max(0, roh))); zeit += echt
        if roh > 0, roh < 1 { mittel += (Float(roh) - mittel) * 0.04 }; if demo == nil { regle(echt) }; if demo != nil { probe(s, renderer, echt) }
        if !vorschau { s.steuer = steuer; if dt > 0, !probeHalt { let n = max(1, Int((dt / 0.0125).rounded(.up))); for _ in 0..<n { s.schritt(dt / Float(n)) } } }
        SCNTransaction.begin(); SCNTransaction.disableActions = true; zeichne(s, renderer, vorschau ? echt : dt, echt); SCNTransaction.commit()
        let f = s.flug; revier.aktualisiere(vorschau ? pfahl : f.pos, agl: vorschau ? 1 : s.hoeheUeberGrund, vor: vorschau ? V3(0, 0, 0) : V3(f.richtung.x, 0, f.richtung.z) * min(20, f.v * 1.1)); if !vorschau { ton.mische(f, s.art); if dt > 0 { ton.stimmen(s, dt) } }
        if t - anzeigeZeit > 0.08 { anzeigeZeit = t; zeige(s) }
    }
    private func zeichne(_ s: Spiel, _ r: SCNSceneRenderer, _ dt: Float, _ echt: Float) {
        let b = s.balz; var f = s.flug
        if vorschau { f = Flug(pos: pfahl + V3(0, s.art.steh, 0), kurs: 0.6); f.steh = s.art.steh; f.lage = .ansitz }
        erregt += ((vorschau ? weich(-0.2, 0.6, sin(zeit * 0.5)) : s.gehasst ? 1 : b.erregt) - erregt) * min(1, echt * 3)
        let blick = s.fokus.map { s.natur.tiere[$0].ort } ?? (f.lage != .flug && b.da(s) && laenge(b.vogel.pos - f.pos) < 25 && !vorschau ? b.vogel.pos : nil), da = b.da(s) && !vorschau && laenge(b.vogel.pos - kamPos) < 900
        let h = vogel.bewegung.schritt(f, dt, erregt: erregt, ziel: vorschau ? nil : blick, mantelt: f.lage == .boden && s.getragen != nil && !vorschau, ruft: weich(0.6, 1, b.erregt) * (f.lage == .flug ? 0 : 1))
        if partner.knoten.isHidden == da { partner.knoten.isHidden = !da }
        if da { let h2 = partner.bewegung.schritt(b.vogel, dt, erregt: max(b.erregt, 0.0), ziel: f.pos, mantelt: false); let v = vogel!, p = partner!; DispatchQueue.concurrentPerform(iterations: 2) { $0 == 0 ? v.rechne(h) : p.rechne(h2) }; p.zeige(b.groesse) } else { vogel.rechne(h) }
        vogel.zeige(); kameraFuehren(vorschau ? echt : dt, s, f); himmel.stelle(s.lauf, kamera: kamera, eule: s.art.eule, zeit: zeit); if himmel.stand != himmelStand { himmelStand = himmel.stand; revier.nacht(himmel.nacht, stunde: s.lauf.stunde); revier.himmel(himmel.oben, himmel.rand, himmel.sonne) }
        tiere.stelle(s.natur.tiere, kamPos, zeit: zeit, dt: dt, fang: f.fang, kurs: f.kurs, blick: f.pos); if !vorschau { markiere(s, r, dt); landeplatz(s, r, echt) }
        let verdeckt = !vorschau && f.lage == .ansitz && s.deckung > 0.35; if verdeckt != astDa { astDa = verdeckt; revier.zeigeAst(verdeckt ? f.pos - V3(0, s.art.steh, 0) : nil) }
    }
    /// Beim Laden einmal rundum schauen, damit alle Zeichenprogramme uebersetzt sind, bevor es losgeht
    private func aufwaermen(_ s: Spiel) {
        guard vorbereitet else { return }; warm += 1; let w = Float(warm) * 0.55, h: Float = warm % 3 == 0 ? 90 : warm % 3 == 1 ? 3 : 22, p = V3(s.flug.pos.x, s.welt.hoehe(s.flug.pos.x, -s.flug.pos.z) + h, s.flug.pos.z)
        SCNTransaction.begin(); SCNTransaction.disableActions = true; if warm == 1 { var f = s.flug; f.lage = .flug; vogel.rechne(vogel.bewegung.schritt(f, 0.01)); vogel.zeige(); partner.rechne(partner.bewegung.schritt(f, 0.01)); partner.zeige() }
        himmel.stelle(s.lauf, kamera: kamera, eule: s.art.eule, zeit: 0); kamera.simdPosition = p; kamera.simdLook(at: p + V3(sin(w), -0.15, -cos(w)) * 10, up: [0, 1, 0], localFront: [0, 0, -1]); revier.aktualisiere(s.flug.pos, agl: 5); SCNTransaction.commit()
        if warm == 1 || warm % 6 == 0 { melde(0.90 + 0.10 * Float(warm) / 28, "Letzter Blick ins Revier") }; if warm == 28 { DispatchQueue.main.async { [self] in kameraSetzen(); bereit = true; print("BEREIT"); ruhe = 5; if demo == nil { stufe = gemerkteStufe; stufeSetzen(stufe) }; if demo == nil || demo == "start" { ton.start() } } }
    }
    private var mittel: Float = 1 / 60, ruhe: Float = 6, stufe = 0
    /// Senkt schrittweise Aufloesung, Gras und Nahbaeume, falls das Geraet die gewaehlte Bildrate nicht haelt
    private func regle(_ dt: Float) {
        ruhe -= dt; let grenze: Float = bilderZiel == 120 ? 1 / 104 : 1 / 54
        guard ruhe < 0, mittel > grenze, stufe < 5 else { return }
        stufe += 1; ruhe = 2.5; mittel = 1 / Float(bilderZiel); gemerkteStufe = stufe; stufeSetzen(stufe)
    }
    private func stufeSetzen(_ st: Int) {
        guard let r = revier else { return }
        r.dichte = [1, 0.85, 0.7, 0.55, 0.4, 0.28][st]; r.nahZahl = [64, 52, 42, 32, 24, 16][st]
        DispatchQueue.main.async { [self] in
            if let v = sicht { v.contentScaleFactor = min(UIScreen.main.scale, [3, 1.7, 1.5, 1.3, 1.15, 1.0][st]); v.antialiasingMode = st >= 4 ? .none : .multisampling2X }
            let l = himmel.licht.light!; l.maximumShadowDistance = [200, 160, 130, 100, 70, 50][st]; l.shadowSampleCount = st >= 2 ? 4 : 8; l.shadowCascadeCount = st >= 2 ? 2 : 3; l.shadowMapSize = st >= 3 ? CGSize(width: 1536, height: 1536) : CGSize(width: 2048, height: 2048)
        }
    }
    /// Markierungen sitzen als Schilder direkt im Raum am Tier, bei jedem Bild an der richtigen Stelle
    private func markiere(_ s: Spiel, _ r: SCNSceneRenderer, _ dt: Float) {
        let f = s.flug, liste = s.getragen == nil ? s.entdeckt : [], fk = s.fokus, mass = tan(kamFov * .pi / 360)
        if let p = tipp {
            tipp = nil; var best: (CGFloat, Int)? = nil; for i in liste { let o = s.natur.tiere[i].ort, q = r.projectPoint(SCNVector3(o.x, o.y + 0.1, o.z)); if q.z > 0, q.z < 1 { let d = hypot(CGFloat(q.x) - p.x, CGFloat(q.y) - p.y); if d < 60, d < best?.0 ?? 999 { best = (d, s.natur.tiere[i].id) } } }
            if let b = best { s.fokussiere(id: b.1) } else if f.lage == .flug {
                // Antippen heisst: genau dort landen
                let a = r.unprojectPoint(SCNVector3(Float(p.x), Float(p.y), 0)), b = r.unprojectPoint(SCNVector3(Float(p.x), Float(p.y), 1)), o = V3(a.x, a.y, a.z), d = norm(V3(b.x, b.y, b.z) - o); if let z = platz(s, o, d, 160, 0.05) { landeZiel = z; s.landen(z) }
            }
        }
        var naechste = 1, schwarm: [TierArt: Int] = [:]
        for i in liste.sorted(by: { laenge(s.natur.tiere[$0].ort - f.pos) < laenge(s.natur.tiere[$1].ort - f.pos) }) {
            let t = s.natur.tiere[i], ist = i == fk; if !ist && naechste >= marken.count { continue }; if !ist { schwarm[t.art, default: 0] += 1; if schwarm[t.art]! > ([.star, .taube, .kraehe, .schwalbe, .sperling, .regenwurm].contains(t.art) ? 2 : 6) { continue } }
            let al = min(1, (markenAlpha[t.id] ?? 0) + dt * 3); markenAlpha[t.id] = al
            let n = marken[ist ? 0 : naechste]; if !ist { naechste += 1 }
            let d = laenge(t.ort - kamPos), g = max(ist ? 0.34 : 0.20, d * mass * (ist ? 0.085 : 0.050)); n.simdPosition = t.ort + V3(0, ist ? 0.05 : 0.07 + g * 0.42, 0); n.simdScale = V3(repeating: g); n.opacity = CGFloat(al) * (ist ? 1 : 0.75); n.isHidden = false
        }
        if fk == nil || s.getragen != nil { marken[0].isHidden = true }; for k in naechste..<marken.count where !marken[k].isHidden { marken[k].isHidden = true }
        if markenAlpha.count > 60 { let l = Set(liste.map { s.natur.tiere[$0].id }); markenAlpha = markenAlpha.filter { l.contains($0.key) } }
    }
    /// Sucht entlang eines Blickstrahls den Landeplatz: Ast, Pfahl oder Mast dicht am Strahl, sonst Dach oder Boden
    private func platz(_ s: Spiel, _ o: V3, _ d: V3, _ weit: Float, _ eng: Float) -> V3? {
        var t: Float = 3, treffer: Float = weit, da = false
        while t < weit { let p = o + d * t, n = -p.z; if p.x < 130 || n < 130 || p.x > Welt.breite - 130 || n > Welt.tiefe - 130 { break }; if p.y < s.welt.hoehe(p.x, n) || s.welt.innen(p.x, n, p.y + 1.3) { treffer = t; da = true; break }; t += max(0.4, t * 0.012) }
        var best: (Float, V3)? = nil
        for k in 0..<3 { let m = o + d * min(treffer, 22 + Float(k) * 45); for q in s.sitze(m, 30) { let v = q - o, l = (v * d).sum(); if l < 4 || l > treffer + 5 { continue }; let quer = laenge(v - d * l) / l; if quer < eng, quer < best?.0 ?? 9 { best = (quer, q) } } }
        if let b = best { return b.1 }; if !da { return nil }; let p = o + d * treffer, n = -p.z; var y = s.welt.hoehe(p.x, n); if let h = s.welt.gebaeude?.dach(p.x, n), h > y { y = h }; if s.welt.boden(p.x, n) == .wasser, y < s.welt.hoehe(p.x, n) + 0.5 { return nil }; return V3(p.x, y, p.z)
    }
    /// Gruener Ring: dort landet der Vogel beim Druck auf Landen
    private func landeplatz(_ s: Spiel, _ r: SCNSceneRenderer, _ dt: Float) {
        let f = s.flug; if f.lage != .flug { if !landeRing.isHidden { landeRing.isHidden = true }; landeZiel = nil; return }
        if case .landen? = f.fuehrung {} else if s.zugriff != nil || s.steuer.stoss || f.v > s.art.vReise * 1.5 { landeZiel = nil } else {
            landeZeit -= dt; if landeZeit <= 0 { landeZeit = 0.12; let nei = klemme(f.gamma - 0.12 - max(0, s.steuer.y) * 0.2, -0.9, 0.3); var neu: V3? = nil; for (q, w) in [(Float(0), Float(75)), (-0.28, 120), (-0.75, 170)] where neu == nil { let d = norm(V3(sin(f.kurs), nei + q, -cos(f.kurs))); neu = platz(s, f.pos + V3(0, 0.3, 0), d, w, q == 0 ? 0.20 : 0.12) }; if let n = neu { landeZiel = n } else { landeZiel = nil } }
        }
        guard let z = landeZiel else { if !landeRing.isHidden { landeRing.isHidden = true }; return }
        let g = max(0.3, laenge(z - kamPos) * tan(kamFov * .pi / 360) * 0.070); landeRing.simdPosition += (z + V3(0, 0.15, 0) - landeRing.simdPosition) * (landeRing.isHidden ? 1 : min(1, dt * 14)); landeRing.simdScale = V3(repeating: g); var fest = false; if case .landen? = f.fuehrung { fest = true }; landeRing.opacity = fest ? 1 : 0.55; if landeRing.isHidden { landeRing.isHidden = false }
    }
    func landen() { guard let s = spiel else { return }; if let z = landeZiel { s.landen(z) } else { s.melde("Kein Landeplatz voraus – dreh auf einen Ast, ein Dach oder eine Wiese zu oder tipp ihn an") } }

    private func kameraFuehren(_ dt: Float, _ s: Spiel, _ f: Flug) {
        let w = s.welt, gr = gross, vor = V3(sin(f.kurs), 0, -cos(f.kurs)), k = 1 - exp(-dt * 6)
        if vorschau {
            let a = 0.9 + zeit * 0.16, g = s.art.steh * 2.2 + 0.10, d = g * 2.5; kamPos = f.pos + V3(sin(a) * d, g * 0.25, cos(a) * d); let rechts = norm(V3(cos(a), 0, -sin(a))); kamBlick = f.pos + V3(0, g * 0.06, 0) - rechts * g * 0.62; kamFov = 36
            kamera.simdPosition = kamPos; kamera.simdLook(at: kamBlick, up: [0, 1, 0], localFront: [0, 0, -1]); kamera.camera!.fieldOfView = 36; letztePos = s.flug.pos; return
        }
        var ziel: V3, blick: V3, fov: Float; let beute = s.fokus.map { s.natur.tiere[$0].ort }
        switch f.lage {
        case .flug:
            let r = f.richtung, schnell = weich(s.art.vReise * 1.2, s.art.vStoss * 0.8, f.v), ab = misch(2.55, 2.0, f.angelegt) * gr, hint: V3 = norm(vor * 0.75 + r * 0.45) * ab, hoch: Float = misch(0.80, 0.52, f.angelegt) * gr
            ziel = f.pos - hint; ziel.y += hoch; blick = f.pos + r * 5; blick.y += 0.15; fov = 60 + f.angelegt * 6 + schnell * 16
            if f.ruetteln > 0.05 { let q = weich(0.2, 0.9, f.ruetteln); var zr: V3 = f.pos - vor * (1.8 * gr); zr.y += 1.15 * gr; var br: V3 = f.pos + vor * 16; br.y -= max(6, s.hoeheUeberGrund * 0.62); ziel += (zr - ziel) * q; blick += (br - blick) * q; fov = misch(fov, 44, q) }
            // Markierte Beute zieht den Blick nur leicht mit; gelenkt wird weiter von Hand
            if let b = beute { let d = b - f.pos, e = abs(winkel(atan2(d.x, -d.z) - f.kurs)), q = weich(1.1, 0.4, e) * 0.34, zb: V3 = f.pos + norm(d) * max(6, min(laenge(d), 30)); blick += (zb - blick) * q; ziel.y += 0.30 * gr * weich(1.1, 0.4, e) }
        default:
            let seite = V3(cos(f.kurs), 0, sin(f.kurs)); ziel = f.pos - vor * (1.25 * gr + 0.3); ziel += seite * (0.72 * gr); ziel.y += 0.34 * gr; blick = f.pos + vor * 3; blick.y += 0.05; fov = s.lauschen ? 40 : 56; if let b = beute { let zb: V3 = f.pos + norm(b - f.pos) * 3; blick = (blick + zb) * 0.5 }
            // Auf dem Ansitz dreht der Stick den Blick
            let g = steuer.x * 2.2, hoch = -steuer.y * 0.8; if abs(steuer.x) + abs(steuer.y) > 0.05 { let c = cos(g), n = sin(g), v = V3(vor.x * c - vor.z * n, 0, vor.x * n + vor.z * c); ziel = f.pos - v * (1.25 * gr + 0.3) + V3(0, 0.34 * gr - hoch * 0.5 * gr, 0); blick = f.pos + v * 3 + V3(0, hoch * 2, 0) }
        }
        kamPos += (f.pos - letztePos) * (f.lage == .flug ? 1 : 0); letztePos = f.pos
        kamPos += (ziel - kamPos) * k; kamBlick += (f.pos - letzterBlick); letzterBlick = f.pos; kamBlick += (blick - kamBlick) * (1 - exp(-dt * 9)); kamFov += (fov - kamFov) * k
        kamPos.y = max(kamPos.y, w.grund(kamPos.x, -kamPos.z, f.pos.y) + 0.22); var auf = norm(V3(0, 1, 0) + V3(cos(f.kurs), 0, sin(f.kurs)) * f.quer * 0.20)
        if let p = probeKamera { kamPos = p.0; kamBlick = p.1; kamFov = p.2; auf = [0, 1, 0] }
        kamera.simdPosition = kamPos; kamera.simdLook(at: kamBlick, up: auf, localFront: [0, 0, -1]); kamera.camera!.fieldOfView = CGFloat(kamFov)
    }
    func tippe(_ p: CGPoint) { tipp = p }
    private func zeige(_ s: Spiel) {
        let f = s.flug, b = s.balz; var n = Stand()
        n.tempo = Int((f.angelegt > 0.5 ? f.v : f.v) * 3.6); n.hoehe = max(0, Int(s.hoeheUeberGrund)); n.steigen = (f.steigen * 10).rounded() / 10; n.puste = (s.puste * 100).rounded() / 100; n.energie = (s.energie * 100).rounded() / 100; n.meldung = s.meldungZeit > 0 ? s.meldung : ""; n.lage = f.lage; n.traegt = s.getragen != nil; n.ziele = s.ziele; n.kurs = (f.kurs * 60).rounded() / 60; n.ort = [f.pos.x.rounded(), -f.pos.z.rounded()]
        n.ruettelt = f.ruetteln > 0.3; n.partnerOrt = b.da(s) ? [b.vogel.pos.x.rounded(), -b.vogel.pos.z.rounded()] : nil; n.horstOrt = s.horst.map { [$0.x, -$0.z] }; n.uhr = s.lauf.uhr; n.tageszeit = s.lauf.name; n.licht = (s.lauf.licht * 20).rounded() / 20; n.deckung = s.deckung; n.hassen = (s.hassen * 50).rounded() / 50; n.gehasst = s.gehasst; n.raffung = s.lauf.raffung
        n.fokusText = s.fokus.map { let t = s.natur.tiere[$0]; return "\(Tierdaten.alle[t.art]!.name) · \(Int(laenge(t.ort - f.pos))) m" + (t.tun == .schlaeft ? " · schläft" : "") }; n.beuteDa = !s.entdeckt.isEmpty; n.bildrate = Int((1 / max(0.002, mittel)).rounded()); n.uebergabe = b.bereit(s); if case .klatschen? = b.jetzt { n.klatschen = true }; n.gepaart = b.gepaart; n.horstDa = s.horst != nil; n.lauscht = s.lauschen; n.landbar = landeZiel != nil; n.stoss = steuer.stoss
        DispatchQueue.main.async { [self] in if stand != n { stand = n } }
    }

    // MARK: Kontrollbilder: fliegt nacheinander mehrere Stellen an und speichert je ein Bild
    private struct Probe { let name: String, art: String, std: Float, dauer: Float, auf: (Szene, Spiel) -> Void, kamera: ((Szene, Spiel) -> (V3, V3, Float))? }
    private var probeKamera: (V3, V3, Float)? = nil, probeHalt = false, probeNr = -1, probeZeit: Float = 0, probeBilder = 0, probeStart: TimeInterval = 0, aufnahme = false
    private static func ort(_ s: Spiel, _ x: Float, _ n: Float, _ h: Float, _ k: Float) { s.flug.pos = V3(x, s.welt.hoehe(x, n) + h, -n); s.flug.kurs = k; s.flug.lage = .flug; s.flug.gamma = 0 }
    private static func setze(_ s: Spiel, _ a: TierArt, _ i: Int, _ x: Float, _ n: Float, _ blick: Float, _ tun: Tier.Tun, _ hoch: Float = 0) {
        let q = s.natur.tiere.indices.filter { s.natur.tiere[$0].art == a }; guard i < q.count else { return }; let k = q[i]; var t = s.natur.tiere[k]
        t.x = x; t.n = n; t.y = s.welt.hoehe(x, n) + hoch; t.blick = blick; t.tun = tun; t.zeit = 99; t.aktiv = true; t.schlag = tun == .schlaeft ? 0 : 1; t.gruppe = 0; t.phase = Float(i) * 0.23 + Float(a.rawValue) * 0.37; t.bau = (x, n); t.weide = -1; t.tempo = 0; s.natur.tiere[k] = t
    }
    private lazy var proben: [Probe] = [
        Probe(name: "flug", art: "maeusebussard", std: 10, dauer: 1.2, auf: { z, s in Szene.ort(s, 5300, 3050, 32, -0.5); z.steuer.schlag = false }, kamera: nil),
        Probe(name: "grube", art: "maeusebussard", std: 11, dauer: 0.6, auf: { z, s in Szene.ort(s, 6690, 3400, 52, -0.98) }, kamera: nil),
        Probe(name: "ort", art: "rotmilan", std: 10, dauer: 0.8, auf: { z, s in Szene.ort(s, 5480, 3800, 55, 0.3) }, kamera: nil),
        Probe(name: "wald", art: "habicht", std: 12, dauer: 0.8, auf: { z, s in Szene.ort(s, 5900, 2500, 60, 2.6) }, kamera: nil),
        Probe(name: "strasse", art: "turmfalke", std: 15, dauer: 0.8, auf: { z, s in Szene.ort(s, 5560, 3600, 14, 0.5) }, kamera: nil),
        Probe(name: "stoss", art: "wanderfalke", std: 10.5, dauer: 3.0, auf: { z, s in Szene.ort(s, 5300, 2900, 420, 0.4); z.steuer.stoss = true; z.steuer.y = 0.6 }, kamera: { z, s in let f = s.flug; return (f.pos + V3(cos(f.kurs), 0.1, sin(f.kurs)) * 1.5 + f.richtung * 0.5, f.pos, 48) }),
        Probe(name: "uhuflug", art: "uhu", std: 20.3, dauer: 1.3, auf: { z, s in Szene.ort(s, 5300, 3050, 22, -0.5); z.steuer.schlag = true }, kamera: { z, s in let f = s.flug, v = V3(sin(f.kurs), 0, -cos(f.kurs)); return (f.pos + v * 2.1 + V3(cos(f.kurs), 0, sin(f.kurs)) * 1.5 - V3(0, 0.45, 0), f.pos, 48) }),
        Probe(name: "uhusitz", art: "uhu", std: 19.6, dauer: 1.5, auf: { z, s in Szene.ort(s, 5230, 2850, 20, 0.9); if let b = s.sitze(s.flug.pos, 60).max(by: { z.revier.laub($0) < z.revier.laub($1) }) { s.flug.pos = b + V3(0, s.art.steh, 0); s.flug.lage = .ansitz; s.flug.v = 0; if let k = s.auswaerts(b) { s.flug.kurs = k } } }, kamera: { z, s in let f = s.flug, v = V3(sin(f.kurs), 0, -cos(f.kurs)); return (f.pos + v * 1.5 + V3(cos(f.kurs), 0.05, sin(f.kurs)) * 0.8 + V3(0, 0.1, 0), f.pos + V3(0, 0.1, 0), 44) }),
        Probe(name: "schlafbaum", art: "uhu", std: 23, dauer: 2.5, auf: { z, s in Szene.ort(s, 5300, 3050, 30, 0) }, kamera: { z, s in let t = s.natur.tiere.filter { $0.aktiv && $0.tun == .schlaeft }.min { laenge($0.ort - s.flug.pos) < laenge($1.ort - s.flug.pos) }?.ort ?? s.flug.pos; s.flug.pos = t + V3(6, 1, 9); s.flug.v = 0.1; return (t + V3(1.9, 0.5, 1.7), t + V3(0, 0.15, 0), 50) }),
        Probe(name: "tiere", art: "maeusebussard", std: 10, dauer: 0.1, auf: { z, s in let w0 = z.weiden.filter { $0.zahl > 0 && $0.r > 30 && $0.enthaelt($0.mitte.x, $0.mitte.y, rand: 12) }.min { hypot($0.mitte.x - 5150, $0.mitte.y - 3250) < hypot($1.mitte.x - 5150, $1.mitte.y - 3250) }!.mitte; z.schau = w0; Szene.ort(s, w0.x, w0.y, 9, 0); let x: Float = w0.x, n: Float = w0.y; for (i, e) in ([(.igel, -1.3), (.ratte, -0.75), (.hoernchen, -0.25), (.sperling, 0.15), (.lerche, 0.45), (.feldmaus, 0.7), (.kroete, 0.95), (.regenwurm, 1.15), (.wespennest, 1.6)] as [(TierArt, Float)]).enumerated() { Szene.setze(s, e.0, 0, x + e.1, n + 1.9 - Float(i % 2) * 0.25, 1.2, e.0 == .igel || e.0 == .ratte ? .erstarrt : .frisst) }; Szene.setze(s, .aas, 0, x - 1.2, n + 4, 1.4, .frisst); Szene.setze(s, .bussard, 0, x + 1.5, n + 6, 1.9, .kreist, 2.0); Szene.setze(s, .schwalbe, 0, x - 0.6, n + 3, 1.2, .fliegt, 0.9) }, kamera: { z, s in let y = s.welt.hoehe(z.schau.x, z.schau.y); return (V3(z.schau.x, y + 0.62, -z.schau.y), V3(z.schau.x, y + 0.22, -z.schau.y - 2.2), 62) }),
        Probe(name: "rhein", art: "fischadler", std: 9, dauer: 0.8, auf: { z, s in Szene.ort(s, 9430, 5760, 26, 0.2) }, kamera: nil),
        Probe(name: "dach", art: "turmfalke", std: 17, dauer: 5.5, auf: { z, s in Szene.ort(s, 5480, 3960, 22, 0.1); var q: V3? = nil; for i in 0..<900 { let a = 5440 + Float(i % 30) * 4, b = 4000 + Float(i / 30) * 4; if let d = s.welt.gebaeude?.dach(a, b), d > s.welt.hoehe(a, b) + 6 { q = V3(a, d, -b); break } }; if let p = q { s.landen(p) } }, kamera: nil),
        Probe(name: "balz", art: "rotmilan", std: 11, dauer: 4, auf: { z, s in Szene.ort(s, s.balz.mitte.x, -s.balz.mitte.z, 75, 1); for _ in 0..<(60 * 14) { if s.balz.schritt == 0 { s.rufen() }; s.steuer = Steuer(x: 0.3, schlag: s.hoeheUeberGrund < 70); s.schritt(1 / 60) }; z.steuer.x = 0.25; print("BALZ", s.balz.stand, laenge(s.balz.vogel.pos - s.flug.pos)) }, kamera: nil),
        Probe(name: "nacht", art: "waldkauz", std: 22.3, dauer: 0.8, auf: { z, s in Szene.ort(s, 5480, 3720, 18, 0.5) }, kamera: nil),
        Probe(name: "tempo", art: "maeusebussard", std: 10, dauer: 4, auf: { z, s in Szene.ort(s, 5150, 3250, 25, 0.55); z.steuer.schlag = true; z.steuer.x = 0.2 }, kamera: nil)
    ]
    private func probe(_ s: Spiel, _ r: SCNSceneRenderer, _ dt: Float) {
        guard demo == "alle" else { if demo == "flug", vorschau { vorschau = false; pause = false; Szene.ort(s, 5300, 3050, 32, -0.5) }; return }
        if aufnahme || artLaedt { return }; probeZeit += dt; probeBilder += 1
        let fertig = probeNr >= 0 && probeZeit > proben[probeNr].dauer + 0.5
        if probeNr >= 0, !fertig { let p = proben[probeNr]; probeHalt = probeZeit > p.dauer; probeKamera = p.kamera?(self, s); return }
        if fertig {
            let p = proben[probeNr]; print("PROBE \(p.name) Bilder/s \(Double(probeBilder) / max(0.01, CACurrentMediaTime() - probeStart)) Ort \(s.flug.pos) v \(s.flug.v) agl \(s.hoeheUeberGrund) \(s.meldung)"); aufnahme = true
            DispatchQueue.main.async { [self] in if let v = sicht, let d = v.snapshot().jpegData(compressionQuality: 0.85) { let u = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(String(format: "%02d_", probeNr) + p.name + ".jpg"); try? d.write(to: u) }; probeWeiter() }
        } else { aufnahme = true; DispatchQueue.main.async { self.probeWeiter() } }
    }
    private func probeWeiter() {
        probeNr += 1; guard probeNr < proben.count else { print("PROBEN FERTIG"); return }; let p = proben[probeNr]; vorschau = false; pause = false; steuer = Steuer()
        func los() { let s = spiel!; s.lauf.stunde = p.std; for i in s.natur.tiere.indices { s.natur.tiere[i].aktiv = false; s.natur.tiere[i].zeit = 0 }; p.auf(self, s); revier.graeserVorab(s.flug.pos); revier.aktualisiere(s.flug.pos, agl: s.hoeheUeberGrund); kameraSetzen(); probeKamera = nil; probeHalt = false; probeZeit = 0; probeBilder = 0; probeStart = CACurrentMediaTime(); aufnahme = false }
        if artId != p.art { waehle(p.art); func warte() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { if self.artLaedt { warte() } else { los() } } }; warte() } else { los() }
    }
}
