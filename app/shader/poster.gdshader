shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "gemeinsam.gdshaderinc"
// Plakat an der Wand: das Raumlicht als ruhiger Mittelwert, ohne Spiegelung

uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 licht_a = vec3(0.3);
uniform vec3 licht_b = vec3(0.2);
uniform vec3 licht_c = vec3(0.03);
uniform float leuchtet = 0.0;

void fragment() {
	vec3 t = texture(bild, UV).rgb;
	vec3 l = licht_a * warm_staerke + licht_b * akzent_licht + licht_c;
	float h = max(dot(l, vec3(0.333)), 1e-4);
	l = mix(l, vec3(h), 0.45) * 2.6;               // Farben bleiben erkennbar, auch in warmem Licht
	ALBEDO = mix(tonwert(t * l), t, leuchtet);
	ALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));
}
