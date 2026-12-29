shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
#include "figur_werte.gdshaderinc"
// Gesicht der Menschen: schlicht gezeichnet auf Hautton, gleiches Licht wie der Körper

uniform vec3 haut = vec3(0.62, 0.38, 0.25);
uniform vec3 haar = vec3(0.075, 0.034, 0.014);

varying vec3 norm;
varying vec3 ort;

void vertex() {
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float oval(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

float bogen(vec2 p, float breit, float hoch, float dick) {
	float y = hoch * (1.0 - (p.x * p.x) / (breit * breit));
	float a = abs(p.y - y) - dick * (1.0 - 0.5 * abs(p.x) / breit);
	return max(a, abs(p.x) - breit);
}

float deck(float d) {
	float w = max(fwidth(d), 0.0002);
	return smoothstep(w, -w, d);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 0.184, (0.5 - UV.y) * 0.156);
	float t = TIME + zeit * 17.0;
	float lid = smoothstep(0.008, 0.022, abs(fract(t * 0.23) - 0.5));
	bool froh = miene > 0.5 && miene < 1.5;
	bool denkt = miene > 1.5 && miene < 2.5;
	bool fragt = miene > 2.5 && miene < 3.5;
	bool schlaeft = miene > 3.5 && miene < 4.5;
	bool spricht = miene > 4.5;
	vec3 g = haut;
	float s = p.x < 0.0 ? -1.0 : 1.0;
	vec2 a = vec2(abs(p.x) - 0.040, p.y - 0.006);
	// Wangen
	g = mix(g, haut * vec3(1.18, 0.80, 0.76), 0.55 * exp(-pow(length((vec2(abs(p.x) - 0.052, p.y + 0.026)) * vec2(48.0, 62.0)), 2.0)));
	vec2 b = blick * vec2(0.004, 0.003) + (denkt ? vec2(0.003, 0.004) : vec2(0.0));
	vec3 dunkel = vec3(0.012, 0.009, 0.008);
	if (schlaeft || froh) {
		g = mix(g, dunkel, deck(bogen(a + vec2(0.0, schlaeft ? 0.002 : 0.004), 0.0125, schlaeft ? -0.004 : 0.008, 0.0017)));
	} else {
		float o = max(lid, 0.10);
		g = mix(g, vec3(0.78, 0.76, 0.73), deck(oval(a, vec2(0.0150, 0.0140 * o))));
		vec2 q = vec2(p.x - s * 0.040, a.y) - b;
		float iris = max(oval(q, vec2(0.0102, 0.0118)), oval(a, vec2(0.0150, 0.0140 * o)));
		g = mix(g, dunkel, deck(iris));
		g = mix(g, vec3(1.0), deck(length(q - vec2(-0.0028, 0.0036)) - 0.0019) * lid);
		g = mix(g, dunkel, deck(bogen(a - vec2(0.0, -0.0010), 0.0165, 0.0150 * o, 0.0015)));
	}
	// Brauen
	float heb = fragt ? 0.006 * s + 0.004 : denkt ? 0.002 : froh ? 0.003 : 0.0;
	g = mix(g, haar * 0.9, deck(bogen(vec2(a.x, a.y - 0.0225 - heb), 0.0165, 0.0045, 0.0026)));
	// Mund
	vec2 m = p + vec2(0.0, 0.0470);
	if (spricht) {
		float w = 0.0020 + 0.0075 * abs(sin(t * 9.0) * sin(t * 5.3 + 1.0));
		g = mix(g, vec3(0.10, 0.018, 0.018), deck(oval(m, vec2(0.0125, w))));
	} else {
		float h = froh ? -0.0110 : schlaeft ? 0.0 : fragt ? -0.0010 : -0.0052;
		g = mix(g, haut * vec3(0.42, 0.22, 0.20), deck(bogen(m + vec2(0.0, h), froh ? 0.0250 : 0.0185, h, 0.0021)));
	}
	vec3 n = normalize(norm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	float auf = n.y * 0.5 + 0.5;
	vec3 l = licht_a * warm_staerke * (0.35 + 1.55 * auf) + licht_b * akzent_licht * (1.35 - 0.75 * auf) + licht_c * (0.8 + 0.8 * auf);
	float rand = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	float glanz = pow(max(dot(n, normalize(v + vec3(0.2, 1.0, 0.1))), 0.0), 28.0) * 0.12;
	ALBEDO = tonwert(g * l * 1.35 + (rand * 0.10 + glanz) * (licht_a * warm_staerke + licht_b * akzent_licht + licht_c));
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
