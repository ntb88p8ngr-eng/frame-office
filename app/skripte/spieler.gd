class_name Spieler
extends Node3D
## Bewegung, Zeiger und Eingaben. In VR über OpenXR, ohne Brille mit Maus und Tastatur.

signal menue

signal greifen(h: Dictionary, an: bool)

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
var _teleport: Teleport
var _zielt := -1                 ## Hand, die gerade ein Ziel sucht
var _zielwinkel := 0.0
var _schleier: MeshInstance3D    ## kurzes Abdunkeln beim Versetzen
var _tunnel: MeshInstance3D      ## engeres Sichtfeld beim Laufen
var _tunnel_soll := 0.0
var _unterwegs := false
var boden := 0.0                    ## Versatz der Höhe an besonderen Orten (Wald)
var _war_schon_da := false
var _sitz := 0.0                   ## Augenhöhe auf einem Sitzplatz, 0: keine besondere
var _sitz_kopf := Vector2.ZERO     ## Kopfhöhe der Brille und eingestellte Höhe beim Hinsetzen
var sitze: Sitze                   ## Stühle und Sofas zum Hinsetzen
var _fuehrt := {}               ## Schirm -> Controller, der dort den Zeiger führt
var rechts_auf := {}             ## Controller -> Schirm, auf dem er gerade rechts klickt
var menue_tafel: HandMenue
var ursprung: Node3D             ## Nullpunkt der Brille im Raum
var griffe_belegt := false       ## Greifen gehört gerade dem Gamepad
var tasten_belegt := false       ## ein Programm bekommt gerade alle Tasten der Controller
signal versetzt                              ## an einen anderen Ort gesetzt, nicht gelaufen

var fest := false                            ## Durchsicht: Laufen, Springen und Drehen ruhen, die Welt ist ja echt
var stick_belegt: Array[bool] = [false, false]   ## Flipper oder Spielautomat benutzt gerade diesen Stick


func _ready() -> void:
	_wurzel = XROrigin3D.new()
	add_child(_wurzel)
	ursprung = _wurzel
	var xr := XRServer.find_interface("OpenXR")
	# Godot initialisiert OpenXR vor Vulkan. Nach einem Loader-Fehler im selben
	# Prozess kein zweites xrCreateInstance auslösen.
	if xr and xr.is_initialized() and not OS.get_cmdline_user_args().has("--flach"):
		vr = true
		# Die Controller verwenden eigene Strahlen. Godots Objektwahl ist nur für Mono.
		get_viewport().physics_object_picking = false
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
	_teleport = Teleport.new()
	add_child(_teleport)
	menue_tafel = HandMenue.new(self)
	add_child(menue_tafel)
	menue_tafel.reisen.connect(reisen)
	if vr:
		_schleier = _vorhang(0.0)
		_tunnel = _vorhang(0.36)
		for h: StringName in [&"left_hand", &"right_hand"]:
			_haende.append(_hand(h))
	else:
		zum_start()
	Einst.geaendert.connect(func(n: String) -> void:
		if n in ["kopfhoehe", "stehhoehe"]:
			_hoehe_anwenden())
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
	var modell := HandModell.new(tracker == &"left_hand")
	griff.add_child(modell)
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
		if tasten_belegt or ziel.has_meta("maus"):
			return
		var auf := schirm_von(String(ziel.tracker))
		if n == "by_button" and auf and String(ziel.tracker) == "right_hand" and Steuerung.jetzt and Steuerung.jetzt.laser_zurueck(auf):
			ziel.trigger_haptic_pulse("haptic", 0, 0.3, 0.02, 0)
		elif n == "by_button" and auf and auf.nimmt_tasten:    # Laser auf einem Bildschirm: rechte Maustaste
			rechts_auf[ziel] = auf
			auf.rechts(true)
			ziel.trigger_haptic_pulse("haptic", 0, 0.3, 0.02, 0)
		elif n == "by_button" or n == "menu_button":
			menue.emit()
		elif n == "ax_button":
			menue_tafel.umschalten(ziel))
	ziel.button_released.connect(func(n: String) -> void:
		if n == "by_button" and rechts_auf.has(ziel):
			if is_instance_valid(rechts_auf[ziel]):
				rechts_auf[ziel].rechts(false)
			rechts_auf.erase(ziel))
	return {"ziel": ziel, "griff": griff, "modell": modell, "strahl": strahl, "punkt": punkt, "gedrueckt": false, "beruehrt": false, "schirm": null, "abstand": INF,
		"roll": 0.0, "greift": false, "gedreht": false, "spur": [], "halt": null, "halt_seit": 0}


## Schwarze Fläche vor den Augen; loch > 0 lässt die Mitte frei
func _vorhang(loch: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ringe := [[loch, 0.0], [loch * 1.7, 1.0], [2.4, 1.0]] if loch > 0 else [[0.0, 1.0], [2.4, 1.0]]
	for k: Array in ringe:
		for i in 25:
			var a := i * TAU / 24
			st.set_color(Color(0, 0, 0, k[1]))
			st.add_vertex(Vector3(cos(a) * k[0], sin(a) * k[0], -0.5))
	for k in ringe.size() - 1:
		for i in 24:
			var a := k * 25 + i
			for q in [a, a + 25, a + 1, a + 1, a + 25, a + 26]:
				st.add_index(q)
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = 120
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	kamera.add_child(n)
	return n


static func _dichte(n: MeshInstance3D, a: float) -> void:
	n.visible = a > 0.01
	(n.material_override as StandardMaterial3D).albedo_color.a = a


func _leuchtend(f: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = f
	if f.a < 1:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Startpunkt aus den Einstellungen
func zum_start() -> void:
	if Waechter.sicher:
		setzen("chef")
		return
	var s: String = Einst.hole("startpunkt")
	if s == "letzter" and Einst.hole("letzter_ort"):
		var l: Dictionary = Einst.hole("letzter_ort")
		if Grundriss.etage_bei(l.z) == "07":
			Wohnung.jetzt.sofort()
		versetzen(Vector3(l.x, 0, l.z), l.gier, false)
		return
	if s.begins_with("eigen:"):
		for e: Dictionary in Einst.hole("eigene_orte"):
			if e.name == s.substr(6):
				versetzen(Vector3(e.x, 0, e.z), e.gier, false)
				return
	setzen(s if Grundriss.orte.has(s) else "chef")


## Für den Startpunkt „Zuletzt gewesen“
func ort_merken() -> void:
	if Waechter.sicher:
		return
	var p := kamera.global_position
	if Grundriss.innen(Vector2(p.x, p.z)):
		Einst.setze("letzter_ort", {"x": p.x, "z": p.z, "gier": kamera.global_rotation.y})


func zum_schreibtisch() -> void:
	setzen("chef")


## Setzt den Kopf an einen Platz aus dem Grundriss
func setzen(platz: String) -> void:
	if platz.begins_with("wohnung"):
		Wohnung.jetzt.sofort()
	var o: Array = Grundriss.orte[platz]
	versetzen(o[1], o[2], o[3], o[4] if o.size() > 4 else 0.0)


## Wie setzen, mit kurzem Abdunkeln
func reisen(platz: String) -> void:
	if platz.begins_with("wohnung") and not Wohnung.steht():
		Wohnung.jetzt.hin(platz)
		return
	var o: Array = Grundriss.orte[platz]
	springen(o[1], o[2], o[3], o[4] if o.size() > 4 else 0.0)


## Kurz abdunkeln, dann etwas tun
func mit_blende(tun: Callable, hin := 0.35, dunkel := 0.25, zurueck := 0.6) -> void:
	if not vr:
		tun.call()
		return
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: _dichte(_schleier, a), 0.0, 1.0, hin)
	tw.tween_callback(tun)
	tw.tween_interval(dunkel)
	tw.tween_method(func(a: float) -> void: _dichte(_schleier, a), 1.0, 0.0, zurueck)


## Langsam schwarz und schwarz bleiben, bis aufhellen() kommt
func abdunkeln(dauer := 0.5) -> void:
	if vr:
		var tw := create_tween()
		tw.tween_method(func(a: float) -> void: _dichte(_schleier, a), 0.0, 1.0, dauer)
		await tw.finished


func aufhellen(dauer := 0.6) -> void:
	if vr:
		var tw := create_tween()
		tw.tween_method(func(a: float) -> void: _dichte(_schleier, a), 1.0, 0.0, dauer)
		await tw.finished


## auge: Augenhöhe auf einem Sitzplatz, 0 für die eigene
func springen(ort: Vector3, blick: float, sitzend := false, auge := 0.0) -> void:
	if not vr:
		versetzen(ort, blick, sitzend, auge)
		return
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: _dichte(_schleier, a), 0.0, 1.0, 0.07)
	tw.tween_callback(versetzen.bind(ort, blick, sitzend, auge))
	tw.tween_method(func(a: float) -> void: _dichte(_schleier, a), 1.0, 0.0, 0.12)


## Ohne Drehung an eine Stelle im selben Abstand, z. B. im Aufzug
func verschieben(um: Vector3) -> void:
	_wurzel.position += um
	if not vr:
		_flach_kamera()


func haende_zeigen(an: bool) -> void:
	for h in _haende:
		(h.modell as Node3D).visible = an


func versetzen(ort: Vector3, blick: float, sitzend := false, auge := 0.0) -> void:
	versetzt.emit()
	_unterwegs = not sitzend
	_sitz = auge if sitzend else 0.0
	_sitz_kopf = Vector2(kamera.transform.origin.y, Einst.hole("kopfhoehe"))
	if vr:
		var kopf := kamera.transform
		var vorn := -kopf.basis.z
		_wurzel.rotation.y = blick - atan2(-vorn.x, -vorn.z)
		_wurzel.position = ort - _wurzel.basis * Vector3(kopf.origin.x, 0, kopf.origin.z)
		_wurzel.position.y = _anheben()
	else:
		_hoehe = auge - float(Einst.hole("kopfhoehe")) if _sitz > 0.0 else 1.24 if sitzend else 1.68
		_wurzel.position = ort
		_blick = Vector2(blick, 0.02 if sitzend else -0.06)
		_flach_kamera()


## Wer im Sitzen spielt, geht trotzdem auf Augenhöhe durchs Büro
func _anheben() -> float:
	var h := kamera.transform.origin.y
	if _sitz > 0.0 and not _unterwegs:            # auf einem Stuhl: Augen so hoch wie dort, egal ob man wirklich sitzt oder steht
		return _sitz - _sitz_kopf.x + float(Einst.hole("kopfhoehe")) - _sitz_kopf.y + boden
	return float(Einst.hole("kopfhoehe")) + _stehhoehe(h) + boden


## Augenhöhe über dem Boden, so wie sie gerade ist
func augenhoehe() -> float:
	return kamera.global_position.y


## Verschiebt die Augenhöhe, um = Meter
func hoeher(um: float) -> void:
	Einst.setze("kopfhoehe", clampf(float(Einst.hole("kopfhoehe")) + um, -0.8, 1.2))


## Setzt die Augen auf diese Höhe über dem Boden, egal wie groß man ist oder worauf man sitzt
func auf_hoehe(ziel: float) -> void:
	hoeher(ziel - augenhoehe())


func _hoehe_anwenden() -> void:
	if vr:
		_wurzel.position.y = _anheben()
	else:
		_flach_kamera()


func _stehhoehe(h: float) -> float:
	return 1.66 - h if _unterwegs and Einst.hole("stehhoehe") and h > 0.4 and h < 1.38 else 0.0


func _flach_kamera() -> void:
	kamera.position.y = _hoehe + float(Einst.hole("kopfhoehe")) + boden
	kamera.rotation = Vector3(_blick.y, _blick.x, 0)


func _gehen(richtung: Vector3) -> void:
	var kopf := kamera.global_position
	for achse: Vector3 in [Vector3(richtung.x, 0, 0), Vector3(0, 0, richtung.z)]:
		var p := Vector2(kopf.x + achse.x, kopf.z + achse.z)
		# Wer (im echten Zimmer) schon in einem Möbel steht, darf hinaus
		if Grundriss.innen(p, 0.0) and (Grundriss.frei(p) or not Grundriss.frei(Vector2(kopf.x, kopf.z))):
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
		if fest:
			pass                                   # nur neu ausgerichtet, die echte Umgebung bleibt
		elif _war_schon_da:
			zum_schreibtisch()
		else:
			_war_schon_da = true
			zum_start()
	_tunnel_soll = 0.0
	for i in (0 if fest else 2):
		_stick(i, dt)
	_wurzel.position.y = move_toward(_wurzel.position.y, _anheben() if absf(_wurzel.position.y - _anheben()) > 0.12 else _wurzel.position.y, dt * 1.6)
	var a: float = (_tunnel.material_override as StandardMaterial3D).albedo_color.a if _tunnel.visible else 0.0
	_dichte(_tunnel, move_toward(a, _tunnel_soll, dt * 5))
	for h in _haende:
		_zeiger(h, dt)


## Sticks: links laufen, rechts zielen und springen, drehen, zurücktreten
func _stick(i: int, dt: float) -> void:
	var h := _haende[i]
	var c: XRController3D = h.ziel
	var s := c.get_vector2("primary")
	if _zielt == i:
		if s.length() > 0.7:
			_zielwinkel = atan2(-s.x, s.y)
		var vor := -kamera.global_basis.z
		if s.length() < 0.35:
			_zielt = -1
			var platz := _teleport.sitz
			var z: Variant = _teleport.beenden()
			h.gedreht = true
			if platz >= 0:
				c.trigger_haptic_pulse("haptic", 0, 0.5, 0.03, 0)
				sitze.setzen(platz)
			elif z != null:
				c.trigger_haptic_pulse("haptic", 0, 0.5, 0.03, 0)
				springen(z, _teleport.gier)
		else:
			_teleport.zielen(c.global_position, -c.global_basis.z, atan2(-vor.x, -vor.z) + (_zielwinkel if absf(_zielwinkel) > 0.35 else 0.0), sitze)
		return
	if stick_belegt[i] or h.schirm != null and h.abstand < 4.0:
		return                      # hier rollt der Stick den Inhalt
	if i == 0 and Einst.hole("stick_links") == "laufen":
		if s.length() > 0.18:
			var b := kamera.global_basis
			var vor := Vector3(-b.z.x, 0, -b.z.z).normalized()
			var seit := Vector3(b.x.x, 0, b.x.z).normalized()
			_unterwegs = true
			_gehen((vor * s.y + seit * s.x) * tempo * dt)
			if Einst.hole("blende"):
				_tunnel_soll = clampf(s.length() * 1.2, 0, 0.92)
		return
	if s.length() < 0.3:
		h.gedreht = false
	if h.gedreht or s.length() < 0.7:
		return
	if s.y > absf(s.x):
		if i == 0 or Einst.hole("stick_rechts") == "teleport":
			_zielt = i
			_zielwinkel = 0.0
	elif s.y < -absf(s.x):
		h.gedreht = true
		_unterwegs = true
		var b := kamera.global_basis.z
		for k in 6:
			_gehen(Vector3(b.x, 0, b.z).normalized() * 0.1)
	else:
		h.gedreht = true
		_drehen(-signf(s.x) * deg_to_rad(drehschritt))


func _drehen(winkel: float) -> void:
	var kopf := kamera.global_position
	_wurzel.rotate_y(winkel)
	var neu := kamera.global_position
	_wurzel.global_position += Vector3(kopf.x - neu.x, 0, kopf.z - neu.z)


func _zeiger(h: Dictionary, dt: float) -> void:
	var ziel: XRController3D = h.ziel
	var strahl: MeshInstance3D = h.strahl
	var punkt: MeshInstance3D = h.punkt
	var da := ziel.get_is_active() and ziel.get_has_tracking_data()
	strahl.visible = da
	punkt.visible = false
	var fest := ziel.get_float("grip") > (0.35 if h.greift else 0.6) and not griffe_belegt
	if fest != h.greift:
		h.greift = fest
		greifen.emit(h, fest)
	if not da or _zielt >= 0 and _haende[_zielt] == h or h.has("ruht"):          # schläft, zielt für den Teleport oder liegt auf der Maus
		strahl.visible = false
		_zeiger_weg(h)
		return
	if da:
		# Hat ein Programm die Sticks, rollt der Stick dort nicht noch zusätzlich das Mausrad
		var stick := Vector2.ZERO if stick_belegt[_haende.find(h)] else ziel.get_vector2("primary")
		fuehren(h, ziel.global_position, -ziel.global_basis.z, 0.0 if h.get("voll", false) else ziel.get_float("trigger"), stick.y, dt, stick.x)
		if h.get("nah", false):              # Finger tippt gleich: kein Strahl im Weg
			strahl.visible = false


## Diese Hand zeigt nicht mehr: alles loslassen, was sie noch hält, und die Führung abgeben
func _zeiger_weg(h: Dictionary) -> void:
	if is_instance_valid(h.schirm) and (h.gedrueckt or h.beruehrt):
		h.schirm.druecken(false)
	h.gedrueckt = false
	h.beruehrt = false
	_verlassen(h)
	h.schirm = null
	h.abstand = INF
	h.halt = null
	h.spur.clear()
	(h.ziel as Node).set_meta("schirm", null)


## Diese Hand verlässt ihren Bildschirm; zeigt keine andere mehr darauf, wird dort nichts mehr hervorgehoben
func _verlassen(h: Dictionary) -> void:
	var s: Variant = h.schirm
	if is_instance_valid(s) and not _haende.any(func(a: Dictionary) -> bool: return a != h and is_instance_valid(a.schirm) and a.schirm == s):
		(s as Schirm).verlassen()


## Zeigen beide Hände auf denselben Schirm, führt nur eine den Zeiger. Sonst springt er hin und her und Klicks landen daneben.
## Es führt, wer drückt; sonst die Hand, die sich bewegt. Eine ruhende Hand auf dem Schoß hält den Zeiger also nicht fest.
func _fuehrung(h: Dictionary, s: Schirm, richtung: Vector3, druck: bool, dt: float) -> bool:
	var alt: Vector3 = h.get("richtung", richtung)
	h["richtung"] = richtung
	h["tempo"] = lerpf(h.get("tempo", 0.0), alt.angle_to(richtung) / maxf(dt, 0.001), clampf(dt * 8.0, 0.0, 1.0))
	var ziel: Node = h.ziel
	ziel.set_meta("schirm", s)
	var chef: Dictionary = {}
	for a in _haende:
		if is_instance_valid(_fuehrt.get(s)) and a.ziel == _fuehrt[s] and a.schirm == s:
			chef = a
	if chef.is_empty() or druck and not h.gedrueckt or chef != h and not chef.gedrueckt and h.tempo > 0.12 and h.tempo > chef.get("tempo", 0.0) * 2.5:
		_fuehrt[s] = ziel
	return _fuehrt[s] == ziel


func zeigt_auf(s: Schirm) -> bool:
	return _haende.any(func(h: Dictionary) -> bool: return is_instance_valid(h.schirm) and h.schirm == s)


## Der Bildschirm, auf den diese Hand zeigt, oder null
func schirm_von(tracker: String) -> Schirm:
	for h in _haende:
		if String(h.ziel.tracker) == tracker:
			return h.schirm if is_instance_valid(h.schirm) else null
	return null


## Kurzes Brummen in beiden Händen: die Controller gehören wieder dem Spieler
func zeichen_geben() -> void:
	for h in _haende:
		(h.ziel as XRController3D).trigger_haptic_pulse("haptic", 0, 0.6, 0.06, 0)


## Wertet einen Zeigestrahl aus: Berührung, Abzug und Rollen
func fuehren(h: Dictionary, von: Vector3, richtung: Vector3, abzug: float, stick: float, dt: float, quer := 0.0) -> void:
	var ziel: XRController3D = h.ziel
	var strahl: MeshInstance3D = h.strahl
	var punkt: MeshInstance3D = h.punkt
	punkt.visible = false
	# Berühren mit der Fingerkuppe
	var kuppe: Vector3 = h.modell.spitze() if h.has("modell") else von + richtung * 0.03
	for s in schirme:
		var f := s.finger(kuppe)
		if f and s.is_visible_in_tree():
			strahl.visible = false
			punkt.visible = true
			punkt.global_position = f.punkt
			if s.nimmt_tasten:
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
		if is_instance_valid(h.schirm):
			h.schirm.druecken(false)
	var bester := {}
	var schirm: Schirm = null
	for s in schirme:
		var t := s.treffer(von, richtung)
		if t and (bester.is_empty() or t.abstand < bester.abstand):
			bester = t
			schirm = s
	if not is_instance_valid(h.schirm):
		h.schirm = null
	if h.schirm and h.gedrueckt and h.schirm != schirm:
		h.schirm.druecken(false)
		h.gedrueckt = false
	if h.schirm and h.schirm != schirm:
		_verlassen(h)
	h.schirm = schirm
	h.abstand = bester.abstand if schirm else INF
	var lang := 0.6
	if schirm:
		lang = bester.abstand
		punkt.visible = true
		punkt.global_position = bester.punkt
		if Steuerung.jetzt.haelt_abzug(schirm):      # im Gamepad-Modus gehört der Abzug dem Spiel, nur über der Leiste nicht
			abzug = 0.0
		var druck := abzug > (0.35 if h.gedrueckt else 0.55)
		var pixel := _ruhig(h, schirm, bester.pixel, abzug, druck)
		var fuehrend := _fuehrung(h, schirm, richtung, druck, dt) or schirm.mehrere_zeiger
		if fuehrend and (druck or not _anderer_drueckt(h) or schirm.mehrere_zeiger):
			schirm.zeigen(pixel)
		if druck != h.gedrueckt:
			h.gedrueckt = druck
			aktiv = schirm if schirm.nimmt_tasten else aktiv
			schirm.druecken(druck, pixel)
			if druck:
				ziel.trigger_haptic_pulse("haptic", 0, 0.25, 0.015, 0)
		var seitlich := absf(quer) > absf(stick)      # nur die stärkere Richtung zählt, sonst rutscht die Seite schräg weg
		var kraft := quer if seitlich else stick
		h.roll = h.roll + dt * absf(kraft) * 14.0 if absf(kraft) > 0.25 else 0.0
		if h.roll > 1.0:
			h.roll = 0.0
			if seitlich:
				schirm.rollen_quer(signf(kraft))
			else:
				schirm.rollen(signf(kraft))
	else:
		h.gedrueckt = false
		h.halt = null
		h.spur.clear()
		ziel.set_meta("schirm", null)
	strahl.scale.y = lang
	strahl.position.z = -lang / 2


## Zeiger ohne Zittern. Beim Drücken des Abzugs kippt die Hand ein wenig: Der Klick zählt dort, wohin sie kurz vorher zeigte,
## und bleibt dort, bis die Hand deutlich weiterwandert. Erst dann wird daraus ein Ziehen.
func _ruhig(h: Dictionary, s: Schirm, roh: Vector2, abzug: float, druck: bool) -> Vector2:
	var jetzt := Time.get_ticks_msec()
	var spur: Array = h.spur
	if spur and spur[-1][2] != s:
		spur.clear()
		h.halt = null
	var glatt := roh
	if spur:
		var alt: Vector2 = spur[-1][1]
		var weg := (roh - alt).length() / maxf(s.spanne(), 0.001)
		glatt = alt.lerp(roh, clampf(0.25 + weg * 45.0, 0.25, 1.0))      # langsam: stark geglättet, schnell: direkt
	spur.append([jetzt, glatt, s])
	while spur.size() > 24 or (spur.size() > 2 and jetzt - int(spur[0][0]) > 300):
		spur.pop_front()
	if abzug > 0.12 and h.halt == null:
		h.halt = glatt
		for p: Array in spur:                  # Stand von vor rund 60 ms
			if jetzt - int(p[0]) >= 60:
				h.halt = p[1]
		h.halt_seit = jetzt
	elif abzug <= 0.08 and not druck:
		h.halt = null
	if h.halt != null:
		if (glatt - (h.halt as Vector2)).length() > s.spanne() * 0.022:
			if druck:
				h.halt = Vector2.INF           # ab jetzt wird gezogen
			else:
				h.halt = glatt
		if h.halt != Vector2.INF:
			return h.halt
	return glatt


func _anderer_drueckt(h: Dictionary) -> bool:
	return _haende.any(func(a: Dictionary) -> bool: return a != h and a.gedrueckt)


func _flach(dt: float) -> void:
	if not _schreibt():
		var v := Vector3.ZERO
		var b := kamera.global_basis
		var vor := Vector3(-b.z.x, 0, -b.z.z).normalized()
		var seit := Vector3(b.x.x, 0, b.x.z).normalized()
		v += vor * (float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
		v += seit * (float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)))
		if v.length() > 0.1:
			_hoehe = move_toward(_hoehe, 1.68, dt * 1.5)
			_unterwegs = true
			_flach_kamera()
			_gehen(v.normalized() * tempo * dt)


func _schreibt() -> bool:
	return is_instance_valid(aktiv) and aktiv.schreibt()


## Strahl der zuletzt benutzten Hand (oder Maus): [Ursprung, Richtung, gedrückt, Stick vor/zurück]
func strahl() -> Array:
	if vr:
		for h in _haende:
			var c: XRController3D = h.ziel
			if c.get_float("trigger") > 0.35:
				return [c.global_position, -c.global_basis.z, true, c.get_vector2("primary").y]
		return []
	return [kamera.project_ray_origin(_maus), kamera.project_ray_normal(_maus), Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), 0.0]


## Womit gerade gezeigt wird, auch ohne Druck: {"von", "richtung", "druck", "stick", "abbruch", "schirm", "abstand"}
func zeiger() -> Dictionary:
	if vr:
		var bester := {}
		for h in _haende:
			var c: XRController3D = h.ziel
			if c.get_has_tracking_data() and (bester.is_empty() or c.get_float("trigger") > 0.35 or String(c.tracker) == "right_hand" and not (bester.ziel as XRController3D).get_float("trigger") > 0.35):
				bester = h
		if bester.is_empty():
			return {}
		var z: XRController3D = bester.ziel
		return {"von": z.global_position, "richtung": -z.global_basis.z, "druck": z.get_float("trigger") > 0.55, "stick": z.get_vector2("primary").y, "abbruch": z.is_button_pressed("by_button"), "schirm": bester.schirm, "abstand": bester.abstand}
	return {"von": kamera.project_ray_origin(_maus), "richtung": kamera.project_ray_normal(_maus), "druck": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), "stick": float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)),
		"abbruch": Input.is_physical_key_pressed(KEY_ESCAPE), "schirm": null, "abstand": INF}


func hand(tracker: String) -> XRController3D:
	for h in _haende:
		if String(h.ziel.tracker) == tracker:
			return h.ziel
	return null


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey:
		if e.pressed and not e.echo and e.physical_keycode == KEY_F1:
			menue.emit()
			return
		if e.pressed and not e.echo and e.physical_keycode == KEY_F2:
			menue_tafel.umschalten(null)
			return
		var s := aktiv if is_instance_valid(aktiv) else (schirme[0] if schirme else null)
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
			if not e.pressed and is_instance_valid(aktiv):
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
