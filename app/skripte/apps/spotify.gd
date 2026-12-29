extends AppBasis
## Musik steuern: was auf der Brille läuft (MPRIS) und, mit eigener Client-ID, Spotify auf jedem Gerät.

const REITER := [["start", "Start"], ["playlists", "Playlists"], ["suche", "Suche"], ["geraete", "Geräte"]]

var _cover: TextureRect
var _cover_url := "-"
var _titel: Label
var _wer: Label
var _woher: Label
var _stelle: HSlider
var _zeit: Label
var _zeit2: Label
var _tasten := {}
var _laut: HSlider
var _laut_zeile: Control
var _wahl: HBoxContainer
var _zieht := false
var _zieht_laut := false
var _reiter := "start"
var _reiterknoepfe := {}
var _rechts: VBoxContainer
var _lauf := 0
var _uhr := 0.0
var _frage := ""
var _versuch := 0


func bauen() -> void:
	var rand := MarginContainer.new()
	rand.set_anchors_preset(PRESET_FULL_RECT)
	for s: Array in [["left", 64], ["right", 64], ["top", 84], ["bottom", 60]]:
		rand.add_theme_constant_override("margin_" + s[0], s[1])
	add_child(rand)
	var h := paar(40)
	rand.add_child(h)
	var k := UI.karte(36, Color(0.11, 0.20, 0.17, 0.75), 44)
	k.custom_minimum_size = Vector2(760, 900 if os.hochkant else 0)
	h.add_child(k)
	var v := UI.spalte(8)
	k.add_child(v)
	_woher = WidgetBasis.zeile_kurz("", 24, 560, UI.LEISE)
	_woher.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_woher)
	_cover = UI.bildflaeche(load("res://icons/spotify.svg"))
	_cover.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_cover.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_cover)
	_titel = WidgetBasis.zeile_kurz("", 38, 720)
	v.add_child(_titel)
	_wer = WidgetBasis.zeile_kurz("", 28, 480, UI.LEISE)
	v.add_child(_wer)
	_stelle = UI.regler(0, 1, 0, func(_w: float) -> void: pass, 0.001)
	_stelle.drag_started.connect(func() -> void: _zieht = true)
	_stelle.drag_ended.connect(func(_g: bool) -> void:
		_zieht = false
		if Medien.jetzt:
			_tun("springen", _stelle.value * Medien.jetzt.laenge))
	v.add_child(_stelle)
	var zz := UI.zeile(0)
	_zeit = UI.text("0:00", 23, 520, UI.LEISE)
	_zeit.size_flags_horizontal = SIZE_EXPAND_FILL
	_zeit2 = UI.text("0:00", 23, 520, UI.LEISE)
	zz.add_child(_zeit)
	zz.add_child(_zeit2)
	v.add_child(zz)
	var z := UI.zeile(26)
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	for t: Array in [["zufall", "zufall", 72], ["zurueck", "zurueck", 84], ["umschalten", "play", 112], ["vor", "vor", 84], ["schleife", "schleife", 72]]:
		var b := UI.symbol(t[1], func() -> void: _tun(t[0]), t[2], UI.AKZENT if t[0] == "umschalten" else UI.KARTE_HELL)
		_tasten[t[0]] = b
		z.add_child(b)
	v.add_child(z)
	_laut_zeile = UI.zeile(18)
	var i := UI.bildflaeche(load("res://icons/z_lautsprecher.svg"))
	i.custom_minimum_size = Vector2(44, 44)
	_laut_zeile.add_child(i)
	_laut = UI.regler(0, 1, 0.5, func(_w: float) -> void: pass, 0.01)
	_laut.drag_started.connect(func() -> void: _zieht_laut = true)
	_laut.drag_ended.connect(func(_g: bool) -> void:
		_zieht_laut = false
		_tun("laut", _laut.value))
	_laut_zeile.add_child(_laut)
	v.add_child(_laut_zeile)
	_wahl = UI.zeile(12)
	_wahl.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_wahl)
	# rechts
	var r := UI.spalte(22)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	r.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_child(r)
	var kopf := UI.zeile(12)
	for t: Array in REITER:
		var b := UI.knopf(t[1], func() -> void: _zeige(t[0]), false, 28)
		b.custom_minimum_size.y = 72
		_reiterknoepfe[t[0]] = b
		kopf.add_child(UI.dehnen(b))
	r.add_child(kopf)
	_rechts = UI.spalte(16)
	r.add_child(UI.rolle(_rechts))
	Medien.geaendert.connect(_stand)
	Medien.brauche(self)
	Medien.spotify.geaendert.connect(func() -> void:
		if is_visible_in_tree() and (_reiter in ["start"] or _rechts.has_meta("anmelden")):
			_zeige(_reiter))
	Medien.spotify.anmeldung.connect(func(gut: bool, text: String) -> void:
		os.hinweis("Spotify", text)
		if gut:
			os.fenster.trennen("")
			os.oeffnen("spotify")
			for a in await Aufgaben.liste():
				if a.art == "eigen" and String(a.name).begins_with("Spotify-"):
					Aufgaben.beenden(a))
	Obstladen.fortschritt.connect(func(_id: String) -> void:
		if is_visible_in_tree() and _reiter == "start":
			_zeige("start"))
	_stand()


func gezeigt(_ziel: Variant = null) -> void:
	_stand()
	_zeige(_reiter)
	await Obstladen.bestand_laden()
	if is_visible_in_tree() and _reiter == "start":
		_zeige("start")


func _tun(was: String, wert: Variant = null) -> void:
	if Medien.jetzt.is_empty():
		os.hinweis("Spotify", "Gerade läuft nichts. Starte %s einen Player." % ("unten" if os.hochkant else "rechts"))
		return
	var fremd: bool = Medien.jetzt.quelle == "spotify"
	await Medien.tun(was, wert)
	if fremd and Medien.spotify.fehler:
		os.hinweis("Spotify", Medien.spotify.fehler)


func _process(dt: float) -> void:
	_uhr += dt
	if _uhr < 0.25 or not is_visible_in_tree() or Medien.jetzt.is_empty():
		return
	_uhr = 0
	var l: float = Medien.jetzt.laenge
	if not _zieht:
		_stelle.set_value_no_signal(Medien.stelle() / l if l > 0 else 0.0)
	_zeit.text = UI.zeit(_stelle.value * l if _zieht else Medien.stelle())
	_zeit2.text = UI.zeit(l) if l > 0 else ""


func _stand() -> void:
	var j := Medien.jetzt
	_titel.text = (j.titel if j.titel else j.name) if j else "Gerade läuft nichts"
	_wer.text = (" · ".join([j.kuenstler, j.album].filter(func(x: String) -> bool: return x != ""))) if j else "Starte %s einen Player oder verbinde Spotify." % ("unten" if os.hochkant else "rechts")
	_woher.text = Medien.quelle()
	_tasten.umschalten.icon = load("res://icons/z_%s.svg" % ("pause" if j and j.laeuft else "play"))
	_tasten.schleife.icon = load("res://icons/z_%s.svg" % ("schleife_eins" if j and j.schleife == "Track" else "schleife"))
	_stelle.editable = not j.is_empty() and j.springen
	for t: Array in [["zufall", j and j.zufall != null, j and j.zufall == true], ["schleife", j and j.schleife != null, j and j.schleife in ["Track", "Playlist"]], ["vor", j and j.vor, false], ["zurueck", j and j.zurueck, false]]:
		var b: Button = _tasten[t[0]]
		b.disabled = not t[1]
		b.self_modulate = Color(1.5, 0.95, 0.5) if t[2] else Color.WHITE
		b.modulate.a = 1.0 if t[1] else 0.3
	_laut_zeile.visible = not j.is_empty() and j.laut >= 0
	if j and not _zieht_laut:
		_laut.set_value_no_signal(maxf(j.laut, 0))
	UI.leeren(_wahl)
	if Medien.alle.size() > 1:
		for s in Medien.alle.slice(0, 4):
			var b := UI.knopf(s.get("geraet", "") if s.get("geraet") else s.name, func() -> void: Medien.waehlen(s.id), s.id == j.get("id"), 23)
			b.custom_minimum_size.y = 64
			_wahl.add_child(b)
	var u: String = j.bild_url if j else ""
	if u != _cover_url:
		_cover_url = u
		_cover.texture = load("res://icons/spotify.svg" if j.get("quelle") != "lokal" else "res://icons/musik.svg")
		if u:
			Netz.bild(u, 640, func(t: Texture2D) -> void:
				if t and is_instance_valid(self) and _cover_url == u:
					_cover.texture = t)
	if is_visible_in_tree():
		os._bewegt(200)


# ------------------------------------------------------------------ Rechte Seite
func _zeige(n: String) -> void:
	_reiter = n
	_lauf += 1
	for x: String in _reiterknoepfe:
		_reiterknoepfe[x].add_theme_stylebox_override("normal", _knopfbox(Color(UI.AKZENT, 0.4) if x == n else UI.KARTE_HELL))
	UI.leeren(_rechts)
	if _rechts.has_meta("anmelden"):
		_rechts.remove_meta("anmelden")
	if n == "start":
		_start()
	elif not Medien.spotify.verbunden():
		_anmelden()
	else:
		match n:
			"playlists": _playlists()
			"suche": _suche()
			"geraete": _geraete()


func _knopfbox(f: Color) -> StyleBoxFlat:
	var b: StyleBoxFlat = UI.thema().get_stylebox("normal", "Button").duplicate()
	b.bg_color = f
	return b


func _absatz(t: String, g := 25, f := UI.LEISE) -> Label:
	var l := UI.text(t, g, 440, f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


func _weg(titel: String, text: String, knopf: String, tun: Callable, haupt := true) -> void:
	var k := UI.karte(26, UI.KARTE, 30)
	var z := UI.zeile(24)
	k.add_child(z)
	var v := UI.spalte(4)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(UI.text(titel, 32, 680))
	v.add_child(_absatz(text))
	z.add_child(v)
	if knopf:
		var b := UI.knopf(knopf, tun, haupt, 26)
		b.custom_minimum_size = Vector2(190, 72)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
	_rechts.add_child(k)


func _start() -> void:
	var riff := Obstladen.finden("dev.diegovsky.Riff")
	var chrome := Obstladen.finden("com.google.Chrome")
	var web := Obstladen.finden("spotify-web")
	_weg("Riff", "Spotify-Client für Linux, läuft auf dem Prozessor der Brille. Braucht Premium. Inoffizielles Programm.", _knopftext(riff), _holen_oder_oeffnen.bind(riff))
	var mit_chrome := Obstladen.ist_da(chrome) or Programme.liste().any(func(p: Dictionary) -> bool: return p.id in ["google-chrome.desktop", "com.google.Chrome.desktop"])
	_weg("Web-Player", "open.spotify.com als eigenes Fenster in Google Chrome. Geht auch ohne Premium." + ("" if mit_chrome else " Chrome fehlt noch. Chromium bringt den nötigen Kopierschutz auf ARM64 nicht mit."),
		"Öffnen" if mit_chrome else _knopftext(chrome), func() -> void:
			if mit_chrome:
				os.programm(Obstladen.starter(web), false)
			else:
				_holen_oder_oeffnen(chrome))
	if Medien.spotify.verbunden():
		_weg("Fernsteuern ist an", "Du siehst und steuerst hier Spotify auf Handy, PC und Lautsprechern.", "Trennen", Medien.spotify.trennen, false)
	else:
		_weg("Handy, PC und Lautsprecher steuern", "Dafür verbindest du dein Spotify-Konto über eine eigene Client-ID. Dauert ein paar Minuten, danach kommen Playlists, Suche und Geräte dazu.", "Einrichten", func() -> void: _zeige("geraete"))
	_rechts.add_child(_absatz("Das offizielle Spotify-Programm gibt es für Linux nur für x86-64, auf der Brille läuft es nicht. Alles, was hier Musik spielt, erkennt die App ohne Anmeldung.", 23))


func _knopftext(e: Dictionary) -> String:
	var a: Dictionary = Obstladen.auftraege.get(e.id, {})
	if a.get("stand", "") in ["wartet", "laeuft"]:
		return "%d %%" % roundi(a.anteil * 100)
	return "Öffnen" if Obstladen.ist_da(e) else "Holen"


func _holen_oder_oeffnen(e: Dictionary) -> void:
	if Obstladen.auftraege.get(e.id, {}).get("stand", "") in ["wartet", "laeuft"]:
		os.oeffnen("fruitbasket", e.id)
	elif Obstladen.ist_da(e):
		os.programm(Obstladen.starter(e), false)
	else:
		Obstladen.auftrag(e)
		_zeige("start")


func _anmelden() -> void:
	_rechts.set_meta("anmelden", true)
	var s := Medien.spotify
	_rechts.add_child(UI.text("Spotify verbinden", 38, 700))
	_rechts.add_child(_absatz("Spotify verlangt dafür eine eigene Client-ID. Sie ist kostenlos, dein Konto braucht aber Premium."))
	var schritte := [
		["1", "Öffne das Spotify-Dashboard, melde dich an und tippe auf „Create app“. Name und Beschreibung sind egal.", "Öffnen", func() -> void: _im_browser("https://developer.spotify.com/dashboard", "Spotify-Dashboard")],
		["2", "Trag als Redirect URI genau das ein und wähle „Web API“:\n" + SpotifyDienst.rueckweg(), "Kopieren", func() -> void:
			Zwischenablage.setzen(SpotifyDienst.rueckweg())
			os.hinweis("Kopiert", SpotifyDienst.rueckweg())],
		["3", "Kopiere die Client ID aus den Einstellungen deiner App und füg sie hier ein.", "", Callable()]]
	for w: Array in schritte:
		var k := UI.karte(22, UI.KARTE, 28)
		var z := UI.zeile(22)
		k.add_child(z)
		var n := UI.text(w[0], 34, 760, UI.AKZENT)
		n.custom_minimum_size.x = 34
		z.add_child(n)
		z.add_child(_absatz(w[1], 25, UI.TEXT))
		if w[2]:
			var b := UI.knopf(w[2], w[3], false, 25)
			b.custom_minimum_size = Vector2(170, 68)
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			z.add_child(b)
		_rechts.add_child(k)
	var h := UI.zeile(14)
	var f := LineEdit.new()
	f.placeholder_text = "Client ID (32 Zeichen)"
	f.text = s.client_id()
	f.custom_minimum_size.y = 72
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(f)
	h.add_child(UI.knopf("Einfügen", func() -> void: f.text = (await Zwischenablage.holen()).strip_edges().left(64), false, 26))
	h.add_child(UI.knopf("Verbinden", func() -> void: _verbinden(f.text), true, 26))
	f.text_submitted.connect(_verbinden)
	_rechts.add_child(h)
	_rechts.add_child(_absatz("Die Client-ID und die Anmeldung bleiben auf dieser Brille, in einer Datei, die nur du lesen darfst.", 23))


func _verbinden(t: String) -> void:
	var s := Medien.spotify
	if not SpotifyDienst.id_gueltig(t):
		os.hinweis("Spotify", "Das ist keine Client-ID. Sie hat 32 Zeichen, nur Ziffern und die Buchstaben a bis f.")
		return
	get_viewport().gui_release_focus()
	if t.strip_edges() != s.client_id():
		s.setze_client_id(t)
	var u := s.anmelden()
	if u.is_empty():
		os.hinweis("Spotify", "Der Anschluss %d ist belegt. Starte Frame Office neu und versuch es nochmal." % SpotifyDienst.PORT)
		return
	os.hinweis("Spotify", "Melde dich im Browserfenster an und bestätige den Zugriff.")
	_versuch += 1
	_im_browser(u, "Spotify-Anmeldung %d" % _versuch)


## Gleiches Profil für alle Schritte, damit man sich nur einmal anmeldet. Der Name ist je Versuch neu,
## sonst käme das alte Fenster wieder.
func _im_browser(u: String, name_: String) -> void:
	os.programm({"id": "web:spotify-konto", "name": name_, "befehl": "", "symbol": "kachel:welt:3f78c9", "terminal": false, "web": u}, false)


func _laden(t := "Lade …") -> Label:
	var w := _absatz(t)
	_rechts.add_child(w)
	return w


## true, wenn die Seite inzwischen gewechselt hat oder ein Fehler gezeigt wurde
func _abbruch(lauf: int, w: Label, leer: bool, satz: String) -> bool:
	if lauf != _lauf:
		return true
	w.queue_free()
	if leer:
		_rechts.add_child(_absatz(Medien.spotify.fehler if Medien.spotify.fehler else satz, 27))
	return leer


func _reihe(s: Dictionary) -> Control:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.y = 96
	b.pressed.connect(func() -> void:
		if await Medien.spotify.spielen(s.uri):
			await get_tree().create_timer(0.8).timeout
			await Medien.spotify.stand_holen()
			Medien.waehlen("spotify")
			Medien.abfragen()
		else:
			os.hinweis("Spotify", Medien.spotify.fehler))
	var z := UI.zeile(20)
	z.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z.offset_left = 14
	z.offset_right = -20
	z.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(z)
	var i := Netz.bildfeld(s.bild_url, 160, load("res://icons/spotify.svg"))
	i.custom_minimum_size = Vector2(72, 72)
	i.size_flags_vertical = SIZE_SHRINK_CENTER
	z.add_child(i)
	var v := UI.spalte(0)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(WidgetBasis.zeile_kurz(s.titel, 28, 620))
	v.add_child(WidgetBasis.zeile_kurz(s.kuenstler, 23, 440, UI.LEISE))
	z.add_child(v)
	if s.laenge > 0:
		z.add_child(UI.text(UI.zeit(s.laenge), 24, 500, UI.LEISE))
	return b


func _playlists() -> void:
	var lauf := _lauf
	var w := _laden()
	var l := await Medien.spotify.playlists()
	if _abbruch(lauf, w, l.is_empty(), "Du hast noch keine Playlists."):
		return
	for s in l:
		_rechts.add_child(_reihe(s))


func _suche() -> void:
	var h := UI.zeile(14)
	var f := LineEdit.new()
	f.placeholder_text = "Titel, Album oder Playlist"
	f.text = _frage
	f.custom_minimum_size.y = 72
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(f)
	var los := func(_t := "") -> void:
		_frage = f.text.strip_edges()
		get_viewport().gui_release_focus()
		_zeige("suche")
	f.text_submitted.connect(los)
	h.add_child(UI.knopf("Suchen", los, true, 26))
	_rechts.add_child(h)
	if _frage.is_empty():
		return
	var lauf := _lauf
	var w := _laden("Suche …")
	var e := await Medien.spotify.suche(_frage)
	if _abbruch(lauf, w, e.values().all(func(x: Array) -> bool: return x.is_empty()), "Nichts gefunden."):
		return
	for a: Array in [["tracks", "Titel"], ["albums", "Alben"], ["playlists", "Playlists"]]:
		if e.get(a[0]):
			_rechts.add_child(UI.text(a[1], 30, 680))
			for s: Dictionary in e[a[0]].slice(0, 6):
				_rechts.add_child(_reihe(s))


func _geraete() -> void:
	var lauf := _lauf
	var w := _laden()
	var l := await Medien.spotify.geraete()
	if _abbruch(lauf, w, l.is_empty(), "Kein Gerät gefunden. Öffne Spotify auf dem Handy, dem PC oder starte Riff."):
		return
	for g: Dictionary in l:
		var an: bool = g.get("is_active") == true
		_weg(str(g.get("name", "Gerät")), {"Computer": "Computer", "Smartphone": "Handy", "Speaker": "Lautsprecher", "TV": "Fernseher"}.get(g.get("type"), str(g.get("type", ""))) + (" · spielt hier" if an else ""), "" if an else "Hier spielen", func() -> void:
			if not await Medien.spotify.geraet_waehlen(g.id):
				os.hinweis("Spotify", Medien.spotify.fehler)
			await get_tree().create_timer(0.9).timeout
			await Medien.spotify.stand_holen()
			Medien.abfragen()
			if _reiter == "geraete" and is_visible_in_tree():
				_zeige("geraete"))
