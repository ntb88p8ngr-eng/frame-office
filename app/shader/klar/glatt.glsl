#[compute]
#version 450
// Glättet die Kosten entlang einer Achse
layout(local_size_x = 8, local_size_y = 8, local_size_z = 4) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image3D ein;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image3D aus;
layout(push_constant) uniform P { ivec4 schritt; } p;

void main() {
	ivec3 z = ivec3(gl_GlobalInvocationID), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	vec4 s = vec4(0);
	float n = 0.0;
	for (int i = -1; i <= 1; i++) {
		float k = 1.0 - abs(float(i)) * 0.2;
		s += imageLoad(ein, clamp(z + p.schritt.xyz * i, ivec3(0), g - 1)) * k; n += k;
	}
	imageStore(aus, z, s / n);
}
