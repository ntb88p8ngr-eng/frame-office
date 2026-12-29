shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
#include "gemeinsam.gdshaderinc"

uniform float art = 0.0; // 0 warm, 1 Akzentlinie, 2 leuchtender Kern, 3 Salzlampe, 4 Neon in der Farbe der Ecken
uniform vec2 schalter = vec2(1.0);
uniform vec3 warm_farbe = vec3(1.0, 0.74, 0.46);

varying vec3 ort;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c;
	if (art < 0.5) {
		c = mix(warm_farbe, vec3(1.0), 0.25) * (0.05 + 6.0 * warm_staerke * schalter.x);
	} else if (art > 3.5) {
		vec3 f = pow(COLOR.rgb, vec3(2.2));
		c = (f * 2.4 + vec3(0.10) * dot(f, vec3(0.333))) * max(akzent_licht.r, max(akzent_licht.g, akzent_licht.b)) * schalter.y + f * 0.03;
	} else if (art > 2.5) {
		// Salzlampe: innen heller als am Rand
		c = vec3(1.0, 0.34, 0.09) * (0.03 + 1.9 * warm_staerke * schalter.x) * (1.25 - 0.55 * fract(ort.y * 2.2));
	} else if (art < 1.5) {
		c = (akzent_licht * 6.0 + vec3(0.35) * dot(akzent_licht, vec3(0.333))) * schalter.y + vec3(0.02);
	} else {
		float y = abs(ort.y);
		float welle = 0.5 + 0.5 * sin(ort.z * 0.9 + TIME * 0.25);
		c = akzent_licht * schalter.y * mix(1.0, 2.6, smoothstep(0.0, 3.0, y)) * mix(0.8, 1.1, welle) + vec3(0.02);
	}
	ALBEDO = tonwert(c);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
