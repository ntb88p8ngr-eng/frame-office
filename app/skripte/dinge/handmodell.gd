class_name HandModell
extends Node3D
## Sichtbare Hand am Griff eines Controllers. Bekommt eine Haltung (Winkel je Gelenk) und bewegt sich weich dorthin.
##
## Haltung: 21 Werte in Grad. Je Finger (Zeige, Mittel, Ring, Klein, Daumen) Grund-, Mittel-, Endgelenk und Spreizung (+ = zum kleinen Finger),
## zuletzt die Drehung des Daumens zur Handfläche.

const FINGER: PackedStringArray = ["zeige", "mittel", "ring", "klein", "daumen"]
const RUHE: PackedFloat32Array = [16, 25, 14, -6.5, 18, 28, 15, -1, 20, 30, 16, 5, 20, 28, 16, 9, 0, 14, 12, 0, 0]
## Hauttöne (linear): Farbe, Durchblutung; dazu der Handschuh
const TOENE := {
	"hell": [Color(0.70, 0.455, 0.335), Color(0.68, 0.27, 0.20)], "mittel": [Color(0.52, 0.29, 0.18), Color(0.48, 0.16, 0.11)],
	"braun": [Color(0.245, 0.135, 0.085), Color(0.235, 0.085, 0.055)], "dunkel": [Color(0.105, 0.052, 0.032), Color(0.115, 0.042, 0.028)],
}
static var _netz: PackedScene
static var _stoffe := {}

var links := false
var raum := "chef"
var ist := RUHE.duplicate()
var soll := RUHE.duplicate()
var _sk: Skeleton3D
var _k: MeshInstance3D
var _nr := PackedInt32Array()        ## je Finger und Gelenk: Knochen, Hilfsknochen
var _q: Array[Quaternion] = []
var _ort: Array[Vector3] = []
var _wurzel: Transform3D
var _innen: Node3D
var auflage := Vector3.ZERO           ## Welt: so weit rückt nur das Bild der Hand, damit sie auf Tasten und Maus liegt
var echte_finger := false             ## Finger kommen vom Hand-Tracking
static var neigung := Transform3D()       ## Hand gegen den Griff gekippt: der Stiel liegt schräg in der Hand
var _still := false


func _init(links_ := false) -> void:
	links = links_
	name = "Hand"
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	if _netz == null:
		_netz = load("res://assets/hand.glb")
	var n: Node3D = _netz.instantiate()
	add_child(n)
	_innen = n
	if links:
		scale = Vector3(-1, 1, 1)
	_sk = n.find_children("*", "Skeleton3D", true, false)[0]
	_k = n.find_children("*", "MeshInstance3D", true, false)[0]
	for f in FINGER:
		for i in 3:
			for h: String in ["", "h"]:
				var b := _sk.find_bone("%s%d%s" % [f, i + 1, h])
				_nr.append(b)
				_q.append(_sk.get_bone_rest(b).basis.get_rotation_quaternion())
				_ort.append(_sk.get_bone_rest(b).origin)
	_k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_k.custom_aabb = AABB(Vector3(-0.14, -0.16, -0.14), Vector3(0.28, 0.34, 0.28))
	_kippen()
	beleuchten("chef")


func _ready() -> void:
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "hand_haut":
			einfaerben()
		elif n == "hand_neigung":
			_kippen())


func _kippen() -> void:
	neigung = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(Einst.hole("hand_neigung")))), Vector3.ZERO)
	_innen.transform = neigung
	_wurzel = neigung * _sk.get_bone_rest(_sk.find_bone("gelenk"))


func einfaerben() -> void:
	var art: String = Einst.hole("hand_haut")
	_k.set_surface_override_material(0, stoff(art, raum))


static func stoff(art: String, raum_: String) -> ShaderMaterial:
	var k := art + "/" + raum_
	if not _stoffe.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shader/hand.gdshader")
		m.set_shader_parameter("haut", load("res://assets/hand_haut.png"))
		m.set_shader_parameter("handschuh", 0.0 if TOENE.has(art) else 1.0)
		var t: Array = TOENE.get(art, TOENE.hell)
		m.set_shader_parameter("ton", Vector3(t[0].r, t[0].g, t[0].b))
		m.set_shader_parameter("blut", Vector3(t[1].r, t[1].g, t[1].b))
		Lager.mitschalten(m, raum_)
		_stoffe[k] = m
	return _stoffe[k]


## Licht des Raums, in dem die Hand gerade ist
func beleuchten(r: String) -> void:
	raum = r
	var l: Dictionary = Lager.raeume.get(r, Lager.raeume.chef)
	for n: String in ["a", "b", "c"]:
		_k.set_instance_shader_parameter("licht_" + n, l[n])
	einfaerben()


func zusatz(l: Vector3) -> void:
	_k.set_instance_shader_parameter("zusatz", l)


## Weich zur Haltung bewegen; Schließen geht schneller als Öffnen
func bewegen(dt: float, tempo := 18.0) -> void:
	var w := 0.0
	var k := 1.0 - exp(-tempo * minf(dt, 0.05))
	for i in 21:
		var d := soll[i] - ist[i]
		if absf(d) > 0.02:
			ist[i] += d * k
			w = maxf(w, absf(d))
	if w > 0.02 or not _still:
		_still = w <= 0.02
		anwenden(ist)


func sofort(h: PackedFloat32Array) -> void:
	soll = h.duplicate()
	ist = h.duplicate()
	anwenden(ist)


func anwenden(h: PackedFloat32Array) -> void:
	for f in 5:
		for g in 3:
			var beuge := -deg_to_rad(h[f * 4 + g] - RUHE[f * 4 + g])
			var i := (f * 3 + g) * 2
			for halb in 2:
				var s := 0.5 if halb else 1.0
				var q := _q[i + halb] * Quaternion(Vector3.RIGHT, beuge * s)
				if g == 0:
					var sp := h[f * 4 + 3] - RUHE[f * 4 + 3]
					if sp != 0.0:
						q = Quaternion(Vector3(0, 0, 1), -deg_to_rad(sp) * s) * q
					if f == 4 and h[20] != 0.0:
						q = q * Quaternion(Vector3.UP, deg_to_rad(h[20]) * s)
				_sk.set_bone_pose_rotation(_nr[i + halb], q)


const KUPPE: Array[float] = [0.0145, 0.0155, 0.0155, 0.0135, 0.0175]

## Gelenke eines Fingers im Griff-Bezug der rechten Hand für eine Haltung: Grund-, Mittel-, Endgelenk, Mitte der Kuppe
func finger(f: int, h: PackedFloat32Array) -> Array[Vector3]:
	var t := _wurzel
	var reihe: Array[Vector3] = []
	for g in 3:
		var i := (f * 3 + g) * 2
		var q := _q[i] * Quaternion(Vector3.RIGHT, -deg_to_rad(h[f * 4 + g] - RUHE[f * 4 + g]))
		if g == 0:
			q = Quaternion(Vector3(0, 0, 1), -deg_to_rad(h[f * 4 + 3] - RUHE[f * 4 + 3])) * q
			if f == 4:
				q = q * Quaternion(Vector3.UP, deg_to_rad(h[20]))
		t = t * Transform3D(Basis(q), _ort[i])
		reihe.append(t.origin)
	reihe.append(t * Vector3(0, KUPPE[f], 0))
	return reihe


## Kuppe des Zeigefingers in der Welt; ausgestreckt = wo sie beim Zeigen wäre
func spitze(ausgestreckt := false) -> Vector3:
	var p := finger(0, PackedFloat32Array(HandHaltung.HALTUNGEN.zeigen) if ausgestreckt else ist)
	return global_transform * (p[3] + (p[3] - p[2]).normalized() * 0.0045)


## Mitte einer Fingerkuppe in der Welt
func kuppe(f: int) -> Vector3:
	return global_transform * finger(f, ist)[3]


## Stelle zwischen Daumen und Zeigefinger beim Spitzgriff
func prise() -> Vector3:
	var h := PackedFloat32Array(HandHaltung.HALTUNGEN.prise)
	return (finger(0, h)[3] + finger(4, h)[3]) / 2


## Zigarette zwischen Zeige- und Mittelfinger: Lage im Griff-Bezug, y = zur Glut
func zigarette() -> Transform3D:
	var h := PackedFloat32Array(HandHaltung.HALTUNGEN.zigarette)
	var a := finger(0, h)
	var b := finger(1, h)
	var m := (a[2] * 0.75 + a[1] * 0.25 + b[2] * 0.75 + b[1] * 0.25) / 2
	var laengs := (a[2] - a[1] + b[2] - b[1]).normalized()
	var quer := (b[2] - a[2]).normalized()
	var y := laengs.cross(quer).normalized()
	if y.x < 0:
		y = -y                       # Glut zum Handrücken, Filter zur Handfläche
	y = (y - Vector3(0, 0, 0.12)).normalized()
	var x := y.cross(laengs).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), m - y * 0.030)


# ------------------------------------------------------------------ Vom Controller
var _form: Griffform
var _fest: PackedFloat32Array
var _kennt_abzug := false            ## Controller meldet Berührungen
var _kennt_daumen := false
var _bild := 0


## Beim Zugreifen: Ding anlegen und Finger darum schließen
func greift(d: Ding, l: Transform3D) -> void:
	_form = Griffform.new(self, d, l, links)


func laesst() -> void:
	_form = null
	_fest = PackedFloat32Array()


func aktualisieren(h: Hand, dt: float) -> void:
	visible = h.da
	if not h.da:
		return
	_bild += 1
	var hin := neigung.origin + global_transform.affine_inverse().basis * auflage
	if not _innen.position.is_equal_approx(hin):
		_innen.position = _innen.position.lerp(hin, 1.0 - exp(-32.0 * dt)) if _innen.position.distance_to(hin) > 0.0002 else hin
	if _bild % 24 == (0 if links else 12):
		var r := Lager.raum_von(global_position)
		if r and r != raum:
			beleuchten(r)
	var c: XRController3D = h.quelle.ziel
	if h.haelt:
		if _form:
			_form.schritt()
			_fest = _form.haltung
			if _form.fertig:
				_form = null
		if _fest:
			soll = _fest.duplicate()
			if h.haelt is Feuerzeug:
				soll[17] += h.abzug * 16
				soll[18] += h.abzug * 10
		elif h.haelt is Zigarette:
			soll = PackedFloat32Array(HandHaltung.HALTUNGEN.zigarette)
		bewegen(dt, 22.0)
		return
	if _fest or _form:
		laesst()
	if h.auf_maus:
		soll = PackedFloat32Array(HandHaltung.HALTUNGEN.maus)
		soll[0] += h.abzug * 7
		soll[1] += h.abzug * 5
		if c.is_button_pressed("ax_button"):
			soll[4] += 7
	elif h.griff:
		soll = PackedFloat32Array(HandHaltung.HALTUNGEN.griff)
	elif h.belegt:
		soll = HandHaltung.am_knopf(h.abzug)
	else:
		var beruehrt := c.is_button_pressed("trigger_touch")
		var daumen := c.is_button_pressed("primary_touch") or c.is_button_pressed("ax_touch") or c.is_button_pressed("by_touch") or c.is_button_pressed("thumb_touch") \
			or c.is_button_pressed("ax_button") or c.is_button_pressed("by_button") or h.stick.length_squared() > 0.02
		_kennt_abzug = _kennt_abzug or beruehrt
		_kennt_daumen = _kennt_daumen or c.is_button_pressed("primary_touch") or c.is_button_pressed("thumb_touch") or c.is_button_pressed("ax_touch")
		var g := maxf(c.get_float("grip"), c.get_float("grip_force"))
		soll = HandHaltung.aus(h.abzug, int(beruehrt) if _kennt_abzug else -1, g, int(daumen) if _kennt_daumen else (1 if daumen else -1), c.is_button_pressed("grip_touch"), h.tippt)
		var t := XRServer.get_tracker(&"/user/hand_tracker/left" if links else &"/user/hand_tracker/right") as XRHandTracker
		echte_finger = t != null and t.has_tracking_data
		if echte_finger and not h.tippt:
			var ruhig := soll.duplicate()
			HandHaltung.aus_tracker(t, soll)
			# Vom Controller nur geschätzte Finger: nie gerader als die lockere Haltung
			if t.hand_tracking_source == XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER:
				for f in 5:
					for k in 3:
						soll[f * 4 + k] = maxf(soll[f * 4 + k], ruhig[f * 4 + k])
	bewegen(dt)
