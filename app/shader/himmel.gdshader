shader_type sky;
#include "gemeinsam.gdshaderinc"

uniform sampler2D stadt : source_color, filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 e = pow(textureLod(stadt, richtung_uv(EYEDIR), max(ruhige_stufe(dFdx(EYEDIR), dFdy(EYEDIR), textureSize(stadt, 0).x) + 0.4, 0.0)).rgb, vec3(0.45454545));
	COLOR = tonwert(dekodieren(e));
}
