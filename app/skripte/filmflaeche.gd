class_name FilmFlaeche
extends Control
## Der laufende Film mit Bedienleiste. Gibt es zweimal: auf der Leinwand im Saal und in der App Kino.
## Die Leiste kommt, sobald man auf das Bild zeigt, und verschwindet beim Zuschauen. Der Knopf zum Verlassen gehört immer dazu.

signal hinaus

var saal := false
var _bild: TextureRect
var _stoff: ShaderMaterial
var _oben: Control
var _unten: Control
var _knopf: Button
var _regler: HSlider
var _zeit: Label
var _titel: Label
var _mitte: Label
var _zieht := false
var _da := 0
var _alt := ""


func _init(saal_ := false) -> void:
	saal = saal_


func schirm() -> Schirm:
	return get_viewport().get_parent() as Schirm if is_inside_tree() else null


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var h := ColorRect.new()
	h.color = Color.BLACK
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(h)
	_stoff = ShaderMaterial.new()
	_stoff.shader = load("res://shader/film.gdshader")
	_bild = TextureRect.new()
	_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bild.stretch_mode = TextureRect.STRETCH_SCALE
	_bild.mouse_filter = MOUSE_FILTER_IGNORE
	_bild.texture = Kino.film.textur
	_bild.material = _stoff
	add_child(_bild)
	_mitte = UI.text("", 34, 560, Color(1, 1, 1, 0.85))
	_mitte.set_anchors_preset(PRESET_FULL_RECT)
	_mitte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mitte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mitte.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_mitte)
	_leisten()
	resized.connect(_passen)
	Kino.film.neues_bild.connect(_neues_bild)
	Kino.film.geaendert.connect(_zustand)
	Kino.geaendert.connect(_zustand)
	Kino.flaechen.append(self)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			_zustand())
	gui_input.connect(_eingabe)
	_zustand()
	_passen()


func _exit_tree() -> void:
	Kino.flaechen.erase(self)


func _leisten() -> void:
	_oben = PanelContainer.new()
	_oben.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.62), 40, 18))
	_oben.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_oben.offset_left = 40
	_oben.offset_right = -40
	_oben.offset_top = 34 if saal else 80          # im Chef-OS unter die Statusleiste
	add_child(_oben)
	var o := UI.zeile(20)
	_oben.add_child(o)
	o.add_child(UI.symbol("zurueck", hinaus.emit, 72))
	_titel = UI.text("", 34, 660)
	_titel.clip_text = true
	_titel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	o.add_child(UI.dehnen(_titel))
	o.add_child(UI.knopf("Beenden", hinaus.emit, true, 28))
	_unten = PanelContainer.new()
	_unten.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.62), 40, 20))
	_unten.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_unten.offset_left = 40
	_unten.offset_right = -40
	_unten.offset_top = -150
	_unten.offset_bottom = -58
	_unten.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(_unten)
	var u := UI.zeile(20)
	_unten.add_child(u)
	u.add_child(UI.symbol("anfang", func() -> void: Kino.film.springen(0.0), 66))
	_knopf = UI.symbol("play", _umschalten, 84, UI.AKZENT)
	u.add_child(_knopf)
	_zeit = UI.text("0:00 / 0:00", 28, 560)
	_zeit.custom_minimum_size.x = 210
	u.add_child(_zeit)
	_regler = UI.regler(0, 1, 0, func(w: float) -> void:
		if _zieht:
			_zeit.text = "%s / %s" % [UI.zeit(w), UI.zeit(Kino.film.dauer)], 0.01)
	_regler.drag_started.connect(func() -> void: _zieht = true)
	_regler.drag_ended.connect(func(_a: bool) -> void:
		_zieht = false
		Kino.film.springen(_regler.value))
	_regler.size_flags_vertical = SIZE_SHRINK_CENTER
	u.add_child(_regler)
	u.add_child(UI.symbol("schleife", func() -> void:
		Kino.film.schleife = not Kino.film.schleife
		_zustand(), 62))
	_unten.set_meta("schleife", u.get_child(-1))
	var laut := UI.symbol("lautsprecher", func() -> void: Kino.lautstaerke(0.0 if Kino.film.lautstaerke > 0.0 else 0.8), 62)
	u.add_child(laut)
	var l := UI.regler(0, 1, Kino.film.lautstaerke, func(w: float) -> void: Kino.lautstaerke(w))
	l.size_flags_horizontal = SIZE_FILL
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	l.custom_minimum_size.x = 190
	u.add_child(l)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "kino_ton":
			l.set_value_no_signal(Kino.film.lautstaerke)
			laut.modulate = Color(1, 1, 1, 0.45 if Kino.film.lautstaerke <= 0.0 else 1.0))


func _umschalten() -> void:
	Kino.film.umschalten()


func _eingabe(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_umschalten()                      # ein Klick ins Bild hält an oder spielt weiter


func _input(e: InputEvent) -> void:
	if e is InputEventMouse and is_visible_in_tree():
		_da = Time.get_ticks_msec()
		_leisten_zeigen(true)


func _leisten_zeigen(an: bool) -> void:
	if _oben.visible != an:
		_oben.visible = an
		_unten.visible = an
		_zeichnen()


func _zeichnen() -> void:
	var s := schirm()
	if s:
		s.zeichnen()


func _passen() -> void:
	var m := Vector2(Kino.film.mass) if Kino.film.mass.x > 0 else Vector2(16, 9)
	var k := minf(size.x / m.x, size.y / m.y)
	_bild.size = (m * k).round()
	_bild.position = ((size - _bild.size) / 2).round()


func _neues_bild() -> void:
	if not is_visible_in_tree():
		return
	if Kino.film.gezeigt < 3:
		_stoff.set_shader_parameter("film", Kino.film.textur)
		_stoff.set_shader_parameter("farbraum", Kino.film.farbraum)
		_passen()
	var s := schirm()
	if s and s._im_blick():
		s.zeichnen()


func _zustand() -> void:
	var f := Kino.film
	_bild.visible = f.offen()
	_stoff.set_shader_parameter("film", f.textur)
	_stoff.set_shader_parameter("farbraum", f.farbraum)
	_knopf.icon = load("res://icons/z_%s.svg" % ("pause" if f.laeuft() else "play"))
	_titel.text = String(Kino.gewaehlt.get("titel", "")) + ("  ·  " + Kino.standname(Kino.gewaehlt) if Kino.gewaehlt else "")
	_mitte.text = {"laedt": "Der Film wird eingelegt …", "fehler": f.meldung}.get(f.zustand, "")
	(_unten.get_meta("schleife") as Button).modulate = UI.AKZENT if f.schleife else Color.WHITE
	_regler.max_value = maxf(f.dauer, 0.1)
	_passen()
	if not f.laeuft():
		_leisten_zeigen(true)
	_da = Time.get_ticks_msec()
	_zeichnen()


func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	var f := Kino.film
	if f.laeuft() and _oben.visible and not _zieht and Time.get_ticks_msec() - _da > 2600:
		_leisten_zeigen(false)
	if _unten.visible and not _zieht:
		var t := "%s / %s" % [UI.zeit(f.stelle()), UI.zeit(f.dauer)]
		if t != _alt:
			_alt = t
			_zeit.text = t
			_zeichnen()
		_regler.set_value_no_signal(f.stelle())
