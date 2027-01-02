import Foundation

struct Steuer {
    var x: Float = 0, y: Float = 0          // Stick: rechts = Rechtskurve, oben = Nase runter
    var schlag = false, stoss = false, ruettel = false
    /// Zu Fuss: gewuenschte Laufrichtung in der Welt (Ost, Nord), Laenge 0...1
    var gang = SIMD2<Float>(0, 0)
}

enum Lage { case flug, ansitz, boden }
/// Der Vogel fliegt selbst ein Ziel an: Beute im Stoss oder einen Landeplatz
enum Fuehrung { case beute(V3), landen(V3), durch }

func winkel(_ a: Float) -> Float { var e = a.truncatingRemainder(dividingBy: 2 * .pi); if e > .pi { e -= 2 * .pi } else if e < -.pi { e += 2 * .pi }; return e }

/// Punktmassen-Flugmodell mit echter Widerstandspolare: Hoehe laesst sich nur gegen Energie oder Aufwind tauschen
struct Flug {
    var pos: V3, v: Float = 11, gamma: Float = 0, kurs: Float = 0, quer: Float = 0
    var lage = Lage.flug
    var schlagPhase: Float = 0, schlagKraft: Float = 0, angelegt: Float = 0, faenge: Float = 0, ruetteln: Float = 0
    var schlagWeite: Float = 1, rollen: Float = 0, serie: Float = 0, trieb: Float = 0, pausiert = false     // Schlagserie: einige Schlaege, dann Gleiten
    var steigen: Float = 0, last: Float = 1, leistung: Float = 0
    var start: Float = 0, startWinkel: Float = 0.4          // Abflug: der Vogel schlaegt von selbst und steigt weg
    var steh: Float = 0.177, fuehrung: Fuehrung? = nil, weg: [V3] = [], bremse: Float = 0, selbst = false
    var abgefangen = false, jagdNah = false, hatz: Float = 0, klatsch: Float = 0, vMax: Float = 0        // Beute dicht voraus; Fluegelklatschen in der Balz; Spitzentempo im Stoss
    /// Zu Fuss: Tempo, Takt der Beine, seitliches Trippeln auf dem Ast, Huepfer 0...1
    var gehV: Float = 0, gehPhase: Float = 0, seitwaerts: Float = 0, huepf: Float = 0
    static let g: Float = 9.81, rho: Float = 1.2

    init(pos: V3, kurs: Float) { self.pos = pos; self.kurs = kurs }
    /// Kurs 0 = Norden (-z), im Uhrzeigersinn
    var richtung: V3 { V3(sin(kurs) * cos(gamma), sin(gamma), -cos(kurs) * cos(gamma)) }

    /// Wind gegenueber dem ueblichen Tag
    var windstark: Float = 1
    /// Zaehlt, wie oft der Vogel gegen ein Haus geflogen ist, und wie schnell zuletzt
    var prall = 0, prallV: Float = 0
    mutating func schritt(_ dt: Float, _ roh: Steuer, _ art: Art, _ welt: Welt, tag: Float, kraft: Float) {
        guard lage == .flug else { v = 0; leistung = 0; schlagKraft = 0; quer *= 1 - min(1, dt * 4); steigen = 0; angelegt *= 1 - min(1, dt * 5); ruetteln *= 1 - min(1, dt * 6); faenge *= 1 - min(1, dt * 4); bremse *= 1 - min(1, dt * 5); start = 0; fuehrung = nil; return }
        let k = { (r: Float) in 1 - exp(-dt * r) }
        let agl = pos.y - welt.grund(pos.x, -pos.z, pos.y), vMin = art.vMin
        start = max(0, start - dt); var s = roh
        // Aus dem freien Stoss faengt sich der Vogel rechtzeitig ab, ausser man drueckt ihn bewusst nach unten
        let fang = 3 + v * v * (1 - cos(min(0, gamma))) / (max(3, art.maxLast) * 0.60 * Flug.g) + v * max(0, -sin(gamma)) * 0.42
        // Der Sprint jagt dicht ueber dem Boden hinter der Beute her: dort wird nur die Nase gerade gehalten, nie hochgezogen
        if art.stossart == .sprint { abgefangen = false; let knapp = 1.0 + v * max(0, -sin(gamma)) * 0.5; if s.stoss, !jagdNah, agl < knapp { s.y = min(s.y, -0.04 - (knapp - agl) * 0.12) } }
        else if !s.stoss || agl > fang + 26 { abgefangen = false } else if s.y < 0.5, !jagdNah, agl < fang { abgefangen = true }
        if abgefangen { s.stoss = false; if v > art.vReise || agl < fang { s.y = min(s.y, v > art.vMin + 3 ? -0.55 : -0.1) } }      // Schwung in Hoehe umsetzen
        klatsch = max(0, klatsch - dt); let sprint = s.stoss && art.stossart == .sprint, falt: Float = art.stossart == .falten ? 1 : art.stossart == .kippen ? 0.55 : 0
        if let f = fuehrung { gefuehrt(f, dt, art, welt); takten(dt, art, false); return }
        bremse += (0 - bremse) * k(4)
        // Ein Vogel laesst sich nicht fallen: wird er zu langsam oder kommt er dem Boden nahe, schlaegt er von selbst
        selbst = !s.schlag && !(s.stoss && !sprint) && !s.ruettel && (start > 0 || (kraft > 0.02 && (v < vMin + 1.5 || (agl < 3.5 && s.y < 0.3 && !jagdNah))))
        let schlag = ((s.schlag || sprint) && kraft > 0.01) || selbst
        // Reiseflug wie beim echten Bussard: Serien von 4 bis 6 Schlaegen, dazwischen kurzes Gleiten. Beim Steigen und Abheben durchgehend
        let reise = s.schlag && schlag && !sprint && hatz < 0.3 && !s.ruettel && start <= 0 && abs(quer) < 0.5 && v > art.vReise * 0.88 && gamma < 0.10
        if !schlag { serie = 0; pausiert = false } else if reise {
            if pausiert { serie -= dt; if serie <= 0 { pausiert = false; serie = 0 } }
            else if serie >= 4 + Float(Int(schlagPhase) % 3) { pausiert = true; serie = 0.95 + 0.25 * Float(Int(schlagPhase) % 4) }
        } else { pausiert = false }
        let ruettelt = s.ruettel && kraft > 0.01, aktiv = (schlag && !pausiert) || ruettelt
        schlagKraft += ((aktiv ? 1 : 0) - schlagKraft) * k(aktiv ? 9 : 4.5)
        schlagWeite += ((ruettelt ? 0.86 : start > 0 ? 1.15 : misch(1.08, 0.74, weich(vMin + 1, vMin + 5, v))) - schlagWeite) * k(4)
        angelegt += ((s.stoss ? falt : 0) - angelegt) * k(6)
        ruetteln += ((ruettelt ? 1 : 0) - ruetteln) * k(ruettelt ? 5.5 : 4)
        faenge += ((jagdNah ? 1 : 0) - faenge) * k(jagdNah ? 9 : 5)

        let S = art.flaeche * misch(1, 0.42, angelegt), q = 0.5 * Flug.rho * v * v, G = art.masse * Flug.g
        // Schlagende Fluegel bringen kurzzeitig deutlich mehr Auftrieb: das macht enge Haken moeglich
        let caMax: Float = 1.75 + 0.55 * schlagKraft, nFrei = min(art.maxLast, caMax * q * art.flaeche * misch(1, 0.72, angelegt) / G)
        let maxQuer = klemme(acos(klemme(1 / max(1.02, nFrei * 0.94), 0.2, 1)), 0.38, 1.36)
        let zielQuer = klemme(s.x, -1, 1) * misch(maxQuer, 0.62, angelegt)
        let altQuer = quer; quer += klemme((zielQuer - quer) * k(8.5 * art.wende), -7.5 * art.wende * dt, 7.5 * art.wende * dt); rollen += (klemme((quer - altQuer) / max(dt, 0.001), -4, 4) - rollen) * k(12)
        // Stick gibt den Bahnwinkel vor; ohne Eingabe gleitet der Vogel mit bestem Gleitwinkel
        // Wer schlaegt, will Hoehe halten oder gewinnen: dann hebt sich die Ruhelage leicht ueber die Waagerechte
        trieb += ((schlag ? 1 : 0) - trieb) * k(3)
        let vGleit = max(vMin + 1.6, art.vReise * 0.84), ruhe = misch(-0.085 + klemme((v - vGleit) * 0.022, -0.07, 0.06), sprint ? 0 : 0.045, trieb)
        var ziel: Float = s.y >= 0 ? ruhe - s.y * 0.95 : ruhe - s.y * (0.80 - 0.10 * trieb)
        if angelegt > 0.3, s.stoss, art.stossart == .falten { ziel = min(ziel, art.vStoss > 55 ? -0.85 : -0.55) - max(0, s.y) * 0.5 } else if angelegt > 0.2, s.stoss { ziel = min(ziel, -0.45) - max(0, s.y) * 0.4 }
        let ab = weich(0, 0.5, start)
        ziel -= max(0, vMin + 1.2 - v) * 0.16 * (1 - ab)            // zu langsam: Nase sinkt von selbst
        ziel = misch(ziel, max(ziel, startWinkel - max(0, s.y) * 0.3), ab)
        if selbst && agl < 3.5 && !sprint { ziel = max(ziel, 0.05 + (3.5 - agl) * 0.05) }
        ziel = klemme(ziel, -1.35, 0.9)

        let n = klemme((v * 4.4 * (ziel - gamma) / Flug.g + cos(gamma)) / max(0.2, cos(quer)), -1.2, art.maxLast)
        let ca = klemme(n * G / max(q * S, 0.01), -0.8, caMax)
        let cw = misch(0.036, art.vStoss > 55 ? 0.013 : 0.024, angelegt) + ca * ca / (.pi * 0.90 * art.streckung * misch(1, 0.45, angelegt)) * (ca > 1.2 ? 0.72 : 1) + max(0, ca - 1.5) * 0.18 + faenge * 0.10
        let L = q * S * ca, D = q * S * cw
        last = L / G
        // Schub: am staerksten im langsamen Flug, wie beim echten Schlagflug; im Kurvenkampf und beim Abflug voller Einsatz
        // Verfolgungsflug: hinter fliegender Beute legt der Vogel mit vollem Kraftschlag zu
        let vT = misch(art.vReise * (sprint ? 1.55 : 0.92), art.vJagd * 0.94, sprint ? 0 : hatz)
        let T = schlagKraft * art.masse * art.schub * (sprint ? 9.5 : hatz > 0.3 ? 5 + 6 * hatz : reise ? 4.7 : 3.5 + 3.2 * ab + 3.0 * weich(0.6, 1.2, abs(quer))) * (1 - ruetteln) * (1 - weich(vT, vT * 1.30, v)) * (1 - angelegt)
        v += (-D / art.masse - Flug.g * sin(gamma) * misch(1, 0.45, ab) + T / art.masse) * dt
        gamma += (L * cos(quer) / art.masse - Flug.g * cos(gamma)) / max(v, 3) * dt
        if ab > 0.01 { gamma += (ziel - gamma) * k(5 * ab); v = max(v, vMin * ab) }
        kurs += L * sin(quer) / (art.masse * max(v * cos(gamma), 3)) * dt
        if ruetteln > 0.02 {                                        // Ruettelflug: steht ueber dem Ort, der Stick dreht und senkt nur
            if ruettelt { v += (0.05 - v) * k(6.5 * ruetteln) } else { v = max(v, misch(vMin + 1.2, 0.05, weich(0, 1, ruetteln))) }
            gamma += (-0.02 - gamma) * k(6 * ruetteln); kurs += s.x * 1.9 * ruetteln * dt; quer *= 1 - k(3 * ruetteln)
        }
        v = klemme(v, 0.05, art.vStoss); vMax = angelegt > 0.5 ? max(vMax, v) : max(0, vMax - 30 * dt); gamma = klemme(gamma, -1.45, 1.1)
        leistung = schlagKraft * (selbst ? 0.55 : sprint ? 2.6 : misch(1, 1.5, ruetteln))
        var u = richtung * v * (ruettelt ? 1 - weich(0.55, 0.97, ruetteln) : 1) + welt.wind * windstark * (1 - weich(0.3, 0.97, ruetteln)) * weich(0, 12, agl)
        u.y += welt.aufwind(pos, tag: tag)
        u.y = misch(u.y, klemme(-s.y * 4.5, -4.5, agl > 90 ? 0 : 2.5), ruetteln)      // Ruetteln traegt sich selbst
        steigen += (u.y - steigen) * k(3)
        pos += u * dt; begrenze(); takten(dt, art, schlag)
        // Hauswand: abdrehen und hochziehen
        if welt.innen(pos.x, -pos.z, pos.y) { prall += 1; prallV = v; pos -= u * dt * 1.5; kurs += (s.x >= 0 ? 1 : -1) * 1.3; v = max(art.vMin, v * 0.5); gamma = 0.5; start = 0.9; startWinkel = 0.6 }
        let boden = welt.grund(pos.x, -pos.z, pos.y) + steh + 0.01
        if pos.y < boden {
            pos.y = boden
            if start > 0 { gamma = max(gamma, 0.2) } else if v < vMin + 2.5 { lage = boden > welt.hoehe(pos.x, -pos.z) + steh + 0.5 ? .ansitz : .boden; v = 0; gamma = 0 } else { gamma = 0.12; v *= 0.7 }
        }
    }
    private mutating func begrenze() { pos.x = klemme(pos.x, 120, Welt.breite - 120); pos.z = klemme(pos.z, -(Welt.tiefe - 120), -120); if pos.y > 1500 { pos.y = 1500 } }
    private mutating func takten(_ dt: Float, _ art: Art, _ schlag: Bool) {
        let t: Float = misch(misch(art.taktLangsam, art.takt, weich(art.vMin + 1, art.vMin + 5, v)), art.taktLangsam * 1.14, max(ruetteln, bremse, klatsch > 0 ? 1 : 0))
        if schlagKraft > 0.04 { schlagPhase += dt * t; if schlag && !pausiert { serie += dt * t } }
    }
    /// Zielanflug: Koerper richtet sich auf das Ziel aus, Tempo folgt dem Gefaelle, vor dem Ziel bremst der Vogel
    private mutating func gefuehrt(_ f: Fuehrung, _ dt: Float, _ art: Art, _ welt: Welt) {
        let k = { (r: Float) in 1 - exp(-dt * r) }
        var ziel: V3, beute = false
        switch f { case .beute(let z): ziel = z + V3(-sin(kurs) * steh * 0.95, steh + 0.01, cos(kurs) * steh * 0.95); beute = true; case .landen(let z): ziel = z; case .durch: ziel = pos }
        // Zwischenziele, zum Beispiel durch ein Scheunentor
        let unterwegs = !beute && !weg.isEmpty; if unterwegs { ziel = weg[0]; if laenge(ziel - pos) < 1.5 { weg.removeFirst(); if weg.isEmpty, case .durch = f { fuehrung = nil; start = 0.8; startWinkel = 0.2; v = max(v, art.vMin); return } } } else if case .durch = f { fuehrung = nil; return }
        let d = ziel - pos, L = laenge(d), flach = (d.x * d.x + d.z * d.z).squareRoot()
        // Beim Landen von unten anfliegen und zuletzt hochziehen, wie es Greife wirklich machen
        let tief: Float = beute || unterwegs ? 0 : min(1.6, max(0, flach - 2) * 0.10)
        let e = winkel(atan2(d.x, -d.z) - kurs), g = atan2(d.y - tief, max(flach, 0.05)), nah = weich(3, 0.5, L)
        let altQuer = quer
        // Je naeher das Ziel, desto enger darf der Vogel drehen, sonst wuerde er es umkreisen; bei grossem Winkel bremst er
        let eng = 2.6 * v / max(L, 0.3); kurs += flach < 0.25 ? 0 : klemme(e * k(9 + eng), -(5.5 + eng) * dt, (5.5 + eng) * dt); gamma += klemme((g - gamma) * k(9 + eng), -(6 + eng) * dt, (6 + eng) * dt)
        quer += (klemme(e * 1.6, -1.25, 1.25) * weich(0.2, 2, L) - quer) * k(8); rollen += (klemme((quer - altQuer) / max(dt, 0.001), -4, 4) - rollen) * k(12)
        let steil = weich(-0.10, -0.45, gamma)
        angelegt += ((beute ? steil * weich(2.5, 7, L) : 0) - angelegt) * k(7); faenge += ((!unterwegs && L < (beute ? 9 : 4) ? 1 : 0) - faenge) * k(8)
        bremse += ((beute ? weich(3.5, 1.2, L) * 0.6 : unterwegs ? 0.25 : weich(9, 2.5, L)) - bremse) * k(8)
        ruetteln += (0 - ruetteln) * k(6)
        let schlagen = !beute || gamma > -0.16 || bremse > 0.4
        schlagKraft += ((schlagen ? 1 : 0) - schlagKraft) * k(7); schlagWeite += (misch(0.9, 1.1, bremse) - schlagWeite) * k(5)
        v += (-Flug.g * sin(gamma) * 0.92 - 0.012 * v * v * misch(1.4, 0.5, angelegt) + (schlagen ? 4.5 : 1.2)) * dt
        v = klemme(v, art.vMin * 0.5, beute ? (abs(e) > 0.9 && L < 25 ? 9 : 12 + L * 1.3) : unterwegs ? min(13, 5 + L * 0.7) : min(15, 2.6 + L * 0.85)); if !beute { v = max(v, 2.2) }
        leistung = schlagKraft * 0.4; last = 1
        let strecke = min(v * dt, L); pos += (nah > 0.01 && L > 0.001 ? norm(richtung * (1 - nah) + d / L * nah) : richtung) * strecke
        steigen += (richtung.y * v - steigen) * k(3); begrenze()
        let boden = welt.grund(pos.x, -pos.z, pos.y) + steh - 0.02; if pos.y < boden { pos.y = boden; gamma = max(gamma, 0) }
    }
    /// Abflug: vom Boden mit kraeftigen Schlaegen steil weg, vom Ansitz nach vorn abgleiten
    mutating func abheben(_ art: Art = .bussard) {
        guard lage != .flug else { return }
        vMax = 0; gehV = 0; seitwaerts = 0; huepf = 0; let boden = lage == .boden; lage = .flug; v = art.vMin + (boden ? 0.4 : 0.8); gamma = boden ? 0.45 : 0.05; startWinkel = boden ? 0.46 : 0.14; start = boden ? 2.6 : 1.3
        pos.y += boden ? 0.25 : 0.12; schlagKraft = 1; angelegt = 0; trieb = 1; ruetteln = 0; fuehrung = nil; weg = []; bremse = 0
    }
    mutating func hochziehen() { fuehrung = nil; weg = []; start = 1.5; startWinkel = 0.30; gamma = max(gamma, 0.05); v = klemme(v, 7.5, 13); schlagKraft = 1; trieb = 1 }
}
