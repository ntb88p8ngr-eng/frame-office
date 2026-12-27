class_name Flecken
extends MultiMeshInstance3D
## Weiche Bodenschatten unter den Dingen, Wasserringe und Pfützen. Ein einziger Zeichenaufruf.

const SCHATTEN := 150              ## die ersten Plätze gehören den Dingen
const NASS := 26
const CODE := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha, cull_disabled;
#include \"res://shader/gemeinsam.gdshaderinc\"
uniform vec2 schalter = vec2(1.0);
varying flat vec4 w;
void vertex() { w = INSTANCE_CUSTOM; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (w.x < 0.5) {
		float a = 1.0 - smoothstep(0.25, 1.0, r);
		ALBEDO = vec3(0.0);
		ALPHA = a * a * w.y * 0.62;
	} else {
		float zack = 0.05 * sin(atan(p.y, p.x) * 5.0 + w.z * 40.0) + 0.03 * sin(atan(p.y, p.x) * 11.0 + w.z * 17.0);
		float a = w.x < 1.5 ? smoothstep(0.075, 0.0, abs(r - 0.82 + zack * 0.12)) * (0.65 + 0.35 * sin(atan(p.y, p.x) * 2.0 + w.z * 9.0)) + 0.10 * (1.0 - smoothstep(0.7, 0.82, r)) : 1.0 - smoothstep(0.62, 0.78, r + zack * 1.6);
		float rand = w.x < 1.5 ? a : a * smoothstep(0.45, 0.75, r + zack);
		vec3 licht = vec3(0.10, 0.09, 0.08) * warm_staerke * schalter.x + akzent_licht * schalter.y * 0.05 + vec3(0.01, 0.01, 0.02);
		ALBEDO = tonwert(licht * (rand * 1.6 + a * 0.25)) * w.y;
		ALPHA = a * w.y * (w.x > 2.5 ? 0.55 : 0.22);
	}
}"

static var liste: Flecken
var _frei: Array[int] = []
var _nass: Array[Dictionary] = []


func _enter_tree() -> void:
	liste = self


func _init() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	m.render_priority = -1
	Lager.mitschalten(m, "hier")
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = SCHATTEN + NASS
	for i in SCHATTEN + NASS:
		_weg(i)
	for i in range(SCHATTEN - 1, -1, -1):
		_frei.append(i)
	custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 8, 120))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


func _weg(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -5, 0)))
	multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))


func platz() -> int:
	return _frei.pop_back() if _frei else -1


func freigeben(i: int) -> void:
	if i >= 0:
		_weg(i)
		_frei.append(i)


func schatten(i: int, ort: Vector3, gr: Vector2, hoehe: float) -> void:
	if i < 0:
		return
	var k := clampf(1.0 - hoehe / 0.5, 0.0, 1.0)
	if k <= 0.01:
		_weg(i)
		return
	var w := 1.0 + hoehe * 2.2
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(gr.x * w, 1, gr.y * w)), ort + Vector3(0, 0.0012, 0)))
	multimesh.set_instance_custom_data(i, Color(0, k * k, 0, 0))


func kein_schatten(i: int) -> void:
	if i >= 0:
		_weg(i)


## art 1 Ring, 2 Pfütze, 3 dunkler Fleck; bleibt dauer Sekunden
func nass(art: int, ort: Vector3, radius: float, dauer := 60.0) -> void:
	for n in _nass:                 # vorhandene Pfütze wächst
		if n.art == art and art >= 2 and (n.ort as Vector3).distance_to(ort) < float(n.r) * 0.8 + 0.01:
			n.r = minf(float(n.r) + radius * 0.25, 0.22)
			n.rest = maxf(n.rest, dauer)
			return
	var i := SCHATTEN
	for k in NASS:
		if not _nass.any(func(n: Dictionary) -> bool: return n.i == SCHATTEN + k):
			i = SCHATTEN + k
			break
	if _nass.size() >= NASS:
		i = _nass.pop_front().i
	_nass.append({"i": i, "art": art, "ort": ort, "r": radius, "rest": dauer, "saat": randf()})
	set_process(true)


func _process(dt: float) -> void:
	for n in _nass.duplicate():
		n.rest -= dt
		if n.rest <= 0:
			_weg(n.i)
			_nass.erase(n)
			continue
		multimesh.set_instance_transform(n.i, Transform3D(Basis.from_scale(Vector3(n.r, 1, n.r)), (n.ort as Vector3) + Vector3(0, 0.0009, 0)))
		multimesh.set_instance_custom_data(n.i, Color(n.art, clampf(float(n.rest) / 12.0, 0, 1), n.saat, 0))
	if _nass.is_empty():
		set_process(false)


func nasse(art: int) -> int:
	return _nass.filter(func(n: Dictionary) -> bool: return n.art == art).size()


func aufwischen(ort := Vector3.INF, umkreis := 0.3) -> void:
	for n in _nass:
		if ort == Vector3.INF or (n.ort as Vector3).distance_to(ort) < umkreis:
			n.rest = minf(n.rest, 0.6)
