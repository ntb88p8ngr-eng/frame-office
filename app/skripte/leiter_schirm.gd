class_name LeiterSchirm
extends MitTastatur
## Die drei Schirme des Büroleiters, 1280x720: 0 was er sagt und tut, 1 der Plan, 2 die Leute.

var teil: int
var _kopf: HBoxContainer
var _tut: Label
var _lauf: RichTextLabel
var _liste: VBoxContainer
var _seite: VBoxContainer
var _frage: PanelContainer
var _fragenr := ""
var _stand := ""


func _init(teil_ := 0) -> void:
	teil = teil_


func aufbauen() -> void:
	_seite = UI.spalte(16)
	rand(30).add_child(_seite)
	match teil:
		0: _haupt()
		_:
			_kopf = UI.zeile(16)
			_seite.add_child(_kopf)
			_liste = UI.spalte(14)
			_seite.add_child(UI.rolle(_liste))
	var neu := func(_a: Variant = null) -> void: _auffrischen()
	Team.geaendert.connect(func(x: Mitarbeiter) -> void:
		if teil == 2 or x == Team.leiter:
			_auffrischen())
	for s in [Team.eingestellt, Team.entlassen]:
		s.connect(neu)
	Team.ziel_geaendert.connect(neu)
	_auffrischen()


func _haupt() -> void:
	_kopf = UI.zeile(16)
	_seite.add_child(_kopf)
	var k := UI.karte(24, Color(0, 0, 0, 0.32), 26)
	k.size_flags_vertical = SIZE_EXPAND_FILL
	_seite.add_child(k)
	var v := UI.spalte(12)
	k.add_child(v)
	_tut = TeamUI.absatz("", 27, 640, UI.TEXT, 2)
	v.add_child(_tut)
	_lauf = TeamUI.laufschrift(25)
	v.add_child(_lauf)
	var z := UI.zeile(12)
	_seite.add_child(z)
	z.add_child(UI.knopf("Ziel setzen", func() -> void: ZielEingabe.oeffnen(flaeche, 960, 27), true, 25))
	z.add_child(UI.knopf("Etwas sagen", _sagen, false, 25))


func _sagen() -> void:
	if Team.leiter == null and Team.leiter_einstellen() == null:
		_tut.text = Team.letzter_fehler
		return
	var v := TeamUI.fenster(flaeche, 900)
	v.add_child(UI.text("Nachricht an " + Team.leiter.name, 36, 700))
	v.add_child(TextEingabe.new("Was soll er wissen?", 27, func(t: String) -> void:
		Team.auftrag(Team.leiter.id, t)
		tastatur(false)
		v.get_meta("fenster").queue_free()))


func _auffrischen() -> void:
	var m := Team.leiter
	match teil:
		0:
			_fragen()
			var s := "%s%s" % [m.zustand, m.id] if m else "leer"
			if s != _stand:
				_stand = s
				UI.leeren(_kopf)
				if m:
					_kopf.add_child(UI.dehnen(TeamUI.kopf(m, 36)))
					_kopf.add_child(TeamUI.zustand(m, 26))
					_kopf.add_child(TeamUI.modell_knopf(flaeche, "leiter", m, true))
					if m.zustand in ["pause", "fehler"]:
						_kopf.add_child(UI.knopf("Weiter", func() -> void: Team.weiter(m.id), true, 23))
					elif m.beschaeftigt():
						_kopf.add_child(UI.knopf("Pause", func() -> void: Team.pause(m.id), false, 23))
				else:
					_kopf.add_child(UI.text("Büroleitung", 40, 720))
					_kopf.add_child(TeamUI.modell_knopf(flaeche, "leiter"))
			if m == null:
				_tut.text = "Der Platz ist frei."
				_lauf.text = "Setz ein Ziel, dann fängt der Büroleiter an. Er plant, stellt Leute ein, verteilt die Arbeit und meldet sich bei Fragen."
				return
			_tut.text = m.taetigkeit
			_tut.add_theme_color_override("font_color", TeamUI.ZUSTANDSFARBEN.get(m.zustand, UI.TEXT).lerp(Color.WHITE, 0.4))
			var t := TeamUI.protokoll(m, 16, ["text", "schritt", "auftrag", "frage", "antwort", "fehler"], 700)
			if t != _lauf.text:
				_lauf.text = t
		1:
			var s := JSON.stringify([Team.plan, Team.ziel_stand, Team.ziel, Team.leute.map(func(x: Mitarbeiter) -> String: return x.name)])
			if s == _stand:
				return
			_stand = s
			UI.leeren(_kopf)
			UI.leeren(_liste)
			_kopf.add_child(UI.text("Plan", 40, 720))
			_kopf.add_child(TeamUI.balken(Team.ziel_fortschritt(), UI.GRUEN if Team.ziel_stand == "fertig" else UI.AKZENT, 18))
			_kopf.add_child(UI.text("%d %%" % roundi(Team.ziel_fortschritt() * 100), 30, 640))
			if Team.plan.is_empty():
				_liste.add_child(TeamUI.absatz("Hier steht der Plan, sobald der Büroleiter ihn gemacht hat." if Team.ziel else "Noch kein Ziel.", 28, 440, UI.LEISE))
			for p: Dictionary in Team.plan:
				_liste.add_child(TeamUI.planzeile(p, 30))
		2:
			var s := JSON.stringify(Team.leute.map(func(x: Mitarbeiter) -> Array: return [x.id, x.zustand, x.taetigkeit, TeamUI.verbrauch(x)]))
			if s == _stand:
				return
			_stand = s
			UI.leeren(_kopf)
			UI.leeren(_liste)
			_kopf.add_child(UI.dehnen(UI.text("Leute", 40, 720)))
			_kopf.add_child(UI.text("%d von %d Plätzen" % [Team.leute.size(), Team.PLAETZE], 27, 520, UI.LEISE))
			if Team.leute.is_empty():
				_liste.add_child(TeamUI.absatz("Noch niemand eingestellt.", 28, 440, UI.LEISE))
			for x in Team.leute:
				_liste.add_child(_person(x))
	zeichnen.emit()


func _person(x: Mitarbeiter) -> Control:
	var z := UI.zeile(18)
	z.add_child(TeamUI.gesicht(x.farbe, x.name, 62))
	var v := UI.spalte(2)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(v)
	var o := UI.zeile(12)
	o.add_child(UI.text(x.name, 29, 680))
	o.add_child(TeamUI.programm(x, 20))
	o.add_child(TeamUI.einzeiler(x.rolle, 24, 440, UI.LEISE))
	v.add_child(o)
	v.add_child(TeamUI.einzeiler(x.taetigkeit, 24, 450, Color(1, 1, 1, 0.8)))
	var r := UI.spalte(4)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	var za := TeamUI.zustand(x, 21)
	za.size_flags_horizontal = SIZE_SHRINK_END
	r.add_child(za)
	var k := UI.text(TeamUI.verbrauch(x), 21, 480, UI.LEISE)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(k)
	z.add_child(r)
	return z


func _fragen() -> void:
	var m := Team.leiter
	var nr := "%s%s" % [m.frage.get("seit", ""), m.frage.get("text", "")] if m else ""
	if nr == _fragenr:
		return
	_fragenr = nr
	if _frage:
		_frage.queue_free()
		_frage = null
		tastatur(false)
	if m == null or m.frage.is_empty():
		return
	_frage = PanelContainer.new()
	_frage.add_theme_stylebox_override("panel", UI.box(Color(0.16, 0.135, 0.075), 30, 30, Color(1.0, 0.76, 0.25, 0.9)))
	_frage.position = Vector2(30, 128)
	_frage.custom_minimum_size = Vector2(1220, 0)
	flaeche.add_child(_frage)
	var v := UI.spalte(16)
	_frage.add_child(v)
	v.add_child(UI.text("%s fragt dich" % m.name, 26, 680, Color(1.0, 0.82, 0.42)))
	v.add_child(FrageFeld.new(m, 32))
	bewegt()
