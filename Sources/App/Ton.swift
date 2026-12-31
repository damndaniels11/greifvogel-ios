import AVFoundation

/// Windrauschen und Fluegelschlag, direkt erzeugt
final class Ton {
    private let maschine = AVAudioEngine(); private var laut: Float = 0, hell: Float = 0.1, schlag: Float = 0, phase: Float = 0
    func start() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient); try? AVAudioSession.sharedInstance().setActive(true)
        let rate = maschine.outputNode.outputFormat(forBus: 0).sampleRate; guard rate > 0, let fmt = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
        var a: Float = 0, b: Float = 0, saat: UInt32 = 1, l: Float = 0
        let q = AVAudioSourceNode(format: fmt) { [weak self] _, _, n, liste in
            guard let s = self else { return noErr }; let puffer = UnsafeMutableAudioBufferListPointer(liste)
            for i in 0..<Int(n) {
                saat = saat &* 1664525 &+ 1013904223; let r = Float(Int32(bitPattern: saat)) / 2147483648
                a += (r - a) * s.hell; b += (a - b) * s.hell; let wisch = s.schlag * max(0, sin(s.phase * 6.2832)); l += (s.laut * (1 + wisch * 2.2) - l) * 0.002
                let w = b * l; for p in puffer { p.mData!.assumingMemoryBound(to: Float.self)[i] = w }
            }
            return noErr
        }
        maschine.attach(q); maschine.connect(q, to: maschine.mainMixerNode, format: fmt); try? maschine.start()
    }
    func mische(_ f: Flug) { let v = min(1, f.v / 32); laut = f.lage == .flug ? 0.25 + v * v * 2.4 : 0.12; hell = 0.03 + v * 0.20; schlag = f.schlagKraft; phase = f.schlagPhase }
}
