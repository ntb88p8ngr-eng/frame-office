#[compute]
#version 450
// Verkleinert das Gemerkte, damit das nächste Bild daran ausgerichtet werden kann
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D ein;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D aus;

layout(push_constant) uniform P { ivec4 aus_; } p;      // Godot setzt nach jeder Barriere die letzten Werte neu und will hier Platz dafür

void main() {
	if (p.aus_.w != 0) return;
	ivec2 z = ivec2(gl_GlobalInvocationID.xy), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	vec2 s = vec2(0);
	for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) {
		vec2 v = textureLod(ein, (vec2(z) + (vec2(x, y) + 0.5) * 0.25) / vec2(g), 0.0).rg;
		s += vec2(v.r, v.g > 0.05 ? 1.0 : 0.0);
	}
	imageStore(aus, z, vec4(s / 16.0, 0, 0));
}
