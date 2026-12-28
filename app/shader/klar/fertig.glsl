#[compute]
#version 450
// Schärft so weit, wie es das Rauschen erlaubt, und holt örtlich Kontrast heraus
layout(local_size_x = 8, local_size_y = 8) in;
#include "kern.glslinc"
layout(set = 0, binding = 2) uniform sampler2D ein;
layout(set = 0, binding = 3) uniform sampler2D grob;
layout(r8, set = 0, binding = 4) uniform restrict writeonly image2D aus;
layout(push_constant) uniform P { int kamera; int a; int b; int c; } p;

void main() {
	ivec2 z = ivec2(gl_GlobalInvocationID.xy), g = imageSize(aus);
	if (any(greaterThanEqual(z, g))) return;
	vec2 m = texelFetch(ein, z, 0).rg;
	if (m.g < 0.02) { imageStore(aus, z, vec4(0)); return; }
	vec2 e = 1.0 / vec2(g), u = (vec2(z) + 0.5) * e;
	float q = w.stand.x * 0.5;                       // Abstände in Sensorpunkten gleich halten
	float n1 = 0.0, n2 = 0.0, lo = m.r, ho = m.r;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982;
		vec2 r = vec2(cos(a), sin(a));
		float x = textureLod(ein, u + r * 1.25 * q * e, 0.0).r, y = textureLod(ein, u + (r + 0.35 * vec2(-r.y, r.x)) * 2.7 * q * e, 0.0).r;
		n1 += x; n2 += y; lo = min(lo, min(x, y)); ho = max(ho, max(x, y));
	}
	float b1 = (m.r * 2.0 + n1) / 10.0, b2 = n2 / 8.0;
	float d1 = m.r - b1, d2 = b1 - b2;
	float r2 = lage.licht[p.kamera].y / (1.0 + m.g * 1.6);          // was vom Rauschen übrig ist
	float s = w.regler.x;
	float v = m.r + s * (2.6 * d1 * (d1 * d1) / (d1 * d1 + r2 * 1.1) + 1.5 * d2 * (d2 * d2) / (d2 * d2 + r2 * 0.45));
	float spanne = (ho - lo) * 0.30 + 0.004;
	v = clamp(v, lo - spanne, ho + spanne);
	float mitte = max(lage.licht[p.kamera].x, 0.02), ort = max(textureLod(grob, u, 0.0).r, 0.01);
	float ziel = 0.50 * w.regler.z;
	float heben = ziel / mitte * pow(mitte / ort, 0.45);             // dunkle Ecken aufhellen, Lampen zähmen
	float f = ort * heben + (v - ort) * heben * w.regler.y;
	f = f < 0.8 ? f : 0.8 + 0.2 * (1.0 - exp(-(f - 0.8) * 5.0));
	imageStore(aus, z, vec4(clamp(f, 0.004, 1.0)));
}
