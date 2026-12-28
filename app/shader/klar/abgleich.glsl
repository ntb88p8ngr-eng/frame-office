#[compute]
#version 450
// Wie weit liegt das neue Bild neben dem, was wir schon haben? Sammelt die Gleichungen für eine kleine Drehung und die Helligkeit.
layout(local_size_x = 8, local_size_y = 8) in;
#include "kern.glslinc"
layout(set = 0, binding = 2) uniform sampler2D neu;
layout(set = 0, binding = 3) uniform sampler2D alt;
layout(set = 0, binding = 4) uniform sampler2D tiefe;
layout(set = 0, binding = 5, std430) restrict writeonly buffer Summen { float s[]; } summen;
layout(push_constant) uniform P { int kamera; int breite; int erste; int c; } p;
shared float teil[64 * 14];
shared vec4 hell[64];

void main() {
	uint nr = gl_LocalInvocationIndex;
	for (int i = 0; i < 14; i++) teil[nr * 14 + i] = 0.0;
	hell[nr] = vec4(0, 0, 9, 0);
	ivec2 z = ivec2(gl_GlobalInvocationID.xy), g = textureSize(neu, 0);
	int c = p.kamera;
	vec2 px = (vec2(z) + 0.5) * 4.0;
	vec4 r = strahl(c, px);
	if (all(lessThan(z, g)) && r.w < 1.40) {
		vec3 o = w.kam[c].kopf_aus_kamera[3].xyz;
		float iw = textureLod(tiefe, karte(r.xyz), 0.0).r;
		vec3 q = o + r.xyz * (1.0 / iw - dot(o, r.xyz));
		vec2 u = karte(q);
		vec2 v = texelFetch(neu, z, 0).rg;
		if (all(greaterThan(u, vec2(0.02))) && all(lessThan(u, vec2(0.98)))) {
			hell[nr] = vec4(v.r, 1, v.g, 0);
			vec4 d = lage.dreh[c];
			if (p.erste == 1) d = vec4(0, 0, 0, 1);
			vec3 a = dreh_klein(d.xyz, (w.alt_aus_neu[c] * vec4(q, 1.0)).xyz);
			vec3 b = abbilden(c, a);
			vec2 t = b.xy / w.kam[c].mass.xy, e = 1.0 / vec2(g);
			vec2 h = textureLod(alt, t, 0.0).rg;
			if (b.z < 1.42 && h.g > 0.5 && all(greaterThan(t, e * 3.0)) && all(lessThan(t, 1.0 - e * 3.0))) {
				vec2 gr = 0.5 * vec2(textureLod(alt, t + vec2(e.x, 0), 0.0).r - textureLod(alt, t - vec2(e.x, 0), 0.0).r,
					textureLod(alt, t + vec2(0, e.y), 0.0).r - textureLod(alt, t - vec2(0, e.y), 0.0).r) * 0.25 * d.w;
				float f = v.r - h.r * d.w;
				float J[4];
				const float E = 0.002;
				for (int i = 0; i < 3; i++) {
					vec3 x = vec3(0);
					x[i] = E;
					J[i] = dot(gr, (abbilden(c, a + cross(x, a)).xy - b.xy) / E);
				}
				J[3] = h.r;
				float k = 1.0 / (1.0 + f * f / 0.0009);
				int n = 0;
				for (int i = 0; i < 4; i++) for (int j = i; j < 4; j++) teil[nr * 14 + n++] = J[i] * J[j] * k;
				for (int i = 0; i < 4; i++) teil[nr * 14 + n++] = J[i] * f * k;
			}
		}
	}
	barrier();
	if (nr == 0u) {
		uint o = (gl_WorkGroupID.y * uint(p.breite) + gl_WorkGroupID.x) * 18u;
		for (int i = 0; i < 14; i++) {
			float s = 0.0;
			for (int j = 0; j < 64; j++) s += teil[j * 14 + i];
			summen.s[o + uint(i)] = s;
		}
		vec4 h = vec4(0, 0, 9, 0);
		for (int j = 0; j < 64; j++) { h.xy += hell[j].xy; h.z = min(h.z, hell[j].z); }
		summen.s[o + 14u] = h.x; summen.s[o + 15u] = h.y; summen.s[o + 16u] = h.y > 60.0 ? h.z : 0.0; summen.s[o + 17u] = h.y > 60.0 ? 1.0 : 0.0;
	}
}
