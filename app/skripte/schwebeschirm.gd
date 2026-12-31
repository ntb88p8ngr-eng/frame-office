class_name SchwebeSchirm
extends Schirm
## Schwebendes, auf Wunsch gewölbtes Fenster mit einem Linux-Programm oder eigenem Inhalt (Chef-OS, Bild).
## Leiste wie bei der Steam Frame:
## verschieben, Größe, Wölbung, an eine Hand heften, Kino, auf einen Monitor legen.

signal groesse_geaendert
signal geschlossen(s: SchwebeSchirm)
signal auf_monitor(s: SchwebeSchirm)

const LEISTE := Vector2i(1590, 104)
const TEILE := 28

var quelle := Fensterspiegel.new()
var programm := {}
var spieler: Spieler
var breite := 1.4
var ecke: Schirm                    ## Griff zum Aufziehen
var _eckt := false
var woelbung := 0.25                 ## 0 flach, 1 stark
var heft := ""                       ## "", "left_hand" oder "right_hand"
var leiste: Schirm
var _verhaeltnis := 9.0 / 16.0
var _greift := {}
var _kino := false
var _vorher: Array = []
var _gepackt: Node3D
var _griff: Transform3D
var inhalt: Control                  ## eigener Inhalt statt eines Linux-Fensters
var _knopf_steuerung: Button


func _init(e: Dictionary = {}, wer: Spieler = null, eigen: Control = null, pixel := Vector2i(1920, 1080)) -> void:
	super(pixel if eigen else Vector2i(8, 8), Vector2(1.4, 0.7875))
	inhalt = eigen
	if eigen:
		ansicht.add_child(eigen)
		_verhaeltnis = float(pixel.y) / pixel.x
	else:
		_eigen = false
		ansicht.render_target_update_mode = SubViewport.UPDATE_DISABLED
	spieler = wer
	programm = e
	add_child(quelle)


func _ready() -> void:
	super()
	_spiegelquad.queue_free()
	_spiegelquad = null
	if inhalt:
		_leiste_bauen()
		formen()
		return
	material = ShaderMaterial.new()
	material.shader = load("res://shader/schirm.gdshader")
	material.set_shader_parameter("bild", quelle.textur)
	material.set_shader_parameter("bgr", 1.0)
	_quad.material_override = material
	_quad.visible = false                 # erst mit dem ersten Bild zeigen
	quelle.neues_bild.connect(_mass_pruefen)
	quelle.neues_bild.connect(func() -> void: neu_gezeichnet = true)
	quelle.getrennt.connect(func(_t: String) -> void: schliessen())
	_leiste_bauen()
	formen()


func verbinden(e: Dictionary) -> void:
	_verhaeltnis = float(e.hoehe) / e.breite
	quelle.verbinden(e)
	formen()


func _mass_pruefen() -> void:
	_quad.visible = true
	var g := quelle.fenstermass
	if g.x > 0 and absf(g.y / g.x - _verhaeltnis) > 0.01:
		_verhaeltnis = g.y / g.x
		formen()


## Halbmesser der Wölbung; bei 0 flach
func _radius() -> float:
	return INF if woelbung < 0.02 else breite / lerpf(0.05, 1.9, woelbung)


## Punkt auf der Fläche für u (-0.5..0.5) und Höhe y
func _punkt(u: float, y: float) -> Vector3:
	var r := _radius()
	if r == INF:
		return Vector3(u * breite, y, 0)
	var a := u * breite / r
	return Vector3(sin(a) * r, y, r - cos(a) * r)


func formen() -> void:
	mass = Vector2(breite, breite * _verhaeltnis)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := TEILE if _radius() != INF else 1
	for i in n + 1:
		var u := float(i) / n
		for y in 2:
			st.set_uv(Vector2(u, y))
			st.set_normal(Vector3.BACK)
			st.add_vertex(_punkt(u - 0.5, mass.y * (0.5 - y)))
	for i in n:
		var a := i * 2
		for q in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(q)
	_quad.mesh = st.commit()
	if leiste:
		var k := clampf(breite / 1.4, 0.55, 2.2)
		leiste.groesse(k)
		leiste.position = Vector3(0, -mass.y / 2 - 0.065 * k - 0.02, 0.03)
		leiste.rotation.x = deg_to_rad(-18)
		ecke.scale = Vector3.ONE * k
		ecke.position = _punkt(0.5, -mass.y / 2) + Vector3(0.02 * k, -0.02 * k, 0.012)


func ebenenmass() -> Dictionary:
	if inhalt:
		return {"textur": ansicht.get_texture(), "mass": mass, "lage": _quad.global_transform, "radius": _radius(), "bgr": 0.0, "hell": helligkeit}
	if not _quad.visible or not quelle.textur:
		return {}
	return {"textur": quelle.textur, "mass": mass, "lage": _quad.global_transform, "radius": _radius(), "bgr": 1.0, "hell": helligkeit}


## Treffer auf der gewölbten Fläche: jedes Teilstück einzeln
func treffer(von: Vector3, richtung: Vector3) -> Dictionary:
	if not is_visible_in_tree():
		return {}
	var t := _quad.global_transform.affine_inverse()
	var o := t * von
	var d := t.basis * richtung
	var n := TEILE if _radius() != INF else 1
	for i in n:
		var a := _punkt(float(i) / n - 0.5, 0)
		var b := _punkt(float(i + 1) / n - 0.5, 0)
		var normale := Vector3(-(b.z - a.z), 0, b.x - a.x).normalized()
		var nenner := d.dot(normale)
		if nenner >= -1e-6 or (o - a).dot(normale) <= 0:
			continue
		var s := (a - o).dot(normale) / nenner
		var p := o + d * s
		var q := (p - a).dot((b - a).normalized()) / a.distance_to(b)
		if s > 0 and q >= 0 and q <= 1 and absf(p.y) <= mass.y / 2:
			return {"abstand": s, "punkt": _quad.global_transform * p, "pixel": Vector2((i + q) / n, 0.5 - p.y / mass.y) * _pixelmass()}
	return {}


func finger(spitze: Vector3) -> Dictionary:
	if heft:
		return {}
	var p := _quad.global_transform.affine_inverse() * spitze
	var r := _radius()
	var u := p.x / breite if r == INF else atan2(p.x, r - p.z) * r / breite
	var tiefe := p.z if r == INF else r - Vector2(p.x, r - p.z).length()
	if absf(u) > 0.5 or absf(p.y) > mass.y / 2 or tiefe > 0.12 or tiefe < -0.06:
		return {}
	return {"tiefe": tiefe, "pixel": Vector2(u + 0.5, 0.5 - p.y / mass.y) * _pixelmass(), "punkt": _quad.global_transform * _punkt(u, p.y)}


# ------------------------------------------------------------------ Eingaben gehen direkt ins Programm
func _pixelmass() -> Vector2:
	return Vector2(masse) if inhalt else Vector2.ONE


func spanne() -> float:
	return _pixelmass().x


func zeigen(pixel: Vector2) -> void:
	if inhalt:
		super(pixel)
		return
	_letzte = pixel
	if Steuerung.jetzt.an(quelle) != "pad":       # ein Spiel mit Gamepad soll nicht zwischen Maus und Controller springen
		quelle.zeiger(pixel)


func verlassen() -> void:
	if inhalt:
		super()


func druecken(an: bool, pixel := _letzte, doppelt := false) -> void:
	if inhalt:
		super(an, pixel, doppelt)
		return
	if an != _gedrueckt:
		_gedrueckt = an
		quelle.zeiger(pixel, true)
		quelle.klick(1, an)


func rechts(an: bool) -> void:
	if inhalt:
		super(an)
		return
	if an:
		quelle.zeiger(_letzte, true)
	quelle.klick(3, an)


func rollen(richtung: float) -> void:
	if inhalt:
		super(richtung)
		return
	quelle.rad(richtung > 0)


func rollen_quer(richtung: float) -> void:
	if inhalt:
		super(richtung)
		return
	quelle.rad_quer(richtung > 0)


func taste(e: InputEvent) -> void:
	if inhalt:
		super(e)
	elif e is InputEventKey:
		quelle.taste(e)


func schreibt() -> bool:
	return super() if inhalt else true


func schliessen() -> void:
	geschlossen.emit(self)


## Schließen samt Programm
func beenden() -> void:
	if not inhalt:
		Programme.beenden(quelle.eintrag)
	schliessen()


func titel() -> String:
	if inhalt:
		return String(get_meta("titel", "Chef-OS"))
	return programm.get("name", quelle.eintrag.get("titel", "Programm"))


# ------------------------------------------------------------------ Leiste
func _leiste_bauen() -> void:
	var lang := LEISTE if not inhalt else Vector2i(900, LEISTE.y)
	leiste = Schirm.new(lang, Vector2(lang) * 0.0008)
	leiste.nimmt_tasten = false
	leiste.rate = func() -> float: return 2.0
	add_child(leiste)
	var p := PanelContainer.new()
	p.theme = UI.thema()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.065, 0.085), 0, 12))
	var z := UI.zeile(10)
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(z)
	var griff := Button.new()
	griff.text = "Verschieben"
	griff.focus_mode = Control.FOCUS_NONE
	griff.add_theme_font_override("font", UI.schrift(620))
	griff.add_theme_stylebox_override("normal", UI.box(Color(UI.AKZENT, 0.9), 40, 20))
	griff.add_theme_stylebox_override("hover", UI.box(UI.AKZENT.lightened(0.15), 40, 20))
	griff.add_theme_stylebox_override("pressed", UI.box(UI.AKZENT.darkened(0.25), 40, 20))
	griff.add_theme_color_override("font_color", Color(0.1, 0.045, 0))
	griff.button_down.connect(_greifen)
	z.add_child(griff)
	for k: Array in [["−", func() -> void: _groesser(1 / 1.15)], ["+", func() -> void: _groesser(1.15)]]:
		var b := UI.knopf(k[0], k[1], false, 40)
		b.custom_minimum_size.x = 84
		z.add_child(b)
	for k: Array in [["bogen", _woelben], ["hand", _heften], ["kino", _kino_umschalten]]:
		z.add_child(UI.symbol(k[0], k[1], 76))
	if not inhalt:
		z.add_child(UI.symbol("tastatur", func() -> void:
			spieler.aktiv = self
			SchwebeTastatur.jetzt.umschalten(), 76))
		z.add_child(UI.symbol("zurueck", func() -> void: Steuerung.jetzt.zurueck(quelle), 76))
		_knopf_steuerung = UI.knopf("Laser", func() -> void: Steuerung.jetzt.weiter(quelle), false, 26)
		_knopf_steuerung.custom_minimum_size.x = 220
		z.add_child(_knopf_steuerung)
		Steuerung.jetzt.geaendert.connect(_steuerung_zeigen)
		z.add_child(UI.knopf("Auf Monitor", func() -> void: auf_monitor.emit(self), false, 26))
	z.add_child(UI.knopf("Schließen", beenden, false, 26))
	leiste.ansicht.add_child(p)
	# Ecke unten rechts: anfassen und ziehen ändert die Größe
	ecke = Schirm.new(Vector2i(96, 96), Vector2(0.065, 0.065))
	ecke.nimmt_tasten = false
	ecke.rate = func() -> float: return 2.0
	add_child(ecke)
	var e := Button.new()
	e.set_anchors_preset(Control.PRESET_FULL_RECT)
	e.focus_mode = Control.FOCUS_NONE
	e.icon = load("res://icons/z_groesse.svg")
	e.expand_icon = true
	for zu: Array in [["normal", Color(0.10, 0.11, 0.14)], ["hover", UI.AKZENT.darkened(0.1)], ["pressed", UI.AKZENT]]:
		e.add_theme_stylebox_override(zu[0], UI.box(zu[1], 22, 20))
	e.button_down.connect(func() -> void: _eckt = true)
	ecke.ansicht.add_child(e)


func _steuerung_zeigen() -> void:
	var a := Steuerung.jetzt.an(quelle)
	_knopf_steuerung.text = Steuerung.NAMEN[a]
	_knopf_steuerung.add_theme_stylebox_override("normal", UI.box(UI.KARTE_HELL if a == "" else Color(UI.AKZENT, 0.85), 22, 18))
	leiste.zeichnen()


## Breite in Metern, dazu auf Wunsch Wölbung (0 bis 1) und Abstand
func setze(breite_: float, woelbung_ := -1.0, abstand := 0.0) -> void:
	breite = clampf(breite_, 0.35, 6.0)
	if woelbung_ >= 0.0:
		woelbung = woelbung_
	formen()
	if abstand > 0.0:
		_vor_blick(abstand)


func _groesser(f: float) -> void:
	breite = clampf(breite * f, 0.35, 6.0)
	formen()


func _woelben() -> void:
	woelbung = {0.0: 0.25, 0.25: 0.5, 0.5: 0.85, 0.85: 0.0}.get(snappedf(woelbung, 0.05), 0.0)
	formen()


## Reihum: frei schwebend, linke Hand, rechte Hand
func _heften() -> void:
	if not spieler.vr:
		return
	if heft == "":
		_vorher = [global_transform, breite, woelbung]
		breite = 0.42
		woelbung = 0.0
		heft = "left_hand"
	elif heft == "left_hand":
		heft = "right_hand"
	else:
		heft = ""
		global_transform = _vorher[0]
		breite = _vorher[1]
		woelbung = _vorher[2]
	formen()


func _kino_umschalten() -> void:
	_kino = not _kino
	heft = ""
	if _kino:
		_vorher = [global_transform, breite, woelbung]
		breite = 4.6
		woelbung = 0.5
		_vor_blick(3.4)
	elif _vorher:
		global_transform = _vorher[0]
		breite = _vorher[1]
		woelbung = _vorher[2]
	formen()


func vor_blick() -> void:
	_vor_blick(1.5)


func _vor_blick(abstand: float) -> void:
	var k := spieler.kamera
	var vor := -k.global_basis.z
	vor.y = 0
	vor = vor.normalized() if vor.length() > 0.1 else Vector3.FORWARD
	global_position = k.global_position + vor * abstand + Vector3(0, 0.05, 0)
	_zum_kopf()


func _zum_kopf() -> void:
	var k := spieler.kamera.global_position
	var d := global_position - k
	if d.length() > 0.05:
		look_at(global_position + d, Vector3.UP)


## Mit der Greiftaste packen: das Fenster hängt an der Hand, bis sie loslässt
func packen(hand_: Node3D) -> void:
	heft = ""
	_gepackt = hand_
	_griff = hand_.global_transform.affine_inverse() * global_transform


func loslassen() -> void:
	_gepackt = null


func _greifen() -> void:
	var s: Array = spieler.strahl()
	if s.is_empty():
		return
	heft = ""
	_greift = {"abstand": maxf((leiste.global_position - s[0]).length(), 0.3), "versatz": global_position - leiste.global_position}


func _process(dt: float) -> void:
	if inhalt:
		super(dt)
	if is_instance_valid(_gepackt):
		global_transform = (_gepackt.global_transform * _griff).orthonormalized()
		return
	if _eckt:
		var s: Array = spieler.strahl()
		if s.is_empty() or not s[2]:
			_eckt = false
			ecke.druecken(false)
			groesse_geaendert.emit()
			return
		# Wo trifft der Strahl die Ebene des Fensters? Die Ecke folgt ihm, die Mitte bleibt.
		var e := Plane(global_basis.z.normalized(), ecke.global_position)
		var p: Variant = e.intersects_ray(s[0], s[1])
		if p != null:
			var q := global_transform.affine_inverse() * (p as Vector3)
			var b := clampf(maxf(q.x * 2.0, -q.y * 2.0 / maxf(_verhaeltnis, 0.1)), 0.35, 6.0)
			if absf(b - breite) > 0.004:
				breite = lerpf(breite, b, 0.5)
				formen()
		return
	if _greift:
		var s: Array = spieler.strahl()
		if s.is_empty() or not s[2]:
			_greift = {}
			leiste.druecken(false)
			return
		_greift.abstand = clampf(_greift.abstand * (1.0 + s[3] * dt * 1.6), 0.35, 9.0)
		global_position = s[0] + s[1] * _greift.abstand + _greift.versatz
		_zum_kopf()
	elif heft:
		var h: XRController3D = spieler.hand(heft)
		if h and h.get_has_tracking_data():
			global_position = h.global_position + h.global_basis * Vector3(0, 0.16, -0.10)
			_zum_kopf()
