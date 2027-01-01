import Foundation
#if canImport(simd)
import simd
#endif

/// Zu Fuss unterwegs: nach der Landung traegt der Stick den Vogel ueber Boden, Daecher, Simse, Balken und Aeste, bis er abfliegt
struct Gang {
    var v: Float = 0, stau: Float = 0
    /// Kleiner Huepfer auf eine Kante oder von ihr herunter
    var sprung: (von: V3, nach: V3, ort: Sitz.Ort, t: Float, dauer: Float)? = nil
    var aeste: [Sitz] = [], astMitte = V3(-999, 0, 0), astZiel: V3? = nil, astSeite: Float = 0, pruefZeit: Float = 0
}

extension Spiel {
    /// Gehtempo in m/s: grosse Voegel machen groessere Schritte
    var gehTempo: Float { 0.25 + 2.4 * art.steh }
    private var steht: Bool { mahl != nil || graben > 0 || arbeit > 0 || bauZeit > 0 || traegtBeute }

    func laufen(_ dt: Float) {
        guard flug.lage != .flug else { if gang.v != 0 || gang.sprung != nil { gang = Gang() }; flug.gehV = 0; flug.huepf = 0; flug.seitwaerts = 0; return }
        if var s = gang.sprung {
            s.t += dt / s.dauer; let t = min(1, s.t); var p = s.von + (s.nach - s.von) * t; p.y = misch(s.von.y, s.nach.y, t) + (0.10 + 0.25 * max(0, s.nach.y - s.von.y)) * 4 * t * (1 - t); flug.pos = p; flug.huepf = sin(t * .pi); flug.gehV = 0
            if t >= 1 { flug.pos = s.nach; gang.sprung = nil; gang.v = 0; flug.huepf = 0; sitzt = s.ort; stand(s.ort) } else { gang.sprung = s }; return
        }
        let w = steuer.gang, m = min(1, (w * w).sum().squareRoot()); func k(_ r: Float) -> Float { 1 - exp(-dt * r) }
        guard m > 0.12, !steht else { gang.v *= 1 - k(12); if gang.v < 0.01 { gang.v = 0 }; flug.gehV = gang.v; flug.seitwaerts *= 1 - k(8); gang.stau = 0; gang.pruefZeit -= dt; if gang.pruefZeit < 0, flug.lage == .ansitz { gang.pruefZeit = 0.5; deckung = geborgen ? 1 : laub(flug.pos) }; return }
        sitzKurs = nil; let wunsch = w / max(0.001, (w * w).sum().squareRoot())
        if sitzt == .ast || sitzt == .nest { if aufDemAst(dt, wunsch, m) { return } }
        if sitzt == .hoehle { return }; if sitzt == .pfahl { drehe(wunsch, dt); return }
        // 1. Schmale Kante unter den Fuessen, 2. freie Flaeche, 3. Huepfer, 4. stehen bleiben
        let fuss = flug.pos - V3(0, art.steh, 0); var r: V3? = nil, ort: Sitz.Ort? = nil, halt: V3? = nil
        var besteKante: (Float, Steg, V3, V3)? = nil, aufKante = false
        for s in welt.bauten?.stege(um: fuss, 0.5) ?? [] { for q in s.abschnitte(fuss, 0.22) {
            aufKante = true; var t = q.r, g = t.x * wunsch.x - t.z * wunsch.y, rest = q.vor; if g < 0 { t = -t; g = -g; rest = q.zurueck }; if g < 0.40 || rest < 0.02 { continue }      // am Ende der Kante geht es hier nicht weiter
            let note = g - q.d; if note > besteKante?.0 ?? 0 { besteKante = (note, s, q.p, t) } } }
        if let (_, s, p, t) = besteKante { r = t; ort = s.ort; halt = p }
        else { let weit = max(0.07, art.steh * 0.45); let winkelwahl: [Float] = aufKante ? [0, 0.3, -0.3] : [0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.35, -1.35]; for a in winkelwahl { let c = cos(a), n = sin(a), d = SIMD2(wunsch.x * c - wunsch.y * n, wunsch.x * n + wunsch.y * c); if gangbar(fuss, d, weit) != nil { r = V3(d.x, 0, -d.y); break } } }
        guard let d = r else { drehe(wunsch, dt); gang.v *= 1 - k(14); flug.gehV = gang.v; gang.stau += dt; if gang.stau > 0.22 { gang.stau = 0; huepfe(fuss, wunsch) }; return }
        gang.stau = max(0, gang.stau - dt)
        let h = SIMD2(d.x, -d.z), hl = max(0.05, (h * h).sum().squareRoot()), e = drehe(h / hl, dt), soll = m * gehTempo * weich(1.1, 0.3, abs(e)); gang.v += (soll - gang.v) * k(7)
        var p = fuss + d * (gang.v * dt)
        if let q = halt { let neu = q + d * (gang.v * dt); p = V3(misch(p.x, neu.x, k(14)), misch(p.y, neu.y, k(16)), misch(p.z, neu.z, k(14))) }
        else { let y = welt.tritt(p.x, -p.z, fuss.y) ?? fuss.y; p.y = fuss.y + (y - fuss.y) * k(16) }
        flug.pos = p + V3(0, art.steh, 0); flug.gehV = gang.v; flug.seitwaerts *= 1 - k(8); takt(dt, drehung: abs(e)); stand(ort)
    }
    /// Beine: ein voller Takt sind zwei Schritte
    private func takt(_ dt: Float, drehung: Float) { let schritt = art.steh * (1.15 + 0.35 * weich(0, gehTempo, gang.v)); flug.gehPhase += dt * ((gang.v + abs(flug.seitwaerts)) / schritt + min(1.6, drehung * 1.4)); if flug.gehPhase > 1000 { flug.gehPhase -= 1000 } }
    @discardableResult private func drehe(_ w: SIMD2<Float>, _ dt: Float) -> Float {
        let e = winkel(atan2(w.x, w.y) - flug.kurs), a = klemme(e * (1 - exp(-dt * 9)), -4.5 * dt, 4.5 * dt); flug.kurs = winkel(flug.kurs + a); if abs(e) > 0.15, gang.v < 0.05 { flug.gehV = max(flug.gehV, 0.02); flug.gehPhase += dt * 1.6 }; return e
    }
    /// Worauf der Vogel jetzt steht
    private func stand(_ o: Sitz.Ort?) {
        let fuss = flug.pos.y - art.steh, x = flug.pos.x, n = -flug.pos.z, erde = fuss - welt.hoehe(x, n) < 0.10, hof = welt.bauten?.scheune(x, n)?.drin(flug.pos) == true
        flug.lage = erde && !hof && o == nil ? .boden : .ansitz
        if let k = welt.bauten?.sitze(V3(x, fuss, -n), 0.55).first(where: { $0.ort == .kasten || $0.ort == .falken || $0.ort == .nische }) { sitzt = k.ort } else if let o = o { sitzt = o == .kasten ? (hof ? .scheune : .turm) : o } else { sitzt = flug.lage == .boden ? .boden : hof ? .scheune : welt.gebaeude?.istFein(x, n) == true ? .turm : .dach }
    }
    /// Hoehe des naechsten Schritts, wenn dort Platz fuer die Fuesse ist
    private func gangbar(_ p: V3, _ d: SIMD2<Float>, _ weit: Float) -> Float? {
        let x = p.x + d.x * weit, n = -p.z + d.y * weit; guard x > 120, n > 120, x < Welt.breite - 120, n < Welt.tiefe - 120, let y = welt.tritt(x, n, p.y) else { return nil }
        if welt.boden(x, n) == .wasser, y < welt.hoehe(x, n) + 0.05 { return nil }
        if welt.gebaeude?.istFein(x, n) == true { let a = V3(p.x, max(p.y, y) + 0.12, p.z), b = V3(x + d.x * art.steh * 0.5, a.y, -(n + d.y * art.steh * 0.5)); if welt.gebaeude?.wand(a, b) != nil { return nil } } else if welt.innen(x, n, y + 0.2) { return nil }
        return y
    }
    /// Ein Huepfer auf die Kante davor oder von ihr herunter
    private func huepfe(_ p: V3, _ w: SIMD2<Float>) {
        var best: (Float, V3, Sitz.Ort?)? = nil; let d = V3(w.x, 0, -w.y)
        for s in welt.bauten?.stege(um: p, 1.2) ?? [] { let q = s.naechster(p + d * 0.45 ), v = q.p - p, f = (v.x * v.x + v.z * v.z).squareRoot(); if f > 0.9 || f < 0.12 || abs(v.y) > 1.35 || (v.x * d.x + v.z * d.z) < f * 0.6 { continue }; if f + abs(v.y) * 0.3 < best?.0 ?? 9 { best = (f + abs(v.y) * 0.3, q.p, s.ort) } }
        if best == nil { for a: Float in [0.28, 0.45, 0.65] { let x = p.x + d.x * a, n = -p.z - d.z * a; if let y = welt.tritt(x, n, p.y, auf: 1.2, ab: 1.35), abs(y - p.y) > 0.3 || a > 0.3 { best = (a, V3(x, y, -n), nil); break } } }
        guard let (_, z, o) = best else { return }; let hoch = max(p.y, z.y) + 0.25; if welt.boden(z.x, -z.z) == .wasser, z.y < welt.hoehe(z.x, -z.z) + 0.05 { return }
        if welt.gebaeude?.wand(V3(p.x, hoch, p.z), V3(z.x, hoch, z.z)) != nil || (welt.gebaeude?.istFein(z.x, -z.z) != true && welt.innen(z.x, -z.z, z.y + 0.2)) { return }
        gang.sprung = (flug.pos, z + V3(0, art.steh, 0), o ?? .dach, 0, 0.30 + 0.16 * laenge(z - p)); if o == nil { gang.sprung!.ort = .dach }
    }
    /// Auf dem Ast rutscht der Vogel seitlich mit kleinen Schritten weiter, quer zur Blickrichtung. Falsch, wenn es hier keinen Ast gibt
    private func aufDemAst(_ dt: Float, _ w: SIMD2<Float>, _ m: Float) -> Bool {
        func k(_ r: Float) -> Float { 1 - exp(-dt * r) }; let fuss = flug.pos - V3(0, art.steh, 0)
        if laenge(fuss - gang.astMitte) > 0.5 { gang.astMitte = fuss; gang.aeste = sitze(fuss, 1.8).filter { $0.ort == .ast } }
        guard let hier = gang.aeste.min(by: { laenge($0.p - fuss) < laenge($1.p - fuss) }), let ku = hier.kurs, laenge(hier.p - fuss) < 0.8 else { return false }
        // Blickrichtung quer zum Ast, auf der Seite, auf der der Vogel schon schaut
        let quer = abs(winkel(ku - flug.kurs)) < .pi / 2 ? ku : winkel(ku + .pi), ast = SIMD2(cos(quer), -sin(quer)), s0 = (ast * w).sum()
        // Nach hinten gedrueckt dreht er sich um
        if abs(s0) < 0.45 { let nach = (SIMD2(sin(quer), cos(quer)) * w).sum() < -0.5 ? winkel(quer + .pi) : quer; flug.kurs = winkel(flug.kurs + klemme(winkel(nach - flug.kurs) * k(7), -4 * dt, 4 * dt)); gang.v *= 1 - k(10); flug.seitwaerts *= 1 - k(8); flug.gehV = abs(winkel(nach - flug.kurs)) > 0.2 ? 0.03 : gang.v; flug.gehPhase += flug.gehV > 0.02 ? dt * 1.4 : 0; return true }
        let sg: Float = s0 > 0 ? 1 : -1, d = V3(ast.x * sg, 0, -ast.y * sg)
        if gang.astZiel == nil || gang.astSeite != sg || laenge(gang.astZiel! - fuss) < 0.03 {
            gang.astSeite = sg; gang.astZiel = gang.aeste.filter { q in let v = q.p - fuss, l = laenge(v); guard l > 0.05, l < 0.95, abs(v.y) < 0.35 + 0.3 * l, let kq = q.kurs else { return false }; return (v * d).sum() / l > 0.80 && abs(sin(kq - ku)) < 0.75 }.min { laenge($0.p - fuss) < laenge($1.p - fuss) }?.p
        }
        flug.kurs = winkel(flug.kurs + klemme(winkel(quer - flug.kurs) * k(6), -3 * dt, 3 * dt))
        guard let z = gang.astZiel else { gang.v *= 1 - k(12); flug.seitwaerts *= 1 - k(12); flug.gehV = gang.v; return true }
        gang.v += (m * gehTempo * 0.42 - gang.v) * k(6); let v = z - fuss, l = laenge(v); flug.pos += v / max(l, 0.001) * min(l, gang.v * dt); flug.seitwaerts = sg * gang.v; flug.gehV = gang.v; let vv = gang.v; gang.v = 0; takt(dt, drehung: 0); gang.v = vv; return true
    }
}
extension Welt {
    /// Trittflaeche in Reichweite eines Schritts: Boden, Dach, Stufe, Sims
    func tritt(_ x: Float, _ n: Float, _ y: Float, auf: Float = 0.30, ab: Float = 0.34) -> Float? {
        let h = hoehe(x, n); var b: Float? = h > y - ab && h < y + auf ? h : nil
        if let g = gebaeude?.tritt(x, n, y - ab, y + auf) { b = max(b ?? g, g) }
        if let s = bauten?.scheune(x, n) { let q = s.lokal(x, n); if abs(q.x) < s.L, abs(q.y) < s.B, s.boden > y - ab, s.boden < y + auf { b = max(b ?? s.boden, s.boden) } }
        return b
    }
}
