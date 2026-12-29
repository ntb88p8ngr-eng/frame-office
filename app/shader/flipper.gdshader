shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Bemalte Flächen des Flippers. COLOR.r = wie stark die eigene Beleuchtung wirkt, COLOR.g = 1 auf dem Spielfeld (dort sitzen die Lampen)

uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D karte : filter_linear, repeat_disable;
uniform sampler2D nummern : filter_nearest, repeat_disable;
uniform float an = 0.0;
uniform float feld_u = 0.49;
uniform vec4 lampen[40];
uniform vec3 schuss = vec3(0.0);
uniform vec2 schalter = vec2(1.0);
instance uniform vec3 licht_a = vec3(0.30, 0.27, 0.23);
instance uniform vec3 licht_b = vec3(0.10);
instance uniform vec3 licht_c = vec3(0.035, 0.040, 0.060);
varying vec3 norm;

void vertex() {
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float warm = warm_staerke * schalter.x;
	vec3 akzent = akzent_licht * schalter.y;
	vec3 b = texture(bild, UV).rgb;
	float oben = norm.y * 0.5 + 0.5;
	vec3 licht = licht_a * warm * mix(0.35, 1.0, oben) + licht_b * akzent + licht_c * 1.4;
	vec3 c = b * (licht * mix(1.0, 0.55, COLOR.g) + an * COLOR.r * (vec3(1.0, 0.86, 0.70) + schuss));
	if (COLOR.g > 0.5) {
		vec2 uv = vec2(UV.x / feld_u, UV.y);
		float m = texture(karte, uv).r;
		int nr = int(texture(nummern, uv).g * 255.0 / 6.0 + 0.5);
		if (nr > 0) {
			vec4 l = lampen[nr - 1];
			c += l.rgb * l.a * (m * m * 1.9 + m * 0.10) * an;
		}
	}
	ALBEDO = tonwert(c);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
