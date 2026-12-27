class_name FrageFeld
extends VBoxContainer
## Offene Frage eines Agents mit Antworten zum Antippen, eigenem Text und Mikrofon.

signal beantwortet
signal spaeter

var m: Mitarbeiter
var _schrift: int
var _mit_spaeter: bool
var _feld: LineEdit
var _mikro: Button


func _init(m_: Mitarbeiter, schrift := 28, mit_spaeter := false) -> void:
	m = m_
	_schrift = schrift
	_mit_spaeter = mit_spaeter
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", int(schrift * 0.6))


func _ready() -> void:
	var f := TeamUI.absatz(String(m.frage.get("text", "")), _schrift, 560)
	add_child(f)
	var o := HFlowContainer.new()
	o.add_theme_constant_override("h_separation", 12)
	o.add_theme_constant_override("v_separation", 12)
	for t: String in m.frage.get("optionen", []):
		o.add_child(UI.knopf(t if t.length() <= 34 else t.left(33) + "…", func() -> void: _antworten(t), true, _schrift - 2))
	if o.get_child_count():
		add_child(o)
	else:
		o.free()
	var z := UI.zeile(12)
	add_child(z)
	_feld = LineEdit.new()
	_feld.placeholder_text = "Eigene Antwort"
	_feld.add_theme_font_size_override("font_size", _schrift - 1)
	_feld.size_flags_horizontal = SIZE_EXPAND_FILL
	_feld.text_submitted.connect(_antworten)
	z.add_child(_feld)
	_mikro = UI.symbol("mikro", func() -> void: Sprache.umschalten(self, func(t: String) -> void:
		if t:
			_feld.text = (_feld.text + " " + t).strip_edges()), int(_schrift * 2.3))
	z.add_child(_mikro)
	z.add_child(UI.symbol("senden", func() -> void: _antworten(_feld.text), int(_schrift * 2.3), UI.AKZENT))
	if _mit_spaeter:
		z.add_child(UI.knopf("Später", func() -> void: spaeter.emit(), false, _schrift - 3))
	Sprache.zustand.connect(_sprachzustand)
	_sprachzustand("")


func _sprachzustand(_z: String) -> void:
	_mikro.visible = Sprache.bereit()
	var meins: bool = Sprache.besitzer == self
	_mikro.modulate = Color(1, 0.45, 0.4) if meins and Sprache.nimmt_auf() else Color.WHITE
	_feld.placeholder_text = "Ich höre zu …" if meins and Sprache.nimmt_auf() else "Verstehe …" if meins and Sprache.text_zustand() else "Eigene Antwort"


func _antworten(t: String) -> void:
	if t.strip_edges():
		Team.antworten(m.id, t)
		beantwortet.emit()
