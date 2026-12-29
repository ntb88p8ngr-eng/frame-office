extends AppBasis
## Dateien im Benutzerordner ansehen und öffnen.

var _pfad: String
var _weg: Label
var _liste: VBoxContainer
var _leser: Control
var _text: TextEdit
var _leser_titel: Label


func bauen() -> void:
	_pfad = OS.get_environment("HOME")
	var v := rahmen("Dateien", [handyknopf(func() -> void: _gehe(_pfad)), UI.symbol("zurueck", func() -> void: _gehe(_pfad.get_base_dir()))])
	_weg = UI.text("", 26, 480, UI.LEISE)
	_weg.clip_text = true
	v.add_child(_weg)
	_liste = UI.spalte(8)
	v.add_child(UI.rolle(_liste))
	_leser = PanelContainer.new()
	_leser.set_anchors_preset(PRESET_FULL_RECT)
	var s := UI.box(UI.GRUND, 0, 64)
	s.content_margin_top = 76
	_leser.add_theme_stylebox_override("panel", s)
	_leser.visible = false
	add_child(_leser)
	var r := UI.spalte(20)
	_leser.add_child(r)
	var k := UI.zeile()
	k.add_child(UI.symbol("zurueck", func() -> void: _leser.visible = false))
	_leser_titel = UI.text("", 38, 680)
	k.add_child(UI.dehnen(_leser_titel))
	r.add_child(k)
	_text = TextEdit.new()
	_text.editable = false
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.size_flags_vertical = SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("font_size", 27)
	r.add_child(_text)


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String and DirAccess.dir_exists_absolute(ziel):
		_leser.visible = false
		_pfad = ziel
	_gehe(_pfad)


func _gehe(p: String) -> void:
	var d := DirAccess.open(p)
	if d == null:
		os.hinweis("Dateien", "Dieser Ordner lässt sich nicht öffnen.")
		return
	_pfad = p
	_weg.text = p.replace(OS.get_environment("HOME"), "Benutzerordner")
	UI.leeren(_liste)
	var ordner := Array(d.get_directories()).filter(func(n: String) -> bool: return not n.begins_with("."))
	var dat := Array(d.get_files()).filter(func(n: String) -> bool: return not n.begins_with("."))
	ordner.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	dat.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	if ordner.is_empty() and dat.is_empty():
		_liste.add_child(leerhinweis("Leerer Ordner", "Hier liegt noch nichts."))
	for n: String in ordner:
		_eintrag(n, "", true)
	for n: String in dat.slice(0, 400):
		var f := FileAccess.open(p.path_join(n), FileAccess.READ)
		_eintrag(n, String.humanize_size(f.get_length()) if f else "", false)


func _eintrag(n: String, zusatz: String, ist_ordner: bool) -> void:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size.y = 78
	b.text = n
	b.add_theme_font_override("font", UI.schrift(620 if ist_ordner else 420))
	b.icon = load("res://icons/dateien.svg") if ist_ordner else null
	b.add_theme_constant_override("icon_max_width", 48)
	b.add_theme_constant_override("h_separation", 22)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if zusatz:
		var l := UI.text(zusatz, 24, 420, UI.LEISE)
		l.set_anchors_preset(PRESET_CENTER_RIGHT)
		l.grow_horizontal = GROW_DIRECTION_BEGIN
		l.offset_right = -28
		b.add_child(l)
	b.pressed.connect(func() -> void: _oeffnen(_pfad.path_join(n), ist_ordner))
	_liste.add_child(b)


func _oeffnen(p: String, ist_ordner: bool) -> void:
	if ist_ordner:
		_gehe(p)
		return
	match p.get_extension().to_lower():
		"png", "jpg", "jpeg", "webp":
			os.oeffnen("fotos", p)
		"mp3", "ogg", "wav":
			os.oeffnen("musik", p)
		var x when x in Film.ENDUNGEN:
			os.oeffnen("kino", p)
		var x when x in Modell.ENDUNGEN:
			os.oeffnen("modelle", p)
		_:
			var f := FileAccess.open(p, FileAccess.READ)
			if f == null:
				os.hinweis("Dateien", "Keine Leserechte für diese Datei.")
				return
			var b := f.get_buffer(mini(f.get_length(), 400000))
			if b.slice(0, 4000).has(0):
				os.hinweis("Dateien", "Für „%s“ gibt es hier keine App." % p.get_file())
				return
			_text.text = b.get_string_from_utf8()
			_leser_titel.text = p.get_file()
			_leser.visible = true
