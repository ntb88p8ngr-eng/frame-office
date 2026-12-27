shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"

uniform sampler2D licht_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D licht_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D struktur : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float struktur_mass = 1.0;
uniform float struktur_kraft = 0.0;
uniform float rauheit = 0.5;
uniform float metall = 0.0;
uniform float glanz = 0.04;
uniform float gespiegelt = 0.0;
uniform vec3 toenung = vec3(1.0);

const vec3 KASTEN_MIN = vec3(-5.0, 0.0, -6.0);
const vec3 KASTEN_MAX = vec3(9.4, 3.4, 6.0);
const vec3 KASTEN_ORT = vec3(0.2, 1.45, 0.0);

varying vec3 ort;
varying vec3 norm;
varying vec3 grund;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	grund = pow(COLOR.rgb, vec3(2.2)) * toenung;
}

void fragment() {
	float s = mix(1.0, -1.0, gespiegelt);
	vec3 sp = vec3(1.0, s, 1.0);
	vec3 p = ort * sp;
	vec3 v = normalize((CAMERA_POSITION_WORLD - ort)) * sp;
	vec3 n = normalize(norm * sp);
	vec3 farbe = grund;
	float st = 0.5;
	if (struktur_kraft > 0.0) {
		st = texture(struktur, UV * struktur_mass).r;
		farbe *= mix(1.0, st * 2.0, struktur_kraft);
	}
	vec3 licht = texture(licht_a, UV2, -1.5).rgb * warm_staerke + texture(licht_b, UV2, -1.5).rgb * akzent_licht;

	vec3 r = reflect(-v, n);
	vec3 rr = r + vec3(1e-5);
	vec3 t = max((KASTEN_MAX - p) / rr, (KASTEN_MIN - p) / rr);
	float weg = min(min(t.x, t.y), t.z);
	vec3 d = normalize(p + r * max(weg, 0.0) - KASTEN_ORT);
	// Wo die Fläche innerhalb eines Pixels umknickt (Fasen), rauer rechnen: verhindert Glitzern in VR
	float knick = min(length(fwidth(norm)) * 0.9, 0.7);
	float rau = clamp(rauheit + knick + (st - 0.5) * struktur_kraft * 0.3, 0.02, 1.0);
	float lod = rau * 6.5;
	vec2 uv = richtung_uv(d);
	vec3 bild = textureLod(spiegel_a, uv, lod).rgb * warm_staerke + textureLod(spiegel_b, uv, lod).rgb * akzent_licht;
	// Auf rauen Flächen dürfen einzelne Lampen nicht als helle Punkte aufblitzen
	bild *= min(1.0, mix(12.0, 0.6, smoothstep(0.08, 0.36, rau)) / max(max(bild.r, bild.g), max(bild.b, 0.001)));
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float f = glanz + (max(1.0 - rau, glanz) - glanz) * pow(1.0 - nv, 5.0) * (1.0 - knick);
	float nah = clamp(dot(licht, vec3(0.6)) * 4.0 + 0.25, 0.0, 1.0);
	vec3 matt = farbe * licht + bild * f * nah;
	vec3 blank = bild * farbe * mix(0.75, 1.0, nah);
	ALBEDO = tonwert(mix(matt, blank, metall));
}
