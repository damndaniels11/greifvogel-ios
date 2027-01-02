import Foundation

/// Balz nach Art, ueber mehrere Tage: Das Weibchen lebt in seinem eigenen Revier, haelt anfangs weiten Abstand und laesst das Maennchen erst mit wachsendem Vertrauen naeher heran.
/// Der Spieler ist das Maennchen, der Partner das (oft groessere) Weibchen. Es gibt immer nur eine Partnerin
final class Balz {
    enum Modus { case kreist, folgt, fliegtAn(V3, Float?), sitzt(V3), faengt, heim }
    let welt: Welt, art: Art
    private(set) var mitte: V3
    private(set) var vogel: Flug, modus = Modus.kreist, tag = 0, schritt = 0, zahl: Float = 0, gepaart = false
    /// Auf dem Nest: dort sitzt sie und bruetet oder hudert, auch wenn sie sonst schliefe
    var nestplatz: V3? = nil
    /// Hat der Spieler sie schon gehoert oder gesehen? Erst dann steht sie auf der Karte
    private(set) var bekannt = false
    /// Rufe, die in diesem Augenblick zu hoeren sind: 1 Spieler, 2 Partner. Die App spielt sie ab
    var spielerRuft = 0, partnerRuft = 0
    let ablauf: [[Balzschritt]]
    private var w: Float = 0, zeit: Float = 0, rufPause: Float = 0, antwort: Float = -1, naechsterRuf: Float = 6, tauchte: Float = 0, steilTief = false, sitzPause: Float = 0, pause: Float = 0, pauseTag = -1, letzteAntwort: Float = -99
    /// Nur fuer Kontrollbilder: als riefe der Vogel gerade
    func ruf() { erregt = 1 }
    private(set) var erregt: Float = 0, uebergabe: (i: Int, t: Float, von: V3)? = nil
    static let tage = 3, ruhe: Float = 240

    init(welt: Welt, art: Art, mitte m: V3) {
        self.welt = welt; self.art = art; mitte = m; vogel = Flug(pos: m + V3(40, art.nachtaktiv ? 30 : 110, 0), kurs: 2); vogel.steh = art.steh; vogel.v = art.vReise * 0.85; ablauf = Balz.plan(art)
    }
    /// Drei Balztage: erst Rufe und Schaufluege auf Abstand, dann das erste Beutegeschenk, zuletzt Uebergabe und gemeinsamer Ansitz
    private static func plan(_ a: Art) -> [[Balzschritt]] {
        let schau = a.balz.filter { switch $0 { case .ruf, .uebergabe, .sitzen: return false; default: return true } }, rufe = a.balz.compactMap { b -> Int? in if case .ruf(let n) = b { return n }; return nil }.first ?? 3, gabe = a.balz.last ?? .uebergabe(luft: false)
        if a.eule { return [[.ruf(rufe)] + schau.prefix(1), [.ruf(2)] + schau.suffix(1) + [gabe], [.ruf(2), .sitzen, gabe]] }
        return [[.ruf(rufe)] + schau.prefix(1), Array(schau.suffix(max(1, schau.count - 1))) + [gabe], Array(schau.suffix(1)) + [gabe, .sitzen]]
    }
    /// Sucht ein Revier fuer die Partnerin: 600 bis 1100 m entfernt, bewaldet oder mit Gehoelz
    static func revier(_ w: Welt, _ a: Art, _ um: V3) -> V3 {
        var best: (Float, V3) = (-1, um), z = Zufall(UInt64(a.name.utf8.reduce(7) { $0 &* 31 &+ Int($1) } & 0xffff))
        for _ in 0..<60 {
            let an = z.f(0, 6.283), r = z.f(600, 1100), x = um.x + sin(an) * r, n = -um.z + cos(an) * r; if x < 500 || n < 500 || x > Welt.breite - 500 || n > Welt.tiefe - 500 { continue }; var g: Float = 0
            for k in 0..<16 { let q = Float(k) * 0.785, d: Float = k < 8 ? 50 : 130; switch w.boden(x + sin(q) * d, n + cos(q) * d) { case .wald, .gebuesch, .obst: g += k < 8 ? 1 : 0.4; case .wiese, .acker: g += 0.5; case .haus, .siedlung: g -= 1; case .wasser: g += a.beute.first == .fisch ? 0.8 : -0.5; default: break } }
            if g > best.0 { best = (g, V3(x, w.hoehe(x, n), -n)) }
        }
        return best.1
    }
    /// Fuer gespeicherte Spiele: die beiden sind schon ein Paar
    func verpaare() { gepaart = true; bekannt = true; tag = ablauf.count; schritt = 0; pauseTag = -1; modus = .kreist }
    /// Groesse des Weibchens gegenueber dem Modell
    var groesse: Float { art.id == "sperber" || art.id == "habicht" ? 1.20 : art.id == "wanderfalke" || art.id == "merlin" || art.id == "baumfalke" ? 1.13 : 1.06 }
    func da(_ s: Spiel) -> Bool { nestplatz != nil || wach(s) }
    private func wach(_ s: Spiel) -> Bool { art.nachtaktiv ? s.lauf.licht < 0.7 : s.lauf.licht > 0.2 }
    /// Zwischen zwei Balztagen zieht sie sich zurueck
    var ruht: Bool { !gepaart && pauseTag >= 0 }
    var jetzt: Balzschritt? { gepaart || ruht || tag >= ablauf.count || schritt >= ablauf[tag].count ? nil : ablauf[tag][schritt] }
    /// Wie nahe sie den Spieler heranlaesst: 0 fremd, 1 Paar
    var vertrauen: Float { gepaart ? 1 : klemme((Float(tag) + Float(schritt) / Float(max(1, ablauf[min(tag, ablauf.count - 1)].count))) / Float(Balz.tage), 0, 1) }
    /// Abstand, den sie im gemeinsamen Flug haelt
    var abstand: Float { if case .uebergabe? = jetzt { return 9 }; return misch(85, 14, vertrauen) * (art.spannweite < 0.7 ? 0.7 : 1) }

    var stand: String {
        if gepaart { return "" }; let t = "Tag \(tag + 1)/\(Balz.tage): "
        if ruht { return t + "sie ruht" }; guard let j = jetzt else { return "" }
        switch j {
        case .ruf(let n): return t + "Rufen \(Int(zahl))/\(n)"
        case .kreisen(let s): return t + "Mit ihr kreisen \(Int(zahl))/\(Int(s)) s"
        case .wellen(let n): return t + "Wellenflug \(Int(zahl))/\(n)"
        case .klatschen(let n): return t + (art.eule ? "Flügelklatschen " : "Schmetterlingsflug ") + "\(Int(zahl))/\(n)"
        case .steil(let n): return t + "Sturzflug vor ihr \(Int(zahl))/\(n)"
        case .uebergabe(let l): return t + (l ? "Beute in der Luft übergeben" : "Beute überreichen")
        case .sitzen: return t + "Bei ihr landen"
        }
    }
    private func anleitung() -> String {
        guard let j = jetzt else { return "" }
        switch j {
        case .ruf: return "Ruf in der Nähe ihres Reviers und lass ihr Zeit zum Antworten"
        case .kreisen: return "Sie fliegt. Kreise mit ihr, ohne sie zu bedrängen"
        case .wellen: return "Zeig den Wellenflug: abtauchen und steil wieder hoch"
        case .klatschen: return art.eule ? "Klatsch im Flug mit den Flügeln" : "Lass die Flügel über dem Rücken flattern"
        case .steil: return "Steig auf und stürz dich vor ihr steil hinab"
        case .uebergabe(let l): return l ? "Fang Beute und flieg zu ihr – sie nimmt sie in der Luft" : "Fang Beute und lande damit in ihrer Nähe"
        case .sitzen: return "Sie hat sich gesetzt. Lande in ihrer Nähe"
        }
    }
    private func weiter(_ s: Spiel) {
        schritt += 1; zahl = 0; s.ereignis += 1; erregt = 1; sitzPause = 0
        guard schritt >= ablauf[tag].count else { s.melde(anleitung()); return }
        tag += 1; schritt = 0
        if tag >= ablauf.count { gepaart = true; partnerRuft = 1; s.melde("Ihr seid ein Paar. Sucht jetzt: " + art.brutText); return }
        pause = Balz.ruhe; pauseTag = s.lauf.tage; modus = .heim
        s.melde(tag == 1 ? "Sie hat dich bemerkt und zieht sich zurück. \(art.nachtaktiv ? "Nächste Nacht" : "Morgen") geht die Balz weiter" : "Sie nimmt dein Geschenk an und fliegt in ihr Revier. \(art.nachtaktiv ? "Nächste Nacht" : "Morgen") geht es weiter")
    }
    private func plus(_ n: Int, _ s: Spiel) { zahl += 1; if zahl >= Float(n) { weiter(s) } }

    /// Der Spieler ruft
    func rufe(_ s: Spiel) {
        guard rufPause <= 0 else { return }; rufPause = 2.2; spielerRuft = 1; erregt = 1
        guard da(s) else { s.melde(art.nachtaktiv ? "Bei Tag antwortet niemand" : "In der Nacht antwortet niemand"); return }
        if ruht { s.melde("Sie ruht. \(art.nachtaktiv ? "Nächste Nacht" : "Morgen") ist sie wieder zu hören"); return }
        let d = laenge(vogel.pos - s.flug.pos)
        if d > 750 { s.melde(bekannt ? "Zu weit weg – flieg näher an ihr Revier (gelber Punkt)" : "Niemand antwortet. Lausche, aus welcher Richtung sie ruft"); return }
        // Sie antwortet nicht auf jeden Ruf: wer draengelt, hoert nichts
        if zeit - letzteAntwort < 9 { if case .ruf? = jetzt { s.melde("Nicht drängeln – warte einen Moment und ruf dann wieder") }; return }
        antwort = 2.2 + d / 340 + 1.5 * (1 - vertrauen)
    }
    /// Fluegelklatschen oder Flatterflug im Balzflug
    func klatsche(_ s: Spiel) {
        guard s.flug.lage == .flug, s.flug.klatsch <= 0 else { return }; s.flug.klatsch = 0.75; spielerRuft = art.eule ? 3 : spielerRuft
        if case .klatschen(let n)? = jetzt, da(s) { if laenge(vogel.pos - s.flug.pos) < 190 { plus(n, s) } else { s.melde("Sie ist zu weit weg, um es zu sehen") } }
    }
    func wartetAufBeute(_ s: Spiel) -> Bool { if case .uebergabe? = jetzt, da(s), laenge(vogel.pos - s.flug.pos) < 16 { return true }; return false }
    /// Ist der Moment fuer die Beuteuebergabe da?
    func bereit(_ s: Spiel) -> Bool { guard case .uebergabe(let l)? = jetzt, s.traegtBeute, uebergabe == nil, da(s) else { return false }; let d = laenge(vogel.pos - s.flug.pos); return l ? d < 15 && s.flug.lage == .flug : d < 5 && s.flug.lage != .flug }
    func uebergeben(_ s: Spiel) { guard bereit(s), let i = s.getragen else { return }; uebergabe = (i, 0, s.flug.fang); s.getragen = nil; s.natur.tiere[i].tun = .uebergeben; if s.flug.lage == .flug { modus = .faengt } }

    func schritt(_ dt: Float, _ s: Spiel) {
        zeit += dt; w += dt * (art.vReise * 0.85 / radius); rufPause = max(0, rufPause - dt); erregt = max(0, erregt - dt * 0.18); let f = s.flug, d = laenge(vogel.pos - f.pos)
        if ruht { pause -= dt * min(s.lauf.raffung, 20); if pause <= 0 || (s.lauf.tage > pauseTag && da(s)) { pauseTag = -1; modus = .kreist; naechsterRuf = 3; s.melde("Sie ruft wieder aus ihrem Revier") } }
        guard da(s) else { return }; if d < 120 { bekannt = true }
        if antwort > 0 { antwort -= dt; if antwort <= 0 { partnerRuft = 1; erregt = 1; bekannt = true; letzteAntwort = zeit; if case .ruf(let n)? = jetzt { plus(n, s) } } }
        naechsterRuf -= dt; if naechsterRuf < 0, !ruht { naechsterRuf = gepaart ? 70 : 32 + 14 * sin(zeit); if d < 900 { partnerRuft = 1; if d < 750 { bekannt = true } } }
        beuteFlug(dt, s); let nah = abstand * 1.5 + 30
        switch jetzt {
        case .kreisen(let n)?: if f.lage == .flug, d < nah { zahl += dt; if zahl >= n * 1.5 { weiter(s) } } else { zahl = max(0, zahl - dt * 0.3) }
        case .wellen(let n)?: if f.gamma < -0.28 { tauchte += dt } else if f.gamma > 0.16 { if tauchte > 0.45, d < 300 { plus(n, s) }; tauchte = 0 }
        case .steil(let n)?: if f.gamma < -0.55, f.v > art.vReise * 1.45 { steilTief = true } else if steilTief, f.gamma > -0.1 { steilTief = false; if d < 380 { plus(n, s) } else { s.melde("Zeig ihr den Sturzflug näher bei ihr") } }
        case .sitzen?: if f.lage == .ansitz, d < 14 { zahl += dt; if zahl > 6 { weiter(s) } }
        default: break
        }
        bewege(dt, s)
    }
    private var radius: Float { art.nachtaktiv ? 36 : art.masse < 0.3 ? 38 : 62 }
    private func bewege(_ dt: Float, _ s: Spiel) {
        let f = s.flug; var sollSitzen = false
        switch jetzt { case .sitzen?: sollSitzen = true; case .uebergabe(let l)?: sollSitzen = !l && s.traegtBeute; default: sollSitzen = (gepaart && s.horst != nil) || (ruht && laenge(V3(vogel.pos.x - mitte.x, 0, vogel.pos.z - mitte.z)) < 90) }
        // Sitzt der Spieler mit Beute da, kommt sie die letzten Meter zu ihm
        if case .uebergabe(false)? = jetzt, s.traegtBeute, uebergabe == nil, f.lage != .flug, laenge(vogel.pos - f.pos) > 4.5, laenge(vogel.pos - f.pos) < 220 {
            var z: V3? = nil, k: Float? = nil
            if case .fliegtAn(let p, _) = modus, laenge(p - f.pos) < 4.5 { z = nil } else {
                if f.lage == .ansitz, let q = s.sitze(f.pos, 6).filter({ let d = laenge($0.p + V3(0, art.steh, 0) - f.pos); return d > art.spannweite * 0.45 && d < 4.4 }).min(by: { laenge($0.p - f.pos) < laenge($1.p - f.pos) }) { z = q.p + V3(0, art.steh, 0); k = q.kurs }
                else { let q = f.pos + V3(cos(f.kurs), 0, sin(f.kurs)) * (0.6 + art.spannweite * 0.6); z = V3(q.x, f.lage == .boden ? welt.hoehe(q.x, -q.z) + art.steh : f.pos.y, q.z) }
                if let p = z { modus = .fliegtAn(p, k) }
            }
        }
        if let n = nestplatz { sollSitzen = false; switch modus { case .sitzt(let p) where laenge(p - n) < 0.3: break; case .fliegtAn(let p, _) where laenge(p - n) < 0.3: break; default: modus = .fliegtAn(n, nil) } } else if case .sitzt(let p) = modus, let h = s.horst, laenge(p - h) < 0.5 + art.steh { modus = .kreist }
        // Sitzplatz waehlen: ein Ast in der Naehe des Spielers, aber nicht direkt neben ihm; das Paar sitzt am Horst
        if sollSitzen {
            switch modus { case .sitzt, .fliegtAn, .faengt: break; default: sitzPause -= dt; if sitzPause < 0 {
                sitzPause = 2; let um = gepaart ? s.horst! : ruht ? mitte : V3((vogel.pos.x + f.pos.x) / 2, 0, (vogel.pos.z + f.pos.z) / 2), um2 = V3(um.x, welt.hoehe(um.x, -um.z) + 12, um.z), frei: Float = gepaart ? 1.5 : 6
                func wert(_ q: Sitz) -> Float { laenge(q.p - um2) + abs(q.p.y - um2.y) }
                if let p = s.sitze(um2, 120).filter({ $0.p.y > welt.hoehe($0.p.x, -$0.p.z) + 3 && laenge($0.p - f.pos) > frei && $0.ort != .kasten && $0.ort != .scheune }).min(by: { wert($0) < wert($1) }) { modus = .fliegtAn(p.p + V3(0, art.steh, 0), p.kurs) }
            } }
        } else if nestplatz == nil { switch modus { case .sitzt, .fliegtAn: modus = .kreist; default: break } }
        if case .kreist = modus { switch jetzt { case .kreisen?, .wellen?, .klatschen?, .steil?, .uebergabe?: if laenge(vogel.pos - f.pos) < 320, f.lage == .flug { modus = .folgt }; default: break } }
        if case .folgt = modus { if f.lage != .flug || laenge(vogel.pos - f.pos) > 480 { modus = .kreist }; if case .ruf? = jetzt { modus = .kreist }; if jetzt == nil { modus = .kreist } }
        if case .heim = modus, laenge(V3(vogel.pos.x - mitte.x, 0, vogel.pos.z - mitte.z)) < 80 { modus = .kreist }
        func steuere(_ ziel: V3, _ v: Float, _ weichheit: Float) {
            let d = ziel - vogel.pos, L = laenge(d), soll = atan2(d.x, -d.z), e = winkel(soll - vogel.kurs), alt = vogel.kurs
            vogel.kurs += klemme(e * 2.2, -2.2, 2.2) * art.wende * dt * weichheit; vogel.quer += (klemme(winkel(vogel.kurs - alt) / max(dt, 0.001) * vogel.v / 9.81, -1.1, 1.1) - vogel.quer) * (1 - exp(-dt * 5)); vogel.v += (v - vogel.v) * (1 - exp(-dt * 1.5))
            let st = klemme(d.y * 0.7, -vogel.v * 0.6, vogel.v * 0.34); vogel.gamma += (atan2(st, max(3, vogel.v)) - vogel.gamma) * (1 - exp(-dt * 3)); vogel.pos += V3(sin(vogel.kurs) * vogel.v * cos(vogel.gamma), st, -cos(vogel.kurs) * vogel.v * cos(vogel.gamma)) * dt
            let arbeit: Float = st > 0.4 || L > 60 || v > art.vReise ? 1 : sin(zeit * 0.55) > 0.35 ? 1 : 0; vogel.schlagKraft += (arbeit - vogel.schlagKraft) * (1 - exp(-dt * 5)); vogel.pos.y = max(vogel.pos.y, welt.hoehe(vogel.pos.x, -vogel.pos.z) + 2)
        }
        vogel.schlagWeite = 0.8; if vogel.schlagKraft > 0.04 { vogel.schlagPhase += dt * art.takt }; vogel.ruetteln = 0; vogel.angelegt *= 1 - min(1, dt * 4); vogel.faenge *= 1 - min(1, dt * 4); vogel.bremse *= 1 - min(1, dt * 4)
        switch modus {
        case .kreist, .heim:
            vogel.lage = .flug; let b = gepaart ? (s.horst ?? mitte) : mitte, R = radius, g = welt.hoehe(b.x, -b.z), hoch: Float = art.nachtaktiv ? 26 : art.stossart == .kippen ? 38 : 75 + 14 * sin(zeit * 0.07), v = V3(b.x + cos(w + 0.5) * R, g + hoch, b.z + sin(w + 0.5) * R)
            // Wer ihr zu dicht kommt, dem weicht sie aus
            let hin = vogel.pos - f.pos, L = laenge(hin), A = abstand; if !gepaart, L < A { steuere(vogel.pos + norm(V3(hin.x, max(hin.y, 0) + 4, hin.z)) * 60, max(art.vReise * 1.1, f.v * misch(1.25, 1, weich(A * 0.4, A, L))), 1.6) } else { steuere(v, art.vReise * 0.85, 1) }
        case .folgt:
            // Sie fliegt schraeg voraus und haelt ihren Abstand; zur Uebergabe kommt sie heran
            vogel.lage = .flug; let seit = V3(cos(f.kurs), 0, sin(f.kurs)), A = abstand, sg: Float = sin(zeit * 0.13) > 0 ? 1 : -1; var z = f.pos + f.richtung * (A * 0.86) + seit * (A * 0.42 * sg + 2 * sin(zeit * 0.5)) + V3(0, A * 0.10 + 0.7, 0), eng = false
            if case .uebergabe? = jetzt, s.traegtBeute { z = f.pos + f.richtung * 4 + seit * 1.5 - V3(0, 4, 0); eng = true } else if case .wellen? = jetzt { z.y = max(z.y, f.pos.y + 8) }
            z.y = max(z.y, welt.hoehe(z.x, -z.z) + 6); let L = laenge(z - vogel.pos); steuere(z + f.richtung * min(20, f.v * 0.9), klemme(f.v + (L > 6 ? min(7, L * 0.25) : -0.6), art.vMin, art.vReise * 2), 1.5); if eng, L < 12 { vogel.pos += (z - vogel.pos) * (1 - exp(-dt * 0.9)); vogel.quer += (f.quer * 0.8 - vogel.quer) * (1 - exp(-dt * 2)) }
        case .fliegtAn(let p, let k):
            let L = laenge(p - vogel.pos); vogel.lage = .flug; if L < 7 { vogel.bremse = min(1, vogel.bremse + dt * 9); vogel.faenge = min(1, vogel.faenge + dt * 9); vogel.v = max(2.4, L * 1.1); let d = norm(p - vogel.pos); vogel.pos += d * min(L, vogel.v * dt); vogel.schlagKraft = 1; vogel.gamma = 0.1; vogel.quer *= 1 - min(1, dt * 5); if L < 0.15 { vogel.pos = p; modus = .sitzt(p); if let k = k { sitzBlick = abs(winkel(k - vogel.kurs)) < 1.6 ? k : k + .pi } else { sitzBlick = nil } } } else { steuere(p + V3(0, L > 25 ? 1 : 0, 0), min(art.vReise, 3 + L * 0.5), 1.8) }
        case .sitzt(let p): vogel.lage = .ansitz; vogel.pos = p; vogel.v = 0; vogel.schlagKraft = 0; vogel.quer = 0; vogel.gamma = 0; let d = f.pos - p; vogel.kurs += winkel((sitzBlick ?? atan2(d.x, -d.z)) - vogel.kurs) * (1 - exp(-dt * 1.2))
        case .faengt: break
        }
    }
    private var sitzBlick: Float? = nil
    /// Die Beute faellt, das Weibchen dreht sich darunter auf den Ruecken und greift sie
    private func beuteFlug(_ dt: Float, _ s: Spiel) {
        guard var u = uebergabe else { return }; u.t += dt; let i = u.i
        if s.flug.lage == .flug || u.t > 0, case .faengt = modus {
            let fall = u.von + V3(0, -2.6 * u.t * u.t, 0) + s.flug.richtung * (s.flug.v * 0.65 * u.t), k = weich(0.1, 1.0, u.t); s.natur.tiere[i].x = fall.x; s.natur.tiere[i].n = -fall.z; s.natur.tiere[i].y = fall.y
            vogel.pos += (fall + V3(0, -art.steh, 0) - vogel.pos) * (1 - exp(-dt * 7 * k)); vogel.kurs = s.flug.kurs; vogel.quer = .pi * weich(0.15, 0.7, u.t) * weich(1.45, 1.05, u.t); vogel.faenge = 1; vogel.gamma = 0.15; uebergabe = u
            if u.t > 1.5 { fertig(i, s) }
        } else {
            // Am Boden oder auf dem Ast: sie kommt die letzten Schritte heran und nimmt die Beute
            let k = klemme(u.t / 1.2, 0, 1), p = u.von + (vogel.fang - u.von) * k + V3(0, 0.25 * sin(k * .pi), 0); s.natur.tiere[i].x = p.x; s.natur.tiere[i].n = -p.z; s.natur.tiere[i].y = p.y; uebergabe = u; if u.t > 1.6 { fertig(i, s) }
        }
    }
    private func fertig(_ i: Int, _ s: Spiel) { uebergabe = nil; if case .faengt = modus { modus = .folgt }; s.natur.neu(i, s.flug.pos); partnerRuft = 1; weiter(s) }
}
