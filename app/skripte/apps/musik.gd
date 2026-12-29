extends AppBasis
## Spielt MP3, OGG und WAV aus dem Musikordner. Läuft im Hintergrund weiter.

var _ton: AudioStreamPlayer
var _titel := PackedStringArray()
var _nr := -1
var _liste: VBoxContainer
var _name: Label
var _zeit: Label
var _stelle: HSlider
var _spiel: Button
var _wellen: Control
var _zieht := false
var _pegel := PackedFloat32Array()


func bauen() -> void:
	_pegel.resize(40)
	_ton = AudioStreamPlayer.new()
	_ton.finished.connect(func() -> void: _starten(_nr + 1))
	add_child(_ton)
	var v := rahmen("Musik", [handyknopf(_laden), UI.symbol("neu", _laden)])
	var h := paar(36)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	_liste = UI.spalte(8)
	h.add_child(UI.rolle(_liste))
	var k := UI.karte(40, Color(0.75, 0.16, 0.30, 0.28), 40)
	k.custom_minimum_size = Vector2(720, 700 if os.hochkant else 0)
	h.add_child(k)
	var r := UI.spalte(22)
	k.add_child(r)
	_wellen = Control.new()
	_wellen.size_flags_vertical = SIZE_EXPAND_FILL
	_wellen.draw.connect(_malen)
	r.add_child(_wellen)
	_name = UI.text("Nichts ausgewählt", 36, 680)
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(_name)
	_stelle = UI.regler(0, 1, 0, func(_w: float) -> void: pass, 0.001)
	_stelle.drag_started.connect(func() -> void: _zieht = true)
	_stelle.drag_ended.connect(func(_g: bool) -> void:
		_zieht = false
		if _ton.stream:
			_ton.seek(_stelle.value * _ton.stream.get_length()))
	r.add_child(_stelle)
	_zeit = UI.text("0:00", 25, 500, UI.LEISE)
	r.add_child(_zeit)
	var z := UI.zeile(30)
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	z.add_child(UI.symbol("zurueck", func() -> void: _starten(_nr - 1), 88))
	_spiel = UI.symbol("play", _umschalten, 116, UI.AKZENT)
	z.add_child(_spiel)
	z.add_child(UI.symbol("vor", func() -> void: _starten(_nr + 1), 88))
	r.add_child(z)
	var l := UI.zeile(18)
	var i := UI.bildflaeche(load("res://icons/z_lautsprecher.svg"))
	i.custom_minimum_size = Vector2(44, 44)
	l.add_child(i)
	l.add_child(UI.regler(0, 1, Einst.hole("lautstaerke"), func(w: float) -> void: Einst.setze("lautstaerke", w)))
	r.add_child(l)
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectSpectrumAnalyzer.new())
	_laden()


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String:
		var i := _titel.find(ziel)
		if i < 0:
			_titel.append(ziel)
			i = _titel.size() - 1
			_auflisten()
		_starten(i)


func _laden() -> void:
	var heim := OS.get_environment("HOME")
	var o := [OS.get_system_dir(OS.SYSTEM_DIR_MUSIC), heim.path_join("Music"), heim.path_join("Musik"), Einst.ordner("Musik")]
	var gesehen := {}
	_titel.clear()
	for p in dateien(o, ["mp3", "ogg", "wav"]):
		if not gesehen.has(p):
			gesehen[p] = true
			_titel.append(p)
	_auflisten()


func _auflisten() -> void:
	UI.leeren(_liste)
	if _titel.is_empty():
		_liste.add_child(leerhinweis("Noch keine Musik", "Schick MP3-, OGG- oder WAV-Dateien vom Handy oder leg sie in den Ordner „Musik“."))
		return
	for i in _titel.size():
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text = _titel[i].get_file().get_basename()
		b.custom_minimum_size.y = 76
		if i == _nr:
			b.add_theme_stylebox_override("normal", UI.box(Color(UI.AKZENT, 0.35), 20, 26))
		b.pressed.connect(func() -> void: _starten(i))
		_liste.add_child(b)


func _starten(i: int) -> void:
	if _titel.is_empty():
		return
	_nr = wrapi(i, 0, _titel.size())
	var p := _titel[_nr]
	var s: AudioStream
	match p.get_extension().to_lower():
		"mp3": s = AudioStreamMP3.load_from_file(p)
		"ogg": s = AudioStreamOggVorbis.load_from_file(p)
		"wav": s = AudioStreamWAV.load_from_file(p)
	if s == null:
		os.hinweis("Musik", "„%s“ lässt sich nicht abspielen." % p.get_file())
		return
	_ton.stream = s
	_ton.play()
	_name.text = p.get_file().get_basename()
	_auflisten()
	Medien.lokal(self)


func _umschalten() -> void:
	if _ton.stream == null:
		_starten(0)
	else:
		_ton.stream_paused = not _ton.stream_paused
		Medien.lokal(self)


## Für Widget und Handmenü, gleiche Felder wie bei fremden Spielern
func medien_stand() -> Dictionary:
	if _ton == null or _ton.stream == null:
		return {}
	var mehrere := _titel.size() > 1
	return {"quelle": "lokal", "id": "lokal", "name": "Musik", "titel": _name.text, "kuenstler": "", "album": "", "bild_url": "", "spur": "", "laeuft": _ton.playing and not _ton.stream_paused,
		"laenge": _ton.stream.get_length(), "stelle": _ton.get_playback_position(), "laut": float(Einst.hole("lautstaerke")), "zufall": null, "schleife": null, "vor": mehrere, "zurueck": mehrere, "springen": true}


func medien_tun(was: String, wert: Variant = null) -> void:
	match was:
		"umschalten": _umschalten()
		"vor": _starten(_nr + 1)
		"zurueck": _starten(_nr - 1)
		"springen": _ton.seek(wert)
		"laut": Einst.setze("lautstaerke", float(wert))


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var laeuft := _ton.playing and not _ton.stream_paused
	rate = 30.0 if laeuft else 5.0
	_spiel.icon = load("res://icons/z_%s.svg" % ("pause" if laeuft else "play"))
	if _ton.stream:
		var l := _ton.stream.get_length()
		var t := _ton.get_playback_position()
		if not _zieht:
			_stelle.set_value_no_signal(t / maxf(l, 0.1))
		_zeit.text = "%s  /  %s" % [UI.zeit(t), UI.zeit(l)]
	var sp := AudioServer.get_bus_effect_instance(0, 0) as AudioEffectSpectrumAnalyzerInstance
	for i in _pegel.size():
		var a := 40.0 * pow(300.0, float(i) / _pegel.size())
		var b := 40.0 * pow(300.0, float(i + 1) / _pegel.size())
		var w := 0.0
		if sp and laeuft:
			w = clampf((60 + linear_to_db(sp.get_magnitude_for_frequency_range(a, b).length())) / 60.0, 0, 1)
		_pegel[i] = maxf(w, _pegel[i] - dt * 1.4)
	_wellen.queue_redraw()


func _malen() -> void:
	var n := _pegel.size()
	var b := _wellen.size.x / n
	for i in n:
		var h := maxf(8, _pegel[i] * _wellen.size.y)
		_wellen.draw_style_box(UI.box(Color(1, 0.55 + 0.3 * i / n, 0.35 + 0.3 * i / n, 0.9), 5), Rect2(i * b + 2, (_wellen.size.y - h) / 2, b - 5, h))
