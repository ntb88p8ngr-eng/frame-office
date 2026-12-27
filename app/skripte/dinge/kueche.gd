class_name Kueche
extends RefCounted
## Cafeteria: Kaffeemaschine und Snackautomat.

class Kaffeemaschine:
	extends Node3D
	const AUSLAUF := 0.11
	var laeuft := 0.0
	var tassen := 0
	var _strahl: Strahl
	var _ton: AudioStreamPlayer3D
	var _knopf: MeshInstance3D
	var _wo := Vector3.ZERO
	var _dampf := 0.0

	func _init(knopf: Vector3) -> void:
		name = "Kaffeemaschine"
		_knopf = Lager.bild("knopf", "kantine", self, knopf + Vector3(0, 0, 0.004))
		Taster.neu(self, knopf, Vector3(0.09, 0.07, 0.03), func(_h: Hand, _p: Vector3) -> void: start())

	func _ready() -> void:
		_strahl = Strahl.new()
		add_child(_strahl)
		_ton = Klang.schleife("kaffee", self, 0.7)
		set_process(false)

	func start() -> void:
		Klang.spiele("taste", global_position, 0.6)
		if laeuft > 0:
			return
		# Der Auslauf, unter dem etwas steht
		var bester := 1.0
		_wo = Vector3(AUSLAUF, 0.155, 0)
		for g in Gefaess.gefaesse:
			if not g.is_visible_in_tree() or not g.offen:
				continue
			var l := global_transform.affine_inverse() * g.global_position
			for x: float in [-AUSLAUF, AUSLAUF]:
				var d := Vector2(l.x - x, l.z).length()
				if d < bester and d < 0.09 and absf(l.y) < 0.08:
					bester = d
					_wo = Vector3(x, 0.155, 0)
		laeuft = 6.4
		set_process(true)

	func _process(dt: float) -> void:
		laeuft -= dt
		_knopf.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.5 + 0.5 * sin(laeuft * 8)))
		var fliesst := laeuft < 5.4 and laeuft > 0.9
		Klang.dauer(_ton, laeuft > 0.7)
		if fliesst:
			_strahl.fliessen(global_transform * _wo, Vector3(0, -0.12, 0), 0.0028, Gefaess.STOFFE.kaffee, 0.045 * minf(dt, 0.05), dt, null, global_position.y + 0.004)
		else:
			_strahl.visible = false
		_dampf -= dt
		if laeuft < 5.0 and _dampf <= 0:
			_dampf = 0.09
			Dunst.aus(Dunst.DAMPF, global_transform * (_wo + Vector3(randf_range(-0.03, 0.03), -0.03, 0.02)), Vector3(randf_range(-0.05, 0.05), 0.12, 0.05), 0.02, 1.4, 0.12)
		if laeuft <= 0:
			tassen += 1
			Klang.spiele("dampf", global_position, 0.6)
			for i in 9:
				Dunst.aus(Dunst.DAMPF, global_transform * Vector3(randf_range(-0.2, 0.2), 0.12, 0.05), global_basis.z * 0.35 + Vector3(randf_range(-0.1, 0.1), 0.15, 0), 0.03, 1.2, 0.16)
			_knopf.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 1))
			set_process(false)

class Snackautomat:
	extends Node3D
	const WARE: PackedStringArray = ["riegel", "tuete", "dose"]
	var ausgegeben := 0
	var _zeit := 0.0
	var _was := ""

	func _init() -> void:
		name = "Snackautomat"
		Taster.neu(self, Vector3(0, 0.12, 0.0), Vector3(0.84, 1.30, 0.03), func(_h: Hand, p: Vector3) -> void: waehlen(p))

	func _ready() -> void:
		set_process(false)

	## Drei Reihen von oben: Tüten, Riegel, Dosen
	func waehlen(p: Vector3) -> void:
		if _zeit > 0:
			return
		_was = "tuete" if p.y > 0.22 else "riegel" if p.y > -0.18 else "dose"
		_zeit = 1.5
		Klang.spiele("taste", global_position, 0.6)
		Klang.spiele("spirale", global_position, 0.6)
		set_process(true)

	func _process(dt: float) -> void:
		_zeit -= dt
		if _zeit > 0:
			return
		set_process(false)
		Klang.spiele("fach", global_position - Vector3(0, 0.6, 0), 0.9)
		var d := Lebendig.neues_ding(_was, "kantine", Color.WHITE if _was != "riegel" or randf() < 0.5 else Color(1, 0.6, 0.4))
		d.fluechtig = true
		d.global_transform = global_transform * Transform3D(Basis(Vector3.UP, randf_range(-0.4, 0.4)), Vector3(randf_range(-0.15, 0.15), -0.62, 0.10))
		d.reset_physics_interpolation()
		d.linear_velocity = global_basis.z * 0.7
		d.sleeping = false
		ausgegeben += 1
		var alte := Ding.alle.filter(func(x: Ding) -> bool: return x.fluechtig and x.art in WARE and x.haende.is_empty() and x != d)
		while alte.size() > 6:
			(alte.pop_front() as Ding).queue_free()
