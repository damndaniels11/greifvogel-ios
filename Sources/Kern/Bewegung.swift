import Foundation
#if canImport(simd)
import simd
#endif

/// Setzt den Flugzustand in die Haltung eines Vogels um: Ruderschlag, Gleiten, Stoss, Greifen, Landen, Sitzen
struct Bewegung {
    let art: Art
    /// 0 im Flug ... 1 im Sitzen
    private(set) var sitz: Float
    /// Ort und Lage des Rumpfs in der Welt
    private(set) var ort = V3(0, 0, 0), lage = simd_quatf(angle: 0, axis: [0, 1, 0]), nick: Float = 0
    private var zeit: Float, blickSoll = SIMD2<Float>(0, 0), blick = SIMD2<Float>(0, 0), blickZeit: Float = 0, ohr: Float = 0, beinVor: Float = 0, schuetteln: Float = 0, mantel: Float = 0, trag: Float = 0, knicks: Float = 0, rollen: Float = 0, geht: Float = 0, huepf: Float = 0, trippel: Float = 0
    private var z: Zufall
    /// Wie sich diese Art zur Beute buecken muss; rechnet `Vogel` einmal aus
    var bueck: Bueckform? = nil
    /// Haltung zum Fressen im Flug, ebenso einmal je Art gerechnet
    var luftgriff: Luftgriff? = nil
    private var gebueckt = Picken()

    init(_ a: Art, sitzt: Bool, saat: UInt64 = 7) { art = a; sitz = sitzt ? 1 : 0; z = Zufall(saat); zeit = Float(saat % 97) * 0.7 }

    /// Ruderschlag in acht Stuetzstellen: Abschlag mit gestreckter, nachfedernder Hand, Aufschlag mit eingezogenem Fluegel und haengender Hand
    /// flap, hand, ext, inc, dreh, pfeil, last
    private static let schlag: [[Float]] = [[0.55, -0.02, 0.95, 0.06, 0.00, -0.02, 0.25], [0.40, 0.14, 1.00, 0.09, 0.08, -0.05, 0.80], [0.05, 0.12, 1.00, 0.10, 0.10, -0.06, 0.90], [-0.30, 0.04, 1.00, 0.09, 0.09, -0.07, 0.75],
                                            [-0.46, -0.10, 0.97, 0.06, 0.04, -0.06, 0.40], [-0.30, -0.38, 0.80, 0.04, -0.06, 0.00, -0.05], [0.05, -0.54, 0.60, 0.03, -0.10, 0.05, -0.20], [0.40, -0.36, 0.72, 0.04, -0.06, 0.03, -0.10]]
    private func ruder(_ phase: Float) -> Haltung.Seite {
        // Der Abschlag dauert etwas laenger als der Aufschlag
        let p0 = phase - phase.rounded(.down), p = p0 < 0.54 ? p0 / 0.54 * 0.5 : 0.5 + (p0 - 0.54) / 0.46 * 0.5, q = p * 8, i = Int(q) % 8, t = q - q.rounded(.down), a = Bewegung.schlag
        func w(_ k: Int) -> Float { let p0 = a[(i + 7) % 8][k], p1 = a[i][k], p2 = a[(i + 1) % 8][k], p3 = a[(i + 2) % 8][k]; return p1 + 0.5 * t * (p2 - p0 + t * (2 * p0 - 5 * p1 + 4 * p2 - p3 + t * (3 * (p1 - p2) + p3 - p0))) }
        let steif: Float = art.takt > 3.4 && !art.eule ? 0.72 : 1, v = art.weite / 0.5
        return Haltung.Seite(ext: 1 - (1 - w(2)) * steif, flap: w(0) * v, hand: w(1) * steif, inc: w(3), dreh: w(4), pfeil: w(5), last: w(6))
    }
    private func m(_ a: Haltung.Seite, _ b: Haltung.Seite, _ t: Float) -> Haltung.Seite {
        Haltung.Seite(ext: misch(a.ext, b.ext, t), flap: misch(a.flap, b.flap, t), hand: misch(a.hand, b.hand, t), inc: misch(a.inc, b.inc, t), dreh: misch(a.dreh, b.dreh, t), pfeil: misch(a.pfeil, b.pfeil, t), last: misch(a.last, b.last, t))
    }

    /// `erregt` stellt die Federohren auf, `ziel` ist ein Punkt, den der Vogel ansieht, `mantelt`: schirmt Beute am Boden ab, `traegt`: 0 leere Faenge ... 1 schwere Beute
    mutating func schritt(_ f: Flug, _ dt: Float, erregt: Float = 0, ziel: V3? = nil, mantelt: Bool = false, ruft: Float = 0, traegt: Float = 0, picken: Picken? = nil, luftmahl: Float = 0) -> Haltung {
        zeit += dt; func k(_ r: Float) -> Float { 1 - exp(-dt * r) }
        let steht = f.lage != .flug; sitz += ((steht ? 1 : 0) - sitz) * k(9); if abs(sitz - (steht ? 1 : 0)) < 0.004 { sitz = steht ? 1 : 0 }
        mantel += ((mantelt && steht ? 1 : 0) - mantel) * k(4); rollen += (f.rollen - rollen) * k(10); trag += (traegt - trag) * k(7)
        let frei = 1 - sitz, kraft = min(1, f.schlagKraft) * (1 - f.angelegt * 0.9), brems = max(f.bremse, f.faenge * 0.7) * frei, rt = f.ruetteln * frei, langsam = weich(art.vReise * 0.9, art.vMin + 0.5, f.v), eil = weich(art.vReise * 1.02, art.vReise * 1.9, f.v)

        // Gleiten: langsam voll gestreckt mit gespreizten Fingern, schnell angewinkelt; kleine Ausgleichsbewegungen im Wind
        let boe = sin(zeit * 2.1) * 0.014 + sin(zeit * 0.73 + 1) * 0.018, gleit = Haltung.Seite(ext: 1 - 0.38 * eil, flap: art.vform + boe + 0.02 * langsam, hand: 0.03 + art.knick - 0.07 * eil + sin(zeit * 2.9 + 1) * 0.016, inc: 0.03, dreh: 0, pfeil: -0.05 * langsam + 0.05 * eil, last: misch(0.55, 0.2, eil))
        var ru = ruder(f.schlagPhase); let w = f.schlagWeite * (1 + 0.28 * max(rt, brems) + 0.18 * weich(0, 0.6, f.start)); ru.flap = ru.flap * w + art.vform * 0.6 + 0.05 + 0.13 * max(rt, brems)
        if f.klatsch > 0 {                                          // Balz: Eulen schlagen die Fluegel unter dem Bauch zusammen, andere flattern ueber dem Ruecken
            let p = sin(f.klatsch / 0.75 * .pi); if art.eule { ru.flap = misch(ru.flap, -1.22 * sin(f.schlagPhase * 6.283) * 0.9 - 0.30, p) } else { ru.flap = misch(ru.flap, 0.95 + 0.25 * sin(f.schlagPhase * 12.57), p) }
        }
        var s = m(gleit, ru, kraft)
        // Stoss: Falken legen an wie ein Tropfen, Bussarde winkeln an, Weihen und Eulen kippen mit hohen Fluegeln ab
        var an: Float = 0; let tief = f.angelegt
        if tief > 0.01 {
            let st: Haltung.Seite, leg: Float
            switch art.stossart {
            case .falten where art.vStoss > 55: let t = weich(art.vReise, art.vStoss * 0.55, f.v); st = .init(ext: misch(0.34, 0.06, t), flap: misch(0.03, -0.14, t), hand: -0.05, inc: 0, dreh: 0, pfeil: 0.02, last: 0); leg = misch(0.10, 0.66, t)
            case .falten: st = .init(ext: 0.32, flap: 0.06, hand: -0.08, inc: 0.01, dreh: 0, pfeil: 0.04, last: 0.1); leg = 0.06
            default: st = .init(ext: 0.66, flap: 0.40, hand: 0.02, inc: 0, dreh: 0, pfeil: 0, last: 0.5); leg = 0
            }
            s = m(s, st, min(1, tief * (art.stossart == .kippen ? 1.8 : 1))); an = leg * tief
        }
        // Bremsen und Greifen: Fluegel hoch und angestellt, Schwanz gefaechert, Faenge vor
        let gr = brems * (1 - tief * 0.55); s = m(s, Haltung.Seite(ext: 0.95, flap: 0.50 + (ru.flap - 0.1) * 0.75 * kraft, hand: 0.12, inc: -0.16, dreh: 0, pfeil: -0.10, last: 0.9), gr * 0.85)
        var h = Haltung(); var links = s, rechts = s; let q = klemme(f.quer, -1.4, 1.4)
        // Kurve: der innere Fluegel zieht etwas ein, beide Haende verwinden sich gegeneinander beim Rollen
        links.ext -= max(0, -q) * 0.10 * frei; rechts.ext -= max(0, q) * 0.10 * frei; let ro = klemme(rollen * 0.045, -0.16, 0.16) * (1 - tief); links.dreh += ro; rechts.dreh -= ro; links.flap += ro * 0.6; rechts.flap -= ro * 0.6
        // Sitzen: Fluegel am Koerper; Manteln ueber der Beute
        let fest = Haltung.Seite(ext: 0, flap: -0.10, hand: 0, inc: 0, dreh: 0, pfeil: 0, last: 0), schirm = Haltung.Seite(ext: 0.52 + 0.03 * sin(zeit * 3), flap: -0.30 + 0.05 * sin(zeit * 2.3), hand: -0.42, inc: 0.10, dreh: 0, pfeil: -0.10, last: 0.2)
        if sitz > 0 { let t = m(fest, schirm, mantel), e = weich(0, 0.9, sitz); links = m(links, t, e); rechts = m(rechts, t, e); an = misch(an, 1 - mantel, weich(0.25, 1, sitz)) }
        h.l = links; h.r = rechts; h.an = klemme(an, 0, 1)

        // Schwanz
        let kreis = langsam * (1 - kraft * 0.6), grund: Float = art.id.hasSuffix("milan") ? 0.34 : art.id.hasSuffix("bussard") || art.id == "uhu" ? 0.22 : 0.10
        let fl = misch(misch(grund + (0.85 - grund) * kreis + abs(q) * 0.22, 0.95, max(rt, gr)), 0, tief)
        h.faecher = klemme(misch(fl, 0.02 + 0.5 * mantel, sitz), 0, 1); h.sNick = (0.46 * gr + 0.30 * rt + klemme(-f.gamma * 0.10, -0.05, 0.08)) * frei + 0.05 * sitz; h.sRoll = (q * 0.26 + rollen * 0.06) * frei * (art.id.hasSuffix("milan") ? 1.9 : 1)
        if art.id.hasSuffix("milan") { h.sRoll += sin(zeit * 1.7) * 0.16 * frei * (1 - tief) }      // Milane steuern sichtbar mit dem Schwanz

        // Beine: im Flug ganz im Bauchgefieder, beim Zugriff weit vorgestreckt, im Sitzen unter dem Koerper
        let greif = max(f.faenge, weich(0.25, 0.9, f.bremse)) * frei, aufrecht: Float = (art.eule ? 1.08 : 0.91) + 0.06 * sin(zeit * 0.31) - 0.34 * mantel, strecken = weich(0.5, 1, f.faenge)
        func bm(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ t: Float) -> SIMD4<Float> { a + (b - a) * t }
        let ruhe = SIMD4<Float>(1.52, 0.02, 0.20, 1.0), vor = bm(SIMD4(0.10, 0.20, -0.25, 0.25), SIMD4(-0.75, -0.25, -0.30, 0), strecken), hocke: Float = art.eule ? 0.62 : art.stossart == .falten && art.vStoss > 55 ? 0.66 : 0.78, rueck: Float = art.eule ? 0.10 : 0.24, stand = SIMD4<Float>(aufrecht - hocke, hocke + rueck, -rueck, 0.10)
        var bein = bm(ruhe, vor, weich(0, 1, greif))
        // Mit Beute bleiben die Beine unten und halten sie unter dem Schwanz fest, je schwerer desto gestreckter
        let last = weich(0.05, 0.6, trag) * (1 - weich(0.2, 0.8, greif)) * frei; bein = bm(bein, SIMD4(1.16 - 0.42 * trag, 0.34, 0.16, 0.80), last); bein = bm(bein, bm(stand, SIMD4(stand.x, stand.y, stand.z, 0.52), weich(0, 0.3, trag)), sitz); h.bein = [bein, bein]; h.einzug = (1 - weich(0.05, 0.55, greif)) * (1 - weich(0, 0.5, sitz)) * (1 - last * (0.45 + 0.55 * weich(0.2, 0.6, trag))); h.plus = weich(0.2, 1, sitz) * (1 - 0.35 * mantel)

        // Fressen im Flug: Faenge nach vorn, Kopf unter den Koerper, zwischendurch ein Blick nach vorn
        let lm = luftmahl > 0 ? weich(0, 0.13, luftmahl) * weich(1, 0.88, luftmahl) * frei : 0, zupf = luftmahl * 17, auf = lm * weich(0.80, 0.98, sin(luftmahl * 12.6 - 0.9))
        if lm > 0.002, let q = luftgriff { var b = bm(h.bein[0], q.bein, lm); b.x += 0.05 * sin(zupf * 1.7) * lm; h.bein = [b, b]; h.einzug *= 1 - weich(0, 0.35, lm); h.hals += q.hals * (lm - 0.7 * auf) }

        // Rumpf
        let hub = -0.026 * sin((f.schlagPhase - f.schlagPhase.rounded(.down)) * 6.283) * art.spannweite * 0.85 * kraft * frei
        let flugNick = f.gamma * 0.9 + 0.05 + gr * 0.55 + rt * 0.36 + kraft * langsam * 0.24 * (1 - rt)
        // Rufen: die Fuesse stehen fest, der Koerper arbeitet. Der Sperlingskauz beugt sich bei jedem Ruf vor, blaeht die Kehle und schlaegt mit dem Schwanz; der Steinkauz duckt sich und schnellt wieder hoch
        var kippen: Float = -0.12 * ruft * sitz, tiefer: Float = 0
        if art.id == "steinkauz" || art.id == "sperlingskauz", erregt > 0.3, sitz > 0.9 {
            knicks += dt; if art.eule, art.id == "sperlingskauz" { let p = knicks.truncatingRemainder(dividingBy: 1.55), puls = weich(0, 0.10, p) * weich(0.62, 0.20, p), nachher = weich(0.25, 0.40, p) * weich(0.95, 0.55, p); kippen = -0.30 * puls + 0.07 * nachher; h.plus += 0.55 * puls; h.sNick -= 0.42 * puls + 0.16 * nachher; h.sRoll += 0.55 * nachher * sin(knicks * 9); h.hals = 0.20 * puls }
            else { let p = knicks.truncatingRemainder(dividingBy: 1.25), ab = weich(0, 0.16, p) * weich(0.50, 0.28, p), auf = weich(0.40, 0.55, p) * weich(1.0, 0.75, p); kippen = -0.42 * ab + 0.20 * auf; tiefer = (0.10 * ab - 0.05 * auf) * art.steh; h.hals = -0.15 * ab + 0.25 * auf; h.sNick -= 0.20 * ab }
        } else { knicks = 0 }
        nick = misch(flugNick, aufrecht + kippen, sitz); h.knicks = tiefer
        // Zupacken: erst neigt sich der Rumpf ueber die Beute, dann holt der Hals den Rest
        let pk = picken ?? Picken(); gebueckt.beuge += (pk.beuge - gebueckt.beuge) * (picken == nil ? k(6) : k(40)); gebueckt.seite += (pk.seite - gebueckt.seite) * k(30); gebueckt.hoch += (pk.hoch - gebueckt.hoch) * k(18); let bu = gebueckt.beuge * sitz
        if bu > 0.003, let q = bueck { let r = weich(0, 1, bu * 0.5) * 2; nick += (q.nick - nick) * min(1, r); tiefer += (q.tief - tiefer) * min(1, r); h.knicks = tiefer; h.hals += (q.hals - h.hals) * bu; h.faecher = max(h.faecher, 0.10 * bu) }
        // Laufen: ein Fuss steht und wandert unter dem Koerper nach hinten, der andere hebt ab und setzt vorn wieder auf. Der Rumpf neigt sich vor und wiegt ueber das Standbein
        let tempo = 0.25 + 2.4 * art.steh; geht += ((f.gehV > 0.015 && steht ? 1 : 0) - geht) * k(9); huepf += (f.huepf - huepf) * k(20); trippel += (f.seitwaerts - trippel) * k(8); var wiegen: Float = 0, senken: Float = 0, vorNeigen: Float = 0
        if geht > 0.01 {
            let weit = min(1, f.gehV / tempo), A = art.steh * (0.16 + 0.24 * weit) * (1 - min(1, abs(trippel) * 20)), heb = art.steh * (0.13 + 0.10 * weit), S = art.steh * 0.16 * min(1, abs(trippel) * 12) * (trippel < 0 ? -1 : 1)
            for i in 0..<2 {
                var p = f.gehPhase + Float(i) * 0.5; p -= p.rounded(.down); let stand = p < 0.60, t = stand ? p / 0.60 : (p - 0.60) / 0.40, w = stand ? 1 - 2 * t : -1 + 2 * t * t * (3 - 2 * t); h.tritt[i] = SIMD3(A * w, stand ? 0 : heb * sin(t * .pi), S * w) * geht; if !stand { h.bein[i].w += 0.30 * sin(t * .pi) * geht }
            }
            let w = (f.gehPhase - f.gehPhase.rounded(.down)) * 6.283; wiegen = sin(w - 1.9) * 0.075 * geht; senken = art.steh * (0.045 + 0.022 * cos(2 * w)) * geht; vorNeigen = -0.20 * weit * geht * (1 - min(1, abs(trippel) * 20))
        }
        if huepf > 0.01 { let a = Haltung.Seite(ext: 0.72, flap: 0.62 - 0.9 * sin(zeit * 17), hand: 0.02, inc: 0, dreh: 0, pfeil: 0, last: 0.5); h.l = m(h.l, a, huepf); h.r = m(h.r, a, huepf); h.an *= 1 - huepf; h.faecher = max(h.faecher, 0.6 * huepf); vorNeigen -= 0.25 * huepf }
        h.knicks += senken; nick += vorNeigen; h.neigung = nick; h.kipp = (nick - aufrecht) * sitz
        ort = f.pos + V3(cos(f.kurs), 0, sin(f.kurs)) * (wiegen * art.steh * 0.5) + V3(0, hub - tiefer - senken, 0)
        lage = simd_quatf(angle: -f.kurs, axis: [0, 1, 0]) * simd_quatf(angle: nick, axis: [1, 0, 0]) * simd_quatf(angle: -f.quer * 1.02 + wiegen, axis: [0, 0, 1])

        // Kopf: ruht im Raum, gleicht Schraeglage und Nicken aus und schaut in die Kurve, zur Beute oder ruckartig umher
        blickZeit -= dt; if blickZeit <= 0 { let s1 = sitz > 0.5; blickZeit = s1 ? z.f(0.7, art.eule ? 4 : 2.4) : z.f(1.2, 4); blickSoll = s1 ? [z.f(-1.1, 1.1) * (art.eule ? 1.5 : 1), z.f(-0.25, 0.18)] : [z.f(-0.20, 0.20), z.f(-0.10, 0.03)] }
        var soll = blickSoll; if rt > 0.5 { soll = [blickSoll.x * 0.5, -0.60] }
        if let p = ziel { let d = p - f.pos - V3(0, f.lage == .flug ? 0 : art.steh * 0.55, 0), g = winkel(atan2(d.x, -d.z) - f.kurs), e = atan2(d.y, max(0.1, (d.x * d.x + d.z * d.z).squareRoot())); if abs(g) < (art.eule ? 2.4 : 1.5) { soll = [g * frei * 0.8 + g * sitz, klemme(e, -1.1, 0.5) + (f.lage == .flug ? 0.05 : -0.04)] } }
        blick += (soll - blick) * k(ziel == nil ? 13 : 8)
        let grenze: Float = art.eule ? 2.35 : 1.35, gier = klemme(blick.x + q * 0.28 * frei, -grenze, grenze), heben = klemme(misch(nick * 0.10, 0, sitz) + blick.y + ruft * 0.12, -1.2, 0.5), neigung = -q * 0.38 * frei + (art.eule && sitz > 0.9 ? sin(zeit * 0.23) * 0.10 : 0)
        // Kopf im Raum ausrichten (gieren um die Senkrechte), dann in den Rumpf zurueckrechnen
        let welt = simd_quatf(angle: -gier, axis: [0, 1, 0]) * simd_quatf(angle: heben, axis: [1, 0, 0]) * simd_quatf(angle: neigung + schuetteln * 2, axis: [0, 0, 1]), rumpf = simd_quatf(angle: nick, axis: [1, 0, 0]) * simd_quatf(angle: -f.quer * 1.02 + wiegen, axis: [0, 0, 1])
        var kopf = welt; if bu > 0.003 { let w = simd_quatf(angle: -gebueckt.seite, axis: [0, 1, 0]) * simd_quatf(angle: misch(0.04 + gebueckt.hoch, bueck?.kopf ?? -1.3, weich(0.05, 0.95, bu)), axis: [1, 0, 0]) * simd_quatf(angle: gebueckt.seite * 0.5, axis: [0, 0, 1]); kopf = simd_slerp(welt, w, max(picken == nil ? 0 : 0.85, weich(0, 0.25, bu))) } else if picken != nil { kopf = welt * simd_quatf(angle: gebueckt.hoch, axis: [1, 0, 0]) }
        if lm > 0.002, let q = luftgriff { let w = simd_quatf(angle: nick + q.kopf + 0.14 * sin(zupf * 2.3), axis: [1, 0, 0]) * simd_quatf(angle: 0.16 * sin(zupf), axis: [0, 1, 0]); kopf = simd_slerp(kopf, w, max(0, lm - auf)) }
        var kq = rumpf.inverse * kopf; if kq.real < 0 { kq = simd_quatf(ix: -kq.imag.x, iy: -kq.imag.y, iz: -kq.imag.z, r: -kq.real) }; let wi = 2 * acos(min(1, kq.real)); if wi > grenze + 0.35 { kq = simd_slerp(simd_quatf(angle: 0, axis: [0, 1, 0]), kq, (grenze + 0.35) / wi) }; h.kopfQ = kq
        if sitz > 0.9 { let t = zeit.truncatingRemainder(dividingBy: 23); schuetteln = t < 0.7 ? sin(t * 50) * 0.05 * sin(t / 0.7 * .pi) : 0; h.l.flap += schuetteln; h.r.flap -= schuetteln }
        ohr += ((sitz > 0.5 ? klemme(erregt * 1.6, 0, 1) : 0) - ohr) * k(3.5); h.ohr = ohr
        return h
    }
    /// Ein erlegter Greif oder eine Eule: nichts haelt mehr Spannung. `griff`: wo ihn die Faenge am Ruecken halten; liegend der Boden unter ihm, dann zeigt der Bauch nach oben
    mutating func erschlafft(_ griff: V3, kurs: Float, nick nk: Float, roll rk: Float, ruecken: Float, liegt: Bool, phase: Float) -> Haltung {
        var h = Haltung(); let w = phase * 6.283; func x(_ a: Float) -> simd_quatf { simd_quatf(angle: a, axis: [1, 0, 0]) }
        if liegt {
            h.l = .init(ext: 0.62, flap: 0.10, hand: 0.05, inc: 0, dreh: 0, pfeil: 0.10, last: 0); h.r = .init(ext: 0.40, flap: 0.06, hand: 0.02, inc: 0, dreh: 0, pfeil: 0.22, last: 0); h.faecher = 0.22; h.sNick = -0.05
            h.kopfQ = simd_quatf(angle: 0.75, axis: [0, 1, 0]) * x(0.25); h.bein = [SIMD4(0.95, 0.80, 0.75, 0.55), SIMD4(0.70, 1.05, 0.60, 0.62)]
            lage = simd_quatf(angle: -kurs + 1.1, axis: [0, 1, 0]) * simd_quatf(angle: .pi, axis: [0, 0, 1])
        } else {
            h.l = .init(ext: 0.56 + 0.05 * sin(w), flap: -1.16 + 0.12 * sin(w), hand: -0.16 + 0.14 * sin(w - 1.2), inc: 0.10, dreh: 0.05 * sin(w - 0.8), pfeil: 0.16, last: 0.1)
            h.r = .init(ext: 0.38 + 0.05 * sin(w + 0.9), flap: -1.30 + 0.12 * sin(w + 0.9), hand: -0.10 + 0.14 * sin(w - 0.3), inc: 0.08, dreh: 0.05 * sin(w), pfeil: 0.24, last: 0.1); h.faecher = 0.14; h.sNick = 0.48 + 0.10 * sin(w - 1)
            h.kopfQ = simd_quatf(angle: 0.16 + 0.10 * sin(w + 0.5), axis: [0, 0, 1]) * x(-1.62 + 0.14 * sin(w + 1)); h.bein = [SIMD4(0.42, 0.42, 0.85, 0.48), SIMD4(0.58, 0.30, 0.95, 0.42)]
            lage = simd_quatf(angle: -kurs, axis: [0, 1, 0]) * x(nk) * simd_quatf(angle: rk, axis: [0, 0, 1])
        }
        ort = griff - lage.act(V3(0, ruecken - (liegt ? 0 : 0.012), 0)); sitz = 0; return h
    }
}
