#[compute]
#version 450
// Bester Abstand je Richtung, mit Vertrauen
layout(local_size_x = 8, local_size_y = 8) in;
#include "kern.glslinc"
layout(rgba16f, set = 0, binding = 2) uniform restrict readonly image3D ein;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D aus;
layout(set = 0, binding = 4) uniform sampler2D vorher;
const int N = 32;

layout(push_constant) uniform P { ivec4 aus_; } p;      // Godot setzt nach jeder Barriere die letzten Werte neu und will hier Platz dafür

void main() {
	if (p.aus_.w != 0) return;
	ivec2 z = ivec2(gl_GlobalInvocationID.xy), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	int best = 0;
	float c = 1e9, zweit = 1e9;
	float v[N];
	for (int i = 0; i < N; i++) {
		v[i] = imageLoad(ein, ivec3(z, i)).r;
		if (v[i] < c) { c = v[i]; best = i; }
	}
	for (int i = 0; i < N; i++) if (abs(i - best) > 2) zweit = min(zweit, v[i]);
	float t = float(best);
	if (best > 0 && best < N - 1) {
		float l = v[best - 1], r = v[best + 1], n = l + r - 2.0 * c;
		if (n > 1e-5) t += clamp(0.5 * (l - r) / n, -0.5, 0.5);
	}
	float iw = mix(0.08, 4.2, t / float(N - 1));
	float k = clamp((zweit - c) * 0.6, 0.02, 1.0);
	if (w.stand.z >= 0.0) { imageStore(aus, z, vec4(w.stand.z, 1, 0, 0)); return; }
	// Mit dem vorigen Ergebnis beruhigen, außer es hat sich wirklich etwas geändert
	vec3 d = richtung((vec2(z) + 0.5) / vec2(g));
	vec2 u = karte((w.tiefe_alt_aus_neu * vec4(d / iw, 1.0)).xyz);
	if (w.stand.y < 0.5 && all(greaterThan(u, vec2(0.0))) && all(lessThan(u, vec2(1.0)))) {
		float a = textureLod(vorher, u, 0.0).r;
		iw = mix(iw, a, 0.55 * smoothstep(0.35, 0.10, abs(a - iw)));
	}
	imageStore(aus, z, vec4(iw, k, 0, 0));
}
