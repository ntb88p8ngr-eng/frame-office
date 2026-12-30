extends AppBasis
## Eine Web-App bleibt auf dem eigenen Chef-OS-Bildschirm. Bis zum ersten fertigen Bild
## bleiben Symbol, Abbruch und Fensterwechsel erreichbar. Kein Stream-Menü über der Seite.

var _p := {}
var _auftrag := {}
var _bild: Betrachter
var _kopf: PanelContainer
var _zeile: HBoxContainer
var _mitte: CenterContainer
var _text: Label
var _aktionen: HBoxContainer
var _symbol: TextureRect
var _eigen := ""
var _dialog := {}
var _eingaben: Button
var _gestartet := 0
var _voll := false                 ## Bild füllt den ganzen Monitor, die Leiste kommt nur am oberen Rand
var _gross := false                ## Vollbild über den Knopf, auch wenn die Seite selbst keines kennt
var _seite_voll := false           ## die Seite hat sich selbst auf Vollbild geschaltet
var _rand_bis := 0
var _passt: Tween
var _lauf := 0


func vorgabe() -> Dictionary:
	return {}


func bauen() -> void:
	_eingaben = UI.knopf("Eingaben aktivieren", func() -> void:
		Einst.setze("eingaben", true)
		os.fenster.aktivieren(), true, 23)
	_eingaben.visible = not Einst.hole("eingaben")
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "eingaben":
			_eingaben.visible = not Einst.hole(n)
			if _eigen and _eingaben.visible:
				os.fenster.ruhen())
	_bild = Betrachter.new(os)
	_bild.appmodus = true
	_bild.hide()
	add_child(_bild)
	_kopf = UI.karte(10, UI.GRUND.lightened(0.055), 0)
	_kopf.set_anchors_preset(PRESET_TOP_WIDE)
	_kopf.offset_top = 62
	add_child(_kopf)
	_zeile = UI.zeile(10)
	var zeilen := UI.spalte(4)
	_kopf.add_child(zeilen)
	zeilen.add_child(_zeile)
	zeilen.add_child(_eingaben)
	_mitte = CenterContainer.new()
	_mitte.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_mitte)
	var v := UI.spalte(24)
	v.custom_minimum_size.x = 810
	_mitte.add_child(v)
	_symbol = UI.bildflaeche(null)
	_symbol.custom_minimum_size = Vector2(148, 148)
	v.add_child(_symbol)
	_text = UI.text("", 34, 610)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.custom_minimum_size.x = 810
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_text)
	_aktionen = UI.zeile(16)
	_aktionen.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_aktionen)
	os.fenster.getrennt.connect(_getrennt)
	_bild.gui_input.connect(func(e: InputEvent) -> void:
		# Im eigenen Vollbild liegt oben oft das Menü der Seite: nur der äußerste Rand holt die Leiste
		if _voll and e is InputEventMouseMotion and e.position.y < (48 if _seite_voll else 20):
			_rand_bis = maxi(_rand_bis, Time.get_ticks_msec() + 1800))


func gezeigt(ziel: Variant = null) -> void:
	_lauf += 1
	var nr := _lauf
	var daten: Dictionary = ziel if ziel is Dictionary else {}
	_p = daten.get("programm", vorgabe())
	if not _p:
		os.nach_hause()
		return
	if _eigen:
		os.fenster.ruhen()
	_eigen = ""
	_bild.hide()
	_voll = false
	_gross = false
	_seite_voll = false
	_rand_bis = 0
	_kopf.modulate.a = 1.0
	_leiste()
	_symbol.texture = _icon()
	_zustand("Öffne " + String(_p.name) + " …")
	_gestartet = Time.get_ticks_msec()
	var a := {}
	_auftrag = a
	var f: Dictionary = daten.get("fenster", {})
	if _p.get("anmeldung") and not f and not Abo.link_da():
		_fehler("Die Anmeldung ist abgelaufen. Starte sie unter KI-Zugänge erneut.")
		return
	if not f:
		if _p.get("anmeldung"):
			_p = _p.merged({"web": Abo.aktive_adresse(), "versuch": Abo.versuch}, true)
		_aktionen.add_child(UI.knopf("Abbrechen", func() -> void:
			a.abbruch = true
			os.nach_hause(), false, 27))
		_aktionen.add_child(UI.knopf("Im Hintergrund öffnen", os.nach_hause, false, 27))
		f = await Programme.starten(_p, "", a)
	if nr != _lauf or not is_inside_tree():
		return
	_auftrag = {}
	if _p.get("anmeldung") and not f:
		_p = _p.merged({"web": ""}, true)
	if os.offen != self or a.get("abbruch"):
		return
	if f.is_empty():
		_fehler(a.get("fehler", "Kein Fenster gefunden."))
		return
	_zustand("Lade " + String(_p.name) + " …")
	os.fenster.verbinden(f)
	if not os.fenster.laeuft():
		_fehler("Der Fensterhelfer konnte das Fenster nicht öffnen.")
		return
	_eigen = Fenster.schluessel(f)
	_dialog = f if f.get("dialog") else {}
	if _p.get("anmeldung"):
		_p = f.get("app", _p)
	if Steuerung.jetzt:
		Steuerung.jetzt.wie_immer(os.fenster, _p)
	_bild.zeigen()


func verborgen() -> void:
	_bild.hide()
	_eigen = ""
	_p = {}
	_dialog = {}
	# Der Start darf im Hintergrund fertig werden, aber nicht die nächste App verdrängen.
	_lauf += 1
	_auftrag = {}


func _icon() -> Texture2D:
	if _p.id == "youtube":
		return load("res://icons/youtube.svg")
	if info.id in ["spotify", "chatgpt"]:
		return load("res://icons/%s.svg" % info.id)
	return Programme.bild(_p.get("symbol", ""))


func _zustand(t: String) -> void:
	_text.text = t
	_mitte.visible = true
	_kopf.hide()
	os.leiste_zeigen(true)
	UI.leeren(_aktionen)
	os._bewegt()


func _getrennt(grund: String) -> void:
	if _eigen and os.offen == self and grund:
		_eigen = ""
		_bild.hide()
		# Beim allerersten Start kann der Browser zunächst nur einen Dialog zeigen.
		# Geht er zu, das Hauptfenster derselben Sitzung übernehmen.
		if _dialog and "geschlossen" in grund:
			var nr := _lauf
			var alt := _dialog
			_dialog = {}
			_zustand("Warte auf " + String(_p.name) + " …")
			var haupt := await Programme.nach_dialog(alt)
			if not is_inside_tree() or nr != _lauf or os.offen != self:
				return
			if haupt:
				os.anzeigen(haupt)
				return
		_fehler(grund)


func _fehler(grund: String) -> void:
	_zustand("%s\n%s" % [_p.name, grund])
	if _p.get("anmeldung") and not Abo.link_da():
		_aktionen.add_child(UI.knopf("KI-Zugänge", func() -> void: os.oeffnen("einstellungen", "zugaenge"), true, 26))
		return
	_aktionen.add_child(UI.knopf("Erneut öffnen", func() -> void: gezeigt({"programm": _p}), true, 26))
	_aktionen.add_child(UI.knopf("Fenster", _wechseln, false, 26))
	if _p.get("web"):
		_aktionen.add_child(UI.knopf("Browser holen", func() -> void: os.oeffnen("fruitbasket", "com.google.Chrome"), false, 26))


func _wechseln() -> void:
	os.oeffnen("fenster", "liste")


func _leiste() -> void:
	UI.leeren(_zeile)
	_zeile.add_child(UI.knopf("Zurück", func() -> void: Steuerung.jetzt.zurueck(os.fenster), false, 25))
	_zeile.add_child(UI.symbol("neu", func() -> void: Steuerung._tippen(os.fenster, KEY_F5), 64))
	var icon := UI.bildflaeche(_icon())
	icon.custom_minimum_size = Vector2(52, 52)
	_zeile.add_child(icon)
	var name_ := UI.text(_p.name, 28, 670)
	name_.clip_text = true
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_zeile.add_child(UI.dehnen(name_))
	var art := Programme.art_von(_p)
	if art in ["musik", "video"]:
		if art == "musik":
			_zeile.add_child(UI.symbol("zurueck", _musik.bind("zurueck"), 64))
		_zeile.add_child(UI.knopf("Play / Pause", _musik.bind("umschalten"), false, 24))
		if art == "musik":
			_zeile.add_child(UI.symbol("vor", _musik.bind("vor"), 64))
		else:
			_zeile.add_child(UI.symbol("lautsprecher", func() -> void: Steuerung._tippen(os.fenster, KEY_M), 64))
	if art == "spiel":
		_zeile.add_child(UI.knopf("Laser / Pad", func() -> void:
			var modus := Steuerung.jetzt.an(os.fenster)
			Steuerung.jetzt.waehlen(os.fenster, "" if modus == "pad" else "pad"), false, 23))
	_zeile.add_child(UI.symbol("voll", _vollbild.bind(art == "video"), 64))
	_zeile.add_child(UI.symbol("tastatur", func() -> void: SchwebeTastatur.jetzt.umschalten(), 64))
	_zeile.add_child(UI.knopf("Wechseln", _wechseln, false, 25))
	_zeile.add_child(UI.symbol("zu", os.nach_hause, 64))


func _einpassen(oben: float, unten: float, kopf: float, dauer: float) -> void:
	if _passt:
		_passt.kill()
	if dauer <= 0.0:
		_bild.offset_top = oben
		_bild.offset_bottom = unten
		_kopf.offset_top = kopf
		return
	os.fluss(int(dauer * 1000.0) + 60)
	_passt = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_passt.tween_property(_bild, "offset_top", oben, dauer)
	_passt.tween_property(_bild, "offset_bottom", unten, dauer)
	_passt.tween_property(_kopf, "offset_top", kopf, dauer)


## Vollbild an oder aus. Bei Videos schaltet F zusätzlich den Player der Seite um, falls gerade einer läuft.
func _vollbild(video: bool) -> void:
	if _voll:
		_gross = false
		if os.fenster.vollbild:
			Steuerung._tippen(os.fenster, KEY_ESCAPE)
	else:
		_gross = true
		if video:
			Steuerung._tippen(os.fenster, KEY_F)
	_bild.grab_focus()


func _musik(was: String) -> void:
	if os.fenster.dialog_offen():
		return
	var quelle := os.fenster
	var spieler := Steuerung.jetzt.spieler_fuer(quelle)
	if spieler:
		Mpris.tun(spieler, was)
	elif was == "umschalten":
		Steuerung._tippen(quelle, KEY_SPACE)
	else:
		Steuerung._druecken(quelle, KEY_CTRL, true)
		Steuerung._tippen(quelle, KEY_LEFT if was == "zurueck" else KEY_RIGHT)
		Steuerung._druecken(quelle, KEY_CTRL, false)
	_bild.grab_focus()


func _process(dt: float) -> void:
	if os.offen != self:
		return
	var jetzt := Time.get_ticks_msec()
	if _auftrag and jetzt - _gestartet > 1400:
		_text.text = "%s · %d s" % [_auftrag.get("schritt", "Starte …"), (jetzt - _gestartet) / 1000]
	if not _eigen or not os.fenster.bereit():
		return
	if _seite_voll != os.fenster.vollbild:
		_seite_voll = os.fenster.vollbild
		if not _seite_voll:                  # der Player hat sein Vollbild beendet, dann endet auch unseres
			_gross = false
	var voll := _gross or _seite_voll
	if _mitte.visible or _voll != voll:
		var weich := not _mitte.visible      # beim ersten Bild sofort, beim Umschalten fließend
		_mitte.hide()
		_voll = voll
		_einpassen(0.0 if _voll else 154.0, 0.0 if _voll else -48.0, 0.0 if _voll else 62.0, 0.26 if weich else 0.0)
		os.leiste_zeigen(not _voll)
		_rand_bis = jetzt + 2500             # beim Umschalten kurz zeigen, wo die Leiste liegt
		os._bewegt()
	if _voll and _kopf.visible and _kopf.get_global_rect().has_point(get_global_mouse_position()) and jetzt - os._letzter_zeiger < 2500:
		_rand_bis = maxi(_rand_bis, jetzt + 1800)
	var ziel := 1.0 if not _voll or jetzt < _rand_bis else 0.0
	if not is_equal_approx(_kopf.modulate.a, ziel):
		_kopf.modulate.a = move_toward(_kopf.modulate.a, ziel, dt * 5.0)
		os._bewegt()                         # sonst bliebe die Leiste bei stehendem Bild sichtbar
	_kopf.visible = _kopf.modulate.a > 0.01
	_bild.ohne_rahmen = _voll and not _kopf.visible
