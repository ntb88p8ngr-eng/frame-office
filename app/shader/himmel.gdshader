shader_type sky;
#include "gemeinsam.gdshaderinc"

uniform sampler2D stadt : source_color, filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 e = pow(textureLod(stadt, richtung_uv(EYEDIR), max(ruhige_stufe(dFdx(EYEDIR), dFdy(EYEDIR), textureSize(stadt, 0).x) + 0.4, 0.0)).rgb, vec3(0.45454545));
	COLOR = tonwert(dekodieren(e));
	if (nebel.w > 0.0) COLOR = mix(COLOR, nebel.rgb * 1.6, smoothstep(100.0, 40.0, nebel.w) * 0.94);
}
