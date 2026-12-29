shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Tastenkappen als MultiMesh. Eine schmale Kappe wird je Taste auf ihre Breite gezogen, Fasen und Mulde bleiben dabei gleich.
// INSTANCE_CUSTOM: x Breite in Tasten, y und z Mitte der Taste auf dem Schriftbild (0..1), w Druck 0..1
// COLOR (je Taste): rgb Farbe, a Haften (Umschalt, Strg … 0 aus, 0.5 einmal, 1 dauerhaft)

uniform sampler2D schrift : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
uniform float licht_an = 1.0;                  // Beleuchtung in der Akzentfarbe
uniform vec2 feld = vec2(0.3048, 0.1173);      // Tastenfeld in Metern
uniform vec2 schalter = vec2(1.0);
const float U = 0.01905;
const float HUB = 0.0026;
const float OBEN = 0.0048;

instance uniform vec3 licht_a = vec3(0.30, 0.27, 0.23);
instance uniform vec3 licht_b = vec3(0.10);
instance uniform vec3 licht_c = vec3(0.035, 0.040, 0.060);
instance uniform float hervor = 0.0;

varying vec3 norm;
varying vec2 ort;
varying float hoch;

void vertex() {
	VERTEX.x += (abs(VERTEX.x) > 1e-5 ? sign(VERTEX.x) : 0.0) * (INSTANCE_CUSTOM.x - 1.0) * 0.5 * U;
	ort = INSTANCE_CUSTOM.yz + VERTEX.xz / feld;
	hoch = VERTEX.y / OBEN;
	VERTEX.y -= INSTANCE_CUSTOM.w * HUB;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(norm);
	float oben = n.y * 0.5 + 0.5;
	vec3 akzent = akzent_licht * schalter.y;
	vec3 licht = licht_a * warm_staerke * schalter.x * mix(0.30, 1.20, oben * oben) + licht_b * akzent * mix(1.0, 0.7, oben) + licht_c * (0.5 + 1.1 * oben);
	float tief = clamp(hoch, 0.0, 1.0);
	float s = texture(schrift, ort).r * smoothstep(0.86, 0.95, hoch);
	vec3 f = mix(COLOR.rgb, vec3(0.60, 0.60, 0.62) * (1.0 - 0.45 * licht_an), s);
	vec3 c = f * licht * mix(0.38, 1.0, tief) + licht * 0.018 * oben;
	c += akzent_licht * (licht_an * (s * 0.62 + 0.10 * (1.0 - tief) * (1.0 - tief)) + COLOR.a * (0.05 + s * 0.8));
	c += hervor * vec3(1.0, 0.72, 0.45) * 0.05;
	ALBEDO = tonwert(c);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
