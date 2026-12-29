shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Knetfiguren und Trommel im Studio: einfache Beleuchtung von oben, Farbe je Teil
uniform vec2 schalter = vec2(1.0);
varying vec3 farbe;
varying vec3 n;

void vertex() {
	farbe = pow(COLOR.rgb, vec3(2.2));
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 m = normalize(n);
	float oben = m.y * 0.5 + 0.5;
	float vorn = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 licht = vec3(0.62, 0.52, 0.42) * warm_staerke * schalter.x * mix(0.35, 1.25, oben) + akzent_licht * schalter.y * 0.10 * (1.0 - oben) + vec3(0.035, 0.04, 0.06) * (0.4 + oben);
	ALBEDO = tonwert(farbe * licht * (0.72 + 0.28 * vorn));
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
