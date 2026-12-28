class_name Kameramass
extends RefCounted
## Wo die beiden unteren Kameras der Steam Frame sitzen und wie ihre Linsen abbilden.
## Die Werksmessung liegt auf der Brille selbst; ohne sie gelten Mittelwerte, dann passt das Bild nur ungefähr.

const WERK := "/persist/xrservice.json"
const GERAET := "/persist/device_config.json"
const NAMEN := ["slam_left", "slam_right"]

var mass := Vector2(1056, 1024)
var fc: Array[Vector4] = [Vector4(328.6677, 328.8035, 524.9134, 512.7823), Vector4(328.6066, 328.5602, 524.6709, 511.3979)]
var k: Array[Vector4] = [Vector4(0.0365431, -0.0092576, -0.0030751, -0.0002276), Vector4(0.0420221, -0.0158313, 0.0005459, -0.0008889)]
var kopf_aus: Array[Transform3D] = []      ## Kopf (Godot-Achsen) aus Kamera (x rechts, y unten, z vorn)
var werk := false


func _init() -> void:
	var links := _zeilen([-0.19416453549819473, -0.7807751534746727, 0.5938773382369223, 0.06712867721750858], [0.8040437689003539, 0.22015062374948674, 0.5523108912154697, 0.06593836750520266], [-0.561973087298035, 0.5847425609439709, 0.5850319534635712, -0.04810014380785558])
	var kopf := _lage([-1, 0, 0], [0, 0, -1], [0, 0, 0]).affine_inverse() * _lage([0.6369201046716755, -0.7704180733975734, 0.0280850929746303], [-0.44326361175188, -0.3361624390475155, 0.8309706282837585], [-0.05284716302887107, -0.01865328053901913, 0.03697785218774215])
	kopf_aus = [kopf * links, kopf]


static func _zeilen(a: Array, b: Array, c: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], b[0], c[0]), Vector3(a[1], b[1], c[1]), Vector3(a[2], b[2], c[2])), Vector3(a[3], b[3], c[3]))


## Lage aus den Achsen x und z, wie sie in den Dateien der Brille stehen
static func _lage(x: Array, z: Array, ort: Array, mal := 1.0) -> Transform3D:
	var c := Vector3(z[0], z[1], z[2]).normalized()
	var a := Vector3(x[0], x[1], x[2])
	a = (a - c * a.dot(c)).normalized()
	return Transform3D(Basis(a, c.cross(a), c), Vector3(ort[0], ort[1], ort[2]) * mal)


func laden(werk_datei := WERK, geraet_datei := GERAET) -> bool:
	var d: Variant = _json(werk_datei)
	if not d is Dictionary or not d.get("cameras") is Array:
		return false
	var neu := {}
	for c: Variant in d.cameras:
		if c is Dictionary and c.get("sourceCamera") in NAMEN:
			var e: Dictionary = c.get("extrinsics", {})
			var i: Variant = null
			for m: Variant in c.get("intrinsics", []):
				if m is Dictionary and m.get("cameraModel") == "kb":
					i = m
			if i == null or e.get("__units") != "mm" or not _drei(e.get("plus_x")) or not _drei(e.get("plus_z")) or not _drei(e.get("position")):
				return false
			if float(i.get("fx", 0)) <= 0 or float(i.get("fy", 0)) <= 0:
				return false
			neu[c.sourceCamera] = [Vector4(i.fx, i.fy, i.cx, i.cy), Vector4(i.k1, i.k2, i.k3, i.k4), _lage(e.plus_x, e.plus_z, e.position, 0.001), Vector2(c.width, c.height)]
	if neu.size() != 2 or neu.slam_left[3] != neu.slam_right[3]:
		return false
	var g: Variant = _json(geraet_datei)
	var bezug := kopf_aus[1]                          # rechte Kamera ist der Bezugspunkt der Werksmessung
	if g is Dictionary:
		var cad: Variant = (g.get("cv", {}) as Dictionary).get("cad_from_cal") if g.get("cv") is Dictionary else null
		var h: Variant = g.get("head")
		if cad is Dictionary and h is Dictionary and _drei(cad.get("plus_x")) and _drei(cad.get("plus_z")) and _drei(cad.get("position")) and _drei(h.get("plus_x")) and _drei(h.get("plus_z")) and _drei(h.get("position")):
			bezug = _lage(h.plus_x, h.plus_z, h.position).affine_inverse() * _lage(cad.plus_x, cad.plus_z, cad.position)
	var rueck: Transform3D = (neu.slam_right[2] as Transform3D).affine_inverse()
	fc = [neu.slam_left[0], neu.slam_right[0]]
	k = [neu.slam_left[1], neu.slam_right[1]]
	kopf_aus = [bezug * (rueck * (neu.slam_left[2] as Transform3D)), bezug]
	mass = neu.slam_left[3]
	werk = plausibel()
	return werk


## Beide Kameras vorn am Kopf, links und rechts, Blick nach vorn?
func plausibel() -> bool:
	for i in 2:
		var t := kopf_aus[i]
		if t.origin.length() > 0.2 or signf(t.origin.x) != (-1.0 if i == 0 else 1.0) or t.basis.z.z > -0.4:
			return false
	return true


static func _drei(v: Variant) -> bool:
	return v is Array and v.size() == 3 and v.all(func(x: Variant) -> bool: return x is float or x is int)


static func _json(pfad: String) -> Variant:
	if not FileAccess.file_exists(pfad):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(pfad).trim_prefix("\ufeff"))
