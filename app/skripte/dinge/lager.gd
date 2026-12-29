class_name Lager
extends RefCounted
## Netze und Materialien der beweglichen Dinge. Jeder Raum hat eigene Materialien (Spiegelbild) und Lichtwerte.

const SHADER := {"ding": "ding", "glas": "ding_glas", "fluessig": "fluessig", "lava": "lava"}
## Räume mit ihrem Rechteck (x, z) und genähertem Licht: a warme Lampen, b Lichtlinien, c Stadt, stadt = woher das Himmelslicht kommt
static var raeume := {
	"chef": {"flaeche": Rect2(-5, -4, 10, 8), "a": Vector3(0.34, 0.29, 0.23), "b": Vector3(0.17, 0.17, 0.17), "c": Vector3(0.045, 0.045, 0.070), "stadt": Vector3(-0.80, 0.25, -0.55)},
	"gang": {"flaeche": Rect2(5, -10, 4.4, 41), "a": Vector3(0.30, 0.26, 0.21), "b": Vector3(0.24, 0.24, 0.24), "c": Vector3(0.012, 0.012, 0.018), "stadt": Vector3(0, 0.3, 0.9)},
	"team_west": {"flaeche": Rect2(-2, 6.2, 7, 9.6), "a": Vector3(0.36, 0.31, 0.25), "b": Vector3(0.14, 0.14, 0.14), "c": Vector3(0.040, 0.040, 0.065), "stadt": Vector3(-0.95, 0.25, 0)},
	"team_ost": {"flaeche": Rect2(9.4, 6.2, 7, 9.6), "a": Vector3(0.36, 0.31, 0.25), "b": Vector3(0.14, 0.14, 0.14), "c": Vector3(0.040, 0.040, 0.065), "stadt": Vector3(0.95, 0.25, 0)},
	"leiter": {"flaeche": Rect2(-2, 16.2, 7, 7.1), "a": Vector3(0.36, 0.31, 0.25), "b": Vector3(0.12, 0.12, 0.12), "c": Vector3(0.040, 0.040, 0.065), "stadt": Vector3(-0.95, 0.25, 0)},
	"gym": {"flaeche": Rect2(9.4, 16.2, 7, 7.1), "a": Vector3(0.24, 0.21, 0.17), "b": Vector3(0.24, 0.24, 0.24), "c": Vector3(0.045, 0.045, 0.070), "stadt": Vector3(0.95, 0.25, 0)},
	"archiv": {"flaeche": Rect2(-2, 23.7, 7, 6.8), "a": Vector3(0.28, 0.24, 0.19), "b": Vector3(0.16, 0.16, 0.16), "c": Vector3(0.030, 0.030, 0.050), "stadt": Vector3(-0.95, 0.25, 0)},
	"treff": {"flaeche": Rect2(9.4, 23.7, 7, 6.8), "a": Vector3(0.36, 0.31, 0.25), "b": Vector3(0.12, 0.12, 0.12), "c": Vector3(0.040, 0.040, 0.065), "stadt": Vector3(0.95, 0.25, 0)},
	"kantine": {"flaeche": Rect2(5, -18.5, 11.4, 8.5), "a": Vector3(0.34, 0.29, 0.23), "b": Vector3(0.14, 0.14, 0.14), "c": Vector3(0.045, 0.045, 0.070), "stadt": Vector3(0, 0.25, -0.95)},
	"chef2": {"flaeche": Rect2(-0.8, 31, 8, 10), "a": Vector3(0.34, 0.29, 0.23), "b": Vector3(0.17, 0.17, 0.17), "c": Vector3(0.045, 0.045, 0.070), "stadt": Vector3(-0.55, 0.25, 0.80)},
	"wc": {"flaeche": Rect2(9.6, -9.8, 6.8, 3.6), "a": Vector3(0.46, 0.42, 0.36), "b": Vector3(0.10, 0.10, 0.10), "c": Vector3(0.0, 0.0, 0.0), "stadt": Vector3(0, 1, 0)},
	"foyer": {"flaeche": Rect2(5, 56, 5.9, 8), "a": Vector3(0.30, 0.26, 0.21), "b": Vector3(0.24, 0.24, 0.24), "c": Vector3(0.02, 0.02, 0.03), "stadt": Vector3(0, 0.3, -0.9)},
	"statistik": {"flaeche": Rect2(-8, 55, 13, 8.95), "a": Vector3(0.24, 0.21, 0.17), "b": Vector3(0.20, 0.20, 0.20), "c": Vector3(0.03, 0.03, 0.05), "stadt": Vector3(0, 0.25, -0.95)},
	"medi": {"flaeche": Rect2(2, 64.2, 10, 10), "a": Vector3(0.30, 0.22, 0.14), "b": Vector3(0.10, 0.10, 0.10), "c": Vector3(0.04, 0.04, 0.065), "stadt": Vector3(-0.6, 0.25, 0.75)},
	"test": {"flaeche": Rect2(5, 47, 7.5, 8.95), "a": Vector3(0.26, 0.22, 0.17), "b": Vector3(0.20, 0.20, 0.20), "c": Vector3(0.03, 0.03, 0.05), "stadt": Vector3(0.95, 0.25, 0)},
	"filmfoyer": {"flaeche": Rect2(5, 114, 5.9, 10), "a": Vector3(0.26, 0.22, 0.18), "b": Vector3(0.20, 0.20, 0.20), "c": Vector3(0.02, 0.02, 0.03), "stadt": Vector3(0, 0.3, 0.9)},
	"kino": {"flaeche": Rect2(-8, 115, 12.95, 9), "a": Vector3(0.10, 0.08, 0.06), "b": Vector3(0.06, 0.06, 0.06), "c": Vector3(0.0, 0.0, 0.0), "stadt": Vector3(-1, 0.2, 0)},
	"galerie": {"flaeche": Rect2(11.1, 114.1, 6, 9.9), "a": Vector3(0.10, 0.10, 0.11), "b": Vector3(0.12, 0.12, 0.12), "c": Vector3(0.0, 0.0, 0.0), "stadt": Vector3(0, 0.3, -1)},
	"atelier": {"flaeche": Rect2(-3.5, 103.7, 15, 10.24), "a": Vector3(0.36, 0.31, 0.25), "b": Vector3(0.14, 0.14, 0.14), "c": Vector3(0.040, 0.040, 0.065), "stadt": Vector3(0, 0.25, -0.95)},
	"garage": {"flaeche": Rect2(-7.6, 171.6, 18.5, 16.8), "a": Vector3(0.24, 0.22, 0.20), "b": Vector3(0.06, 0.06, 0.06), "c": Vector3(0.0, 0.0, 0.0), "stadt": Vector3(0, 1, 0)},
	"wohnen": {"flaeche": Rect2(0, 235.82, 7.5, 8.3), "a": Vector3(0.26, 0.20, 0.14), "b": Vector3(0.05, 0.05, 0.06), "c": Vector3(0.30, 0.25, 0.20), "stadt": Vector3(-0.66, 0.3, -0.74)},
	"schlafen": {"flaeche": Rect2(7.5, 235.82, 4.4, 5.23), "a": Vector3(0.26, 0.20, 0.14), "b": Vector3(0.0, 0.0, 0.0), "c": Vector3(0.24, 0.20, 0.16), "stadt": Vector3(-0.4, 0.3, -0.9)},
	"bad": {"flaeche": Rect2(7.5, 241.05, 4.4, 3.1), "a": Vector3(0.40, 0.34, 0.27), "b": Vector3(0.0, 0.0, 0.0), "c": Vector3(0.03, 0.025, 0.02), "stadt": Vector3(-1, 0.3, 0)},
	"balkon": {"flaeche": Rect2(-0.1, 233.7, 7.7, 2.12), "a": Vector3(0.10, 0.07, 0.04), "b": Vector3(0.0, 0.0, 0.0), "c": Vector3(1.2, 1.0, 0.8), "stadt": Vector3(-0.66, 0.5, -0.74)},
	"kammer": {"flaeche": Rect2(9.6, 56.05, 2.9, 2.4), "a": Vector3(0.16, 0.14, 0.11), "b": Vector3(0.40, 0.40, 0.40), "c": Vector3(0.0, 0.0, 0.0), "stadt": Vector3(0, 1, 0)},
}
static var _netze := {}
static var _scherben := {}
static var _stoffe := {}
static var _mit := {}
static var daten := {}


static func _laden() -> void:
	if not _netze.is_empty():
		return
	daten = JSON.parse_string(FileAccess.get_file_as_string("res://assets/dinge.json"))
	var g: Node = (load("res://assets/dinge.glb") as PackedScene).instantiate()
	for k: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var n := String(k.name)
		_netze[n] = k.mesh
		var i := n.rfind("_s")
		if i > 0 and n.substr(i + 2).is_valid_int():
			var ganz := n.left(i)
			if not _scherben.has(ganz):
				_scherben[ganz] = []
			_scherben[ganz].append([k.mesh, k.position])
	g.free()


static func netz(name_: String) -> Mesh:
	_laden()
	return _netze.get(name_)


static func scherben(name_: String) -> Array:
	_laden()
	return _scherben.get(name_, [])


static func namen() -> Array:
	_laden()
	return _netze.keys()


## Material eines Raums; art: ding, glas, fluessig, lava
static func stoff(raum: String, art: String) -> ShaderMaterial:
	var k := raum + "/" + art
	if not _stoffe.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shader/%s.gdshader" % SHADER[art])
		if art == "glas":
			m.render_priority = 4
		elif art == "fluessig":
			m.render_priority = 3
		_stoffe[k] = m
		_raumwerte(raum, m)
	return _stoffe[k]


static func _raumwerte(raum: String, m: ShaderMaterial) -> void:
	var r: Dictionary = raeume.get(raum, raeume.chef)
	for s in ["spiegel_a", "spiegel_b"]:
		m.set_shader_parameter(s, r[s] if r.get(s) != null else Welt.karte(s))
	for s in ["kasten_min", "kasten_max", "kasten_ort", "nach_lokal", "schalter"]:
		if r.has(s):
			m.set_shader_parameter(s, r[s])
	m.set_shader_parameter("stadt_richtung", (r.stadt as Vector3).normalized())


## Lichtwerte eines Raums setzen: a, b, c (Vector3), stadt, spiegel_a, spiegel_b (Texture2D), kasten_min, kasten_max, kasten_ort, nach_lokal, schalter (Vector2), flaeche (Rect2)
static func raum_licht(raum: String, werte: Dictionary) -> void:
	if not raeume.has(raum):
		raeume[raum] = raeume.chef.duplicate()
	raeume[raum].merge(werte, true)
	for k: String in _stoffe:
		if k.begins_with(raum + "/"):
			_raumwerte(raum, _stoffe[k])
	for m: ShaderMaterial in _mit:
		if _mit[m] == raum and raeume[raum].has("schalter"):
			m.set_shader_parameter("schalter", raeume[raum].schalter)


## Übernimmt Spiegelbilder, Kästen und Helligkeit aller Räume aus der Welt
static func von_welt(w: Welt) -> void:
	for r: String in raeume:
		if not w.raeume.has(r):                    # noch nicht geladen
			continue
		var m: Array = Welt.MODELLE[r]
		var karte: String = "spiegel_%s_" % m[1] if m[1] else "spiegel_"
		var s := w.schalter(r)
		var l := w.raumlicht(r, false)
		raum_licht(r, {"spiegel_a": Welt.karte(karte + "a"), "spiegel_b": Welt.karte(karte + "b"), "kasten_min": m[2], "kasten_max": m[3], "kasten_ort": m[4], "nach_lokal": Projection(Welt.lage_von(r).affine_inverse()), "schalter": s,
			"a": (l[0] as Vector3) * 1.7, "b": (l[1] as Vector3) * 1.1, "c": (l[2] as Vector3) * 3.0})


## Eigenes Material, das den Lichtschalter eines Raums mitbekommt. raum "hier" = wo der Spieler gerade ist
static func mitschalten(m: ShaderMaterial, raum: String) -> void:
	_mit[m] = raum
	m.set_shader_parameter("schalter", (raeume.get(raum, {}) as Dictionary).get("schalter", Vector2.ONE))


static func hier(raum: String) -> void:
	for m: ShaderMaterial in _mit:
		if _mit[m] == "hier":
			m.set_shader_parameter("schalter", (raeume.get(raum, {}) as Dictionary).get("schalter", Vector2.ONE))


static func schalten(raum: String, s: Vector2) -> void:
	raum_licht(raum, {"schalter": s})


static func raum_von(p: Vector3) -> String:
	for r: String in raeume:
		if (raeume[r].flaeche as Rect2).has_point(Vector2(p.x, p.z)):
			return r
	return ""


## Gibt einem Netz die Materialien und das Licht des Raums. Für Dinge und Figuren.
static func beleuchten(k: GeometryInstance3D, raum: String) -> void:
	var r: Dictionary = raeume.get(raum, raeume.chef)
	if k is MeshInstance3D and k.mesh:
		for i in k.mesh.get_surface_count():
			var m: Material = k.mesh.surface_get_material(i)
			var art := m.resource_name if m else "ding"
			k.set_surface_override_material(i, stoff(raum, art if SHADER.has(art) else "ding"))
	k.set_instance_shader_parameter("licht_a", r.a)
	k.set_instance_shader_parameter("licht_b", r.b)
	k.set_instance_shader_parameter("licht_c", r.c)
	k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


## Fertiges Netz im Licht des Raums
static func bild(name_: String, raum: String, eltern: Node3D = null, ort := Vector3.ZERO, gier := 0.0) -> MeshInstance3D:
	var k := MeshInstance3D.new()
	k.mesh = netz(name_)
	if k.mesh == null:
		push_error("Netz fehlt: " + name_)
	beleuchten(k, raum)
	k.position = ort
	k.rotation.y = gier
	if eltern:
		eltern.add_child(k)
	return k


static func additiv(farbe: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = farbe
	m.disable_receive_shadows = true
	return m
