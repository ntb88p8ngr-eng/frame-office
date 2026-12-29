extends AppBasis
## Steuert die Lichter im Büro.

const FARBEN := [Color(1.0, 0.33, 0.07), Color(1.0, 0.72, 0.42), Color(1.0, 0.12, 0.10), Color(1.0, 0.12, 0.45), Color(0.55, 0.15, 1.0),
	Color(0.12, 0.30, 1.0), Color(0.05, 0.75, 1.0), Color(0.08, 1.0, 0.45)]
const SZENEN := [
	["Blaue Stunde", Color(1.0, 0.33, 0.07), 1.0, 1.0, false], ["Fokus", Color(1.0, 0.82, 0.62), 0.55, 1.35, false],
	["Kino", Color(1.0, 0.25, 0.06), 0.22, 0.12, false], ["Neon", Color(1.0, 0.12, 0.55), 1.5, 0.35, false],
	["Ozean", Color(0.05, 0.55, 1.0), 1.15, 0.45, false], ["Party", Color(1.0, 0.2, 0.2), 1.4, 0.25, true],
]

var _warm: HSlider
var _akzent: HSlider
var _wechsel: Button
var _farbknoepfe := []


func bauen() -> void:
	var v := rahmen("Licht")
	var g := GridContainer.new()
	g.columns = 3 if os.hochkant else 6
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 20)
	v.add_child(g)
	for s: Array in SZENEN:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(278, 190)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		for z: Array in [["normal", 0.0], ["hover", 0.1], ["pressed", 0.25]]:
			b.add_theme_stylebox_override(z[0], UI.box(Color(s[1].darkened(0.5), 1).lerp(Color.WHITE, z[1]), 34))
		b.draw.connect(func() -> void:
			b.draw_circle(Vector2(52, 52), 22, s[1], true, -1, true)
			b.draw_string(UI.schrift(660), Vector2(30, 158), s[0], HORIZONTAL_ALIGNMENT_LEFT, 230, 30, Color.WHITE))
		b.pressed.connect(func() -> void:
			Einst.setze("farbwechsel", s[4])
			Einst.setze("akzent", s[1])
			Einst.setze("akzent_kraft", s[2])
			Einst.setze("warm_kraft", s[3])
			_abgleichen())
		g.add_child(b)
	var k := UI.karte(36, UI.KARTE, 36)
	v.add_child(k)
	var r := UI.spalte(28)
	k.add_child(r)
	r.add_child(UI.text("Farbe der Lichtlinien", 30, 640))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 26)
	f.add_theme_constant_override("v_separation", 20)
	r.add_child(f)
	for c: Color in FARBEN:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(108, 108)
		for z in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(z, StyleBoxEmpty.new())
		b.draw.connect(func() -> void:
			var an: bool = Color(Einst.hole("akzent")).is_equal_approx(c)
			b.draw_circle(Vector2(54, 54), 42, c, true, -1, true)
			b.draw_arc(Vector2(54, 54), 50, 0, TAU, 64, Color.WHITE if an else Color(1, 1, 1, 0.12), 5 if an else 2, true))
		b.pressed.connect(func() -> void:
			Einst.setze("farbwechsel", false)
			Einst.setze("akzent", c)
			_abgleichen())
		_farbknoepfe.append(b)
		f.add_child(b)
	_akzent = UI.regler(0, 2, Einst.hole("akzent_kraft"), func(w: float) -> void: Einst.setze("akzent_kraft", w))
	_warm = UI.regler(0.02, 1.6, Einst.hole("warm_kraft"), func(w: float) -> void: Einst.setze("warm_kraft", w))
	_wechsel = UI.schalter(Einst.hole("farbwechsel"), func(an: bool) -> void: Einst.setze("farbwechsel", an))
	for z: Array in [["Lichtlinien", _akzent], ["Lampen", _warm], ["Farbe langsam wechseln", _wechsel]]:
		var q := UI.zeile(30)
		var l := UI.text(z[0], 29, 480)
		l.custom_minimum_size.x = 380
		q.add_child(l)
		q.add_child(z[1])
		r.add_child(q)


func gezeigt(_z: Variant = null) -> void:
	_abgleichen()


func _abgleichen() -> void:
	_akzent.set_value_no_signal(Einst.hole("akzent_kraft"))
	_warm.set_value_no_signal(Einst.hole("warm_kraft"))
	_wechsel.set_pressed_no_signal(Einst.hole("farbwechsel"))
	_wechsel.set_meta("x", 1.0 if Einst.hole("farbwechsel") else 0.0)
	_wechsel.queue_redraw()
	for b: Button in _farbknoepfe:
		b.queue_redraw()
