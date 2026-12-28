class_name Flipper
extends Node3D
## Flipperautomat „Aufzug 42“. Aus: dunkel und still. Der rote Knopf schaltet ein, der grüne startet.
##
## VR:         Abzug links und rechts, Kolben greifen und ziehen (oder rechter Stick zurück), Gehäuse anstoßen.
## Bildschirm: Pfeile links und rechts, Leertaste halten und loslassen, Pfeil hoch stößt, Eingabe startet.

const N := 33
const FRONT := 0.634
var raum := "chef"
var plan: Dictionary
var feld: FlipperFeld
var regeln: FlipperRegeln
var anzeige: FlipperAnzeige
var schirm: Schirm
var an := false
var schau := 0.0                   ## Lichtschau beim Einschalten
var _greifer: Greifer
var _fk: Node3D
var _stoff: ShaderMaterial
var _bilder: Array[MeshInstance3D] = []
var _hebel: Array[MeshInstance3D] = []
var _kugeln: Array[MeshInstance3D] = []
var _kappen: Array[MeshInstance3D] = []
var _ringe: Array[MeshInstance3D] = []
var _ziele: Array[MeshInstance3D] = []
var _kreuz: MeshInstance3D
var _kabine: MeshInstance3D
var _kolben: MeshInstance3D
var _start: MeshInstance3D
var _knopf: MeshInstance3D
var _rollen: AudioStreamPlayer3D
var _schiene: AudioStreamPlayer3D
var _stoss: PackedFloat32Array = [0, 0, 0]
var _hand: Hand
var _hand_z := 0.0
var _laden := 0.0
var _war: Array[bool] = [false, false]
var _lampen := PackedVector4Array()
var _farben: Array[Color] = []
var _namen: Array[String] = []
var _lampen_t := 0.0
var _schirm_t := 0.0
var _stoss_ab := 0.0
var _blitz := 0.0
var _zone := false
var _fern := 0.0


func _init(raum_: String, g: Greifer) -> void:
	raum = raum_
	_greifer = g
	name = "Flipper"
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/flipper.json"))
	feld = FlipperFeld.new(plan)
	regeln = FlipperRegeln.new(feld)
	regeln.ton.connect(_ton)
	feld.ereignis.connect(_treffer)


func _ready() -> void:
	for n in ["flipper_kasten", "flipper_aufbau", "flipper_glas"]:
		_bilder.append(Lager.bild(n, raum, self))
	_gemaelde()
	_fk = Node3D.new()
	_fk.transform = Transform3D(Basis(Vector3.RIGHT, plan.neigung), Vector3(-float(plan.breite) / 2, 0.80, 0.56))
	add_child(_fk)
	for i in 2:
		var x: float = plan.flipper.x if i == 0 else 2 * float(plan.mitte) - float(plan.flipper.x)
		_hebel.append(_teil("flipper_hebel", Vector2(x, plan.flipper.y)))
	for i in 3:
		_kappen.append(_teil("flipper_kappe", Vector2(plan.bumper[i][0], plan.bumper[i][1])))
		_ringe.append(_teil("flipper_ring", Vector2(plan.bumper[i][0], plan.bumper[i][1])))
		_ziele.append(_teil("flipper_ziel%d" % i, Vector2(plan.zug[i][0], plan.zug[i][1])))
	_kreuz = _teil("flipper_kreuz", Vector2(plan.drehkreuz[0], plan.drehkreuz[1]), 0.021)
	_kabine = _teil("flipper_kabine", Vector2(plan.aufzug[0], plan.aufzug[1]))
	for i in 5:
		var k := _teil("flipper_kugel", Vector2.ZERO)
		k.visible = false
		_kugeln.append(k)
	_kolben = Lager.bild("flipper_kolben", raum, self, Vector3(0.236, 0.835, FRONT))
	_start = Lager.bild("flipper_start", raum, self, Vector3(-0.215, 0.835, FRONT + 0.004))
	_knopf = Lager.bild("knopf", raum, self, Vector3(-0.215, 0.755, FRONT))
	_knopf.scale = Vector3.ONE * 0.72
	Taster.neu(self, Vector3(-0.215, 0.835, FRONT + 0.008), Vector3(0.042, 0.042, 0.024), func(_h: Hand, _p: Vector3) -> void: starten())
	Taster.neu(self, Vector3(-0.215, 0.755, FRONT + 0.004), Vector3(0.040, 0.040, 0.020), func(_h: Hand, _p: Vector3) -> void: schalten(not an))
	schirm = Schirm.new(Vector2i(768, 222), Vector2(0.545, 0.1575))
	schirm.ansicht.size_2d_override = Vector2i(FlipperAnzeige.MASS)
	schirm.ansicht.size_2d_override_stretch = true
	anzeige = FlipperAnzeige.new(regeln)
	schirm.ansicht.add_child(anzeige)
	schirm.rate = func() -> float: return 0.2
	schirm.position = Vector3(0, 1.170, -0.5215)
	add_child(schirm)
	schirm.set_process(false)
	_rollen = Klang.schleife("fl_rollen", self, 0.5)
	_schiene = Klang.schleife("fl_schiene", self, 0.35)
	_rollen.position = Vector3(0, 0.88, 0)
	_schiene.position = Vector3(0, 0.95, -0.1)
	for l: Array in plan.lampen:
		_namen.append(l[5])
		_farben.append(Color(l[4]).srgb_to_linear())
	_greifer.griffe.append(self)
	_dunkel()
	_zeichnen(0.0)


func _notification(was: int) -> void:
	if was == NOTIFICATION_DISABLED:            # Raum schläft: Hände und Sticks nicht behalten
		_frei()


func _exit_tree() -> void:
	if is_queued_for_deletion():
		_greifer.griffe.erase(self)


func _teil(n: String, p: Vector2, h := 0.0) -> MeshInstance3D:
	var k := Lager.bild(n, raum, _fk, Vector3(p.x, h, -p.y))
	_bilder.append(k)
	return k


## Bemalte Flächen: Feld, Kopf, Seiten, Front
func _gemaelde() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := 2048.0
	var flaeche := func(ecken: Array, uv: Rect2, farbe: Color, spiegeln := false) -> void:
		var e: Array[Vector3] = []
		e.assign(ecken)
		var n := (e[1] - e[0]).cross(e[2] - e[0]).normalized()
		var u := [Vector2(uv.position.x, uv.end.y), uv.end, Vector2(uv.end.x, uv.position.y), uv.position]
		if spiegeln:
			u = [u[1], u[0], u[3], u[2]]
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_color(farbe)
			st.set_uv((u[i] as Vector2) / g)
			st.add_vertex(e[i])
	var b := float(plan.breite)
	var l := float(plan.laenge)
	var c := cos(float(plan.neigung))
	var s := sin(float(plan.neigung))
	var f := func(x: float, y: float) -> Vector3: return Vector3(x - b / 2, 0.80 + y * s, 0.56 - y * c)
	var fb := roundf(b * g / l)
	flaeche.call([f.call(0, 0), f.call(b, 0), f.call(b, l), f.call(0, l)], Rect2(0, 0, fb, g), Color(0.80, 1, 0))
	flaeche.call([Vector3(0, 0.80 - 0.045 * s, 0.605) + Vector3(-b / 2, 0, 0), Vector3(b / 2, 0.80 - 0.045 * s, 0.605), f.call(b, 0), f.call(0, 0)], Rect2(2, g - 10, 400, 8), Color(0.1, 0, 0))
	flaeche.call([Vector3(-0.315, 1.056, -0.5235), Vector3(0.315, 1.056, -0.5235), Vector3(0.315, 1.744, -0.5235), Vector3(-0.315, 1.744, -0.5235)], Rect2(1012, 0, 1036, 1134), Color(1.15, 0, 0))
	for x: float in [-1.0, 1.0]:
		var e := [Vector3(x * 0.2958, 0.475, 0.61), Vector3(x * 0.2958, 0.535, -0.61), Vector3(x * 0.2958, 1.030, -0.61), Vector3(x * 0.2958, 0.892, 0.61)]
		if x < 0:
			e = [e[1], e[0], e[3], e[2]]
		flaeche.call(e, Rect2(1012, 1142, 1036, 420), Color(0.10, 0, 0))
	flaeche.call([Vector3(-0.272, 0.475, 0.6345), Vector3(0.272, 0.475, 0.6345), Vector3(0.272, 0.880, 0.6345), Vector3(-0.272, 0.880, 0.6345)], Rect2(1012, 1570, 1036, 470), Color(0.10, 0, 0))
	var k := MeshInstance3D.new()
	k.mesh = st.commit()
	Lager.beleuchten(k, raum)
	_stoff = ShaderMaterial.new()
	_stoff.shader = load("res://shader/flipper.gdshader")
	_stoff.set_shader_parameter("bild", load("res://assets/flipper_bild.png"))
	_stoff.set_shader_parameter("karte", load("res://assets/flipper_lampen.png"))
	_stoff.set_shader_parameter("nummern", load("res://assets/flipper_lampen.png"))
	_stoff.set_shader_parameter("feld_u", fb / g)
	k.set_surface_override_material(0, _stoff)
	add_child(k)


# ------------------------------------------------------------------ An, aus, los
func schalten(an_: bool) -> void:
	if an == an_:
		return
	an = an_
	Klang.spiele("schalter_an" if an else "schalter_aus", global_transform * Vector3(-0.215, 0.755, FRONT), 0.8)
	if an:
		schau = 1.8
		regeln.einschalten()
		_ton("fl_an", 1.0)
	else:
		regeln.ausschalten()
		_frei()
		_dunkel()


func starten() -> void:
	if not an:
		schalten(true)
		schau = 1.8
		get_tree().create_timer(1.8).timeout.connect(func() -> void:
			if an:
				regeln.start())
		return
	_ton("taste", 0.6)
	regeln.start()


func _dunkel() -> void:
	schau = 0
	_stoff.set_shader_parameter("an", 0.0)
	for k in _bilder:
		k.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.0))
		k.set_instance_shader_parameter("zusatz", Vector3.ZERO)
	_start.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.05))
	_knopf.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.12))
	anzeige.an = false
	anzeige.pruefen()
	schirm.zeichnen()
	Klang.dauer(_rollen, false)
	Klang.dauer(_schiene, false)


func _ton(n: String, kraft: float) -> void:
	if an:
		Klang.spiele(n, global_transform * Vector3(0, 0.95, 0.1), kraft * float(Einst.hole("flipper_ton")), randf_range(0.98, 1.02) if n in ["fl_bumper", "fl_schleuder", "fl_wand", "fl_gummi"] else 1.0)


func _treffer(art: String, id: String, k: FlipperFeld.Kugel, kraft: float) -> void:
	if art == "bumper":
		_stoss[int(id.right(1))] = 1.0
		_blitz = 0.35
	if art in ["schleuder", "bumper"] or art == "flipper" and kraft > 1.0:
		var x := k.p.x
		for h in _greifer.haende:
			if h.belegt and h.links == (x < float(plan.mitte)):
				h.puls(0.35, 0.012)


# ------------------------------------------------------------------ Kolben als Griff
func griffweite(p: Vector3) -> float:
	if not is_visible_in_tree():
		return INF
	return (global_transform * Vector3(0.236, 0.835, FRONT + 0.075)).distance_to(p) - 0.02


func griffstrahl(von: Vector3, richtung: Vector3) -> float:
	var m := global_transform * Vector3(0.236, 0.835, FRONT + 0.07)
	var t := (m - von).dot(richtung)
	return t if t > 0 and t < 2.5 and (von + richtung * t).distance_to(m) < 0.035 else -1.0


func packen(h: Hand) -> void:
	_hand = h
	_hand_z = (global_transform.affine_inverse() * h.lage.origin).z


func fuehren(h: Hand, _dt: float) -> void:
	if h.maus:
		feld.kolben = clampf(feld.kolben + _dt * 0.9, 0, 1)
		return
	var alt := feld.kolben
	feld.kolben = clampf(((global_transform.affine_inverse() * h.lage.origin).z - _hand_z) / 0.075, 0, 1)
	if int(alt * 12) != int(feld.kolben * 12):
		h.puls(0.10 + 0.25 * feld.kolben, 0.01)


func lassen(h: Hand) -> void:
	_hand = null
	h.puls(0.6, 0.03)
	_schiessen()


func _schiessen() -> void:
	var z := feld.kolben
	feld.kolben = 0
	if z > 0.05:
		_ton("fl_abschuss", 0.4 + 0.6 * z)
		feld.abschuss(z)


# ------------------------------------------------------------------ Jedes Bild
func _frei() -> void:
	if _zone:
		_zone = false
		for h in _greifer.haende:
			h.belegt = false
		_greifer.spieler.stick_belegt = [false, false]


func _eingaben(dt: float) -> void:
	var kopf := global_transform.affine_inverse() * _greifer.spieler.kamera.global_position
	var flach := not _greifer.spieler.vr and _greifer.haende.size() == 1
	var drin := an and kopf.z > 0.35 and kopf.z < (2.4 if flach else 1.35) and absf(kopf.x) < 0.75
	if not drin:
		_frei()
		_fern += dt
		feld.hebel = [false, false]
		return
	_fern = 0
	_zone = true
	var h0 := false
	var h1 := false
	var wartet := feld.wartet() != null
	for h in _greifer.haende:
		if h.maus or h.haelt:
			continue
		h.belegt = regeln.zustand == FlipperRegeln.SPIEL
		if h.druck and h.griff != self:
			if h.links:
				h0 = true
			else:
				h1 = true
		if not h.links:
			_greifer.spieler.stick_belegt[1] = wartet and _hand == null
			if wartet and _hand == null:
				if h.stick.y < -0.15:
					feld.kolben = maxf(feld.kolben, clampf(-h.stick.y, 0, 1))
					_laden = feld.kolben
				elif _laden > 0:
					_schiessen()
					_laden = 0
		# Stoß gegen das Gehäuse
		var l := global_transform.affine_inverse() * h.lage.origin
		var v := global_basis.inverse() * h.tempo
		if _stoss_ab <= 0 and l.y > 0.45 and l.y < 1.05 and l.z > -0.6 and l.z < 0.75:
			if absf(absf(l.x) - 0.31) < 0.06 and v.x * signf(l.x) < -0.55 and l.z < 0.62:
				_stossen(Vector2(-signf(l.x) * 0.16 * minf(absf(v.x), 2.5), 0.05), h)
			elif l.z > 0.60 and absf(l.x) < 0.32 and v.z < -0.6 and not h.druck:
				_stossen(Vector2(0, 0.17 * minf(absf(v.z), 2.5)), h)
	if flach and not _greifer.spieler._schreibt():
		h0 = h0 or Input.is_physical_key_pressed(KEY_LEFT)
		h1 = h1 or Input.is_physical_key_pressed(KEY_RIGHT)
		if Input.is_physical_key_pressed(KEY_SPACE):
			feld.kolben = clampf(feld.kolben + dt * 0.95, 0, 1)
			_laden = 1.0
		elif _laden > 0 and _hand == null:
			_laden = 0
			_schiessen()
	if regeln.tilt:
		h0 = false
		h1 = false
	feld.hebel = [h0, h1]


func _stossen(d: Vector2, h: Hand = null) -> void:
	_stoss_ab = 0.35
	regeln.stossen(d)
	Klang.spiele("dumpf", global_transform * Vector3(0, 0.8, 0.4), 0.4)
	if h:
		h.puls(0.5, 0.04)


func _unhandled_input(e: InputEvent) -> void:
	if not _zone or _greifer.spieler.vr or not e is InputEventKey or _greifer.spieler._schreibt():
		return
	if e.physical_keycode in [KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_UP, KEY_ENTER, KEY_DOWN]:
		get_viewport().set_input_as_handled()
		if e.pressed and not e.echo:
			if e.physical_keycode == KEY_ENTER:
				starten()
			elif e.physical_keycode == KEY_UP and _stoss_ab <= 0:
				_stossen(Vector2(randf_range(-0.12, 0.12), 0.25))


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_stoss_ab -= dt
	_eingaben(dt)
	if not an:
		if _hand or feld.kolben > 0:
			_zeichnen(dt)
		return
	schau -= dt
	for i in 2:
		if feld.hebel[i] != _war[i]:
			_war[i] = feld.hebel[i]
			_ton("fl_hebel" if _war[i] else "fl_hebel_ab", 0.8 if _war[i] else 0.4)
			if _war[i] and regeln.zustand == FlipperRegeln.SPIEL:
				regeln.gassen_schieben(i == 1)
	feld.an = not regeln.tilt
	if schau <= 0 and _fern < 2.0:            # geht der Spieler weg, wartet das Spiel
		regeln.lauf(dt)
		feld.lauf(dt)
	_zeichnen(dt)
	_licht(dt)


func _zeichnen(dt: float) -> void:
	_hebel[0].rotation.y = deg_to_rad(feld.winkel[0])
	_hebel[1].rotation.y = PI - deg_to_rad(feld.winkel[1])
	var schnell := 0.0
	var gleis := 0.0
	for i in _kugeln.size():
		var k := _kugeln[i]
		k.visible = i < feld.kugeln.size()
		if not k.visible:
			continue
		var q := feld.kugeln[i]
		var neu := Vector3(q.p.x, q.h + feld.r, -q.p.y)
		var weg := neu - k.position
		if weg.length() < 0.3 and weg.length() > 0.00005:
			k.basis = (Basis(Vector3.UP.cross(weg).normalized() if Vector3.UP.cross(weg).length() > 1e-7 else Vector3.RIGHT, weg.length() / feld.r) * k.basis).orthonormalized()
		k.position = neu
		if q.bahn >= 0:
			gleis = maxf(gleis, absf(q.sv))
		elif not q.gefangen:
			schnell = maxf(schnell, q.v.length())
	if an:
		Klang.dauer(_rollen, schnell > 0.12, clampf(schnell * 0.28, 0, 0.8) * float(Einst.hole("flipper_ton")), 0.7 + schnell * 0.22)
		Klang.dauer(_schiene, gleis > 0.05, clampf(gleis * 0.6, 0.1, 0.8) * float(Einst.hole("flipper_ton")), 0.85 + gleis * 0.25)
	for i in 3:
		_stoss[i] = maxf(_stoss[i] - dt * 7.0, 0)
		_ringe[i].position.y = -0.007 * _stoss[i]
		var soll := 0.0 if feld.fallziel_steht(i) else -0.0275
		_ziele[i].position.y = move_toward(_ziele[i].position.y, soll, dt * 0.35)
	_kreuz.rotation.x = feld.drehkreuz
	_kabine.position.y = 0.002 + smoothstep(0.0, 1.0, feld.kabine()) * 0.092
	_kolben.position.z = move_toward(_kolben.position.z, FRONT + 0.062 * feld.kolben, dt * (0.6 if feld.kolben > 0 else 3.0))


func _licht(dt: float) -> void:
	_lampen_t -= dt
	_blitz = maxf(_blitz - dt * 2.0, 0)
	if _lampen_t > 0:
		return
	_lampen_t = 0.05
	var t := regeln.zeit
	var hell := 1.0
	if schau > 0:                              # Etage für Etage geht das Licht an
		hell = clampf(1.0 - schau / 1.6, 0, 1)
		hell *= 1.0 if fmod(schau * 9.0, 1.0) > 0.25 * schau else 0.35
	_lampen.resize(40)
	for i in _namen.size():
		var w := regeln.lampe(_namen[i], t)
		if schau > 0:
			w = 1.0 if float(plan.lampen[i][1]) < (1.8 - schau) * 0.75 else 0.0
		if _namen[i].begins_with("bumper"):
			w = maxf(w, _stoss[int(_namen[i].right(1))])
		var f := _farben[i]
		_lampen[i] = Vector4(f.r, f.g, f.b, w)
	_stoff.set_shader_parameter("lampen", _lampen)
	_stoff.set_shader_parameter("an", hell)
	_stoff.set_shader_parameter("schuss", Vector3(1.0, 0.7, 0.4) * _blitz)
	var gi := Vector3(0.62, 0.50, 0.38) * hell * (0.35 if regeln.tilt else 1.0) + Vector3(0.4, 0.3, 0.2) * _blitz
	for k in _bilder:
		k.set_instance_shader_parameter("zusatz", gi if k != _bilder[0] and k != _bilder[2] else Vector3.ZERO)
		k.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.55 * hell))
	var fb := [Color(1.0, 0.10, 0.05), Color(1.0, 0.65, 0.12), Color(0.10, 0.85, 1.0)]
	for i in 3:
		var w: float = 0.10 + 0.75 * _stoss[i] + 0.16 * _lampen[_namen.find("bumper%d" % i)].w
		_kappen[i].set_instance_shader_parameter("toenung", Vector4(fb[i].r, fb[i].g, fb[i].b, w * hell))
		_kappen[i].set_instance_shader_parameter("zusatz", Vector3(fb[i].r, fb[i].g, fb[i].b) * w * 1.2 * hell)
	_start.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, (0.25 + 0.75 * float(fmod(t, 1.0) < 0.5)) * hell if regeln.zustand != FlipperRegeln.SPIEL else 0.15))
	_knopf.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.8))
	_schirm_t -= 0.05
	if _schirm_t <= 0:
		_schirm_t = 0.09
		anzeige.an = true
		if anzeige.pruefen():
			schirm.zeichnen()
