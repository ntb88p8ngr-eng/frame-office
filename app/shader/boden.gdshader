shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_mix, depth_draw_always;
#include "gemeinsam.gdshaderinc"

uniform sampler2D licht_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D licht_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable;
uniform float planar = 1.0;
uniform sampler2D licht_c : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec2 schalter = vec2(1.0);
uniform mat4 nach_lokal = mat4(1.0);
uniform sampler2D struktur : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 ort;

void vertex() {
	ort = (nach_lokal * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize((nach_lokal * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - ort);
	vec3 warm = vec3(warm_staerke * schalter.x), akzent = akzent_licht * schalter.y;
	float st = texture(struktur, ort.xz * 0.28).r;
	float fein = texture(struktur, ort.zx * 1.3).r;
	vec3 farbe = vec3(0.060, 0.063, 0.072) * (0.55 + st * 0.9) * (0.85 + fein * 0.3);
	vec3 licht = texture(licht_a, UV2, -1.5).rgb * warm + texture(licht_b, UV2, -1.5).rgb * akzent + texture(licht_c, UV2, -1.0).rgb;
	// Fugen alle 1,2 m
	vec2 g = abs(fract(ort.xz / 1.2 + 0.5) - 0.5) * 1.2;
	vec2 b = fwidth(ort.xz);
	vec2 k = smoothstep(vec2(0.0025) + b, vec2(0.0025), g) * clamp(0.005 / max(b, vec2(0.0001)), 0.0, 1.0);
	float fuge = max(k.x, k.y);
	float nv = clamp(v.y, 0.0, 1.0);
	float f = 0.16 + 0.70 * pow(1.0 - nv, 3.0);
	f *= mix(0.72, 1.08, smoothstep(0.25, 0.75, st * 0.7 + fein * 0.3));
	f = clamp(f * (1.0 - 0.8 * fuge), 0.0, 0.93);
	vec3 matt = tonwert(farbe * licht * (1.0 - 0.6 * fuge));
	if (planar > 0.5) {
		// darunter liegt der gespiegelte Raum
		ALBEDO = matt;
		ALPHA = 1.0 - f;
	} else {
		vec3 r = reflect(-v, vec3(0.0, 1.0, 0.0)) + vec3(1e-5);
		vec3 t = max((vec3(9.4, 3.4, 6.0) - ort) / r, (vec3(-5.0, 0.0, -6.0) - ort) / r);
		vec3 d = normalize(ort + r * max(min(min(t.x, t.y), t.z), 0.0) - vec3(0.2, 1.45, 0.0));
		vec2 uv = richtung_uv(d);
		vec3 bild = textureLod(spiegel_a, uv, 1.5).rgb * max(warm, vec3(0.1)) + textureLod(spiegel_b, uv, 1.5).rgb * akzent;
		ALBEDO = mix(matt, tonwert(bild), f);
		ALPHA = 1.0;
	}
}
