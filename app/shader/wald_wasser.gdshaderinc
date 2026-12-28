// Bach im Wald: Lauf und Breite wie in blender/wald.py, damit das Wasser dem Ufer folgt und nie darüber hinaus läuft
uniform sampler2D spiegel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ferne : source_color, filter_linear_mipmap, repeat_enable;   // fernste Schicht: ihre Farbe ist der Nebel
uniform vec3 auge;              // Mittelpunkt des Rundbilds in der Welt
uniform float wasser = -0.17;   // Höhe des Wasserspiegels in der Welt

float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rausch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(zufall(i), zufall(i + vec2(1.0, 0.0)), f.x), mix(zufall(i + vec2(0.0, 1.0)), zufall(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Rauschen, das in der Ferne ruhig wird statt zu flimmern. b: Schritt je Bildpunkt
float ruhig(vec2 q, vec2 mal, vec2 weg, vec2 b) {
	vec2 s = b * mal;
	return mix(rausch(q * mal - weg), 0.5, smoothstep(0.35, 1.0, max(s.x, s.y)));
}

vec2 welle(vec2 q, float t, vec2 b) {
	float a = ruhig(q, vec2(2.6, 6.0), vec2(t * 2.1, 0.0), b);
	float c = ruhig(q, vec2(6.5, 11.0), vec2(t * 3.6 - 7.0, 0.4 * t - 7.0), b);
	float d = ruhig(q, vec2(13.0, 21.0), vec2(t * 5.5 - 19.0, -0.6 * t - 19.0), b);
	return vec2(a - 0.5 + 0.6 * (c - 0.5), c - 0.5 + 0.7 * (d - 0.5));
}

// Rundbild von Himmel und fernen Bäumen in Richtung r
vec2 rund(vec3 r) {
	return vec2(atan(r.x, -r.z + (r.z == 0.0 ? 1e-5 : 0.0)) / 6.2831853 + 0.5, (radians(90.0) - asin(clamp(r.y, -1.0, 1.0))) / radians(114.0));
}

float bach_mitte(float x) {
	return 4.35 + sin(x * 0.33 + 0.5) + 0.55 * sin(x * 0.12 - 0.8) + (x < 0.0 ? 0.012 * x * x : 0.0);
}

float bach_steigung(float x) {
	return 0.33 * cos(x * 0.33 + 0.5) + 0.066 * cos(x * 0.12 - 0.8) + (x < 0.0 ? 0.024 * x : 0.0);
}

float bach_breite(float x) {
	return 1.35 + 0.30 * sin(x * 0.7 + 1.0) + 0.15 * sin(x * 1.9);
}

// x: Weg mit der Strömung, y: quer dazu, -1 und 1 sind die Ufer
vec2 im_bach(vec2 p) {
	float m = bach_steigung(p.x);
	float x = p.x + (p.y - bach_mitte(p.x)) * m / (1.0 + m * m);
	m = bach_steigung(x);
	float quer = (p.y - bach_mitte(x) - m * (p.x - x)) / sqrt(1.0 + m * m);
	return vec2(1.03 * x + (x < 0.0 ? 0.0001 * x * x * x : 0.0), quer / bach_breite(x));
}

// Dunst wie in den gerechneten Bildern: Farbe aus der Ferne in Blickrichtung, etwas über dem Horizont
vec3 dunst(vec3 blick) {
	return textureLod(ferne, rund(normalize(vec3(blick.x, 0.07 * length(blick.xz), blick.z))), 6.0).rgb;
}

// Farbe eines Bodenpunkts unter Wasser. grund: Bild des Bachbetts, tief: 0 bis 1 für 0 bis 60 cm
vec3 bach(vec3 trocken, sampler2D bild, vec2 uv, float tief, vec3 ort, vec3 kamera, float t) {
	vec3 v = ort - kamera;
	float s = (wasser - kamera.y) / min(v.y, -1e-3);          // Wo trifft der Blick den Wasserspiegel?
	vec3 w = kamera + v * s;
	float fern = length(v) * s;
	vec2 q = im_bach(vec2(w.x - auge.x, auge.z - w.z));
	float drin = smoothstep(1.24, 1.12, abs(q.y));
	float mitten = smoothstep(1.1, 0.7, abs(q.y));
	q.y *= 1.35;
	vec2 b = max(fwidth(q), vec2(1e-4));
	b = min(b, vec2(4.0));
	vec2 n = welle(q, t * 0.55, b) * smoothstep(0.0, 0.25, tief) * (0.35 + 0.65 * mitten) * clamp(6.0 / fern, 0.2, 1.0);
	vec3 blick = normalize(v);
	float steil = bach_steigung(w.x - auge.x);                 // Wellen laufen mit dem Bach, nicht quer durchs Bild
	vec2 laengs = normalize(vec2(1.0, -steil));
	vec3 norm = normalize(vec3(n.x * laengs.x - n.y * laengs.y, 2.95, n.x * laengs.y + n.y * laengs.x));
	vec4 grund = texture(bild, uv + n * vec2(0.0045, 0.012) * min(tief * 4.0, 1.0));
	vec3 unten = grund.a > 0.23 ? grund.rgb : trocken;
	unten *= mix(vec3(1.0), vec3(0.34, 0.50, 0.42), clamp(tief * 1.5, 0.0, 1.0));
	vec3 r = reflect(blick, norm);
	r.y = abs(r.y) + 0.02;
	float weit = 1.0 - exp(-max(fern - 4.0, 0.0) * 0.045);
	vec3 nebel = dunst(blick);
	vec3 oben = mix(textureLod(spiegel, rund(r), 1.0 + 2.0 * weit).rgb, nebel, weit);
	float fr = 0.03 + 0.80 * pow(1.0 - clamp(dot(-blick, norm), 0.0, 1.0), 4.2);
	vec3 f = mix(unten, oben, clamp(fr, 0.0, 0.85));
	// Schaum an Ufer und Steinen, Glitzer zur Sonne hin; beides nur in der Nähe
	float nah = exp(-max(fern - 3.0, 0.0) * 0.32);
	float saum = smoothstep(0.13, 0.03, tief) * smoothstep(0.55, 0.82, ruhig(q, vec2(9.0, 15.0), vec2(t * 1.6, 0.0), b)) * nah;
	float strahn = smoothstep(0.70, 0.86, ruhig(q, vec2(2.2, 9.0), vec2(t * 1.1, 0.0), b)) * 0.07 * mitten * clamp(6.0 / fern, 0.0, 1.0);
	f += vec3(0.62, 0.66, 0.64) * (saum * 0.30 + strahn);
	f += vec3(1.0, 0.82, 0.55) * pow(clamp(dot(r, normalize(vec3(-0.33, 0.62, -0.70))), 0.0, 1.0), 90.0) * 0.9 * (1.0 - weit);
	f = mix(f, nebel * 0.84, 1.0 - exp(-max(fern - 8.0, 0.0) * 0.13));      // flussaufwärts verliert er sich im Nebel
	return mix(trocken, f, drin * smoothstep(0.0, 0.035, tief));
}
