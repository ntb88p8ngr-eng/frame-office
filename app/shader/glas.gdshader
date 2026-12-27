shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled;
#include "gemeinsam.gdshaderinc"

uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable;
uniform float glanz = 0.06;

varying vec3 ort;
varying vec3 norm;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	vec3 n = normalize(norm);
	n *= sign(dot(n, v) + 1e-6);
	vec3 r = reflect(-v, n) + vec3(1e-5);
	vec3 t = max((vec3(9.4, 3.4, 6.0) - ort) / r, (vec3(-5.0, 0.0, -6.0) - ort) / r);
	vec3 d = normalize(ort + r * max(min(min(t.x, t.y), t.z), 0.0) - vec3(0.2, 1.45, 0.0));
	vec2 uv = richtung_uv(d);
	vec3 bild = textureLod(spiegel_a, uv, 0.5).rgb * warm_staerke + textureLod(spiegel_b, uv, 0.5).rgb * akzent_licht;
	float f = glanz + (0.8 - glanz) * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	ALBEDO = tonwert(bild * f);
}
