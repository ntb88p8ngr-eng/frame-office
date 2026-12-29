shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Außenwand des eigenen Hochhauses. Hinter jedem Fenster liegt ein gerechneter Raum mit Tiefe, ohne ein einziges Dreieck mehr.
// UV: Meter ab der Hausecke, Höhe über dem Fußboden der Etage. UV2.x: Meter bis zur nächsten Hausecke.

uniform sampler2D stadt : source_color, filter_linear_mipmap, repeat_enable;

const float ETAGE = 3.9;
const float LICHT = 3.30;      // Unterkante der Decke
const float BREIT = 3.6;       // ein Raum, zwei Scheiben
const float TIEF = 5.2;

varying vec3 blick;            // im Raum hinter der Scheibe: rechts, oben, hinein
varying vec3 norm;
varying vec3 ort;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 v = ort - CAMERA_POSITION_WORLD;
	blick = vec3(dot(v, cross(vec3(0.0, 1.0, 0.0), norm)), v.y, -dot(v, norm));
}

float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float streifen(float x, float von, float bis, float b) {
	return clamp((x - von) / b + 0.5, 0.0, 1.0) * clamp((bis - x) / b + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 b = max(fwidth(UV), vec2(1e-4));
	vec2 n = floor(vec2(UV.x / BREIT, UV.y / ETAGE));
	vec2 p = UV - n * vec2(BREIT, ETAGE);
	vec2 haus = n + round(norm.xz * 7.0);

	// Rahmen: schmale Pfosten, breite an den Raumgrenzen, geschlossenes Band vor der Decke, Hausecken voll
	float halb = mod(p.x, BREIT * 0.5);
	float pfosten = streifen(halb, 0.035, BREIT * 0.5 - 0.035, b.x) * streifen(p.x, 0.07, BREIT - 0.07, b.x);
	float scheibe = pfosten * streifen(p.y, 0.10, LICHT, b.y) * clamp((min(UV.x, UV2.x) - 0.45) / b.x + 0.5, 0.0, 1.0);

	// Der Raum dahinter: Strahl gegen Decke, Boden, Seiten und Rückwand
	vec3 d = normalize(blick);
	d.z = max(d.z, 0.02);
	vec3 weg = vec3(((d.x > 0.0 ? BREIT : 0.0) - p.x) / (abs(d.x) < 1e-3 ? 1e-3 : d.x), ((d.y > 0.0 ? LICHT : 0.0) - p.y) / (abs(d.y) < 1e-3 ? 1e-3 : d.y), TIEF / d.z);
	float t = min(min(abs(weg.x), abs(weg.y)), weg.z);
	vec3 q = vec3(p, 0.0) + d * t;
	float eigen = n.y == 0.0 ? 1.0 : 0.0;
	float an = max(step(0.42, zufall(haus)), eigen);
	vec3 lampe = mix(vec3(1.0, 0.66, 0.36), vec3(0.78, 0.86, 1.0), step(0.78, zufall(haus + 7.0))) * mix(0.35, 1.0, zufall(haus + 3.0));
	vec3 farbe = mix(vec3(0.16, 0.13, 0.11), vec3(0.24, 0.23, 0.22), zufall(haus + 11.0));
	float hell = 0.55 + 0.45 * q.y / LICHT;
	vec3 flaeche;
	float weich = max(b.x, b.y) * 1.5 * (1.0 + t);
	if (t == abs(weg.y)) {
		// Decke mit zwei Leuchtbändern, Boden
		float band = d.y > 0.0 ? streifen(abs(q.x - BREIT * 0.5), 0.72, 0.84, weich) * streifen(q.z, 0.8, TIEF - 0.8, weich) : 0.0;
		flaeche = d.y > 0.0 ? farbe * 0.35 + band * 5.0 : vec3(0.10, 0.075, 0.055) * (0.5 + 0.5 * smoothstep(0.0, 2.5, q.z));
	} else if (t == weg.z) {
		// Rückwand mit Regal oder Bild
		float regal = streifen(fract(q.y / 0.42), 0.12, 1.0, weich / 0.42) * streifen(q.x, 0.5, 2.3, weich) * streifen(q.y, 0.05, 2.3, weich);
		float buch = zufall(vec2(floor(q.x * 11.0), floor(q.y / 0.42)) + haus);
		float art = zufall(haus + 5.0);
		flaeche = farbe * hell;
		flaeche = mix(flaeche, vec3(0.30, 0.17, 0.09) * mix(0.25, 1.0, mix(buch, 0.5, clamp(weich * 8.0, 0.0, 1.0))), regal * step(0.45, art));
		flaeche = mix(flaeche, vec3(0.45, 0.22, 0.10) + 0.25 * art, (1.0 - step(0.45, art)) * streifen(q.x, 1.0, 2.6, weich) * streifen(q.y, 1.0, 2.1, weich));
	} else {
		flaeche = farbe * hell * (0.75 + 0.25 * q.z / TIEF);
	}
	// Tisch als dunkle Kante vor dem Licht
	float bis_tisch = 1.7 / d.z;
	vec3 tisch = vec3(p, 0.0) + d * bis_tisch;
	if (bis_tisch < t) {
		flaeche = mix(flaeche, vec3(0.035, 0.024, 0.018), streifen(tisch.x, 0.7, 2.7, weich) * streifen(tisch.y, 0.68, 0.76, weich));
	}
	vec3 innen = flaeche * lampe * mix(0.006, 0.62, an);
	// Rollo, manchmal ein Stück heruntergelassen
	float rollo = LICHT - 1.7 * max(0.0, zufall(haus + floor(p.x / (BREIT * 0.5)) * 3.0 + 19.0) - 0.55) / 0.45;
	innen = mix(innen, vec3(0.16, 0.13, 0.10) * lampe * mix(0.02, 0.5, an), clamp((p.y - rollo) / b.y + 0.5, 0.0, 1.0));

	// Ruhiger Himmel im Glas: eine Farbe je Hausseite, streifend stärker
	vec3 himmel = dekodieren(pow(textureLod(stadt, richtung_uv(normalize(vec3(norm.x, 0.25, norm.z))), 7.0).rgb, vec3(0.45454545)));
	float streif = pow(1.0 - clamp(d.z, 0.0, 1.0), 4.0);
	vec3 glas = innen * (1.0 - 0.5 * streif) + himmel * (0.012 + 0.20 * streif);

	// Blech: Band vor den Decken mit feiner Lichtlinie, senkrechte Stöße
	float stoss = 1.0 - 0.6 * (1.0 - streifen(mod(UV.x, BREIT * 0.5), 0.006, BREIT * 0.5 - 0.006, b.x));
	vec3 blech = himmel * mix(0.016, 0.034, clamp((p.y - LICHT) / (ETAGE - LICHT), 0.0, 1.0)) * stoss + vec3(0.0025, 0.0025, 0.003);
	blech += vec3(1.0, 0.62, 0.30) * 0.35 * streifen(p.y, LICHT + 0.02, LICHT + 0.045, max(b.y, 0.012)) * 0.6;
	vec3 farbe_aus = tonwert(mix(blech, glas, scheibe));
	// Tief unten geht das Haus im Dunst der Stadt auf
	vec3 r = normalize(ort - CAMERA_POSITION_WORLD);
	float tief = smoothstep(-45.0, -125.0, ort.y);
	if (tief > 0.0) {
		vec3 e = pow(textureLod(stadt, richtung_uv(r), max(ruhige_stufe(dFdx(r), dFdy(r), textureSize(stadt, 0).x) + 0.4, 0.0)).rgb, vec3(0.45454545));
		farbe_aus = mix(farbe_aus, tonwert(dekodieren(e)), tief);
	}
	ALBEDO = farbe_aus;
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
