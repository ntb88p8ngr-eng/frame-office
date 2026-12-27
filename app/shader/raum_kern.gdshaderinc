
uniform sampler2D licht_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D licht_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D licht_c : filter_linear_mipmap, repeat_disable, hint_default_black; // Stadt, immer an
uniform vec2 schalter = vec2(1.0);   // Lampen, Lichtlinien
uniform float fugen = 0.0;           // Fliesen: Abstand der Fugen in Metern
uniform mat4 nach_lokal = mat4(1.0); // gedrehte Räume rechnen im Maß ihres Vorbilds
uniform vec3 kasten_min = vec3(-5.0, 0.0, -6.0);
uniform vec3 kasten_max = vec3(9.4, 3.4, 6.0);
uniform vec3 kasten_ort = vec3(0.2, 1.45, 0.0);
#ifdef BILD
uniform sampler2D bilder : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D struktur : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float struktur_mass = 1.0;
uniform float struktur_kraft = 0.0;
uniform float rauheit = 0.5;
uniform float metall = 0.0;
uniform float glanz = 0.04;
uniform float gespiegelt = 0.0;
uniform vec3 toenung = vec3(1.0);

varying vec3 ort;
varying vec3 norm;
varying vec3 grund;

void vertex() {
	mat4 m = nach_lokal * MODEL_MATRIX;
	ort = (m * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(m) * NORMAL);
	grund = pow(COLOR.rgb, vec3(2.2)) * toenung;
}

void fragment() {
	float s = mix(1.0, -1.0, gespiegelt);
	vec3 sp = vec3(1.0, s, 1.0);
	vec3 p = ort * sp;
	vec3 v = normalize((nach_lokal * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - ort) * sp;
	vec3 n = normalize(norm * sp);
	vec3 farbe = grund;
	float st = 0.5;
#ifdef BILD
	farbe = texture(bilder, UV).rgb * 0.82;
#endif
	if (struktur_kraft > 0.0) {
		st = texture(struktur, UV * struktur_mass).r;
		farbe *= mix(1.0, st * 2.0, struktur_kraft);
	}
	if (fugen > 0.0) {
		vec2 g = abs(fract(UV / fugen + 0.5) - 0.5) * fugen, b = fwidth(UV);
		vec2 k = smoothstep(vec2(0.0022) + b, vec2(0.0022), g) * clamp(0.0044 / max(b, vec2(0.0001)), 0.0, 1.0);
		farbe *= 1.0 - 0.55 * max(k.x, k.y);
	}
	vec3 warm = vec3(warm_staerke * schalter.x);
	vec3 akzent = akzent_licht * schalter.y;
	vec3 licht = texture(licht_a, UV2, -0.5).rgb * warm + texture(licht_b, UV2, -0.5).rgb * akzent + texture(licht_c, UV2, -0.5).rgb;
	warm = max(warm, vec3(0.10));         // Spiegelungen der Stadt bleiben auch ohne Lampen

	vec3 r = reflect(-v, n);
	vec3 rr = r + vec3(1e-5);
	vec3 t = max((kasten_max - p) / rr, (kasten_min - p) / rr);
	float weg = min(min(t.x, t.y), t.z);
	vec3 d = normalize(p + r * max(weg, 0.0) - kasten_ort);
	// Wo die Fläche innerhalb eines Pixels umknickt (Fasen), rauer rechnen: verhindert Glitzern in VR
	float knick = min(length(fwidth(norm)) * 1.2, 0.8);
	float rau = clamp(rauheit + knick + (st - 0.5) * struktur_kraft * 0.08, 0.02, 1.0);
	float lod = max(max(rau * 6.5, 1.5), ruhige_stufe(dFdx(d), dFdy(d), textureSize(spiegel_a, 0).x) + 1.0);
	vec2 uv = richtung_uv(d);
	vec3 bild = textureLod(spiegel_a, uv, lod).rgb * warm + textureLod(spiegel_b, uv, lod).rgb * akzent;
	// Auf rauen Flächen dürfen einzelne Lampen nicht als helle Punkte aufblitzen
	bild *= min(1.0, mix(3.0, 0.6, smoothstep(0.08, 0.36, rau)) / max(max(bild.r, bild.g), max(bild.b, 0.001)));
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float f = glanz + (max(1.0 - rau, glanz) - glanz) * pow(1.0 - nv, 5.0) * (1.0 - knick);
	float nah = clamp(dot(licht, vec3(0.6)) * 4.0 + 0.25, 0.0, 1.0);
	vec3 matt = farbe * licht + bild * f * nah;
	vec3 blank = bild * farbe * mix(0.75, 1.0, nah);
	ALBEDO = tonwert(mix(matt, blank, metall));
}
