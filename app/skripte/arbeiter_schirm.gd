class_name ArbeiterSchirm
extends MitTastatur
## PC eines Agents, 1280x720: Aufgabe, laufender Prompt, was gerade passiert, letztes Bild, Frage an den Chef.

var platz: int
var raum := ""                     ## hier steht der Bildschirm; arbeitet das Team woanders, bleibt der Platz leer
var m: Mitarbeiter
var _seite: Control
var _kopf: HBoxContainer
var _aufgabe: Label
var _fortschritt: HBoxContainer
var _tut: Label
var _lauf: RichTextLabel
var _prompt: Label
var _prompttitel: Label
var _werte: Label
var _bild: BildFeld
var _bildkarte: PanelContainer
var _schlange: Label
var _knoepfe: HBoxContainer
var _frage: PanelContainer
var _links: VBoxContainer
var _fragenr := ""
var _stand := ""
var _war_hier := true


func _init(platz_ := 0, raum_ := "") -> void:
	platz = platz_
	raum = raum_


func aufbauen() -> void:
	Team.eingestellt.connect(_wechsel)
	Team.entlassen.connect(_wechsel)
	Team.projekt_geaendert.connect(func() -> void: _wechsel(null))
	Team.geaendert.connect(func(x: Mitarbeiter) -> void:
		if x == m:
			_auffrischen())
	Team.bild_neu.connect(func(x: Mitarbeiter, _p: String) -> void:
		if x == m:
			_auffrischen())
	# Zeitangaben laufen weiter, auch wenn sich sonst nichts tut
	var t := Timer.new()
	t.wait_time = 20
	t.autostart = true
	t.timeout.connect(func() -> void:
		if m and m.beschaeftigt():
			_zahlen())
	add_child(t)
	_wechsel(null)


func _wechsel(x: Mitarbeiter) -> void:
	if x and x.platz != platz:
		return
	var hier := _hier()
	var neu := Team.auf_platz(platz) if hier else null
	if neu == m and _seite and hier == _war_hier:
		return
	_war_hier = hier
	m = neu
	if _seite:
		_seite.queue_free()
	_fragenr = ""
	_stand = ""
	_seite = Control.new()
	_seite.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_seite.mouse_filter = MOUSE_FILTER_IGNORE
	flaeche.add_child(_seite)
	if m:
		_besetzt()
		_auffrischen()
	else:
		_leer()
	bewegt()


func _hier() -> bool:
	return raum.is_empty() or Mitarbeiter.raum_von(platz) == raum


func _leer() -> void:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_seite.add_child(c)
	var v := UI.spalte(16)
	c.add_child(v)
	var hier := _hier()
	var a := UI.text("Platz frei" if hier else "Gerade nicht besetzt", 64 if hier else 52, 640)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := UI.text(Mitarbeiter.platzname(platz) if hier else "Das Team arbeitet am Spiel in den Teamräumen auf Etage 42." if raum == "atelier" else "Das Team arbeitet im Animationsstudio auf Etage 44.", 28, 440, UI.LEISE)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	if not hier:
		return
	var k := UI.knopf("Einstellen", _einstellen, true, 32)
	k.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(k)


func _einstellen() -> void:
	var g := UI.rolle(VBoxContainer.new())
	var h := ColorRect.new()
	h.color = UI.GRUND
	h.set_anchors_preset(PRESET_FULL_RECT)
	_seite.add_child(h)
	var r := MarginContainer.new()
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		r.add_theme_constant_override("margin_" + s, 36)
	h.add_child(r)
	r.add_child(g)
	var v: VBoxContainer = g.get_child(0)
	v.add_theme_constant_override("separation", 14)
	var z := UI.zeile(16)
	z.add_child(UI.dehnen(UI.text("Jemanden einstellen", 38, 720)))
	z.add_child(UI.knopf("Abbrechen", func() -> void:
		h.queue_free()
		tastatur(false), false, 24))
	v.add_child(z)
	v.add_child(EinstellForm.new(25, platz))
	bewegt()


func _besetzt() -> void:
	var r := MarginContainer.new()
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	for s in ["left", "right", "top", "bottom"]:
		r.add_theme_constant_override("margin_" + s, 28)
	_seite.add_child(r)
	var v := UI.spalte(16)
	r.add_child(v)
	_kopf = UI.zeile(16)
	v.add_child(_kopf)
	var h := UI.zeile(18)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	# links: Aufgabe und was passiert
	var l := UI.spalte(16)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	_links = l
	var k := UI.karte(20, UI.KARTE, 24)
	l.add_child(k)
	var kv := UI.spalte(8)
	k.add_child(kv)
	kv.add_child(TeamUI.ueberschrift("Aufgabe", 20))
	_aufgabe = TeamUI.absatz("", 27, 560, UI.TEXT, 3)
	kv.add_child(_aufgabe)
	_fortschritt = UI.zeile(14)
	kv.add_child(_fortschritt)
	var k2 := UI.karte(20, Color(0, 0, 0, 0.32), 24)
	k2.size_flags_vertical = SIZE_EXPAND_FILL
	l.add_child(k2)
	var kv2 := UI.spalte(10)
	k2.add_child(kv2)
	_tut = TeamUI.absatz("", 26, 640, Color(0.62, 0.82, 1.0), 2)
	kv2.add_child(_tut)
	_lauf = TeamUI.laufschrift(21)
	kv2.add_child(_lauf)
	# rechts: Bild, Prompt, Zahlen
	var q := UI.spalte(16)
	q.custom_minimum_size.x = 400
	h.add_child(q)
	_bildkarte = UI.karte(8, Color(0, 0, 0, 0.32), 20)
	_bildkarte.custom_minimum_size.y = 226
	_bild = BildFeld.new(800)
	_bildkarte.add_child(_bild)
	q.add_child(_bildkarte)
	var k3 := UI.karte(18, UI.KARTE, 24)
	k3.size_flags_vertical = SIZE_EXPAND_FILL
	q.add_child(k3)
	var kv3 := UI.spalte(6)
	k3.add_child(kv3)
	_prompttitel = TeamUI.ueberschrift("", 20)
	kv3.add_child(_prompttitel)
	_prompt = TeamUI.absatz("", 21, 440, Color(1, 1, 1, 0.82))
	_prompt.size_flags_vertical = SIZE_EXPAND_FILL
	_prompt.clip_text = true
	_prompt.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	kv3.add_child(_prompt)
	_schlange = TeamUI.absatz("", 20, 560, Color(1.0, 0.78, 0.55), 2)
	kv3.add_child(_schlange)
	_werte = TeamUI.absatz("", 21, 520, UI.LEISE)
	q.add_child(_werte)
	_knoepfe = UI.zeile(10)
	q.add_child(_knoepfe)


func _auffrischen() -> void:
	if m == null or _kopf == null:
		return
	var s := "%s|%s|%s" % [m.zustand, m.rolle, m.programm]
	if s != _stand:
		_stand = s
		UI.leeren(_kopf)
		var ko := TeamUI.kopf(m, 34)
		ko.size_flags_horizontal = SIZE_EXPAND_FILL
		_kopf.add_child(ko)
		_kopf.add_child(TeamUI.zustand(m, 25))
		UI.leeren(_knoepfe)
		if m.zustand in ["pause", "fehler"]:
			_knoepfe.add_child(UI.knopf("Weiter", func() -> void: Team.weiter(m.id), true, 22))
		elif m.beschaeftigt():
			_knoepfe.add_child(UI.knopf("Pause", func() -> void: Team.pause(m.id), false, 22))
			_knoepfe.add_child(UI.knopf("Abbrechen", func() -> void: Team.stopp(m.id), false, 22))
		_knoepfe.add_child(TeamUI.modell_knopf(flaeche, "agent", m, true))
		_knoepfe.add_child(UI.knopf("Auftrag geben", _auftrag, m.zustand == "bereit", 22))
	_aufgabe.text = m.aufgabe if m.aufgabe else "Noch keine Aufgabe"
	UI.leeren(_fortschritt)
	_fortschritt.visible = m.fortschritt >= 0 and m.aufgabe != ""
	if _fortschritt.visible:
		_fortschritt.add_child(TeamUI.balken(m.fortschritt, TeamUI.ZUSTANDSFARBEN.get(m.zustand, UI.AKZENT)))
		_fortschritt.add_child(UI.text("%d %%" % roundi(m.fortschritt * 100), 21, 600, UI.LEISE))
	_tut.text = m.taetigkeit
	_tut.add_theme_color_override("font_color", TeamUI.ZUSTANDSFARBEN.get(m.zustand, UI.TEXT).lerp(Color.WHITE, 0.35))
	var t := TeamUI.protokoll(m, 14, ["text", "schritt", "ausgabe", "fehler", "antwort", "info"])
	if m.hinweis:
		t = "[color=#ffcf5c]%s[/color]\n" % m.hinweis + t
	if _lauf.text != t:
		_lauf.text = t
	_prompttitel.text = "Laufender Prompt" if m.beschaeftigt() else "Letzter Prompt"
	_prompt.text = m.prompt.get_slice("\n\nDeine Aufgabe:\n", 1) if "\n\nDeine Aufgabe:\n" in m.prompt else m.prompt if m.prompt else "Noch keiner"
	_schlange.visible = not m.warteschlange.is_empty()
	if m.warteschlange:
		_schlange.text = "Danach: " + m.warteschlange[0] + (" (+%d)" % (m.warteschlange.size() - 1) if m.warteschlange.size() > 1 else "")
	_bild.zeige(m.bilder[-1] if m.bilder else "")
	_bildkarte.visible = not m.bilder.is_empty()
	_zahlen()
	_fragen()
	zeichnen.emit()


func _zahlen() -> void:
	var l := PackedStringArray([Ki.modellname(m.anbieter, m.modell) if m.modell else m.programm])
	if m.beschaeftigt():
		l.append("seit %s, %d Schritte" % [TeamUI.dauer(m.dauer()), m.schritte])
	_werte.text = "%s\n%s" % ["  ·  ".join(l), TeamUI.verbrauch(m)]


func _fragen() -> void:
	var nr := "%s%s" % [m.frage.get("seit", ""), m.frage.get("text", "")]
	if nr == _fragenr:
		return
	_fragenr = nr
	if _frage:
		_frage.queue_free()
		_frage = null
		tastatur(false)
	# Die Frage nimmt den Platz von Aufgabe und Verlauf ein, der Auftrag steht rechts noch im Prompt
	for k: Control in _links.get_children():
		k.visible = m.frage.is_empty() or k == _frage
	if m.frage.is_empty():
		return
	_frage = PanelContainer.new()
	_frage.add_theme_stylebox_override("panel", UI.box(Color(0.16, 0.135, 0.075), 28, 28, Color(1.0, 0.76, 0.25, 0.9)))
	_frage.size_flags_vertical = SIZE_EXPAND_FILL
	_links.add_child(_frage)
	var v := UI.spalte(14)
	_frage.add_child(v)
	v.add_child(UI.text("%s fragt dich" % m.name, 24, 680, Color(1.0, 0.82, 0.42)))
	v.add_child(FrageFeld.new(m, 29))
	bewegt()


func _auftrag() -> void:
	var v := TeamUI.fenster(_seite, 900)
	v.add_child(UI.text("Auftrag für " + m.name, 34, 700))
	if m.beschaeftigt() or m.zustand == "pause":
		v.add_child(TeamUI.absatz("%s arbeitet noch. Dein Auftrag kommt danach dran und stört nicht." % m.name, 24, 440, UI.LEISE))
	v.add_child(TextEingabe.new("Was soll %s tun?" % m.name, 27, func(t: String) -> void:
		Team.auftrag(m.id, t)
		tastatur(false)
		v.get_meta("fenster").queue_free()))
	bewegt()
