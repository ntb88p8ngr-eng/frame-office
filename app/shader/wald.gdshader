shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
// Eine Schicht des Waldes: gerechnetes Rundbild auf einem Gitter, dessen Abstände stimmen. Bei art 2 steckt in der Deckung die Wassertiefe.

uniform sampler2D bild : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel : source_color, filter_linear_mipmap, repeat_enable;
uniform int art = 0;            // 1 Bäume, 2 Boden mit Bach, 3 Kraut
uniform vec3 auge;              // Mittelpunkt des Rundbilds in der Welt
uniform float wasser = -0.17;   // Höhe des Wasserspiegels in der Welt
uniform float an = 1.0;

varying vec3 ort;

void vertex() {
	float w = 0.0;
	vec3 r = normalize(VERTEX);
	if (art == 1) {
		w = 0.020 * smoothstep(0.1, 0.9, r.y);
	} else if (art == 3) {
		w = 0.010;
	}
	float p = UV.x * 190.0;
	VERTEX += vec3(-r.z, 0.0, r.x) * w * length(VERTEX) * 0.35 * (sin(TIME * 0.9 + p) + 0.5 * sin(TIME * 2.3 + p * 2.7));
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rausch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(zufall(i), zufall(i + vec2(1.0, 0.0)), f.x), mix(zufall(i + vec2(0.0, 1.0)), zufall(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 welle(vec2 q, float t) {
	float a = rausch(q * vec2(2.6, 6.0) - vec2(t * 2.1, 0.0));
	float b = rausch(q * vec2(6.5, 11.0) - vec2(t * 3.6, 0.4 * t) + 7.0);
	float c = rausch(q * vec2(13.0, 21.0) - vec2(t * 5.5, -0.6 * t) + 19.0);
	return vec2(a - 0.5 + 0.6 * (b - 0.5), b - 0.5 + 0.7 * (c - 0.5));
}

vec2 rund(vec3 r) {
	return vec2(atan(r.x, -r.z) / 6.2831853 + 0.5, (radians(90.0) - asin(clamp(r.y, -1.0, 1.0))) / radians(114.0));
}

void fragment() {
	vec4 c;
	if (art == 2) {                         // unter den Füßen läuft das Rundbild zusammen: Schärfe nur nach der Höhe wählen
		float zeilen = float(textureSize(bild, 0).y);
		float stufe = max(log2(max(length(vec2(dFdx(UV.y), dFdy(UV.y))) * zeilen, 1e-4)), 0.0);
		c = textureLod(bild, vec2(UV.x, min(UV.y, 1.0 - 0.6 * exp2(ceil(stufe)) / zeilen)), stufe);
	} else {
		c = texture(bild, UV);
	}
	float a = c.a;
	vec3 f = c.rgb;
	if (art == 2) {
		float tief = clamp((a - 0.2) / 0.8, 0.0, 1.0);
		a = smoothstep(0.06, 0.17, a);
		if (tief > 0.012) {
			// Wo trifft der Blick den Wasserspiegel?
			vec3 v = ort - CAMERA_POSITION_WORLD;
			float s = (wasser - CAMERA_POSITION_WORLD.y) / min(v.y, -1e-3);
			vec3 w = CAMERA_POSITION_WORLD + v * s;
			float fern = length(v) * s;
			vec2 q = w.xz - auge.xz;
			q.y += 1.0 * sin(q.x * 0.33 + 0.5) + 0.55 * sin(q.x * 0.12 - 0.8);      // der Strömung folgen
			vec2 n = welle(q, TIME * 0.55) * smoothstep(0.0, 0.25, tief) * clamp(5.0 / fern, 0.25, 1.0);
			vec3 blick = normalize(v);
			vec3 norm = normalize(vec3(n.x * 0.34, 1.0, n.y * 0.34));
			vec4 grund = texture(bild, UV + n * vec2(0.0045, 0.012) * min(tief * 4.0, 1.0));
			vec3 unten = grund.a > 0.23 ? grund.rgb : c.rgb;
			unten *= mix(vec3(1.0), vec3(0.34, 0.50, 0.42), clamp(tief * 1.5, 0.0, 1.0));
			vec3 r = reflect(blick, norm);
			r.y = abs(r.y) + 0.02;
			vec3 oben = textureLod(spiegel, rund(r), 1.0).rgb;
			float fr = 0.03 + 0.80 * pow(1.0 - clamp(dot(-blick, norm), 0.0, 1.0), 4.2);
			f = mix(unten, oben, clamp(fr, 0.0, 0.85));
			// Schaum an Ufer und Steinen, Glitzer zur Sonne hin
			float saum = smoothstep(0.16, 0.02, tief) * smoothstep(0.52, 0.80, rausch(q * vec2(9.0, 15.0) - vec2(TIME * 1.6, 0.0)));
			float strahn = smoothstep(0.70, 0.86, rausch(q * vec2(2.2, 9.0) - vec2(TIME * 1.1, 0.0))) * 0.07;
			f += vec3(0.62, 0.66, 0.64) * (saum * 0.55 + strahn) * clamp(6.0 / fern, 0.2, 1.0);
			f += vec3(1.0, 0.82, 0.55) * pow(clamp(dot(r, normalize(vec3(-0.33, 0.62, -0.70))), 0.0, 1.0), 90.0) * 0.9;
		}
	}
	if (art >= 2) {                         // das Blätterdach bewegt die Lichtflecken
		float l = rausch(ort.xz * 1.7 + vec2(TIME * 0.21, TIME * 0.13)) * 0.6 + rausch(ort.xz * 4.1 - vec2(TIME * 0.33, 0.0)) * 0.4;
		f *= 1.0 + 0.20 * (l - 0.5) * smoothstep(0.05, 0.5, dot(f, vec3(0.333)));
	}
	ALBEDO = f * an;
	ALPHA = a;
}
