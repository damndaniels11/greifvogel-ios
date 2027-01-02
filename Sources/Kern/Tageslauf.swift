import Foundation

/// Durchgehender Tageslauf: Sonnen- und Mondstand fuer Bornheim (50,77 Grad Nord), Anfang Mai
struct Tageslauf {
    var stunde: Float = 8.5, tage = 0, raffung: Float = 1
    /// Tag im Jahr, 0 = 1. Januar; `laeuft`: wandert mit jedem Spieltag weiter
    var jahrtag: Float = 121, laeuft = true, jahr = 0
    static let dauer: Float = 30 * 60                        // echte Sekunden je Spieltag
    static let breite: Float = 50.77 * .pi / 180, mittag: Float = 13.52
    static let aufgang: Float = 6.1, untergang: Float = 20.95
    mutating func schritt(_ dt: Float) { stunde += dt * 24 / Tageslauf.dauer * raffung; while stunde >= 24 { stunde -= 24; neuerTag() } }
    mutating func neuerTag() { tage += 1; if laeuft { jahrtag += Tageslauf.sprung; if jahrtag >= 365 { jahrtag -= 365; jahr += 1 } } }
    private static func stand(_ h: Float, _ dekl: Float) -> V3 {
        let a = h * 15 * .pi / 180, d = dekl * .pi / 180, b = breite
        return V3(-cos(d) * sin(a), sin(b) * sin(d) + cos(b) * cos(d) * cos(a), -(cos(b) * sin(d) - sin(b) * cos(d) * cos(a)))
    }
    var sonne: V3 { Tageslauf.stand(stunde - mittags, deklination) }
    /// Der Mond laeuft der Sonne je nach Phase hinterher
    var mond: V3 { Tageslauf.stand(stunde - mittags - mondphase * 12 / .pi, 23.44 * sin(2 * .pi * (jahrtag - 80.5) / 365.25 + mondphase)) }
    /// 0 = Nacht, 1 = heller Tag; dazwischen Daemmerung
    var licht: Float { weich(-0.11, 0.16, sonne.y) }
    var thermik: Float { weich(0.30, 0.62, sonne.y) }
    var uhr: String { let m = Int(stunde * 60) % 1440; return String(format: "%02d:%02d", m / 60, m % 60) }
    var name: String { let s = sonne.y; return s > 0.12 ? (stunde < 11 ? "Morgen" : stunde < 16.5 ? "Tag" : "Abend") : s > -0.20 ? (stunde < 13 ? "Morgengrauen" : "Abenddämmerung") : "Nacht" }
}
