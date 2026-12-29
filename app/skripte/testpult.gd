class_name Testpult
extends Node3D
## Im Testraum: der große Startknopf auf dem Pult und die Ampel am Container. Grün läuft, gelb lädt oder startet, rot Fehler.

const FARBEN := [Color(1.0, 0.10, 0.06), Color(1.0, 0.62, 0.05), Color(0.10, 1.0, 0.25)]
const SCHATTEN := "shader_type spatial;\nrender_mode unshaded, shadows_disabled, fog_disabled;\n#include \"res://shader/gemeinsam.gdshaderinc\"\nuniform vec3 farbe = vec3(1.0);\nuniform float an = 0.0;\nvarying vec3 n;\nvoid vertex() {\n\tn = NORMAL;\n}\nvoid fragment() {\n\tfloat rand = 0.45 + 0.55 * clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);\n\tALBEDO = tonwert(farbe * mix(0.035, 2.4, an) * rand + vec3(0.02) * (1.0 - rand));\n\tALBEDO = mix(ALBEDO, nebel.rgb, dunst(length(VERTEX)));\n}\n"

var os: ChefOS
var _lampen: Array[ShaderMaterial] = []
var _knopf: MeshInstance3D
var _knopf_stoff: ShaderMaterial
var _schrift: Label3D
var _druck := 0.0


func _init(os_: ChefOS, welt: Welt) -> void:
	os = os_
	var s := Shader.new()
	s.code = SCHATTEN
	var ampel := Node3D.new()
	ampel.transform = welt.lage("ampel")
	add_child(ampel)
	for i in 3:
		var m := SphereMesh.new()
		m.radius = 0.056
		m.height = 0.05
		m.radial_segments = 24
		m.rings = 8
		var k := _netz(m, s, FARBEN[i])
		k.position = Vector3(0, 0.17 - 0.17 * i, 0.0)
		k.rotation.x = PI / 2
		ampel.add_child(k)
		_lampen.append(k.material_override)
	var pult := Node3D.new()
	pult.transform = welt.lage("buzzer")
	add_child(pult)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.100
	ring.bottom_radius = 0.106
	ring.height = 0.022
	var r := _netz(ring, s, Color(0.55, 0.56, 0.6))
	(r.material_override as ShaderMaterial).set_shader_parameter("an", 0.03)
	r.position.y = 0.011
	pult.add_child(r)
	var kuppe := SphereMesh.new()
	kuppe.radius = 0.084
	kuppe.height = 0.090
	kuppe.is_hemisphere = false
	kuppe.radial_segments = 36
	kuppe.rings = 14
	_knopf = _netz(kuppe, s, FARBEN[0])
	_knopf_stoff = _knopf.material_override
	pult.add_child(_knopf)
	_schrift = Label3D.new()
	_schrift.font = UI.schrift(760)
	_schrift.font_size = 64
	_schrift.pixel_size = 0.00042
	_schrift.shaded = false
	_schrift.outline_size = 0
	_schrift.rotation.x = -PI / 2
	_schrift.position.y = 0.006
	_schrift.position.z = 0.122
	_schrift.modulate = Color(0.85, 0.83, 0.8)
	pult.add_child(_schrift)
	var t := Taster.neu(pult, Vector3(0, 0.045, 0), Vector3(0.19, 0.19, 0.075), druecken)
	t.rotation.x = -PI / 2


func _netz(m: Mesh, s: Shader, f: Color) -> MeshInstance3D:
	var k := MeshInstance3D.new()
	k.mesh = m
	k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := ShaderMaterial.new()
	st.shader = s
	st.set_shader_parameter("farbe", Vector3(f.r, f.g, f.b))
	k.material_override = st
	return k


func _ready() -> void:
	Testraum.geaendert.connect(_zeigen)
	_zeigen()


func druecken(h: Hand = null, _wo := Vector3.ZERO) -> void:
	_druck = 1.0
	if h:
		h.puls(0.9, 0.05)
	Klang.spiele("schalter_an", _knopf.global_position, 1.0, 0.7)
	match Testraum.zustand:
		"laeuft":
			Testraum.stoppen()
			os.nach_hause()
		"bereit", "fehler":
			if Testraum.gewaehlt and not Testraum.braucht_godot():
				Testraum.starten(os)
			else:
				os.oeffnen("testraum", "spiele")
		"leer":
			os.oeffnen("testraum", "spiele")


func _zeigen() -> void:
	var i: int = {"fehler": 0, "laedt": 1, "startet": 1, "laeuft": 2}.get(Testraum.zustand, -1)
	for k in 3:
		_lampen[k].set_shader_parameter("an", 1.0 if k == i else 0.0)
	_schrift.text = {"laeuft": "STOPP", "startet": "STARTET", "laedt": "LÄDT", "leer": "WÄHLEN"}.get(Testraum.zustand, "START")


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_druck = move_toward(_druck, 0.0, dt * 4.0)
	_knopf.position.y = 0.026 - 0.018 * sin(minf(_druck, 0.5) * PI)
	var puls := 0.42 + 0.14 * sin(Time.get_ticks_msec() * 0.0024) if Testraum.zustand in ["bereit", "laeuft"] else 0.16
	_knopf_stoff.set_shader_parameter("an", maxf(puls, _druck * 0.9))
