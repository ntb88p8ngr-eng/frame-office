extends AppBasis

var _anzeige: Label
var _weg: Label
var _zahl := "0"
var _speicher := 0.0
var _op := ""
var _neu := true
var _letzte := 0.0


func bauen() -> void:
	set_meta("tasten", true)
	focus_mode = FOCUS_ALL
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	add_child(c)
	var v := UI.spalte(16)
	c.add_child(v)
	_weg = UI.text("", 32, 420, UI.LEISE)
	_weg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_weg)
	_anzeige = UI.text("0", 112, 260)
	_anzeige.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_anzeige.custom_minimum_size = Vector2(4 * 150 + 3 * 16, 130)
	v.add_child(_anzeige)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	for t: String in ["AC", "±", "%", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "0", ",", "⌫", "="]:
		var f := Color(1, 1, 1, 0.13)
		if t in ["AC", "±", "%"]:
			f = Color(1, 1, 1, 0.32)
		elif t in ["÷", "×", "−", "+", "="]:
			f = UI.AKZENT.darkened(0.05)
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		if t == "⌫":
			b.icon = load("res://icons/z_rueck.svg")
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			b.text = t
		b.custom_minimum_size = Vector2(150, 112)
		b.add_theme_font_size_override("font_size", 46)
		b.add_theme_font_override("font", UI.schrift(480))
		for z: Array in [["normal", 0.0], ["hover", 0.12], ["pressed", 0.3]]:
			b.add_theme_stylebox_override(z[0], UI.box(f.lerp(Color(1, 1, 1, maxf(f.a, 0.3)), z[1]), 56, 30 if t == "⌫" else 0))
		b.pressed.connect(func() -> void: taste(t))
		g.add_child(b)


func gezeigt(_ziel: Variant = null) -> void:
	grab_focus()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		var z := String.chr(e.unicode) if e.unicode else ""
		var t: String = {"*": "×", "/": "÷", "-": "−", ".": ",", "x": "×"}.get(z, z)
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			t = "="
		elif e.keycode == KEY_BACKSPACE:
			t = "⌫"
		elif e.keycode == KEY_DELETE:
			t = "AC"
		if t != "" and t in "0123456789,+−×÷=%⌫AC":
			taste(t)
			accept_event()


func taste(t: String) -> void:
	match t:
		"AC":
			_zahl = "0"
			_op = ""
			_speicher = 0
			_neu = true
			_weg.text = ""
		"±":
			_zahl = _zahl.substr(1) if _zahl.begins_with("-") else ("-" + _zahl if _zahl != "0" else _zahl)
		"%":
			_zahl = _text(_wert() / 100.0)
			_neu = true
		"⌫":
			_zahl = _zahl.left(-1) if _zahl.length() > 1 and not _neu else "0"
			if _zahl == "-":
				_zahl = "0"
		",":
			if _neu:
				_zahl = "0"
				_neu = false
			if "," not in _zahl:
				_zahl += ","
		"÷", "×", "−", "+":
			if _op and not _neu:
				_rechnen()
			_speicher = _wert()
			_op = t
			_weg.text = "%s %s" % [_text(_speicher), t]
			_neu = true
		"=":
			if _op:
				if not _neu:
					_letzte = _wert()
				_weg.text = "%s %s %s =" % [_text(_speicher), _op, _text(_letzte if not _neu else _wert())]
				if _neu:
					_letzte = _wert()
				_zahl = _text(_ergebnis(_speicher, _letzte))
				_op = ""
				_neu = true
		_:
			if _neu:
				_zahl = "0"
				_neu = false
			if _zahl.length() < 14:
				_zahl = t if _zahl == "0" else _zahl + t
	_anzeige.text = _zahl
	_anzeige.add_theme_font_size_override("font_size", 112 if _zahl.length() < 9 else 76 if _zahl.length() < 13 else 56)


func _rechnen() -> void:
	_zahl = _text(_ergebnis(_speicher, _wert()))


func _ergebnis(a: float, b: float) -> float:
	match _op:
		"+": return a + b
		"−": return a - b
		"×": return a * b
		"÷": return a / b if b != 0 else NAN
	return b


func _wert() -> float:
	return NAN if _zahl == "Fehler" else _zahl.replace(",", ".").to_float()


static func _text(w: float) -> String:
	if is_nan(w) or is_inf(w):
		return "Fehler"
	if absf(w) >= 1e13 or (absf(w) < 1e-9 and w != 0):
		return String.num_scientific(w).replace(".", ",")
	var s := "%.10f" % w
	s = s.rstrip("0").rstrip(".")
	return ("0" if s == "-0" else s).replace(".", ",")
