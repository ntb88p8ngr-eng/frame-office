class_name Figur
extends Node3D
## Bewegliche Bürofigur: ein Netz mit Knochen, Haltung und Gang werden berechnet, nicht abgespielt.
## Blick nach +z.

signal angekommen

const KNOCHEN := [
	["huefte", -1, Vector3(0, 0.875, 0)], ["brust", 0, Vector3.ZERO], ["kopf", 1, Vector3(0, 0.465, 0)],
	["oberarm_l", 1, Vector3(-0.205, 0.385, 0)], ["unterarm_l", 3, Vector3(0, -0.25, 0)], ["oberarm_r", 1, Vector3(0.205, 0.385, 0)], ["unterarm_r", 5, Vector3(0, -0.25, 0)],
	["oberschenkel_l", 0, Vector3(-0.085, -0.02, 0)], ["schienbein_l", 7, Vector3(0, -0.40, 0)], ["fuss_l", 8, Vector3(0, -0.395, 0)],
	["oberschenkel_r", 0, Vector3(0.085, -0.02, 0)], ["schienbein_r", 10, Vector3(0, -0.40, 0)], ["fuss_r", 11, Vector3(0, -0.395, 0)],
]
const ZUBEHOER := {"z_kopfhoerer": 2, "z_muetze": 2, "z_barett": 2, "z_brille": 2, "z_krawatte": 1}
const SCHRITT := 0.66
const TEMPO := 1.25
static var _netze := {}
static var _teile := {}

## Ausführungen, wählbar in den Einstellungen; "gemischt" verteilt sie auf die Leute
const MODELLE := [["robo", "Büroroboter"], ["mensch", "Menschen"], ["astro", "Astronauten"], ["gemischt", "Gemischt"]]
const HAUT: Array[Vector3] = [Vector3(0.78, 0.53, 0.39), Vector3(0.60, 0.36, 0.23), Vector3(0.40, 0.215, 0.12), Vector3(0.175, 0.090, 0.052), Vector3(0.70, 0.45, 0.30)]
const HAAR: Array[Vector3] = [Vector3(0.018, 0.013, 0.011), Vector3(0.075, 0.034, 0.014), Vector3(0.30, 0.17, 0.06), Vector3(0.24, 0.055, 0.015), Vector3(0.33, 0.32, 0.31)]
const FRISUREN := 5

var modell := "robo"
var eigen := 0                      ## macht Hautton, Haare und Frisur unverwechselbar
var farbe := Color(1, 0.5, 0.2)
var zubehoer := ""
var haltung := "stehen"             ## stehen, tippen, denken, frage, warten, reden, schlafen, winken
var sitzt := false
var blickziel: Variant = null       ## Vector3 in der Welt oder null
var _knochen: Skeleton3D
var _netz: MeshInstance3D
var _weg := PackedVector2Array()
var _phase := 0.0
var _gang := 0.0
var _zeit := randf() * 100.0
var _p := {}
var _miene := -1.0
var _schatten: MeshInstance3D
var _teilbilder := 0


func _init(f := Color(1, 0.5, 0.2), z := "", m := "robo", nr := 0) -> void:
	farbe = f
	zubehoer = z
	eigen = absi(nr)
	modell = _wahl(m, eigen)


static func _wahl(m: String, nr: int) -> String:
	if m == "gemischt":
		return MODELLE[(nr / 7) % 3][0]
	return m if MODELLE.any(func(a: Array) -> bool: return a[0] == m) else "robo"


## Andere Ausführung, auch mitten in der Arbeit
func setze_modell(m: String) -> void:
	modell = _wahl(m, eigen)
	if _netz:
		_netz.mesh = _bauen(zubehoer, modell, eigen)
		_miene = -1.0


static func _laden() -> void:
	if _teile:
		return
	var s: Node = (load("res://assets/figuren.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		_teile[String(m.name)] = m.mesh.surface_get_arrays(0)
	s.free()


## Fügt alle Teile zu einem Netz mit Knochen zusammen: zwei Zeichenaufrufe je Figur
static func _bauen(z: String, art := "robo", nr := 0) -> ArrayMesh:
	var haut := HAUT[nr % HAUT.size()]
	var haar := HAAR[(nr / 5) % HAAR.size()]
	var frisur := (nr / 25) % FRISUREN
	if art == "astro":
		z = "z_krawatte" if z == "z_krawatte" else ""
	var schluessel := "%s|%s|%s" % [art, z, [nr % HAUT.size(), (nr / 5) % HAAR.size(), frisur] if art == "mensch" else ""]
	if _netze.has(schluessel):
		return _netze[schluessel]
	_laden()
	var netz := ArrayMesh.new()
	var ruhe: Array[Transform3D] = []
	for k: Array in KNOCHEN:
		ruhe.append((ruhe[k[1]] if k[1] >= 0 else Transform3D()) * Transform3D(Basis(), k[2]))
	for flaeche in 2:
		var liste := []
		if flaeche == 0:
			for i in KNOCHEN.size():
				var eigenes := "%s_%s" % [art, KNOCHEN[i][0]]
				liste.append([eigenes if _teile.has(eigenes) else KNOCHEN[i][0], i, Transform3D()])
			if art == "mensch":
				liste.append(["mensch_haar%d" % frisur, 2, Transform3D()])
			if z:                                      # Zubehör ist für den breiten Roboterkopf gebaut
				var p := Transform3D()
				if art == "mensch":
					p = {"z_kopfhoerer": Transform3D(Basis.from_scale(Vector3(0.725, 0.98, 0.9)), Vector3(0, -0.002, 0)), "z_brille": Transform3D(Basis.from_scale(Vector3(0.69, 0.72, 0.78)), Vector3(0, 0.030, 0.010)),
						"z_krawatte": Transform3D(Basis(), Vector3(0, 0, 0.004)), "z_barett": Transform3D(Basis.from_scale(Vector3(0.78, 0.9, 0.82)), Vector3(0, 0.012, 0))}.get(z, Transform3D(Basis.from_scale(Vector3(0.80, 0.9, 0.86)), Vector3(0, 0.030, 0)))
				liste.append([z, ZUBEHOER[z], p])
		else:
			liste.append(["visier" if art == "robo" else art + "_visier", 2, Transform3D()])
		var ecken := PackedVector3Array()
		var normalen := PackedVector3Array()
		var uv := PackedVector2Array()
		var farben := PackedColorArray()
		var kn := PackedInt32Array()
		var gew := PackedFloat32Array()
		var idx := PackedInt32Array()
		for l: Array in liste:
			var a: Array = _teile[l[0]]
			var o := ecken.size()
			for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
				ecken.append(ruhe[l[1]] * ((l[2] as Transform3D) * p))
				kn.append_array([l[1], 0, 0, 0])
				gew.append_array([1.0, 0.0, 0.0, 0.0])
			normalen.append_array(a[Mesh.ARRAY_NORMAL])
			uv.append_array(a[Mesh.ARRAY_TEX_UV])
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var c: PackedColorArray = (a[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
			if art == "mensch" and flaeche == 0:
				for i in c.size():
					if u[i].y > 0.5:                       # 1 Haut, 2 Haar
						var t := haut if u[i].y < 1.5 else haar
						c[i] = Color(pow(pow(c[i].r, 2.2) * t.x, 1 / 2.2), pow(pow(c[i].g, 2.2) * t.y, 1 / 2.2), pow(pow(c[i].b, 2.2) * t.z, 1 / 2.2), 0.0)
			farben.append_array(c)
			for i: int in a[Mesh.ARRAY_INDEX]:
				idx.append(o + i)
		var d := []
		d.resize(Mesh.ARRAY_MAX)
		d[Mesh.ARRAY_VERTEX] = ecken
		d[Mesh.ARRAY_NORMAL] = normalen
		d[Mesh.ARRAY_TEX_UV] = uv
		d[Mesh.ARRAY_COLOR] = farben
		d[Mesh.ARRAY_BONES] = kn
		d[Mesh.ARRAY_WEIGHTS] = gew
		d[Mesh.ARRAY_INDEX] = idx
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
		var m := ShaderMaterial.new()
		m.shader = load("res://shader/%s.gdshader" % ("figur" if flaeche == 0 else "gesicht" if art == "mensch" else "visier"))
		if flaeche == 1 and art == "mensch":
			m.set_shader_parameter("haut", haut)
			m.set_shader_parameter("haar", haar)
		netz.surface_set_material(flaeche, m)
	netz.custom_aabb = AABB(Vector3(-0.8, -0.1, -0.8), Vector3(1.6, 2.2, 1.6))
	_netze[schluessel] = netz
	return netz


func _ready() -> void:
	_knochen = Skeleton3D.new()
	add_child(_knochen)
	var haut := Skin.new()
	for i in KNOCHEN.size():
		_knochen.add_bone(KNOCHEN[i][0])
		if KNOCHEN[i][1] >= 0:
			_knochen.set_bone_parent(i, KNOCHEN[i][1])
		_knochen.set_bone_rest(i, Transform3D(Basis(), KNOCHEN[i][2]))
	_knochen.reset_bone_poses()
	for i in KNOCHEN.size():
		haut.add_bind(i, _knochen.get_bone_global_rest(i).affine_inverse())
	_netz = MeshInstance3D.new()
	_netz.mesh = _bauen(zubehoer, modell, eigen)
	_netz.skin = haut
	_netz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_knochen.add_child(_netz)
	_netz.skeleton = NodePath("..")
	_netz.set_instance_shader_parameter("farbe", Vector3(farbe.srgb_to_linear().r, farbe.srgb_to_linear().g, farbe.srgb_to_linear().b))
	_netz.set_instance_shader_parameter("zeit", _zeit)
	_schatten = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(0.75, 0.75)
	_schatten.mesh = q
	_schatten.material_override = schattenstoff()
	_schatten.position.y = 0.006
	_schatten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_schatten)
	_p = _soll()
	_stellen()


static var _schattenstoff: ShaderMaterial


static func schattenstoff() -> ShaderMaterial:
	if _schattenstoff == null:
		_schattenstoff = ShaderMaterial.new()
		_schattenstoff.shader = Shader.new()
		_schattenstoff.shader.code = "shader_type spatial;\nrender_mode unshaded, depth_draw_never, shadows_disabled, blend_mix;\nvoid fragment() {\n\tALBEDO = vec3(0.0);\n\tALPHA = 0.5 * pow(max(1.0 - length(UV * 2.0 - 1.0), 0.0), 1.5);\n}\n"
	return _schattenstoff


func beleuchten(l: Array) -> void:
	for i in 3:
		_netz.set_instance_shader_parameter(["licht_a", "licht_b", "licht_c"][i], l[i])


# ------------------------------------------------------------------ Gehen
func gehe(weg: PackedVector2Array) -> void:
	_weg = weg.duplicate()
	sitzt = false
	if _weg.size() and _weg[0].distance_to(Vector2(position.x, position.z)) < 0.05:
		_weg.remove_at(0)


func geht() -> bool:
	return not _weg.is_empty()


func _process(dt: float) -> void:
	dt = minf(dt, 0.1 * maxf(Engine.time_scale, 1.0))
	_zeit += dt
	if _weg:
		var ziel := _weg[0]
		var hier := Vector2(position.x, position.z)
		var d := ziel - hier
		var lauf := TEMPO * dt * clampf(_gang * 1.2, 0.25, 1.0)
		if _weg.size() == 1 and d.length() < 0.5:
			lauf *= clampf(d.length() / 0.5, 0.35, 1.0)
		if d.length() <= lauf:
			position = Vector3(ziel.x, position.y, ziel.y)
			_weg.remove_at(0)
			if _weg.is_empty():
				angekommen.emit()
		else:
			var r := d.normalized()
			position += Vector3(r.x, 0, r.y) * lauf
			rotation.y = lerp_angle(rotation.y, atan2(r.x, r.y), 1.0 - exp(-7.0 * dt))
		_phase = fmod(_phase + lauf / (SCHRITT * 2), 1.0)
	_gang = move_toward(_gang, 1.0 if _weg else 0.0, dt * 3.2)
	if not is_visible_in_tree():
		return
	# Weit entfernte Figuren jedes zweite Bild bewegen
	_teilbilder += 1
	var k := get_viewport().get_camera_3d()
	if k and _teilbilder % 2 == 1 and k.global_position.distance_squared_to(global_position) > 64.0:
		return
	var soll := _soll()
	var f := 1.0 - exp(-8.0 * dt)
	for n: String in soll:
		_p[n] = lerp(_p[n], soll[n], f)
	_stellen()


# ------------------------------------------------------------------ Haltung
## Zielwerte: Hüfte, Neigung, Kopf (Gier, Nick, Roll), Hände und Füße im Raum der Figur
func _soll() -> Dictionary:
	var t := _zeit
	var atem := sin(t * 1.7) * 0.004
	var s := {"huefte": Vector3(0, 0.8715 + atem * 0.4, 0), "neig": 0.02, "dreh": sin(t * 0.4) * 0.03, "kopf": Vector3(sin(t * 0.31) * 0.12, 0.02 + sin(t * 0.23) * 0.04, 0),
		"hl": Vector3(-0.26, 0.72 + atem, 0.06), "hr": Vector3(0.26, 0.72 + atem, 0.06), "fl": Vector3(-0.095, 0.06, 0), "fr": Vector3(0.095, 0.06, 0.02), "faust": 0.0}
	if sitzt:
		s.huefte = Vector3(0, 0.575 + atem, 0)
		s.neig = 0.13
		s.fl = Vector3(-0.12, 0.06, 0.40)
		s.fr = Vector3(0.12, 0.06, 0.36)
		s.hl = Vector3(-0.13, 0.80, 0.45)
		s.hr = Vector3(0.13, 0.80, 0.45)
		s.kopf = Vector3(sin(t * 0.5) * 0.10, -0.12, 0)
	match haltung:
		"tippen":
			if sitzt:
				var an := smoothstep(-0.3, 0.2, sin(t * 0.7) + 0.5 * sin(t * 1.9))
				s.hl += Vector3(sin(t * 3.1) * 0.03, absf(sin(t * 11.0)) * 0.018 * an, sin(t * 2.3) * 0.02)
				s.hr += Vector3(sin(t * 2.7 + 1.0) * 0.03, absf(sin(t * 12.7 + 0.8)) * 0.018 * an, sin(t * 2.9) * 0.02)
				s.kopf = Vector3(sin(t * 0.6) * 0.16, -0.10 + sin(t * 0.9) * 0.05, 0)
		"denken":
			s.kopf = Vector3(0.18 + sin(t * 0.5) * 0.1, -0.16, 0.10)
			s.hr = s.huefte + Vector3(0.07, 0.44, 0.20)
			s.hl = s.huefte + Vector3(0.02, 0.18, 0.24)
		"frage", "winken":
			var w := sin(t * 5.0) * (0.10 if sin(t * 0.8) > 0.0 else 0.02)
			s.hr = s.huefte + Vector3(0.30 + w, 0.78, 0.06)
			s.kopf.z = 0.06
		"warten":
			s.neig = -0.06 if sitzt else 0.0
			s.hl = s.huefte + Vector3(-0.12, 0.10, 0.22)
			s.hr = s.huefte + Vector3(0.12, 0.10, 0.22)
		"reden":
			s.hl = s.huefte + Vector3(-0.20, 0.20 + 0.05 * sin(t * 2.3), 0.24 + 0.05 * sin(t * 1.7))
			s.hr = s.huefte + Vector3(0.22, 0.24 + 0.08 * sin(t * 2.9 + 1.0), 0.24 + 0.05 * sin(t * 2.1))
			s.kopf = Vector3(sin(t * 0.8) * 0.2, 0.02 + sin(t * 2.6) * 0.05, sin(t * 0.7) * 0.04)
		"schlafen":
			s.kopf = Vector3(0.1, 0.45 + atem * 6, 0.1)
			s.neig = 0.22
	if blickziel != null and is_inside_tree():
		var l: Vector3 = (blickziel as Vector3) - (global_position + Vector3(0, s.huefte.y + 0.62, 0))
		l = global_basis.inverse() * l
		var g := clampf(atan2(l.x, l.z), -1.25, 1.25)
		s.kopf = Vector3(g, clampf(-atan2(l.y, Vector2(l.x, l.z).length()), -0.5, 0.5), s.kopf.z)
		s.dreh = g * 0.3
	return s


func miene() -> float:
	if _weg:
		return 0.0
	return {"denken": 2.0, "frage": 3.0, "schlafen": 4.0, "reden": 5.0, "winken": 1.0, "warten": 1.0}.get(haltung, 0.0)


## Setzt alle Knochen aus den geglätteten Werten, beim Gehen überlagert mit dem Schritt
func _stellen() -> void:
	var g := _gang * _gang * (3 - 2 * _gang)
	var huefte: Vector3 = _p.huefte
	var neig: float = _p.neig
	var dreh: float = _p.dreh
	var fl: Vector3 = _p.fl
	var fr: Vector3 = _p.fr
	var hl: Vector3 = _p.hl
	var hr: Vector3 = _p.hr
	var kopf: Vector3 = _p.kopf
	var kipp_l := 0.0
	var kipp_r := 0.0
	if g > 0.001:
		var a := _fuss(_phase)
		var b := _fuss(fmod(_phase + 0.5, 1.0))
		fl = fl.lerp(Vector3(-0.085, 0.06 + a.y, a.x), g)
		fr = fr.lerp(Vector3(0.085, 0.06 + b.y, b.x), g)
		kipp_l = a.z * g
		kipp_r = b.z * g
		huefte = huefte.lerp(Vector3(sin(_phase * TAU) * 0.018, 0.842 + cos(_phase * TAU * 2) * 0.014, 0), g)
		neig = lerpf(neig, 0.05, g)
		var sw := cos(_phase * TAU)
		dreh = lerpf(dreh, sw * 0.10, g)
		hl = hl.lerp(Vector3(-0.27, 0.86 + 0.03 * absf(sw), -sw * 0.24 + 0.05), g)
		hr = hr.lerp(Vector3(0.27, 0.86 + 0.03 * absf(sw), sw * 0.24 + 0.05), g)
		kopf = kopf.lerp(Vector3(-dreh * 0.7, 0.03, 0), g)
	var gt: Array[Transform3D] = []
	gt.resize(KNOCHEN.size())
	gt[0] = Transform3D(Basis(Vector3.UP, -dreh * 0.4), huefte)
	gt[1] = Transform3D(Basis(Vector3.UP, dreh) * Basis(Vector3.RIGHT, neig), huefte)
	gt[2] = Transform3D(Basis(Vector3.UP, kopf.x) * Basis(Vector3.RIGHT, kopf.y) * Basis(Vector3.BACK, kopf.z), gt[1] * (KNOCHEN[2][2] as Vector3))
	_glied(gt, 3, 4, 1, hl, 0.25, 0.245, Vector3(-0.55, -0.35, -0.75), -1.0)
	_glied(gt, 5, 6, 1, hr, 0.25, 0.245, Vector3(0.55, -0.35, -0.75), -1.0)
	_glied(gt, 7, 8, 0, fl, 0.40, 0.395, Vector3(-0.08, 0.35, 1.0))
	_glied(gt, 10, 11, 0, fr, 0.40, 0.395, Vector3(0.08, 0.35, 1.0))
	gt[9] = Transform3D(Basis(Vector3.RIGHT, kipp_l), gt[8] * Vector3(0, -0.395, 0))
	gt[12] = Transform3D(Basis(Vector3.RIGHT, kipp_r), gt[11] * Vector3(0, -0.395, 0))
	for i in gt.size():
		var e: int = KNOCHEN[i][1]
		var l := gt[e].affine_inverse() * gt[i] if e >= 0 else gt[i]
		_knochen.set_bone_pose_position(i, l.origin)
		_knochen.set_bone_pose_rotation(i, l.basis.get_rotation_quaternion())
	var m := miene()
	if m != _miene:
		_miene = m
		_netz.set_instance_shader_parameter("miene", m)


## Schritt: x = vor/zurück, y = angehoben, z = Kippen des Fußes
static func _fuss(p: float) -> Vector3:
	if p < 0.56:                                          # steht
		var t := p / 0.56
		return Vector3(SCHRITT * 0.5 * (1.0 - 2.0 * t), 0.02 * smoothstep(0.8, 1.0, t), lerpf(-0.22, 0.0, smoothstep(0.0, 0.18, t)) + 0.45 * smoothstep(0.75, 1.0, t))
	var u := (p - 0.56) / 0.44                            # schwingt
	return Vector3(SCHRITT * 0.5 * (smoothstep(0.0, 1.0, u) * 2.0 - 1.0), 0.02 + sin(u * PI) * 0.085, lerpf(0.45, -0.22, smoothstep(0.0, 0.9, u)))


## Zwei Knochen zum Ziel führen, pol gibt die Richtung von Ellbogen oder Knie vor
func _glied(gt: Array[Transform3D], oben: int, unten: int, eltern: int, ziel: Vector3, a: float, b: float, pol: Vector3, vorn := 1.0) -> void:
	var o: Vector3 = gt[eltern] * (KNOCHEN[oben][2] as Vector3)
	var d := ziel - o
	var l := clampf(d.length(), absf(a - b) + 0.01, a + b - 0.002)
	d = d.normalized()
	var w := acos(clampf((a * a + l * l - b * b) / (2 * a * l), -1, 1))
	var q := (pol - d * pol.dot(d)).normalized()
	var knie := o + (d * cos(w) + q * sin(w)) * a
	var spitze := o + d * l
	gt[oben] = Transform3D(_richt(knie - o, q * vorn), o)
	gt[unten] = Transform3D(_richt(spitze - knie, q * vorn), knie)


static func _richt(r: Vector3, vorn: Vector3) -> Basis:
	var y := -r.normalized()
	var x := y.cross(vorn)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	return Basis(x, y, x.cross(y))
