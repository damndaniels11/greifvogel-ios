import AVFoundation

/// Windrauschen, Fluegelschlag und Stimmen, direkt erzeugt und im Raum verteilt
final class Ton {
    fileprivate struct Spur { var noten: [Note] = [], t: Float = 0, ende: Float = 0, l: Float = 0, r: Float = 0, phase: Float = 0, tief: Float = 0; var an = false }
    private let maschine = AVAudioEngine(); private var spuren = [Spur](repeating: Spur(), count: 6), warte = [(Spur)](), riegel = NSLock()
    private var laut: Float = 0, hell: Float = 0.1, schlag: Float = 0, phase: Float = 0, leise: Float = 1, naechster: Float = 5, kraehen: Float = 0
    func start() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient); try? AVAudioSession.sharedInstance().setActive(true)
        let rate = maschine.outputNode.outputFormat(forBus: 0).sampleRate; guard rate > 0, let fmt = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return }
        var a: Float = 0, b: Float = 0, saat: UInt32 = 1, l: Float = 0; let dt = 1 / Float(rate)
        let q = AVAudioSourceNode(format: fmt) { [weak self] _, _, n, liste in
            guard let s = self else { return noErr }; let p = UnsafeMutableAudioBufferListPointer(liste), links = p[0].mData!.assumingMemoryBound(to: Float.self), rechts = p[p.count > 1 ? 1 : 0].mData!.assumingMemoryBound(to: Float.self)
            if s.riegel.try() { for w in s.warte { if let k = s.spuren.firstIndex(where: { !$0.an }) { s.spuren[k] = w } }; s.warte.removeAll(keepingCapacity: true); s.riegel.unlock() }
            for i in 0..<Int(n) {
                saat = saat &* 1664525 &+ 1013904223; let r = Float(Int32(bitPattern: saat)) / 2147483648
                a += (r - a) * s.hell; b += (a - b) * s.hell; let wisch = s.schlag * max(0, sin(s.phase * 6.2832)) * s.leise; l += (s.laut * (1 + wisch * 2.2) - l) * 0.002
                var x = b * l, y = b * l
                for k in 0..<6 where s.spuren[k].an { let v = s.spuren[k].naechste(dt, r); x += v * s.spuren[k].l; y += v * s.spuren[k].r }
                links[i] = tanh(x); rechts[i] = tanh(y)
            }
            return noErr
        }
        maschine.attach(q); maschine.connect(q, to: maschine.mainMixerNode, format: fmt); try? maschine.start()
    }
    func mische(_ f: Flug, _ a: Art) { let v = min(1, f.v / 36), sturz = weich(30, 80, f.v); laut = f.lage == .flug ? 0.22 + v * v * 2.2 + sturz * 3 : 0.11; hell = 0.03 + v * 0.18 + sturz * 0.2; schlag = f.schlagKraft; phase = f.schlagPhase; leise = a.eule ? 0.06 : 1 }
    /// Laesst eine Stimme an einem Ort erklingen; gehoert wird vom Vogel mit Kurs `kurs`
    func stimme(_ id: String, weib: Bool = false, _ staerke: Float, von: V3? = nil, ohr: V3 = V3(0, 0, 0), kurs: Float = 0) {
        let n = Stimme.ruf(id, weib: weib); guard !n.isEmpty else { return }; var s = Spur(); s.noten = n; s.ende = n.map { $0.t + $0.d }.max()!; var g = staerke, seite: Float = 0
        if let p = von { let d = p - ohr, L = laenge(d); g *= 28 / max(28, L); seite = L > 1 ? sin(atan2(d.x, -d.z) - kurs) * min(1, L / 12) : 0 }
        if g < 0.012 { return }; s.l = g * (1 - 0.65 * max(0, seite)); s.r = g * (1 - 0.65 * max(0, -seite)); s.an = true; riegel.lock(); if warte.count < 4 { warte.append(s) }; riegel.unlock()
    }
    /// Spieler, Partner und die Tiere ringsum
    func stimmen(_ s: Spiel, _ dt: Float) {
        let f = s.flug, b = s.balz
        if b.spielerRuft > 0 { stimme(b.spielerRuft == 3 ? "klatsch" : s.art.id, 0.34); b.spielerRuft = 0 }
        if b.partnerRuft > 0 { stimme(s.art.id, weib: true, 0.5, von: b.vogel.pos, ohr: f.pos, kurs: f.kurs); b.partnerRuft = 0 }
        kraehen -= dt; if s.gehasst, kraehen < 0, let t = s.natur.tiere.filter({ $0.tun == .hasst }).randomElement() { kraehen = Float.random(in: 0.8...1.9); stimme("kraehe", 0.3, von: t.ort, ohr: f.pos, kurs: f.kurs) }
        naechster -= dt; guard naechster < 0 else { return }; naechster = Float.random(in: 2.2...5)
        let liste: [TierArt: String] = s.lauf.licht > 0.4 ? [.kraehe: "kraehe", .taube: "taube", .lerche: "lerche", .sperling: "sperling", .bussard: "maeusebussard", .milan: "rotmilan", .turmfalke: "turmfalke"] : [.kauz: "waldkauz", .schleiereule: "schleiereule", .swaldohreule: "waldohreule"]
        let da = s.natur.tiere.filter { $0.aktiv && liste[$0.art] != nil && $0.tun != .gefangen && laenge($0.ort - f.pos) < 260 && ($0.art != .lerche || $0.tun == .singt) }
        if let t = da.randomElement() { stimme(liste[t.art]!, t.art == .lerche ? 0.5 : 0.26, von: t.ort, ohr: f.pos, kurs: f.kurs) }
    }
}
private extension Ton.Spur {
    mutating func naechste(_ dt: Float, _ rausch: Float) -> Float {
        t += dt; if t > ende { an = false; return 0 }; var v: Float = 0
        for n in noten where t >= n.t && t < n.t + n.d {
            let u = (t - n.t) / n.d, f = u < 0.35 ? n.f0 + (n.f1 - n.f0) * sin(u / 0.35 * 1.5708) : n.f1 + (n.f2 - n.f1) * ((u - 0.35) / 0.65), an = min(0.03, n.d * 0.25), h = min(1, (t - n.t) / an) * min(1, (n.t + n.d - t) / max(0.02, n.d * 0.35))
            phase += f * dt; if phase > 1000 { phase -= 1000 }; let p = phase * 6.2832; tief += (rausch - tief) * 0.5
            var w = sin(p) + n.o2 * sin(2 * p) + n.o3 * sin(3 * p + 0.4); if n.rau > 0 { w = w * (1 - 0.6 * n.rau) + (rausch - tief) * n.rau * 1.5 * (0.5 + 0.5 * sin(p)) }; if n.trill > 0 { w *= 1 - n.tiefe * (0.5 + 0.5 * sin((t - n.t) * n.trill * 6.2832)) }
            v += w * h * n.a
        }
        return v
    }
}
