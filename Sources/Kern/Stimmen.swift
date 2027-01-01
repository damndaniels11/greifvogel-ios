import Foundation

/// Rufe als Tonfolgen: Grundton mit Anfangs-, Mittel- und Endhoehe, Obertoene, Rauhigkeit, Triller. Hoehen und Takte nach den Beschreibungen der Feldfuehrer
struct Note {
    var t: Float, d: Float, f0: Float, f1: Float, f2: Float
    var a: Float = 1, o2: Float = 0.15, o3: Float = 0.05, rau: Float = 0, trill: Float = 0, tiefe: Float = 0
}
enum Stimme {
    private static func reihe(_ n: Int, _ takt: Float, _ d: Float, _ f0: Float, _ f1: Float, _ f2: Float, schwelle: Float = 0, steigt: Float = 0, o2: Float = 0.4, o3: Float = 0.2, rau: Float = 0.15, a: Float = 0.8) -> [Note] {
        (0..<n).map { i in let k = 1 + steigt * Float(i) / Float(n); return Note(t: Float(i) / takt, d: d, f0: f0 * k, f1: f1 * k, f2: f2 * k, a: a * (schwelle > 0 ? min(1, (Float(i) + 1) / (Float(n) * schwelle)) : 1), o2: o2, o3: o3, rau: rau) }
    }
    /// Balzruf des Maennchens, bei `weib` die Antwort des Weibchens
    static func ruf(_ id: String, weib: Bool) -> [Note] {
        switch id {
        case "uhu": return weib ? [Note(t: 0, d: 0.34, f0: 330, f1: 365, f2: 350, o2: 0.28, o3: 0.10, rau: 0.06), Note(t: 0.38, d: 0.40, f0: 330, f1: 310, f2: 290, a: 0.7, o2: 0.28, o3: 0.1, rau: 0.06)] : [Note(t: 0, d: 0.40, f0: 255, f1: 300, f2: 282), Note(t: 0.44, d: 0.30, f0: 250, f1: 240, f2: 228, a: 0.5)]
        case "waldkauz": return weib ? [Note(t: 0, d: 0.12, f0: 950, f1: 1200, f2: 1300, a: 0.7, o2: 0.5, o3: 0.3, rau: 0.2), Note(t: 0.17, d: 0.26, f0: 1300, f1: 2250, f2: 1500, a: 1, o2: 0.5, o3: 0.3, rau: 0.25)]
            : [Note(t: 0, d: 0.85, f0: 760, f1: 830, f2: 740), Note(t: 2.5, d: 0.16, f0: 780, f1: 790, f2: 770, a: 0.6), Note(t: 2.95, d: 1.35, f0: 770, f1: 850, f2: 720, trill: 13, tiefe: 0.85)]
        case "waldohreule": return weib ? [Note(t: 0, d: 0.45, f0: 620, f1: 700, f2: 600, o2: 0.5, o3: 0.35, rau: 0.15)] : [Note(t: 0, d: 0.36, f0: 385, f1: 405, f2: 390), Note(t: 2.5, d: 0.36, f0: 385, f1: 405, f2: 390), Note(t: 5.0, d: 0.36, f0: 385, f1: 405, f2: 390)]
        case "schleiereule": return [Note(t: 0, d: weib ? 1.1 : 1.9, f0: 2300, f1: 2700, f2: 2500, a: 0.9, o2: 0.3, o3: 0.2, rau: 1, trill: 38, tiefe: 0.35)]
        case "steinkauz": return weib ? [Note(t: 0, d: 0.26, f0: 1250, f1: 1850, f2: 950, o2: 0.3, o3: 0.1, rau: 0.06)] : [Note(t: 0, d: 0.60, f0: 860, f1: 930, f2: 1320, o2: 0.2)]
        case "sumpfohreule": return weib ? [Note(t: 0, d: 0.30, f0: 1300, f1: 1700, f2: 1400, o2: 0.5, o3: 0.4, rau: 0.5)] : reihe(12, 4.6, 0.13, 290, 320, 300, schwelle: 0.4, o2: 0.15, o3: 0.05, rau: 0)
        case "raufusskauz": return weib ? [Note(t: 0, d: 0.16, f0: 1500, f1: 1900, f2: 1300, o2: 0.4, o3: 0.2, rau: 0.2)] : reihe(7, 6.8, 0.10, 690, 745, 735, schwelle: 0.6, steigt: 0.14, o2: 0.12, o3: 0.03, rau: 0)
        case "sperlingskauz": return weib ? [Note(t: 0, d: 0.5, f0: 5200, f1: 6100, f2: 5600, a: 0.5, o2: 0.1, rau: 0.1)] : [Note(t: 0, d: 0.24, f0: 1380, f1: 1440, f2: 1400, o2: 0.05), Note(t: 1.9, d: 0.24, f0: 1380, f1: 1440, f2: 1400, o2: 0.05), Note(t: 3.8, d: 0.24, f0: 1380, f1: 1440, f2: 1400, o2: 0.05)]
        case "habichtskauz": let k: Float = weib ? 1.18 : 1, r: Float = weib ? 0.14 : 0; return [Note(t: 0, d: 0.16, f0: 300 * k, f1: 340 * k, f2: 330 * k, rau: r), Note(t: 0.20, d: 0.30, f0: 340 * k, f1: 350 * k, f2: 315 * k, rau: r), Note(t: 2.0, d: 0.15, f0: 320 * k, f1: 335 * k, f2: 330 * k, rau: r), Note(t: 2.25, d: 0.24, f0: 340 * k, f1: 350 * k, f2: 320 * k, rau: r), Note(t: 2.55, d: 0.13, f0: 330 * k, f1: 335 * k, f2: 330 * k, a: 0.7, rau: r), Note(t: 2.75, d: 0.30, f0: 340 * k, f1: 345 * k, f2: 300 * k, rau: r)]
        case "maeusebussard": let k: Float = weib ? 0.90 : 1; return [Note(t: 0, d: 0.85, f0: 2250 * k, f1: 2950 * k, f2: 1750 * k, a: 0.8, o2: 0.35, o3: 0.12, rau: 0.10)]
        case "raufussbussard": let k: Float = weib ? 0.92 : 1; return [Note(t: 0, d: 1.25, f0: 1950 * k, f1: 2600 * k, f2: 1450 * k, a: 0.8, o2: 0.35, o3: 0.12, rau: 0.10)]
        case "wespenbussard": let k: Float = weib ? 0.90 : 1; return [Note(t: 0, d: 0.32, f0: 2500 * k, f1: 3350 * k, f2: 3100 * k, a: 0.7, o2: 0.2), Note(t: 0.34, d: 0.55, f0: 2950 * k, f1: 3300 * k, f2: 2350 * k, a: 0.7, o2: 0.2)]
        case "rotmilan": let k: Float = weib ? 0.94 : 1; return [Note(t: 0, d: 0.70, f0: 1900 * k, f1: 2550 * k, f2: 1950 * k, a: 0.7, o2: 0.25)] + (0..<5).map { Note(t: 0.78 + Float($0) * 0.19, d: 0.17, f0: 2050 * k, f1: 2500 * k, f2: 1950 * k, a: 0.6, o2: 0.25) }
        case "schwarzmilan": let k: Float = weib ? 0.94 : 1; return [Note(t: 0, d: 0.35, f0: 2300 * k, f1: 2850 * k, f2: 2700 * k, a: 0.7, o2: 0.2), Note(t: 0.35, d: 0.95, f0: 2700 * k, f1: 2650 * k, f2: 2300 * k, a: 0.7, o2: 0.2, trill: 15, tiefe: 0.8)]
        case "habicht": return weib ? [Note(t: 0, d: 0.75, f0: 1700, f1: 2300, f2: 1500, a: 0.8, o2: 0.5, o3: 0.3, rau: 0.2), Note(t: 1.1, d: 0.75, f0: 1700, f1: 2300, f2: 1500, a: 0.8, o2: 0.5, o3: 0.3, rau: 0.2)] : reihe(10, 5.2, 0.12, 1600, 2250, 1500, schwelle: 0.3, o2: 0.55, o3: 0.4, rau: 0.3)
        case "sperber": return reihe(weib ? 8 : 12, weib ? 6 : 7.5, 0.085, weib ? 2700 : 3000, weib ? 3200 : 3600, weib ? 2600 : 2900, o2: 0.35, o3: 0.15, rau: 0.12)
        case "wanderfalke": return reihe(7, weib ? 3.0 : 3.6, 0.21, weib ? 1250 : 1500, weib ? 1650 : 1950, weib ? 1100 : 1300, o2: 0.7, o3: 0.55, rau: 0.45)
        case "baumfalke": return reihe(9, 5.6, 0.13, 2750, 3350, 2450, o2: 0.35, o3: 0.15, rau: 0.10)
        case "turmfalke": return reihe(8, weib ? 4.5 : 6.0, 0.11, weib ? 2600 : 2900, weib ? 3100 : 3450, weib ? 2450 : 2700, o2: 0.4, o3: 0.2, rau: 0.15)
        case "merlin": return reihe(11, weib ? 6 : 8.5, 0.075, weib ? 2900 : 3300, weib ? 3400 : 3900, weib ? 2800 : 3100, o2: 0.35, o3: 0.15, rau: 0.15)
        case "rohrweihe": return [Note(t: 0, d: 0.45, f0: 2200, f1: 2900, f2: 1800, a: 0.7, o2: 0.45, o3: 0.25, rau: 0.12), Note(t: 0.7, d: 0.45, f0: 2200, f1: 2900, f2: 1800, a: 0.7, o2: 0.45, o3: 0.25, rau: 0.12)]
        case "kornweihe": return weib ? [Note(t: 0, d: 0.5, f0: 2700, f1: 3300, f2: 2400, a: 0.7, o2: 0.3)] : reihe(12, 9, 0.07, 1700, 2100, 1600, o2: 0.6, o3: 0.4, rau: 0.35)
        case "wiesenweihe": return reihe(7, 6, 0.08, 2300, 2900, 2100, o2: 0.45, o3: 0.25, rau: 0.2)
        case "seeadler": return reihe(11, weib ? 2.9 : 3.6, 0.15, weib ? 850 : 1100, weib ? 1150 : 1500, weib ? 780 : 1000, schwelle: 0.3, steigt: 0.18, o2: 0.5, o3: 0.35, rau: 0.25)
        case "steinadler": return reihe(3, 1.7, 0.30, weib ? 1150 : 1300, weib ? 1650 : 1900, 1000, o2: 0.4, o3: 0.2, rau: 0.12)
        case "schreiadler": return reihe(5, 2.8, 0.20, 1650, 2250, 1450, o2: 0.35, o3: 0.15, rau: 0.12)
        case "fischadler": return reihe(9, 4.2, 0.13, 1900, 2500, 2000, steigt: 0.16, o2: 0.15, o3: 0.05, rau: 0.02)
        case "kraehe": return reihe(3, 2.4, 0.28, 560, 600, 480, o2: 0.9, o3: 0.9, rau: 0.9)
        case "taube": return [0, 0.42, 1.05, 1.35, 1.75].enumerated().map { i, t in Note(t: t, d: i == 1 ? 0.52 : 0.24, f0: 440, f1: 490, f2: 445, a: 0.6, o2: 0.2, rau: 0.04) }
        case "lerche": return (0..<26).map { i in let f = 2600 + 1900 * abs(sin(Float(i) * 1.7)); return Note(t: Float(i) * 0.085, d: 0.07, f0: f, f1: f * 1.25, f2: f * 0.9, a: 0.35, o2: 0.05, o3: 0) }
        case "sperling": return reihe(4, 2.2, 0.10, 3200, 4600, 2900, o2: 0.3, rau: 0.2, a: 0.4)
        case "klatsch": return [Note(t: 0, d: 0.05, f0: 210, f1: 160, f2: 90, a: 1.2, o2: 0.5, o3: 0.4, rau: 1)]
        default: return []
        }
    }
}
