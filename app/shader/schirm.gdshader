shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Bildschirm: vier Abtastungen je Pixel, damit kleine Schrift ruhig bleibt

uniform sampler2D bild : source_color, filter_linear, repeat_disable;
uniform float helligkeit = 1.0;
uniform float bgr = 0.0;

void fragment() {
	vec2 dx = dFdx(UV) * 0.375, dy = dFdy(UV) * 0.375;
	vec3 c = texture(bild, UV + dx * 0.33 + dy).rgb + texture(bild, UV - dx * 0.33 - dy).rgb
		+ texture(bild, UV + dx - dy * 0.33).rgb + texture(bild, UV - dx + dy * 0.33).rgb;
	ALBEDO = mix(c, c.bgr, bgr) * 0.25 * helligkeit;
}
