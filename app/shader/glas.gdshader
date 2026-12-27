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
	vec3 v = normalize((nach_lokal * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - ort);
	vec3 n = normalize(norm);
	n *= sign(dot(n, v) + 1e-6);
	vec3 r = reflect(-v, n) + vec3(1e-5);
	vec3 t = max((kasten_max - ort) / r, (kasten_min - ort) / r);
	vec3 d = normalize(ort + r * max(min(min(t.x, t.y), t.z), 0.0) - kasten_ort);
	vec2 uv = richtung_uv(d);
	float lod = max(2.0, ruhige_stufe(dFdx(d), dFdy(d), textureSize(spiegel_a, 0).x) + 1.0);
	vec3 bild = textureLod(spiegel_a, uv, lod).rgb * max(warm_staerke * schalter.x, 0.08) + textureLod(spiegel_b, uv, lod).rgb * akzent_licht * schalter.y;
	float f = glanz + (0.8 - glanz) * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	ALBEDO = tonwert(min(bild, vec3(4.0)) * f);
}
