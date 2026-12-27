extends WidgetBasis
## Licht im Chefbüro an und aus, Farbe der Lichtlinien.

const FARBEN := [Color(1.0, 0.33, 0.07), Color(1.0, 0.72, 0.42), Color(1.0, 0.12, 0.45), Color(0.55, 0.15, 1.0), Color(0.12, 0.30, 1.0), Color(0.05, 0.75, 1.0)]

var _an: Button
var _punkte: Array[Button] = []


func bauen() -> void:
	flaeche(Color(0.30, 0.13, 0.05, 0.78), 24)
	var v := UI.spalte(4 if klein() else 10)
	add_child(v)
	var k := UI.zeile(12)
	k.add_child(zeile_kurz("Licht", 28, 680))
	v.add_child(k)
	_an = UI.schalter(licht_an(), _schalten)
	if klein():
		v.add_child(dehner())
		_an.custom_minimum_size = Vector2(140, 68)
		_an.size_flags_horizontal = SIZE_SHRINK_BEGIN
		v.add_child(_an)
	else:
		k.add_child(_an)
	v.add_child(dehner())
	var z := UI.zeile(0)
	v.add_child(z)
	if klein():
		z.add_child(zeile_kurz("Chefbüro", 23, 500, HELL))
	else:
		for f: Color in FARBEN:
			var b := Button.new()
			b.focus_mode = FOCUS_NONE
			b.custom_minimum_size = Vector2(74, 74)
			for s in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
			b.draw.connect(func() -> void:
				var da: bool = not Einst.hole("farbwechsel") and Color(Einst.hole("akzent")).is_equal_approx(f)
				b.draw_circle(Vector2(37, 37), 25, f, true, -1, true)
				b.draw_arc(Vector2(37, 37), 32, 0, TAU, 48, Color.WHITE if da else Color(1, 1, 1, 0.14), 4 if da else 2, true))
			b.pressed.connect(func() -> void:
				Einst.setze("farbwechsel", false)
				Einst.setze("akzent", f))
			_punkte.append(b)
			z.add_child(UI.dehnen(b))
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "licht_raeume":
			var an := licht_an()
			if _an.button_pressed != an:
				_an.set_pressed_no_signal(an)
				_an.set_meta("x", 1.0 if an else 0.0)
				_an.queue_redraw()
		elif n in ["akzent", "farbwechsel"]:
			for b in _punkte:
				b.queue_redraw())


func oeffnet() -> Array:
	return ["licht"]


static func licht_an() -> bool:
	var w: Array = (Einst.hole("licht_raeume") as Dictionary).get("chef", [1.0, 1.0])
	return float(w[0]) > 0.04 or float(w[1]) > 0.04


## Schaltet wie der Schalter an der Wand
func _schalten(an: bool) -> void:
	var h := get_tree().current_scene
	if h and "welt" in h and h.welt:
		h.welt.licht("chef", 1.0 if an else 0.0, 1.0 if an else 0.0)
	else:
		var d: Dictionary = (Einst.hole("licht_raeume") as Dictionary).duplicate()
		d["chef"] = [1.0, 1.0] if an else [0.0, 0.0]
		Einst.setze("licht_raeume", d)
