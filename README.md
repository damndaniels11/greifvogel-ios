# Greifvogel

Greifvogel-Simulation im echten Revier Brenig/Bornheim (11 × 8 km). Native iOS-App, SwiftUI + SceneKit, ab iOS 17.

- `Sources/Kern`: Flugphysik, Thermik, Beute, Spielregeln (plattformunabhängig, Tests in `Tests/`)
- `Sources/App`: Darstellung, Bedienung, Ton
- `Resources`: gebackene Revier- und Modelldaten

IPA bauen: Actions → „Unsignierte IPA bauen“ → Run workflow.

## Quellen
- Vogel: „Rough-legged buzzard“, Wirtualne Muzea Małopolski, CC0
- Maus, Gräser, Kräuter, Boden- und Dachflächen, Rinde, Himmel: Poly Haven, CC0
- Bäume und Zweige (Buche, Eiche, Fichte, Kiefer, Obst, Weißdorn), Fenster und Türen: für dieses Spiel selbst modelliert
- Karte: © OpenStreetMap-Mitwirkende, ODbL
- Luftbild: enthält veränderte Copernicus-Sentinel-Daten 2026
- Höhen: Terrain Tiles (AWS Open Data)
- Zäune: 557 Linien, Tore, Hochsitze und Laternen aus OpenStreetMap; die Koppelzäune entlang der Wiesengrenzen sind plausibel ergänzt, nicht vermessen
- Gebäude ohne Angaben im Freiland gelten als Hütten, Scheunen und Hallen

### Tiermodelle
Alle Modelle wurden vereinfacht, auf echte Größe gebracht und mit eigenen Bewegungen versehen.

| Tier | Modell | Urheber | Lizenz |
| --- | --- | --- | --- |
| Uhu (Körper; Farbe und Flughaltung überarbeitet), Waldkauz und Schleiereule in der Ferne | [Owl](https://sketchfab.com/3d-models/6cc34c515da041939e7348384ebba086) | hendrikReyneke | CC BY 4.0 |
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
| Graureiher (umgefärbt) | [Blue Heron](https://sketchfab.com/3d-models/08041e944dae4359a5875968c3b7ece6) | jrshah | CC BY 4.0 |
| Mäusebussard, Rotmilan, Turmfalke, Wanderfalke in der Luft | aus dem Scan „Rough-legged buzzard“ abgeleitet | Wirtualne Muzea Małopolski | CC0 |
