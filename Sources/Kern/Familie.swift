import Foundation

/// Gelege, Brutdauer und Nestlingszeit je Art in Tagen; Legezeit als Tag im Jahr; Farbe von Ei und Dunenkleid
struct Brutdaten {
    enum Ei: Int { case weiss, gefleckt, rotbraun }
    enum Dune: Int { case weiss, grau, creme, braun }
    let eier: Int, brut: Float, nest: Float, von: Float, bis: Float, ei: Ei, dune: Dune
    /// Anteil der Nestlingszeit, ab dem junge Eulen als Aestlinge neben dem Nest sitzen; 1: sie bleiben, bis sie fliegen
    var ast: Float = 1
    static let alle: [String: Brutdaten] = [
        "maeusebussard": Brutdaten(eier: 3, brut: 34, nest: 45, von: 80, bis: 125, ei: .gefleckt, dune: .grau), "wespenbussard": Brutdaten(eier: 2, brut: 34, nest: 42, von: 138, bis: 175, ei: .rotbraun, dune: .weiss),
        "rotmilan": Brutdaten(eier: 3, brut: 32, nest: 48, von: 90, bis: 125, ei: .gefleckt, dune: .creme), "schwarzmilan": Brutdaten(eier: 3, brut: 32, nest: 44, von: 100, bis: 135, ei: .gefleckt, dune: .creme),
        "habicht": Brutdaten(eier: 3, brut: 37, nest: 40, von: 80, bis: 115, ei: .weiss, dune: .weiss), "sperber": Brutdaten(eier: 5, brut: 34, nest: 28, von: 118, bis: 150, ei: .gefleckt, dune: .weiss),
        "rohrweihe": Brutdaten(eier: 4, brut: 33, nest: 38, von: 105, bis: 145, ei: .weiss, dune: .creme), "kornweihe": Brutdaten(eier: 5, brut: 30, nest: 36, von: 115, bis: 150, ei: .weiss, dune: .weiss), "wiesenweihe": Brutdaten(eier: 4, brut: 29, nest: 35, von: 128, bis: 165, ei: .weiss, dune: .creme),
        "fischadler": Brutdaten(eier: 3, brut: 39, nest: 53, von: 100, bis: 135, ei: .gefleckt, dune: .braun), "wanderfalke": Brutdaten(eier: 3, brut: 31, nest: 41, von: 65, bis: 110, ei: .rotbraun, dune: .weiss), "baumfalke": Brutdaten(eier: 3, brut: 30, nest: 31, von: 145, bis: 185, ei: .rotbraun, dune: .weiss),
        "turmfalke": Brutdaten(eier: 5, brut: 28, nest: 31, von: 100, bis: 160, ei: .rotbraun, dune: .weiss), "merlin": Brutdaten(eier: 4, brut: 30, nest: 29, von: 120, bis: 155, ei: .rotbraun, dune: .creme),
        "uhu": Brutdaten(eier: 3, brut: 34, nest: 62, von: 45, bis: 105, ei: .weiss, dune: .creme, ast: 0.60), "waldkauz": Brutdaten(eier: 4, brut: 29, nest: 50, von: 55, bis: 110, ei: .weiss, dune: .weiss, ast: 0.60), "waldohreule": Brutdaten(eier: 5, brut: 28, nest: 34, von: 70, bis: 125, ei: .weiss, dune: .grau, ast: 0.66),
        "schleiereule": Brutdaten(eier: 5, brut: 32, nest: 58, von: 100, bis: 200, ei: .weiss, dune: .weiss), "steinkauz": Brutdaten(eier: 4, brut: 26, nest: 34, von: 100, bis: 145, ei: .weiss, dune: .weiss, ast: 0.85), "sumpfohreule": Brutdaten(eier: 6, brut: 27, nest: 27, von: 90, bis: 140, ei: .weiss, dune: .creme, ast: 0.60),
        "sperlingskauz": Brutdaten(eier: 5, brut: 29, nest: 32, von: 90, bis: 130, ei: .weiss, dune: .grau), "raufusskauz": Brutdaten(eier: 5, brut: 27, nest: 33, von: 75, bis: 135, ei: .weiss, dune: .weiss), "habichtskauz": Brutdaten(eier: 3, brut: 29, nest: 42, von: 70, bis: 120, ei: .weiss, dune: .weiss, ast: 0.80)]
    /// Arten, deren Gelege sich nach den Maeusen richtet
    static let maeusejaeger: Set<String> = ["maeusebussard", "turmfalke", "kornweihe", "wiesenweihe", "waldkauz", "waldohreule", "schleiereule", "steinkauz", "sumpfohreule", "raufusskauz", "habichtskauz"]
}

/// Ein Junges, vom Schlupf bis es auszieht
struct Junges: Codable {
    enum Wo: Int, Codable { case nest, ast, fliegt, fort }
    var alter: Float = 0, hunger: Float = 0.35, not: Float = 0, wo = Wo.nest, saat = 0
    /// Wie heftig es gerade bettelt (0 ... 1) und wie weit der Schnabel offen steht
    var bettelt: Float = 0
}

/// Die eigene Brut: legen, brueten, fuettern, ausfliegen. Im Spiel vergeht ein Brutjahr in gut sechs Tagen
struct Familie: Codable {
    let art: String, soll: Int
    private(set) var eier = 0, bebruetet: Float = 0, jungen: [Junges] = [], geflogen = 0, verloren = 0
    /// Wie satt das bruetende Weibchen ist, wie lange es noch unterwegs ist (Stunden), wie ausgekuehlt das Gelege ist
    private(set) var satt: Float = 0.75, unterwegs: Float = 0, kalt: Float = 0
    /// Kraehe am unbewachten Nest: Stunden, bis sie zugreift; 0 keine
    private(set) var kraehe: Float = 0
    private var legt: Float = 0, sicher: Float = 5, z = 0x9E37, mahnung: Float = 0, beflogen: Float = 0
    /// Laufende Fuetterung: welches Junge gerade einen Bissen bekommt
    var fuettert: Int? = nil
    init(art: String, soll: Int, saat: Int) { self.art = art; self.soll = soll; z = saat | 1 }
    var d: Brutdaten { Brutdaten.alle[art]! }
    /// Brut-Tage je Spieltag
    var tempo: Float { (d.brut + d.nest + Float(soll) * 1.5 + 12) / 6 }
    var imNest: [Int] { jungen.indices.filter { jungen[$0].wo == .nest } }
    var da: [Int] { jungen.indices.filter { jungen[$0].wo != .fort } }
    var vorbei: Bool { eier == 0 && da.isEmpty && (geflogen + verloren > 0 || !jungen.isEmpty) && legt >= Float(soll) }
    var alter: Float { jungen.map { $0.alter }.max() ?? 0 }
    var hunger: Float { da.map { jungen[$0].hunger }.max() ?? 0 }
    /// Noch so klein, dass ein Altvogel waermen muss
    var hudert: Bool { eier > 0 || (!imNest.isEmpty && alter < d.nest * 0.32) }
    private mutating func wurf() -> Float { z = (z &* 1103515245 &+ 12345) & 0x7fffffff; return Float(z >> 8) / Float(0x7fffff) }
    var stand: String {
        if eier > 0, jungen.isEmpty { return eier < soll && legt < Float(soll) ? "\(eier) von \(soll) Eiern" : "\(eier) Eier, Tag \(Int(bebruetet))/\(Int(d.brut))" + (satt < 0.3 ? " – Weibchen hungrig" : "") }
        let n = da.count; if n == 0 { return geflogen > 0 ? "\(geflogen) ausgeflogen" : "" }; let h = hunger; return "\(n) \(n == 1 ? "Junges" : "Junge"), \(Int(alter)) Tage" + (h > 0.85 ? " – verhungern!" : h > 0.55 ? " – hungrig" : h < 0.25 ? " – satt" : "")
    }
    enum Ereignis { case ei(Int), schlupf(Int), verhungert, erfroren, geraubt, kraehe, hungrig, weibHungrig, ast, fluegge(Int), fort(Int), alle(Int) }

    /// Nur fuer Kontrollbilder: eine Brut in einem bestimmten Alter
    static func probe(_ art: String, eier: Int, junge: Int, anteil: Float, bettelt: Float) -> Familie { var f = Familie(art: art, soll: max(eier, junge), saat: 7); f.legt = Float(f.soll); f.eier = eier; f.jungen = (0..<junge).map { Junges(alter: f.d.nest * anteil - Float($0) * 0.5, hunger: 0.7, saat: 1000 + $0 * 37, bettelt: bettelt) }; return f }
    /// Laesst `h` Spielstunden vergehen. `bewacht`: ein Altvogel sitzt auf oder direkt am Nest, `nah`: der Spieler ist in Sichtweite, `maus`: Maeusejahr, `grad`: Kaelte, `schlaeft`: uebersprungene Zeit
    mutating func schritt(_ h: Float, bewacht: Bool, nah: Bool, maus: Float, grad: Float, nass: Float, hohl: Bool, schlaeft: Bool) -> [Ereignis] {
        var e: [Ereignis] = []; let tage = h / 24 * tempo; mahnung = max(0, mahnung - h); let heim = unterwegs <= 0
        // Legen: alle ein bis zwei Tage ein Ei; gebruetet wird ab dem ersten
        if legt < Float(soll) { let v = legt; legt = min(Float(soll), legt + tage / 1.5); if Int(legt) > Int(v) { eier += Int(legt) - Int(v); e.append(.ei(eier)) } }
        if hudert {
            // Das Weibchen zehrt auf dem Nest und muss selbst jagen, wenn niemand ihm Beute bringt
            if heim { satt -= h / 24 * 0.85; if satt < 0.28, mahnung <= 0, !schlaeft { mahnung = 5; e.append(.weibHungrig) }; if satt < 0.03 { unterwegs = 2.6 } } else { unterwegs -= h; if unterwegs <= 0 { satt = 0.55 * klemme(0.5 + 0.5 * maus, 0.4, 1.2) } }
            let warm = bewacht || heim; kalt = warm ? max(0, kalt - h * 0.8) : kalt + h * (0.10 + 0.14 * weich(14, 0, grad) + 0.25 * nass * (hohl ? 0 : 1))
            if warm { bebruetet += eier > 0 ? tage : 0 } else if eier > 0 { bebruetet += tage * 0.3 }
            if kalt > 1 { kalt = 0.55; if eier > 0 { eier -= 1; verloren += 1; e.append(.erfroren) } else if let i = imNest.max(by: { jungen[$0].hunger < jungen[$1].hunger }) { jungen.remove(at: i); verloren += 1; e.append(.erfroren) } }
            if eier > 0, legt >= Float(soll), bebruetet >= d.brut { let n = eier; for i in 0..<n { jungen.append(Junges(alter: Float(n - 1 - i) * (Brutdaten.alle[art]!.ast < 1 || art == "schleiereule" ? 1.4 : 0.6), hunger: 0.3, saat: Int(wurf() * 9999))) }; eier = 0; e.append(.schlupf(n)) }
        } else { unterwegs = 0; satt = min(1, satt + h * 0.1) }
        // Kraehen und Marder kommen, wenn lange niemand wacht. In Hoehle und Kasten sind die Jungen sicher
        if !hohl, !schlaeft, eier > 0 || !imNest.isEmpty, alter < d.nest * 0.6 {
            let offen = !bewacht && !(heim && hudert) && !nah; if kraehe > 0 { if nah || bewacht { kraehe = 0; sicher = 14 } else { kraehe -= h; if kraehe <= 0 { kraehe = 0; sicher = 20; verloren += 1; if eier > 0 { eier -= 1 } else if let i = imNest.last { jungen.remove(at: i) }; e.append(.geraubt) } } }
            else if offen { sicher -= h; if sicher < 0 { sicher = 9 + 12 * wurf(); kraehe = 1.1; e.append(.kraehe) } }
        }
        guard !jungen.isEmpty else { return e }
        // Hunger waechst mit dem Alter. Sind die Jungen groesser, jagt auch das Weibchen; das Selbstjagen lernen sie nach dem Ausfliegen
        let hilft: Float = hudert ? 0.15 : 0.50 * klemme(0.45 + 0.55 * maus, 0.4, 1.25) * (1 - 0.5 * nass)
        for i in jungen.indices where jungen[i].wo != .fort {
            jungen[i].alter += tage; let a = jungen[i].alter / d.nest, bedarf: Float = (0.45 + 0.55 * weich(0, 0.55, a)) * (jungen[i].wo == .fliegt ? 0.7 : 1); jungen[i].hunger = min(1, jungen[i].hunger + h / 24 * bedarf * (1.15 - hilft) * (schlaeft ? 0.55 : 1)); jungen[i].not = jungen[i].hunger >= 0.999 ? jungen[i].not + h : 0
        }
        if hunger > 0.62, mahnung <= 0, !schlaeft { mahnung = 4; e.append(.hungrig) }
        if let i = da.filter({ jungen[$0].not > 5 }).min(by: { jungen[$0].alter < jungen[$1].alter }) { jungen.remove(at: i); verloren += 1; for k in jungen.indices { jungen[k].hunger = max(0, jungen[k].hunger - 0.25); jungen[k].not = 0 }; e.append(.verhungert) }
        for i in jungen.indices {
            let a = jungen[i].alter / d.nest; if jungen[i].wo == .nest, d.ast < 1, a >= d.ast { jungen[i].wo = .ast; if !jungen.contains(where: { $0.wo == .fliegt }), jungen.filter({ $0.wo == .ast }).count == 1 { e.append(.ast) } }
            if jungen[i].wo.rawValue < Junges.Wo.fliegt.rawValue, a >= 1 { jungen[i].wo = .fliegt; e.append(.fluegge(i)) }
            if jungen[i].wo == .fliegt, jungen[i].alter > d.nest + tempo * 1.6 + Float(jungen[i].saat % 7) { jungen[i].wo = .fort; geflogen += 1; e.append(.fort(i)) }
        }
        if vorbei { e.append(.alle(geflogen)) }; return e
    }
    /// Beute fuers bruetende Weibchen
    mutating func versorge(_ n: Float) { satt = min(1, satt + n); mahnung = 3 }
    /// Ein Bissen fuer das hungrigste Junge; gibt zurueck, wer ihn bekommen hat
    mutating func fuettere(_ n: Float) -> Int? { guard let i = da.filter({ jungen[$0].wo != .fliegt || true }).max(by: { jungen[$0].hunger < jungen[$1].hunger }), jungen[i].hunger > 0.02 else { return nil }; jungen[i].hunger = max(0, jungen[i].hunger - n); jungen[i].not = 0; mahnung = 2; return i }
    mutating func bettle(_ dt: Float, _ an: Bool) { for i in jungen.indices { let soll: Float = an && jungen[i].hunger > 0.12 ? 1 : jungen[i].hunger > 0.6 ? 0.35 : 0; jungen[i].bettelt += (soll - jungen[i].bettelt) * (1 - exp(-dt * 4)) } }
    /// Groesse gegenueber dem Altvogel: anfangs ein Flaum von wenigen Zentimetern
    static func gross(_ a: Float) -> Float { 0.24 + 0.72 * weich(-0.12, 0.80, a) }
}

extension Spiel {
    private var hohl: Bool { art.brut == .hoehle || art.brut == .obstbaum || nest.map { n in welt.bauten?.scheune(n.ort.x, -n.ort.z) != nil || welt.bauten?.luke(n.ort + V3(0, 0.1, 0)) != nil } ?? false }
    /// Ist jetzt Brutzeit? Nach einem spaeten Start gibt es noch ein Ersatzgelege
    var brutzeit: Bool { let d = Brutdaten.alle[art.id]!; return lauf.jahrtag > d.von - 8 && lauf.jahrtag < d.bis + 50 }
    private func beginne() {
        guard familie == nil, balz.gepaart, nest?.fertig == true else { return }
        guard brutzeit else { if brutHinweis != lauf.tage { brutHinweis = lauf.tage; let d = Brutdaten.alle[art.id]!; var t = lauf; t.jahrtag = d.von; melde("Die Eier kommen erst in der Brutzeit, ab \(t.datum)") }; return }
        if ausgebruetet == lauf.jahr { return }; let d = Brutdaten.alle[art.id]!; var n = d.eier; if Brutdaten.maeusejaeger.contains(art.id) { n += maeuse > 1.4 ? 2 : maeuse > 0.85 ? 0 : maeuse > 0.5 ? -1 : -2 }; if lauf.jahrtag > d.bis { n -= 1 }
        familie = Familie(art: art.id, soll: max(1, n), saat: lauf.tage * 7919 + gefangen * 31 + 17); melde("Dein Weibchen sitzt auf dem Nest und legt das erste Ei"); ereignis += 1
    }
    /// Steht oder sitzt der Spieler direkt am Nest?
    var wacht: Bool { amNest }
    func brueten(_ dt: Float) {
        beginne(); guard familie != nil, let n = nest else { balz.nestplatz = nil; return }; let nah = laenge(n.ort - flug.pos) < 45, h = dt * 24 / Tageslauf.dauer * lauf.raffung
        let e = familie!.schritt(h, bewacht: wacht, nah: nah, maus: maeuse, grad: wetter.grad, nass: wetter.regen, hohl: hohl, schlaeft: false); verkuende(e); guard let f = familie else { balz.nestplatz = nil; return }
        // Das Weibchen sitzt, solange es waermen muss; kommt der Spieler ans Nest, macht es Platz
        balz.nestplatz = f.hudert && f.unterwegs <= 0 && !wacht ? n.ort + V3(0, art.steh, 0) : nil
        familie!.bettle(dt, nah && (traegtBeute || wacht)); if mahl == nil { familie!.fuettert = nil }
        if f.kraehe > 0 { if let i = natur.tiere.indices.first(where: { natur.tiere[$0].art == .kraehe && $0 != getragen }), laenge(natur.tiere[i].ort - n.ort) > 1.2 { natur.tiere[i].aktiv = true; natur.tiere[i].tun = .sitzt; natur.tiere[i].tempo = 0; natur.tiere[i].x = n.ort.x + 0.45; natur.tiere[i].n = -n.ort.z; natur.tiere[i].y = n.ort.y + 0.05; natur.tiere[i].zeit = 60 } }
        jungvoegel(dt)
    }
    /// Uebersprungene Stunden: das Weibchen wacht und fuettert so gut es kann
    func brutRuht(_ h: Float) { guard familie != nil else { return }; var r = h, alle: [Familie.Ereignis] = []; while r > 0, familie != nil { let s = min(r, 0.5); alle += familie!.schritt(s, bewacht: true, nah: true, maus: maeuse, grad: wetter.grad, nass: 0, hohl: hohl, schlaeft: true); r -= s }; verkuende(alle) }
    private func verkuende(_ l: [Familie.Ereignis]) {
        for e in l {
            switch e {
            case .ei(let n): melde(n == 1 ? "Das erste Ei liegt im Nest. Bring deinem Weibchen Beute, damit es brüten kann" : "Es liegen \(n) Eier im Nest")
            case .schlupf(let n): ereignis += 1; melde("\(n) \(n == 1 ? "Junges ist" : "Junge sind") geschlüpft! Bring Beute zum Nest"); chronik.junge += n
            case .verhungert: melde("Das schwächste Junge ist verhungert. Bring öfter Beute")
            case .erfroren: melde(familie?.eier ?? 0 > 0 ? "Ein Ei ist ausgekühlt – das Nest war zu lange unbewacht" : "Ein Junges ist ausgekühlt – das Nest war zu lange unbewacht")
            case .geraubt: melde("Eine Krähe hat das Nest geplündert")
            case .kraehe: ereignis += 1; lauf.raffung = 1; melde("Eine Krähe ist am Nest! Flieg hin und vertreib sie")
            case .hungrig: melde("Deine Jungen betteln – sie brauchen Beute")
            case .weibHungrig: melde("Dein Weibchen hat Hunger. Ohne Beute muss es das Gelege verlassen")
            case .ast: melde("Die Jungen klettern aus dem Nest und sitzen als Ästlinge in den Zweigen")
            case .fluegge: ereignis += 1; melde("Der erste Flug! Ein Junges ist flügge, du musst es noch weiter füttern")
            case .fort: melde("Ein Junges jagt jetzt selbst und zieht in ein eigenes Revier")
            case .alle(let n): familie = nil; ausgebruetet = lauf.jahr; if n > 0 { chronik.bruten += 1; chronik.ausgeflogen += n; ziele[5].fertig = true; ereignis += 1; melde("Alle Jungen sind selbstständig: \(n) ausgeflogen") } else { melde("Die Brut ist verloren. Ihr könnt es noch einmal versuchen"); ausgebruetet = -1 }; for i in natur.tiere.indices where natur.tiere[i].jung >= 0 { natur.tiere[i].aktiv = false; natur.tiere[i].jung = -1 }
            }
        }
    }
    /// Am Nest gelandet: die Beute geht ans Weibchen oder Bissen fuer Bissen an die Jungen
    func beuteFuersNest(_ dt: Float, _ i: Int) -> Bool {
        guard familie != nil, wacht || (familie!.imNest.isEmpty && jungeNah != nil) else { return false }; let t = natur.tiere[i], wert = t.kg / (0.19 * pow(art.masse, 0.7))
        if familie!.jungen.isEmpty { guard familie!.eier > 0, familie!.satt < 0.9 else { return false }; gabe += dt; if gabe > 1.6 { gabe = 0; familie!.versorge(max(0.25, wert * 1.2)); getragen = nil; mahl = nil; natur.neu(i, flug.pos); balz.partnerRuft = 1; melde("Dein Weibchen frisst. Solange kannst du die Eier wärmen") }; return true }
        return false
    }
    /// Wie viel ein Bissen den Jungen bringt; nil: der Spieler frisst selbst
    func fuetterBissen(_ i: Int, _ anteil: Float) -> Bool {
        guard familie != nil, wacht || (familie!.imNest.isEmpty && jungeNah != nil), familie!.hunger > 0.10 else { return false }; let t = natur.tiere[i], wert = t.kg / (0.19 * pow(art.masse, 0.7)) * 3.2 * anteil; guard let k = familie!.fuettere(max(0.06, wert)) else { return false }; familie!.fuettert = k; return true
    }
    /// Ein ausgeflogenes Junges direkt neben dem Spieler
    var jungeNah: Int? { natur.tiere.indices.first { natur.tiere[$0].jung >= 0 && natur.tiere[$0].aktiv && laenge(natur.tiere[$0].ort - flug.pos) < 5 } }

    // MARK: Aestlinge und fluegge Junge
    private func jungvoegel(_ dt: Float) {
        guard let f = familie, let n = nest else { return }
        for (k, j) in f.jungen.enumerated() where j.wo == .ast || j.wo == .fliegt {
            let i: Int; if let q = natur.tiere.indices.first(where: { natur.tiere[$0].jung == j.saat }) { i = q } else {
                var t = Tier(art: .sgreif, id: natur.nummer()); t.vogel = art.id; t.jung = j.saat; t.aktiv = true; t.x = n.ort.x; t.n = -n.ort.z; t.y = n.ort.y; t.tun = .sitzt; t.zeit = 1 + Float(k); if let frei = natur.tiere.indices.first(where: { natur.tiere[$0].art == .sgreif && natur.tiere[$0].jung == -2 }) { natur.tiere[frei] = t; i = frei } else { natur.tiere.append(t); i = natur.tiere.count - 1 } }
            natur.jungschritt(i, dt, um: j.wo == .ast ? n.ort : (traegtBeute && laenge(flug.pos - n.ort) < 260 ? flug.pos : n.ort), weite: j.wo == .ast ? 9 : traegtBeute ? 18 : 60, bettelt: j.bettelt, blick: flug.pos, art: art)
        }
        for i in natur.tiere.indices where natur.tiere[i].jung >= 0 && !f.jungen.contains(where: { $0.saat == natur.tiere[i].jung && $0.wo != .fort && $0.wo != .nest }) { natur.tiere[i].jung = -2; natur.tiere[i].aktiv = false }
    }
}
extension Tierwelt {
    func jungschritt(_ i: Int, _ dt: Float, um: V3, weite: Float, bettelt: Float, blick: V3, art a: Art) {
        var t = tiere[i]; t.zeit -= dt; if t.tun == .gefangen { return }
        if t.tun == .fliegt { zielflug(&t, dt, a, true); if t.tun == .sitzt { t.zeit = zufall(9, 30) * (weite < 20 ? 0.8 : 1.4) } }
        else {
            t.tun = .sitzt; t.tempo = 0; t.schlag = bettelt > 0.5 ? 0.6 : 0; let d = blick - t.ort; if bettelt > 0.3 { t.blick += winkel(atan2(d.x, -d.z) - t.blick) * min(1, dt * 2) }
            if t.zeit < 0 { t.zeit = zufall(4, 9); let l = ansitze(um + V3(0, 1, 0), max(weite, 6)).filter { ($0.ort == .ast || $0.ort == .pfahl || $0.ort == .dach || $0.ort == .scheune || $0.ort == .turm) && laenge($0.p - t.ort) > 0.8 && laenge($0.p - blick) > 1.1 }; if !l.isEmpty { let q = l[Int(zufall(0, Float(l.count) - 0.01))]; losZu(&t, q, a.steh) } }
        }; tiere[i] = t
    }
}
