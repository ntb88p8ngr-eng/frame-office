class_name SchwebeTastatur
extends Schirm
## Schwebende Tastatur wie bei SteamVR: frei verschiebbar, mit beiden Händen gleichzeitig zu tippen, per Strahl oder Finger.
## Schreibt in den Bildschirm, den man zuletzt benutzt hat, egal ob Chef-OS oder Linux-Programm. Weitere Seiten: TV-Fernbedienung,
## Text vom Handy holen, Spracherkenner laden. Oben rechts: diktieren, einfügen, vom Handy senden.

const FLAECHE := Vector2i(1560, 640)
const OBEN := 92.0
const RAND := 14.0
const LUFT := 8.0

static var jetzt: SchwebeTastatur
var spieler: Spieler
var ziel := Callable()              ## liefert den Bildschirm, der die Tasten bekommt
var von_selbst := false             ## durch ein Textfeld geöffnet, geht mit ihm wieder zu
var folgt := true                   ## kommt mit, wenn man den Platz wechselt
var seite := "tasten"
var _malen: Control
var _links := 0.0                       ## Ende der linken Tasten oben
var _tasten: Array[Dictionary] = []     ## {"r": Rect2, "t": Taste oder {}, "tun": Callable, "text"}
var _unten := {}                        ## Nummer -> [seit, nächste Wiederholung, Ereignis-Zeichen]
var _finger: Array = []                 ## [Punkt, Zeit]
var _haftet := {}                       ## Keycode -> 1 einmal, 2 dauerhaft
var _fest := false
var _tot := ""
var _groesse := 1.0
var _greift := {}
var _gepackt: Node3D
var _griff: Transform3D
var _ort := Vector3.ZERO
var _fn := false
var empfang: Empfang
var _wohin := Callable()            ## bekommt den Text vom Handy; ohne Angabe das Feld, in das man gerade tippt
var _wohin_dateien := Callable()
var _da := []                       ## was in dieser Runde schon angekommen ist, das Neueste zuerst
var _hinweis := ""
var _hinweis_bis := 0
var _sekunde := 0.0


func _init(s: Spieler = null) -> void:
	super(FLAECHE, Vector2(0.78, 0.32))
	spieler = s
	mehrere_zeiger = true
	nimmt_tasten = false
	jetzt = self


func _ready() -> void:
	super()
	if _spiegelquad:
		_spiegelquad.queue_free()
		_spiegelquad = null
	rate = func() -> float: return 1.0
	_malen = Control.new()
	_malen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_malen.draw.connect(_zeichnen)
	ansicht.add_child(_malen)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "tastatur_layout":
			_bauen())
	empfang = Empfang.new()
	add_child(empfang)
	empfang.angekommen.connect(_angekommen)
	empfang.dateien_da.connect(_dateien_da)
	empfang.geaendert.connect(func() -> void:
		if seite == "handy":
			_bauen())
	Sprache.zustand.connect(func(_z: String) -> void:
		if seite == "sprache" and Sprache.offline():
			seite = "tasten"
			sagen("Bereit. Tippe aufs Mikrofon und sprich.")
		if visible:
			_bauen())
	_bauen()
	visible = false


# ------------------------------------------------------------------ Aufbau
func _bauen() -> void:
	_tasten.clear()
	_unten.clear()
	var x: Array[float] = [RAND]            # als Liste, damit die Funktion darin weiterzählen kann
	var oben := func(text: String, breite: float, tun: Callable, an := false) -> void:
		_tasten.append({"r": Rect2(x[0], RAND, breite, OBEN - 24), "t": {}, "tun": tun, "text": text, "an": an})
		x[0] += breite + LUFT
	oben.call("Verschieben", 196.0, _greifen, true)
	oben.call("−", 76.0, func() -> void: _groesser(1 / 1.12))
	oben.call("+", 76.0, func() -> void: _groesser(1.12))
	oben.call(Tastenlayout.NAMEN[Tastenlayout.aktuell()], 150.0, _naechstes_layout)
	oben.call("F1–F12", 120.0, func() -> void:
		_fn = not _fn
		_bauen(), _fn)
	oben.call("Fernbedienung" if seite == "tasten" else "Tasten", 214.0, func() -> void: _zu_seite("fern" if seite == "tasten" else "tasten"))
	oben.call("Kommt mit" if folgt else "Bleibt hier", 160.0, func() -> void:
		folgt = not folgt
		_bauen(), folgt)
	_links = x[0] - LUFT
	x[0] = FLAECHE.x - RAND - 90 - 3 * (96 + LUFT)
	for a: Array in [["mikro", _sprechen, Sprache.nimmt_auf() and Sprache.besitzer == self], ["einfuegen", _einfuegen, false], ["handy", func() -> void: empfangen(), seite == "handy"]]:
		oben.call("", 96.0, a[1], a[2])
		_tasten[-1]["symbol"] = load("res://icons/z_%s.svg" % a[0])
	_tasten.append({"r": Rect2(FLAECHE.x - RAND - 90, RAND, 90, OBEN - 24), "t": {}, "tun": zu, "text": "✕", "an": false})
	if seite == "fern":
		_fern_bauen()
	elif seite == "handy":
		_tasten.append({"r": Rect2(RAND + 20, FLAECHE.y - 108, 300, 84), "t": {}, "tun": func() -> void: _zu_seite("tasten"), "text": "Fertig", "an": true})
		if not empfang.warten():
			_tasten.append({"r": Rect2(RAND + 340, FLAECHE.y - 108, 300, 84), "t": {}, "tun": func() -> void: empfang.an(), "text": "Nochmal", "an": false})
		elif _da:
			_tasten.append({"r": Rect2(RAND + 340, FLAECHE.y - 108, 300, 84), "t": {}, "tun": func() -> void: Ankunft.zeigen(_os(), _da), "text": "Ansehen", "an": false})
	elif seite == "sprache":
		_tasten.append({"r": Rect2(RAND + 20, FLAECHE.y - 108, 300, 84), "t": {}, "tun": func() -> void: _zu_seite("tasten"), "text": "Zurück", "an": false})
		if not Sprache.laedt:
			_tasten.append({"r": Rect2(RAND + 340, FLAECHE.y - 108, 420, 84), "t": {}, "tun": func() -> void: Sprache.laden(), "text": "Jetzt laden (520 MB)", "an": true})
	else:
		var reihen := Tastenlayout.kompakt(Tastenlayout.aktuell())
		if _fn:
			reihen = [Tastenlayout.reihen(Tastenlayout.aktuell())[0]] + reihen
		var h := (FLAECHE.y - OBEN - RAND) / reihen.size()
		for i in reihen.size():
			var summe := 0.0
			for t: Dictionary in reihen[i]:
				summe += t.breite
			var e := (FLAECHE.x - 2 * RAND + LUFT) / summe
			var p := RAND
			for t: Dictionary in reihen[i]:
				_tasten.append({"r": Rect2(p, OBEN + i * h, t.breite * e - LUFT, h - LUFT), "t": t})
				p += t.breite * e
	_neu()


func _fern_bauen() -> void:
	var t := func(r: Rect2, text: String, k: Key) -> void:
		_tasten.append({"r": r, "t": {"normal": "", "umschalt": "", "altgr": "", "keycode": k, "physisch": k, "breite": 1.0, "name": text, "halten": false, "tot": ""}})
	var m := Vector2(420, OBEN + 268)
	for a: Array in [["▲", KEY_UP, Vector2(0, -176)], ["▼", KEY_DOWN, Vector2(0, 176)], ["◀", KEY_LEFT, Vector2(-232, 0)], ["▶", KEY_RIGHT, Vector2(232, 0)], ["OK", KEY_ENTER, Vector2.ZERO]]:
		t.call(Rect2(m + a[2] - Vector2(108, 80), Vector2(216, 160)), a[0], a[1])
	var y := OBEN + 12
	for r: Array in [[["Zurück", KEY_ESCAPE], ["Start", KEY_HOME]], [["Abspielen / Pause", KEY_SPACE], ["Vollbild", KEY_F]], [["Zurückspulen", KEY_J], ["Vorspulen", KEY_L]]]:
		for i in 2:
			t.call(Rect2(800 + i * 376, y, 360, 160), r[i][0], r[i][1])
		y += 176


func _naechstes_layout() -> void:
	var l := Tastenlayout.NAMEN.keys()
	Einst.setze("tastatur_layout", l[(l.find(Tastenlayout.aktuell()) + 1) % l.size()])


func _beschriftung(k: Dictionary) -> String:
	if k.has("text"):
		return k.text
	var t: Dictionary = k.t
	if t.name:
		return t.name
	if t.keycode == KEY_SPACE:
		return ""
	return Tastenlayout.zeichen(t, _an(KEY_SHIFT), _an(-1), _fest)


func _zeichnen() -> void:
	var f := UI.schrift(520)
	_malen.draw_style_box(UI.box(Color(0.055, 0.06, 0.08), 0), Rect2(Vector2.ZERO, FLAECHE))
	var jetzt_ := Time.get_ticks_msec()
	for i in _tasten.size():
		var k := _tasten[i]
		var t: Dictionary = k.t
		var hell := 0.13 if t.is_empty() or t.name == "" else 0.075
		var schwebt := _finger.any(func(p: Array) -> bool: return jetzt_ - int(p[1]) < 90 and (k.r as Rect2).has_point(p[0]))
		var farbe := Color(1, 1, 1, hell + (0.10 if schwebt else 0.0))
		var haft: int = _haftet.get(_code(t), 0) if t else 0
		if haft or (t and t.keycode == KEY_CAPSLOCK and _fest) or k.get("an", false):
			farbe = Color(UI.AKZENT, 0.75 if haft != 1 else 0.45)
		if _unten.has(i):
			farbe = Color(UI.AKZENT.lightened(0.15), 0.95)
		_malen.draw_style_box(UI.box(farbe, 16), k.r)
		if k.has("symbol"):
			_malen.draw_texture_rect(k.symbol, Rect2(k.r.get_center() - Vector2(23, 23), Vector2(46, 46)), false)
			continue
		var s := _beschriftung(k)
		var g := 40 if s.length() == 1 else 27
		var m := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, g)
		if m.x > k.r.size.x - 10:
			g = int(g * (k.r.size.x - 10) / m.x)
			m = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, g)
		_malen.draw_string(f, k.r.get_center() + Vector2(-m.x / 2, g * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, g, Color.WHITE)
		if t and not t.name and t.altgr and not _an(-1):
			_malen.draw_string(f, k.r.position + Vector2(k.r.size.x - 26, k.r.size.y - 12), t.altgr, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, 0.45))
		if t and not t.name and t.umschalt and (t.normal as String).to_upper() != t.umschalt and not _an(KEY_SHIFT):
			_malen.draw_string(f, k.r.position + Vector2(12, 28), t.umschalt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, 0.45))
	if seite == "handy":
		_handy_zeichnen()
	elif seite == "sprache":
		_sprache_zeichnen()
	var h := _meldung()
	if h:                              # liegt kurz über den linken Tasten der obersten Reihe
		var r := Rect2(RAND, RAND, _links - RAND, OBEN - 24)
		_malen.draw_style_box(UI.box(Color(0.12, 0.125, 0.15), 16), r)
		if Sprache.nimmt_auf() and Sprache.besitzer == self:
			_malen.draw_style_box(UI.box(Color(UI.AKZENT, 0.45), 16), Rect2(r.position, Vector2(maxf(40.0, r.size.x * Sprache.pegel), r.size.y)))
		_malen.draw_string(f, r.position + Vector2(24, r.size.y / 2 + 10), h, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 28, Color.WHITE)
	if _tot:
		_malen.draw_string(f, Vector2(FLAECHE.x - 480, 66), _tot, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UI.AKZENT)


func _text(t: String, wo: Vector2, g: int, farbe := Color.WHITE, breit := 1400.0, dick := 520) -> void:
	_malen.draw_multiline_string(UI.schrift(dick), wo, t, HORIZONTAL_ALIGNMENT_LEFT, breit, g, -1, farbe)


func _handy_zeichnen() -> void:
	var y := OBEN + 46
	if not empfang.warten():
		_text(empfang.fehler if empfang.fehler else "Der Empfang ist zu. Mit „Nochmal“ gibt es einen neuen Code.", Vector2(40, y + 30), 34)
		return
	_text("1   Handy oder PC im selben WLAN: im Browser öffnen", Vector2(40, y), 28, UI.LEISE)
	_text("http://" + empfang.adresse, Vector2(94, y + 66), 58, UI.AKZENT.lightened(0.2), 1400, 680)
	_text("2   Dort diesen Code eingeben und Text, Bilder, 3D-Modelle oder andere Dateien senden", Vector2(40, y + 130), 28, UI.LEISE)
	_text(empfang.code.left(4) + "  " + empfang.code.right(4), Vector2(94, y + 204), 66, Color.WHITE, 1400, 720)
	var s := empfang.stand()
	var unten := y + 262
	if s:                                  # es kommt gerade etwas an
		var f := UI.schrift(620)
		var t: String = s.name if s.von == 1 else "%d von %d: %s" % [s.nr, s.von, s.name]
		_malen.draw_string(f, Vector2(40, unten), t, HORIZONTAL_ALIGNMENT_LEFT, 1240, 28, Color.WHITE)
		_malen.draw_string(f, Vector2(1300, unten), "%d %%" % int(100.0 * s.anteil), HORIZONTAL_ALIGNMENT_RIGHT, 160, 28, Color.WHITE)
		var r := Rect2(40, unten + 18, 1420, 14)
		_malen.draw_style_box(UI.box(Color(1, 1, 1, 0.12), 7), r)
		_malen.draw_style_box(UI.box(UI.AKZENT, 7), Rect2(r.position, Vector2(maxf(14.0, r.size.x * s.anteil), r.size.y)))
	else:
		var satz := "Text wird direkt eingetragen." if _wohin.is_valid() else "Text kommt in das Feld, das du zuletzt angetippt hast."
		if _da:
			satz = "Angekommen: %s." % Ankunft.zusammen(_da)
		elif empfang.beschaeftigt():
			satz = "Wird einsortiert …"
		_text(satz + " Offen noch %d:%02d Minuten." % [int(empfang.rest) / 60, int(empfang.rest) % 60], Vector2(40, unten), 26, UI.LEISE)


func _sprache_zeichnen() -> void:
	var y := OBEN + 60
	_text("Überall sprechen statt tippen", Vector2(40, y), 44, Color.WHITE, 1400, 700)
	if Sprache.laedt:
		var a := Sprache.geladen()
		_text("Der Spracherkenner wird geladen …  %d %%" % roundi(a * 100) if a < 0.995 else "Wird ausgepackt …", Vector2(40, y + 70), 30, UI.LEISE)
		_malen.draw_style_box(UI.box(Color(1, 1, 1, 0.12), 10), Rect2(40, y + 110, 1480, 20))
		_malen.draw_style_box(UI.box(UI.AKZENT, 10), Rect2(40, y + 110, maxf(20.0, 1480 * a), 20))
		_text("Du kannst weiterarbeiten, das läuft im Hintergrund.", Vector2(40, y + 190), 28, UI.LEISE)
		return
	_text("Dafür lädt Frame Office einmal einen Spracherkenner, rund 520 MB. Er versteht Deutsch, Englisch und 23 weitere Sprachen und arbeitet ganz auf der Brille: Nichts, was du sagst, geht ins Netz.\n\nMit einem OpenAI-Key geht es auch ohne Download, dann wird deine Aufnahme an OpenAI geschickt.", Vector2(40, y + 62), 28, UI.LEISE, 1470)
	if Sprache.ladefehler:
		_text(Sprache.ladefehler, Vector2(40, y + 326), 26, UI.ROT, 1470)


## Was gerade oben links steht
func _meldung() -> String:
	if Sprache.besitzer == self and Sprache.nimmt_auf():
		return "Sprich jetzt …  Pause oder Mikrofon beendet" if Sprache.offen() else "Moment, das Mikrofon geht an …"
	if Sprache.besitzer == self and Sprache.text_zustand():
		return "Verstehe …"
	return _hinweis if Time.get_ticks_msec() < _hinweis_bis else ""


func sagen(t: String, ms := 4500) -> void:
	_hinweis = t
	_hinweis_bis = Time.get_ticks_msec() + ms
	_neu()


func _neu() -> void:
	if _malen:
		_malen.queue_redraw()
	zeichnen()


# ------------------------------------------------------------------ Eingabe
func _nummer(p: Vector2) -> int:
	for i in _tasten.size():
		if (_tasten[i].r as Rect2).grow(LUFT / 2).has_point(p):
			return i
	return -1


func zeigen(p: Vector2) -> void:
	var jetzt_ := Time.get_ticks_msec()
	var vorher := _finger.map(func(x: Array) -> int: return _nummer(x[0]))
	_finger = _finger.filter(func(x: Array) -> bool: return jetzt_ - int(x[1]) < 90 and (x[0] as Vector2).distance_to(p) > 60)
	_finger.append([p, jetzt_])
	if _nummer(p) not in vorher:
		_neu()


func druecken(an_: bool, p := _letzte, _doppelt := false) -> void:
	_letzte = p
	if an_:
		var i := _nummer(p)
		if i < 0 or _unten.has(i):
			return
		var k := _tasten[i]
		_unten[i] = [Time.get_ticks_msec(), Time.get_ticks_msec() + 430, p]
		if k.has("tun"):
			(k.tun as Callable).call()
		else:
			_tippen(k.t, false)
		_klang()
	else:
		var beste := -1
		for i: int in _unten:
			if beste < 0 or (_unten[i][2] as Vector2).distance_to(p) < (_unten[beste][2] as Vector2).distance_to(p):
				beste = i
		_unten.erase(beste)
	_neu()


func rollen(_richtung: float) -> void:
	pass


func rollen_quer(_richtung: float) -> void:
	pass


func schreibt() -> bool:
	return false


func _klang() -> void:
	Klang.spiele("taste", global_position, 0.35, randf_range(0.94, 1.06))


## AltGr teilt sich den Code mit Alt; hier steht -1 für AltGr
func _code(t: Dictionary) -> int:
	return -1 if t.get("altgr_taste", false) else int(t.keycode)


func _an(code: int) -> bool:
	return _haftet.get(code, 0) > 0


func _tippen(t: Dictionary, wieder: bool) -> void:
	if t.keycode == KEY_CAPSLOCK:
		_fest = not _fest
		return
	if t.halten:
		var c := _code(t)
		_haftet[c] = (int(_haftet.get(c, 0)) + 1) % 3
		return
	var z := ""
	if not t.name:
		z = Tastenlayout.zeichen(t, _an(KEY_SHIFT), _an(-1), _fest)
	if z and not wieder and z in (t.tot as String) and not _tot:
		_tot = z
		_einmal_los()
		return
	if _tot and z:
		z = Tastenlayout.verbinden(_tot, z)
		_tot = ""
	var s := _ziel()
	if s == null:
		return
	var strg := _an(KEY_CTRL)
	var alt := _an(KEY_ALT)
	var meta := _an(KEY_META)
	var um := _an(KEY_SHIFT)
	var halter: Array = []
	for h: Array in [[strg, KEY_CTRL], [alt, KEY_ALT], [meta, KEY_META], [um and (not z or strg or alt), KEY_SHIFT]]:
		if h[0]:
			halter.append(h[1])
	for h: Key in halter:
		_roh(s, h, true)
	for zeichen_ in (z if z else " "):
		for an_ in [true, false]:
			var e := Tastenlayout.ereignis(t, an_, zeichen_ if z else "", um, strg, alt, meta, wieder)
			e.set_meta("schirm", true)
			s.taste(e)
	halter.reverse()
	for h: Key in halter:
		_roh(s, h, false)
	if not wieder:
		_einmal_los()


func _roh(s: Schirm, k: Key, an_: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = an_
	e.set_meta("schirm", true)
	s.taste(e)


func _einmal_los() -> void:
	for c: int in _haftet.keys():
		if _haftet[c] == 1:
			_haftet.erase(c)


func _ziel() -> Schirm:
	var s: Variant = ziel.call() if ziel.is_valid() else null
	return s if is_instance_valid(s) else null


# ------------------------------------------------------------------ Diktieren, einfügen, vom Handy
func _sprechen() -> void:
	if not Sprache.hoert():
		_zu_seite("sprache")
		return
	var s := _ziel()
	var k := Zwischenablage.feld(s)
	var programm := s is SchwebeSchirm and (s as SchwebeSchirm).inhalt == null
	if Zwischenablage.geheim(k):
		sagen("Keys nicht diktieren: einfügen oder vom Handy senden.")
		return
	if not programm and not (k is LineEdit or k is TextEdit or k is Betrachter):
		sagen("Tippe zuerst ein Textfeld an.")
		return
	Sprache.diktieren(self, func(t: String) -> void:
		if t.is_empty():
			sagen(Sprache.hoerfehler if Sprache.hoerfehler else "Ich habe nichts verstanden.")
		elif programm:
			Zwischenablage.einfuegen(s, t + " ")
		else:
			_hineinsprechen(k, t))


func _hineinsprechen(k: Variant, t: String) -> void:
	if is_instance_valid(k):
		for s in spieler.schirme:                  # sein Bildschirm soll es gleich zeigen
			if is_instance_valid(s) and s.ansicht == (k as Control).get_viewport():
				s.wecken()
		Zwischenablage.diktat(k, t)


## Diktat in ein bestimmtes Feld, vom Menü zum Rechtsklick aus
func diktat_in(k: Control) -> void:
	auf()
	if not Sprache.hoert():
		_zu_seite("sprache")
		return
	Sprache.diktieren(self, func(t: String) -> void:
		if t.is_empty():
			sagen(Sprache.hoerfehler if Sprache.hoerfehler else "Ich habe nichts verstanden.")
		else:
			_hineinsprechen(k, t))


func _einfuegen() -> void:
	var s := _ziel()
	var t := await Zwischenablage.holen()
	if t.is_empty():
		sagen("Es ist noch nichts kopiert. Vom Handy geht es mit dem Symbol daneben.")
	elif not Zwischenablage.einfuegen(s, t):
		sagen("Tippe zuerst ein Textfeld an.")


## Wartet auf Text oder Dateien vom Handy oder PC. wohin bekommt den Text, wohin_dateien statt der üblichen Meldung die Liste der Dateien.
func empfangen(wohin := Callable(), wohin_dateien := Callable()) -> void:
	_wohin = wohin
	_wohin_dateien = wohin_dateien
	_da = []
	_zu_seite("handy")
	auf()


func _os() -> ChefOS:
	return spieler.get_parent().os_


func _dateien_da(l: Array) -> void:
	_da = l + _da
	if _wohin_dateien.is_valid():
		_wohin_dateien.call(l)
	else:
		Ankunft.melden(_os(), l)
	if visible:
		_bauen()


func _angekommen(t: String) -> void:
	if _wohin.is_valid():
		_wohin.call(t.strip_edges())
		sagen("Angekommen.")
		_zu_seite("tasten")
	elif Zwischenablage.einfuegen(_ziel(), t):
		sagen("Angekommen, %d Zeichen." % t.length())
		_zu_seite("tasten")
	else:
		Zwischenablage.setzen(t)
		sagen("Angekommen. Tippe ein Textfeld an und dann auf Einfügen.", 9000)
		_zu_seite("tasten")


## Für die Tastatur im Bildschirm: zeigt hier, was dort keinen Platz hat. Ohne Text die Seite zum Laden des Spracherkenners.
func erklaeren(t: String) -> void:
	if t.is_empty():
		_zu_seite("sprache")
	else:
		sagen(t)
	auf()


func _zu_seite(neu: String) -> void:
	seite = neu
	if neu == "handy":
		if not empfang.warten():
			empfang.an()
	else:
		empfang.loslassen()               # was gerade lädt, wird noch fertig
		_wohin = Callable()
	_bauen()


# ------------------------------------------------------------------ Lage
func auf(selbst := false) -> void:
	if visible:
		von_selbst = von_selbst and selbst
		return
	von_selbst = selbst
	visible = true
	if _ort == Vector3.ZERO or global_position.distance_to(spieler.kamera.global_position) > 1.6:
		vor_mich()
	_neu()


func zu() -> void:
	visible = false
	von_selbst = false
	Sprache.abbrechen(self)
	if seite in ["handy", "sprache"]:
		_zu_seite("tasten")
	_unten.clear()
	_haftet.clear()
	_tot = ""


## Direkt die Seite für TV-Oberflächen
func fern() -> void:
	seite = "fern"
	_bauen()
	visible = false
	auf()


func umschalten() -> void:
	if visible:
		zu()
	else:
		auf()


func vor_mich() -> void:
	var k := spieler.kamera
	var vor := -k.global_basis.z
	vor.y = 0
	vor = vor.normalized() if vor.length() > 0.1 else Vector3.FORWARD
	global_position = k.global_position + vor * 0.56 + Vector3(0, -0.40, 0)
	_zum_kopf()
	_ort = k.global_position


func _zum_kopf() -> void:
	var d := global_position - spieler.kamera.global_position
	if d.length() > 0.05:
		look_at(global_position + d, Vector3.UP)


func _groesser(f: float) -> void:
	_groesse = clampf(_groesse * f, 0.5, 2.6)
	groesse(_groesse)


func groesse(faktor_: float) -> void:
	_quad.scale = Vector3(faktor_, faktor_, 1)


func packen(hand_: Node3D) -> void:
	_gepackt = hand_
	_griff = hand_.global_transform.affine_inverse() * global_transform


func loslassen() -> void:
	_gepackt = null


func _greifen() -> void:
	var s: Array = spieler.strahl()
	if s:
		_greift = {"abstand": maxf((global_position - s[0]).length(), 0.25), "versatz": global_position - (s[0] + s[1] * maxf((global_position - s[0]).length(), 0.25))}


func _process(dt: float) -> void:
	super(dt)
	if not visible:
		return
	var jetzt_ := Time.get_ticks_msec()
	_sekunde += dt
	var hoert_mir := Sprache.besitzer == self and Sprache.nimmt_auf()
	if _sekunde > (0.08 if hoert_mir else 0.5) and (hoert_mir or seite in ["handy", "sprache"] or _hinweis_bis > 0):
		_sekunde = 0.0
		if jetzt_ > _hinweis_bis:
			_hinweis_bis = 0
		_neu()
	for i: int in _unten:
		var t: Dictionary = _tasten[i].t if i < _tasten.size() else {}
		if t and not t.halten and jetzt_ >= int(_unten[i][1]):
			_unten[i][1] = jetzt_ + 45
			_tippen(t, true)
	if is_instance_valid(_gepackt):
		global_transform = (_gepackt.global_transform * _griff).orthonormalized()
		_ort = spieler.kamera.global_position
	elif _greift:
		var s: Array = spieler.strahl()
		if s.is_empty() or not s[2]:
			_greift = {}
			_unten.clear()
			_neu()
		else:
			_greift.abstand = clampf(_greift.abstand * (1.0 + s[3] * dt * 1.6), 0.25, 4.0)
			global_position = s[0] + s[1] * _greift.abstand + _greift.versatz
			_zum_kopf()
			_ort = spieler.kamera.global_position
	elif folgt and _ort != Vector3.ZERO and spieler.kamera.global_position.distance_to(_ort) > 1.4:
		vor_mich()
