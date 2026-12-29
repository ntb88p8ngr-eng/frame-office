shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Gebürstete Aufzugtür mit Fugen; Glanz hängt nur an der Fläche, nicht am Kopf

uniform vec2 schalter = vec2(1.0);
uniform vec2 oeffnung = vec2(-1e6, 1e6);      // von bis in z: Was darüber hinausgeht, steckt in der Wand
varying vec3 p;
varying vec3 n;

void vertex() {
	float z = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
	VERTEX.z += clamp(z, oeffnung.x, oeffnung.y) - z;
	p = VERTEX;
	n = NORMAL;
}

float zufall(float x) {
	return fract(sin(x * 91.7) * 4375.85);
}

float linie(float x, float b) {
	return 1.0 - smoothstep(b, b + max(fwidth(x), 0.0008), abs(x));
}

void fragment() {
	float h = p.y / 2.24 + 0.5;
	float strich = 1.0 - clamp(fwidth(p.z) * 260.0, 0.0, 1.0);
	float b = (zufall(floor(p.z * 700.0)) - 0.5) * 0.10 * strich;
	float glanz = 0.42 + 0.30 * smoothstep(0.35, 1.0, h) + 0.30 * exp(-pow((p.z - 0.10) * 7.0, 2.0)) + 0.14 * exp(-pow((p.z + 0.17) * 11.0, 2.0));
	vec3 c = vec3(0.60, 0.575, 0.55) * (glanz + b);
	float fuge = max(linie(p.y + 0.12, 0.0022), linie(p.y - 0.62, 0.0022));
	float kante = smoothstep(0.290, 0.277, abs(p.z)) * 0.55 + 0.45;
	c *= mix(1.0, 0.30, fuge) * kante;
	c = mix(c, vec3(0.62, 0.40, 0.18), linie(p.y - 0.25, 0.0045) * 0.9);     // schmales Messingband
	if (abs(n.x) < 0.5) {
		c *= 0.35;
	}
	c *= vec3(0.33, 0.29, 0.24) * warm_staerke * schalter.x + akzent_licht * 0.30 * schalter.y + vec3(0.010, 0.012, 0.018);
	ALBEDO = tonwert(c);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
