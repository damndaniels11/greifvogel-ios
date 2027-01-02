import UIKit
import Metal
import simd

/// Eine Tiergestalt: je Bewegung eine Folge von Koerperlagen, zwischen denen die Grafikkarte weich mischt
final class Tiergestalt {
    private struct TierEcke { var x: Int16, y: Int16, z: Int16, nx: Int8, nz: Int8 }
    let name: String; private(set) var clips: [(erstes: Int, zahl: Int)] = []; let ecken: MTLBuffer, uv: MTLBuffer, farbe: MTLBuffer, folge: MTLBuffer, zahl: Int, eckZahl: Int, massstab: Float, tafel: MTLTexture
    /// Nummer der Folge mit den haengenden Lagen erlegter Beute; die naechste zeigt sie liegend
    private(set) var schlaff: Int? = nil
    /// Vereinfachte Form fuer die Ferne: dieselben Ecken, nur wenige davon
    let folgeFern: MTLBuffer, zahlFern: Int, gross: Float
    private static func grob(_ p: [V3], _ i: [UInt32]) -> ([UInt32], Float) {
        var lo = V3(repeating: 1e9), hi = V3(repeating: -1e9); for q in p { lo = pointwiseMin(lo, q); hi = pointwiseMax(hi, q) }; let L = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z); if i.count < 1500 { return (i, L) }; let c = L / 26; var fach: [SIMD3<Int32>: UInt32] = [:], steht = [UInt32](repeating: 0, count: p.count)
        for (k, q) in p.enumerated() { let f = (q - lo) / c, s = SIMD3<Int32>(Int32(f.x), Int32(f.y), Int32(f.z)); if let a = fach[s] { steht[k] = a } else { fach[s] = UInt32(k); steht[k] = UInt32(k) } }
        var r: [UInt32] = [], k = 0; while k < i.count { let a = steht[Int(i[k])], b = steht[Int(i[k + 1])], d = steht[Int(i[k + 2])]; if a != b, b != d, a != d { r += [a, b, d] }; k += 3 }; return (r, L)
    }
    private static var weiss: MTLTexture = { let w = [UInt8](repeating: 255, count: 64); return w.withUnsafeBytes { Grafik.textur($0.baseAddress!, 4, 4, .rgba8Unorm_srgb, 4) } }()
    private static func lege(_ a: [Float]) -> MTLBuffer { let b = Grafik.puffer(a.count * 4); a.withUnsafeBytes { b.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }; return b }
    private static func okta(_ n: V3) -> (Int8, Int8) { let s = abs(n.x) + abs(n.y) + abs(n.z) + 1e-9; var x = n.x / s, z = n.z / s; if n.y < 0 { let a = x, b = z; x = (1 - abs(b)) * (a >= 0 ? 1 : -1); z = (1 - abs(a)) * (b >= 0 ? 1 : -1) }; return (Int8(klemme(x * 127, -127, 127)), Int8(klemme(z * 127, -127, 127))) }
    init(_ l: inout Leser) {
        func text(_ l: inout Leser) -> String { let n = l.u32(), b = l.feld(UInt8.self, 24); return String(decoding: b[0..<n], as: UTF8.self) }
        name = text(&l); let tex = text(&l), nv = l.u32(), ni = l.u32(), nc = l.u32(), sk = l.feld(Float.self, 1)[0], bilder = (0..<nc).map { _ in l.u32() }, idx = l.feld(UInt32.self, ni), weld = l.feld(UInt32.self, nv); var u = l.feld(Float.self, nv * 2); let col = l.feld(Float.self, nv * 3); for k in 0..<nv { u[k * 2 + 1] = 1 - u[k * 2 + 1] }
        eckZahl = nv; zahl = ni; massstab = sk; uv = Tiergestalt.lege(u); farbe = Tiergestalt.lege(col); folge = Grafik.folge(idx); tafel = tex.isEmpty ? Tiergestalt.weiss : tex.hasSuffix("_flug") ? Grafik.bild("t_" + tex, "png") : Grafik.bild("t_" + tex); let alle = bilder.reduce(0, +), nw = Int(weld.max() ?? 0) + 1
        var lagen: [[V3]] = (0..<alle).map { _ in let q = l.feld(Int16.self, nv * 3); return (0..<nv).map { V3(Float(q[$0 * 3]), Float(q[$0 * 3 + 1]), Float(q[$0 * 3 + 2])) * sk } }; var b0 = 0; for n in bilder { clips.append((b0, n)); b0 += n }
        let cl = clips; if let tot = Schlaff.lagen(name, { c in lagen[cl[c < 0 ? cl.count - 1 : min(c, cl.count - 1)].erstes] }) { schlaff = clips.count; clips.append((b0, Schlaff.bilder)); clips.append((b0 + Schlaff.bilder, 1)); lagen += tot }
        // Fahrzeuge bekommen eine zweite Folge mit rollenden Raedern
        if let r = Fahrwerk.rollt(name, lagen[0]) { clips.append((lagen.count, r.count)); lagen += r }
        let (fern, L) = Tiergestalt.grob(lagen[0], idx); ecken = Grafik.puffer(lagen.count * nv * 8); Tiergestalt.schreibe(lagen, idx, weld, nw, sk, ecken)
        folgeFern = Grafik.folge(fern); zahlFern = fern.count; gross = L
    }
    /// Lagen mit Normalen in den Grafikspeicher; `weld` verbindet Ecken, die nur wegen der Textur doppelt sind
    private static func schreibe(_ lagen: [[V3]], _ idx: [UInt32], _ weld: [UInt32], _ nw: Int, _ sk: Float, _ ziel: MTLBuffer) {
        let nv = weld.count, e = ziel.contents().bindMemory(to: TierEcke.self, capacity: lagen.count * nv); func i16(_ x: Float) -> Int16 { Int16(klemme((x / sk).rounded(), -32767, 32767)) }
        for (b, p) in lagen.enumerated() {
            var nn = [V3](repeating: V3(0, 0, 0), count: nw), t = 0; while t < idx.count { let a = Int(idx[t]), c = Int(idx[t + 1]), d = Int(idx[t + 2]), pa = p[a], m = simd_cross(p[c] - pa, p[d] - pa); nn[Int(weld[a])] += m; nn[Int(weld[c])] += m; nn[Int(weld[d])] += m; t += 3 }
            for k in 0..<nv { let (x, z) = okta(norm(nn[Int(weld[k])])); e[b * nv + k] = TierEcke(x: i16(p[k].x), y: i16(p[k].y), z: i16(p[k].z), nx: x, nz: z) }
        }
    }
    /// Starre Gestalt aus einem Netz
    init(_ n: String, _ m: Netz, tafel t: MTLTexture? = nil) {
        name = n; eckZahl = m.p.count; zahl = m.i.count; let r = m.p.map { max(abs($0.x), abs($0.y), abs($0.z)) }.max() ?? 1; massstab = r / 32000; clips = [(0, 1)]; let tot = Schlaff.lagen(n) { _ in m.p }; ecken = Grafik.puffer(m.p.count * 8 * (1 + (tot?.count ?? 0))); let e = ecken.contents().bindMemory(to: TierEcke.self, capacity: m.p.count)
        if let q = tot {
            // Gleiche Orte verbinden, damit die Normalen weich bleiben
            var fach: [V3: UInt32] = [:], weld = [UInt32](repeating: 0, count: m.p.count); for (k, x) in m.p.enumerated() { let f = (x / (r * 0.0005)).rounded(.toNearestOrEven); if let a = fach[f] { weld[k] = a } else { fach[f] = UInt32(fach.count); weld[k] = UInt32(fach.count - 1) } }
            Tiergestalt.schreibe([m.p] + q, m.i, weld, fach.count, massstab, ecken); schlaff = 1; clips += [(1, Schlaff.bilder), (1 + Schlaff.bilder, 1)]
        }
        for k in m.p.indices { let p = m.p[k] / massstab, (x, z) = Tiergestalt.okta(norm(m.n[k])); e[k] = TierEcke(x: Int16(p.x), y: Int16(p.y), z: Int16(p.z), nx: x, nz: z) }
        uv = Tiergestalt.lege(m.uv.flatMap { [$0.x, $0.y] }); farbe = Tiergestalt.lege(m.f.flatMap { [$0.x, $0.y, $0.z] }); folge = Grafik.folge(m.i); tafel = t ?? Tiergestalt.weiss; let g = Tiergestalt.grob(m.p, m.i); folgeFern = Grafik.folge(g.0); zahlFern = g.0.count; gross = g.1
    }
    /// Zwei Bilder und ihr Mischungsanteil zu einer Zeit in Umlaeufen
    func lage(_ c: Int, _ t: Float) -> (Int, Int, Float) { let (e, n) = clips[min(c, clips.count - 1)]; if n < 2 { return (e, e, 0) }; let f = (t - t.rounded(.down)) * Float(n), i = Int(f) % n; return (e + i, e + (i + 1) % n, f - f.rounded(.down)) }
}

/// Stellt alle Tiere der Tierwelt dar
final class Tierdarsteller: Zeichenbar {
    private struct TierI { var m: simd_float4x4, ton: SIMD4<Float>, mix: SIMD4<Float> }
    private struct Eintrag { var ort: V3, lage: simd_quatf, gross: Float, bild: (Int, Int, Float), ton: SIMD4<Float> }
    private var gestalt: [String: Tiergestalt] = [:], eigenbau: [TierArt: Tiergestalt] = [:], greife: [Int: Vogel] = [:], bild = 0, liste: [String: [Eintrag]] = [:], fertig: [(g: Tiergestalt, b: MTLBuffer, o: Int, n: Int, nah: Float, fern: Bool)] = []
    /// Die Greife und Eulen der Landschaft, gezeichnet mit der Vogelschar
    private(set) var voegel: [Vogel] = []
    private static let boden: [TierArt: String] = [.kaninchen: "kaninchen", .hase: "hase", .reh: "reh", .rehbock: "rehbock", .fuchs: "fuchs", .iltis: "iltis", .schaf: "schaf", .kuh: "kuh", .pferd: "pferd", .kraehe: "kraehe", .taube: "taube", .star: "star", .fasan: "fasan", .kroete: "kroete", .ente: "ente", .reiher: "reiher", .rotkehlchen: "rotkehlchen", .sperling: "rotkehlchen", .lerche: "rotkehlchen", .ratte: "ratte", .igel: "igel", .hoernchen: "hoernchen", .fisch: "fisch", .aas: "hase", .schwalbe: "schwalbe_flug"]
    private static let flug: [TierArt: String] = [.kraehe: "kraehe_flug", .taube: "taube_flug", .star: "star_flug", .fasan: "fasan_flug", .ente: "ente_flug", .reiher: "reiher_flug", .rotkehlchen: "rotkehlchen_flug", .sperling: "rotkehlchen_flug", .lerche: "rotkehlchen_flug", .schwalbe: "schwalbe_flug"]
    /// Greife und Eulen werden Feder fuer Feder gebaut wie der gespielte Vogel
    static let greifart: [TierArt: String] = [.bussard: "maeusebussard", .milan: "rotmilan", .turmfalke: "turmfalke", .wanderfalke: "wanderfalke", .kauz: "waldkauz", .schleiereule: "schleiereule", .sbussard: "maeusebussard", .sturmfalke: "turmfalke", .swaldohreule: "waldohreule"]
    /// Schrittlaenge Gehen und Rennen, Sichtweite
    private static let mass: [TierArt: (Float, Float, Float)] = [.kaninchen: (0.45, 1.3, 320), .hase: (0.6, 2.4, 420), .reh: (1.0, 3.3, 800), .rehbock: (1.0, 3.3, 800), .fuchs: (0.75, 1.7, 600), .iltis: (0.34, 0.8, 300), .schaf: (0.85, 1.6, 800), .kuh: (1.5, 2.6, 1200), .pferd: (1.75, 3.2, 1200), .kraehe: (0.26, 0.3, 600), .taube: (0.2, 0.3, 500), .star: (0.1, 0.15, 350), .fasan: (0.35, 0.8, 450), .kroete: (0.05, 0.08, 120), .ente: (0.25, 0.3, 500), .reiher: (0.6, 0.8, 800), .rotkehlchen: (0.07, 0.1, 200), .sperling: (0.07, 0.1, 260), .lerche: (0.1, 0.16, 300), .ratte: (0.16, 0.5, 260), .igel: (0.13, 0.2, 280), .hoernchen: (0.45, 0.8, 320), .fisch: (0.3, 0.5, 260), .aas: (1, 1, 600), .schwalbe: (1, 1, 450), .libelle: (1, 1, 110), .regenwurm: (1, 1, 70), .wespennest: (1, 1, 220), .wespe: (1, 1, 60), .wabe: (1, 1, 200), .ast: (1, 1, 260), .gruen: (1, 1, 260), .halm: (1, 1, 200), .fetzen: (1, 1, 300)]
    /// Was fest im Revier steht: Nester im Baum, in der Scheune und am Boden
    var fest: [(g: Tiergestalt, ort: V3, kurs: Float, gross: Float)] = [], frei: [(g: Tiergestalt, ort: V3, lage: simd_quatf, gross: Float)] = []
    /// Schneehoehe 0 ... 1: die meisten Maeuse laufen dann in Gaengen unter dem Schnee und sind nicht zu sehen
    var schnee: Float = 0
    /// Groesse des Nistmaterials, passend zum Vogel
    var stoffGross: Float = 1

    init(maus: Tiergestalt) {
        var l = Leser(Lader.roh("tiere")); for _ in 0..<l.u32() { let g = Tiergestalt(&l); gestalt[g.name] = g }
        eigenbau = [.feldmaus: maus, .waldmaus: maus, .libelle: Tierdarsteller.libelle(), .regenwurm: Tierdarsteller.wurm(), .wespennest: Bauwerk.erdnest[0], .wespe: Bauwerk.wespe, .wabe: Bauwerk.wabe, .ast: Bauwerk.stoff(.ast), .gruen: Bauwerk.stoff(.gruen), .halm: Bauwerk.stoff(.halm), .fetzen: Bauwerk.stoff(.fetzen)]
    }
    /// Greife der Tierwelt schon beim Laden anlegen
    func greifeAnlegen(_ tiere: [Tier]) {
        // Alle Arten schon beim Laden vorbereiten; danach wechseln nur noch fertige Voegel ihren Platz
        DispatchQueue.concurrentPerform(iterations: Art.alle.count) { _ = Vogelform.fuer(Art.alle[$0].id, fein: false) }
        for v in greife.values { lager[v.form.id, default: []].append(v) }; greife = [:]; for a in Art.alle where lager[a.id] == nil { lager[a.id] = [neuerVogel(a.id, 3)] }; voegel = []
    }
    private func neuerVogel(_ a: String, _ i: Int) -> Vogel { Vogel(Vogelform.fuer(a, fein: false), sitzt: false, saat: UInt64(i + 3)) }
    private var lager: [String: [Vogel]] = [:]
    /// Wer neu in die Naehe kommt, bekommt einen Vogel seiner Art
    private func besetze(_ tiere: [Tier]) {
        var neu = false; for (i, t) in tiere.enumerated() where t.art == .sgreif {
            let soll = t.aktiv ? t.vogel : nil; if greife[i]?.form.id == soll { continue }; neu = true; if let v = greife[i] { lager[v.form.id, default: []].append(v); greife[i] = nil }; guard let a = soll else { continue }
            let v = lager[a]?.popLast() ?? neuerVogel(a, i); let sitzt = t.tun == .schlaeft || t.tun == .sitzt; v.bewegung = Bewegung(v.form.art, sitzt: sitzt, saat: UInt64(t.id % 9973 + 3)); var f = Flug(pos: t.ort, kurs: t.blick); f.lage = sitzt ? .ansitz : .flug; v.rechne(v.bewegung.schritt(f, 0.01)); greife[i] = v
        }
        if neu { voegel = Array(greife.values) }
    }
    private static func rohr(_ m: inout Netz, _ p: [V3], _ r: [Float], _ f: (Int) -> SIMD4<Float>) {
        let k = 7; for (i, q) in p.enumerated() { let d = norm(p[min(p.count - 1, i + 1)] - p[max(0, i - 1)]), s = norm(V3(d.z, 0.001, -d.x)), o = V3(s.y * d.z - s.z * d.y, s.z * d.x - s.x * d.z, s.x * d.y - s.y * d.x); for j in 0..<k { let w = Float(j) / Float(k) * 6.2832, n = s * cos(w) + o * sin(w); m.p.append(q + n * r[i]); m.n.append(n); m.uv.append(SIMD2(0, 0)); m.f.append(f(i)) } }
        for i in 0..<(p.count - 1) { for j in 0..<k { let a = UInt32(i * k + j), b = UInt32(i * k + (j + 1) % k), c = UInt32(k), e = UInt32(m.p.count - p.count * k); m.i += [e + a, e + b, e + b + c, e + a, e + b + c, e + a + c] } }
    }
    private static func libelle() -> Tiergestalt {
        var m = Netz(); let blau = SIMD4<Float>(0.05, 0.22, 0.42, 1), gruen = SIMD4<Float>(0.08, 0.26, 0.10, 1)
        rohr(&m, (0..<12).map { V3(0, 0, -0.030 + Float($0) * 0.0068) }, [0.0018, 0.0042, 0.0045, 0.0050, 0.0050, 0.0026, 0.0020, 0.0019, 0.0019, 0.0020, 0.0022, 0.0008]) { $0 < 5 ? gruen : $0 % 2 == 0 ? blau : SIMD4(0.02, 0.03, 0.04, 1) }
        for s: Float in [1, -1] { for (z, w) in [(Float(-0.013), Float(-0.10)), (-0.006, 0.14)] { let o = V3(0, 0.004, z), d = norm(V3(s, 0.16, w)), q = V3(0, 0, 0.0048), hin = norm(V3(s, 0.16, w * 0.4)); m.viereck(o - q * 0.3, o + d * 0.030 - q * 1.1, o + hin * 0.030 + q * 0.9, o + q * 0.4, V3(0, 1, 0), [SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0)], SIMD4(0.62, 0.66, 0.66, 1)); m.viereck(o + d * 0.030 - q * 1.1, o + d * 0.048 - q * 0.5, o + d * 0.047 + q * 0.5, o + hin * 0.030 + q * 0.9, V3(0, 1, 0), [SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0)], SIMD4(0.55, 0.60, 0.62, 1)) } }
        return Tiergestalt("libelle", m)
    }
    private static func wurm() -> Tiergestalt {
        var m = Netz(); rohr(&m, (0..<16).map { let t = Float($0) / 15; return V3(sin(t * 5) * 0.016, 0.0035, (t - 0.5) * 0.12) }, (0..<16).map { $0 == 0 || $0 == 15 ? 0.0010 : 0.0032 }) { i in let g: Float = i == 4 || i == 5 ? 1.35 : 0.9 + 0.1 * Float(i % 2); return SIMD4(0.36 * g, 0.17 * g, 0.14 * g, 1) }; return Tiergestalt("wurm", m)
    }
    private var pendel = Pendel(); let flocken = Federflug()
    private static func anstrich(_ a: TierArt) -> SIMD4<Float> { a == .sperling ? SIMD4(0.34, 0.215, 0.12, 1) : a == .lerche ? SIMD4(0.40, 0.30, 0.18, 1) : SIMD4(1, 1, 1, 0) }
    /// Der Vogel reisst an der Stelle `ort` Federn aus der Beute
func packe(_ t: Tier, kurs: Float) { flocken.packe(t, Tierdarsteller.flug[t.art].flatMap { gestalt[$0] }, kurs: kurs, ton: Tierdarsteller.anstrich(t.art)) }
    /// Wie weit der Schnabel die Beute schon aufgenommen hat
    private var aufnahme: Float = 0
    /// Nach dem Fressen bleiben von grossen Voegeln die Fluegel am Gerippe liegen
    func rest(_ t: Tier, kurs: Float, welt: Welt) {
        guard t.kg > 0.06, let n = Tierdarsteller.flug[t.art], let g = gestalt[n], let c = g.schlaff else { return }; var ton = Tierdarsteller.anstrich(t.art); ton.w += 2990; let eigen = Float(t.id % 89) / 89
        flocken.lasse(.init(g: g, bild: g.lage(c + 1, 0), ort: V3(t.x, welt.grund(t.x, t.n, t.y + 0.3) + 0.004, -t.n), lage: simd_quatf(angle: -kurs + 0.9 + 0.8 * eigen, axis: [0, 1, 0]), gross: 0.74, ton: ton))
    }
    /// Gefangene Beute haengt schlaff an den Faengen `fang` des Vogels mit Kurs `kurs`; frisst er am Boden, liegt sie `hub` tiefer unter seinen Fuessen (`haengt` falsch)
    func stelle(_ tiere: [Tier], _ auge: V3, zeit: Float, dt: Float, fang: V3, kurs: Float, blick: V3, haengt: Bool = true, hub: Float = 0, mahl: Spiel.Mahl? = nil, schnabel: V3 = V3(0, 0, 0)) {
        bild &+= 1; besetze(tiere); pendel.schritt(fang, kurs: kurs, haengt: haengt, dt); var arbeit: [(Vogel, Haltung)] = []; for k in liste.keys { liste[k]!.removeAll(keepingCapacity: true) }
        for (i, t) in tiere.enumerated() {
            if let v = greife[i] { greif(i, t, v, auge, dt, fang, kurs, blick, haengt, hub, &arbeit); if let m = mahl, m.i == i { v.gross = 0.98 * (1 - 0.3 * m.frass) }; continue }; if !t.aktiv || t.tun == .imBau { continue }
            let klein = t.art == .feldmaus || t.art == .waldmaus, d = laenge(t.ort - auge), weit: Float = klein ? 190 : Tierdarsteller.mass[t.art]?.2 ?? 1500, tot = (t.tun == .gefangen || t.tun == .uebergeben) && t.art != .wespennest, amFang = t.tun == .gefangen; if d > weit && !tot { continue }; if klein, !tot, schnee > 0.55, t.id % 3 != 0 { continue }
            let eigen = Float(t.id % 89) / 89; var g: Tiergestalt? = nil, huepf: Float = 0, b = (0, 0, Float(0)), ton = SIMD4<Float>(1, 1, 1, 0)
            func nimm(_ f: Tiergestalt, _ c: Int, _ z: Float) { g = f; b = f.lage(c, z) }
            if let e = eigenbau[t.art] { nimm(e, 0, 0); if klein, !tot { huepf = t.tempo > 0 ? abs(sin(zeit * 17 + Float(i))) * 0.012 : 0 }; if t.art == .wespennest { let st = t.tun == .gefangen ? min(4, 1 + Int(t.schlag * 4)) : 0; nimm(Bauwerk.erdnest[st], 0, 0); schwarm(t, d, zeit, blick) } }
            else if t.tun == .fliegt || t.tun == .hasst || t.tun == .kreist || t.tun == .singt, let n = Tierdarsteller.flug[t.art], let f = gestalt[n] { if t.schlag > 0.45 || f.clips.count < 2 { nimm(f, 0, t.phase) } else { nimm(f, 1, 0) } }
            else if let n = Tierdarsteller.boden[t.art], let f = gestalt[n] {
                let m = Tierdarsteller.mass[t.art]!, c = f.clips.count
                if tot || t.tun == .schlaeft || t.art == .aas { nimm(f, 1, 0) } else if t.art == .fisch { nimm(f, 0, zeit * (0.8 + t.tempo) + eigen) }
                else if t.tempo > 0.08 { let rennt = c > 3 && t.tempo > max(t.art == .igel ? 0.6 : 2, Tierdaten.alle[t.art]!.gehen * 2.2); nimm(f, rennt ? 3 : min(2, c - 1), t.phase / (rennt ? m.1 : m.0) + eigen) }
                else if t.tun == .erstarrt || t.tun == .sitzt { nimm(f, 1, zeit / 4.5 + eigen) }
                else { let vogel = Tierdaten.alle[t.art]!.fliegt > 0, p = zeit / (vogel ? 1.5 + eigen : 3.4 + eigen) + eigen * 7, ruht = vogel && Int(p) % 3 == 2; nimm(f, ruht ? 1 : 0, p) }
            }
            // Erlegt: Voegel zeigen die Fluggestalt mit offenen Fluegeln, alles haengt oder liegt schlaff
            let imMaul = mahl?.i == i && mahl?.imSchnabel == .beute, liegt = amFang && !haengt && !imMaul; var schlaff = false
            if tot { if let n = Tierdarsteller.flug[t.art], let f = gestalt[n] { g = f }; if let f = g, let c = f.schlaff { schlaff = true; nimm(f, liegt ? c + 1 : c, amFang ? pendel.phase : zeit * 0.7) } }
            switch t.art { case .kuh: if t.weide % 3 == 1 { ton.w = 2 } else if t.weide % 3 == 2 { ton = SIMD4(0.25, 0.125, 0.048, 1) }; case .pferd: ton = [SIMD4(1, 1, 1, 0), SIMD4(0.20, 0.15, 0.13, 0), SIMD4(1.75, 1.95, 2.15, 0), SIMD4(1.05, 0.62, 0.36, 0)][t.id % 4]; case .sperling, .lerche: ton = Tierdarsteller.anstrich(t.art); default: break }
            guard let f = g else { continue }; let gr: Float = t.art == .kaninchen ? 0.78 + 0.16 * eigen : t.art == .sperling ? 1.05 : t.art == .lerche ? 1.25 : t.art == .waldmaus ? 1.05 : t.art == .wespennest || t.art == .wabe ? 1 : t.art == .wespe ? 1.7 : Tierdaten.stoff.contains(t.art) ? stoffGross * (0.85 + 0.3 * eigen) : 0.93 + 0.14 * eigen
            var e = Eintrag(ort: V3(t.x, t.y + huepf + (klein ? 0.004 : t.art == .aas ? 0.085 : 0), -t.n), lage: simd_quatf(angle: -t.blick, axis: [0, 1, 0]) * simd_quatf(angle: t.neig, axis: [1, 0, 0]) * simd_quatf(angle: t.art == .aas ? 1.5 : -t.quer, axis: [0, 0, 1]), gross: gr, bild: b, ton: ton)
            if tot {
                let p = amFang ? fang : t.ort, schwung = simd_quatf(angle: -kurs, axis: [0, 1, 0]) * simd_quatf(angle: amFang ? pendel.nick : 0, axis: [1, 0, 0]) * simd_quatf(angle: amFang ? pendel.roll : 0, axis: [0, 0, 1])
                if Tierdaten.stoff.contains(t.art) || t.art == .wabe { e.ort = p + V3(0, t.art == .wabe ? -0.012 : 0.004, 0); e.lage = simd_quatf(angle: -kurs + 0.15, axis: [0, 1, 0]) }
                else if schlaff { e.ort = liegt ? V3(p.x, p.y - hub, p.z) : p; e.lage = liegt ? simd_quatf(angle: -kurs + 0.9 + 0.8 * eigen, axis: [0, 1, 0]) : schwung }
                else if t.art == .libelle { e.ort = p + V3(0, -0.006, 0); e.lage = schwung * simd_quatf(angle: 1.35, axis: [0, 1, 0]) * simd_quatf(angle: 0.35, axis: [1, 0, 0]); e.gross *= 0.85 }
                else { e.ort = p + V3(0, t.art == .igel ? -0.05 : -0.055, 0); e.lage = schwung * simd_quatf(angle: t.art == .fisch ? 0 : 1.2, axis: [0, 1, 0]) * simd_quatf(angle: t.art == .fisch ? 0.1 : 1.35, axis: [0, 0, 1]) }
            }
            if amFang, let m = mahl, m.i == i {
                // ton.w: +10 je Hundertstel gerupft oder angefressen, +2000 fuer Voegel, deren Fluegel heil bleiben
                let blank = max(m.rupf, m.frass * 0.8), nackt = (blank * 99).rounded(.down) * 10; e.ton.w += nackt + (m.rupfbar ? 2000 + (m.frass * 9).rounded(.down) * 10000 : 0); e.gross *= 1 - 0.22 * m.frass
                if imMaul {
                    // Der Schnabel haelt die Beute am Nacken; beim Schlucken rutscht sie Ruck um Ruck hinein
                    let s = m.schluck, vor = V3(sin(kurs), 0, -cos(kurs)), am = schnabel - vor * (0.006 + 0.046 * s) + V3(0, -0.004 + 0.026 * s, 0), unten = fang - V3(0, hub, 0); aufnahme = min(1, aufnahme + dt * 7); e.ort = unten + (am - unten) * aufnahme
                    e.lage = simd_quatf(angle: -kurs, axis: [0, 1, 0]) * simd_quatf(angle: (1.18 + 0.20 * sin(zeit * 8) * (1 - s)) * weich(0.2, 1, aufnahme), axis: [1, 0, 0]) * simd_quatf(angle: 0.10 * sin(zeit * 6), axis: [0, 0, 1]); e.gross *= 1 - 0.55 * weich(0.25, 1, s); if s > 0.97 { continue }
                } else { aufnahme = 0 }
            }
            liste[f.name, default: []].append(e); if formenNach[f.name] == nil { formenNach[f.name] = f }
        }
        if let m = mahl, m.imSchnabel == .bissen { let g = Bauwerk.bissen; if formenNach[g.name] == nil { formenNach[g.name] = g }; liste[g.name, default: []].append(Eintrag(ort: schnabel + V3(0, 0.004, 0), lage: simd_quatf(angle: -kurs, axis: [0, 1, 0]), gross: klemme(stoffGross, 0.6, 1.4), bild: (0, 0, 0), ton: SIMD4(1, 1, 1, 0))) }
        flocken.zeige(auge) { g, o, l, gr, b, t in liste[g.name, default: []].append(Eintrag(ort: o, lage: l, gross: gr, bild: b, ton: t)); if formenNach[g.name] == nil { formenNach[g.name] = g } }
        for f in fest where laenge(f.ort - auge) < 320 { liste[f.g.name, default: []].append(Eintrag(ort: f.ort, lage: simd_quatf(angle: f.kurs, axis: [0, 1, 0]), gross: f.gross, bild: (0, 0, 0), ton: SIMD4(1, 1, 1, 0))); if formenNach[f.g.name] == nil { formenNach[f.g.name] = f.g } }
        for f in frei { liste[f.g.name, default: []].append(Eintrag(ort: f.ort, lage: f.lage, gross: f.gross, bild: (0, 0, 0), ton: SIMD4(1, 1, 1, 0))); if formenNach[f.g.name] == nil { formenNach[f.g.name] = f.g } }
        if arbeit.count == 1 { arbeit[0].0.rechne(arbeit[0].1) } else if arbeit.count > 1 { let a = arbeit; DispatchQueue.concurrentPerform(iterations: a.count) { a[$0].0.rechne(a[$0].1) } }
    }
    private var formenNach: [String: Tiergestalt] = [:]
    /// Wespen am Flugloch; wird gegraben, umschwirren sie wuetend den Vogel
    private func schwarm(_ t: Tier, _ d: Float, _ zeit: Float, _ vogel: V3) {
        guard d < 45 else { return }; let wild = t.tun == .gefangen, n = wild ? 46 : 12, g = Bauwerk.wespe; if formenNach[g.name] == nil { formenNach[g.name] = g }
        for i in 0..<n {
            let a = streu(i, t.id) * 6.283, b = streu(i, t.id + 7), v: Float = wild ? 3.4 + 3 * b : 1.5 + 1.6 * b, w = zeit * v + a, r: Float = wild ? 0.20 + 0.55 * b : 0.08 + 0.45 * b, m = wild ? t.ort * 0.4 + (vogel + V3(0, 0.05, 0)) * 0.6 : t.ort
            let p = m + V3(cos(w) * r + 0.06 * sin(zeit * 7 + a), (wild ? 0.05 : 0.10) + 0.26 * b + 0.12 * sin(w * 1.7 + a), sin(w * 1.13 + a) * r), y = max(p.y, t.y + 0.03); liste[g.name, default: []].append(Eintrag(ort: V3(p.x, y, p.z), lage: simd_quatf(angle: -w + 3.14, axis: [0, 1, 0]), gross: 1.6, bild: (0, 0, 0), ton: SIMD4(1, 1, 1, 0)))
        }
    }
    private func greif(_ i: Int, _ t: Tier, _ v: Vogel, _ auge: V3, _ dt: Float, _ fang: V3, _ kurs: Float, _ blick: V3, _ haengt: Bool, _ hub: Float, _ arbeit: inout [(Vogel, Haltung)]) {
        let d = laenge(t.ort - auge); v.sichtbar = t.aktiv && (d < max(320, v.form.art.spannweite * 800) || t.tun == .gefangen); if !v.sichtbar { return }; v.gross = t.tun == .gefangen ? 0.98 : 1
        var f = Flug(pos: t.ort, kurs: t.blick); f.steh = v.form.art.steh; f.v = t.tempo; f.quer = t.quer; f.gamma = t.neig; f.schlagPhase = t.phase; f.schlagKraft = [.kreist, .fliegt, .ruettelt, .angreift].contains(t.tun) ? t.schlag : 0; f.schlagWeite = 0.85; let sitzt = t.tun == .schlaeft || t.tun == .sitzt
        switch t.tun {
        case .ruettelt: f.lage = .flug; f.ruetteln = 1
        // Anflug auf den Ansitz: abbremsen, Faenge vor. Der Uhu streckt sie dem Opfer entgegen
        case .fliegt: f.lage = .flug; let L = laenge(t.ziel - t.ort); f.bremse = weich(7, 1.5, L); f.faenge = weich(4, 1, L)
        case .angreift: f.lage = .flug; f.faenge = weich(9, 3, laenge(blick - t.ort))
        case .schlaeft, .sitzt: f.lage = .ansitz; f.pos.y += f.steh
        case .gefangen, .uebergeben:
            let da = t.tun == .gefangen, liegt = da && !haengt, p = da ? V3(fang.x, fang.y - (liegt ? hub : 0), fang.z) : t.ort
            arbeit.append((v, v.bewegung.erschlafft(p, kurs: kurs, nick: da ? pendel.nick : 0, roll: da ? pendel.roll : 0, ruecken: v.form.g.ruecken, liegt: liegt, phase: da ? pendel.phase : 0))); return
        default: f.lage = .flug }
        let takt = sitzt ? (d < 25 ? 1 : d < 60 ? 2 : 12) : d < 70 ? 1 : d < 250 ? 2 : 5, h = v.bewegung.schritt(f, dt, erregt: (t.schlag > 0.2 && sitzt) || t.tun == .angreift ? 1 : 0, ziel: (sitzt && (t.schlag > 0.2 || d < 30)) || t.tun == .angreift ? blick : nil); if (bild + i) % takt == 0 { arbeit.append((v, h)) }
    }
    func bereite(_ z: Zeichner, _ b: Blick) {
        fertig.removeAll(keepingCapacity: true)
        for (n, l) in liste where !l.isEmpty { let g = formenNach[n]!; var a: [TierI] = [], w: [TierI] = [], nah: Float = 999, grenze = max(7, g.gross * 13); for e in l { let d = laenge(e.ort - b.ort); if d > 20, !b.sieht(e.ort - V3(1.5, 1, 1.5), e.ort + V3(1.5, 2.5, 1.5)) { continue }; nah = min(nah, d); var m = simd_float4x4(e.lage); m.columns.0 *= e.gross; m.columns.1 *= e.gross; m.columns.2 *= e.gross; m.columns.3 = SIMD4(e.ort - b.ort, 1); let t = TierI(m: m, ton: e.ton, mix: SIMD4(Float(e.bild.0), Float(e.bild.1), e.bild.2, g.massstab)); if d < grenze { a.append(t) } else { w.append(t) } }; for (l, fern) in [(a, false), (w, true)] where !l.isEmpty { let r = z.ring.lege(l); fertig.append((g, r.b, r.o, l.count, fern ? max(nah, grenze) : nah, fern)) } }
    }
    private func zeichne(_ e: MTLRenderCommandEncoder, _ f: (g: Tiergestalt, b: MTLBuffer, o: Int, n: Int, nah: Float, fern: Bool)) { var n = UInt32(f.g.eckZahl); e.setVertexBuffer(f.g.ecken, offset: 0, index: 1); e.setVertexBuffer(f.b, offset: f.o, index: 4); e.setVertexBytes(&n, length: 4, index: 5); e.drawIndexedPrimitives(type: .triangle, indexCount: f.fern ? f.g.zahlFern : f.g.zahl, indexType: .uint32, indexBuffer: f.fern ? f.g.folgeFern : f.g.folge, indexBufferOffset: 0, instanceCount: f.n) }
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) { z.nimmSchatten(e, "vs_tier_s"); let weit: Float = stufe == 0 ? 16 : stufe == 1 ? 50 : 90; for f in fertig where f.nah < weit { zeichne(e, f) } }
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) { z.nimm(e, "vs_tier", "fs_tier", .voll); z.setzeSchatten(e, 1); for f in fertig { e.setVertexBuffer(f.g.uv, offset: 0, index: 2); e.setVertexBuffer(f.g.farbe, offset: 0, index: 3); e.setFragmentTexture(f.g.tafel, index: 0); zeichne(e, f) } }
}
