import Foundation
#if canImport(Glibc)
import Glibc
#endif
let r = "/tmp/roh/"
let w = Welt(hoehe: try! Data(contentsOf: URL(fileURLWithPath: r + "hoehe.bin")), land: try! Data(contentsOf: URL(fileURLWithPath: r + "land.bin")))
func pruefe(_ b: Bool, _ t: String) { print(b ? "OK  " : "FEHLER", t) }
let hb = w.hoehe(5500, 4000); pruefe(hb > 100 && hb < 150, "Brenig liegt auf \(hb) m")
pruefe(w.hoehe(10600, 7000) < 60, "Rheinebene \(w.hoehe(10600, 7000)) m")
var a = [Boden: Int](); for x in stride(from: Float(0), to: 11000, by: 50) { for n in stride(from: Float(0), to: 8000, by: 50) { a[w.boden(x, n), default: 0] += 1 } }; print(a)
func lauf(_ sek: Float, _ start: Flug, _ s: Steuer, tag: Float = 0) -> Flug { var f = start; var t: Float = 0; while t < sek { f.schritt(1 / 60, s, .raufuss, w, tag: tag, kraft: 1); t += 1 / 60 }; return f }
let s0 = Flug(pos: V3(5150, w.hoehe(5150, 3250) + 200, -3250), kurs: 0.5)
let f1 = lauf(10, s0, Steuer()); print("Gleiten: v \(f1.v) Sinken \((s0.pos.y - f1.pos.y) / 10) m/s, Gleitzahl \(f1.v / max(0.01, (s0.pos.y - f1.pos.y) / 10))"); pruefe(f1.v > 8 && f1.v < 15, "Gleittempo")
let f2 = lauf(8, s0, Steuer(x: 0, y: -0.35, schlag: true)); print("Schlagflug: v \(f2.v) Steigen \((f2.pos.y - s0.pos.y) / 8)"); pruefe(f2.pos.y > s0.pos.y + 6, "steigt im Schlagflug")
let f2b = lauf(40, s0, Steuer(x: 0, y: 0, schlag: true)); print("Reiseflug ohne Stick: v \(f2b.v) Steigen \((f2b.pos.y - s0.pos.y) / 40)"); pruefe(f2b.pos.y > s0.pos.y + 2 && f2b.v > 9.5 && f2b.v < 19, "Schlagen haelt die Hoehe")
let f3 = lauf(4, s0, Steuer(x: 0, y: 0.6, stoss: true)); print("Stoss: v \(f3.v) gamma \(f3.gamma) Hoehenverlust \(s0.pos.y - f3.pos.y)"); pruefe(f3.v > 18, "Sturzflug wird schnell")
let f4 = lauf(6, s0, Steuer(x: 1)); print("Kurve: Kursaenderung \((f4.kurs - s0.kurs) * 57.3)° in 6 s, v \(f4.v), Last \(f4.last)"); pruefe(f4.kurs > s0.kurs + 1.5, "dreht")
let f5 = lauf(6, s0, Steuer(ruettel: true)); print("Ruetteln: v \(f5.v) Hoehe \(f5.pos.y - s0.pos.y)"); pruefe(abs(f5.pos.y - s0.pos.y) < 6, "steht in der Luft")
let f6 = lauf(20, s0, Steuer(x: 0, y: -1)); pruefe(f6.v > 4 && f6.v.isFinite, "Ueberziehen bleibt stabil v \(f6.v)")
let t = w.thermik.max { $0.w < $1.w }!; var tf = Flug(pos: V3(t.x + 40, w.hoehe(t.x, t.n) + 90, -t.n), kurs: 0); let h0 = tf.pos.y; for _ in 0..<3600 { tf.schritt(1 / 60, Steuer(x: 0.62), .raufuss, w, tag: 1, kraft: 1) }; print("Thermik 60 s: \(tf.pos.y - h0) m")
// Bot jagt: anfliegen, zustossen, fressen
let g = Spiel(welt: w); var zt: Float = 0; var fang = 0
while zt < 600 {
    let f = g.flug
    if f.lage != .flug { if g.getragen == nil { g.flug.abheben() } }
    else if let m = g.maeuse.filter({ $0.aktiv && $0.tun != .imBau && $0.tun != .gefangen }).min(by: { hypotf($0.x - f.pos.x, $0.n + f.pos.z) < hypotf($1.x - f.pos.x, $1.n + f.pos.z) }), g.getragen == nil {
        let dx = m.x - f.pos.x, dn = m.n + f.pos.z, d = hypotf(dx, dn), ag = g.hoeheUeberGrund; var e = atan2(dx, dn) - f.kurs; while e > .pi { e -= 2 * .pi }; while e < -.pi { e += 2 * .pi }
        let w0 = atan2(ag, max(d, 0.5)); g.steuer = Steuer(x: klemme(e * 2.2, -1, 1)); if ag < 25 && d > 60 { g.steuer.schlag = true; g.steuer.y = -0.5 } else if abs(e) < 0.35 && w0 > 0.42 && ag < 70 { g.steuer.stoss = true; g.steuer.y = klemme((w0 - 0.55) * 2.0, -0.4, 1) } else { g.steuer.y = klemme((w0 - 0.10) * 0.8, -0.2, 0.7) }
    } else { g.steuer = Steuer(x: 0, y: 0.5) }
    g.schritt(1 / 60); zt += 1 / 60; if g.gefangen != fang { fang = g.gefangen; print("  Fang \(fang) nach \(Int(zt)) s, Energie \(g.energie)") }
}
print("Bot: \(g.gefangen) Maeuse, \(g.versuche) Fehlversuche, Energie \(g.energie), Ziele \(g.ziele.map { $0.fertig })"); pruefe(g.gefangen > 0 && g.flug.pos.y.isFinite, "Jagd funktioniert")
print(g.horstGuete(V3(5320, 0, -2860)))
