# Greifvogel

Greifvogel-Simulation im echten Revier Brenig/Bornheim (11 × 8 km). Native iOS-App, SwiftUI und eine eigene Grafik-Engine in Metal, ab iOS 17.

- `Sources/Kern`: Flugphysik, Thermik, Beute, Spielregeln (plattformunabhängig, Tests in `Tests/`)
- `Sources/App`: Darstellung (`Metall.swift`, `Programme.metal`, `Landschaft.swift`), Bedienung, Ton
- `Resources`: gebackene Revier- und Modelldaten

IPA bauen: Actions → „Unsignierte IPA bauen“ → Run workflow.

## Quellen
- Spielbare Greife und Eulen: 23 Arten, Feder für Feder für dieses Spiel selbst gebaut und gemalt
- Maus, Gräser, Kräuter, Boden- und Dachflächen, Rinde, Himmel: Poly Haven, CC0
- Bäume und Zweige (Buche, Eiche, Fichte, Kiefer, Obst, Weißdorn), Fenster und Türen: für dieses Spiel selbst modelliert
- Karte: © OpenStreetMap-Mitwirkende, ODbL
- Luftbild: digitale Orthophotos Geobasis NRW, Datenlizenz Deutschland – Zero 2.0, Kacheln über VersaTiles
- Höhen: digitales Geländemodell DGM1 Geobasis NRW, Kacheln über Mapterhorn
- Bäume: 443.000 Standorte aus dem Luftbild erkannt, Farbe aus dem Luftbild, Höhe und Bestand geprüft mit Kronenhöhen von Meta und World Resources Institute (High Resolution Canopy Height Maps), CC BY 4.0
- Zäune: 557 Linien, Tore, Hochsitze und Laternen aus OpenStreetMap; die Koppelzäune entlang der Wiesengrenzen sind plausibel ergänzt, nicht vermessen
- Gebäude ohne Angaben im Freiland gelten als Hütten, Scheunen und Hallen

### Tonaufnahmen
Rufe und Gesänge sind echte Aufnahmen aus dem Tierstimmenarchiv des Museums für Naturkunde Berlin und von xeno-canto (über Wikimedia Commons), geschnitten und entrauscht. Für Merlin, Korn- und Wiesenweihe gab es keine nutzbare freie Aufnahme; ihre Rufe sind aus einzelnen echten Lauten naher Verwandter zusammengesetzt und in Tonhöhe und Tempo angepasst. Urheber und Lizenzen je Art stehen in [`Resources/rufe_quellen.txt`](Resources/rufe_quellen.txt) und im Spiel unter Einstellungen. Ein Teil steht unter CC BY-NC-SA und darf deshalb nicht kommerziell genutzt werden.

### Tiermodelle
Alle Modelle wurden vereinfacht, auf echte Größe gebracht und mit eigenen Bewegungen versehen.

| Tier | Modell | Urheber | Lizenz |
| --- | --- | --- | --- |
| Reh und Rehbock (Körperform, Fell und Gehörn neu) | [Deer](https://sketchfab.com/3d-models/5d6c6d1918b64f75b76f321e8bc7a0ee) | Huargenn | CC BY 4.0 |
| Wildkaninchen | [Bunny](https://sketchfab.com/3d-models/4cc18d8e0552459b8897948b81cb20ad) | yellokab | CC BY 4.0 |
| Feldhase (Körperform, Fell neu gemalt) | [Rabbit](https://sketchfab.com/3d-models/ce07bc73ca66435680e227767725f3f8) | victory_mirosya | CC BY 4.0 |
| Schaf | [Sheep](https://sketchfab.com/3d-models/67abff7459f34afca11e3effab62c761) | hendrikReyneke | CC BY 4.0 |
| Rotfuchs | [Fox](https://sketchfab.com/3d-models/4e37c303f8a241aaa2511bd9f3019273) | alexanders823 | CC BY 4.0 |
| Iltis | [Ferret](https://sketchfab.com/3d-models/a5c717c20b08461aa1d9ce462f3e019e) | sdpm | CC BY 4.0 |
| Pferd | [Horse Walk](https://sketchfab.com/3d-models/93b53ddcec414592842753d1819f3133) | creatureanimator | CC BY 4.0 |
| Kuh | [Cow](https://sketchfab.com/3d-models/99d333e3b4e4470a8d7d38436489c001) | JosueBoisvert | CC BY 4.0 |
| Rabenkrähe, Flugbewegung der kleineren Vögel | [Crow](https://sketchfab.com/3d-models/d5a9b0df4da3493688b63ce42c8a83e2) | alexanders823 | CC BY 4.0 |
| Star | [Starling](https://sketchfab.com/3d-models/2aefae6ec2e84abe83d4710c47515c85) | WirtualneMuzeaMalopolski | CC0 |
| Ringeltaube (Gefieder neu gemalt) | [pigeon  - 3dModel - Free](https://sketchfab.com/3d-models/e3ee02557a7d43a59ac030f5292aa2d3) | velvel | CC BY 4.0 |
| Fasan | [Ring Necked Pheasant](https://sketchfab.com/3d-models/f6d8887011314469b55f03a5807705db) | warrenblyth | CC BY 4.0 |
| Erdkröte | [アズマヒキガエル ♂ Japanese Eastern Toad, B. j. formosus](https://sketchfab.com/3d-models/163db7c45289408c856987720a64cfbb) | ffishAsia-and-floraZia | CC BY 4.0 |
| Rotkehlchen | [High-Per Realistic Europen Robin](https://sketchfab.com/3d-models/49bf02ce59e04bfa858b56502b8a05a1) | sdpm | CC BY 4.0 |
| Stockente | [Duck](https://sketchfab.com/3d-models/278d7637c0da43058ae6bc06b0b99bf2) | chaitanyak | CC BY 4.0 |
| Fisch | [Smallmouth Red Horse Fish](https://sketchfab.com/3d-models/09b4c42be7f148c7996bc68347f719c3) | rkaundinya | CC BY 4.0 |
| Wanderratte | [Mouse](https://sketchfab.com/3d-models/2943470a34b049a78e05898a920c1dd2) | Protec-KOGA | CC BY 4.0 |
| Igel, Eichhörnchen, Rauchschwalbe, Libelle, Regenwurm, Wespennest | für dieses Spiel selbst modelliert | | |
| Graureiher (umgefärbt) | [Blue Heron](https://sketchfab.com/3d-models/08041e944dae4359a5875968c3b7ece6) | jrshah | CC BY 4.0 |

### Fahrzeuge und Leute
Auf echte Größe gebracht, umgefärbt, Räder drehbar gemacht. Wege, Straßenarten und Tempo aus OpenStreetMap; wie viel los ist, ist geschätzt. Der Grubber ist selbst modelliert.

| Was | Modell | Urheber | Lizenz |
| --- | --- | --- | --- |
| Autos (Kompaktwagen) | [Modern Hatchback - Low Poly model](https://sketchfab.com/3d-models/055ff8a21b8d4d279debca089e2fafcd) | DanielZhabotinsky | CC BY 4.0 |
| Autos (Geländewagen) | [Generic SUV - Low poly model](https://sketchfab.com/3d-models/2866efdfa943484391ef8313768e074d) | DanielZhabotinsky | CC BY 4.0 |
| Trecker, älteres Modell | [Low-poly tractor](https://sketchfab.com/3d-models/d5e9b5a1bc1046ce821ac13c942c14c1) | Juff22 | CC BY 4.0 |
| Trecker, rot | [Tractor Zetor](https://sketchfab.com/3d-models/16d799890d6c499a8762677449b9e179) | Klooney | CC BY 4.0 |
| Spaziergänger (Mann und Frau) | [Man Woman Walk](https://sketchfab.com/3d-models/bbaa566445074509a32ef5059a9d0bc2) | iko.gazette | CC BY 4.0 |
| Spaziergängerin | [Free 018 Kana Walk](https://sketchfab.com/3d-models/f465652729944a66aed790cd88fa0b0f) | endonoriko | CC BY 4.0 |
| Spaziergängerin | [Mia Walking](https://sketchfab.com/3d-models/2b6ec396e7fe4eaeb784e0e566d72cc0) | instideal2019 | CC BY 4.0 |
| Anhänger | [Trailer LP](https://sketchfab.com/3d-models/a6e7b6557d7a4ebb9004cf5851427a15) | prochazkajoe | CC BY 4.0 |
