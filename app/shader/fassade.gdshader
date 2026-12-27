shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Außenwand des eigenen Hochhauses: Fensterraster, einige beleuchtet. UV in Metern.

uniform sampler2D stadt : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 ort;
varying vec3 norm;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 z = vec2(2.0, 3.9);
	vec2 f = fract(UV / z), n = floor(UV / z), b = fwidth(UV) / z;
	vec2 r = smoothstep(vec2(0.02) - b, vec2(0.02) + b, f) * smoothstep(vec2(0.02) - b, vec2(0.02) + b, 1.0 - f);
	float scheibe = r.x * r.y * smoothstep(0.12 - b.y, 0.12 + b.y, f.y);
	vec3 d = reflect(normalize(ort - CAMERA_POSITION_WORLD), normalize(norm));
	vec3 spiegel = dekodieren(pow(textureLod(stadt, richtung_uv(d), max(ruhige_stufe(dFdx(d), dFdy(d), textureSize(stadt, 0).x) + 1.0, 1.5)).rgb, vec3(0.4545))) * 0.35;
	float an = step(0.55, zufall(n));
	vec3 innen = mix(vec3(0.9, 0.55, 0.28), vec3(0.75, 0.8, 0.9), step(0.8, zufall(n + 7.0))) * an * (0.12 + 0.30 * zufall(n + 3.0)) * mix(0.5, 1.0, f.y);
	ALBEDO = tonwert(mix(vec3(0.012, 0.013, 0.016), innen + spiegel, scheibe));
}
