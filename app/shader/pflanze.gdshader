shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
#include "gemeinsam.gdshaderinc"

uniform float wind = 1.0;
uniform vec2 schalter = vec2(1.0);

varying vec3 licht;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = clamp(abs(w.y) - 0.5, 0.0, 1.5) * 0.004 * wind;
	VERTEX.x += sin(TIME * 0.9 + w.z * 3.0 + w.x) * k;
	VERTEX.z += cos(TIME * 0.7 + w.x * 3.0) * k;
	vec3 a = pow(COLOR.rgb, vec3(2.2)) * 4.0;
	float l = max(dot(a, vec3(0.3333)), 0.0004);
	vec3 ton = mix(vec3(1.0), a / l, 0.8);
	licht = a * warm_staerke * schalter.x + ton * (UV2.x * akzent_licht * schalter.y + UV2.y * vec3(0.92, 0.96, 1.18));
}

void fragment() {
	ALBEDO = tonwert(licht);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
