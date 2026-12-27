class_name FlipperAnzeige
extends Control
## Anzeige im Kopf des Flippers: Punkte, Aufgabe, Aufzug mit Kabine, Bestenliste. Zeichnet nur, wenn sich etwas ändert.

const MASS := Vector2(1024, 296)
const FARBE := Color(1.0, 0.56, 0.16)
const LEISE := Color(1.0, 0.56, 0.16, 0.42)
var r: FlipperRegeln
var an := false
var hinweis := "Start drücken"
var _alt := ""


func _init(regeln: FlipperRegeln) -> void:
	r = regeln
	size = MASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## Hat sich etwas geändert?
func pruefen() -> bool:
	var s := "%s|%d|%d|%d|%d|%d|%s|%.1f|%s|%d|%d" % [an, r.zustand, r.punkte, r.kugel, r.etage, r.fortschritt, r.zeile if r.zeit < r.zeile_bis else "", r.kabine, r.fertig, int(r.zeit / 3.0) if r.zustand != FlipperRegeln.SPIEL else 0,
		int(r.rettung) if r.rettung < 6 else 6]
	if s == _alt:
		return false
	_alt = s
	queue_redraw()
	return true


func _t(p: Vector2, t: String, g: int, f := FARBE, a := HORIZONTAL_ALIGNMENT_LEFT, b := -1.0, w := 750) -> void:
	draw_string(UI.schrift(w), p, t, a, b, g, f)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MASS), Color(0.012, 0.008, 0.006))
	if not an:
		return
	_schacht(Vector2(28, 20), Vector2(120, 256))
	var x := 178.0
	var b := MASS.x - x - 30
	if r.zustand == FlipperRegeln.SPIEL:
		_t(Vector2(x, 128), FlipperRegeln.zahl(r.punkte), 118 if r.punkte < 10000000 else 96, FARBE, HORIZONTAL_ALIGNMENT_RIGHT, b, 800)
		_t(Vector2(x, 40), "Kugel %d" % r.kugel, 30, LEISE)
		_t(Vector2(x + 150, 40), "Bonus x%d" % r.faktor, 30, LEISE)
		if r.zeit < r.zeile_bis:
			_t(Vector2(x, 190), r.zeile, 46, Color(1, 0.86, 0.62), HORIZONTAL_ALIGNMENT_LEFT, b, 800)
		else:
			_t(Vector2(x, 190), "%d. Stock  %s" % [r.stock(), r.aufgabe().name], 40, FARBE)
		_t(Vector2(x, 240), "Schieß in den Aufzug!" if r.fertig else r.aufgabe().text, 34, Color(1, 0.72, 0.40))
		var n: int = r.aufgabe().n
		for i in n:
			var w := minf((b - 6.0) / n, 60.0)
			draw_rect(Rect2(x + i * w, 262, w - 7, 14), FARBE if i < r.fortschritt or r.fertig else Color(FARBE, 0.18))
		return
	var seite := int(r.zeit / 3.0) % 3
	var liste: Array = Einst.hole("flipper_liste")
	if r.zustand == FlipperRegeln.ENDE and r.zeit < r.zeile_bis:
		_t(Vector2(x, 128), FlipperRegeln.zahl(r.punkte), 118, FARBE, HORIZONTAL_ALIGNMENT_RIGHT, b, 800)
		_t(Vector2(x, 210), r.zeile, 48, Color(1, 0.86, 0.62), HORIZONTAL_ALIGNMENT_CENTER, b, 800)
	elif seite == 0 or liste.is_empty() and seite == 1:
		_t(Vector2(x, 128), "AUFZUG 42", 124, FARBE, HORIZONTAL_ALIGNMENT_CENTER, b, 800)
		_t(Vector2(x, 206), hinweis, 48, Color(1, 0.86, 0.62), HORIZONTAL_ALIGNMENT_CENTER, b)
	elif seite == 1:
		_t(Vector2(x, 46), "Bestenliste", 36, LEISE)
		for i in mini(liste.size(), 4):
			_t(Vector2(x, 100 + i * 52), "%d   %s" % [i + 1, FlipperRegeln.zahl(int(liste[i][0]))], 44, FARBE if i else Color(1, 0.86, 0.62), HORIZONTAL_ALIGNMENT_LEFT, -1, 750)
			_t(Vector2(x, 100 + i * 52), str(liste[i][1]), 32, LEISE, HORIZONTAL_ALIGNMENT_RIGHT, b)
	else:
		for z: Array in [[60, "Abzug links und rechts: Flipper"], [120, "Kolben ziehen oder rechter Stick zurück: Abschuss"], [180, "Ans Gehäuse stoßen: Kugel lenken"], [240, "Aufgabe lösen, dann ins Aufzugloch"]]:
			_t(Vector2(x, z[0]), z[1], 35, FARBE, HORIZONTAL_ALIGNMENT_LEFT, b, 600)


func _schacht(p: Vector2, g: Vector2) -> void:
	draw_rect(Rect2(p, g), Color(FARBE, 0.10))
	draw_rect(Rect2(p, g), Color(FARBE, 0.6), false, 3)
	var h := g.y / 8
	for i in 8:
		var y := p.y + g.y - (i + 1) * h
		draw_line(Vector2(p.x, y), Vector2(p.x + g.x, y), Color(FARBE, 0.28), 2)
		_t(Vector2(p.x + 8, y + h - 8), str(FlipperRegeln.ETAGEN[i].stock), 22, FARBE if r.zustand == FlipperRegeln.SPIEL and i <= r.etage else LEISE)
	var y0 := p.y + g.y - (r.kabine + 1) * h
	draw_rect(Rect2(p.x + g.x * 0.42, y0 + 3, g.x * 0.5, h - 6), Color(0.35, 1.0, 0.6) if r.fertig else FARBE)
