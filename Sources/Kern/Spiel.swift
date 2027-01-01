import Foundation

struct Ziel { let titel: String; var fertig = false; var stand = "" }

/// Spielzustand: Energiehaushalt, Beute, Partner, Horst, Versteck, Tageslauf
final class Spiel {
    let welt: Welt, art: Art, natur: Tierwelt, beutearten: Set<TierArt>
    var flug: Flug, steuer = Steuer(), lauf = Tageslauf()
    var energie: Float = 0.72, puste: Float = 1
    var getragen: Int? = nil, gefangen = 0, versuche = 0, fokus: Int? = nil, stoesst = false
    var partner: Flug, balz: Float = 0, gepaart = false, horst: V3? = nil
    var meldung = "", meldungZeit: Float = 0, ereignis = 0
    var deckung: Float = 0, hassen: Float = 0, gehasst = false, versteckt = false, ruheZeit: Float = 0
    var ziele: [Ziel]
    private var fressZeit: Float = 0, zeit: Float = 0, partnerWinkel: Float = 0, altStoss = false, altSchlag = false, stossSperre = false, tragZeit: Float = 0, stossGrenze: Float = 9, stossZeit: Float = 0, warnTag = -1
    /// Landeplaetze im Umkreis: Wipfel, Zaunpfaehle
    var sitze: (V3, Float) -> [V3] = { _, _ in [] }
    /// Wie dicht die Deckung an einem Ort ist (0 offen, 1 dichte Krone)
    var laub: (V3) -> Float = { _ in 0 }

    init(welt: Welt, art: Art = .raufuss, weiden: [Weide] = []) {
        self.welt = welt; self.art = art; natur = Tierwelt(welt: welt, weiden: weiden); beutearten = Tierdaten.beute(art)
        let x: Float = 5150, n: Float = 3250                 // Wiesen suedwestlich von Brenig, Blick auf den Ort
        flug = Flug(pos: V3(x, welt.hoehe(x, n) + (art.nachtaktiv ? 34 : 70), -n), kurs: 0.55); flug.v = art.vMin + 4; flug.steh = art.steh
        partner = Flug(pos: V3(x + 260, welt.hoehe(x, n) + 170, -(n + 380)), kurs: 2)
        ziele = art.nachtaktiv ? [Ziel(titel: "3 Beutetiere fangen"), Ziel(titel: "Vor Tagesanbruch gut versteckt sitzen"), Ziel(titel: "Einen ganzen Tag unentdeckt bleiben"), Ziel(titel: "Partner gewinnen"), Ziel(titel: "Brutplatz wählen")]
            : [Ziel(titel: "3 Beutetiere fangen"), Ziel(titel: "In der Thermik auf 300 m steigen"), Ziel(titel: "Auf einem Ansitz landen"), Ziel(titel: "Partner im Balzflug gewinnen"), Ziel(titel: "Horstplatz wählen")]
        lauf.stunde = art.nachtaktiv ? 20.7 : 8.6
        melde(art.nachtaktiv ? "Die Dämmerung beginnt – deine Zeit" : "Halte Ausschau nach Mäusen auf den Wiesen")
    }
    func melde(_ t: String) { meldung = t; meldungZeit = 4 }
    var hoeheUeberGrund: Float { flug.pos.y - welt.hoehe(flug.pos.x, -flug.pos.z) }

    func schritt(_ dtRoh: Float) {
        let dt = min(dtRoh, 0.05); zeit += dt; meldungZeit = max(0, meldungZeit - dt)
        lauf.schritt(dt)
        stossen(dt); var st = steuer; if stossSperre { st.stoss = false }; flug.schritt(dt, st, art, welt, tag: lauf.thermik, kraft: puste); ankommen()
        // Kraft (kurzfristig) und Energie (Hunger); im Zeitraffer vergeht auch der Hunger schneller
        puste = klemme(puste + (flug.leistung > 0.1 ? -flug.leistung * 0.030 : (flug.lage == .flug ? 0.060 : 0.20)) * dt, 0, 1)
        energie = klemme(energie - (0.00040 + flug.leistung * 0.0016) * dt - (lauf.raffung > 1 ? 0.00022 * lauf.raffung * dt : 0), 0.03, 1)
        if energie <= 0.05 { if meldungZeit <= 0 { melde("Zu schwach – fang etwas, bevor du weiterfliegst") }; puste = min(puste, 0.4) }
        natur.schritt(dt, flug, art, licht: lauf.licht, hassen: gehasst, deckung: deckung)
        sehen(dt); greifen(); fressen(dt); balzflug(dt); verstecken(dt); tageswechsel(); zielePruefen()
    }

    // MARK: Sehen und Anvisieren
    func sichtweite(_ t: Tier) -> Float {
        let l = lauf.licht, auge: Float = art.nachtaktiv ? misch(1.0, 0.62, l) : misch(0.16, 1, l)
        let ruhig: Float = flug.lage == .ansitz ? 120 : flug.ruetteln > 0.5 ? 115 : flug.lage == .boden ? 22 : 62 - 14 * weich(12, 20, flug.v)
        return ruhig * auge * Tierdaten.alle[t.art]!.auffall * (t.tempo > 0.05 ? 1.3 : 1)
    }
    /// Beute faellt erst auf, wenn sie nah genug ist und im Blickfeld liegt; danach bleibt sie im Auge, bis sie verschwindet
    private func sehen(_ dt: Float) {
        let blick = V3(sin(flug.kurs), 0, -cos(flug.kurs)), rund: Float = flug.ruetteln > 0.5 || flug.lage != .flug ? -0.35 : 0.25
        for i in natur.tiere.indices where beutearten.contains(natur.tiere[i].art) {
            let t = natur.tiere[i]; if !t.aktiv || t.tun == .imBau || t.tun == .gefangen { natur.tiere[i].gesehen = 0; continue }
            let d = t.ort - flug.pos, L = laenge(d), w = sichtweite(t), h = V3(d.x, 0, d.z), vor = laenge(h) < 6 ? 1 : (norm(h) * blick).sum()
            if L < w * (t.gesehen >= 1 ? 1.5 : 1), vor > (t.gesehen >= 1 ? -0.6 : rund) { natur.tiere[i].gesehen = min(1, t.gesehen + dt * (0.8 + 2.6 * (1 - L / (w * 1.5)))); natur.tiere[i].blind = 0 }
            else { natur.tiere[i].blind += dt; if natur.tiere[i].blind > (i == fokus ? 5 : 2.5) { natur.tiere[i].gesehen = max(0, t.gesehen - dt * 1.5) } }
        }
        if let f = fokus, !stoesst, natur.tiere[f].tun == .fliegt { fokus = nil }
        if let f = fokus, natur.tiere[f].gesehen < 0.3 || !natur.tiere[f].aktiv { let t = natur.tiere[f]; fokus = nil; if t.tun == .imBau { melde("\(Tierdaten.alle[t.art]!.name) ist im Loch verschwunden") } }
    }
    private func rang(_ i: Int) -> Float { let d = natur.tiere[i].ort - flug.pos, h = V3(d.x, 0, d.z), e = abs(winkel(atan2(h.x, -h.z) - flug.kurs)); return laenge(d) * (1 + e * 1.2) * (natur.tiere[i].tun == .fliegt ? 5 : Tierdaten.alle[natur.tiere[i].art]!.fliegt > 0 ? 2.2 : 1) }
    var entdeckt: [Int] { natur.tiere.indices.filter { natur.tiere[$0].gesehen >= 1 && natur.tiere[$0].aktiv && beutearten.contains(natur.tiere[$0].art) && natur.tiere[$0].tun != .gefangen && natur.tiere[$0].tun != .fliegt && natur.tiere[$0].tun != .hasst } }
    /// Fokus auf die naechstliegende Beute, beim erneuten Druecken auf die naechste
    func fokusWechseln() {
        let l = entdeckt.sorted { rang($0) < rang($1) }; guard !l.isEmpty else { melde(flug.lage == .flug ? "Noch keine Beute entdeckt – rüttle oder setz dich auf einen Ansitz" : "Noch keine Beute entdeckt"); return }
        if let f = fokus, let p = l.firstIndex(of: f) { fokus = l.count > 1 ? l[(p + 1) % min(l.count, 5)] : f } else { fokus = l[0] }
    }
    func fokussiere(id: Int) { if let i = entdeckt.first(where: { natur.tiere[$0].id == id }) { fokus = i } }

    // MARK: Stoss
    private func stossen(_ dt: Float) {
        defer { altStoss = steuer.stoss; altSchlag = steuer.schlag }; if !steuer.stoss { stossSperre = false }; stossZeit += dt
        if steuer.stoss && !altStoss && getragen == nil {
            if fokus == nil, let n = entdeckt.min(by: { rang($0) < rang($1) }), rang(n) < 130 { fokus = n }
            if let f = fokus, natur.tiere[f].tun != .imBau, laenge(natur.tiere[f].ort - flug.pos) < 190 { stossSperre = true; if flug.lage != .flug { flug.abheben(art); flug.start = 0 }; stoesst = true; stossZeit = 0; stossGrenze = 4 + laenge(natur.tiere[f].ort - flug.pos) / 8; versuche += 1 }
        }
        guard stoesst else { return }
        guard let f = fokus, natur.tiere[f].tun != .imBau, natur.tiere[f].aktiv else { stoesst = false; flug.hochziehen(); return }
        // Abbruch: Schlag-Taste oder Stick kraeftig ziehen
        if steuer.schlag && !altSchlag || (steuer.y < -0.75 && stossZeit > 0.4) { stoesst = false; flug.hochziehen(); return }
        // Aufgeflogene Voegel holt ein Bussard nicht mehr ein, ausser er ist schon fast dran
        if natur.tiere[f].tun == .fliegt, laenge(natur.tiere[f].ort - flug.fang) > 7 { stoesst = false; fokus = nil; flug.hochziehen(); melde("Aufgeflogen!"); return }
        if stossZeit > stossGrenze { stoesst = false; flug.hochziehen(); melde("Entwischt"); return }
        let t = natur.tiere[f], L = laenge(t.ort - flug.fang), vor = min(0.5, L / max(8, flug.v)) * t.tempo
        flug.fuehrung = .beute(t.ort + V3(sin(t.blick) * vor, 0.02, -cos(t.blick) * vor))
    }
    private func greifen() {
        guard stoesst, let i = fokus else { return }; let t = natur.tiere[i], L = laenge(t.ort - flug.fang)
        if L < 0.42 {
            natur.tiere[i].tun = .gefangen; natur.tiere[i].gesehen = 0; getragen = i; gefangen += 1; ereignis += 1; fressZeit = 3.4; fokus = nil; stoesst = false; flug.fuehrung = nil
            melde("\(Tierdaten.alle[t.art]!.name) gefangen!" + (gefangen == 1 ? " Am Boden oder auf einem Ansitz frisst du sie" : ""))
            if t.y < welt.hoehe(t.x, t.n) + 0.5 { flug.lage = .boden; flug.pos.y = welt.hoehe(flug.pos.x, -flug.pos.z) + art.steh + 0.01; flug.v = 0; flug.gamma = 0 } else { flug.hochziehen() }
        }
    }
    private func fressen(_ dt: Float) {
        if getragen != nil, flug.lage == .flug { tragZeit += dt; if tragZeit > 6, meldungZeit <= 0 { tragZeit = 0; melde("Lande auf einem Ansitz oder am Boden, um zu fressen") } } else { tragZeit = 0 }
        guard let i = getragen, flug.lage != .flug else { return }
        fressZeit -= dt
        if fressZeit < 0 { energie = min(1, energie + (Tierdaten.alle[natur.tiere[i].art]!.energie) * (art.masse < 0.6 ? 1.6 : 1)); getragen = nil; natur.neu(i, flug.pos); melde(energie > 0.95 ? "Satt" : "Gefressen – Energie aufgefüllt") }
    }

    // MARK: Landen und Abheben
    private func ankommen() {
        guard case .landen(let z)? = flug.fuehrung else { return }
        if steuer.schlag && !altSchlag { flug.hochziehen(); return }
        if laenge(z - flug.pos) < 0.12 { flug.pos = z; flug.fuehrung = nil; let grund = z.y - welt.hoehe(z.x, -z.z) < art.steh + 0.1; flug.lage = grund ? .boden : .ansitz; flug.gamma = 0; flug.v = 0; steuer = Steuer(); ruheZeit = 0; if !grund { pruefeSitz() } else if art.nachtaktiv, lauf.licht > 0.3 { melde("Am Boden bist du leichte Beute – flieg in einen Baum") } }
    }
    private func pruefeSitz() {
        deckung = laub(flug.pos)
        if art.nachtaktiv, lauf.licht > 0.3 { melde(deckung > 0.6 ? "Gutes Versteck – hier findet dich so schnell niemand" : deckung > 0.35 ? "Mäßige Deckung – such lieber dichteres Laub" : "Hier sitzt du offen, die Krähen werden dich finden") }
    }
    /// Kontexttaste: naechsten Ansitz in Blickrichtung anfliegen, sonst am Boden landen; sitzend: abheben
    func ansitzOderStart() {
        if flug.lage != .flug { flug.abheben(art); return }
        let vor = V3(sin(flug.kurs), 0, -cos(flug.kurs)), dunkel = art.nachtaktiv && lauf.licht > 0.3
        let l = sitze(flug.pos, 130).map { s -> (Float, V3) in let d = s - flug.pos, L = laenge(d), c = (norm(V3(d.x, 0, d.z)) * vor).sum(); return (L * (1.9 - 0.9 * c) + max(0, d.y - 6) * 2 - (dunkel ? laub(s) * 45 : 0), s) }
        if let b = l.min(by: { $0.0 < $1.0 }) { flug.fuehrung = .landen(b.1 + V3(0, art.steh, 0)); stoesst = false; return }
        let p = flug.pos + vor * (12 + hoeheUeberGrund * 1.5)
        if hoeheUeberGrund < 40, Welt.offen(welt.boden(p.x, -p.z)) { flug.fuehrung = .landen(V3(p.x, welt.hoehe(p.x, -p.z) + art.steh + 0.01, p.z)) } else { melde("Kein Ansitz in Reichweite") }
    }

    // MARK: Verstecken, Hassen, Zeit
    private func verstecken(_ dt: Float) {
        let eule = art.nachtaktiv, hell = lauf.licht
        if flug.lage != .ansitz { deckung = 0 }
        if eule {
            // Tagsueber offen unterwegs oder schlecht versteckt: Kleinvoegel und Kraehen schlagen Alarm
            hassen = klemme(hassen + (hell > 0.35 && deckung < 0.6 ? (flug.lage == .flug ? 0.045 : 0.07 * (1 - deckung)) : -0.16) * dt * min(lauf.raffung, 12), 0, 1)
        } else { hassen = klemme(hassen + (flug.lage == .flug && hell > 0.5 && natur.tiere.contains { $0.art == .kraehe && $0.aktiv && laenge($0.ort - flug.pos) < 45 } ? 0.05 : -0.05) * dt, 0, 1) }
        if !gehasst, hassen >= 1 { gehasst = true; lauf.raffung = 1; melde(eule ? "Krähen haben dich entdeckt! Flieh in dichtes Laub" : "Krähen hassen auf dich – schraub dich hoch oder zieh ab") }
        if gehasst, hassen < 0.35 { gehasst = false; melde(eule ? "Die Krähen geben auf" : "Die Krähen drehen ab") }
        if gehasst { energie = max(0.03, energie - 0.0028 * dt); puste = max(0, puste - 0.01 * dt); if !eule { hassen -= (0.075 + (hoeheUeberGrund > 140 ? 0.1 : 0)) * dt } }
        versteckt = flug.lage == .ansitz && deckung > 0.6
        if flug.lage != .ansitz { lauf.raffung = 1 }
        // Zeitraffer endet, sobald die eigene Aktivitaetszeit beginnt
        if lauf.raffung > 1, istWach { lauf.raffung = 1; melde(eule ? "Es dämmert – Zeit zu jagen" : "Der Morgen ist da") }
    }
    /// Hinweis, wenn die eigene Aktivitaetszeit endet
    private func tageswechsel() {
        let t = lauf.licht, h = lauf.stunde
        if art.nachtaktiv ? (h > 4 && h < 9 && t > 0.10) : (h > 18 && t < 0.35), warnTag != lauf.tage {
            warnTag = lauf.tage; if flug.lage != .ansitz || (art.nachtaktiv && deckung < 0.6) { melde(art.nachtaktiv ? "Es wird hell – such dir ein Versteck in dichtem Laub" : "Es wird dunkel – such dir einen Schlafplatz") }
        }
    }
    private var istWach: Bool { art.nachtaktiv ? (lauf.stunde > 20.6 && lauf.stunde < 21.2) : (lauf.stunde > 6.2 && lauf.stunde < 6.8) }
    var kannRuhen: Bool { flug.lage == .ansitz && !gehasst && getragen == nil }
    func raffen(_ an: Bool) { guard !an || kannRuhen else { melde("Dafür musst du ruhig auf einem Ansitz sitzen"); return }; lauf.raffung = an ? 45 : 1 }
    /// Springt zur naechsten Jagdzeit: Eulen zur Abenddaemmerung, Tagjaeger zum Morgen
    func ueberspringen() {
        guard kannRuhen else { melde("Dafür musst du ruhig auf einem Ansitz sitzen"); return }
        if art.nachtaktiv, lauf.licht > 0.3, deckung < 0.6 { melde("Hier sitzt du zu offen zum Schlafen – such dichteres Laub"); return }
        let ziel: Float = art.nachtaktiv ? 20.7 : 6.3; var h = ziel - lauf.stunde; if h < 0.3 { h += 24; lauf.tage += 1 } else if lauf.stunde > ziel { lauf.tage += 1 }
        if art.nachtaktiv, lauf.licht > 0.3 { ziele[2].fertig = true }
        lauf.stunde = ziel; lauf.raffung = 1; energie = max(0.15, energie - h * 0.011); puste = 1; for i in natur.tiere.indices where i != getragen { natur.tiere[i].aktiv = false; natur.tiere[i].gesehen = 0; natur.tiere[i].zeit = 0 }
        fokus = nil; ereignis += 1; melde(art.nachtaktiv ? "Abenddämmerung – Zeit zu jagen" : "Ein neuer Morgen")
    }

    private func balzflug(_ dt: Float) {
        // Der Partner kreist in der Luft und folgt nach der Paarung lose; Eulen fliegen niedrig und nur nachts
        partnerWinkel += dt * (art.nachtaktiv ? 0.19 : 0.23); let eule = art.nachtaktiv
        let mitte = horst ?? (eule ? V3(5330, 0, -2900) : V3(5500, 0, -3700)), basis = gepaart ? (horst ?? flug.pos) : mitte
        let R: Float = gepaart ? 45 : eule ? 38 : 130
        let ziel = V3(basis.x + cos(partnerWinkel) * R, 0, basis.z + sin(partnerWinkel) * R), g = welt.hoehe(ziel.x, -ziel.z)
        let p = V3(ziel.x, eule ? g + 30 : max(g + 60, gepaart && horst == nil ? flug.pos.y + 6 : g + 120 + 25 * sin(zeit * 0.07)), ziel.z)
        let d = p - partner.pos; let s = min(1, dt * 0.8)
        partner.pos += d * s; partner.kurs = atan2(-sin(partnerWinkel), -cos(partnerWinkel)); partner.quer = eule ? 0.28 : 0.42; partner.v = 10
        partner.schlagKraft += ((sin(zeit * (eule ? 0.9 : 0.4)) > (eule ? -0.2 : 0.6) ? 1 : 0) - partner.schlagKraft) * (1 - exp(-dt * 5)); partner.schlagWeite = 0.78; if partner.schlagKraft > 0.04 { partner.schlagPhase += dt * art.takt }
        if !gepaart, flug.lage == .flug || eule, partnerDa, laenge(partner.pos - flug.pos) < 50 {
            balz = min(1, balz + dt / 20)
            if balz >= 1 { gepaart = true; ereignis += 1; melde(eule ? "Ihr seid ein Paar. Sucht jetzt einen alten Baum zum Brüten" : "Ihr seid ein Paar. Sucht jetzt einen Horstplatz am Waldrand") }
        }
    }
    var partnerDa: Bool { art.nachtaktiv ? lauf.licht < 0.6 : lauf.licht > 0.25 }
    /// Bewertet einen Horstbaum: alter Wald, offene Jagdflaeche in der Naehe, Abstand zu Haeusern und Wegen
    func horstGuete(_ p: V3) -> (wert: Float, text: String) {
        var wald: Float = 0, offen: Float = 0, stoer: Float = 0
        for i in 0..<48 {
            let w = Float(i) * 0.7854, r: Float = [15, 35, 70, 120, 180, 260][i / 8]; let b = welt.boden(p.x + sin(w) * r, -p.z + cos(w) * r)
            if r < 60, b == .wald { wald += 1 / 16 }; if r > 60, b == .wiese || b == .acker || b == .obst { offen += 1 / 32 }
            if r < 200, b == .haus || b == .siedlung { stoer += 1 / 12 }; if r < 60, b == .weg { stoer += 1 / 16 }
        }
        let g = klemme(wald * 0.6 + min(1, offen * 1.8) * 0.5 - stoer, 0, 1)
        return (g, g > 0.6 ? "Ruhiger Waldrand mit Jagdflächen – sehr gut" : wald < 0.4 ? "Zu wenig Wald um den Brutplatz" : stoer > 0.3 ? "Zu viel Störung durch Menschen" : offen < 0.2 ? "Offene Jagdflächen zu weit weg" : "Brauchbar, aber nicht ideal")
    }
    func baueHorst() {
        guard flug.lage == .ansitz else { return }
        let g = horstGuete(flug.pos)
        if g.wert > 0.45 { horst = flug.pos; ereignis += 1; melde("Brutplatz gewählt: " + g.text) } else { melde(g.text) }
    }
    private func zielePruefen() {
        ziele[0].stand = "\(min(gefangen, 3))/3"; ziele[0].fertig = gefangen >= 3
        if art.nachtaktiv { if versteckt, lauf.stunde > 4, lauf.stunde < 9 { ziele[1].fertig = true } } else {
            if hoeheUeberGrund > 300 { ziele[1].fertig = true }; ziele[1].stand = "\(Int(hoeheUeberGrund)) m"; if flug.lage == .ansitz { ziele[2].fertig = true }
        }
        ziele[3].fertig = gepaart; ziele[3].stand = "\(Int(balz * 100)) %"; ziele[4].fertig = horst != nil
    }
}
extension Flug {
    /// Position der Faenge
    var fang: V3 { pos + V3(sin(kurs), 0, -cos(kurs)) * (steh * 0.95) + V3(0, -steh - 0.01, 0) }
}
