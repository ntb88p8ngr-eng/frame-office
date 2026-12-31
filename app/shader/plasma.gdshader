shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;
// Plasmastrahl: dreht sich nur um seine eigene Achse zur Kamera

uniform float schub = 0.5;
uniform vec3 innen = vec3(0.85, 0.96, 1.0);
uniform vec3 aussen = vec3(0.12, 0.42, 1.0);

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 achse = normalize(MODEL_MATRIX[1].xyz);
	vec3 zur = normalize(CAMERA_POSITION_WORLD - o);
	vec3 quer = normalize(cross(achse, zur) + vec3(1e-5));
	float l = mix(0.45, 1.5, schub);
	VERTEX = (VIEW_MATRIX * vec4(o + quer * VERTEX.x + achse * VERTEX.y * l, 1.0)).xyz;
}

float rausch(vec2 p) {
	return 0.5 + 0.25 * sin(p.x * 3.1 + 1.7 * sin(p.y * 1.3)) + 0.25 * sin(p.y * 2.3 + 1.3 * sin(p.x * 2.1));
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = UV.y;                                   // 0 an der Düse
	float t = TIME * 9.0;
	float w = rausch(vec2(x * 2.0, y * 9.0 - t)) * 0.7 + rausch(vec2(x * 4.0 + 5.0, y * 17.0 - t * 1.7)) * 0.3;
	float b = mix(0.62, 0.10, pow(y, 0.75)) * (0.86 + 0.28 * w);
	float k = 1.0 - smoothstep(0.0, b, abs(x));
	float raute = 0.75 + 0.25 * cos(y * 30.0);         // Stoßwellen im Strahl
	float ende = pow(1.0 - y, 0.85);
	// Zwei gegenläufige Leuchtfäden um den hellen Kern.
	float faden = abs(abs(x) - b * abs(sin(y * 13.0 - t * 0.32)));
	float spirale = (1.0 - smoothstep(0.02, 0.085, faden)) * smoothstep(0.0, 0.12, y);
	vec3 c = mix(aussen, innen, clamp(k * k * 1.4 * (1.0 - y * 0.8), 0.0, 1.0));
	ALBEDO = (c * k * raute + aussen * (0.63 * spirale + k * 0.22)) * ende * (0.9 + 1.1 * schub);
}
