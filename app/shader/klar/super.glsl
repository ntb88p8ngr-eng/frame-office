#[compute]
#version 450
// Legt das neue Bild passgenau auf alle vorigen. Weil der Kopf nie ganz still hält, sieht jeder Sensorpunkt jedes Mal
// eine etwas andere Stelle: zusammen ergibt das feinere Einzelheiten und viel weniger Rauschen, als ein Bild allein hat.
layout(local_size_x = 8, local_size_y = 8) in;
#include "kern.glslinc"
layout(set = 0, binding = 2) uniform sampler2D roh;
layout(set = 0, binding = 3) uniform sampler2D alt;
layout(set = 0, binding = 4) uniform sampler2D tiefe;
layout(rg16f, set = 0, binding = 5) uniform restrict writeonly image2D aus;
layout(push_constant) uniform P { int kamera; int a; int b; int c; } p;

vec2 weich(sampler2D s, vec2 uv, vec2 g) {      // Catmull-Rom mit fünf Abfragen
	vec2 q = uv * g, m = floor(q - 0.5) + 0.5, f = q - m;
	vec2 a = f * (-0.5 + f * (1.0 - 0.5 * f)), b = 1.0 + f * f * (-2.5 + 1.5 * f), c = f * (0.5 + f * (2.0 - 1.5 * f)), d = f * f * (-0.5 + 0.5 * f);
	vec2 bc = b + c, t = (m + c / bc) / g, l = (m - 1.0) / g, r = (m + 2.0) / g;
	vec3 e = vec3(textureLod(s, vec2(t.x, l.y), 0.0).rg, 1) * bc.x * a.y + vec3(textureLod(s, vec2(l.x, t.y), 0.0).rg, 1) * a.x * bc.y
		+ vec3(textureLod(s, t, 0.0).rg, 1) * bc.x * bc.y + vec3(textureLod(s, vec2(r.x, t.y), 0.0).rg, 1) * d.x * bc.y
		+ vec3(textureLod(s, vec2(t.x, r.y), 0.0).rg, 1) * bc.x * d.y;
	return e.xy / e.z;
}

void main() {
	ivec2 z = ivec2(gl_GlobalInvocationID.xy), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	int c = p.kamera;
	vec2 px = (vec2(z) + 0.5) / w.stand.x;
	vec4 r = strahl(c, px);
	vec3 o = w.kam[c].kopf_aus_kamera[3].xyz;
	vec2 u = karte(r.xyz);
	if (r.w > 1.52 || any(lessThan(u, vec2(-0.03))) || any(greaterThan(u, vec2(1.03)))) { imageStore(aus, z, vec4(0)); return; }
	float iw = textureLod(tiefe, u, 0.0).r;
	vec3 q = o + r.xyz * (1.0 / iw - dot(o, r.xyz));
	iw = textureLod(tiefe, karte(q), 0.0).r;
	q = o + r.xyz * (1.0 / iw - dot(o, r.xyz));
	// Neues Bild: die neun nächsten Sensorpunkte, der nächste zählt am meisten
	ivec2 m = ivec2(floor(px)), gr = textureSize(roh, 0) - 1;
	float s = 0.0, n = 0.0, nah = 0.0, e = 0.0, v = 0.0, lo = 9.0, ho = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		float a = sqrt(texelFetch(roh, clamp(m + ivec2(x, y), ivec2(0), gr), 0).r);
		vec2 d = vec2(m + ivec2(x, y)) + 0.5 - px;
		float k = exp(-dot(d, d) * 2.9);
		s += a * k; n += k; nah = max(nah, k);
		e += a; v += a * a; lo = min(lo, a); ho = max(ho, a);
	}
	float neu = s / n;
	e /= 9.0;
	float rausch = lage.licht[c].y, streu = sqrt(max(v / 9.0 - e * e, 0.0) + rausch);
	vec4 d = lage.dreh[c];
	vec3 b = abbilden(c, dreh_klein(d.xyz, (w.alt_aus_neu[c] * vec4(q, 1.0)).xyz));
	vec2 t = b.xy / w.kam[c].mass.xy;
	float wert = neu, zahl = nah;
	if (w.stand.y < 0.5 && b.z < 1.5 && all(greaterThan(t, vec2(0.003))) && all(lessThan(t, vec2(0.997)))) {
		vec2 h = weich(alt, t, vec2(g));
		if (h.y > 0.05) {
			h.x *= d.w;
			// Passt das Gemerkte noch? Feines darf über die Nachbarn hinausragen, Fremdes (etwas hat sich bewegt) nicht.
			float sp = 2.2 * sqrt(rausch), weit = 1.35 * streu + sp;
			float mi = min(lo - sp * 0.4, e - weit), ma = max(ho + sp * 0.4, e + weit);
			float f = clamp(h.x, mi, ma);
			float ab = abs(neu - h.x) / (streu + sp);
			float treu = exp(-abs(h.x - f) / (0.35 * sp + 0.01)) * mix(1.0, 0.55, smoothstep(1.0, 2.2, ab));
			float alt_n = min(h.y * treu, w.regler.w);
			wert = (f * alt_n + neu * nah) / (alt_n + nah);
			zahl = alt_n + nah;
		}
	}
	imageStore(aus, z, vec4(wert, zahl, 0, 0));
}
