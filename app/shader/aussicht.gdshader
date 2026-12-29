shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
#include "res://shader/gemeinsam.gdshaderinc"
// Himmel und Häuser aus dem Originalmodell des Apartments

uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float mit_bild = 0.0;
uniform float hell = 1.0;

varying vec4 grund;

void vertex() {
	grund = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
}

void fragment() {
	vec3 c = grund.rgb;
	if (mit_bild > 0.5) {
		vec3 t = texture(bild, UV).rgb;
		c = grund.a > 0.999 ? c * t : mix(c, t, grund.a);          // Kuppel: das Bild geht zum Scheitel hin in eine Farbe über
	}
	ALBEDO = c * hell;
	if (nebel.w > 0.0) ALBEDO = mix(ALBEDO, nebel.rgb * 1.6, smoothstep(100.0, 40.0, nebel.w) * 0.94);
}
