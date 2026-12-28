extends WidgetBasis
## Gesamtwert (klein) oder Beobachtungsliste (mittel, groß).

var _i: VBoxContainer


func bauen() -> void:
	flaeche(Color(0.03, 0.16, 0.17, 0.80), 22)
	_i = UI.spalte(0)
	add_child(_i)
	Boerse.geaendert.connect(_zeigen)
	_zeigen()


func oeffnet() -> Array:
	return ["finanzen"]


func takt(s: int) -> void:
	if s % 15 == 0 or Boerse.geholt == 0.0:
		Boerse.auffrischen()


func _zeigen() -> void:
	var l := Boerse.liste()
	var su := Boerse.summe()
	if not anders([l, su, Boerse.kurse.size(), Boerse.geholt]):
		return
	UI.leeren(_i)
	if klein():
		_klein(l, su)
		return
	_i.add_theme_constant_override("separation", 4)
	if gross():
		var k := UI.zeile(12)
		k.add_child(zeile_kurz("Finanzen", 27, 680))
		if su.posten:
			k.add_child(UI.text(Boerse.preis(su.wert), 27, 640))
		_i.add_child(k)
	if l.is_empty():
		_i.add_child(UI.text("Noch keine Werte", 27, 500, HELL))
	for w: Dictionary in l.slice(0, 7 if gross() else 4):
		if _i.get_child_count():
			_i.add_child(dehner())
		_i.add_child(_reihe(w))


func _reihe(w: Dictionary) -> Control:
	var z := UI.zeile(12)
	z.add_child(zeile_kurz(w.get("kurz", w.name) if w.art == "krypto" else String(w.name), 25, 600))
	var d := Diagramm.new()
	d.custom_minimum_size = Vector2(74, 34)
	var k: Dictionary = Boerse.kurse.get(Boerse.schluessel(w), {})
	if k:
		d.setze(PackedFloat64Array(k.verlauf), PackedFloat64Array(), float(k.vortag))
	z.add_child(d)
	var t := Boerse.tag(w)
	var p := UI.text(Boerse.prozent(t), 24, 640, Boerse.farbe(t))
	p.custom_minimum_size.x = 132
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	z.add_child(p)
	return z


func _klein(l: Array, su: Dictionary) -> void:
	if su.posten == 0:
		# Ohne Bestand der erste Wert der Liste
		if l.is_empty():
			_i.add_child(UI.text("Finanzen", 26, 680))
			return
		var w: Dictionary = l[0]
		var k: Dictionary = Boerse.kurse.get(Boerse.schluessel(w), {})
		_i.add_child(zeile_kurz(w.get("kurz", w.name), 24, 600, HELL))
		_i.add_child(zeile_kurz(Boerse.preis(k.preis, k.waehrung) if k else "–", 34, 650))
		var t := Boerse.tag(w)
		_i.add_child(zeile_kurz(Boerse.prozent(t), 24, 640, Boerse.farbe(t)))
		var d := Diagramm.new()
		d.size_flags_vertical = SIZE_EXPAND_FILL
		if k:
			d.setze(PackedFloat64Array(k.verlauf), PackedFloat64Array(), float(k.vortag))
		_i.add_child(d)
		return
	_i.add_child(zeile_kurz("Gesamtwert", 24, 600, HELL))
	_i.add_child(dehner())
	var wert: float = su.wert
	_i.add_child(zeile_kurz("%s €" % Boerse.zahl(wert, 2 if wert < 1000 else 0), 37, 660))
	_i.add_child(zeile_kurz(Boerse.prozent(su.heute_prozent), 26, 640, Boerse.farbe(su.heute_prozent)))
	_i.add_child(dehner())
	_i.add_child(zeile_kurz("heute", 22, 480, Color(1, 1, 1, 0.5)))
