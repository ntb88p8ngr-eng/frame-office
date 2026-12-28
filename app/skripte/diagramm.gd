class_name Diagramm
extends Control
## Gemeinsame Zeichenklasse für Diagramme.
## modus "kurs": Kursverlauf als Linie, klein (ohne Achsen) für Listen und Widgets, groß mit Achsen und Ablesen per Zeiger (setze()).
## "balken", "gruppen", "linie", "flaeche", "ring", "rang": Reihen über Abschnitte (setze_reihen()). "zeitleiste": wer wann gearbeitet hat (setze_zeitleiste()).
## Zeichnet nur bei neuen Daten oder wenn der Zeiger darüberfährt. Jede Reihe steht mit Namen und Wert da, Farbe ist nie das einzige Merkmal.

const MONAT := ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"]

var werte := PackedFloat64Array()
var zeiten := PackedFloat64Array()       ## Unixzeit, nur für das große Diagramm nötig
var bezug := NAN                         ## Vergleichslinie, z. B. Schlusskurs des Vortags
var steigt := true
var achsen := false
var format := func(w: float) -> String: return Boerse.zahl(w, 2)
var spanne := "1T"
var modus := "kurs"
var titel := PackedStringArray()         ## Abschnitte auf der waagrechten Achse
var lang := PackedStringArray()          ## dieselben ausführlich, für den Zeiger
var reihen: Array[Dictionary] = []       ## {"name", "farbe", "werte"}
var zeilen: Array[Dictionary] = []       ## Zeitleiste: {"name", "farbe", "unter", "stuecke": [[von, bis, Titel]]}
var von := 0.0
var bis := 1.0
var schriftgrad := 26
var grenze := NAN                        ## waagrechte Linie mit Namen, z. B. ein Budget
var grenze_name := ""
var namen_immer := false                 ## Legende auch bei einer einzigen Reihe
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
	if modus != "kurs":
		if e is InputEventMouse and modus in ["balken", "gruppen", "linie", "flaeche"] and titel:
			var f := _reihenfeld()
			_merke(clampi(floori((e.position.x - f.position.x) / f.size.x * titel.size()), 0, titel.size() - 1) if f.grow(12).has_point(e.position) else -1)
		return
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
	match modus:
		"balken", "gruppen", "linie", "flaeche":
			_reihen_malen()
			return
		"ring":
			_ring()
			return
		"rang":
			_rang()
			return
		"zeitleiste":
			_zeitleiste()
			return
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


# ------------------------------------------------------------------ Reihen über Abschnitte
func setze_reihen(modus_: String, titel_: PackedStringArray, reihen_: Array[Dictionary], lang_ := PackedStringArray()) -> void:
	modus = modus_
	titel = titel_
	reihen = reihen_
	lang = lang_ if lang_.size() == titel_.size() else titel_
	_zeiger = -1
	queue_redraw()


func setze_zeitleiste(zeilen_: Array[Dictionary], von_: float, bis_: float) -> void:
	modus = "zeitleiste"
	zeilen = zeilen_
	von = von_
	bis = bis_
	_zeiger = -1
	queue_redraw()


func _summe(r: Dictionary) -> float:
	var s := 0.0
	for w: float in r.werte:
		s += 0.0 if is_nan(w) else w
	return s


func _text(t: String, wo: Vector2, g: int, f := UI.TEXT, gewicht := 520, breite := -1.0, lage := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(UI.schrift(gewicht), wo, t, lage, breite, g, f)


func _breite(t: String, g: int, gewicht := 520) -> float:
	return UI.schrift(gewicht).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, g).x


## Text auf die Breite kürzen
func _kurz(t: String, b: float, g: int, gewicht := 520) -> String:
	if _breite(t, g, gewicht) <= b:
		return t
	while t.length() > 1 and _breite(t + "…", g, gewicht) > b:
		t = t.left(-1)
	return t.strip_edges() + "…"


func _legende_hoch() -> float:
	return schriftgrad * 2.0 if _mit_legende() else 0.0


func _mit_legende() -> bool:
	return reihen.size() > 1 or (namen_immer and not reihen.is_empty())


## Größter Wert, bei gestapelten Reihen die größte Summe; die Grenze zählt mit, wenn sie das Bild nicht zusammendrückt
func _hoechster() -> float:
	var hoch := 0.0
	for i in titel.size():
		var s := 0.0
		for q in reihen:
			var w: float = 0.0 if is_nan(q.werte[i]) else q.werte[i]
			s += w
			hoch = maxf(hoch, w)
		if modus in ["balken", "flaeche"]:
			hoch = maxf(hoch, s)
	return maxf(hoch, grenze) if _grenze_zeigen(hoch) else hoch


func _grenze_zeigen(hoch: float) -> bool:
	return not is_nan(grenze) and grenze > 0 and grenze <= hoch * 2.5


func _reihenfeld() -> Rect2:
	var hoch := _hoechster()
	var st := schritt(hoch if hoch > 0 else 1.0, 4)
	var links := schriftgrad * 1.2 + maxf(_breite(_achse(ceilf(hoch / st) * st, st), roundi(schriftgrad * 0.88)), _breite(_achse(st, st), roundi(schriftgrad * 0.88)))
	var oben := _legende_hoch() + schriftgrad * 1.7
	return Rect2(links, oben, maxf(size.x - links - 8, 10), maxf(size.y - oben - schriftgrad * 1.9, 10))


## Namen aller Reihen mit Summe, darunter bleibt Platz für die Werte
func _legende() -> void:
	if not _mit_legende():
		return
	var x := 0.0
	var platz := size.x / reihen.size()
	for r in reihen:
		draw_style_box(UI.box(r.farbe, 5), Rect2(x, schriftgrad * 0.25, schriftgrad * 0.8, schriftgrad * 0.8))
		var w: String = "" if r.has("ohne_summe") else format.call(_summe(r))
		var n := _kurz(r.name, platz - schriftgrad * 1.6 - _breite(w, schriftgrad, 660) - schriftgrad, schriftgrad)
		_text(n, Vector2(x + schriftgrad * 1.1, schriftgrad), schriftgrad)
		_text(w, Vector2(x + schriftgrad * 1.6 + _breite(n, schriftgrad), schriftgrad), schriftgrad, UI.LEISE, 660)
		x += schriftgrad * 2.6 + _breite(n, schriftgrad) + _breite(w, schriftgrad, 660)


func _reihen_malen() -> void:
	if titel.is_empty() or reihen.is_empty():
		return
	_legende()
	var r := _reihenfeld()
	var n := titel.size()
	var hoch := _hoechster()
	var summen := PackedFloat64Array()
	for i in n:
		var s := 0.0
		for q in reihen:
			s += 0.0 if is_nan(q.werte[i]) else q.werte[i]
		summen.append(s)
	var mit_grenze := _grenze_zeigen(hoch)
	if hoch <= 0.0:
		hoch = 1.0
	var st := schritt(hoch, 4)
	var oben := ceilf(hoch / st - 0.0001) * st
	var y := func(w: float) -> float: return r.end.y - w / oben * r.size.y
	var g := roundi(schriftgrad * 0.88)
	var k := 0.0
	while k <= oben + st * 0.01:
		var py: float = y.call(k)
		draw_line(Vector2(r.position.x, py), Vector2(r.end.x, py), Color(1, 1, 1, 0.16 if k == 0.0 else 0.07), 2)
		_text(_achse(k, st), Vector2(0, py + g * 0.35), g, UI.LEISE, 500, r.position.x - 14, HORIZONTAL_ALIGNMENT_RIGHT)
		k += st
	var feld := r.size.x / n
	if _zeiger >= 0 and _zeiger < n:
		draw_rect(Rect2(r.position.x + _zeiger * feld, r.position.y, feld, r.size.y), Color(1, 1, 1, 0.06))
	# Beschriftung unten: so viele, wie ohne Gedränge passen, die letzte immer
	var breit := 0.0
	for t in titel:
		breit = maxf(breit, _breite(t, g))
	var jeder := maxi(1, ceili((breit + g) / feld))
	for i in n:
		if (n - 1 - i) % jeder == 0:
			_text(titel[i], Vector2(clampf(r.position.x + (i + 0.5) * feld - breit, -breit / 2, size.x - breit * 1.5), size.y - g * 0.4), g, UI.TEXT if i == n - 1 else UI.LEISE, 500, breit * 2, HORIZONTAL_ALIGNMENT_CENTER)
	match modus:
		"balken":
			var b := minf(feld * 0.72, 120)
			for i in n:
				var h := 0.0
				var letzte := -1
				for j in reihen.size():
					if reihen[j].werte[i] > 0.0:
						letzte = j
				for j in reihen.size():
					var w: float = reihen[j].werte[i]
					if not w > 0.0:
						continue
					var a: float = y.call(h)
					h += w
					var e: float = y.call(h)
					# Zwischen den Teilen bleibt ein dünner Spalt, nur das obere Ende ist rund
					_balken(Rect2(r.position.x + (i + 0.5) * feld - b / 2, e, b, maxf(a - e - (0.0 if j == letzte or a - e < 4 else 2.0), 2)), reihen[j].farbe, j == letzte)
			_werte_zeigen(r, summen, y, feld)
		"gruppen":
			var b := minf(feld * 0.78 / reihen.size(), 80)
			for i in n:
				for j in reihen.size():
					var w: float = reihen[j].werte[i]
					var x := r.position.x + (i + 0.5) * feld + (j - reihen.size() / 2.0) * b
					if w > 0.0:
						_balken(Rect2(x + 1.5, y.call(w), b - 3, r.end.y - y.call(w)), reihen[j].farbe, true)
						if n <= 14 and b > g:
							_text(format.call(w), Vector2(x - 20, y.call(w) - 10), g, UI.TEXT, 640, b + 40, HORIZONTAL_ALIGNMENT_CENTER)
		"linie", "flaeche":
			var unten := PackedFloat64Array()
			unten.resize(n)
			for q in reihen:
				var p := PackedVector2Array()
				var basis := PackedVector2Array()
				for i in n:
					if is_nan(q.werte[i]):
						_linie(p, basis, q.farbe)
						p.clear()
						basis.clear()
						continue
					var x := r.position.x + (i + 0.5) * feld
					basis.append(Vector2(x, y.call(unten[i])))
					p.append(Vector2(x, y.call(unten[i] + q.werte[i])))
					if modus == "flaeche":
						unten[i] += q.werte[i]
				_linie(p, basis, q.farbe)
			if reihen.size() == 1:
				_werte_zeigen(r, reihen[0].werte, y, feld)
	if mit_grenze:
		var py: float = y.call(grenze)
		draw_dashed_line(Vector2(r.position.x, py), Vector2(r.end.x, py), Color(1, 0.82, 0.55, 0.8), 3, 14)
		var b := _breite(grenze_name, g, 620) + 24
		draw_style_box(UI.box(Color(0.10, 0.09, 0.08, 0.92), 10), Rect2(r.end.x - b - 6, py - g * 0.85, b, g * 1.7))
		_text(grenze_name, Vector2(r.end.x - b + 6, py + g * 0.35), g, Color(1, 0.88, 0.7), 620)
	if _zeiger >= 0 and _zeiger < n:
		_hinweis(r, feld)


func _achse(w: float, st: float) -> String:
	return Boerse.zahl(w, 0) if st >= 1.0 and w < 10000 else TeamUI.zahl(roundi(w)) if st >= 1.0 else Boerse.zahl(w, 1 if st >= 0.1 else 2)


func _balken(b: Rect2, f: Color, rund: bool) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = f
	if rund:
		var ra := int(minf(minf(8, b.size.x / 3), b.size.y / 2))
		s.corner_radius_top_left = ra
		s.corner_radius_top_right = ra
	draw_style_box(s, b)


func _linie(p: PackedVector2Array, basis: PackedVector2Array, f: Color) -> void:
	if p.is_empty():
		return
	if modus == "flaeche":
		for i in p.size() - 1:
			draw_colored_polygon([p[i], p[i + 1], basis[i + 1], basis[i]], Color(f, 0.38)) if p[i].y < basis[i].y or p[i + 1].y < basis[i + 1].y else null
	if p.size() > 1:
		draw_polyline(p, f, 5.0, true)
	for q in p if p.size() <= 16 else PackedVector2Array([p[-1]]):
		draw_circle(q, 7, f, true, -1, true)


## Bei wenigen Abschnitten jeder Wert, sonst nur der höchste und der letzte
func _werte_zeigen(r: Rect2, w: PackedFloat64Array, y: Callable, feld: float) -> void:
	var g := roundi(schriftgrad * 0.88)
	var gross := 0
	var breit := 0.0
	for i in w.size():
		if not is_nan(w[i]):
			breit = maxf(breit, _breite(format.call(w[i]), g, 640))
			if w[i] > (0.0 if is_nan(w[gross]) else w[gross]):
				gross = i
	for i in w.size():
		if is_nan(w[i]) or w[i] <= 0.0:
			continue
		if breit + 8 < feld or i == gross or (i == w.size() - 1 and (i - gross) * feld > breit + 20):
			var x := clampf(r.position.x + (i + 0.5) * feld - breit, r.position.x - breit, size.x - breit * 1.5)
			_text(format.call(w[i]), Vector2(x, y.call(w[i]) - 12), g, UI.TEXT, 660, breit * 2, HORIZONTAL_ALIGNMENT_CENTER)


## Kasten mit allen Werten des Abschnitts unter dem Zeiger
func _hinweis(r: Rect2, feld: float) -> void:
	var g := 25
	var z: Array[Array] = []
	for q in reihen:
		if not is_nan(q.werte[_zeiger]) and (q.werte[_zeiger] > 0.0 or reihen.size() == 1):
			z.append([q.name, format.call(q.werte[_zeiger]), q.farbe])
	var b := _breite(lang[_zeiger], g, 680)
	for q in z:
		b = maxf(b, _breite(q[0], g) + _breite(q[1], g, 660) + 80)
	b += 44
	var h := 56.0 + z.size() * 36
	var x := r.position.x + (_zeiger + 0.5) * feld + 26
	if x + b > size.x:
		x = r.position.x + (_zeiger + 0.5) * feld - 26 - b
	var o := Vector2(maxf(x, 0), r.position.y + 6)
	draw_style_box(UI.box(Color(0.15, 0.16, 0.21, 0.97), 18, 0, Color(1, 1, 1, 0.14)), Rect2(o, Vector2(b, h)))
	_text(lang[_zeiger], o + Vector2(22, 38), g, UI.TEXT, 680)
	for i in z.size():
		var py := o.y + 74 + i * 36
		draw_circle(Vector2(o.x + 31, py - 8), 9, z[i][2], true, -1, true)
		_text(z[i][0], Vector2(o.x + 50, py), g, UI.LEISE)
		_text(z[i][1], Vector2(o.x + 22, py), g, UI.TEXT, 660, b - 44, HORIZONTAL_ALIGNMENT_RIGHT)


func _ring() -> void:
	var ganz := 0.0
	for q in reihen:
		ganz += _summe(q)
	if ganz <= 0.0:
		return
	var ra := minf(size.y / 2 - 10, size.x * 0.24)
	var m := Vector2(ra + 20, size.y / 2)
	var w := -PI / 2
	var dick := ra * 0.30
	for q in reihen:
		var a := TAU * _summe(q) / ganz
		var spalt := 0.0 if reihen.size() < 2 else minf(3.0 / ra, a * 0.3)
		if a > 0.002:
			draw_arc(m, ra - dick / 2, w + spalt / 2, w + a - spalt / 2, maxi(6, int(a * 40)), q.farbe, dick, true)
		w += a
	_text(format.call(ganz), m + Vector2(-ra, schriftgrad * 0.5), roundi(schriftgrad * 1.6), UI.TEXT, 680, ra * 2, HORIZONTAL_ALIGNMENT_CENTER)
	var x := ra * 2 + 90
	var h := minf(schriftgrad * 2.3, size.y / reihen.size())
	var y := size.y / 2 - h * reihen.size() / 2
	for q in reihen:
		var py := y + h / 2 + schriftgrad * 0.35
		draw_style_box(UI.box(q.farbe, 6), Rect2(x, py - schriftgrad * 0.8, schriftgrad, schriftgrad))
		var t: String = "%s   %d %%" % [format.call(_summe(q)), roundi(_summe(q) / ganz * 100)]
		_text(_kurz(q.name, size.x - x - schriftgrad * 2.4 - _breite(t, schriftgrad, 660), schriftgrad), Vector2(x + schriftgrad * 1.5, py), schriftgrad)
		_text(t, Vector2(x, py), schriftgrad, UI.TEXT, 660, size.x - x, HORIZONTAL_ALIGNMENT_RIGHT)
		y += h


## Waagrechte Balken, größter oben
func _rang() -> void:
	var hoch := 0.0
	for q in reihen:
		hoch = maxf(hoch, _summe(q))
	if hoch <= 0.0:
		return
	var h := minf(size.y / reihen.size(), schriftgrad * 3.6)
	var links := 0.0
	var rechts := 0.0
	for q in reihen:
		links = maxf(links, _breite(q.name, schriftgrad))
		rechts = maxf(rechts, _breite(format.call(_summe(q)), schriftgrad, 660))
	links = minf(links, size.x * 0.3) + 26
	rechts += 20
	for i in reihen.size():
		var q := reihen[i]
		var py := h * i + h / 2
		_text(_kurz(q.name, links - 26, schriftgrad), Vector2(0, py + schriftgrad * 0.35), schriftgrad)
		var b := (size.x - links - rechts) * _summe(q) / hoch
		draw_style_box(UI.box(q.farbe, 8), Rect2(links, py - h * 0.29, maxf(b, 6), h * 0.58))
		_text(format.call(_summe(q)), Vector2(links + b + 16, py + schriftgrad * 0.35), schriftgrad, UI.TEXT, 660)


func _zeitleiste() -> void:
	if zeilen.is_empty():
		return
	var g := schriftgrad
	var links := 0.0
	for z in zeilen:
		links = maxf(links, maxf(_breite(z.name, g, 640), _breite(z.get("unter", ""), roundi(g * 0.75))))
	links = minf(links, size.x * 0.26) + 34
	var r := Rect2(links, 4, size.x - links - 6, size.y - g * 1.9)
	var h := minf(r.size.y / zeilen.size(), g * 4.2)
	var x := func(u: float) -> float: return r.position.x + (u - von) / (bis - von) * r.size.x
	# Zeitmarken zur vollen Stunde oder zum Tag
	var dauer := bis - von
	var st := 86400.0
	for s: float in [900.0, 1800.0, 3600.0, 7200.0, 14400.0, 21600.0, 43200.0]:
		if dauer / s <= 9.0:
			st = s
			break
	var versatz := int(Time.get_time_zone_from_system().bias) * 60
	var u := ceilf((von + versatz) / st) * st - versatz
	while u <= bis:
		var px: float = x.call(u)
		draw_line(Vector2(px, r.position.y), Vector2(px, r.end.y), Color(1, 1, 1, 0.08), 2)
		var d := Time.get_datetime_dict_from_unix_time(int(u) + versatz)
		_text("%d. %s" % [d.day, MONAT[d.month - 1]] if st >= 86400 else "%02d:%02d" % [d.hour, d.minute], Vector2(clampf(px - 80, 0, size.x - 160), size.y - g * 0.4), roundi(g * 0.88), UI.LEISE, 500, 160, HORIZONTAL_ALIGNMENT_CENTER)
		u += st
	for i in zeilen.size():
		var z := zeilen[i]
		var y := r.position.y + i * h
		if i:
			draw_line(Vector2(0, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.06), 2)
		_text(_kurz(z.name, links - 34, g, 640), Vector2(0, y + h / 2 + (g * 0.05 if z.get("unter") else g * 0.35)), g, UI.TEXT, 640)
		if z.get("unter"):
			_text(_kurz(z.unter, links - 34, roundi(g * 0.75)), Vector2(0, y + h / 2 + g * 0.95), roundi(g * 0.75), UI.LEISE)
		for s: Array in z.stuecke:
			var a: float = x.call(s[0])
			var b: float = maxf(x.call(s[1]) - a - 2, 5)
			var kasten := Rect2(a, y + h * 0.2, b, h * 0.6)
			draw_style_box(UI.box(z.farbe.darkened(0.42), 10, 0, z.farbe), kasten)
			if b > g * 5:
				_text(_kurz(s[2], b - g, roundi(g * 0.8)), Vector2(a + g * 0.5, y + h / 2 + g * 0.28), roundi(g * 0.8), Color.WHITE)
