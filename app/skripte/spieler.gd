class_name Spieler
extends Node3D
## Bewegung, Zeiger und Eingaben. In VR über OpenXR, ohne Brille mit Maus und Tastatur.

signal menue

const HINDERNISSE: Array[Rect2] = [  # x, z, Breite, Tiefe
	Rect2(-1.80, -1.45, 1.15, 2.60), Rect2(-1.78, 1.32, 0.62, 0.44), Rect2(3.35, -2.95, 1.35, 2.75), Rect2(1.70, -3.60, 3.0, 1.15),
	Rect2(2.05, -2.05, 1.0, 1.0), Rect2(-4.85, 3.35, 5.75, 0.6), Rect2(1.35, 3.40, 3.3, 0.5), Rect2(-4.25, -3.95, 3.9, 0.6),
	Rect2(0.75, 0.45, 3.0, 0.95), Rect2(-4.65, -3.05, 0.6, 0.6), Rect2(-4.6, 2.2, 0.65, 0.65), Rect2(4.15, 1.65, 0.6, 0.6),
]
const RAUM := Rect2(-4.75, -3.75, 9.5, 7.5)
## Sitzplätze: Ort und Blickrichtung (Gier)
const SITZE := {
	"chef": [Vector3(-0.42, 0, -0.15), PI / 2],
	"studio": [Vector3(2.25, 0, 1.70), 0.0],
}

var vr := false
var kamera: Camera3D
var schirme: Array[Schirm] = []
var tempo := 2.0
var drehschritt := 30.0
var aktiv: Schirm

var _wurzel: XROrigin3D
var _haende: Array[Dictionary] = []
var _blick := Vector2(PI / 2, -0.04)
var _schau := false
var _gedreht := false
var _platziert := false
var _maus := Vector2.ZERO
var _hoehe := 1.24


func _ready() -> void:
	_wurzel = XROrigin3D.new()
	add_child(_wurzel)
	var xr := XRServer.find_interface("OpenXR")
	if xr and not OS.get_cmdline_user_args().has("--flach") and (xr.is_initialized() or xr.initialize()):
		vr = true
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		kamera = XRCamera3D.new()
		xr.connect("pose_recentered", func() -> void: _platziert = false)
	else:
		kamera = Camera3D.new()
		kamera.fov = 72
	kamera.near = 0.04
	kamera.far = 200
	_wurzel.add_child(kamera)
	kamera.current = true
	if vr:
		for h: StringName in [&"left_hand", &"right_hand"]:
			_haende.append(_hand(h))
	else:
		zum_schreibtisch()
	print("Anzeige: ", "VR (OpenXR)" if vr else "Fenster")


func _hand(tracker: StringName) -> Dictionary:
	var ziel := XRController3D.new()
	ziel.tracker = tracker
	ziel.pose = &"aim"
	_wurzel.add_child(ziel)
	var griff := XRController3D.new()
	griff.tracker = tracker
	griff.pose = &"grip"
	_wurzel.add_child(griff)
	griff.add_child(_handform(tracker == &"left_hand"))
	var strahl := MeshInstance3D.new()
	var z := CylinderMesh.new()
	z.top_radius = 0.0012
	z.bottom_radius = 0.0022
	z.height = 1.0
	z.radial_segments = 6
	z.rings = 1
	strahl.mesh = z
	strahl.material_override = _leuchtend(Color(1, 0.62, 0.32, 0.55))
	strahl.rotation.x = -PI / 2
	ziel.add_child(strahl)
	var punkt := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.007
	s.height = 0.014
	s.radial_segments = 12
	s.rings = 6
	punkt.mesh = s
	punkt.material_override = _leuchtend(Color(1, 0.8, 0.6, 1))
	punkt.top_level = true
	ziel.add_child(punkt)
	ziel.button_pressed.connect(func(n: String) -> void:
		if n == "by_button" or n == "menu_button":
			menue.emit())
	return {"ziel": ziel, "strahl": strahl, "punkt": punkt, "gedrueckt": false, "beruehrt": false, "schirm": null, "roll": 0.0}


func _handform(links: bool) -> Node3D:
	# Schlichter Handschuh aus Kapseln
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.09, 0.095, 0.11)
	m.roughness = 0.6
	var kapsel := func(von: Vector3, bis: Vector3, r: float) -> void:
		var k := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = von.distance_to(bis) + r * 2
		c.radial_segments = 14
		c.rings = 4
		k.mesh = c
		k.material_override = m
		k.position = (von + bis) / 2
		var y := (bis - von).normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		k.basis = Basis(x, y, x.cross(y))
		n.add_child(k)
	var s := -1.0 if links else 1.0
	kapsel.call(Vector3(0.012 * s, 0, 0.03), Vector3(0.010 * s, 0, -0.03), 0.032)
	kapsel.call(Vector3(-0.012 * s, 0.018, -0.045), Vector3(-0.014 * s, 0.014, -0.105), 0.0105)
	for i in 3:
		var y := -0.004 - i * 0.019
		kapsel.call(Vector3(-0.004 * s, y, -0.055), Vector3(-0.034 * s, y, -0.062), 0.0105)
	kapsel.call(Vector3(-0.022 * s, 0.03, -0.01), Vector3(-0.036 * s, 0.026, -0.052), 0.011)
	return n


func _leuchtend(f: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = f
	if f.a < 1:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func zum_schreibtisch() -> void:
	setzen("chef")


## Setzt den Kopf an einen Platz, Blick auf die Monitore.
func setzen(platz: String) -> void:
	var ort: Vector3 = SITZE[platz][0]
	var blick: float = SITZE[platz][1]
	if vr:
		var kopf := kamera.transform
		var vorn := -kopf.basis.z
		var gier := atan2(-vorn.x, -vorn.z)
		_wurzel.rotation.y = blick - gier
		var versatz := _wurzel.basis * Vector3(kopf.origin.x, 0, kopf.origin.z)
		_wurzel.position = ort - versatz
	else:
		_hoehe = 1.24
		_wurzel.position = ort
		_blick = Vector2(blick, 0.02)
		_flach_kamera()


func _flach_kamera() -> void:
	kamera.position.y = _hoehe
	kamera.rotation = Vector3(_blick.y, _blick.x, 0)


func _gehen(richtung: Vector3) -> void:
	var kopf := kamera.global_position
	for achse: Vector3 in [Vector3(richtung.x, 0, 0), Vector3(0, 0, richtung.z)]:
		var p := Vector2(kopf.x + achse.x, kopf.z + achse.z)
		if RAUM.has_point(p) and not HINDERNISSE.any(func(r: Rect2) -> bool: return r.grow(0.16).has_point(p) and not r.grow(0.16).has_point(Vector2(kopf.x, kopf.z))):
			_wurzel.global_position += achse
			kopf += achse


func _process(dt: float) -> void:
	if vr:
		_vr(dt)
	else:
		_flach(dt)


func _vr(dt: float) -> void:
	if not _platziert and kamera.transform.origin.length() > 0.05:
		_platziert = true
		zum_schreibtisch()
	var links: XRController3D = _haende[0].ziel
	var rechts: XRController3D = _haende[1].ziel
	var stick := links.get_vector2("primary")
	if stick.length() > 0.18 and _haende[0].schirm == null:
		var b := kamera.global_basis
		var vor := Vector3(-b.z.x, 0, -b.z.z).normalized()
		var seit := Vector3(b.x.x, 0, b.x.z).normalized()
		_gehen((vor * stick.y + seit * stick.x) * tempo * dt)
	var dreh := rechts.get_vector2("primary").x
	if absf(dreh) > 0.7 and not _gedreht and _haende[1].schirm == null:
		_gedreht = true
		var kopf := kamera.global_position
		_wurzel.rotate_y(-signf(dreh) * deg_to_rad(drehschritt))
		var neu := kamera.global_position
		_wurzel.global_position += Vector3(kopf.x - neu.x, 0, kopf.z - neu.z)
	elif absf(dreh) < 0.3:
		_gedreht = false
	for h in _haende:
		_zeiger(h, dt)


func _zeiger(h: Dictionary, dt: float) -> void:
	var ziel: XRController3D = h.ziel
	var strahl: MeshInstance3D = h.strahl
	var punkt: MeshInstance3D = h.punkt
	var da := ziel.get_is_active() and ziel.get_has_tracking_data()
	strahl.visible = da
	punkt.visible = false
	if da:
		fuehren(h, ziel.global_position, -ziel.global_basis.z, ziel.get_float("trigger"), ziel.get_vector2("primary").y, dt)


## Wertet einen Zeigestrahl aus: Berührung, Abzug und Rollen
func fuehren(h: Dictionary, von: Vector3, richtung: Vector3, abzug: float, stick: float, dt: float) -> void:
	var ziel: XRController3D = h.ziel
	var strahl: MeshInstance3D = h.strahl
	var punkt: MeshInstance3D = h.punkt
	punkt.visible = false
	# Berühren mit der Spitze
	for s in schirme:
		var f := s.finger(von + richtung * 0.03)
		if f and s.is_visible_in_tree():
			strahl.visible = false
			punkt.visible = true
			punkt.global_position = f.punkt
			aktiv = s
			s.zeigen(f.pixel)
			if f.tiefe < 0.004 and not h.beruehrt:
				h.beruehrt = true
				s.druecken(true, f.pixel)
				ziel.trigger_haptic_pulse("haptic", 0, 0.4, 0.02, 0)
			elif f.tiefe > 0.018 and h.beruehrt:
				h.beruehrt = false
				s.druecken(false, f.pixel)
			h.schirm = s
			return
	if h.beruehrt:
		h.beruehrt = false
		if h.schirm:
			h.schirm.druecken(false)
	var bester := {}
	var schirm: Schirm = null
	for s in schirme:
		var t := s.treffer(von, richtung)
		if t and (bester.is_empty() or t.abstand < bester.abstand):
			bester = t
			schirm = s
	if h.schirm and h.gedrueckt and h.schirm != schirm:
		h.schirm.druecken(false)
		h.gedrueckt = false
	h.schirm = schirm
	var lang := 0.6
	if schirm:
		lang = bester.abstand
		punkt.visible = true
		punkt.global_position = bester.punkt
		var druck := abzug > (0.35 if h.gedrueckt else 0.55)
		if druck or aktiv == schirm or not _anderer_drueckt(h):
			schirm.zeigen(bester.pixel)
		if druck != h.gedrueckt:
			h.gedrueckt = druck
			aktiv = schirm
			schirm.druecken(druck, bester.pixel)
			if druck:
				ziel.trigger_haptic_pulse("haptic", 0, 0.25, 0.015, 0)
		h.roll = h.roll + dt * absf(stick) * 14.0 if absf(stick) > 0.25 else 0.0
		if h.roll > 1.0:
			h.roll = 0.0
			schirm.rollen(signf(stick))
	else:
		h.gedrueckt = false
	strahl.scale.y = lang
	strahl.position.z = -lang / 2


func _anderer_drueckt(h: Dictionary) -> bool:
	return _haende.any(func(a: Dictionary) -> bool: return a != h and a.gedrueckt)


func _flach(dt: float) -> void:
	if aktiv == null or not _schreibt():
		var v := Vector3.ZERO
		var b := kamera.global_basis
		var vor := Vector3(-b.z.x, 0, -b.z.z).normalized()
		var seit := Vector3(b.x.x, 0, b.x.z).normalized()
		v += vor * (float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
		v += seit * (float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)))
		if v.length() > 0.1:
			_hoehe = move_toward(_hoehe, 1.68, dt * 1.5)
			_flach_kamera()
			_gehen(v.normalized() * tempo * dt)


func _schreibt() -> bool:
	var f := aktiv.ansicht.gui_get_focus_owner()
	return f is LineEdit or f is TextEdit or (f != null and f.has_meta("tasten"))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey:
		if e.pressed and not e.echo and e.physical_keycode == KEY_F1:
			menue.emit()
			return
		var s := aktiv if aktiv else (schirme[0] if schirme else null)
		if s:
			s.taste(e)
		return
	if vr:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		_schau = e.pressed
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _schau else Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseMotion:
		if _schau:
			_blick -= e.relative * 0.0032
			_blick.y = clampf(_blick.y, -1.45, 1.45)
			_flach_kamera()
		else:
			_maus = e.position
			_mausstrahl(func(s: Schirm, t: Dictionary) -> void: s.zeigen(t.pixel))
	elif e is InputEventMouseButton:
		_maus = e.position
		if e.button_index == MOUSE_BUTTON_LEFT:
			if not e.pressed and aktiv:
				aktiv.druecken(false)
			else:
				_mausstrahl(func(s: Schirm, t: Dictionary) -> void:
					aktiv = s
					s.druecken(e.pressed, t.pixel, e.double_click))
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_mausstrahl(func(s: Schirm, _t: Dictionary) -> void: s.rollen(1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0))


func _mausstrahl(tun: Callable) -> void:
	var von := kamera.project_ray_origin(_maus)
	var nach := kamera.project_ray_normal(_maus)
	var bester := {}
	var schirm: Schirm
	for s in schirme:
		var t := s.treffer(von, nach)
		if t and (bester.is_empty() or t.abstand < bester.abstand):
			bester = t
			schirm = s
	if schirm:
		tun.call(schirm, bester)
