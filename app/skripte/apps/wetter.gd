extends AppBasis
## Wetter für einen gewählten Ort.

var _inhalt: VBoxContainer
var _feld: LineEdit
var _treffer: VBoxContainer


func bauen() -> void:
	var g := ColorRect.new()
	g.set_anchors_preset(PRESET_FULL_RECT)
	g.color = Color(0.07, 0.17, 0.36)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(g)
	_feld = LineEdit.new()
	_feld.placeholder_text = "Ort suchen"
	_feld.custom_minimum_size.x = 460
	_feld.text_submitted.connect(_suchen)
	var v := rahmen("Wetter", [_feld, UI.knopf("Suchen", func() -> void: _suchen(_feld.text), true)])
	_treffer = UI.spalte(10)
	v.add_child(_treffer)
	_inhalt = UI.spalte(24)
	_inhalt.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_inhalt)


func gezeigt(_ziel: Variant = null) -> void:
	_laden()


func _suchen(t: String) -> void:
	if t.strip_edges().is_empty():
		return
	UI.leeren(_treffer)
	var l := await Wetterdienst.suchen(self, t.strip_edges())
	UI.leeren(_treffer)
	if l.is_empty():
		_treffer.add_child(UI.text("Kein Ort gefunden oder keine Verbindung.", 28, 480, Color(1, 1, 1, 0.75)))
		return
	for o: Dictionary in l.slice(0, 4):
		var zusatz := ", ".join([o.get("admin1", ""), o.get("country", "")].filter(func(x: String) -> bool: return x != ""))
		var b := UI.knopf("%s   %s" % [o.name, zusatz], func() -> void:
			Einst.setze("wetter_ort", {"name": o.name, "lat": o.latitude, "lon": o.longitude})
			UI.leeren(_treffer)
			_feld.clear()
			get_viewport().gui_release_focus()
			_laden())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_treffer.add_child(b)


func _laden() -> void:
	var o: Dictionary = Einst.hole("wetter_ort")
	UI.leeren(_inhalt)
	if o.is_empty():
		_inhalt.add_child(leerhinweis("Welcher Ort?", "Such oben nach deiner Stadt."))
		return
	var warte := UI.text("Lade Wetter für %s …" % o.name, 30, 480, Color(1, 1, 1, 0.75))
	_inhalt.add_child(warte)
	var d := await Wetterdienst.laden(self, o)
	if not is_instance_valid(warte) or not warte.is_inside_tree():
		return
	UI.leeren(_inhalt)
	if d.is_empty():
		_inhalt.add_child(leerhinweis("Keine Verbindung", "Das Wetter lässt sich gerade nicht laden. Prüfe das WLAN."))
		return
	var j: Dictionary = d.current
	var oben := UI.zeile(34)
	_inhalt.add_child(oben)
	var s := Wettersymbol.new(int(j.weather_code), int(j.is_day) == 1)
	s.custom_minimum_size = Vector2(230, 230)
	oben.add_child(s)
	var a := UI.spalte(0)
	oben.add_child(UI.dehnen(a))
	a.add_child(UI.text(o.name, 44, 650))
	a.add_child(UI.text("%d°" % roundi(j.temperature_2m), 130, 280))
	a.add_child(UI.text("%s  ·  gefühlt %d°" % [Wetterdienst.wort(int(j.weather_code)), roundi(j.apparent_temperature)], 30, 520, Color(1, 1, 1, 0.8)))
	var w := GridContainer.new()
	w.columns = 2
	w.add_theme_constant_override("h_separation", 16)
	w.add_theme_constant_override("v_separation", 16)
	for q: Array in [["Wind", "%d km/h" % roundi(j.wind_speed_10m)], ["Luftfeuchte", "%d %%" % roundi(j.relative_humidity_2m)],
			["Aufgang", String(d.daily.sunrise[0]).right(5)], ["Untergang", String(d.daily.sunset[0]).right(5)]]:
		var k := UI.karte(20, Color(1, 1, 1, 0.10), 24)
		k.custom_minimum_size = Vector2(250, 104)
		var kv := UI.spalte(0)
		kv.add_child(UI.text(q[0], 22, 520, Color(1, 1, 1, 0.65)))
		kv.add_child(UI.text(q[1], 32, 640))
		k.add_child(kv)
		w.add_child(k)
	oben.add_child(w)
	# nächste Stunden
	var st := UI.karte(22, Color(1, 1, 1, 0.09), 30)
	var sz := UI.zeile(0)
	st.add_child(sz)
	var jetzt := 0
	for i in d.hourly.time.size():
		if String(d.hourly.time[i]) <= String(j.time):
			jetzt = i
	for i in range(jetzt, mini(jetzt + 24, d.hourly.time.size()), 2):
		sz.add_child(_spalte("Jetzt" if i == jetzt else String(d.hourly.time[i]).right(5), int(d.hourly.weather_code[i]), int(d.hourly.is_day[i]) == 1, "%d°" % roundi(d.hourly.temperature_2m[i])))
	_inhalt.add_child(st)
	# Tage
	var tk := UI.karte(22, Color(1, 1, 1, 0.09), 30)
	var tz := UI.zeile(0)
	tk.add_child(tz)
	var namen := ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
	for i in d.daily.time.size():
		var wt: int = Time.get_datetime_dict_from_datetime_string(d.daily.time[i], true).weekday
		var c := _spalte("Heute" if i == 0 else namen[wt], int(d.daily.weather_code[i]), true, "%d° / %d°" % [roundi(d.daily.temperature_2m_max[i]), roundi(d.daily.temperature_2m_min[i])])
		var r: Variant = d.daily.precipitation_probability_max[i]
		var rl := UI.text("%d %% Regen" % int(r if r != null else 0), 21, 480, Color(0.62, 0.84, 1.0))
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(rl)
		tz.add_child(c)
	_inhalt.add_child(tk)


func _spalte(oben: String, code: int, tag: bool, unten: String) -> VBoxContainer:
	var v := UI.spalte(4)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	var a := UI.text(oben, 23, 560, Color(1, 1, 1, 0.75))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var s := Wettersymbol.new(code, tag)
	s.custom_minimum_size = Vector2(70, 70)
	v.add_child(s)
	var b := UI.text(unten, 26, 640)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	return v
