shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, depth_draw_always, skip_vertex_transform;
// Zeichnet das Klarbild auf ein Netz, das der echten Umgebung folgt: jeder Punkt liegt in der gemessenen Entfernung,
// darum stimmt der Blick für jedes Auge, obwohl die Kameras etwas neben den Augen sitzen.

uniform sampler2D tiefe : filter_linear, repeat_disable;
uniform sampler2D bild_l : filter_linear, repeat_disable;
uniform sampler2D bild_r : filter_linear, repeat_disable;
uniform mat4 welt_l;             // Welt aus Kopf bei der Aufnahme
uniform mat4 welt_r;
uniform mat4 kam_l;              // Kamera aus Kopf
uniform mat4 kam_r;
uniform vec4 fc_l;
uniform vec4 fc_r;
uniform vec4 k_l;
uniform vec4 k_r;
uniform vec2 mass;
uniform vec3 toenung = vec3(1.0);
uniform float deckung = 1.0;
uniform int auge = -1;           // Prüfung ohne Brille: 0 links, 1 rechts

const vec2 FELD = vec2(1.20, 1.05);
const float KIPP = -0.14;
const float WEIT = 180.0;           // dahinter endet das Blickfeld der App

varying vec3 eigen;              // Bildpunkt und Winkel in der Kamera vor diesem Auge
varying vec3 andere;
varying flat int seite;

vec3 abbilden(mat4 m, vec4 fc, vec4 k, vec3 p) {
	vec3 c = (m * vec4(p, 1.0)).xyz;
	float r = length(c.xy), t = atan(r, c.z), q = t * t;
	float d = t * (1.0 + q * (k.x + q * (k.y + q * (k.z + q * k.w))));
	return vec3((fc.xy * c.xy * (r > 1e-6 ? d / r : 1.0) + fc.zw) / mass, t);
}

void vertex() {
	seite = auge >= 0 ? auge : int(VIEW_INDEX);
	vec2 a = (UV * 2.0 - 1.0) * FELD;
	float n = KIPP - a.y;
	vec3 d = vec3(sin(a.x) * cos(n), sin(n), -cos(a.x) * cos(n));
	float iw = clamp(textureLod(tiefe, UV, 0.0).r, 0.05, 5.0);
	vec3 p = d / iw;
	vec3 l = abbilden(kam_l, fc_l, k_l, p), r = abbilden(kam_r, fc_r, k_r, p);
	eigen = seite == 0 ? l : r;
	andere = seite == 0 ? r : l;
	vec4 o = (seite == 0 ? welt_l : welt_r) * vec4(p, 1.0);
	// Vom Auge aus weggestreckt: im Bild bleibt jeder Punkt, wo er ist, liegt aber hinter allem Virtuellen.
	// (POSITION selbst zu setzen bringt manche Treiber beim Zeichnen für beide Augen zum Absturz.)
	vec3 s = (VIEW_MATRIX * o).xyz;
	s -= EYE_OFFSET;
	VERTEX = EYE_OFFSET + s * (WEIT / (length(s) + 1.5));
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float weich(sampler2D s, vec2 uv) {        // Catmull-Rom: schärfer als einfaches Mischen
	vec2 g = vec2(textureSize(s, 0)), q = uv * g, m = floor(q - 0.5) + 0.5, f = q - m;
	vec2 a = f * (-0.5 + f * (1.0 - 0.5 * f)), b = 1.0 + f * f * (-2.5 + 1.5 * f), c = f * (0.5 + f * (2.0 - 1.5 * f)), d = f * f * (-0.5 + 0.5 * f);
	vec2 bc = b + c, t = (m + c / bc) / g, l = (m - 1.0) / g, r = (m + 2.0) / g;
	vec2 e = vec2(textureLod(s, vec2(t.x, l.y), 0.0).r, 1.0) * bc.x * a.y + vec2(textureLod(s, vec2(l.x, t.y), 0.0).r, 1.0) * a.x * bc.y
		+ vec2(textureLod(s, t, 0.0).r, 1.0) * bc.x * bc.y + vec2(textureLod(s, vec2(r.x, t.y), 0.0).r, 1.0) * d.x * bc.y
		+ vec2(textureLod(s, vec2(t.x, r.y), 0.0).r, 1.0) * bc.x * d.y;
	return clamp(e.x / e.y, 0.0, 1.0);
}

void fragment() {
	float rand = 1.0 - smoothstep(1.36, 1.46, eigen.z);
	float ersatz = 1.0 - smoothstep(1.36, 1.46, andere.z);
	float v = 0.0;
	if (rand > 0.0) {
		v = (seite == 0 ? weich(bild_l, eigen.xy) : weich(bild_r, eigen.xy)) * rand;
	}
	if (rand < 1.0 && ersatz > 0.0) {
		v += (seite == 0 ? texture(bild_r, andere.xy).r : texture(bild_l, andere.xy).r) * (1.0 - rand);
	}
	ALBEDO = v * v * toenung;
	ALPHA = deckung * max(rand, ersatz);
}
