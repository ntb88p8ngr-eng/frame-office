shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled;
#include "gemeinsam.gdshaderinc"

uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable;
uniform float glanz = 0.06;
uniform vec2 schalter = vec2(1.0);
uniform mat4 nach_lokal = mat4(1.0);
uniform vec3 kasten_min = vec3(-5.0, 0.0, -6.0);
uniform vec3 kasten_max = vec3(9.4, 3.4, 6.0);
uniform vec3 kasten_ort = vec3(0.2, 1.45, 0.0);

varying vec3 ort;
varying vec3 norm;

void vertex() {
	mat4 m = nach_lokal * MODEL_MATRIX;
	ort = (m * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(m) * NORMAL);
}

void fragment() {
	// Glas ist nur ein Hauch Licht auf der Scheibe, ohne Spiegelbild
	vec3 licht = vec3(0.010, 0.011, 0.014) + vec3(0.010, 0.008, 0.006) * warm_staerke * schalter.x + akzent_licht * schalter.y * 0.004;
	ALBEDO = tonwert(licht * (0.6 + glanz * 4.0));
	ALBEDO *= 1.0 - dunst(length(VERTEX));
}
