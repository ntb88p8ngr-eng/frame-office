class_name StatistikModell
extends Node3D
## Leuchtende Balken auf dem runden Tisch im Statistikraum: Kosten der letzten Wochen, je Agent eine Reihe. Ohne Daten eine kleine Welle.

const N := 12
var _m := MultiMesh.new()
var _soll := PackedFloat32Array()
var _ist := PackedFloat32Array()
var _echt := false
var _farben: Array[Color] = [Color.ORANGE, Color.YELLOW, Color.GREEN, Color.CYAN]
var _seit := 99.0


func _ready() -> void:
	var b := BoxMesh.new()
	b.size = Vector3(0.05, 1.0, 0.05)
	_m.transform_format = MultiMesh.TRANSFORM_3D
	_m.use_colors = true
	_m.mesh = b
	_m.instance_count = N * 4
	_soll.resize(N * 4)
	_ist.resize(N * 4)
	var i := MultiMeshInstance3D.new()
	i.multimesh = _m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-0.7, 0, -0.7), Vector3(1.4, 1, 1.4))
	var s := ShaderMaterial.new()
	s.shader = Shader.new()
	s.shader.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled;\nvarying float h;\nvoid vertex() {\n\th = VERTEX.y + 0.5;\n}\nvoid fragment() {\n\tALBEDO = COLOR.rgb * (0.10 + 0.55 * h * h + 0.5 * smoothstep(0.94, 1.0, h));\n}"
	i.material_override = s
	add_child(i)
	_lesen()


func _lesen() -> void:
	_seit = 0
	var reihen: Array = Chronik.v.verbrauch("usd", "12w", "agent")
	var gross := 0.0
	for r: Dictionary in reihen:
		for x: float in r.werte:
			gross = maxf(gross, x)
	_echt = gross > 0.001
	for i in N * 4:
		var z := i / N
		_soll[i] = float(reihen[z].werte[i % N]) / gross if _echt and z < reihen.size() else 0.0
		_farben[z] = reihen[z].farbe if _echt and z < reihen.size() else Color.from_hsv(0.05 + z * 0.13, 0.75, 1.0)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_seit += dt
	if _seit > 20.0:
		_lesen()
	var t := Time.get_ticks_msec() * 0.001
	for i in N * 4:
		var x := i % N
		var z := i / N
		var h := _soll[i] if _echt else 0.18 + 0.14 * sin(x * 0.7 + t * 0.9) * cos(z * 1.1 - t * 0.6)
		_ist[i] = lerpf(_ist[i], h, minf(dt * 3.0, 1.0))
		var hoch := 0.02 + 0.46 * _ist[i]
		_m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, hoch, 1)), Vector3((x - N / 2.0 + 0.5) * 0.078, hoch / 2, (z - 1.5) * 0.11)))
		_m.set_instance_color(i, _farben[z])
	rotation.y += dt * 0.12
