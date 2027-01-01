import Foundation

struct Maus {
    enum Tun { case frisst, laeuft, erstarrt, flieht, imBau, gefangen }
    var x: Float, n: Float, y: Float = 0, blick: Float = 0, tun = Tun.frisst, zeit: Float = 0, bau: (Float, Float), tempo: Float = 0, aktiv = true, id = 0
}
struct Ziel { let titel: String; var fertig = false; var stand = "" }

/// Spielzustand: Energiehaushalt, Beute, Partner, Horst
final class Spiel {
    let welt: Welt, art: Art
    var flug: Flug, steuer = Steuer()
    var energie: Float = 0.72, puste: Float = 1, tag: Float = 1
    var maeuse: [Maus] = [], getragen: Int? = nil, gefangen = 0, versuche = 0
    var partner: Flug, balz: Float = 0, gepaart = false, horst: V3? = nil
    var meldung = "", meldungZeit: Float = 0, ereignis = 0
    var ziele = [Ziel(titel: "3 Mäuse fangen"), Ziel(titel: "In der Thermik auf 300 m steigen"), Ziel(titel: "Auf einem Baum ansitzen"), Ziel(titel: "Partner im Balzflug gewinnen"), Ziel(titel: "Horstplatz wählen")]
    private var z = Zufall(4242), fressZeit: Float = 0, naechste = 0, zeit: Float = 0, partnerWinkel: Float = 0
    var baumwipfel: (V3, Float) -> V3? = { _, _ in nil }     // liefert den naechsten Wipfel im Umkreis

    init(welt: Welt, art: Art = .raufuss) {
        self.welt = welt; self.art = art
        let x: Float = 5150, n: Float = 3250                 // Wiesen suedwestlich von Brenig, Blick auf den Ort
        flug = Flug(pos: V3(x, welt.hoehe(x, n) + 95, -n), kurs: 0.55)
        partner = Flug(pos: V3(x + 260, welt.hoehe(x, n) + 170, -(n + 380)), kurs: 2)
        for _ in 0..<64 { maeuse.append(neueMaus(nah: false)) }
        melde("Halte Ausschau nach Mäusen auf den Wiesen")
    }
    func melde(_ t: String) { meldung = t; meldungZeit = 4 }

    private func neueMaus(nah: Bool) -> Maus {
        for _ in 0..<60 {
            let w = z.f(0, 2 * .pi), r = z.f(nah ? 90 : 15, 260), x = flug.pos.x + sin(w) * r, n = -flug.pos.z + cos(w) * r
            let b = welt.boden(x, n)
            if b == .wiese || b == .sonst || (b == .acker && z.f(0, 1) < 0.10) || (b == .obst && z.f(0, 1) < 0.5) {
                naechste += 1
                return Maus(x: x, n: n, y: welt.hoehe(x, n), blick: z.f(0, 6.28), zeit: z.f(0.5, 5), bau: (x + z.f(-5, 5), n + z.f(-5, 5)), id: naechste)
            }
        }
        return Maus(x: flug.pos.x, n: -flug.pos.z + 300, bau: (0, 0), aktiv: false, id: -1)
    }
    var hoeheUeberGrund: Float { flug.pos.y - welt.hoehe(flug.pos.x, -flug.pos.z) }

    func schritt(_ dtRoh: Float) {
        let dt = min(dtRoh, 0.05); zeit += dt; meldungZeit = max(0, meldungZeit - dt)
        flug.schritt(dt, steuer, art, welt, tag: tag, kraft: puste)
        // Kraft (kurzfristig) und Energie (Hunger)
        puste = klemme(puste + (flug.leistung > 0.1 ? -flug.leistung * 0.040 : (flug.lage == .flug ? 0.045 : 0.14)) * dt, 0, 1)
        energie = klemme(energie - (0.00055 + flug.leistung * 0.0021) * dt, 0, 1)
        if energie <= 0 { melde("Zu schwach – ruh dich aus und fang etwas"); puste = min(puste, 0.35) }
        for i in maeuse.indices { bewege(&maeuse[i], dt) }
        jagd(); fressen(dt); balzflug(dt); zielePruefen()
    }

    private func bewege(_ m: inout Maus, _ dt: Float) {
        if m.tun == .gefangen { return }
        let dx = m.x - flug.pos.x, dn = m.n + flug.pos.z, d2 = dx * dx + dn * dn
        if !m.aktiv || d2 > 330 * 330 { m = neueMaus(nah: true); return }
        m.zeit -= dt
        let d = d2.squareRoot(), ag = flug.pos.y - m.y
        // Eine Maus bemerkt den Vogel spaet: Naehe, Tempo und Fluegelschlag verraten ihn
        let gefahr = flug.lage == .flug ? (flug.leistung * 9 + flug.v * 0.42) / max(2, (d2 + ag * ag).squareRoot()) : 0
        if gefahr > 1.15, m.tun != .flieht, m.tun != .imBau {
            if m.tun == .erstarrt { if m.zeit < 0 { m.tun = .flieht } } else { m.tun = z.f(0, 1) < 0.45 ? .erstarrt : .flieht; m.zeit = z.f(0.25, 0.9) }
        }
        switch m.tun {
        case .frisst: m.tempo = 0; if m.zeit < 0 { m.tun = .laeuft; m.blick += z.f(-1.6, 1.6); m.zeit = z.f(0.4, 1.8) }
        case .laeuft: m.tempo = 0.75; if m.zeit < 0 { m.tun = .frisst; m.zeit = z.f(1.5, 7) }
        case .erstarrt: m.tempo = 0; if m.zeit < -2 { m.tun = .frisst; m.zeit = 2 }
        case .flieht:
            let bx = m.bau.0 - m.x, bn = m.bau.1 - m.n, b = (bx * bx + bn * bn).squareRoot()
            if b < 0.3 { m.tun = .imBau; m.zeit = z.f(8, 20); m.tempo = 0 } else { m.blick = atan2(bx, bn); m.tempo = 2.3 }
        case .imBau: m.tempo = 0; if m.zeit < 0, d > 25 || ag > 30 { m.tun = .frisst; m.zeit = z.f(1, 4) }
        case .gefangen: break
        }
        m.x += sin(m.blick) * m.tempo * dt; m.n += cos(m.blick) * m.tempo * dt; m.y = welt.hoehe(m.x, m.n)
    }
    /// Position der Faenge
    var fang: V3 { let r = flug.richtung; return flug.pos + V3(r.x, 0, r.z) * 0.17 + V3(0, -0.19, 0) }
    private var stossAktiv = false
    private func jagd() {
        guard getragen == nil else { return }
        let f = fang, ag = hoeheUeberGrund
        if flug.faenge > 0.5 && ag < 1.6 {
            for i in maeuse.indices where maeuse[i].tun != .imBau && maeuse[i].aktiv {
                let dx = maeuse[i].x - f.x, dn = maeuse[i].n + f.z
                if dx * dx + dn * dn < 1.15 * 1.15 {
                    maeuse[i].tun = .gefangen; getragen = i; gefangen += 1; ereignis += 1; fressZeit = 3.2
                    melde(gefangen == 1 ? "Gefangen! Am Boden oder auf einem Ansitz fressen" : "Beute!"); return
                }
            }
            if !stossAktiv { versuche += 1; stossAktiv = true }
        } else if ag > 6 { stossAktiv = false }
    }
    private func fressen(_ dt: Float) {
        guard let i = getragen, flug.lage != .flug else { return }
        fressZeit -= dt
        if fressZeit < 0 { energie = min(1, energie + 0.11); getragen = nil; maeuse[i] = neueMaus(nah: true); melde("Satt genug für die nächste Runde") }
    }
    private func balzflug(_ dt: Float) {
        // Der Partner kreist in der Luft und folgt nach der Paarung lose
        partnerWinkel += dt * 0.23
        let mitte = horst ?? V3(5500, 0, -3700), basis = gepaart ? (horst ?? flug.pos) : mitte
        let R: Float = gepaart ? 45 : 130
        let ziel = V3(basis.x + cos(partnerWinkel) * R, 0, basis.z + sin(partnerWinkel) * R)
        let p = V3(ziel.x, max(welt.hoehe(ziel.x, -ziel.z) + 60, gepaart && horst == nil ? flug.pos.y + 6 : welt.hoehe(ziel.x, -ziel.z) + 120 + 25 * sin(zeit * 0.07)), ziel.z)
        let d = p - partner.pos; let s = min(1, dt * 0.8)
        partner.pos += d * s; partner.kurs = atan2(-sin(partnerWinkel), -cos(partnerWinkel)); partner.quer = 0.42
        partner.schlagKraft += ((sin(zeit * 0.4) > 0.6 ? 1 : 0) - partner.schlagKraft) * (1 - exp(-dt * 5)); partner.schlagWeite = 0.78; if partner.schlagKraft > 0.04 { partner.schlagPhase += dt * 2.35 }
        if !gepaart, flug.lage == .flug, laenge(partner.pos - flug.pos) < 45 {
            balz = min(1, balz + dt / 22)
            if balz >= 1 { gepaart = true; ereignis += 1; melde("Ihr seid ein Paar. Sucht jetzt einen Horstplatz am Waldrand") }
        }
    }
    /// Bewertet einen Horstbaum: alter Wald, offene Jagdflaeche in der Naehe, Abstand zu Haeusern und Wegen
    func horstGuete(_ p: V3) -> (wert: Float, text: String) {
        var wald: Float = 0, offen: Float = 0, stoer: Float = 0
        for i in 0..<48 {
            let w = Float(i) * 0.7854, r: Float = [15, 35, 70, 120, 180, 260][i / 8]; let b = welt.boden(p.x + sin(w) * r, -p.z + cos(w) * r)
            if r < 60, b == .wald { wald += 1 / 16 }; if r > 60, b == .wiese || b == .acker || b == .obst { offen += 1 / 32 }
            if r < 200, b == .haus || b == .siedlung { stoer += 1 / 12 }; if r < 60, b == .weg { stoer += 1 / 16 }
        }
        let g = klemme(wald * 0.6 + min(1, offen * 1.8) * 0.5 - stoer, 0, 1)
        return (g, g > 0.6 ? "Ruhiger Waldrand mit Jagdflächen – sehr gut" : wald < 0.4 ? "Zu wenig Wald um den Horst" : stoer > 0.3 ? "Zu viel Störung durch Menschen" : offen < 0.2 ? "Offene Jagdflächen zu weit weg" : "Brauchbar, aber nicht ideal")
    }
    func baueHorst() {
        guard flug.lage == .ansitz else { return }
        let g = horstGuete(flug.pos)
        if g.wert > 0.45 { horst = flug.pos; ereignis += 1; melde("Horstplatz gewählt: " + g.text) } else { melde(g.text) }
    }
    /// Kontexttaste: landen auf dem naechsten Wipfel, oder abheben
    func ansitzOderStart() {
        if flug.lage != .flug { flug.abheben(); return }
        if let w = baumwipfel(flug.pos, 22) { flug.pos = w + V3(-sin(flug.kurs) * 0.06, 0.177, cos(flug.kurs) * 0.06); flug.lage = .ansitz; flug.gamma = 0; flug.v = 0; steuer = Steuer() } else { melde("Kein Baum in Reichweite") }
    }
    private func zielePruefen() {
        ziele[0].stand = "\(min(gefangen, 3))/3"; ziele[0].fertig = gefangen >= 3
        if hoeheUeberGrund > 300 { ziele[1].fertig = true }; ziele[1].stand = "\(Int(hoeheUeberGrund)) m"
        if flug.lage == .ansitz { ziele[2].fertig = true }
        ziele[3].fertig = gepaart; ziele[3].stand = "\(Int(balz * 100)) %"; ziele[4].fertig = horst != nil
    }
}
