extends WidgetBasis
## Monatsübersicht mit Wochenzahlen, Woche beginnt am Montag.

var _bild := Control.new()
var _tag := -1


func bauen() -> void:
	flaeche(Color(0.93, 0.93, 0.95, 0.95) if klein() else Color(0.05, 0.055, 0.075, 0.78), 0)
	_bild.mouse_filter = MOUSE_FILTER_IGNORE
	_bild.draw.connect(_malen)
	add_child(_bild)


func oeffnet() -> Array:
	return ["uhr"]


func takt(_s: int) -> void:
	var t: int = Time.get_date_dict_from_system().day
	if t != _tag:
		_tag = t
		_bild.queue_redraw()


static func tage_im_monat(m: int, j: int) -> int:
	if m == 2:
		return 29 if (j % 4 == 0 and j % 100 != 0) or j % 400 == 0 else 28
	return 30 if m in [4, 6, 9, 11] else 31


static func kalenderwoche(j: int, m: int, t: int) -> int:
	var u := Time.get_unix_time_from_datetime_dict({"year": j, "month": m, "day": t, "hour": 12, "minute": 0, "second": 0})
	var wt := (int(Time.get_datetime_dict_from_unix_time(u).weekday) + 6) % 7
	var donnerstag := u + (3 - wt) * 86400
	var d := Time.get_datetime_dict_from_unix_time(donnerstag)
	var erster := Time.get_unix_time_from_datetime_dict({"year": d.year, "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0})
	return floori((donnerstag - erster) / 86400.0 / 7.0) + 1


func _malen() -> void:
	var t := Time.get_date_dict_from_system()
	var s := _bild.size
	if klein():
		var dunkel := Color(0.1, 0.11, 0.14)
		_text(["SO", "MO", "DI", "MI", "DO", "FR", "SA"][t.weekday] + " · " + String(ChefOS.MONATE[t.month - 1]).left(3).to_upper(), Vector2(0, 54), s.x, 25, 720, Color(0.86, 0.22, 0.18))
		_text(str(t.day), Vector2(0, 146), s.x, 96, 620, dunkel)
		_text("KW %d" % kalenderwoche(t.year, t.month, t.day), Vector2(0, 188), s.x, 23, 560, Color(dunkel, 0.6))
		return
	var rand := 26.0
	_bild.draw_string(UI.schrift(700), Vector2(rand + 6, 50), "%s %d" % [ChefOS.MONATE[t.month - 1], t.year], HORIZONTAL_ALIGNMENT_LEFT, -1, 31, UI.TEXT)
	var kw := 52.0
	var b := (s.x - 2 * rand - kw) / 7
	var erster := (int(t.weekday) + 6 - (int(t.day) - 1) % 7 + 7) % 7      # Wochentag des Ersten, Montag = 0
	var tage := tage_im_monat(t.month, t.year)
	var wochen := ceili((erster + tage) / 7.0)
	var h := (s.y - 108) / wochen
	for i in 7:
		_text(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"][i], Vector2(rand + kw + i * b, 86), b, 22, 600, UI.LEISE)
	for w in wochen:
		var y := 96 + w * h + h / 2 + 9
		_text(str(kalenderwoche(t.year, t.month, clampi(w * 7 - erster + 4, 1, tage))), Vector2(rand, y), kw - 8, 20, 500, Color(1, 1, 1, 0.32))
		for i in 7:
			var n := w * 7 + i - erster + 1
			if n < 1 or n > tage:
				continue
			var x := rand + kw + i * b
			var heute: bool = n == t.day
			if heute:
				_bild.draw_circle(Vector2(x + b / 2, y - 9), minf(b, h) / 2 - 1, UI.AKZENT, true, -1, true)
			_text(str(n), Vector2(x, y), b, 26, 700 if heute else 520, Color(0.1, 0.05, 0) if heute else UI.TEXT if i < 5 else Color(UI.TEXT, 0.6))


func _text(t: String, wo: Vector2, b: float, g: int, w: int, f: Color) -> void:
	_bild.draw_string(UI.schrift(w), wo, t, HORIZONTAL_ALIGNMENT_CENTER, b, g, f)
