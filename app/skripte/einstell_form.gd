class_name EinstellForm
extends VBoxContainer
## Jemanden einstellen: Rolle, Programm, Modell, Name und erste Aufgabe.

signal fertig(m: Mitarbeiter)

var platz := -1
var _s: int
var _rolle := ""
var _anbieter := ""
var _modell := ""
var _eigene: LineEdit
var _name: LineEdit
var _aufgabe: TextEdit
var _modellknopf: Button
var _meldung: Label
var _wo: Control


func _init(schrift := 28, platz_ := -1) -> void:
	_s = schrift
	platz = platz_
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", int(schrift * 0.65))


## wo: Fläche, über der die Modellauswahl aufgeht
func _ready() -> void:
	_wo = self
	while _wo.get_parent() is Control and not _wo is MitTastatur and not _wo is AppBasis:
		_wo = _wo.get_parent()
	var rollen := Team.rollen()
	_rolle = rollen[0].name
	add_child(TeamUI.ueberschrift("Rolle", _s - 4))
	add_child(TeamUI.wahl(rollen.map(func(r: Dictionary) -> String: return r.name) + ["Andere"], rollen.map(func(r: Dictionary) -> String: return r.name) + [""], _rolle, func(w: String) -> void:
		_rolle = w
		_eigene.visible = w.is_empty(), _s - 3))
	_eigene = LineEdit.new()
	_eigene.placeholder_text = "Eigene Rolle, z. B. Übersetzung"
	_eigene.visible = false
	add_child(_eigene)
	add_child(TeamUI.ueberschrift("Programm und Modell", _s - 4))
	var da := Ki.verfuegbare()
	if da.is_empty():
		add_child(TeamUI.absatz("Es ist noch kein API-Key hinterlegt. Trag ihn am Chef-PC unter Einstellungen → KI-Zugänge ein, zum Beispiel den von Anthropic.", _s - 1, 500, UI.ROT.lightened(0.25)))
		return
	_anbieter = "anthropic" if "anthropic" in da else da[0]
	if Einst.hole("agent_anbieter") in da:
		_anbieter = Einst.hole("agent_anbieter")
		_modell = Einst.hole("agent_modell")
	var z := UI.zeile(14)
	add_child(z)
	z.add_child(TeamUI.wahl(da.map(TeamUI.anbietername), da, _anbieter, func(a: String) -> void:
		_anbieter = a
		_modell = ""
		_modelle(), _s - 3))
	_modellknopf = UI.knopf("", _waehlen, false, _s - 3)
	_modellknopf.size_flags_vertical = SIZE_SHRINK_BEGIN
	z.add_child(_modellknopf)
	_aufgabe = TextEdit.new()
	_aufgabe.placeholder_text = "Erste Aufgabe. Beschreib, was entstehen soll. Leer lassen geht auch."
	_aufgabe.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_aufgabe.custom_minimum_size.y = _s * 5.2
	_aufgabe.add_theme_font_size_override("font_size", _s)
	add_child(_aufgabe)
	TeamUI.fertig_schliesst(_aufgabe)
	var u := UI.zeile(14)
	add_child(u)
	_name = LineEdit.new()
	_name.placeholder_text = "Name (freiwillig)"
	_name.max_length = 16
	_name.custom_minimum_size.x = _s * 11
	_name.add_theme_font_size_override("font_size", _s)
	u.add_child(_name)
	_meldung = TeamUI.absatz("", _s - 4, 500, UI.LEISE)
	_meldung.size_flags_vertical = SIZE_SHRINK_CENTER
	u.add_child(_meldung)
	var mik := UI.symbol("mikro", func() -> void: Sprache.umschalten(self, func(t: String) -> void:
		if t:
			_aufgabe.text = (_aufgabe.text + " " + t).strip_edges()), int(_s * 2.4))
	mik.visible = Sprache.hoert()
	u.add_child(mik)
	u.add_child(UI.knopf("Einstellen", _einstellen, true, _s + 1))
	Sprache.zustand.connect(func(_z: String) -> void:
		mik.modulate = Color(1, 0.45, 0.4) if Sprache.besitzer == self and Sprache.nimmt_auf() else Color.WHITE)
	_modelle()


func _modelle() -> void:
	_modellknopf.text = "Lade Modelle …"
	_hinweis()
	var a := _anbieter
	if not Ki.modelle.has(a):
		var f: String = await Ki.modelle_laden(a)
		if a != _anbieter or not is_inside_tree():
			return
		if f:
			_modellknopf.text = "Übliches Modell"
			_meldung.text = f
			return
	if _modell.is_empty() or not (Ki.modelle.get(a, []) as Array).any(func(x: Dictionary) -> bool: return x.id == _modell):
		_modell = Ki.vorschlag(a)
	_modellknopf.text = Ki.modellname(a, _modell) + "  ▾"


func _hinweis() -> void:
	_meldung.text = "Arbeitet auf einer eigenen Maschine in der Cloud, höchstens %s je Auftrag." % TeamUI.geld(Einst.hole("budget_auftrag")) if _anbieter == "anthropic" else "Liest und schreibt nur Dateien, hat keine eigene Maschine."


func _waehlen() -> void:
	if not Ki.modelle.has(_anbieter):
		_modelle()
		return
	var v := TeamUI.fenster(_wo, minf(_wo.size.x * 0.6, 900))
	v.add_child(UI.text("Modell", _s + 8, 700))
	var l := UI.spalte(8)
	var r := UI.rolle(l)
	r.custom_minimum_size.y = _wo.size.y * 0.6
	v.add_child(r)
	for m: Dictionary in Ki.modelle.get(_anbieter, []):
		l.add_child(UI.knopf(m.name, func() -> void:
			_modell = m.id
			_modellknopf.text = m.name + "  ▾"
			v.get_meta("fenster").queue_free(), m.id == _modell, _s - 2))


func _einstellen() -> void:
	var m := Team.einstellen({"rolle": _rolle if _rolle else _eigene.text, "anbieter": _anbieter, "modell": _modell, "name": _name.text, "aufgabe": _aufgabe.text, "platz": platz})
	if m == null:
		_meldung.text = Team.letzter_fehler
		_meldung.add_theme_color_override("font_color", UI.ROT.lightened(0.25))
		return
	_aufgabe.text = ""
	_name.text = ""
	fertig.emit(m)
