class_name TextEingabe
extends VBoxContainer
## Mehrzeiliges Feld mit Mikrofon und Knopf zum Abschicken.

var feld: TextEdit
var _tun: Callable


func beispiel(t: String) -> void:
	feld.placeholder_text = t


func _init(platzhalter: String, schrift: int, tun: Callable, knopf := "Abschicken", vorgabe := "", hoehe := 170) -> void:
	_tun = tun
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	feld = TextEdit.new()
	feld.placeholder_text = platzhalter
	feld.text = vorgabe
	feld.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	feld.custom_minimum_size.y = hoehe
	feld.add_theme_font_size_override("font_size", schrift)
	add_child(feld)
	TeamUI.fertig_schliesst(feld)
	var z := UI.zeile(14)
	z.alignment = BoxContainer.ALIGNMENT_END
	add_child(z)
	var h := UI.text("", schrift - 4, 480, UI.LEISE)
	z.add_child(h)
	var mik := UI.symbol("mikro", func() -> void: Sprache.umschalten(self, func(t: String) -> void:
		if t:
			feld.text = (feld.text + " " + t).strip_edges()), int(schrift * 2.4))
	mik.visible = Sprache.hoert()
	z.add_child(mik)
	z.add_child(UI.knopf(knopf, func() -> void:
		if feld.text.strip_edges():
			_tun.call(feld.text.strip_edges()), true, schrift))
	Sprache.zustand.connect(func(_z: String) -> void:
		var meins: bool = Sprache.besitzer == self
		mik.modulate = Color(1, 0.45, 0.4) if meins and Sprache.nimmt_auf() else Color.WHITE
		h.text = Sprache.kurz() if meins and Sprache.kurz() else "")
