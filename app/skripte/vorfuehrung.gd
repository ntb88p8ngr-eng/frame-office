class_name Vorfuehrung
extends MitTastatur
## Leinwand im Präsentationsraum, 1920x1080. Zeigt ein Projekt als Folien und lässt es auf Wunsch von einem Agent erklären.

signal redner(m: Mitarbeiter)          ## null: niemand aus dem Büro, nur eine Stimme
signal ende

var projekt := {}
var folien: Array = []
var nr := 0
var spricht: Mitarbeiter
var erklaert := false                  ## Folien stammen von einem Agent und laufen von selbst weiter
var _pause := false
var _vortrag: Vortrag
var _rede := 0
var _uhr: Timer
var _kopf: HBoxContainer
var _buehne: Control
var _untertitel: Label
var _leiste: HBoxContainer
var _meldung: Label


func aufbauen() -> void:
	var v := UI.spalte(20)
	rand(40, 30).add_child(v)
	_kopf = UI.zeile(16)
	v.add_child(_kopf)
	_buehne = Control.new()
	_buehne.size_flags_vertical = SIZE_EXPAND_FILL
	_buehne.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(_buehne)
	_untertitel = TeamUI.absatz("", 34, 480, UI.TEXT, 3)
	_untertitel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_untertitel.visible = false
	v.add_child(_untertitel)
	_leiste = UI.zeile(14)
	_leiste.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_leiste)
	_uhr = Timer.new()
	_uhr.one_shot = true
	_uhr.timeout.connect(func() -> void: _weiter_von_selbst())
	add_child(_uhr)
	Sprache.vorgelesen.connect(func(n: int) -> void:
		if n == _rede and _rede > 0 and erklaert and not _pause:
			_rede = 0
			_uhr.start(0.7))
	if eigene_tastatur:
		Team.vorfuehrung_gewuenscht.connect(func(id: String, erklaeren_: bool) -> void:
			zeige(id)
			if erklaeren_:
				erklaeren())
	Team.projekt_geaendert.connect(func() -> void:
		if projekt.is_empty():
			_malen())
	_malen()


func zeige(id: String) -> void:
	_schluss()
	projekt = Projekt.finden(id)
	folien = Vortrag.einfach(projekt) if projekt else []
	erklaert = false
	nr = 0
	_malen()


func schliessen() -> void:
	_schluss()
	projekt = {}
	folien = []
	_malen()
	ende.emit()


func _schluss() -> void:
	_uhr.stop()
	_rede = 0
	_pause = false
	if _vortrag:
		_vortrag.queue_free()
		_vortrag = null
	Sprache.verstummen(spricht if spricht else self)
	if spricht or erklaert:
		redner.emit(null)
	spricht = null


func erklaeren(neu := false) -> void:
	if projekt.is_empty() or _vortrag:
		return
	_schluss()
	spricht = Vortrag.redner(projekt)
	redner.emit(spricht)
	var l := [] if neu else Vortrag.gespeichert(projekt)
	if l.is_empty():
		var t := _vortrag_neu()
		_malen("%s bereitet den Vortrag vor …" % (spricht.name if spricht else "Claude"))
		var e := await t.erstellen(projekt, spricht)
		if not is_instance_valid(t) or t != _vortrag:
			return
		_vortrag = null
		t.queue_free()
		if e.has("fehler"):
			spricht = null
			redner.emit(null)
			_malen(e.fehler)
			return
		l = e.folien
	folien = l
	erklaert = true
	nr = 0
	_malen()
	_sprechen()


func _vortrag_neu() -> Vortrag:
	_vortrag = Vortrag.new()
	add_child(_vortrag)
	_vortrag.schritt.connect(func(t: String) -> void:
		if _meldung:
			_meldung.text = t
			zeichnen.emit())
	return _vortrag


func _sprechen() -> void:
	if not erklaert or _pause or nr >= folien.size():
		return
	var t := String(folien[nr].text)
	_rede = Sprache.vorlesen(t, spricht.stimme if spricht else "sage", spricht if spricht else self) if Einst.hole("stimme_agents") else 0
	if _rede == 0:
		_uhr.start(maxf(6.0, t.length() / 14.0) * Cloud.eile)       # ohne Stimme so lange, wie man zum Lesen braucht


func _weiter_von_selbst() -> void:
	if not erklaert or _pause:
		return
	if nr < folien.size() - 1:
		blaettern(1)
	else:
		erklaert = false
		_malen()
		redner.emit(null)
		spricht = null
		ende.emit()


func blaettern(um: int) -> void:
	if folien.is_empty():
		return
	_uhr.stop()
	_rede = 0
	Sprache.verstummen(spricht if spricht else self)
	nr = clampi(nr + um, 0, folien.size() - 1)
	_malen()
	_sprechen()


func pause(an: bool) -> void:
	_pause = an
	if an:
		_uhr.stop()
		_rede = 0
		Sprache.verstummen(spricht if spricht else self)
	else:
		_sprechen()
	_malen()


# ------------------------------------------------------------------ Anzeige
func _malen(meldung := "") -> void:
	UI.leeren(_kopf)
	UI.leeren(_buehne)
	UI.leeren(_leiste)
	_meldung = null
	_untertitel.visible = false
	bewegt(300)
	if projekt.is_empty():
		_auswahl()
		return
	_kopf.add_child(UI.text(projekt.name, 34, 720))
	var w := TeamUI.einzeiler("", 27, 480, UI.LEISE)
	_kopf.add_child(w)
	if spricht:
		_kopf.add_child(TeamUI.gesicht(spricht.farbe, spricht.name, 48))
		_kopf.add_child(UI.text("%s erklärt" % spricht.name, 28, 600))
	elif erklaert:
		_kopf.add_child(UI.text("Claude erklärt", 28, 600))
	if meldung:
		var c := CenterContainer.new()
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_buehne.add_child(c)
		_meldung = TeamUI.absatz(meldung, 40, 560)
		_meldung.custom_minimum_size.x = 1300
		_meldung.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(_meldung)
	elif folien:
		_folie(folien[nr])
	if folien and not meldung:
		_leiste.add_child(UI.symbol("zurueck", blaettern.bind(-1), 76))
		if erklaert:
			_leiste.add_child(UI.symbol("play" if _pause else "pause", func() -> void: pause(not _pause), 76, UI.AKZENT))
		_leiste.add_child(UI.text("%d / %d" % [nr + 1, folien.size()], 28, 600, UI.LEISE))
		_leiste.add_child(UI.symbol("vor", blaettern.bind(1), 76))
	var luft := Control.new()
	luft.custom_minimum_size.x = 40
	_leiste.add_child(luft)
	if not _vortrag:
		_leiste.add_child(UI.knopf("Neu erklären lassen" if erklaert else "Erklären lassen", func() -> void: erklaeren(erklaert), not erklaert, 28))
	_leiste.add_child(UI.knopf("Schließen", schliessen, false, 28))


func _folie(f: Dictionary) -> void:
	var h := UI.zeile(44)
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_buehne.add_child(h)
	var hat_text: bool = not (f.punkte as Array).is_empty() or (not erklaert and f.text != "") or f.bild == ""
	if f.bild:
		var r := UI.karte(10, Color(0, 0, 0, 0.38), 30)
		r.size_flags_horizontal = SIZE_EXPAND_FILL
		r.size_flags_stretch_ratio = 1.7
		var b := BildFeld.new(1600)
		b.zeige(f.bild)
		r.add_child(b)
		h.add_child(r)
	var v := UI.spalte(26)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(TeamUI.absatz(f.titel, 62 if String(f.titel).length() < 26 else 48, 740, UI.TEXT, 4))
	if hat_text:
		for p: String in f.punkte:
			var z := UI.zeile(20)
			var k := Control.new()
			k.custom_minimum_size = Vector2(18, 40)
			k.draw.connect(func() -> void: k.draw_circle(Vector2(8, 24), 7, UI.AKZENT, true, -1, true))
			z.add_child(k)
			z.add_child(TeamUI.absatz(p, 34, 520, UI.TEXT, 3))
			v.add_child(z)
		if not erklaert and f.text:
			v.add_child(TeamUI.absatz(f.text, 32, 440, Color(1, 1, 1, 0.78), 14))
	_untertitel.visible = erklaert and f.text != ""
	_untertitel.text = f.text


func _auswahl() -> void:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_buehne.add_child(c)
	var v := UI.spalte(22)
	c.add_child(v)
	var t := UI.text("Was möchtest du sehen?", 56, 700)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var l := Projekt.alle().slice(0, 5)
	if l.is_empty():
		var a := UI.text("Noch keine Projekte. Sobald das Büro etwas gebaut hat, kannst du es dir hier zeigen lassen.", 30, 440, UI.LEISE)
		v.add_child(a)
	for p in l:
		var b := UI.knopf("%s   ·   %s" % [p.name, TeamUI.datum(int(p.get("beginn", 0)))], func() -> void: zeige(p.id), false, 32)
		b.custom_minimum_size = Vector2(900, 84)
		v.add_child(b)


func _exit_tree() -> void:
	Sprache.verstummen(spricht if spricht else self)
