shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "res://shader/gemeinsam.gdshaderinc"
// Der runde Spiegel an der Garderobe: ein Rundbild des Wohnraums von genau dieser Stelle, auf den Raum bezogen entzerrt

uniform sampler2D rundbild : filter_linear_mipmap, repeat_enable;
uniform vec3 kasten_min;
uniform vec3 kasten_max;
uniform vec3 mitte;

varying vec3 ort;
varying vec3 norm;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 v = normalize(ort - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, normalize(norm));
	vec3 weg = max((kasten_max - ort) / r, (kasten_min - ort) / r);
	vec3 p = ort + r * min(min(weg.x, weg.y), weg.z) - mitte;
	vec3 d = normalize(p);
	float stufe = max(ruhige_stufe(dFdx(d), dFdy(d), textureSize(rundbild, 0).x), 0.0);
	ALBEDO = mix(tonwert(textureLod(rundbild, richtung_uv(d), stufe).rgb * 0.92), nebel.rgb, dunst(length(VERTEX)));
}
