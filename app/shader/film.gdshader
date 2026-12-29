shader_type canvas_item;
// Filmbild aus einer Graustufentextur: oben die Helligkeit, darunter links U und rechts V in halber Größe
uniform sampler2D film : filter_linear, repeat_disable;
uniform vec2 farbraum = vec2(709.0, 0.0);
uniform float hell = 1.0;

void fragment() {
	vec2 g = vec2(textureSize(film, 0));
	vec2 y_uv = vec2(UV.x, min(UV.y * (2.0 / 3.0), 2.0 / 3.0 - 0.5 / g.y));
	vec2 c = clamp(UV, vec2(1.5 / g.x, 1.0 / g.y), vec2(1.0) - vec2(1.5 / g.x, 2.0 / g.y));      // nicht in die Nachbarfläche hinein
	float y = texture(film, y_uv).r;
	float u = texture(film, vec2(c.x * 0.5, 2.0 / 3.0 + c.y / 3.0)).r - 0.50196;
	float v = texture(film, vec2(0.5 + c.x * 0.5, 2.0 / 3.0 + c.y / 3.0)).r - 0.50196;
	if (farbraum.y < 0.5) {
		y = (y - 0.062745) * 1.164384;
		u *= 1.138393;
		v *= 1.138393;
	}
	vec3 f = farbraum.x < 650.0 ? vec3(y + 1.402 * v, y - 0.344136 * u - 0.714136 * v, y + 1.772 * u)
		: vec3(y + 1.5748 * v, y - 0.187324 * u - 0.468124 * v, y + 1.8556 * u);
	COLOR = vec4(clamp(f, vec3(0.0), vec3(1.0)) * hell, 1.0);
}
