import Foundation

/// Balz nach Art: Rufduett, Schaufluege und Beuteuebergabe. Der Spieler ist das Maennchen, der Partner das (oft groessere) Weibchen
final class Balz {
    enum Modus { case kreist, folgt, fliegtAn(V3), sitzt(V3), faengt }
    let welt: Welt, art: Art, mitte: V3
    private(set) var vogel: Flug, modus = Modus.kreist, schritt = 0, zahl: Float = 0, gepaart = false
    /// Rufe, die in diesem Augenblick zu hoeren sind: 1 Spieler, 2 Partner. Die App spielt sie ab
    var spielerRuft = 0, partnerRuft = 0
    private var w: Float = 0, zeit: Float = 0, rufPause: Float = 0, antwort: Float = -1, naechsterRuf: Float = 9, tauchte: Float = 0, steilTief = false, sitzPause: Float = 0
    private(set) var erregt: Float = 0, uebergabe: (i: Int, t: Float, von: V3)? = nil
    init(welt: Welt, art: Art, mitte: V3) { self.welt = welt; self.art = art; self.mitte = mitte; vogel = Flug(pos: mitte + V3(40, art.nachtaktiv ? 30 : 110, 0), kurs: 2); vogel.steh = art.steh; vogel.v = art.vReise * 0.85 }
    /// Groesse des Weibchens gegenueber dem Modell
    var groesse: Float { art.id == "sperber" || art.id == "habicht" ? 1.20 : art.id == "wanderfalke" || art.id == "merlin" || art.id == "baumfalke" ? 1.13 : 1.06 }
    func da(_ s: Spiel) -> Bool { art.nachtaktiv ? s.lauf.licht < 0.7 : s.lauf.licht > 0.2 }
    var jetzt: Balzschritt? { gepaart || schritt >= art.balz.count ? nil : art.balz[schritt] }

    var stand: String {
        guard let j = jetzt else { return "" }
        switch j {
        case .ruf(let n): return "Rufen \(Int(zahl))/\(n)"
        case .kreisen(let s): return "Mit ihr kreisen \(Int(zahl))/\(Int(s)) s"
        case .wellen(let n): return "Wellenflug \(Int(zahl))/\(n)"
        case .klatschen(let n): return (art.eule ? "Flügelklatschen " : "Schmetterlingsflug ") + "\(Int(zahl))/\(n)"
        case .steil(let n): return "Sturzflug vor ihr \(Int(zahl))/\(n)"
        case .uebergabe(let l): return l ? "Beute in der Luft übergeben" : "Beute überreichen"
        case .sitzen: return "Neben ihr landen"
        }
    }
    private func anleitung() -> String {
        guard let j = jetzt else { return "" }
        switch j {
        case .ruf: return "Ruf, bis sie antwortet und näher kommt"
        case .kreisen: return "Kreise eng mit ihr zusammen"
        case .wellen: return "Zeig den Wellenflug: abtauchen und steil wieder hoch"
        case .klatschen: return art.eule ? "Klatsch im Flug mit den Flügeln" : "Lass die Flügel über dem Rücken flattern"
        case .steil: return "Steig auf und stürz dich vor ihr steil hinab"
        case .uebergabe(let l): return l ? "Fang Beute und flieg über sie – sie fängt sie in der Luft" : "Fang Beute und lande damit bei ihr"
        case .sitzen: return "Sie hat sich gesetzt. Lande neben ihr"
        }
    }
    private func weiter(_ s: Spiel) {
        schritt += 1; zahl = 0; s.ereignis += 1; erregt = 1
        if schritt >= art.balz.count { gepaart = true; partnerRuft = 1; s.melde("Ihr seid ein Paar. Sucht jetzt: " + art.brutText) } else { s.melde(anleitung()); if case .sitzen? = jetzt { sitzPause = 0 } }
    }
    private func plus(_ n: Int, _ s: Spiel) { zahl += 1; if zahl >= Float(n) { weiter(s) } }

    /// Der Spieler ruft
    func rufe(_ s: Spiel) {
        guard rufPause <= 0 else { return }; rufPause = 2.2; spielerRuft = 1; erregt = 1
        guard da(s), !gepaart || true else { s.melde(art.nachtaktiv ? "Bei Tag antwortet niemand" : "In der Nacht antwortet niemand"); return }
        let d = laenge(vogel.pos - s.flug.pos); if d < 650 { antwort = 1.3 + d / 340 } else { s.melde("Niemand antwortet – flieg näher an ihr Revier (gelber Punkt)") }
    }
    /// Fluegelklatschen oder Flatterflug im Balzflug
    func klatsche(_ s: Spiel) {
        guard s.flug.lage == .flug, s.flug.klatsch <= 0 else { return }; s.flug.klatsch = 0.75; spielerRuft = art.eule ? 3 : spielerRuft
        if case .klatschen(let n)? = jetzt, da(s) { if laenge(vogel.pos - s.flug.pos) < 130 { plus(n, s) } else { s.melde("Sie ist zu weit weg, um es zu sehen") } }
    }
    func wartetAufBeute(_ s: Spiel) -> Bool { if case .uebergabe? = jetzt, da(s), laenge(vogel.pos - s.flug.pos) < 9 { return true }; return false }
    /// Ist der Moment fuer die Beuteuebergabe da?
    func bereit(_ s: Spiel) -> Bool { guard case .uebergabe(let l)? = jetzt, s.getragen != nil, uebergabe == nil, da(s) else { return false }; let d = laenge(vogel.pos - s.flug.pos); return l ? d < 14 && s.flug.lage == .flug : d < 8 && s.flug.lage != .flug }
    func uebergeben(_ s: Spiel) { guard bereit(s), let i = s.getragen else { return }; uebergabe = (i, 0, s.flug.fang); s.getragen = nil; s.natur.tiere[i].tun = .uebergeben; if s.flug.lage == .flug { modus = .faengt } }

    func schritt(_ dt: Float, _ s: Spiel) {
        zeit += dt; w += dt * (art.vReise * 0.85 / radius(s)); rufPause = max(0, rufPause - dt); erregt = max(0, erregt - dt * 0.18); let f = s.flug
        guard da(s) else { return }
        if antwort > 0 { antwort -= dt; if antwort <= 0 { partnerRuft = 1; erregt = 1; if case .ruf(let n)? = jetzt { plus(n, s) } } }
        naechsterRuf -= dt; if naechsterRuf < 0 { naechsterRuf = gepaart ? 40 : 17 + 9 * sin(zeit); partnerRuft = 1 }
        beuteFlug(dt, s); let d = laenge(vogel.pos - f.pos)
        switch jetzt {
        case .kreisen(let n)?: if f.lage == .flug, d < 55 { zahl += dt; if zahl >= n { weiter(s) } } else { zahl = max(0, zahl - dt * 0.4) }
        case .wellen(let n)?: if f.gamma < -0.28 { tauchte += dt } else if f.gamma > 0.16 { if tauchte > 0.45, d < 260 { plus(n, s) }; tauchte = 0 }
        case .steil(let n)?: if f.gamma < -0.55, f.v > art.vReise * 1.45 { steilTief = true } else if steilTief, f.gamma > -0.1 { steilTief = false; if d < 320 { plus(n, s) } else { s.melde("Zeig ihr den Sturzflug näher bei ihr") } }
        case .sitzen?: if f.lage == .ansitz, d < 9 { zahl += dt; if zahl > 2.5 { weiter(s) } }
        default: break
        }
        bewege(dt, s)
    }
    private func radius(_ s: Spiel) -> Float { art.nachtaktiv ? 36 : art.masse > 3 ? 90 : art.masse < 0.3 ? 38 : 62 }
    private func bewege(_ dt: Float, _ s: Spiel) {
        let f = s.flug; var sollSitzen = false
        switch jetzt { case .sitzen?: sollSitzen = true; case .uebergabe(let l)?: sollSitzen = !l; default: sollSitzen = gepaart && s.horst != nil && art.eule }
        // Sitzplatz waehlen: gut anzufliegender Wipfel in der Naehe des Spielers
        if sollSitzen { switch modus { case .sitzt, .fliegtAn, .faengt: break; default: sitzPause -= dt; if sitzPause < 0 { sitzPause = 2; let um = s.horst ?? V3((mitte.x + f.pos.x) / 2, 0, (mitte.z + f.pos.z) / 2), um2 = V3(um.x, welt.hoehe(um.x, -um.z) + 15, um.z); if let p = s.sitze(um2, 120).filter({ $0.y > welt.hoehe($0.x, -$0.z) + 4 }).min(by: { laenge($0 - f.pos) + abs($0.y - um2.y) < laenge($1 - f.pos) + abs($1.y - um2.y) }) { modus = .fliegtAn(p + V3(0, art.steh, 0)) } } } }
        else { switch modus { case .sitzt, .fliegtAn: modus = .kreist; default: break } }
        if case .kreist = modus { switch jetzt { case .kreisen?, .wellen?, .klatschen?, .steil?, .uebergabe?: if laenge(vogel.pos - f.pos) < 260, f.lage == .flug { modus = .folgt }; default: if gepaart, s.horst == nil { modus = .folgt } } }
        if case .folgt = modus { if f.lage != .flug || laenge(vogel.pos - f.pos) > 420 { modus = .kreist }; if case .ruf? = jetzt { modus = .kreist } }
        func steuere(_ ziel: V3, _ v: Float, _ weichheit: Float) {
            let d = ziel - vogel.pos, L = laenge(d), soll = atan2(d.x, -d.z), e = winkel(soll - vogel.kurs), alt = vogel.kurs
            vogel.kurs += klemme(e * 2.2, -2.2, 2.2) * art.wende * dt * weichheit; vogel.quer += (klemme(winkel(vogel.kurs - alt) / max(dt, 0.001) * vogel.v / 9.81, -1.1, 1.1) - vogel.quer) * (1 - exp(-dt * 5)); vogel.v += (v - vogel.v) * (1 - exp(-dt * 1.5))
            let st = klemme(d.y * 0.7, -vogel.v * 0.6, vogel.v * 0.34); vogel.gamma += (atan2(st, max(3, vogel.v)) - vogel.gamma) * (1 - exp(-dt * 3)); vogel.pos += V3(sin(vogel.kurs) * vogel.v * cos(vogel.gamma), st, -cos(vogel.kurs) * vogel.v * cos(vogel.gamma)) * dt
            let arbeit: Float = st > 0.4 || L > 60 || v > art.vReise ? 1 : sin(zeit * 0.55) > 0.35 ? 1 : 0; vogel.schlagKraft += (arbeit - vogel.schlagKraft) * (1 - exp(-dt * 5)); vogel.pos.y = max(vogel.pos.y, welt.hoehe(vogel.pos.x, -vogel.pos.z) + 2)
        }
        vogel.schlagWeite = 0.8; if vogel.schlagKraft > 0.04 { vogel.schlagPhase += dt * art.takt }; vogel.ruetteln = 0; vogel.angelegt *= 1 - min(1, dt * 4); vogel.faenge *= 1 - min(1, dt * 4); vogel.bremse *= 1 - min(1, dt * 4)
        switch modus {
        case .kreist:
            vogel.lage = .flug; let b = gepaart ? (s.horst ?? mitte) : mitte, R = radius(s), g = welt.hoehe(b.x, -b.z), hoch: Float = art.nachtaktiv ? 26 : art.stossart == .kippen ? 38 : 75 + 14 * sin(zeit * 0.07), v = V3(b.x + cos(w + 0.5) * R, g + hoch, b.z + sin(w + 0.5) * R); steuere(v, art.vReise * 0.85, 1)
        case .folgt:
            vogel.lage = .flug; let seit = V3(cos(f.kurs), 0, sin(f.kurs)); var z = f.pos + f.richtung * (3.5 + art.spannweite * 2) + seit * ((1.1 + art.spannweite * 0.95) * (sin(zeit * 0.21) > 0 ? 1 : -1) + sin(zeit * 0.5)) + V3(0, 0.7, 0)      // schraeg voraus, damit man sie sieht
            if case .uebergabe? = jetzt, s.getragen != nil { z = f.pos + f.richtung * 2.5 + seit * 1.5 - V3(0, 3.2, 0) } else if case .wellen? = jetzt { z.y = max(z.y, f.pos.y + 8) }
            let L = laenge(z - vogel.pos); steuere(z + f.richtung * min(20, f.v * 0.9), klemme(f.v + (L > 6 ? min(7, L * 0.25) : -0.6), art.vMin, art.vReise * 2), 1.5); if L < 9 { vogel.pos += (z - vogel.pos) * (1 - exp(-dt * 0.9)); vogel.quer += (f.quer * 0.8 - vogel.quer) * (1 - exp(-dt * 2)) }
        case .fliegtAn(let p):
            let L = laenge(p - vogel.pos); vogel.lage = .flug; if L < 7 { vogel.bremse = min(1, vogel.bremse + dt * 9); vogel.faenge = min(1, vogel.faenge + dt * 9); vogel.v = max(2.4, L * 1.1); let d = norm(p - vogel.pos); vogel.pos += d * min(L, vogel.v * dt); vogel.schlagKraft = 1; vogel.gamma = 0.1; vogel.quer *= 1 - min(1, dt * 5); if L < 0.15 { vogel.pos = p; modus = .sitzt(p) } } else { steuere(p + V3(0, L > 25 ? 1 : 0, 0), min(art.vReise, 3 + L * 0.5), 1.8) }
        case .sitzt(let p): vogel.lage = .ansitz; vogel.pos = p; vogel.v = 0; vogel.schlagKraft = 0; vogel.quer = 0; vogel.gamma = 0; let d = f.pos - p; vogel.kurs += winkel(atan2(d.x, -d.z) - vogel.kurs) * (1 - exp(-dt * 0.8))
        case .faengt: break
        }
    }
    /// Die Beute faellt, das Weibchen dreht sich darunter auf den Ruecken und greift sie
    private func beuteFlug(_ dt: Float, _ s: Spiel) {
        guard var u = uebergabe else { return }; u.t += dt; let i = u.i
        if s.flug.lage == .flug || u.t > 0, case .faengt = modus {
            let fall = u.von + V3(0, -2.6 * u.t * u.t, 0) + s.flug.richtung * (s.flug.v * 0.65 * u.t), k = weich(0.1, 1.0, u.t); s.natur.tiere[i].x = fall.x; s.natur.tiere[i].n = -fall.z; s.natur.tiere[i].y = fall.y
            vogel.pos += (fall + V3(0, -art.steh, 0) - vogel.pos) * (1 - exp(-dt * 7 * k)); vogel.kurs = s.flug.kurs; vogel.quer = .pi * weich(0.15, 0.7, u.t) * weich(1.45, 1.05, u.t); vogel.faenge = 1; vogel.gamma = 0.15; uebergabe = u
            if u.t > 1.5 { fertig(i, s); modus = .folgt }
        } else {
            let k = klemme(u.t / 1.2, 0, 1), p = u.von + (vogel.fang - u.von) * k + V3(0, 0.25 * sin(k * .pi), 0); s.natur.tiere[i].x = p.x; s.natur.tiere[i].n = -p.z; s.natur.tiere[i].y = p.y; uebergabe = u; if u.t > 1.6 { fertig(i, s) }
        }
    }
    private func fertig(_ i: Int, _ s: Spiel) { uebergabe = nil; s.natur.neu(i, s.flug.pos); partnerRuft = 1; weiter(s) }
}
