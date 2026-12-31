import SwiftUI
import SceneKit

@main struct GreifvogelApp: App { var body: some Scene { WindowGroup { Hauptansicht().ignoresSafeArea().statusBarHidden().persistentSystemOverlays(.hidden).preferredColorScheme(.dark) } } }

struct SzenenSicht: UIViewRepresentable {
    let s: Szene
    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(); v.scene = s.szene; v.pointOfView = s.kamera; v.delegate = s; v.isPlaying = true; v.rendersContinuously = true; v.antialiasingMode = .multisampling2X; v.preferredFramesPerSecond = 60; v.backgroundColor = .black; v.isUserInteractionEnabled = false; s.sicht = v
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
    var body: some View { VStack(spacing: 18) { Text("Greifvogel").font(.system(size: 40, weight: .semibold, design: .serif)); Text("Revier Brenig · Bornheim").foregroundStyle(.secondary); ProgressView(value: Double(s.fortschritt)).frame(width: 260).tint(.white); Text(s.ladeText).font(.footnote).foregroundStyle(.secondary) } }
}
struct Startbild: View {
    @ObservedObject var s: Szene; let los: () -> Void
    var body: some View {
        ZStack(alignment: .leading) {
            LinearGradient(colors: [.black.opacity(0.78), .black.opacity(0.0)], startPoint: .leading, endPoint: .trailing)
            VStack(alignment: .leading, spacing: 12) {
                Text("Greifvogel").font(.system(size: 46, weight: .semibold, design: .serif))
                Text("Raufußbussard").font(.title2); Text("Buteo lagopus · Wintergast im Rheinland").italic().foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 5) { Label("Links: Stick zum Steuern", systemImage: "l.joystick"); Label("Schlag: Flügelschlag, kostet Kraft", systemImage: "bird"); Label("Rütteln: in der Luft stehen und spähen", systemImage: "eye"); Label("Stoß: Flügel anlegen und zugreifen", systemImage: "arrow.down.right"); Label("Ansitz: auf einem Baum landen", systemImage: "tree") }.font(.subheadline).padding(.vertical, 6)
                Picker("Licht", selection: Binding(get: { s.abend }, set: { s.licht(abend: $0) })) { Text("Tag").tag(false); Text("Abend").tag(true) }.pickerStyle(.segmented).frame(width: 220)
                Button(action: los) { Text("Losfliegen").font(.headline).padding(.horizontal, 34).padding(.vertical, 13).background(.white, in: Capsule()).foregroundStyle(.black) }.padding(.top, 6)
                Text("Gelände: Copernicus/Sentinel-2, OpenStreetMap-Mitwirkende").font(.caption2).foregroundStyle(.secondary)
            }.padding(.leading, 60)
        }
    }
}
struct Knopf: View {
    let t: String, bild: String, an: Bool, halten: (Bool) -> Void; @State private var unten = false
    var body: some View {
        VStack(spacing: 3) { Image(systemName: bild).font(.system(size: 22, weight: .medium)); Text(t).font(.system(size: 11, weight: .medium)) }.frame(width: 78, height: 78).background(.black.opacity(unten || an ? 0.62 : 0.34), in: Circle()).overlay(Circle().stroke(.white.opacity(unten || an ? 0.95 : 0.35), lineWidth: 1.5)).foregroundStyle(.white)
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
    var body: some View {
        ZStack {
            ForEach(s.marken) { m in Circle().stroke(m.art == 1 ? Color.orange : .white, lineWidth: 1.4).frame(width: m.groesse, height: m.groesse).opacity(0.75).position(x: m.x, y: m.y) }.allowsHitTesting(false)
            HStack(spacing: 0) { Stick { v in let f = { (a: CGFloat) -> Float in let x = Float(a); return abs(x) < 0.06 ? 0 : x * abs(x) * 0.55 + x * 0.45 }; s.steuer.x = f(v.width); s.steuer.y = f(-v.height) }; Color.clear.allowsHitTesting(false) }
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 9) {
                        Balken(bild: "bolt.heart", wert: s.energie, farbe: s.energie < 0.25 ? .red : .green); Balken(bild: "wind", wert: s.puste, farbe: .cyan)
                        HStack(spacing: 14) { Text("\(s.tempo) km/h"); Text("\(s.hoehe) m"); Text(String(format: "%+.1f m/s", s.steigen)).foregroundStyle(s.steigen > 0.4 ? .green : .white) }.font(.system(.subheadline, design: .monospaced).weight(.medium))
                        Karte(s: s)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Button { pause = true; s.pause = true } label: { Image(systemName: "pause.fill").padding(12).background(.black.opacity(0.35), in: Circle()) }
                        ForEach(Array(s.ziele.enumerated()), id: \.offset) { _, z in HStack(spacing: 6) { Text(z.titel); if !z.fertig { Text(z.stand).foregroundStyle(.secondary) }; Image(systemName: z.fertig ? "checkmark.circle.fill" : "circle").foregroundStyle(z.fertig ? .green : .white.opacity(0.5)) }.font(.caption) }
                    }
                }.shadow(color: .black.opacity(0.7), radius: 3)
                if !s.meldung.isEmpty { Text(s.meldung).font(.headline).padding(.horizontal, 18).padding(.vertical, 9).background(.black.opacity(0.45), in: Capsule()).transition(.opacity) }
                Spacer()
                HStack(alignment: .bottom) {
                    Spacer()
                    if s.lage == .flug {
                        VStack(spacing: 14) { Knopf(t: "Ansitz", bild: "tree", an: false) { if $0 { s.spiel.ansitzOderStart() } }; Knopf(t: "Rütteln", bild: "eye", an: s.ruettelt) { s.steuer.ruettel = $0 } }
                        VStack(spacing: 14) { Knopf(t: "Stoß", bild: "arrow.down.right", an: false) { s.steuer.stoss = $0 }; Knopf(t: "Schlag", bild: "bird", an: false) { s.steuer.schlag = $0 } }
                    } else {
                        if s.lage == .ansitz && s.balz == 0 && s.ziele.count > 4 && s.ziele[3].fertig && !s.ziele[4].fertig { Knopf(t: "Horst", bild: "house", an: false) { if $0 { s.spiel.baueHorst() } } }
                        Knopf(t: "Abflug", bild: "arrow.up.right", an: false) { if $0 { s.steuer = Steuer(); s.spiel.ansitzOderStart() } }
                    }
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
                punkt(s.partnerOrt, .yellow, m); if let q = s.horstOrt { punkt(q, .orange, m) }
            }.frame(width: d, height: d).rotationEffect(.radians(-Double(s.kurs)))
            Image(systemName: "location.north.fill").font(.system(size: 13)).foregroundStyle(.white).shadow(radius: 2)
        }.frame(width: d, height: d).clipShape(Circle()).overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1.5))
    }
    private func punkt(_ p: SIMD2<Float>, _ f: Color, _ m: CGFloat) -> some View { Circle().fill(f).frame(width: 7, height: 7).offset(x: CGFloat(p.x - s.ort.x) * m, y: -CGFloat(p.y - s.ort.y) * m) }
}
struct Pausenbild: View {
    @ObservedObject var s: Szene; let weiter: () -> Void
    var body: some View { ZStack { Color.black.opacity(0.6); VStack(spacing: 16) { Text("Pause").font(.system(size: 34, weight: .semibold, design: .serif)); Picker("Licht", selection: Binding(get: { s.abend }, set: { s.licht(abend: $0) })) { Text("Tag").tag(false); Text("Abend").tag(true) }.pickerStyle(.segmented).frame(width: 220); Button("Weiterfliegen", action: weiter).buttonStyle(.borderedProminent) } }.foregroundStyle(.white) }
}
