shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
#include "gemeinsam.gdshaderinc"
// Fensterfläche im Spiegelbild des Bodens: zeigt den gespiegelten Himmel

uniform sampler2D stadt : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 ort;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(ort - CAMERA_POSITION_WORLD);
	d.y = -d.y;
	vec3 e = pow(textureLod(stadt, richtung_uv(d), max(ruhige_stufe(dFdx(d), dFdy(d), textureSize(stadt, 0).x) + 0.7, 0.0)).rgb, vec3(0.45454545));
	ALBEDO = tonwert(dekodieren(e));
}
