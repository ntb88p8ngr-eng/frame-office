class_name Grundriss
extends RefCounted
## Räume, Durchgänge, Orte und die Karte zum Gehen. Alles in Metern, x nach Osten, z nach Süden.

## Zimmer als Rechtecke (x, z, Breite, Tiefe)
const ZIMMER := {
	"chef": Rect2(-5, -4, 10, 8), "lobby": Rect2(5, -6, 4.4, 12), "gang_sued": Rect2(5, 6, 4.4, 25), "gang_nord": Rect2(5, -10, 4.4, 4),
	"team_west": Rect2(-2, 6.2, 7, 9.6), "team_ost": Rect2(9.4, 6.2, 7, 9.6), "leiter": Rect2(-2, 16.2, 7, 7.1), "gym": Rect2(9.4, 16.2, 7, 7.1),
	"archiv": Rect2(-2, 23.7, 7, 6.8), "treff": Rect2(9.4, 23.7, 7, 6.8), "kantine": Rect2(5, -18.5, 11.4, 8.5), "wc": Rect2(9.6, -9.8, 6.8, 3.6),
	"chef2": Rect2(-0.8, 31, 8, 10), "aufzug0": Rect2(9.4, 0.14, 1.5, 1.16), "aufzug1": Rect2(9.4, -1.30, 1.5, 1.16),
	# Etage 43, 60 m weiter südlich; dorthin fährt der Aufzug
	"foyer": Rect2(5, 56, 4.4, 8), "statistik": Rect2(-8, 55, 13, 8.95), "medi": Rect2(2, 64.2, 10, 10), "kammer": Rect2(9.6, 56.05, 2.9, 2.4), "test": Rect2(5, 47, 7.5, 8.95),
	"aufzug2": Rect2(9.4, 60.14, 1.5, 1.16), "aufzug3": Rect2(9.4, 58.70, 1.5, 1.16),
	# Etage 44, 120 m weiter südlich: Film
	"filmfoyer": Rect2(5, 114, 4.4, 10), "kino": Rect2(-8, 115, 12.9, 9), "atelier": Rect2(-3.5, 103.7, 15, 10.24), "galerie": Rect2(11.1, 114.1, 6, 9.9), "galerietor": Rect2(9.4, 115.6, 1.7, 1.4),
	"aufzug4": Rect2(9.4, 120.14, 1.5, 1.16), "aufzug5": Rect2(9.4, 118.70, 1.5, 1.16),
	# Tiefgarage, 180 m weiter südlich
	"garage": Rect2(-7.6, 171.6, 17.0, 16.8), "aufzug6": Rect2(9.4, 180.14, 1.5, 1.16), "aufzug7": Rect2(9.4, 178.70, 1.5, 1.16),
	# Das Apartment „Atelier 07“ steht in einem anderen Haus, 240 m weiter südlich; dorthin führt nur das Auto
	"wohnen": Rect2(0, 235.9, 7.4, 8.2), "schlafen": Rect2(7.6, 235.9, 4.18, 5.1), "bad": Rect2(7.6, 241.1, 4.18, 3.0), "balkon": Rect2(-0.02, 233.88, 7.6, 1.86),
}
const HEIM: PackedStringArray = ["wohnen", "schlafen", "bad", "balkon"]
## Außenkante des Hauses je Etage, von oben gesehen gegen den Uhrzeigersinn
const UMRISS := {
	"42": [Vector2(5, -4), Vector2(-5, -4), Vector2(-5, 4), Vector2(-2, 4), Vector2(-2, 30.62), Vector2(-0.8, 30.62), Vector2(-0.8, 41), Vector2(7.2, 41), Vector2(7.2, 31),
		Vector2(16.4, 31), Vector2(16.4, -18.5), Vector2(5, -18.5)],
	"43": [Vector2(-8, 55), Vector2(-8, 64), Vector2(2, 64), Vector2(2, 74.2), Vector2(12, 74.2), Vector2(12, 64.1), Vector2(12.5, 64.1), Vector2(12.5, 47), Vector2(5, 47), Vector2(5, 55)],
	"44": [Vector2(-3.5, 103.7), Vector2(-3.5, 115), Vector2(-8, 115), Vector2(-8, 124), Vector2(17.1, 124), Vector2(17.1, 114), Vector2(11.5, 114), Vector2(11.5, 103.7)],
}
const NAMEN := {"chef": "Chefbüro", "lobby": "Lobby", "gang_sued": "Flur", "gang_nord": "Galerie", "team_west": "Team West", "team_ost": "Team Ost", "leiter": "Büroleitung",
	"gym": "Fitness", "archiv": "Archiv", "treff": "Besprechung", "kantine": "Cafeteria", "wc": "Toiletten", "chef2": "Zweites Chefbüro", "foyer": "Etage 43", "statistik": "Statistik", "medi": "Meditation", "kammer": "Gaming-Kammer", "test": "Testraum",
	"filmfoyer": "Etage 44", "kino": "Kino", "atelier": "Animationsstudio", "galerie": "Modellgalerie", "galerietor": "Etage 44", "garage": "Tiefgarage", "wohnen": "Wohnzimmer", "schlafen": "Schlafzimmer", "bad": "Bad", "balkon": "Balkon"}
## Wo man durchsehen kann (auch durch Glas): Zimmer A, Zimmer B, von, bis
const SICHT := [
	["chef", "lobby", Vector2(5, -4), Vector2(5, 4)], ["lobby", "gang_sued", Vector2(5, 6), Vector2(9.4, 6)], ["lobby", "gang_nord", Vector2(5, -6), Vector2(9.4, -6)],
	["gang_sued", "team_west", Vector2(5, 6.2), Vector2(5, 15.8)], ["gang_sued", "team_ost", Vector2(9.4, 6.2), Vector2(9.4, 15.8)],
	["gang_sued", "leiter", Vector2(5, 16.2), Vector2(5, 23.3)], ["gang_sued", "gym", Vector2(9.4, 16.2), Vector2(9.4, 23.3)],
	["gang_sued", "archiv", Vector2(5, 25.3), Vector2(5, 26.4)], ["gang_sued", "treff", Vector2(9.4, 23.7), Vector2(9.4, 30.5)],
	["gang_sued", "chef2", Vector2(5, 31), Vector2(7.2, 31)], ["gang_nord", "kantine", Vector2(5, -10), Vector2(9.4, -10)],
	["gang_nord", "wc", Vector2(9.5, -8.5), Vector2(9.5, -7.4)], ["lobby", "aufzug0", Vector2(9.3, 0.14), Vector2(9.3, 1.30)], ["lobby", "aufzug1", Vector2(9.3, -1.30), Vector2(9.3, -0.14)],
	["foyer", "statistik", Vector2(5, 56), Vector2(5, 63.95)], ["foyer", "medi", Vector2(6.6, 64.1), Vector2(7.8, 64.1)], ["foyer", "kammer", Vector2(9.5, 56.85), Vector2(9.5, 57.65)], ["foyer", "test", Vector2(5, 56), Vector2(9.4, 56)],
	["foyer", "aufzug2", Vector2(9.3, 60.14), Vector2(9.3, 61.30)], ["foyer", "aufzug3", Vector2(9.3, 58.70), Vector2(9.3, 59.86)],
	["filmfoyer", "kino", Vector2(4.95, 121.0), Vector2(4.95, 122.4)], ["filmfoyer", "atelier", Vector2(5, 114), Vector2(9.4, 114)],
	["filmfoyer", "galerietor", Vector2(9.4, 115.6), Vector2(9.4, 117.0)], ["galerietor", "galerie", Vector2(11.1, 115.6), Vector2(11.1, 117.0)],
	["filmfoyer", "aufzug4", Vector2(9.3, 120.14), Vector2(9.3, 121.30)], ["filmfoyer", "aufzug5", Vector2(9.3, 118.70), Vector2(9.3, 119.86)],
	["garage", "aufzug6", Vector2(9.3, 180.14), Vector2(9.3, 181.30)], ["garage", "aufzug7", Vector2(9.3, 178.70), Vector2(9.3, 179.86)],
	["wohnen", "schlafen", Vector2(7.5, 239.74), Vector2(7.5, 240.72)], ["wohnen", "bad", Vector2(7.5, 242.05), Vector2(7.5, 243.02)],
	["wohnen", "balkon", Vector2(0.05, 235.82), Vector2(7.35, 235.82)], ["schlafen", "balkon", Vector2(7.7, 235.82), Vector2(11.4, 235.82)],
]
## Wo man durchgehen kann
const TUEREN: Array[Rect2] = [
	Rect2(4.6, 2.45, 0.9, 1.1), Rect2(5, 5.6, 4.4, 0.8), Rect2(5, -6.4, 4.4, 0.8), Rect2(4.6, 10.45, 0.9, 1.1), Rect2(8.9, 10.45, 0.9, 1.1), Rect2(4.6, 17.1, 0.9, 1.1), Rect2(8.9, 17.1, 0.9, 1.1),
	Rect2(4.6, 25.3, 0.9, 1.1), Rect2(8.9, 25.3, 0.9, 1.1), Rect2(5.65, 30.6, 1.1, 0.9), Rect2(5, -10.4, 4.4, 0.8), Rect2(9.0, -8.5, 1.1, 1.1), Rect2(8.9, 0.14, 0.9, 1.16), Rect2(8.9, -1.30, 0.9, 1.16),
	Rect2(4.6, 61.2, 0.9, 1.2), Rect2(6.6, 63.6, 1.2, 1.0), Rect2(9.0, 56.85, 1.0, 0.8), Rect2(5.3, 55.5, 1.1, 1.0), Rect2(8.9, 60.14, 0.9, 1.16), Rect2(8.9, 58.70, 0.9, 1.16),
	Rect2(4.6, 121.0, 0.9, 1.4), Rect2(6.6, 113.6, 1.2, 1.0), Rect2(8.9, 115.6, 1.0, 1.4), Rect2(10.8, 115.6, 0.7, 1.4), Rect2(8.9, 120.14, 0.9, 1.16), Rect2(8.9, 118.70, 0.9, 1.16),
	Rect2(8.9, 180.14, 0.9, 1.16), Rect2(8.9, 178.70, 0.9, 1.16), Rect2(7.0, 239.80, 1.0, 0.86), Rect2(7.0, 242.11, 1.0, 0.85), Rect2(4.24, 235.3, 1.17, 1.0),
]
## Ziele im Reisemenü: Name, Standort, Blickrichtung (Gier), im Sitzen, Augenhöhe (nur auf Podesten nötig)
static var orte := {
	"chef": ["Chef-PC", Vector3(-0.42, 0, -0.15), PI / 2, true], "studio": ["Studio-Tisch", Vector3(2.25, 0, 1.70), 0.0, true],
	"flipper": ["Flipper", Vector3(-2.95, 0, -0.55), PI / 2, false], "team_west": ["Team West", Vector3(3.9, 0, 11.0), PI / 2, false],
	"team_ost": ["Team Ost", Vector3(10.5, 0, 11.0), -PI / 2, false], "leiter": ["Büroleitung", Vector3(3.9, 0, 17.9), 2.1, false],
	"archiv": ["Archiv", Vector3(2.4, 0, 25.9), 2.75, false], "treff": ["Besprechung", Vector3(10.4, 0, 25.9), -2.2, false],
	"kantine": ["Cafeteria", Vector3(8.0, 0, -10.6), -0.55, false], "gym": ["Fitness", Vector3(10.4, 0, 17.7), -2.2, false],
	"wc": ["Toiletten", Vector3(10.4, 0, -7.9), -PI / 2, false], "lobby": ["Aufzüge", Vector3(7.6, 0, 0.0), -PI / 2, false],
	"chef2": ["Zweites Chefbüro", Vector3(6.1, 0, 32.4), 2.6, false],
	"statistik": ["Statistik", Vector3(-1.2, 0, 60.0), PI / 2, false], "medi": ["Meditation", Vector3(7.2, 0, 65.4), PI, false], "kammer": ["Gaming-Kammer", Vector3(10.62, 0, 57.25), -PI / 2, true], "test": ["Testraum", Vector3(8.72, 0, 51.57), 0.0, true],
	"atelier": ["Animationsstudio", Vector3(7.2, 0, 112.6), 0.35, false], "kino": ["Kino", Vector3(0.24, 0, 119.5), PI / 2, true, 1.42],
	"galerie": ["Modellgalerie", Vector3(11.75, 0, 117.72), -2.06, false],
	"garage": ["Tiefgarage", Vector3(7.7, 0, 179.6), 1.20, false],
}
## Kommt erst ins Reisemenü, wenn man einmal mit dem Auto hingefahren ist
const APARTMENT := {"wohnung": ["Atelier 07", Vector3(6.0, 0, 242.35), 0.42, false], "wohnung_pc": ["Atelier 07, Schreibtisch", Vector3(5.98, 0, 237.68), -PI / 2, true], "wohnung_sofa": ["Atelier 07, Sofa", Vector3(2.75, 0, 237.75), PI / 2, true]}
const RAND := 0.18
const DECKE := 3.3

## Das Apartment ist gefunden: ab jetzt steht es bei den Reisezielen
static func heim_zeigen() -> void:
	orte.merge(APARTMENT)


static var _abstand: Image          ## Entfernung zum nächsten Möbel in Zentimetern, 0 = unerreichbar
static var _ursprung := Vector2.ZERO
static var _je_meter := 20.0
static var _netze := {}               ## Etage -> AStarGrid2D


static func laden() -> void:
	if _abstand:
		return
	_abstand = Image.load_from_file("res://assets/karte.png") if not ResourceLoader.exists("res://assets/karte.png") else (load("res://assets/karte.png") as Texture2D).get_image()
	if _abstand.is_compressed():
		_abstand.decompress()
	_abstand.convert(Image.FORMAT_L8)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/karte.json"))
	_ursprung = Vector2(d.x, d.z)
	_je_meter = d.je_meter


static func platz(p: Vector2) -> float:
	laden()
	var q := Vector2i(((p - _ursprung) * _je_meter).floor())
	if q.x < 0 or q.y < 0 or q.x >= _abstand.get_width() or q.y >= _abstand.get_height():
		return 0.0
	return _abstand.get_pixel(q.x, q.y).r8 / 100.0


static func etage(raum: String) -> String:
	return "43" if raum in ["foyer", "statistik", "medi", "kammer", "test", "aufzug2", "aufzug3"] else "44" if raum in ["filmfoyer", "kino", "atelier", "galerie", "galerietor", "aufzug4", "aufzug5"] else "U1" if raum in ["garage", "aufzug6", "aufzug7"] else "07" if raum in HEIM else "42"


static func etage_bei(z: float) -> String:
	return "42" if z < 44.0 else "43" if z < 90.0 else "44" if z < 150.0 else "U1" if z < 210.0 else "07"


## Zimmer an dieser Stelle, "" außerhalb
static func zimmer(p: Vector2) -> String:
	for z: String in ZIMMER:
		if (ZIMMER[z] as Rect2).has_point(p):
			return z
	return ""


static func innen(p: Vector2, rand := 0.0) -> bool:
	for z: Rect2 in ZIMMER.values():
		if z.grow(-maxf(rand, 0.06)).has_point(p):
			return true
	for t in TUEREN:
		if t.has_point(p):
			return true
	return false


static func frei(p: Vector2, rand := RAND) -> bool:
	return platz(p) > rand


## Freie Stelle möglichst nah am Wunsch. INF, wenn es im Umkreis keine gibt.
static func freie_stelle(p: Vector2, umkreis := 0.7, rand := RAND) -> Vector2:
	if frei(p, rand):
		return p
	var r := 0.1
	while r <= umkreis:
		for i in 16:
			var q := p + Vector2.from_angle(i * TAU / 16) * r
			if frei(q, rand):
				return q
		r += 0.1
	return Vector2.INF


## Flugbahn vom Controller bis zum Boden. Ergebnis: {"punkte", "ziel" (Vector3 oder null)}
static func bahn(von: Vector3, richtung: Vector3) -> Dictionary:
	var v := richtung.normalized() * 7.2
	var p := von
	var punkte := PackedVector3Array([p])
	for i in 60:
		v.y -= 9.8 * 0.035
		var q := p + v * 0.035
		if q.y > DECKE or not innen(Vector2(q.x, q.z)):
			return {"punkte": punkte, "ziel": null}
		if q.y <= 0.0:
			q = p.lerp(q, p.y / maxf(p.y - q.y, 1e-5))
			punkte.append(q)
			var z := freie_stelle(Vector2(q.x, q.z))
			return {"punkte": punkte, "ziel": null if z == Vector2.INF else Vector3(z.x, 0, z.y)}
		punkte.append(q)
		p = q
	return {"punkte": punkte, "ziel": null}


# ------------------------------------------------------------------ Wege für Figuren und den Putzroboter
## Je Etage ein eigenes Netz: dazwischen geht es nur mit dem Aufzug
static func _netz_von(z: float) -> AStarGrid2D:
	var e := etage_bei(z)
	if _netze.has(e):
		return _netze[e]
	laden()
	var _netz := AStarGrid2D.new()
	var hoehe := {"42": [-20.0, 42.0], "43": [46.0, 76.0], "44": [102.0, 126.0], "U1": [171.0, 189.0], "07": [233.7, 244.6]}[e] as Array
	var oben := int((hoehe[0] - _ursprung.y) * _je_meter / 4.0)
	_netz.region = Rect2i(0, oben, int(_abstand.get_width() / 4.0), int(minf(_abstand.get_height(), (hoehe[1] - _ursprung.y) * _je_meter) / 4.0) - oben)
	_netz.cell_size = Vector2.ONE * 4.0 / _je_meter
	_netz.offset = _ursprung + _netz.cell_size / 2
	_netz.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_netz.update()
	for y in range(_netz.region.position.y, _netz.region.end.y):
		for x in _netz.region.size.x:
			var d := platz(_netz.get_point_position(Vector2i(x, y)))
			if d < 0.22:
				_netz.set_point_solid(Vector2i(x, y))
			else:
				_netz.set_point_weight_scale(Vector2i(x, y), 1.0 + 2.5 * clampf(0.55 - d, 0.0, 0.4))   # lieber mit Abstand
	_netze[e] = _netz
	return _netz


static func _zelle(_netz: AStarGrid2D, p: Vector2) -> Vector2i:
	var c := Vector2i(((p - _ursprung) / _netz.cell_size).floor()).clamp(_netz.region.position, _netz.region.end - Vector2i.ONE)
	if not _netz.is_point_solid(c):
		return c
	for r in range(1, 9):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := (c + Vector2i(x, y)).clamp(_netz.region.position, _netz.region.end - Vector2i.ONE)
				if maxi(absi(x), absi(y)) == r and not _netz.is_point_solid(q):
					return q
	return c


## Weg um alle Möbel herum auf der Etage von „von“, geglättet. Anfang und Ende dürfen selbst eng stehen (Stuhl).
static func weg(von: Vector2, nach: Vector2) -> PackedVector2Array:
	var netz := _netz_von(von.y)
	var roh := netz.get_point_path(_zelle(netz, von), _zelle(netz, nach))
	var aus := PackedVector2Array([von])
	var i := 0
	while i < roh.size():
		var weit := i
		for k in range(mini(i + 40, roh.size() - 1), i, -1):
			if _gerade(aus[-1], roh[k]):
				weit = k
				break
		aus.append(roh[weit])
		i = weit + 1
	aus.append(nach)
	return aus


static func _gerade(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.08))
	for i in range(1, n + 1):
		if platz(a.lerp(b, float(i) / n)) < 0.24:
			return false
	return true


# ------------------------------------------------------------------ Welche Zimmer sind von hier aus zu sehen?
## Folgt den Durchgängen und Glaswänden, jeweils nur im verbleibenden Blickwinkel.
static func sichtbare(auge: Vector2) -> Dictionary:
	var hier := zimmer(auge)
	var erg := {}
	if hier.is_empty():
		var nah := INF
		for z: String in ZIMMER:
			var r: Rect2 = ZIMMER[z]
			var d := auge.distance_to(auge.clamp(r.position, r.end))
			if d < nah:
				nah = d
				hier = z
	_folgen(hier, "", auge, Vector2.ZERO, Vector2.ZERO, erg, 0)
	return erg


static func _folgen(z: String, von: String, auge: Vector2, l: Vector2, r: Vector2, erg: Dictionary, tiefe: int) -> void:
	erg[z] = true
	if tiefe > 7:
		return
	for s: Array in SICHT:
		var nach: String = s[1] if s[0] == z else s[0] if s[1] == z else ""
		if nach.is_empty() or nach == von:
			continue
		# Etwas breiter als in Wirklichkeit: Beide Augen und der nächste Schritt sind damit schon abgedeckt, nichts springt erst beim Hinsehen ins Bild
		var rand: Vector2 = (s[3] - s[2]).normalized() * 0.2
		var a: Vector2 = s[2] - rand - auge
		var b: Vector2 = s[3] + rand - auge
		# Dicht am Durchgang ist alles dahinter offen
		if Geometry2D.get_closest_point_to_segment(auge, s[2], s[3]).distance_to(auge) < 0.45:
			_folgen(nach, z, auge, l, r, erg, tiefe + 1)
			continue
		if a.cross(b) < 0:
			var t := a
			a = b
			b = t
		if l != Vector2.ZERO:
			if l.cross(b) <= 0.0 or a.cross(r) <= 0.0:
				continue
			if l.cross(a) < 0.0:
				a = l
			if b.cross(r) < 0.0:
				b = r
			if a.cross(b) <= 0.0:
				continue
		_folgen(nach, z, auge, a, b, erg, tiefe + 1)
