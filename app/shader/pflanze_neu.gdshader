shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
#include "gemeinsam.gdshaderinc"
// Pflanzen: Blattbild aus dem Atlas, Licht je Raum, durchscheinende Blätter, leichter Luftzug. Ohne Spiegelungen.
// COLOR.rgb Tönung, COLOR.a wie offen die Stelle liegt; UV2.x Beweglichkeit, UV2.y 1 = Blatt

uniform sampler2D blaetter : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 schalter = vec2(1.0);
uniform vec3 stadt_richtung = vec3(-0.9, 0.25, -0.35);
instance uniform vec3 licht_a : instance_index(0) = vec3(0.30, 0.27, 0.23);
instance uniform vec3 licht_b : instance_index(1) = vec3(0.10);
instance uniform vec3 licht_c : instance_index(2) = vec3(0.035, 0.040, 0.060);
instance uniform float eigen : instance_index(3) = 0.0;
// Platz der Pflanze, gemessen vom Fuß entlang der Weltachsen (blender/pflanzen_platz.py): Vor Wand, Glas und Möbeln biegen sich
// die Blätter, statt hindurchzuragen.
instance uniform vec4 grenze_seite : instance_index(4) = vec4(99.0);   // x-, x+, z-, z+
instance uniform vec3 grenze_hoch : instance_index(5) = vec3(99.0, 99.0, 0.0);   // y-, y+, wie sehr sich Gestauchtes nach oben biegt
instance uniform vec4 topf : instance_index(6) = vec4(0.0);            // Brettkante (x, z), Halbmesser des Topfs, Höhe seines Rands

varying vec3 norm;
varying vec4 toen;

// Bis zur halben Grenze unverändert, dahinter sanft gestaucht, nie weiter als die Grenze
float weich(float u, float w) {
	float a = 0.5 * w;
	return u > a ? a + (w - a) * (1.0 - exp(-(u - a) / max(w - a, 0.0001))) : u;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = UV2.x * 0.006 / max(length(MODEL_MATRIX[0].xyz), 0.05);
	float t = TIME + eigen * 9.0;
	VERTEX.x += (sin(t * 0.9 + w.z * 3.0 + w.x) + 0.35 * sin(t * 2.3 + w.y * 7.0)) * k;
	VERTEX.z += cos(t * 0.7 + w.x * 3.0) * k;
	VERTEX.y += sin(t * 1.3 + w.x * 5.0 + w.z * 4.0) * k * 0.5;
	if (min(min(grenze_seite.x, grenze_seite.y), min(grenze_seite.z, grenze_seite.w)) < 90.0 || min(grenze_hoch.x, grenze_hoch.y) < 90.0 || topf != vec4(0.0)) {
		mat3 m = mat3(MODEL_MATRIX);
		vec3 o = m * VERTEX;
		float unten = 1.0 - smoothstep(-0.035, -0.004, o.y);
		float kante = length(topf.xy);
		if (kante > 0.0) {                                    // Hängendes geht erst über die Brettkante
			vec2 e = topf.xy / kante;
			o.xz += e * max(kante - dot(o.xz, e), 0.0) * unten;
		}
		if (topf.z > 0.0) {                                   // Blätter gehen über den Topfrand, nicht durch die Wand
			float r = max(length(o.xz), 0.001);
			bool haengt = topf.w < 0.03 || kante > 0.0;
			if (haengt) {
				float f = min(1.0 + (max((topf.z + 0.02) / r, 1.0) - 1.0) * unten, 60.0);
				o.xz *= f;
				r *= f;
			}
			if (r > 0.45 * topf.z && !(haengt && r >= topf.z + 0.012)) {
				o.y = max(o.y, (topf.w + 0.010) * smoothstep(0.45 * topf.z, 0.90 * topf.z, r) - 3.0 * max(r - topf.z - 0.012, 0.0));
			}
		}
		vec2 vor = abs(o.xz);
		vec2 neu = vec2(weich(vor.x, o.x < 0.0 ? grenze_seite.x : grenze_seite.y), weich(vor.y, o.z < 0.0 ? grenze_seite.z : grenze_seite.w));
		o.y += grenze_hoch.z * (vor.x - neu.x + vor.y - neu.y);
		o.xz = sign(o.xz) * neu;
		o.y = o.y < 0.0 ? -weich(-o.y, grenze_hoch.x) : weich(o.y, grenze_hoch.y);
		VERTEX = transpose(m) * o / dot(m[0], m[0]);          // Drehung und gleichmäßige Größe zurück
	}
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	toen = COLOR;
}

void fragment() {
	vec3 n = normalize(norm) * (FRONT_FACING || UV2.y < 0.5 ? 1.0 : -1.0);
	vec3 f = texture(blaetter, UV).rgb * toen.rgb * 1.35;
	float offen = toen.a;
	float oben = n.y * 0.5 + 0.5;
	float stadt = clamp(dot(n, stadt_richtung) * 0.5 + 0.5, 0.0, 1.0);
	float durch = UV2.y * 0.45;                         // Licht von hinten durch das Blatt
	vec3 a = licht_a * warm_staerke * schalter.x * (mix(0.22, 1.30, oben * oben) + durch * (1.0 - oben));
	vec3 b = licht_b * akzent_licht * schalter.y * mix(0.9, 0.6, oben);
	vec3 c = licht_c * (0.35 + 1.5 * stadt * stadt + durch * (1.0 - stadt));
	vec3 licht = (a + b + c) * mix(0.18, 1.0, offen);
	// durchscheinendes Licht ist gelbgrün
	vec3 farbe = mix(f, f * vec3(1.25, 1.15, 0.6), durch * (1.0 - oben));
	ALBEDO = tonwert(farbe * licht * 1.9);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
