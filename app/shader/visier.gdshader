shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
#include "figur_werte.gdshaderinc"
// Gesicht der Bürofiguren: leuchtende Augen auf dunklem Glas


varying vec3 norm;
varying vec3 ort;

void vertex() {
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float kasten(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float strecke(vec2 p, vec2 a, vec2 b) {
	vec2 u = p - a, w = b - a;
	return length(u - w * clamp(dot(u, w) / dot(w, w), 0.0, 1.0));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.61, 1.0);       // Höhe -0,5 bis 0,5
	p.y = -p.y;
	float t = TIME + zeit * 17.0;
	float lid = smoothstep(0.008, 0.022, abs(fract(t * 0.23) - 0.5));
	float d = 1.0;
	vec2 q = p - blick * vec2(0.10, 0.07);
	for (float s = -1.0; s < 2.0; s += 2.0) {
		vec2 a = q - vec2(s * 0.27, 0.02);
		if (miene < 0.5 || miene > 4.5) {
			d = min(d, kasten(a, vec2(0.075, max(0.135 * lid, 0.014)), 0.06 * max(lid, 0.2)));
		} else if (miene < 1.5) {
			d = min(d, max(abs(length(a + vec2(0.0, 0.06)) - 0.095) - 0.026, -a.y - 0.05));
		} else if (miene < 2.5) {
			d = min(d, kasten(a - vec2(0.03, 0.05), vec2(0.072, max(0.085 * lid, 0.014)), 0.05 * max(lid, 0.2)));
		} else if (miene < 3.5) {
			d = min(d, kasten(a - vec2(0.0, s * 0.02), vec2(0.080, max((0.15 - s * 0.03) * lid, 0.014)), 0.07 * max(lid, 0.2)));
			d = min(d, strecke(a, vec2(-0.08, 0.20 - s * 0.03), vec2(0.08, 0.20 + s * 0.03)) - 0.018);
		} else {
			d = min(d, strecke(a, vec2(-0.08, -0.02), vec2(0.08, -0.02)) - 0.016);
		}
	}
	if (miene > 4.5) {
		float m = 0.02 + 0.055 * abs(sin(t * 9.0) * sin(t * 5.3 + 1.0));
		d = min(d, kasten(p - vec2(0.0, -0.27), vec2(0.085, m), min(m, 0.04)));
	} else if (miene > 1.5 && miene < 2.5) {
		for (float i = 0.0; i < 3.0; i++) {
			d = min(d, length(p - vec2(-0.09 + i * 0.09, -0.27)) - 0.012 - 0.018 * max(sin(t * 4.0 - i * 0.9), 0.0));
		}
	}
	float w = fwidth(d) + 0.004;
	float an = smoothstep(w, -w, d);
	float schein = exp(-max(d, 0.0) * 14.0) * 0.16;
	vec3 n = normalize(norm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	float rand = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	vec3 umgebung = licht_a * warm_staerke + licht_b * akzent_licht + licht_c;
	float zeilen = 0.92 + 0.08 * sin(UV.y * 260.0) * (1.0 - smoothstep(0.002, 0.008, fwidth(UV.y)));
	vec3 leucht = mix(vec3(1.0), farbe * 1.5, 0.55) * 2.6 * zeilen;
	vec3 c = vec3(0.006) + umgebung * (0.03 + rand * 0.7 + 0.25 * smoothstep(0.35, 0.8, n.y));
	ALBEDO = tonwert(mix(c, leucht, an) + farbe * schein);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
