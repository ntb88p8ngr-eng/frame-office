// Apartment aus dem Originalmodell: Texturen in zwei Stapeln, Licht vorberechnet. Große Flächen lesen es aus einer Lichtkarte (UV2),
// Kleinteile und Blätter je Ecke aus einem Bild mit Lichtpunkten (PUNKT). COLOR.rgb Farbe, COLOR.a Nummer des Stoffs.
// Weitere Schalter: ZWEI von beiden Seiten sichtbar, SCHRIFT mit Durchsicht, TASTEN drückbar, SCHNITT nur hinter der Spiegelebene,
// LOCH unsichtbar, wo man es durch einen der Badspiegel hindurch sähe.
#ifdef PUNKT
uniform sampler2D licht_a : filter_nearest, repeat_disable;
uniform sampler2D licht_b : filter_nearest, repeat_disable;
uniform sampler2D licht_c : filter_nearest, repeat_disable;
#else
uniform sampler2D licht_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D licht_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D licht_c : filter_linear_mipmap, repeat_disable;
#endif
#ifdef SCHRIFT
uniform sampler2DArray schrift : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#else
uniform sampler2DArray klein : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray gross : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform vec4 stoff[48];              // Ebene (gross + 100, Schrift + 200), Glanz, Metall (-1 leuchtet selbst), Rauheit
uniform vec2 schalter = vec2(1.0);   // Lampen, Neon
uniform vec3 leinwand = vec3(1.0);
uniform sampler2D spiegel_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel_b : filter_linear_mipmap, repeat_enable;
#ifdef SCHNITT
uniform float ebene_z = 0.0;
varying float tief;
#endif
#ifdef TASTEN
uniform float druck[96];
#endif
#ifdef LOCH
const float SPIEGEL_Z = 243.959;
const vec4 SPIEGEL = vec4(8.571, 1.765, 9.535, 1.765);
varying vec3 wo;
#endif

varying flat int nr;
varying vec3 grund;
varying vec3 norm;
#ifdef PUNKT
varying vec3 licht_ecke;
#endif

vec3 mischen(vec3 a, vec3 b, vec3 c) {
	return a * warm_staerke * schalter.x + b * max(akzent_licht.r, max(akzent_licht.g, akzent_licht.b)) * schalter.y + c * leinwand;
}

void vertex() {
	nr = int(COLOR.a * 255.0 + 0.5);
	grund = pow(COLOR.rgb, vec3(2.2));
#ifdef TASTEN
	// Welche Taste das ist, steht im Grün; die Kappen und ihre Schrift sind grau
	int t = int(COLOR.g * 255.0 + 0.5);
	VERTEX.y -= druck[t] * 0.0026;
	grund = mix(vec3(0.565, 0.537, 0.494), vec3(0.067, 0.094, 0.129), step(0.5, COLOR.b));
	grund = COLOR.b > 0.95 ? vec3(0.48, 0.11, 0.035) : grund;
#ifdef SCHRIFT
	grund = vec3(pow(COLOR.r, 2.2));
#endif
#endif
	norm = mat3(MODEL_MATRIX) * NORMAL;
#ifdef SCHNITT
	tief = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z - ebene_z;
#endif
#ifdef LOCH
	wo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
#ifdef PUNKT
	licht_ecke = mischen(textureLod(licht_a, UV2, 0.0).rgb, textureLod(licht_b, UV2, 0.0).rgb, textureLod(licht_c, UV2, 0.0).rgb);
#endif
}

void fragment() {
#ifdef SCHNITT
	if (tief < 0.0) discard;
#endif
#ifdef LOCH
	vec3 weg = wo - CAMERA_POSITION_WORLD;
	vec2 p = CAMERA_POSITION_WORLD.xy + weg.xy * ((SPIEGEL_Z - CAMERA_POSITION_WORLD.z) / weg.z);
	if (wo.z > SPIEGEL_Z && min(distance(p, SPIEGEL.xy), distance(p, SPIEGEL.zw)) < 0.4285) discard;
#endif
	vec4 s = stoff[nr];
	vec3 farbe = grund;
#ifdef SCHRIFT
	vec4 t = texture(schrift, vec3(UV, s.x - 200.0));
	farbe *= t.rgb;
	ALPHA = t.a;
#else
	if (s.x > 99.5) {
		farbe *= texture(gross, vec3(UV, s.x - 100.0)).rgb;
	} else if (s.x > 0.5) {
		farbe *= texture(klein, vec3(UV, s.x)).rgb;
	}
#endif
#ifdef PUNKT
	vec3 licht = licht_ecke;
#else
	vec3 licht = mischen(texture(licht_a, UV2, -0.5).rgb, texture(licht_b, UV2, -0.5).rgb, texture(licht_c, UV2, -0.5).rgb);
#endif
	vec3 n = normalize(norm);
#ifdef ZWEI
	n = FRONT_FACING ? n : -n;
#endif
	// Glanz wie überall im Haus: die Umgebung stark verwischt in Richtung der Fläche, unabhängig vom Kopf
	vec2 uv = richtung_uv(normalize(n + vec3(1e-4)));
	float lod = 4.6 + 1.2 * s.w;
	vec3 bild = textureLod(spiegel_a, uv, lod).rgb * max(warm_staerke * schalter.x, 0.35) + textureLod(spiegel_b, uv, lod).rgb * max(akzent_licht.r, max(akzent_licht.g, akzent_licht.b)) * schalter.y;
	bild *= min(1.0, 0.9 / max(max(bild.r, bild.g), max(bild.b, 0.001)));
	float nah = clamp(dot(licht, vec3(0.6)) * 4.0 + 0.25, 0.0, 1.0);
	licht *= 0.90;
	vec3 matt = farbe * licht + bild * s.y * 0.22 * nah;
	vec3 schein = (bild * 0.55 + licht * 0.45) * (0.72 + 0.28 * n.y);
	vec3 c = tonwert(mix(matt, schein * farbe, max(s.z, 0.0) * 0.8));
	c = s.z < -0.5 ? farbe : c;                                    // der kleine Systemmonitor
	ALBEDO = mix(c, nebel.rgb, dunst(length(VERTEX)));
}
