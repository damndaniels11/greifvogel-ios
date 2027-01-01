import UIKit
import Metal
import simd

/// Eine Tiergestalt: je Bewegung eine Folge von Koerperlagen, zwischen denen die Grafikkarte weich mischt
final class Tiergestalt {
    private struct TierEcke { var x: Int16, y: Int16, z: Int16, nx: Int8, nz: Int8 }
    let name: String; private(set) var clips: [(erstes: Int, zahl: Int)] = []; let ecken: MTLBuffer, uv: MTLBuffer, farbe: MTLBuffer, folge: MTLBuffer, zahl: Int, eckZahl: Int, massstab: Float, tafel: MTLTexture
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
        eckZahl = nv; zahl = ni; massstab = sk; uv = Tiergestalt.lege(u); farbe = Tiergestalt.lege(col); folge = Grafik.folge(idx); tafel = tex.isEmpty ? Tiergestalt.weiss : Grafik.bild("t_" + tex); let alle = bilder.reduce(0, +), nw = Int(weld.max() ?? 0) + 1; ecken = Grafik.puffer(alle * nv * 8); let e = ecken.contents().bindMemory(to: TierEcke.self, capacity: alle * nv); var b0 = 0
        var fern: [UInt32] = idx, L: Float = 1
        for n in bilder { clips.append((b0, n)); for _ in 0..<n {
            let q = l.feld(Int16.self, nv * 3); if b0 == 0 { (fern, L) = Tiergestalt.grob((0..<nv).map { V3(Float(q[$0 * 3]), Float(q[$0 * 3 + 1]), Float(q[$0 * 3 + 2])) * sk }, idx) }; var nn = [V3](repeating: V3(0, 0, 0), count: nw), t = 0; func p(_ i: Int) -> V3 { V3(Float(q[i * 3]), Float(q[i * 3 + 1]), Float(q[i * 3 + 2])) * sk }
            while t < ni { let a = Int(idx[t]), b = Int(idx[t + 1]), d = Int(idx[t + 2]), pa = p(a), m = simd_cross(p(b) - pa, p(d) - pa); nn[Int(weld[a])] += m; nn[Int(weld[b])] += m; nn[Int(weld[d])] += m; t += 3 }
            for k in 0..<nv { let (x, z) = Tiergestalt.okta(norm(nn[Int(weld[k])])); e[b0 * nv + k] = TierEcke(x: q[k * 3], y: q[k * 3 + 1], z: q[k * 3 + 2], nx: x, nz: z) }; b0 += 1
        } }
        folgeFern = Grafik.folge(fern); zahlFern = fern.count; gross = L
    }
    /// Starre Gestalt aus einem Netz
    init(_ n: String, _ m: Netz, tafel t: MTLTexture? = nil) {
        name = n; eckZahl = m.p.count; zahl = m.i.count; let r = m.p.map { max(abs($0.x), abs($0.y), abs($0.z)) }.max() ?? 1; massstab = r / 32000; clips = [(0, 1)]; ecken = Grafik.puffer(m.p.count * 8); let e = ecken.contents().bindMemory(to: TierEcke.self, capacity: m.p.count)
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
    var voegel: [Vogel] { Array(greife.values) }
    private static let boden: [TierArt: String] = [.kaninchen: "kaninchen", .hase: "hase", .reh: "reh", .rehbock: "rehbock", .fuchs: "fuchs", .iltis: "iltis", .schaf: "schaf", .kuh: "kuh", .pferd: "pferd", .kraehe: "kraehe", .taube: "taube", .star: "star", .fasan: "fasan", .kroete: "kroete", .ente: "ente", .reiher: "reiher", .rotkehlchen: "rotkehlchen", .sperling: "rotkehlchen", .lerche: "rotkehlchen", .ratte: "ratte", .igel: "igel", .hoernchen: "hoernchen", .fisch: "fisch", .aas: "hase", .schwalbe: "schwalbe_flug"]
    private static let flug: [TierArt: String] = [.kraehe: "kraehe_flug", .taube: "taube_flug", .star: "star_flug", .fasan: "fasan_flug", .ente: "ente_flug", .reiher: "reiher_flug", .rotkehlchen: "rotkehlchen_flug", .sperling: "rotkehlchen_flug", .lerche: "rotkehlchen_flug", .schwalbe: "schwalbe_flug"]
    /// Greife und Eulen werden Feder fuer Feder gebaut wie der gespielte Vogel
    static let greifart: [TierArt: String] = [.bussard: "maeusebussard", .milan: "rotmilan", .turmfalke: "turmfalke", .wanderfalke: "wanderfalke", .kauz: "waldkauz", .schleiereule: "schleiereule", .sbussard: "maeusebussard", .sturmfalke: "turmfalke", .swaldohreule: "waldohreule"]
    /// Schrittlaenge Gehen und Rennen, Sichtweite
    private static let mass: [TierArt: (Float, Float, Float)] = [.kaninchen: (0.45, 1.3, 320), .hase: (0.6, 2.4, 420), .reh: (1.0, 3.3, 800), .rehbock: (1.0, 3.3, 800), .fuchs: (0.75, 1.7, 600), .iltis: (0.34, 0.8, 300), .schaf: (0.85, 1.6, 800), .kuh: (1.5, 2.6, 1200), .pferd: (1.75, 3.2, 1200), .kraehe: (0.26, 0.3, 600), .taube: (0.2, 0.3, 500), .star: (0.1, 0.15, 350), .fasan: (0.35, 0.8, 450), .kroete: (0.05, 0.08, 120), .ente: (0.25, 0.3, 500), .reiher: (0.6, 0.8, 800), .rotkehlchen: (0.07, 0.1, 200), .sperling: (0.07, 0.1, 260), .lerche: (0.1, 0.16, 300), .ratte: (0.16, 0.5, 260), .igel: (0.13, 0.2, 280), .hoernchen: (0.45, 0.8, 320), .fisch: (0.3, 0.5, 260), .aas: (1, 1, 600), .schwalbe: (1, 1, 450), .libelle: (1, 1, 110), .regenwurm: (1, 1, 70), .wespennest: (1, 1, 220), .wespe: (1, 1, 60), .wabe: (1, 1, 200), .ast: (1, 1, 260), .gruen: (1, 1, 260), .halm: (1, 1, 200), .fetzen: (1, 1, 300)]
    /// Was fest im Revier steht: Nester im Baum, in der Scheune und am Boden
    var fest: [(g: Tiergestalt, ort: V3, kurs: Float, gross: Float)] = []
    /// Groesse des Nistmaterials, passend zum Vogel
    var stoffGross: Float = 1

    init(maus: Tiergestalt) {
        var l = Leser(Lader.roh("tiere")); for _ in 0..<l.u32() { let g = Tiergestalt(&l); gestalt[g.name] = g }
        eigenbau = [.feldmaus: maus, .waldmaus: maus, .libelle: Tierdarsteller.libelle(), .regenwurm: Tierdarsteller.wurm(), .wespennest: Bauwerk.erdnest[0], .wespe: Bauwerk.wespe, .wabe: Bauwerk.wabe, .ast: Bauwerk.stoff(.ast), .gruen: Bauwerk.stoff(.gruen), .halm: Bauwerk.stoff(.halm), .fetzen: Bauwerk.stoff(.fetzen)]
    }
    /// Greife der Tierwelt schon beim Laden anlegen
    func greifeAnlegen(_ tiere: [Tier]) {
        for i in greife.keys where i >= tiere.count || (tiere[i].vogel ?? Tierdarsteller.greifart[tiere[i].art]) == nil { greife[i] = nil }
        for (i, t) in tiere.enumerated() { if let a = t.vogel ?? Tierdarsteller.greifart[t.art], greife[i]?.form.id != a { let sitzt = Tierdaten.schlaefer.contains(t.art), v = Vogel(Vogelform.fuer(a, fein: false), sitzt: sitzt, saat: UInt64(i + 3)); var f = Flug(pos: V3(0, 0, 0), kurs: 0); f.lage = sitzt ? .ansitz : .flug; v.rechne(v.bewegung.schritt(f, 0.01)); greife[i] = v } }
    }
    private static func rohr(_ m: inout Netz, _ p: [V3], _ r: [Float], _ f: (Int) -> SIMD4<Float>) {
        let k = 7; for (i, q) in p.enumerated() { let d = norm(p[min(p.count - 1, i + 1)] - p[max(0, i - 1)]), s = norm(V3(d.z, 0.001, -d.x)), o = V3(s.y * d.z - s.z * d.y, s.z * d.x - s.x * d.z, s.x * d.y - s.y * d.x); for j in 0..<k { let w = Float(j) / Float(k) * 6.2832, n = s * cos(w) + o * sin(w); m.p.append(q + n * r[i]); m.n.append(n); m.uv.append(SIMD2(0, 0)); m.f.append(f(i)) } }
        for i in 0..<(p.count - 1) { for j in 0..<k { let a = UInt32(i * k + j), b = UInt32(i * k + (j + 1) % k), c = UInt32(k), e = UInt32(m.p.count - p.count * k); m.i += [e + a, e + b, e + b + c, e + a, e + b + c, e + a + c] } }
    }
    private static func libelle() -> Tiergestalt {
        var m = Netz(); let blau = SIMD4<Float>(0.05, 0.22, 0.42, 1), gruen = SIMD4<Float>(0.08, 0.26, 0.10, 1)
        rohr(&m, (0..<12).map { V3(0, 0, -0.030 + Float($0) * 0.0068) }, [0.0018, 0.0042, 0.0045, 0.0050, 0.0050, 0.0026, 0.0020, 0.0019, 0.0019, 0.0020, 0.0022, 0.0008]) { $0 < 5 ? gruen : $0 % 2 == 0 ? blau : SIMD4(0.02, 0.03, 0.04, 1) }
        for s: Float in [1, -1] { for (z, w) in [(Float(-0.013), Float(-0.10)), (-0.006, 0.14)] { let o = V3(0, 0.004, z), d = norm(V3(s, 0.16, w)), q = V3(0, 0, 0.0052); m.viereck(o - q * 0.3, o + d * 0.046 - q, o + d * 0.048 + q * 0.6, o + q, V3(0, 1, 0), [SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0), SIMD2(0, 0)], SIMD4(0.55, 0.60, 0.62, 1)) } }
        return Tiergestalt("libelle", m)
    }
    private static func wurm() -> Tiergestalt {
        var m = Netz(); rohr(&m, (0..<16).map { let t = Float($0) / 15; return V3(sin(t * 5) * 0.016, 0.0035, (t - 0.5) * 0.12) }, (0..<16).map { $0 == 0 || $0 == 15 ? 0.0010 : 0.0032 }) { i in let g: Float = i == 4 || i == 5 ? 1.35 : 0.9 + 0.1 * Float(i % 2); return SIMD4(0.36 * g, 0.17 * g, 0.14 * g, 1) }; return Tiergestalt("wurm", m)
    }
    /// Gefangene Beute haengt an den Faengen `fang` des Vogels mit Kurs `kurs`
    func stelle(_ tiere: [Tier], _ auge: V3, zeit: Float, dt: Float, fang: V3, kurs: Float, blick: V3) {
        bild &+= 1; var arbeit: [(Vogel, Haltung)] = []; for k in liste.keys { liste[k]!.removeAll(keepingCapacity: true) }
        for (i, t) in tiere.enumerated() {
            if let v = greife[i] { greif(i, t, v, auge, dt, fang, kurs, blick, &arbeit); continue }; if !t.aktiv || t.tun == .imBau { continue }
            let klein = t.art == .feldmaus || t.art == .waldmaus, d = laenge(t.ort - auge), weit: Float = klein ? 190 : Tierdarsteller.mass[t.art]?.2 ?? 1500, haengt = (t.tun == .gefangen || t.tun == .uebergeben) && t.art != .wespennest; if d > weit && !haengt { continue }
            let eigen = Float(t.id % 89) / 89; var g: Tiergestalt? = nil, hub: Float = 0, b = (0, 0, Float(0)), ton = SIMD4<Float>(1, 1, 1, 0)
            func nimm(_ f: Tiergestalt, _ c: Int, _ z: Float) { g = f; b = f.lage(c, z) }
            if let e = eigenbau[t.art] { nimm(e, 0, 0); if klein, !haengt { hub = t.tempo > 0 ? abs(sin(zeit * 17 + Float(i))) * 0.012 : 0 }; if t.art == .wespennest { let st = t.tun == .gefangen ? min(4, 1 + Int(t.schlag * 4)) : 0; nimm(Bauwerk.erdnest[st], 0, 0); schwarm(t, d, zeit, blick) } }
            else if t.tun == .fliegt || t.tun == .hasst || t.tun == .kreist || t.tun == .singt, let n = Tierdarsteller.flug[t.art], let f = gestalt[n] { if t.schlag > 0.45 || f.clips.count < 2 { nimm(f, 0, t.phase) } else { nimm(f, 1, 0) } }
            else if let n = Tierdarsteller.boden[t.art], let f = gestalt[n] {
                let m = Tierdarsteller.mass[t.art]!, c = f.clips.count
                if haengt || t.tun == .schlaeft || t.art == .aas { nimm(f, 1, 0) } else if t.art == .fisch { nimm(f, 0, zeit * (0.8 + t.tempo) + eigen) }
                else if t.tempo > 0.08 { let rennt = c > 3 && t.tempo > max(t.art == .igel ? 0.6 : 2, Tierdaten.alle[t.art]!.gehen * 2.2); nimm(f, rennt ? 3 : min(2, c - 1), t.phase / (rennt ? m.1 : m.0) + eigen) }
                else if t.tun == .erstarrt || t.tun == .sitzt { nimm(f, 1, zeit / 4.5 + eigen) }
                else { let vogel = Tierdaten.alle[t.art]!.fliegt > 0, p = zeit / (vogel ? 1.5 + eigen : 3.4 + eigen) + eigen * 7, ruht = vogel && Int(p) % 3 == 2; nimm(f, ruht ? 1 : 0, p) }
            }
            switch t.art { case .kuh: if t.weide % 3 == 1 { ton.w = 2 } else if t.weide % 3 == 2 { ton = SIMD4(0.25, 0.125, 0.048, 1) }; case .pferd: ton = [SIMD4(1, 1, 1, 0), SIMD4(0.20, 0.15, 0.13, 0), SIMD4(1.75, 1.95, 2.15, 0), SIMD4(1.05, 0.62, 0.36, 0)][t.id % 4]; case .sperling: ton = SIMD4(0.34, 0.215, 0.12, 1); case .lerche: ton = SIMD4(0.40, 0.30, 0.18, 1); default: break }
            guard let f = g else { continue }; let gr: Float = t.art == .kaninchen ? 0.78 + 0.16 * eigen : t.art == .sperling ? 1.05 : t.art == .lerche ? 1.25 : t.art == .waldmaus ? 1.05 : t.art == .wespennest || t.art == .wabe ? 1 : t.art == .wespe ? 1.7 : Tierdaten.stoff.contains(t.art) ? stoffGross * (0.85 + 0.3 * eigen) : 0.93 + 0.14 * eigen
            var e = Eintrag(ort: V3(t.x, t.y + hub + (klein ? 0.004 : t.art == .aas ? 0.085 : 0), -t.n), lage: simd_quatf(angle: -t.blick, axis: [0, 1, 0]) * simd_quatf(angle: t.neig, axis: [1, 0, 0]) * simd_quatf(angle: t.art == .aas ? 1.5 : -t.quer, axis: [0, 0, 1]), gross: gr, bild: b, ton: ton)
            if haengt, Tierdaten.stoff.contains(t.art) || t.art == .wabe { e.ort = (t.tun == .gefangen ? fang : t.ort) + V3(0, t.art == .wabe ? -0.012 : 0.004, 0); e.lage = simd_quatf(angle: -kurs + 0.15, axis: [0, 1, 0]) } else if haengt { let p = t.tun == .gefangen ? fang : t.ort; e.ort = p + V3(0, klein ? -0.03 : t.art == .igel ? -0.05 : -0.06, 0); e.lage = simd_quatf(angle: -kurs + (t.art == .fisch ? 0 : 1.2), axis: [0, 1, 0]) * simd_quatf(angle: klein || t.art == .fisch ? 0.3 : 1.35, axis: [0, 0, 1]) }
            liste[f.name, default: []].append(e); if formenNach[f.name] == nil { formenNach[f.name] = f }
        }
        for f in fest where laenge(f.ort - auge) < 320 { liste[f.g.name, default: []].append(Eintrag(ort: f.ort, lage: simd_quatf(angle: f.kurs, axis: [0, 1, 0]), gross: f.gross, bild: (0, 0, 0), ton: SIMD4(1, 1, 1, 0))); if formenNach[f.g.name] == nil { formenNach[f.g.name] = f.g } }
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
    private func greif(_ i: Int, _ t: Tier, _ v: Vogel, _ auge: V3, _ dt: Float, _ fang: V3, _ kurs: Float, _ blick: V3, _ arbeit: inout [(Vogel, Haltung)]) {
        let d = laenge(t.ort - auge); v.sichtbar = t.aktiv && (d < 1500 || t.tun == .gefangen); if !v.sichtbar { return }; v.gross = t.tun == .gefangen ? 0.98 : 1
        var f = Flug(pos: t.ort, kurs: t.blick); f.steh = v.form.art.steh; f.v = t.tempo; f.quer = t.quer; f.gamma = t.neig; f.schlagPhase = t.phase; f.schlagKraft = t.tun == .kreist || t.tun == .fliegt ? t.schlag : 0; f.schlagWeite = 0.85
        switch t.tun {
        case .schlaeft: f.lage = .ansitz; f.pos.y += f.steh
        case .gefangen, .uebergeben: f.lage = .ansitz; f.pos = t.tun == .gefangen ? fang - V3(0, 0.08, 0) : t.ort; f.kurs = kurs + 0.6
        default: f.lage = .flug }
        let takt = t.tun == .schlaeft ? (d < 40 ? 2 : 12) : d < 70 ? 1 : d < 250 ? 2 : 5, h = v.bewegung.schritt(f, dt, erregt: t.schlag > 0.2 && t.tun == .schlaeft ? 1 : 0, ziel: t.tun == .schlaeft && t.schlag > 0.2 ? blick : nil); if (bild + i) % takt == 0 { arbeit.append((v, h)) }
    }
    func bereite(_ z: Zeichner, _ b: Blick) {
        fertig.removeAll(keepingCapacity: true)
        for (n, l) in liste where !l.isEmpty { let g = formenNach[n]!; var a: [TierI] = [], w: [TierI] = [], nah: Float = 999, grenze = max(7, g.gross * 13); for e in l { let d = laenge(e.ort - b.ort); if d > 20, !b.sieht(e.ort - V3(1.5, 1, 1.5), e.ort + V3(1.5, 2.5, 1.5)) { continue }; nah = min(nah, d); var m = simd_float4x4(e.lage); m.columns.0 *= e.gross; m.columns.1 *= e.gross; m.columns.2 *= e.gross; m.columns.3 = SIMD4(e.ort - b.ort, 1); let t = TierI(m: m, ton: e.ton, mix: SIMD4(Float(e.bild.0), Float(e.bild.1), e.bild.2, g.massstab)); if d < grenze { a.append(t) } else { w.append(t) } }; for (l, fern) in [(a, false), (w, true)] where !l.isEmpty { let r = z.ring.lege(l); fertig.append((g, r.b, r.o, l.count, fern ? max(nah, grenze) : nah, fern)) } }
    }
    private func zeichne(_ e: MTLRenderCommandEncoder, _ f: (g: Tiergestalt, b: MTLBuffer, o: Int, n: Int, nah: Float, fern: Bool)) { var n = UInt32(f.g.eckZahl); e.setVertexBuffer(f.g.ecken, offset: 0, index: 1); e.setVertexBuffer(f.b, offset: f.o, index: 4); e.setVertexBytes(&n, length: 4, index: 5); e.drawIndexedPrimitives(type: .triangle, indexCount: f.fern ? f.g.zahlFern : f.g.zahl, indexType: .uint32, indexBuffer: f.fern ? f.g.folgeFern : f.g.folge, indexBufferOffset: 0, instanceCount: f.n) }
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) { z.nimmSchatten(e, "vs_tier_s"); let weit: Float = stufe == 0 ? 16 : stufe == 1 ? 50 : 90; for f in fertig where f.nah < weit { zeichne(e, f) } }
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) { z.nimm(e, "vs_tier", "fs_tier", .voll); z.setzeSchatten(e, 1); for f in fertig { e.setVertexBuffer(f.g.uv, offset: 0, index: 2); e.setVertexBuffer(f.g.farbe, offset: 0, index: 3); e.setFragmentTexture(f.g.tafel, index: 0); zeichne(e, f) } }
}
