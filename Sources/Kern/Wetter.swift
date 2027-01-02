import Foundation

/// Kalender: Tag im Jahr, daraus Laub, Bluete, Erntestand, Sonnenbahn und Mondphase
extension Tageslauf {
    /// Spieltage zaehlen mehrere Kalendertage, damit man das Jahr erlebt
    static let sprung: Float = 5
    private func bogen(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float { weich(a, b, jahrtag) * weich(d, c, jahrtag) }
    /// Belaubung 0 kahl ... 1 voll: Austrieb im April, Laubfall im November
    var laub: Float { bogen(98, 128, 297, 328) }
    /// Herbstfaerbung 0 ... 1
    var herbst: Float { weich(268, 306, jahrtag) * weich(345, 325, jahrtag) }
    /// Junges, helles Laub
    var maigruen: Float { bogen(95, 110, 130, 160) }
    /// Obstbluete Mitte April bis Anfang Mai, Raps Ende April bis Ende Mai
    var bluete: Float { bogen(98, 110, 124, 136) }
    var raps: Float { bogen(108, 120, 138, 152) }
    /// Gras: -1 braun im Winter, 0 saftig im Fruehjahr, 1 trocken im Hochsommer
    var gras: Float { weich(165, 210, jahrtag) * weich(285, 245, jahrtag) - weich(310, 345, jahrtag) - weich(95, 55, jahrtag) }
    /// Hoehe der Sonnenbahn
    var deklination: Float { 23.44 * sin(2 * .pi * (jahrtag - 80.5) / 365.25) }
    /// Mondphase im Bogenmass: 0 Neumond, pi Vollmond. Neumond war am 7. Januar 2027 um 21:24 Uhr
    var mondphase: Float { let p = (jahrtag - 6.9 + stunde / 24) / 29.5306; return (p - p.rounded(.down)) * 2 * .pi }
    /// Wie viel der Mondscheibe leuchtet
    var mondlicht: Float { (1 - cos(mondphase)) / 2 }
    private var halberTag: Float { let b = Tageslauf.breite, d = deklination * .pi / 180; return acos(klemme(-tan(b) * tan(d), -0.98, 0.98)) * 12 / .pi }
    var aufgang: Float { mittags - halberTag }
    var untergang: Float { mittags + halberTag }
    /// Hoechststand der Sonne nach der Uhr: im Sommer gilt Sommerzeit
    var mittags: Float { (jahrtag > 86 && jahrtag < 303 ? 13.52 : 12.52) - 0.16 * sin(4 * .pi * (jahrtag - 81) / 365) * 0.9 + 0.12 * cos(2 * .pi * (jahrtag - 81) / 365) * 0.5 }
    private static let monate: [(String, Int)] = [("Januar", 31), ("Februar", 28), ("März", 31), ("April", 30), ("Mai", 31), ("Juni", 30), ("Juli", 31), ("August", 31), ("September", 30), ("Oktober", 31), ("November", 30), ("Dezember", 31)]
    /// 0 Januar ... 11 Dezember
    var monat: Int { var t = Int(jahrtag); for (i, m) in Tageslauf.monate.enumerated() { if t < m.1 { return i }; t -= m.1 }; return 11 }
    var datum: String { var t = Int(jahrtag); for m in Tageslauf.monate { if t < m.1 { return "\(t + 1). \(m.0)" }; t -= m.1 }; return "31. Dezember" }
    var jahreszeit: String { ["Winter", "Winter", "Frühling", "Frühling", "Frühling", "Sommer", "Sommer", "Sommer", "Herbst", "Herbst", "Herbst", "Winter"][monat] }
}

/// Wetter: zieht in Stunden weiter und haengt von der Jahreszeit ab
struct Wetter {
    enum Lage: Int { case klar, heiter, wolkig, regen, sturm, schnee }
    private(set) var lage = Lage.heiter
    /// Wolkendecke, Regen, Schneefall, Wind, Talnebel, Naesse am Boden, Schneedecke: je 0 ... 1
    var decke: Float = 0.2, regen: Float = 0, schnee: Float = 0, wind: Float = 0.3, nebel: Float = 0, naesse: Float = 0, schneedecke: Float = 0, grad: Float = 12
    private var bis: Float = 3, nebelnacht: Float = 0, nebeltag = -1, z = Zufall(77)
    private static let haeufig: [[Float]] = [[0.14, 0.18, 0.26, 0.18, 0.08, 0.16], [0.22, 0.34, 0.20, 0.20, 0.04, 0], [0.30, 0.38, 0.15, 0.11, 0.06, 0], [0.16, 0.26, 0.24, 0.22, 0.12, 0]]
    private static let mittel: [Float] = [1.5, 2.5, 6.5, 10.5, 14.5, 17.5, 19.5, 19, 15, 11, 6, 2.5]
    /// Ausgangslage einer Jahreszeit: im Fruehjahr und Herbst Nebel in den Senken, im Winter Schnee
    static func beginn(_ t: Tageslauf, saat: Int) -> Wetter {
        var w = Wetter(); w.z = Zufall(UInt64(77 + saat)); w.nebeltag = t.tage; w.grad = mittel[t.monat]; switch t.monat { case 11, 0, 1: w.schneedecke = 0.85; w.grad = -2; w.nebelnacht = 0.35; case 2, 3, 4: w.nebelnacht = 0.7; case 8, 9, 10: w.nebelnacht = 1; w.naesse = 0.25; default: w.nebelnacht = 0.25 }
        w.nebel = w.nebelwert(t); return w
    }
    private func nebelwert(_ t: Tageslauf) -> Float { let h = t.stunde, a = t.aufgang; return nebelnacht * max(h < 14 ? weich(1.5, 4.5, h) * weich(a + 3.6, a + 1.0, h) : 0, h > 14 ? 0.35 * weich(t.untergang + 0.5, t.untergang + 3, h) : 0) * (1 - 0.8 * wind) }
    private func soll(_ l: Lage) -> (decke: Float, regen: Float, schnee: Float, wind: Float) {
        switch l { case .klar: return (0.0, 0, 0, 0.16); case .heiter: return (0.22, 0, 0, 0.30); case .wolkig: return (0.72, 0, 0, 0.36); case .regen: return (0.95, 0.65, 0, 0.40); case .sturm: return (1, 1, 0, 1); case .schnee: return (0.96, 0, 0.8, 0.24) }
    }
    mutating func setze(_ l: Lage) { lage = l; bis = 4; let s = soll(l); decke = s.decke; regen = s.regen; schnee = s.schnee; wind = s.wind; if regen > 0 { naesse = 0.9 }; if schnee > 0 { schneedecke = max(schneedecke, 0.9) } }
    /// `h`: vergangene Spielstunden
    mutating func schritt(_ h: Float, _ t: Tageslauf) { var r = h; while r > 0 { takt(min(r, 0.2), t); r -= 0.2 } }
    private mutating func takt(_ h: Float, _ t: Tageslauf) {
        let zeit = [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 0][t.monat]
        bis -= h; if bis <= 0 { bis = z.f(2.5, 7); var w = z.f(0, 1); for (i, p) in Wetter.haeufig[zeit].enumerated() { w -= p; if w <= 0 { lage = Lage(rawValue: i)!; break } } }
        if t.tage != nebeltag, t.stunde < 2 { nebeltag = t.tage; nebelnacht = decke < 0.6 && z.f(0, 1) < [0.35, 0.40, 0.15, 0.60][zeit] ? z.f(0.5, 1) : 0 }
        let s = soll(lage), k = 1 - exp(-h * 2.2); decke += (s.decke - decke) * k; regen += (s.regen - regen) * k; schnee += (s.schnee - schnee) * k; wind += (s.wind - wind) * k; nebel += (nebelwert(t) - nebel) * (1 - exp(-h * 5))
        let sonne = max(0, t.sonne.y) * (1 - 0.8 * decke), ziel = Wetter.mittel[t.monat] + 7 * sonne - 2.5 * (1 - decke) * (1 - t.licht); grad += ((schnee > 0.2 ? min(ziel, -1) : ziel) - grad) * (1 - exp(-h * 0.8))
        naesse = klemme(naesse + (regen * 1.2 - (0.10 + 0.55 * sonne) * (regen < 0.05 ? 1 : 0)) * h, 0, 1); schneedecke = klemme(schneedecke + (schnee * 0.30 - max(0, grad - 0.5) * 0.020 - regen * 0.25) * h, 0, 1)
    }
    /// Wie weit Eulen noch hoeren: Regen trommelt, Sturm rauscht
    var gehoer: Float { max(0.2, 1 - 0.65 * regen - 0.35 * wind * wind) }
    var bild: String { nebel > 0.45 ? "cloud.fog.fill" : schnee > 0.25 ? "cloud.snow.fill" : lage == .sturm && wind > 0.7 ? "cloud.bolt.rain.fill" : regen > 0.25 ? "cloud.rain.fill" : decke > 0.55 ? "cloud.fill" : decke > 0.12 ? "cloud.sun.fill" : "" }
}
