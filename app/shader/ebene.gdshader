shader_type canvas_item;
// Kopie eines Bildschirms für seine OpenXR-Ebene
uniform float bgr = 0.0;
uniform float helligkeit = 1.0;

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	COLOR = vec4(mix(c, c.bgr, bgr) * helligkeit, 1.0);
}
