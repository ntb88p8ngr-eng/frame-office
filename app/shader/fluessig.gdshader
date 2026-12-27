shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_premul_alpha, cull_disabled;
#include "gemeinsam.gdshaderinc"
// Inhalt eines Gefäßes: das Netz ist der ganze Innenraum, alles über der Ebene „spiegel“ fällt weg.
// Rückseiten zeigen dann die Oberfläche der Flüssigkeit.

uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable, hint_default_black;
instance uniform vec4 spiegel = vec4(0.0, 1.0, 0.0, 1.0);
instance uniform vec4 farbe : source_color = vec4(0.5, 0.2, 0.05, 0.7);
instance uniform vec3 licht_a = vec3(0.30, 0.27, 0.23);
instance uniform vec3 licht_b = vec3(0.10);
instance uniform vec3 licht_c = vec3(0.035, 0.040, 0.060);
varying vec3 ort;
varying vec3 norm;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float h = dot(ort, spiegel.xyz) - spiegel.w;
	if (h > 0.0) {
		discard;
	}
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	bool flaeche = !FRONT_FACING;
	vec3 n = flaeche ? spiegel.xyz : normalize(norm);
	vec3 licht = licht_a * warm_staerke * 1.2 + licht_b * akzent_licht + licht_c * 1.6;
	vec2 uv = richtung_uv(reflect(-v, n));
	vec3 bild = textureLod(spiegel_a, uv, 1.5).rgb * warm_staerke + textureLod(spiegel_b, uv, 1.5).rgb * akzent_licht;
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float f = 0.03 + 0.5 * pow(1.0 - nv, 5.0);
	float rand = smoothstep(-0.0030, 0.0, h);
	vec3 c = farbe.rgb * licht * (flaeche ? 1.15 : 0.80) * (1.0 + 0.7 * rand) + min(bild, vec3(4.0)) * f;
	ALBEDO = tonwert(c);
	ALPHA = clamp(farbe.a + 0.15 * float(flaeche) + 0.2 * rand, 0.0, 1.0);
}
