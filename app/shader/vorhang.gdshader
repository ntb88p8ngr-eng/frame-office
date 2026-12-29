shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
#include "gemeinsam.gdshaderinc"
// Kinovorhang: eine Hälfte, an der Seite festgemacht (UV.x = 0), rafft sich beim Öffnen zusammen. Der Saum schleppt etwas nach.

uniform float offen = 0.0;
uniform float schwung = 0.0;         // Geschwindigkeit beim Ziehen
uniform float seite = 1.0;
uniform vec2 mass = vec2(4.46, 4.43);
uniform vec2 schalter = vec2(1.0);
uniform vec3 schein = vec3(0.0);
varying vec3 n;
varying float hoch;
varying float falte;

const float FALTEN = 17.0;

float breite(float y) {
	return mix(mass.x, 0.66, clamp(offen - schwung * 0.07 * y * y, 0.0, 1.0));
}

void vertex() {
	float u = UV.x, y = UV.y;             // y: 0 oben, 1 unten
	float b = breite(y);
	float tief = mix(0.040, 0.115, offen) * (0.75 + 0.35 * y);
	float w = u * FALTEN * TAU + sin(u * 23.0) * 0.6 + y * 0.35 * sin(u * 11.0);
	float sway = sin(TIME * 0.55 + u * 5.0) * 0.010 * y * y;
	VERTEX = vec3(seite * (mass.x + 0.02 - u * b), -y * mass.y, sin(w) * tief + sway);
	float steil = cos(w) * tief * FALTEN * TAU / b;
	n = normalize(mat3(MODEL_MATRIX) * vec3(steil * seite, 0.0, 1.0));
	NORMAL = vec3(0.0, 0.0, 1.0);
	hoch = 1.0 - y;
	falte = sin(w) * 0.5 + 0.5;
}

void fragment() {
	vec3 m = normalize(n);
	float vorn = clamp(m.x, 0.0, 1.0);   // der Saal liegt in +x
	float schraeg = 0.35 + 0.65 * vorn;
	vec3 stoff = vec3(0.30, 0.018, 0.026) * mix(0.30, 1.0, falte);
	vec3 licht = vec3(0.42, 0.33, 0.24) * warm_staerke * schalter.x * schraeg * (0.55 + 0.45 * hoch)
		+ akzent_licht * schalter.y * (0.30 + 1.9 * exp(-hoch * 4.6)) * schraeg + schein * 0.02;
	// Samt: leuchtet am Rand der Falten auf
	float rand = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))) * vorn, 3.0);
	ALBEDO = tonwert(stoff * licht * (1.0 + 0.9 * rand));
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
