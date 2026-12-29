class_name Welt
extends Node3D
## Lädt die in Blender gebauten Räume, verteilt Shader und vorberechnetes Licht, blendet Unsichtbares aus
## und schaltet das Licht je Raum.

signal sicht_geaendert(sichtbar: Dictionary)
signal licht_geaendert(raum: String)

const RAUHEIT := {
	"matt": [0.9, 0.0, 0.02, "glatt", 0.0, 1.0], "satin": [0.42, 0.0, 0.04, "glatt", 0.0, 1.0],
	"gloss": [0.17, 0.0, 0.06, "glatt", 0.0, 1.0], "leder": [0.38, 0.0, 0.045, "leder", 0.5, 2.2],
	"stoff": [0.95, 0.0, 0.02, "stoff", 0.55, 1.6], "holz": [0.34, 0.0, 0.045, "holz", 0.75, 1.3],
	"beton": [0.72, 0.0, 0.03, "beton", 0.8, 0.35], "stahl": [0.42, 0.0, 0.05, "glatt", 0.0, 1.0],
	"metall": [0.36, 0.85, 0.05, "beton", 0.25, 1.0], "chrom": [0.24, 1.0, 0.05, "glatt", 0.0, 1.0],
	"tischholz": [0.62, 0.0, 0.022, "holz", 0.8, 1.1],
	"stamm": [0.8, 0.0, 0.02, "holz", 0.5, 4.0],
	"estrich": [0.62, 0.0, 0.035, "boden", 0.18, 0.12, 0.0], "parkett": [0.55, 0.0, 0.03, "holz", 0.6, 0.55, 0.0], "gummi": [0.75, 0.0, 0.02, "beton", 0.35, 1.4],
	"fliese": [0.36, 0.0, 0.04, "glatt", 0.0, 1.0, 0.3], "bild": [0.6, 0.0, 0.03, "glatt", 0.0, 1.0], "muster": [0.95, 0.0, 0.01, "glatt", 0.0, 1.0], "spiegel": [0.0, 1.0, 0.05, "glatt", 0.0, 1.0],
	"wasser": [0.12, 0.0, 0.08, "glatt", 0.0, 1.0],
}
const OST := Vector3(14.4, 0, 22.0)
## Flächen mit eigenem Bild: Material -> Texturblatt
const BILDER := {"bild": "bilder", "muster": "muster"}
## Modell: Datei, Lichtname, Kasten für Spiegelungen, Bildmitte, Lichtschalter, sichtbar wenn eines dieser Zimmer zu sehen ist
const MODELLE := {
	"chef": ["raum_chef", "", Vector3(-5, 0, -6), Vector3(9.4, 3.4, 6), Vector3(0.2, 1.45, 0), "chef", ["chef"]],
	"lobby": ["raum_lobby", "", Vector3(-5, 0, -6), Vector3(9.4, 3.4, 6), Vector3(0.2, 1.45, 0), "gang", ["lobby", "gang_sued", "gang_nord", "aufzug0", "aufzug1", "chef"]],
	"deko": ["raum_deko", "", Vector3(-5, 0, -6), Vector3(9.4, 3.4, 6), Vector3(0.2, 1.45, 0), "chef", ["chef", "lobby"]],
	"seite": ["raum_seite", "", Vector3(-5, 0, -6), Vector3(9.4, 3.4, 6), Vector3(0.2, 1.45, 0), "gang", ["lobby", "gang_sued", "gang_nord", "aufzug0", "aufzug1"]],
	"nische": ["raum_nische", "", Vector3(-5, 0, 30), Vector3(9.4, 3.4, 42), Vector3(3.2, 1.45, 36), "chef2", ["chef2"]],
	"gang": ["raum_gang", "gang", Vector3(5, 0, -10), Vector3(9.4, 3.4, 31), Vector3(7.2, 1.5, 14), "gang", ["lobby", "gang_sued", "gang_nord", "aufzug0", "aufzug1"]],
	"team_west": ["raum_team", "team", Vector3(-2, 0, 6.2), Vector3(5, 3.4, 15.8), Vector3(2.2, 1.5, 11), "team_west", ["team_west"]],
	"team_ost": ["raum_team", "team", Vector3(-2, 0, 6.2), Vector3(5, 3.4, 15.8), Vector3(2.2, 1.5, 11), "team_ost", ["team_ost"]],
	"leiter": ["raum_leiter", "leiter", Vector3(-2, 0, 16.2), Vector3(5, 3.4, 23.3), Vector3(2.6, 1.6, 18.6), "leiter", ["leiter"]],
	"gym": ["raum_gym", "gym", Vector3(9.4, 0, 16.2), Vector3(16.4, 3.4, 23.3), Vector3(12.6, 1.5, 21.2), "gym", ["gym"]],
	"archiv": ["raum_archiv", "archiv", Vector3(-2, 0, 23.7), Vector3(5, 3.4, 30.5), Vector3(1.6, 1.5, 26.3), "archiv", ["archiv"]],
	"treff": ["raum_treff", "treff", Vector3(9.4, 0, 23.7), Vector3(16.4, 3.4, 30.5), Vector3(10.8, 1.5, 27.0), "treff", ["treff"]],
	"kantine": ["raum_kantine", "kantine", Vector3(5, 0, -18.5), Vector3(16.4, 3.4, -10), Vector3(9.8, 1.5, -14.2), "kantine", ["kantine"]],
	"wc": ["raum_wc", "wc", Vector3(9.6, 0, -9.8), Vector3(16.4, 2.9, -6.2), Vector3(12.2, 1.5, -7.6), "wc", ["wc"]],
	"chef2": ["raum_chef", "", Vector3(-5, 0, -6), Vector3(9.4, 3.4, 6), Vector3(0.2, 1.45, 0), "chef2", ["chef2"]],
	"foyer": ["raum_foyer", "foyer", Vector3(5, 0, 56), Vector3(9.4, 3.4, 64), Vector3(7.2, 1.5, 60), "foyer", ["foyer", "aufzug2", "aufzug3", "statistik", "medi", "kammer", "test"]],
	"statistik": ["raum_statistik", "statistik", Vector3(-8, 0, 55), Vector3(5, 3.4, 63.95), Vector3(-1, 1.6, 59.7), "statistik", ["statistik"]],
	"medi": ["raum_medi", "medi", Vector3(2, 0, 64.2), Vector3(12, 3.4, 74.2), Vector3(6.6, 1.5, 69.6), "medi", ["medi"]],
	"kammer": ["raum_kammer", "kammer", Vector3(9.6, 0, 56.05), Vector3(12.5, 2.55, 58.45), Vector3(11.0, 1.3, 57.25), "kammer", ["kammer"]],
	"test": ["raum_test", "test", Vector3(5, 0, 47), Vector3(12.5, 3.4, 55.94), Vector3(8.6, 1.5, 52.7), "test", ["test"]],
	"filmfoyer": ["raum_filmfoyer", "filmfoyer", Vector3(5, 0, 114), Vector3(9.4, 3.4, 124), Vector3(7.2, 1.5, 119.2), "filmfoyer", ["filmfoyer", "aufzug4", "aufzug5", "kino", "atelier", "galerie", "galerietor"]],
	"galerie": ["raum_galerie", "galerie", Vector3(11.1, 0, 114.1), Vector3(17.1, 4.3, 124), Vector3(13.0, 1.6, 121.6), "galerie", ["galerie"]],
	"kino": ["raum_kino", "kino", Vector3(-8, 0, 115), Vector3(4.9, 5.2, 124), Vector3(-1.6, 2.0, 119.5), "kino", ["kino"]],
	"atelier": ["raum_atelier", "atelier", Vector3(-3.5, 0, 103.7), Vector3(11.5, 3.4, 113.94), Vector3(5.0, 1.6, 111.0), "atelier", ["atelier"]],
	"garage": ["raum_garage", "garage", Vector3(-7.6, 0, 171.6), Vector3(9.4, 2.95, 188.4), Vector3(2.0, 1.4, 179.6), "garage", ["garage", "aufzug6", "aufzug7"]],
	"wohnen": ["raum_wohnen", "wohnen", Vector3(0, 0, 235.9), Vector3(7.4, 2.96, 244.1), Vector3(4.6, 1.5, 239.8), "wohnen", ["wohnen", "schlafen", "bad", "balkon"]],
	"schlafen": ["raum_schlafen", "schlafen", Vector3(7.6, 0, 235.9), Vector3(11.78, 2.96, 241.0), Vector3(8.7, 1.6, 238.9), "schlafen", ["schlafen"]],
	"bad": ["raum_bad", "bad", Vector3(7.6, 0, 241.1), Vector3(11.78, 2.96, 244.1), Vector3(9.3, 1.5, 242.35), "bad", ["bad"]],
	"balkon": ["raum_balkon", "balkon", Vector3(-0.1, 0, 233.8), Vector3(7.6, 2.96, 235.74), Vector3(5.0, 1.5, 235.0), "balkon", ["balkon", "wohnen", "schlafen"]],
	"deko2": ["raum_deko", "", Vector3(-5, 0, -6), Vector3(9.4, 3.4, 6), Vector3(0.2, 1.45, 0), "chef2", ["chef2", "gang_sued"]],
}
## Raumname für Dinge und Figuren zu den Zimmern des Grundrisses
const RAUM_VON := {"lobby": "gang", "gang_sued": "gang", "gang_nord": "gang", "aufzug0": "gang", "aufzug1": "gang", "aufzug2": "foyer", "aufzug3": "foyer", "aufzug4": "filmfoyer", "aufzug5": "filmfoyer", "galerietor": "filmfoyer", "aufzug6": "garage", "aufzug7": "garage"}

const VOR_DER_WAND := 0.12
const TUER_X := 9.30
## Wände, Decken und Böden des Apartments: Ihre Dreiecke laufen über die Raumgrenzen, darum sind sie immer alle zusammen da
const ROHBAU := ["Eichenparkett", "Terrazzoboden", "Aussenwaende", "Eingangsfassade", "Flur_und_Trennwaende", "Decke", "Zimmertueren"]
const HAUS_UNTEN := -156.0
const HAUS_OBEN := 31.2

var anker: Dictionary
var lagen: Dictionary               ## Orte im Flügel aus fluegel.json: [x, y, z, Gier, Breite]
var heim := {}                      ## Apartment: "stoffe", "tasten", "aussicht" aus wohnung.json
var stadt: Texture2D
var raeume := {}                    ## Modellname -> Node3D
var sichtbar := {}
static var _karten := {}
var _stoffe := {}                   ## Schaltername -> Materialien
var _schalter := {}
var _schein := {}
var _lichtwerte := {}
var _spiegel: Node3D
var _spiegel_stufe := 1
var _boden: ShaderMaterial
var _tueren: Array[Array] = []
var _tuer_wunsch := {}
var _aus_seit := {}
var _fassaden := {}                 ## Etage -> Außenhaut
var _umgebung: Environment
var _auge := Vector2.INF
var _rohbau: Node3D


func _ready() -> void:
	anker = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anker.json"))
	lagen = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fluegel.json"))
	lagen.merge(JSON.parse_string(FileAccess.get_file_as_string("res://assets/anbau.json")))
	for d in ["filmetage", "garage", "wohnung"]:
		lagen.merge(JSON.parse_string(FileAccess.get_file_as_string("res://assets/%s.json" % d)))
	for k: String in lagen.keys():
		if k.begins_with("_"):                     # keine Orte, sondern Angaben zum Originalmodell
			heim[k.substr(1)] = lagen[k]
			lagen.erase(k)
	_lichtwerte = JSON.parse_string(FileAccess.get_file_as_string("res://assets/raumlicht.json"))
	Grundriss.laden()
	stadt = load("res://assets/stadt.jpg")
	_himmel()
	for m: String in MODELLE:
		if m not in Grundriss.HEIM:                # das Apartment kommt erst, wenn man hinfährt
			_modell(m)
	# Zweite, nach unten gespiegelte Kopie: ergibt die Spiegelung im polierten Boden des Chefbüros
	_spiegel = Node3D.new()
	_spiegel.name = "Spiegelung"
	_spiegel.scale = Vector3(1, -1, 1)
	for m in ["chef", "lobby", "deko"]:
		var k: Node3D = raeume[m].duplicate()
		k.visible = true
		_einrichten(k, m, true)
		_spiegel.add_child(k)
	add_child(_spiegel)
	_fassade()
	_aufzugtueren()
	for s in ["chef", "gang", "team_west", "team_ost", "leiter", "gym", "archiv", "treff", "kantine", "wc", "chef2", "foyer", "statistik", "medi", "kammer", "test", "filmfoyer", "kino", "atelier", "galerie", "garage"]:
		var w: Array = (Einst.hole("licht_raeume") as Dictionary).get(s, [1.0, 1.0])
		licht(s, w[0], w[1], false)


func _modell(m: String) -> void:
	var n: Node3D = (load("res://assets/%s.glb" % MODELLE[m][0]) as PackedScene).instantiate()
	n.name = m
	n.transform = lage_von(m)
	_einrichten(n, m, false)
	add_child(n)
	raeume[m] = n


## Einen Raum aus dem Apartment dazustellen; seine Dateien hat Wohnung schon geladen
func nachstellen(m: String) -> void:
	if raeume.has(m):
		return
	_modell(m)
	raeume[m].visible = false
	var w: Array = (Einst.hole("licht_raeume") as Dictionary).get(m, [1.0, 1.0])
	licht(m, w[0], w[1], false)
	sichtbar = {}                                  # beim nächsten Blick neu entscheiden
	_auge = Vector2.INF


## Holt den Rohbau aus den Räumen heraus. Wird ein Nachbarraum ausgeblendet, fehlte sonst ein Dreieck in der gemeinsamen Wand.
func rohbau() -> void:
	_rohbau = Node3D.new()
	_rohbau.name = "Rohbau"
	add_child(_rohbau)
	for m in Grundriss.HEIM:
		for n in raeume[m].get_children():
			if String(n.name) in ROHBAU:
				n.reparent(_rohbau)
	_rohbau.visible = sichtbar.keys().any(func(z: String) -> bool: return Grundriss.etage(z) == "07")


## Lage eines Modells; der Teamraum steht zweimal, das Chefbüro auch
static func lage_von(m: String) -> Transform3D:
	match m:
		"team_ost":
			return Transform3D(Basis(Vector3.UP, PI), OST)
		"chef2", "deko2":
			return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(3.2, 0, 36))
	return Transform3D()


## Ort aus dem Flügel als Lage, auf Wunsch im gedrehten Zwilling des Raums
func lage(name_: String, modell := "") -> Transform3D:
	var a: Array = lagen[name_]
	var t := Transform3D(Basis(Vector3.UP, a[3]), Vector3(a[0], a[1], a[2]))
	return lage_von(modell) * t if modell else t


## Alle Orte samt denen im Zwilling des Teamraums und im zweiten Chefbüro, als [x, y, z, Gier, Breite]
func alle_lagen() -> Dictionary:
	var d := {}
	for n: String in lagen:
		var a: Array = lagen[n]
		var team: bool = n in ["schalter_team", "tv_team"] or n.begins_with("platz") and n != "platz_leiter" or n.begins_with("team_pc")
		d["schalter_team_west" if n == "schalter_team" else n] = a
		for z: Array in [["team_ost", "_ost", team], ["chef2", "2", n in ["schalter_chef", "flipper"]]]:
			if z[2]:
				var t := lage(n, z[0])
				d[n + z[1]] = [t.origin.x, t.origin.y, t.origin.z, t.basis.get_euler().y] + a.slice(4)
	return d


func ort(name_: String) -> Vector3:
	var a: Array = anker[name_]
	return Vector3(a[0], a[1], a[2])


## 2: ganzer Raum spiegelt sich, 1: ohne Pflanzen, 0: nur Näherung aus dem Spiegelbild
func spiegelung(stufe: int) -> void:
	_spiegel_stufe = stufe
	for p in _spiegel.find_children("pflanze*", "MeshInstance3D", true, false):
		p.visible = stufe > 1
	_spiegel_an()


func _spiegel_an() -> void:
	var an: bool = _spiegel_stufe > 0 and (sichtbar.is_empty() or sichtbar.has("chef"))
	_spiegel.visible = an
	_boden.set_shader_parameter("planar", 1.0 if an else 0.0)


# ------------------------------------------------------------------ Licht
## Stellt Lampen und Lichtlinien eines Raums, 0 bis 1
func licht(raum: String, lampen: float, linien: float, merken := true) -> void:
	_schalter[raum] = Vector2(lampen, linien)
	for m: ShaderMaterial in _stoffe.get(raum, []):
		m.set_shader_parameter("schalter", Vector2(lampen, linien))
	if merken:
		var d: Dictionary = (Einst.hole("licht_raeume") as Dictionary).duplicate()
		d[raum] = [lampen, linien]
		Einst.setze("licht_raeume", d)
	licht_geaendert.emit(raum)


## Das dritte Licht eines Raums färben. Im Kino ist das der Schein der Leinwand, überall sonst die Stadt (bleibt weiß).
func schein(raum: String, farbe: Vector3) -> void:
	if (_schein.get(raum, Vector3.ONE) as Vector3).distance_squared_to(farbe) < 1e-6:
		return
	_schein[raum] = farbe
	for m: ShaderMaterial in _stoffe.get(raum, []):
		m.set_shader_parameter("leinwand", farbe)


func schalter(raum: String) -> Vector2:
	return _schalter.get(raum, Vector2.ONE)


## Mittlere Helligkeit eines Raums für bewegliche Dinge: [Lampen, Akzent, Stadt] als Vector3; geschaltet = Wandschalter schon eingerechnet
func raumlicht(raum: String, geschaltet := true) -> Array:
	var k: Dictionary = _lichtwerte.get({"team_west": "team", "team_ost": "team", "chef2": "chef"}.get(raum, raum), _lichtwerte.chef)
	var s := schalter(raum) if geschaltet else Vector2.ONE
	var v := func(n: String) -> Vector3: return Vector3(k[n][0], k[n][1], k[n][2])
	return [v.call("a") * s.x, v.call("b") * s.y, v.call("c") * (_schein.get(raum, Vector3.ONE) as Vector3)]


# ------------------------------------------------------------------ Sicht
func _process(_dt: float) -> void:
	var k := get_viewport().get_camera_3d()
	if k == null:
		return
	var hier := Vector2(k.global_position.x, k.global_position.z)
	if hier.distance_squared_to(_auge) > 0.0025 or Engine.get_process_frames() % 12 == 0:
		_auge = hier
		sicht(hier)


## Hintergrund ganz durchsichtig, für die Durchsicht
func durchsichtig(an: bool) -> void:
	_umgebung.background_color = Color(0, 0, 0, 0) if an else Color.BLACK


## Im Wald ist vom Büro nichts zu sehen und nichts zu rechnen
func draussen(an: bool) -> void:
	set_process(not an)
	_umgebung.background_mode = Environment.BG_COLOR if an else Environment.BG_SKY
	_umgebung.background_color = Color.BLACK
	visible = not an
	if an:
		sichtbar = {"wald": true}
		for m: String in raeume:
			raeume[m].visible = false
		if _rohbau:
			_rohbau.visible = false
		_spiegel.visible = false
		sicht_geaendert.emit(sichtbar)
	else:
		_auge = Vector2.INF
		_aus_seit.clear()


## Zeigt nur, was vom Standort aus zu sehen sein kann. Ausgeblendet wird mit etwas Verzögerung.
func sicht(auge: Vector2) -> void:
	var neu := Grundriss.sichtbare(auge)
	var jetzt := Time.get_ticks_msec()
	for z: String in neu:
		_aus_seit[z] = jetzt
	for z: String in sichtbar:
		if not neu.has(z) and jetzt - int(_aus_seit.get(z, 0)) < 600:
			neu[z] = true
	if neu.size() == sichtbar.size() and neu.has_all(sichtbar.keys()):
		return
	sichtbar = neu
	# Unter der Erde gibt es keinen Himmel: Dort ist auch der letzte Bildpunkt neben einer Kante dunkel statt Stadtlicht
	_umgebung.background_mode = Environment.BG_COLOR if neu.keys().all(func(z: String) -> bool: return Grundriss.etage(z) == "U1") else Environment.BG_SKY
	for m: String in raeume:
		raeume[m].visible = (MODELLE[m][6] as Array).any(func(z: String) -> bool: return neu.has(z))
	if _rohbau:
		_rohbau.visible = neu.keys().any(func(z: String) -> bool: return Grundriss.etage(z) == "07")
	for etage: String in _fassaden:
		_fassaden[etage].visible = neu.keys().any(func(z: String) -> bool: return Grundriss.etage(z) == etage)
	_spiegel_an()
	sicht_geaendert.emit(neu)


## Ist dieser Raum (Name für Dinge und Figuren) zu sehen?
func zeigt(raum: String) -> bool:
	if sichtbar.is_empty():
		return true
	if raum == "gang":
		return ["lobby", "gang_sued", "gang_nord", "aufzug0", "aufzug1"].any(func(z: String) -> bool: return sichtbar.has(z))
	return sichtbar.has(raum)


static func raum_bei(p: Vector3) -> String:
	var z := Grundriss.zimmer(Vector2(p.x, p.z))
	return RAUM_VON.get(z, z if z else "gang")


# ------------------------------------------------------------------ Himmel und Außenwand
func _himmel() -> void:
	var himmel := ShaderMaterial.new()
	himmel.shader = load("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("stadt", stadt)
	var sky := Sky.new()
	sky.sky_material = himmel
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.86, 0.72)
	e.ambient_light_energy = 0.75
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_umgebung = e
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)


## Das eigene Hochhaus von außen, je Etage einmal rundherum. Von innen unsichtbar, durch die Fenster der anderen Flügel zu sehen.
## Steht knapp vor den Wänden: Dahinter schaut man nie in einen fremden Raum.
func _fassade() -> void:
	var s := ShaderMaterial.new()
	s.shader = load("res://shader/fassade.gdshader")
	s.set_shader_parameter("stadt", stadt)
	for etage: String in Grundriss.UMRISS:
		var umriss: Array = Grundriss.UMRISS[etage]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in umriss.size():
			var a: Vector2 = umriss[i]
			var b: Vector2 = umriss[(i + 1) % umriss.size()]
			var r := (b - a).normalized()
			var n := Vector2(-r.y, r.x)
			# An Außenecken bis zur Nachbarseite, an Innenecken bis an deren Wand
			var vor: Vector2 = (a - umriss[i - 1]).normalized()
			var nach: Vector2 = (umriss[(i + 2) % umriss.size()] - b).normalized()
			a += n * VOR_DER_WAND - r * (VOR_DER_WAND if vor.cross(r) < 0.0 else 0.0)
			b += n * VOR_DER_WAND + r * (VOR_DER_WAND if r.cross(nach) < 0.0 else 0.0)
			var l := a.distance_to(b)
			var e := [Vector3(a.x, HAUS_UNTEN, a.y), Vector3(b.x, HAUS_UNTEN, b.y), Vector3(b.x, HAUS_OBEN, b.y), Vector3(a.x, HAUS_OBEN, a.y)]
			var u := [Vector2(0, HAUS_UNTEN), Vector2(l, HAUS_UNTEN), Vector2(l, HAUS_OBEN), Vector2(0, HAUS_OBEN)]
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(Vector3(n.x, 0, n.y))
				st.set_uv(u[k])
				st.set_uv2(Vector2(l - u[k].x, 0))
				st.add_vertex(e[k])
		var m := MeshInstance3D.new()
		m.name = "Fassade" + etage
		m.mesh = st.commit()
		m.material_override = s
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_fassaden[etage] = m
	# Blende in der Fuge zwischen Statistik und Meditation, sonst sieht man am Glas vorbei ins Freie
	var fuge := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 3.4)
	fuge.mesh = q
	fuge.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(4.96, 1.7, 64.18))
	var dunkel := StandardMaterial3D.new()
	dunkel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dunkel.albedo_color = Color(0.05, 0.04, 0.035)
	fuge.material_override = dunkel
	raeume["foyer"].add_child(fuge)


# ------------------------------------------------------------------ Aufzüge
func _aufzugtueren() -> void:
	for i in 8:
		var paar := []
		@warning_ignore("integer_division")
		var flur: String = ["gang", "foyer", "filmfoyer", "garage"][i / 2]
		for s in 2:
			var m := MeshInstance3D.new()
			var q := BoxMesh.new()
			q.size = Vector3(0.03, 2.25, 0.58)        # stoßen in der Mitte aneinander; oben und unten steckt der Rand im Rahmen
			m.mesh = q
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var stoff := ShaderMaterial.new()
			stoff.shader = load("res://shader/aufzugtuer.gdshader")
			m.material_override = stoff
			(_stoffe.get_or_add(flur, []) as Array).append(stoff)
			raeume[flur].add_child(m)
			var t := lage(["aufzugtuer%d", "aufzugtuer43_%d", "aufzugtuer44_%d", "aufzugtuerU1_%d"][i / 2] % (i % 2))
			t.origin.x = TUER_X                      # mitten im Rahmen, nicht davor: Offen verschwinden die Flügel in der Wand
			stoff.set_shader_parameter("oeffnung", Vector2(t.origin.z - 0.584, t.origin.z + 0.584))
			m.set_meta("zu", t.origin + Vector3(0, 0, -0.29 + s * 0.58))
			m.set_meta("auf", t.origin + Vector3(0, 0, -0.29 + s * 0.58 + (s * 2 - 1) * 0.55))
			m.position = m.get_meta("zu")
			paar.append(m)
		_tueren.append(paar)


## Offen, solange noch jemand die Tür offen haben will (Figuren oder Spieler)
func aufzug(i: int, offen: bool, wer := "figur") -> void:
	var w: Dictionary = _tuer_wunsch.get_or_add(i, {})
	var vorher := w.size() > 0
	if offen:
		w[wer] = true
	else:
		w.erase(wer)
	offen = w.size() > 0
	if offen == vorher:
		return
	for m: MeshInstance3D in _tueren[i]:
		m.create_tween().set_trans(Tween.TRANS_SINE).tween_property(m, "position", m.get_meta("auf" if offen else "zu"), 0.9)


# ------------------------------------------------------------------ Materialien
static func karte(name_: String) -> Texture2D:
	if not _karten.has(name_):
		_karten[name_] = ImageTexture.create_from_image(load("res://assets/%s.res" % name_) as Image)
	return _karten[name_]


## Das Apartment bringt seine eigenen Texturen mit: zwei Stapel für alle Flächen, je Stoff ein Eintrag aus wohnung.json
func _heimstoff(modell: String, art: String) -> Material:
	var m := ShaderMaterial.new()
	if art == "glas":
		m.shader = load("res://shader/glas.gdshader")
	elif art.begins_with("licht_"):
		m.shader = load("res://shader/leuchte.gdshader")
		m.set_shader_parameter("art", 4.0 if art == "licht_neon" else 0.0)
	else:
		m.shader = load("res://shader/%s.gdshader" % art)
		if art == "atelier_spiegel":
			m.set_shader_parameter("rundbild", karte("spiegel_flur"))
			m.set_shader_parameter("mitte", Vector3(7.24, 1.53, 243.647))
			m.set_shader_parameter("kasten_min", MODELLE.wohnen[2])
			m.set_shader_parameter("kasten_max", MODELLE.wohnen[3])
			return m
		var werte := PackedVector4Array()
		for w: Array in heim.stoffe:
			werte.append(Vector4(w[1], w[2], w[3], w[4]))
		m.set_shader_parameter("stoff", werte)
		var vorn := "licht" if art in ["atelier", "atelier_zwei", "atelier_loch"] else "punkt"
		for k in ["a", "b", "c"]:
			m.set_shader_parameter("licht_" + k, karte("%s_%s_%s" % [vorn, modell, k]))
		for t in ["klein", "gross", "schrift"]:
			if (t == "schrift") == art.contains("schrift"):
				m.set_shader_parameter(t, load("res://assets/atelier_%s.%s" % [t, "png" if t == "schrift" else "jpg"]))
	for k in ["a", "b"]:
		m.set_shader_parameter("spiegel_" + k, karte("spiegel_%s_%s" % [modell, k]))
	(_stoffe.get_or_add(modell, []) as Array).append(m)
	return m


func _material(modell: String, gruppe: String, art: String, gespiegelt: bool) -> Material:
	if modell in Grundriss.HEIM:
		return _heimstoff(modell, art) if art != "huelle" else null
	var i: Array = MODELLE[modell]
	var licht_: String = i[1]
	var teil: String = {"warm": "licht_warm", "akz": "licht_akzent", "glas": "glas", "pfl": "pflanze"}.get(gruppe.get_slice("_", 0), gruppe) if "_" in gruppe and not gruppe.begins_with("licht") else gruppe
	var m := ShaderMaterial.new()
	var spiegel := "spiegel_%s_" % licht_ if licht_ else "spiegel_"
	var zurueck := lage_von(modell).affine_inverse()
	match teil:
		"boden":
			m.shader = load("res://shader/boden.gdshader")
			for k in ["a", "b", "c"]:
				m.set_shader_parameter("licht_" + k, karte("licht_boden_" + k))
			m.set_shader_parameter("struktur", load("res://assets/struktur_boden.png"))
			m.render_priority = -10
			if modell == "chef":
				_boden = m
			else:
				m.set_shader_parameter("planar", 0.0)
		"pflanze":
			m.shader = load("res://shader/pflanze.gdshader")
		"licht_warm", "licht_akzent":
			m.shader = load("res://shader/leuchte.gdshader")
			m.set_shader_parameter("art", 4.0 if art == "licht_neon" else 3.0 if art == "licht_salz" else 2.0 if art == "kern" else 1.0 if teil == "licht_akzent" else 0.0)
		"glas":
			if gespiegelt:
				if art != "glas_aussen":
					return null
				m.shader = load("res://shader/glas_spiegelung.gdshader")
				m.set_shader_parameter("stadt", stadt)
				return m
			m.shader = load("res://shader/glas.gdshader")
			m.set_shader_parameter("glanz", 0.06 if art == "glas_aussen" else 0.045)
		_:
			var w: Array = RAUHEIT.get(art, RAUHEIT["matt"])
			m.shader = load("res://shader/%s.gdshader" % ("bild" if BILDER.has(art) else "raum"))
			var l := licht_ if licht_ else gruppe.trim_prefix("r_")
			for k in ["a", "b", "c"]:
				m.set_shader_parameter("licht_" + k, karte("licht_%s_%s" % [l, k]))
			if art == "estrich":
				m.set_shader_parameter("toenung", Vector3(3.1, 3.1, 3.1))      # heller Epoxidboden wie im Chefbüro
			if BILDER.has(art):
				m.set_shader_parameter("bilder", load("res://assets/%s.png" % BILDER[art]))
			m.set_shader_parameter("rauheit", w[0])
			m.set_shader_parameter("metall", w[1])
			m.set_shader_parameter("glanz", w[2])
			m.set_shader_parameter("struktur", load("res://assets/struktur_%s.png" % w[3]))
			m.set_shader_parameter("struktur_kraft", w[4])
			m.set_shader_parameter("struktur_mass", w[5])
			m.set_shader_parameter("fugen", w[6] if w.size() > 6 else 0.0)
			m.set_shader_parameter("gespiegelt", 1.0 if gespiegelt else 0.0)
	if teil not in ["pflanze", "licht_warm", "licht_akzent"]:
		m.set_shader_parameter("spiegel_a", karte(spiegel + "a"))
		m.set_shader_parameter("spiegel_b", karte(spiegel + "b"))
		m.set_shader_parameter("nach_lokal", Projection(zurueck))
		m.set_shader_parameter("kasten_min", i[2])
		m.set_shader_parameter("kasten_max", i[3])
		m.set_shader_parameter("kasten_ort", i[4])
	(_stoffe.get_or_add(i[5], []) as Array).append(m)
	return m


func _einrichten(wurzel: Node, modell: String, gespiegelt: bool) -> void:
	for k: MeshInstance3D in wurzel.find_children("*", "MeshInstance3D", true, false):
		var gruppe := String(k.name)
		if gespiegelt and gruppe == "boden":
			k.visible = false
			continue
		if gruppe.begins_with("Huelle"):           # nur für Zusammenstöße
			k.visible = false
			continue
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in k.mesh.get_surface_count():
			var alt := k.mesh.surface_get_material(i)
			var neu := _material(modell, gruppe, alt.resource_name if alt else "", gespiegelt)
			k.set_surface_override_material(i, neu if neu else _unsichtbar())


func _unsichtbar() -> Material:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.albedo_color = Color(0, 0, 0, 0)
	return m
