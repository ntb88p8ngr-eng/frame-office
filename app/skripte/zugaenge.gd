class_name Zugaenge
extends VBoxContainer
## Liste der KI-Anbieter mit Feldern für die API-Keys.

var _zeilen := {}


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(_claude_abo())
	for a: String in Ki.ANBIETER:
		add_child(_anbieter(a))


## Claude über das eigene Abo: installieren, anmelden, benutzen
func _claude_abo() -> Control:
	var k := UI.karte(26, UI.KARTE, 30)
	var v := UI.spalte(14)
	k.add_child(v)
	var malen := func() -> void:
		UI.leeren(v)
		var z := UI.zeile(18)
		v.add_child(z)
		var t := UI.text("Claude-Abo", 32, 680)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		z.add_child(t)
		z.add_child(UI.text(Abo.text() if Abo.stand == "bereit" or Abo.beschaeftigt == "laedt" else "", 25, 560, UI.GRUEN if Abo.stand == "bereit" else UI.LEISE))
		if Abo.beschaeftigt or Abo.stand != "bereit":
			v.add_child(TeamUI.absatz(Abo.text(), 26, 480, UI.LEISE))
		if Abo.fehler:
			v.add_child(TeamUI.absatz(Abo.fehler, 25, 450, UI.ROT))
		var h := UI.zeile(14)
		v.add_child(h)
		if Abo.beschaeftigt == "meldet an":
			if Abo.link_da():
				h.add_child(UI.knopf("Anmeldung öffnen", Abo.erneut.bind(_browser), true, 26))
			h.add_child(UI.knopf("Abbrechen", Abo.anmeldung_abbrechen, false, 26))
		elif Abo.beschaeftigt.is_empty():
			match Abo.stand:
				"fehlt":
					h.add_child(UI.knopf("Claude Code installieren", Abo.installieren, true, 26))
				"abgemeldet":
					h.add_child(UI.knopf("Mit meinem Abo anmelden", func() -> void: Abo.anmelden(_browser), true, 26))
				"bereit":
					for w: Array in [["Automatisch", "auto"], ["Immer Abo", "abo"], ["Nur API-Key", "api"]]:
						h.add_child(UI.knopf(w[0], func() -> void:
							Einst.setze("claude_weg", w[1])
							Abo.geaendert.emit(), Einst.hole("claude_weg") == w[1], 26))
					h.add_child(UI.knopf("Abmelden", Abo.abmelden, false, 26))
			h.add_child(UI.symbol("neu", func() -> void: Abo.pruefen(), 60))
		v.add_child(TeamUI.absatz("Für die Claude-App und ChefAI. Es läuft über das offizielle Claude Code auf der Brille und zählt zu den Limits deines Abos. Du meldest dich auf der Seite von Anthropic an, Frame Office sieht dein Passwort nie. Die Agents im Büro arbeiten in der Cloud und brauchen weiter einen API-Key.", 24, 440, UI.LEISE))
	malen.call()
	Abo.geaendert.connect(malen)
	k.tree_exiting.connect(func() -> void: Abo.geaendert.disconnect(malen))
	Abo.pruefen()
	return k


## Die Anmeldung auf genau dem Monitor öffnen, auf dem sie angefordert wurde.
func _browser(adresse: String) -> void:
	var hier: Node = self
	while hier and not hier is ChefOS:
		hier = hier.get_parent()
	if hier is ChefOS:
		hier.webapp({"id": "web:claude-konto", "name": "Claude-Anmeldung", "anmeldung": true, "web": adresse, "symbol": "kachel:chat:c25a34"})
		return
	var h: Node = get_tree().current_scene
	if h and h.has_method("web_fenster"):
		h.web_fenster(adresse)
	else:
		OS.shell_open(adresse)


func _anbieter(a: String) -> Control:
	var i: Dictionary = Ki.ANBIETER[a]
	var k := UI.karte(26, UI.KARTE, 30)
	var v := UI.spalte(14)
	k.add_child(v)
	var z := UI.zeile(18)
	v.add_child(z)
	var p := Control.new()
	p.custom_minimum_size = Vector2(26, 26)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.draw.connect(func() -> void: p.draw_circle(Vector2(13, 13), 12, i.farbe, true, -1, true))
	z.add_child(p)
	z.add_child(UI.text(i.programm, 32, 680))
	var f := UI.text(i.firma, 25, 440, UI.LEISE)
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(f)
	var s := UI.text("", 25, 560, UI.LEISE)
	z.add_child(s)
	if a == "eigener":
		var u := LineEdit.new()
		u.placeholder_text = "Adresse, z. B. http://192.168.1.20:11434/v1"
		u.text = Ki.url(a)
		u.text_submitted.connect(func(t: String) -> void:
			Ki.setze_url(a, t)
			_pruefen(a, s))
		v.add_child(u)
	var h := UI.zeile(14)
	v.add_child(h)
	var e := LineEdit.new()
	e.secret = true
	e.placeholder_text = "API-Key" + (" (falls nötig)" if a == "eigener" else "")
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(e)
	var nehmen := func(t: String) -> void:
		if t.strip_edges() and not t.begins_with("•"):
			Ki.setze_schluessel(a, t)
			e.text = ""
			get_viewport().gui_release_focus()
			_stand(a, e, s)
			_pruefen(a, s)
	e.text_submitted.connect(nehmen)
	h.add_child(UI.knopf("Einfügen", func() -> void: _aus_ablage(nehmen, s), false, 26))
	h.add_child(UI.knopf("Vom Handy", func() -> void: SchwebeTastatur.jetzt.empfangen(nehmen), false, 26))
	h.add_child(UI.knopf("Sichern", func() -> void: nehmen.call(e.text), true, 26))
	h.add_child(UI.symbol("loeschen", func() -> void:
		Ki.setze_schluessel(a, "")
		_stand(a, e, s), 68))
	_stand(a, e, s)
	return k


func _aus_ablage(nehmen: Callable, s: Label) -> void:
	var t := (await Zwischenablage.holen()).strip_edges()
	if not is_instance_valid(s):
		return
	# Ein Key ist ein Wort. Liegt etwas anderes in der Ablage, soll es keinen guten Key überschreiben.
	if t.length() < 8 or t.length() > 400 or " " in t or "\n" in t:
		s.text = "In der Zwischenablage liegt kein Key"
		s.add_theme_color_override("font_color", UI.ROT)
		return
	nehmen.call(t)


func _stand(a: String, e: LineEdit, s: Label) -> void:
	var da := Ki.schluessel(a)
	e.placeholder_text = "Key hinterlegt (endet auf %s)" % da.right(4) if da.length() > 8 else "API-Key"
	s.text = "eingerichtet" if Ki.bereit(a) else ""
	s.add_theme_color_override("font_color", UI.GRUEN if Ki.bereit(a) else UI.LEISE)


func _pruefen(a: String, s: Label) -> void:
	s.text = "prüfe …"
	s.add_theme_color_override("font_color", UI.LEISE)
	var f: String = await Ki.modelle_laden(a)
	if not is_instance_valid(s):
		return
	s.text = "funktioniert, %d Modelle" % Ki.modelle[a].size() if f.is_empty() else f
	s.add_theme_color_override("font_color", UI.GRUEN if f.is_empty() else UI.ROT)
