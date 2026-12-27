class_name Scherben
extends Node3D
## Bruchstücke: ein fester Vorrat an Körpern, die liegen bleiben, bis der Putzroboter kommt oder die Zeit um ist.

const VORRAT := 60
const LEBEN := 26.0
static var haufen: Scherben

class Stueck:
	extends RigidBody3D
	var bild: MeshInstance3D
	var form: CollisionShape3D
	var alter := 0.0
	var da := false
	var papier := false
	var klang := ""
	var _ab := 0

	func _init() -> void:
		bild = MeshInstance3D.new()
		add_child(bild)
		form = CollisionShape3D.new()
		form.shape = BoxShape3D.new()
		add_child(form)
		collision_layer = 0
		collision_mask = 0
		freeze = true
		visible = false
		contact_monitor = true
		max_contacts_reported = 1
		physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON
		var p := PhysicsMaterial.new()
		p.friction = 0.6
		p.bounce = 0.18
		physics_material_override = p
		body_entered.connect(func(_b: Node) -> void:
			var t := Time.get_ticks_msec()
			if klang and t > _ab and linear_velocity.length() > 0.7:
				_ab = t + 400
				Klang.spiele(klang, global_position, 0.12, randf_range(1.2, 1.7)))

	func _physics_process(_dt: float) -> void:
		if papier and not sleeping:     # flattert
			var v := linear_velocity
			var n := global_basis.y
			linear_velocity -= n * v.dot(n) * 0.16 + v * 0.02
			angular_velocity += Vector3(sin(alter * 7 + mass * 900), cos(alter * 6), sin(alter * 5)) * 0.25

var stuecke: Array[Stueck] = []


func _enter_tree() -> void:
	haufen = self


func _ready() -> void:
	set_process(false)


func _frei() -> Stueck:
	for s in stuecke:
		if not s.da:
			return s
	if stuecke.size() < VORRAT:
		var s := Stueck.new()
		stuecke.append(s)
		add_child(s)
		return s
	var alt := stuecke[0]
	for s in stuecke:
		if s.alter > alt.alter:
			alt = s
	return alt


func _los(netz: Mesh, t: Transform3D, raum: String, farbe: Color, v: Vector3, w: Vector3, klang: String, papier := false) -> void:
	var s := _frei()
	s.da = true
	s.alter = randf() * 2.0
	s.papier = papier
	s.klang = klang
	s.bild.mesh = netz
	s.bild.scale = Vector3.ONE
	Lager.beleuchten(s.bild, raum)
	var f := farbe.srgb_to_linear()
	s.bild.set_instance_shader_parameter("toenung", Vector4(f.r, f.g, f.b, 1.0))
	var a := netz.get_aabb()
	(s.form.shape as BoxShape3D).size = (a.size * 0.8).max(Vector3.ONE * 0.004)
	s.form.position = a.get_center()
	s.mass = clampf(a.size.x * a.size.y * a.size.z * 900, 0.004, 0.4)
	s.linear_damp = 0.1 if not papier else 1.2
	s.angular_damp = 0.6 if not papier else 1.5
	s.gravity_scale = 1.0 if not papier else 0.45
	s.freeze = false
	s.collision_layer = Kollision.SCHERBEN
	s.collision_mask = Kollision.WELT
	s.global_transform = t
	s.reset_physics_interpolation()
	s.linear_velocity = v
	s.angular_velocity = w
	s.sleeping = false
	s.visible = true
	s.set_physics_process(papier)
	set_process(true)


static func zerlegen(d: Ding, wo: Vector3, v: Vector3) -> void:
	if not is_instance_valid(haufen):
		return
	var t := d.sicht().orthonormalized()
	for e: Array in Lager.scherben(d.art):
		var o := t * (e[1] as Vector3)
		var weg := (o - wo).normalized()
		haufen._los(e[0], Transform3D(t.basis, o), d.raum, d.farbe, v * 0.35 + weg * randf_range(0.4, 1.7) + Vector3(0, randf_range(0.2, 1.0), 0),
			Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), Ding.KLOPF[d.info.t])


static func seiten(d: Ding, v: Vector3) -> void:
	if not is_instance_valid(haufen):
		return
	var t := d.sicht().orthonormalized()
	for i in 2:
		haufen._los(Lager.netz("buch_s%d" % i), t.translated_local(Vector3(0, 0.03 * i, 0)), d.raum, d.farbe, v * 0.3 + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)), Vector3(randf_range(-6, 6), 2, randf_range(-6, 6)), "dumpf")
	for i in 14:
		haufen._los(Lager.netz("seite"), t.translated_local(Vector3(0, 0.004 + i * 0.002, 0)), d.raum, Color.WHITE, v * 0.2 + Vector3(randf_range(-1.6, 1.6), randf_range(0.8, 2.6), randf_range(-1.6, 1.6)),
			Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)), "", true)


func liegende() -> Array[Stueck]:
	var l: Array[Stueck] = []
	for s in stuecke:
		if s.da:
			l.append(s)
	return l


func weg(s: Stueck) -> void:
	s.da = false
	s.visible = false
	s.freeze = true
	s.collision_layer = 0
	s.collision_mask = 0
	s.set_physics_process(false)


func _process(dt: float) -> void:
	var noch := false
	for s in stuecke:
		if not s.da:
			continue
		noch = true
		s.alter += dt
		if s.alter > LEBEN:
			var k := 1.0 - (s.alter - LEBEN) / 0.6
			if k <= 0.02 or s.global_position.y < -1:
				weg(s)
			else:
				s.bild.scale = Vector3.ONE * k
	if not noch:
		set_process(false)


func alles_weg() -> void:
	for s in stuecke:
		if s.da:
			s.alter = maxf(s.alter, LEBEN)
