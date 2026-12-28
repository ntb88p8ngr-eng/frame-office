shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Gesicht des Helfers: zwei leuchtende Augen auf dunklem Visier. Bezug sind die Netzkoordinaten, deshalb braucht es keine Textur.

uniform float miene = 0.0;     // 0 ruhig, 1 hört zu, 2 denkt, 3 redet, 4 freut sich, 5 schläft, 6 fragt
uniform float laut = 0.0;      // Pegel des Mikrofons oder der Stimme
uniform float lid = 1.0;       // 1 offen, 0 zu
uniform vec2 blick = vec2(0.0);
uniform vec3 farbe = vec3(0.45, 0.88, 1.0);

varying vec3 p;
varying vec3 n;

void vertex() {
	p = VERTEX;
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float strich(vec2 q, float b, float h, float r) {
	vec2 d = abs(q) - vec2(b, h) + r;
	float a = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
	float w = max(fwidth(a), 0.0002);
	return smoothstep(w, -w, a) + 0.28 * exp(-max(a, 0.0) * 420.0);
}

void fragment() {
	vec2 q = (p.xy - vec2(0.0, 0.030)) - blick * vec2(0.010, 0.006);
	float s = sign(q.x);
	vec2 e = vec2(abs(q.x) - 0.0235, q.y);
	float l = 0.0;
	if (miene < 0.5 || miene > 5.5) {
		float schraeg = miene > 5.5 ? s * 0.0022 : 0.0;
		l = strich(e - vec2(0.0, schraeg), 0.0062, 0.0112 * lid + 0.0011, 0.0060);
	} else if (miene < 1.5) {
		float r = length(e);
		float ring = abs(r - 0.0085 - 0.0035 * laut);
		l = smoothstep(0.0022, 0.0010, ring) + 0.25 * exp(-ring * 420.0) + smoothstep(0.0036, 0.0026, r) * 0.9;
	} else if (miene < 2.5) {
		for (int i = 0; i < 3; i++) {
			float t = TIME * 3.4 - float(i) * 0.7;
			vec2 m = q - vec2((float(i) - 1.0) * 0.0165, 0.0050 * max(sin(t), 0.0));
			float r = length(m);
			l += smoothstep(0.0052, 0.0042, r) * (0.55 + 0.45 * max(sin(t), 0.0)) + 0.2 * exp(-max(r - 0.0045, 0.0) * 420.0);
		}
	} else if (miene < 3.5) {
		l = strich(e - vec2(0.0, 0.0055), 0.0060, 0.0085 * lid + 0.0011, 0.0058);
		float h = 0.0010 + 0.0055 * laut * (0.6 + 0.4 * sin(q.x * 900.0 + TIME * 24.0)) * smoothstep(0.016, 0.004, abs(q.x));
		l += strich(q + vec2(0.0, 0.0140), 0.0130, h, 0.0010);
	} else if (miene < 4.5) {
		float r = length(e + vec2(0.0, 0.0050));
		l = smoothstep(0.0021, 0.0011, abs(r - 0.0100)) * smoothstep(-0.0012, 0.0008, e.y + 0.0045) + 0.12 * exp(-abs(r - 0.0100) * 420.0);
	} else {
		l = strich(e + vec2(0.0, 0.0040), 0.0085, 0.0011, 0.0010) * (0.55 + 0.2 * sin(TIME * 1.3));
	}
	float oben = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 glas = mix(vec3(0.004, 0.005, 0.008), vec3(0.045, 0.055, 0.075), pow(oben, 5.0));
	float zeile = 0.90 + 0.10 * sin(p.y * 5200.0) * (1.0 - smoothstep(0.0, 0.0006, fwidth(p.y)));
	ALBEDO = glas + farbe * min(l, 1.25) * zeile;
}
