extends WidgetBasis
## Letzte Commits der Agents aus den freigegebenen Repos, mit Name und Farbe der Figur.

var _i: VBoxContainer


func bauen() -> void:
	flaeche(Color(0.07, 0.085, 0.115, 0.85), 24)
	_i = UI.spalte(8)
	add_child(_i)
	Github.geaendert.connect(_zeigen)
	_zeigen()


func oeffnet() -> Array:
	return ["github", "commits"]


func takt(s: int) -> void:
	if s % 300 == 0 or Github.geholt == 0.0:
		Github.laden()


func _zeigen() -> void:
	var l := Github.commits.filter(func(c: Dictionary) -> bool: return c.agent != "")
	var satz := "Tippen und anmelden" if not Github.verbunden() else "Noch kein Repo freigegeben" if Github.freigegebene().is_empty() else "Noch keine Commits der Agents"
	if not anders([l.slice(0, 7), satz]):
		return
	UI.leeren(_i)
	_i.add_child(zeile_kurz("Letzte Commits", 26, 680))
	if l.is_empty():
		_i.add_child(zeile_kurz(satz, 25, 460, HELL))
		return
	for c: Dictionary in l.slice(0, 7 if gross() else 2):
		var z := UI.zeile(14)
		var p := Control.new()
		p.custom_minimum_size = Vector2(12, 48)
		p.mouse_filter = MOUSE_FILTER_IGNORE
		var f := Chronik.farbe(c.agent)
		p.draw.connect(func() -> void: p.draw_style_box(UI.box(f, 6), Rect2(0, 2, 10, p.size.y - 4)))
		z.add_child(p)
		var v := UI.spalte(-2)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(zeile_kurz(c.titel, 24, 560))
		v.add_child(zeile_kurz("%s · %s" % [c.agent, c.repo.get_slice("/", 1)], 20, 460, HELL))
		z.add_child(v)
		_i.add_child(z)
