class_name Kollision
extends RefCounted
## Feste Hülle aus den Netzen eines Raums, damit Dinge liegen bleiben und abprallen. Pflanzen, Leuchten und Bilder zählen nicht.

const WELT := 1
const DINGE := 2
const SCHERBEN := 4
const FAUST := 8
const BEWEGT := 16
const OHNE: PackedStringArray = ["pflanze", "pfl", "licht", "warm", "akz", "bild", "Spiegelung", "neon"]

static var _formen := {}            ## Netz -> Form, der Teamraum steht zweimal


static func _zaehlt(name_: String) -> bool:
	for o in OHNE:
		if name_.begins_with(o):
			return false
	return true


## Baut einen StaticBody3D mit einer Form je Netz unter wurzel. schicht = Kollisionsebene, luecken = Quader in Koordinaten von wurzel, die leer bleiben.
static func aus(wurzel: Node3D, schicht := WELT, luecken: Array[AABB] = []) -> StaticBody3D:
	var k := StaticBody3D.new()
	k.name = "Kollision"
	k.collision_layer = schicht
	k.collision_mask = 0
	var p := PhysicsMaterial.new()
	p.friction = 0.75
	p.bounce = 0.05
	k.physics_material_override = p
	var hin := wurzel.global_transform.affine_inverse() if wurzel.is_inside_tree() else Transform3D()
	var netze := wurzel.find_children("*", "MeshInstance3D", true, false)
	var einfach := wurzel.find_child("Huelle*", true, false)      # der Raum bringt eine vereinfachte Hülle mit
	if einfach:
		netze = [einfach]
	for m: MeshInstance3D in netze:
		if m.mesh == null or not _zaehlt(String(m.name)):
			continue
		if not _formen.has(m.mesh):
			var f := _dreiecke(m.mesh, luecken)
			var s: ConcavePolygonShape3D = null
			if not f.is_empty():
				s = ConcavePolygonShape3D.new()
				s.backface_collision = true
				s.set_faces(f)
			_formen[m.mesh] = s
		if _formen[m.mesh] == null:
			continue
		var c := CollisionShape3D.new()
		c.shape = _formen[m.mesh]
		c.transform = hin * m.global_transform if m.is_inside_tree() else m.transform
		k.add_child(c)
	wurzel.add_child(k)
	return k


## Dreiecke ohne die winzigen (Fasen, Tasten): die machen nur Arbeit
static func _dreiecke(netz: Mesh, luecken: Array[AABB]) -> PackedVector3Array:
	var alle := netz.get_faces()
	var aus_ := PackedVector3Array()
	aus_.resize(alle.size())
	var n := 0
	for i in range(0, alle.size(), 3):
		var a := alle[i]
		var b := alle[i + 1]
		var c := alle[i + 2]
		if (b - a).cross(c - a).length_squared() > 1.6e-9:
			var leer := false
			for l in luecken:
				if l.has_point(a) and l.has_point(b) and l.has_point(c):
					leer = true
			if leer:
				continue
			aus_[n] = a
			aus_[n + 1] = b
			aus_[n + 2] = c
			n += 3
	aus_.resize(n)
	return aus_


## Zusätzlich ein unendlicher Boden, damit nichts durchfällt
static func boden(eltern: Node3D) -> void:
	var k := StaticBody3D.new()
	k.collision_layer = WELT
	k.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	c.position.y = -0.002
	k.add_child(c)
	eltern.add_child(k)


static func strahl(welt: World3D, von: Vector3, nach: Vector3, maske := WELT, ohne: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(von, nach, maske, ohne)
	return welt.direct_space_state.intersect_ray(q)
