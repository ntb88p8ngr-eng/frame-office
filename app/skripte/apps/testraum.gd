extends AppBasis
## Testraum: Spiele der Agents auswählen, laden, abgeschottet starten, Fehler sehen und eine Rückmeldung ans Büro geben.

const ZIELE := [["spiele", "Spiele"], ["protokoll", "Protokoll"]]
const ARTNAMEN := {"web": "Browser, nur mit den Dateien des Spiels", "godot": "Container mit Godot", "pck": "Container mit Godot", "linux": "Container", "python": "Container mit Python"}

var _reiter := "spiele"
var _links: VBoxContainer
var _rechts: VBoxContainer
var _koepfe: HBoxContainer
var _spiele: Control
var _bericht: Control
var _log: VBoxContainer
var _log_rolle: ScrollContainer
var _kopfzeile: Label
var _eintrag := {}
var _feld: LineEdit
var _seit := 0.0
var _stand := ""
var _laenge := -1


func bauen() -> void:
	_koepfe = UI.zeile(12)
	var v := rahmen("Testraum", [_koepfe])
	_spiele = paar(30)
	_spiele.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_spiele)
	_links = UI.spalte(12)
	var r := UI.rolle(_links)
	r.size_flags_horizontal = SIZE_FILL
	r.custom_minimum_size.x = 560
	if os.hochkant:                            # die Liste oben, das Projekt darunter
		r.size_flags_vertical = SIZE_FILL
		r.custom_minimum_size.y = 460
	_spiele.add_child(r)
	_rechts = UI.spalte(18)
	_spiele.add_child(UI.rolle(_rechts))
	var b := UI.spalte(16)
	b.size_flags_vertical = SIZE_EXPAND_FILL
	_kopfzeile = UI.text("", 28, 560, UI.LEISE)
	b.add_child(_kopfzeile)
	var k := UI.karte(26, Color(0.02, 0.024, 0.032), 26)
	k.size_flags_vertical = SIZE_EXPAND_FILL
	_log = UI.spalte(3)
	_log_rolle = UI.rolle(_log)
	k.add_child(_log_rolle)
	b.add_child(k)
	_bericht = b
	v.add_child(b)
	Testraum.geaendert.connect(func() -> void:
		if is_visible_in_tree():
			_zeigen())
	_koepfe_bauen()


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String and ziel in ["spiele", "protokoll"]:
		_reiter = ziel
	elif ziel is String and ziel:
		_reiter = "spiele"
		for e in Testraum.eintraege():
			if e.kennung == ziel:
				_eintrag = e
	_koepfe_bauen()
	_auflisten()


func _koepfe_bauen() -> void:
	UI.leeren(_koepfe)
	for a: Array in ZIELE:
		_koepfe.add_child(UI.knopf(a[1], func() -> void:
			_reiter = a[0]
			_koepfe_bauen()
			_zeigen(), a[0] == _reiter, 27))
	_spiele.visible = _reiter == "spiele"
	_bericht.visible = _reiter == "protokoll"


# ------------------------------------------------------------------ Links: was es gibt
func _auflisten() -> void:
	var l := Testraum.eintraege()
	if _eintrag.is_empty() or not l.any(func(e: Dictionary) -> bool: return e.kennung == _eintrag.kennung):
		_eintrag = {}
		for e in l:
			if e.kennung == Testraum.gewaehlt.get("kennung", "") or _eintrag.is_empty():
				_eintrag = e
	UI.leeren(_links)
	for e in l:
		var da := Testraum.geladen(e.kennung)
		var b := UI.knopf("", func() -> void:
			_eintrag = e
			Testraum.waehlen(e.kennung)
			_auflisten(), e.kennung == _eintrag.kennung, 28)
		b.custom_minimum_size = Vector2(540, 104)
		var v := UI.spalte(2)
		v.set_anchors_preset(PRESET_FULL_RECT)
		v.offset_left = 28
		v.offset_right = -20
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = MOUSE_FILTER_IGNORE
		var farbe := Color(0.07, 0.05, 0.04) if e.kennung == _eintrag.kennung else UI.TEXT
		var t := UI.text(e.name, 30, 660, farbe)
		var u := UI.text(("Geladen, " + _vor(int(da.get("zeit", 0)))) if da else "Noch nicht geladen", 23, 460, Color(farbe, 0.72))
		for x: Label in [t, u]:
			x.clip_text = true
			x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			x.mouse_filter = MOUSE_FILTER_IGNORE
			v.add_child(x)
		b.add_child(v)
		_links.add_child(b)
	if l.is_empty():
		_links.add_child(_satz("Noch keine Projekte. Sobald das Büro ein Spiel liefert oder du in der App GitHub ein Repo freigibst, steht es hier."))
	_zeigen()


# ------------------------------------------------------------------ Rechts: ein Spiel
func _zeigen() -> void:
	if _reiter == "protokoll":
		_protokoll(true)
		return
	var text := _feld.text if is_instance_valid(_feld) else ""
	UI.leeren(_rechts)
	_feld = null
	if _eintrag.is_empty():
		_rechts.add_child(leerhinweis("Hier probierst du die Spiele deiner Agents aus", "Sie laufen abgeschottet: ohne Internet und ohne deine Dateien."))
		return
	var hier: bool = Testraum.gewaehlt.get("kennung", "") == _eintrag.kennung
	var da := Testraum.geladen(_eintrag.kennung)
	var beschaeftigt := Testraum.zustand in ["laedt", "startet"]
	if da and hier:
		_spielkarte(da, beschaeftigt)
	elif Testraum.meldung and Testraum.zustand in ["laedt", "fehler"]:
		_rechts.add_child(_satz(Testraum.meldung, UI.LEISE if beschaeftigt else Color(1, 0.72, 0.55)))
	var k := UI.karte(26)
	var v := UI.spalte(14)
	k.add_child(v)
	v.add_child(UI.text("Fassungen", 31, 680))
	var l := Testraum.fassungen(_eintrag)
	for f in l.slice(0, 12):
		var z := UI.zeile(18)
		var s := UI.spalte(0)
		s.size_flags_horizontal = SIZE_EXPAND_FILL
		s.alignment = BoxContainer.ALIGNMENT_CENTER
		var t := UI.text(f.name, 28, 580)
		var u := UI.text("  ·  ".join([f.wer, _vor(f.zeit) if f.zeit else "", "%.1f MB" % (f.gross / 1e6) if f.gross else ""].filter(func(x: String) -> bool: return x != "")), 23, 440, UI.LEISE)
		for x: Label in [t, u]:
			x.clip_text = true
			x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			s.add_child(x)
		z.add_child(s)
		var b := UI.knopf("Laden", func() -> void: _laden(f), not da and f == l[0], 26)
		b.disabled = beschaeftigt
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
		v.add_child(z)
	if l.is_empty():
		v.add_child(_satz("Hier liegt noch nichts Spielbares. Die Agents liefern Spiele als ZIP oder über GitHub."))
	_rechts.add_child(k)
	if da and hier:
		_rueckmeldung(text)


func _spielkarte(da: Dictionary, beschaeftigt: bool) -> void:
	var k := UI.karte(30)
	var v := UI.spalte(16)
	k.add_child(v)
	var kopf := UI.zeile(18)
	var t := UI.text(da.name, 42, 720)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	kopf.add_child(t)
	var punkt := Control.new()
	punkt.custom_minimum_size = Vector2(26, 26)
	punkt.size_flags_vertical = SIZE_SHRINK_CENTER
	punkt.draw.connect(func() -> void: punkt.draw_circle(Vector2(13, 13), 11, farbe(Testraum.zustand), true, -1, true))
	kopf.add_child(punkt)
	kopf.add_child(UI.text({"laeuft": "Läuft", "startet": "Startet", "laedt": "Lädt", "fehler": "Fehler"}.get(Testraum.zustand, "Bereit"), 27, 600, UI.LEISE))
	v.add_child(kopf)
	var s := Testraum.start()
	v.add_child(_satz("%s  ·  geladen %s" % [da.fassung, _vor(int(da.zeit))]))
	var arten: Array = da.arten
	if arten.size() > 1:
		var g := UI.zeile(10)
		for i in arten.size():
			g.add_child(UI.knopf(arten[i].name, func() -> void: Testraum.art_waehlen(i), arten[i] == s, 24))
		v.add_child(g)
	v.add_child(_satz("Läuft im %s, ohne Internet." % ARTNAMEN.get(s.get("art", ""), "Container")))
	if s.get("hinweis"):
		v.add_child(_satz(s.hinweis, Color(1, 0.78, 0.5)))
	if Testraum.meldung:
		v.add_child(_satz(Testraum.meldung, Color(1, 0.72, 0.55) if Testraum.zustand == "fehler" else UI.LEISE))
	var z := UI.zeile(16)
	if Testraum.zustand == "laeuft":
		z.add_child(UI.knopf("Ansehen", _ansehen, true, 32))
		z.add_child(UI.knopf("Beenden", Testraum.stoppen, false, 32))
	elif Testraum.braucht_godot():
		var b := UI.knopf("Lädt Godot …" if Testraum.godot_laedt else "Godot laden (80 MB)", Testraum.godot_holen, true, 32)
		b.disabled = Testraum.godot_laedt
		z.add_child(b)
	else:
		var b := UI.knopf("Starten", func() -> void: Testraum.starten(os), true, 32)
		b.disabled = beschaeftigt or not s.get("geht", false)
		z.add_child(b)
	var n := Testraum.fehlerzahl()
	z.add_child(UI.knopf("Protokoll" + (" (%d Fehler)" % n if n else ""), func() -> void:
		_reiter = "protokoll"
		_koepfe_bauen()
		_zeigen(), false, 32))
	var weg := UI.symbol("loeschen", func() -> void:
		await Testraum.entfernen(da.kennung)
		_auflisten(), 76)
	weg.tooltip_text = "Vom Testraum löschen"
	z.add_child(UI.dehnen(Control.new()))
	z.add_child(weg)
	v.add_child(z)
	_rechts.add_child(k)


func _rueckmeldung(text: String) -> void:
	var k := UI.karte(26)
	var v := UI.spalte(14)
	k.add_child(v)
	v.add_child(UI.text("Rückmeldung ans Büro", 31, 680))
	var z := UI.zeile(14)
	_feld = LineEdit.new()
	_feld.placeholder_text = "Was soll besser werden?"
	_feld.text = text
	_feld.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(_feld)
	var antwort := _satz("Die Fehler aus dem Protokoll gehen mit.")
	var los := func() -> void:
		var e := Testraum.zurueckmelden(_feld.text)
		antwort.text = e if e else "Ist bei der Büroleitung."
		if not e:
			_feld.text = ""
	_feld.text_submitted.connect(func(_t: String) -> void: los.call())
	z.add_child(UI.knopf("Senden" if Team.ziel_stand == "laeuft" else "Als Ziel senden", los, true, 27))
	v.add_child(z)
	v.add_child(antwort)
	_rechts.add_child(k)


func _laden(f: Dictionary) -> void:
	var e := _eintrag
	if Testraum.gewaehlt.get("kennung", "") != e.kennung:
		Testraum.gewaehlt = {}
	await Testraum.laden(e, f)
	if is_visible_in_tree():
		_auflisten()


func _ansehen() -> void:
	if Testraum.fenster:
		os.oeffnen("fenster", Testraum.fenster)
		Steuerung.jetzt.wie_immer(os.fenster, Testraum.programm)


# ------------------------------------------------------------------ Protokoll
func _protokoll(zwang := false) -> void:
	var w := Testraum.protokoll()
	var gross := Projekt._groesse(w) if w else 0
	var s := Testraum.zustand + str(Testraum.gewaehlt.get("kennung", ""))
	if not zwang and gross == _laenge and s == _stand:
		return
	_laenge = gross
	_stand = s
	_kopfzeile.text = "Noch kein Spiel geladen" if Testraum.gewaehlt.is_empty() else "%s  ·  %s" % [Testraum.gewaehlt.name, {"laeuft": "läuft", "startet": "startet …", "laedt": "lädt …", "fehler": "Fehler"}.get(Testraum.zustand, "bereit")]
	var l := Testraum.zeilen(120)
	UI.leeren(_log)
	for z in l:
		var t := UI.text(z.text, 23, 460, {"fehler": Color(1, 0.55, 0.45), "warnung": Color(1, 0.82, 0.45)}.get(z.art, Color(0.78, 0.82, 0.88)))
		t.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_log.add_child(t)
	if l.is_empty():
		_log.add_child(_satz("Hier steht, was das Spiel beim Laufen meldet."))
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_log_rolle):
		_log_rolle.scroll_vertical = 1 << 20


func _process(dt: float) -> void:
	_seit += dt
	if _seit < 0.8 or not is_visible_in_tree():
		return
	_seit = 0.0
	if _reiter == "protokoll":
		_protokoll()


# ------------------------------------------------------------------ Kleines
static func farbe(z: String) -> Color:
	return {"laeuft": Color("34c759"), "startet": Color("ffcc00"), "laedt": Color("ffcc00"), "fehler": Color("ff453a")}.get(z, Color(1, 1, 1, 0.35))


func _satz(t: String, f := UI.LEISE) -> Label:
	var l := UI.text(t, 26, 440, f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 300
	return l


static func _vor(zeit: int) -> String:
	var s := int(Time.get_unix_time_from_system()) - zeit
	return "gerade eben" if s < 90 else "vor %d Minuten" % (s / 60) if s < 5400 else "vor %d Stunden" % roundi(s / 3600.0) if s < 129600 else "vor %d Tagen" % roundi(s / 86400.0)
