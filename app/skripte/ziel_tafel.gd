class_name ZielTafel
extends MitTastatur
## Große Wandtafel beim Büroleiter, 1920x1080: Ziel, Plan mit Namen, Fortschritt, offene Fragen und was er gerade sagt.

var _ziel: Label
var _stand: HBoxContainer
var _knoepfe: HBoxContainer
var _plan: VBoxContainer
var _sagt: Label
var _sagtkopf: HBoxContainer
var _fragen: VBoxContainer
var _geld: VBoxContainer
var _alt := {}


func aufbauen() -> void:
	var v := UI.spalte(24)
	rand(48, 40).add_child(v)
	var o := UI.zeile(24)
	v.add_child(o)
	var t := UI.spalte(6)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	o.add_child(t)
	t.add_child(TeamUI.ueberschrift("Unser Ziel", 28))
	_ziel = TeamUI.absatz("", 52, 720, UI.TEXT, 2)
	t.add_child(_ziel)
	_knoepfe = UI.zeile(14)
	_knoepfe.size_flags_vertical = SIZE_SHRINK_BEGIN
	o.add_child(_knoepfe)
	var fz := UI.zeile(28)
	v.add_child(fz)
	_stand = UI.zeile(20)
	_stand.size_flags_horizontal = SIZE_EXPAND_FILL
	_stand.size_flags_stretch_ratio = 2.6
	fz.add_child(_stand)
	_geld = UI.spalte(6)
	_geld.size_flags_horizontal = SIZE_EXPAND_FILL
	fz.add_child(_geld)
	var h := UI.zeile(28)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	var k := UI.karte(34, UI.KARTE, 36)
	k.size_flags_horizontal = SIZE_EXPAND_FILL
	k.size_flags_stretch_ratio = 1.25
	h.add_child(k)
	var kv := UI.spalte(20)
	k.add_child(kv)
	kv.add_child(TeamUI.ueberschrift("Plan", 28))
	_plan = UI.spalte(20)
	kv.add_child(UI.rolle(_plan))
	var r := UI.spalte(24)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(r)
	var k2 := UI.karte(30, UI.KARTE, 36)
	r.add_child(k2)
	var v2 := UI.spalte(14)
	k2.add_child(v2)
	_sagtkopf = UI.zeile(14)
	v2.add_child(_sagtkopf)
	_sagt = TeamUI.absatz("", 28, 480, UI.TEXT, 4)
	v2.add_child(_sagt)
	var k3 := UI.karte(26, UI.KARTE, 36)
	k3.size_flags_vertical = SIZE_EXPAND_FILL
	r.add_child(k3)
	_fragen = UI.spalte(14)
	k3.add_child(UI.rolle(_fragen))
	var neu := func(_a: Variant = null) -> void: _auffrischen()
	for s in [Team.eingestellt, Team.entlassen, Team.geaendert, Team.frage_gestellt, Team.frage_beantwortet]:
		s.connect(neu)
	Team.ziel_geaendert.connect(neu)
	_auffrischen()


func _anders(n: String, daten: Variant) -> bool:
	var s := JSON.stringify(daten)
	if _alt.get(n) == s:
		return false
	_alt[n] = s
	return true


func _auffrischen() -> void:
	var m := Team.leiter
	if _anders("ziel", [Team.ziel, Team.ziel_stand, Team.plan]):
		_ziel.text = Team.ziel if Team.ziel else "Noch kein Ziel"
		_ziel.add_theme_color_override("font_color", UI.TEXT if Team.ziel else UI.LEISE)
		_ziel.add_theme_font_size_override("font_size", 52 if Team.ziel.length() < 90 else 40)
		UI.leeren(_knoepfe)
		if Team.ziel_stand == "laeuft":
			_knoepfe.add_child(UI.knopf("Alle anhalten", func() -> void: Team.ziel_pause(true), false, 28))
		elif Team.ziel_stand == "pause":
			_knoepfe.add_child(UI.knopf("Weitermachen", func() -> void: Team.ziel_pause(false), true, 28))
		_knoepfe.add_child(UI.knopf("Ziel ändern" if Team.ziel_stand in ["laeuft", "pause"] else "Neues Ziel", func() -> void: ZielEingabe.oeffnen(flaeche, 1240, 34), Team.ziel_stand in ["", "fertig"], 28))
		UI.leeren(_stand)
		_stand.visible = Team.ziel != ""
		_stand.add_child(TeamUI.balken(Team.ziel_fortschritt(), UI.GRUEN if Team.ziel_stand == "fertig" else UI.AKZENT, 24))
		_stand.add_child(UI.text("Erreicht" if Team.ziel_stand == "fertig" else "%d %%" % roundi(Team.ziel_fortschritt() * 100), 32, 680))
	if _anders("plan", [Team.plan, Team.leute.map(func(x: Mitarbeiter) -> String: return x.name), Team.ziel_stand]):
		UI.leeren(_plan)
		if Team.plan.is_empty():
			_plan.add_child(TeamUI.absatz("Der Büroleiter macht gerade einen Plan." if Team.ziel_stand == "laeuft" else "Setz ein Ziel. Der Büroleiter zerlegt es in Schritte, stellt Leute ein und verteilt die Arbeit.", 32, 440, UI.LEISE))
		for s: Dictionary in Team.plan:
			_plan.add_child(TeamUI.planzeile(s, 32))
	var worte := _worte(m)
	if _anders("sagt", [worte, m.zustand if m else "", m.name if m else ""]):
		UI.leeren(_sagtkopf)
		if m:
			_sagtkopf.add_child(TeamUI.gesicht(m.farbe, m.name, 60))
			_sagtkopf.add_child(UI.dehnen(UI.text("%s, Büroleitung" % m.name, 30, 680)))
			_sagtkopf.add_child(TeamUI.zustand(m, 23))
		else:
			_sagtkopf.add_child(UI.text("Büroleitung", 30, 680))
		_sagt.text = worte
	var l := Team.fragende()
	if _anders("fragen", l.map(func(x: Mitarbeiter) -> Array: return [x.id, x.frage.text, x.frage.seit])):
		UI.leeren(_fragen)
		_fragen.add_child(TeamUI.ueberschrift("Offene Fragen" if l.size() < 2 else "Offene Fragen (%d)" % l.size(), 28))
		if l.is_empty():
			_fragen.add_child(TeamUI.absatz("Niemand braucht dich gerade.", 28, 440, UI.LEISE))
		for x: Mitarbeiter in l.slice(0, 3):
			var z := UI.zeile(12)
			z.add_child(TeamUI.gesicht(x.farbe, x.name, 44))
			z.add_child(TeamUI.einzeiler("%s fragt" % x.name, 26, 640, Color(1.0, 0.82, 0.42)))
			_fragen.add_child(z)
			_fragen.add_child(FrageFeld.new(x, 24))
	if _anders("geld", [Team.ziel_kosten, Team.budget_ziel(), Team.ziel_stand]):
		UI.leeren(_geld)
		if Team.ziel:
			var a := Team.ziel_kosten / maxf(Team.budget_ziel(), 0.01)
			_geld.add_child(TeamUI.balken(a, UI.ROT if a > 0.9 else Color(1, 1, 1, 0.5), 12))
			_geld.add_child(TeamUI.einzeiler("Budget: %s von %s verbraucht" % [TeamUI.geld(Team.ziel_kosten), TeamUI.geld(Team.budget_ziel())], 25, 500, UI.LEISE))
	zeichnen.emit()


func _worte(m: Mitarbeiter) -> String:
	if m == null:
		return "Der Platz ist noch frei. Er kommt, sobald du ein Ziel setzt."
	if m.live.strip_edges():
		return m.live.right(420).strip_edges()
	for i in range(m.protokoll.size() - 1, -1, -1):
		if m.protokoll[i].art == "text":
			return String(m.protokoll[i].text).left(420)
	return m.taetigkeit
