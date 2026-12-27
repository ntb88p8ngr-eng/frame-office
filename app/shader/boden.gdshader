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
	// Epoxidharz: gegossen, ohne Fugen, mit weicher Wolkung und feinen Chips
	float wolke = texture(struktur, ort.xz * 0.045).r * 0.6 + texture(struktur, ort.zx * 0.13 + 0.37).r * 0.4;
	float chips = texture(struktur, ort.xz * 2.3).r;
	vec3 farbe = mix(vec3(0.150, 0.158, 0.172), vec3(0.215, 0.222, 0.236), smoothstep(0.25, 0.75, wolke));
	farbe *= 0.94 + 0.12 * chips;
	vec3 licht = texture(licht_a, UV2, -1.5).rgb * warm + texture(licht_b, UV2, -1.5).rgb * akzent + texture(licht_c, UV2, -1.0).rgb;
	float nv = clamp(v.y, 0.0, 1.0);
	float f = 0.030 + 0.26 * pow(1.0 - nv, 4.0);
	vec3 matt = tonwert(farbe * licht);
	if (planar > 0.5) {
		// darunter liegt der gespiegelte Raum
		ALBEDO = matt;
		ALPHA = 1.0 - f;
	} else {
		vec3 r = reflect(-v, vec3(0.0, 1.0, 0.0)) + vec3(1e-5);
		vec3 t = max((vec3(9.4, 3.4, 6.0) - ort) / r, (vec3(-5.0, 0.0, -6.0) - ort) / r);
		vec3 d = normalize(ort + r * max(min(min(t.x, t.y), t.z), 0.0) - vec3(0.2, 1.45, 0.0));
		vec2 uv = richtung_uv(d);
		vec3 bild = textureLod(spiegel_a, uv, 4.0).rgb * max(warm, vec3(0.1)) + textureLod(spiegel_b, uv, 4.0).rgb * akzent;
		ALBEDO = tonwert(farbe * licht + min(bild, vec3(2.5)) * f);
		ALPHA = 1.0;
	}
}
