import SwiftUI
import SceneKit

@main struct GreifvogelApp: App { var body: some Scene { WindowGroup { Hauptansicht().ignoresSafeArea().statusBarHidden().persistentSystemOverlays(.hidden).preferredColorScheme(.dark) } } }

struct SzenenSicht: UIViewRepresentable {
    let s: Szene
    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(); v.scene = s.szene; v.pointOfView = s.kamera; v.delegate = s; v.isPlaying = true; v.rendersContinuously = true; v.antialiasingMode = .multisampling2X; v.preferredFramesPerSecond = s.bilderZiel; v.backgroundColor = .black; v.isUserInteractionEnabled = false; s.sicht = v
        UIApplication.shared.isIdleTimerDisabled = true; return v
    }
    func updateUIView(_ v: SCNView, context: Context) {}
}

struct Hauptansicht: View {
    @StateObject private var s = Szene()
    @State private var start = false
    @State private var pause = false
    var body: some View {
        ZStack {
            Color.black
            if s.bereit { SzenenSicht(s: s) }
            if !s.bereit { Ladebild(s: s) } else if !start && s.demo == nil { Startbild(s: s) { withAnimation { start = true }; s.pause = false } } else { Anzeige(s: s, pause: $pause) }
            if pause { Pausenbild(s: s) { pause = false; s.pause = false } }
        }
    }
}
struct Ladebild: View {
    @ObservedObject var s: Szene
    var body: some View { VStack(spacing: 18) { Text("Greifvogel").font(.system(size: 40, weight: .semibold, design: .serif)); Text("Revier Brenig · Bornheim").foregroundStyle(.secondary); ProgressView(value: min(1, Double(s.fortschritt))).frame(width: 260).tint(.white); Text(s.ladeText).font(.footnote).foregroundStyle(.secondary) } }
}
struct Artkarte: View {
    let a: Art, an: Bool, tun: () -> Void
    var body: some View {
        Button(action: tun) {
            VStack(alignment: .leading, spacing: 3) {
                HStack { Image(systemName: a.nachtaktiv ? "moon.stars.fill" : "sun.max.fill").foregroundStyle(a.nachtaktiv ? .indigo : .yellow); Text(a.name).font(.headline) }
                Text(a.latein).italic().font(.caption); Text(a.status).font(.caption2).foregroundStyle(.secondary); Text(String(format: "%.2f m Spannweite · %.1f kg", a.spannweite, a.masse)).font(.caption2).foregroundStyle(.secondary)
            }.frame(width: 210, alignment: .leading).padding(12).background(.black.opacity(an ? 0.62 : 0.30), in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(an ? 0.9 : 0.25), lineWidth: an ? 2 : 1)).foregroundStyle(.white)
        }
    }
}
struct Bildwahl: View {
    @ObservedObject var s: Szene
    var body: some View { HStack(spacing: 10) { Text("Bildrate").font(.subheadline); Picker("Bildrate", selection: $s.bilderZiel) { Text("60 fps").tag(60); Text("120 fps").tag(120) }.pickerStyle(.segmented).frame(width: 190) } }
}
struct Startbild: View {
    @ObservedObject var s: Szene; let los: () -> Void
    var body: some View {
        ZStack(alignment: .leading) {
            LinearGradient(colors: [.black.opacity(0.80), .black.opacity(0.0)], startPoint: .leading, endPoint: .trailing)
            VStack(alignment: .leading, spacing: 12) {
                Text("Greifvogel").font(.system(size: 44, weight: .semibold, design: .serif))
                HStack(spacing: 12) { ForEach(Szene.arten, id: \.id) { a in Artkarte(a: a, an: s.artId == a.id) { s.waehle(a.id) } } }
                VStack(alignment: .leading, spacing: 5) {
                    Label("Stick links: lenken, steigen, sinken", systemImage: "l.joystick"); Label("Fokus: Beute anvisieren, auch durch Antippen", systemImage: "scope"); Label("Stoß: der Vogel stößt selbst auf die anvisierte Beute", systemImage: "arrow.down.right")
                    Label("Rütteln: auf der Stelle stehen und spähen", systemImage: "eye"); Label("Ansitz: auf Baum, Zaunpfahl oder Hochsitz landen", systemImage: "tree"); Label("Auf dem Ansitz kannst du die Zeit raffen oder überspringen", systemImage: "clock")
                }.font(.subheadline).padding(.vertical, 4)
                Bildwahl(s: s)
                Button(action: los) { Text("Losfliegen").font(.headline).padding(.horizontal, 34).padding(.vertical, 13).background(.white, in: Capsule()).foregroundStyle(.black) }.padding(.top, 4)
                Text("Gelände: Copernicus/Sentinel-2, OpenStreetMap-Mitwirkende").font(.caption2).foregroundStyle(.secondary)
            }.padding(.leading, 60)
        }
    }
}
struct Knopf: View {
    let t: String, bild: String, an: Bool; var farbe: Color = .white; let halten: (Bool) -> Void; @State private var unten = false
    var body: some View {
        VStack(spacing: 3) { Image(systemName: bild).font(.system(size: 22, weight: .medium)); Text(t).font(.system(size: 11, weight: .medium)) }.frame(width: 78, height: 78).background(.black.opacity(unten || an ? 0.62 : 0.34), in: Circle()).overlay(Circle().stroke(farbe.opacity(unten || an ? 0.95 : 0.40), lineWidth: 1.5)).foregroundStyle(farbe)
            .contentShape(Circle()).gesture(DragGesture(minimumDistance: 0).onChanged { _ in if !unten { unten = true; halten(true) } }.onEnded { _ in unten = false; halten(false) })
    }
}
struct Stick: View {
    let aendere: (CGSize) -> Void; @State private var v = CGSize.zero
    @State private var mitte: CGPoint? = nil
    var body: some View {
        GeometryReader { g in
            let ruhe = CGPoint(x: 130, y: g.size.height - 125), m = mitte ?? ruhe
            ZStack { Color.white.opacity(0.001); Circle().stroke(.white.opacity(0.30), lineWidth: 1.5).background(Circle().fill(.black.opacity(0.16))).frame(width: 136, height: 136).position(m); Circle().fill(.white.opacity(0.72)).frame(width: 50, height: 50).position(x: m.x + v.width * 62, y: m.y + v.height * 62) }
                .gesture(DragGesture(minimumDistance: 0).onChanged { d in if mitte == nil { mitte = d.startLocation }; var x = (d.location.x - d.startLocation.x) / 62, y = (d.location.y - d.startLocation.y) / 62; let l = sqrt(x * x + y * y); if l > 1 { x /= l; y /= l }; v = CGSize(width: x, height: y); aendere(v) }.onEnded { _ in v = .zero; mitte = nil; aendere(.zero) })
        }
    }
}
struct Balken: View { let bild: String, wert: Float, farbe: Color; var body: some View { HStack(spacing: 7) { Image(systemName: bild).frame(width: 18); ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.22)); Capsule().fill(farbe).frame(width: 120 * CGFloat(max(0.02, wert))) }.frame(width: 120, height: 7) } } }
struct Anzeige: View {
    @ObservedObject var s: Szene; @Binding var pause: Bool
    private var eule: Bool { s.artId == "uhu" }
    var body: some View {
        ZStack {
            // Rechte Haelfte: Beute antippen. Linke Haelfte: Stick
            Color.white.opacity(0.001).onTapGesture(coordinateSpace: .global) { s.tippe($0) }
            HStack(spacing: 0) { Stick { v in let f = { (a: CGFloat) -> Float in let x = Float(a); return abs(x) < 0.06 ? 0 : x * abs(x) * 0.45 + x * 0.55 }; s.steuer.x = f(v.width); s.steuer.y = f(-v.height) }.frame(width: 360); Color.clear.allowsHitTesting(false) }
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 9) {
                        Balken(bild: "bolt.heart", wert: s.energie, farbe: s.energie < 0.25 ? .red : .green); Balken(bild: "wind", wert: s.puste, farbe: .cyan)
                        if eule && s.licht > 0.25 { if s.lage == .ansitz { Balken(bild: "leaf.fill", wert: s.deckung, farbe: s.deckung > 0.6 ? .green : .orange) }; Balken(bild: "bird.fill", wert: s.hassen, farbe: s.gehasst ? .red : .yellow) } else if s.gehasst { Balken(bild: "bird.fill", wert: s.hassen, farbe: .red) }
                        HStack(spacing: 14) { Text("\(s.tempo) km/h"); Text("\(s.hoehe) m"); Text(String(format: "%+.1f m/s", s.steigen)).foregroundStyle(s.steigen > 0.4 ? .green : .white) }.font(.system(.subheadline, design: .monospaced).weight(.medium))
                        Karte(s: s)
                    }.allowsHitTesting(false)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 12) {
                            HStack(spacing: 6) { Image(systemName: s.licht > 0.6 ? "sun.max.fill" : s.licht > 0.02 ? "sun.horizon.fill" : "moon.stars.fill").foregroundStyle(s.licht > 0.02 ? .yellow : .white); Text(s.uhr).monospacedDigit().fontWeight(.semibold); Text(s.tageszeit).foregroundStyle(.secondary); if s.raffung > 1 { Image(systemName: "forward.fill").foregroundStyle(.orange) } }.font(.subheadline).padding(.horizontal, 12).padding(.vertical, 8).background(.black.opacity(0.35), in: Capsule())
                            Button { pause = true; s.pause = true } label: { Image(systemName: "pause.fill").padding(12).background(.black.opacity(0.35), in: Circle()) }
                        }
                        VStack(alignment: .trailing, spacing: 4) { ForEach(Array(s.ziele.enumerated()), id: \.offset) { _, z in HStack(spacing: 6) { Text(z.titel); if !z.fertig { Text(z.stand).foregroundStyle(.secondary) }; Image(systemName: z.fertig ? "checkmark.circle.fill" : "circle").foregroundStyle(z.fertig ? .green : .white.opacity(0.5)) }.font(.caption) } }.padding(8).background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 10))
                    }
                }.shadow(color: .black.opacity(0.7), radius: 3)
                if !s.meldung.isEmpty { Text(s.meldung).font(.headline).padding(.horizontal, 18).padding(.vertical, 9).background(.black.opacity(0.45), in: Capsule()).transition(.opacity).allowsHitTesting(false) }
                Spacer()
                if let t = s.fokusText { HStack { Spacer(); HStack(spacing: 7) { Image(systemName: "scope").foregroundStyle(.yellow); Text(t).monospacedDigit() }.font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 7).background(.black.opacity(0.45), in: Capsule()) }.allowsHitTesting(false) }
                HStack(alignment: .bottom, spacing: 14) {
                    Spacer()
                    if s.lage == .flug {
                        VStack(spacing: 14) { Knopf(t: "Ansitz", bild: "tree", an: false) { if $0 { s.spiel.ansitzOderStart() } }; Knopf(t: "Rütteln", bild: "eye", an: s.ruettelt) { s.steuer.ruettel = $0 } }
                    } else {
                        VStack(spacing: 14) {
                            if s.lage == .ansitz { Knopf(t: eule ? "Bis Abend" : "Bis Morgen", bild: "forward.end.fill", an: false) { if $0 { s.spiel.ueberspringen() } }; Knopf(t: "Zeit raffen", bild: "forward.fill", an: s.raffung > 1) { if $0 { s.spiel.raffen(s.raffung <= 1) } } }
                        }
                        if s.lage == .ansitz && s.ziele.count > 4 && s.ziele[3].fertig && !s.ziele[4].fertig { Knopf(t: eule ? "Brutplatz" : "Horst", bild: "house", an: false) { if $0 { s.spiel.baueHorst() } } }
                    }
                    VStack(spacing: 14) { Knopf(t: "Fokus", bild: "scope", an: s.fokusText != nil, farbe: s.beuteDa ? .yellow : .white) { if $0 { s.spiel.fokusWechseln() } }; Knopf(t: "Stoß", bild: "arrow.down.right", an: s.stoesst, farbe: s.fokusText != nil ? .yellow : .white) { s.steuer.stoss = $0 } }
                    if s.lage == .flug { Knopf(t: "Schlag", bild: "bird", an: false) { s.steuer.schlag = $0 } } else { Knopf(t: "Abflug", bild: "arrow.up.right", an: false) { if $0 { s.steuer = Steuer(); s.spiel.ansitzOderStart() } } }
                }
            }.padding(.horizontal, 44).padding(.vertical, 22).foregroundStyle(.white)
        }
    }
}
/// Rundkarte: 1,4 km Umkreis, Flugrichtung oben
struct Karte: View {
    @ObservedObject var s: Szene; private static let bild = Lader.bild("karte")
    var body: some View {
        let d: CGFloat = 118, m = d / 1400, b = CGFloat(Welt.breite) * m, h = CGFloat(Welt.tiefe) * m
        ZStack {
            ZStack {
                Image(uiImage: Karte.bild).resizable().frame(width: b, height: h).offset(x: b / 2 - CGFloat(s.ort.x) * m, y: -h / 2 + CGFloat(s.ort.y) * m)
                if let p = s.partnerOrt { punkt(p, .yellow, m) }; if let q = s.horstOrt { punkt(q, .orange, m) }
            }.frame(width: d, height: d).rotationEffect(.radians(-Double(s.kurs)))
            Image(systemName: "location.north.fill").font(.system(size: 13)).foregroundStyle(.white).shadow(radius: 2)
        }.frame(width: d, height: d).clipShape(Circle()).overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1.5))
    }
    private func punkt(_ p: SIMD2<Float>, _ f: Color, _ m: CGFloat) -> some View { Circle().fill(f).frame(width: 7, height: 7).offset(x: CGFloat(p.x - s.ort.x) * m, y: -CGFloat(p.y - s.ort.y) * m) }
}
struct Pausenbild: View {
    @ObservedObject var s: Szene; let weiter: () -> Void
    var body: some View {
        ZStack {
            Color.black.opacity(0.6)
            VStack(spacing: 18) {
                Text("Pause").font(.system(size: 34, weight: .semibold, design: .serif))
                HStack(spacing: 12) { ForEach(Szene.arten, id: \.id) { a in Artkarte(a: a, an: s.artId == a.id) { s.waehle(a.id); weiter() } } }
                Bildwahl(s: s); Text("Gerade: \(s.bildrate) Bilder pro Sekunde").font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                Button("Weiterfliegen", action: weiter).buttonStyle(.borderedProminent)
            }
        }.foregroundStyle(.white)
    }
}
