extends WidgetBasis
## Akku, Bildrate, Arbeitsspeicher und freier Platz auf der Brille.

static var _platz := Vector2.ZERO      ## frei, gesamt in GB
static var _platz_zeit := -999.0

var _werte := []
var _bild := Control.new()


func bauen() -> void:
	flaeche(Color(0.05, 0.055, 0.075, 0.72), 0)
	_bild.mouse_filter = MOUSE_FILTER_IGNORE
	_bild.draw.connect(_malen)
	add_child(_bild)


func oeffnet() -> Array:
	return ["aufgaben"]


func takt(s: int) -> void:
	if s % 3 and _werte:
		return
	if Time.get_ticks_msec() / 1000.0 - _platz_zeit > 120.0:
		_platz_zeit = Time.get_ticks_msec() / 1000.0
		_platz_messen()
	var a := ChefOS.akku()
	var m := speicher()
	var n := [
		["Akku", "%d %%" % a if a >= 0 else "Netz", a / 100.0 if a >= 0 else 1.0, a >= 0 and a <= 15],
		["Bilder/s", str(roundi(Engine.get_frames_per_second())), clampf(Engine.get_frames_per_second() / 90.0, 0, 1), false],
		["Speicher", "%s GB frei" % Boerse.zahl(m.x, 1) if m.y > 0 else "–", 1.0 - m.x / m.y if m.y > 0 else 0.0, m.y > 0 and m.x < 1.0],
		["Laufwerk", "%d GB frei" % roundi(_platz.x) if _platz.y > 0 else "–", 1.0 - _platz.x / _platz.y if _platz.y > 0 else 0.0, _platz.y > 0 and _platz.x < 5.0]]
	if anders(n):
		_werte = n
		_bild.queue_redraw()


## Frei und gesamt in GB
static func speicher() -> Vector2:
	var w := {}
	var f := FileAccess.open("/proc/meminfo", FileAccess.READ)       # meldet Länge 0, deshalb zeilenweise
	for i in 8 if f else 0:
		var z := f.get_line()
		w[z.get_slice(":", 0)] = float(z.get_slice(":", 1).replace("kB", "").strip_edges()) / 1048576.0
	return Vector2(w.get("MemAvailable", 0.0), w.get("MemTotal", 0.0))


static func _platz_messen() -> void:
	var a := await Shell.warte(["df", "-Pk", OS.get_environment("HOME")])
	var z := String(a.text).strip_edges().split("\n")
	if a.code == 0 and z.size() > 1:
		var w := z[-1].split(" ", false)
		if w.size() > 3:
			_platz = Vector2(float(w[3]), float(w[1])) / 1048576.0


func _malen() -> void:
	if _werte.is_empty():
		return
	var s := _bild.size
	if klein():
		for i in 4:
			var y := 24 + i * (s.y - 40) / 4
			_bild.draw_string(UI.schrift(560), Vector2(22, y + 21), _werte[i][0], HORIZONTAL_ALIGNMENT_LEFT, 110, 22, UI.LEISE)
			_bild.draw_string(UI.schrift(660), Vector2(100, y + 21), String(_werte[i][1]).replace(" frei", ""), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 122, 23, _farbe(i))
			_balken(Rect2(22, y + 30, s.x - 44, 5), i)
		return
	var b := s.x / 4
	for i in 4:
		var m := Vector2(b * i + b / 2, 80)
		_bild.draw_arc(m, 42, 0, TAU, 48, Color(1, 1, 1, 0.14), 11, true)
		if _werte[i][2] > 0.01:
			_bild.draw_arc(m, 42, -PI / 2, -PI / 2 + TAU * _werte[i][2], 48, _farbe(i) if _werte[i][3] else [UI.GRUEN, UI.AKZENT, Color(0.45, 0.66, 1), Color(0.72, 0.58, 1)][i], 11, true)
		var kurz := String(_werte[i][1]).get_slice(" ", 0)
		_bild.draw_string(UI.schrift(660), m + Vector2(-b / 2, 9), kurz, HORIZONTAL_ALIGNMENT_CENTER, b, 25, _farbe(i))
		_bild.draw_string(UI.schrift(560), Vector2(b * i, 158), _werte[i][0], HORIZONTAL_ALIGNMENT_CENTER, b, 23, UI.TEXT)
		_bild.draw_string(UI.schrift(480), Vector2(b * i, 187), ["%", "", "GB frei", "GB frei"][i] if i or ChefOS.akku() >= 0 else "", HORIZONTAL_ALIGNMENT_CENTER, b, 20, UI.LEISE)


func _farbe(i: int) -> Color:
	return UI.ROT if _werte[i][3] else UI.TEXT


func _balken(r: Rect2, i: int) -> void:
	_bild.draw_rect(r, Color(1, 1, 1, 0.13))
	r.size.x *= _werte[i][2]
	_bild.draw_rect(r, UI.ROT if _werte[i][3] else Color(1, 1, 1, 0.55))
