shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Hand in Haut oder Handschuh mit Ärmel. Weiches Licht je Raum, das im Rot weiter um die Form läuft (Streulicht der Haut),
// nur breite, matte Glanzlichter: nichts, was in VR flimmert.
// COLOR: r Haut, g Nagel, b Ärmel, a Hemdrand. Textur: r Helligkeit, g Durchblutung, b Handschuh, a Glätte

uniform sampler2D haut : filter_linear_mipmap, repeat_disable;
uniform vec3 ton = vec3(0.60, 0.36, 0.25);
uniform vec3 blut = vec3(0.56, 0.20, 0.15);
uniform float handschuh = 0.0;
uniform vec3 leder = vec3(0.055, 0.058, 0.068);
uniform vec2 schalter = vec2(1.0);
instance uniform vec3 licht_a = vec3(0.30, 0.27, 0.23);
instance uniform vec3 licht_b = vec3(0.10);
instance uniform vec3 licht_c = vec3(0.035, 0.040, 0.060);
instance uniform vec3 zusatz = vec3(0.0);
varying vec3 norm;
varying vec4 teil;

void vertex() {
	teil = COLOR;
	VERTEX -= NORMAL * 0.0016 * COLOR.g * handschuh;     // unter dem Handschuh verschwinden die Nägel
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(norm);
	vec4 t = texture(haut, UV);
	float warm = warm_staerke * schalter.x;
	vec3 akzent = akzent_licht * schalter.y;

	vec3 f = ton * (t.r * 1.39);
	f = mix(f, blut * (t.r * 1.39) * (0.35 + 0.65 * dot(ton, vec3(1.0))), clamp((t.g - 0.22) * 0.62, 0.0, 0.55));
	float glatt = 0.18 + 0.30 * t.a;
	vec3 streu = vec3(0.62, 0.40, 0.32);
	// Handschuh
	vec3 g = leder * (0.35 + 1.45 * t.b);
	f = mix(f, g, handschuh);
	streu = mix(streu, vec3(0.30), handschuh);
	glatt = mix(glatt, 0.32 + 0.35 * t.b, handschuh);
	// Nagel: etwas rosiger und heller, vorn ein heller Rand, hinten der Halbmond
	vec2 q = UV * 2.0 - 1.0;
	vec3 na = mix(ton, vec3(0.78, 0.50, 0.43), 0.42) * 1.10;
	na = mix(na, vec3(0.80, 0.72, 0.64), smoothstep(0.80, 0.93, q.y) * 0.75);
	na = mix(na, na * 1.22, smoothstep(0.42, 0.30, length(vec2(q.x * 0.75, q.y + 1.0))));
	na *= 1.0 - 0.22 * smoothstep(0.78, 1.0, abs(q.x));
	f = mix(f, na, teil.g * (1.0 - handschuh));
	glatt = mix(glatt, 0.62, teil.g * (1.0 - handschuh));
	// Ärmel und Hemd
	f = mix(f, vec3(0.030, 0.034, 0.046), teil.b);
	f = mix(f, vec3(0.56, 0.56, 0.57), teil.a);
	float stoff = max(teil.b, teil.a);
	streu = mix(streu, vec3(0.35), stoff);
	glatt *= 1.0 - 0.85 * stoff;

	const vec3 lampe = vec3(0.12, 0.97, 0.20);
	float auf = dot(n, lampe);
	vec3 d = clamp((vec3(auf) + streu) / (1.0 + streu), 0.0, 1.0);
	float oben = n.y * 0.5 + 0.5;
	vec3 licht = licht_a * warm * (0.30 + 1.05 * d) + licht_b * akzent * mix(1.05, 0.75, oben) + licht_c * (0.8 + 0.9 * oben) + zusatz;
	// Glanz hängt nur an der Hand, nicht am Kopf: nichts wandert beim Umsehen
	float gl = pow(max(auf, 0.0), mix(3.0, 12.0, glatt)) * glatt * 0.11;
	vec3 c = f * licht + (licht_a * warm + licht_b * akzent + licht_c * 1.5) * gl;
	ALBEDO = tonwert(c);
}
