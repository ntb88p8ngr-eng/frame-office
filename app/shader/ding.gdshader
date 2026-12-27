shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Bewegliche Dinge und Figuren: Licht wird genähert, nichts wird zur Laufzeit beleuchtet.
//
// Netz:      COLOR.rgb  Farbe mit Gammakurve (Farbe^(1/2.2)), COLOR.a = Deckung der Eckenschatten (1 = offen)
//            UV         x Rauheit, y Metall
//            UV2        x Leuchtkraft, y 0 = leuchtet in eigener Farbe, 1 = in der Akzentfarbe
// Je Instanz (set_instance_shader_parameter):
//   licht_a   warme Lampen, wird mit warm_staerke und schalter.x malgenommen
//   licht_b   Lichtlinien, wird mit akzent_licht und schalter.y malgenommen
//   licht_c   Stadt und Himmel, bleibt auch bei ausgeschaltetem Licht
//   zusatz    kleines Licht in der Nähe (Flamme, Flipper), linear
//   toenung   Farbfaktor, w = Leuchtkraft der leuchtenden Teile (0 aus, 1 normal)
//   hervor    0..1, heller Rand für „lässt sich greifen“
// Je Material (Lager.stoff): spiegel_a, spiegel_b Rundbild des Raums, kasten_min/max/ort sein Quader,
// nach_lokal für gedrehte Räume, schalter Lampen und Lichtlinien des Raums, stadt_richtung woher das Himmelslicht kommt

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
varying vec3 grund;
varying vec3 leucht;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 f = pow(COLOR.rgb, vec3(2.2));
	grund = f * toenung.rgb;
	leucht = mix(grund, akzent_licht, UV2.y) * UV2.x * toenung.w;
}

void fragment() {
	float warm = warm_staerke * schalter.x;
	vec3 akzent = akzent_licht * schalter.y;
	vec3 v = normalize(CAMERA_POSITION_WORLD - ort);
	vec3 n = normalize(norm);
	float oben = n.y * 0.5 + 0.5;
	float stadt = clamp(dot(n, stadt_richtung) * 0.55 + 0.45, 0.0, 1.0);
	vec3 licht = licht_a * warm * mix(0.30, 1.15, oben * oben) + licht_b * akzent * mix(1.0, 0.7, oben) + licht_c * (0.35 + 1.5 * stadt * stadt) + zusatz;

	vec3 r = mat3(nach_lokal) * reflect(-v, n) + vec3(1e-5);
	vec3 o = (nach_lokal * vec4(ort, 1.0)).xyz;
	vec3 t = max((kasten_max - o) / r, (kasten_min - o) / r);
	vec3 d = normalize(o + r * max(min(min(t.x, t.y), t.z), 0.0) - kasten_ort);
	float knick = min(length(fwidth(norm)) * 1.0, 0.7);
	float rau = clamp(UV.x + knick, 0.03, 1.0);
	vec2 uv = richtung_uv(d);
	float lod = max(max(rau * 6.5, 1.5), ruhige_stufe(dFdx(d), dFdy(d), textureSize(spiegel_a, 0).x) + 1.0);
	vec3 bild = textureLod(spiegel_a, uv, lod).rgb * max(warm, 0.10) + textureLod(spiegel_b, uv, lod).rgb * akzent;
	bild = min(bild, vec3(mix(3.0, 0.6, smoothstep(0.08, 0.36, rau)))) + zusatz * (1.0 - rau) * 0.25;
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float f = 0.045 + (max(1.0 - rau, 0.045) - 0.045) * pow(1.0 - nv, 5.0) * (1.0 - knick);
	vec3 matt = grund * licht + bild * f;
	vec3 blank = bild * grund + grund * licht * 0.12;
	vec3 c = mix(matt, blank, UV.y) + leucht * 1.7;
	c += hervor * vec3(1.0, 0.72, 0.45) * (0.05 + 0.75 * pow(1.0 - nv, 3.0));
	ALBEDO = tonwert(c);
}
