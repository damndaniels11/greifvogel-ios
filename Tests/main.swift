import Foundation
#if canImport(Glibc)
import Glibc
#endif
setvbuf(stdout, nil, _IONBF, 0)
let r = "/tmp/roh/"
let w = Welt(hoehe: try! Data(contentsOf: URL(fileURLWithPath: r + "hoehe.bin")), land: try! Data(contentsOf: URL(fileURLWithPath: r + "land.bin")))
var fehler = 0
func pruefe(_ b: Bool, _ t: String) { print(b ? "OK  " : "FEHLER", t); if !b { fehler += 1 } }
let hb = w.hoehe(5500, 4000); pruefe(hb > 100 && hb < 150, "Brenig liegt auf \(hb) m")
for art in [Art.raufuss, .waldkauz, .uhu] {
    print("---", art.name)
    func lauf(_ sek: Float, _ start: Flug, _ s: Steuer, tag: Float = 0) -> Flug { var f = start; var t: Float = 0; while t < sek { f.schritt(1 / 60, s, art, w, tag: tag, kraft: 1); t += 1 / 60 }; return f }
    var s0 = Flug(pos: V3(5150, w.hoehe(5150, 3250) + 200, -3250), kurs: 0.5); s0.v = art.vMin + 4
    let f1 = lauf(10, s0, Steuer()); pruefe(f1.v > art.vMin && f1.v < 15, "Gleiten v \(f1.v) Gleitzahl \(f1.v / max(0.01, (s0.pos.y - f1.pos.y) / 10))")
    let f2 = lauf(8, s0, Steuer(x: 0, y: -0.35, schlag: true)); pruefe(f2.pos.y > s0.pos.y + 10, "Steigen im Schlagflug \((f2.pos.y - s0.pos.y) / 8) m/s, v \(f2.v)")
    let f2b = lauf(40, s0, Steuer(schlag: true)); pruefe(f2b.pos.y > s0.pos.y + 2 && f2b.v < 19, "Reiseflug haelt Hoehe: \((f2b.pos.y - s0.pos.y) / 40) m/s, v \(f2b.v)")
    let f3 = lauf(4, s0, Steuer(x: 0, y: 0.6, stoss: true)); pruefe(f3.v > 18, "Sturzflug v \(f3.v)")
    // Zackige Kurven
    var c = s0, t: Float = 0; while winkel(c.kurs - s0.kurs) < 3.0 && c.kurs - s0.kurs < 3.0 && t < 6 { c.schritt(1 / 60, Steuer(x: 1, schlag: true), art, w, tag: 0, kraft: 1); t += 1 / 60 }
    pruefe(t < 2.2, "Kehrtwende in \(t) s, v \(c.v), Last \(c.last), Querlage \(c.quer * 57), Hoehenverlust \(s0.pos.y - c.pos.y)")
    var q = s0; for _ in 0..<15 { q.schritt(1 / 60, Steuer(x: 1, schlag: true), art, w, tag: 0, kraft: 1) }; pruefe(q.quer > 0.7, "Nach 0,25 s schon \(q.quer * 57)° Querlage")
    // Ruetteln auf der Stelle
    let h1 = lauf(1.2, s0, Steuer(ruettel: true)), h2 = lauf(6, h1, Steuer(ruettel: true)); let drift = laenge(V3(h2.pos.x - h1.pos.x, 0, h2.pos.z - h1.pos.z))
    pruefe(drift < 1.0 && abs(h2.pos.y - h1.pos.y) < 1.5, "Ruetteln: Drift in 6 s \(drift) m, Hoehe \(h2.pos.y - h1.pos.y), Bremsweg \(laenge(h1.pos - s0.pos)) m")
    let h3 = lauf(1.5, h2, Steuer()); pruefe(h3.v > art.vMin && h3.pos.y > h2.pos.y - 4, "Aus dem Ruetteln weiterfliegen: v \(h3.v), Hoehe \(h3.pos.y - h2.pos.y)")
    // Abheben ganz ohne Eingabe, vom Boden
    for (x, n) in [(Float(5150), Float(3250)), (4900, 3300), (5600, 3500)] {
        var b = Flug(pos: V3(x, w.hoehe(x, n) + 0.19, -n), kurs: 1); b.lage = .boden; b.abheben(art); var hm: Float = 0, unten = false
        for i in 0..<300 { b.schritt(1 / 60, Steuer(), art, w, tag: 0, kraft: 1); hm = max(hm, b.pos.y - w.hoehe(b.pos.x, -b.pos.z)); if i > 10, b.lage != .flug { unten = true } }
        pruefe(hm > 5 && !unten, "Abheben ohne Eingabe: \(hm) m nach 5 s, v \(b.v), jetzt \(b.pos.y - w.hoehe(b.pos.x, -b.pos.z)) m")
        let b2 = lauf(20, b, Steuer()); pruefe(b2.lage == .flug, "bleibt ohne Eingabe 20 s in der Luft, \(b2.pos.y - w.hoehe(b2.pos.x, -b2.pos.z)) m ueber Grund")
    }
    // Landen auf einem Ansitz
    for d: Float in [12, 40, 70] { for dh: Float in [-20, -5, 8] {
        var l = s0; let z = l.pos + V3(sin(l.kurs + 0.8) * d, dh, -cos(l.kurs + 0.8) * d); l.fuehrung = .landen(z); var t: Float = 0, va: Float = 0; while laenge(l.pos - z) > 0.12 && t < 20 { va = l.v; l.schritt(1 / 60, Steuer(), art, w, tag: 0, kraft: 1); t += 1 / 60 }
        pruefe(t < 14, "Landeanflug \(d) m / \(dh) m: \(t) s, Tempo am Ast \(va)") } }
}
// Gleiten in der Thermik
let th = w.thermik.max { $0.w < $1.w }!; var tf = Flug(pos: V3(th.x + 20, w.hoehe(th.x, th.n) + 90, -th.n), kurs: 0); let h0 = tf.pos.y; for _ in 0..<3600 { tf.schritt(1 / 60, Steuer(x: 0.30), .raufuss, w, tag: 1, kraft: 1) }; print("Thermik 60 s: \(tf.pos.y - h0) m")
// Tageslauf
var tl = Tageslauf(); for h in stride(from: Float(0), to: 24, by: 3) { tl.stunde = h; print(String(format: "%02.0f Uhr Sonne %5.1f° Mond %5.1f° Licht %.2f", h, asin(tl.sonne.y) * 57.3, asin(tl.mond.y) * 57.3, tl.licht), tl.name) }
tl.stunde = Tageslauf.aufgang; pruefe(abs(tl.sonne.y) < 0.03, "Sonnenaufgang \(tl.uhr)"); tl.stunde = Tageslauf.untergang; pruefe(abs(tl.sonne.y) < 0.03, "Sonnenuntergang \(tl.uhr)"); tl.stunde = 9; pruefe(tl.sonne.x > 0.5, "Morgensonne im Osten")
// Jagd: ein ungeschickter Spieler, der nur kreist, Fokus drueckt und dann Stoss
for (art, std) in [(Art.raufuss, Float(9)), (.waldkauz, 23), (.uhu, 23)] {
    let g = Spiel(welt: w, art: art); g.lauf.stunde = std; var zt: Float = 0, warte: Float = 0, arten: [TierArt: Int] = [:], fang = 0, dauer: [Float] = [], letzte: Float = 0, boden: Float = 0
    while zt < 600 {
        let f = g.flug; g.steuer = Steuer(); warte -= 1 / 60
        if f.lage != .flug { boden += 1 / 60; if g.getragen == nil { g.ansitzOderStart() } }
        else if g.getragen != nil { if g.flug.fuehrung == nil { g.ansitzOderStart() }; if g.hoeheUeberGrund > 39 { g.steuer.y = 0.5 } }
        else if !g.stoesst {
            if g.hoeheUeberGrund < 16 { g.steuer.schlag = true; g.steuer.y = -0.35 } else if g.hoeheUeberGrund > 32 { g.steuer.y = 0.25 } else { g.steuer.schlag = sin(zt) > 0.2 }
            g.steuer.x = sin(zt * 0.13) * 0.35
            if warte < 0 { if g.fokus == nil { if !g.entdeckt.isEmpty { g.fokusWechseln(); warte = 0.6 } } else { g.steuer.stoss = true; warte = 1.5 } }
        }
        g.schritt(1 / 60); zt += 1 / 60
        if g.gefangen != fang { fang = g.gefangen; dauer.append(zt - letzte); letzte = zt; arten[g.natur.tiere[g.getragen!].art, default: 0] += 1 }
    }
    print("\(art.name): \(g.gefangen) Fänge bei \(g.versuche) Stößen in 10 min, \(arten.map { "\($0.key) \($0.value)" }), Energie \(g.energie)")
    pruefe(g.gefangen >= 12 && Float(g.gefangen) / Float(max(1, g.versuche)) > 0.6, "Jagd ist gut machbar (\(Int(Float(g.gefangen) / Float(max(1, g.versuche)) * 100)) % Erfolg)"); pruefe(Float(g.gefangen) / Float(max(1, g.versuche)) < 0.995, "aber nicht geschenkt")
}
// Zielanflug auf Beute aus jeder Richtung, Hoehe und Lage, auch aus dem Ruetteln: nie umkreisen
do {
    var laengste: Float = 0, schlecht = 0, zahl = 0
    for v0: Float in [0.1, 8, 16] { for h: Float in [3, 8, 20, 45] { for d: Float in [0, 3, 8, 20, 50] { for a in 0..<8 {
        var f = Flug(pos: V3(5150, w.hoehe(5150, 3250) + h, -3250), kurs: 0.3); f.v = v0; if v0 < 1 { f.ruetteln = 1 }; let wi = Float(a) * .pi / 4, x = 5150 + sin(wi) * d, n = 3250 + cos(wi) * d, z = V3(x, w.hoehe(x, n) + 0.02, -n); f.fuehrung = .beute(z); var t: Float = 0
        while laenge(z - f.fang) > 0.42 && t < 9 { f.schritt(1 / 80, Steuer(), .raufuss, w, tag: 0, kraft: 1); t += 1 / 80 }; laengste = max(laengste, t); zahl += 1; if t > 7 { schlecht += 1 } } } } }
    pruefe(schlecht == 0, "Zielanflug: \(zahl) Faelle, laengster \(laengste) s, \(schlecht) gescheitert")
}
// Stoss-Taste dauerhaft gehalten und daneben gegriffen: der Vogel darf nicht in den Boden stuerzen
for fps: Float in [30, 60, 120] {
    let g = Spiel(welt: w, art: .raufuss); g.lauf.stunde = 9.5; var t: Float = 0, leer = 0, alt = Lage.flug, st = Steuer()
    while t < 240 {
        st = Steuer(); if g.fokus == nil, !g.stoesst, g.getragen == nil { g.fokusWechseln() }; let takt = t.truncatingRemainder(dividingBy: 7); st.stoss = takt > 1 && takt < 6.5; st.ruettel = takt < 0.9 && g.getragen == nil
        if g.flug.lage == .boden, g.getragen == nil { g.ansitzOderStart() }; if g.hoeheUeberGrund < 14, !st.stoss { st.schlag = true; st.y = -0.3 }
        g.steuer = st; let n = max(1, Int((1 / fps / 0.0125).rounded(.up))); for _ in 0..<n { g.schritt(1 / fps / Float(n)); if g.flug.lage == .boden, alt == .flug, g.getragen == nil { leer += 1 }; alt = g.flug.lage }; t += 1 / fps
    }
    pruefe(leer == 0 && g.gefangen > 8, "\(Int(fps)) fps, Taste gehalten: \(leer) Abstuerze, \(g.gefangen) Faenge bei \(g.versuche) Stoessen")
}
// Eule am Tag: offen sitzen -> Kraehen; gut versteckt -> Ruhe und Zeitsprung
do {
    let g = Spiel(welt: w, art: .waldkauz); g.lauf.stunde = 11; g.sitze = { p, _ in [p + V3(10, -5, 10)] }; g.laub = { _ in 0.1 }; g.ansitzOderStart(); for _ in 0..<(60 * 60) { g.schritt(1 / 60) }
    pruefe(g.flug.lage == .ansitz, "Eule landet"); pruefe(g.gehasst, "offen sitzende Eule wird gehasst"); print("  hassende Kraehen:", g.natur.tiere.filter { $0.tun == .hasst }.count); g.ueberspringen(); pruefe(g.lauf.stunde < 14, "kein Zeitsprung ohne Versteck")
    g.laub = { _ in 0.9 }; g.deckung = 0.9; for _ in 0..<(60 * 20) { g.schritt(1 / 60) }; pruefe(!g.gehasst, "im dichten Laub geben die Kraehen auf")
    g.raffen(true); pruefe(g.lauf.raffung > 1, "Zeitraffer laeuft"); for _ in 0..<(60 * 40) { g.schritt(1 / 60) }; pruefe(g.lauf.raffung == 1 && g.lauf.stunde > 20, "Zeitraffer endet in der Daemmerung um \(g.lauf.uhr)")
    g.lauf.stunde = 8; g.ueberspringen(); pruefe(abs(g.lauf.stunde - 20.7) < 0.01, "Sprung zur Abenddaemmerung")
}
// Alle Tiere kommen vor und bleiben in der Welt
do {
    let W = [Weide(vieh: .kuh, zahl: 6, ecken: [SIMD2(5100, 3200), SIMD2(5200, 3200), SIMD2(5200, 3300), SIMD2(5100, 3300)], mitte: SIMD2(5150, 3250), r: 71)]
    for h: Float in [10, 23] { let g = Spiel(welt: w, weiden: W); g.lauf.stunde = h; var da = Set<TierArt>(), kuehe = 0; for i in 0..<(60 * 240) { g.steuer = Steuer(x: 0.15, schlag: g.hoeheUeberGrund < 30); g.schritt(1 / 60); if i % 60 == 0 { for t in g.natur.tiere where t.aktiv { da.insert(t.art); if t.art == .kuh { kuehe += 1; if !W[0].enthaelt(t.x, t.n) { pruefe(false, "Kuh ausserhalb") } }; if !t.x.isFinite || !t.y.isFinite || t.y < w.hoehe(t.x, t.n) - 0.2 { pruefe(false, "\(t.art) \(t.tun) bei \(t.ort)") } } } }; print("\(Int(h)) Uhr:", da.map { "\($0)" }.sorted().joined(separator: " ")); pruefe(kuehe > 20, "Kuehe auf der Weide gesehen (\(kuehe))") }
}
print(fehler == 0 ? "ALLES OK" : "\(fehler) FEHLER")
