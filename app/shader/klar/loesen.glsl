#[compute]
#version 450
// Löst die Gleichungen aus abgleich.glsl und merkt sich Helligkeit und Rauschen
layout(local_size_x = 1) in;
#include "kern.glslinc"
layout(set = 0, binding = 2, std430) restrict readonly buffer Summen { float s[]; } summen;
layout(push_constant) uniform P { int kamera; int gruppen; int erste; int c; } p;

void main() {
	float s[18];
	for (int i = 0; i < 18; i++) s[i] = 0.0;
	for (int g = 0; g < p.gruppen; g++) for (int i = 0; i < 18; i++) s[i] += summen.s[g * 18 + i];
	int c = p.kamera;
	vec4 d = p.erste == 1 ? vec4(0, 0, 0, 1) : lage.dreh[c];
	if (w.stand.y < 0.5) {
		float A[4][5];
		int n = 0;
		for (int i = 0; i < 4; i++) for (int j = i; j < 4; j++) { A[i][j] = s[n]; A[j][i] = s[n]; n++; }
		for (int i = 0; i < 4; i++) { A[i][4] = s[n++]; A[i][i] = A[i][i] * 1.0005 + (i < 3 ? 0.02 : 0.05); }
		for (int i = 0; i < 4; i++) for (int j = i + 1; j < 4; j++) {
			float f = A[j][i] / A[i][i];
			for (int k = i; k < 5; k++) A[j][k] -= f * A[i][k];
		}
		float x[4];
		for (int i = 3; i >= 0; i--) {
			float b = A[i][4];
			for (int j = i + 1; j < 4; j++) b -= A[i][j] * x[j];
			x[i] = b / A[i][i];
		}
		vec4 e = vec4(x[0], x[1], x[2], x[3]);
		if (!any(isnan(e)) && !any(isinf(e))) d = vec4(clamp(d.xyz + clamp(e.xyz, -0.01, 0.01), -0.03, 0.03), clamp(d.w + e.w, 0.4, 2.5));
	}
	lage.dreh[c] = d;
	if (p.erste == 1) {
		vec2 m = vec2(s[14] / max(s[15], 1.0), 1.7 * s[16] / max(s[17], 1.0));
		lage.licht[c] = w.stand.y > 0.5 ? vec4(m, 0, 0) : mix(lage.licht[c], vec4(m, 0, 0), 0.12);
	}
}
