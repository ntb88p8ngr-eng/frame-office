class_name Dunst
extends MultiMeshInstance3D
## Rauch, Dampf und Funken als wenige zur Kamera gedrehte Flächen. Rechnet nur, solange etwas in der Luft ist.

const N := 72
enum { RAUCH, DAMPF, FUNKE, TROPFEN, STAUB }
const CODE := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha, cull_disabled, skip_vertex_transform;
#include \"res://shader/gemeinsam.gdshaderinc\"
uniform vec2 schalter = vec2(1.0);
varying flat vec4 w;
varying flat vec4 c;
void vertex() {
	w = INSTANCE_CUSTOM;
	c = COLOR;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 x = INV_VIEW_MATRIX[0].xyz, y = INV_VIEW_MATRIX[1].xyz;
	float a = w.z;
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	if (w.x > 1.5 && w.x < 3.5) {
		vec3 lauf = normalize(MODEL_MATRIX[1].xyz + vec3(1e-5));
		vec3 quer = normalize(cross(lauf, INV_VIEW_MATRIX[2].xyz) + vec3(1e-5));
		VERTEX = o + quer * VERTEX.x * s * 0.16 + lauf * VERTEX.y * s * w.z;
	} else {
		VERTEX = o + (x * p.x + y * p.y) * s;
	}
	VERTEX = (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 1.0 - smoothstep(0.0, 1.0, r);
	if (w.x < 1.5 || w.x > 3.5) {
		a *= 0.72 + 0.28 * sin(p.x * 4.0 + w.w * 30.0) * sin(p.y * 4.5 + w.w * 17.0);
		vec3 licht = vec3(0.30, 0.27, 0.24) * warm_staerke * schalter.x + akzent_licht * schalter.y * 0.12 + vec3(0.05, 0.05, 0.07);
		ALBEDO = tonwert(c.rgb * licht) * a * w.y;
		ALPHA = a * w.y;
	} else {
		ALBEDO = tonwert(c.rgb * 3.0) * a * w.y;
		ALPHA = w.x > 2.5 ? a * w.y * 0.5 : 0.0;
	}
}"

static var luft: Dunst
var _t: Array[Dictionary] = []
var _i := 0


func _enter_tree() -> void:
	luft = self


func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	m.render_priority = 6
	Lager.mitschalten(m, "hier")
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = q
	multimesh.instance_count = N
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 8, 120))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


## art, Ort, Geschwindigkeit, Größe, Lebensdauer, Deckung, Farbe
static func aus(art: int, ort: Vector3, v: Vector3, gr: float, leben: float, deckung := 0.3, farbe := Color(0.8, 0.8, 0.82)) -> void:
	if not is_instance_valid(luft):
		return
	if luft._t.size() >= N:
		luft._t.pop_front()
	luft._t.append({"a": art, "p": ort, "v": v, "g": gr, "l": leben, "l0": leben, "d": deckung, "f": farbe, "w": randf() * TAU, "s": randf()})
	luft.set_process(true)


static func funken(ort: Vector3, n := 12, tempo := 2.2, farbe := Color(1, 0.62, 0.22)) -> void:
	for i in n:
		aus(FUNKE, ort, Vector3(randf_range(-1, 1), randf_range(-0.2, 1.4), randf_range(-1, 1)) * tempo * randf_range(0.4, 1), randf_range(0.004, 0.010), randf_range(0.18, 0.55), 1.0, farbe)


static func staub(ort: Vector3, n := 6, gr := 0.05, farbe := Color(0.7, 0.66, 0.6)) -> void:
	for i in n:
		aus(STAUB, ort, Vector3(randf_range(-1, 1), randf_range(0.1, 0.8), randf_range(-1, 1)) * 0.45, gr * randf_range(0.6, 1.3), randf_range(0.4, 0.9), 0.20, farbe)


static func spritzer(ort: Vector3, n: int, farbe: Color, tempo := 0.9) -> void:
	for i in n:
		aus(TROPFEN, ort, Vector3(randf_range(-1, 1), randf_range(0.8, 2.0), randf_range(-1, 1)) * tempo * randf_range(0.4, 1), randf_range(0.003, 0.006), randf_range(0.15, 0.35), 0.8, farbe)


func anzahl() -> int:
	return _t.size()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var n := 0
	for i in range(_t.size() - 1, -1, -1):
		_t[i].l -= dt
		if _t[i].l <= 0:
			_t.remove_at(i)
	for t in _t:
		var alter := 1.0 - float(t.l) / float(t.l0)
		var art: int = t.a
		var g: float = t.g
		var d: float = t.d
		if art == FUNKE or art == TROPFEN:
			t.v.y -= 9.0 * dt
			d *= 1.0 - alter
		else:
			t.v *= 1.0 - minf((1.1 if art != STAUB else 3.0) * dt, 0.9)
			if art == RAUCH or art == DAMPF:
				t.v.y += (0.16 if art == RAUCH else 0.30) * dt
				t.v.x += sin(float(t.s) * 20.0 + alter * 5.0) * 0.05 * dt
			g *= 1.0 + alter * (2.6 if art != STAUB else 1.4)
			d *= minf(alter * 8.0, 1.0) * (1.0 - alter) * (1.0 - alter)
			t.w += dt * 0.5 * (float(t.s) - 0.5)
		t.p += t.v * dt
		var y: Vector3 = (t.v as Vector3).normalized() if art == FUNKE or art == TROPFEN else Vector3.UP
		var b := Basis(Vector3(g, 0, 0), y * g, Vector3(0, 0, g))
		multimesh.set_instance_transform(n, Transform3D(b, t.p))
		multimesh.set_instance_color(n, t.f)
		multimesh.set_instance_custom_data(n, Color(art, d, clampf((t.v as Vector3).length() * 0.6, 0.5, 2.5) if art == FUNKE or art == TROPFEN else t.w, t.s))
		n += 1
	multimesh.visible_instance_count = n
	if n == 0:
		set_process(false)
