import SwiftUI
import Metal
import QuartzCore
import simd

/// Alles, was die Anzeige braucht, in einem Wert: aendert sich nichts, wird nichts neu gezeichnet
struct Stand: Equatable {
    var tempo = 0, hoehe = 0, steigen: Float = 0, puste: Float = 1, energie: Float = 1, meldung = "", lage = Lage.flug, traegt = false, ziele: [Ziel] = []
    var kurs: Float = 0, ort = SIMD2<Float>(0, 0), ruettelt = false, partnerOrt: SIMD2<Float>? = nil, horstOrt: SIMD2<Float>? = nil, brutOrte: [SIMD2<Float>] = [], uhr = "", tageszeit = "", datum = "", wetterbild = "", licht: Float = 1, deckung: Float = 0, hassen: Float = 0, gehasst = false, raffung: Float = 1
    var fokusText: String? = nil, beuteDa = false, bildrate = 0, uebergabe = false, klatschen = false, gepaart = false, horstDa = false, sammelt = false, scharrt = false, stoff = false, lauscht = false, landbar = false, versteckbar = false, depot = false, zieht = false, junge: [Float] = [], verletzt: Float = 0, grafik: Float = 0, rechnen: Float = 0, schaerfe = 100, abfliegen = false, stoss = false
}

/// Verbindet Spielkern, Zeichenmaschine und Anzeige
final class Szene: NSObject, ObservableObject {
    @Published var bereit = false
    @Published var fortschritt: Float = 0
    @Published var ladeText = "Revier wird geladen"
    @Published var artId = "maeusebussard"
    @Published var artLaedt = false
    @Published var stand = Stand()
    var spiel: Spiel!, revier: Landschaft!, steuer = Steuer(), pause = false
    /// Startbild: der gewaehlte Vogel sitzt auf einem Pfahl und die Kamera umkreist ihn
    var vorschau = true
    private var vogel: Vogel!, partner: Vogel!, himmel = Himmel(), luftbild = Luftbild(), waldnah: Float = -1, tiere: Tierdarsteller!, schar = Vogelschar(), marken = Marken(), strasse: Verkehrsbild!, verkehr: Verkehr!, zeichner: Zeichner!, weiden: [Weide] = [], markenAlpha: [Int: Float] = [:], letzteZeit: TimeInterval = 0, zeit: Float = 0, anzeigeZeit: TimeInterval = 0
    /// Bildschirmgroesse in Punkten der Anzeige
    private var flaeche = SIMD2<Int>(0, 0), blickJetzt = Blick(ort: V3(0, 0, 0), ziel: V3(0, 0, -1), auf: V3(0, 1, 0), fov: 60, seiten: 1.33), auf = V3(0, 1, 0), fluegelwind: Float = 0
    private var kamPos = V3(0, 0, 0), kamBlick = V3(0, 0, 0), kamFov: Float = 60, letztePos = V3(0, 0, 0), letzterBlick = V3(0, 0, 0), erregt: Float = 0
    private var schau = SIMD2<Float>(0, 0), tipp: SIMD2<Float>? = nil, landeZiel: Sitz? = nil, landeZeit: Float = 0, ringOrt = V3(0, 0, 0), ringDa: Float = 0, pfahl = V3(0, 0, 0), warm = 0
    let ton = Ton()
    weak var sicht: MetalSicht?
    let demo: String? = { let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-demo"), i + 1 < a.count { return a[i + 1] }; return nil }()
    /// 60 oder 120 Bilder je Sekunde, bleibt gespeichert
    @Published var bilderZiel: Int = UserDefaults.standard.object(forKey: "bilder") == nil ? (UIScreen.main.maximumFramesPerSecond > 60 ? 120 : 60) : UserDefaults.standard.integer(forKey: "bilder") { didSet { UserDefaults.standard.set(bilderZiel, forKey: "bilder"); sicht?.bilderZiel = bilderZiel; stufe = gemerkteStufe; ruhe = 4; stufeSetzen(stufe) } }
    /// Zuletzt gefundene Guetestufe je Bildrate; 120 Bilder beginnen mit leicht verringerter Aufloesung
    private var gemerkteStufe: Int { get { let k = "guete3_\(bilderZiel)"; return UserDefaults.standard.object(forKey: k) == nil ? (bilderZiel == 120 ? 1 : 0) : UserDefaults.standard.integer(forKey: k) } set { UserDefaults.standard.set(newValue, forKey: "guete3_\(bilderZiel)") } }

    override init() {
        super.init(); Startspur.beginne(); let gemerkt = UserDefaults.standard.string(forKey: "art") ?? "maeusebussard", wahl = Art.mit(demo != nil ? "maeusebussard" : gemerkt)
        DispatchQueue.global(qos: .userInitiated).async { [self] in lade(wahl) }
    }
    private func melde(_ p: Float, _ t: String) { Startspur.setze(t); DispatchQueue.main.async { self.fortschritt = p; self.ladeText = t } }
    private func lade(_ wahl: Art) {
        let t0 = Date(), w = Welt(hoehe: Lader.roh("hoehe"), land: Lader.roh("land")), wd = Weide.lies(Lader.roh("zaun")), r = Landschaft(welt: w); weiden = wd; melde(0.03, "Zeichenwege werden übersetzt"); let z = Zeichner(); z.tal = Lader.roh("tal").withUnsafeBytes { Array($0.bindMemory(to: Float.self).prefix(1408)) }; himmel.lade()
        print("LADE Zeichner", Date().timeIntervalSince(t0)); let bauten = Bauten(Lader.roh("bau")); w.bauten = bauten; w.gebaeude = r.gebaeude(bauten.fein); r.baue { p, t in print("LADE", t, Date().timeIntervalSince(t0)); self.melde(0.06 + p * 0.66, t) }; melde(0.74, "Tiere kommen ins Revier")
        var l = Leser(Lader.roh("maus")); let np = l.u32(), ni = l.u32(), a = l.feld(Float.self, np * 3), n = l.feld(Float.self, np * 3), u = l.feld(Float.self, np * 2), fe = l.feld(Float.self, np * 3), i = l.feld(UInt32.self, ni); var m = Netz()
        for k in 0..<np { m.p.append([-a[k * 3], a[k * 3 + 2], a[k * 3 + 1]]); m.n.append([-n[k * 3], n[k * 3 + 2], n[k * 3 + 1]]); m.uv.append([u[k * 2], 1 - u[k * 2 + 1]]); m.f.append([fe[k * 3], fe[k * 3 + 1], fe[k * 3 + 2], 1]) }; m.i = i
        let vb = Verkehrsbild(welt: w), vk = Verkehr(netz: Strassennetz(Lader.roh("strassen")), welt: w); print("LADE Verkehr", Date().timeIntervalSince(t0))
        let td = Tierdarsteller(maus: Tiergestalt("maus", m, tafel: Grafik.bild("maus"))); melde(0.80, "Federn werden sortiert")
        let s = neuesSpiel(w, r, wahl); td.greifeAnlegen(s.natur.tiere); let form = Vogelform.fuer(wahl.id, fein: true), v = Vogel(form, sitzt: true), p = Vogel(form, sitzt: false, saat: 23); print("LADE fertig", Date().timeIntervalSince(t0)); melde(0.90, "Letzter Blick ins Revier")
        DispatchQueue.main.async { [self] in revier = r; tiere = td; strasse = vb; verkehr = vk; marken.linien = r.linien; marken.verkehr = vb; einsetzen(s, v, p); kameraSetzen(); pause = demo == nil; zeichner = z }
    }
    private func neuesSpiel(_ w: Welt, _ r: Landschaft, _ a: Art) -> Spiel {
        let s = Spiel(welt: w, art: a, weiden: weiden), kg = a.masse; s.sitze = { [weak r, weak s] p, d in
            guard let r = r else { return [] }; var a = r.sitze(p, d, kg: kg); if let n = s?.nest, laenge(n.ort - p) < d { a.append(Sitz(p: n.ort, ort: .nest)) }; if let id = s?.art.id { for h in r.hoehlen(p, d) where h.passt(id) && laenge(h.p - p) < d { a.append(Sitz(p: h.p, kurs: h.kurs, ort: .hoehle)) } }; if s?.art.brut == .feldgehoelz { for q in r.altnester(p, d) { a.append(Sitz(p: q, ort: .nest)) } }; return a }
        s.altnester = { [weak r] p, d in r?.altnester(p, d) ?? [] }; s.natur.baumSitze = { [weak r] p, d in r?.schlafaeste(p, d) ?? [] }; s.natur.ansitze = { [weak r] p, d in r?.sitze(p, d, kg: 0.3) ?? [] }; s.natur.hoehlen = r.hoehlen.values.flatMap { $0 }.sorted { $0.p.x < $1.p.x }; s.natur.besiedle(s.flug.pos); s.laub = { [weak r] p in r?.laub(p) ?? 0 }
        s.leitung = { [weak r] a, b in r?.linien.draht(a, b) ?? false }; s.autos = { [weak self] p in self?.verkehr?.nahe(p, 12) ?? [] }; return s
    }
    private func einsetzen(_ s: Spiel, _ v: Vogel, _ p: Vogel) {
        v.bewegung.bueck = v.form.bueck; v.bewegung.luftgriff = v.form.luftgriff; zupferAlt = s.zupfer; gepacktAlt = s.gepackt; jahrAnlegen(s); s.chronik = chronik; if demo == nil, let b = Szene.lies("stand_\(s.art.id)"), let z = try? JSONDecoder().decode(Spielstand.self, from: b) { s.spielstand = z }; s.letzterOrt = s.flug.pos; verlorenAlt = s.verloren.nr; gespienAlt = s.gespieen; spiel = s; vogel = v; partner = p; schar.voegel = [v, p] + tiere.voegel; artId = s.art.id; markenAlpha = [:]; steuer = Steuer(); landeZiel = nil
        (pfahl, schauKurs, schauFrei) = schauplatz(s); drehung = schauFrei ? 0.6 : 0.9; drehWeg = 0
    }
    /// Jahreszeit, in der das Revier gerade steht; gilt fuer alle Arten und bleibt gespeichert
    @Published private(set) var jahreszeit = "Frühling"
    private func jahrAnlegen(_ s: Spiel) {
        let d = UserDefaults.standard; if demo == nil { s.lauf.jahrtag = d.object(forKey: "jahrtag") == nil ? 121 : d.float(forKey: "jahrtag"); s.lauf.laeuft = d.object(forKey: "jahrlaeuft") == nil || d.bool(forKey: "jahrlaeuft") }
        s.lauf.stunde = s.art.nachtaktiv ? s.lauf.untergang - 0.25 : max(8.6, s.lauf.aufgang + 0.7); s.wetter = demo == nil ? Wetter.beginn(s.lauf, saat: Int(s.lauf.jahrtag) + Int(Date().timeIntervalSince1970 / 600) % 997) : Wetter(); if demo == "winter" { s.lauf.jahrtag = 18; s.wetter.schneedecke = 1; s.wetter.decke = 0.2 }; if demo == "sammlung" { chronik = Chronik(); for (k, f) in Federmass.federn("maeusebussard").enumerated() where k % 3 != 1 { _ = chronik.feder("maeusebussard", f.name, ort: "im Wald", tag: "12. August") } }; if demo == "herbst" { s.lauf.jahrtag = 296; s.lauf.stunde = 9.4; s.wetter.nebel = 0.8 }; let n = s.lauf.jahreszeit; if n != jahreszeit { DispatchQueue.main.async { self.jahreszeit = n } }
    }
    /// Ob nach jeder Nacht ein Stueck Jahr vergeht oder die gewaehlte Jahreszeit bleibt
    func jahrLaeuft(_ an: Bool) { UserDefaults.standard.set(an, forKey: "jahrlaeuft"); spiel?.lauf.laeuft = an }
    func stelleJahr(_ tag: Float) { UserDefaults.standard.set(tag, forKey: "jahrtag"); if let s = spiel { jahrAnlegen(s) } }
    /// Regen, Schnee, Laub und Licht rund um die Kamera
    private func inDerLuft(_ s: Spiel, _ dt: Float) {
        var w: Float = 0; for d in [SIMD2<Float>(0, 0), [13, 4], [-9, 11], [3, -14], [-14, -6]] { let b = s.welt.boden(kamPos.x + d.x, -kamPos.z + d.y); if b == .wald { w += 0.2 } else if b == .obst || b == .gebuesch { w += 0.1 } }; waldnah = waldnah < 0 ? w : waldnah + (w - waldnah) * min(1, max(dt, 0.01) * 1.5); let tau = himmel.werte.luft.z
        luftbild.hoehe = revier.hoeheTex; luftbild.stelle(s.lauf, s.wetter, wind: s.welt.wind, wald: waldnah, tief: kamPos.y - s.welt.hoehe(kamPos.x, -kamPos.z), sonne: s.lauf.sonne.y, tau: tau)
    }
    private var schauKurs: Float = 0.6, schauFrei = true, drehung: Float = 0.9, drehWeg: Float = 0, drehRuhe: Float = 9
    /// Ein typischer Ansitz fuer jede Art: Felsnische, Falkenkasten, Kirchturm, Baumhoehle, Waldrand oder Weidepfahl. `frei`: die Kamera kann ganz herum
    private func schauplatz(_ s: Spiel) -> (V3, Float, Bool) {
        let f = s.flug.pos, b = s.welt.bauten, id = s.art.id; func nah(_ l: [Sitz], _ x: Float, _ n: Float) -> Sitz? { l.min { hypot($0.p.x - x, $0.p.z + n) < hypot($1.p.x - x, $1.p.z + n) } }
        // Auf einem freien Ast zeigt die Brust ins Licht, nicht in den Schatten
        func zurSonne(_ k: Float) -> Float { let l = s.lauf.sonne, a = atan2(l.x, -l.z); return cos(k - a) < 0 ? k + .pi : k }
        switch id {
        case "uhu": if let q = nah(b?.nischen ?? [], 6420, 3550), let k = q.kurs { return (q.p, k, false) }
        case "wanderfalke": if let q = b?.kaesten.first(where: { $0.ort == .falken }), let k = q.kurs { return (q.p, k, false) }
        case "schleiereule": if let l = b?.luken.min(by: { laenge($0.aussen - f) < laenge($1.aussen - f) }) { return (l.aussen, atan2(l.hinaus.x, -l.hinaus.z), false) }
        case "steinkauz", "waldkauz", "raufusskauz", "sperlingskauz", "habichtskauz": if let h = s.natur.hoehlen.filter({ $0.passt(id) }).min(by: { laenge($0.p - f) < laenge($1.p - f) }) { return (h.p, h.kurs, false) }
        case "fischadler": let l = revier.sitze(V3(f.x, s.welt.hoehe(f.x, -f.z) + 8, f.z), 420, kg: 1.5).filter { $0.ort == .ast }; if let q = l.min(by: { laenge($0.p - f) + 60 * revier.laub($0.p) < laenge($1.p - f) + 60 * revier.laub($1.p) }) { return (q.p, zurSonne(q.kurs ?? 2.5), true) }
        case "habicht", "sperber", "waldohreule", "wespenbussard", "merlin": let l = revier.sitze(V3(5900, s.welt.hoehe(5900, 2500) + 9, -2500), 70, kg: s.art.masse).filter { $0.ort == .ast }; if let q = l.min(by: { revier.laub($0.p) < revier.laub($1.p) }) { return (q.p, zurSonne(q.kurs ?? 2.5), true) }
        default: break
        }
        return (revier.linien.sitze(f, 240).first { $0.y - s.welt.hoehe($0.x, -$0.z) < 2 } ?? V3(f.x, s.welt.hoehe(f.x, -f.z), f.z), 2.5, true)
    }
    /// Auf dem Startbild dreht man sich mit dem Finger um den Vogel
    func drehe(_ weg: CGFloat) { let w = Float(weg); drehung -= (w - drehWeg) * 0.008; drehWeg = w; drehRuhe = 0 }
    func drehenEnde() { drehWeg = 0 }

    // MARK: Speichern
    private(set) var chronik = Szene.lies("chronik").flatMap { try? JSONDecoder().decode(Chronik.self, from: $0) } ?? Chronik()
    private static func datei(_ n: String) -> URL { let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]; return d.appendingPathComponent(n + ".json") }
    private static func lies(_ n: String) -> Data? { try? Data(contentsOf: datei(n)) }
    private var sicherUhr: Float = 0
    /// Lebenslauf, Sammlung und der Stand dieser Art bleiben auf dem Geraet
    func sichere() {
        guard let s = spiel, demo == nil else { return }; chronik = s.chronik; if let b = try? JSONEncoder().encode(chronik) { try? b.write(to: Szene.datei("chronik"), options: .atomic) }; if let b = try? JSONEncoder().encode(s.spielstand) { try? b.write(to: Szene.datei("stand_" + s.art.id), options: .atomic) }
    }

    // MARK: Brut, Funde, Mauser und Gewoelle im Bild
    private var verlorenAlt = 0, gespienAlt = 0, fallend: [(ort: V3, zeit: Float, art: String, lang: Float, grund: Float)] = [], ballen: [(ort: V3, zeit: Float, grund: Float)] = []
    private func lebensbild(_ s: Spiel, _ dt: Float) {
        tiere.frei.removeAll(keepingCapacity: true); tiere.schnee = s.wetter.schneedecke; guard !vorschau else { return }; let f = s.flug; func yaw(_ k: Float) -> simd_quatf { simd_quatf(angle: -k, axis: [0, 1, 0]) }; func nick(_ w: Float) -> simd_quatf { simd_quatf(angle: w, axis: [1, 0, 0]) }
        sicherUhr += dt; if sicherUhr > 25 { sicherUhr = 0; sichere() }
        if let q = s.familie, let n = s.nest, s.art.brut != .hoehle, s.art.brut != .obstbaum, laenge(n.ort - kamPos) < 260 {
            let R: Float = n.plan?.radius ?? 0.26 * klemme(s.art.spannweite, 0.5, 1.4), l: Float = 0.049 * pow(s.art.spannweite, 0.65) * (s.art.eule ? 0.90 : 1), sitztSie = s.balz.nestplatz != nil && s.balz.vogel.lage == .ansitz
            for k in 0..<q.eier { let w = Float(k) * 2.4 + 0.5, r: Float = q.eier == 1 ? 0 : l * (k < 5 ? 0.66 : 0.30); tiere.lege(Kueken.ei(q.d.ei, k % 3), n.ort + V3(cos(w) * r, l * 0.40 + 0.004, sin(w) * r), yaw(w * 1.7), l) }
            let im = q.imNest; for (o, k) in im.enumerated() {
                let j = q.jungen[k], a = j.alter / q.d.nest, st = a < 0.36 ? 0 : 1, h: Float = 0.37 * s.art.spannweite * Familie.gross(a); if sitztSie, a < 0.2 { continue }
                let w = Float(o) / Float(max(1, im.count)) * 6.283 + 0.6, r: Float = max(h * 0.34, min(R * 0.72, h * 0.30 + 0.30 * s.art.steh)), p = n.ort + V3(cos(w) * r, 0.004, sin(w) * r), e = Float(j.saat % 97) / 97, bett = j.bettelt, zu = f.pos - p, nah = laenge(zu) < 30
                let schaut: Float = nah ? atan2(zu.x, -zu.z) : w + 1.57 + 0.7 * sin(zeit * 0.23 + e * 9), kurs: Float = schaut + 0.10 * sin(zeit * 1.3 + e * 20) * bett, wipp: Float = bett * 0.018 * h * abs(sin(zeit * 8 + e * 7)), ort = p + V3(0, wipp, 0), frisst = q.fuettert == k && s.mahl != nil
                let offen = frisst || (bett > 0.4 && sin(zeit * 6.5 + e * 11) > -0.35), muede: Float = weich(0.45, 0.1, bett) * weich(0.1, 0.6, sin(zeit * 0.11 + e * 6)); tiere.lege(Kueken.rumpf(s.art, st), ort, yaw(kurs) * nick(0.06 * sin(zeit * 2 + e * 5) * bett), h)
                let heben: Float = frisst ? 0.25 : bett * (0.50 + 0.16 * sin(zeit * 8 + e * 7)) - 0.55 * muede, dreh: Float = (1 - bett) * 0.6 * sin(zeit * 0.5 + e * 13); tiere.lege(Kueken.kopf(s.art, st, offen: offen), ort + yaw(kurs).act(V3(0, 0.56 * h, -0.03 * h)), yaw(kurs + dreh) * nick(heben), h)
            }
        }
        // Mauserfedern und Gewoelle unter den Schlafplaetzen
        for q in s.funde where laenge(q.ort - kamPos) < 60 { let a = Art.mit(q.art); if case .feder(let n) = q.was { tiere.lege(Kueken.feder(q.art), q.ort + V3(0, 0.012, 0), yaw(q.blick), Federmass.lang(q.art, n) / 1000) } else { tiere.lege(Kueken.gewoelle, q.ort, yaw(q.blick), 0.050 * pow(a.spannweite, 0.6)) } }
        // Die eigene Feder trudelt herab, das eigene Gewoelle faellt vom Ansitz
        if s.verloren.nr != verlorenAlt { verlorenAlt = s.verloren.nr; fallend.append((f.pos - f.richtung * 0.3, 0, s.art.id, Federmass.lang(s.art.id, s.verloren.feder) / 1000, 0)); if fallend.count > 8 { fallend.removeFirst() } }
        for k in fallend.indices { var q = fallend[k]; let g = s.welt.grund(q.ort.x, -q.ort.z, q.ort.y) + 0.012; if q.ort.y > g { q.zeit += dt; q.ort += V3(0.35 * sin(q.zeit * 2.3), -0.75 - 0.25 * sin(q.zeit * 4.6), 0.30 * cos(q.zeit * 1.9)) * dt + s.welt.wind * (0.5 * dt); q.ort.y = max(q.ort.y, g); tiere.lege(Kueken.feder(q.art), q.ort, simd_quatf(angle: q.zeit * 2.6, axis: [0, 1, 0]) * nick(0.5 * sin(q.zeit * 4.6)), q.lang) } else { tiere.lege(Kueken.feder(q.art), q.ort, simd_quatf(angle: q.zeit * 2.6, axis: [0, 1, 0]), q.lang) }; fallend[k] = q }
        if s.gespieen != gespienAlt { gespienAlt = s.gespieen; ballen.append((vogel.schnabel, 0, 0)); if ballen.count > 10 { ballen.removeFirst() } }
        for k in ballen.indices { var q = ballen[k]; let g = s.welt.grund(q.ort.x, -q.ort.z, q.ort.y); if q.ort.y > g { q.zeit += dt; q.ort.y = max(g, q.ort.y - 9.8 * q.zeit * dt) }; ballen[k] = q; tiere.lege(Kueken.gewoelle, q.ort, yaw(Float(k) * 2.1) * nick(q.ort.y > g ? q.zeit * 5 : 0), 0.050 * pow(s.art.spannweite, 0.6)) }
    }
    private func kameraSetzen() { let f = spiel.flug; kamPos = f.pos - f.richtung * 2.7 * gross + [0, 0.8 * gross, 0]; kamBlick = f.pos; letztePos = f.pos; letzterBlick = f.pos }
    private var gross: Float { 0.16 + spiel.art.spannweite / 1.46 }
    /// Art wechseln: neues Spiel im selben Revier
    func waehle(_ id: String) {
        guard bereit, id != artId, !artLaedt else { return }; let a = Art.mit(id), r = revier!; artLaedt = true; if demo == nil { UserDefaults.standard.set(id, forKey: "art") }
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let s = neuesSpiel(r.welt, r, a), form = Vogelform.fuer(a.id, fein: true), v = Vogel(form, sitzt: true), p = Vogel(form, sitzt: false, saat: 23); tiere.greifeAnlegen(s.natur.tiere)
            DispatchQueue.main.async { [self] in
                einsetzen(s, v, p); kameraSetzen(); artLaedt = false
            }
        }
    }
    func losfliegen() { vorschau = false; pause = false; kameraSetzen() }
    // MARK: Schleife
    /// Ein Bild rechnen und zeichnen. Laeuft auf dem Zeichenfaden, getaktet vom Bildschirm
    func bild(_ t: TimeInterval, _ ziel: @escaping () -> CAMetalDrawable?, foto: ((MTLTexture) -> Void)? = nil) {
        guard let s = spiel, let z = zeichner, vogel != nil, flaeche.x > 0 else { letzteZeit = t; return }; let roh = t - letzteZeit; letzteZeit = t
        z.warte(); let anfang = CACurrentMediaTime(); if !bereit { aufwaermen(s, z, ziel); return }
        let dt = pause ? 0 : Float(min(0.05, max(0, roh))) * lupe, echt = Float(min(0.05, max(0, roh))); let langsam: Float = Einstellungen.da.w.zeitlupe && !vorschau && s.zugriff != nil ? 0.28 : 1; lupe += (langsam - lupe) * min(1, echt * (langsam < 1 ? 14 : 5)); zeit += echt; if roh > 0, roh < 1 { mittel += (Float(roh) - mittel) * 0.04 }; if demo == nil { regle(echt) } else { probe(s, echt) }
        if !vorschau { s.steuer = steuer; s.steuer.gang = gangInWelt(); if dt > 0, !probeHalt { let n = max(1, Int((dt / 0.0125).rounded(.up))); for _ in 0..<n { s.schritt(dt / Float(n)) } } }
        stelle(s, vorschau ? echt : dt, echt); if !vorschau { ton.wetter(regen: pause ? 0 : s.wetter.regen, wind: pause ? 0 : s.wetter.wind); ton.mische(s.flug, s.art); if dt > 0 { ton.stimmen(s, dt) } }
        male(z, ziel); rechenzeit += (Float((CACurrentMediaTime() - anfang) * 1000) - rechenzeit) * 0.05; if t - anzeigeZeit > 0.08 { anzeigeZeit = t; zeige(s) }
    }
    private var teile: [Zeichenbar] { [schar, tiere, strasse, revier, himmel, luftbild, marken] }
    private func rahmen() -> Rahmen { var r = himmel.werte; r.kamera.w = zeit.truncatingRemainder(dividingBy: 3600); r.stufen = [SIMD4(10, 36, 120, 900), SIMD4(10, 34, 110, 800), SIMD4(9, 32, 100, 700), SIMD4(9, 30, 90, 600), SIMD4(8, 28, 80, 500), SIMD4(8, 26, 70, 420)][stufe]; r.vogel = SIMD4(vogel.bewegung.ort - blickJetzt.ort, fluegelwind); r.baum = revier.baumWerte; r.baum.z = 0.45 + 1.9 * spiel.wetter.wind; let ueber: Float = kamPos.y - spiel.welt.hoehe(kamPos.x, -kamPos.z), boden: Float = weich(26, 9, ueber); let dunkel: Float = max(0, waldnah) * boden, laub: Float = 0.3 + 0.7 * spiel.lauf.laub, heller: Float = 1 + 0.42 * dunkel * laub; r.lichtFarbe.w *= heller; let nest: V3 = spiel.nest.map { $0.ort - blickJetzt.ort } ?? V3(9999, 0, 0); r.glut.w = nest.x; r.wolke.w = nest.y; r.wolkenSchatten.w = nest.z; return r }
    private func male(_ z: Zeichner, _ ziel: @escaping () -> CAMetalDrawable?) { let g = bildGroesse(); var d: CAMetalDrawable?; z.bild(blickJetzt, rahmen(), teile, breite: g.x, hoehe: g.y, hole: { d = ziel(); return d?.texture }, zeige: { c in if let q = d { c.present(q) } }) }
    /// Bildpunkte, in denen gerechnet wird; der Bildschirm vergroessert weich auf seine volle Aufloesung
    func bildGroesse() -> SIMD2<Int> { let k = Szene.schaerfe[stufe]; return SIMD2(Int(Float(flaeche.x) * k) / 8 * 8, Int(Float(flaeche.y) * k) / 8 * 8) }
    func groesse(_ w: Int, _ h: Int) { flaeche = SIMD2(w, h) }
    private func blicke(_ ort: V3, _ ziel: V3, _ auf: V3, _ fov: Float) { blickJetzt = Blick(ort: ort, ziel: ziel, auf: auf, fov: fov, seiten: Float(flaeche.x) / Float(max(1, flaeche.y))) }
    private func stelle(_ s: Spiel, _ dt: Float, _ echt: Float) {
        let b = s.balz; var f = s.flug; if vorschau { f = Flug(pos: pfahl + V3(0, s.art.steh, 0), kurs: schauKurs); f.steh = s.art.steh; f.lage = .ansitz }
        // Beute unter den Fuessen: am Boden, auf dem Dach oder im Nest steht der Vogel auf ihr, ueber einem Ast haengt sie herab
        let beute = vorschau || !s.traegtBeute ? nil : s.getragen.map { s.natur.tiere[$0] }, kg = beute?.kg ?? 0, haengt = f.lage == .flug || f.lage == .ansitz && [.ast, .pfahl, .scheune].contains(s.sitzt) && s.mahl == nil, stoff = !vorschau && s.getragen != nil && beute == nil
        let hubSoll: Float = beute == nil || f.lage == .flug || beute!.art == .wabe ? 0 : Schlaff.dicke(kg) * (haengt ? 0.45 : 1); hub += (hubSoll - hub) * min(1, dt * 8); if f.lage != .flug { f.pos.y += hub }
        erregt += ((vorschau ? weich(-0.2, 0.6, sin(zeit * 0.5)) : s.gehasst ? 1 : b.erregt) - erregt) * min(1, echt * 3)
        let blick = s.fokus.map { s.natur.tiere[$0].ort } ?? (f.lage != .flug && b.da(s) && laenge(b.vogel.pos - f.pos) < 40 && !vorschau ? b.vogel.pos : nil), da = b.da(s) && !vorschau && laenge(b.vogel.pos - kamPos) < 1300
        let h = vogel.bewegung.schritt(f, dt, erregt: erregt, ziel: vorschau ? (sin(zeit * 0.42 + 1.2) > -0.25 ? kamPos : nil) : blick, mantelt: f.lage == .boden && s.getragen != nil && !vorschau, ruft: weich(0.6, 1, b.erregt) * (f.lage == .flug ? 0 : 1), traegt: beute != nil ? min(1, 0.30 + 1.6 * kg / s.art.masse) : stoff ? 0.35 : 0, picken: vorschau || f.lage == .flug ? nil : pickt(s), luftmahl: vorschau ? 0 : s.luftmahl); vogel.sichtbar = true; partner.sichtbar = da; partner.gross = b.groesse; let boe: Float = 0.10 + 0.55 * s.wetter.wind; vogel.wind = boe + (f.lage == .flug ? 0.9 * weich(8, 45, f.v) : 0); partner.wind = boe + (b.vogel.lage == .flug ? 0.25 : 0); for v in tiere.voegel { v.wind = boe + 0.15 }
        if da { let h2 = partner.bewegung.schritt(b.vogel, dt, erregt: max(b.erregt, 0.0), ziel: f.pos, mantelt: false), v = vogel!, p = partner!; DispatchQueue.concurrentPerform(iterations: 2) { $0 == 0 ? v.rechne(h) : p.rechne(h2) } } else { vogel.rechne(h) }
        fluegelwind += ((f.lage == .flug && !vorschau ? f.schlagKraft * weich(4, 1, s.hoeheUeberGrund) : 0) - fluegelwind) * min(1, echt * 6); kameraFuehren(vorschau ? echt : dt, s, f); himmel.stelle(s.lauf, s.wetter, nass: vorschau ? 0 : s.gefieder, eule: s.art.eule); inDerLuft(s, echt); nester(s); lebensbild(s, probeHalt ? 0 : dt); tiere.stelle(s.natur.tiere, kamPos, zeit: zeit, dt: probeHalt ? 0 : dt, fang: vogel.fang(stoff ? 0.02 : kg), kurs: f.kurs, blick: f.pos, haengt: haengt, hub: hub, mahl: s.mahl, schnabel: vogel.schnabel); schar.voegel = [vogel, partner] + tiere.voegel; rupfung(s, f, echt)
        strassenleben(s, dt); marken.liste.removeAll(keepingCapacity: true); guard !vorschau else { return }; markiere(s, dt); landeplatz(s, echt); let puls: Float = 0.5 + 0.25 * sin(zeit * 3)
        for q in s.funde where q.gesehen { let d = laenge(q.ort - kamPos); if d < 55 { marken.liste.append(.init(ort: q.ort + V3(0, 0.05, 0), gross: max(0.16, d * tan(kamFov * .pi / 360) * 0.035), farbe: SIMD4(1, 0.96, 0.82, puls * weich(55, 40, d)), form: 2)) } }
        for q in s.depots { let d = laenge(q.ort - kamPos); if d < 60, d > 2 { marken.liste.append(.init(ort: q.ort + V3(0, 0.1, 0), gross: max(0.16, d * tan(kamFov * .pi / 360) * 0.035), farbe: SIMD4(0.95, 0.5, 0.65, 0.6 * weich(60, 45, d)), form: 2)) } }
    }
    /// Was der Schnabel gerade tut: fressen nach dem Ablauf der Mahlzeit; beim Abbrechen, Einbauen, Scharren und Graben beugt sich der Vogel im Takt zur Arbeit
    private func pickt(_ s: Spiel) -> Picken? {
        if let m = s.mahl { return m.picken }; if s.wuergen > 0.01 { return Picken(beuge: 0.34 * s.wuergen, seite: 0.05 * sin(zeit * 7), hoch: 0) }; guard s.arbeit > 0 || s.bauZeit > 0 || s.graben > 0 else { return nil }; let w = zeit * (s.graben > 0 ? 6.5 : 4.2); return Picken(beuge: 0.72 + 0.28 * sin(w), seite: 0.22 * sin(zeit * 2.3), hoch: 0)
    }
    private var lupe: Float = 1, hub: Float = 0, zupferAlt = 0, gepacktAlt = 0, verzehrtAlt = 0
    /// Federn fliegen auf, sobald der Schnabel zieht; nach der Mahlzeit bleibt die Rupfung zurueck
    private func rupfung(_ s: Spiel, _ f: Flug, _ dt: Float) {
        if s.gepackt != gepacktAlt { gepacktAlt = s.gepackt; if gepacktAlt > 0, let i = s.getragen { tiere.packe(s.natur.tiere[i], kurs: f.kurs) } }
        if s.mahl?.imSchnabel == .federn { tiere.flocken.halte(vogel.schnabel, kurs: f.kurs - (s.mahl?.picken.seite ?? 0)) }
        if s.zupfer != zupferAlt { zupferAlt = s.zupfer; tiere.flocken.wirf(kurs: f.kurs, seite: (s.mahl?.picken.seite ?? 1) < 0 ? -1 : 1, welt: s.welt) } else if s.mahl == nil { tiere.flocken.leereSchnabel() }
        if let v = s.verzehrt { if v.nr != verzehrtAlt { verzehrtAlt = v.nr; tiere.rest(v.tier, kurs: f.kurs, welt: s.welt) } } else { verzehrtAlt = 0 }
        tiere.flocken.schritt(pause || probeHalt ? 0 : dt, wind: s.welt.wind, welt: s.welt)
    }
    /// Autos, Trecker und Spaziergaenger rund um die Kamera; fuer einen Vogel auf der Fahrbahn wird gebremst
    private func strassenleben(_ s: Spiel, _ dt: Float) {
        let tief = !vorschau && s.hoeheUeberGrund < 2.2 + s.art.steh; verkehr.schritt(probeHalt ? 0 : dt, mitte: kamPos, stunde: s.lauf.stunde, vogel: tief ? s.flug.pos : nil, sitzt: s.flug.lage != .flug)
        strasse.stelle(verkehr, kamPos, kurs: s.flug.kurs, stunde: s.lauf.stunde, nacht: himmel.nacht); ton.strasse(vorschau || pause ? .zero : strasse.rollen, vorschau || pause ? .zero : strasse.diesel)
    }
    private var altHoehlen: [Hoehle] = []
    /// Was die grosse Karte zeigt: Nistkaesten, Baumhoehlen und besetzte Brutplaetze
    func kartenmarken() -> [Kartenmarke] {
        guard let s = spiel else { return [] }; var a: [Kartenmarke] = []
        for k in s.welt.bauten?.kaesten ?? [] { a.append(Kartenmarke(sorte: k.ort == .falken ? .falken : .kasten, x: k.p.x, n: -k.p.z, text: "")) }
        for h in s.natur.hoehlen { a.append(Kartenmarke(sorte: h.form >= 7 ? .obst : .hoehle, x: h.p.x, n: -h.p.z, text: "")) }
        for b in s.natur.reviere?.bewohner ?? [] where b.weib && b.leer <= 0 { a.append(Kartenmarke(sorte: .revier, x: b.heim.p.x, n: -b.heim.p.z, text: Art.mit(b.art).name)) }
        for d in s.depots { a.append(Kartenmarke(sorte: .depot, x: d.x, n: -d.z, text: "")) }; for f in s.funde where f.gesehen { a.append(Kartenmarke(sorte: .fund, x: f.ort.x, n: -f.ort.z, text: "")) }
        return a
    }
    /// Fertige Brutplaetze fuer diese Art, naechste zuerst: Eulenkaesten, Falkenkasten, Baumhoehlen
    private(set) var brutplaetze: [V3] = []
    private func brutplatzSuche(_ s: Spiel) -> [V3] {
        let f = s.flug.pos, id = s.art.id, k = s.welt.bauten?.kaesten ?? []; var a: [V3] = []
        switch id { case "schleiereule", "turmfalke": a = k.filter { $0.ort == .kasten }.map { $0.p }; case "wanderfalke": a = Array(k.filter { $0.ort == .falken }.map { $0.p }.prefix(1)); default: if s.art.brut == .hoehle || s.art.brut == .obstbaum { var r: Float = 500; while a.count < 3, r < 9000 { a = revier.hoehlen(f, r).filter { $0.passt(id) }.map { $0.p }; r *= 2 } } }
        return Array(a.filter { s.natur.reviere?.besetzt($0) == nil }.sorted { laenge($0 - f) < laenge($1 - f) }.prefix(14))
    }
    private var altOrte: [V3] = [], altMitte = V3(-9999, 0, 0)
    /// Nester in der Landschaft: das eigene waechst mit jedem Teil, dazu alte Kraehennester und Papiernester in den Scheunen
    private func nester(_ s: Spiel) {
        if laenge(kamPos - altMitte) > 30 { altMitte = kamPos; altOrte = revier.altnester(kamPos, 330); altHoehlen = revier.hoehlen(kamPos, 300); brutplaetze = s.nest == nil ? brutplatzSuche(s) : [] }; if s.nest != nil { brutplaetze = [] }; tiere.fest.removeAll(keepingCapacity: true); tiere.stoffGross = klemme(0.55 + s.art.spannweite * 0.42, 0.7, 1.25)
        for q in altOrte { for g in Bauwerk.altnest { tiere.fest.append((g, q, streu(Int(q.x), Int(q.z)) * 6.283, 1)) } }
        for h in altHoehlen { tiere.fest.append((Bauwerk.hoehle(h.form), h.baum, h.dreh, h.s)) }
        for b in s.welt.bauten?.scheunen ?? [] { let d = b.c - SIMD2(kamPos.x, -kamPos.z); if (d * d).sum() < 90 * 90 { let q = b.c + b.e * (b.L * 0.35); tiere.fest.append((Bauwerk.papiernest, V3(q.x, b.first - 0.22, -q.y), 0, 1)) } }
        if let n = s.nest { if let p = n.plan { let boden = n.ort.y - s.welt.hoehe(n.ort.x, -n.ort.z) < 0.5; for g in Bauwerk.nest(s.art.id, p, n.teile, boden: boden) { tiere.fest.append((g, n.ort, 0.4, 1)) }; if n.fertig { tiere.fest.append((Bauwerk.polster, n.ort, 0.9, p.radius * 0.80)) } } else if !n.alt, n.mulde > 0.05, !n.ohneMulde { tiere.fest.append((Bauwerk.mulde, n.ort, 0, (0.5 + 0.5 * n.mulde) * klemme(s.art.spannweite * 0.9, 0.6, 1.9))) } }
    }
    /// Beim Laden einmal rundum schauen, damit alle Daten auf der Grafikkarte liegen, bevor es losgeht
    private func aufwaermen(_ s: Spiel, _ z: Zeichner, _ ziel: @escaping () -> CAMetalDrawable?) {
        warm += 1; let w = Float(warm) * 0.55, h: Float = warm % 3 == 0 ? 90 : warm % 3 == 1 ? 3 : 22, p = V3(s.flug.pos.x, s.welt.hoehe(s.flug.pos.x, -s.flug.pos.z) + h, s.flug.pos.z); var f = s.flug; f.lage = .flug; vogel.rechne(vogel.bewegung.schritt(f, 0.01)); partner.rechne(partner.bewegung.schritt(f, 0.01)); vogel.sichtbar = true; partner.sichtbar = true
        himmel.stelle(s.lauf, s.wetter, nass: 0, eule: s.art.eule); luftbild.hoehe = revier.hoeheTex; luftbild.stelle(s.lauf, s.wetter, wind: s.welt.wind, wald: 0, tief: 50, sonne: 0, tau: 0); tiere.stelle(s.natur.tiere, p, zeit: 0, dt: 0.01, fang: p, kurs: 0, blick: p); blicke(p, p + V3(sin(w), -0.15, -cos(w)) * 10, V3(0, 1, 0), 60); male(z, ziel)
        if warm == 24 { DispatchQueue.main.async { [self] in kameraSetzen(); bereit = true; print("BEREIT"); Startspur.setze("Ton startet"); ruhe = 5; if demo == nil { stufe = gemerkteStufe; stufeSetzen(stufe) }; if demo == nil || demo == "start" { ton.start() }; DispatchQueue.main.asyncAfter(deadline: .now() + 4) { Startspur.setze("fertig") } } }
    }
    private var rechenzeit: Float = 0
    /// Anteil der vollen Bildschirmaufloesung je Guetestufe
    private static let schaerfe: [Float] = [1, 0.86, 0.75, 0.66, 0.58, 0.50]
    private var mittel: Float = 1 / 60, ruhe: Float = 6, stufe = 0, leicht: Float = 0, schwer: Float = 0, probiert = -1, probeUhr: Float = 0, sperrUhr: Float = 0
    /// Passt die Guete an. Massgeblich ist, ob wirklich Bilder ausfallen: die gemessene Grafikzeit taeuscht, weil der Chip bei wenig Last langsamer taktet.
    /// Laeuft es eine Weile glatt, wird die naechstschaerfere Stufe ausprobiert; reicht sie nicht, geht es zurueck und erst nach einer Minute gibt es einen neuen Versuch
    private func regle(_ dt: Float) {
        ruhe -= dt; sperrUhr -= dt; guard !vorschau, !pause else { schwer = 0; leicht = 0; return }; guard ruhe < 0 else { return }; let soll = 1 / Float(bilderZiel), g = zeichner.grafikzeitLesen() / 1000
        if probiert >= 0 { probeUhr += dt; if probeUhr > 5 { probiert = -1 } }
        if mittel > soll * 1.14, g > soll * 0.5 || mittel > soll * 1.6 {
            schwer += dt; leicht = 0; guard schwer > (mittel > soll * 1.6 ? 0.35 : 0.9), stufe < 5 else { return }
            if probiert >= 0 { sperrUhr = 60; probiert = -1 }; stufe += mittel > soll * 2 && stufe < 4 ? 2 : 1; schwer = 0; ruhe = 1.2; gemerkteStufe = stufe; stufeSetzen(stufe)
        } else {
            schwer = max(0, schwer - dt); leicht += dt; let frei = g < soll * 0.55; guard stufe > 0, sperrUhr < 0 || frei, leicht > (frei ? 3 : 8) else { return }
            stufe -= 1; probiert = stufe; probeUhr = 0; leicht = 0; ruhe = 0.8; gemerkteStufe = stufe; stufeSetzen(stufe)
        }
    }
    private func stufeSetzen(_ st: Int) { guard let r = revier else { return }; r.grasDichte = [1, 0.95, 0.85, 0.75, 0.6, 0.45][st]; r.nahWeite = [58, 54, 50, 44, 38, 32][st]; r.nahZahl = [150, 130, 110, 90, 70, 50][st] }
    /// Markierungen stehen direkt im Raum am Tier
    private func markiere(_ s: Spiel, _ dt: Float) {
        let f = s.flug, liste = s.getragen == nil ? s.entdeckt : [], fk = s.fokus, mass = tan(kamFov * .pi / 360), seiten = blickJetzt.tx / blickJetzt.ty
        if let p = tipp {
            tipp = nil; var best: (Float, Int)? = nil; for i in liste { if let q = blickJetzt.bild(s.natur.tiere[i].ort + V3(0, 0.1, 0)) { let d = hypot((q.x - p.x) * seiten, q.y - p.y); if d < 0.055, d < best?.0 ?? 9 { best = (d, s.natur.tiere[i].id) } } }
            // Antippen heisst: genau dort landen
            if let b = best { s.fokussiere(id: b.1) } else if f.lage == .flug { if let z = platz(s, blickJetzt.ort, blickJetzt.strahl(p), 200, 0.045) { landeZiel = z; s.landen(z) } } else if let z = platz(s, blickJetzt.ort, blickJetzt.strahl(p), 60, 0.05), f.lage == .ansitz, laenge(z.p - f.pos) > 0.6 { s.starten(); landeZiel = z; s.landen(z) }
        }
        var zahl = 0, schwarm: [TierArt: Int] = [:]
        for i in liste.sorted(by: { laenge(s.natur.tiere[$0].ort - f.pos) < laenge(s.natur.tiere[$1].ort - f.pos) }) {
            let t = s.natur.tiere[i], ist = i == fk; if !ist && zahl >= 15 { continue }; if !ist { schwarm[t.art, default: 0] += 1; if schwarm[t.art]! > ([.star, .taube, .kraehe, .schwalbe, .sperling, .regenwurm].contains(t.art) ? 2 : 6) { continue }; zahl += 1 }
            let al = min(1, (markenAlpha[t.id] ?? 0) + dt * 3); markenAlpha[t.id] = al; let d = laenge(t.ort - kamPos), g = max(ist ? 0.34 : 0.20, d * mass * (ist ? 0.085 : 0.050))
            marken.liste.append(.init(ort: t.ort + V3(0, ist ? 0.05 : 0.07 + g * 0.42, 0), gross: g, farbe: ist ? SIMD4(1, 0.62, 0.05, al) : SIMD4(1, 1, 1, al * 0.75), form: ist ? 1 : 0))
        }
        // Ein angreifender Uhu wird rot markiert
        if let u = s.angreifer { let d = laenge(u - kamPos); marken.liste.append(.init(ort: u + V3(0, 0.1, 0), gross: max(0.9, d * mass * 0.10), farbe: SIMD4(1, 0.10, 0.06, 0.95), form: 1)) }
        // Wohin mit dem Ast? Das eigene Nest, solange gebaut wird; fuer Arten, die nicht selbst bauen, die alten Kraehennester
        func zeichen(_ p: V3, _ f: SIMD4<Float>) { let d = laenge(p - kamPos); marken.liste.append(.init(ort: p + V3(0, 0.25, 0), gross: max(0.45, d * mass * 0.07), farbe: f, form: 2)) }
        if let n = s.nest, !n.fertig, laenge(n.ort - f.pos) > 4 { zeichen(n.ort, SIMD4(1, 0.55, 0.10, s.getragen == nil ? 0.45 : 0.95)) } else if s.nest == nil, s.balz.gepaart, s.art.brut == .feldgehoelz { for q in altOrte { zeichen(q, SIMD4(1, 0.55, 0.10, 0.7)) } }
        if s.nest == nil { for q in brutplaetze { let d = laenge(q - f.pos); if d > 3, d < (s.balz.gepaart ? 320 : 130) { zeichen(q, SIMD4(0.45, 0.95, 0.35, s.balz.gepaart ? 0.8 : 0.45)) } } }
        if markenAlpha.count > 60 { let l = Set(liste.map { s.natur.tiere[$0].id }); markenAlpha = markenAlpha.filter { l.contains($0.key) } }
    }
    /// Ist ein Platz in einer Scheune durch das offene Tor zu sehen?
    private func einsehbar(_ s: Spiel, _ o: V3, _ q: Sitz) -> Bool {
        if let l = s.welt.bauten?.luke(q.p) { if l.drin(o) { return true }; let v = norm(o - l.aussen); return (v * l.hinaus).sum() > 0.45 }; guard q.ort == .scheune || q.ort == .kasten, let b = s.welt.bauten?.scheune(q.p.x, -q.p.z) else { return true }; if b.drin(o) { return true }; let a = b.lokal(o.x, -o.z), e = b.lokal(q.p.x, -q.p.z); guard a.x > b.L else { return false }; let t = (a.x - b.L) / max(0.01, a.x - e.x), y = a.y + (e.y - a.y) * t, h = o.y + (q.p.y - o.y) * t; return abs(y) < b.torB / 2 + 0.4 && h < b.z0 + b.torH + 0.8
    }
    /// Sucht entlang eines Blickstrahls den Landeplatz: Ast, Pfahl, Sims oder Balken dicht am Strahl, sonst Dach oder Boden
    private func platz(_ s: Spiel, _ o: V3, _ d: V3, _ weit: Float, _ eng: Float) -> Sitz? {
        var t: Float = 2, treffer = weit, da = false
        while t < weit { let p = o + d * t, n = -p.z; if p.x < 130 || n < 130 || p.x > Welt.breite - 130 || n > Welt.tiefe - 130 { break }; if p.y < s.welt.hoehe(p.x, n) || (s.welt.innen(p.x, n, p.y) || (s.welt.gebaeude?.dach(p.x, n)).map({ p.y < $0 && p.y > $0 - 1.3 && s.welt.bauten?.scheune(p.x, n)?.drin(p) != true }) ?? false) { treffer = t; da = true; break }; t += max(0.25, t * 0.010) }
        var best: (Float, Sitz)? = nil, m: Float = 8; while m < treffer + 12 { let r = max(10, m * 0.22); for q in s.sitze(o + d * m, r) { let v = q.p + V3(0, 0.1, 0) - o, l = (v * d).sum(); if l < 2.5 || l > treffer + (q.ort == .kasten ? 6 : 3) { continue }; let quer = laenge(v - d * l) / l; if quer < eng, quer + l * 0.00015 < best?.0 ?? 9, einsehbar(s, o, q) { best = (quer + l * 0.00015, q) } }; m += r * 1.5 }
        if let b = best { return b.1 }; if !da { return nil }; let p = o + d * treffer, n = -p.z; var y = s.welt.hoehe(p.x, n), ort = Sitz.Ort.boden; if let h = s.welt.gebaeude?.dach(p.x, n), h > y, s.welt.bauten?.scheune(p.x, n)?.drin(p) != true { y = h; ort = .dach }; if s.welt.boden(p.x, n) == .wasser, y < s.welt.hoehe(p.x, n) + 0.5 { return nil }; return Sitz(p: V3(p.x, y, p.z), ort: ort)
    }
    /// Gruener Ring: dort landet der Vogel beim Druck auf Landen. Er zeigt auf den Platz, auf den man zufliegt, und bleibt dort, bis ein anderer deutlich besser liegt
    private func landeplatz(_ s: Spiel, _ dt: Float) {
        let f = s.flug; if f.lage != .flug { landeZiel = nil; ringDa = 0; return }; var fest = false; if case .landen? = f.fuehrung { fest = true }
        if !fest { if s.zugriff != nil || s.steuer.stoss || f.v > s.art.vReise * 1.5 { landeZiel = nil } else {
            landeZeit -= dt; if landeZeit <= 0 {
                landeZeit = 0.10; let o = f.pos, d = norm(V3(sin(f.kurs + f.quer * 0.25), klemme(f.gamma - 0.10 - s.steuer.y * 0.15, -0.9, 0.35), -cos(f.kurs + f.quer * 0.25)))
                func note(_ q: Sitz) -> Float? { let v = q.p - o, l = laenge(v); guard l > 5, l < 85 else { return nil }; let w = (v * d).sum() / l; return w < 0.90 ? nil : acos(min(1, w)) + l * 0.0022 }
                var best: (Float, Sitz)? = nil; for (m, r) in [(Float(16), Float(13)), (40, 22), (68, 26)] { for q in s.sitze(o + d * m, r) { if let n = note(q), n < best?.0 ?? 9, einsehbar(s, o, q) { best = (n, q) } } }
                if let b = best { if let a = landeZiel, a.ort != .boden, a.ort != .dach, let n = note(a), n < b.0 * 1.5 + 0.02 {} else { landeZiel = b.1 } } else if let p = platz(s, o + V3(0, 0.3, 0), norm(d - V3(0, 0.30, 0)), 130, 0.01) { landeZiel = p } else { landeZiel = nil }
            } } }
        guard let z = landeZiel else { ringDa = max(0, ringDa - dt * 5); return }; let soll = z.p + V3(0, 0.12, 0); ringOrt = ringDa <= 0 || laenge(soll - ringOrt) > 40 ? soll : ringOrt + (soll - ringOrt) * min(1, dt * 14); ringDa = min(1, ringDa + dt * 4)
        marken.liste.append(.init(ort: ringOrt, gross: max(0.3, laenge(z.p - kamPos) * tan(kamFov * .pi / 360) * 0.075), farbe: SIMD4(0.25, 0.88, 0.45, ringDa * (fest ? 1 : 0.65)), form: 2))
    }
    func landen() { guard let s = spiel else { return }; if let z = landeZiel { s.landen(z) } else { s.melde("Kein Landeplatz voraus – flieg auf einen Ast, ein Dach oder eine Wiese zu oder tipp den Platz an") } }

    /// Zu Fuss zaehlt der Stick aus Sicht der Kamera: nach oben heisst vom Betrachter weg
    var gehStick = SIMD2<Float>(0, 0), probeGang: SIMD2<Float>? = nil; private var gehKurs: Float = 0
    private func gangInWelt() -> SIMD2<Float> { if let p = probeGang { return p }; guard let s = spiel, s.flug.lage != .flug else { return .zero }; let w = gehKurs + schauIst.x, c = cos(w), n = sin(w); return SIMD2(gehStick.x * c + gehStick.y * n, gehStick.y * c - gehStick.x * n) }
    private func kameraFuehren(_ dt: Float, _ s: Spiel, _ f: Flug) {
        let w = s.welt, gr = gross, vor = V3(sin(f.kurs), 0, -cos(f.kurs)), k = 1 - exp(-dt * 6)
        if vorschau {
            drehRuhe += dt
            // Ohne Finger kehrt die Kamera nach vorn zurueck und pendelt langsam um das Gesicht, statt den Vogel auch von hinten zu zeigen
            if schauFrei, drehRuhe > 4 { let u: Float = drehung - 2 * .pi * (drehung / (2 * .pi)).rounded(), soll: Float = 0.75 * sin(zeit * 0.17 + 0.9), zug: Float = min(1, dt * 0.7) * weich(4, 6, drehRuhe); drehung = u + (soll - u) * zug } else if !schauFrei, drehRuhe > 2.5 { drehung += dt * 0.16 * weich(2.5, 4, drehRuhe) }
            let a: Float = .pi - schauKurs + (schauFrei ? drehung : 0.95 * sin(drehung - 0.5)), g = s.art.steh * 1.05 + 0.52, d = g * 2.5;     // gleicher Abstand fuer alle bis auf einen Rest: kleine Arten sehen klein aus
                kamPos = f.pos + V3(sin(a) * d, g * 0.25, cos(a) * d); let rechts = norm(V3(cos(a), 0, -sin(a))); kamBlick = f.pos + V3(0, g * 0.06, 0) - rechts * g * 0.62; kamFov = 36
            blicke(kamPos, kamBlick, V3(0, 1, 0), 36); letztePos = s.flug.pos; return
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
            // Die Kamera folgt dem laufenden Vogel gemaechlich; kommt er auf den Betrachter zu, bleibt sie stehen
            if warFlug { gehKurs = f.kurs }; let laeuft = abs(gehStick.x) + abs(gehStick.y) > 0.1, folge: Float = !laeuft ? 1.1 : gehStick.y < -0.2 || s.flug.seitwaerts != 0 ? 0 : 1.5 * max(0.25, gehStick.y); gehKurs = winkel(gehKurs + winkel(f.kurs - gehKurs) * (1 - exp(-dt * folge)))
            // Neben einer Mauer blickt die Kamera von der freien Seite
            let rechts = V3(cos(gehKurs), 0, sin(gehKurs)) * (1.1 * gr); let zu = { (q: V3) -> Bool in w.gebaeude?.wand(f.pos, f.pos + q) != nil }; if zu(rechts), !zu(-rechts) { seitenSoll = -1 } else if zu(-rechts) || !laeuft { seitenSoll = zu(rechts) ? seitenSoll : 1 }; seitenIst += (seitenSoll - seitenIst) * (1 - exp(-dt * 4))
            let vor = V3(sin(gehKurs), 0, -cos(gehKurs)), seite = V3(cos(gehKurs), 0, sin(gehKurs)); ziel = f.pos - vor * (1.25 * gr + 0.3); ziel += seite * (0.72 * gr * seitenIst * (laeuft && seitenSoll > 0 ? 0.3 : 1)); ziel.y += 0.34 * gr + (laeuft ? 0.18 * gr : 0); blick = f.pos + vor * 3; blick.y += laeuft ? -0.25 : 0.05; fov = s.lauschen ? 40 : 56; if let b = beute, !laeuft { let zb: V3 = f.pos + norm(b - f.pos) * 3; blick = (blick + zb) * 0.5 }
            // In der Baumhoehle steht der Stamm im Ruecken: dort schaut man den Vogel von vorn an
            if s.sitzt == .hoehle { ziel = f.pos + vor * (1.3 * gr + 0.35) + seite * (1.0 * gr) + V3(0, 0.22 * gr, 0); blick = f.pos + V3(0, 0.02, 0); fov = 46 }
        }
        warFlug = f.lage == .flug
        kamPos += (f.pos - letztePos) * (f.lage == .flug ? 1 : 0); letztePos = f.pos
        kamPos += (ziel - kamPos) * k; kamBlick += (f.pos - letzterBlick); letzterBlick = f.pos; kamBlick += (blick - kamBlick) * (1 - exp(-dt * 9)); kamFov += (fov - kamFov) * k
        kamPos.y = max(kamPos.y, w.grund(kamPos.x, -kamPos.z, f.pos.y) + 0.22); var auf = norm(V3(0, 1, 0) + V3(cos(f.kurs), 0, sin(f.kurs)) * f.quer * 0.20)
        // Umschauen mit dem rechten Daumen: die Kamera kreist um den Vogel, der Flug geht unveraendert weiter
        if !schauHaelt { schauPause -= dt; if schauPause < 0 { schauSoll *= exp(-dt * 5) } }; schauIst += (schauSoll - schauIst) * (1 - exp(-dt * 14)); var auge = kamPos, punkt = kamBlick
        if abs(schauIst.x) + abs(schauIst.y) > 0.003, probeKamera == nil {
            let c = cos(schauIst.x), n = sin(schauIst.x); func dreh(_ v: V3) -> V3 { V3(v.x * c - v.z * n, v.y, v.x * n + v.z * c) }; var d = dreh(kamPos - f.pos), b = dreh(kamBlick - f.pos); let L = laenge(d), h = klemme(schauIst.y, -0.9, 1.1)
            let flach = V3(d.x, 0, d.z), hin = atan2(d.y, max(0.01, laenge(flach))) + h * 0.9, r = norm(flach); d = (r * cos(klemme(hin, -0.5, 1.35)) + V3(0, sin(klemme(hin, -0.5, 1.35)), 0)) * L; b.y -= h * laenge(b) * 0.55
            auge = f.pos + d; punkt = f.pos + b; auge.y = max(auge.y, w.grund(auge.x, -auge.z, f.pos.y) + 0.22); auf = V3(0, 1, 0)
        }
        // In Glockenstube, Scheune und an Tuermen nicht durch die Wand schauen
        if f.lage != .flug || w.bauten?.luke(f.pos) != nil { let kopf = f.pos + V3(0, 0.06, 0); if let t = w.gebaeude?.wand(kopf, auge) { let oben = auge + V3(0, 0.75 * gr + 0.15, 0), t2 = w.gebaeude?.wand(kopf, oben) ?? 1; if t < 0.6, t2 > t { auge = kopf + (oben - kopf) * max(0.12, t2 == 1 ? 1 : t2 * 0.86) } else { auge = kopf + (auge - kopf) * max(0.12, t * 0.86) } } }
        if let p = probeKamera { kamPos = p.0; kamBlick = p.1; kamFov = p.2; auf = [0, 1, 0]; auge = kamPos; punkt = kamBlick }
        blicke(auge, punkt, auf, kamFov)
    }
    /// Umschauen: Drehung um den Vogel, folgt dem Daumen und kehrt nach dem Loslassen weich zurueck
    var warFlug = true; private var seitenSoll: Float = 1, seitenIst: Float = 1
    private var schauSoll = SIMD2<Float>(0, 0), schauIst = SIMD2<Float>(0, 0), schauHaelt = false, schauPause: Float = 0
    func umschauen(_ w: CGSize, _ k: Double) { schauHaelt = true; let q = Float(k); schauSoll = SIMD2(klemme(Float(w.width) * 0.0062 * q, -3.14, 3.14), klemme(Float(w.height) * 0.0045 * q, -0.9, 1.1)) }
    func umschauenEnde() { schauHaelt = false; schauPause = 0.5 }
    func tippe(_ p: CGPoint) { let g = sicht?.bounds.size ?? CGSize(width: 1366, height: 1024); tipp = SIMD2(Float(p.x / g.width), Float(p.y / g.height)) }
    private func zeige(_ s: Spiel) {
        let f = s.flug, b = s.balz; var n = Stand()
        n.tempo = Int((f.angelegt > 0.5 ? f.v : f.v) * 3.6); n.hoehe = max(0, Int(s.hoeheUeberGrund)); n.steigen = (f.steigen * 10).rounded() / 10; n.puste = (s.puste * 100).rounded() / 100; n.energie = (s.energie * 100).rounded() / 100; n.meldung = s.meldungZeit > 0 ? s.meldung : ""; n.lage = f.lage; n.traegt = s.getragen != nil; n.ziele = s.ziele; n.kurs = (f.kurs * 60).rounded() / 60; n.ort = [f.pos.x.rounded(), -f.pos.z.rounded()]
        n.ruettelt = f.ruetteln > 0.3; n.partnerOrt = b.da(s) && b.bekannt ? [b.vogel.pos.x.rounded(), -b.vogel.pos.z.rounded()] : nil; n.horstOrt = s.horst.map { [$0.x, -$0.z] }; n.brutOrte = brutplaetze.map { [$0.x, -$0.z] }; n.versteckbar = s.kannVerstecken; n.depot = s.depotNah != nil; n.zieht = s.zugunruhe; n.verletzt = s.verletzt; n.junge = s.familie.map { q in q.da.map { q.jungen[$0].hunger } } ?? []; n.datum = s.lauf.datum; n.wetterbild = s.wetter.bild; if demo == nil, !vorschau, s.lauf.jahrtag != UserDefaults.standard.float(forKey: "jahrtag") { UserDefaults.standard.set(s.lauf.jahrtag, forKey: "jahrtag"); jahreszeit = s.lauf.jahreszeit }; n.uhr = s.lauf.uhr; n.tageszeit = s.lauf.name; n.licht = (s.lauf.licht * 20).rounded() / 20; n.deckung = s.deckung; n.hassen = (s.hassen * 50).rounded() / 50; n.gehasst = s.gehasst; n.raffung = s.lauf.raffung
        n.fokusText = s.fokus.map { let t = s.natur.tiere[$0]; return "\(t.name) · \(Int(laenge(t.ort - f.pos))) m" + (t.tun == .schlaeft ? (t.vogel.map { Art.mit($0).eule } ?? false ? " · sitzt" : " · schläft") : t.tun == .sitzt ? " · sitzt" : t.art == .wespe ? " · folge ihr zum Nest" : "") }; n.beuteDa = !s.entdeckt.isEmpty; n.bildrate = Int((1 / max(0.002, mittel)).rounded()); n.uebergabe = b.bereit(s); if case .klatschen? = b.jetzt { n.klatschen = true }; n.gepaart = b.gepaart; n.horstDa = s.nest != nil; n.sammelt = s.sammelbar != nil; n.scharrt = s.amNest && s.nest?.plan == nil && s.nest?.fertig == false; n.stoff = s.getragen.map { Tierdaten.stoff.contains(s.natur.tiere[$0].art) } ?? false; n.lauscht = s.lauschen; n.landbar = landeZiel != nil; n.stoss = steuer.stoss; n.grafik = (zeichner.grafikzeitLesen() * 10).rounded() / 10; n.rechnen = (rechenzeit * 10).rounded() / 10; n.schaerfe = Int(Szene.schaerfe[stufe] * 100)
        DispatchQueue.main.async { [self] in if stand != n { stand = n } }
    }

    // MARK: Kontrollbilder: fliegt nacheinander mehrere Stellen an und speichert je ein Bild
    /// Blick auf das naechste fahrende Auto
    private func amAuto(_ s: Spiel) -> (V3, V3, Float) {
        let m = V2(5900, 4300), a = verkehr.fahrten.filter { $0.aktiv && $0.art == .auto }.min { laenge($0.vorn - m) < laenge($1.vorn - m) }; guard let f = a else { return (V3(5900, 200, -4300), V3(6000, 140, -4400), 60) }
        let p = V3(f.vorn.x, s.welt.hoehe(f.vorn.x, f.vorn.y), -f.vorn.y), v = V3(sin(f.kurs), 0, -cos(f.kurs)), r = V3(cos(f.kurs), 0, sin(f.kurs)); return (p + v * 9 + r * 5 + V3(0, 3, 0), p - v * 1.5 + V3(0, 0.6, 0), 55)
    }
    private struct Probe { let name: String, art: String, std: Float, dauer: Float, auf: (Szene, Spiel) -> Void, kamera: ((Szene, Spiel) -> (V3, V3, Float))? }
    private var probeKamera: (V3, V3, Float)? = nil, probeHalt = false, probeNr = -1, probeZeit: Float = 0, probeBilder = 0, probeStart: TimeInterval = 0, aufnahme = false
    private static func ort(_ s: Spiel, _ x: Float, _ n: Float, _ h: Float, _ k: Float) { s.flug.pos = V3(x, s.welt.hoehe(x, n) + h, -n); s.flug.kurs = k; s.flug.lage = .flug; s.flug.gamma = 0 }
    private static func setzeGreif(_ s: Spiel, _ a: String, _ x: Float, _ n: Float, _ blick: Float, _ tun: Tier.Tun, _ hoch: Float) { let i = s.natur.greifSlots[0]; s.natur.tiere[i].vogel = a; s.natur.tiere[i].bewohner = nil; s.natur.tiere[i].aktiv = true; s.natur.tiere[i].x = x; s.natur.tiere[i].n = n; s.natur.tiere[i].y = s.welt.hoehe(x, n) + hoch; s.natur.tiere[i].blick = blick; s.natur.tiere[i].tun = tun }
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
        Probe(name: "uhusitz", art: "uhu", std: 19.6, dauer: 1.5, auf: { z, s in Szene.ort(s, 5230, 2850, 20, 0.9); if let b = s.sitze(s.flug.pos, 60).filter({ $0.ort == .ast }).max(by: { z.revier.laub($0.p) < z.revier.laub($1.p) }) { s.flug.pos = b.p + V3(0, s.art.steh, 0); s.flug.lage = .ansitz; s.flug.v = 0; if let k = b.kurs { s.flug.kurs = k } } }, kamera: { z, s in let f = s.flug, v = V3(sin(f.kurs), 0, -cos(f.kurs)); return (f.pos + v * 1.5 + V3(cos(f.kurs), 0.05, sin(f.kurs)) * 0.8 + V3(0, 0.1, 0), f.pos + V3(0, 0.1, 0), 44) }),
        Probe(name: "schlafbaum", art: "uhu", std: 23, dauer: 2.5, auf: { z, s in Szene.ort(s, 5300, 3050, 30, 0) }, kamera: { z, s in let t = s.natur.tiere.filter { $0.aktiv && $0.tun == .schlaeft }.min { laenge($0.ort - s.flug.pos) < laenge($1.ort - s.flug.pos) }?.ort ?? s.flug.pos; s.flug.pos = t + V3(6, 1, 9); s.flug.v = 0.1; return (t + V3(1.9, 0.5, 1.7), t + V3(0, 0.15, 0), 50) }),
        Probe(name: "tiere", art: "maeusebussard", std: 10, dauer: 0.1, auf: { z, s in let w0 = z.weiden.filter { $0.zahl > 0 && $0.r > 30 && $0.enthaelt($0.mitte.x, $0.mitte.y, rand: 12) }.min { hypot($0.mitte.x - 5150, $0.mitte.y - 3250) < hypot($1.mitte.x - 5150, $1.mitte.y - 3250) }!.mitte; z.schau = w0; Szene.ort(s, w0.x, w0.y, 9, 0); let x: Float = w0.x, n: Float = w0.y; for (i, e) in ([(.igel, -1.3), (.ratte, -0.75), (.hoernchen, -0.25), (.sperling, 0.15), (.lerche, 0.45), (.feldmaus, 0.7), (.kroete, 0.95), (.regenwurm, 1.15), (.wespennest, 1.6)] as [(TierArt, Float)]).enumerated() { Szene.setze(s, e.0, 0, x + e.1, n + 1.9 - Float(i % 2) * 0.25, 1.2, e.0 == .igel || e.0 == .ratte ? .erstarrt : .frisst) }; Szene.setze(s, .aas, 0, x - 1.2, n + 4, 1.4, .frisst); Szene.setzeGreif(s, "maeusebussard", x + 1.5, n + 6, 1.9, .kreist, 2.0); Szene.setze(s, .schwalbe, 0, x - 0.6, n + 3, 1.2, .fliegt, 0.9) }, kamera: { z, s in let y = s.welt.hoehe(z.schau.x, z.schau.y); return (V3(z.schau.x, y + 0.62, -z.schau.y), V3(z.schau.x, y + 0.22, -z.schau.y - 2.2), 62) }),
        Probe(name: "rhein", art: "fischadler", std: 9, dauer: 0.8, auf: { z, s in Szene.ort(s, 9430, 5760, 26, 0.2) }, kamera: nil),
        Probe(name: "dach", art: "turmfalke", std: 17, dauer: 5.5, auf: { z, s in Szene.ort(s, 5480, 3960, 22, 0.1); var q: V3? = nil; for i in 0..<900 { let a = 5440 + Float(i % 30) * 4, b = 4000 + Float(i / 30) * 4; if let d = s.welt.gebaeude?.dach(a, b), d > s.welt.hoehe(a, b) + 6 { q = V3(a, d, -b); break } }; if let p = q { s.landen(p) } }, kamera: nil),
        Probe(name: "balz", art: "rotmilan", std: 11, dauer: 4, auf: { z, s in Szene.ort(s, s.balz.mitte.x, -s.balz.mitte.z, 75, 1); for _ in 0..<(60 * 14) { if s.balz.schritt == 0 { s.rufen() }; s.steuer = Steuer(x: 0.3, schlag: s.hoeheUeberGrund < 70); s.schritt(1 / 60) }; z.steuer.x = 0.25; print("BALZ", s.balz.stand, laenge(s.balz.vogel.pos - s.flug.pos)) }, kamera: nil),
        Probe(name: "nacht", art: "waldkauz", std: 22.3, dauer: 0.8, auf: { z, s in Szene.ort(s, 5480, 3720, 18, 0.5) }, kamera: nil),
        Probe(name: "nestbau", art: "maeusebussard", std: 11, dauer: 1.2, auf: { z, s in Szene.ort(s, 5230, 2850, 20, 0.9); if let b = s.sitze(s.flug.pos, 60).filter({ $0.ort == .ast }).min(by: { z.revier.laub($0.p) < z.revier.laub($1.p) }) { s.flug.pos = b.p + V3(0, s.art.steh, 0); s.flug.lage = .ansitz; s.flug.v = 0; if let k = b.kurs { s.flug.kurs = k }; let n = Nest(ort: b.p, art: s.art, alt: false); for _ in 0..<7 { n.lege() }; s.nest = n; s.nestGemeldet = true } }, kamera: { z, s in let f = s.flug; return (f.pos + V3(1.25, 0.62, 1.25), f.pos - V3(0, 0.10, 0), 50) }),
        Probe(name: "wespen", art: "wespenbussard", std: 12, dauer: 7.5, auf: { z, s in Szene.ort(s, 5066, 3300, 9, 0); let i = s.natur.tiere.firstIndex { $0.art == .wespennest }!; Szene.setze(s, .wespennest, 0, 5066, 3330, 0, .frisst); s.natur.tiere[i].tun = .gefangen; s.flug.lage = .boden; s.flug.v = 0; s.flug.pos = V3(5066, s.welt.hoehe(5066, 3329.6) + s.art.steh, -3329.6); s.greife(i) }, kamera: { z, s in let f = s.flug; return (f.pos + V3(0.95, 0.42, -0.75), f.pos + V3(0, -0.12, -0.25), 46) }),
        Probe(name: "beute", art: "habicht", std: 11, dauer: 1.6, auf: { z, s in Szene.ort(s, 5300, 3050, 30, 0.4); Szene.setze(s, .taube, 0, 5300, 3050, 0, .fliegt, 30); if let i = s.natur.tiere.firstIndex(where: { $0.art == .taube }) { s.greife(i) } }, kamera: { z, s in let f = s.flug, v = V3(sin(f.kurs), 0, -cos(f.kurs)), r = V3(cos(f.kurs), 0, sin(f.kurs)); return (f.pos - v * 0.45 + r * 1.25 - V3(0, 0.15, 0), f.pos - V3(0, 0.14, 0), 42) }),
        Probe(name: "altnest", art: "baumfalke", std: 11, dauer: 0.6, auf: { z, s in Szene.ort(s, 5300, 3050, 30, 0); if let q = s.altnester(s.flug.pos, 500).min(by: { laenge($0 - s.flug.pos) < laenge($1 - s.flug.pos) }) { z.schau = SIMD2(q.x, -q.z); s.flug.pos = q + V3(0, s.art.steh, 0); s.flug.lage = .ansitz; s.flug.v = 0 }; print("ALTNESTER", s.altnester(s.flug.pos, 500).count) }, kamera: { z, s in let f = s.flug; return (f.pos + V3(1.1, 0.5, 1.0), f.pos - V3(0, 0.1, 0), 48) }),
        Probe(name: "waldtief", art: "habicht", std: 12, dauer: 0.8, auf: { z, s in Szene.ort(s, 5900, 2500, 13, 2.6) }, kamera: nil),
        Probe(name: "tempo", art: "maeusebussard", std: 10, dauer: 4, auf: { z, s in Szene.ort(s, 5150, 3250, 25, 0.55); z.steuer.schlag = true; z.steuer.x = 0.2 }, kamera: nil),
        Probe(name: "verkehr", art: "maeusebussard", std: 16, dauer: 2, auf: { z, s in Szene.ort(s, 5900, 4300, 45, 0.5) }, kamera: { z, s in z.amAuto(s) }),
        Probe(name: "verkehrnacht", art: "waldkauz", std: 22, dauer: 2, auf: { z, s in Szene.ort(s, 5900, 4300, 45, 0.5) }, kamera: { z, s in z.amAuto(s) })
    ]
    private func probe(_ s: Spiel, _ dt: Float) {
        guard demo == "alle" else { if let d = demo, d != "start", d != "sammlung", vorschau { vorschau = false; pause = false; Szene.ort(s, 5300, 3050, 32, -0.5) }; return }; if aufnahme || artLaedt { return }; probeZeit += dt; probeBilder += 1
        let fertig = probeNr >= 0 && probeZeit > proben[probeNr].dauer + 0.5; if probeNr >= 0, !fertig { let p = proben[probeNr]; probeHalt = probeZeit > p.dauer; probeKamera = p.kamera?(self, s); return }; aufnahme = true
        if fertig { let p = proben[probeNr]; print("PROBE \(p.name) Bilder/s \(Double(probeBilder) / max(0.01, CACurrentMediaTime() - probeStart)) Grafik \(zeichner.grafikzeitLesen()) ms Rechnen \(rechenzeit) ms Ort \(s.flug.pos) v \(s.flug.v) agl \(s.hoeheUeberGrund) \(s.meldung)"); foto(String(format: "%02d_", probeNr) + p.name) }
        DispatchQueue.main.async { self.probeWeiter() }
    }
    /// Zeichnet das aktuelle Bild in eine lesbare Textur und speichert es
    private func foto(_ name: String) {
        let g = bildGroesse(), d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: g.x, height: g.y, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; let t = Grafik.geraet.makeTexture(descriptor: d)!; var cb: MTLCommandBuffer?
        zeichner.warte(); zeichner.alleSchatten = true; zeichner.bild(blickJetzt, rahmen(), teile, breite: g.x, hoehe: g.y, hole: { t }, zeige: { cb = $0 }); cb?.waitUntilCompleted(); zeichner.alleSchatten = false; var b = [UInt8](repeating: 0, count: g.x * g.y * 4); t.getBytes(&b, bytesPerRow: g.x * 4, from: MTLRegionMake2D(0, 0, g.x, g.y), mipmapLevel: 0)
        let i: CGImage? = b.withUnsafeMutableBytes { q in CGContext(data: q.baseAddress, width: g.x, height: g.y, bitsPerComponent: 8, bytesPerRow: g.x * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?.makeImage() }
        if let i = i, let j = UIImage(cgImage: i).jpegData(compressionQuality: 0.9) { try? j.write(to: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(name + ".jpg")) }
    }
    private func probeWeiter() {
        probeNr += 1; guard probeNr < proben.count else { print("PROBEN FERTIG"); return }; let p = proben[probeNr]; vorschau = false; pause = false; steuer = Steuer()
        func los() { let s = spiel!; s.lauf.stunde = p.std; for i in s.natur.tiere.indices { s.natur.tiere[i].aktiv = false; s.natur.tiere[i].zeit = 0 }; p.auf(self, s); kameraSetzen(); probeKamera = nil; probeHalt = false; probeZeit = 0; probeBilder = 0; probeStart = CACurrentMediaTime(); aufnahme = false }
        if artId != p.art { waehle(p.art); func warte() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { if self.artLaedt { warte() } else { los() } } }; warte() } else { los() }
    }
}
