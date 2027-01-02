import UIKit
import Metal
import simd

/// Was sich alle Voegel einer Art teilen: Gefieder, Federtafel, Augen
final class Vogelform {
    let id: String, art: Art, g: Gefieder, zahl: Int, folge: MTLBuffer, folgeZahl: Int, tex: MTLBuffer, farb: MTLBuffer, tafel: MTLTexture
    struct AugeFarbe { var iris: SIMD4<Float>, ring: SIMD4<Float>, lid = SIMD4<Float>(0, 0, 0, 0) }
    let auge: AugeFarbe
    /// Schnabelspitze in Ruhelage: der vorderste Punkt des Kopfs auf der Mittellinie
    private(set) var schnabel = V3(0, 0, 0)
    /// Haltung, in der der Schnabel die Beute unter den Fuessen erreicht. Einmal je Art gesucht
    private(set) lazy var bueck: Bueckform = {
        var b = Bewegung(art, sitzt: true), f = Flug(pos: V3(0, 0, 0), kurs: 0); f.lage = .ansitz; f.steh = art.steh; var h = b.schritt(f, 0.001); h.kopfQ = nil; h.plus = 0; h.kipp = 0
        return g.bueckform(h, nick: b.nick, steh: art.steh, schnabel: schnabel, vor: art.steh * 0.16, hoch: 0)
    }()
    /// Haltung, in der die Faenge im Flug den Schnabel erreichen
    private(set) lazy var luftgriff: Luftgriff = { var b = Bewegung(art, sitzt: false), f = Flug(pos: V3(0, 0, 0), kurs: 0); f.lage = .flug; f.v = art.vReise; return g.luftgriff(b.schritt(f, 0.001), schnabel: schnabel) }()
    private static var lager: [String: Vogelform] = [:]; private static let schloss = NSLock()
    /// `fein`: volle Zeichnung fuer den gespielten Vogel, sonst halbe Aufloesung
    static func fuer(_ id: String, fein: Bool) -> Vogelform {
        let k = id + (fein ? "+" : ""); schloss.lock(); let da = lager[k]; schloss.unlock(); if let f = da { return f }
        let f = Vogelform(id, fein); schloss.lock(); if fein { for q in lager.keys where q.hasSuffix("+") { lager[q] = nil } }; lager[k] = f; schloss.unlock(); return f
    }
    private init(_ i: String, _ fein: Bool) {
        id = i; art = Art.mit(i); g = Gefieder(Lader.roh("v_" + i)); let n = g.ecke.count, k = g.leib.count; zahl = n + k
        tex = Grafik.puffer(zahl * 8); farb = Grafik.puffer(zahl * 16); let t = tex.contents().bindMemory(to: SIMD2<Float>.self, capacity: zahl), f = farb.contents().bindMemory(to: SIMD4<Float>.self, capacity: zahl)
        // Federtafel: oben die Federn, darunter die Haut des Leibs und der Fluegel
        for v in 0..<n { let u = g.uv[v]; t[v] = SIMD2(u.x, u.y); f[v] = SIMD4(g.farbe[v], 0) }
        for v in 0..<k { let u = g.leibUV[v]; t[n + v] = SIMD2(u.x, u.y); let kn = Int(g.leibK[v].x); f[n + v] = SIMD4(g.leibF[v], u.y > 0.5 ? -1 : kn >= 4 && kn < 25 && (kn - 3) % 11 > 0 ? 0.6 : 0) }      // -1: weiches Kleingefieder
        let a = g.dreiecke + g.leibD.map { $0 + UInt32(n) }; folge = Grafik.folge(a); folgeZahl = a.count; tafel = Grafik.tafel("v_" + i, "a_" + i, halb: !fein)
        for v in 0..<k where g.leibK[v].x == 2 && abs(g.leib[v].x) < 0.004 && g.leib[v].z < schnabel.z { schnabel = g.leib[v] }
        let (ir, ring) = Vogelform.irisfarbe[i] ?? (0x3A2414, nil); func c(_ h: UInt32) -> V3 { func l(_ x: UInt32) -> Float { pow(Float(x & 255) / 255, 2.2) }; return V3(l(h >> 16), l(h >> 8), l(h)) }; let q = c(ir), r = c(ring ?? 0); auge = AugeFarbe(iris: SIMD4(q, art.eule ? 0.36 : 0.34), ring: SIMD4(r, ring == nil ? 0 : 1))
    }
    private static let irisfarbe: [String: (UInt32, UInt32?)] = ["wanderfalke": (0x2A1A10, 0xE8B81C), "baumfalke": (0x26170E, 0xE6B41C), "turmfalke": (0x26170E, 0xE6B41C), "merlin": (0x26170E, 0xE0AC22), "habicht": (0xE8901C, nil), "sperber": (0xF0A01E, nil), "maeusebussard": (0x4A2F1A, nil), "wespenbussard": (0xF0C020, nil), "rotmilan": (0xD9CFA0, nil), "schwarzmilan": (0x8A7A5A, nil), "rohrweihe": (0xE8C030, nil), "kornweihe": (0xF0CC2A, nil), "wiesenweihe": (0xF2CE2C, nil), "fischadler": (0xF0C424, nil), "uhu": (0xF07A10, nil), "waldkauz": (0x120C0A, nil), "waldohreule": (0xF2881A, nil), "schleiereule": (0x0E0A0C, nil), "steinkauz": (0xF4D02A, nil), "sumpfohreule": (0xF6D42C, nil), "raufusskauz": (0xF4D028, nil), "sperlingskauz": (0xF2CC26, nil), "habichtskauz": (0x1A100C, nil)]
}

/// Ein Vogel in der Szene. Jede Feder wird je Bild im Spielkern gestellt und direkt in den Grafikspeicher geschrieben
final class Vogel {
    let form: Vogelform; var bewegung: Bewegung, sichtbar = false, gross: Float = 1, wirftSchatten = true
    /// Wie stark der Wind im Gefieder zerrt: 0 Flaute ... 1 Sturm oder Sturzflug
    var wind: Float = 0.1; let nummer: Float
    private var puffer: [MTLBuffer] = [], stand = 0, kopfLage = matrix_identity_float4x4; private(set) var gestellt = false, fuesse = V3(0, 0, 0), fussRechts = V3(0, 0, 0)
    init(_ f: Vogelform, sitzt: Bool, saat: UInt64 = 7) { nummer = Float(saat % 97) * 0.37; form = f; bewegung = Bewegung(f.art, sitzt: sitzt, saat: saat); for _ in 0..<Zeichner.bilder { puffer.append(Grafik.puffer(f.zahl * 32)) } }
    /// Rechnet die Haltung aus; darf auf einem Nebenfaden laufen
    func rechne(_ h: Haltung) {
        gestellt = true; stand = (stand + 1) % puffer.count; let g = form.g, n = g.ecke.count, p = puffer[stand].contents().bindMemory(to: SIMD3<Float>.self, capacity: form.zahl * 2), q = p + form.zahl
        g.stelle(h, p, q); let b = g.knochen(h); kopfLage = b[2]; let o = g.gelenkpunkte(), sohle = V3(0, -g.m.fuss * 0.10, 0), f1 = b[5] * SIMD4(o[5] + sohle, 1), f2 = b[16] * SIMD4(o[16] + sohle, 1), fm = (f1 + f2) * 0.5; fuesse = V3(fm.x, fm.y, fm.z); fussRechts = V3(f1.x, f1.y, f1.z)
        g.leib.withUnsafeBufferPointer { l in g.leibN.withUnsafeBufferPointer { ln in g.leibK.withUnsafeBufferPointer { k in g.leibG.withUnsafeBufferPointer { w in
            for i in 0..<l.count {
                let a = b[Int(k[i].x)], v = SIMD4<Float>(l[i], 1), r = SIMD4<Float>(ln[i], 0), t = w[i]
                if t < 0.004 { let x = a * v, y = a * r; p[n + i] = SIMD3(x.x, x.y, x.z); q[n + i] = SIMD3(y.x, y.y, y.z) }
                else { let c = b[Int(k[i].y)], x = a * v * (1 - t) + c * v * t, y = a * r * (1 - t) + c * r * t; p[n + i] = SIMD3(x.x, x.y, x.z); q[n + i] = simd_normalize(SIMD3(y.x, y.y, y.z)) }
            }
        } } } }
    }
    /// Lage im Raum, bezogen auf die Kamera
    func matrix(_ kam: V3) -> simd_float4x4 { var m = simd_float4x4(bewegung.lage); m.columns.0 *= gross; m.columns.1 *= gross; m.columns.2 *= gross; let p = bewegung.ort - kam; m.columns.3 = SIMD4(p, 1); return m }
    /// Schnabelspitze in der Welt
    var schnabel: V3 { let q = kopfLage * SIMD4(form.schnabel, 1); return bewegung.ort + bewegung.lage.act(V3(q.x, q.y, q.z)) * gross }
    /// Wo die Faenge in der Welt zupacken. Was schmaler ist als der Abstand der Fuesse, haelt einer allein
    func fang(_ kg: Float) -> V3 { let breit = 0.085 * pow(max(0.005, kg), 1 / 3), ab = abs(fussRechts.x - fuesse.x); return bewegung.ort + bewegung.lage.act(fuesse + (fussRechts - fuesse) * weich(ab * 1.5, ab * 0.9, breit)) * gross }
    func augen(_ m: simd_float4x4) -> [simd_float4x4] {
        [Float(1), -1].map { s in let q = form.g.m, p = kopfLage * SIMD4(q.auge * V3(s, 1, 1), 1), d = kopfLage * SIMD4(q.augeVorn * V3(s, 1, 1), 0), hoch = norm(V3(d.x, d.y, d.z)), x = norm(simd_cross(hoch, V3(0, 0.1, 1))), z = simd_cross(x, hoch), r = q.augeR; return m * simd_float4x4([SIMD4(x * r, 0), SIMD4(hoch * r, 0), SIMD4(z * r, 0), p]) }
    }
    func lege(_ e: MTLRenderCommandEncoder) { e.setVertexBuffer(puffer[stand], offset: 0, index: 1) }
    func legeNormalen(_ e: MTLRenderCommandEncoder) { e.setVertexBuffer(puffer[stand], offset: form.zahl * 16, index: 2) }
}

/// Zeichnet alle Voegel, die aus einzelnen Federn bestehen
final class Vogelschar: Zeichenbar {
    var voegel: [Vogel] = []; private var liste: [(Vogel, simd_float4x4, Float)] = [], kugel: MTLBuffer, kugelFolge: MTLBuffer, kugelZahl: Int
    init() {
        var p: [Float] = [], i: [UInt32] = []; let a = 10, b = 20; for j in 0...a { for k in 0...b { let t = Float(j) / Float(a) * 1.75, w = Float(k) / Float(b) * 6.28319; p += [sin(t) * cos(w), cos(t), sin(t) * sin(w)] } }
        for j in 0..<a { for k in 0..<b { let q = UInt32(j * (b + 1) + k), c = UInt32(b + 1); i += [q, q + 1, q + c + 1, q, q + c + 1, q + c] } }; let ku = Grafik.puffer(p.count * 4); kugel = ku; p.withUnsafeBytes { ku.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }; kugelFolge = Grafik.folge(i); kugelZahl = i.count
    }
    func bereite(_ z: Zeichner, _ b: Blick) {
        liste.removeAll(keepingCapacity: true); for v in voegel where v.sichtbar && v.gestellt { let r = V3(repeating: v.form.art.spannweite * 0.7 * v.gross), d = laenge(v.bewegung.ort - b.ort); if d < 30 || b.sieht(v.bewegung.ort - r, v.bewegung.ort + r) { liste.append((v, v.matrix(b.ort), d)) } }; liste.sort { $0.2 < $1.2 }
    }
    func schatten(_ z: Zeichner, _ e: MTLRenderCommandEncoder, _ stufe: Int) {
        z.nimmSchatten(e, "vs_vogel_s", "fs_blatt_s"); let weit: Float = stufe == 0 ? 16 : stufe == 1 ? 45 : 80
        for (v, m, d) in liste where d < weit { var q = m; v.lege(e); e.setVertexBuffer(v.form.tex, offset: 0, index: 2); e.setVertexBytes(&q, length: 64, index: 5); e.setFragmentTexture(v.form.tafel, index: 0); e.drawIndexedPrimitives(type: .triangle, indexCount: v.form.folgeZahl, indexType: .uint32, indexBuffer: v.form.folge, indexBufferOffset: 0) }
    }
    func male(_ z: Zeichner, _ e: MTLRenderCommandEncoder) {
        guard !liste.isEmpty else { return }; z.nimm(e, "vs_vogel", "fs_vogel", .schnitt); z.setzeSchatten(e, 1)
        for (v, m, _) in liste { var q = m; v.lege(e); v.legeNormalen(e); e.setVertexBuffer(v.form.tex, offset: 0, index: 3); e.setVertexBuffer(v.form.farb, offset: 0, index: 4); e.setVertexBytes(&q, length: 64, index: 5); var w = SIMD4(v.wind, v.form.art.spannweite, v.nummer, 0); e.setVertexBytes(&w, length: 16, index: 6); e.setFragmentTexture(v.form.tafel, index: 0); e.drawIndexedPrimitives(type: .triangle, indexCount: v.form.folgeZahl, indexType: .uint32, indexBuffer: v.form.folge, indexBufferOffset: 0) }
        let t = z.rahmen.kamera.w, nacht = z.rahmen.licht.w; z.nimm(e, "vs_auge", "fs_auge", .voll); z.setzeSchatten(e, 0); e.setVertexBuffer(kugel, offset: 0, index: 1)
        for (v, m, d) in liste where d < 60 { let r = z.ring.lege(v.augen(m)); var f = v.form.auge; e.setVertexBuffer(r.b, offset: r.o, index: 2)
            // Alle paar Sekunden ein Lidschlag, selten doppelt; die Pupille folgt dem Licht
            let takt: Float = 3.4 + (v.nummer * 1.7).truncatingRemainder(dividingBy: 2.6), u = (t + v.nummer * 3).truncatingRemainder(dividingBy: takt), zu: Float = weich(0, 0.07, u) * weich(0.24, 0.12, u), langsam: Float = v.form.art.eule && Int((t + v.nummer * 3) / takt) % 3 == 0 ? weich(0, 0.16, u) * weich(0.75, 0.45, u) : 0; f.lid = SIMD4(max(zu, langsam), langsam, 0, 0); f.iris.w *= v.form.art.eule ? misch(0.84, 1.72, nacht) : misch(0.90, 1.32, nacht)
            e.setFragmentBytes(&f, length: 48, index: 1); e.drawIndexedPrimitives(type: .triangle, indexCount: kugelZahl, indexType: .uint32, indexBuffer: kugelFolge, indexBufferOffset: 0, instanceCount: 2) }
    }
}
