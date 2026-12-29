shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Bildschirm: Aus der Nähe wird Schrift leicht nachgeschärft, aus der Ferne wird über die ganze Fläche eines Bildpunkts gemittelt.
// So bleibt kleine Schrift scharf und flimmert nicht.

uniform sampler2D bild : source_color, filter_linear, repeat_disable;
uniform float helligkeit = 1.0;
uniform float bgr = 0.0;
uniform float schaerfe = 0.35;
global uniform vec4 nebel;

void fragment() {
	vec2 g = vec2(textureSize(bild, 0));
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	float fuss = max(length(dx * g), length(dy * g));      // Bildpunkte des Schirms je Bildpunkt der Brille
	vec3 c = vec3(0.0);
	if (fuss < 2.6) {
		vec3 e = texture(bild, UV + dx * 0.125 + dy * 0.375).rgb + texture(bild, UV - dx * 0.125 - dy * 0.375).rgb
			+ texture(bild, UV + dx * 0.375 - dy * 0.125).rgb + texture(bild, UV - dx * 0.375 + dy * 0.125).rgb;
		e *= 0.25;
		vec2 w = max(1.0, fuss) / g;
		vec3 um = (texture(bild, UV + vec2(w.x, 0.0)).rgb + texture(bild, UV - vec2(w.x, 0.0)).rgb
			+ texture(bild, UV + vec2(0.0, w.y)).rgb + texture(bild, UV - vec2(0.0, w.y)).rgb) * 0.25;
		c = clamp(e + (e - um) * schaerfe, min(e, um), max(vec3(1.0), e));
	} else {
		int n = int(clamp(ceil(fuss * 0.55), 2.0, 6.0));
		for (int y = 0; y < n; y++) {
			for (int x = 0; x < n; x++) {
				vec2 o = (vec2(float(x), float(y)) + 0.5) / float(n) - 0.5;
				c += textureLod(bild, UV + dx * o.x * 1.15 + dy * o.y * 1.15, 0.0).rgb;
			}
		}
		c /= float(n * n);
	}
	ALBEDO = mix(c, c.bgr, bgr) * helligkeit;
	if (nebel.w > 0.0) ALBEDO = mix(ALBEDO, nebel.rgb, smoothstep(nebel.w * 0.5, nebel.w * 0.97, length(VERTEX)));
}
