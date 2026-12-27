shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Lavalampe: fünf Blasen, als Feld in der Blickebene gerechnet

uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec3 stadt_richtung = vec3(0.0);
uniform vec2 schalter = vec2(1.0);
instance uniform vec3 licht_a = vec3(0.3);
instance uniform vec3 licht_b = vec3(0.1);
instance uniform vec3 licht_c = vec3(0.04);
instance uniform vec4 toenung = vec4(1.0);
instance uniform float hervor = 0.0;
varying vec3 q;
varying vec3 seite;
varying vec3 ort;
varying vec3 norm;

void vertex() {
	q = VERTEX;
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 blick = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
	seite = normalize(cross(vec3(0.0, 1.0, 0.0), blick));
}

void fragment() {
	float warm = warm_staerke * schalter.x;
	vec3 akzent = akzent_licht * schalter.y;
	float an = toenung.w;
	vec2 p = vec2(dot(q, normalize(seite)), q.y);
	float feld = 0.0;
	for (int i = 0; i < 6; i++) {
		float f = float(i);
		float t = TIME * (0.055 + 0.016 * f) * (0.15 + 0.85 * an) + f * 1.9;
		vec2 m = vec2(sin(t * 1.7 + f * 2.0) * 0.013, 0.205 + 0.088 * sin(t * 2.0 + f));
		float r = 0.0125 + 0.0045 * sin(f * 4.1);
		vec2 d = (p - m) * vec2(1.0, 0.72);
		feld += r * r / max(dot(d, d), 1e-6);
	}
	feld += 0.0009 / max(pow(p.y - 0.104, 2.0) * 18.0, 1e-6) + 0.0004 / max(pow(p.y - 0.322, 2.0) * 22.0, 1e-6) * 0.5;
	float k = smoothstep(0.92, 1.10, feld);
	float h = clamp((p.y - 0.106) / 0.21, 0.0, 1.0);
	vec3 fluid = mix(vec3(1.0, 0.36, 0.04), vec3(0.62, 0.05, 0.16), h) * 0.42;
	vec3 wachs = mix(vec3(1.0, 0.55, 0.10), vec3(1.0, 0.16, 0.05), h) * (1.4 + 0.5 * smoothstep(1.1, 2.4, feld));
	vec3 licht = licht_a * warm + licht_b * akzent + licht_c;
	vec3 aus = mix(vec3(0.10, 0.035, 0.03), vec3(0.45, 0.10, 0.05), k) * licht;
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	vec3 n = normalize(norm);
	float f = 0.05 + 0.6 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec2 uv = richtung_uv(reflect(-v, n));
	vec3 dr = reflect(-v, n);
	float stufe = max(2.0, ruhige_stufe(dFdx(dr), dFdy(dr), textureSize(spiegel_a, 0).x) + 1.0);
	vec3 bild = textureLod(spiegel_a, uv, stufe).rgb * max(warm, 0.10) + textureLod(spiegel_b, uv, stufe).rgb * akzent;
	ALBEDO = tonwert(mix(aus, mix(fluid, wachs, k), an) + min(bild, vec3(6.0)) * f + hervor * f);
}
