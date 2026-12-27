extends WidgetBasis
## Wie viele Leute arbeiten und ob jemand auf eine Antwort wartet.

var _i: VBoxContainer
var _faellig := true


func bauen() -> void:
	flaeche(Color(0.16, 0.18, 0.46, 0.78), 24)
	_i = UI.spalte(0 if klein() else 4)
	add_child(_i)
	for s in [Team.eingestellt, Team.entlassen, Team.geaendert, Team.frage_gestellt, Team.frage_beantwortet]:
		s.connect(func(_m: Mitarbeiter) -> void: _faellig = true)
	Team.ziel_geaendert.connect(func() -> void: _faellig = true)
	_zeigen()


func oeffnet() -> Array:
	return ["ueberwachung"]


func takt(s: int) -> void:
	if _faellig or s % 20 == 0:
		_zeigen()


func _zeigen() -> void:
	_faellig = false
	var l := Team.alle()
	var arbeiten := l.filter(func(m: Mitarbeiter) -> bool: return m.zustand in ["denkt", "arbeitet"]).size()
	var fragen := Team.fragende()
	var satz := ""
	if fragen:
		satz = "%s fragt: %s" % [fragen[0].name, String(fragen[0].frage.get("text", "")).replace("\n", " ")]
	elif Team.ziel and Team.ziel_stand != "fertig":
		satz = "Ziel: " + Team.ziel.replace("\n", " ")
	elif l.is_empty():
		satz = "Noch niemand eingestellt"
	else:
		satz = "Alles ruhig" if arbeiten == 0 else "Keine offenen Fragen"
	if not anders([l.size(), arbeiten, fragen.size(), satz, l.map(func(m: Mitarbeiter) -> String: return m.zustand)]):
		return
	UI.leeren(_i)
	if klein():
		_i.add_child(zeile_kurz("Agents", 25, 680))
		_i.add_child(dehner())
		_i.add_child(UI.text(str(arbeiten), 50, 620))
		_i.add_child(zeile_kurz("arbeiten" if arbeiten != 1 else "arbeitet", 23, 500, HELL))
		_i.add_child(zeile_kurz("%d offene Frage%s" % [fragen.size(), "" if fragen.size() == 1 else "n"] if fragen else "keine Fragen", 23, 620, UI.AKZENT.lightened(0.25) if fragen else HELL))
		return
	var k := UI.zeile(12)
	k.add_child(zeile_kurz("Agents", 28, 680))
	if fragen:
		var m := PanelContainer.new()
		var b := UI.box(UI.AKZENT, 18, 6)
		b.content_margin_left = 16
		b.content_margin_right = 16
		m.add_theme_stylebox_override("panel", b)
		m.mouse_filter = MOUSE_FILTER_IGNORE
		m.add_child(UI.text("%d Frage%s" % [fragen.size(), "" if fragen.size() == 1 else "n"], 23, 700, Color(0.1, 0.05, 0)))
		k.add_child(m)
	_i.add_child(k)
	_i.add_child(dehner())
	var p := Control.new()
	p.custom_minimum_size = Vector2(0, 40)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.draw.connect(func() -> void:
		for i in l.size():
			var m: Mitarbeiter = l[i]
			var an := m.zustand in ["denkt", "arbeitet"]
			p.draw_circle(Vector2(18 + i * 46, 20), 16, Color(m.farbe, 1.0 if an else 0.4), true, -1, true)
			if m.frage:
				p.draw_arc(Vector2(18 + i * 46, 20), 19, 0, TAU, 32, UI.AKZENT, 4, true))
	if l:
		_i.add_child(p)
	_i.add_child(zeile_kurz("%d von %d arbeiten" % [arbeiten, l.size()] if l else "Niemand da", 27, 620))
	_i.add_child(zeile_kurz(satz, 23, 460, HELL))
