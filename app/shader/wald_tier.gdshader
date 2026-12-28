shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "wald_wasser.gdshaderinc"
// Tiere und Dinge im Wald: gedämpfte Farben im Licht des Rundbilds, mit der Entfernung im Morgennebel.
// Netz wie bei ding.gdshader: COLOR.rgb Farbe mit Gammakurve, COLOR.a Eckenschatten

uniform float dichte = 0.065;                         // Nebel je Meter
uniform float grundnebel = 0.08;                      // auch ganz nah nie ganz klar
uniform float kraft = 0.55;                           // Leuchtkraft der Farben gegenüber dem Netz
uniform float bunt = 0.62;
instance uniform float schatten = 0.35;               // Anteil Sonne: 0 im Schatten, 1 in der Sonne

varying vec3 ort;
varying vec3 norm;
varying vec3 farbe;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	farbe = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	vec3 v = ort - CAMERA_POSITION_WORLD;
	float weit = length(v);
	vec3 n = normalize(norm);
	vec3 f = max(farbe, vec3(0.0));
	f = mix(vec3(dot(f, vec3(0.30, 0.59, 0.11))), f, bunt) * kraft;
	vec3 himmel = textureLod(spiegel, rund(normalize(n + vec3(0.0, 0.35, 0.0))), 5.5).rgb;
	float oben = n.y * 0.5 + 0.5;
	float sonne = clamp(dot(n, normalize(vec3(-0.33, 0.62, -0.70))) * 0.8 + 0.2, 0.0, 1.0);
	vec3 licht = himmel * mix(0.45, 1.15, oben) + vec3(1.35, 1.05, 0.68) * sonne * schatten;
	vec3 c = f * licht * mix(0.5, 1.0, COLOR.a);
	float nebel = 1.0 - (1.0 - grundnebel) * exp(-max(weit - 1.0, 0.0) * dichte);
	ALBEDO = mix(c, dunst(v / weit), nebel);
}
