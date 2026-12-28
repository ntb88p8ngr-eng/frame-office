#[compute]
#version 450
// Trägt sichere Abstände in unsichere Flächen, in immer größeren Schritten
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D ein;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D aus;
layout(push_constant) uniform P { int schritt; int a; int b; int c; } p;

void main() {
	ivec2 z = ivec2(gl_GlobalInvocationID.xy), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	vec2 m = imageLoad(ein, z).rg;
	if (p.a == 1) {                       // Ausreißer: unsicher und ringsum anderer Meinung
		float halt = 0.0;
		for (int y = -3; y <= 3; y++) for (int x = -3; x <= 3; x++)
			halt += step(abs(imageLoad(ein, clamp(z + ivec2(x, y) * 3, ivec2(0), g - 1)).r - m.r), 0.35);
		m.g *= mix(smoothstep(0.16, 0.42, halt / 49.0), 1.0, smoothstep(0.45, 0.8, m.g));
		imageStore(aus, z, vec4(m, 0, 0));
		return;
	}
	float s = 0.0, n = 0.0, k = 0.0;
	for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
		vec2 v = imageLoad(ein, clamp(z + ivec2(x, y) * p.schritt, ivec2(0), g - 1)).rg;
		float q = exp(-0.35 * float(x * x + y * y)) * v.g * v.g * exp(-abs(v.r - m.r) * 9.0 * smoothstep(0.25, 0.7, m.g));
		s += v.r * q; n += q; k += exp(-0.35 * float(x * x + y * y));
	}
	imageStore(aus, z, vec4(n > 1e-7 ? s / n : m.r, max(m.g, n / k * 0.8), 0, 0));
}
