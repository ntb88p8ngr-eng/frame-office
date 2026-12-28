class_name Taster
extends Node3D
## Fläche zum Drücken: mit dem Finger, durch Zeigen und Abzug oder mit der Maus. +z zeigt zum Benutzer.

signal gedrueckt(h: Hand, wo: Vector3)
signal gezogen(h: Hand, wo: Vector3)
signal losgelassen(h: Hand)

static var alle: Array[Taster] = []
var mass := Vector3(0.05, 0.05, 0.02)
var weite := 3.5                   ## Reichweite beim Zeigen
var an := true
var haptik := 0.5


static func neu(eltern: Node3D, ort: Vector3, mass_: Vector3, tun: Callable, gier := 0.0, weite_ := 3.5) -> Taster:
	var t := Taster.new()
	t.mass = mass_
	t.position = ort
	t.rotation.y = gier
	t.weite = weite_
	eltern.add_child(t)
	if tun.is_valid():
		t.gedrueckt.connect(tun)
	return t


func _enter_tree() -> void:
	alle.append(self)


func _exit_tree() -> void:
	alle.erase(self)


func bereit() -> bool:
	return an and is_visible_in_tree() and can_process()


## Fingerkuppe so nah, dass die Hand zum Antippen zeigt?
func nahe(p: Vector3) -> bool:
	return global_position.distance_squared_to(p) < 0.0225


## Finger auf der Fläche? Liefert den Punkt oder null.
func finger(p: Vector3, los := false) -> Variant:
	var q := global_transform.affine_inverse() * p
	var r := 0.02 if los else 0.006
	if absf(q.x) > mass.x / 2 + r or absf(q.y) > mass.y / 2 + r or q.z > mass.z / 2 + (0.02 if los else 0.004) or q.z < -mass.z / 2 - 0.05:
		return null
	return q


## Trifft der Strahl den Quader? Abstand oder -1.
func strahl(von: Vector3, richtung: Vector3) -> float:
	var t := global_transform.affine_inverse()
	var o := t * von
	var d := t.basis * richtung
	var a := AABB(-mass / 2, mass).grow(0.004)
	var p: Variant = a.intersects_ray(o, d)
	if p == null:
		return -1.0
	var s := (global_transform * (p as Vector3)).distance_to(von)
	return s if s <= weite else -1.0


func punkt(von: Vector3, richtung: Vector3) -> Vector3:
	var t := global_transform.affine_inverse()
	var p: Variant = AABB(-mass / 2, mass).grow(0.004).intersects_ray(t * von, t.basis * richtung)
	if p != null:
		return p
	var o := t * von
	var d := t.basis * richtung
	return o - d * (o.z / d.z) if absf(d.z) > 1e-5 else o
