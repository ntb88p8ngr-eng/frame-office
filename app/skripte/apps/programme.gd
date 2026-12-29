extends AppBasis
## Alle Linux-Programme der Brille: auf dem Monitor, schwebend im Raum oder als Symbol auf der Startseite.

var _liste: VBoxContainer
var _feld: LineEdit


func bauen() -> void:
	_feld = LineEdit.new()
	_feld.placeholder_text = "Suchen"
	_feld.custom_minimum_size.x = 420
	_feld.text_changed.connect(func(_t: String) -> void: _zeigen())
	var v := rahmen("Programme", [_feld, UI.symbol("neu", func() -> void:
		Programme.liste(true)
		_zeigen())])
	v.add_child(umbruch(UI.text("Linux-Programme dieser Brille. Öffne sie hier, lass sie im Raum schweben oder leg sie auf die Startseite.", 27, 430, UI.LEISE)))
	_liste = UI.spalte(12)
	v.add_child(UI.rolle(_liste))
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "programme" and is_visible_in_tree():
			_zeigen())


func gezeigt(_ziel: Variant = null) -> void:
	_zeigen()


func _zeigen() -> void:
	UI.leeren(_liste)
	var s := _feld.text.to_lower()
	var da := Programme.auf_startseite().map(func(x: Dictionary) -> String: return x.id)
	var n := 0
	for e in Programme.liste():
		if s and s not in e.name.to_lower() and s not in e.text.to_lower():
			continue
		n += 1
		if n > 80:
			break
		var k := UI.karte(18, UI.KARTE, 26)
		var z := UI.zeile(20)
		k.add_child(z)
		var i := UI.bildflaeche(Programme.bild(e.symbol))
		i.custom_minimum_size = Vector2(76, 76)
		i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		z.add_child(i)
		var v := UI.spalte(0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		var t := UI.text(e.name, 30, 640)
		t.clip_text = true
		v.add_child(t)
		if e.text:
			var u := UI.text(e.text, 23, 430, UI.LEISE)
			u.clip_text = true
			u.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(u)
		z.add_child(v)
		var drin: bool = e.id in da
		var knoepfe := [
			UI.knopf("Entfernen" if drin else "Zur Startseite", func() -> void:
				if drin:
					Programme.entfernen(e.id)
				else:
					Programme.hinzufuegen(e), false, 25),
			UI.knopf("Schwebend", func() -> void: os.programm(e, true), false, 25),
			UI.knopf("Öffnen", func() -> void: os.programm(e, false), true, 25)]
		for b: Button in knoepfe:
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			z.add_child(b)
		_liste.add_child(k)
	if n == 0:
		_liste.add_child(leerhinweis("Nichts gefunden", "Neue Programme installierst du am einfachsten im Desktop über Discover."))
