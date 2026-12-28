#[compute]
#version 450
// 0: Rohbild auf ein Viertel, als Wurzel (Rauschen überall gleich stark); y: Rauschen. 1: örtlich angeglichen, für den Vergleich der Kameras. 2: grobe Helligkeit
layout(local_size_x = 8, local_size_y = 8) in;
#include "kern.glslinc"
layout(set = 0, binding = 2) uniform sampler2D ein;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D aus;
layout(push_constant) uniform P { int art; int kamera; int a; int b; } p;

void main() {
	ivec2 z = ivec2(gl_GlobalInvocationID.xy), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	if (p.art == 0) {
		float s = 0.0, v = 0.0;
		for (int y = 0; y < 4; y += 2) for (int x = 0; x < 4; x += 2) {
			float a = sqrt(texelFetch(ein, z * 4 + ivec2(x, y), 0).r), b = sqrt(texelFetch(ein, z * 4 + ivec2(x + 1, y), 0).r);
			float c = sqrt(texelFetch(ein, z * 4 + ivec2(x, y + 1), 0).r), d = sqrt(texelFetch(ein, z * 4 + ivec2(x + 1, y + 1), 0).r);
			s += a + b + c + d;
			v += (a - b - c + d) * (a - b - c + d) * 0.25;
		}
		imageStore(aus, z, vec4(s / 16.0, v / 4.0, 0, 0));
	} else if (p.art == 1) {
		float s = 0.0, q = 0.0, n = 0.0;
		for (int y = -3; y <= 3; y++) for (int x = -3; x <= 3; x++) {
			float a = texelFetch(ein, clamp(z + ivec2(x, y), ivec2(0), g - 1), 0).r;
			s += a; q += a * a; n += 1.0;
		}
		s /= n;
		float ab = sqrt(max(q / n - s * s, 0.0));
		imageStore(aus, z, vec4((texelFetch(ein, z, 0).r - s) / (ab + 0.012), ab, s, 0));
	} else {
		float s = 0.0, n = 0.0;
		for (int y = -6; y < 10; y += 2) for (int x = -6; x < 10; x += 2) {
			float k = exp(-dot(vec2(x, y) - 1.5, vec2(x, y) - 1.5) / 60.0);
			s += textureLod(ein, (vec2(z * 4) + vec2(x, y) + 1.0) / vec2(g * 4), 0.0).r * k; n += k;
		}
		imageStore(aus, z, vec4(s / n, 0, 0, 0));
	}
}
