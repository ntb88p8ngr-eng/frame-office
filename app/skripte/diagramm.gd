class_name Diagramm
extends Control
## Kursverlauf als Linie. Klein (ohne Achsen) für Listen und Widgets, groß mit Achsen und Ablesen per Zeiger.

const MONAT := ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"]

var werte := PackedFloat64Array()
var zeiten := PackedFloat64Array()       ## Unixzeit, nur für das große Diagramm nötig
var bezug := NAN                         ## Vergleichslinie, z. B. Schlusskurs des Vortags
var steigt := true
var achsen := false
var format := func(w: float) -> String: return Boerse.zahl(w, 2)
var spanne := "1T"
var _zeiger := -1


func _init(achsen_ := false) -> void:
	achsen = achsen_
	mouse_filter = MOUSE_FILTER_STOP if achsen_ else MOUSE_FILTER_IGNORE
	if achsen_:
		mouse_exited.connect(func() -> void: _merke(-1))


func setze(w: PackedFloat64Array, t := PackedFloat64Array(), bezug_ := NAN) -> void:
	werte = w
	zeiten = t
	bezug = bezug_
	if w.size() > 1:
		steigt = w[-1] >= (bezug_ if not is_nan(bezug_) else w[0])
	_zeiger = -1
	queue_redraw()


func _merke(i: int) -> void:
	if i != _zeiger:
		_zeiger = i
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse and werte.size() > 1:
		var r := _feld()
		_merke(clampi(roundi((e.position.x - r.position.x) / r.size.x * (werte.size() - 1)), 0, werte.size() - 1) if r.grow(20).has_point(e.position) else -1)


func _feld() -> Rect2:
	return Rect2(6, 46, size.x - 6 - 132, size.y - 46 - 46) if achsen else Rect2(3, 5, size.x - 12, size.y - 10)


func _grenzen() -> Vector2:
	var a := INF
	var b := -INF
	for w in werte:
		a = minf(a, w)
		b = maxf(b, w)
	if not is_nan(bezug):
		a = minf(a, bezug)
		b = maxf(b, bezug)
	var rand := maxf((b - a) * 0.08, absf(b) * 0.0005 + 1e-9)
	return Vector2(a - rand, b + rand)


## Runde Schritte für die Wertachse
static func schritt(spannweite: float, n: int) -> float:
	var roh := spannweite / n
	var p := pow(10.0, floorf(log(roh) / log(10.0)))
	for f: float in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if f * p >= roh:
			return f * p
	return 10.0 * p


func _draw() -> void:
	if werte.size() < 2:
		return
	var r := _feld()
	var g := _grenzen()
	var h := func(w: float) -> float: return r.end.y - (w - g.x) / (g.y - g.x) * r.size.y
	var f := UI.GRUEN if steigt else UI.ROT
	var s := UI.schrift(500)
	if achsen:
		var st := schritt(g.y - g.x, 4)
		var y := ceilf(g.x / st) * st
		while y <= g.y:
			var py: float = h.call(y)
			draw_line(Vector2(r.position.x, py), Vector2(r.end.x, py), Color(1, 1, 1, 0.08), 2)
			draw_string(s, Vector2(r.end.x + 14, py + 8), Boerse.zahl(y, 0 if st >= 1.0 else 2 if st >= 0.01 else 4), HORIZONTAL_ALIGNMENT_LEFT, 116, 22, UI.LEISE)
			y += st
		_zeitachse(r, s)
	if not is_nan(bezug):
		draw_dashed_line(Vector2(r.position.x, h.call(bezug)), Vector2(r.end.x, h.call(bezug)), Color(1, 1, 1, 0.34), 2, 8)
	var p := PackedVector2Array()
	var n := werte.size()
	# Höchstens zwei Punkte je Bildpunkt reichen
	var jeder := maxi(1, floori(n / maxf(r.size.x, 1.0)))
	for i in range(0, n, jeder):
		p.append(Vector2(r.position.x + r.size.x * i / (n - 1), h.call(werte[i])))
	if (n - 1) % jeder != 0:
		p.append(Vector2(r.end.x, h.call(werte[-1])))
	if achsen:
		var fl := p.duplicate()
		fl.append(r.end)
		fl.append(Vector2(r.position.x, r.end.y))
		var c := PackedColorArray()
		for q in fl:
			c.append(Color(f, 0.24 * (1.0 - (q.y - r.position.y) / r.size.y)))
		for i in p.size() - 1:       # einzelne Streifen, weil große Vielecke sich beim Zerlegen verheddern
			var a := p[i]
			var b := p[i + 1]
			if b.x - a.x > 0.01:
				draw_polygon([a, b, Vector2(b.x, r.end.y), Vector2(a.x, r.end.y)], [c[i], c[i + 1], Color(f, 0), Color(f, 0)])
	draw_polyline(p, f, 4.0 if achsen else 3.5, true)
	draw_circle(p[-1], 7 if achsen else 4.5, f, true, -1, true)
	if _zeiger >= 0 and achsen:
		var q := Vector2(r.position.x + r.size.x * _zeiger / (n - 1), h.call(werte[_zeiger]))
		draw_line(Vector2(q.x, r.position.y), Vector2(q.x, r.end.y), Color(1, 1, 1, 0.45), 2)
		draw_circle(q, 11, UI.GRUND, true, -1, true)
		draw_circle(q, 8, Color.WHITE, true, -1, true)
		var t: String = format.call(werte[_zeiger]) + ("   " + _zeit(zeiten[_zeiger], true) if zeiten.size() == n else "")
		var b := UI.schrift(650).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 32
		var x := clampf(q.x - b / 2, 0, size.x - b)
		draw_style_box(UI.box(Color(0.18, 0.19, 0.24), 14), Rect2(x, 0, b, 40))
		draw_string(UI.schrift(650), Vector2(x + 16, 29), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.TEXT)


func _zeitachse(r: Rect2, s: Font) -> void:
	if zeiten.size() != werte.size():
		return
	var letzte := ""
	for k in 5:
		var i := roundi(k * (werte.size() - 1) / 4.0)
		var t := _zeit(zeiten[i], false)
		if t == letzte:
			continue
		letzte = t
		var b := s.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(s, Vector2(clampf(r.position.x + r.size.x * k / 4.0 - b / 2, 0, r.end.x - b * 0.5), size.y - 8), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.LEISE)


func _zeit(u: float, genau: bool) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(u) + int(Time.get_time_zone_from_system().bias) * 60)
	var m: String = MONAT[d.month - 1]
	match spanne:
		"1T":
			return "%02d:%02d" % [d.hour, d.minute]
		"1W":
			return "%d. %s, %02d:%02d" % [d.day, m, d.hour, d.minute] if genau else "%d. %s" % [d.day, m]
		"1M":
			return "%d. %s" % [d.day, m]
	return "%d. %s %d" % [d.day, m, d.year] if genau else "%s %d" % [m, d.year % 100 if spanne == "1J" else d.year]
