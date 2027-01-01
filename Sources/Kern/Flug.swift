import Foundation

/// Artdaten. Masse und Flaeche sind Richtwerte aus der Literatur.
struct Art {
    var name, latein, status: String
    var masse, spannweite, flaeche: Float
    var maxLast: Float = 2.6
    var streckung: Float { spannweite * spannweite / flaeche }
    static let raufuss = Art(name: "Raufußbussard", latein: "Buteo lagopus", status: "Wintergast", masse: 0.95, spannweite: 1.36, flaeche: 0.27)
}

struct Steuer {
    var x: Float = 0, y: Float = 0          // Stick: rechts = Rechtskurve, oben = Nase runter
    var schlag = false, stoss = false, ruettel = false
}

enum Lage { case flug, ansitz, boden }

/// Punktmassen-Flugmodell mit echter Widerstandspolare: Hoehe laesst sich nur gegen Energie oder Aufwind tauschen
struct Flug {
    var pos: V3, v: Float = 11, gamma: Float = 0, kurs: Float = 0, quer: Float = 0
    var lage = Lage.flug
    var schlagPhase: Float = 0, schlagKraft: Float = 0, angelegt: Float = 0, faenge: Float = 0, ruetteln: Float = 0
    var schlagWeite: Float = 1, rollen: Float = 0, serie: Float = 0, trieb: Float = 0, pausiert = false     // Schlagserie: einige Schlaege, dann Gleiten
    var steigen: Float = 0, last: Float = 1, leistung: Float = 0
    static let g: Float = 9.81, rho: Float = 1.2

    init(pos: V3, kurs: Float) { self.pos = pos; self.kurs = kurs }
    /// Kurs 0 = Norden (-z), im Uhrzeigersinn
    var richtung: V3 { V3(sin(kurs) * cos(gamma), sin(gamma), -cos(kurs) * cos(gamma)) }

    mutating func schritt(_ dt: Float, _ s: Steuer, _ art: Art, _ welt: Welt, tag: Float, kraft: Float) {
        guard lage == .flug else { v = 0; leistung = 0; schlagKraft = 0; quer *= 1 - min(1, dt * 4); steigen = 0; return }
        let k = { (r: Float) in 1 - exp(-dt * r) }
        let schlag = s.schlag && kraft > 0.01
        // Reiseflug wie beim echten Bussard: Serien von 4 bis 6 Schlaegen, dazwischen kurzes Gleiten. Beim Steigen und Abheben durchgehend
        let reise = schlag && !s.ruettel && v > 10.2 && gamma < 0.10
        if !schlag { serie = 0; pausiert = false } else if reise {
            if pausiert { serie -= dt; if serie <= 0 { pausiert = false; serie = 0 } }
            else if serie >= 4 + Float(Int(schlagPhase) % 3) { pausiert = true; serie = 0.95 + 0.25 * Float(Int(schlagPhase) % 4) }
        } else { pausiert = false }
        let aktiv = (schlag && !pausiert) || s.ruettel
        schlagKraft += ((aktiv ? 1 : 0) - schlagKraft) * k(aktiv ? 7 : 4.5)
        schlagWeite += ((s.ruettel ? 0.86 : misch(1.08, 0.74, weich(8, 12, v))) - schlagWeite) * k(3)
        angelegt += ((s.stoss ? 1 : 0) - angelegt) * k(4.5)
        ruetteln += ((s.ruettel && kraft > 0.01 ? 1 : 0) - ruetteln) * k(2.2)
        let agl = pos.y - welt.hoehe(pos.x, -pos.z)
        faenge += ((s.stoss && agl < 14 ? 1 : 0) - faenge) * k(7)

        let zielQuer = klemme(s.x, -1, 1) * misch(0.98, 0.5, angelegt)
        let altQuer = quer; quer += (zielQuer - quer) * k(3.4); rollen += (klemme((quer - altQuer) / max(dt, 0.001), -2.5, 2.5) - rollen) * k(9)
        // Knueppel gibt den Bahnwinkel vor; ohne Eingabe gleitet der Vogel mit bestem Gleitwinkel
        // Wer schlaegt, will Hoehe halten oder gewinnen: dann hebt sich die Ruhelage leicht ueber die Waagerechte
        trieb += ((schlag ? 1 : 0) - trieb) * k(2)
        let ruhe = misch(-0.075, 0.065, trieb)
        var ziel: Float = s.y >= 0 ? ruhe - s.y * 0.75 : ruhe - s.y * (0.62 - 0.10 * trieb)
        if angelegt > 0.3 { ziel = min(ziel, -0.55) - max(0, s.y) * 0.45 }
        let vMin: Float = 6.6
        ziel -= max(0, vMin + 1.6 - v) * 0.16                       // zu langsam: Nase sinkt von selbst
        ziel = klemme(ziel, -1.35, 0.8)

        let S = art.flaeche * misch(1, 0.42, angelegt), q = 0.5 * Flug.rho * v * v
        let n = klemme((v * 2.6 * (ziel - gamma) / Flug.g + cos(gamma)) / max(0.35, cos(quer)), -0.6, art.maxLast)
        let G = art.masse * Flug.g
        let ca = klemme(n * G / max(q * S, 0.01), -0.7, 1.55)
        let cw = misch(0.036, 0.020, angelegt) + ca * ca / (.pi * 0.86 * art.streckung * misch(1, 0.45, angelegt)) + max(0, ca - 1.25) * 0.35 + faenge * 0.10
        let L = q * S * ca, D = q * S * cw
        last = L / G
        // Schub: am staerksten im langsamen Flug, wie beim echten Schlagflug
        let T = schlagKraft * (reise ? 1.35 : 1) * (1 - ruetteln) * 3.3 * (1 - weich(13, 22, v)) * (1 - angelegt)
        v += (-D / art.masse - Flug.g * sin(gamma) + T / art.masse) * dt
        gamma += (L * cos(quer) / art.masse - Flug.g * cos(gamma)) / max(v, 3) * dt
        kurs += L * sin(quer) / (art.masse * max(v * cos(gamma), 3)) * dt
        if ruetteln > 0.02 {                                        // Ruettelflug: im Wind stehen, Blick nach unten
            v += (max(1.0, abs(welt.wind.x)) - v) * k(1.6 * ruetteln); gamma += (-0.02 - s.y * 0.5 - gamma) * k(3 * ruetteln)
            kurs += s.x * 1.1 * ruetteln * dt
        }
        v = klemme(v, 1, 46); gamma = klemme(gamma, -1.45, 1.1)
        leistung = schlagKraft * misch(1, 1.7, ruetteln)
        let auf = welt.aufwind(pos, tag: tag)
        var u = richtung * v + welt.wind * misch(1, 0.05, ruetteln) * weich(0, 12, agl); u.y += auf
        u.y = misch(u.y, -s.y * 3.2, ruetteln)                      // Ruetteln traegt sich selbst
        steigen += (u.y - steigen) * k(3)
        pos += u * dt
        pos.x = klemme(pos.x, 120, Welt.breite - 120); pos.z = klemme(pos.z, -(Welt.tiefe - 120), -120)
        let takt: Float = misch(misch(2.9, 2.35, weich(8, 12, v)), 3.3, ruetteln)
        if schlagKraft > 0.04 { schlagPhase += dt * takt; if schlag && !pausiert { serie += dt * takt } }
        let boden = welt.hoehe(pos.x, -pos.z) + 0.19
        if pos.y < boden {
            pos.y = boden
            if v < 9.5 || angelegt > 0.4 || gamma > -0.25 { lage = .boden; v = 0; gamma = 0 } else { gamma = 0.12; v *= 0.7 }
        }
        if pos.y > 1500 { pos.y = 1500 }
    }
    mutating func abheben() { guard lage != .flug else { return }; lage = .flug; v = 7.2; gamma = 0.42; pos.y += 0.35; schlagKraft = 1; angelegt = 0 }
}
