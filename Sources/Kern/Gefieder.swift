import Foundation
#if canImport(simd)
import simd
#endif

/// Haltung eines Vogels. Winkel im Bogenmass
struct Haltung {
    struct Seite { var ext: Float = 1, flap: Float = 0.06, hand: Float = 0.02, inc: Float = 0.03, dreh: Float = 0, pfeil: Float = 0, last: Float = 0.3 }
    var l = Seite(), r = Seite()
    /// 0 frei, 1 am Koerper angelegt
    var an: Float = 0
    /// Schwanz: Faecher 0...1, Nicken (positiv abwaerts), Drehung um die Laengsachse
    var faecher: Float = 0.3, sNick: Float = 0, sRoll: Float = 0
    /// Kopf: gieren, nicken (positiv hoch), rollen
    var kopf = SIMD3<Float>(0, 0, 0)
    /// Kopf gegen den Rumpf als freie Drehung; geht vor `kopf`
    var kopfQ: simd_quatf? = nil
    /// Beine je Seite: Schenkel, Lauf, Fuss (positiv nach hinten), Zehen 0 offen ... 1 geballt
    var bein = [SIMD4<Float>(1.20, 0.30, 0.10, 0.75), SIMD4<Float>(1.20, 0.30, 0.10, 0.75)]
    /// Aufgeplustertes Gefieder: 0 glatt im Flug ... 1 im Sitzen
    var plus: Float = 0
    /// Beine ins Bauchgefieder gezogen: 0...1
    var einzug: Float = 0
    /// Knicks im Sitzen: so viele Meter sinkt der Rumpf, die Fuesse bleiben stehen und die Beine beugen sich. `neigung`: Aufrichtung des Rumpfs
    var knicks: Float = 0, neigung: Float = 0
    /// Neigung des Rumpfs gegen die Haltung, zu der die Beinwinkel gehoeren: die Fuesse bleiben dabei stehen. `hals`: Hals nach unten (negativ) oder oben
    var kipp: Float = 0, hals: Float = 0
    /// Schritt je Bein beim Laufen, in Metern: nach vorn, angehoben, zur Seite
    var tritt = [SIMD3<Float>(0, 0, 0), SIMD3<Float>(0, 0, 0)]
    /// Federohren: 0 angelegt ... 1 aufgestellt
    var ohr: Float = 0
}

/// Koerperbau einer Art aus der Bauplandatei: bewegliche Federn und starrer Leib mit Gelenken
struct Gefieder {
    struct Feder {
        var w: SIMD4<Float>, w2: SIMD4<Float>                      // Gewichte von Schulter, Ellbogen, Handgelenk, Handspitze
        var of: Float, on: Float, of2: Float, on2: Float           // Versatz nach hinten und oben an Wurzel und Spitze
        var th0: Float, th1: Float, len: Float, lenF: Float        // Richtung gestreckt und gefaltet, Laenge
        var k: Float, k2: Float, fl: Float, roll: Float            // Anteil der Hand, Anteil am Schlag, Neigung
        var bieg: Float, foN: Float, art: Float, seite: Float      // Biegung, Stapelhoehe gefaltet, Art (0 Feder, 1 Strecke, 2 Schwanz), Seite
        var q: Float, uf: Float, r1: Float, r2: Float
    }
    struct Masse {
        var hum: Float, uln: Float, han: Float, pf: Float          // Knochen, Pfeilung der Hand
        var schulter: SIMD3<Float>, phi0: Float                    // Gelenk, Winkel am Rumpf
        var schwanz: SIMD3<Float>, hals: SIMD3<Float>, kopf: SIMD3<Float>, huefte: SIMD3<Float>
        var schenkel: Float, lauf: Float, rumpf: Float, spann: Float, fuss: Float, auge: SIMD3<Float>, augeR: Float, augeVorn: SIMD3<Float>, ohr: SIMD3<Float>, eule: Bool
    }
    private(set) var m: Masse
    let federn: [Feder]
    /// Bewegliche Ecken: Feder, Lage (Anteil der Laenge, quer, hoch), Normale
    let ecke: [UInt16], lage: [SIMD3<Float>], normal: [SIMD3<Float>]
    let uv: [SIMD2<Float>], farbe: [SIMD3<Float>], dreiecke: [UInt32]
    /// Leib
    let leib: [SIMD3<Float>], leibN: [SIMD3<Float>], leibUV: [SIMD2<Float>], leibF: [SIMD3<Float>], leibK: [SIMD2<UInt16>], leibG: [Float], leibD: [UInt32]
    /// Rumpfquerschnitte: z, halbe Breite, halbe Hoehe, Mitte
    private let schnitt: [SIMD4<Float>]

    init(_ d: Data) {
        var o = d.startIndex
        func u32() -> Int { let v = d[o..<(o + 4)].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }; o += 4; return Int(v) }
        func feld<T>(_ t: T.Type, _ n: Int) -> [T] { let b = n * MemoryLayout<T>.stride; let r = [T](unsafeUninitializedCapacity: n) { p, k in d.copyBytes(to: UnsafeMutableRawBufferPointer(p), from: o..<(o + b)); k = n }; o += b; return r }
        let nm = u32(), ns = u32(), nf = u32(), ne = u32(), ni = u32(), nl = u32(), nd = u32(), g = feld(Float.self, nm)
        func v(_ i: Int) -> SIMD3<Float> { [g[i], g[i + 1], g[i + 2]] }
        m = Masse(hum: g[0], uln: g[1], han: g[2], pf: g[3], schulter: v(4), phi0: g[7], schwanz: v(8), hals: v(11), kopf: v(14), huefte: v(17), schenkel: g[20], lauf: g[21], rumpf: g[22], spann: g[23], fuss: g[24], auge: v(25), augeR: g[28], augeVorn: v(29), ohr: v(33), eule: g[36] > 0.5)
        schnitt = feld(SIMD4<Float>.self, ns)
        let f = feld(Float.self, nf * 28)
        federn = (0..<nf).map { i in let a = i * 28; func q(_ k: Int) -> Float { f[a + k] }
            return Feder(w: [q(0), q(1), q(2), q(3)], w2: [q(4), q(5), q(6), q(7)], of: q(8), on: q(9), of2: q(10), on2: q(11), th0: q(12), th1: q(13), len: q(14), lenF: q(15), k: q(16), k2: q(17), fl: q(18), roll: q(19), bieg: q(20), foN: q(21), art: q(22), seite: q(23), q: q(24), uf: q(25), r1: q(26), r2: q(27)) }
        func drei(_ n: Int, _ s: Float) -> [SIMD3<Float>] { let r = feld(Int16.self, n * 3); return (0..<n).map { SIMD3(Float(r[$0 * 3]), Float(r[$0 * 3 + 1]), Float(r[$0 * 3 + 2])) * s } }
        func norm(_ n: Int) -> [SIMD3<Float>] { let r = feld(Int8.self, n * 3); return (0..<n).map { simd_normalize(SIMD3(Float(r[$0 * 3]), Float(r[$0 * 3 + 1]), Float(r[$0 * 3 + 2])) + [0, 1e-3, 0]) } }
        func zwei(_ n: Int) -> [SIMD2<Float>] { let r = feld(UInt16.self, n * 2); return (0..<n).map { SIMD2(Float(r[$0 * 2]), Float(r[$0 * 2 + 1])) / 65535 } }
        func ton(_ n: Int) -> [SIMD3<Float>] { let r = feld(UInt8.self, n * 3); return (0..<n).map { SIMD3(Float(r[$0 * 3]), Float(r[$0 * 3 + 1]), Float(r[$0 * 3 + 2])) / 128 } }
        ecke = feld(UInt16.self, ne); let gr = g[32]; lage = drei(ne, gr / 32000); normal = norm(ne); uv = zwei(ne); farbe = ton(ne); dreiecke = feld(UInt32.self, ni)
        leib = drei(nl, gr / 32000); leibN = norm(nl); leibUV = zwei(nl); leibF = ton(nl)
        let kn = feld(UInt8.self, nl * 2); leibK = (0..<nl).map { SIMD2(UInt16(kn[$0 * 2]), UInt16(kn[$0 * 2 + 1])) }; let gw = feld(UInt8.self, nl); leibG = gw.map { Float($0) / 255 }; leibD = feld(UInt32.self, nd)
    }

    private func rumpf(_ z: Float) -> SIMD3<Float> {
        if z <= schnitt[0].x { return [schnitt[0].y, schnitt[0].z, schnitt[0].w] }
        for i in 1..<schnitt.count where z <= schnitt[i].x { let a = schnitt[i - 1], b = schnitt[i], t = (z - a.x) / (b.x - a.x); return [a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t, a.w + (b.w - a.w) * t] }
        let e = schnitt[schnitt.count - 1]; return [e.y, e.z, e.w]
    }
    /// Hoehe des Rueckens zwischen den Schultern
    var ruecken: Float { let q = rumpf(m.schulter.z + 0.03 * m.spann); return q.z + q.y }
    /// Punkt auf der Rumpfseite: u laeuft vom Ruecken zum Bauch, w nach hinten, n nach aussen
    private func anliegend(_ u: Float, _ w: Float, _ n: Float, _ s: Float, _ plus: Float) -> (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>) {
        let z = m.schulter.z + w, q0 = rumpf(z), q = SIMD3(q0.x * (1 + Gefieder.bausch.x * plus), q0.y * (1 + Gefieder.bausch.y * plus), q0.z), r = max(0.78 * m.rumpf, (q.x + q.y) * 0.5), t = klemme((w - 0.25 * m.spann * 0.5) / (0.35 * m.spann), 0, 1), p = m.phi0 + u / r - 0.28 * t * t * (3 - 2 * t), a = max(q.x, 0.16 * m.rumpf), b = max(q.y, 0.16 * m.rumpf), c = cos(p), e = sin(p)
        let nn = simd_normalize(SIMD3(s * e / a, c / b, 0)), tu = SIMD3(s * nn.y, -s * nn.x, 0) * 1
        return (SIMD3(s * a * e, q.z + b * c, z) + nn * n, tu, nn)
    }

    /// Ecken der Schwingen und des Schwanzes fuer eine Haltung
    func stelle(_ h: Haltung, _ p: UnsafeMutablePointer<SIMD3<Float>>, _ nn: UnsafeMutablePointer<SIMD3<Float>>) {
        struct Rahmen { var a: SIMD3<Float>, b: SIMD3<Float>, sa: SIMD3<Float>, sb: SIMD3<Float>, na: SIMD3<Float>, nb: SIMD3<Float>, d: SIMD3<Float>, bieg: Float, eng: Float = 1, rund: Float = 0 }
        var rahmen: [Rahmen] = []; rahmen.reserveCapacity(federn.count)
        struct Seite { var kn: [SIMD2<Float>], f: Float, u: SIMD3<Float>, w: SIMD3<Float>, n: SIMD3<Float>, h: Haltung.Seite }
        func seite(_ q: Haltung.Seite, _ s: Float) -> Seite {
            let f = 1 - q.ext, g: Float = .pi / 180, a = (29 + 57 * f) * g + q.pfeil, b = (-20 - 38 * f) * g + q.pfeil, c = (m.pf + (93 - m.pf) * f) * g + q.pfeil
            let e = m.hum * SIMD2(cos(a), sin(a)), w = e + m.uln * SIMD2(cos(b), sin(b)), t = w + m.han * SIMD2(cos(c), sin(c))
            return Seite(kn: [[0, 0], e, w, t], f: f, u: .zero, w: .zero, n: .zero, h: q)
        }
        let L = seite(h.l, -1), R = seite(h.r, 1), schmieg: Float = 0.92 / (m.rumpf * (1 + 0.17 * h.plus))
        func achsen(_ flap: Float, _ inc: Float, _ s: Float) -> (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>) {
            let u = SIMD3(s * cos(flap), sin(flap), 0), n0 = SIMD3(-s * sin(flap), cos(flap), 0), z = SIMD3<Float>(0, 0, 1)
            return (u, z * cos(inc) - n0 * sin(inc), n0 * cos(inc) + z * sin(inc))
        }
        for q in federn {
            if q.art > 1.5 {                                        // Schwanz
                let fa = q.th1 + (q.th0 - q.th1) * h.faecher, cs = cos(fa), sn = sin(fa), cn = cos(h.sNick * q.fl), nk = sin(h.sNick * q.fl), cr = cos(h.sRoll * q.fl), sr = sin(h.sRoll * q.fl)
                let n0 = SIMD3<Float>(0, cn, nk), z0 = SIMD3<Float>(0, -nk, cn), x0 = SIMD3<Float>(1, 0, 0), x = x0 * cr + n0 * sr, n = n0 * cr - x0 * sr
                let d = z0 * cs + x * sn, si = (x * cs - z0 * sn) * -q.seite, a = m.schwanz + x * q.uf + z0 * q.of + n * q.on, b = a + d * q.len + n * (q.on2 - q.on)
                let nr = simd_normalize(n + si * q.roll); rahmen.append(Rahmen(a: a, b: b, sa: si, sb: si, na: nr, nb: nr, d: d, bieg: 0)); continue
            }
            let S = q.seite > 0 ? R : L, s = q.seite, kn = S.kn, f = S.f, H = S.h
            let pa = kn[0] * q.w.x + kn[1] * q.w.y + kn[2] * q.w.z + kn[3] * q.w.w + SIMD2(q.uf * (1 - f), q.of * (q.art > 0.5 ? 1 - 0.95 * f : 1))
            var d2 = SIMD2<Float>(0, 1), pb = pa
            if q.art > 0.5 { pb = kn[0] * q.w2.x + kn[1] * q.w2.y + kn[2] * q.w2.z + kn[3] * q.w2.w + SIMD2(0, q.of2 * (1 - 0.95 * f)); let e = pb - pa; d2 = e / max(1e-5, simd_length(e)) }
            else { let t = q.th0 + (q.th1 - q.th0) * f + H.pfeil * (1 - 0.35 * f); d2 = [cos(t), sin(t)]; pb = pa + d2 * (q.len * (1 + (q.lenF - 1) * f)) }
            let (u, w, n) = achsen(H.flap * q.fl, H.inc * q.fl, s), wr = kn[2]
            func raum(_ p: SIMD2<Float>, _ z: Float, _ k: Float) -> (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, SIMD3<Float>) {
                // Hand dreht um das Handgelenk weiter
                let ps = H.hand * k, ta = H.dreh * k, c1 = cos(ps), s1 = sin(ps), c2 = cos(ta), s2 = sin(ta), hu = u * c1 + n * s1, hn0 = n * c1 - u * s1, hw = w * c2 - hn0 * s2, hn = hn0 * c2 + w * s2, r = p - wr
                let o = m.schulter * SIMD3(s, 1, 1) + u * wr.x + w * wr.y
                return (o + hu * r.x + hw * r.y + hn * z, hu, hw, hn)
            }
            let A = raum(pa, q.on, q.k), B = raum(pb, q.on2, q.k2), sd = SIMD2(-d2.y, d2.x); var ra = q.art > 0.5 ? A.2 : A.1 * sd.x + A.2 * sd.y, rb = q.art > 0.5 ? B.2 : B.1 * sd.x + B.2 * sd.y
            var a = A.0, b = B.0, na = A.3, nb = B.3
            if h.an > 0.001 {
                let t = h.an, hoch = q.foN + 0.03 * m.rumpf, X = anliegend(pa.x, pa.y, q.on * 0.25 + (q.art > 0.5 ? hoch * 0.15 : hoch * q.r1), s, h.plus), Y = anliegend(pb.x, pb.y, q.on2 * 0.35 + hoch, s, h.plus), z = SIMD3<Float>(0, 0, 1)
                a += (X.0 - a) * t; b += (Y.0 - b) * t; na = simd_normalize(na + (X.2 - na) * t); nb = simd_normalize(nb + (Y.2 - nb) * t)
                let xa = q.art > 0.5 ? z : X.1 * sd.x + z * sd.y, xb = q.art > 0.5 ? z : Y.1 * sd.x + z * sd.y; ra += (xa - ra) * t; rb += (xb - rb) * t
            }
            let d = simd_normalize(b - a)
            func recht(_ r: SIMD3<Float>, _ n: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>) { var e = r - d * simd_dot(r, d); e = simd_normalize(e); var g = n - d * simd_dot(n, d); g = simd_normalize(g - e * simd_dot(g, e)); let c = cos(q.roll), t = sin(q.roll); return (e * c - g * t, g * c + e * t) }
            let (s1, n1) = recht(ra, na), (s2, n2) = recht(rb, nb)
            rahmen.append(Rahmen(a: a, b: b, sa: s1, sb: s2, na: n1, nb: n2, d: d, bieg: q.bieg * H.last * (1 - h.an) * q.len, eng: q.art > 0.5 ? 1 - 0.97 * h.an : 1, rund: q.art > 0.5 ? 0 : h.an * schmieg))
        }
        // Angelegt schmiegen sich die Federn quer um den Rumpf, statt als flache Karten abzustehen
        rahmen.withUnsafeBufferPointer { ra in ecke.withUnsafeBufferPointer { ek in lage.withUnsafeBufferPointer { la in normal.withUnsafeBufferPointer { no in
            for i in 0..<ek.count {
                let r = ra[Int(ek[i])], v = la[i], t = v.x, si = r.sa + (r.sb - r.sa) * t, n = r.na + (r.nb - r.na) * t, e = no[i], bo = r.bieg * t * t - r.rund * v.y * v.y * 0.5
                p[i] = r.a + (r.b - r.a) * t + si * (v.y * r.eng) + n * (v.z * r.eng + bo)
                nn[i] = simd_normalize(r.d * (e.x - 2 * r.bieg * t * e.z / max(0.01, simd_length(r.b - r.a))) + si * (e.y + r.rund * v.y * e.z) + n * e.z)
            }
        } } } }
    }

    /// Gelenke des Leibs: 0 Rumpf, 1 Hals, 2 Kopf, je Seite (rechts zuerst) Schenkel, Lauf, Fuss und acht Zehenglieder. Drehungen um den Gelenkpunkt in Ruhelage
    static let gelenke = 3 + 2 * 11 + 2
    func gelenkpunkte() -> [SIMD3<Float>] {
        var r: [SIMD3<Float>] = [.zero, m.hals, m.kopf]
        for s: Float in [1, -1] {
            let h = m.huefte * SIMD3(s, 1, 1), k = h - SIMD3(0, m.schenkel, 0), f = k - SIMD3(0, m.lauf, 0); r += [h, k, f]
            for z in 0..<4 { let d = zehe(z, s); r += [f + d * m.fuss * 0.16, f + d * m.fuss * 0.58] }
        }
        r += [m.ohr, m.ohr * SIMD3(-1, 1, 1)]; return r
    }
    /// Richtung der Zehen im Stand: innen, Mitte, aussen, hinten
    func zehe(_ i: Int, _ s: Float) -> SIMD3<Float> { let w: [Float] = [-0.62, 0.02, 0.66, .pi]; return [sin(w[i]) * s, 0, -cos(w[i])] }
    /// Beinwinkel, wenn der Rumpf um `tief` sinkt und der Fuss an seinem Platz bleibt
    private func gebeugt(_ p: SIMD4<Float>, _ tief: Float, _ neigung: Float, _ vor: Float = 0, _ kipp: Float = 0) -> SIMD4<Float> {
        guard abs(tief) + abs(vor) + abs(kipp) > 0.0002 else { return p }; let S = m.schenkel, L = m.lauf, t1 = p.x, t2 = p.x + p.y, hy = m.huefte.y, hz = m.huefte.z
        // Fuss in Ruhe, vom Rumpf aus gesehen; kippt der Rumpf, dreht sich der Ort in seinem Rahmen zurueck
        let Y: Float = hy - S * cos(t1) - L * cos(t2), Z: Float = hz + S * sin(t1) + L * sin(t2), ck: Float = cos(kipp), sk: Float = sin(kipp), cn: Float = cos(neigung), sn: Float = sin(neigung)
        var y: Float = Y * ck + Z * sk - hy; y += cn * tief - sn * vor; var z: Float = Z * ck - Y * sk - hz; z -= sn * tief + cn * vor
        var D = (y * y + z * z).squareRoot(); let kurz = abs(S - L) + 0.06 * (S + L); if D < kurz { y *= kurz / D; z *= kurz / D; D = kurz }; D = min(D, (S + L) * 0.999); let phi = atan2(z, -y), sg: Float = p.y < 0 ? -1 : 1, a = acos(klemme((S * S + D * D - L * L) / (2 * S * D), -1, 1)), b = acos(klemme((L * L + D * D - S * S) / (2 * L * D), -1, 1))
        let n1 = phi - a * sg, n2 = phi + b * sg; return SIMD4(n1, n2 - n1, t2 + p.z + kipp - n2, p.w)
    }
    /// Wie viel breiter und hoeher der Rumpf mit aufgeplustertem Gefieder wird
    static let bausch = SIMD2<Float>(0.19, 0.15)
    /// Anteil des Halses an der Kopfdrehung: Eulen drehen den Schaedel unter dem Gefieder, der Hals nickt nur mit
    func halsanteil(_ q: simd_quatf) -> simd_quatf {
        let eins = simd_quatf(angle: 0, axis: [0, 1, 0]); if !m.eule { return simd_slerp(eins, q, 0.45) }
        let hoch = q.act(SIMD3<Float>(0, 1, 0)), w: Float = atan2(hoch.z, hoch.y), nick = simd_quatf(angle: w, axis: [1, 0, 0]), dreh = nick.inverse * q
        return simd_quatf(angle: w * 0.34, axis: [1, 0, 0]) * simd_slerp(eins, dreh, 0.30)
    }
    /// Lage aller Gelenke als Matrizen im Modellraum
    func knochen(_ h: Haltung) -> [simd_float4x4] {
        let o = gelenkpunkte(); var r = [simd_float4x4](repeating: matrix_identity_float4x4, count: Gefieder.gelenke)
        func um(_ p: SIMD3<Float>, _ q: simd_quatf, _ gr: Float = 1) -> simd_float4x4 { var t = simd_float4x4(q); if gr != 1 { t.columns.0 *= gr; t.columns.1 *= gr; t.columns.2 *= gr }; let v = p - q.act(p) * gr; t.columns.3 = [v.x, v.y, v.z, 1]; return t }
        func kq(_ a: Float) -> simd_quatf { simd_quatf(angle: -h.kopf.x * a, axis: [0, 1, 0]) * simd_quatf(angle: h.kopf.y * a, axis: [1, 0, 0]) * simd_quatf(angle: -h.kopf.z * a, axis: [0, 0, 1]) }
        r[0].columns.0.x = 1 + Gefieder.bausch.x * h.plus; r[0].columns.1.y = 1 + Gefieder.bausch.y * h.plus; let gross = 1 + 0.07 * h.plus
        if let q = h.kopfQ { let a = halsanteil(q) * simd_quatf(angle: h.hals, axis: [1, 0, 0]); r[1] = um(o[1], a, gross); r[2] = r[1] * um(o[2], a.inverse * q) } else { r[1] = um(o[1], kq(0.45), gross); r[2] = r[1] * um(o[2], kq(0.55)) }
        for i in 0..<2 { r[25 + i] = r[2] * um(o[25 + i], simd_quatf(angle: (1 - h.ohr) * 1.18, axis: [1, 0, 0]) * simd_quatf(angle: (1 - h.ohr) * (i == 0 ? 0.25 : -0.25), axis: [0, 0, 1])) }
        for i in 0..<2 {
            let b = 3 + i * 11, s: Float = i == 0 ? 1 : -1, tr = h.tritt[i], p = gebeugt(h.bein[i], h.knicks + tr.y, h.neigung, tr.x, h.kipp), x = SIMD3<Float>(1, 0, 0), seit = simd_quatf(angle: klemme(tr.z / max(0.01, m.schenkel + m.lauf), -0.5, 0.5), axis: [0, 0, 1])
            r[b] = um(o[b], seit * simd_quatf(angle: -p.x, axis: x), 1 - 0.34 * h.einzug - 0.46 * weich(0.6, 1, h.einzug)); r[b].columns.3 += SIMD4(-s * 0.08, m.eule ? -0.06 : 0.06, -0.42, 0) * (h.einzug * m.rumpf); r[b + 1] = r[b] * um(o[b + 1], simd_quatf(angle: -p.y, axis: x)); r[b + 2] = r[b + 1] * um(o[b + 2], simd_quatf(angle: -p.z, axis: x))
            // Hosen: im Sitzen dicker, ohne Lauf und Fuss mitzuvergroessern
            if h.plus > 0.01 { var g = matrix_identity_float4x4; let k = 1 + 0.08 * h.plus; g.columns.0.x = k; g.columns.2.z = k; g.columns.3 = [o[b].x * (1 - k), 0, o[b].z * (1 - k), 1]; r[b] = r[b] * g }
            for z in 0..<4 { let d = zehe(z, s), ax = simd_normalize(simd_cross(d, [0, -1, 0])); r[b + 3 + z * 2] = r[b + 2] * um(o[b + 3 + z * 2], simd_quatf(angle: p.w * 0.95 - 0.10, axis: ax)); r[b + 4 + z * 2] = r[b + 3 + z * 2] * um(o[b + 4 + z * 2], simd_quatf(angle: p.w * 1.15, axis: ax)) }
        }
        return r
    }
}
