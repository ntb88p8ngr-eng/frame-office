shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Gleiche Reaktionen für alle drei Monitore. Die UVs liegen auf der gewölbten Scheibe.
uniform int typ = 0;           // 0 PIP, 1 BOLT, 2 KITE
uniform float miene = 0.0;     // 0 ruhig, 1 hört, 2 denkt, 3 redet, 5 schläft, 6 fragt
uniform float laut = 0.0;
uniform float lid = 1.0;
uniform vec2 blick = vec2(0.0);
uniform vec3 farbe = vec3(0.15, 0.92, 1.0);

float licht(float dist, float pixel) {
	return 1.0 - smoothstep(-pixel, pixel, dist) + 0.21 * exp(-max(dist, 0.0) * 32.0);
}

float balken(vec2 p, vec2 mass, float r) {
	vec2 d = abs(p) - mass + r;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
}

float linie(vec2 p, vec2 a, vec2 b) {
	vec2 v = b - a;
	return length(p - a - v * clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0));
}

void fragment() {
	vec2 mass = typ == 0 ? vec2(1.882, 1.207) : (typ == 1 ? vec2(1.707, 0.875) : vec2(1.756, 0.92));
	vec2 p = (UV - vec2(0.5)) * vec2(mass.x, -mass.y);
	float pixel = max(fwidth(p.x), fwidth(p.y)) * 0.65 + 0.001;
	vec2 q = p - blick * vec2(0.090, 0.052);
	vec2 e = vec2(abs(q.x) - 0.37, q.y - 0.045);
	vec3 glas = mix(vec3(0.002, 0.006, 0.014), vec3(0.027, 0.046, 0.076), pow(1.0 - UV.y, 4.0));
	float l = 0.0;
	vec3 extra = vec3(0.0);
	if (miene == 0.0) {
		// In Ruhe nur blinzeln. Jede Figur behält ihre eigene Augenform.
		vec2 auge = typ == 0 ? vec2(0.079, 0.143) : (typ == 1 ? vec2(0.147, 0.077) : vec2(0.089, 0.107));
		auge.y = mix(0.016, auge.y, lid);
		float radius = min(auge.y, typ == 1 ? 0.047 : auge.x);
		float mund = typ == 0 ? 0.109 : (typ == 1 ? 0.13 : 0.098);
		l = licht(balken(e, auge, radius), pixel);
		l += 0.84 * licht(balken(q + vec2(0.0, 0.153), vec2(mund, 0.019), 0.018), pixel);
	} else if (miene == 2.0) {
		for (int i = 0; i < 3; i++) {
			float s = max(0.0, sin(TIME * 3.4 - float(i) * 0.7));
			vec2 m = q - vec2((float(i) - 1.0) * 0.26, 0.095 * s);
			l += licht(length(m) - 0.075, pixel) * (0.55 + 0.45 * s);
		}
	} else if (miene == 5.0) {
		l = licht(balken(e, vec2(0.136, 0.019), 0.016), pixel) * (0.54 + 0.22 * sin(TIME * 1.3));
	} else {
		float augen;
		if (miene == 1.0) {
			float ring = abs(length(e) - 0.119 - 0.053 * laut);
			augen = min(ring - 0.027, length(e) - 0.048);
		} else if (miene == 6.0) {
			augen = balken(e - vec2(0.0, sign(q.x) * 0.053), vec2(0.081, 0.136), 0.078);
		} else if (typ == 0) {
			augen = abs(length(vec2(e.x, max(e.y, 0.0))) - 0.144) - 0.052;
			if (e.y < 0.0) {
				augen = length(vec2(abs(e.x) - 0.144, e.y)) - 0.052;
			}
		} else if (typ == 1) {
			e.y -= 0.041 + e.x * 0.163;
			augen = max(balken(e, vec2(0.216, 0.123), 0.042), abs(e.x) - e.y * 0.12 - 0.211);
		} else if (q.x < 0.0) {
			vec2 a = abs(e) / vec2(0.218, 0.245);
			augen = (sqrt(a.x) + sqrt(a.y) - 1.06) * 0.22;
		} else {
			vec2 innen = vec2(-0.15, 0.0);
			augen = min(linie(e, innen, vec2(0.16, 0.158)), linie(e, innen, vec2(0.17, -0.024))) - 0.041;
		}
		augen = mix(balken(e, vec2(0.14, 0.017), 0.015), augen, lid);
		l = licht(augen, pixel);
		vec2 m = q + vec2(0.0, 0.151);
		if (miene == 3.0) {
			float h = 0.013 + 0.079 * laut * (0.6 + 0.4 * sin(m.x * 64.0 + TIME * 24.0));
			l += licht(balken(m, vec2(0.18, h), 0.011), pixel);
		} else if (typ == 1) {
			l += licht(linie(m, vec2(-0.133, -0.019), vec2(0.142, 0.014)) - 0.024, pixel);
		} else {
			vec2 a = vec2(abs(m.x), m.y);
			float mund = min(linie(a, vec2(0.0, -0.042), vec2(0.08, -0.026)), linie(a, vec2(0.08, -0.026), vec2(0.145, 0.041)));
			l += licht(mund - 0.029, pixel);
			vec2 w = vec2(abs(abs(q.x) - 0.514 - (q.y + 0.122) * 0.4) - 0.035, q.y + 0.122);
			extra = vec3(1.0, 0.115, 0.19) * licht(balken(w, vec2(0.016, 0.04), 0.014), pixel);
		}
	}
	// Funk und Ladestand bleiben am Rand stehen, wenn das Gesicht dem Blick folgt.
	vec2 b = vec2(abs(p.x) - mass.x * 0.30, p.y - mass.y * 0.346);
	float stufe = clamp(round(b.x / 0.038), -1.0, 1.0);
	float status = balken(vec2(b.x - stufe * 0.038, b.y), vec2(0.012, p.x < 0.0 ? 0.024 - 0.01 * stufe : 0.019), 0.004);
	float zeile = 0.95 + 0.05 * sin(p.y * 281.0) * (1.0 - smoothstep(0.0, 0.012, pixel));
	ALBEDO = glas + (extra + farbe * (min(l, 1.25) + 0.60 * licht(status, pixel))) * zeile;
}
