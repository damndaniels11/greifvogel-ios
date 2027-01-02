import Foundation
#if canImport(Glibc)
import Glibc
#endif
setvbuf(stdout, nil, _IONBF, 0)
// Rechentest des Spielkerns ohne Grafik. Argument 1: Ordner mit den entpackten Rohdaten, Argument 2: Teil
let r = "/tmp/roh/", teil = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "alles"
func datei(_ n: String) -> Data { try! Data(contentsOf: URL(fileURLWithPath: r + n + ".bin")) }
let w = Welt(hoehe: datei("hoehe"), land: datei("land"))
w.bauten = Bauten(datei("bau")); w.gebaeude = Gebaeude(datei("haus"), fein: w.bauten!.fein)
var fehler = 0
func pruefe(_ b: Bool, _ t: String) { if !b { print("FEHLER", t); fehler += 1 } else if teil != "kurz" { print("OK  ", t) } }
func z1(_ x: Float) -> String { String(format: "%.1f", x) }
/// Alle Baeume als Sitz- und Schlafplaetze, in einem 32-m-Raster
struct Baum { let x, n, h: Float }
var raster: [Int: [Baum]] = [:]
do {
    var l = Leser(datei("baum")); let cnt = l.feld(UInt32.self, 44 * 32), N = Int(cnt.reduce(0, +)), x = l.feld(UInt16.self, N), n = l.feld(UInt16.self, N), a = l.feld(UInt8.self, N), s = l.feld(UInt8.self, N)
    for i in 0..<N { let b = Baum(x: Float(x[i]) / 5, n: Float(n[i]) / 5, h: [18, 20, 22, 7, 3, 20, 16, 12][Int(a[i]) % 8] * Float(s[i]) / 100); raster[Int(b.n / 32) * 1000 + Int(b.x / 32), default: []].append(b) }
    print("Baeume \(N), Dachflaechen \(w.gebaeude!.flaechen)")
}
func sitze(_ p: V3, _ r: Float) -> [Sitz] {
    var a: [Sitz] = []; let n = -p.z
    for j in Int(max(0, n - r) / 32)...Int((n + r) / 32) { for i in Int(max(0, p.x - r) / 32)...Int((p.x + r) / 32) { for b in raster[j * 1000 + i] ?? [] where (b.x - p.x) * (b.x - p.x) + (b.n - n) * (b.n - n) < r * r { a.append(Sitz(p: V3(b.x + 1.2, w.hoehe(b.x, b.n) + b.h * 0.85, -b.n), kurs: 1.5)); a.append(Sitz(p: V3(b.x - 1.4, w.hoehe(b.x, b.n) + b.h * 0.6, -b.n), kurs: 4.6)) } } }
    return a + (w.bauten?.sitze(p, r) ?? [])
}
func spiel(_ a: Art, _ std: Float) -> Spiel { let g = Spiel(welt: w, art: a); g.sitze = sitze; g.natur.baumSitze = { p, r in sitze(p, r).filter { $0.ort == .ast } }; g.natur.ansitze = sitze; g.laub = { _ in 0.8 }; g.lauf.stunde = std; g.wetter = Wetter(); g.wetter.setze(.heiter); return g }

if teil == "alles" || teil == "gang" {
    let B = w.bauten!; print("Stege \(B.stege.count), Luken \(B.luken.count), Kaesten \(B.kaesten.count), feine Felder \(B.fein.count)"); pruefe(B.luken.count >= 8, "Kirchtuerme mit offener Luke und Eulenkasten: \(B.luken.count)")
    func setze(_ g: Spiel, _ p: V3, _ o: Sitz.Ort, _ k: Float) { g.flug.pos = p + V3(0, g.art.steh, 0); g.flug.lage = o == .boden ? .boden : .ansitz; g.flug.v = 0; g.flug.kurs = k; g.sitzt = o; g.gang = Gang() }
    func laufe(_ g: Spiel, _ w: SIMD2<Float>, _ s: Float) { for _ in 0..<Int(s * 80) { g.steuer.gang = w; g.schritt(1 / 80) } ; g.steuer.gang = .zero }
    // Wiese
    let g = spiel(Art.mit("schleiereule"), 12); let b0 = V3(5150, w.hoehe(5150, 3250), -3250); setze(g, b0, .boden, 0); laufe(g, [1, 0], 4); let d = g.flug.pos - b0; pruefe(d.x > 1.5 && abs(d.z) < 0.5 && g.flug.lage == .boden, "Wiese: \(d.x) m nach Osten, \(d.z) quer"); pruefe(abs(g.flug.pos.y - g.art.steh - w.hoehe(g.flug.pos.x, -g.flug.pos.z)) < 0.05, "Fuesse am Boden")
    // Turmsims: rundherum, nie durch die Wand, nie herunter
    for (i, l) in B.luken.prefix(7).enumerated() {
        let turm = B.sitze(l.aussen, 16).filter { $0.ort == .turm && abs($0.p.y - l.aussen.y) > 2 && $0.p.y < l.aussen.y }.first!
        for w0 in 0..<8 { setze(g, turm.p, .turm, 0); let a = Float(w0) * .pi / 4; laufe(g, [sin(a), cos(a)], 6); let e = g.flug.pos - turm.p; if abs(e.y - g.art.steh) > 0.06 && w0 < 99 { print("  Turm \(i) Richtung \(w0): Hoehe \(e.y - g.art.steh) lage \(g.flug.lage) sitzt \(g.sitzt) weg \(laenge(V3(e.x, 0, e.z)))") } }
        // Einmal ganz herum
        setze(g, turm.p, .turm, 0); var weg: Float = 0, alt = g.flug.pos, ecken: Set<Int> = []; let rund = B.sitze(turm.p, 12).filter { abs($0.p.y - turm.p.y) < 0.02 }.map { $0.p }, m = rund.reduce(V3(0, 0, 0), +) / Float(rund.count); for q in 0..<(80 * 60) { let z = g.flug.pos - m, t = atan2(z.x, -z.z); g.steuer.gang = [cos(t), -sin(t)]; g.schritt(1 / 80); weg += laenge(g.flug.pos - alt); alt = g.flug.pos; ecken.insert(Int((t + .pi) / (.pi / 2))) }; g.steuer.gang = .zero; pruefe(ecken.count >= 4 && abs(g.flug.pos.y - g.art.steh - turm.p.y) < 0.3, "Turm \(i): \(weg) m gelaufen, Seiten \(ecken.count), Hoehe \(g.flug.pos.y - g.art.steh - turm.p.y)")
        // Von der Luke zum Kasten
        setze(g, l.aussen, .turm, 0); let r = -l.hinaus; laufe(g, [r.x, -r.z], 2.5); pruefe(B.luke(g.flug.pos) != nil, "Turm \(i): durch die Luke hinein, \(laenge(g.flug.pos - V3(0, g.art.steh, 0) - l.innen)) m, Hoehe \(g.flug.pos.y - g.art.steh - l.innen.y)")
        for _ in 0..<(80 * 10) { let z = norm(V3(l.brett.x - g.flug.pos.x, 0, l.brett.z - g.flug.pos.z)); g.steuer.gang = [z.x, -z.z]; g.schritt(1 / 80); if g.sitzt == .kasten, laenge(g.flug.pos - V3(0, g.art.steh, 0) - l.brett) < 0.3 { break } }; g.steuer.gang = .zero; pruefe(g.sitzt == .kasten, "Turm \(i): am Eulenkasten, Abstand \(laenge(g.flug.pos - V3(0, g.art.steh, 0) - l.brett)), sitzt \(g.sitzt), Guete \(g.brutGuete(g.flug.pos))")
        g.starten(); for _ in 0..<(80 * 5) { g.schritt(1 / 80) }; pruefe(B.luke(g.flug.pos) == nil && g.flug.lage == .flug, "Turm \(i): wieder heraus, \(laenge(g.flug.pos - l.aussen)) m entfernt")
        // Anflug von draussen in den Kasten
        g.flug.pos = l.aussen + l.hinaus * 40 + V3(6, 5, 0); let hin = -l.hinaus; g.flug.kurs = atan2(hin.x, -hin.z); g.flug.v = 8; g.flug.lage = .flug; g.landen(B.kaesten.min { laenge($0.p - l.brett) < laenge($1.p - l.brett) }!); var zeit: Float = 0; while g.flug.lage == .flug, zeit < 30 { g.schritt(1 / 80); zeit += 1 / 80 }; pruefe(g.sitzt == .kasten && g.flug.lage == .ansitz, "Turm \(i): Landung im Kasten nach \(zeit) s, sitzt \(g.sitzt)")
    }
    // Scheune: Balken, Huepfer aufs Stroh
    let sch = B.naechste(V3(5150, 0, -3250), 9000)!; let bal = B.sitze(sch.kasten, 12).first { $0.ort == .scheune }!; setze(g, bal.p, .scheune, 0); laufe(g, [-sch.e.y, sch.e.x], 4); print("  Balken:", g.flug.pos - bal.p, g.sitzt, g.flug.lage); pruefe(g.flug.pos.y > bal.p.y, "Scheune: bleibt auf dem Balken")
    // Funkmast und Aussichtsturm
    for (n, q, h) in [("Mast", SIMD2<Float>(6637, 3664), Float(45)), ("Aussicht", SIMD2(6639, 3684), 8)] { let p = B.sitze(V3(q.x, w.hoehe(q.x, q.y) + h, -q.y), 6).first!; var runter = 0; for w0 in 0..<8 { setze(g, p.p, p.ort, 0); let a = Float(w0) * .pi / 4; laufe(g, [sin(a), cos(a)], 5); let e = g.flug.pos - p.p - V3(0, g.art.steh, 0); if e.y < -1.0 { runter += 1 }; print("  \(n) \(w0):", e, g.sitzt) }; pruefe(runter > 0, "\(n): vom Gelaender auf die Buehne gehuepft (\(runter) von 8)") }
    let f = spiel(Art.mit("wanderfalke"), 12), ka = B.kaesten.filter { $0.ort == .falken }; pruefe(ka.count == 2, "Falkenkasten: \(ka.count) Plaetze"); setze(f, ka[0].p, .falken, 0); pruefe(f.brutGuete(f.flug.pos).wert > 0.9, "Falkenkasten ist ein guter Brutplatz")
    // Ast
    print("gang fertig")
}
if teil == "alles" || teil == "reviere" {
    let g = spiel(Art.mit("schleiereule"), 22); g.schritt(1 / 60); let rv = g.natur.reviere!; var zahl: [String: Int] = [:]; for b in rv.bewohner { zahl[b.art, default: 0] += 1 }; print(zahl.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
    pruefe(zahl["uhu"] == 4, "Vier Uhus: \(zahl["uhu"] ?? 0)"); for b in rv.bewohner where b.art == "uhu" && b.weib { print("  Uhu-Paar bei", b.heim.p, "Hang", w.hoehe(b.heim.p.x, -b.heim.p.z)) }
    let u = spiel(Art.mit("uhu"), 22); u.schritt(1 / 60); pruefe(u.natur.reviere!.zahl("uhu") == 2, "Als Uhu: nur das andere Paar, der eigene Partner kommt ueber die Balz")
    // Eine Runde durchs Revier: wie viele Greife trifft man, tags und nachts?
    for (art, std) in [("maeusebussard", Float(11)), ("uhu", 23)] { let g = spiel(Art.mit(art), std); var gesehen: Set<Int> = [], arten: [String: Int] = [:], tun: [String: Int] = [:], aktiv: [Int] = []
        for s in 0..<(60 * 240) { let t = Float(s) / 60; g.flug.pos = V3(5150 + sin(t * 0.026) * 1700, 0, -3250 - (1 - cos(t * 0.026)) * 900); g.flug.pos.y = w.hoehe(g.flug.pos.x, -g.flug.pos.z) + 60; g.flug.lage = .flug; g.flug.v = 12; g.lauf.stunde = std; g.energie = 1; g.schritt(1 / 60)
            if s % 60 == 0 { var n = 0; for i in g.natur.greifSlots { let t = g.natur.tiere[i]; if t.aktiv { n += 1; tun["\(t.tun)", default: 0] += 1; if laenge(t.ort - g.flug.pos) < 500, let b = t.bewohner, gesehen.insert(b).inserted { arten[t.vogel!, default: 0] += 1 } }; if t.aktiv, t.y < w.hoehe(t.x, t.n) - 0.2 { print("  unter dem Boden", t.vogel!, t.tun) } }; aktiv.append(n) } }
        print("  \(art): nah gesehen \(arten.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")); aktiv im Mittel \(aktiv.reduce(0, +) / aktiv.count), Taetigkeit \(tun)"); pruefe(!gesehen.isEmpty, "\(art): Greife unterwegs") }
    // Uhu-Angriffe: Schleiereule fliegt nachts am Uhu-Brutplatz herum
    for weich in [false, true] { var start = 0, treffer = 0, ende = 0; for k in 0..<6 { let g = spiel(Art.mit("schleiereule"), 23.5), u = g.natur; g.schritt(1 / 60); let h = u.reviere!.bewohner.first { $0.art == "uhu" }!.heim.p; u.greifUhr = -99; g.flug.pos = h + V3(60, 30, 40); u.uhuRuhe = 0; g.schritt(1 / 60); let ui = u.reviere!.bewohner.firstIndex { $0.art == "uhu" }!, i = u.greifSlots.first { u.tiere[$0].vogel == "uhu" && u.tiere[$0].aktiv } ?? u.greifSlots[0]; do { u.tiere[i].vogel = "uhu"; u.tiere[i].bewohner = ui; u.tiere[i].aktiv = true; u.tiere[i].x = g.flug.pos.x + 150; u.tiere[i].n = -g.flug.pos.z; u.tiere[i].y = g.flug.pos.y; u.tiere[i].tun = .kreist; u.tiere[i].bau = (u.tiere[i].x, u.tiere[i].n) }; var t: Float = 0; while t < 240 { g.lauf.stunde = 23.5; g.energie = max(g.energie, 0.3); let a = g.angreifer; g.steuer.x = a != nil && weich ? (Int(t / 0.9) % 2 == 0 ? 1 : -1) : 0.25; g.steuer.schlag = true; if g.flug.pos.y > w.hoehe(g.flug.pos.x, -g.flug.pos.z) + 40 { g.steuer.y = 0.3 } else { g.steuer.y = 0 }; if laenge(V3(g.flug.pos.x - h.x, 0, g.flug.pos.z - h.z)) > 500 { g.flug.kurs = atan2(h.x - g.flug.pos.x, -(h.z - g.flug.pos.z)) }; let e0 = g.energie; g.schritt(1 / 60); if g.energie < e0 - 0.2 { treffer += 1 }; t += 1 / 60; _ = k }; start += u.angriffe; ende += u.angriffEnde; treffer += g.geschlagen }
        print("  Uhu, \(weich ? "mit Haken" : "geradeaus"): \(start) Angriffe, \(treffer) Treffer, \(ende) abgewehrt in 24 min"); if !weich { pruefe(start > 0, "Der Uhu greift an") } }
}
if teil == "alles" || teil == "flug" {
    let hb = w.hoehe(5500, 4000); pruefe(hb > 100 && hb < 150, "Brenig liegt auf \(hb) m"); print("Sandgrube: Rand \(w.hoehe(6214, 3600)) Sohle \(w.hoehe(6214, 3758))")
    for art in Art.alle {
        func lauf(_ sek: Float, _ start: Flug, _ s: Steuer, tag: Float = 0) -> Flug { var f = start; var t: Float = 0; while t < sek { f.schritt(1 / 60, s, art, w, tag: tag, kraft: 1); t += 1 / 60 }; return f }
        var s0 = Flug(pos: V3(5150, w.hoehe(5150, 3250) + 250, -3250), kurs: 0.5); s0.v = art.vMin + 4; s0.steh = art.steh
        var zeile = art.name.padding(toLength: 16, withPad: " ", startingAt: 0)
        let f1 = lauf(12, s0, Steuer()), gz = f1.v / max(0.01, (s0.pos.y - f1.pos.y) / 12); zeile += " Gleiten \(z1(f1.v)) GZ \(z1(gz))"; if f1.v < art.vMin || gz < 5 || gz > 24 { pruefe(false, art.name + " Gleiten v \(f1.v) Gleitzahl \(gz)") }
        let f2 = lauf(8, s0, Steuer(x: 0, y: -0.35, schlag: true)), st = (f2.pos.y - s0.pos.y) / 8; zeile += " Steigen \(z1(st))"; if st < 0.9 { pruefe(false, art.name + " Steigen \(st)") }
        let f2b = lauf(40, s0, Steuer(schlag: true)), hh = (f2b.pos.y - s0.pos.y) / 40; zeile += " Reise \(z1(f2b.v))/\(z1(art.vReise)) (\(z1(hh)) m/s)"; if hh < -0.1 || abs(f2b.v - art.vReise) > art.vReise * 0.22 { pruefe(false, art.name + " Reise v \(f2b.v) statt \(art.vReise), Hoehe \(hh)") }
        var hoch = s0; hoch.pos.y += 500; var c = hoch, t: Float = 0, vm: Float = 0, tief: Float = 0; while t < (art.stossart == .falten ? 9 : 4) { c.schritt(1 / 60, Steuer(x: 0, y: art.stossart == .falten ? 0.6 : art.stossart == .kippen ? 0.6 : 0, stoss: true), art, w, tag: 0, kraft: 1); t += 1 / 60; if c.v > vm { vm = c.v; tief = hoch.pos.y - c.pos.y } }
        zeile += " Stoss \(Int(vm * 3.6)) km/h nach \(Int(tief)) m"; if vm < (art.stossart == .falten ? min(art.vStoss * 0.68, 60) : art.vReise * 1.18) { pruefe(false, art.name + " Stoss nur \(vm) m/s") }
        // Abfangen aus dem Stoss bei gehaltener Taste
        var ab = s0; for _ in 0..<1500 { ab.schritt(1 / 60, Steuer(stoss: true), art, w, tag: 0, kraft: 1); if ab.lage != .flug { break } }; if ab.lage != .flug { pruefe(false, art.name + " stuerzt bei gehaltener Taste in den Boden") }
        c = s0; t = 0; while abs(c.kurs - s0.kurs) < 3.0 && t < 8 { c.schritt(1 / 60, Steuer(x: 1, schlag: true), art, w, tag: 0, kraft: 1); t += 1 / 60 }; zeile += " Wende \(z1(t)) s"; if t > (art.masse > 3 ? 4.6 : 3) { pruefe(false, art.name + " Kehrtwende \(t) s") }
        if art.ruettelt { let h1 = lauf(1.2, s0, Steuer(ruettel: true)), h2 = lauf(6, h1, Steuer(ruettel: true)), drift = laenge(h2.pos - h1.pos); if drift > 1.6 { pruefe(false, art.name + " Ruetteln driftet \(drift)") }; let h3 = lauf(1.5, h2, Steuer()); if h3.v < art.vMin { pruefe(false, art.name + " kommt nicht aus dem Ruetteln") } }
        for (x, n) in [(Float(5150), Float(3250)), (4900, 3300), (5600, 3500)] {
            var b = Flug(pos: V3(x, w.hoehe(x, n) + art.steh + 0.01, -n), kurs: 1); b.steh = art.steh; b.lage = .boden; b.abheben(art); var hm: Float = 0, unten = false
            for i in 0..<300 { b.schritt(1 / 60, Steuer(), art, w, tag: 0, kraft: 1); hm = max(hm, b.pos.y - w.hoehe(b.pos.x, -b.pos.z)); if i > 10, b.lage != .flug { unten = true } }
            if hm < 4 || unten { pruefe(false, art.name + " hebt schlecht ab: \(hm) m") }; let b2 = lauf(20, b, Steuer()); if b2.lage != .flug { pruefe(false, art.name + " bleibt nicht in der Luft") }
        }
        for d: Float in [12, 40, 70] { for dh: Float in [-20, -5, 8] { var l = s0; let z = l.pos + V3(sin(l.kurs + 0.8) * d, dh, -cos(l.kurs + 0.8) * d); l.fuehrung = .landen(z); var t: Float = 0; while laenge(l.pos - z) > 0.12 && t < 20 { l.schritt(1 / 60, Steuer(), art, w, tag: 0, kraft: 1); t += 1 / 60 }; if t > 15 { pruefe(false, art.name + " Landeanflug \(d)/\(dh): \(t) s") } } }
        print(zeile)
    }
}

/// Ein mittelmaessiger Spieler: lenkt von Hand auf die markierte Beute zu, mit Traegheit und ungenauem Daumen
func jage(_ art: Art, _ std: Float, _ sek: Float, genau: Float = 1, start: V3? = nil) -> (fang: Int, versuch: Int, arten: [TierArt: Int], energie: Float, runter: Int) {
    let g = spiel(art, std); if let s = start { g.flug.pos = s }; var t: Float = 0, arten: [TierArt: Int] = [:], fang = 0, x: Float = 0, y: Float = 0, runter = 0, z = Zufall(5), zitter: Float = 0, hatte: Float = 0
    while t < sek {
        let f = g.flug, dt: Float = 1 / 60; var s = Steuer(), zx: Float = 0, zy: Float = 0
        if Int(t * 60) % 20 == 0 { zitter = z.f(-0.14, 0.14) * genau }
        if f.lage != .flug { if g.getragen == nil { g.starten() } }
        else if g.getragen != nil { let p = V3(f.pos.x + sin(f.kurs) * 25, 0, f.pos.z - cos(f.kurs) * 25), h = w.hoehe(p.x, -p.z); if f.fuehrung == nil, w.boden(p.x, -p.z) != .wasser { g.landen(V3(p.x, h, p.z)) } else if f.fuehrung == nil { s.schlag = true; zx = 0.5 } }
        else if let i = g.fokus {
            let b = g.natur.tiere[i], d = b.ort + V3(sin(b.blick), 0, -cos(b.blick)) * b.tempo * min(1.2, laenge(b.ort - f.fang) / max(6, f.v)) - f.fang, e = winkel(atan2(d.x, -d.z) - f.kurs), flach = (d.x * d.x + d.z * d.z).squareRoot(), nick = atan2(d.y, max(flach, 0.5))
            zx = klemme(e * 1.7, -1, 1) + zitter; let soll = abs(e) > 1.1 ? 0.05 : nick; zy = klemme(-(soll - (-0.05)) * 1.05 - (soll - f.gamma) * 0.4, -1, 1) + zitter * 0.6
            s.schlag = d.y > -2 || f.v < art.vMin + 3 || (flach > 40 && f.v < art.vReise * 0.9); s.stoss = abs(e) < 0.35 && (art.stossart == .falten ? nick < -0.5 : flach < 60 && nick < 0.1); hatte += dt; if hatte > 22 { hatte = 0; g.fokus = nil }
        } else {
            hatte = 0; if Int(t * 60) % 30 == 0, !g.entdeckt.isEmpty { g.fokusWechseln() }
            let hoch: Float = art.vStoss > 55 && art.masse < 3 ? 70 : art.stossart == .kippen ? 9 : 22; s.schlag = g.hoeheUeberGrund < hoch * 1.1; zy = klemme((g.hoeheUeberGrund - hoch) * 0.03, -0.4, 0.4); zx = sin(t * 0.13) * 0.35
            if art.beute.first == .fisch { let m = V3(9430, 0, -5760), d = m - f.pos; if laenge(V3(d.x, 0, d.z)) > 160 { zx = klemme(winkel(atan2(d.x, -d.z) - f.kurs), -1, 1) } }
        }
        x += (zx - x) * min(1, dt * 7); y += (zy - y) * min(1, dt * 7); s.x = klemme(x, -1, 1); s.y = klemme(y, -1, 1); g.steuer = s; let vor = g.flug.lage; g.schritt(dt); t += dt
        if vor == .flug, g.flug.lage == .boden, g.getragen == nil { runter += 1 }
        if g.gefangen != fang { fang = g.gefangen; if let i = g.getragen { arten[g.natur.tiere[i].art, default: 0] += 1 } else { arten[.libelle, default: 0] += 1 } }
    }
    return (g.gefangen, g.versuche, arten, g.energie, runter)
}
if teil == "alles" || teil == "jagd" {
    print("--- Jagd von Hand, 8 min")
    for a in Art.alle { let e = jage(a, a.nachtaktiv ? 23 : 10, 480); print(a.name.padding(toLength: 16, withPad: " ", startingAt: 0), "\(e.fang) Faenge / \(e.versuch) Zugriffe, \(e.arten.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: " ")), Energie \(Int(e.energie * 100)) %, Bodenberuehrung \(e.runter)"); if e.fang < (a.masse > 2 ? 0 : 3) { pruefe(false, a.name + " faengt zu wenig") } }
}
if teil == "alles" || teil == "hatz" {
    // Verfolgung in der Luft: 40 m hinter einem auffliegenden Vogel, nur mit Schlag und Lenken
    print("--- Verfolgungsjagd")
    for a in Art.alle where ["falke", "habicht", "sperber", "merlin"].contains(where: { a.id.contains($0) }) { var zeile = a.name + ":"
        for b in a.beute where Tierdaten.alle[b]!.fliegt > 0 { var treffer = 0, zeit: Float = 0, n = 0
            for lauf in 0..<12 { let g = spiel(a, 11); for _ in 0..<60 { g.steuer = Steuer(schlag: true); g.schritt(1 / 60) }; guard let i = g.natur.tiere.firstIndex(where: { $0.art == b }) else { continue }; n += 1
                let f = g.flug, w0 = f.kurs + Float(lauf) * 0.1 - 0.5; var t = g.natur.tiere[i]; t.x = f.pos.x + sin(w0) * 40; t.n = -f.pos.z + cos(w0) * 40; t.y = f.pos.y; t.blick = w0; t.tun = .fliegt; t.aktiv = true; t.gruppe = 0; t.gesehen = 1; t.tempo = Tierdaten.alle[b]!.fliegt; t.schlag = 1; t.ziel = V3(t.x + sin(w0) * 600, 0, -(t.n + cos(w0) * 600)); t.bau = (t.x, t.n); t.zeit = 1; g.natur.tiere[i] = t; g.fokus = i; var s: Float = 0
                while s < 25, g.gefangen == 0 { let q = g.natur.tiere[i], d = q.ort - g.flug.fang, e = winkel(atan2(d.x, -d.z) - g.flug.kurs), L = (d.x * d.x + d.z * d.z).squareRoot(); g.steuer = Steuer(x: klemme(e * 2.0, -1, 1), y: klemme(-(atan2(d.y, max(L, 1)) - 0.03) * 1.2, -1, 1), schlag: true); g.schritt(1 / 60); s += 1 / 60 }
                if g.gefangen > 0 { treffer += 1; zeit += s } }
            zeile += " \(b) \(treffer)/\(n) nach \(z1(zeit / Float(max(1, treffer)))) s"; if treffer * 10 < n * 6 { pruefe(false, "\(a.name) holt \(b) nicht ein") } }
        print(zeile) }
}
if teil == "alles" || teil == "hatz" {
    // Im Sprint dicht ueber dem Boden darf der Vogel nicht von selbst nach oben abdrehen
    let welt = spiel(Art.mit("habicht"), 11).welt; for id in ["habicht", "sperber", "merlin", "sperlingskauz"] { for y: Float in [0, 0.25, -0.25] {
        let a = Art.mit(id); var f = Flug(pos: V3(5066, welt.hoehe(5066, 3000) + 2.4, -3000), kurs: 0.0), hoch: Float = 0, tief: Float = 99; f.v = a.vReise
        for _ in 0..<420 { f.schritt(1 / 120, Steuer(y: y, schlag: false, stoss: true), a, welt, tag: 1, kraft: 1); let h = f.pos.y - welt.hoehe(f.pos.x, -f.pos.z); hoch = max(hoch, h); tief = min(tief, h) }
        pruefe((y < 0 || hoch < 4.5) && tief > 0.3, "\(a.name) Sprint mit Stick \(y): \(Int(hoch * 10)) bis \(Int(tief * 10)) dm ueber Grund, \(Int(f.v * 3.6)) km/h")
    } }
}
if teil == "alles" || teil == "uhu" {
    // Schlafende Voegel bei Nacht: sitzen sie in Baeumen, und kann der Uhu sie greifen?
    let g = spiel(.uhu, 23); for _ in 0..<(60 * 60) { g.steuer = Steuer(x: 0.1, schlag: g.hoeheUeberGrund < 30); g.schritt(1 / 60) }
    let sch = g.natur.tiere.filter { $0.aktiv && $0.tun == .schlaeft }; var n: [TierArt: Int] = [:]; for t in sch { n[t.art, default: 0] += 1 }; print("Schlafend um 23 Uhr:", n.map { "\($0.key) \($0.value)" }.sorted())
    pruefe(n[.taube, default: 0] > 3, "Tauben schlafen im Baum"); pruefe(n[.sgreif, default: 0] > 1, "Greife am Schlafplatz: \(sch.compactMap { $0.vogel })"); pruefe(sch.allSatisfy { $0.vogel != nil || $0.y > w.hoehe($0.x, $0.n) + 3 }, "alle sitzen hoch im Baum"); print("Igel aktiv:", g.natur.tiere.filter { $0.aktiv && $0.art == .igel }.count)
    let wach = g.natur.tiere.filter { $0.aktiv && [.taube, .kraehe].contains($0.art) && $0.tun != .schlaeft }.count; print("noch wache Tauben und Kraehen:", wach)
    // Direkter Anflug auf einen Schlafbaum: leise gleitend und laut schlagend
    for laut in [false, true] { var erfolg = 0, auf = 0, ges = 0; for t0 in sch where t0.art != .igel { guard let i = g.natur.tiere.firstIndex(where: { $0.id == t0.id }) else { continue }
        let h = spiel(.uhu, 23); h.natur.tiere = g.natur.tiere; ges += 1; let p = t0.ort, wi = t0.blick + 1; h.flug.pos = p + V3(sin(wi) * 45, 5, -cos(wi) * 45); h.flug.kurs = wi + .pi; h.flug.v = 11; var t: Float = 0
        while t < 8, h.gefangen == 0 { let d = h.natur.tiere[i].ort - h.flug.fang, e = winkel(atan2(d.x, -d.z) - h.flug.kurs); h.steuer = Steuer(x: klemme(e * 2, -1, 1), y: klemme(-atan2(d.y, max(1, (d.x * d.x + d.z * d.z).squareRoot())) * 1.1 - 0.05, -1, 1), schlag: laut); h.schritt(1 / 60); t += 1 / 60; if h.natur.tiere[i].tun == .fliegt { auf += 1; break } }; if h.gefangen > 0 { erfolg += 1 } }
        print(laut ? "laut" : "leise", "\(erfolg) von \(ges) gegriffen, \(auf) aufgeflogen") }
}
if teil == "alles" || teil == "balz" {
    print("--- Balz aller Arten, drei Tage")
    for a in Art.alle {
        let g = spiel(a, a.nachtaktiv ? 23 : 10); var t: Float = 0, schritte: [String] = [], alt = -1, warte: Float = 0, naechste: Float = 999, start = laenge(g.balz.vogel.pos - g.flug.pos)
        if start < 450 { pruefe(false, a.name + ": Partnerin anfangs nur \(start) m entfernt"); start = 0 }
        while t < 900, !g.balz.gepaart {
            let b = g.balz, f = g.flug; var s = Steuer(); warte -= 1 / 60; if b.tag * 10 + b.schritt != alt { alt = b.tag * 10 + b.schritt; schritte.append("\(Int(t))s \(b.stand)") }
            if b.ruht { g.lauf.tage += 1 }; if t < 60 { naechste = min(naechste, laenge(b.vogel.pos - f.pos)) }
            func hin(_ p: V3, _ h: Float) { let d = p - f.pos; s.x = klemme(winkel(atan2(d.x, -d.z) - f.kurs) * 1.4, -1, 1); s.y = klemme((f.pos.y - p.y - h) * 0.05, -0.6, 0.5); s.schlag = f.pos.y < p.y + h + 4 }
            if f.lage != .flug { if case .sitzen? = b.jetzt { if laenge(b.vogel.pos - f.pos) > 14 { g.starten() } } else if case .uebergabe(false)? = b.jetzt { if b.bereit(g) { b.uebergeben(g) } else if b.uebergabe == nil, g.getragen == nil { g.starten() } } else { g.starten() } }
            else { switch b.jetzt {
                case .ruf?: hin(b.vogel.pos, 0); if warte < 0 { g.rufen(); warte = 10 }
                case .kreisen?: hin(b.vogel.pos, 0)
                case .wellen?: hin(b.vogel.pos, 10); let p = t.truncatingRemainder(dividingBy: 4.5); if p < 2 { s.y = 0.7; s.schlag = false } else { s.y = -0.8; s.schlag = true }
                case .klatschen?: hin(b.vogel.pos, 0); if laenge(b.vogel.pos - f.pos) < 180, warte < 0 { b.klatsche(g); warte = 2 }
                case .steil?: if warte < -12 { warte = 4 }; hin(b.vogel.pos, 60); if warte > 0 { s.stoss = true; s.y = 0.6; s.schlag = false }
                case .sitzen?: if case .sitzt(let p) = b.modus, f.fuehrung == nil { g.landen(Sitz(p: p + V3(4, -a.steh, 4))) } else { hin(b.vogel.pos, 10) }
                case .uebergabe(let luft)?:
                    if g.getragen == nil, b.uebergabe == nil { let i = g.natur.tiere.firstIndex { a.beute.contains($0.art) && $0.aktiv && Tierdaten.alle[$0.art]!.kg <= a.traglast && $0.art != .libelle } ?? 0; g.natur.tiere[i].tun = .gefangen; g.getragen = i }
                    if luft { hin(b.vogel.pos, 2); if b.bereit(g) { b.uebergeben(g) } } else if case .sitzt(let p) = b.modus, f.fuehrung == nil { g.landen(Sitz(p: p + V3(9, -a.steh, 6))) } else { hin(b.vogel.pos, 10) }
                case nil: break } }
            g.steuer = s; g.schritt(1 / 60); t += 1 / 60
        }
        print(a.name.padding(toLength: 16, withPad: " ", startingAt: 0), "Start \(Int(start)) m, erste Minute mindestens \(Int(naechste)) m |", schritte.joined(separator: " | ")); if !g.balz.gepaart { pruefe(false, a.name + " findet keinen Partner, haengt bei \(g.balz.stand) Modus \(g.balz.modus)") }; if naechste < 30 { pruefe(false, a.name + " Partnerin kommt sofort zu nah: \(naechste)") }
    }
}
if teil == "alles" || teil == "tag" {
    for art in [Art.bussard, .waldkauz] { var tf = Flug(pos: V3(w.thermik.max { $0.w < $1.w }!.x + 20, 0, 0), kurs: 0); let th = w.thermik.max { $0.w < $1.w }!; tf.pos = V3(th.x + 20, w.hoehe(th.x, th.n) + 90, -th.n); let h0 = tf.pos.y; for _ in 0..<3600 { tf.schritt(1 / 60, Steuer(x: 0.30), art, w, tag: 1, kraft: 1) }; print("Thermik 60 s \(art.name): \(tf.pos.y - h0) m") }
    var tl = Tageslauf(); tl.stunde = tl.aufgang; pruefe(abs(tl.sonne.y) < 0.03, "Sonnenaufgang \(tl.uhr)"); tl.stunde = tl.untergang; pruefe(abs(tl.sonne.y) < 0.03, "Sonnenuntergang \(tl.uhr)")
    let g = spiel(.waldkauz, 11); g.laub = { _ in 0.1 }; let p = sitze(g.flug.pos, 60).min { laenge($0.p - g.flug.pos) < laenge($1.p - g.flug.pos) }!; g.landen(p); for _ in 0..<(60 * 60) { g.schritt(1 / 60) }
    pruefe(g.flug.lage == .ansitz, "Eule landet im Baum"); pruefe(g.gehasst, "offen sitzende Eule wird gehasst"); g.ueberspringen(); pruefe(g.lauf.stunde < 14, "kein Zeitsprung ohne Versteck")
    g.laub = { _ in 0.9 }; g.deckung = 0.9; for _ in 0..<(60 * 20) { g.schritt(1 / 60) }; pruefe(!g.gehasst, "im dichten Laub geben die Kraehen auf"); g.raffen(true); for _ in 0..<(60 * 40) { g.schritt(1 / 60) }; pruefe(g.lauf.raffung == 1 && g.lauf.stunde > 20, "Zeitraffer endet um \(g.lauf.uhr)")
    // Landen ueberall in der Sandgrube: der Vogel steht auf den Dreiecken des Gelaendes, auch am Steilhang
    do { var schlimm: Float = 0, n = 0, z = Zufall(8); for _ in 0..<160 { let x = z.f(6230, 6860), no = z.f(3390, 3870), g = spiel(.mit("turmfalke"), 11); let ziel = V3(x, w.hoehe(x, no), -no); g.flug.pos = ziel + V3(z.f(-40, 40), 25, z.f(-40, 40)); g.landen(ziel); for _ in 0..<(60 * 10) { g.schritt(1 / 60); let f = g.flug.pos, u = f.y - g.art.steh - w.hoehe(f.x, -f.z); schlimm = min(schlimm, u); if g.flug.lage != .flug { break } }; if g.flug.lage == .boden { n += 1 } }; pruefe(schlimm > -0.05 && n > 150, "Sandgrube: \(n) von 160 Landungen, tiefster Stand \(schlimm) m") }
    // Schleiereule fliegt durch das Tor in die Scheune, sitzt am Kasten und kommt wieder heraus; Falken landen am Kirchturm
    do { var gut = 0, raus = 0, n = 0; for s in w.bauten!.scheunen.prefix(40) { let g = spiel(.mit("schleiereule"), 22); g.flug.pos = s.achse(30, 9) + V3(12, 0, 9); g.flug.kurs = 1; n += 1; g.landen(Sitz(p: s.kasten, kurs: atan2(s.e.x, s.e.y), ort: .kasten)); var wand = false; for _ in 0..<(60 * 14) { g.schritt(1 / 60); let p = g.flug.pos; if g.flug.lage == .flug, w.innen(p.x, -p.z, p.y) { wand = true }; if g.flug.lage != .flug { break } }; if g.flug.lage == .ansitz, g.sitzt == .kasten, !wand, g.brutGuete(g.flug.pos).wert > 0.99 { gut += 1 }; g.starten(); for _ in 0..<(60 * 8) { g.steuer = Steuer(y: -0.2, schlag: true); g.schritt(1 / 60) }; if g.flug.lage == .flug, !s.drin(g.flug.pos) { raus += 1 } }; pruefe(gut * 20 >= n * 17 && raus == n, "Scheune: \(gut) von \(n) Landungen am Eulenkasten durch das Tor, \(raus) Abfluege") }
    do { let t = w.bauten!.sitze(V3(5500, 130, -4000), 1500).filter { $0.ort == .turm && $0.kurs != nil }; var gut = 0; for q in t.prefix(40) { let g = spiel(.mit("turmfalke"), 11); g.flug.pos = q.p + V3(sin(q.kurs!) * 30, 6, -cos(q.kurs!) * 30); g.landen(q); for _ in 0..<(60 * 10) { g.schritt(1 / 60) }; if g.flug.lage == .ansitz, g.sitzt == .turm, laenge(g.flug.pos - q.p) < 0.4 { gut += 1 } }; pruefe(t.count > 30 && gut == min(40, t.count), "Kirchtuerme: \(t.count) Plaetze im Umkreis, \(gut) Landungen") }
    // Landen auf einem Dach
    for (x, n) in [(Float(5480), Float(4020)), (5500, 4100), (7600, 4300)] { var q: V3? = nil; for i in 0..<400 { let a = x + Float(i % 20) * 4, b = n + Float(i / 20) * 4; if let d = w.gebaeude!.dach(a, b), d > w.hoehe(a, b) + 4 { q = V3(a, d, -b); break } }; guard let z = q else { continue }
        let g = spiel(.mit("turmfalke"), 11); g.flug.pos = z + V3(40, 15, 20); g.landen(z); for _ in 0..<(60 * 12) { g.schritt(1 / 60) }; pruefe(g.flug.lage == .ansitz && laenge(g.flug.pos - z) < 1, "Landung auf dem Dach in \(z.y - w.hoehe(z.x, -z.z)) m Hoehe"); let bq = g.brutGuete(g.flug.pos); pruefe(bq.wert > 0.45, "Brutplatz am Haus: " + bq.text); g.starten(); for _ in 0..<180 { g.schritt(1 / 60) }; pruefe(g.flug.lage == .flug, "Abflug vom Dach") }
    let u = Spiel(welt: w, art: .uhu); var best: (Float, V3) = (0, V3(0, 0, 0)); for i in 0..<60 { for j in 0..<60 { let x = 5900 + Float(i) * 10, n = 3450 + Float(j) * 10, p = V3(x, w.hoehe(x, n) + 0.25, -n), q = u.brutGuete(p).wert; if q > best.0 { best = (q, p) } } }; pruefe(best.0 > 0.45, "Uhu findet in der Sandgrube einen Brutplatz (\(best.0) bei \(best.1))")
    // Jede Art findet irgendwo einen Brutplatz
    for a in Art.alle where !["waldkauz", "steinkauz", "raufusskauz", "sperlingskauz", "habichtskauz"].contains(a.id) { let s = Spiel(welt: w, art: a); var b: Float = 0, zahl = 0, z = Zufall(3); for _ in 0..<6000 { let x = z.f(400, 10600), n = z.f(400, 7600), gr = w.hoehe(x, n); var y = gr; if let d = w.gebaeude!.dach(x, n) { y = d } else if [.wald, .gebuesch, .obst].contains(w.boden(x, n)) { y += w.boden(x, n) == .obst ? 5 : 16 }; let q = s.brutGuete(V3(x, y + a.steh, -n)).wert; b = max(b, q); if q > 0.45 { zahl += 1 } }; if zahl == 0 { pruefe(false, a.name + " findet keinen Brutplatz, best \(b)") } else { print("Brutplaetze \(a.name): \(zahl) von 6000, best \(b)") } }
}
if teil == "alles" || teil == "tiere" {
    let W = Weide.lies(datei("zaun")).filter { $0.zahl > 0 }.sorted { let a = $0.mitte - SIMD2(5150, 3250), b = $1.mitte - SIMD2(5150, 3250); return (a * a).sum() < (b * b).sum() }; print("Weiden \(W.count), naechste \(W[0].mitte)")
    for h: Float in [10, 23] { let g = Spiel(welt: w, weiden: W); g.sitze = sitze; g.natur.baumSitze = sitze; g.lauf.stunde = h; var da: [TierArt: Int] = [:], schlecht = 0; let t0 = Date(); for i in 0..<(60 * 240) { g.steuer = Steuer(x: 0.15, schlag: g.hoeheUeberGrund < 30); g.schritt(1 / 60); if i % 60 == 0 { for t in g.natur.tiere where t.aktiv { da[t.art, default: 0] += 1; if !t.x.isFinite || !t.y.isFinite || t.y < w.hoehe(t.x, t.n) - 0.25 { schlecht += 1; if schlecht < 4 { print("\(t.art) \(t.tun) bei \(t.ort) Boden \(w.hoehe(t.x, t.n))") } } } } }
        print("\(Int(h)) Uhr:", da.map { "\($0.key) \($0.value / 240)" }.sorted().joined(separator: ", ")); pruefe(schlecht == 0, "kein Tier unter der Erde (\(schlecht))"); print("Rechenzeit je Bild: \(Date().timeIntervalSince(t0) / Double(60 * 240) * 1000) ms") }
}
if teil == "alles" || teil == "nest" {
    /// Landet an einem Platz und wartet, bis der Vogel sitzt
    func lande(_ g: Spiel, _ s: Sitz) -> Bool { if g.flug.lage != .flug { g.steuer = Steuer(); g.starten(); for _ in 0..<90 { g.schritt(1 / 60) } }; g.flug.pos = s.p + V3(14, 7, 9); g.landen(s); for _ in 0..<(60 * 12) { g.schritt(1 / 60); if g.flug.lage != .flug { return true } }; return false }
    /// Gleitet auf ein Ziel am Boden zu, bis der Vogel von selbst zugreift
    func hol(_ g: Spiel, _ i: Int) { let t = g.natur.tiere[i].ort; g.flug.pos = t + V3(0, 5, 18); g.flug.kurs = 0; g.flug.gamma = -0.2; g.flug.v = g.art.vReise * 0.8; for _ in 0..<(60 * 4) { let d = t - g.flug.pos; g.steuer = Steuer(y: klemme((g.flug.gamma - atan2(d.y, max(1, -d.z))) * 2.5, -1, 1)); g.schritt(1 / 60); if g.getragen != nil { break } }; g.steuer = Steuer() }
    for a in Art.alle { guard let plan = Bauplan.alle[a.id] else { continue }
        let g = spiel(a, 11), m = V3(5900, w.hoehe(5900, 2500), -2500), feld = V3(5150, w.hoehe(5150, 3250), -3250), boden = a.brut == .acker || a.brut == .roehricht
        let aeste = sitze(m, 90).filter { $0.ort == .ast }, platz = boden ? Sitz(p: feld, ort: .boden) : aeste[0]; g.nest = Nest(ort: platz.p, art: a, alt: false); var wege = 0, z = Zufall(5)
        while let n = g.nest, !n.fertig, wege < 20 { let b = n.braucht!; wege += 1
            if b == .ast || b == .gruen { if lande(g, aeste[1 + Int(z.f(0, Float(aeste.count) - 1.1))]) { g.sammeln(); for _ in 0..<150 { g.schritt(1 / 60) } } }
            else if b == .halm { let x = feld.x + z.f(10, 40), q = feld.z + z.f(10, 40); if lande(g, Sitz(p: V3(x, w.hoehe(x, -q), q), ort: .boden)) { g.sammeln(); for _ in 0..<150 { g.schritt(1 / 60) } } }
            else { if g.flug.lage != .flug { g.starten(); for _ in 0..<60 { g.schritt(1 / 60) } }; g.flug.pos = feld + V3(0, 25, 0); for _ in 0..<(60 * 6) { g.schritt(1 / 60) }; if let i = g.natur.tiere.indices.first(where: { g.natur.tiere[$0].art == b && g.natur.tiere[$0].aktiv }) { hol(g, i) } }
            guard let i = g.getragen, g.natur.tiere[i].art == b else { continue }; let vor = n.teile; if lande(g, platz) { for _ in 0..<150 { g.schritt(1 / 60) } }; if n.teile == vor { print(a.name, "am Nest nicht verbaut", g.flug.lage, laenge(g.flug.pos - n.ort)) } }
        pruefe(g.nest!.fertig && wege <= plan.summe + 4, "\(a.name) baut sein Nest: \(plan.summe) Teile, \(wege) Wege") }
    for id in ["wanderfalke", "uhu", "turmfalke"] { let g = spiel(.mit(id), 11); _ = lande(g, sitze(g.flug.pos, 80)[0]); g.nest = Nest(ort: g.flug.pos - V3(0, g.art.steh, 0), art: g.art, alt: false); for _ in 0..<4 { g.sammeln(); for _ in 0..<160 { g.schritt(1 / 60) } }; pruefe(g.nest!.fertig, "\(g.art.name) scharrt die Mulde") }
    // Wespe verfolgen, Nest finden, ausgraben
    do { var gut = 0, waben = 0, sek: [Float] = []; for k in 0..<12 { let g = spiel(.mit("wespenbussard"), 11); g.flug.pos.x += Float(k) * 30; for _ in 0..<120 { g.flug.pos.y = w.hoehe(g.flug.pos.x, -g.flug.pos.z) + 30; g.schritt(1 / 60) }; var t: Float = 0, ende: V3? = nil, id = -1
            while t < 90, ende == nil { let T = g.natur.tiere; if id < 0 || !T.contains(where: { $0.id == id && $0.aktiv }) { id = T.first { $0.art == .wespe && $0.aktiv && $0.tun == .fliegt && $0.gruppe == 1 }?.id ?? -1 }; if let q = T.first(where: { $0.id == id }) { g.flug.pos = q.ort + V3(0, 6, 6); if q.tun == .imBau { ende = q.ort } }; g.schritt(1 / 60); t += 1 / 60 }
            if let e = ende, let i = g.natur.nester.first(where: { laenge($0.1 - e) < 1 })?.0 { gut += 1; sek.append(t); hol(g, i); for _ in 0..<(60 * 15) { g.schritt(1 / 60) }; if let q = g.getragen, g.natur.tiere[q].art == .wabe { waben += 1 } } }
        pruefe(gut >= 10 && waben >= 9, "Wespenbussard: \(gut) von 12 Nestern durch Verfolgen gefunden (im Mittel \(z1(sek.reduce(0, +) / Float(max(1, sek.count)))) s), \(waben) ausgegraben") }
}

if teil == "alles" || teil == "verkehr" {
    let t0 = Date(), netz = Strassennetz(datei("strassen")); print("Wege \(netz.kanten.count), Kreuzungen \(netz.knoten.count), Spuren fuer Autos \(netz.auto.count), fuer Trecker \(netz.trecker.count), \(z1(Float(Date().timeIntervalSince(t0)))) s")
    pruefe(netz.auto.count > 2500, "Strassennetz haengt zusammen")
    for (name, x, n, h) in [("Brenig", 5900, 4300, 16), ("Bornheim Ort", 7300, 4700, 10), ("Wald", 3600, 1700, 15), ("Brenig nachts", 5900, 4300, 2)] as [(String, Float, Float, Float)] {
        let v = Verkehr(netz: netz, welt: w, saat: UInt64(x)); var auto = 0, leute = 0, trecker = 0, feld = 0, schluss = 0, stand: Float = 0, sprung = 0, weg: Float = 0, drift = 0, schlecht = 0, mess = 0, alt: [Int: V2] = [:], altK: [Int: Float] = [:], vsum: Float = 0, neu = Set<Int>(), zeit = 0.0, maxStand: Float = 0, ort = V2(x, n)
        for s in 0..<(600 * 30) {
            ort = V2(x + 150 * sin(Float(s) * 0.0005), n); let a = Date(); v.schritt(1 / 30, mitte: V3(ort.x, 150, -ort.y), stunde: h); zeit += Date().timeIntervalSince(a)
            let F = v.fahrten.filter { $0.aktiv }; for f in F {
                neu.insert(f.id); if let o = alt[f.id] { let d = laenge(f.vorn - o); if d > max(0.25, f.v / 30 * 2.2) { sprung += 1; if sprung < 6 { print("     Sprung", f.art, d, f.v, laenge(f.rest)) } }; weg += d; if let k = altK[f.id] { var q = abs(f.kurs - k); if q > .pi { q = 2 * .pi - q }; if q > 0.35, f.art != .mensch { drift += 1 } } }; alt[f.id] = f.vorn; altK[f.id] = f.kurs }
            if s % 60 == 0 { mess += 1; for f in F { switch f.art { case .auto: auto += 1; vsum += f.v; case .mensch: leute += 1; case .trecker: if f.eigen == nil { trecker += 1 } else { feld += 1 } }; if f.wartet > 0 { stand += 1; maxStand = max(maxStand, f.wartet) } }
                let A = F.filter { $0.art != .mensch }; for i in A.indices { for j in A.indices where j > i { let p = (A[i].vorn + A[i].hinten) * 0.5, q = (A[j].vorn + A[j].hinten) * 0.5; if laenge(p - q) < 1.6 { schluss += 1 } } }
                for f in A where f.eigen == nil { if w.gebaeude!.dach(f.vorn.x, f.vorn.y) != nil { schlecht += 1 } } }
        }
        let m = Float(mess); print("   \(name) \(Int(h)) Uhr: Autos \(z1(Float(auto) / m)) (im Mittel \(z1(vsum / Float(max(1, auto)) * 3.6)) km/h), Leute \(z1(Float(leute) / m)), Trecker \(z1(Float(trecker) / m)) + im Feld \(z1(Float(feld) / m)), parkend \(v.parkt.count), stehen \(z1(stand / m)) laengstens \(z1(maxStand)) s, ineinander \(schluss), Spruenge \(sprung), Ruck \(drift), im Haus \(schlecht), \(z1(Float(zeit / 18000 * 1e6))) us je Bild")
        pruefe(sprung == 0, "\(name): niemand springt (\(sprung))"); pruefe(schluss < mess / 20 + 2, "\(name): keine Autos ineinander (\(schluss) von \(mess) Blicken)"); pruefe(maxStand < 60, "\(name): kein Stau ohne Ende")
        if h == 2 { pruefe(Float(auto) / m < 6 && leute < mess && trecker + feld == 0, "nachts ist es ruhig") } else if name == "Wald" { pruefe(Float(leute) / m < 8, "im Wald nur wenige Spaziergaenger") } else { pruefe(Float(auto) / m > 6 && Float(leute) / m > 3, "\(name): es ist etwas los") }
    }
}
print(fehler == 0 ? "ALLES OK" : "\(fehler) FEHLER")

if teil == "alles" || teil == "leben" {
    print("--- Brut, Aufzucht, Funde, Depots")
    func baumplatz(_ g: Spiel) -> V3 { let l = sitze(V3(5900, w.hoehe(5900, 2500) + 9, -2500), 60).filter { $0.ort == .ast }; return l[l.count / 2].p }
    for a in Art.alle where CommandLine.arguments.count > 2 || ["turmfalke", "waldkauz"].contains(a.id) {
        for futter in [true, false] {
            let g = spiel(a, a.nachtaktiv ? 22 : 9); let d = Brutdaten.alle[a.id]!; g.lauf.jahrtag = max(d.von + 2, 1); g.mausstart = 1; g.balz.verpaare(); var p = a.brut == .acker || a.brut == .roehricht ? V3(5150, w.hoehe(5150, 3250), -3250) : baumplatz(g); p.y += 0.02
            g.nest = Nest(ort: p, art: a, alt: false, teile: 99, mulde: 1); let o = p + V3(0, a.steh, 0); func ans() { g.flug = Flug(pos: o, kurs: 1); g.flug.steh = a.steh; g.flug.lage = .ansitz; g.flug.v = 0; g.sitzt = .ast }
            var gelegt = 0, schlupf = 0, maxAlter: Float = 0, mahlzeiten = 0, ticks = 0, fl = 0, ast = false; ans()
            for schritt in 0..<(80 * 60 * 200) {
                ticks = schritt; if g.familie == nil, schritt > 80 * 60 { break }; let f = g.familie; gelegt = max(gelegt, f?.eier ?? 0); schlupf = max(schlupf, f?.jungen.count ?? 0); maxAlter = max(maxAlter, f?.alter ?? 0); if f?.jungen.contains(where: { $0.wo == .ast }) ?? false { ast = true }; fl = max(fl, f?.jungen.filter { $0.wo == .fliegt }.count ?? 0)
                // Der Spieler ist am Nest, fuettert bei Hunger und schlaeft sonst mit Zeitraffer
                if futter, g.getragen == nil, let f = f, f.jungen.isEmpty ? f.satt < 0.5 : f.hunger > 0.45, let i = g.natur.tiere.firstIndex(where: { $0.art == (a.masse > 0.6 ? .ratte : a.id == "fischadler" ? .fisch : .feldmaus) }) { g.lauf.raffung = 1; ans(); g.natur.tiere[i].aktiv = true; g.greife(i); mahlzeiten += 1 }
                if !futter { g.flug.pos = V3(p.x + 300, w.hoehe(p.x + 300, -p.z) + 30, p.z) ; g.flug.lage = .ansitz } else if g.getragen == nil { g.lauf.raffung = 30; g.gehasst = false; g.hassen = 0 } else { g.lauf.raffung = 1 }
                g.energie = 0.8; g.flug.v = 0; if g.flug.lage == .flug { ans() }; g.schritt(0.05); if g.chronik.bruten > 0 { break }
                if !futter, schritt > 80 * 60 * 90 { break }
            }
            if futter { pruefe(gelegt > 0 && schlupf > 0 && g.chronik.ausgeflogen > 0, "\(a.name): \(gelegt) Eier, \(schlupf) geschluepft, \(g.chronik.ausgeflogen) ausgeflogen, \(mahlzeiten) Mahlzeiten, \(Int(maxAlter)) Tage, fluegge \(fl), Ast \(ast), Spieltage \(g.lauf.tage), Datum \(g.lauf.datum)") } else { pruefe(g.chronik.ausgeflogen < gelegt || g.familie != nil, "\(a.name) ohne Futter: \(g.chronik.ausgeflogen) ausgeflogen, \(g.familie?.stand ?? "vorbei") \(g.meldung)") }
            _ = ticks
        }
    }
    // Speichern und Laden
    let g = spiel(Art.mit("turmfalke"), 9); g.balz.verpaare(); g.nest = Nest(ort: V3(5150, 120, -3250), art: g.art, alt: false, teile: 0, mulde: 1); g.schritt(0.02); for _ in 0..<4000 { g.lauf.raffung = 45; g.schritt(0.05) }; let b = try! JSONEncoder().encode(g.spielstand), z = try! JSONDecoder().decode(Spielstand.self, from: b); let h = spiel(Art.mit("turmfalke"), 9); h.spielstand = z; pruefe(h.familie?.eier == g.familie?.eier && h.balz.gepaart && h.nest?.fertig == true, "Spielstand: \(b.count) Byte, \(h.familie?.stand ?? "-")")
    // Funde: eine Stunde ueber dem Revier, im Sommer
    for (id, tag) in [("maeusebussard", Float(200)), ("waldkauz", 200), ("maeusebussard", 20)] { let k = spiel(Art.mit(id), 12); k.lauf.jahrtag = tag; var l: [String] = []; for q in 0..<12 { k.flug.pos = V3(3000 + Float(q) * 500, 200, -2600); for _ in 0..<80 { k.flug.pos.y = 200; k.flug.v = 12; k.schritt(0.05) }; for f in k.funde { if case .feder(let n) = f.was { l.append("\(f.art) \(n)") } else if case .gewoelle(let m) = f.was { l.append("\(f.art): \(Spiel.liste(m))") } } }; print("Funde Tag \(Int(tag)):", Set(l).count, l.prefix(5)); if tag == 200 { pruefe(l.count > 2, "Funde im Sommer") }
        if let f = k.funde.first { k.flug.pos = f.ort + V3(0, k.art.steh, 0); k.flug.lage = .boden; k.flug.v = 0; k.schritt(0.02); print("   ", k.meldung); pruefe(k.chronik.federn.count + k.chronik.gewoelle.count > 0, "aufgelesen") } }
    // Depot, Gewoelle, Mauser
    let q = spiel(Art.mit("steinkauz"), 23); q.lauf.jahrtag = 200; let s = baumplatz(q); q.flug = Flug(pos: s + V3(0, q.art.steh, 0), kurs: 0); q.flug.steh = q.art.steh; q.flug.lage = .ansitz; q.sitzt = .ast; let m = q.natur.tiere.firstIndex { $0.art == .feldmaus }!; q.greife(m); pruefe(q.kannVerstecken, "kann verstecken"); q.verstecken(); pruefe(q.depots.count == 1 && q.getragen == nil, "versteckt"); q.schritt(0.02); pruefe(q.depotNah != nil, "Depot in Reichweite"); q.depotHolen(); pruefe(q.getragen != nil, "geholt: \(q.meldung)")
    for _ in 0..<(80 * 60) { q.schritt(1 / 60); if q.getragen == nil { break } }; pruefe(q.magen.values.reduce(0, +) == 1, "gefressen"); for _ in 0..<(60 * 700) { q.schritt(1 / 60); if q.gespieen > 0 { break } }; pruefe(q.gespieen == 1, "Gewoelle: \(q.meldung)"); print("Mauser:", q.chronik.federn.keys.sorted())
    // Zug
    let v = spiel(Art.mit("baumfalke"), 11); v.lauf.jahrtag = 262; v.schritt(0.02); pruefe(v.zugunruhe, "Zugunruhe im September"); v.ziehen(); v.schritt(0.02); pruefe(v.lauf.jahrtag == 118 && v.lauf.jahr == 1 && v.flug.pos.y > 100, v.meldung); let wi = spiel(Art.mit("maeusebussard"), 11); wi.lauf.jahrtag = 10; for _ in 0..<600 { wi.schritt(0.05) }; pruefe(!wi.natur.tiere.contains { $0.aktiv && [.schwalbe, .libelle, .igel, .kroete].contains($0.art) }, "im Winter keine Schwalben, Libellen, Igel, Kroeten")
}
if teil == "alles" || teil == "leben" || teil == "diebe" {
    // Diebe: ein Turmfalke frisst offen am Boden, ein Rotmilan kreist in der Naehe
    var geklaut = 0; for lauf in 0..<12 { let k = spiel(Art.mit("turmfalke"), 12); k.flug.pos = V3(5150, w.hoehe(5150, 3250) + k.art.steh, -3250); k.flug.lage = .boden; k.flug.v = 0; k.schritt(0.02); for _ in 0..<(40 + lauf) { k.schritt(0.05) }; guard let sl = k.natur.greifSlots.first(where: { k.natur.tiere[$0].aktiv }) else { continue }; k.natur.tiere[sl].vogel = "rotmilan"; k.natur.tiere[sl].tun = .kreist; k.natur.tiere[sl].x = 5250; k.natur.tiere[sl].n = 3300; k.natur.tiere[sl].y = w.hoehe(5250, 3300) + 40
        let i = k.natur.tiere.firstIndex { $0.art == .star }!; k.greife(i); for _ in 0..<2000 { k.schritt(0.025); if teil == "diebe", lauf == 0, Int.random(in: 0..<40) == 0 { print(k.mahl.map { ($0.rupf, $0.frass) } as Any, k.natur.dieb as Any, k.deckung, k.geborgen, k.meldung) }; if k.meldung.contains("abgejagt") { geklaut += 1; break } } }; print("Beute abgejagt in \(geklaut) von 12"); pruefe(geklaut > 1, "Diebe kommen")
}
if teil == "leben" { print(fehler == 0 ? "ALLES OK" : "\(fehler) FEHLER") }
