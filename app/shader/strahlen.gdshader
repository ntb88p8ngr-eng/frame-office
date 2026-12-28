shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled;
// Sonnenstrahlen im Dunst

uniform float an = 1.0;
varying float eigen;

void vertex() {
	eigen = MODEL_MATRIX[3].x * 3.7;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float b = 0.55 + 0.45 * sin(UV.x * 23.0 + eigen + TIME * 0.13) * sin(UV.x * 9.0 - eigen + TIME * 0.09);
	float r = (1.0 - x * x) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.45, UV.y);
	ALBEDO = vec3(1.0, 0.80, 0.50) * r * r * b * 0.11 * (0.75 + 0.25 * sin(TIME * 0.4 + eigen)) * an;
}
