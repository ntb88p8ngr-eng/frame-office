extends AppBasis
## Neon-Schlange: folgt dem Zeiger oder den Pfeiltasten.

var _feld := Vector2(1680, 880)
var _ort := Vector2(120, 110)

var _weg := PackedVector2Array()
var _laenge := 220.0
var _winkel := 0.0
var _ziel := Vector2.ZERO
var _maus := false
var _futter := Vector2.ZERO
var _punkte := 0
var _rekord := 0
var _laeuft := false
var _funken := []
var _tafel: CenterContainer
var _titel: Label
var _hinweis: Label
var _stand: Label


func bauen() -> void:
	focus_mode = FOCUS_ALL
	set_meta("tasten", true)
	if os and os.hochkant:
		_feld = Vector2(960, 1660)
		_ort = Vector2(60, 130)
	_rekord = Einst.hole("rekord_schlange")
	_stand = UI.text("", 32, 650)
	_stand.position = Vector2(130, 62)
	add_child(_stand)
	_tafel = CenterContainer.new()
	_tafel.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_tafel)
	var k := UI.karte(48, Color(0.05, 0.08, 0.08, 0.92), 44)
	_tafel.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	_titel = UI.text("Neon-Schlange", 60, 740)
	_hinweis = UI.text("Steuere mit dem Zeiger oder den Pfeiltasten.", 29, 440, UI.LEISE)
	for l: Label in [_titel, _hinweis]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var b := UI.knopf("Spielen", _start, true, 34)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(b)


func gezeigt(_z: Variant = null) -> void:
	grab_focus()


func verborgen() -> void:
	if _laeuft:
		_ende("Pause beendet das Spiel")


func _start() -> void:
	_weg = PackedVector2Array()
	for i in 40:
		_weg.append(_ort + _feld / 2 - Vector2(i * 6, 0))
	_laenge = 220
	_winkel = 0
	_punkte = 0
	_ziel = _ort + _feld / 2 + Vector2(300, 0)
	_maus = false
	_neues_futter()
	_laeuft = true
	_tafel.visible = false
	grab_focus()


func _neues_futter() -> void:
	_futter = _ort + Vector2(randf_range(60, _feld.x - 60), randf_range(60, _feld.y - 60))


func _ende(t: String) -> void:
	_laeuft = false
	if _punkte > _rekord:
		_rekord = _punkte
		Einst.setze("rekord_schlange", _rekord)
		_titel.text = "Neuer Rekord: %d" % _punkte
	else:
		_titel.text = "%d Punkte" % _punkte
	_hinweis.text = t
	_tafel.visible = true


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_ziel = e.position
		_maus = true
	elif e is InputEventKey and e.pressed:
		if not _laeuft and e.keycode in [KEY_ENTER, KEY_SPACE]:
			_start()
			accept_event()
		elif e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			_maus = false
			accept_event()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	for f: Dictionary in _funken:
		f.t -= dt
		f.p += f.v * dt
	_funken = _funken.filter(func(f: Dictionary) -> bool: return f.t > 0)
	_stand.text = "Punkte %d     Rekord %d" % [_punkte, _rekord]
	queue_redraw()
	rate = 60.0 if _laeuft or _funken else 5.0
	if not _laeuft:
		return
	dt = minf(dt, 0.05)
	var kopf := _weg[0]
	if _maus:
		if kopf.distance_to(_ziel) > 24:
			_winkel = rotate_toward(_winkel, (_ziel - kopf).angle(), 5.2 * dt)
	else:
		_winkel += (float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))) * 4.4 * dt
	kopf += Vector2.from_angle(_winkel) * (330 + _punkte * 7) * dt
	_weg.insert(0, kopf)
	var s := 0.0
	for i in range(1, _weg.size()):
		s += _weg[i].distance_to(_weg[i - 1])
		if s > _laenge:
			_weg.resize(i + 1)
			break
		if s > 70 and _weg[i].distance_to(kopf) < 15:
			_ende("Du hast dich selbst erwischt.")
			return
	if not Rect2(_ort, _feld).grow(-8).has_point(kopf):
		_ende("Gegen die Wand.")
		return
	if kopf.distance_to(_futter) < 34:
		_punkte += 1
		_laenge += 46
		for i in 18:
			_funken.append({"p": _futter, "v": Vector2.from_angle(randf() * TAU) * randf_range(80, 420), "t": randf_range(0.2, 0.6)})
		_neues_futter()


func _draw() -> void:
	draw_style_box(UI.box(Color(0.02, 0.05, 0.055), 36, 0, Color(0.15, 0.8, 0.6, 0.55)), Rect2(_ort, _feld))
	for f: Dictionary in _funken:
		draw_circle(f.p, 5 * f.t / 0.6 + 1, Color(1, 0.55, 0.25, f.t * 1.6))
	if _weg.size() < 2:
		return
	var puls := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.008)
	draw_circle(_futter, 34 * puls, Color(1, 0.4, 0.2, 0.16), true, -1, true)
	draw_circle(_futter, 16 * puls, Color(1, 0.48, 0.22), true, -1, true)
	draw_polyline(_weg, Color(0.1, 0.95, 0.6, 0.16), 46, true)
	draw_polyline(_weg, Color(0.12, 0.85, 0.55), 24, true)
	draw_polyline(_weg, Color(0.65, 1.0, 0.85, 0.8), 7, true)
	draw_circle(_weg[-1], 12, Color(0.12, 0.85, 0.55), true, -1, true)
	draw_circle(_weg[0], 17, Color(0.2, 0.95, 0.65), true, -1, true)
	for s in [-1, 1]:
		draw_circle(_weg[0] + Vector2.from_angle(_winkel + s * 0.7) * 9, 4, Color(0.02, 0.05, 0.05), true, -1, true)
