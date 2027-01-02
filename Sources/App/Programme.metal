#include <metal_stdlib>
using namespace metal;

// Gemeinsame Groessen eines Bildes. Aufbau wie `Rahmen` in Metall.swift
struct Rahmen {
    float4x4 sicht;                     // Lage zur Kamera -> Bild (Tiefe umgekehrt, unendlich fern = 0)
    float4x4 schatten[3];               // Lage zur Kamera -> Schattenkarte
    float4 kamera;                      // Ort, Zeit
    float4 rechts, hoch, vor;           // Blickachsen; rechts.w, hoch.w: halbe Bildweite als Tangens, vor.w: Bildhoehe in Punkten
    float4 licht, lichtFarbe;           // Richtung zum Licht, Nachtwert; Farbe, Belichtung
    float4 umOben, umUnten;             // Himmelslicht, Saettigung; Licht vom Boden, spaete Stunde
    float4 nebel;                       // Farbe, Dichte
    float4 zenit, rand, glut, wolke, wolkenSchatten;
    float4 sonne, mond;                 // Richtung, Tagwert; Richtung, Wolkendrift
    float4 stufen;                      // Reichweite der drei Schattenkarten, Schattentiefe
    float4 vogel;                       // Ort des Vogels zur Kamera, Fluegelwind
    float4 baum;                        // Reichweite der voll gezeichneten Baeume, Blende, Windstaerke, Gras
};

constexpr sampler kachel(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
constexpr sampler karte(filter::linear, mip_filter::linear, address::mirrored_repeat, max_anisotropy(6));
constexpr sampler klemm(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(6));
constexpr sampler schattenProbe(filter::linear, address::clamp_to_edge, compare_func::less_equal);

static float wuerfel(float2 p) { p = fract(p * float2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
static float rausch(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(wuerfel(i), wuerfel(i + float2(1.0, 0.0)), f.x), mix(wuerfel(i + float2(0.0, 1.0)), wuerfel(i + float2(1.0, 1.0)), f.x), f.y); }
/// Weicher Uebergang, auch mit vertauschten Grenzen
static float weich(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
/// Geordnetes Raster fuer weiche Uebergaenge ohne Aufploppen
static float raster(float2 q) { return fract(52.9829189 * fract(dot(q, float2(0.06711056, 0.00583715)))); }
static float hell(float3 c) { return dot(c, float3(0.30, 0.59, 0.11)); }

/// Schatten der Sonne: drei Karten, weicher Rand
static float schattenwert(constant Rahmen& r, depth2d_array<float> t, float3 rel, float3 n, float2 bild) {
    float d = length(rel); if (d > r.stufen.z) { return 1.0; }
    // Feinste Karte, in der der Punkt liegt: die erste umgibt nur den Vogel, sonst gilt die naechste
    float4 q = float4(0.0); float2 uv = float2(0.0); uint k = d < r.stufen.x ? 0 : d < r.stufen.y ? 1 : 2;
    for (; k < 3; k++) {
        float weit = k == 0 ? 0.012 : k == 1 ? 0.045 : 0.16; q = r.schatten[k] * float4(rel + n * weit + r.licht.xyz * weit * 0.6, 1.0); uv = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5);
        if (uv.x > 0.002 && uv.y > 0.002 && uv.x < 0.998 && uv.y < 0.998 && q.z < 1.0) { break; }
    }
    if (k > 2) { return 1.0; }
    float w = raster(bild) * 6.283, s = 1.35 / 2048.0; float2 a = float2(cos(w), sin(w)) * s, b = float2(-a.y, a.x); float e = 0.0;
    e += t.sample_compare(schattenProbe, uv + a, k, q.z); e += t.sample_compare(schattenProbe, uv - a, k, q.z); e += t.sample_compare(schattenProbe, uv + b, k, q.z); e += t.sample_compare(schattenProbe, uv - b, k, q.z);
    return mix(e * 0.25, 1.0, weich(r.stufen.z * 0.82, r.stufen.z, d));
}
/// Dasselbe an einer Ecke statt an jedem Bildpunkt: fuer Laub und Gras, von denen viele Schichten hintereinander liegen
static float schattenecke(constant Rahmen& r, depth2d_array<float> t, float3 rel, float3 n) {
    float d = length(rel); if (d > r.stufen.z) { return 1.0; } float4 q = float4(0.0); float2 uv = float2(0.0); uint k = d < r.stufen.x ? 0 : d < r.stufen.y ? 1 : 2;
    for (; k < 3; k++) { float weit = k == 0 ? 0.05 : k == 1 ? 0.12 : 0.30; q = r.schatten[k] * float4(rel + n * weit + r.licht.xyz * weit, 1.0); uv = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5); if (uv.x > 0.002 && uv.y > 0.002 && uv.x < 0.998 && uv.y < 0.998 && q.z < 1.0) { break; } }
    if (k > 2) { return 1.0; } return mix(t.sample_compare(schattenProbe, uv, k, q.z, level(0.0)), 1.0, weich(r.stufen.z * 0.82, r.stufen.z, d));
}
static float3 umlicht(constant Rahmen& r, float3 n) { return mix(r.umUnten.rgb, r.umOben.rgb, n.y * 0.5 + 0.5); }
/// Luftperspektive: in Bodennaehe dichter, zur Sonne hin waermer
static float3 dunst(constant Rahmen& r, float3 c, float3 rel) {
    float d = length(rel); float3 v = rel / max(d, 0.001); float hoch = clamp((r.kamera.y + rel.y * 0.5 - 60.0) / 260.0, 0.0, 1.0);
    float f = 1.0 - exp(-pow(d * r.nebel.w, 1.25) * mix(1.15, 0.75, hoch)); float zur = pow(max(dot(v, r.sonne.xyz), 0.0), 6.0);
    return mix(c, r.nebel.rgb + r.glut.rgb * zur * 0.35, f * 0.94);
}
/// Luftperspektive als Zusatz (xyz) und Restanteil (w), damit sie je Ecke gerechnet werden kann
static float4 dunstwert(constant Rahmen& r, float3 rel) {
    float d = length(rel); float3 v = rel / max(d, 0.001); float hoch = clamp((r.kamera.y + rel.y * 0.5 - 60.0) / 260.0, 0.0, 1.0); float f = (1.0 - exp(-pow(d * r.nebel.w, 1.25) * mix(1.15, 0.75, hoch))) * 0.94;
    return float4((r.nebel.rgb + r.glut.rgb * pow(max(dot(v, r.sonne.xyz), 0.0), 6.0) * 0.35) * f, 1.0 - f);
}
/// Filmkurve, Saettigung, feines Korn gegen Streifen im Himmel
static float4 ausgabe(constant Rahmen& r, float3 c, float a, float2 bild) {
    c = max(c * r.lichtFarbe.w, 0.0); c = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14); c = mix(c, c * c * (3.0 - 2.0 * c), 0.28); float g = hell(c); c = clamp(g + (c - g) * r.umOben.w, 0.0, 1.0);
    return float4(c + (raster(bild) - 0.5) / 255.0, a);
}
/// Kante einer ausgeschnittenen Textur: gleich scharf in jeder Entfernung
static float kante(float a, float schwelle) { return clamp((a - schwelle) / max(fwidth(a), 0.0001) + 0.5, 0.0, 1.0); }
/// Kippt die Normale nach einem Hoehenwert, damit Fugen, Pfannen und Federn Relief bekommen
static float3 relief(float3 rel, float3 n, float h, float stark) {
    float3 dx = dfdx(rel), dy = dfdy(rel), a = cross(dy, n), b = cross(n, dx); float det = dot(dx, a); float3 g = (a * dfdx(h) + b * dfdy(h)) * sign(det);
    return normalize(abs(det) * n - g * stark);
}

// MARK: Gelaende
struct Kachel { float2 ort; float schritt, nah, fern, a, b, c; };
struct BodenAus { float4 pos [[position]]; float3 rel; float2 ort; };
static int spiegeln(int i, int n) { int p = 2 * (n - 1); i = i % p; if (i < 0) { i += p; } return i < n ? i : p - i; }
static float hoeheBei(texture2d<ushort> t, int2 q) { return float(t.read(uint2(spiegeln(q.x, 2751), spiegeln(q.y, 2001))).r) / 256.0; }
/// Hoehe auf genau den Dreiecken, auf denen auch der Spielkern rechnet
static float hoehe(texture2d<ushort> t, float2 p) {
    float2 f = p / 4.0, i = floor(f); float2 u = f - i; int2 q = int2(i); float a = hoeheBei(t, q); if (u.x + u.y < 0.0001) { return a; } float c = hoeheBei(t, q + int2(1, 1));
    if (u.x > u.y) { float b = hoeheBei(t, q + int2(1, 0)); return a + u.x * (b - a) + u.y * (c - b); }
    float b = hoeheBei(t, q + int2(0, 1)); return a + u.y * (b - a) + u.x * (c - b);
}
vertex BodenAus vs_boden(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device Kachel* kacheln [[buffer(1)]], texture2d<ushort> th [[texture(0)]]) {
    Kachel k = kacheln[iid]; float2 g = float2(float(vid % 33), float(vid / 33)), p = k.ort + g * k.schritt; float h0 = hoehe(th, p);
    // Zwischen den Stufen gleiten die Ecken ineinander, nichts springt um
    float d = length(float3(p.x, h0, -p.y) - r.kamera.xyz), m = clamp((d - k.nah) / (k.fern - k.nah), 0.0, 1.0); float2 u = fract(g * 0.5) * 2.0; p -= u * k.schritt * m;
    BodenAus a; a.ort = p; a.rel = float3(p.x, hoehe(th, p), -p.y) - r.kamera.xyz; a.pos = r.sicht * float4(a.rel, 1.0); return a;
}
/// Farbe des Luftbilds, auf das Spiel abgestimmt. Gras und Boden benutzen dieselbe Formel
static float3 luftton(float3 c) { c *= float3(1.05, 1.03, 0.88); return c * 1.14 / (1.0 + 0.85 * dot(c, float3(0.3, 0.6, 0.1))); }
fragment float4 fs_boden(BodenAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> tLuft [[texture(0)]], texture2d<float> tNah [[texture(1)]], texture2d<float> tLand [[texture(2)]], texture2d<float> tBahn [[texture(3)]],
                         texture2d<float> tWiese [[texture(4)]], texture2d<float> tAcker [[texture(5)]], texture2d<float> tWald [[texture(6)]], texture2d<float> tWeg [[texture(7)]], texture2d<float> tNormal [[texture(8)]], depth2d_array<float> tSchatten [[texture(9)]]) {
    float dist = length(e.rel); float2 p = e.ort, uv = float2(p.x / 11000.0, 1.0 - p.y / 8000.0), un = float2((p.x - 4400.0) / 2800.0, (5000.0 - p.y) / 2400.0);
    float3 luft = tLuft.sample(karte, uv).rgb; float rn = min(min(un.x, 1.0 - un.x), min(un.y, 1.0 - un.y));
    if (rn > 0.0) { luft = mix(luft, tNah.sample(klemm, un).rgb, weich(0.0, 0.03, rn)); }
    luft = luftton(luft); float4 m = tLand.sample(karte, uv); float2 nr = tNormal.sample(karte, float2((p.x + 2.0) / 11004.0, (p.y + 2.0) / 8004.0)).rg * 2.0 - 1.0; float3 n = normalize(float3(nr.x, sqrt(max(0.02, 1.0 - dot(nr, nr))), -nr.y));
    float3 farbe = luft; float nass = weich(0.35, 0.65, m.a), rest = clamp(1.0 - m.r - m.g - m.b, 0.0, 1.0);
    if (dist < 700.0 && nass < 0.99) {
        // Nahe Oberflaeche: an Steilhaengen laeuft das Muster senkrecht, sonst waere es verzogen
        float steil = weich(0.80, 0.60, n.y); float2 w = float2(p.x, -p.y), s = float2(w.x + w.y * 0.6, e.rel.y + r.kamera.y), q = float2(w.x * 0.82 + w.y * 0.57, w.y * 0.82 - w.x * 0.57); if (steil > 0.5) { w = s; q = s * 1.1; }
        float nah = 1.0 - weich(25.0, 190.0, dist), mittel = 1.0 - weich(150.0, 700.0, dist); float3 b = float3(0.0), a = float3(0.0), wegA = float3(0.5);
        if (m.r > 0.02) { b += tWiese.sample(kachel, q / 13.0).rgb * m.r; } if (m.g > 0.02) { b += tAcker.sample(kachel, q / 15.0).rgb * m.g; } if (m.b > 0.02) { b += tWald.sample(kachel, q / 11.0).rgb * m.b; } if (rest > 0.02) { b += tWeg.sample(kachel, q / 17.0).rgb * rest; }
        farbe *= mix(float3(1.0), b * 2.0, mittel * 0.38);
        if (nah > 0.0) {
            if (m.r > 0.02) { a += tWiese.sample(kachel, w / 2.3).rgb * m.r; } if (m.g > 0.02) { a += tAcker.sample(kachel, w / 2.9).rgb * m.g; } if (m.b > 0.02) { a += tWald.sample(kachel, w / 2.1).rgb * m.b; }
            wegA = tWeg.sample(kachel, w / 2.5).rgb; a += wegA * rest; farbe *= mix(float3(1.0), a * 2.0, nah * 0.78); if (dist < 45.0 && steil < 0.5) {
                // Relief aus der Textur selbst, nicht aus Bildpunkt-Ableitungen: das bleibt auch flach gesehen ruhig
                float2 vx = float2(0.02, 0.0), vz = float2(0.0, 0.02); float h0 = hell(a), hx = h0, hz = h0;
                if (m.r > 0.5) { hx = hell(tWiese.sample(kachel, (w + vx) / 2.3).rgb); hz = hell(tWiese.sample(kachel, (w + vz) / 2.3).rgb); } else if (m.g > 0.5) { hx = hell(tAcker.sample(kachel, (w + vx) / 2.9).rgb); hz = hell(tAcker.sample(kachel, (w + vz) / 2.9).rgb); } else if (m.b > 0.5) { hx = hell(tWald.sample(kachel, (w + vx) / 2.1).rgb); hz = hell(tWald.sample(kachel, (w + vz) / 2.1).rgb); }
                n = normalize(n - float3(hx - h0, 0.0, hz - h0) * 0.55 * (1.0 - dist / 45.0));
            }
        }
        // Sand- und Kiesschichten an den Waenden der Grube
        if (steil > 0.01) { float y = e.rel.y + r.kamera.y + 1.3 * rausch(p * 0.05); float3 sand = mix(float3(0.52, 0.40, 0.23), float3(0.66, 0.56, 0.38), rausch(float2(y * 1.7, p.x * 0.02))) * (0.82 + 0.3 * rausch(float2(y * 9.0, (p.x + p.y) * 0.35))); farbe = mix(farbe, sand * mix(float3(1.0), a * 2.0, nah * 0.5), steil * (1.0 - m.b) * mittel * 0.75); }
        farbe *= 1.0 + mittel * 0.20 * (rausch(p / 23.0) - 0.5);
    }
    if (dist < 1100.0) {
        // Wege mit sauberem Rand: Asphalt mit Strich, Schotter und Erde
        float2 bahn = tBahn.sample(klemm, uv).rg; float rand = bahn.r * 16.0 - 6.0, breit = 0.10 + dist * 0.0035, strasse = weich(-breit, breit, rand) * (1.0 - weich(350.0, 1100.0, dist)) * step(rand, 9.9);
        if (strasse > 0.005) {
            float nah = 1.0 - weich(25.0, 190.0, dist), teer = weich(0.45, 0.55, bahn.g), lg = dot(luft, float3(0.3, 0.5, 0.2)), fein = 1.0 - weich(8.0, 32.0, dist), korn = 0.88 + 0.24 * rausch(p * 9.0) * nah + 0.12 * (1.0 - nah); if (fein > 0.01) { korn *= 1.0 + fein * (0.42 * (rausch(p * 47.0) - 0.5) + 0.34 * (rausch(p * 118.0 + 5.0) - 0.5)); }
            float3 asphalt = mix(float3(lg) * 1.1, float3(0.155, 0.155, 0.160), 0.60) * korn * (0.92 + 0.16 * rausch(p * 0.45)); float riss = weich(0.011, 0.002, abs(rausch(p * 1.1 + 0.25 * rausch(p * 7.0)) - 0.5)) * nah * weich(0.50, 0.62, rausch(p * 0.16 + 3.0)); asphalt *= 1.0 - 0.45 * riss;
            float strich = weich(0.10, 0.16, rand) * (1.0 - weich(0.26, 0.32, rand)) * step(0.88, bahn.g) * (1.0 - weich(60.0, 220.0, dist)); asphalt = mix(asphalt, float3(0.62), strich * 0.75);
            float3 schotter = mix(luft, float3(0.30, 0.245, 0.175), 0.45) * mix(float3(1.0), tWeg.sample(kachel, p / 2.5).rgb * 2.0, nah); farbe = mix(farbe, mix(schotter, asphalt, teer), strasse * 0.90); n = normalize(mix(n, float3(0.0, 1.0, 0.0), strasse * 0.4));
        }
    }
    float sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy); float3 c = farbe * (r.lichtFarbe.rgb * max(dot(n, r.licht.xyz), 0.0) * sch + umlicht(r, n));
    if (nass > 0.01) {
        // Wasser: Wellen kippen die Flaeche, flach gesehen spiegelt sich der Himmel
        float3 auge = -e.rel / dist; float zt = r.kamera.w, ruhig = 1.0 / (1.0 + dist * 0.020); float2 w1 = float2(p.x * 0.62 + p.y * 0.33, p.y * 1.25 - p.x * 0.45) + float2(zt * 0.55, zt * 0.32), w2 = p * 2.3 - float2(zt * 0.40, zt * 0.75); float boe = 0.35 + 1.1 * weich(0.30, 0.75, rausch(p * 0.021 + zt * 0.02));
        float3 wn = normalize(float3((rausch(w1) - 0.5) * 0.24 * ruhig * boe + (rausch(w2) - 0.5) * 0.14 * ruhig * boe, 1.0, (rausch(w1 + 37.0) - 0.5) * 0.24 * ruhig * boe + (rausch(w2 + 19.0) - 0.5) * 0.14 * ruhig * boe));
        float fres = 0.03 + 0.97 * pow(1.0 - max(dot(wn, auge), 0.0), 5.0); float3 s = reflect(-auge, wn); s.y = abs(s.y); float3 himmel = mix(r.rand.rgb, r.zenit.rgb, pow(s.y, 0.5)) + float3(1.0, 0.86, 0.66) * pow(max(dot(s, r.sonne.xyz), 0.0), 420.0) * 5.0 * step(0.0, r.sonne.y);
        float3 w = mix(luft, float3(0.10, 0.115, 0.085), 0.45) * 0.60 * (r.lichtFarbe.rgb * max(r.licht.y, 0.0) * mix(0.5, 1.0, sch) + umlicht(r, float3(0.0, 1.0, 0.0))) * (1.0 - fres) + himmel * fres; c = mix(c, w, nass);
    }
    return ausgabe(r, dunst(r, c, e.rel), 1.0, e.pos.xy);
}

// MARK: Haeuser, Scheunen, Tuerme
struct HausEcke { packed_float3 p; char4 n; packed_float2 uv; uchar4 f; };
struct HausAus { float4 pos [[position]]; float3 rel; float3 n; float2 uv; float3 f; float art; };
/// Spiegelung fuer das Land jenseits des Kartenrands: x' = a x + b, z' = c z + d
vertex HausAus vs_haus(uint vid [[vertex_id]], constant Rahmen& r [[buffer(0)]], const device HausEcke* e [[buffer(1)]], constant float4& sp [[buffer(2)]]) {
    HausEcke v = e[vid]; float3 p = float3(v.p); p.x = p.x * sp.x + sp.y; p.z = p.z * sp.z + sp.w; HausAus a; a.rel = p - r.kamera.xyz; a.pos = r.sicht * float4(a.rel, 1.0); a.n = float3(float(v.n.x) * sp.x, float(v.n.y), float(v.n.z) * sp.z) / 127.0; a.uv = float2(v.uv); float3 f = float3(float(v.f.x), float(v.f.y), float(v.f.z)) / 255.0; a.f = f * f; a.art = float(v.n.w); return a;
}
struct SchattenAus { float4 pos [[position]]; float2 uv; float a; };
vertex SchattenAus vs_haus_s(uint vid [[vertex_id]], constant Rahmen& r [[buffer(0)]], const device HausEcke* e [[buffer(1)]], constant float4x4& m [[buffer(3)]]) { SchattenAus a; a.pos = m * float4(float3(e[vid].p) - r.kamera.xyz, 1.0); a.uv = float2(0.0); a.a = 1.0; return a; }

fragment float4 fs_haus(HausAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d_array<float> tWand [[texture(0)]], texture2d<float> tFenster [[texture(1)]], depth2d_array<float> tSchatten [[texture(2)]]) {
    // Arten: 0 Putz oder Klinker mit Fenstern, 1 Dachpfannen, 2 Flachdach, 3 Putz, 4 Solar, 5 Holz, 6 Blech, 7 Glas, 8 Stroh am Boden, 9 Strohballen, 10 Loch, 11 Bruchstein, 12 Metall, 13 Kastenholz, 14 Schiefer
    float dist = length(e.rel), nah = 1.0 - weich(30.0, 110.0, dist); float3 wp = e.rel + r.kamera.xyz, n = normalize(e.n), c = e.f, leucht = float3(0.0); int art = int(e.art + 0.5);
    // Von innen gesehen (offene Scheune): Normale wenden, wenig Himmelslicht
    bool drin = dot(n, e.rel) > 0.0; float ao = 1.0; if (drin) { n = -n; ao = art == 7 ? 1.0 : 0.20; }
    float lage = wp.x * e.n.z - wp.z * e.n.x, glanz = 0.0, h = 0.0, rt = 0.0; float2 uv = e.uv;
    if (art == 0 || art == 3) {
        bool stein = c.r > 1.45 * max(c.g, 0.01); float3 t; if (stein) { t = tWand.sample(kachel, float2(lage, -wp.y) / 1.3, 1).rgb; h = hell(t); rt = 0.018; } else { t = tWand.sample(kachel, float2(lage, wp.y) / 3.0, 0).rgb; h = hell(t); rt = 0.010; }
        c *= t * 2.0; c *= 0.88 + 0.20 * rausch(float2(lage * 0.35, wp.y * 0.5)); float fuss = uv.y; c *= 1.0 - 0.22 * weich(0.55, 0.9, rausch(float2(lage * 2.2, wp.y * 0.18))) * (stein ? 0.4 : 1.0);           // Regenfahnen
        if (art == 0) {
            if (fuss < 0.16) { c = mix(c * 0.62, float3(0.16, 0.155, 0.15), 0.35); }
            float2 zelle = floor(uv), f = fract(uv); float z = wuerfel(zelle + floor(e.n.xz * 7.0) * 3.0 + 11.0);
            float feld = uv.x < 0.0 ? 9.0 : zelle.y < 0.5 ? (z < 0.16 ? 6.0 : z < 0.34 ? 7.0 : z < 0.56 ? 0.0 : z < 0.70 ? 3.0 : z < 0.82 ? 1.0 : z < 0.90 ? 5.0 : 9.0) : (z < 0.30 ? 0.0 : z < 0.48 ? 1.0 : z < 0.58 ? 2.0 : z < 0.70 ? 3.0 : z < 0.80 ? 4.0 : z < 0.87 ? 5.0 : 9.0);
            if (feld < 8.5) {
                // Fenster liegen tief in der Wand: seitlicher Blick verschiebt die Scheibe hinter die Leibung
                float3 v = e.rel / dist, tq = normalize(float3(e.n.z, 0.0, -e.n.x)); float2 tief = float2(dot(v, tq) * 0.33, v.y * 0.36) * 0.16 / max(0.25, abs(dot(v, e.n))) * nah, g = float2(1.0 / 8.0, 1.0), fx = clamp(f, 0.02, 0.98);
                float4 w0 = tFenster.sample(klemm, float2((feld + fx.x) / 8.0, 1.0 - fx.y), gradient2d(dfdx(uv) * g, dfdy(uv) * g)), w = tFenster.sample(klemm, float2((feld + clamp(f.x + tief.x, 0.02, 0.98)) / 8.0, clamp(1.0 - f.y - tief.y, 0.01, 0.99)), gradient2d(dfdx(uv) * g, dfdy(uv) * g));
                float schreib = w0.a * (1.0 - w.a); c = mix(c, c * 0.42, schreib); c = mix(c, w.rgb, w0.a * w.a); rt *= 1.0 - w0.a;
                float lw = dot(w.rgb, float3(0.33)), glas = weich(0.35, 0.10, lw) * w0.a; glanz = glas * 0.9;
                // Nachts brennt hinter einem Teil der Fenster Licht
                float an = step(mix(0.58, 0.95, r.umUnten.w), wuerfel(zelle * 3.0 + floor(wp.xz / 9.0) + 5.0)), gl = weich(0.07, 0.15, lw) * (1.0 - weich(0.50, 0.66, lw)) * step(w.r * 0.97, w.b); leucht = mix(float3(1.0, 0.50, 0.18), float3(1.0, 0.72, 0.42), wuerfel(zelle + 41.0)) * (w.a * gl * an * r.licht.w * (0.25 + 1.1 * lw));
            }
        }
    } else if (art == 1) {
        float pr = uv.y / 0.33, ry = floor(pr), v = fract(pr), px = uv.x / 0.215 + 0.5 * fract(ry * 0.5) * 2.0 * step(0.5, wuerfel(float2(floor(e.f.r * 90.0), 2.0))), ix = floor(px), u = fract(px), weit = weich(170.0, 35.0, dist); float bogen = sin(u * 3.14159), welle = mix(bogen, sin(u * 6.28318) * 0.5 + 0.5, 0.35);
        float3 t = tWand.sample(kachel, uv / 1.3, 0).rgb; c *= mix(1.0, (0.74 + 0.46 * wuerfel(float2(ix, ry))) * (0.60 + 0.40 * weich(0.0, 0.16, v)) * (0.66 + 0.40 * welle), weit) * (0.55 + 0.90 * hell(t)); h = welle * 0.9 + v * 0.45; rt = 0.040 * weit;
        float moos = weich(0.56, 0.82, rausch(wp.xz * 0.35 + 3.0) * 0.6 + 0.4 * rausch(wp.xz * 2.1)); c *= 0.80 + 0.36 * rausch(wp.xz * 0.6 + wp.y); c = mix(c, c * float3(0.74, 0.86, 0.56), moos * 0.6); glanz = 0.10;
    }
    else if (art == 2) { c *= 0.78 + 0.34 * rausch(wp.xz * 0.9) + 0.10 * rausch(wp.xz * 11.0) * nah; }
    else if (art == 4) { float2 f = abs(fract(float2(uv.x / 1.05, uv.y / 1.7)) - 0.5), k = abs(fract(uv / 0.175) - 0.5); c = mix(float3(0.012, 0.018, 0.040), float3(0.05, 0.06, 0.09), step(0.46, max(k.x, k.y))); c = mix(c, float3(0.35), step(0.485, max(f.x, f.y))); glanz = 0.7; }
    else if (art == 5 || art == 13) {
        // Bretterwand: Bretter mit Fugen, Maserung, Astloechern und Regenspuren
        float br = art == 5 ? 0.155 : 0.30, b = uv.x / br, i = floor(b), f = fract(b), weit = weich(90.0, 25.0, dist), mas = rausch(float2(uv.x * 42.0, uv.y * 1.6 + i * 3.0)) * 0.6 + rausch(float2(uv.x * 110.0, uv.y * 3.0)) * 0.4;
        c *= 0.70 + 0.50 * wuerfel(float2(i, 3.0)) * weit + 0.30 * mas; float fuge = weich(0.0, 0.07, min(f, 1.0 - f)); c *= mix(0.85, fuge * 0.78 + 0.22, weit); h = fuge * 0.6 + mas * 0.35; rt = 0.018 * weit;
        float2 ast = float2(f - 0.3 - 0.4 * wuerfel(float2(i, 7.0)), fract(uv.y * 0.55 + wuerfel(float2(i, 9.0))) - 0.5) * float2(1.0, 4.5); c *= 1.0 - 0.5 * weich(0.16, 0.05, length(ast)) * weit; c = mix(c, c * float3(0.80, 0.90, 0.70), 0.5 * weich(0.9, 0.0, uv.y)); c *= 0.72 + 0.28 * weich(0.0, 0.9, uv.y);
    } else if (art == 6) { float s = sin(uv.x * 34.9), weit = weich(120.0, 30.0, dist); c *= mix(0.86, 0.74 + 0.26 * s, weit); c *= 0.72 + 0.5 * rausch(float2(uv.x * 0.8, uv.y * 0.35)); float rost = weich(0.66, 0.9, rausch(float2(uv.x * 3.0, uv.y * 0.6)) * 0.6 + rausch(wp.xz * 0.5 + 9.0) * 0.5); c = mix(c, float3(0.20, 0.085, 0.035), rost * 0.75); h = s * 0.5; rt = 0.03 * weit; glanz = 0.25 * (1.0 - rost); }
    else if (art == 7) { float2 k = abs(fract(float2(uv.x / 0.62, uv.y / 0.9)) - 0.5); c = mix(float3(0.30, 0.38, 0.38), float3(0.55), step(0.455, max(k.x, k.y))); c *= 0.8 + 0.4 * rausch(wp.xz * 0.7); glanz = 0.6; }
    else if (art == 8) { float s = rausch(wp.xz * float2(38.0, 9.0)) * 0.5 + rausch(wp.xz * float2(11.0, 47.0)) * 0.5; c *= 0.55 + 0.85 * s; h = s; rt = 0.02; ao = 0.28; }
    else if (art == 9) { float s = rausch(uv * float2(7.0, 60.0)) * 0.6 + rausch(uv * float2(23.0, 110.0)) * 0.4; c *= 0.50 + 0.95 * s; h = s; rt = 0.03; ao = 0.30; }
    else if (art == 10) { c = float3(0.006); ao = 0.1; }
    else if (art == 11) {
        // Bruchstein und Tuffquader mit Fugen
        float ry = floor(wp.y / 0.42), v = fract(wp.y / 0.42), qx = lage / 0.85 + 0.5 * fract(ry * 0.5) * 2.0 + 0.3 * wuerfel(float2(ry, 1.0)), u = fract(qx); if (abs(e.n.y) > 0.5) { qx = wp.x / 0.8; u = fract(qx); v = fract(wp.z / 0.8); ry = floor(wp.z / 0.8); }
        float weit = weich(260.0, 60.0, dist), fuge = weich(0.0, 0.05, min(min(u, 1.0 - u) * 2.0, min(v, 1.0 - v))); float3 t = tWand.sample(kachel, float2(lage, wp.y) / 1.7, 0).rgb; c *= t * 2.0; c *= mix(1.0, 0.74 + 0.50 * wuerfel(float2(floor(qx), ry)), weit); c *= mix(0.9, 0.55 + 0.45 * fuge, weit); c *= 0.78 + 0.36 * rausch(float2(lage * 0.25, wp.y * 0.12)); h = fuge * 0.7 + hell(t) * 0.5; rt = 0.035 * nah;
    } else if (art >= 15) {
        // Steilwand der Sandgrube: oben Humus und Flusskies der Hauptterrasse, darunter heller Quarzsand in Schichten; 16 ist die Grasnarbe auf der Kante
        float tief = e.f.z * 12.75, mark = e.f.y, weit = weich(160.0, 20.0, dist), q = abs(e.n.x) > abs(e.n.z) ? wp.z : wp.x; float2 wq = float2(q, wp.y);
        if (art == 16) {
            float fl = rausch(wp.xz * 0.9) * 0.6 + rausch(wp.xz * 3.7) * 0.4, kahl = weich(0.55, 0.92, mark * 0.95 + (fl - 0.5) * 0.9), halm = rausch(wp.xz * float2(31.0, 13.0)) * 0.5 + rausch(wp.xz * float2(9.0, 37.0)) * 0.5;
            float3 gras = mix(float3(0.060, 0.088, 0.020), float3(0.130, 0.145, 0.040), rausch(wp.xz * 0.45)) * (0.55 + 0.9 * halm), erde = mix(float3(0.30, 0.215, 0.125), float3(0.42, 0.33, 0.21), rausch(wp.xz * 2.3)) * (0.72 + 0.5 * rausch(wp.xz * 21.0)); c = mix(gras, erde, kahl); if (tief > 0.02) { float wu = rausch(float2(q * 14.0, wp.y * 2.5)); c = mix(float3(0.055, 0.040, 0.025), float3(0.15, 0.105, 0.06), wu); h = wu; rt = 0.03; } else { h = mix(halm, rausch(wp.xz * 21.0), kahl); rt = 0.02 * weit; }
        } else {
            float wolke = rausch(wp.xz * 0.16), y = wp.y + 0.55 * wolke + 0.10 * rausch(wq * 1.1), grenze = 2.2 + 1.1 * (wolke - 0.5) * 2.0, kies = weich(grenze + 0.18, grenze - 0.18, tief + 0.25 * (rausch(wq * 2.2) - 0.5)) * (1.0 - mark * 1.2);
            // Quarzsand: weiss bis ocker in Baendern, feine Linien, senkrechte Rinnsale
            float band = rausch(float2(y * 1.15, 3.0)), fein = rausch(float2(y * 11.0, q * 0.25)), rinn = rausch(float2(q * 2.9 + 0.7 * rausch(wq * 0.8), wp.y * 0.16)); float3 sand = mix(float3(0.80, 0.745, 0.62), float3(0.66, 0.47, 0.25), 0.85 * weich(0.60, 0.80, band) * (0.55 + 0.45 * rausch(wq * float2(0.35, 1.3)))); sand = mix(sand, float3(0.60, 0.53, 0.43), 0.5 * weich(0.70, 0.9, fein)); sand *= 0.62 + 0.16 * fein + 0.34 * rinn + 0.12 * rausch(wq * 5.0);
            // Kies: gerundete Gerölle in brauner Matrix
            float2 kz = wq * float2(11.0, 15.0) + float2(0.5 * floor(wp.y * 15.0), 0.0), ki = floor(kz), kf = fract(kz) - 0.5; float kw = wuerfel(ki + 3.0), stein = weich(0.46, 0.30, length(kf * float2(1.0, 1.25)) + 0.16 * kw) * step(0.28, kw); float3 kiesF = mix(float3(0.27, 0.185, 0.105), mix(float3(0.40, 0.33, 0.25), float3(0.60, 0.55, 0.48), wuerfel(ki + 17.0)), stein * weit) * (0.70 + 0.45 * rausch(wq * 1.7)); kiesF = mix(kiesF, float3(0.085, 0.058, 0.036), weich(0.75, 0.30, tief));
            c = mix(sand, kiesF, kies); h = mix(fein * 0.5 + rinn * 0.8, stein, kies); rt = mix(0.030, 0.035, kies) * weit;
            // Schuttkegel: nachgerutschter Sand, glatter, mit einzelnen Steinen
            float korn = rausch(wp.xz * 17.0); float3 schutt = mix(float3(0.70, 0.63, 0.49), float3(0.56, 0.43, 0.26), rausch(wp.xz * 0.5)) * (0.80 + 0.25 * korn); c = mix(c, schutt, weich(0.1, 0.45, mark)); c *= 0.86 + 0.16 * rausch(wp.xz * 0.35 + wp.y * 0.2);
            ao = drin ? 0.5 : 0.80 + 0.20 * weich(0.0, 1.2, tief);
        }
    } else if (art == 12) { glanz = 0.8; c *= 0.8 + 0.3 * rausch(wp.xz * 9.0 + wp.y * 7.0); }
    else { float ry = floor(wp.y / 0.22), v = fract(wp.y / 0.22), qx = (lage + wp.x * 0.3) / 0.30 + 0.5 * fract(ry * 0.5) * 2.0, u = fract(qx), weit = weich(300.0, 60.0, dist); c *= mix(0.95, (0.70 + 0.55 * wuerfel(float2(floor(qx), ry))) * (0.55 + 0.45 * weich(0.0, 0.14, v)) * (0.8 + 0.2 * weich(0.0, 0.06, min(u, 1.0 - u))), weit); h = v; rt = 0.02 * nah; glanz = 0.18; }
    if (nah > 0.0 && rt > 0.0) { n = relief(e.rel, n, h, rt * nah); }
    if (art >= 15) { rt = 0.0; }
    float sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy); float3 v = -e.rel / dist, l = r.licht.xyz; float unten = mix(0.72, 1.0, weich(0.0, 3.0, art == 0 ? uv.y * 2.8 : 3.0));
    float3 k = c * (r.lichtFarbe.rgb * max(dot(n, l), 0.0) * sch + umlicht(r, n) * ao * unten); float3 hv = normalize(l + v); float fres = pow(1.0 - max(dot(n, v), 0.0), 4.0);
    k += glanz * (r.lichtFarbe.rgb * pow(max(dot(n, hv), 0.0), 180.0) * 3.0 * sch + mix(r.rand.rgb, r.zenit.rgb, 0.4) * (0.06 + 0.7 * fres) * ao); return ausgabe(r, dunst(r, k + leucht, e.rel), 1.0, e.pos.xy);
}

// MARK: Baeume
struct BaumI { float x, y, z, s; uint f; };
struct FernAus { float4 pos [[position]]; float2 uv; float3 licht; float4 nebel; float blende; };
constant float2 baumMass[10] = { float2(13.91, 19.64), float2(12.69, 21.81), float2(14.34, 17.85), float2(13.51, 23.37), float2(10.72, 15.84), float2(7.88, 22.00), float2(7.85, 18.82), float2(5.31, 5.51), float2(4.92, 4.68), float2(5.18, 4.50) };
static float3 baumton(uint f, uint art, float z) { float3 t = float3(float((f >> 8) & 255), float((f >> 16) & 255), float((f >> 24) & 255)) / 100.0; float g = (t.x + t.y + t.z) / 3.0; if (art == 5 || art == 6) { t = float3(1.02, 1.12, 0.80) * g * 1.95; } else { t *= float3(1.15, 1.10, 0.90); } return t * (1.0 + 0.24 * z); }
/// Ferne Baeume: eine Karte je Baum, die sich zum Betrachter dreht; steil von oben zeigt sie die Krone
vertex FernAus vs_fernbaum(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device BaumI* b [[buffer(1)]], constant float4& sp [[buffer(2)]]) {
    BaumI t = b[iid]; FernAus a; float3 fuss = float3(t.x * sp.x + sp.y, t.y, t.z * sp.z + sp.w) - r.kamera.xyz; uint art = t.f & 15; float dicht = float((t.f >> 4) & 15) / 15.0, z = wuerfel(float2(t.x, t.z) * 0.37), d = length(fuss), dh = length(fuss.xz);
    a.blende = sp.x > 0.0 && sp.z > 0.0 ? weich(r.baum.x - r.baum.y, r.baum.x, dh) : 1.0; a.pos = float4(9.0, 9.0, 9.0, 1.0); a.uv = float2(0.0); a.licht = float3(0.0); a.nebel = float4(0.0); float ao = 1.0;
    // Weit draussen wird der Bestand ausgeduennt, die uebrigen Kronen wachsen entsprechend; jeder Baum an seiner eigenen Entfernung
    float rang = fract(z * 7.31 + 0.13), anteil = mix(1.0, 0.42, weich(2600.0, 7500.0, d)), s = t.s * weich(anteil, anteil - 0.07, rang * 0.93) * mix(1.0, 1.34, weich(2600.0, 7500.0, d)); if (a.blende <= 0.0 || s < 0.02) { return a; }
    float2 m = baumMass[art] * s * float2(1.0 + 0.22 * dicht + 0.16 * (fract(z * 13.7) - 0.5), 1.0 + 0.20 * (fract(z * 29.3) - 0.5)); float3 mitte = fuss + float3(0.0, m.y * 0.55, 0.0), v = normalize(-mitte); bool oben = v.y > 0.56 + 0.16 * z; float2 q = float2(float(vid & 1) * 2.0 - 1.0, float(vid >> 1) * 2.0 - 1.0); float z2 = fract(z * 17.9);
    float3 re = normalize(float3(v.z + 0.0001, 0.0, -v.x)), ho = oben ? cross(v, re) : normalize(float3(0.0, 1.0, 0.0) - v * v.y * 0.75), o; float u = (float(art) + 0.015 + 0.97 * (q.x * 0.5 + 0.5)) / 10.0, reihe = oben ? 2.0 : z < 0.5 ? 0.0 : 1.0;
    if (oben) { float ra = m.x * 0.53; o = mitte + re * (q.x * ra) + ho * (q.y * ra); } else { float2 S = float2(m.x / baumMass[art].x, m.y / baumMass[art].y) * max(baumMass[art].x, baumMass[art].y) * 0.51; o = fuss + re * (q.x * S.x * (z2 > 0.5 ? 1.0 : -1.0)) + ho * (m.y * 0.5 + q.y * S.y); ao = mix(mix(0.42, 0.10, dicht), 1.0, weich(-0.9 + 0.35 * dicht, 0.60, q.y)); }
    a.uv = float2(u, (reihe + 0.997 - 0.994 * (q.y * 0.5 + 0.5)) / 3.0); float3 n = normalize(re * (q.x * 0.85) + float3(0.0, 1.0, 0.0) * (q.y * 0.45 + 0.55) + v * 0.55); float l = dot(n, r.licht.xyz), durch = pow(max(dot(normalize(o), r.licht.xyz), 0.0), 3.0) * 0.30;
    a.licht = baumton(t.f, art, z) * (r.lichtFarbe.rgb * (max(l * 0.80 + 0.20, 0.0) * mix(0.55, 1.0, ao) + durch) + umlicht(r, n) * ao); a.nebel = dunstwert(r, o); a.pos = r.sicht * float4(o, 1.0); return a;
}
fragment float4 fs_fernbaum(FernAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> tBaum [[texture(0)]]) {
    float4 t = tBaum.sample(klemm, e.uv); float a = kante(t.a, 0.40); if (e.blende < 0.999) { a *= step(raster(e.pos.xy), e.blende); } if (a < 0.02) { discard_fragment(); }
    return ausgabe(r, t.rgb * e.licht * e.nebel.w + e.nebel.rgb, a, e.pos.xy);
}
struct NahI { float4 ort; float4 ton; };                 // Ort, Groesse; Farbe, Drehung
struct FormEcke { packed_float3 p; char4 n; packed_float2 uv; uchar4 f; };
struct NahAus { float4 pos [[position]]; float3 rel; float3 n; float2 uv; float3 f; float blende; };
static float3 wiege(float3 p, float3 w, float zeit, float stark) { float h = min(1.0, p.y * 0.12); return float3((sin(zeit * 1.3 + w.y * 0.4 + w.z * 0.5) * 0.035 + sin(zeit * 0.55 + w.x * 0.05) * 0.10 * h * h) * stark, sin(zeit * 2.1 + w.x * 0.9 + w.z * 0.7) * 0.020 * stark, 0.0); }
vertex NahAus vs_nahbaum(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device FormEcke* e [[buffer(1)]], const device NahI* in [[buffer(2)]]) {
    FormEcke v = e[vid]; NahI i = in[iid]; float c = cos(i.ton.w), s = sin(i.ton.w); float3 p = float3(v.p) * i.ort.w, n = float3(float(v.n.x), float(v.n.y), float(v.n.z)) / 127.0; p = float3(p.x * c + p.z * s, p.y, p.z * c - p.x * s); NahAus a; a.n = float3(n.x * c + n.z * s, n.y, n.z * c - n.x * s);
    float3 w = p + i.ort.xyz; float laub = float(v.f.w) / 255.0; a.rel = w - r.kamera.xyz + wiege(p, w, r.kamera.w, r.baum.z) * mix(0.0, 1.0, laub); a.blende = 1.0 - weich(r.baum.x - r.baum.y, r.baum.x, length(i.ort.xz - r.kamera.xz)); a.uv = float2(v.uv); float3 f = float3(float(v.f.x), float(v.f.y), float(v.f.z)) / 255.0; a.f = f * 2.0 * mix(float3(1.0), i.ton.rgb, laub); a.pos = r.sicht * float4(a.rel, 1.0); return a;
}
vertex SchattenAus vs_nahbaum_s(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device FormEcke* e [[buffer(1)]], const device NahI* in [[buffer(2)]], constant float4x4& m [[buffer(3)]]) {
    FormEcke v = e[vid]; NahI i = in[iid]; float c = cos(i.ton.w), s = sin(i.ton.w); float3 p = float3(v.p) * i.ort.w; p = float3(p.x * c + p.z * s, p.y, p.z * c - p.x * s); float3 w = p + i.ort.xyz; SchattenAus a; a.pos = m * float4(w - r.kamera.xyz + wiege(p, w, r.kamera.w, r.baum.z) * float(v.f.w) / 255.0, 1.0); a.uv = float2(v.uv); a.a = 1.0; return a;
}
fragment void fs_blatt_s(SchattenAus e [[stage_in]], texture2d<float> t [[texture(0)]]) { if (t.sample(klemm, e.uv).a < 0.4) { discard_fragment(); } }
struct LaubAus { float4 pos [[position]]; float2 uv; float3 licht; float4 nebel; float sicht; };
/// Laub: Licht und Schatten je Ecke. Viele Blaetter liegen hintereinander, darum bleibt fuer den Bildpunkt nur die Textur
vertex LaubAus vs_laub(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device FormEcke* e [[buffer(1)]], const device NahI* in [[buffer(2)]], depth2d_array<float> tSchatten [[texture(0)]]) {
    FormEcke q = e[vid]; NahI i = in[iid]; float c = cos(i.ton.w), s = sin(i.ton.w); float3 p = float3(q.p) * i.ort.w, n = float3(float(q.n.x), float(q.n.y), float(q.n.z)) / 127.0; p = float3(p.x * c + p.z * s, p.y, p.z * c - p.x * s); n = normalize(float3(n.x * c + n.z * s, n.y, n.z * c - n.x * s));
    float3 w = p + i.ort.xyz, rel = w - r.kamera.xyz + wiege(p, w, r.kamera.w, r.baum.z), l = r.licht.xyz; LaubAus a; a.pos = r.sicht * float4(rel, 1.0); a.uv = float2(q.uv); float d = length(rel); float3 v = rel / max(d, 0.01);
    // Sicht auf den Vogel frei halten: Laub zwischen Kamera und Vogel loest sich auf. Entschieden wird je Blatt an seiner Mitte; was ganz verschwindet, wird gar nicht erst gezeichnet,
    // denn gerade die Blaetter dicht vor der Kamera fuellen das halbe Bild
    uint b0 = vid & ~3u; float3 mi = (float3(e[b0].p) + float3(e[b0 + 1].p) + float3(e[b0 + 2].p) + float3(e[b0 + 3].p)) * 0.25 * i.ort.w; mi = float3(mi.x * c + mi.z * s, mi.y, mi.z * c - mi.x * s) + i.ort.xyz - r.kamera.xyz; float dm = length(mi); float3 vm = mi / max(dm, 0.01);
    float dv = length(r.vogel.xyz), ab = length(cross(vm, r.vogel.xyz)); a.sicht = weich(1.0, 2.8, dm) * (1.0 - weich(r.baum.x - r.baum.y, r.baum.x, length(i.ort.xz - r.kamera.xz))); if (dm < dv + 0.4) { a.sicht *= min(1.0, weich(0.22, 0.62, ab / max(0.4, dv) * 2.2) + weich(dv - 0.5, dv + 0.3, dm)); }
    if (a.sicht < 0.03) { a.pos = float4(9.0, 9.0, 9.0, 1.0); a.licht = float3(0.0); a.nebel = float4(0.0); return a; }
    float sch = schattenecke(r, tSchatten, rel, n), nl = dot(n, l), gegen = max(dot(v, l), 0.0); gegen *= gegen; float3 f = float3(float(q.f.x), float(q.f.y), float(q.f.z)) / 255.0 * 2.0 * i.ton.rgb;
    a.licht = f * (r.lichtFarbe.rgb * sch * (max(nl, 0.0) * 0.85 + 0.15) + umlicht(r, n) * 0.85 + float3(1.15, 1.25, 0.45) * r.lichtFarbe.rgb * sch * (0.22 * max(-nl, 0.0) + 0.35 * gegen)); a.nebel = dunstwert(r, rel); a.nebel.rgb += r.lichtFarbe.rgb * sch * pow(max(dot(n, normalize(l - v)), 0.0), 24.0) * 0.05; return a;
}
fragment float4 fs_blatt(LaubAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> tZweig [[texture(0)]]) {
    float4 t = tZweig.sample(klemm, e.uv); float a = kante(t.a, 0.42); if (e.sicht < 0.999) { a *= step(raster(e.pos.xy), e.sicht); } if (a < 0.02) { discard_fragment(); }
    return ausgabe(r, t.rgb * e.licht * e.nebel.w + e.nebel.rgb, a, e.pos.xy);
}
fragment float4 fs_rinde(NahAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> tRinde [[texture(0)]], depth2d_array<float> tSchatten [[texture(1)]]) {
    float d = length(e.rel); if (raster(e.pos.xy) > e.blende || d < 0.4) { discard_fragment(); } float3 t = tRinde.sample(kachel, e.uv).rgb, n = normalize(e.n); n = d < 30.0 ? relief(e.rel, n, hell(t), 0.03) : n; float3 wp = e.rel + r.kamera.xyz; float moos = weich(0.55, 0.8, rausch(wp.xz * 3.0 + wp.y * 0.8)) * weich(0.2, 0.9, n.y * 0.5 + 0.5);
    float3 c = e.f * t * 2.6; c = mix(c, float3(0.11, 0.15, 0.045) * (0.6 + t.g), moos * 0.55); float sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy); return ausgabe(r, dunst(r, c * (r.lichtFarbe.rgb * max(dot(n, r.licht.xyz), 0.0) * sch + umlicht(r, n) * 0.72), e.rel), 1.0, e.pos.xy);
}

// MARK: Gras. Jedes Bueschel entsteht auf der Grafikkarte aus seiner Nummer: nichts wird geladen, nichts ploppt auf
struct GrasRing { float kachel, weite, zahl, gross, breit, hochGrenze, saat, x; };
struct GrasAus { float4 pos [[position]]; float2 uv; float3 licht; float4 nebel; float sicht; };
static float zufall(thread uint& s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28) + 4)) ^ s) * 277803737u; w = (w >> 22) ^ w; return float(w) / 4294967296.0; }
vertex GrasAus vs_gras(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], constant GrasRing& g [[buffer(1)]], const device float2* orte [[buffer(2)]], texture2d<ushort> th [[texture(0)]], texture2d<uint> tArt [[texture(1)]], texture2d<float> tWuchs [[texture(2)]], texture2d<float> tLuft [[texture(3)]], texture2d<float> tNah [[texture(4)]], texture2d<float> tBahn [[texture(5)]], depth2d_array<float> tSchatten [[texture(6)]]) {
    uint zahl = uint(g.zahl), kz = iid / zahl, i = iid % zahl; float2 ko = orte[kz]; uint s = uint(ko.x / g.kachel + 4096.0) * 73856093u ^ uint(ko.y / g.kachel + 4096.0) * 19349663u ^ (i * 83492791u + uint(g.saat)); zufall(s);
    float2 p = ko + float2(zufall(s), zufall(s)) * g.kachel; float z = zufall(s), z2 = zufall(s), w = zufall(s) * 6.283, z3 = zufall(s), rang = (float(i) + 0.5) / g.zahl; GrasAus a; a.pos = float4(9.0, 9.0, 9.0, 1.0); a.uv = float2(0.0); a.licht = float3(0.0); a.nebel = float4(0.0); a.sicht = 1.0;
    float2 kp = float2(r.kamera.x, -r.kamera.z); float d = length(p - kp), da = weich(1.0 - rang * 0.55, 0.80 - rang * 0.55, d / g.weite) * r.baum.w; if (rang > r.baum.w || da < 0.03 || p.x < 4.0 || p.y < 4.0 || p.x > 10992.0 || p.y > 7992.0) { return a; }
    float2 pv = clamp(p + (float2(zufall(s), zufall(s)) - 0.5) * 5.0, float2(4.0), float2(10990.0, 7990.0)); uint b = tArt.read(uint2(uint(pv.x / 4.0), uint(pv.y / 4.0))).r; float wuchs = tWuchs.sample(klemm, float2(p.x / 11000.0, 1.0 - p.y / 8000.0), level(0.0)).r; float2 uv = float2(p.x / 11000.0, 1.0 - p.y / 8000.0), un = float2((p.x - 4400.0) / 2800.0, (5000.0 - p.y) / 2400.0);
    float3 f = tLuft.sample(karte, uv, level(2.0)).rgb; if (min(min(un.x, 1.0 - un.x), min(un.y, 1.0 - un.y)) > 0.02) { f = tNah.sample(klemm, un, level(2.0)).rgb; }
    if (tBahn.sample(klemm, uv, level(0.0)).r * 16.0 - 6.0 > 0.15 && tBahn.sample(klemm, uv, level(0.0)).r * 16.0 - 6.0 < 9.9) { return a; }        // kein Gras auf Wegen
    float gruen = f.y / max(0.002, (f.x + f.z) * 0.5), welle = sin(p.x * 0.045) + cos(p.y * 0.061 + p.x * 0.02); int art = 0; float gr = 0.85; bool busch = false;
    // Flaechen: 0 sonst, 1 Wald, 2 Wasser, 3 Obstwiese, 4 Acker, 5 Wiese, 6 Gebuesch, 7 Ort, 8 Weg, 9 Haus, 10 kahl
    if (b == 5 || b == 3) { art = welle > 0.75 ? 1 : 0; gr = art == 1 ? 1.15 : 0.85; if (z > 0.975) { art = 2; } } else if (b == 0) { art = z < 0.55 ? 1 : 2; gr = 1.05; } else if (b == 6) { art = z < 0.3 ? 1 : 2; gr = 1.35; }
    else if (b == 4) { if (gruen > 1.26) { art = 3; gr = 1.20; } else if (z < 0.05 && g.gross < 1.5) { art = z < 0.035 ? 0 : 2; gr = 0.40; busch = true; } else { return a; } } else if (b == 7) { if (z > 0.6 || gruen < 1.12) { return a; } gr = 0.42; } else if (b == 1) { if (z > 0.15) { return a; } art = 2; gr = 0.9; } else if (b == 10) { if (z > 0.06) { return a; } art = 2; gr = 0.5; busch = true; } else { return a; }
    float kurz = b != 1 && b != 4 ? weich(0.56, 0.30, wuchs) : 0.0, ho = mix(b == 5 || b == 3 ? 0.72 : 1.0, z > 0.93 ? 0.55 : 0.26, kurz); gr *= (0.75 + 0.5 * z2) * g.gross; float3 fl = luftton(f); float3 t = clamp(fl / float3(0.118, 0.150, 0.044), 0.40, 2.6); float gm = (t.x + t.y + t.z) / 3.0; t = (t * 0.72 + gm * 0.28) * (b == 1 ? 0.9 : 1.20) * (0.85 + 0.3 * z3); if (busch) { t = mix(t, float3(1.9, 1.35, 1.6) * gm, 0.55) * 0.8; }
    float2 q = float2(float(vid & 1), float(vid >> 1)); float sp = float(art % 2) * 0.5, re = float(art / 2) * 0.5, u, br; if (!busch && art != 3) { br = g.breit; u = sp + 0.004 + (0.49 - br) * z3 + br * (z2 > 0.5 ? 1.0 - q.x : q.x); br = 2.0 * br * 0.5 * gr; } else if (busch) { u = sp + 0.01 + 0.38 * z3 + 0.10 * q.x; br = 0.20; } else { u = sp + 0.002 + 0.496 * q.x; br = 0.5 * gr; }
    float3 dr = float3(cos(w), 0.0, sin(w)), o = float3(p.x, hoehe(th, p) - 0.015, -p.y); float hh = 0.5 * gr * ho * da; o += dr * (q.x * 2.0 - 1.0) * br * mix(0.6, 1.0, da);
    float zt = r.kamera.w, wi = (sin(zt * 1.5 + o.x * 0.35 + o.z * 0.22) * 0.6 + sin(zt * 3.7 + o.x * 1.9 + o.z * 1.3) * 0.25) * r.baum.z; float3 bi = float3(wi * 0.10 + (z - 0.5) * 0.3, 0.0, -wi * 0.065 + (z2 - 0.5) * 0.3) * hh;
    // Fluegelwind drueckt das Gras unter dem Vogel zur Seite
    float3 zv = o - r.kamera.xyz - r.vogel.xyz; float dv = length(zv); if (r.vogel.w > 0.01 && dv < 3.0) { bi += normalize(float3(zv.x, 0.0, zv.z) + 0.001) * hh * 0.9 * r.vogel.w * weich(3.0, 0.5, dv); hh *= 1.0 - 0.45 * r.vogel.w * weich(3.0, 0.5, dv); }
    o += (float3(0.0, hh, 0.0) + bi) * q.y; a.uv = float2(u, re + 0.497 - 0.494 * q.y); float3 rel = o - r.kamera.xyz, n = float3(0.0, 1.0, 0.0); a.pos = r.sicht * float4(rel, 1.0); float dk = length(rel); a.sicht = weich(0.35, 1.0, dk);
    float sch = schattenecke(r, tSchatten, rel, n), gegen = pow(max(dot(rel / dk, r.licht.xyz), 0.0), 3.0) * q.y; a.licht = t * mix(0.80, 1.16, q.y) * (r.lichtFarbe.rgb * sch * (max(r.licht.y, 0.0) * 0.95 + gegen * 0.8) + umlicht(r, n) * mix(0.65, 1.0, q.y)); a.nebel = dunstwert(r, rel); return a;
}
fragment float4 fs_gras(GrasAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> tGras [[texture(0)]]) {
    float4 t = tGras.sample(klemm, e.uv); float a = kante(t.a, 0.36); if (e.sicht < 0.999) { a *= step(raster(e.pos.xy), e.sicht); } if (a < 0.02) { discard_fragment(); }
    return ausgabe(r, t.rgb * e.licht * e.nebel.w + e.nebel.rgb, a, e.pos.xy);
}

// MARK: Zaeune, Masten, Leitungen, Laternen. n.w: 0 Holz, 1 Draht, 2 Gitter, 3 Laterne
vertex HausAus vs_linie(uint vid [[vertex_id]], constant Rahmen& r [[buffer(0)]], const device HausEcke* e [[buffer(1)]], constant float4& sp [[buffer(2)]]) {
    HausEcke v = e[vid]; HausAus a; float3 p = float3(v.p), n = float3(float(v.n.x), float(v.n.y), float(v.n.z)) / 127.0; a.art = float(v.n.w); a.rel = p - r.kamera.xyz; if (a.art > 0.5 && a.art < 1.5) { a.rel.y += sign(n.y) * clamp(length(a.rel) * 0.00045, 0.0016, 0.045); n = float3(0.0, 1.0, 0.0); }
    a.n = n; a.uv = float2(v.uv); float3 f = float3(float(v.f.x), float(v.f.y), float(v.f.z)) / 255.0; a.f = f * f; a.pos = r.sicht * float4(a.rel, 1.0); return a;
}
fragment float4 fs_linie(HausAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], depth2d_array<float> tSchatten [[texture(0)]]) {
    float d = length(e.rel), a = 1.0 - weich(r.stufen.w * 0.75, r.stufen.w, d); int art = int(e.art + 0.5); float3 c = e.f, n = normalize(e.n), leucht = float3(0.0); if (dot(n, e.rel) > 0.0) { n = -n; }
    if (art == 1) { a *= clamp(70.0 / max(d, 1.0), 0.12, 1.0); } else if (art == 2) { float2 q = abs(fract(float2(e.uv.x + e.uv.y, e.uv.x - e.uv.y) / 0.11) - 0.5); a *= max(kante(max(q.x, q.y), 0.465 - clamp(d * 0.0012, 0.0, 0.03)), 0.18 * weich(20.0, 60.0, d)); }
    else if (art == 0) { float m = rausch(float2(e.uv.x * 9.0, e.uv.y * 1.3)) * 0.6 + rausch(float2(e.uv.x * 31.0, e.uv.y * 3.1)) * 0.4; c *= 0.62 + 0.72 * m; c = mix(c, c * float3(0.70, 0.86, 0.52), weich(0.55, 0.85, rausch(e.uv * 0.9 + 3.0)) * 0.6); if (d < 25.0) { n = relief(e.rel, n, m, 0.012); } }
    else if (e.uv.y > 50.0) { leucht = float3(1.0, 0.72, 0.40) * r.licht.w * 2.2; }
    if (a < 0.02) { discard_fragment(); } float sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy); return ausgabe(r, dunst(r, c * (r.lichtFarbe.rgb * max(dot(n, r.licht.xyz), 0.0) * sch + umlicht(r, n)) + leucht, e.rel), a, e.pos.xy);
}
struct ScheinAus { float4 pos [[position]]; float2 uv; float3 rel; float3 f; };
vertex ScheinAus vs_schein(uint vid [[vertex_id]], constant Rahmen& r [[buffer(0)]], const device HausEcke* e [[buffer(1)]]) { ScheinAus a; a.rel = float3(e[vid].p) - r.kamera.xyz; a.pos = r.sicht * float4(a.rel, 1.0); a.pos.z *= 1.004; a.uv = float2(e[vid].uv); uchar4 c = e[vid].f; float4 f = float4(float(c.x), float(c.y), float(c.z), float(c.w)) / 255.0; a.f = f.rgb * f.rgb * (1.0 + 8.0 * (1.0 - f.a)); return a; }
fragment float4 fs_schein(ScheinAus e [[stage_in]], constant Rahmen& r [[buffer(0)]]) { float s = pow(max(0.0, 1.0 - length(e.uv)), 2.2) * r.licht.w * exp(-length(e.rel) * 0.0006); return float4(e.f * s * 0.42, 0.0); }

// MARK: Voegel
struct VogelAus { float4 pos [[position]]; float3 rel; float3 n; float2 uv; float3 f; float haut; };
vertex VogelAus vs_vogel(uint vid [[vertex_id]], constant Rahmen& r [[buffer(0)]], const device float3* p [[buffer(1)]], const device float3* n [[buffer(2)]], const device float2* uv [[buffer(3)]], const device float4* f [[buffer(4)]], constant float4x4& m [[buffer(5)]]) {
    VogelAus a; a.rel = (m * float4(p[vid], 1.0)).xyz; a.n = (m * float4(n[vid], 0.0)).xyz; a.uv = uv[vid]; a.f = f[vid].xyz; a.haut = f[vid].w; a.pos = r.sicht * float4(a.rel, 1.0); return a;
}
vertex SchattenAus vs_vogel_s(uint vid [[vertex_id]], const device float3* p [[buffer(1)]], const device float2* uv [[buffer(2)]], constant float4x4& m [[buffer(3)]], constant float4x4& lage [[buffer(5)]]) { SchattenAus a; a.pos = m * (lage * float4(p[vid], 1.0)); a.uv = uv[vid]; a.a = 1.0; return a; }
fragment float4 fs_vogel(VogelAus e [[stage_in]], bool vorn [[front_facing]], constant Rahmen& r [[buffer(0)]], texture2d<float> tFeder [[texture(0)]], depth2d_array<float> tSchatten [[texture(1)]]) {
    // Alpha der Federtafel: Umriss der Feder; Haut: f.w 1 = nackte Haut, Schnabel, Fuss, 0 = Gefieder
    float4 t = tFeder.sample(klemm, e.uv); float a = kante(t.a, 0.45); if (a < 0.02) { discard_fragment(); } float d = length(e.rel); float3 v = -e.rel / d, n = normalize(e.n), l = r.licht.xyz; if (dot(n, v) < -0.15) { n = -n; }
    float flaum = weich(0.0, -0.8, e.haut), haut = max(e.haut, 0.0); float3 c = t.rgb * e.f; if (d < 14.0) { n = relief(e.rel, n, hell(t.rgb), mix(0.0010, 0.0003, flaum) * (1.0 - d / 14.0)); } float sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy), nl = dot(n, l), sanft = clamp((nl + 0.25) / 1.25, 0.0, 1.0);
    // Gefieder streut weich, schimmert am Rand und laesst Gegenlicht durch die Schwingen
    float gefieder = 1.0 - haut; float3 um = umlicht(r, n); um = mix(um, float3(hell(um)), 0.42 * clamp(0.5 - n.y, 0.0, 1.0)); float3 hv = normalize(l + v); float rnd = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0), sp = pow(max(dot(n, hv), 0.0), mix(18.0, 60.0, haut)) * mix(mix(0.10, 0.03, flaum), 0.35, haut); float3 k = c * (r.lichtFarbe.rgb * mix(max(nl, 0.0), sanft * sanft, 0.6 * gefieder) * sch + um);
    k += c * float3(1.20, 1.0, 0.72) * r.lichtFarbe.rgb * max(-nl, 0.0) * 0.30 * gefieder * mix(0.35, 1.0, sch); k += (r.lichtFarbe.rgb * sch * sp + um * rnd * mix(0.22, 0.34, flaum) * gefieder) * (0.35 + 0.65 * hell(c)); return ausgabe(r, dunst(r, k, e.rel), a, e.pos.xy);
}
struct AugeAus { float4 pos [[position]]; float3 rel; float3 n; float2 q; };
vertex AugeAus vs_auge(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device packed_float3* kugel [[buffer(1)]], const device float4x4* m [[buffer(2)]]) { float3 k = float3(kugel[vid]); AugeAus a; a.rel = (m[iid] * float4(k, 1.0)).xyz; a.n = (m[iid] * float4(k, 0.0)).xyz; a.q = k.xz * (k.y > 0.0 ? 1.0 : 9.0); a.pos = r.sicht * float4(a.rel, 1.0); return a; }
struct AugeFarbe { float4 iris, ring; };                  // iris.w: Pupille, ring.w: 1 mit Augenring
fragment float4 fs_auge(AugeAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], constant AugeFarbe& f [[buffer(1)]], depth2d_array<float> tSchatten [[texture(0)]]) {
    float q = length(e.q), w = atan2(e.q.y, e.q.x), d = length(e.rel), px = 0.02; float3 n = normalize(e.n), v = -e.rel / d, l = r.licht.xyz; float fas = 0.82 + 0.30 * rausch(float2(w * 9.0, q * 5.0)); float3 c = f.iris.rgb * fas * mix(1.05, 0.52, weich(f.iris.w, 0.74, q));
    c = mix(c, float3(0.004), weich(f.iris.w + px, f.iris.w - px, q)); c = mix(c, float3(0.010, 0.008, 0.007), weich(0.70, 0.76, q)); if (f.ring.w > 0.5) { c = mix(c, f.ring.rgb, weich(0.86, 0.90, q)); }
    float sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy); float3 s = reflect(-v, n); float fres = 0.04 + 0.5 * pow(1.0 - max(dot(n, v), 0.0), 4.0); float3 k = c * (r.lichtFarbe.rgb * max(dot(n, l) * 0.7 + 0.3, 0.0) * sch + umlicht(r, n)) + mix(r.umUnten.rgb, mix(r.rand.rgb, r.zenit.rgb, max(s.y, 0.0)), weich(-0.1, 0.25, s.y)) * fres;
    k += r.lichtFarbe.rgb * pow(max(dot(s, l), 0.0), 500.0) * 6.0 * sch; return ausgabe(r, dunst(r, k, e.rel), 1.0, e.pos.xy);
}

// MARK: Andere Tiere: zwei Bilder der Bewegung werden auf der Grafikkarte gemischt
struct TierEcke { short x, y, z; char nx, nz; };
struct TierI { float4x4 m; float4 ton; float4 mix; };     // ton.w: Ersatzfarbe staerke; mix: Bild a, Bild b, Anteil, Massstab
struct TierAus { float4 pos [[position]]; float3 rel; float3 n; float2 uv; float3 f; float4 ton; };
static float3 tierOrt(const device TierEcke* e, TierI t, uint n, uint vid, thread float3& nn) {
    TierEcke a = e[uint(t.mix.x) * n + vid], b = e[uint(t.mix.y) * n + vid]; float k = t.mix.z; float3 p = mix(float3(float(a.x), float(a.y), float(a.z)), float3(float(b.x), float(b.y), float(b.z)), k) * t.mix.w; float2 q = mix(float2(float(a.nx), float(a.nz)), float2(float(b.nx), float(b.nz)), k) / 127.0; float y = 1.0 - abs(q.x) - abs(q.y); float3 o = float3(q.x, y, q.y); if (y < 0.0) { o = float3((1.0 - abs(q.y)) * (q.x >= 0.0 ? 1.0 : -1.0), y, (1.0 - abs(q.x)) * (q.y >= 0.0 ? 1.0 : -1.0)); } nn = normalize(o); return p;
}
vertex TierAus vs_tier(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device TierEcke* e [[buffer(1)]], const device packed_float2* uv [[buffer(2)]], const device packed_float3* f [[buffer(3)]], const device TierI* in [[buffer(4)]], constant uint& zahl [[buffer(5)]]) {
    TierI t = in[iid]; float3 n; float3 p = tierOrt(e, t, zahl, vid, n); TierAus a; a.rel = (t.m * float4(p, 1.0)).xyz; a.n = (t.m * float4(n, 0.0)).xyz; a.uv = float2(uv[vid]); a.f = float3(f[vid]); a.ton = t.ton; a.pos = r.sicht * float4(a.rel, 1.0); return a;
}
vertex SchattenAus vs_tier_s(uint vid [[vertex_id]], uint iid [[instance_id]], const device TierEcke* e [[buffer(1)]], constant float4x4& m [[buffer(3)]], const device TierI* in [[buffer(4)]], constant uint& zahl [[buffer(5)]]) { TierI t = in[iid]; float3 n; float3 p = tierOrt(e, t, zahl, vid, n); SchattenAus a; a.pos = m * (t.m * float4(p, 1.0)); a.uv = float2(0.0); a.a = 1.0; return a; }
fragment float4 fs_tier(TierAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> t [[texture(0)]], depth2d_array<float> tSchatten [[texture(1)]]) {
    float4 t4 = t.sample(kachel, e.uv); if (t4.a < 0.45) { discard_fragment(); } float3 q = t4.rgb * e.f; q = mix(float3(hell(q)), q, q.r > q.g * 1.9 ? 0.52 : 0.80); float3 n = normalize(e.n), v = -normalize(e.rel), l = r.licht.xyz; if (dot(n, v) < -0.2) { n = -n; } float g = hell(q);
    // ton.w: 0 nur faerben, 1 ganz neu faerben nach Helligkeit, 2 schwarzbunte Kuh; dazu +10 je Hundertstel, das gerupft oder angefressen ist, +2000 bei Voegeln: dort bleiben die Fluegel heil
    float art = e.ton.w, blank = 0.0, offen = floor((art + 0.05) / 10000.0); art -= offen * 10000.0; offen /= 9.0; bool vogel = art > 1500.0; if (vogel) { art -= 2000.0; } blank = floor((art + 0.05) / 10.0); art -= blank * 10.0; blank /= 99.0;
    float3 c = art > 1.5 ? mix(q, float3(0.018, 0.016, 0.015) + q.g * 0.12, weich(1.25, 1.7, q.r / max(q.b, 0.01))) : mix(q * e.ton.rgb, e.ton.rgb * (0.35 + 2.2 * g), min(max(art, 0.0), 1.0)); if (blank > 0.005 && (!vogel || (e.uv.x > max(0.69, 0.85 - (e.uv.y - 0.19) * 0.382) && e.uv.y > 0.28 && e.uv.y < 0.88))) { float fl = rausch(e.uv * 46.0) * 0.6 + rausch(e.uv * 130.0) * 0.4; float3 fleisch = mix(float3(0.190, 0.022, 0.018), float3(0.34, 0.075, 0.055), rausch(e.uv * 75.0)); if (vogel) {
            // Gerupft: blasse, grobporige Haut; wo der Schnabel schon Fleisch abgerissen hat, liegt dunkler Muskel frei
            float pore = weich(0.60, 0.80, rausch(e.uv * 190.0)); float3 haut = mix(float3(0.50, 0.315, 0.255), float3(0.38, 0.225, 0.215), rausch(e.uv * 21.0)) * (1.0 - 0.28 * pore); fleisch = mix(haut, fleisch, weich(fl - 0.06, fl + 0.05, offen * 0.92)); } else { fleisch *= 0.55 + 0.45 * blank; }
        c = mix(c, fleisch, weich(fl - 0.10, fl + 0.06, blank * (vogel ? 1.15 : 0.62))); } float sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy), nl = dot(n, l), rnd = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
    return ausgabe(r, dunst(r, c * (r.lichtFarbe.rgb * clamp((nl + 0.2) / 1.2, 0.0, 1.0) * sch + umlicht(r, n)) + umlicht(r, n) * rnd * 0.10 * (0.2 + g), e.rel), 1.0, e.pos.xy);
}

// MARK: Himmel, Markierungen
/// Fahrzeuge und Leute. Die Zeile der Tafel sagt, was es ist: 0 Lack, 1 wie fotografiert, 2 Scheibe, Scheinwerfer und Ruecklicht, 3 Kleidung.
/// ton.rgb: Farbe von Lack oder Oberteil; ton.w: Licht an 0 bis 0,9, +10 Bild ohne Felder (Lampen liegen dort bei u > 2), +100 je Hosenfarbe, +1000 bremst
fragment float4 fs_fahrzeug(TierAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> t [[texture(0)]], depth2d_array<float> tSchatten [[texture(1)]]) {
    float w = e.ton.w, bremst = floor((w + 0.01) / 1000.0); w -= bremst * 1000.0; float hose = floor((w + 0.01) / 100.0); w -= hose * 100.0; bool ganz = w > 9.5; float an = ganz ? w - 10.0 : w; bool lampe = ganz && e.uv.x > 1.5; float zeile = ganz ? (lampe ? 2.0 : 1.0) : floor(e.uv.y * 4.0), spalte = floor(fract(e.uv.x) * 4.0);
    float3 q = t.sample(kachel, e.uv).rgb * e.f, n = normalize(e.n), v = -normalize(e.rel), l = r.licht.xyz; if (dot(n, v) < 0.0) { n = -n; } float g = hell(q), sch = schattenwert(r, tSchatten, e.rel, n, e.pos.xy), nl = clamp(dot(n, l), 0.0, 1.0), nv = clamp(dot(n, v), 0.0, 1.0);
    // Gespiegelte Umgebung: unten Strasse, ringsum Haeuser und Baeume, oben Himmel
    float3 R = reflect(-v, n), um = mix(r.umUnten.rgb * 0.45, mix(r.rand.rgb, r.zenit.rgb, sqrt(max(R.y, 0.0))) * mix(0.42, 1.0, weich(0.04, 0.34, R.y)), weich(-0.10, 0.05, R.y)); float glanz = pow(max(dot(R, l), 0.0), 700.0) * 14.0 * sch, kante5 = pow(1.0 - nv, 5.0), spiegel = 0.0; float3 c = q, licht = float3(0.0);
    if (zeile < 0.5) { float bunt = max(q.r, max(q.g, q.b)) - min(q.r, min(q.g, q.b)), lack = weich(0.10, 0.28, g) * weich(0.22, 0.10, bunt); c = mix(q * 0.7, e.ton.rgb * clamp(g * 1.7, 0.35, 1.15), lack); spiegel = mix(0.02, 0.060 + 0.75 * kante5, lack); }
    else if (zeile < 1.5) { spiegel = ganz ? 0.015 + 0.10 * kante5 : 0.0; if (ganz && q.b > q.r * 1.5 && q.b > 0.10) { c = float3(0.014, 0.017, 0.018); spiegel = 0.10 + 0.78 * kante5; } }
    else if (zeile < 2.5) {
        if (spalte < 0.5) { c = float3(0.012, 0.014, 0.015); spiegel = 0.09 + 0.80 * kante5; }
        else if (spalte < 1.5) { c = float3(0.55, 0.56, 0.57); spiegel = 0.25; licht = float3(1.0, 0.92, 0.76) * 3.0 * step(0.1, an) * (0.3 + 0.7 * nv); }
        else { c = float3(0.20, 0.008, 0.008); spiegel = 0.08; licht = float3(0.9, 0.02, 0.012) * (step(0.1, an) * 0.35 + bremst * (0.5 + 0.5 * nv)); }
    } else { float3 farben[6] = {float3(0.035, 0.050, 0.095), float3(0.018, 0.019, 0.021), float3(0.14, 0.115, 0.08), float3(0.07, 0.09, 0.13), float3(0.05, 0.05, 0.045), float3(0.21, 0.19, 0.155)}; c = (spalte < 0.5 || spalte > 1.5 ? e.ton.rgb : farben[int(hose) % 6]) * clamp(g * 1.5, 0.35, 1.35); }
    float3 d = r.lichtFarbe.rgb * (zeile > 2.5 || zeile > 0.5 && zeile < 1.5 ? clamp((dot(n, l) + 0.15) / 1.15, 0.0, 1.0) : nl) * sch + umlicht(r, n);
    return ausgabe(r, dunst(r, c * d * (1.0 - spiegel) + um * spiegel + r.lichtFarbe.rgb * glanz * step(0.03, spiegel) + licht, e.rel), 1.0, e.pos.xy);
}
struct HimmelAus { float4 pos [[position]]; float2 q; };
vertex HimmelAus vs_himmel(uint vid [[vertex_id]]) { HimmelAus a; a.q = float2(vid == 1 ? 3.0 : -1.0, vid == 2 ? 3.0 : -1.0); a.pos = float4(a.q, 0.0, 1.0); return a; }
fragment float4 fs_himmel(HimmelAus e [[stage_in]], constant Rahmen& r [[buffer(0)]], texture2d<float> tWolken [[texture(0)]]) {
    float3 d = normalize(r.vor.xyz + r.rechts.xyz * (e.q.x * r.rechts.w) + r.hoch.xyz * (e.q.y * r.hoch.w)), sonne = r.sonne.xyz, mond = r.mond.xyz; float hoch = max(d.y, 0.0), cs = dot(d, sonne), nacht = 1.0 - r.sonne.w, flach = exp(-hoch * 5.5), hin = max(cs, 0.0); float3 c = mix(r.rand.rgb, r.zenit.rgb, pow(hoch, 0.48));
    c += r.glut.rgb * (flach * pow(0.5 + 0.5 * cs, 3.0) * 0.9 + pow(hin, 24.0) * 0.55 + pow(hin, 260.0) * 1.3);
    if (nacht > 0.02) { float2 sp = float2(atan2(d.x, -d.z) * 110.0 * max(0.15, sqrt(1.0 - d.y * d.y)), d.y * 125.0), sz = floor(sp), sf = fract(sp) - 0.5; float h = wuerfel(sz + 7.0); float2 o = float2(wuerfel(sz + 31.0), wuerfel(sz + 57.0)) - 0.5; c += float3(0.85, 0.92, 1.1) * step(0.90, h) * (0.15 + 3.0 * pow(wuerfel(sz + 91.0), 9.0)) * weich(0.13, 0.02, length(sf - o * 0.7)) * nacht * weich(0.02, 0.25, d.y) * 0.42; }
    float cm = dot(d, mond); if (cm > 0.99 && mond.y > -0.05) { float3 mx = normalize(cross(float3(0.0, 1.0, 0.0), mond)), my = cross(mond, mx); float2 q = float2(dot(d, mx), dot(d, my)) / 0.0092; float r2 = dot(q, q), meer = rausch(q * 1.7 + 4.0) * 0.6 + rausch(q * 3.9 + 9.0) * 0.4; float3 mc = float3(1.0, 0.96, 0.88) * (0.72 + 0.5 * weich(0.35, 0.65, meer)) * weich(-1.3, -0.3, q.x + 0.55 * sqrt(max(0.0, 1.0 - q.y * q.y))); c = mix(c, c + mc * mix(0.85, 0.30, r.sonne.w), weich(1.05, 0.92, r2)); }
    c += float3(0.55, 0.62, 0.80) * pow(max(cm, 0.0), 220.0) * 0.10 * nacht * step(0.0, mond.y);
    float2 uv = float2(atan2(d.x, -d.z) / 6.28318 + 0.5 + r.mond.w, 1.0 - asin(clamp(d.y, 0.0, 1.0)) / 1.5708), w = tWolken.sample(kachel, float2(uv.x, clamp(uv.y, 0.002, 0.998)), level(0.0)).rg; float3 wc = mix(r.wolkenSchatten.rgb, r.wolke.rgb, weich(0.15, 0.95, w.y)) + r.glut.rgb * pow(hin, 5.0) * 0.55 * (1.0 - 0.5 * w.x);
    float3 wm = float3(0.045, 0.055, 0.080) * (0.35 + w.y) * (0.25 + pow(max(cm, 0.0), 6.0)) * step(0.0, mond.y) * nacht; c = mix(c, wc + wm, w.x * 0.92); c += float3(1.0, 0.88, 0.70) * weich(0.99986, 0.99992, cs) * 9.0 * (1.0 - w.x * 0.9) * step(-0.02, sonne.y);
    // Dunst am Horizont geht nahtlos in die Ferne ueber
    c = mix(c, r.nebel.rgb + r.glut.rgb * pow(hin, 6.0) * 0.35, exp(-hoch * 26.0) * 0.85); return ausgabe(r, c, 1.0, e.pos.xy);
}
struct MarkeI { float4 ort; float4 farbe; float4 form; };  // Ort zur Kamera, Groesse; Farbe; Form 0 Pfeil, 1 Klammern, 2 Ring
struct MarkeAus { float4 pos [[position]]; float2 q; float4 farbe; float form; };
vertex MarkeAus vs_marke(uint vid [[vertex_id]], uint iid [[instance_id]], constant Rahmen& r [[buffer(0)]], const device MarkeI* m [[buffer(1)]]) { MarkeI i = m[iid]; MarkeAus a; a.q = float2(float(vid & 1) * 2.0 - 1.0, float(vid >> 1) * 2.0 - 1.0); a.farbe = i.farbe; a.form = i.form.x; a.pos = r.sicht * float4(i.ort.xyz + (r.rechts.xyz * a.q.x + r.hoch.xyz * a.q.y) * i.ort.w * 0.5, 1.0); return a; }
static float strecke(float2 p, float2 a, float2 b) { float2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
fragment float4 fs_marke(MarkeAus e [[stage_in]]) {
    float2 q = e.q; float d = 9.0, b = 0.055; if (e.form < 0.5) { d = min(strecke(q, float2(-0.40, 0.66), float2(0.0, 0.30)), strecke(q, float2(0.40, 0.66), float2(0.0, 0.30))); } else if (e.form < 1.5) { float2 p = abs(q); d = min(strecke(p, float2(0.70, 0.70), float2(0.28, 0.70)), strecke(p, float2(0.70, 0.70), float2(0.70, 0.28))); } else { d = min(abs(length(q) - 0.72), max(length(q) - 0.06, 0.0)); }
    float w = fwidth(d) + 0.004, in = weich(b + w, b - w, d), um = weich(b + 0.07 + w, b + 0.02, d); return float4(mix(float3(0.0), e.farbe.rgb, in), max(in, um * 0.5) * e.farbe.a);
}
