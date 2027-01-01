import AVFoundation

/// Windrauschen, Fluegelschlag und Rufe, direkt erzeugt
final class Ton {
    private let maschine = AVAudioEngine(); enum Ruf: Int { case keiner, uhu, kraehe, bussard }
    private var ruf = Ruf.keiner, rufZeit: Float = 0, rufLaut: Float = 0, rufPhase: Float = 0, naechster: Float = 6, stark: Float = 1
    private var laut: Float = 0, hell: Float = 0.1, schlag: Float = 0, phase: Float = 0
    func start() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient); try? AVAudioSession.sharedInstance().setActive(true)
        let rate = maschine.outputNode.outputFormat(forBus: 0).sampleRate; guard rate > 0, let fmt = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
        var a: Float = 0, b: Float = 0, saat: UInt32 = 1, l: Float = 0
        let q = AVAudioSourceNode(format: fmt) { [weak self] _, _, n, liste in
            guard let s = self else { return noErr }; let puffer = UnsafeMutableAudioBufferListPointer(liste)
            for i in 0..<Int(n) {
                saat = saat &* 1664525 &+ 1013904223; let r = Float(Int32(bitPattern: saat)) / 2147483648
                a += (r - a) * s.hell; b += (a - b) * s.hell; let wisch = s.schlag * max(0, sin(s.phase * 6.2832)); l += (s.laut * (1 + wisch * 2.2) - l) * 0.002
                let w = b * l + s.rufen(Float(rate), r); for p in puffer { p.mData!.assumingMemoryBound(to: Float.self)[i] = w }
            }
            return noErr
        }
        maschine.attach(q); maschine.connect(q, to: maschine.mainMixerNode, format: fmt); try? maschine.start()
    }
    func mische(_ f: Flug) { let v = min(1, f.v / 32); laut = f.lage == .flug ? 0.25 + v * v * 2.4 : 0.12; hell = 0.03 + v * 0.20; schlag = f.schlagKraft; phase = f.schlagPhase }

    /// Ein Ruf als Klangformel: Uhu zweisilbig tief, Kraehe rau, Bussard miauend abfallend
    private func rufen(_ rate: Float, _ rausch: Float) -> Float {
        guard ruf != .keiner else { return 0 }; rufZeit += 1 / rate; let t = rufZeit
        func huelle(_ a: Float, _ e: Float, _ an: Float, _ ab: Float) -> Float { t < a || t > e ? 0 : min(1, (t - a) / an) * min(1, (e - t) / ab) }
        switch ruf {
        case .uhu:
            let f: Float = t < 0.42 ? 262 + 46 * min(1, t / 0.22) : 285 - 40 * (t - 0.42); rufPhase += f / rate; let p = rufPhase * 6.2832, h = huelle(0, 0.44, 0.07, 0.10) + 0.55 * huelle(0.50, 0.86, 0.06, 0.16)
            if t > 0.95 { ruf = .keiner }; return (sin(p) + 0.16 * sin(2 * p) + 0.05 * sin(3 * p)) * h * rufLaut * 0.34
        case .kraehe:
            let k = t.truncatingRemainder(dividingBy: 0.42), h = k < 0.27 ? min(1, k / 0.03) * min(1, (0.27 - k) / 0.08) : 0; rufPhase += (560 - 240 * k) / rate; let p = rufPhase * 6.2832; if t > 1.22 { ruf = .keiner }
            return tanh(2.4 * sin(p) + 1.8 * sin(2 * p + 0.6) + 1.3 * sin(3 * p) + rausch * 1.6) * h * rufLaut * 0.15
        case .bussard:
            let f: Float = 2350 + 520 * min(1, t / 0.10) - 1150 * max(0, t - 0.10); rufPhase += f / rate; let p = rufPhase * 6.2832; if t > 0.95 { ruf = .keiner }
            return (sin(p) + 0.35 * sin(2 * p)) * huelle(0, 0.92, 0.05, 0.45) * (0.9 + 0.1 * rausch) * rufLaut * 0.09
        case .keiner: return 0
        }
    }
    func rufe(_ r: Ruf, _ l: Float) { guard ruf == .keiner, l > 0.02 else { return }; rufZeit = 0; rufPhase = 0; rufLaut = min(1, l); ruf = r }
    /// Partner und hassende Kraehen melden sich; je weiter weg, desto leiser
    func stimmen(_ s: Spiel, _ dt: Float) {
        naechster -= dt; guard naechster < 0 else { return }
        if s.gehasst, let d = s.natur.tiere.filter({ $0.tun == .hasst }).map({ laenge($0.ort - s.flug.pos) }).min() { rufe(.kraehe, 12 / max(12, d)); naechster = Float.random(in: 1.3...2.6); return }
        if s.partnerDa { rufe(s.art.nachtaktiv ? .uhu : .bussard, 60 / max(60, laenge(s.partner.pos - s.flug.pos)) * (s.art.nachtaktiv ? 1 : 0.7)) }; naechster = s.art.nachtaktiv ? Float.random(in: 8...15) : Float.random(in: 16...34)
    }
}
