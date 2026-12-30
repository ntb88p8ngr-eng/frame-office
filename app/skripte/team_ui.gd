class_name TeamUI
extends RefCounted
## Bausteine für alle Schirme rund um die KI-Leute.

const ZUSTANDSFARBEN := {"kommt": Color(0.62, 0.70, 0.86), "bereit": Color(0.35, 0.84, 0.55), "denkt": Color(0.45, 0.70, 1.0), "arbeitet": Color(0.30, 0.66, 1.0), "wartet": Color(0.62, 0.70, 0.86), "frage": Color(1.0, 0.76, 0.25), "pause": Color(0.72, 0.74, 0.80), "fehler": Color(1.0, 0.45, 0.42)}
const FENSTER := Color(0.12, 0.13, 0.17)


static func geld(x: Variant) -> String:
	return ("%.2f $" % float(x)).replace(".", ",")


static func zahl(n: int) -> String:
	if n < 1000:
		return str(n)
	if n < 1000000:
		return (("%.1f" % (n / 1000.0)).replace(".", ",").trim_suffix(",0") if n < 100000 else str(roundi(n / 1000.0))) + " Tsd."
	return ("%.1f" % (n / 1000000.0)).replace(".", ",") + " Mio."


static func dauer(s: int) -> String:
	if s < 60:
		return "%d Sek." % s
	@warning_ignore("integer_division")
	return "%d Min." % (s / 60) if s < 3600 else "%d Std. %d Min." % [s / 3600, s / 60 % 60]


static func _ortszeit(zeit: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(zeit + int(Time.get_time_zone_from_system().bias) * 60)


static func uhrzeit(zeit: int) -> String:
	var d := _ortszeit(zeit)
	return "%02d:%02d" % [d.hour, d.minute]


static func datum(zeit: int) -> String:
	var d := _ortszeit(zeit)
	return "%d. %s %d" % [d.day, ChefOS.MONATE[int(d.month) - 1], d.year]


## Preise nur, wenn der Anbieter sie meldet
static func verbrauch(m: Mitarbeiter) -> String:
	var t := zahl(m.tokens_ein + m.tokens_aus) + " Tokens"
	return "%s  ·  %s" % [geld(m.kosten), t] if m.preis_bekannt else t


static func absatz(t: String, groesse := 26, gewicht := 450, farbe := UI.TEXT, zeilen := 0) -> Label:
	var l := UI.text(t, groesse, gewicht, farbe)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if zeilen > 0:
		l.max_lines_visible = zeilen
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	return l


## Eine Zeile, die sich dem Platz anpasst und am Ende gekürzt wird
static func einzeiler(t: String, groesse := 26, gewicht := 450, farbe := UI.TEXT) -> Label:
	var l := UI.text(t.replace("\n", " "), groesse, gewicht, farbe)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func marke(t: String, farbe: Color, groesse := 22) -> PanelContainer:
	var p := PanelContainer.new()
	var s := UI.box(Color(farbe, 0.20), groesse)
	s.content_margin_left = groesse * 0.7
	s.content_margin_right = groesse * 0.7
	s.content_margin_top = groesse * 0.22
	s.content_margin_bottom = groesse * 0.22
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UI.text(t, groesse, 620, farbe.lerp(Color.WHITE, 0.45)))
	return p


static func zustand(m: Mitarbeiter, groesse := 22) -> PanelContainer:
	return marke(Mitarbeiter.ZUSTAENDE.get(m.zustand, m.zustand), ZUSTANDSFARBEN.get(m.zustand, UI.TEXT), groesse)


static func programm(m: Mitarbeiter, groesse := 22) -> PanelContainer:
	return marke(m.programm, Ki.ANBIETER[m.anbieter].farbe if Ki.ANBIETER.has(m.anbieter) else UI.TEXT, groesse)


static func gesicht(farbe: Color, name_: String, d := 64) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_circle(Vector2(d, d) / 2, d / 2.0, farbe, true, -1, true)
		var f := UI.schrift(720)
		var g := int(d * 0.46)
		c.draw_string(f, Vector2(0, d / 2.0 + f.get_ascent(g) * 0.37), name_.left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, d, g, Color(0.07, 0.06, 0.08)))
	return c


static func balken(anteil: float, farbe := UI.AKZENT, hoehe := 14) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(60, hoehe)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_style_box(UI.box(Color(1, 1, 1, 0.13), hoehe), Rect2(0, 0, c.size.x, hoehe))
		if anteil > 0.0:
			c.draw_style_box(UI.box(farbe, hoehe), Rect2(0, 0, maxf(hoehe, c.size.x * clampf(anteil, 0, 1)), hoehe)))
	return c


## Kopfzeile einer Person: Gesicht, Name, Programm, Rolle
static func kopf(m: Mitarbeiter, groesse := 34) -> HBoxContainer:
	var z := UI.zeile(int(groesse * 0.5))
	z.add_child(gesicht(m.farbe, m.name, int(groesse * 1.9)))
	var v := UI.spalte(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	z.add_child(v)
	var o := UI.zeile(14)
	o.add_child(UI.text(m.name, groesse, 720))
	o.add_child(programm(m, int(groesse * 0.62)))
	v.add_child(o)
	v.add_child(einzeiler(m.rolle, int(groesse * 0.72), 450, UI.LEISE))
	return z


const SCHRITTZEICHEN := {"offen": Color(1, 1, 1, 0.35), "laeuft": Color(0.30, 0.66, 1.0), "fertig": Color(0.35, 0.84, 0.55)}


## Zeichen vor einem Planschritt: leerer Kreis, halber Kreis, Haken
static func schrittzeichen(stand: String, d := 34) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var f: Color = SCHRITTZEICHEN.get(stand, Color.WHITE)
		var o := Vector2(d, d) / 2
		if stand == "fertig":
			c.draw_circle(o, d * 0.46, f, true, -1, true)
			c.draw_polyline(PackedVector2Array([o + Vector2(-0.2, 0.02) * d, o + Vector2(-0.05, 0.17) * d, o + Vector2(0.22, -0.15) * d]), Color(0.03, 0.12, 0.06), d * 0.1, true)
		else:
			c.draw_arc(o, d * 0.40, 0, TAU, 32, f, d * 0.09, true)
			if stand == "laeuft":
				c.draw_circle(o, d * 0.20, f, true, -1, true))
	return c


static func planzeile(s: Dictionary, groesse := 28, zeilen := 2) -> HBoxContainer:
	var z := UI.zeile(18)
	z.add_child(schrittzeichen(s.stand, int(groesse * 1.25)))
	z.add_child(absatz(s.titel, groesse, 560 if s.stand == "laeuft" else 450, UI.LEISE if s.stand == "fertig" else UI.TEXT, zeilen))
	if s.wer:
		var m: Mitarbeiter = Team.nach_name(s.wer)
		z.add_child(marke(s.wer, m.farbe if m else Color(0.7, 0.74, 0.82), int(groesse * 0.8)))
	return z


## Mehrzeilige Felder: „Fertig“ auf der Bildschirmtastatur schließt sie, statt eine neue Zeile zu beginnen
static func fertig_schliesst(feld: TextEdit) -> void:
	feld.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ENTER and e.has_meta("schirm"):
			feld.accept_event()
			for t in feld.get_viewport().find_children("*", "PanelContainer", true, false):
				if t is Tastatur and t.is_visible_in_tree():
					t.schliessen.emit())


## Sagt dem Schirm, in dem k steckt, dass er sich neu zeichnen soll
static func neu_zeichnen(k: Node) -> void:
	while k:
		if k is MitTastatur:
			k.zeichnen.emit()
			return
		k = k.get_parent()


## Runder Mikrofonknopf: rot, solange er zuhört
static func mikro_an(b: Button, an: bool) -> void:
	var f := UI.ROT.darkened(0.08) if an else UI.AKZENT
	for z: Array in [["normal", f], ["hover", f.lerp(Color.WHITE, 0.12)], ["pressed", f.lerp(Color.WHITE, 0.25)]]:
		(b.get_theme_stylebox(z[0]) as StyleBoxFlat).bg_color = z[1]


## Verdunkelter Hintergrund mit Karte in der Mitte. Rückgabe: Spalte für den Inhalt, schließt beim Tippen daneben.
static func fenster(wo: Control, breite: float, zu := true) -> VBoxContainer:
	if wo.size.x > 400.0:                      # auf dem Monitor im Hochformat ist die App schmaler als manches Fenster
		breite = minf(breite, wo.size.x - 60.0)
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.62)
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	if zu:
		g.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				g.queue_free())
	var m := CenterContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(m)
	var k := UI.karte(36, FENSTER, 38)
	k.custom_minimum_size.x = breite
	m.add_child(k)
	var v := UI.spalte(20)
	v.set_meta("fenster", g)
	k.add_child(v)
	wo.add_child(g)
	return v


## Knöpfe, von denen genau einer gewählt ist
static func wahl(namen: Array, werte: Array, jetzt: Variant, tun: Callable, groesse := 25) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_constant_override("h_separation", 12)
	f.add_theme_constant_override("v_separation", 12)
	var knoepfe := []
	var stand := [jetzt]
	var malen := func() -> void:
		for i in knoepfe.size():
			var an: bool = typeof(werte[i]) == typeof(stand[0]) and werte[i] == stand[0]
			var s := UI.box(Color(UI.AKZENT, 0.88) if an else UI.KARTE_HELL, 20, 16)
			s.content_margin_left = 24
			s.content_margin_right = 24
			knoepfe[i].add_theme_stylebox_override("normal", s)
			for c in ["font_color", "font_hover_color", "font_pressed_color"]:
				knoepfe[i].add_theme_color_override(c, Color(0.09, 0.04, 0) if an else UI.TEXT)
			if an:
				knoepfe[i].add_theme_stylebox_override("hover", s)
			else:
				knoepfe[i].remove_theme_stylebox_override("hover")
	for i in namen.size():
		var b := UI.knopf(namen[i], func() -> void:
			stand[0] = werte[i]
			malen.call()
			tun.call(werte[i]), false, groesse)
		knoepfe.append(b)
		f.add_child(b)
	malen.call()
	return f


const ARTFARBEN := {"auftrag": "#ffb98a", "text": "#f2f4f8", "schritt": "#8fc2ff", "ausgabe": "#8f97a8", "frage": "#ffcf5c", "antwort": "#7fdca2", "fehler": "#ff9088", "info": "#a7aebd"}


## Protokoll als Text für RichTextLabel, neuestes unten
static func protokoll(m: Mitarbeiter, anzahl: int, arten: Array = [], je := 400) -> String:
	var aus := PackedStringArray()
	for e: Dictionary in m.protokoll.filter(func(x: Dictionary) -> bool: return arten.is_empty() or x.art in arten).slice(-anzahl):
		var t := String(e.text).left(je) + ("…" if String(e.text).length() > je else "")
		if e.art in ["ausgabe", "schritt"]:
			t = t.replace("\n", "  ").left(220)
		aus.append("[color=#6f7788]%s[/color]  [color=%s]%s[/color]" % [uhrzeit(int(e.zeit)), ARTFARBEN.get(e.art, "#ffffff"), ChatAnsicht._bb(t)])
	if m.live.strip_edges():
		aus.append("[color=#f2f4f8]%s[/color]" % ChatAnsicht._bb(m.live.right(900)))
	return "\n".join(aus)


## Textfläche, die beim neuesten Eintrag bleibt
static func laufschrift(groesse := 24) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_following = true
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_override("normal_font", UI.schrift(440))
	r.add_theme_font_override("bold_font", UI.schrift(700))
	r.add_theme_font_size_override("normal_font_size", groesse)
	r.add_theme_font_size_override("bold_font_size", groesse)
	r.add_theme_constant_override("line_separation", 6)
	return r


static func ueberschrift(t: String, groesse := 22) -> Label:
	return UI.text(t, groesse, 660, UI.LEISE)


static func anbietername(a: String) -> String:
	if a == "abo":
		return "Claude-Abo"
	if a == "openai":
		return "OpenAI"
	return Ki.ANBIETER[a].programm if Ki.ANBIETER.has(a) else "Automatisch"


## Dieselbe Auswahl auf den PCs, in der Überwachung und bei der Zielvergabe.
## Ein leerer Anbieter erhält die bisherige automatische Wahl.
static func modell_knopf(wo: Control, art: String, m: Mitarbeiter = null, kurz := false) -> Button:
	var b := UI.knopf("", Callable(), false, 23)
	var malen := func() -> void:
		var a: String = m.anbieter if m else Einst.hole(art + "_anbieter")
		var id: String = m.modell if m else Einst.hole(art + "_modell")
		b.text = ("Modell" if kurz else anbietername(a) + (" · " + Ki.modellname(a, id).left(21) if id else "")) + "  ▾"
		b.tooltip_text = anbietername(a) + " " + id
	malen.call()
	b.pressed.connect(func() -> void:
		var v := fenster(wo, 860)
		var kopfzeile := UI.zeile(12)
		v.add_child(kopfzeile)
		var name_: String = m.name if m else {"leiter": "Büroleitung", "agent": "Neue Agents", "helfer": "ChefAI"}[art]
		kopfzeile.add_child(UI.dehnen(UI.text("Modell für " + name_, 31, 680)))
		kopfzeile.add_child(UI.symbol("zu", v.get_meta("fenster").queue_free, 54))
		var a: String = m.anbieter if m else Einst.hole(art + "_anbieter")
		var id: String = m.modell if m else Einst.hole(art + "_modell")
		var optionen := Ki.verfuegbare()
		if art == "helfer" and Abo.stand == "bereit":
			optionen.push_front("abo")
		if not m:
			optionen.push_front("")
		if optionen.is_empty():
			v.add_child(absatz("Trag zuerst einen API-Key unter Einstellungen → KI-Zugänge ein."))
			return
		var hinweis := absatz("", 23, 460, UI.LEISE)
		var liste := UI.spalte(8)
		var rolle := UI.rolle(liste)
		rolle.custom_minimum_size.y = clampf(wo.size.y * 0.41, 195, 460)
		var speichern := func(anbieter: String, modell: String) -> void:
			if not is_instance_valid(b) or b.is_queued_for_deletion():
				v.get_meta("fenster").queue_free()
				return
			if m:
				var grund := Team.modell_wechseln(m, anbieter, modell)
				if grund:
					hinweis.text = grund
					return
			else:
				Einst.setze(art + "_anbieter", anbieter)
				Einst.setze(art + "_modell", modell)
			malen.call()
			v.get_meta("fenster").queue_free()
			neu_zeichnen(wo)
		var laden := func(neu: String) -> void:
			var nr := int(liste.get_meta("anfrage", 0)) + 1
			liste.set_meta("anfrage", nr)
			UI.leeren(liste)
			rolle.scroll_vertical = 0
			hinweis.text = "Ein Wechsel startet ein neues Modellgespräch. Aufgaben und Protokoll bleiben erhalten." if m else "Die Auswahl gilt für neue Aufträge."
			if neu.is_empty():
				hinweis.text = "Zugänge hinterlegst du unter Einstellungen → KI-Zugänge."
				liste.add_child(UI.knopf("Automatisch auswählen", speichern.bind("", ""), a == "", 25))
				return
			var modelle := []
			if neu == "abo":
				for alias: String in ["haiku", "sonnet", "opus", "fable"]:
					modelle.append({"id": alias, "name": alias.capitalize()})
			else:
				if not Ki.modelle.has(neu):
					hinweis.text = "Lade Modelle von " + anbietername(neu) + " …"
					var fehler: String = await Ki.modelle_laden(neu)
					if not is_instance_valid(liste) or liste.get_meta("anfrage") != nr:
						return
					if fehler:
						hinweis.text = fehler
						return
					hinweis.text = "Wähle ein Modell von " + anbietername(neu) + "."
				modelle = Ki.modelle.get(neu, [])
			for x: Dictionary in modelle:
				var taste := UI.knopf(String(x.name).left(48), speichern.bind(neu, x.id), a == neu and id == x.id, 25)
				taste.tooltip_text = x.id
				liste.add_child(taste)
			neu_zeichnen(wo)
		var aktiv: String = a if a in optionen else optionen[0]
		v.add_child(wahl(optionen.map(anbietername), optionen, aktiv, laden, 23))
		v.add_child(hinweis)
		v.add_child(rolle)
		laden.call(aktiv)
		neu_zeichnen(wo))
	return b
