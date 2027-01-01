import SwiftUI
import QuartzCore
import Metal

@main struct GreifvogelApp: App { var body: some Scene { WindowGroup { Hauptansicht().ignoresSafeArea().statusBarHidden().persistentSystemOverlays(.hidden).preferredColorScheme(.dark) } } }

/// Zeichenflaeche: Metal-Ebene mit eigenem Faden, den der Bildschirm taktet. Die Bedienoberflaeche kann so nie das Bild bremsen
final class MetalSicht: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private let s: Szene, ebene: CAMetalLayer; private var takt: CADisplayLink?; var bilderZiel = 120 { didSet { rate() } }
    init(_ s: Szene) {
        self.s = s; ebene = CAMetalLayer(); super.init(frame: .zero); let e = layer as! CAMetalLayer; e.device = Grafik.geraet; e.pixelFormat = .bgra8Unorm_srgb; e.framebufferOnly = true; e.maximumDrawableCount = 3; e.isOpaque = true; e.allowsNextDrawableTimeout = true; isUserInteractionEnabled = false; backgroundColor = .black; bilderZiel = s.bilderZiel
        let f = Thread { [weak self] in guard let q = self else { return }; let t = CADisplayLink(target: q, selector: #selector(MetalSicht.bild(_:))); q.takt = t; q.rate(); t.add(to: .current, forMode: .common); while q.takt != nil { RunLoop.current.run(mode: .default, before: .distantFuture) } }; f.qualityOfService = .userInteractive; f.stackSize = 4 << 20; f.name = "Zeichnen"; f.start()
    }
    required init?(coder: NSCoder) { fatalError() }
    private func rate() { let z = Float(bilderZiel); takt?.preferredFrameRateRange = CAFrameRateRange(minimum: z * 0.5, maximum: z, preferred: z) }
    override func layoutSubviews() { super.layoutSubviews(); let k = window?.screen.nativeScale ?? UIScreen.main.nativeScale; s.groesse(Int(bounds.width * k), Int(bounds.height * k)) }
    @objc private func bild(_ t: CADisplayLink) { autoreleasepool { let e = layer as! CAMetalLayer, g = s.bildGroesse(); if g.x > 0, Int(e.drawableSize.width) != g.x || Int(e.drawableSize.height) != g.y { e.drawableSize = CGSize(width: g.x, height: g.y) }; s.bild(t.targetTimestamp) { e.nextDrawable() } } }
}
struct SzenenSicht: UIViewRepresentable {
    let s: Szene
    func makeUIView(context: Context) -> MetalSicht { let v = MetalSicht(s); s.sicht = v; UIApplication.shared.isIdleTimerDisabled = true; return v }
    func updateUIView(_ v: MetalSicht, context: Context) {}
}

struct Hauptansicht: View {
    @StateObject private var s = Szene()
    @State private var start = false
    @State private var pause = false
    @State private var einstellen = false
    @ObservedObject private var e = Einstellungen.da
    var body: some View {
        ZStack {
            Color.black
            SzenenSicht(s: s)
            if !s.bereit { Ladebild(s: s) } else if !start && s.demo != "alle" && s.demo != "flug" { Startbild(s: s, einstellen: { einstellen = true }) { start = true; s.losfliegen() } } else { Anzeige(s: s, pause: $pause) }
            if pause && !e.bearbeiten { Pausenbild(s: s, weiter: { pause = false; s.pause = false }, wahl: { pause = false; s.pause = true; s.vorschau = true; start = false }, einstellen: { einstellen = true }) }
            if einstellen && !e.bearbeiten { Einstellungsbild(s: s, verschieben: { if !start { start = true; s.losfliegen() }; pause = true; s.pause = true; e.bearbeiten = true }, zu: { einstellen = false }) }
            if e.bearbeiten { Bearbeitungsleiste { e.bearbeiten = false } }
        }
    }
}
struct Ladebild: View {
    @ObservedObject var s: Szene
    var body: some View {
        ZStack { Color(red: 0.05, green: 0.07, blue: 0.07)
            VStack(spacing: 18) { Text("Greifvogel").font(.system(size: 44, weight: .semibold, design: .serif)); Text("Revier Brenig · Bornheim").foregroundStyle(.secondary); ProgressView(value: min(1, Double(s.fortschritt))).frame(width: 300).tint(.white); Text(s.ladeText).font(.footnote).foregroundStyle(.secondary); Text("Die ganze Karte wird vorab geladen, danach stockt nichts mehr.").font(.caption2).foregroundStyle(.tertiary); if let t = Startspur.voriger { Text("Der vorige Start endete bei: \(t)").font(.caption2).foregroundStyle(.orange).multilineTextAlignment(.center).frame(maxWidth: 700) } }
        }
    }
}
/// Die 23 Arten nach Verwandtschaft
private let gruppen: [(String, [String])] = [("Falken", ["wanderfalke", "baumfalke", "turmfalke", "merlin"]), ("Habicht und Sperber", ["habicht", "sperber"]), ("Bussarde", ["maeusebussard", "wespenbussard"]), ("Milane", ["rotmilan", "schwarzmilan"]), ("Weihen", ["rohrweihe", "kornweihe", "wiesenweihe"]), ("Fischadler", ["fischadler"]), ("Eulen", ["uhu", "waldkauz", "waldohreule", "schleiereule", "steinkauz", "sumpfohreule", "raufusskauz", "sperlingskauz", "habichtskauz"])]
struct Artkarte: View {
    let a: Art, an: Bool, tun: () -> Void
    var body: some View {
        Button(action: tun) {
            VStack(spacing: 0) {
                Image(uiImage: Lader.bild("p_" + a.id)).resizable().aspectRatio(contentMode: .fill).frame(width: 96, height: 104).clipped()
                Text(a.name).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7).frame(width: 90).padding(.vertical, 5)
            }.background(.black.opacity(0.55)).clipShape(RoundedRectangle(cornerRadius: 11)).overlay(RoundedRectangle(cornerRadius: 11).stroke(an ? Color.yellow : .white.opacity(0.22), lineWidth: an ? 2.5 : 1)).foregroundStyle(.white)
        }
    }
}
struct Steckbrief: View {
    let a: Art
    private func zeile(_ b: String, _ t: String) -> some View { HStack(alignment: .top, spacing: 9) { Image(systemName: b).frame(width: 20).foregroundStyle(.yellow.opacity(0.9)); Text(t).fixedSize(horizontal: false, vertical: true) } }
    private var balz: String { a.balz.map { b in switch b { case .ruf: return "Rufe"; case .kreisen: return "gemeinsames Kreisen"; case .wellen: return "Wellenflug"; case .klatschen: return a.eule ? "Flügelklatschen" : "Flatterflug"; case .steil: return "Sturzflüge"; case .uebergabe(let l): return l ? "Beuteübergabe in der Luft" : "Beutegeschenk"; case .sitzen: return "Rufduett auf dem Ast" } }.joined(separator: ", ") }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) { Image(systemName: a.nachtaktiv ? "moon.stars.fill" : "sun.max.fill").foregroundStyle(a.nachtaktiv ? .indigo : .yellow); Text(a.name).font(.system(size: 28, weight: .semibold, design: .serif)) }
            Text(a.latein + " · " + a.status).italic().font(.footnote).foregroundStyle(.secondary)
            HStack(spacing: 16) { wert(String(format: "%.2f m", a.spannweite), "Spannweite"); wert(a.masse < 1 ? "\(Int(a.masse * 1000)) g" : String(format: "%.1f kg", a.masse), "Gewicht"); wert("\(Int(a.vReise * 3.6)) km/h", "Reise"); wert("\(Int(a.vStoss * 3.6)) km/h", a.stossName) }.padding(.vertical, 3)
            zeile("scope", a.jagd); zeile("pawprint", "Beute: " + a.beuteText); zeile("heart", "Balz: " + balz); zeile("house", "Brutplatz: " + a.brutText)
        }.font(.footnote).frame(width: 400, alignment: .leading)
    }
    private func wert(_ w: String, _ t: String) -> some View { VStack(alignment: .leading, spacing: 0) { Text(w).font(.system(size: 17, weight: .semibold)).monospacedDigit(); Text(t).font(.caption2).foregroundStyle(.secondary) } }
}
struct Startbild: View {
    @ObservedObject var s: Szene; let einstellen: () -> Void, los: () -> Void
    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [.black.opacity(0.78), .black.opacity(0.0)], startPoint: .leading, endPoint: .center); LinearGradient(colors: [.clear, .black.opacity(0.72)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Steckbrief(a: Art.mit(s.artId)); Spacer()
                    VStack(alignment: .trailing, spacing: 14) {
                        Button(action: einstellen) { Label("Einstellungen", systemImage: "gearshape.fill").font(.subheadline.weight(.medium)).padding(.horizontal, 16).padding(.vertical, 10).background(.black.opacity(0.45), in: Capsule()) }
                        Button(action: los) { Text(s.artLaedt ? "Federn werden sortiert …" : "Losfliegen").font(.headline).padding(.horizontal, 34).padding(.vertical, 14).background(.white.opacity(s.artLaedt ? 0.5 : 1), in: Capsule()).foregroundStyle(.black) }.disabled(s.artLaedt)
                    }
                }.padding(.top, 34)
                Spacer()
                ScrollViewReader { leser in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .bottom, spacing: 20) { ForEach(gruppen, id: \.0) { g in VStack(alignment: .leading, spacing: 6) { Text(g.0).font(.caption.weight(.semibold)).foregroundStyle(.secondary); HStack(spacing: 8) { ForEach(g.1, id: \.self) { id in Artkarte(a: Art.mit(id), an: s.artId == id) { s.waehle(id) }.id(id) } } } } }.padding(.horizontal, 44)
                    }.onAppear { leser.scrollTo(s.artId, anchor: .center) }
                }.padding(.horizontal, -44)
                Text("Luftbild und Höhen: Geobasis NRW (dl-de/zero-2-0) über VersaTiles und Mapterhorn · Karte: © OpenStreetMap-Mitwirkende").font(.caption2).foregroundStyle(.secondary).padding(.top, 8).padding(.bottom, 20)
            }.padding(.horizontal, 44)
        }.foregroundStyle(.white)
    }
}
struct Knopf: View {
    let t: String, bild: String, an: Bool; var farbe: Color = .white; let halten: (Bool) -> Void; @State private var unten = false; @ObservedObject private var e = Einstellungen.da
    var body: some View {
        let g = e.w.gross * e.groesse(t)
        VStack(spacing: 3) { Image(systemName: bild).font(.system(size: 22 * g, weight: .medium)); Text(t).font(.system(size: 11 * g, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 4) }.frame(width: 78 * g, height: 78 * g).background(.black.opacity(unten || an ? 0.62 : 0.34), in: Circle()).overlay(Circle().stroke(farbe.opacity(unten || an ? 0.95 : 0.40), lineWidth: 1.5)).foregroundStyle(farbe)
            .contentShape(Circle()).gesture(DragGesture(minimumDistance: 0).onChanged { _ in if !unten { unten = true; halten(true) } }.onEnded { _ in unten = false; halten(false) }).opacity(e.w.deckung).versetzbar(t, skaliert: false)
    }
}
struct Stick: View {
    let aendere: (CGSize) -> Void; @State private var v = CGSize.zero; @ObservedObject private var e = Einstellungen.da
    @State private var mitte: CGPoint? = nil
    private func ziehe(_ d: DragGesture.Value, _ weg: CGFloat) {
        if mitte == nil { mitte = d.startLocation }; var x = (d.location.x - d.startLocation.x) / weg, y = (d.location.y - d.startLocation.y) / weg; let l = sqrt(x * x + y * y); if l > 1 { x /= l; y /= l }; v = CGSize(width: x, height: y); aendere(v)
    }
    var body: some View {
        GeometryReader { g in
            let k = CGFloat(e.groesse("stick")), o = e.ort("stick", UIScreen.main.bounds.height), ruhe = CGPoint(x: 130 + o.width, y: g.size.height - 125 + o.height), m = mitte ?? ruhe, weg = 62 * k
            ZStack {
                Color.white.opacity(0.001)
                Circle().stroke(.white.opacity(0.30), lineWidth: 1.5).background(Circle().fill(.black.opacity(0.16))).frame(width: 136 * k, height: 136 * k).position(m)
                Circle().fill(.white.opacity(0.72)).frame(width: 50 * k, height: 50 * k).position(x: m.x + v.width * weg, y: m.y + v.height * weg)
                if e.bearbeiten { Color.clear.frame(width: 136 * k, height: 136 * k).versetzbar("stick", skaliert: false).position(x: 130, y: g.size.height - 125) }
            }.opacity(e.w.deckung)
                .gesture(DragGesture(minimumDistance: 0).onChanged { ziehe($0, weg) }.onEnded { _ in v = .zero; mitte = nil; aendere(.zero) }, including: e.bearbeiten ? .subviews : .all)
        }
    }
}
struct Balken: View { let bild: String, wert: Float, farbe: Color; var body: some View { HStack(spacing: 7) { Image(systemName: bild).frame(width: 18); ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.22)); Capsule().fill(farbe).frame(width: 120 * CGFloat(max(0.02, wert))) }.frame(width: 120, height: 7) } } }
struct Anzeige: View {
    @ObservedObject var s: Szene; @Binding var pause: Bool
    private var a: Art { Art.mit(s.artId) }
    @ObservedObject private var e = Einstellungen.da
    var body: some View {
        let h = s.stand
        ZStack {
            // Rechte Haelfte: Beute oder Landeplatz antippen. Linke Haelfte: Stick
            Color.white.opacity(0.001).onTapGesture(coordinateSpace: .global) { s.tippe($0) }
                .simultaneousGesture(DragGesture(minimumDistance: 10, coordinateSpace: .global).onChanged { d in if e.w.umschauen { s.umschauen(d.translation, e.w.schau) } }.onEnded { _ in s.umschauenEnde() }).allowsHitTesting(!e.bearbeiten)
            HStack(spacing: 0) { Stick { v in let f = { (a: CGFloat) -> Float in let x = Float(a); return abs(x) < 0.06 ? 0 : x * abs(x) * 0.45 + x * 0.55 }; let k = Float(e.w.stick); s.steuer.x = max(-1, min(1, f(v.width) * k)); s.steuer.y = max(-1, min(1, f(-v.height) * k * (e.w.umgekehrt ? -1 : 1))) }.frame(width: 360); Color.clear.allowsHitTesting(false) }
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 9) {
                        if e.w.werte || e.bearbeiten { VStack(alignment: .leading, spacing: 9) { Balken(bild: "bolt.heart", wert: h.energie, farbe: h.energie < 0.25 ? .red : .green); Balken(bild: "wind", wert: h.puste, farbe: .cyan)
                        if a.nachtaktiv && h.licht > 0.25 { if h.lage == .ansitz { Balken(bild: "leaf.fill", wert: h.deckung, farbe: h.deckung > 0.6 ? .green : .orange) }; Balken(bild: "bird.fill", wert: h.hassen, farbe: h.gehasst ? .red : .yellow) } else if h.gehasst { Balken(bild: "bird.fill", wert: h.hassen, farbe: .red) }
                        HStack(spacing: 14) { Text("\(h.tempo) km/h").foregroundStyle(h.tempo > 120 ? .orange : .white); Text("\(h.hoehe) m"); Text(String(format: "%+.1f m/s", h.steigen)).foregroundStyle(h.steigen > 0.4 ? .green : .white) }.font(.system(.subheadline, design: .monospaced).weight(.medium)) }.versetzbar("werte") }
                        if e.w.karte || e.bearbeiten { Karte(ort: h.ort, kurs: h.kurs, partner: h.partnerOrt, horst: h.horstOrt).versetzbar("karte") }
                    }.allowsHitTesting(e.bearbeiten)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 12) {
                            HStack(spacing: 6) { Image(systemName: h.licht > 0.6 ? "sun.max.fill" : h.licht > 0.02 ? "sun.horizon.fill" : "moon.stars.fill").foregroundStyle(h.licht > 0.02 ? .yellow : .white); Text(h.uhr).monospacedDigit().fontWeight(.semibold); Text(h.tageszeit).foregroundStyle(.secondary); if h.raffung > 1 { Image(systemName: "forward.fill").foregroundStyle(.orange) } }.font(.subheadline).padding(.horizontal, 12).padding(.vertical, 8).background(.black.opacity(0.35), in: Capsule()).versetzbar("uhr").allowsHitTesting(e.bearbeiten)
                            Button { pause = true; s.pause = true } label: { Image(systemName: "pause.fill").padding(12).background(.black.opacity(0.35), in: Circle()) }
                        }
                        if e.w.ziele || e.bearbeiten { VStack(alignment: .trailing, spacing: 4) { ForEach(Array(h.ziele.enumerated()), id: \.offset) { _, z in HStack(spacing: 6) { Text(z.titel); if !z.fertig { Text(z.stand).foregroundStyle(.secondary) }; Image(systemName: z.fertig ? "checkmark.circle.fill" : "circle").foregroundStyle(z.fertig ? .green : .white.opacity(0.5)) }.font(.caption) } }.padding(8).background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 10)).versetzbar("ziele").allowsHitTesting(e.bearbeiten) }
                    }
                }.shadow(color: .black.opacity(0.7), radius: 3)
                if !h.meldung.isEmpty { Text(h.meldung).font(.headline).multilineTextAlignment(.center).frame(maxWidth: 620).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 18).padding(.vertical, 9).background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 18)).allowsHitTesting(false) }
                Spacer()
                if let t = h.fokusText { HStack { Spacer(); HStack(spacing: 7) { Image(systemName: "scope").foregroundStyle(.yellow); Text(t).monospacedDigit() }.font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 7).background(.black.opacity(0.45), in: Capsule()) }.allowsHitTesting(false) }
                HStack(alignment: .bottom, spacing: 14) { Spacer(); if e.bearbeiten ? !e.sitzen : h.lage == .flug { flugKnoepfe(h) } else { sitzKnoepfe(h) } }
            }.padding(.horizontal, 44).padding(.vertical, 22).foregroundStyle(.white)
            if e.w.fps || e.bearbeiten { VStack { Text("\(h.bildrate) fps").font(.system(size: 15, weight: .semibold, design: .monospaced)).foregroundStyle(h.bildrate * 10 >= s.bilderZiel * 9 ? .green : .orange).padding(.horizontal, 10).padding(.vertical, 5).background(.black.opacity(0.45), in: Capsule()).versetzbar("fps").allowsHitTesting(e.bearbeiten); Spacer() }.padding(.top, 14) }
        }
    }
    /// Nur Knoepfe, die zur Art passen: Ruetteln gibt es nur bei Ruettlern
    @ViewBuilder private func flugKnoepfe(_ h: Stand) -> some View {
        if e.bearbeiten || h.uebergabe { Knopf(t: "Übergeben", bild: "gift", an: true, farbe: .yellow) { if $0 { s.spiel.balz.uebergeben(s.spiel) } } }
        if h.stoff { Knopf(t: "Ablegen", bild: "arrow.down.circle", an: false) { if $0 { s.spiel.fallenlassen() } } }
        if e.bearbeiten || h.klatschen { Knopf(t: a.eule ? "Klatschen" : "Flattern", bild: "hands.clap", an: false, farbe: .yellow) { if $0 { s.spiel.balz.klatsche(s.spiel) } } }
        VStack(spacing: 14) { Knopf(t: "Ruf", bild: "music.note", an: false) { if $0 { s.spiel.rufen() } }; if a.ruettelt { Knopf(t: "Rütteln", bild: "eye", an: h.ruettelt) { s.steuer.ruettel = $0 } } }
        VStack(spacing: 14) { Knopf(t: "Landen", bild: "arrow.down.to.line", an: false, farbe: h.landbar ? .green : .white) { if $0 { s.landen() } }; Knopf(t: "Blick", bild: "scope", an: h.fokusText != nil, farbe: h.beuteDa ? .yellow : .white) { if $0 { s.spiel.fokusWechseln() } } }
        VStack(spacing: 14) { Knopf(t: a.stossName, bild: a.stossart == .sprint ? "hare" : "arrow.down.right", an: h.stoss) { s.steuer.stoss = $0 }; Knopf(t: "Schlag", bild: "bird", an: false) { s.steuer.schlag = $0 } }
    }
    @ViewBuilder private func sitzKnoepfe(_ h: Stand) -> some View {
        if e.bearbeiten || h.uebergabe { Knopf(t: "Übergeben", bild: "gift", an: true, farbe: .yellow) { if $0 { s.spiel.balz.uebergeben(s.spiel) } } }
        if e.bearbeiten || !h.horstDa { Knopf(t: "Brutplatz", bild: "house", an: false, farbe: h.gepaart ? .yellow : .white) { if $0 { s.spiel.baueHorst() } } }
        if e.bearbeiten || h.sammelt { Knopf(t: "Sammeln", bild: "leaf", an: false, farbe: .yellow) { if $0 { s.spiel.sammeln() } } }
        if e.bearbeiten || h.scharrt { Knopf(t: "Scharren", bild: "hand.draw", an: false, farbe: .yellow) { if $0 { s.spiel.sammeln() } } }
        if h.stoff { Knopf(t: "Ablegen", bild: "arrow.down.circle", an: false) { if $0 { s.spiel.fallenlassen() } } }
        if h.lage == .ansitz || e.bearbeiten { VStack(spacing: 14) { Knopf(t: a.nachtaktiv ? "Bis Abend" : "Bis Morgen", bild: "forward.end.fill", an: false) { if $0 { s.spiel.ueberspringen() } }; Knopf(t: "Zeit raffen", bild: "forward.fill", an: h.raffung > 1) { if $0 { s.spiel.raffen(h.raffung <= 1) } } } }
        VStack(spacing: 14) { Knopf(t: "Ruf", bild: "music.note", an: false) { if $0 { s.spiel.rufen() } }; if h.lage == .ansitz || e.bearbeiten { Knopf(t: a.eule ? "Lauschen" : "Spähen", bild: a.eule ? "ear" : "binoculars", an: h.lauscht) { if $0 { s.spiel.lauschen.toggle() } } } }
        VStack(spacing: 14) { Knopf(t: "Blick", bild: "scope", an: h.fokusText != nil, farbe: h.beuteDa ? .yellow : .white) { if $0 { s.spiel.fokusWechseln() } }; Knopf(t: "Abflug", bild: "arrow.up.right", an: false) { if $0 { s.steuer = Steuer(); s.spiel.starten() } } }
    }
}
/// Rundkarte: 1,4 km Umkreis, Flugrichtung oben
struct Karte: View, Equatable {
    let ort: SIMD2<Float>, kurs: Float, partner: SIMD2<Float>?, horst: SIMD2<Float>?; private static let bild = Lader.bild("karte")
    var body: some View {
        let d: CGFloat = 118, m = d / 1400, b = CGFloat(Welt.breite) * m, h = CGFloat(Welt.tiefe) * m
        ZStack {
            ZStack {
                Image(uiImage: Karte.bild).resizable().frame(width: b, height: h).offset(x: b / 2 - CGFloat(ort.x) * m, y: -h / 2 + CGFloat(ort.y) * m)
                if let p = partner { punkt(p, .yellow, m) }; if let q = horst { punkt(q, .orange, m) }
            }.frame(width: d, height: d).rotationEffect(.radians(-Double(kurs)))
            Image(systemName: "location.north.fill").font(.system(size: 13)).foregroundStyle(.white).shadow(radius: 2)
        }.frame(width: d, height: d).clipShape(Circle()).overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1.5))
    }
    private func punkt(_ p: SIMD2<Float>, _ f: Color, _ m: CGFloat) -> some View {
        // Weit entfernte Ziele haften am Kartenrand
        let v = CGSize(width: CGFloat(p.x - ort.x) * m, height: -CGFloat(p.y - ort.y) * m), l = max(1, hypot(v.width, v.height) / 54); return Circle().fill(f).frame(width: 8, height: 8).offset(x: v.width / l, y: v.height / l)
    }
}
struct Pausenbild: View {
    @ObservedObject var s: Szene; let weiter: () -> Void, wahl: () -> Void, einstellen: () -> Void
    private var a: Art { Art.mit(s.artId) }
    private func zeile(_ b: String, _ t: String) -> some View { HStack(alignment: .top, spacing: 10) { Image(systemName: b).frame(width: 24); Text(t).fixedSize(horizontal: false, vertical: true) } }
    var body: some View {
        ZStack {
            Color.black.opacity(0.66)
            VStack(spacing: 18) {
                Text("Pause").font(.system(size: 34, weight: .semibold, design: .serif))
                VStack(alignment: .leading, spacing: 8) {
                    zeile("l.joystick", "Stick: lenken, steigen, sinken. Auf dem Ansitz drehst du damit den Blick."); zeile("hare", "Jagen: flieg die Beute selbst an. Kommst du nah genug heran, greifen die Fänge von allein zu."); zeile("arrow.down.to.line", "Landen: der grüne Ring zeigt, wo du landest. Du kannst auch jeden Ast, Balken, Turmsims, jedes Dach und jede Wiese antippen.")
                    if s.artId == "wespenbussard" { zeile("ant", "Wespen: folge einer heimfliegenden Wespe, dann findest du ihr Nest im Boden. Lande darauf, um es auszugraben.") }
                zeile("scope", "Blick: markiert Beute und hält sie im Auge. Lenken musst du selbst."); zeile("arrow.left.and.right", "Umschauen: wisch mit dem rechten Daumen über den Bildschirm."); zeile("leaf", "Nest: setz dich auf einen guten Platz und drück „Brutplatz“. Dann Äste im Baum abbrechen oder Fallholz greifen und damit am Nest landen."); zeile("music.note", "Ruf: das Weibchen antwortet aus seinem Revier, dann steht es als gelber Punkt auf der Karte. Die Balz dauert drei Tage.")
                }.font(.subheadline).frame(width: 560, alignment: .leading)
                Text("Gerade: \(s.stand.bildrate) Bilder pro Sekunde · Grafik \(s.stand.grafik, specifier: "%.1f") ms · Rechnen \(s.stand.rechnen, specifier: "%.1f") ms · Schärfe \(s.stand.schaerfe) %").font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                HStack(spacing: 16) { Button("Anderer Vogel", action: wahl).buttonStyle(.bordered); Button("Einstellungen", action: einstellen).buttonStyle(.bordered); Button("Weiterfliegen", action: weiter).buttonStyle(.borderedProminent) }
            }
        }.foregroundStyle(.white)
    }
}
