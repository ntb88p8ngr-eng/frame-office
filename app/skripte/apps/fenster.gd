extends AppBasis
## Beliebiges Fenster der Brille auf den Monitor holen.

var _seite: VBoxContainer
var _liste: VBoxContainer
var _bild: Betrachter


func bauen() -> void:
	_seite = rahmen("Fenster", [UI.symbol("neu", _laden)])
	_seite.add_child(UI.text("Hol ein offenes Programm der Brille auf diesen Bildschirm.", 28, 420, UI.LEISE))
	_liste = UI.spalte(16)
	_seite.add_child(UI.rolle(_liste))
	_bild = Betrachter.new(os)
	_bild.visible = false
	add_child(_bild)
	os.fenster.getrennt.connect(func(grund: String) -> void:
		if _bild.visible:
			_bild.visible = false
			_seite.get_parent().visible = true
			if os.offen == self:
				os.leiste_zeigen(true)
				if grund:
					os.hinweis("Fenster", grund)
				_laden())


func gezeigt(ziel: Variant = null) -> void:
	if ziel is Dictionary:
		os.fenster.verbinden(ziel)
	if os.fenster.laeuft():
		_seite.get_parent().visible = false
		_bild.zeigen()
	else:
		_bild.visible = false
		_seite.get_parent().visible = true
		_laden()


func _laden() -> void:
	var l: Array[Dictionary] = await Fenster.liste()
	UI.leeren(_liste)
	if l.is_empty():
		_liste.add_child(leerhinweis("Keine Fenster offen", "Starte ein Programm in einem anderen Tab und lade neu."))
		return
	for e in l:
		var k := UI.karte(24)
		var z := UI.zeile(24)
		k.add_child(z)
		var i := UI.bildflaeche(load("res://icons/%s.svg" % ("steamlink" if Fenster.ist_stream(e) else "fenster")))
		i.custom_minimum_size = Vector2(84, 84)
		i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		z.add_child(i)
		var v := UI.spalte(2)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var t := UI.text(e.titel, 32, 620)
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		v.add_child(t)
		v.add_child(UI.text("%s  ·  %d × %d" % [e.klasse if e.klasse else "Programm", e.breite, e.hoehe], 25, 420, UI.LEISE))
		z.add_child(v)
		var b := UI.knopf("Anzeigen", func() -> void:
			os.fenster.verbinden(e)
			gezeigt(), true)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
		_liste.add_child(k)
