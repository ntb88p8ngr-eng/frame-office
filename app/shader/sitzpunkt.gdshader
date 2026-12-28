shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
// Sitzpunkte: ein kleiner heller Punkt mit feinem Ring über jedem Platz, immer zum Betrachter gedreht.
// INSTANCE_CUSTOM: x da (0..1), y angezielt (0..1), z eigener Takt

uniform float kraft = 0.62;
uniform vec3 hell : source_color = vec3(1.0, 0.93, 0.82);
uniform vec3 ziel : source_color = vec3(1.0, 0.60, 0.26);

const float FELD = 0.075;            // halbe Kante der Fläche in Metern

varying flat vec4 werte;             // Sichtbarkeit, angezielt, Größe eines Bildpunkts ist egal: fwidth

void vertex() {
	vec3 mitte = MODEL_MATRIX[3].xyz;
	float weit = distance(mitte, CAMERA_POSITION_WORLD);
	float puls = 0.93 + 0.07 * sin(TIME * 1.5 + INSTANCE_CUSTOM.z * 6.283);
	float nah = smoothstep(0.45, 0.95, weit);                 // auf dem eigenen Platz stört nichts
	float fern = 1.0 - smoothstep(6.5, 9.5, weit);
	werte = vec4(INSTANCE_CUSTOM.x * max(nah * fern, INSTANCE_CUSTOM.y * nah) * puls, INSTANCE_CUSTOM.y, 0.0, 0.0);
	float gross = FELD * (1.0 + 0.10 * max(weit - 2.0, 0.0));   // in der Ferne kaum kleiner, sonst flimmert er
	vec3 v = normalize(CAMERA_POSITION_WORLD - mitte);
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), v) + vec3(1e-5, 0.0, 0.0));
	vec3 o = cross(v, r);
	vec3 p = mitte + (r * VERTEX.x + o * VERTEX.y) * 2.0 * gross * step(0.004, werte.x);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float k = fwidth(r) * 1.2 + 0.01;
	float an = werte.y;
	float ring_r = mix(0.42, 0.78, an);
	float punkt = 1.0 - smoothstep(0.15 - k, 0.15 + k, r);
	float ring = 1.0 - smoothstep(0.035, 0.035 + k * 1.4, abs(r - ring_r));
	float schein = 0.16 * (1.0 - smoothstep(0.0, mix(0.5, 0.95, an), r));
	float schatten = 0.35 * (1.0 - smoothstep(0.035, 0.14, min(abs(r - ring_r), max(r - 0.15, 0.0))));   // feiner dunkler Saum, damit er auch vor hellem Leder zu sehen ist
	float a = max(max(punkt, ring * mix(0.55, 1.0, an)), schein);
	ALBEDO = mix(hell, ziel, an) * mix(0.0, 1.0, clamp(a / max(a + schatten * (1.0 - a), 1e-3), 0.0, 1.0));
	ALPHA = clamp(a + schatten * (1.0 - a), 0.0, 1.0) * werte.x * mix(kraft, 1.0, an);
}
