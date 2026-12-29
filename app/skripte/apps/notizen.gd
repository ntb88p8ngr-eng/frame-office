extends AppBasis
## Notizen als Textdateien in ~/FrameOffice/Notizen.

var _ordner: String
var _liste: VBoxContainer
var _titel: LineEdit
var _feld: TextEdit
var _datei := ""
var _uhr := 0.0
var _rechts: Control
var _leer: Control


func bauen() -> void:
	_ordner = Einst.ordner("Notizen")
	var h := UI.zeile(0)
	h.set_anchors_preset(PRESET_FULL_RECT)
	add_child(h)
	var links := PanelContainer.new()
	var s := UI.box(Color(1, 1, 1, 0.045), 0, 40)
	s.content_margin_top = 84
	links.add_theme_stylebox_override("panel", s)
	links.custom_minimum_size.x = 400 if os.hochkant else 560
	h.add_child(links)
	var v := UI.spalte(22)
	links.add_child(v)
	var k := UI.zeile()
	k.add_child(UI.dehnen(UI.text("Notizen", 52, 720)))
	k.add_child(UI.symbol("plus", _neu, 72, UI.AKZENT))
	v.add_child(k)
	_liste = UI.spalte(10)
	v.add_child(UI.rolle(_liste))
	_rechts = MarginContainer.new()
	_rechts.size_flags_horizontal = SIZE_EXPAND_FILL
	for q: Array in [["left", 48], ["right", 64], ["top", 80], ["bottom", 64]]:
		_rechts.add_theme_constant_override("margin_" + q[0], q[1])
	h.add_child(_rechts)
	var r := UI.spalte(18)
	_rechts.add_child(r)
	var rk := UI.zeile()
	_titel = LineEdit.new()
	_titel.placeholder_text = "Titel"
	_titel.add_theme_font_override("font", UI.schrift(700))
	_titel.add_theme_font_size_override("font_size", 42)
	_titel.size_flags_horizontal = SIZE_EXPAND_FILL
	_titel.text_changed.connect(func(_t: String) -> void: _uhr = 0.8)
	_titel.text_submitted.connect(func(_t: String) -> void: _feld.grab_focus())
	rk.add_child(_titel)
	rk.add_child(UI.symbol("loeschen", _loeschen, 76))
	r.add_child(rk)
	_feld = TextEdit.new()
	_feld.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_feld.size_flags_vertical = SIZE_EXPAND_FILL
	_feld.placeholder_text = "Schreib los …"
	_feld.add_theme_font_size_override("font_size", 31)
	_feld.text_changed.connect(func() -> void: _uhr = 0.8)
	r.add_child(_feld)
	_leer = leerhinweis("Keine Notiz ausgewählt", "Tippe auf Plus für eine neue Notiz.")
	h.add_child(_leer)


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String and FileAccess.file_exists(ziel):
		_oeffnen(ziel)
	else:
		_laden()


func verborgen() -> void:
	_sichern()


func _process(dt: float) -> void:
	if _uhr > 0:
		_uhr -= dt
		if _uhr <= 0:
			_sichern()
			_laden()


func _laden() -> void:
	UI.leeren(_liste)
	var alle := []
	for f in DirAccess.get_files_at(_ordner):
		if f.ends_with(".txt"):
			var p := _ordner.path_join(f)
			alle.append([FileAccess.get_modified_time(p), p])
	alle.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for a: Array in alle:
		var t := FileAccess.get_file_as_string(a[1])
		var z := t.split("\n", true, 2)
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size.y = 84
		b.text = z[0] if z[0].strip_edges() else "Ohne Titel"
		b.add_theme_font_override("font", UI.schrift(600))
		if a[1] == _datei:
			b.add_theme_stylebox_override("normal", UI.box(Color(UI.AKZENT, 0.35), 20, 26))
		b.pressed.connect(func() -> void: _oeffnen(a[1]))
		_liste.add_child(b)
	_rechts.visible = _datei != ""
	_leer.visible = _datei == ""


func _oeffnen(p: String) -> void:
	_sichern()
	_datei = p
	var t := FileAccess.get_file_as_string(p)
	var i := t.find("\n")
	_titel.text = t if i < 0 else t.left(i)
	_feld.text = "" if i < 0 else t.substr(i + 1)
	_laden()


func _neu() -> void:
	_sichern()
	var n := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	_datei = _ordner.path_join("Notiz_%s_%03d.txt" % [n, Time.get_ticks_msec() % 1000])
	_titel.text = ""
	_feld.text = ""
	FileAccess.open(_datei, FileAccess.WRITE).store_string("\n")
	_laden()
	_titel.grab_focus()


func _sichern() -> void:
	_uhr = 0
	if _datei:
		var t := _titel.text + "\n" + _feld.text
		if FileAccess.get_file_as_string(_datei) != t:
			var f := FileAccess.open(_datei, FileAccess.WRITE)
			if f:
				f.store_string(t)
			else:
				os.hinweis("Notizen", "Die Notiz ließ sich nicht speichern.")


func _loeschen() -> void:
	if _datei:
		_uhr = 0
		OS.move_to_trash(_datei)
		if FileAccess.file_exists(_datei):
			os.hinweis("Notizen", "Die Notiz ließ sich nicht in den Papierkorb legen.")
			return
		_datei = ""
		_laden()
