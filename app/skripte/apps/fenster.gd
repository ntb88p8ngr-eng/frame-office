extends AppBasis
## Beliebiges Fenster der Brille auf den Monitor holen.

var _seite: VBoxContainer
var _liste: VBoxContainer
var _bild: Betrachter
var _uhr := Timer.new()
var _laedt := false
var _stand := ""


func bauen() -> void:
	_seite = rahmen("Fenster", [UI.knopf("Taskmanager", func() -> void: os.oeffnen("aufgaben"), false, 27), UI.symbol("neu", _laden)])
	_seite.add_child(UI.text("Wähle ein Fenster. Die anderen Programme laufen weiter.", 28, 420, UI.LEISE))
	_liste = UI.spalte(16)
	_seite.add_child(UI.rolle(_liste))
	_uhr.wait_time = 2.0
	_uhr.timeout.connect(_laden)
	add_child(_uhr)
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
				gezeigt("liste"))


func gezeigt(ziel: Variant = null) -> void:
	_bild.hide()
	if ziel is Dictionary:
		os.fenster.verbinden(ziel)
	if os.fenster.laeuft() and (ziel is Dictionary or ziel == null and not os.fenster.eintrag.get("app", {}).get("web")):
		_uhr.stop()
		_seite.get_parent().hide()
		_bild.zeigen()
		return
	_seite.get_parent().show()
	os.leiste_zeigen(true)
	_stand = ""
	_uhr.start()
	_laden()


func verborgen() -> void:
	_uhr.stop()
	_bild.hide()


func _laden() -> void:
	if _laedt:
		return
	_laedt = true
	var status := {}
	var l := await Programme.offene_fenster(status)
	_laedt = false
	if not is_inside_tree() or os.offen != self or _bild.visible:
		return
	var offen := Fenster.schluessel(os.fenster.eintrag)
	l = l.filter(func(e: Dictionary) -> bool: return not e.menue and (e.dialog or e.breite >= 200 and e.hoehe >= 100))
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Fenster.schluessel(a) < Fenster.schluessel(b))
	var neu := str(hash(l)) + offen + str(status.ok)
	if neu == _stand:
		return
	_stand = neu
	UI.leeren(_liste)
	if l.is_empty():
		_liste.add_child(leerhinweis("Keine Fenster offen" if status.ok else "Fensterliste nicht erreichbar", "Starte eine App oder lade die Liste erneut."))
		return
	for f in l:
		var e := Programme.zuordnen(f)
		var aktiv := offen == Fenster.schluessel(e)
		var k := UI.karte(24)
		var z := UI.zeile(24)
		k.add_child(z)
		var app: Dictionary = e.get("app", {})
		var icon: String = {"web:chatgpt": "chatgpt", "web:spotify-web": "spotify", "web:claude": "claude", "web:claude-konto": "claude", "youtube": "youtube"}.get(app.get("id", ""), "")
		var bild := Programme.bild(app.symbol) if app.get("symbol") and not icon else load("res://icons/%s.svg" % (icon if icon else "steamlink" if Fenster.ist_stream(e) else "fenster")) as Texture2D
		var i := UI.bildflaeche(bild)
		i.custom_minimum_size = Vector2(84, 84)
		i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		z.add_child(i)
		var v := UI.spalte(2)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var t := UI.text(e.get("programm", e.titel) + ("  ·  Dialog" if e.dialog else ""), 32, 620)
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		v.add_child(t)
		var u := UI.text("%s  ·  %s  ·  %d × %d" % [e.titel if e.get("programm") else e.klasse, e.display, e.breite, e.hoehe], 25, 420, UI.LEISE)
		u.clip_text = true
		v.add_child(u)
		z.add_child(v)
		var b := UI.knopf("Fortsetzen" if aktiv else "Anzeigen", os.anzeigen.bind(e), aktiv)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
		_liste.add_child(k)
