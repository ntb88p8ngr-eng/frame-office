extends WidgetBasis
## Analoge Uhr mit Datum.

const TAGE := ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"]

var _bild := Control.new()


func bauen() -> void:
	flaeche(Color(0.03, 0.035, 0.05, 0.55), 0)
	_bild.mouse_filter = MOUSE_FILTER_IGNORE
	_bild.draw.connect(_malen)
	add_child(_bild)


func takt(_s: int) -> void:
	_bild.queue_redraw()


func oeffnet() -> Array:
	return ["uhr"]


func _malen() -> void:
	var t := Time.get_datetime_dict_from_system()
	var s := _bild.size
	var r := minf(s.y, s.x) / 2 - 20.0
	if gross():
		r = 160.0
	var m := Vector2(s.x / 2, s.y / 2) if klein() else Vector2(s.x / 2, r + 26) if gross() else Vector2(r + 30, s.y / 2)
	_bild.draw_circle(m, r, Color(1, 1, 1, 0.94), true, -1, true)
	for i in 60:
		if i % 5 and r < 110:
			continue
		var v := Vector2.from_angle(i * TAU / 60)
		_bild.draw_line(m + v * r * 0.92, m + v * r * (0.77 if i % 5 == 0 else 0.86), Color(0.08, 0.09, 0.12, 0.9 if i % 5 == 0 else 0.35), r * (0.034 if i % 5 == 0 else 0.016), true)
	var dunkel := Color(0.08, 0.09, 0.12)
	_zeiger(m, (t.hour % 12 + t.minute / 60.0) / 12.0, r * 0.51, r * 0.082, dunkel)
	_zeiger(m, (t.minute + t.second / 60.0) / 60.0, r * 0.76, r * 0.058, dunkel)
	_zeiger(m, t.second / 60.0, r * 0.8, r * 0.026, UI.AKZENT)
	_bild.draw_circle(m, r * 0.066, UI.AKZENT, true, -1, true)
	var tag: String = TAGE[t.weekday]
	var monat: String = ChefOS.MONATE[t.month - 1]
	if gross():
		_mitte("%s, %d. %s" % [tag, t.day, monat], s.y - 34, 30, 600, UI.TEXT)
	elif not klein():
		var x := r * 2 + 62
		_bild.draw_string(UI.schrift(700), Vector2(x, 62), tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, s.x - x - 16, 23, UI.AKZENT)
		_bild.draw_string(UI.schrift(650), Vector2(x - 4, 142), str(t.day), HORIZONTAL_ALIGNMENT_LEFT, -1, 84, UI.TEXT)
		_bild.draw_string(UI.schrift(500), Vector2(x, 180), monat, HORIZONTAL_ALIGNMENT_LEFT, s.x - x - 16, 27, UI.LEISE)


func _zeiger(m: Vector2, anteil: float, l: float, d: float, f: Color) -> void:
	var r := Vector2.from_angle(anteil * TAU - PI / 2)
	_bild.draw_line(m - r * l * 0.18, m + r * l, f, d, true)


func _mitte(t: String, y: float, g: int, w: int, f: Color) -> void:
	_bild.draw_string(UI.schrift(w), Vector2(10, y), t, HORIZONTAL_ALIGNMENT_CENTER, _bild.size.x - 20, g, f)
