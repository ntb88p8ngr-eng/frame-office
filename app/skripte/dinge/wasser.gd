class_name Wasser
extends RefCounted
## Bad: Wasserhahn, Händetrockner und Spülung.

class Hahn:
	extends Node3D
	var an := false
	var _strahl: Strahl
	var _ton: AudioStreamPlayer3D
	var _greifer: Greifer
	var _zeit := 0.0
	var _von_hand := false

	func _init(g: Greifer) -> void:
		_greifer = g
		name = "Hahn"
		Taster.neu(self, Vector3(0, 0.05, -0.07), Vector3(0.07, 0.13, 0.20), func(_h: Hand, _p: Vector3) -> void: schalten(not an, true))

	func _ready() -> void:
		_strahl = Strahl.new()
		add_child(_strahl)
		_ton = Klang.schleife("hahn", self, 0.6)

	func schalten(an_: bool, hand := false) -> void:
		an = an_
		_von_hand = hand and an_
		_zeit = 0.0
		Klang.spiele("taste", global_position, 0.4)
		if not an:
			_strahl.visible = false
		Klang.dauer(_ton, an)

	func _process(dt: float) -> void:
		if Engine.get_process_frames() % 6 == 0:     # Hand darunter: läuft von selbst
			var h := _greifer.hand_bei(global_position + Vector3(0, -0.12, 0), 0.12)
			if h and not an:
				schalten(true)
			elif an and not h and not _von_hand and _zeit > 0.8:
				schalten(false)
		if not an:
			return
		_zeit += dt
		if _zeit > 15:
			schalten(false)
			return
		_strahl.fliessen(global_position, Vector3(0, -0.5, 0) + global_basis.z * 0.05, 0.0055, Gefaess.STOFFE.wasser, 0.06 * minf(dt, 0.05), dt, null, global_position.y - 0.235)
		var h := _greifer.hand_bei(global_position + Vector3(0, -0.1, 0), 0.10)
		if h and Engine.get_process_frames() % 9 == 0:
			h.puls(0.12, 0.01)
			Dunst.spritzer(h.lage.origin, 2, Color(0.7, 0.85, 1.0), 0.5)

class Foehn:
	extends Node3D
	var an := false
	var _ton: AudioStreamPlayer3D
	var _greifer: Greifer
	var _rest := 0.0

	func _init(g: Greifer) -> void:
		_greifer = g
		name = "Haendetrockner"
		Taster.neu(self, Vector3(0, 0.16, 0.02), Vector3(0.24, 0.30, 0.24), func(_h: Hand, _p: Vector3) -> void: _rest = 4.0)

	func _ready() -> void:
		_ton = Klang.schleife("foen", self, 0.8)

	func _process(dt: float) -> void:
		var h: Hand = null
		if an or Engine.get_process_frames() % 6 == 0:
			h = _greifer.hand_bei(global_position + Vector3(0, -0.14, 0), 0.18)
			if h:
				_rest = 1.2
		_rest -= dt
		var soll := _rest > 0
		if soll != an:
			an = soll
			Klang.dauer(_ton, an)
		if not an:
			return
		if h and Engine.get_process_frames() % 4 == 0:
			h.puls(0.18, 0.012)
		for d in Ding.alle:                      # Leichtes fliegt weg
			var w := d.global_position - global_position
			if d.mass < 0.3 and w.y < 0.02 and w.y > -0.8 and Vector2(w.x, w.z).length() < 0.16:
				d.sleeping = false
				d.apply_central_force((Vector3(0, -1, 0) + global_basis.z * 0.8) * 0.12 * (1.0 + w.y))

class Spuelung:
	extends Node3D
	const CODE := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;
#include \"res://shader/gemeinsam.gdshaderinc\"
uniform vec2 schalter = vec2(1.0);
instance uniform float kraft = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x);
	float s = sin(a * 3.0 + 9.0 * r - TIME * 11.0) * 0.5 + 0.5;
	float s2 = sin(a * 7.0 - 14.0 * r + TIME * 17.0) * 0.5 + 0.5;
	float w = (s * 0.7 + s2 * 0.4) * smoothstep(1.0, 0.75, r) * kraft;
	vec3 licht = vec3(0.45, 0.42, 0.38) * warm_staerke * schalter.x + akzent_licht * schalter.y * 0.1 + vec3(0.02);
	ALBEDO = tonwert(vec3(0.42, 0.55, 0.60) * licht * w) * 0.7;
	ALPHA = w * 0.55;
}"
	var schuessel := Vector3.ZERO
	var spuelt := 0.0
	var _w: MeshInstance3D

	func _init(schuessel_: Vector3) -> void:
		schuessel = schuessel_
		name = "Spuelung"
		var t := Taster.neu(self, Vector3.ZERO, Vector3(0.08, 0.08, 0.05), func(_h: Hand, _p: Vector3) -> void: spuelen())
		t.rotation.x = -PI / 2

	func _ready() -> void:
		_w = MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(0.25, 0.27)
		_w.mesh = q
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = CODE
		Lager.mitschalten(m, "wc")
		_w.material_override = m
		_w.top_level = true
		_w.visible = false
		add_child(_w)
		_w.global_position = schuessel + Vector3(0, 0.012, 0)
		set_process(false)

	func spuelen() -> void:
		if spuelt > 0:
			return
		spuelt = 4.2
		Klang.spiele("spuelung", schuessel, 0.9)
		_w.visible = true
		set_process(true)

	func _process(dt: float) -> void:
		spuelt -= dt
		var k := clampf(spuelt / 1.6, 0, 1) * clampf((4.2 - spuelt) * 4, 0, 1)
		_w.set_instance_shader_parameter("kraft", k)
		_w.position.y = schuessel.y + 0.012 + 0.05 * k * sin(clampf((4.2 - spuelt) / 2.6, 0, 1) * PI)
		if spuelt < 2.4:
			for d in Ding.alle.duplicate():         # Kleines verschwindet in der Tiefe
				if is_instance_valid(d) and d.mass < 0.13 and d.haende.is_empty() and d.global_position.distance_to(schuessel) < 0.16 and not d.kaputt:
					d.zurueck()
		if spuelt <= 0:
			_w.visible = false
			set_process(false)
