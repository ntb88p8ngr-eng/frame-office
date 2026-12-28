shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
#include "wald_wasser.gdshaderinc"
// Eine Schicht des Waldes: gerechnetes Rundbild auf einem Gitter, dessen Abstände stimmen. Bei art 2 steckt in der Deckung die Wassertiefe.

uniform sampler2D bild : source_color, filter_linear_mipmap, repeat_enable;
uniform float an = 1.0;
uniform int art = 0;            // 1 Bäume, 2 Boden, Steine und Stämme im Bach, 3 Kraut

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
		// Am weichen Rand eines Steins sagt die Deckung nichts über die Tiefe, dort hilft die Lage des Gitters
		float tief = max(clamp((a - 0.2) / 0.8, 0.0, 1.0), clamp((wasser - 0.02 - ort.y) / 0.6, 0.0, 1.0));
		a = smoothstep(0.06, 0.17, a);
		vec3 nass = bach(f, bild, UV, tief, ort, CAMERA_POSITION_WORLD, TIME);
		f = tief > 0.0 ? nass : f;
		a *= smoothstep(13.3, 12.0, length(ort.xz - auge.xz));       // weich in die ferne Schicht übergehen, dort geht der Bach weiter
	}
	if (art >= 2) {                         // das Blätterdach bewegt die Lichtflecken
		float l = rausch(ort.xz * 1.7 + vec2(TIME * 0.21, TIME * 0.13)) * 0.6 + rausch(ort.xz * 4.1 - vec2(TIME * 0.33, 0.0)) * 0.4;
		f *= 1.0 + 0.20 * (l - 0.5) * smoothstep(0.05, 0.5, dot(f, vec3(0.333)));
	}
	ALBEDO = f * an;
	ALPHA = a;
}
