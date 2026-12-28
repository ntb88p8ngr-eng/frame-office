#[compute]
#version 450
// Für jede Richtung und jeden Abstand: Wie gut passen linkes und rechtes Bild zusammen?
layout(local_size_x = 8, local_size_y = 8, local_size_z = 4) in;
#include "kern.glslinc"
layout(set = 0, binding = 2) uniform sampler2D links;
layout(set = 0, binding = 3) uniform sampler2D rechts;
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image3D aus;

layout(push_constant) uniform P { ivec4 aus_; } p;      // Godot setzt nach jeder Barriere die letzten Werte neu und will hier Platz dafür

void main() {
	if (p.aus_.w != 0) return;
	ivec3 z = ivec3(gl_GlobalInvocationID), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	vec3 d = richtung((vec2(z.xy) + 0.5) / vec2(g.xy));
	float iw = mix(0.08, 4.2, float(z.z) / float(g.z - 1));
	vec3 a = normalize(cross(d, vec3(0, 1, 0))), b = cross(a, d);
	float s = 0.0, n = 0.0, art = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec3 p = (d + (a * float(x) + b * float(y)) * 0.0135) / iw;
		vec3 l = abbilden(0, p), r = abbilden(1, p);
		if (max(l.z, r.z) > 1.48) continue;
		vec2 u = textureLod(links, l.xy / w.kam[0].mass.xy, 0.0).rg, v = textureLod(rechts, r.xy / w.kam[1].mass.xy, 0.0).rg;
		s += min(abs(u.r - v.r), 1.6); n += 1.0; art += min(u.g, v.g);
	}
	imageStore(aus, z, n > 4.0 ? vec4(s / n, art / n, 1, 0) : vec4(0.9, 0, 0, 0));
}
