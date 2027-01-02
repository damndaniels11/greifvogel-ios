import Foundation

struct Ziel: Equatable { let titel: String; var fertig = false; var stand = "" }

/// Spielzustand: Energiehaushalt, Jagd, Balz, Brutplatz, Versteck, Tageslauf
final class Spiel {
    let welt: Welt, art: Art, natur: Tierwelt
    private let beute: Set<TierArt>, greifbeute: Set<String>
    /// Kommt dieses Tier als Beute in Frage? Bei Greifen und Eulen entscheidet die genaue Art
    private func passt(_ t: Tier, _ arten: Set<TierArt>) -> Bool { t.jung == -1 && arten.contains(t.art) && (t.vogel == nil || greifbeute.contains(t.vogel!)) }
    private func inDerLuft(_ t: Tier) -> Bool { switch t.tun { case .fliegt, .singt, .kreist, .ruettelt, .angreift: return true; default: return false } }
    /// Beute der Art und das Nistmaterial, das gerade gebraucht wird
    var beutearten: Set<TierArt> { beute.union(getragen == nil ? natur.stoffe : []) }
    var flug: Flug, steuer = Steuer(), lauf = Tageslauf()
    /// Wetter und wie nass das eigene Gefieder ist (0 trocken ... 1 durchnaesst)
    var wetter = Wetter(), gefieder: Float = 0; private var nassGesagt = false
    var energie: Float = 0.72, puste: Float = 1
    var getragen: Int? = nil, gefangen = 0, versuche = 0, fokus: Int? = nil
    /// Laufender Zugriff: der Vogel greift auf den letzten Metern von selbst zu
    private(set) var zugriff: Int? = nil
    var balz: Balz, nest: Nest? = nil
    var horst: V3? { nest?.ort }
    /// Was der Vogel gerade frisst, siehe Mahlzeit.swift
    var mahl: Mahl? = nil
    /// Fressen im Flug: 0 nichts, sonst Anteil der Mahlzeit
    private(set) var luftmahl: Float = 0
    /// Zaehlt jedes Mal hoch, wenn der Schnabel Federn ausreisst, und wenn eine Beute verzehrt ist
    private(set) var zupfer = 0, gepackt = 0, verzehrt: (nr: Int, tier: Tier)? = nil
    /// Laufende Arbeit: abbrechen, rupfen, scharren, einbauen, graben
    var arbeit: Float = 0, arbeitArt: TierArt? = nil, bauZeit: Float = 0, nestGemeldet = false
    private(set) var graben: Float = 0
    /// Alte Kraehennester im Umkreis
    var altnester: (V3, Float) -> [V3] = { _, _ in [] }
    var meldung = "", meldungZeit: Float = 0, ereignis = 0
    var deckung: Float = 0, hassen: Float = 0, gehasst = false, versteckt = false, lauschen = false
    var ziele: [Ziel] = []
    /// Brut (Familie.swift)
    var familie: Familie? = nil, ausgebruetet = -1, brutHinweis = -1, gabe: Float = 0
    /// Lebenslauf, Sammlung, Gewoelle, Mauser, Depots, Gefahren und Zug (Chronik.swift)
    var chronik = Chronik(), mausstart = 1, altJahr = 0, magen: [TierArt: Int] = [:], magenzeit: Float = 0, speit: Float = 0, gespien = false, gespieen = 0, mauserzeit: Float = 2, mauserstand = 0, verloren: (nr: Int, feder: String) = (0, "")
    var funde: [Fund] = [], fundUhr: Float = 2, abgesucht: Set<Int> = [], depots: [Depot] = [], diebzeit: Float = 7, verletzt: Float = 0, schutz: Float = 3, letzterOrt = V3(0, 0, 0), altPrall = 0, zugtag = -1, gezogen = 0
    /// Kreuzt dieser kurze Flugweg einen Leitungsdraht? Welche Fahrzeuge fahren in der Naehe (Ort, Tempo)?
    var leitung: (V3, V3) -> Bool = { _, _ in false }, autos: (V3) -> [(V3, Float)] = { _ in [] }
    func wuerfeln(_ a: Float, _ b: Float) -> Float { wuerfel.f(a, b) }
    func luftmahlEnde() { luftmahl = 0 }
    private var zeit: Float = 0, altSchlag = false, tragZeit: Float = 0, zugZeit: Float = 0, zugSperre: Float = 0, warnTag = -1, ruettelZeit: Float = 0, bestTempo: Float = 0, sprintFang = false, tiefWeg: Float = 0
    private var wuerfel = Zufall(91)
    /// Landeplaetze im Umkreis: echte Aeste, Zaunpfaehle, Masten, Simse, Balken in offenen Scheunen
    var sitze: (V3, Float) -> [Sitz] = { _, _ in [] }
    /// Wie dicht die Deckung an einem Ort ist (0 offen, 1 dichte Krone)
    var laub: (V3) -> Float = { _ in 0 }

    var sitzKurs: Float? = nil, sitzWahl: Sitz? = nil
    /// Worauf der Vogel gerade sitzt
    var sitzt: Sitz.Ort = .boden
    var gang = Gang(); private let anfang: V3

    init(welt: Welt, art: Art = .alle[0], weiden: [Weide] = []) {
        self.welt = welt; self.art = art; natur = Tierwelt(welt: welt, weiden: weiden, spieler: art); greifbeute = Bestand.greifbeute(art.id); beute = Set(art.beute).union(greifbeute.isEmpty ? [] : [.sgreif])
        // Fischjaeger starten am Wasser, alle anderen ueber den Wiesen suedwestlich von Brenig
        let wasser = art.beute.first == .fisch, x: Float = wasser ? 9430 : 5150, n: Float = wasser ? 5760 : 3250
        anfang = V3(x, welt.hoehe(x, n), -n); flug = Flug(pos: V3(x, welt.hoehe(x, n) + (art.nachtaktiv ? 34 : 70), -n), kurs: 0.55); flug.v = art.vMin + 4; flug.steh = art.steh
        balz = Balz(welt: welt, art: art, mitte: Balz.revier(welt, art, V3(x, 0, -n)))
        ziele = [Ziel(titel: "3 Beutetiere fangen"), Ziel(titel: besonderesZiel), Ziel(titel: art.nachtaktiv ? "Einen ganzen Tag unentdeckt bleiben" : "Auf einem Dach oder Mast landen"), Ziel(titel: "Partner gewinnen"), Ziel(titel: "Brutplatz: " + art.brutText), Ziel(titel: "Junge großziehen")]
        lauf.stunde = art.nachtaktiv ? lauf.untergang - 0.25 : 8.6; wetter = Wetter.beginn(lauf, saat: 1); melde(art.jagd); meldungZeit = 7
    }
    private var besonderesZiel: String {
        if art.nachtaktiv { return "Vor Tagesanbruch gut versteckt sitzen" }; if art.vStoss > 55 { return "Im Steilstoß über \(Int(art.vStoss * 3.6 * 0.72 / 10) * 10) km/h" }
        if art.ruettelt { return "15 Sekunden am Stück rütteln" }; if art.stossart == .sprint { return "Beute aus dem Sprint schlagen" }; if art.stossart == .kippen { return "500 m unter 6 m Höhe suchen" }; return "In der Thermik auf 300 m steigen"
    }
    var traegtBeute: Bool { getragen.map { !Tierdaten.stoff.contains(natur.tiere[$0].art) && natur.tiere[$0].art != .wespennest } ?? false }
    func melde(_ t: String) { meldung = t; meldungZeit = 4 }
    var hoeheUeberGrund: Float { flug.pos.y - welt.hoehe(flug.pos.x, -flug.pos.z) }

    func schritt(_ dtRoh: Float) {
        let dt = min(dtRoh, 0.05); zeit += dt; meldungZeit = max(0, meldungZeit - dt); lauf.schritt(dt); witterung(dt)
        zugreifen(dt); var st = steuer; if !art.ruettelt { st.ruettel = false }; if flug.lage == .flug { st.x = klemme(st.x + sin(zeit * 2.7) * sin(zeit * 0.83 + 1) * 0.16 * wetter.wind * wetter.wind, -1, 1) }; flug.windstark = (0.35 + 2.1 * wetter.wind) * (1 + 0.45 * wetter.wind * sin(zeit * 1.1) * sin(zeit * 0.37 + 2)); flug.schritt(dt, st, art, welt, tag: lauf.thermik, kraft: puste * (1 - 0.4 * verletzt)); ankommen(); laufen(dt)
        if flug.lage != .ansitz { sitzKurs = nil } else if let k = sitzKurs { let e = winkel(k - flug.kurs); flug.kurs += e * (1 - exp(-dt * 3)); if abs(e) < 0.02 { sitzKurs = nil } }
        puste = klemme(puste + (flug.leistung > 0.1 ? -flug.leistung * 0.030 : (flug.lage == .flug ? 0.060 : 0.20) * (1 - 0.7 * verletzt)) * dt, 0, 1)
        energie = klemme(energie - (0.00040 * (1 + 0.5 * weich(4, -6, wetter.grad)) + flug.leistung * 0.0014 * (1 + (art.eule ? 1.3 : 0.5) * gefieder)) * dt - (lauf.raffung > 1 ? 0.00022 * lauf.raffung * dt : 0), 0.03, 1)
        if energie <= 0.05 { if meldungZeit <= 0 { melde("Zu schwach – fang etwas, bevor du weiterfliegst") }; puste = min(puste, 0.4) }
        natur.schritt(dt, flug, art, licht: lauf.licht, hassen: gehasst, deckung: deckung)
        sehen(dt); arbeiten(dt); fressen(dt); brueten(dt); balz.schritt(dt, self); leben(dt); abjagen(); verstecken(dt); tageswechsel(); zielePruefen(dt); altSchlag = steuer.schlag; feind()
    }
    // MARK: Der Uhu greift an
    private var altAngriffe = 0, altEnde = 0
    /// Wo der angreifende Uhu gerade ist
    var angreifer: V3? { natur.greifSlots.first { natur.tiere[$0].aktiv && natur.tiere[$0].tun == .angreift }.map { natur.tiere[$0].ort } }
    /// Zaehlt hoch, wenn der Spieler geschlagen wurde und im Revier neu anfaengt
    private(set) var geschlagen = 0
    private func feind() {
        if natur.angriffe != altAngriffe { altAngriffe = natur.angriffe; ereignis += 1; lauf.raffung = 1; melde("Ein Uhu greift dich an! Schlag Haken oder flieh in dichtes Laub"); meldungZeit = 5 }
        if natur.angriffEnde != altEnde { altEnde = natur.angriffEnde; melde("Entkommen – der Uhu lässt von dir ab") }
        guard natur.treffer else { return }; natur.treffer = false; ereignis += 1; if let i = getragen { getragen = nil; mahl = nil; natur.neu(i, flug.pos) }
        if energie > 0.45 { energie -= 0.38; puste = 0.15; if flug.lage != .flug { starten() }; flug.kurs = winkel(flug.kurs + 2.2); flug.gamma = -0.25; melde("Der Uhu hat dich erwischt, du konntest dich losreißen. Versteck dich und erhol dich"); meldungZeit = 6; return }
        // Kein Spielende: am naechsten Abend oder Morgen geht es im eigenen Revier weiter
        neuanfang("Der Uhu hat dich geschlagen. Ein neuer \(art.name) übernimmt dein Revier")
    }
    /// Kein Spielende: im eigenen Revier geht es weiter
    func neuanfang(_ text: String) {
        geschlagen += 1; energie = 0.5; puste = 1; lauf.neuerTag(); lauf.stunde = art.nachtaktiv ? lauf.untergang - 0.25 : lauf.aufgang + 0.4; gefieder = 0; let p = nest?.ort ?? anfang; flug = Flug(pos: V3(p.x, welt.hoehe(p.x, -p.z) + 40, p.z), kurs: 0.55); flug.v = art.vMin + 4; flug.steh = art.steh; gang = Gang(); natur.greifUhr = -99; melde(text); meldungZeit = 8
    }

    // MARK: Sehen, Hoeren und Anvisieren
    /// Wetter zieht weiter; Regen durchnaesst im Flug das Gefieder, Eulen ohne Fettschutz zuerst
    private func witterung(_ dt: Float) {
        wetter.schritt(dt * 24 / Tageslauf.dauer * lauf.raffung, lauf); let draussen = flug.lage == .flug || !(geborgen || deckung > 0.6)
        gefieder = klemme(gefieder + (wetter.regen > 0.15 && draussen ? wetter.regen * (art.eule ? 0.016 : 0.006) : -0.010 * (1 + 2 * lauf.licht)) * dt * min(lauf.raffung, 8), 0, 1)
        if gefieder > 0.6, !nassGesagt { nassGesagt = true; melde(art.eule ? "Dein Gefieder ist nass: du hörst schlechter und der Flug kostet viel Kraft. Warte im Trockenen" : "Dein Gefieder ist nass, der Flug kostet mehr Kraft") } else if gefieder < 0.15 { nassGesagt = false }
    }
    /// Wie gut Beute bei diesem Wetter zu bemerken ist. Eulen hoeren Maeuse auch unter dem Schnee, die anderen brauchen freie Sicht
    private func merkbar(_ t: Tier) -> Float {
        let maus = t.art == .feldmaus || t.art == .waldmaus; return art.eule ? wetter.gehoer * (1 - 0.3 * gefieder) * (maus ? 1 - 0.15 * wetter.schneedecke : 1) : (1 - 0.35 * wetter.regen) * (1 - 0.6 * wetter.nebel) * (maus ? (wetter.schneedecke > 0.55 && t.id % 3 != 0 ? 0.10 : 1 - 0.3 * wetter.schneedecke) : 1)
    }
    func sichtweite(_ t: Tier) -> Float {
        let l = lauf.licht, auge: Float = art.nachtaktiv ? misch(1.0, 0.62, l) : art.eule ? misch(0.75, 1, l) : misch(0.16, 1, l), weit: Float = art.vStoss > 55 ? 2.6 : art.eule ? 1 : 1.25
        let ruhig: Float = flug.lage == .ansitz ? (lauschen ? 165 : 120) : flug.ruetteln > 0.5 ? 115 : flug.lage == .boden ? 22 : 64 - 14 * weich(12, 20, flug.v) + (hoeheUeberGrund > 60 ? min(50, hoeheUeberGrund * 0.35) : 0)
        return ruhig * auge * (art.masse > 3 && !art.eule ? 1.5 : 1) * Tierdaten.alle[t.art]!.auffall * (t.tempo > 0.05 ? 1.3 : 1) * (inDerLuft(t) ? weit * 1.5 : 1) * merkbar(t)
    }
    /// Beute faellt erst auf, wenn sie nah genug ist und im Blickfeld liegt; danach bleibt sie im Auge, bis sie verschwindet
    private func sehen(_ dt: Float) {
        let blick = V3(sin(flug.kurs), 0, -cos(flug.kurs)), rund: Float = flug.ruetteln > 0.5 || flug.lage != .flug ? -0.35 : 0.1
        let sicht = beutearten.union(beute.contains(.wespennest) ? [.wespe] : [])
        for i in natur.tiere.indices where passt(natur.tiere[i], sicht) {
            let t = natur.tiere[i]; if !t.aktiv || t.tun == .imBau || t.tun == .gefangen || t.tun == .uebergeben { natur.tiere[i].gesehen = 0; continue }
            let d = t.ort - flug.pos, L = laenge(d), w = sichtweite(t), h = V3(d.x, 0, d.z), vor = laenge(h) < 6 ? 1 : (norm(h) * blick).sum()
            if L < w * (t.gesehen >= 1 ? 1.5 : 1), vor > (t.gesehen >= 1 ? -0.6 : rund) { natur.tiere[i].gesehen = min(1, t.gesehen + dt * (0.8 + 2.6 * (1 - L / (w * 1.5)))); natur.tiere[i].blind = 0 }
            else { natur.tiere[i].blind += dt; if natur.tiere[i].blind > (i == fokus ? 5 : 2.5) { natur.tiere[i].gesehen = max(0, t.gesehen - dt * 1.5) } }
        }
        if let f = fokus, natur.tiere[f].gesehen < 0.3 || !natur.tiere[f].aktiv { let t = natur.tiere[f]; fokus = nil; if t.tun == .imBau { melde(t.art == .wespe ? "Hier ist die Wespe im Boden verschwunden – da muss das Nest sein" : "\(t.name) ist verschwunden") } }
    }
    private func rang(_ i: Int) -> Float { let d = natur.tiere[i].ort - flug.pos, h = V3(d.x, 0, d.z), e = abs(winkel(atan2(h.x, -h.z) - flug.kurs)), wunsch = Float(art.beute.firstIndex(of: natur.tiere[i].art) ?? 9); return laenge(d) * (1 + e * 1.2) * (1 + 0.14 * wunsch) }
    var entdeckt: [Int] { let arten = beutearten.union(beute.contains(.wespennest) ? [.wespe] : []); return natur.tiere.indices.filter { natur.tiere[$0].gesehen >= 1 && natur.tiere[$0].aktiv && passt(natur.tiere[$0], arten) && natur.tiere[$0].tun != .gefangen && natur.tiere[$0].tun != .hasst } }
    /// Blick auf die naechstliegende Beute heften, beim erneuten Druecken auf die naechste. Gelenkt wird weiter von Hand
    func fokusWechseln() {
        let l = entdeckt.sorted { rang($0) < rang($1) }; guard !l.isEmpty else { melde("Noch keine Beute entdeckt"); return }
        if let f = fokus, let p = l.firstIndex(of: f) { fokus = l.count > 1 && p + 1 < min(l.count, 5) ? l[p + 1] : nil } else { fokus = l[0] }
    }
    func fokussiere(id: Int) { if let i = entdeckt.first(where: { natur.tiere[$0].id == id }) { fokus = fokus == i ? nil : i } }

    // MARK: Zugriff
    /// Reichweite der Faenge: waechst mit Groesse und Tempo
    var reichweite: Float { 1.4 + 0.95 * art.spannweite + 0.040 * flug.v }
    private func zugreifen(_ dt: Float) {
        zugSperre = max(0, zugSperre - dt)
        if let i = zugriff {
            zugZeit += dt; let t = natur.tiere[i]; guard t.aktiv, t.tun != .imBau, flug.lage == .flug else { zugriff = nil; flug.fuehrung = nil; return }
            let L = laenge(t.ort - flug.fang); if L < 0.42 || zugZeit > 0.75 { entscheide(i, L) } else { let vor = min(0.3, L / max(8, flug.v)) * t.tempo; flug.fuehrung = .beute(t.ort + V3(sin(t.blick) * vor, 0.02, -cos(t.blick) * vor)) }; return
        }
        // Verfolgungsflug: fliegende Beute voraus und der Spieler schlaegt kraeftig
        var hatz: Float = 0
        if getragen == nil, flug.lage == .flug, steuer.schlag, art.vJagd > 0 { let r = flug.richtung; for i in natur.tiere.indices where passt(natur.tiere[i], beutearten) { let t = natur.tiere[i]; guard t.aktiv, inDerLuft(t), t.gesehen > 0.5 || i == fokus else { continue }; let d = t.ort - flug.pos, L = laenge(d); if L < (i == fokus ? 160 : 90), (d * r).sum() > L * 0.6 { hatz = 1; break } } }
        flug.hatz += (hatz - flug.hatz) * (1 - exp(-dt * 3)); flug.jagdNah = false; guard getragen == nil, flug.lage == .flug, flug.fuehrung == nil else { return }
        let r = flug.richtung, reich = reichweite; var best: (Float, Int)? = nil
        for i in natur.tiere.indices where passt(natur.tiere[i], beutearten) {
            let t = natur.tiere[i]; if !t.aktiv || t.tun == .imBau || t.tun == .gefangen || t.tun == .uebergeben || t.tun == .hasst { continue }
            let d = t.ort - flug.fang, L = laenge(d); if L > max(26, reich * 2) { continue }; let vor = (norm(d) * r).sum()
            if vor > 0.72 || (L < reich && vor > 0) { flug.jagdNah = flug.jagdNah || L < max(reich * 2.2, flug.v * 0.9) }
            if L < reich, vor > 0.15 || L < 0.8, L < best?.0 ?? 999 { best = (L, i) }
        }
        // Wer hoch darueber gleitet, will nicht zugreifen; erst wenn die Faenge wirklich hinkommen
        if zugSperre <= 0, flug.ruetteln < 0.6, let (_, i) = best { zugriff = i; zugZeit = 0; versuche += 1 }
    }
    /// Nur fuer Kontrollbilder und Tests: als saesse der Vogel schon auf diesem Platz
    func setzeAuf(_ q: Sitz) { sitzt = q.ort }
    /// Nur fuer Kontrollbilder und Tests: sofort zupacken
    func greife(_ i: Int, luft: Float = 0) { luftmahl = luft; getragen = i; natur.tiere[i].tun = .gefangen; graben = 0; mahl = nil }
    private func entscheide(_ i: Int, _ L: Float) {
        let t = natur.tiere[i], d = Tierdaten.alle[t.art]!; zugriff = nil; flug.fuehrung = nil
        // Erfolg haengt davon ab, ob die Beute ahnungslos war, wie schnell und aus welchem Winkel der Vogel kommt
        var p: Float = Tierdaten.stoff.contains(t.art) || t.art == .wespennest ? 1 : L < 0.5 ? 0.97 : 0.55
        switch t.tun {
        case .flieht: p -= 0.26
        case .fliegt: p = 0.58 + 0.22 * weich(2, 12, flug.v - t.tempo) + 0.16 * weich(-0.25, -0.7, flug.gamma) + (art.wende > 1.3 ? 0.12 : 0)
        case .schlaeft: p = 0.95
        case .sitzt: p = t.art == .sgreif ? 0.72 : p
        // Ein segelnder Greif rechnet nicht mit dem Stoss von oben, aus dem Geradeausflug weicht er aus
        case .kreist, .ruettelt, .angreift: p = 0.42 + 0.34 * weich(6, 24, flug.v - t.tempo) + 0.14 * weich(-0.25, -0.7, flug.gamma)
        default: break
        }
        if abs(flug.quer) > 1.0 { p -= 0.08 }
        if wuerfel.f(0, 1) > p {
            // Hinter fliegender Beute bleibt der Vogel dran und kann gleich noch einmal zugreifen, statt nach oben abzudrehen
            if inDerLuft(t) { zugSperre = 0.5; flug.fuehrung = nil } else { zugSperre = 1.1; flug.hochziehen() }; melde("Knapp daneben"); if t.art == .sgreif { natur.verjage(i, flug.pos) } else if d.fliegt > 0 { natur.scheuche(i, flug.pos) } else if t.tun != .flieht, !Tierdaten.still.contains(t.art) { natur.tiere[i].tun = .flieht; natur.tiere[i].zeit = 4 }; return }
        if Tierdaten.stoff.contains(t.art) { fokus = nil; natur.tiere[i].tun = .gefangen; natur.tiere[i].gesehen = 0; getragen = i; ereignis += 1; flug.hochziehen(); melde("\(t.name) gegriffen – bring ihn zum Nest".replacingOccurrences(of: "ihn", with: t.art == .halm || t.art == .fetzen ? "sie" : "ihn")); return }
        gefangen += 1; ereignis += 1; fokus = nil; if art.stossart == .sprint, steuer.stoss || flug.v > art.vReise * 1.1 { sprintFang = true }
        natur.tiere[i].tun = .gefangen; natur.tiere[i].gesehen = 0; getragen = i; mahl = nil
        let boden = t.y < welt.hoehe(t.x, t.n) + 0.6, leicht = t.kg <= art.traglast && !Tierdaten.still.contains(t.art)
        if t.kg < 0.007 { if art.eule || boden { energie = min(1, energie + 0.04); getragen = nil; natur.neu(i, flug.pos); melde("\(t.name) gefressen"); flug.hochziehen() } else { luftmahl = 0.001; melde("\(t.name) gefangen und im Flug gefressen") }; return }
        if leicht { flug.hochziehen(); melde("\(t.name) gefangen! " + (gefangen == 1 ? "Lande, um zu fressen, oder bring sie dem Partner" : "")) }
        else if boden { flug.lage = .boden; flug.pos.y = welt.hoehe(flug.pos.x, -flug.pos.z) + art.steh + 0.01; flug.v = 0; flug.gamma = 0; graben = 0; melde(t.art == .wespennest ? "Du gräbst das Wespennest aus. Dein dichtes Gesichtsgefieder schützt dich vor den Stichen" : t.art == .aas ? "Aas gefunden" : t.kg > art.traglast ? "\(t.name) geschlagen – zu schwer zum Tragen, du frisst hier" : "\(t.name) gefangen") }
        else { flug.hochziehen(); flug.gamma = -0.25; flug.start = 0; melde("\(t.name) gefangen – schwere Beute, lande bald") }
    }
    private func fressen(_ dt: Float) {
        guard let i = getragen else { tragZeit = 0; return }
        if Tierdaten.stoff.contains(natur.tiere[i].art) { return }
        if flug.lage == .flug, natur.tiere[i].art == .wespennest { getragen = nil; natur.tiere[i].tun = .frisst; return }      // Abgeflogen, bevor die Waben frei lagen
        // Kleine Insekten frisst ein Falke im Weiterfliegen
        if luftmahl > 0 { luftmahl += dt / 5.2; energie = min(1, energie + 0.04 * dt / 5.2); if luftmahl >= 1 || flug.lage != .flug { luftmahl = 0; getragen = nil; natur.neu(i, flug.pos) }; return }
        if flug.lage == .flug { tragZeit += dt; if tragZeit > 9, meldungZeit <= 0 { tragZeit = -20; melde("Lande, um zu fressen") }; return }
        // Wespennest: erst scharrt der Vogel die Erde weg, dann liegen die Waben frei
        if natur.tiere[i].art == .wespennest { graben += dt / 13; natur.tiere[i].schlag = graben; if graben >= 1 { graben = 0; energie = min(1, energie + 0.22); natur.tiere[i].art = .wabe; natur.tiere[i].schlag = 0; ereignis += 1; melde("Waben voller Larven! Friss hier oder flieg mit der Wabe zu deinem Partner") }; return }
        if balz.wartetAufBeute(self) || beuteFuersNest(dt, i) { return }
        var t = natur.tiere[i]
        if mahl?.id != t.id || mahl?.i != i {
            let rupfbar = t.vogel != nil || Tierdaten.federn.contains(t.art), ganz = !rupfbar && t.art != .wabe && t.art != .aas && t.kg < max(0.012, art.masse * (art.eule ? 0.16 : 0.05)) && !(familie.map { !$0.jungen.isEmpty && $0.hunger > 0.1 && (wacht || jungeNah != nil) } ?? false)
            mahl = Mahl(i: i, id: t.id, kg: t.kg, rupfbar: rupfbar, ganz: ganz); melde(rupfbar ? "Du rupfst: \(t.name)" : ganz ? "\(t.name) wird am Stück geschluckt" : "Du frisst: \(t.name)")
        }
        var m = mahl!; let vorher = m.frass, e = m.schritt(dt) { wuerfel.f(0, 1) }; if e.gepackt { gepackt += 1 }; if e.los { zupfer += 1 }; mahl = m
        // Am Nest gehen die Bissen an die Jungen, solange sie Hunger haben
        if m.frass > vorher, fuetterBissen(i, m.frass - vorher) {} else { energie = min(1, energie + (m.frass - vorher) * max(0.05, min(0.85, t.kg / (0.19 * pow(art.masse, 0.7))))) }
        if m.fertig { t.x = flug.pos.x; t.n = -flug.pos.z; t.y = flug.pos.y - art.steh; verzehrt = ((verzehrt?.nr ?? 0) + 1, t); verschlungen(t); mahl = nil; getragen = nil; natur.neu(i, flug.pos); melde(familie?.fuettert != nil ? "Die Jungen haben gefressen" : energie > 0.95 ? "Satt" : "Gefressen – Energie aufgefüllt") }
    }

    // MARK: Landen und Abheben
    private func ankommen() {
        guard case .landen(let z)? = flug.fuehrung else { return }
        if steuer.schlag && !altSchlag { flug.hochziehen(); return }
        if laenge(z - flug.pos) < 0.12 { flug.pos = z; flug.fuehrung = nil; flug.lage = z.y - welt.hoehe(z.x, -z.z) < art.steh + 0.1 ? .boden : .ansitz; flug.gamma = 0; flug.v = 0; steuer = Steuer(); gelandet() }
    }
    private func gelandet() {
        if flug.lage == .ansitz { if let w = sitzWahl, laenge(w.p + V3(0, art.steh, 0) - flug.pos) < 0.3 { sitzt = w.ort; if let k = w.kurs { let a = winkel(k - flug.kurs); sitzKurs = abs(a) < 1.75 ? k : k + .pi } } else { sitzt = .dach }; deckung = geborgen ? 1 : laub(flug.pos); if welt.gebaeude?.dach(flug.pos.x, -flug.pos.z) != nil, !art.nachtaktiv { ziele[2].fertig = true } }
        guard art.nachtaktiv, lauf.licht > 0.3 else { return }
        melde(flug.lage == .boden ? "Am Boden bist du leichte Beute – flieg in einen Baum" : deckung > 0.6 ? "Gutes Versteck – hier findet dich so schnell niemand" : deckung > 0.35 ? "Mäßige Deckung – such lieber dichteres Laub" : "Hier sitzt du offen, die Krähen werden dich finden")
    }
    /// Drinnen sieht ihn niemand: Scheune, Glockenstube, Kasten, Baumhoehle
    var geborgen: Bool { sitzt == .scheune || sitzt == .kasten || sitzt == .hoehle || welt.bauten?.luke(flug.pos) != nil }
    /// Landet genau dort, wo der Spieler hinzeigt: Ast, Pfahl, Dach, Mast oder Boden
    func landen(_ s: Sitz) {
        sitzWahl = s; landen(s.p); guard case .landen? = flug.fuehrung else { sitzWahl = nil; return }
        // In die Scheune hinein oder aus ihr heraus geht es nur durch das Tor
        let hier = welt.bauten?.scheune(flug.pos.x, -flug.pos.z).flatMap { $0.drin(flug.pos) ? $0 : nil }, dort = welt.bauten?.scheune(s.p.x, -s.p.z).flatMap { $0.drin(s.p) ? $0 : nil }
        if let d = dort, hier == nil { flug.weg = [d.achse(6, d.torH * 0.62), d.achse(-1.5, d.torH * 0.62)] } else if let h = hier, dort == nil { flug.weg = [h.achse(-1.5, h.torH * 0.6), h.achse(6, h.torH * 0.7)] }
        // In die Glockenstube geht es nur durch die offene Luke
        let raus = welt.bauten?.luke(flug.pos), rein = welt.bauten?.luke(s.p), hoch = V3(0, 0.55, 0)
        if let l = rein, raus == nil { flug.weg = [l.aussen + l.hinaus * 4 + hoch, l.innen + hoch] } else if let l = raus, rein == nil { flug.weg = [l.innen + hoch, l.aussen + l.hinaus * 4 + hoch] }
    }
    func landen(_ p: V3) {
        guard flug.lage == .flug else { return }; let b = welt.boden(p.x, -p.z)
        if b == .wasser, p.y < welt.hoehe(p.x, -p.z) + 0.5 { melde("Auf dem Wasser kannst du nicht landen"); return }
        zugriff = nil; flug.weg = []; flug.fuehrung = .landen(p + V3(0, art.steh, 0))
    }
    func starten() {
        guard flug.lage != .flug else { return }; lauschen = false; let h = welt.bauten?.scheune(flug.pos.x, -flug.pos.z).flatMap { $0.drin(flug.pos) ? $0 : nil }; flug.abheben(art)
        if let h = h { flug.start = 0; flug.weg = [h.achse(-1.5, h.torH * 0.6), h.achse(6, h.torH * 0.75)]; flug.fuehrung = .durch }
        else if let l = welt.bauten?.luke(flug.pos) { flug.start = 0; flug.weg = [l.innen + V3(0, 0.55, 0), l.aussen + l.hinaus * 4 + V3(0, 0.7, 0)]; flug.fuehrung = .durch }
    }
    func rufen() { balz.rufe(self) }

    // MARK: Verstecken, Hassen, Zeit
    private func verstecken(_ dt: Float) {
        let eule = art.nachtaktiv, hell = lauf.licht
        if flug.lage != .ansitz { deckung = 0; lauschen = false }
        if eule { hassen = klemme(hassen + (hell > 0.35 && deckung < 0.6 ? (flug.lage == .flug ? 0.045 : 0.07 * (1 - deckung)) : -0.16) * dt * min(lauf.raffung, 12), 0, 1) }
        else { hassen = klemme(hassen + (flug.lage == .flug && hell > 0.5 && natur.tiere.contains { $0.art == .kraehe && $0.aktiv && laenge($0.ort - flug.pos) < 45 } ? 0.05 : -0.05) * dt, 0, 1) }
        if !gehasst, hassen >= 1 { gehasst = true; lauf.raffung = 1; melde(eule ? "Krähen haben dich entdeckt! Flieh in dichtes Laub" : "Krähen hassen auf dich – schraub dich hoch oder zieh ab") }
        if gehasst, hassen < 0.35 { gehasst = false; melde(eule ? "Die Krähen geben auf" : "Die Krähen drehen ab") }
        if gehasst { energie = max(0.03, energie - 0.0028 * dt); puste = max(0, puste - 0.01 * dt); if !eule { hassen -= (0.075 + (hoeheUeberGrund > 140 ? 0.1 : 0)) * dt } }
        versteckt = flug.lage == .ansitz && deckung > 0.6; if flug.lage != .ansitz { lauf.raffung = 1 }
        if lauf.raffung > 1, istWach { lauf.raffung = 1; melde(eule ? "Es dämmert – Zeit zu jagen" : "Der Morgen ist da") }
    }
    private func tageswechsel() {
        let t = lauf.licht, h = lauf.stunde
        if art.nachtaktiv ? (h > lauf.aufgang - 2 && h < lauf.aufgang + 3 && t > 0.10) : (h > lauf.untergang - 3 && t < 0.35), warnTag != lauf.tage { warnTag = lauf.tage; if flug.lage != .ansitz || (art.nachtaktiv && deckung < 0.6) { melde(art.nachtaktiv ? "Es wird hell – such dir ein Versteck in dichtem Laub" : "Es wird dunkel – such dir einen Schlafplatz") } }
    }
    private var istWach: Bool { let h = lauf.stunde - (art.nachtaktiv ? lauf.untergang - 0.35 : lauf.aufgang + 0.1); return h > 0 && h < 0.6 }
    var kannRuhen: Bool { flug.lage == .ansitz && !gehasst && getragen == nil }
    func raffen(_ an: Bool) { guard !an || kannRuhen else { melde("Dafür musst du ruhig auf einem Ansitz sitzen"); return }; lauf.raffung = an ? 45 : 1 }
    /// Springt zur naechsten Jagdzeit: Eulen zur Abenddaemmerung, Tagjaeger zum Morgen
    func ueberspringen() {
        meldungZeit = 0; guard kannRuhen else { melde("Dafür musst du ruhig auf einem Ansitz sitzen"); return }
        if art.nachtaktiv, lauf.licht > 0.3, deckung < 0.6 { melde("Hier sitzt du zu offen zum Schlafen – such dichteres Laub"); return }
        let ziel: Float = art.nachtaktiv ? lauf.untergang - 0.25 : lauf.aufgang + 0.2; var h = ziel - lauf.stunde; if h < 0.3 { h += 24; lauf.neuerTag() } else if lauf.stunde > ziel { lauf.neuerTag() }; wetter.schritt(h, lauf); gefieder = 0; brutRuht(h); magenzeit += h; mauserzeit -= h; verletzt = max(0, verletzt - h / 14)
        if art.nachtaktiv, lauf.licht > 0.3 { ziele[2].fertig = true }
        lauf.stunde = ziel; lauf.raffung = 1; energie = max(0.15, energie - h * 0.011); puste = 1; for i in natur.tiere.indices where i != getragen { natur.tiere[i].aktiv = false; natur.tiere[i].gesehen = 0; natur.tiere[i].zeit = 0 }
        fokus = nil; ereignis += 1; if meldungZeit < 3.9 { melde(art.nachtaktiv ? "Abenddämmerung – Zeit zu jagen" : "Ein neuer Morgen") }
        if energie < 0.45, let k = depots.indices.min(by: { laenge(depots[$0].ort - flug.pos) < laenge(depots[$1].ort - flug.pos) }), laenge(depots[k].ort - flug.pos) < 400 { let d = depots.remove(at: k); energie = min(1, energie + d.kg / (0.19 * pow(art.masse, 0.7))); melde("Du hast von deinem Depot gefressen") }
    }

    // MARK: Brutplatz
    /// Bewertet einen Brutplatz nach den Anspruechen der Art
    func brutGuete(_ p: V3) -> (wert: Float, text: String) {
        var wald: Float = 0, offen: Float = 0, stoer: Float = 0, hang: Float = 0, wasser: Float = 0; let g0 = welt.hoehe(p.x, -p.z), hoch = p.y - art.steh - g0, hier = welt.boden(p.x, -p.z), dach = welt.gebaeude?.dach(p.x, -p.z)
        for i in 0..<48 {
            let w = Float(i) * 0.7854, r: Float = [12, 30, 70, 120, 180, 260][i / 8], x = p.x + sin(w) * r, n = -p.z + cos(w) * r, b = welt.boden(x, n)
            if r < 60, b == .wald { wald += 1 / 16 }; if r > 60, b == .wiese || b == .acker || b == .obst { offen += 1 / 32 }; if r < 40 { hang = max(hang, abs(welt.hoehe(x, n) - g0) / r) }; if r < 130, b == .wasser { wasser += 1 / 32 }
            if r < 200, b == .haus || b == .siedlung { stoer += 1 / 12 }; if r < 60, b == .weg { stoer += 1 / 16 }
        }
        if let w = natur.reviere?.besetzt(p - V3(0, art.steh, 0)) { return (0.05, "Hier wohnt schon ein Paar: \(Art.mit(w).name)") }
        switch art.brut {
        case .wald: let g = klemme(wald * 0.6 + min(1, offen * 1.8) * 0.5 - stoer, 0, 1) * (hoch > 5 ? 1 : 0.2); return (g, g > 0.6 ? "Ruhiger Waldrand mit Jagdflächen – sehr gut" : hoch < 5 ? "Der Horst gehört in einen Baum" : wald < 0.4 ? "Zu wenig Wald um den Brutplatz" : stoer > 0.3 ? "Zu viel Störung durch Menschen" : "Brauchbar, aber nicht ideal")
        case .feldgehoelz:
            if !altnester(p - V3(0, art.steh, 0), 2.2).isEmpty { let g = klemme(0.62 + offen * 0.5 - stoer * 0.15, 0, 1); return (g, "Altes Krähennest mit freiem Blick über die Felder") }
            if altnester(p, 600).count > 0 { return (0.3, "Diese Art baut nicht selbst – such eines der alten Krähennester (oranger Kreis)") }
            let g = klemme(min(1, offen * 1.6) * 0.8 - stoer * 0.4 + 0.1, 0, 1) * (hoch > 4 && dach == nil ? 1 : 0.2); return (g, g > 0.5 ? "Altes Krähennest mit freiem Blick über die Felder" : hoch < 4 ? "Such dir einen Baum am Feldrand" : "Hier fehlt offenes Jagdgebiet")
        case .fels:
            if sitzt == .falken, flug.lage == .ansitz { return (1, "Der Wanderfalkenkasten am Funkmast – Kiesboden, freier Anflug, kein Marder kommt hin") }
            if sitzt == .nische, flug.lage == .ansitz { return (1, "Sims in der Steilwand der Sandgrube – hier kommt kein Fuchs hin") }
            let turm = dach != nil && hoch > 11, g = turm && art.id == "wanderfalke" ? 0.9 : klemme((hang - 0.25) * 2.2, 0, 1) - stoer * 0.15; return (g, g > 0.45 ? (turm ? "Ein hoher Turm – wie ein Felsen für dich" : "Steile Abbruchkante – ein sicherer Platz") : "Zu flach. Such eine Steilwand, zum Beispiel in der Sandgrube")
        case .gebaeude:
            if sitzt == .scheune, flug.lage == .ansitz { return (0.75, "Balken in der offenen Scheune – trocken und ruhig") }
            if sitzt == .kasten, flug.lage == .ansitz { return art.id == "schleiereule" ? (1, "Ein Schleiereulenkasten – besser geht es nicht") : (0.8, "Der Eulenkasten ist noch frei") }
            if sitzt == .turm, flug.lage == .ansitz { return (0.9, "Nische am Kirchturm – hoch und ungestört") }
            let g: Float = dach != nil && hoch > 2 ? 0.55 + min(0.4, offen) : 0.1; return (g, g > 0.45 ? "Ruhige Nische unter dem Dach" : "Such eine Scheune, einen Turm oder ein Hausdach")
        case .hoehle where sitzt == .hoehle && flug.lage == .ansitz: return (1, "Eine Spechthöhle im alten Baum – trocken, sicher, genau richtig")
        case .obstbaum where sitzt == .hoehle && flug.lage == .ansitz: return (1, "Eine Höhle im alten Obstbaum – besser geht es nicht")
        case .hoehle, .obstbaum: return (0.1, art.brut == .obstbaum ? "Hier ist keine Höhle. Alte Obstbäume mit Höhle sind auf der Karte grün" : "Hier ist keine Höhle. Höhlenbäume sind auf der Karte grün")
        case .roehricht: let g: Float = wasser > 0.02 && hoch < 3 ? 0.8 : 0.1; return (g, g > 0.45 ? "Dichte Vegetation am Ufer – gut geschützt" : "Die Rohrweihe brütet bodennah am Wasser")
        case .acker: let g: Float = (hier == .acker || hier == .wiese) && hoch < 0.6 ? klemme(0.9 - stoer, 0, 1) : 0.1; return (g, g > 0.45 ? "Verborgen im hohen Halm" : hoch > 0.6 ? "Diese Art brütet am Boden – lande im Feld" : "Zu unruhig, such weiter draußen")
        }
    }
    /// Platz fuer das Nest waehlen
    func baueHorst() {
        guard flug.lage != .flug else { return }; let g = brutGuete(flug.pos); guard g.wert > 0.45 else { melde(g.text); return }
        let fuss = flug.pos - V3(0, art.steh, 0), alt = altnester(fuss, 2.2).min { laenge($0 - fuss) < laenge($1 - fuss) }, n = Nest(ort: alt ?? fuss, art: art, alt: alt != nil); nest = n; nestGemeldet = false; ereignis += 1
        if n.ohneMulde { n.scharre(1) }; if let b = n.braucht { melde("Guter Platz. " + Bauplan.name[b]!.wo) } else { melde(n.fertig ? "Brutplatz bezogen: " + g.text : "Guter Platz. Scharr jetzt die Nestmulde aus") }
    }
    private func zielePruefen(_ dt: Float) {
        ziele[0].stand = "\(min(gefangen, 3))/3"; ziele[0].fertig = gefangen >= 3
        if art.nachtaktiv { if versteckt, lauf.stunde > lauf.aufgang - 2, lauf.stunde < lauf.aufgang + 3 { ziele[1].fertig = true } }
        else if art.vStoss > 55 { bestTempo = max(bestTempo, flug.vMax); ziele[1].stand = "\(Int(bestTempo * 3.6)) km/h"; if bestTempo > art.vStoss * 0.72 { ziele[1].fertig = true } }
        else if art.ruettelt { ruettelZeit = flug.ruetteln > 0.7 ? ruettelZeit + dt : 0; ziele[1].stand = "\(Int(ruettelZeit)) s"; if ruettelZeit > 15 { ziele[1].fertig = true } }
        else if art.stossart == .sprint { if sprintFang { ziele[1].fertig = true } }
        else if art.stossart == .kippen { tiefWeg = flug.lage == .flug && hoeheUeberGrund < 6.5 ? tiefWeg + flug.v * dt : tiefWeg; ziele[1].stand = "\(Int(tiefWeg)) m"; if tiefWeg > 500 { ziele[1].fertig = true } }
        else { ziele[1].stand = "\(Int(hoeheUeberGrund)) m"; if hoeheUeberGrund > 300 { ziele[1].fertig = true } }
        ziele[3].fertig = balz.gepaart; ziele[3].stand = balz.stand; ziele[4].fertig = nest?.fertig ?? false; ziele[4].stand = nest?.stand ?? ""; ziele[5].stand = familie?.stand ?? ""
    }
}
extension Flug {
    /// Position der Faenge
    var fang: V3 { pos + V3(sin(kurs), 0, -cos(kurs)) * (steh * 0.95) + V3(0, -steh - 0.01, 0) }
}
extension Tierwelt {
    func scheuche(_ i: Int, _ p: V3) { aufscheuchen(i, norm(tiere[i].ort - p)) }
}
