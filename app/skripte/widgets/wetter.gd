extends WidgetBasis
## Aktuelles Wetter für den gewählten Ort. Alle Monitore teilen sich eine Abfrage je 20 Minuten.

const ALT := 1200.0

static var _daten := {}
static var _ort := {}
static var _zeit := -99999.0
static var _laedt := false

var _i: VBoxContainer


func bauen() -> void:
	flaeche(Color(0.10, 0.30, 0.62, 0.62), 24)
	_i = UI.spalte(0)
	add_child(_i)
	_zeigen()


func oeffnet() -> Array:
	return ["wetter"]


func takt(_s: int) -> void:
	var o: Dictionary = Einst.hole("wetter_ort")
	if o and not _laedt and (o != _ort or Time.get_ticks_msec() / 1000.0 - _zeit > ALT):
		_laedt = true
		_zeit = Time.get_ticks_msec() / 1000.0
		if o != _ort:
			_daten = {}
		_ort = o.duplicate()
		var d := await Wetterdienst.laden(self, o)
		_laedt = false
		if d:
			_daten = d
		else:
			_zeit -= ALT - 60.0            # in einer Minute nochmal
	_zeigen()


func _exit_tree() -> void:
	_laedt = false


func _zeigen() -> void:
	var o: Dictionary = Einst.hole("wetter_ort")
	var j: Dictionary = _daten.get("current", {}) if _ort == o else {}
	if not anders([o.get("name"), j.get("temperature_2m"), j.get("weather_code"), j.get("is_day"), _laedt]):
		return
	UI.leeren(_i)
	if o.is_empty() or j.is_empty():
		_i.add_child(zeile_kurz(o.get("name", "Wetter"), 32, 650))
		var t := UI.text("Lädt …" if _laedt else "Keine Verbindung" if o else "Tippen und einen Ort wählen", 25, 450, HELL)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_i.add_child(t)
		return
	var s := Wettersymbol.new(int(j.weather_code), int(j.is_day) == 1)
	s.mouse_filter = MOUSE_FILTER_IGNORE
	var grad := UI.text("%d°" % roundi(j.temperature_2m), 64 if klein() else 82, 300)
	grad.add_theme_constant_override("line_spacing", 0)
	var hoch_tief := "H: %d°  T: %d°" % [roundi(_daten.daily.temperature_2m_max[0]), roundi(_daten.daily.temperature_2m_min[0])]
	if klein():
		_i.add_child(zeile_kurz(o.name, 26, 650))
		var z := UI.zeile(4)
		grad.size_flags_horizontal = SIZE_EXPAND_FILL
		z.add_child(grad)
		s.custom_minimum_size = Vector2(80, 80)
		z.add_child(s)
		_i.add_child(z)
		_i.add_child(dehner())
		_i.add_child(zeile_kurz(hoch_tief, 23, 520, HELL))
		return
	var q := UI.zeile(16)
	q.size_flags_vertical = SIZE_EXPAND_FILL
	_i.add_child(q)
	var v := UI.spalte(-6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	q.add_child(v)
	v.add_child(zeile_kurz(o.name, 31, 650))
	v.add_child(grad)
	v.add_child(zeile_kurz("%s · %s" % [Wetterdienst.wort(int(j.weather_code)), hoch_tief], 24, 520, HELL))
	s.custom_minimum_size = Vector2(118, 118)
	s.size_flags_vertical = SIZE_SHRINK_BEGIN
	q.add_child(s)
