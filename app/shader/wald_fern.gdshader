shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, depth_draw_opaque;
#include "wald_wasser.gdshaderinc"
// Die fernste Schicht des Waldes, ohne Lücken. In der Deckung steckt die Wassertiefe: Der Bach verschwindet erst im Nebel.

uniform sampler2D bild : source_color, filter_linear_mipmap, repeat_enable;
uniform float an = 1.0;

varying vec3 ort;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(bild, UV);
	float tief = clamp((c.a - 0.2) / 0.8, 0.0, 1.0);
	// Das Gitter ist hier grob: die Richtung zählt, vom Mittelpunkt des Bildes aus gesehen
	vec3 nass = bach(c.rgb, bild, UV, tief, ort, CAMERA_POSITION_WORLD, TIME);
	ALBEDO = (tief > 0.0 ? nass : c.rgb) * an;
}
