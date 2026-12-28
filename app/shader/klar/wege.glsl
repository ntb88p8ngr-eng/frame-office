#[compute]
#version 450
// Sucht entlang ganzer Zeilen und Spalten den stimmigsten Verlauf der Abstände: Flächen bleiben glatt, Kanten dürfen springen.
// Ein Aufruf rechnet eine ganze Linie, vier Durchgänge zählen zusammen.
layout(local_size_x = 8) in;
#include "kern.glslinc"
layout(rgba16f, set = 0, binding = 2) uniform restrict readonly image3D ein;
layout(rgba16f, set = 0, binding = 3) uniform restrict image3D aus;
layout(set = 0, binding = 4) uniform sampler2D vorher;
layout(set = 0, binding = 5) uniform sampler2D hell;
layout(push_constant) uniform P { int gang; int a; int b; int c; } p;
const int N = 32;

void main() {
	ivec3 g = imageSize(ein);
	int linie = int(gl_GlobalInvocationID.x);
	bool quer = p.gang < 2;
	int lang = quer ? g.x : g.y;
	if (linie >= (quer ? g.y : g.x)) return;
	float alt[N], neu[N];
	float klein = 0.0, h0 = 0.0;
	for (int s = 0; s < lang; s++) {
		int t = (p.gang & 1) == 0 ? s : lang - 1 - s;
		ivec2 z = quer ? ivec2(t, linie) : ivec2(linie, t);
		vec3 d = richtung((vec2(z) + 0.5) / vec2(g.xy));
		// Sanfte Vorliebe: der Boden, was eben noch galt, sonst Zimmergröße
		float vor = 0.45, k = 0.030, unten = -dot(w.boden.xyz, d);
		if (w.boden.w > 0.2 && unten > 0.05) vor = max(unten / w.boden.w, 0.3);
		if (w.stand.y < 0.5) {
			vec2 u = karte((w.tiefe_alt_aus_neu * vec4(d / 0.7, 1.0)).xyz);
			if (all(greaterThan(u, vec2(0.0))) && all(lessThan(u, vec2(1.0)))) { vec2 a = textureLod(vorher, u, 0.0).rg; float s = smoothstep(0.35, 0.8, a.g); vor = mix(vor, a.r, s); k += 0.025 * s; }
		}
		vec3 l = abbilden(0, d * 1.2);
		float h = textureLod(hell, l.xy / w.kam[0].mass.xy, 0.0).r;
		float sprung = max(0.75 / (1.0 + 10.0 * abs(h - h0)), 0.24);      // wo sich die Helligkeit ändert, endet eher auch ein Ding
		h0 = h;
		float m = 1e9;
		for (int i = 0; i < N; i++) {
			vec4 c = imageLoad(ein, ivec3(z, i));
			float iw = mix(0.08, 4.2, float(i) / float(N - 1));
			float v = c.r * mix(0.25, 1.0, smoothstep(0.003, 0.02, c.g)) + k * min(abs(iw - vor), 1.5) + 0.045 * max(iw - 1.3, 0.0);
			if (s > 0) {
				float a = min(alt[i], klein + sprung);
				if (i > 0) a = min(a, alt[i - 1] + 0.05);
				if (i < N - 1) a = min(a, alt[i + 1] + 0.05);
				v += a - klein;
			}
			neu[i] = v;
			m = min(m, v);
		}
		for (int i = 0; i < N; i++) {
			alt[i] = neu[i];
			vec4 b = p.gang == 0 ? vec4(0) : imageLoad(aus, ivec3(z, i));
			imageStore(aus, ivec3(z, i), vec4(b.r + neu[i], imageLoad(ein, ivec3(z, i)).gb, 0));
		}
		klein = m;
	}
}
