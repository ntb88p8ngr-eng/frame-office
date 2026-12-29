extends AppBasis
## Weltuhr, Timer und Stoppuhr.

var _rest := 0.0
var _gesamt := 0.0
var _timer_an := false
var _stopp := 0.0
var _stopp_an := false
var _runden := []
var _timer_text: Label
var _timer_ring: Control
var _timer_knopf: Button
var _stopp_text: Label
var _stopp_knopf: Button
var _rundenliste: VBoxContainer
var _ton: AudioStreamPlayer


func bauen() -> void:
	var v := rahmen("Uhr")
	var h := paar(28)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	# Timer
	var k := UI.karte(36, UI.KARTE, 40)
	h.add_child(UI.dehnen(k))
	if os.hochkant:
		k.size_flags_vertical = SIZE_EXPAND_FILL
	var t := UI.spalte(18)
	k.add_child(t)
	t.add_child(UI.text("Timer", 34, 680))
	_timer_ring = Control.new()
	_timer_ring.size_flags_vertical = SIZE_EXPAND_FILL
	_timer_ring.draw.connect(func() -> void:
		var m := _timer_ring.size / 2
		var r := minf(m.x, m.y) - 14
		_timer_ring.draw_arc(m, r, 0, TAU, 96, Color(1, 1, 1, 0.1), 16, true)
		if _gesamt > 0 and _rest > 0:
			_timer_ring.draw_arc(m, r, -PI / 2, -PI / 2 + TAU * _rest / _gesamt, 96, UI.AKZENT, 16, true))
	t.add_child(_timer_ring)
	_timer_text = UI.text("0:00", 76, 300)
	_timer_text.set_anchors_preset(PRESET_CENTER)
	_timer_text.grow_horizontal = GROW_DIRECTION_BOTH
	_timer_text.grow_vertical = GROW_DIRECTION_BOTH
	_timer_ring.add_child(_timer_text)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	for m in [1, 5, 10, 25]:
		g.add_child(UI.dehnen(UI.knopf("+%d min" % m, func() -> void:
			_rest += m * 60
			_gesamt = maxf(_gesamt, _rest) if _timer_an else _rest, false, 25)))
	t.add_child(g)
	var z := UI.zeile(12)
	_timer_knopf = UI.knopf("Start", func() -> void:
		if _rest > 0:
			_timer_an = not _timer_an, true)
	z.add_child(UI.dehnen(_timer_knopf))
	z.add_child(UI.dehnen(UI.knopf("Zurücksetzen", func() -> void:
		_timer_an = false
		_rest = 0
		_gesamt = 0)))
	t.add_child(z)
	# Stoppuhr
	var k2 := UI.karte(36, UI.KARTE, 40)
	h.add_child(UI.dehnen(k2))
	var s := UI.spalte(18)
	k2.add_child(s)
	s.add_child(UI.text("Stoppuhr", 34, 680))
	_stopp_text = UI.text("0:00,0", 96, 300)
	_stopp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add_child(_stopp_text)
	var z2 := UI.zeile(12)
	_stopp_knopf = UI.knopf("Start", func() -> void: _stopp_an = not _stopp_an, true)
	z2.add_child(UI.dehnen(_stopp_knopf))
	z2.add_child(UI.dehnen(UI.knopf("Runde", func() -> void:
		if _stopp > 0:
			_runden.push_front(_stopp)
			_runden_zeigen())))
	z2.add_child(UI.dehnen(UI.knopf("Null", func() -> void:
		_stopp_an = false
		_stopp = 0
		_runden.clear()
		_runden_zeigen())))
	s.add_child(z2)
	_rundenliste = UI.spalte(6)
	var ro := UI.rolle(_rundenliste)
	ro.custom_minimum_size.y = 90 if os.hochkant else 0
	s.add_child(ro)
	# Weltuhr
	var k3 := UI.karte(36, UI.KARTE, 40)
	h.add_child(UI.dehnen(k3))
	var w := UI.spalte(14)
	k3.add_child(w)
	w.add_child(UI.text("Weltzeit", 34, 680))
	for o: Array in [["Seattle", -8, "us"], ["New York", -5, "us"], ["London", 0, "eu"], ["Berlin", 1, "eu"], ["Tokio", 9, ""], ["Sydney", 10, "au"]]:
		var zz := UI.zeile()
		zz.add_child(UI.dehnen(UI.text(o[0], 30, 520)))
		var l := UI.text("", 40, 420)
		l.set_meta("ort", o)
		l.add_to_group("weltzeit")
		zz.add_child(l)
		w.add_child(zz)
		w.add_child(UI.trenner())
	_ton = AudioStreamPlayer.new()
	_ton.stream = _gong()
	add_child(_ton)


func _runden_zeigen() -> void:
	UI.leeren(_rundenliste)
	for i in _runden.size():
		var z := UI.zeile()
		z.add_child(UI.dehnen(UI.text("Runde %d" % (_runden.size() - i), 27, 480, UI.LEISE)))
		z.add_child(UI.text(_zehntel(_runden[i] - (_runden[i + 1] if i + 1 < _runden.size() else 0.0)), 27, 600))
		_rundenliste.add_child(z)


static func _zehntel(s: float) -> String:
	return "%s,%d" % [UI.zeit(s), int(s * 10) % 10]


## Sommerzeit nach den Regeln der Region
static func _sommer(art: String, u: int) -> bool:
	var j: int = Time.get_datetime_dict_from_unix_time(u).year
	var sonntag := func(monat: int, n: int) -> int:   # n-ter Sonntag, n = -1: letzter
		var tag := 1
		if n < 0:
			tag = 31 if monat in [3, 10] else 30
			while Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict({"year": j, "month": monat, "day": tag})).weekday != 0:
				tag -= 1
		else:
			while Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict({"year": j, "month": monat, "day": tag})).weekday != 0:
				tag += 1
			tag += 7 * (n - 1)
		return Time.get_unix_time_from_datetime_dict({"year": j, "month": monat, "day": tag})
	match art:
		"eu": return u >= sonntag.call(3, -1) + 3600 and u < sonntag.call(10, -1) + 3600
		"us": return u >= sonntag.call(3, 2) + 36000 and u < sonntag.call(11, 1) + 32400
		"au": return u < sonntag.call(4, 1) - 28800 or u >= sonntag.call(10, 1) - 28800
	return false


func _process(dt: float) -> void:
	if _timer_an:
		_rest = maxf(_rest - dt, 0)
		if _rest == 0:
			_timer_an = false
			_gesamt = 0
			_ton.play()
			os.hinweis("Timer", "Die Zeit ist um.", "", Callable(), 20)
	if _stopp_an:
		_stopp += dt
	if not is_visible_in_tree():
		return
	rate = 20.0 if _stopp_an else 5.0
	_timer_text.text = UI.zeit(ceilf(_rest))
	_timer_ring.queue_redraw()
	_timer_knopf.text = "Pause" if _timer_an else "Start"
	_stopp_knopf.text = "Stopp" if _stopp_an else "Start"
	_stopp_text.text = _zehntel(_stopp)
	var u := int(Time.get_unix_time_from_system())
	for l: Label in get_tree().get_nodes_in_group("weltzeit"):
		var o: Array = l.get_meta("ort")
		var t := Time.get_datetime_dict_from_unix_time(u + (int(o[1]) + (1 if _sommer(o[2], u) else 0)) * 3600)
		l.text = "%02d:%02d" % [t.hour, t.minute]


static func _gong() -> AudioStreamWAV:
	var n := 44100 * 3
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		var t := i / 44100.0
		var w := 0.0
		for k: Array in [[0.0, 660.0], [0.35, 880.0], [0.7, 1320.0]]:
			if t > k[0]:
				var q: float = t - k[0]
				w += sin(TAU * k[1] * q) * exp(-q * 3.2) * 0.26 + sin(TAU * k[1] * 2 * q) * exp(-q * 6) * 0.07
		d.encode_s16(i * 2, int(clampf(w, -1, 1) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 44100
	s.data = d
	return s
