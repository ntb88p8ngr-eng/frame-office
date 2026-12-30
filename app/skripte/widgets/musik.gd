extends WidgetBasis
## Was gerade spielt, mit Tasten: eigene Musik, jedes Programm auf der Brille einschließlich Spotify Web.

var _cover: TextureRect
var _titel: Label
var _wer: Label
var _woher: Label
var _spiel: Button
var _vor: Button
var _zurueck: Button
var _balken: Control
var _leer: Label
var _cover_url := ""


func bauen() -> void:
	flaeche(Color(0.42, 0.09, 0.20, 0.72), 22)
	var ecke := 84 if klein() else 169 if not gross() else 200
	_cover = UI.bildflaeche(load("res://icons/musik.svg"))
	_cover.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cover.custom_minimum_size = Vector2(ecke, ecke)
	_cover.size_flags_vertical = SIZE_SHRINK_CENTER
	_cover.size_flags_horizontal = SIZE_SHRINK_CENTER
	_titel = zeile_kurz("", 24 if klein() else 29, 680)
	_wer = zeile_kurz("", 21 if klein() else 24, 480, HELL)
	_woher = zeile_kurz("", 21, 520, Color(1, 1, 1, 0.5))
	_zurueck = UI.symbol("zurueck", Medien.tun.bind("zurueck"), 64)
	_spiel = UI.symbol("play", _umschalten, 72, UI.AKZENT)
	_vor = UI.symbol("vor", Medien.tun.bind("vor"), 64)
	_balken = Control.new()
	_balken.custom_minimum_size = Vector2(0, 8)
	_balken.mouse_filter = MOUSE_FILTER_IGNORE
	_balken.draw.connect(func() -> void:
		if Medien.jetzt and Medien.jetzt.laenge > 0:
			var r := Rect2(Vector2.ZERO, _balken.size)
			_balken.draw_style_box(UI.box(Color(1, 1, 1, 0.2), 4), r)
			r.size.x *= clampf(Medien.stelle() / Medien.jetzt.laenge, 0, 1)
			if r.size.x >= 8:
				_balken.draw_style_box(UI.box(Color(1, 1, 1, 0.85), 4), r))
	if klein():
		var v := UI.spalte(4)
		add_child(v)
		var z := UI.zeile(12)
		z.add_child(_cover)
		z.add_child(dehner())
		_spiel.size_flags_horizontal = SIZE_SHRINK_END | SIZE_EXPAND
		z.add_child(_spiel)
		v.add_child(z)
		v.add_child(dehner())
		v.add_child(_titel)
		v.add_child(_wer)
	else:
		var h: BoxContainer = UI.spalte(8) if gross() else UI.zeile(22)
		add_child(h)
		h.add_child(_cover)
		var v := UI.spalte(2)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.size_flags_vertical = SIZE_EXPAND_FILL
		h.add_child(v)
		if gross():
			v.add_child(_woher)
		v.add_child(_titel)
		v.add_child(_wer)
		v.add_child(dehner())
		v.add_child(_balken)
		v.add_child(dehner())
		var z := UI.zeile(16)
		z.alignment = BoxContainer.ALIGNMENT_CENTER
		for k: Button in [_zurueck, _spiel, _vor]:
			z.add_child(k)
		v.add_child(z)
	if probe:
		return
	Medien.geaendert.connect(_zeigen)
	Medien.brauche(self)
	_zeigen()


func _umschalten() -> void:
	if Medien.jetzt:
		Medien.tun("umschalten")
	else:
		os.oeffnen("musik")


func oeffnet() -> Array:
	if not Medien.jetzt or Medien.jetzt.quelle == "lokal":
		return ["musik"]
	return ["spotify"] if "spotify" in String(Medien.jetzt.name).to_lower() else ["fenster", "liste"]


func takt(_s: int) -> void:
	if Medien.jetzt and Medien.jetzt.laeuft:
		_balken.queue_redraw()


func _zeigen() -> void:
	var j := Medien.jetzt
	_titel.text = (j.titel if j.titel else j.name) if j else "Keine Musik"
	_wer.text = (j.kuenstler if j.kuenstler else Medien.quelle()) if j else "Antippen zum Auswählen"
	_woher.text = Medien.quelle()
	_spiel.icon = load("res://icons/z_%s.svg" % ("pause" if j and j.laeuft else "play"))
	for k: Array in [[_vor, "vor"], [_zurueck, "zurueck"]]:
		k[0].disabled = not j or not j[k[1]]
		k[0].modulate.a = 0.35 if k[0].disabled else 1.0
	_balken.queue_redraw()
	var u: String = j.bild_url if j else ""
	if u != _cover_url:
		_cover_url = u
		_cover.texture = load("res://icons/musik.svg")
		if u:
			Netz.bild(u, 512, func(t: Texture2D) -> void:
				if t and is_instance_valid(self) and _cover_url == u:
					_cover.texture = t
					os._bewegt(200))
