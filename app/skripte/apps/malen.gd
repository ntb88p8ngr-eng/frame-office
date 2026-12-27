extends AppBasis
## Zeichenfläche. Bilder landen in ~/FrameOffice/Zeichnungen und in der Fotos-App.

const FARBEN := [Color(0.10, 0.11, 0.14), Color.WHITE, Color(0.95, 0.27, 0.22), Color(1.0, 0.58, 0.18), Color(1.0, 0.83, 0.28),
	Color(0.25, 0.78, 0.46), Color(0.20, 0.62, 0.98), Color(0.55, 0.36, 0.95), Color(0.95, 0.45, 0.70), Color(0.50, 0.34, 0.22)]

var _farbe: Color = FARBEN[0]
var _dicke := 10.0
var _striche := []
var _flaeche: Control
var _strich: Dictionary


func bauen() -> void:
	var h := UI.zeile(0)
	h.set_anchors_preset(PRESET_FULL_RECT)
	add_child(h)
	var l := PanelContainer.new()
	var s := UI.box(Color(1, 1, 1, 0.045), 0, 28)
	s.content_margin_top = 80
	l.add_theme_stylebox_override("panel", s)
	h.add_child(l)
	var v := UI.spalte(18)
	l.add_child(v)
	v.add_child(UI.text("Malen", 40, 720))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	var knoepfe := []
	for f: Color in FARBEN:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(78, 78)
		b.pressed.connect(func() -> void:
			_farbe = f
			for k: Button in knoepfe:
				k.queue_redraw())
		for z in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(z, StyleBoxEmpty.new())
		b.draw.connect(func() -> void:
			b.draw_circle(Vector2(39, 39), 31, f, true, -1, true)
			b.draw_arc(Vector2(39, 39), 36, 0, TAU, 48, Color.WHITE if _farbe == f else Color(1, 1, 1, 0.14), 4 if _farbe == f else 2, true))
		knoepfe.append(b)
		g.add_child(b)
	v.add_child(UI.text("Dicke", 24, 520, UI.LEISE))
	var r := UI.regler(3, 60, _dicke, func(w: float) -> void: _dicke = w, 1)
	r.custom_minimum_size.x = 172
	v.add_child(r)
	v.add_child(UI.knopf("Zurück", func() -> void:
		_striche.pop_back()
		_flaeche.queue_redraw(), false, 26))
	v.add_child(UI.knopf("Leeren", func() -> void:
		_striche.clear()
		_flaeche.queue_redraw(), false, 26))
	v.add_child(UI.knopf("Sichern", _sichern, true, 26))
	var blatt := MarginContainer.new()
	blatt.size_flags_horizontal = SIZE_EXPAND_FILL
	for q: Array in [["left", 24], ["right", 40], ["top", 72], ["bottom", 60]]:
		blatt.add_theme_constant_override("margin_" + q[0], q[1])
	h.add_child(blatt)
	_flaeche = Control.new()
	_flaeche.size_flags_horizontal = SIZE_EXPAND_FILL
	_flaeche.clip_contents = true
	_flaeche.mouse_default_cursor_shape = CURSOR_CROSS
	_flaeche.draw.connect(_malen)
	_flaeche.gui_input.connect(_eingabe)
	blatt.add_child(_flaeche)


func _eingabe(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_strich = {"f": _farbe, "d": _dicke, "p": PackedVector2Array([e.position])}
			_striche.append(_strich)
		else:
			_strich = {}
		_flaeche.queue_redraw()
	elif e is InputEventMouseMotion and _strich:
		var p: PackedVector2Array = _strich.p
		if p[-1].distance_to(e.position) > 3:
			p.append(e.position)
			_strich.p = p
			_flaeche.queue_redraw()


func _malen() -> void:
	_flaeche.draw_rect(Rect2(Vector2.ZERO, _flaeche.size), Color(0.965, 0.955, 0.93))
	for s: Dictionary in _striche:
		var p: PackedVector2Array = s.p
		_flaeche.draw_circle(p[0], s.d / 2, s.f, true, -1, true)
		if p.size() > 1:
			_flaeche.draw_polyline(p, s.f, s.d, true)
			for q in p:
				_flaeche.draw_circle(q, s.d / 2, s.f)


func _sichern() -> void:
	if _striche.is_empty():
		os.hinweis("Malen", "Das Blatt ist noch leer.")
		return
	await RenderingServer.frame_post_draw
	var b := get_viewport().get_texture().get_image()
	var r := Rect2i(_flaeche.get_global_rect())
	b = b.get_region(r.intersection(Rect2i(Vector2i.ZERO, b.get_size())))
	var n: int = int(Einst.hole("zeichnung")) + 1
	Einst.setze("zeichnung", n)
	var p := Einst.ordner("Zeichnungen").path_join("Zeichnung %03d.png" % n)
	if b.save_png(p) == OK:
		os.hinweis("Gesichert", "„%s“ liegt jetzt in Fotos." % p.get_file(), "Ansehen", func() -> void: os.oeffnen("fotos", p))
	else:
		os.hinweis("Malen", "Das Bild ließ sich nicht sichern.")
