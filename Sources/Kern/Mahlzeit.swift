import Foundation
#if canImport(simd)
import simd
#endif

/// Koerperhaltung beim Zupacken mit dem Schnabel: 0 aufrecht ... 1 der Schnabel beruehrt die Beute unter den Fuessen
struct Picken { var beuge: Float = 0, seite: Float = 0, hoch: Float = 0 }

/// Wie weit sich eine Art hinunterbeugen muss, damit der Schnabel die Beute erreicht: Neigung des Rumpfs, Absenken, Hals und Kopf
struct Bueckform { var nick: Float = -0.1, tief: Float = 0, hals: Float = -0.6, kopf: Float = -1.3, fehler: Float = 9 }

extension Spiel {
    /// Eine Mahlzeit aus einzelnen Handgriffen. Der Vogel steht auf der Beute, beugt sich hinunter, packt mit dem Schnabel zu und zieht.
    /// Federn kommen nur heraus, wenn er sie ausreisst; Kleines nimmt er mit dem Schnabel auf und schluckt es im Ganzen
    struct Mahl {
        enum Griff { case schauen, hinunter, packen, ziehen, schleudern, heben, schlucken }
        enum Last { case nichts, federn, bissen, beute }
        let i: Int, id: Int, rupfbar: Bool, ganz: Bool
        /// So oft muss er Federn ausreissen und danach Fleisch abreissen
        let zuege: Int, bissen: Int
        private(set) var gezogen = 0, gefressen = 0, griff = Griff.hinunter, u: Float = 0, lang: Float = 0.75, imSchnabel = Last.nichts, fertig = false
        private var von: Float = 0, nach: Float = 1, bisSchau = 5, kraft: Float = 1, links: Float = 1
        private(set) var picken = Picken()
        /// Anteil gerupft und gefressen, 0...1. Beides aendert sich nur mit einem Zug des Schnabels
        var rupf: Float { rupfbar ? Float(gezogen) / Float(zuege) : 0 }
        var frass: Float { ganz ? (fertig ? 1 : 0) : Float(gefressen) / Float(bissen) }
        /// Beim Schlucken rutscht die Beute in den Rachen, in drei Rucken
        var schluck: Float { guard ganz, griff == .schlucken else { return 0 }; let t = min(1, u / lang) * 3, k = t.rounded(.down); return min(1, (k + weich(0.1, 0.55, t - k)) / 3) }
        init(i: Int, id: Int, kg: Float, rupfbar: Bool, ganz: Bool) { self.i = i; self.id = id; self.rupfbar = rupfbar; self.ganz = ganz; zuege = Int(klemme(5 + kg * 8, 5, 15)); bissen = Int(klemme(3 + kg * 5, 3, 9)) }
        private mutating func neu(_ g: Griff, _ l: Float, _ ziel: Float) { griff = g; u = 0; lang = l; von = picken.beuge; nach = ziel }
        /// Ein Schritt weiter. `gepackt`: gerade hat der Schnabel etwas herausgerissen, `los`: die Federn fliegen
        mutating func schritt(_ dt: Float, _ z: () -> Float) -> (gepackt: Bool, los: Bool, geschluckt: Bool) {
            var e = (gepackt: false, los: false, geschluckt: false); let vorher = u; u += dt; let t = min(1, u / lang); picken.beuge = von + (nach - von) * (griff == .ziehen ? t * t : t * t * (3 - 2 * t)); picken.hoch = 0; picken.seite *= 1 - min(1, dt * 9); let fleisch = !rupfbar || gezogen >= zuege
            switch griff {
            case .packen: picken.beuge = 1 - 0.035 * abs(sin(u * 24)); picken.seite = links * 0.10 * sin(u * 17)
            case .ziehen: if fleisch { picken.beuge += 0.020 * sin(u * 46) * (1 - t); picken.seite = links * 0.22 * t }
            case .schleudern: picken.seite = links * 0.62 * sin(t * .pi); if vorher / lang < 0.45, t >= 0.45 { imSchnabel = .nichts; e.los = true }
            case .schlucken: picken.hoch = ganz ? 0.52 * weich(0, 0.18, t) * weich(1, 0.88, t) + 0.07 * sin(t * 18.85) : 0.34 * sin(t * .pi); if !ganz, vorher / lang < 0.5, t >= 0.5 { imSchnabel = .nichts; gefressen += 1; e.geschluckt = true }
            case .schauen: picken.seite = 0
            default: break
            }
            guard u >= lang else { return e }
            switch griff {
            case .schauen: if !rupfbar || gezogen >= zuege, !ganz, gefressen >= bissen { fertig = true } else { neu(.hinunter, 0.55 + 0.2 * z(), 1) }
            case .hinunter: neu(.packen, ganz ? 0.40 : 0.13 + 0.16 * z(), 1)
            case .packen:
                links = z() < 0.5 ? -1 : 1; kraft = z(); if ganz { imSchnabel = .beute; neu(.heben, 0.75, 0.02) } else if fleisch { neu(.ziehen, 0.30 + 0.25 * kraft, 0.80 - 0.08 * kraft) } else { neu(.ziehen, 0.12 + 0.06 * kraft, 0.78 - 0.08 * kraft) }
            case .ziehen: if fleisch { imSchnabel = .bissen; neu(.heben, 0.26, 0.42) } else { imSchnabel = .federn; e.gepackt = true; neu(.schleudern, 0.26, 0.66) }
            case .schleudern:
                gezogen += 1; bisSchau -= 1
                if gezogen >= zuege { bisSchau = 4; neu(.schauen, 1.5, 0.08) } else if bisSchau <= 0 { bisSchau = 4 + Int(z() * 3); neu(.schauen, 1.1 + 1.1 * z(), 0.06) } else { neu(.hinunter, 0.22 + 0.10 * z(), 1) }
            case .heben: neu(.schlucken, ganz ? 1.7 : 0.55, ganz ? 0 : 0.42)
            case .schlucken:
                if ganz { imSchnabel = .nichts; fertig = true; e.geschluckt = true } else { bisSchau -= 1; if gefressen >= bissen { neu(.schauen, 0.9, 0) } else if bisSchau <= 0 { bisSchau = 3; neu(.schauen, 1.2 + z(), 0.06) } else { neu(.hinunter, 0.32, 1) } }
            }
            return e
        }
    }
}

/// Fressen im Flug: die Beine bringen die Libelle nach vorn zum gesenkten Kopf
struct Luftgriff { var bein = SIMD4<Float>(-0.6, 0.9, -0.5, 0.85), hals: Float = -0.45, kopf: Float = -1.35 }

extension Gefieder {
    /// Beinwinkel, bei denen die Faenge den Schnabel des nach unten gebeugten Kopfs erreichen
    func luftgriff(_ h0: Haltung, schnabel: SIMD3<Float>) -> Luftgriff {
        var g = Luftgriff(), h = h0; h.hals = g.hals; h.kopfQ = simd_quatf(angle: g.kopf, axis: [1, 0, 0]); let s = knochen(h)[2] * SIMD4(schnabel, 1), S = m.schenkel, L = m.lauf
        let y: Float = s.y - m.huefte.y - m.fuss * 0.25, z: Float = s.z - m.huefte.z, D = min((y * y + z * z).squareRoot(), (S + L) * 0.985), phi = atan2(z, -y)
        let a = acos(klemme((S * S + D * D - L * L) / (2 * S * D), -1, 1)), b = acos(klemme((L * L + D * D - S * S) / (2 * L * D), -1, 1)), t1 = phi - a, t2 = phi + b
        g.bein = SIMD4(t1, t2 - t1, klemme(-1.1 - t2, -1.2, 0.6), 0.85); return g
    }
    /// Sucht die Haltung, in der die Schnabelspitze `vor` Meter vor und `hoch` Meter ueber den Fuessen ankommt, ohne dass die Fuesse sich bewegen
    func bueckform(_ h0: Haltung, nick n0: Float, steh: Float, schnabel: SIMD3<Float>, vor: Float, hoch: Float) -> Bueckform {
        var best = Bueckform(); let o = gelenkpunkte(); let sohle = SIMD3<Float>(0, -m.fuss * 0.10, 0); func x(_ a: Float) -> simd_quatf { simd_quatf(angle: a, axis: [1, 0, 0]) }
        func welt(_ nick: Float, _ tief: Float, _ v: SIMD3<Float>) -> SIMD3<Float> { x(nick).act(v) - SIMD3(0, tief, 0) }
        let r0 = knochen(h0), fu = r0[5] * SIMD4(o[5] + sohle, 1), fuss = welt(n0, 0, [fu.x, fu.y, fu.z])
        func pruefe(_ b: Bueckform) -> Float {
            var h = h0; h.kipp = b.nick - n0; h.neigung = b.nick; h.knicks = b.tief; h.hals = b.hals; h.kopfQ = x(b.nick).inverse * x(b.kopf); let r = knochen(h), s = r[2] * SIMD4(schnabel, 1), f = r[5] * SIMD4(o[5] + sohle, 1), p = welt(b.nick, b.tief, [s.x, s.y, s.z]), q = welt(b.nick, b.tief, [f.x, f.y, f.z])
            let dy = p.y - fuss.y - hoch, dz = -(p.z - fuss.z) - vor; return (dy * dy + dz * dz).squareRoot() / steh + 2.5 * simd_length(q - fuss) / steh + 0.13 * abs(b.nick - 0.05) + 0.05 * abs(b.hals) + 0.03 * abs(b.kopf + 1.35)
        }
        for i in 0...8 { for t in 0...4 { for k in 0...5 { for c in 0...3 { var b = Bueckform(nick: 0.45 - 0.14 * Float(i), tief: steh * 0.11 * Float(t), hals: -0.24 * Float(k), kopf: -0.95 - 0.28 * Float(c)); b.fehler = pruefe(b); if b.fehler < best.fehler { best = b } } } } }
        // Nachfeilen
        var w: Float = 0.5; for _ in 0..<5 { for (dn, dt, dh, dk) in [(Float(0.14), Float(0), Float(0), Float(0)), (0, 0.11, 0, 0), (0, 0, 0.24, 0), (0, 0, 0, 0.28)] { for s: Float in [-1, 1] { var b = best; b.nick += dn * s * w; b.tief = max(0, b.tief + dt * steh * s * w); b.hals += dh * s * w; b.kopf += dk * s * w; b.fehler = pruefe(b); if b.fehler < best.fehler { best = b } } }; w *= 0.6 }
        return best
    }
}
