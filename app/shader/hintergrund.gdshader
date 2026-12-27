shader_type canvas_item;

uniform vec3 c0 : source_color;
uniform vec3 c1 : source_color;
uniform vec3 c2 : source_color;

void fragment() {
	vec2 p = UV * vec2(1.78, 1.0);
	float t = TIME * 0.05;
	float a = sin(p.x * 1.7 + t * 2.0 + sin(p.y * 2.3 - t) * 1.2) * 0.5 + 0.5;
	float b = sin(p.y * 2.1 - t * 1.6 + cos(p.x * 1.9 + t) * 1.4 + 1.7) * 0.5 + 0.5;
	float bogen = smoothstep(0.42, 0.0, abs(p.y - 0.62 - 0.20 * sin(p.x * 1.6 + t * 1.3)));
	vec3 c = mix(c0, c2, a * 0.75 * (1.0 - UV.y * 0.5));
	c = mix(c, c1, bogen * (0.25 + 0.55 * b));
	c *= 0.82 + 0.25 * (1.0 - UV.y);
	c += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
	COLOR = vec4(c, 1.0);
}
