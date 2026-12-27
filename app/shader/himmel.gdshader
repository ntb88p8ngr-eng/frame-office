shader_type sky;
#include "gemeinsam.gdshaderinc"

uniform sampler2D stadt : source_color, filter_linear, repeat_enable;

void sky() {
	vec3 e = pow(textureLod(stadt, richtung_uv(EYEDIR), 0.0).rgb, vec3(0.45454545));
	COLOR = tonwert(dekodieren(e));
}
