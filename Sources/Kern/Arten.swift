import Foundation

enum Brut { case wald, feldgehoelz, fels, gebaeude, hoehle, obstbaum, roehricht, acker }
/// Schritte der Balz, je Art verschieden
enum Balzschritt { case ruf(Int), kreisen(Float), wellen(Int), klatschen(Int), steil(Int), uebergabe(luft: Bool), sitzen }
/// Was die Stoss-Taste tut: Fluegel anlegen, mit voller Kraft sprinten oder abkippen
enum Stossart { case falten, sprint, kippen }

/// Artdaten. Masse, Spannweite und Flaeche nach Literatur, Reisetempo nach Radarmessungen (Alerstam 2007, Bruderer und Boldt 2001)
struct Art {
    var id, name, latein, status: String
    var masse, spannweite, flaeche: Float
    var vReise: Float = 11, vStoss: Float = 32, maxLast: Float = 4.6, wende: Float = 1, schub: Float = 1
    var takt: Float = 2.6
    /// Hoechstes Tempo im waagerechten Verfolgungsflug mit vollem Kraftschlag
    var vJagd: Float = 0
    var nachtaktiv = false, leise: Float = 1, steh: Float = 0.177
    var ruettelt = false, stossart = Stossart.falten, stossName = "Stoß", jagd = ""
    var beute: [TierArt] = [], beuteText = ""
    var brut = Brut.wald, brutText = "Horstbaum am Waldrand", balz: [Balzschritt] = [.ruf(2), .kreisen(12), .uebergabe(luft: false)]
    /// Haltung im Gleitflug: V-Stellung und Knick der Hand (Bogenmass), Schlagweite
    var vform: Float = 0.05, knick: Float = 0, weite: Float = 0.50
    /// Langsamster sicherer Flug aus der Flaechenbelastung
    var vMin: Float { 0.92 * (2 * masse * 9.81 / (1.2 * flaeche * 1.75)).squareRoot() }
    var taktLangsam: Float { takt * 1.22 }
    var streckung: Float { spannweite * spannweite / flaeche }
    var eule: Bool { leise < 0.95 }
    /// Groesste Beute, mit der die Art noch weiterfliegen kann (kg)
    var traglast: Float { masse * 0.45 }

    static let alle: [Art] = liste.map { a in var b = a; b.steh = stehhoehe[a.id] ?? 0.2; b.vJagd = jagdtempo[a.id] ?? a.vReise * 1.30; return b }
    private static let liste: [Art] = [
        Art(id: "maeusebussard", name: "Mäusebussard", latein: "Buteo buteo", status: "Häufigster Greif, Brutvogel", masse: 0.885, spannweite: 1.24, flaeche: 0.269, vReise: 11.8, vStoss: 34, takt: 2.6 , ruettelt: true,
            jagd: "Ansitz auf Pfählen und Bäumen, Kreisen in der Thermik, gelegentlich Rütteln.", beute: [.feldmaus, .waldmaus, .ratte, .kaninchen, .kroete, .regenwurm, .aas], beuteText: "Mäuse, Jungkaninchen, Kröten, Regenwürmer", balz: [.ruf(2), .kreisen(14), .wellen(3), .uebergabe(luft: false)], vform: 0.13),
        Art(id: "wespenbussard", name: "Wespenbussard", latein: "Pernis apivorus", status: "Sommervogel, selten", masse: 0.778, spannweite: 1.28, flaeche: 0.247, vReise: 11.5, vStoss: 28, takt: 2.5,
            jagd: "Folgt Wespen zu ihrem Nest und gräbt es am Boden aus.", beute: [.wespennest, .kroete, .regenwurm], beuteText: "Wespenlarven, selten Lurche", balz: [.ruf(2), .kreisen(10), .klatschen(3), .uebergabe(luft: false)], vform: -0.02),
        Art(id: "rotmilan", name: "Rotmilan", latein: "Milvus milvus", status: "Brutvogel, Charakterart", masse: 1.01, spannweite: 1.66, flaeche: 0.325, vReise: 11.5, vStoss: 30, wende: 1.1, takt: 2.25,
            jagd: "Segelt suchend über Feldern und greift im Vorbeiflug zu. Nimmt auch Aas.", beute: [.feldmaus, .ratte, .aas, .regenwurm, .kaninchen, .kroete], beuteText: "Mäuse, Aas, Regenwürmer", balz: [.ruf(2), .kreisen(16), .steil(2), .uebergabe(luft: false)], vform: 0.0, knick: -0.05),
        Art(id: "schwarzmilan", name: "Schwarzmilan", latein: "Milvus migrans", status: "Sommervogel am Rhein", masse: 0.815, spannweite: 1.50, flaeche: 0.280, vReise: 11.5, vStoss: 30, wende: 1.1, takt: 2.4,
            jagd: "Sucht über Wasser und Feldern, nimmt Fische von der Oberfläche.", beute: [.fisch, .feldmaus, .aas, .ratte, .kroete], beuteText: "Fische, Aas, Mäuse", balz: [.ruf(3), .kreisen(14), .steil(2), .uebergabe(luft: false)], vform: -0.02, knick: -0.04),
        Art(id: "habicht", name: "Habicht", latein: "Accipiter gentilis", status: "Brutvogel in Wäldern", masse: 0.98, spannweite: 1.08, flaeche: 0.190, vReise: 14.5, vStoss: 36, maxLast: 6.2, wende: 1.32, schub: 1.75, takt: 3.5, stossart: .sprint, stossName: "Sprint",
            jagd: "Überraschungsjäger: verdeckt sitzen, tief und gedeckt anfliegen, kurzer Sprint.", beute: [.taube, .kraehe, .fasan, .kaninchen, .hoernchen, .star, .ente, .ratte], beuteText: "Tauben, Krähen, Eichhörnchen, Kaninchen", balz: [.ruf(3), .kreisen(8), .wellen(3), .uebergabe(luft: false)], vform: 0.02, weite: 0.46),
        Art(id: "sperber", name: "Sperber", latein: "Accipiter nisus", status: "Brutvogel, auch in Gärten", masse: 0.155, spannweite: 0.63, flaeche: 0.058, vReise: 11.3, vStoss: 27, maxLast: 6.8, wende: 1.55, schub: 1.8, takt: 5.0, stossart: .sprint, stossName: "Sprint",
            jagd: "Blitzschnell um Hecken und Häuser, überrascht Kleinvögel aus nächster Nähe.", beute: [.sperling, .star, .rotkehlchen, .lerche, .schwalbe], beuteText: "Sperlinge, Finken, Stare", brutText: "Dichter Fichtenbestand", balz: [.ruf(3), .kreisen(8), .wellen(3), .uebergabe(luft: false)], vform: 0.02, weite: 0.48),
        Art(id: "wanderfalke", name: "Wanderfalke", latein: "Falco peregrinus", status: "Brutvogel an Türmen und Felsen", masse: 0.79, spannweite: 1.02, flaeche: 0.126, vReise: 15.5, vStoss: 89, maxLast: 9, wende: 1.0, schub: 1.45, takt: 3.7, stossName: "Steilstoß",
            jagd: "Steigt hoch, wartet an und stürzt mit angelegten Flügeln auf fliegende Vögel. Bis 320 km/h.", beute: [.taube, .star, .kraehe, .ente, .lerche, .schwalbe, .sperling], beuteText: "Nur Vögel, in der Luft geschlagen", brut: .fels, brutText: "Felswand, Grube oder Turm", balz: [.ruf(3), .steil(2), .uebergabe(luft: true)], vform: 0.0, weite: 0.40),
        Art(id: "baumfalke", name: "Baumfalke", latein: "Falco subbuteo", status: "Sommervogel, selten", masse: 0.24, spannweite: 0.78, flaeche: 0.078, vReise: 13, vStoss: 62, maxLast: 7.5, wende: 1.35, schub: 1.5, takt: 4.3, stossName: "Steilstoß",
            jagd: "Reißend schnell und wendig, fängt Schwalben und Libellen im Flug.", beute: [.schwalbe, .libelle, .lerche, .star, .sperling], beuteText: "Schwalben, Lerchen, Libellen", brut: .feldgehoelz, brutText: "Altes Krähennest", balz: [.ruf(3), .steil(2), .uebergabe(luft: true)], vform: -0.02, weite: 0.42),
        Art(id: "turmfalke", name: "Turmfalke", latein: "Falco tinnunculus", status: "Häufiger Brutvogel", masse: 0.205, spannweite: 0.74, flaeche: 0.071, vReise: 10.3, vStoss: 30, maxLast: 5.4, wende: 1.25, schub: 1.15, takt: 4.3, ruettelt: true,
            jagd: "Der Rüttler: steht über dem Feld, geht stufenweise tiefer und stößt zu.", beute: [.feldmaus, .waldmaus, .sperling, .regenwurm, .lerche], beuteText: "Vor allem Feldmäuse", brut: .gebaeude, brutText: "Nische an Scheune, Turm oder Haus", balz: [.ruf(3), .klatschen(2), .uebergabe(luft: false)], vform: 0.02, weite: 0.46),
        Art(id: "merlin", name: "Merlin", latein: "Falco columbarius", status: "Wintergast und Durchzügler", masse: 0.18, spannweite: 0.60, flaeche: 0.050, vReise: 13, vStoss: 42, maxLast: 7, wende: 1.45, schub: 1.7, takt: 4.9, stossart: .sprint, stossName: "Sprint",
            jagd: "Jagt flach über dem Boden und hetzt Kleinvögel mit engen Haken.", beute: [.lerche, .sperling, .star, .rotkehlchen], beuteText: "Lerchen, Pieper, Finken", brut: .feldgehoelz, brutText: "Altes Krähennest", balz: [.ruf(3), .steil(1), .uebergabe(luft: true)], vform: 0.0, weite: 0.42),
        Art(id: "rohrweihe", name: "Rohrweihe", latein: "Circus aeruginosus", status: "Sommervogel, selten", masse: 0.60, spannweite: 1.24, flaeche: 0.215, vReise: 10.4, vStoss: 20, maxLast: 4.8, wende: 1.15, takt: 2.7, stossart: .kippen, stossName: "Kippen",
            jagd: "Gaukelt niedrig über Schilf und Feldern und lässt sich plötzlich fallen.", beute: [.feldmaus, .lerche, .ratte, .kroete, .ente, .kaninchen], beuteText: "Mäuse, Jungvögel, Lurche", brut: .roehricht, brutText: "Schilf oder dichtes Ufer", balz: [.ruf(2), .wellen(3), .uebergabe(luft: true)], vform: 0.24),
        Art(id: "kornweihe", name: "Kornweihe", latein: "Circus cyaneus", status: "Wintergast", masse: 0.35, spannweite: 1.05, flaeche: 0.150, vReise: 9.3, vStoss: 20, maxLast: 5, wende: 1.25, takt: 3.0, stossart: .kippen, stossName: "Kippen",
            jagd: "Niedriger Suchflug, ortet Mäuse auch mit dem Gehör.", beute: [.feldmaus, .lerche, .sperling, .waldmaus], beuteText: "Feldmäuse, Kleinvögel", brut: .acker, brutText: "Getreide oder hohes Gras", balz: [.ruf(2), .wellen(4), .uebergabe(luft: true)], vform: 0.24),
        Art(id: "wiesenweihe", name: "Wiesenweihe", latein: "Circus pygargus", status: "Sehr seltener Durchzügler", masse: 0.265, spannweite: 1.11, flaeche: 0.135, vReise: 8.7, vStoss: 20, maxLast: 5, wende: 1.3, takt: 2.9, stossart: .kippen, stossName: "Kippen",
            jagd: "Seeschwalbenartig leichter Suchflug dicht über dem Getreide.", beute: [.feldmaus, .lerche, .libelle, .waldmaus], beuteText: "Mäuse, Lerchen, große Insekten", brut: .acker, brutText: "Im Getreide", balz: [.ruf(2), .wellen(4), .uebergabe(luft: true)], vform: 0.22),
        Art(id: "fischadler", name: "Fischadler", latein: "Pandion haliaetus", status: "Durchzügler am Rhein", masse: 1.58, spannweite: 1.60, flaeche: 0.320, vReise: 12.4, vStoss: 30, maxLast: 4.4, wende: 0.95, takt: 2.35, ruettelt: true, stossName: "Tauchstoß",
            jagd: "Rüttelt über dem Wasser und stürzt mit den Fängen voran hinein.", beute: [.fisch], beuteText: "Nur Fische", brutText: "Freie Baumspitze", balz: [.ruf(3), .wellen(3), .uebergabe(luft: false)], vform: 0.10, knick: -0.22),
        Art(id: "uhu", name: "Uhu", latein: "Bubo bubo", status: "Brutvogel, auch in Gruben", masse: 2.5, spannweite: 1.68, flaeche: 0.42, vReise: 11, vStoss: 24, maxLast: 4.4, wende: 0.95, takt: 2.0, nachtaktiv: true, leise: 0.72, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Ansitz und niedriger Suchflug bei Nacht. Pflückt Vögel vom Schlafast.", beute: [.igel, .taube, .kraehe, .ratte, .kaninchen, .hase, .sbussard, .sturmfalke, .swaldohreule, .sgreif, .schleiereule, .kauz, .ente, .fasan, .bussard, .milan, .turmfalke, .wanderfalke], beuteText: "Igel, Ratten, schlafende Tauben und Krähen, alle anderen Eulen und Greife außer dem Fischadler", brut: .fels, brutText: "Nische in Felswand oder Grube", balz: [.ruf(3), .sitzen, .uebergabe(luft: false)], vform: -0.01, weite: 0.48),
        Art(id: "waldkauz", name: "Waldkauz", latein: "Strix aluco", status: "Häufigste Eule", masse: 0.48, spannweite: 0.97, flaeche: 0.140, vReise: 9.5, vStoss: 20, maxLast: 5, wende: 1.15, takt: 3.0, nachtaktiv: true, leise: 0.66, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Wartet im Wald auf niedrigem Ast und lauscht.", beute: [.waldmaus, .feldmaus, .kroete, .regenwurm, .ratte, .sperling, .rotkehlchen], beuteText: "Mäuse, Kröten, Regenwürmer", brut: .hoehle, brutText: "Baumhöhle im alten Wald", balz: [.ruf(4), .sitzen, .uebergabe(luft: false)], vform: 0.0),
        Art(id: "waldohreule", name: "Waldohreule", latein: "Asio otus", status: "Brutvogel an Feldgehölzen", masse: 0.29, spannweite: 0.96, flaeche: 0.128, vReise: 8.4, vStoss: 19, maxLast: 5, wende: 1.2, takt: 3.0, nachtaktiv: true, leise: 0.62, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Niedriger Suchflug über Wiesen entlang von Hecken.", beute: [.feldmaus, .waldmaus, .sperling], beuteText: "Fast nur Feldmäuse", brut: .feldgehoelz, brutText: "Altes Krähennest", balz: [.ruf(3), .klatschen(3), .uebergabe(luft: false)], vform: 0.05),
        Art(id: "schleiereule", name: "Schleiereule", latein: "Tyto alba", status: "Brutvogel in Scheunen", masse: 0.31, spannweite: 0.90, flaeche: 0.118, vReise: 7.6, vStoss: 18, maxLast: 5, wende: 1.25, takt: 3.1, nachtaktiv: true, leise: 0.55, ruettelt: true, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Ortet Mäuse im Dunkeln nach Gehör, rüttelt kurz und lässt sich fallen.", beute: [.feldmaus, .waldmaus, .ratte], beuteText: "Feld- und Spitzmäuse", brut: .gebaeude, brutText: "Scheune oder Kirchturm", balz: [.ruf(3), .klatschen(2), .uebergabe(luft: false)], vform: 0.06),
        Art(id: "steinkauz", name: "Steinkauz", latein: "Athene noctua", status: "Brutvogel in Obstwiesen", masse: 0.18, spannweite: 0.56, flaeche: 0.046, vReise: 10, vStoss: 20, maxLast: 5.5, wende: 1.35, schub: 1.25, takt: 4.9, nachtaktiv: true, leise: 0.85, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Jagt vom Zaunpfahl und rennt auch zu Fuß hinter Beute her.", beute: [.regenwurm, .feldmaus, .waldmaus, .kroete, .sperling], beuteText: "Regenwürmer, Mäuse, Käfer", brut: .obstbaum, brutText: "Höhle im alten Obstbaum", balz: [.ruf(4), .sitzen, .uebergabe(luft: false)], vform: 0.0, weite: 0.52),
        Art(id: "sumpfohreule", name: "Sumpfohreule", latein: "Asio flammeus", status: "Seltener Wintergast", masse: 0.33, spannweite: 1.03, flaeche: 0.138, vReise: 8.2, vStoss: 19, maxLast: 5, wende: 1.15, takt: 2.7, leise: 0.66, ruettelt: true, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Jagt auch bei Tag, weihenartig niedrig über offenem Land.", beute: [.feldmaus, .waldmaus, .lerche], beuteText: "Wühlmäuse", brut: .acker, brutText: "Am Boden in hohem Gras", balz: [.ruf(3), .klatschen(4), .uebergabe(luft: false)], vform: 0.10),
        Art(id: "raufusskauz", name: "Raufußkauz", latein: "Aegolius funereus", status: "Brutvogel der Eifel", masse: 0.125, spannweite: 0.56, flaeche: 0.054, vReise: 8.8, vStoss: 18, maxLast: 5.5, wende: 1.35, schub: 1.2, takt: 4.2, nachtaktiv: true, leise: 0.58, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Kurzer Ansitz im Nadelwald, ortet genau nach Gehör.", beute: [.waldmaus, .feldmaus], beuteText: "Waldmäuse", brut: .hoehle, brutText: "Schwarzspechthöhle", balz: [.ruf(4), .sitzen, .uebergabe(luft: false)], vform: 0.0),
        Art(id: "sperlingskauz", name: "Sperlingskauz", latein: "Glaucidium passerinum", status: "Kleinste Eule Europas, Eifel", masse: 0.064, spannweite: 0.36, flaeche: 0.019, vReise: 9.5, vStoss: 20, maxLast: 6.5, wende: 1.6, schub: 1.5, takt: 6.5, leise: 0.9, stossart: .sprint, stossName: "Sprint",
            jagd: "Tagaktiv: überfällt Kleinvögel aus der Deckung, fast wie ein Sperber.", beute: [.waldmaus, .feldmaus, .rotkehlchen, .sperling], beuteText: "Mäuse und Kleinvögel", brut: .hoehle, brutText: "Buntspechthöhle", balz: [.ruf(4), .sitzen, .uebergabe(luft: false)], vform: 0.0, weite: 0.52),
        Art(id: "habichtskauz", name: "Habichtskauz", latein: "Strix uralensis", status: "Wiederangesiedelt in Bayern", masse: 0.82, spannweite: 1.20, flaeche: 0.21, vReise: 9.8, vStoss: 21, maxLast: 4.6, wende: 1.05, takt: 2.4, nachtaktiv: true, leise: 0.66, stossart: .kippen, stossName: "Abtauchen",
            jagd: "Ansitzjäger an Waldlichtungen.", beute: [.waldmaus, .feldmaus, .ratte, .kroete, .hoernchen], beuteText: "Wühlmäuse, Ratten", brut: .hoehle, brutText: "Große Baumhöhle", balz: [.ruf(4), .sitzen, .uebergabe(luft: false)], vform: 0.0)
    ]
    /// Falken und Habichtartige holen fliegende Voegel auch ohne Stoss ein (Verfolgungstempo nach Messungen an jagenden Falken, 60 bis 110 km/h)
    static let jagdtempo: [String: Float] = ["wanderfalke": 29, "baumfalke": 26, "merlin": 22, "turmfalke": 15.5, "habicht": 22, "sperber": 18, "sperlingskauz": 14.5]
    /// Koerpermitte ueber dem Sitzplatz, am Modell gemessen
    static let stehhoehe: [String: Float] = ["maeusebussard": 0.210, "wespenbussard": 0.174, "rotmilan": 0.183, "schwarzmilan": 0.174, "habicht": 0.219, "sperber": 0.136, "wanderfalke": 0.179, "baumfalke": 0.117, "turmfalke": 0.119, "merlin": 0.112, "rohrweihe": 0.217, "kornweihe": 0.179, "wiesenweihe": 0.155, "fischadler": 0.204, "uhu": 0.237, "waldkauz": 0.138, "waldohreule": 0.121, "schleiereule": 0.155, "steinkauz": 0.099, "sumpfohreule": 0.130, "raufusskauz": 0.076, "sperlingskauz": 0.059, "habichtskauz": 0.174]
    static func mit(_ id: String) -> Art { alle.first { $0.id == id } ?? alle[0] }
    static let bussard = mit("maeusebussard"), uhu = mit("uhu"), waldkauz = mit("waldkauz")
}
