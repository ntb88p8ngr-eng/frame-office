class_name Modellpult
extends MitTastatur
## Bedienpult vor der Projektionsbühne, 1280x720: blättern, Aussehen, Größe, Drehen.

var _titel: Label
var _unter: Label
var _arten: HBoxContainer
var _knoepfe: HBoxContainer
var _regler: HSlider
var _stand := ""


func aufbauen() -> void:
	eigene_tastatur = false
	var r := rand(40, 34)
	var v := UI.spalte(26)
	r.add_child(v)
	var z := UI.zeile(20)
	v.add_child(z)
	z.add_child(UI.symbol("zurueck", func() -> void: Galerie.weiter(-1), 92))
	var m := UI.spalte(0)
	m.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(m)
	_titel = UI.text("", 44, 740)
	_unter = UI.text("", 26, 460, UI.LEISE)
	for l: Label in [_titel, _unter]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		m.add_child(l)
	z.add_child(UI.symbol("vor", func() -> void: Galerie.weiter(1), 92))
	_arten = UI.zeile(14)
	v.add_child(_arten)
	var g := UI.karte(24)
	v.add_child(g)
	var gv := UI.zeile(22)
	g.add_child(gv)
	gv.add_child(UI.text("Größe", 32, 640))
	_regler = UI.regler(0.2, 1.6, 1.0, func(w: float) -> void: Galerie.setze("gross", w))
	gv.add_child(_regler)
	_knoepfe = UI.zeile(14)
	v.add_child(_knoepfe)
	var h := UI.text("Zeig auf das Modell, halte den Abzug und zieh: So drehst du es selbst.", 25, 440, UI.LEISE)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	Galerie.geaendert.connect(_zeigen)
	_zeigen()


func _zeigen() -> void:
	var g := Galerie
	var s := JSON.stringify([g.gewaehlt.get("pfad", ""), g.laedt, g.meldung, g.art, g.drehen, g.echte_groesse, g.gross])
	if s == _stand:
		return
	_stand = s
	_titel.text = String(g.gewaehlt.get("titel", "Kein Modell gewählt"))
	var a := g.angaben(g.gewaehlt) if g.gewaehlt else {}
	_unter.text = "Wird geladen …" if g.laedt else g.meldung if g.meldung else "" if a.is_empty() or a.has("fehler") else "%s  ·  %s Dreiecke" % [Modell.masse(a.kasten) if a.has("kasten") else "", Modell.zahl(a.dreiecke)]
	UI.leeren(_arten)
	for x: Array in Projektion.ARTEN:
		var b := UI.knopf(x[1], func() -> void: Galerie.setze("art", x[0]), g.art == x[0], 29)
		b.custom_minimum_size.y = 92
		_arten.add_child(UI.dehnen(b))
	_regler.set_value_no_signal(g.gross)
	UI.leeren(_knoepfe)
	for x: Array in [["Dreht sich" if g.drehen else "Steht still", func() -> void: Galerie.setze("drehen", not Galerie.drehen), g.drehen], ["Passend", func() -> void: Galerie.setze("gross", 1.0), not g.echte_groesse and is_equal_approx(g.gross, 1.0)],
			["Echte Größe", func() -> void: Galerie.setze("echte_groesse", true), g.echte_groesse]]:
		var b := UI.knopf(x[0], x[1], x[2], 29)
		b.custom_minimum_size.y = 92
		_knoepfe.add_child(UI.dehnen(b))
	bewegt(300)
