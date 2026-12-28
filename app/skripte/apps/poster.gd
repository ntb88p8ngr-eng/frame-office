extends AppBasis
## Poster gestalten und aufhängen: eigenes Bild oder Vorlage, Text, Farben, Format, Rahmen. Bilder kommen aus den Ordnern der Brille, vom Handy oder von einer Adresse.

const FARBEN := ["ff8533", "f25f5c", "e0608a", "8a5cf6", "2b1b4d", "2463eb", "0f3d5e", "17a398", "3f8f4f", "f2c14e", "fff4e4", "d9d4c7", "6b6f7a", "101218"]

var _d := PosterBlatt.STANDARD.duplicate()
var _nr := -1                       ## Nummer in der Liste, wenn ein hängendes Poster geändert wird
var _blatt: PosterBlatt
var _rahmen: Panel
var _platz: Control
var _rechts: VBoxContainer
var _rolle: ScrollContainer
var _reiter := "bild"
var _koepfe: HBoxContainer
var _tun: HBoxContainer
var _hoch: Hochladen
var _status: Label
var _netz: HTTPRequest
var _lauf := 0


func _wand() -> PosterWand:
	return PosterWand.jetzt


func bauen() -> void:
	rate = 3.0
	var v := rahmen("Poster")
	var z := UI.zeile(48)
	z.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(z)
	var links := UI.spalte(20)
	links.custom_minimum_size.x = 640
	z.add_child(links)
	_platz = Control.new()
	_platz.size_flags_vertical = SIZE_EXPAND_FILL
	_platz.resized.connect(_vorschau)
	links.add_child(_platz)
	_rahmen = Panel.new()
	_platz.add_child(_rahmen)
	_blatt = PosterBlatt.new(1200)
	_platz.add_child(_blatt)
	_tun = UI.zeile(12)
	links.add_child(_tun)
	var r := UI.spalte(18)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(r)
	_koepfe = UI.zeile(10)
	r.add_child(_koepfe)
	_rechts = UI.spalte(18)
	_rolle = UI.rolle(_rechts)
	r.add_child(_rolle)
	_hoch = Hochladen.new()
	add_child(_hoch)
	_hoch.angekommen.connect(func(p: String) -> void:
		_setze({"pfad": p, "format": "original" if _d.pfad == "" else _d.format})
		if _reiter == "bild":
			_zeigen("bild"))
	_netz = HTTPRequest.new()
	_netz.use_threads = true
	_netz.body_size_limit = Hochladen.GROESSTES
	_netz.timeout = 40
	add_child(_netz)
	_zeigen("bild")


func gezeigt(ziel: Variant = null) -> void:
	if ziel is int and _wand() and ziel >= 0 and ziel < _wand().stuecke.size():
		_nr = ziel
		_d = _wand().stuecke[ziel].d.duplicate()
		_zeigen("bild")
	elif ziel is String and ziel:
		_nr = -1
		_d = PosterBlatt.normal({"pfad": ziel, "format": "original"})
		_zeigen("format")
	_setze({})


func verborgen() -> void:
	_hoch.stoppen()


func _setze(e: Dictionary) -> void:
	_d.merge(e, true)
	_d = PosterBlatt.normal(_d)
	_blatt.zeige(_d)
	_vorschau()
	UI.leeren(_tun)
	if _nr >= 0:
		_tun.add_child(UI.knopf("Übernehmen", func() -> void:
			_wand().aendern(_wand().stuecke[_nr], _d)
			os.hinweis("Poster geändert", ""), true, 30))
		_tun.add_child(UI.knopf("Als neues aufhängen", _haengen, false, 27))
	else:
		_tun.add_child(UI.knopf("Im Raum aufhängen", _haengen, true, 32))
	_tun.add_child(UI.knopf("Neu", func() -> void:
		_nr = -1
		_d = PosterBlatt.STANDARD.duplicate()
		_zeigen("bild")
		_setze({}), false, 27))


func _haengen() -> void:
	_nr = -1
	_wand().neu(_d)
	_setze({})


## Plakat so groß wie möglich in die Vorschau, mit Rahmen
func _vorschau() -> void:
	if _blatt == null or _platz.size.x < 10:
		return
	var v := PosterBlatt.verhaeltnis(_d, _blatt.bild())
	var art: Array = PosterWand.RAHMEN[1]
	for r: Array in PosterWand.RAHMEN:
		if r[0] == _d.rahmen:
			art = r
	var g := _platz.size - Vector2(80, 60)
	var m := Vector2(g.x, g.x / v) if g.x / v <= g.y else Vector2(g.y * v, g.y)
	_blatt.size = m
	_blatt.position = (_platz.size - m) / 2
	var b: float = art[3] / 0.7 * minf(m.x, m.y)
	_rahmen.position = _blatt.position - Vector2(b, b)
	_rahmen.size = m + Vector2(b, b) * 2
	var s := UI.box((art[2] as Color).lightened(0.12), 3)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 26
	s.shadow_offset = Vector2(0, 12)
	_rahmen.add_theme_stylebox_override("panel", s)


# ------------------------------------------------------------------ Bereiche
func _zeigen(r: String) -> void:
	_reiter = r
	_lauf += 1
	if r != "bild":
		_hoch.stoppen()
	UI.leeren(_koepfe)
	for a: Array in [["bild", "Bild"], ["text", "Text"], ["format", "Format und Rahmen"], ["liste", "Meine Poster"]]:
		_koepfe.add_child(UI.knopf(a[1], func() -> void: _zeigen(a[0]), a[0] == r, 27))
	UI.leeren(_rechts)
	_rolle.scroll_vertical = 0
	call("_" + r)


func _ueberschrift(t: String) -> void:
	_rechts.add_child(UI.text(t, 27, 640, UI.LEISE))


func _reihe(eintraege: Array, schluessel: String, spalten := 4) -> void:
	var g := GridContainer.new()
	g.columns = spalten
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for e: Array in eintraege:
		var b := UI.knopf(e[1], func() -> void:
			_setze({schluessel: e[0]})
			_behalten(), _d[schluessel] == e[0], 25)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 68
		g.add_child(b)
	_rechts.add_child(g)


## Bereich neu zeigen, ohne nach oben zu springen
func _behalten() -> void:
	var wo := _rolle.scroll_vertical
	_zeigen(_reiter)
	await get_tree().process_frame
	await get_tree().process_frame
	_rolle.scroll_vertical = wo


func _farben(name_: String, schluessel: String) -> void:
	var z := UI.zeile(8)
	var l := UI.text(name_, 27, 500)
	l.custom_minimum_size.x = 160
	z.add_child(l)
	for c: String in FARBEN:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(52, 52)
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, UI.box(Color(c), 26, 0, Color.WHITE if _d[schluessel] == c else Color(1, 1, 1, 0.12)))
		b.pressed.connect(func() -> void:
			_setze({schluessel: c})
			_behalten())
		z.add_child(b)
	_rechts.add_child(z)


func _schalter(name_: String, schluessel: String) -> void:
	var z := UI.zeile(20)
	z.add_child(UI.dehnen(UI.text(name_, 28, 500)))
	z.add_child(UI.schalter(_d[schluessel], func(w: bool) -> void: _setze({schluessel: w})))
	_rechts.add_child(z)


func _regler(name_: String, schluessel: String, von: float, bis: float, einheit: String) -> void:
	var z := UI.zeile(20)
	var l := UI.text(name_, 28, 500)
	l.custom_minimum_size.x = 160
	z.add_child(l)
	var w := UI.text(einheit % _d[schluessel], 26, 520, UI.LEISE)
	w.custom_minimum_size.x = 110
	var r := UI.regler(von, bis, _d[schluessel], func(x: float) -> void:
		_setze({schluessel: x})
		w.text = einheit % x)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(r)
	z.add_child(w)
	_rechts.add_child(z)


func _bild() -> void:
	_ueberschrift("Hochladen vom Handy oder PC")
	var k := UI.karte(22, UI.KARTE, 26)
	_rechts.add_child(k)
	var v := UI.spalte(12)
	k.add_child(v)
	if _hoch.port:
		var a := _hoch.adressen()
		v.add_child(UI.text("Öffne im selben WLAN:" if a else "Kein WLAN gefunden. Verbinde die Brille und versuch es nochmal.", 26, 480))
		for x in a.slice(0, 2):
			v.add_child(UI.text(x, 40, 720, UI.AKZENT))
		v.add_child(UI.text("Zahl: " + _hoch.zahl, 40, 720))
		v.add_child(UI.knopf("Fertig", func() -> void:
			_hoch.stoppen()
			_behalten(), false, 25))
	else:
		var z := UI.zeile(12)
		v.add_child(z)
		z.add_child(UI.knopf("Bilder senden lassen", func() -> void:
			if not _hoch.starten():
				os.hinweis("Hochladen geht gerade nicht", "Kein freier Anschluss gefunden.")
			_behalten(), true, 26))
		var e := LineEdit.new()
		e.placeholder_text = "oder Bildadresse (https://…)"
		e.size_flags_horizontal = SIZE_EXPAND_FILL
		e.text_submitted.connect(_laden)
		z.add_child(e)
		z.add_child(UI.knopf("Holen", func() -> void: _laden(e.text), false, 26))
	_status = UI.text("", 24, 450, UI.LEISE)
	v.add_child(_status)
	_ueberschrift("Vorlagen")
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 12)
	_rechts.add_child(g)
	for a: Array in PosterBlatt.VORLAGEN:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(112, 158)
		var an: bool = _d.pfad == "" and _d.vorlage == a[0]
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, UI.box(Color(1, 1, 1, 0.06), 10, 0, UI.AKZENT if an else Color(1, 1, 1, 0.10)))
		b.tooltip_text = a[1]
		var p := PosterBlatt.new(64)
		p.position = Vector2(6, 6)
		p.size = Vector2(100, 146)
		b.add_child(p)
		p.zeige({"vorlage": a[0], "farbe1": _d.farbe1, "farbe2": _d.farbe2})
		b.pressed.connect(func() -> void:
			_setze({"vorlage": a[0], "pfad": "", "format": "hoch" if _d.format == "original" else _d.format})
			_behalten())
		g.add_child(b)
	_farben("Farbe 1", "farbe1")
	_farben("Farbe 2", "farbe2")
	_ueberschrift("Bilder auf der Brille")
	_bilder()


func _bilder() -> void:
	var heim := OS.get_environment("HOME")
	var orte := [Hochladen.ordner(), heim.path_join("FrameOffice"), OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), heim.path_join("Pictures"), heim.path_join("Bilder"), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), Einst.ordner("Zeichnungen")]
	var l := []
	for p in dateien(orte, ["png", "jpg", "jpeg", "webp"], 4, 400):
		if p not in l:
			l.append(p)
	for p in dateien([heim.path_join(".local/share/Steam/userdata")], ["jpg", "png"], 6, 200):
		if "/760/" in p and "/thumbnails/" not in p:
			l.append(p)
	if l.is_empty():
		_rechts.add_child(UI.text("Noch keine. Lade welche hoch oder mach im Büro ein Foto.", 25, 430, UI.LEISE))
		return
	l.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	_rechts.add_child(g)
	for p: String in l.slice(0, 120):
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(196, 140)
		b.clip_contents = true
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, UI.box(Color(1, 1, 1, {"normal": 0.06, "hover": 0.2, "pressed": 0.3}[s]), 12, 0, UI.AKZENT if _d.pfad == p else Color(0, 0, 0, 0)))
		var f := BildFeld.new(300, true)
		f.position = Vector2(5, 5)
		f.size = Vector2(186, 130)
		b.add_child(f)
		f.zeige(p)
		b.pressed.connect(func() -> void:
			_setze({"pfad": p, "format": "original" if _d.pfad == "" else _d.format})
			_nach_laden()
			_behalten())
		g.add_child(b)


## Das Seitenverhältnis steht erst fest, wenn das Bild gelesen ist
func _nach_laden() -> void:
	for i in 120:
		await get_tree().process_frame
		if _blatt.bild():
			_vorschau()
			return


func _laden(adresse: String) -> void:
	adresse = adresse.strip_edges()
	if not adresse.begins_with("https://") or adresse.length() > 2000:
		_status.text = "Die Adresse muss mit https:// anfangen."
		return
	if _netz.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	_status.text = "Lädt …"
	if _netz.request(adresse) != OK:
		_status.text = "Diese Adresse geht nicht."
		return
	var e: Array = await _netz.request_completed
	var p := Hochladen.sichern(e[3], adresse.get_slice("?", 0).get_file().uri_decode()) if e[0] == HTTPRequest.RESULT_SUCCESS and e[1] == 200 else ""
	if p:
		_setze({"pfad": p, "format": "original"})
		_nach_laden()
		if _reiter == "bild":
			_behalten()
	elif is_instance_valid(_status):
		_status.text = "Dort liegt kein Bild, das ich lesen kann."


func _text() -> void:
	for a: Array in [["titel", "Titel", 80], ["text", "Kleiner Text", 240]]:
		_ueberschrift(a[1])
		var e := LineEdit.new()
		e.text = _d[a[0]]
		e.max_length = a[2]
		e.placeholder_text = a[1]
		e.text_changed.connect(func(t: String) -> void: _setze({a[0]: t}))
		_rechts.add_child(e)
	_ueberschrift("Platz")
	_reihe([["oben", "Oben"], ["mitte", "Mitte"], ["unten", "Unten"]], "ort", 3)
	_regler("Schriftgröße", "schriftmass", 0.4, 2.0, "%.1f")
	_farben("Schriftfarbe", "schrift")


func _format() -> void:
	_ueberschrift("Format")
	_reihe(PosterBlatt.FORMATE, "format")
	_schalter("Bild füllt das ganze Plakat", "fuellen")
	_schalter("Weißer Rand", "rand")
	_ueberschrift("Rahmen")
	_reihe(PosterWand.RAHMEN, "rahmen")
	_ueberschrift("Bildwirkung")
	_reihe(PosterBlatt.FILTER, "filter", 3)
	_schalter("Leuchtkasten, auch bei Licht aus zu sehen", "leuchtet")
	_regler("Breite", "breite", 0.1, 3.0, "%.2f m")


func _liste() -> void:
	var l := _wand().stuecke
	if l.is_empty():
		_rechts.add_child(UI.text("Hier hängt noch nichts.", 28, 450, UI.LEISE))
	for i in l.size():
		var s := l[i]
		var k := UI.karte(16, UI.KARTE, 22)
		_rechts.add_child(k)
		var z := UI.zeile(16)
		k.add_child(z)
		var p := PosterBlatt.new(200)
		p.custom_minimum_size = Vector2(86, 110)
		p.zeige(s.d)
		z.add_child(p)
		var v := UI.spalte(2)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.size_flags_vertical = SIZE_SHRINK_CENTER
		var t: String = s.d.titel if s.d.titel else String(s.d.pfad).get_file() if s.d.pfad else "Vorlage"
		var n := UI.text(t, 29, 620)
		n.clip_text = true
		v.add_child(n)
		v.add_child(UI.text("%s, %.2f m" % [Grundriss.NAMEN.get(s.d.raum, "Büro"), s.d.breite], 24, 450, UI.LEISE))
		z.add_child(v)
		for a: Array in [["Ändern", func() -> void: gezeigt(i)], ["Umhängen", func() -> void: _wand().umhaengen(s)], ["Kopie", func() -> void: _wand().neu(s.d)], ["Abnehmen", func() -> void:
				_nr = -1
				_wand().abnehmen(s)
				_behalten()]]:
			var b := UI.knopf(a[0], a[1], false, 24)
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			z.add_child(b)
