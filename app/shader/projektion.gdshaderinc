#include "res://shader/gemeinsam.gdshaderinc"
// Projizierte 3D-Modelle: eigenes, ruhiges Studiolicht statt Raumlicht, damit man Form und Farben beurteilen kann.

uniform vec4 farbe = vec4(0.8, 0.8, 0.8, 1.0);
uniform float metall = 0.0;
uniform float rauheit = 0.6;
uniform vec3 leuchten = vec3(0.0);
uniform float ecken = 0.0;             // Eckfarben mitnehmen
uniform vec4 uv_mass = vec4(1.0, 1.0, 0.0, 0.0);
uniform float schnitt = -1.0;          // Aufbau von unten nach oben, 0 bis 1; -1: ganz da
uniform float hoehe = 1.0;
uniform float normalkraft = 0.0;
uniform sampler2D farbbild : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D rauhbild : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D leuchtbild : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D normalbild : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 ort;
varying vec3 norm;
varying vec3 tang;
varying vec3 bita;
varying float oben;                    // Höhe über dem Boden der Projektion

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mat3 m = mat3(MODEL_MATRIX);
	norm = normalize(m * NORMAL);
	tang = normalize(m * TANGENT + vec3(1e-6));
	bita = normalize(m * BINORMAL + vec3(1e-6));
	UV = UV * uv_mass.xy + uv_mass.zw;
}

uniform float boden = 0.15;            // Welthöhe der Standfläche

float ggx(float nh, float a) {
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (3.14159 * d * d);
}

void fragment() {
	float h = (ort.y - boden) / hoehe;
	float kante = 0.0;
	if (schnitt >= 0.0) {
		if (h > schnitt * 1.05) discard;
		kante = smoothstep(schnitt * 1.05 - 0.05, schnitt * 1.05, h);
	}
	vec3 n = normalize(norm);
	if (!FRONT_FACING) n = -n;
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	vec4 f = farbe * texture(farbbild, UV);
	f.rgb *= mix(vec3(1.0), pow(COLOR.rgb, vec3(2.2)), ecken);
#if defined(GITTER)
	ALBEDO = mix(vec3(0.10, 0.55, 0.85), f.rgb, 0.45) * (0.5 + 0.5 * max(dot(n, v), 0.0)) + kante * vec3(0.4, 0.9, 1.4);
#elif defined(HOLO)
	float nv = abs(dot(n, v));
	float zeile = 0.72 + 0.28 * sin(ort.y * 520.0 - TIME * 5.0) * clamp(1.6 - length(VERTEX) * 0.28, 0.0, 1.0);
	float lauf = smoothstep(0.985, 1.0, sin(h * 5.0 - TIME * 1.3));
	vec3 ton = mix(vec3(0.10, 0.55, 0.95), vec3(0.45, 0.90, 1.0), pow(1.0 - nv, 2.0));
	float hell = dot(f.rgb, vec3(0.3, 0.6, 0.1));
	ALBEDO = ton * (0.05 + 0.22 * hell + 1.05 * pow(1.0 - nv, 2.4)) * zeile + ton * lauf * 0.25 + kante * vec3(0.4, 0.9, 1.4);
#else
#if defined(LOCH)
	if (f.a < 0.5) discard;
#endif
	if (normalkraft > 0.0) {
		vec3 t = texture(normalbild, UV).xyz * 2.0 - 1.0;
		t.xy *= normalkraft;
		n = normalize(normalize(tang) * t.x + normalize(bita) * t.y + n * max(t.z, 0.05));
	}
	vec3 r = texture(rauhbild, UV).rgb;
	float me = clamp(metall * r.b, 0.0, 1.0);
	float ra = clamp(rauheit * r.g, 0.09, 1.0);
	// Führungslicht vorn links oben, weiches Gegenlicht, Aufhellung vom Boden
	vec3 l1 = normalize(vec3(-0.75, 0.95, 0.30)), l2 = normalize(vec3(0.80, 0.35, -0.55)), l3 = normalize(vec3(0.15, 0.25, 0.95));
	vec3 c1 = vec3(1.00, 0.95, 0.88) * 1.55, c2 = vec3(0.55, 0.70, 1.00) * 0.62, c3 = vec3(0.85, 0.80, 0.78) * 0.40;
	vec3 rund = mix(vec3(0.10, 0.10, 0.12), vec3(0.40, 0.44, 0.52), n.y * 0.5 + 0.5);
	vec3 diff = rund + c1 * max(dot(n, l1), 0.0) + c2 * max(dot(n, l2) * 0.8 + 0.2, 0.0) + c3 * max(dot(n, l3) * 0.7 + 0.3, 0.0);
	float a = max(ra * ra, 0.02);
	float nv = max(dot(n, v), 0.0);
	vec3 f0 = mix(vec3(0.04), f.rgb, me);
	vec3 fr = f0 + (max(vec3(1.0 - ra), f0) - f0) * pow(1.0 - nv, 5.0);
	float g = 0.25 / mix(0.35, 1.0, ra);
	vec3 glanz = c1 * ggx(max(dot(n, normalize(l1 + v)), 0.0), a) * max(dot(n, l1), 0.0) * g + c2 * ggx(max(dot(n, normalize(l2 + v)), 0.0), a) * max(dot(n, l2), 0.0) * g;
	glanz = min(glanz, vec3(6.0));
	// Umgebung für Metall und Lack: heller Himmel, dunkler Horizont, zwei weiche Lichtwannen
	vec3 re = reflect(-v, n);
	float weich = mix(0.10, 0.9, ra);
	vec3 um = mix(vec3(0.07, 0.07, 0.09), vec3(0.62, 0.68, 0.80), smoothstep(-0.35 - weich, 0.75 + weich, re.y));
	um += vec3(1.0, 0.96, 0.9) * 0.9 * (1.0 - 0.75 * ra) * smoothstep(0.25 + weich * 0.6, 0.0, abs(dot(re, l1) - 0.86));
	vec3 c = f.rgb * (1.0 - me) * diff * 0.62 + glanz * fr + um * fr * mix(1.0, 0.55, ra);
	c += leuchten * texture(leuchtbild, UV).rgb * 1.6;
	c = c / (1.0 + max(max(c.r, max(c.g, c.b)) - 0.85, 0.0) * 0.55);      // Lichter weich auslaufen lassen
	ALBEDO = c + kante * vec3(0.4, 0.9, 1.4);
#if defined(GLAS)
	ALPHA = clamp(max(f.a, dot(glanz * fr, vec3(0.33)) + pow(1.0 - nv, 3.0) * 0.5) + kante, 0.0, 1.0);
#endif
#endif
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
