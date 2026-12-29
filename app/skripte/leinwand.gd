class_name Leinwand
extends MitTastatur
## Was auf der großen Leinwand im Kino zu sehen ist: das Programm zum Aussuchen oder der Film.

var _film: FilmFlaeche
var _programm: Control


func aufbauen() -> void:
	_programm = MarginContainer.new()
	_programm.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for s: Array in [["left", 90], ["right", 90], ["top", 64], ["bottom", 60]]:
		_programm.add_theme_constant_override("margin_" + s[0], s[1])
	flaeche.add_child(_programm)
	var v := UI.spalte(26)
	_programm.add_child(v)
	var z := UI.zeile(20)
	v.add_child(z)
	z.add_child(UI.dehnen(UI.text("Heute im Kino", 60, 740)))
	z.add_child(UI.text("Zeig auf einen Film und drück ab", 30, 460, UI.LEISE))
	var p := Kinoprogramm.new(3, 32)
	p.gewaehlt.connect(func(e: Dictionary) -> void: Kino.zeigen(e))
	v.add_child(p)
	_film = FilmFlaeche.new(true)
	_film.hinaus.connect(Kino.beenden)
	flaeche.add_child(_film)
	Kino.film.geaendert.connect(_zustand)
	_zustand()


func _zustand() -> void:
	var an := Kino.film.zustand != "leer"
	_film.visible = an
	_programm.visible = not an
	zeichnen.emit()
