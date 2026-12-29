shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
#include "figur_werte.gdshaderinc"
// Bürofiguren: Eckfarbe mit Alpha als Maske für die Farbe der Person, Licht als Mittelwert des Raums


varying vec3 grund;
varying vec3 norm;
varying vec3 ort;
varying float glut;

void vertex() {
	grund = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), farbe, COLOR.a);
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	glut = step(1.5, UV.x);
}

void fragment() {
	vec3 n = normalize(norm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	float auf = n.y * 0.5 + 0.5;
	float boden = smoothstep(-0.1, 0.9, ort.y);
	vec3 l = licht_a * warm_staerke * (0.35 + 1.55 * auf) + licht_b * akzent_licht * (1.35 - 0.75 * auf) + licht_c * (0.8 + 0.8 * auf);
	l *= mix(0.62, 1.0, boden);
	float rand = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	vec3 h = normalize(v + vec3(0.2, 1.0, 0.1));
	float glanz = pow(max(dot(n, h), 0.0), 28.0) * 0.35;
	vec3 c = grund * l * 1.35 + (rand * 0.10 + glanz) * (licht_a * warm_staerke + licht_b * akzent_licht + licht_c);
	c = mix(c, (farbe * 1.6 + 0.25) * glimmen, glut);
	ALBEDO = tonwert(c);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
