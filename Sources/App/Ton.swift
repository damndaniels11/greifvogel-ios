import AVFoundation

/// Echte Aufnahmen aus dem Tierstimmenarchiv Berlin und von xeno-canto (ueber Wikimedia Commons), beim Start vollstaendig in den Speicher gelesen
final class Rufe {
    static let da = Rufe(); private var lager: [String: (p: UnsafeMutablePointer<Float>, n: Int)] = [:], schloss = NSLock()
    func lade(_ rate: Double) {
        DispatchQueue.global(qos: .utility).async { [self] in
            geraeusche(rate); guard let ziel = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false) else { return }
            for u in Bundle.main.urls(forResourcesWithExtension: "m4a", subdirectory: nil) ?? [] {
                guard let f = try? AVAudioFile(forReading: u), f.length > 0, let ein = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: ein)) != nil, let w = AVAudioConverter(from: f.processingFormat, to: ziel), let aus = AVAudioPCMBuffer(pcmFormat: ziel, frameCapacity: AVAudioFrameCount(Double(f.length) * rate / f.processingFormat.sampleRate) + 4096) else { continue }
                var gegeben = false; w.convert(to: aus, error: nil) { _, st in if gegeben { st.pointee = .endOfStream; return nil }; gegeben = true; st.pointee = .haveData; return ein }; let n = Int(aus.frameLength); guard n > 0, let q = aus.floatChannelData else { continue }
                let p = UnsafeMutablePointer<Float>.allocate(capacity: n); p.update(from: q[0], count: n); schloss.lock(); lager[u.deletingPathExtension().lastPathComponent] = (p, n); schloss.unlock()
            }
        }
    }
    /// Leise Geraeusche der Beute, selbst erzeugt: Rascheln in Laub und Gras, dumpfes Knistern unter dem Schnee, feines Piepen
    private func geraeusche(_ rate: Double) {
        let R = Float(rate); var z = Zufall(4711); func fertig(_ n: String, _ a: [Float]) { let p = UnsafeMutablePointer<Float>.allocate(capacity: a.count); p.update(from: a, count: a.count); schloss.lock(); lager["r_" + n] = (p, a.count); schloss.unlock() }
        for k in 0..<6 {
            let n = Int(R * z.f(0.30, 0.75)); var a = [Float](repeating: 0, count: n), b = a; let stuecke = Int(z.f(9, 26))
            for _ in 0..<stuecke {
                let i0 = Int(z.f(0, 0.9) * Float(n)), l = Int(R * z.f(0.003, 0.016)), g: Float = z.f(0.2, 1); var lp: Float = 0, hp: Float = 0
                for j in 0..<l where i0 + j < n { let r: Float = z.f(-1, 1); hp += (r - hp) * 0.30; let v: Float = r - hp; lp += (v - lp) * 0.55; let u: Float = Float(j) / Float(l), an: Float = min(1, Float(j) / 12), e: Float = exp(-5 * u) * an * g; a[i0 + j] += lp * e; b[i0 + j] += hp * e * 0.7 }
            }
            var t: Float = 0; for i in 0..<n { t += (b[i] - t) * 0.16; b[i] = t * 1.7 }; fertig("rascheln\(k)", a); fertig("schnee\(k)", b)
        }
        for k in 0..<3 { let n = Int(R * 0.30); var a = [Float](repeating: 0, count: n); for q in 0..<(2 + k) { let t0: Float = 0.01 + 0.075 * Float(q), i0 = Int(R * t0), l = Int(R * 0.045), f0: Float = 5200 + 700 * Float(k); var ph: Float = 0; for j in 0..<l where i0 + j < n { let u: Float = Float(j) / Float(l), h: Float = sin(u * 3.14), fr: Float = f0 + 2100 * h; ph += fr / R; let w: Float = sin(ph * 6.2832); a[i0 + j] += w * h * 0.5 } }; fertig("piep\(k)", a) }
    }
    func hole(_ n: String) -> (UnsafePointer<Float>, Int)? { schloss.lock(); defer { schloss.unlock() }; return lager["r_" + n].map { (UnsafePointer($0.p), $0.n) } }
}

/// Windrauschen, Fluegelschlag und Stimmen, direkt erzeugt und im Raum verteilt
final class Ton {
    fileprivate struct Spur { var noten: [Note] = [], t: Float = 0, ende: Float = 0, l: Float = 0, r: Float = 0, phase: Float = 0, tief: Float = 0; var an = false; var p: UnsafePointer<Float>? = nil, n = 0, i = 0, dumpf: Float = 1, eigen = false, blende: Float = 1
        /// Laufzeit zu beiden Ohren in Abtastwerten, Kopfschatten, Abspieltempo
        var dl = 0, dr = 0, kl: Float = 1, kr: Float = 1, tr: Float = 0, schnell: Float = 1, x: Float = 0 }
    private let maschine = AVAudioEngine(); private var spuren = [Spur](repeating: Spur(), count: 16), warte = [(Spur)](), riegel = NSLock()
    private var laut: Float = 0, hell: Float = 0.1, schlag: Float = 0, phase: Float = 0, leise: Float = 1, naechster: Float = 5, kraehen: Float = 0, umgebung: Float = 3, grillen: Float = 1, summ: Float = 0, summIst: Float = 0, summSeite: Float = 0, still = false, sass = false, rollen = SIMD2<Float>(0, 0), diesel = SIMD2<Float>(0, 0), regen: Float = 0, boe: Float = 0
    /// Regen prasselt, Wind rauscht in den Kronen
    func wetter(regen: Float, wind: Float) { self.regen = regen; boe = wind }
    /// Reifenrauschen und Dieselmotoren in der Naehe: Staerke und Seite
    func strasse(_ r: SIMD2<Float>, _ d: SIMD2<Float>) { rollen = r; diesel = d }
    func start() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient); try? AVAudioSession.sharedInstance().setActive(true)
        let rate = maschine.outputNode.outputFormat(forBus: 0).sampleRate; guard rate > 0, let fmt = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return }
        Rufe.da.lade(rate); let dt = 1 / Float(rate)
        let q = AVAudioSourceNode(format: fmt) { [weak self] _, _, n, liste in
            guard let s = self else { return noErr }; let p = UnsafeMutableAudioBufferListPointer(liste), links = p[0].mData!.assumingMemoryBound(to: Float.self), rechts = p[p.count > 1 ? 1 : 0].mData!.assumingMemoryBound(to: Float.self); s.fuelle(links, rechts, Int(n), dt); return noErr
        }
        maschine.attach(q); maschine.connect(q, to: maschine.mainMixerNode, format: fmt); try? maschine.start()
    }
    /// Was die Klangerzeugung von einem Abschnitt zum naechsten behaelt
    private struct Zustand { var a: Float = 0, b: Float = 0, saat: UInt32 = 1, l: Float = 0, w0: Float = 0, w1: Float = 0, w2: Float = 0, wz: Float = 0, r1: Float = 0, r2: Float = 0, r3: Float = 0, ro = SIMD2<Float>(0, 0), di = SIMD2<Float>(0, 0), dp: Float = 0, dv: Float = 0, ra: Float = 0, h1: Float = 0, h2: Float = 0, tr: Float = 0, tf: Float = 2000, tp: Float = 0 }
    private var z = Zustand()
    /// Rechnet die naechsten `n` Abtastwerte fuer beide Ohren. Laeuft auf dem Tonfaden
    private func fuelle(_ links: UnsafeMutablePointer<Float>, _ rechts: UnsafeMutablePointer<Float>, _ n: Int, _ dt: Float) {
        var a = z.a, b = z.b, saat = z.saat, l = z.l, w0 = z.w0, w1 = z.w1, w2 = z.w2, wz = z.wz, r1 = z.r1, r2 = z.r2, r3 = z.r3, ro = z.ro, di = z.di, dp = z.dp, dv = z.dv, ra = z.ra, h1 = z.h1, h2 = z.h2, tr = z.tr, tf = z.tf, tp = z.tp
        if riegel.try() { for w in warte { if let k = spuren.firstIndex(where: { !$0.an }) { spuren[k] = w } }; warte.removeAll(keepingCapacity: true); riegel.unlock() }
        for i in 0..<n {
            saat = saat &* 1664525 &+ 1013904223; let r = Float(Int32(bitPattern: saat)) / 2147483648
            a += (r - a) * hell; b += (a - b) * hell; let wisch = schlag * max(0, sin(phase * 6.2832)) * leise; l += (laut * (1 + wisch * 2.2) - l) * 0.002
            var x = b * l, y = b * l
            for k in 0..<16 where spuren[k].an { if still, spuren[k].eigen { spuren[k].blende -= dt * 7; if spuren[k].blende <= 0 { spuren[k].an = false; continue } }; let v = spuren[k].naechste(dt, r) * spuren[k].blende; x += v.x * spuren[k].l; y += v.y * spuren[k].r }
            // Wespen: mehrere leicht verstimmte Fluegelschlaege um 200 Hz
            summIst += (summ - summIst) * 0.0004
            if summIst > 0.0005 { wz += dt; w0 += 196 * dt; w1 += (227 + 9 * sin(wz * 5)) * dt; w2 += (243 + 14 * sin(wz * 3.1)) * dt; if w0 > 1 { w0 -= 1 }; if w1 > 1 { w1 -= 1 }; if w2 > 1 { w2 -= 1 }; let q = ((w0 - 0.5) * (0.6 + 0.4 * sin(wz * 7)) + (w1 - 0.5) * (0.6 + 0.4 * sin(wz * 4.3 + 1)) + (w2 - 0.5) * (0.5 + 0.5 * sin(wz * 2.7 + 2))) * summIst; x += q * (1 - max(0, summSeite) * 0.6); y += q * (1 + min(0, summSeite) * 0.6) }
            // Autos rauschen vorbei, Trecker tuckern: Zuendungen um 42 Hz, jede ein kurzer, gedaempfter Schlag
            ro += (rollen - ro) * 0.0003; di += (diesel - di) * 0.0003
            if ro.x > 0.0008 || di.x > 0.0008 {
                r1 += (r - r1) * 0.11; r2 += (r1 - r2) * 0.07; r3 += (r2 - r3) * 0.006; let w = (r2 - r3) * ro.x * 1.5; dp += 42 * dt; if dp > 1 { dp -= 1; dv = 1 + 0.35 * r }; dv *= 1 - 95 * dt
                let m = (dv * sin(dp * 11) * 0.34 + r2 * dv * 1.4) * di.x; x += w * (1 - 0.6 * max(0, ro.y)) + m * (1 - 0.6 * max(0, di.y)); y += w * (1 - 0.6 * max(0, -ro.y)) + m * (1 - 0.6 * max(0, -di.y))
            }
            // Regen: helles Rauschen und einzelne Tropfen
            ra += (regen - ra) * 0.00008
            if ra > 0.002 {
                h1 += (r - h1) * 0.22; h2 += ((r - h1) - h2) * 0.45; if abs(r) > 0.9978 { tr = 1; tf = 1500 + 2900 * abs(a * 3).truncatingRemainder(dividingBy: 1) }; tr *= 1 - 210 * dt; tp += tf * dt; if tp > 1 { tp -= 1 }
                let w = h2 * ra * 0.050 + sin(tp * 6.2832) * tr * ra * 0.022; x += w; y += w * 0.94 + h1 * ra * 0.004
            }
            links[i] = tanh(x); rechts[i] = tanh(y)
        }
        z.a = a; z.b = b; z.saat = saat; z.l = l; z.w0 = w0; z.w1 = w1; z.w2 = w2; z.wz = wz; z.r1 = r1; z.r2 = r2; z.r3 = r3; z.ro = ro; z.di = di; z.dp = dp; z.dv = dv; z.ra = ra; z.h1 = h1; z.h2 = h2; z.tr = tr; z.tf = tf; z.tp = tp
    }
    func mische(_ f: Flug, _ a: Art) { let v = min(1, f.v / 36), sturz = weich(30, 80, f.v); laut = f.lage == .flug ? 0.22 + v * v * 2.2 + sturz * 3 : 0.11; laut += boe * 0.55; hell = 0.03 + v * 0.18 + sturz * 0.2 + boe * 0.05; schlag = f.schlagKraft; phase = f.schlagPhase; leise = a.eule ? 0.06 : 1 }
    /// Laesst eine Stimme an einem Ort erklingen; gehoert wird vom Vogel mit Kurs `kurs`. Die Aufnahme hat Vorrang, nur wo es keine gibt, wird der Ruf nachgebildet
    func stimme(_ id: String, weib: Bool = false, _ staerke: Float, von: V3? = nil, ohr: V3 = V3(0, 0, 0), kurs: Float = 0, eigen: Bool = false, schnell: Float = 1, kurz: Float = 0) {
        var s = Spur(), g = staerke, seite: Float = 0, fern: Float = 0; if let q = Rufe.da.hole(id + (weib ? "_w" : "_m")) ?? Rufe.da.hole(id) ?? Rufe.da.hole(id + (weib ? "_m" : "_w")) { s.p = q.0; s.n = kurz > 0 ? min(q.1, Int(kurz * schnell * 48000)) : q.1; g *= 1.5; s.schnell = schnell } else { let n = Stimme.ruf(id, weib: weib); guard !n.isEmpty else { return }; s.noten = n; s.ende = n.map { $0.t + $0.d }.max()! }
        if let p = von { let d = p - ohr, L = laenge(d); fern = L; g *= 28 / max(28, L); seite = L > 1 ? sin(atan2(d.x, -d.z) - kurs) * min(1, L / 12) : 0 }
        // Ferne Rufe klingen dumpfer: die Luft schluckt die hohen Toene zuerst
        s.dumpf = 1 / (1 + max(0, fern - 30) * 0.006); if g < 0.008 { return }; s.l = g * (1 - 0.65 * max(0, seite)); s.r = g * (1 - 0.65 * max(0, -seite)); s.an = true; s.eigen = eigen
        // Raeumlich: der Schall braucht zum abgewandten Ohr bis zu 0,6 Tausendstelsekunden laenger und kommt dort dumpfer an; von hinten klingt alles matter
        if let p = von { let d = p - ohr, L = laenge(d); if L > 1 { let w = atan2(d.x, -d.z) - kurs, q = sin(w), vorn = cos(w), dt = Int(abs(q) * 30); if q > 0 { s.dl = dt; s.kl = 1 - 0.55 * q } else { s.dr = dt; s.kr = 1 + 0.55 * q }; if vorn < 0 { s.dumpf *= 1 + 0.45 * vorn } } }
        riegel.lock(); if warte.count < 6 { warte.append(s) }; riegel.unlock()
    }
    /// Spieler, Partner und die Tiere ringsum
    func stimmen(_ s: Spiel, _ dt: Float) {
        let f = s.flug, b = s.balz
        // Wer im Sitzen ruft und dann abfliegt, bricht den Ruf ab
        let sitzt = f.lage != .flug; if sass, !sitzt { still = true }; sass = sitzt
        if b.spielerRuft > 0 { still = false; stimme(b.spielerRuft == 3 ? "klatsch" : s.art.id, 0.34, eigen: true); b.spielerRuft = 0 }
        if b.partnerRuft > 0 { stimme(s.art.id, weib: true, 0.5, von: b.vogel.pos, ohr: f.pos, kurs: f.kurs); b.partnerRuft = 0 }
        kraehen -= dt; if s.gehasst, kraehen < 0, let t = s.natur.tiere.filter({ $0.tun == .hasst }).randomElement() { kraehen = Float.random(in: 0.8...1.9); stimme("kraehe_hass", 0.3, von: t.ort, ohr: f.pos, kurs: f.kurs) }
        umgebungstoene(s, dt); beutegeraeusche(s, dt); naechster -= dt; guard naechster < 0 else { return }; naechster = Float.random(in: 2.2...5)
        let hell = s.lauf.licht > 0.4, liste: [TierArt: String] = hell ? [.kraehe: "kraehe", .taube: "taube", .lerche: "lerche", .sperling: "sperling", .fasan: "fasan", .star: "star", .ente: "ente"] : [.ente: "ente"]
        // Greife rufen am Tag, Eulen in der Nacht; grosse Rufe tragen weit
        func name(_ t: Tier) -> String? { if let v = t.vogel { return t.tun != .schlaeft && Art.mit(v).eule != hell ? v : nil }; return liste[t.art] }
        func weit(_ t: Tier) -> Float { t.vogel == "uhu" ? 900 : t.vogel == "waldkauz" ? 600 : t.vogel != nil ? 420 : 260 }
        let da = s.natur.tiere.filter { $0.aktiv && name($0) != nil && $0.tun != .gefangen && $0.tun != .uebergeben && $0.tun != .angreift && laenge($0.ort - f.pos) < weit($0) && ($0.art != .lerche || $0.tun == .singt) }
        if let t = da.randomElement(), let n = name(t) { stimme(n, t.art == .lerche ? 0.5 : t.vogel == "uhu" || t.vogel == "waldkauz" ? 0.5 : 0.26, von: t.ort, ohr: f.pos, kurs: f.kurs) }
    }
    private var raschel: Float = 1, bettel: Float = 2
    /// Eulen und Weihen hoeren Maeuse laufen: aus der echten Richtung, auch unter dem Schnee. Beim Lauschen tritt alles andere zurueck. Dazu betteln die eigenen Jungen
    private func beutegeraeusche(_ s: Spiel, _ dt: Float) {
        let f = s.flug; raschel -= dt; bettel -= dt
        if let q = s.familie, let n = s.nest, bettel < 0 { bettel = Float.random(in: 0.5...1.6); let laut = q.da.map { q.jungen[$0].bettelt * q.jungen[$0].hunger }.max() ?? 0; if laut > 0.15 { let an = q.da.randomElement()!, j = q.jungen[an], klein = 1 - j.alter / q.d.nest, ort = s.natur.tiere.first { $0.jung == j.saat && $0.aktiv }?.ort ?? n.ort; stimme(s.art.id, weib: true, 0.20 * laut, von: ort, ohr: f.pos, kurs: f.kurs, schnell: 1.25 + 0.65 * max(0, klein), kurz: 0.9) } }
        guard raschel < 0 else { return }; let ohr: Float = s.art.eule ? 1 : s.art.id.hasSuffix("weihe") ? 0.5 : 0; guard ohr > 0, f.v < 14 || f.lage != .flug else { raschel = 0.5; return }; let lauscht = s.lauschen || f.ruetteln > 0.5, weit: Float = lauscht ? 85 : 45
        let da = s.natur.tiere.filter { ($0.art == .feldmaus || $0.art == .waldmaus || $0.art == .ratte || $0.art == .igel) && $0.aktiv && $0.tun != .gefangen && $0.tun != .imBau && laenge($0.ort - f.pos) < weit }; guard !da.isEmpty else { raschel = 0.4; return }
        raschel = Float.random(in: 0.12...0.5) / Float(min(3, da.count)); guard let t = da.randomElement() else { return }; let laeuft = t.tempo > 0.05, d = laenge(t.ort - f.pos); if !laeuft, Float.random(in: 0...1) < 0.55 { return }
        let g = ohr * s.wetter.gehoer * (laeuft ? 1 : 0.5) * (lauscht ? 1.5 : 0.8) * (t.art == .igel || t.art == .ratte ? 1.5 : 1) * min(1, 30 / max(8, d)), schnee = s.wetter.schneedecke > 0.5, k = Int.random(in: 0..<6)
        if Float.random(in: 0...1) < 0.07, t.art != .igel { stimme("piep\(k % 3)", 0.05 * g, von: t.ort, ohr: f.pos, kurs: f.kurs) } else { stimme((schnee ? "schnee" : "rascheln") + "\(k)", 0.13 * g, von: t.ort, ohr: f.pos, kurs: f.kurs) }
    }
    /// Was im Revier zu hoeren ist, ohne dass man das Tier sieht: Gesang aus Hecken und Kronen, abends Grillen, nachts schreckende Rehe; dazu das Summen am Wespennest
    private func umgebungstoene(_ s: Spiel, _ dt: Float) {
        let f = s.flug, licht = s.lauf.licht, tief = weich(140, 25, s.hoeheUeberGrund), hier = s.welt.boden(f.pos.x, -f.pos.z)
        var nah: (Float, V3)? = nil; for (_, p) in s.natur.nester { let d = laenge(p - f.pos); if d < nah?.0 ?? 26 { nah = (d, p) } }; if s.graben > 0 { summ = 0.16 } else if let (d, p) = nah { summ = 0.10 * weich(24, 1, d); summSeite = sin(atan2(p.x - f.pos.x, -(p.z - f.pos.z)) - f.kurs) * min(1, d / 6) } else { summ = 0 }
        umgebung -= dt; if umgebung < 0, tief > 0.02, licht > 0.15 {
            umgebung = Float.random(in: 2.5...7) / (licht < 0.7 ? 1.6 : 1); let w = Float.random(in: 0...6.28), r = Float.random(in: 18...75), x = f.pos.x + sin(w) * r, n = -f.pos.z + cos(w) * r, b = s.welt.boden(x, n), y = s.welt.hoehe(x, n)
            let wahl: [String] = b == .wald ? ["buchfink", "moench", "kohlmeise", "amsel", "taube"] : b == .siedlung || b == .haus ? ["amsel", "kohlmeise", "sperling", "star"] : b == .gebuesch || b == .obst ? ["moench", "amsel", "goldammer", "kohlmeise", "star", "buchfink"] : hier == .acker || b == .acker || b == .wiese ? ["goldammer", "lerche"] : ["amsel", "goldammer"]
            stimme(licht < 0.6 ? "amsel" : wahl.randomElement()!, 0.20 * tief, von: V3(x, y + 6, -n), ohr: f.pos, kurs: f.kurs)
        }
        grillen -= dt; if grillen < 0, tief > 0.02 {
            grillen = 8; let b = hier; if licht < 0.5, b == .wiese || b == .acker || b == .sonst || b == .obst || b == .gebuesch { let w = Float.random(in: 0...6.28), x = f.pos.x + sin(w) * 22, n = -f.pos.z + cos(w) * 22; stimme(Bool.random() ? "feldgrille" : "heupferd", 0.10 * tief, von: V3(x, s.welt.hoehe(x, n), -n), ohr: f.pos, kurs: f.kurs) }
            if licht < 0.25, Float.random(in: 0...1) < 0.06 { let w = Float.random(in: 0...6.28), x = f.pos.x + sin(w) * 90, n = -f.pos.z + cos(w) * 90; stimme("reh", 0.35, von: V3(x, s.welt.hoehe(x, n), -n), ohr: f.pos, kurs: f.kurs) }
        }
    }
}
private extension Ton.Spur {
    mutating func naechste(_ dt: Float, _ rausch: Float) -> SIMD2<Float> {
        if let q = p {
            let j = Int(x); if j >= n - 1 + 30 { an = false; p = nil; return .zero }; func lies(_ k: Int) -> Float { k < 0 || k >= n - 1 ? 0 : q[k] + (q[k + 1] - q[k]) * (x - Float(j)) }
            tief += (lies(j - dl) - tief) * dumpf * kl; tr += (lies(j - dr) - tr) * dumpf * kr; x += schnell; return SIMD2(tief, tr)
        }
        t += dt; if t > ende { an = false; return .zero }; var v: Float = 0
        for n in noten where t >= n.t && t < n.t + n.d {
            let u = (t - n.t) / n.d, f = u < 0.35 ? n.f0 + (n.f1 - n.f0) * sin(u / 0.35 * 1.5708) : n.f1 + (n.f2 - n.f1) * ((u - 0.35) / 0.65), an = min(0.03, n.d * 0.25), h = min(1, (t - n.t) / an) * min(1, (n.t + n.d - t) / max(0.02, n.d * 0.35))
            phase += f * dt; if phase > 1000 { phase -= 1000 }; let p = phase * 6.2832; tief += (rausch - tief) * 0.5
            var w = sin(p) + n.o2 * sin(2 * p) + n.o3 * sin(3 * p + 0.4); if n.rau > 0 { w = w * (1 - 0.6 * n.rau) + (rausch - tief) * n.rau * 1.5 * (0.5 + 0.5 * sin(p)) }; if n.trill > 0 { w *= 1 - n.tiefe * (0.5 + 0.5 * sin((t - n.t) * n.trill * 6.2832)) }
            v += w * h * n.a
        }
        return SIMD2(v, v)
    }
}