shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
#include "wald_wasser.gdshaderinc"
// Nebelschwaden über dem Bach und zwischen den Bäumen. Ziehen langsam, weich an allen Rändern.

uniform float dicht = 0.5;
uniform float an = 1.0;
varying vec3 ort;
varying float versatz;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	versatz = MODEL_MATRIX[3].z * 3.7;
}

void fragment() {
	vec2 p = UV * vec2(4.0, 1.4) + vec2(versatz - TIME * 0.035, 0.0);
	float w = rausch(p) * 0.55 + rausch(p * 2.3 + vec2(TIME * 0.05, 4.0)) * 0.45;
	float rand = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x) * smoothstep(1.0, 0.45, UV.y) * smoothstep(0.0, 0.55, UV.y);
	ALBEDO = dunst(ort - CAMERA_POSITION_WORLD) * an;
	ALPHA = clamp(rand * dicht * smoothstep(0.18, 0.75, w), 0.0, 1.0);
}
