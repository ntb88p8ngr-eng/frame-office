shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_premul_alpha, depth_draw_never, cull_back;
#include "gemeinsam.gdshaderinc"
// Glas beweglicher Dinge: Eckfarbe tönt, Ränder und Spiegelungen machen die Form

uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec3 kasten_min = vec3(-5.0, 0.0, -6.0);
uniform vec3 kasten_max = vec3(9.4, 3.4, 6.0);
uniform vec3 kasten_ort = vec3(0.2, 1.45, 0.0);
uniform mat4 nach_lokal = mat4(1.0);
uniform vec2 schalter = vec2(1.0);
uniform vec3 stadt_richtung = vec3(-0.9, 0.25, -0.35);
instance uniform vec3 licht_a = vec3(0.30, 0.27, 0.23);
instance uniform vec3 licht_b = vec3(0.10);
instance uniform vec3 licht_c = vec3(0.035, 0.040, 0.060);
instance uniform vec3 zusatz = vec3(0.0);
instance uniform vec4 toenung = vec4(1.0);
instance uniform float hervor = 0.0;
varying vec3 ort;
varying vec3 norm;
varying vec3 farbe;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	farbe = pow(COLOR.rgb, vec3(2.2)) * toenung.rgb;
}

void fragment() {
	float warm = warm_staerke * schalter.x;
	vec3 akzent = akzent_licht * schalter.y;
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	vec3 n = normalize(norm);
	n *= sign(dot(n, v) + 1e-6);
	vec3 r = mat3(nach_lokal) * reflect(-v, n) + vec3(1e-5);
	vec3 o = (nach_lokal * vec4(ort, 1.0)).xyz;
	vec3 t = max((kasten_max - o) / r, (kasten_min - o) / r);
	vec3 d = normalize(o + r * max(min(min(t.x, t.y), t.z), 0.0) - kasten_ort);
	vec2 uv = richtung_uv(d);
	float stufe = max(2.0, ruhige_stufe(dFdx(d), dFdy(d), textureSize(spiegel_a, 0).x) + 1.0);
	vec3 bild = textureLod(spiegel_a, uv, stufe).rgb * max(warm, 0.10) + textureLod(spiegel_b, uv, stufe).rgb * akzent;
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float rand = pow(1.0 - nv, 3.0);
	float f = 0.035 + 0.65 * pow(1.0 - nv, 5.0);
	vec3 licht = licht_a * warm + licht_b * akzent + licht_c * 1.5 + zusatz;
	float dicht = 1.0 - min(farbe.r, min(farbe.g, farbe.b));
	vec3 c = min(bild, vec3(9.0)) * f + farbe * licht * (0.012 + 0.40 * rand + 0.40 * dicht) + hervor * vec3(1.0, 0.72, 0.45) * rand * 0.7;
	// Der Hintergrund ist schon durch die Tonwertkurve: nur den Zuwachs draufgeben, sonst wird Glas milchig
	ALBEDO = max(tonwert(c + vec3(0.09)) - tonwert(vec3(0.09)), vec3(0.0)) + tonwert(farbe * licht * 0.5) * dicht * 0.55;
	ALPHA = clamp(0.02 + 0.20 * rand + dicht * 0.55, 0.0, 0.92);
}
