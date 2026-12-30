class_name Ding
extends RigidBody3D
## Etwas, das man greifen, werfen und zerbrechen kann. Schläft, solange es niemand anrührt, und kostet dann nichts.

signal genommen(h: Hand)
signal zerbrochen(d: Ding)
signal wieder_da(d: Ding)

## m Masse, f Formen [k Quader sx sy sz x y z | z Zylinder r h y | x Zylinder quer r h x | s Kugel r y | h Hülle], t Klang, b Bruch ab m/s, g Griffpunkt, achse: Griff entlang x
static var KATALOG := {
	"tasse": {"m": 0.32, "f": [["z", 0.040, 0.092, 0.046]], "t": "keramik", "b": 2.7, "g": Vector3(0, 0.045, 0)},
	"tumbler": {"m": 0.28, "f": [["z", 0.0415, 0.094, 0.047]], "t": "glas", "b": 2.3, "g": Vector3(0, 0.045, 0)},
	"flasche_a": {"m": 0.75, "f": [["k", 0.076, 0.142, 0.076, 0, 0.071, 0], ["z", 0.016, 0.110, 0.200]], "t": "glas", "b": 2.9, "g": Vector3(0, 0.09, 0)},
	"flasche_b": {"m": 0.70, "f": [["z", 0.037, 0.160, 0.080], ["z", 0.017, 0.130, 0.225]], "t": "glas", "b": 2.8, "g": Vector3(0, 0.10, 0)},
	"flasche_c": {"m": 0.70, "f": [["z", 0.035, 0.160, 0.080], ["z", 0.017, 0.130, 0.225]], "t": "glas", "b": 2.8, "g": Vector3(0, 0.10, 0)},
	"eiskuebel": {"m": 1.1, "f": [["z", 0.074, 0.128, 0.064]], "t": "metall", "gibt": "eiswuerfel", "gibt_ab": 0.085, "g": Vector3(0, 0.06, 0)},
	"eiswuerfel": {"m": 0.015, "f": [["k", 0.023, 0.023, 0.023, 0, 0.012, 0]], "t": "eis", "g": Vector3(0, 0.012, 0), "rutschig": true},
	"untersetzer": {"m": 0.06, "f": [["z", 0.049, 0.006, 0.003]], "t": "holz", "g": Vector3(0, 0.003, 0)},
	"aschenbecher": {"m": 0.55, "f": [["z", 0.060, 0.010, 0.005], ["k", 0.112, 0.022, 0.016, 0, 0.021, 0.054], ["k", 0.112, 0.022, 0.016, 0, 0.021, -0.054], ["k", 0.016, 0.022, 0.108, 0.054, 0.021, 0], ["k", 0.016, 0.022, 0.108, -0.054, 0.021, 0]], "t": "keramik", "b": 3.6, "g": Vector3(0, 0.02, 0.05)},
	"schachtel": {"m": 0.05, "f": [["k", 0.055, 0.070, 0.022, 0, 0.035, 0]], "t": "papier", "gibt": "zigarette", "gibt_ab": 0.052, "g": Vector3(0, 0.03, 0)},
	"zigarette": {"m": 0.004, "f": [["z", 0.0042, 0.080, 0.040]], "t": "papier", "g": Vector3(0, 0.02, 0)},
	"feuerzeug": {"m": 0.09, "f": [["k", 0.036, 0.046, 0.013, 0, 0.023, 0]], "t": "metall", "g": Vector3(0, -0.010, 0)},
	"ente": {"m": 0.12, "f": [["z", 0.030, 0.026, 0.013], ["s", 0.034, 0.038], ["s", 0.024, 0.084, -0.022]], "t": "gummi", "g": Vector3(0, 0.04, 0), "sprung": 0.45},
	"blechrobo": {"m": 0.42, "f": [["k", 0.086, 0.185, 0.060, 0, 0.093, 0]], "t": "plastik", "b": 4.2, "funkt": true, "g": Vector3(0, 0.09, 0)},
	"pokal": {"m": 1.3, "f": [["k", 0.085, 0.036, 0.085, 0, 0.018, 0], ["z", 0.030, 0.110, 0.090], ["z", 0.055, 0.090, 0.186]], "t": "metall", "g": Vector3(0, 0.10, 0)},
	"kristall": {"m": 0.8, "f": [["k", 0.080, 0.024, 0.050, 0, 0.012, 0], ["k", 0.052, 0.165, 0.024, 0.002, 0.106, 0]], "t": "glas", "b": 2.6, "g": Vector3(0, 0.08, 0)},
	"wuerfel": {"m": 0.02, "f": [["k", 0.022, 0.022, 0.022, 0, 0.011, 0]], "t": "wuerfel", "g": Vector3(0, 0.011, 0), "sprung": 0.35, "augen": true},
	"w20": {"m": 3.2, "f": [["h"]], "t": "holz", "g": Vector3.ZERO, "sprung": 0.18, "mitte": true, "zeigt": true},
	"stifthalter": {"m": 0.30, "f": [["z", 0.038, 0.095, 0.0475]], "t": "keramik", "b": 3.2, "g": Vector3(0, 0.05, 0)},
	"papierball": {"m": 0.012, "f": [["s", 0.031, 0.0]], "t": "papier", "g": Vector3.ZERO, "sprung": 0.25, "luft": 0.9, "mitte": true},
	"papierkorb": {"m": 1.4, "f": [["z", 0.108, 0.012, 0.006], ["ring", 0.121, 0.328, 0.014, 10]], "t": "metall", "g": Vector3(0, 0.28, 0.12)},
	"buch": {"m": 0.55, "f": [["k", 0.165, 0.030, 0.235, 0, 0.015, 0]], "t": "buch", "b": 5.2, "g": Vector3(0, 0.015, 0)},
	"vase": {"m": 0.60, "f": [["z", 0.056, 0.150, 0.075], ["z", 0.030, 0.092, 0.195]], "t": "keramik", "b": 2.4, "g": Vector3(0, 0.12, 0)},
	"topfpflanze": {"m": 0.90, "f": [["z", 0.058, 0.094, 0.047], ["s", 0.07, 0.13]], "t": "keramik", "b": 2.6, "erde": true, "g": Vector3(0, 0.05, 0)},
	"tischlampe": {"m": 1.6, "f": [["z", 0.070, 0.016, 0.008], ["z", 0.010, 0.18, 0.10], ["z", 0.094, 0.115, 0.248]], "t": "metall", "g": Vector3(0, 0.12, 0)},
	"lavalampe": {"m": 1.5, "f": [["z", 0.056, 0.10, 0.05], ["z", 0.044, 0.266, 0.233]], "t": "metall", "g": Vector3(0, 0.08, 0)},
	"radio": {"m": 1.9, "f": [["k", 0.270, 0.168, 0.118, 0, 0.084, 0]], "t": "holz", "b": 3.8, "funkt": true, "g": Vector3(0, 0.165, 0)},
	"kugelhantel_8": {"m": 8.0, "f": [["s", 0.079, 0.076], ["x", 0.0165, 0.1, 0, 0.244], ["k", 0.034, 0.062, 0.034, 0.057, 0.21, 0], ["k", 0.034, 0.062, 0.034, -0.057, 0.21, 0]], "t": "schwer", "g": Vector3(0, 0.244, 0), "achse": true},
	"kugelhantel_12": {"m": 12.0, "f": [["s", 0.091, 0.088], ["x", 0.0165, 0.11, 0, 0.265], ["k", 0.034, 0.062, 0.034, 0.062, 0.231, 0], ["k", 0.034, 0.062, 0.034, -0.062, 0.231, 0]], "t": "schwer", "g": Vector3(0, 0.265, 0), "achse": true},
	"kugelhantel_16": {"m": 16.0, "f": [["s", 0.102, 0.099], ["x", 0.0165, 0.12, 0, 0.284], ["k", 0.034, 0.062, 0.034, 0.067, 0.25, 0], ["k", 0.034, 0.062, 0.034, -0.067, 0.25, 0]], "t": "schwer", "g": Vector3(0, 0.284, 0), "achse": true},
	"kugelhantel_20": {"m": 20.0, "f": [["s", 0.111, 0.108], ["x", 0.0165, 0.13, 0, 0.3], ["k", 0.034, 0.062, 0.034, 0.072, 0.266, 0], ["k", 0.034, 0.062, 0.034, -0.072, 0.266, 0]], "t": "schwer", "g": Vector3(0, 0.300, 0), "achse": true},
	"langhantel": {"m": 42.0, "f": [["x", 0.0145, 1.22, 0], ["x", 0.198, 0.032, 0.625], ["x", 0.198, 0.032, -0.625], ["x", 0.155, 0.10, 0.665], ["x", 0.155, 0.10, -0.665], ["x", 0.025, 0.30, 0.75], ["x", 0.025, 0.30, -0.75]], "t": "schwer", "g": Vector3.ZERO, "achse": true, "mitte": true, "lang": 0.55},
	"medizinball": {"m": 5.0, "f": [["s", 0.125, 0.125]], "t": "stoff", "g": Vector3(0, 0.125, 0), "sprung": 0.12},
	"gymball": {"m": 1.1, "f": [["s", 0.30, 0.30]], "t": "gummi", "g": Vector3(0, 0.30, 0), "sprung": 0.72, "luft": 0.25},
	"teller": {"m": 0.42, "f": [["z", 0.100, 0.018, 0.009]], "t": "keramik", "b": 2.3, "g": Vector3(0, 0.01, 0.08)},
	"dose": {"m": 0.36, "f": [["z", 0.033, 0.120, 0.060]], "t": "metall", "g": Vector3(0, 0.06, 0)},
	"riegel": {"m": 0.05, "f": [["k", 0.130, 0.020, 0.034, 0, 0.010, 0]], "t": "papier", "g": Vector3(0, 0.01, 0)},
	"tuete": {"m": 0.06, "f": [["k", 0.120, 0.165, 0.050, 0, 0.084, 0]], "t": "papier", "g": Vector3(0, 0.08, 0)},
	"tastatur": {"m": 0.75, "f": [["k", 0.317, 0.014, 0.129, 0, 0.0075, 0]], "t": "plastik", "g": Vector3(0, 0.008, 0.045)},
	"maus": {"m": 0.09, "f": [["k", 0.056, 0.030, 0.104, 0, 0.0155, 0]], "t": "plastik", "g": Vector3(0, 0.018, 0.010)},
	"schwamm": {"m": 0.03, "f": [["k", 0.1, 0.03, 0.06, 0, 0.015, 0]], "t": "stoff", "g": Vector3(0, 0.015, 0)},
}
const KLOPF := {"glas": "glas_klopf", "keramik": "keramik_klopf", "holz": "holz_klopf", "plastik": "plastik_klopf", "metall": "metall_klopf", "schwer": "metall_schwer", "gummi": "gummi_klopf",
	"papier": "papier", "stoff": "dumpf", "eis": "eis", "buch": "dumpf", "wuerfel": "wuerfeln"}
const BRUCH := {"glas": ["glas_bruch", "glas_bruch2"], "keramik": ["keramik_bruch"], "holz": ["holz_bruch"], "plastik": ["plastik_bruch"], "buch": ["seiten"]}
const WIEDER := 40.0               ## Sekunden, bis Zerbrochenes zurückkommt
const KRAFT := 270.0               ## Newton je Hand

static var alle: Array[Ding] = []
static var _formen := {}
static var _reibung := {}
static var ebene: Node3D           ## Knoten für alles, was gerade unterwegs ist

var art := ""
var raum := "chef"
var info: Dictionary
var bild: MeshInstance3D
var heim := Transform3D()
var heim_raum := "chef"
var farbe := Color.WHITE
var haende: Array[Hand] = []
var griffe: Array[Transform3D] = []      ## Lage des Dings in jeder Hand
var _griff_ab: Transform3D                ## gleitet beim Zugreifen an die Handfläche
var _griff_soll: Transform3D
var _griff_t := 1.0
var fliegt_zu: Hand                      ## unterwegs in die Hand
var kaputt := false
var fluechtig := false                   ## kommt nicht wieder, sondern verschwindet irgendwann
var ruhig_seit := 0
var _vor := Vector3.ZERO
var _klang_ab := 0
var _platz := -1
var _gr := Vector2(0.05, 0.05)
var _wach := false
var _zuletzt := Transform3D()
var _flug := 0.0
var _geworfen := 0


func _init(art_ := "tasse", raum_ := "chef", farbe_ := Color.WHITE) -> void:
	art = art_
	raum = raum_
	heim_raum = raum_
	farbe = farbe_
	info = KATALOG[_grundart()]
	name = art
	mass = info.m
	collision_layer = Kollision.DINGE
	collision_mask = Kollision.WELT | Kollision.DINGE | Kollision.BEWEGT | Kollision.FAUST
	contact_monitor = true
	max_contacts_reported = 3
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON
	linear_damp = info.get("luft", 0.05)
	angular_damp = 0.4 if not info.has("luft") else 1.2
	var s := "%s/%s" % [info.get("sprung", 0.05), info.has("rutschig")]
	if not _reibung.has(s):
		var p := PhysicsMaterial.new()
		p.friction = 0.12 if info.has("rutschig") else 0.62
		p.bounce = info.get("sprung", 0.05)
		_reibung[s] = p
	physics_material_override = _reibung[s]
	for f: Array in _form(_grundart()):
		var c := CollisionShape3D.new()
		c.shape = f[0]
		c.transform = f[1]
		add_child(c)
	_bild_bauen()
	can_sleep = true


## Hanteln teilen sich einen Bauplan: hantel_6 wiegt 6 kg
func _grundart() -> String:
	if art.begins_with("hantel_") and not KATALOG.has(art):
		var kg := float(art.get_slice("_", 1))
		var a := Lager.netz(art).get_aabb()
		KATALOG[art] = {"m": kg, "f": [["x", 0.016, a.size.x, 0], ["k", a.size.x * 0.24, a.size.y * 0.94, a.size.z * 0.90, a.size.x * 0.375, 0, 0], ["k", a.size.x * 0.24, a.size.y * 0.94, a.size.z * 0.90, -a.size.x * 0.375, 0, 0]],
			"t": "schwer", "g": Vector3.ZERO, "achse": true, "mitte": true}
	return art


static func _form(art_: String) -> Array:
	if _formen.has(art_):
		return _formen[art_]
	var l := []
	for f: Array in KATALOG[art_].f:
		var s: Shape3D
		var t := Transform3D()
		match f[0]:
			"k":
				s = BoxShape3D.new()
				s.size = Vector3(f[1], f[2], f[3])
				t.origin = Vector3(f[4], f[5], f[6])
			"z":
				s = CylinderShape3D.new()
				s.radius = f[1]
				s.height = f[2]
				t.origin.y = f[3]
			"x":
				s = CylinderShape3D.new()
				s.radius = f[1]
				s.height = f[2]
				t = Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(f[3], f[4] if f.size() > 4 else 0.0, 0))
			"s":
				s = SphereShape3D.new()
				s.radius = f[1]
				t.origin = Vector3(0, f[2], -float(f[3]) if f.size() > 3 else 0.0)
			"h":
				s = Lager.netz(art_).create_convex_shape(true, true)
			"ring":                  # Wände eines offenen Korbs: r, h, Dicke, Anzahl
				for i: int in f[4]:
					var w: float = i * TAU / f[4]
					var b := BoxShape3D.new()
					b.size = Vector3(TAU * f[1] / f[4] * 1.08, f[2], f[3])
					l.append([b, Transform3D(Basis(Vector3.UP, w) * Basis(Vector3.RIGHT, 0.075), Vector3(sin(w), 0, cos(w)) * float(f[1]) + Vector3(0, float(f[2]) / 2 + 0.006, 0))])
				continue
		l.append([s, t])
	_formen[art_] = l
	return l


func _bild_bauen() -> void:
	bild = Lager.bild(art, raum, self)
	faerben(bild)
	var a := bild.get_aabb()
	_gr = Vector2(maxf(a.size.x, 0.02), maxf(a.size.z, 0.02)) * 0.62


## Ausmaße im eigenen Bezug
func kasten() -> AABB:
	return bild.get_aabb()


func faerben(k: GeometryInstance3D) -> void:
	var f := farbe.srgb_to_linear()
	k.set_instance_shader_parameter("toenung", Vector4(f.r, f.g, f.b, 1.0))


func bilder() -> Array[MeshInstance3D]:
	var l: Array[MeshInstance3D] = []
	for k in find_children("*", "MeshInstance3D", true, false):
		l.append(k)
	return l


func _enter_tree() -> void:
	if self not in alle:
		alle.append(self)


func _notification(was: int) -> void:
	if was == NOTIFICATION_PREDELETE:
		alle.erase(self)
		_schatten_weg()


func _schatten_weg() -> void:
	if _platz >= 0 and is_instance_valid(Flecken.liste):
		Flecken.liste.freigeben(_platz)
	_platz = -1


func _ready() -> void:
	sleeping_state_changed.connect(_schlaf)
	if is_instance_valid(Flecken.liste) and _platz < 0:
		_platz = Flecken.liste.platz()
	_schatten.call_deferred()


## Fester Platz, an den das Ding zurückkehrt
func hinstellen(t: Transform3D, schlafend := true) -> void:
	heim = t
	global_transform = t
	reset_physics_interpolation()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = schlafend
	set_physics_process(not schlafend)
	_schatten.call_deferred()


func _schlaf() -> void:
	_wach = not sleeping
	set_physics_process(_wach)
	if sleeping:
		ruhig_seit = Time.get_ticks_msec()
		continuous_cd = false
		_einordnen()
		_schatten()
		ruht()


## Liegt still: gehört ab jetzt dem Raum, in dem es liegt
func _einordnen() -> void:
	var r := Lager.raum_von(global_position)
	if r and r != raum:
		umziehen(r)
	if ebene and get_parent() == ebene and haende.is_empty():
		var z := ebene.get_parent().get_node_or_null(NodePath(raum))
		if z:
			reparent.call_deferred(z)


func umziehen(r: String) -> void:
	raum = r
	for k in bilder():
		Lager.beleuchten(k, r)


func _physics_process(_dt: float) -> void:
	if global_position.y < -0.6 or absf(global_position.x) > 60:
		zurueck()
		return
	if Engine.get_physics_frames() % 3 == 0:
		_schatten()


func _schatten() -> void:
	if _platz < 0 or not is_inside_tree() or kaputt or not is_instance_valid(Flecken.liste):
		return
	var o := global_position + global_basis * Vector3(0, 0.02, 0)
	var t := Kollision.strahl(get_world_3d(), o, o + Vector3(0, -0.6, 0), Kollision.WELT | Kollision.DINGE, [get_rid()])
	if t.is_empty() or (t.normal as Vector3).y < 0.7:
		Flecken.liste.kein_schatten(_platz)
		return
	var b := global_basis
	var gr := Vector2(absf(b.x.x) * _gr.x + absf(b.z.x) * _gr.y + absf(b.y.x) * _gr.x, absf(b.x.z) * _gr.x + absf(b.z.z) * _gr.y + absf(b.y.z) * _gr.y)
	Flecken.liste.schatten(_platz, t.position, gr, maxf(o.y - 0.02 - (t.position as Vector3).y, 0.0))


# ------------------------------------------------------------------ Greifen
## Nächster Punkt für die Hand
func griffpunkt(p: Vector3) -> Vector3:
	var g: Vector3 = info.g
	if info.has("lang"):
		var l := global_transform.affine_inverse() * p
		g.x = clampf(l.x, -float(info.lang), float(info.lang))
	return global_transform * g


## Trägt eine Hand das? Sonst braucht es zwei.
func zu_schwer() -> bool:
	return mass * 9.8 > KRAFT * haende.size()


func nehmen(h: Hand) -> void:
	fliegt_zu = null
	collision_layer = Kollision.DINGE
	collision_mask = Kollision.WELT | Kollision.DINGE | Kollision.BEWEGT | Kollision.FAUST
	h.haelt = self
	haende.append(h)
	if ebene and get_parent() != ebene and not is_queued_for_deletion():
		var v := linear_velocity
		reparent(ebene)
		linear_velocity = v
	griffe.append(Transform3D())
	_griff_merken(haende.size() - 1)
	for i in haende.size() - 1:
		_griff_merken(i)
	sleeping = false
	can_sleep = false
	continuous_cd = true
	set_physics_process(true)
	_flug = 0.0
	h.puls(clampf(0.2 + mass * 0.06, 0.2, 1.0), 0.03 if mass < 3 else 0.08)
	Klang.spiele("greifen", global_position, 0.35)
	hervorheben(0)
	genommen.emit(h)
	im_griff_neu(h)


func _griff_merken(i: int) -> void:
	var h := haende[i]
	var t := global_transform
	if haende.size() == 1:
		var p := griffpunkt(h.lage.origin)
		if info.get("achse", false):         # Stange in die Faust legen
			var x := h.lage.basis.z if h.lage.basis.z.dot(t.basis.x) > 0 else -h.lage.basis.z
			if h.maus:
				x = t.basis.x
			var y := t.basis.y - x * t.basis.y.dot(x)
			if y.length() > 0.05:
				t.basis = Basis(x, y.normalized(), x.cross(y.normalized())).orthonormalized()
			p = t * (global_transform.affine_inverse() * p)
		elif h.maus or t.basis.y.y > 0.5 or p.distance_to(h.lage.origin) > 0.14:
			t.basis = _aufrecht(h) if h.maus or p.distance_to(h.lage.origin) > 0.14 else t.basis
			p = t * Vector3(info.g)
		if p.distance_to(h.lage.origin) > 0.035:
			t.origin += h.lage.origin - p
	griffe[i] = h.lage.affine_inverse() * t
	_griff_t = 1.0
	var modell: HandModell = h.quelle.get("modell")
	if modell and haende.size() == 1 and h.haelt == self:
		_griff_ab = h.lage.affine_inverse() * global_transform
		_griff_soll = Griffform.anlegen(self, h, t, modell)
		griffe[i] = _griff_ab
		_griff_t = 0.0
		modell.greift(self, _griff_soll)
	elif modell:
		modell.greift(self, griffe[i])


## Genaue Lage in der Hand vorgeben, etwa die Zigarette zwischen den Fingern
func griff_setzen(h: Hand, l: Transform3D) -> void:
	_griff_soll = l
	_griff_t = 0.0
	_griff_ab = griffe[haende.find(h)]


## Haltung, die ein aus der Ferne geholtes Ding in der Hand einnimmt
func _aufrecht(h: Hand) -> Basis:
	var r := h.richtung
	return Basis(Vector3.UP, atan2(r.x, r.z) + PI)


func ziel_lage() -> Transform3D:
	var t := haende[0].lage * griffe[0]
	if haende.size() < 2:
		return t
	var a := griffe[0].affine_inverse().origin
	var b := griffe[1].affine_inverse().origin
	var soll := haende[1].lage.origin - haende[0].lage.origin
	var ist := t.basis * (b - a)
	if soll.length() > 0.03 and ist.length() > 0.03:
		t.basis = Basis(Quaternion(ist.normalized(), soll.normalized())) * t.basis
	t.origin = (haende[0].lage.origin + haende[1].lage.origin) / 2 - t.basis * ((a + b) / 2)
	return t


## Zieht den Körper zur Hand. Schweres hinkt hinterher, zu Schweres bleibt liegen.
func folgen(dt: float) -> void:
	var ziel := ziel_lage()
	var kraft := KRAFT * haende.size() * (4.0 if haende[0].maus else 1.0)
	var traegt := mass * 9.8 < kraft
	gravity_scale = 0.0 if traegt else 1.0
	var folge := clampf(1.05 - mass * (0.045 if haende.size() == 1 else 0.022), 0.22, 1.0)
	var weg := ziel.origin - global_position
	var v := (weg / dt * folge).limit_length(14.0)
	var a := maxf(kraft / mass - (9.8 if traegt else 0.0), 2.0 if traegt else kraft / mass)
	linear_velocity += (v - linear_velocity).limit_length(a * dt if mass > 1.0 else 1000.0)
	var q := (ziel.basis.get_rotation_quaternion() * global_basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0:
		q = -q
	var w := q.get_angle()
	var soll := (q.get_axis() * w / dt * folge).limit_length(25.0) if w > 0.002 else Vector3.ZERO
	angular_velocity = angular_velocity.lerp(soll, clampf(1.05 - mass * 0.05, 0.12, 1.0) if traegt else 0.05)
	sleeping = false
	if weg.length() > (0.75 if mass < 20 else 0.95) and not haende[0].maus:       # hängt fest: Griff löst sich
		_flug += dt
		if _flug > 0.25:
			for h: Hand in haende.duplicate():
				loslassen(h, false)
	else:
		_flug = 0.0


## Jedes Bild, solange eine Hand es hält: ohne Verzögerung an der Hand zeichnen
func im_griff(_h: Hand, _dt: float) -> void:
	if Engine.get_process_frames() % 40 == 0:       # Licht des Raums, durch den man es trägt
		var r := Lager.raum_von(global_position)
		if r and r != raum:
			umziehen(r)
	if _griff_t < 1.0 and haende.size() == 1:
		_griff_t = minf(_griff_t + _dt * 9.0, 1.0)
		griffe[0] = _griff_ab.interpolate_with(_griff_soll, smoothstep(0.0, 1.0, _griff_t))
	var z := ziel_lage()
	if mass < 3.0 and z.origin.distance_to(global_position) < 0.05 + haende[0].tempo.length() * 0.03:
		bild.top_level = true
		bild.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
		bild.global_transform = z
	else:
		_bild_zurueck()


func _bild_zurueck() -> void:
	if bild.top_level:
		bild.top_level = false
		bild.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_INHERIT
		bild.transform = Transform3D()
		bild.reset_physics_interpolation()


## Wo das Ding gerade zu sehen ist
func sicht() -> Transform3D:
	return bild.global_transform if bild.top_level else global_transform


func im_griff_neu(_h: Hand) -> void:
	pass


## Darf diese Hand es gerade nehmen?
func greifbar(_h: Hand) -> bool:
	return true


func benutzen(_h: Hand, _an: bool) -> void:
	pass


func ruht() -> void:
	if info.has("zeigt"):
		var n := Vector3.UP
		var beste := -1.0
		var zahl := 0
		for z: String in Lager.daten.w20:
			var a: Array = Lager.daten.w20[z]
			var d := (global_basis * Vector3(a[0], a[1], a[2])).dot(n)
			if d > beste:
				beste = d
				zahl = int(z)
		if Time.get_ticks_msec() - _geworfen < 15000 and zahl:
			set_meta("zahl", zahl)
			Hinweis.zeigen(str(zahl), global_position + Vector3(0, 0.34, 0), 0.0032, 3.0)
			Klang.spiele("fl_ding" if zahl == 20 else "fl_punkt", global_position, 0.6)


## Hand geht auf: fliegt mit dem Schwung der Hand weiter
func loslassen(h: Hand, wurf := true) -> void:
	var i := haende.find(h)
	if i < 0:
		return
	haende.remove_at(i)
	griffe.remove_at(i)
	if h.haelt == self:
		h.haelt = null
	if haende:
		_griff_merken(0)
		return
	if bild.top_level:
		global_transform = bild.global_transform.orthonormalized()
		_bild_zurueck()
		reset_physics_interpolation()
	gravity_scale = 1.0
	can_sleep = true
	if wurf and mass < 3.0:
		linear_velocity = (h.tempo * 1.15).limit_length(13.0)
		var arm := global_transform * center_of_mass - h.lage.origin
		linear_velocity += h.dreh.cross(arm).limit_length(3.0)
		angular_velocity = h.dreh.limit_length(20.0)
	else:
		linear_velocity = linear_velocity.lerp(h.tempo, 0.4).limit_length(9.0)
	_vor = linear_velocity
	if linear_velocity.length() > 1.2:
		_geworfen = Time.get_ticks_msec()
	losgelassen(h)


func losgelassen(_h: Hand) -> void:
	pass


func hervorheben(w: float) -> void:
	for k in bilder():
		k.set_instance_shader_parameter("hervor", w)


# ------------------------------------------------------------------ Aufprall
func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
	var v := s.linear_velocity
	if s.get_contact_count() > 0:
		var bester := 0.0
		var wo := s.transform.origin
		var wen: Object
		for i in s.get_contact_count():
			var g := s.get_contact_collider_velocity_at_position(i)
			var a := absf((_vor - g).dot(s.get_contact_local_normal(i)))
			if a > bester:
				bester = a
				wo = s.get_contact_collider_position(i)
				wen = s.get_contact_collider_object(i)
		if bester > 0.32:
			_treffer.call_deferred(bester, wo, wen)
	_vor = v


func _treffer(v: float, wo: Vector3, wen: Object) -> void:
	if kaputt or not is_inside_tree():
		return
	var jetzt := Time.get_ticks_msec()
	if jetzt > _klang_ab:
		_klang_ab = jetzt + 90
		var t: String = info.t
		var laut_ := clampf((v - 0.25) / 4.5, 0.03, 1.0) * (1.0 if t != "papier" else 0.5)
		Klang.spiele(KLOPF[t], wo, laut_, randf_range(0.93, 1.07) * (1.0 if t != "schwer" else clampf(1.25 - mass * 0.02, 0.7, 1.2)))
		for h in haende:
			h.puls(clampf(v * 0.25, 0.1, 1.0), 0.03)
	if wen is Ding and v > 1.0:
		var d := wen as Ding
		if d.info.has("b") and v * minf(mass / d.mass, 2.0) > float(d.info.b):
			d.zerbrechen(wo, _vor)
	aufprall(v, wo)
	if info.has("b") and v > float(info.b) * (1.0 if haende.is_empty() else 0.8):
		zerbrechen(wo, _vor)


func aufprall(_v: float, _wo: Vector3) -> void:
	pass


## Zerspringt; kommt nach einer Weile wieder an seinen Platz
func zerbrechen(wo: Vector3, v := Vector3.ZERO) -> void:
	if kaputt:
		return
	kaputt = true
	for h: Hand in haende.duplicate():
		h.puls(0.9, 0.08)
		loslassen(h, false)
	_bild_zurueck()
	var t: String = info.t
	var l: Array = BRUCH.get(t, ["plastik_bruch"])
	Klang.spiele(l[randi() % l.size()], wo, 1.0, randf_range(0.92, 1.08))
	if t == "buch":
		Scherben.seiten(self, v)
	else:
		Scherben.zerlegen(self, wo, v)
	if info.has("funkt"):
		Dunst.funken(global_position + Vector3(0, 0.05, 0), 18)
		Klang.spiele("funken", wo, 0.8)
	if info.has("erde"):
		Dunst.staub(global_position + Vector3(0, 0.05, 0), 8, 0.05, Color(0.32, 0.22, 0.15))
	zerfallen(wo)
	zerbrochen.emit(self)
	if fluechtig:
		queue_free()
		return
	_aus(true)
	get_tree().create_timer(WIEDER).timeout.connect(func() -> void:
		if is_instance_valid(self) and kaputt:
			zurueck())


func zerfallen(_wo: Vector3) -> void:
	pass


func _aus(weg: bool) -> void:
	visible = not weg
	freeze = weg
	collision_layer = 0 if weg else Kollision.DINGE
	collision_mask = 0 if weg else Kollision.WELT | Kollision.DINGE | Kollision.BEWEGT | Kollision.FAUST
	if weg and _platz >= 0:
		Flecken.liste.kein_schatten(_platz)


## Zurück an den festen Platz, heil
func zurueck() -> void:
	for h: Hand in haende.duplicate():
		loslassen(h, false)
	if fluechtig:
		queue_free()
		return
	_bild_zurueck()
	kaputt = false
	fliegt_zu = null
	_aus(false)
	var z := ebene.get_parent().get_node_or_null(NodePath(heim_raum)) if ebene else null
	if z and get_parent() != z:
		reparent(z)
	umziehen(heim_raum)
	gravity_scale = 1.0
	can_sleep = true
	hinstellen(heim)
	erneuert()
	bild.scale = Vector3.ONE * 0.01
	create_tween().tween_property(bild, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Klang.spiele("plopp", heim.origin, 0.35)
	wieder_da.emit(self)


func erneuert() -> void:
	pass


func woanders() -> bool:
	return not kaputt and haende.is_empty() and fliegt_zu == null and global_position.distance_to(heim.origin) > 0.12
