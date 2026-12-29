global uniform float warm_staerke;
global uniform vec3 akzent_licht;
global uniform float belichtung;
global uniform vec4 nebel;          // rgb: Farbe, w: ab hier ist alles Nebel (Meter), 0 = keiner

// Stromsparen: Die Ferne geht in Nebel über, dahinter wird nichts mehr gezeichnet
float dunst(float abstand) {
	return nebel.w > 0.0 ? smoothstep(nebel.w * 0.38, nebel.w * 0.96, abstand) : 0.0;
}

// AgX-Tonwertkurve (vereinfachte Fassung), Ergebnis wieder linear für die Ausgabe
vec3 tonwert(vec3 c) {
	const mat3 ein = mat3(vec3(0.842479062, 0.0423282422, 0.0423756950), vec3(0.0784335999, 0.878468636, 0.0784336), vec3(0.0792237451, 0.0791661274, 0.879142973));
	const mat3 aus = mat3(vec3(1.19687900, -0.0528968517, -0.0529716355), vec3(-0.0980208811, 1.15190312, -0.0980434501), vec3(-0.0990297440, -0.0989611768, 1.15107367));
	c = ein * max(c * belichtung, vec3(1e-6));
	c = clamp((log2(c) + 12.47393) / 16.5, 0.0, 1.0);
	vec3 a = c * c;
	vec3 b = a * a;
	c = 15.5 * b * a - 40.14 * b * c + 31.96 * b - 6.868 * a * c + 0.4298 * a + 0.1191 * c - 0.00232;
	c = max(aus * c, vec3(0.0));
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = l + (c - l) * 1.06;
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

vec2 richtung_uv(vec3 d) {
	return vec2(0.5 + atan(d.x, -d.z) * 0.15915494, acos(clamp(d.y, -1.0, 1.0)) * 0.31830989);
}

// Kleinste Mip-Stufe eines Rundbilds, bei der ein Bildpunkt keine Lichter überspringt: sonst flimmern Spiegelungen in VR.
// dx, dy: Änderung der Blick- oder Spiegelrichtung zum Nachbarpunkt
float ruhige_stufe(vec3 dx, vec3 dy, int breite) {
	return 0.5 * log2(max(dot(dx, dx), dot(dy, dy)) + 1e-12) + log2(float(breite) * 0.15915494);
}

vec3 dekodieren(vec3 e) {
	vec3 y = pow(e, vec3(2.2));
	return 0.6 * y / max(vec3(1.0) - y, vec3(0.012));
}
