class_name Lebendig
extends Node3D
## Alles Bewegliche im Büro: baut je Raum einen Knoten mit Dingen, Schaltern und Geräten.
##
## aufbauen(haupt, lagen)   lagen = fluegel.json; was dort einen Anker hat, entsteht. Das Chefbüro gibt es immer.
## aktiv(raum, an)          Raum zeigen und rechnen lassen oder ganz stilllegen. Anfangs ist nur das Chefbüro an.
## licht_geschaltet         Wandschalter: Raum, Lampen 0..1.4, Lichtlinien 0..1.4. Das Chefbüro stellt sich über Einst selbst.
## aufraeumen()             alles heil zurück an seinen Platz
## schirme()                Bildschirme, auf die man zeigen kann (für Spieler.schirme)

signal licht_geschaltet(raum: String, lampen: float, linien: float)

const RAEUME: PackedStringArray = ["chef", "gang", "team_west", "team_ost", "leiter", "gym", "archiv", "treff", "kantine", "wc"]
## Im gebackenen Chefbüro stehen noch Tasse und Bücher, die es hier beweglich gibt: diese Stellen bekommen keine Hülle
const LUECKEN: Array[AABB] = [AABB(Vector3(-1.05, 0.7505, 0.40), Vector3(0.14, 0.12, 0.14)), AABB(Vector3(2.50, 0.3825, -1.83), Vector3(0.32, 0.06, 0.36))]
static var _ich: Lebendig

var haupt: Node3D
var greifer: Greifer
var scherben: Scherben
var schalter := {}                 ## Raum -> Lichtschalter
var flipper: Flipper
var roboter: Putzroboter
var boxsack: Boxsack
var kaffee: Kueche.Kaffeemaschine
var snack: Kueche.Snackautomat
var automat: Spielereien.Automat
var aquarium: Spielereien.Aquarium
var pendel: Spielereien.Kugelpendel
var lampe: Spielereien.Lampe
var umgebung: Spielereien.Umgebung
var _raum := {}
var _bau := {}                     ## Raum -> offene Bauschritte
var _an := {}
var _lagen: Dictionary


func _enter_tree() -> void:
	_ich = self


## Kopf des Spielers in der Welt
static func kopf() -> Transform3D:
	return _ich.haupt.spieler.kamera.global_transform if is_instance_valid(_ich) and _ich.haupt else Transform3D()


static func mund() -> Vector3:
	return kopf() * Vector3(0, -0.075, -0.085)


## Neues Ding in einem Raum, passend zur Art
static func neues_ding(art: String, raum: String, farbe := Color.WHITE, inhalt := "", fuell := 0.0) -> Ding:
	var d: Ding
	match art:
		"tumbler", "tasse", "flasche_a", "flasche_b", "flasche_c":
			d = Gefaess.new(art, raum, farbe, inhalt, fuell)
		"zigarette":
			d = Zigarette.new(raum)
		"feuerzeug":
			d = Feuerzeug.new(raum)
		"eiswuerfel":
			d = Spielereien.Eiswuerfel.new(raum)
		"papierball":
			d = Spielereien.Papierball.new(raum)
		"ente":
			d = Spielereien.Ente.new(raum)
		"tischlampe":
			d = Spielereien.Lampe.new(raum)
		"lavalampe":
			d = Spielereien.Lavalampe.new(raum)
		"radio":
			d = Spielereien.Radio.new(raum)
		_:
			d = Ding.new(art, raum, farbe)
	if is_instance_valid(_ich):
		_ich._raum[raum].add_child(d)
	return d


func aufbauen(haupt_: Node3D, lagen: Dictionary) -> void:
	haupt = haupt_
	_lagen = lagen
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	add_child(Klang.new())
	add_child(Flecken.new())
	add_child(Dunst.new())
	scherben = Scherben.new()
	add_child(scherben)
	var hin := Node3D.new()
	hin.name = "Hinweise"
	add_child(hin)
	Hinweis.ort_ = hin
	var unterwegs := Node3D.new()
	unterwegs.name = "Unterwegs"
	add_child(unterwegs)
	Ding.ebene = unterwegs
	Kollision.boden(self)
	greifer = Greifer.new(haupt)
	add_child(greifer)
	umgebung = Spielereien.Umgebung.new(haupt.spieler)
	add_child(umgebung)
	add_child(Spielereien.Luftverkehr.new())
	for r in RAEUME:
		var n := Node3D.new()
		n.name = r
		add_child(n)
		_raum[r] = n
		_bau[r] = []
		_an[r] = r == "chef"
		if r != "chef":
			n.visible = false
			n.process_mode = PROCESS_MODE_DISABLED
		_schalter(r)
	_chef()
	_gym()
	_kantine()
	_wc()
	_buero()
	_fertig_bauen("chef")
	Einst.geaendert.connect(_einst)
	_einst("warm_kraft")


func aktiv(raum: String, an: bool) -> void:
	if not _raum.has(raum) or _an[raum] == an:
		return
	_an[raum] = an
	if an:
		_fertig_bauen(raum)
	var n: Node3D = _raum[raum]
	n.visible = an
	n.process_mode = PROCESS_MODE_INHERIT if an else PROCESS_MODE_DISABLED
	if an:
		for d in Ding.alle:
			if d.get_parent() == n:
				d._schatten.call_deferred()
	else:
		for d in Ding.alle:
			if d.get_parent() == n and d._platz >= 0:
				Flecken.liste.kein_schatten(d._platz)


func ist_aktiv(raum: String) -> bool:
	return _an.get(raum, false)


func schirme() -> Array[Schirm]:
	var l: Array[Schirm] = []
	if is_instance_valid(automat):
		l.append(automat)
	return l


func _fertig_bauen(raum: String) -> void:
	var l: Array = _bau[raum]
	_bau[raum] = []
	for c: Callable in l:
		c.call()


## Baut die anderen Räume nach und nach im Voraus, je Bild höchstens einen Schritt
func _process(_dt: float) -> void:
	for r in RAEUME:
		if _bau[r]:
			(_bau[r].pop_front() as Callable).call()
			return
	set_process(false)


func aufraeumen() -> void:
	scherben.alles_weg()
	Flecken.liste.aufwischen()
	for d: Ding in Ding.alle.duplicate():
		if is_instance_valid(d) and d.haende.is_empty() and (d.kaputt or d.fluechtig or d.woanders() or d is Gefaess and (d as Gefaess).menge < (d as Gefaess)._voll_heim):
			d.zurueck()


# ------------------------------------------------------------------ Licht
func _schalter(r: String) -> void:
	var a := "schalter_" + ("team" if r.begins_with("team") else r)
	if not _lagen.has(a):
		return
	var l: Array = _lagen[a]
	var t := Transform3D(Basis(Vector3.UP, l[3]), Vector3(l[0], l[1], l[2]))
	if r == "team_ost":                    # steht um 180 Grad gedreht gegenüber
		t = Transform3D(Basis(Vector3.UP, PI), Vector3(14.4, 0, 22)) * t
	var s := Lichtschalter.new(r)
	s.transform = t
	_raum[r].add_child(s)
	schalter[r] = s
	s.geschaltet.connect(func(raum: String, lampen: float, linien: float) -> void:
		licht_geschaltet.emit(raum, lampen, linien)
		if raum == "chef":
			Einst.setze("warm_kraft", lampen)
			Einst.setze("akzent_kraft", linien))


func _einst(n: String) -> void:
	if n in ["warm_kraft", "akzent_kraft"] and schalter.has("chef"):
		(schalter.chef as Lichtschalter).setzen(Einst.hole("warm_kraft"), Einst.hole("akzent_kraft"))


# ------------------------------------------------------------------ Bauen
func _dann(raum: String, was: Callable) -> void:
	_bau[raum].append(was)


## Ding an einen Platz stellen
func stelle(art: String, raum: String, ort: Vector3, gier := 0.0, farbe := Color.WHITE, inhalt := "", fuell := 0.0, wach := false) -> void:
	_dann(raum, func() -> void:
		var d := neues_ding(art, raum, farbe, inhalt, fuell)
		d.hinstellen(Transform3D(Basis(Vector3.UP, gier), ort), not wach))


func _lage(n: String) -> Transform3D:
	var l: Array = _lagen[n]
	return Transform3D(Basis(Vector3.UP, l[3]), Vector3(l[0], l[1], l[2]))


static func _lin(r: float, g: float, b: float) -> Color:
	return Color(r, g, b).linear_to_srgb()


func _chef() -> void:
	var c := "chef"
	var orange := _lin(0.55, 0.19, 0.055)
	# Schreibtisch
	var t := 0.7502
	stelle("tasse", c, Vector3(-0.98, t, 0.47), -PI / 2, orange, "kaffee", 0.80)
	stelle("untersetzer", c, Vector3(-1.02, t, -0.80))
	stelle("tumbler", c, Vector3(-1.02, t + 0.0062, -0.80), 0.0, Color.WHITE, "whisky", 0.30)
	stelle("aschenbecher", c, Vector3(-0.90, t, -1.00))
	stelle("schachtel", c, Vector3(-1.08, t, -0.98), 1.25)
	stelle("feuerzeug", c, Vector3(-0.96, t, -1.16), 1.0)
	stelle("flasche_a", c, Vector3(-1.24, t, -0.86), 1.4, Color.WHITE, "whisky", 0.72)
	stelle("ente", c, Vector3(-1.32, t, 0.52), 1.0)
	stelle("wuerfel", c, Vector3(-0.83, t, 0.66), 0.4)
	stelle("wuerfel", c, Vector3(-0.87, t, 0.71), 1.1)
	stelle("papierball", c, Vector3(-0.86, t + 0.031, 0.92))
	stelle("papierball", c, Vector3(-0.95, t + 0.031, 0.98), 2.0)
	stelle("papierball", c, Vector3(-1.05, t + 0.031, 0.92), 4.0)
	stelle("papierkorb", c, Vector3(-0.55, 0.001, 1.72))
	_dann(c, func() -> void:
		pendel = Spielereien.Kugelpendel.new(c)
		pendel.position = Vector3(-1.10, t, 0.70)
		pendel.rotation.y = PI / 2
		_raum[c].add_child(pendel))
	# Studio-Tisch
	stelle("stifthalter", c, Vector3(1.24, t, 1.10), 0.3)
	stelle("blechrobo", c, Vector3(3.42, t, 1.06), -0.5)
	stelle("papierball", c, Vector3(1.42, t + 0.031, 1.22), 1.0)
	# Couchtisch
	var g := 0.3822
	stelle("buch", c, Vector3(2.67, g, -1.65), 0.12, _lin(0.04, 0.10, 0.16))
	stelle("buch", c, Vector3(2.67, g + 0.0302, -1.64), -0.18, _lin(0.45, 0.42, 0.36))
	stelle("untersetzer", c, Vector3(2.84, g, -1.42))
	stelle("untersetzer", c, Vector3(2.60, g, -1.25))
	stelle("tumbler", c, Vector3(2.84, g + 0.0062, -1.42))
	stelle("tumbler", c, Vector3(2.60, g + 0.0062, -1.25), 0.5)
	stelle("flasche_b", c, Vector3(2.42, g, -1.88), 0.6, Color.WHITE, "kraeuter", 0.65)
	stelle("flasche_c", c, Vector3(2.24, g, -1.68), 0.9, Color.WHITE, "wasser", 0.90)
	stelle("eiskuebel", c, Vector3(2.60, g, -1.90))
	stelle("w20", c, Vector3(1.55, 0.20, -2.30), 0.3, Color.WHITE, "", 0.0, true)
	# Sideboard unter dem Wandbild
	var s := 0.5003
	_dann(c, func() -> void:
		lampe = neues_ding("tischlampe", c)
		lampe.hinstellen(Transform3D(Basis(Vector3.UP, PI), Vector3(1.72, s, 3.66))))
	stelle("radio", c, Vector3(2.18, s, 3.69), PI)
	stelle("topfpflanze", c, Vector3(2.55, s, 3.68), 1.0, _lin(0.10, 0.14, 0.15))
	stelle("pokal", c, Vector3(2.86, s, 3.67), PI)
	stelle("kristall", c, Vector3(3.14, s, 3.65), PI - 0.15)
	stelle("vase", c, Vector3(3.44, s, 3.67))
	stelle("blechrobo", c, Vector3(3.76, s, 3.64), PI + 0.2)
	stelle("lavalampe", c, Vector3(4.16, s, 3.66), PI)
	_dann(c, func() -> void:
		var u := Spielereien.Uhr.new(c)
		u.position = Vector3(2.95, 2.97, 3.925)
		u.rotation.y = PI
		_raum[c].add_child(u)
		Lager.bild("putzstation", c, _raum[c], Vector3(4.80, 0, 1.05), -PI / 2)
		roboter = Putzroboter.new(c, greifer)
		_raum[c].add_child(roboter)
		roboter.aufstellen(Vector3(4.70, 0, 1.05), -PI / 2)
		roboter.aufraeumen.connect(aufraeumen))
	if _lagen.has("flipper"):
		_dann(c, func() -> void:
			flipper = Flipper.new(c, greifer)
			flipper.transform = _lage("flipper")
			_raum[c].add_child(flipper)
			_kasten(_raum[c], flipper.transform, [[Vector3(0.62, 0.62, 1.28), Vector3(0, 0.68, 0)], [Vector3(0.66, 0.78, 0.15), Vector3(0, 1.40, -0.60)]])
			var b := flipper.transform.basis
			var o := flipper.position
			var ecke := (b * Vector3(0.38, 0, 0.72)).abs()
			Grundriss.hindernisse.append(Rect2(o.x - ecke.x, o.z - ecke.z, ecke.x * 2, ecke.z * 2))
			var p := o + b * Vector3(0, 0, 1.06)
			Grundriss.orte["flipper"] = ["Flipper", Vector3(p.x, 0, p.z), atan2(b.z.x, b.z.z), false]
			if roboter:
				roboter.neu_planen())


## Feste Quader, an denen Dinge abprallen
func _kasten(eltern: Node3D, t: Transform3D, l: Array) -> void:
	var k := StaticBody3D.new()
	k.collision_layer = Kollision.WELT
	k.collision_mask = 0
	k.transform = t
	for e: Array in l:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = e[0]
		c.shape = b
		c.position = e[1]
		k.add_child(c)
	eltern.add_child(k)


func _gym() -> void:
	var c := "gym"
	if _lagen.has("hanteln2"):
		var o := _lage("hanteln2").origin
		var x := 0.0
		for kg: int in [2, 3, 4, 5, 6]:
			for i in 2:
				stelle("hantel_%d" % kg, c, o + Vector3(x, 0.012 + 0.031 + kg * 0.0035 - 0.007, 0), PI / 2, Color.WHITE, "", 0.0, true)
				x += 0.255
	if _lagen.has("hanteln"):
		var o := _lage("hanteln").origin
		var x := 0.0
		for kg: int in [8, 10, 12, 14]:
			for i in 2:
				stelle("hantel_%d" % kg, c, o + Vector3(x, 0.012 + 0.050 + (kg - 8) * 0.0022, 0), PI / 2, Color.WHITE, "", 0.0, true)
				x += 0.32
	if _lagen.has("langhantel"):
		stelle("langhantel", c, _lage("langhantel").origin + Vector3(0, 0.004, 0), 0.0, Color.WHITE, "", 0.0, true)
		stelle("flasche_c", c, _lage("langhantel").origin * Vector3(1, 0, 1) + Vector3(0.78, 0.001, 0.30), 0.0, Color.WHITE, "wasser", 0.8)
	if _lagen.has("kugelhanteln"):
		var o := _lage("kugelhanteln").origin
		for i in 4:
			stelle("kugelhantel_%d" % [8, 12, 16, 20][i], c, o + Vector3(i * 0.36, 0.001, 0))
	if _lagen.has("matte"):
		stelle("medizinball", c, Vector3(11.75, 0.001, 17.55))
		stelle("gymball", c, Vector3(12.75, 0.001, 22.55))
	if _lagen.has("boxsack"):
		_dann(c, func() -> void:
			boxsack = Boxsack.new(c, greifer)
			boxsack.transform = _lage("boxsack")
			_raum[c].add_child(boxsack))


func _kantine() -> void:
	var c := "kantine"
	var bunt := [_lin(0.55, 0.19, 0.055), _lin(0.04, 0.16, 0.18), _lin(0.55, 0.36, 0.10), _lin(0.62, 0.60, 0.56)]
	if _lagen.has("tassen"):
		var o := _lage("tassen").origin
		for i in 7:
			stelle("tasse", c, o + Vector3(i * 0.15, 0.0005, 0), PI + 0.5, bunt[i % 4])
		for i in 3:
			stelle("teller", c, o + Vector3(1.28 + i * 0.26, 0.0005, 0.0), 0.0, bunt[3])
	if _lagen.has("flaschen"):
		var o := _lage("flaschen").origin
		for i in 6:
			stelle(["flasche_b", "flasche_a", "flasche_c"][i % 3], c, o + Vector3(i * 0.14, 0.0005, 0), PI, Color.WHITE, ["kraeuter", "whisky", "wasser"][i % 3], [0.9, 0.6, 1.0, 0.4, 0.8, 0.7][i])
		for i in 4:
			stelle("tumbler", c, o + Vector3(0.95 + i * 0.13, 0.0005, 0))
	if _lagen.has("kaffee"):
		var m := _lage("kaffee")
		var k := _lage("kaffee_knopf").origin if _lagen.has("kaffee_knopf") else m.origin + Vector3(0, 0.26, 0)
		_dann(c, func() -> void:
			kaffee = Kueche.Kaffeemaschine.new(m.affine_inverse() * k)
			kaffee.transform = m
			_raum[c].add_child(kaffee))
		stelle("tasse", c, m * Vector3(0.11, 0.0005, 0), PI + 1.2, bunt[1])
	if _lagen.has("tresen"):
		var o := _lage("tresen").origin
		for i in 3:
			stelle("untersetzer", c, o + Vector3(-1.5 + i * 0.85, 0.0003, -0.2))
			stelle("tumbler", c, o + Vector3(-1.5 + i * 0.85, 0.0065, -0.2), 0.0, Color.WHITE, "limo" if i == 1 else "", 0.6 if i == 1 else 0.0)
		stelle("eiskuebel", c, o + Vector3(0.7, 0.0005, 0.1))
	for i in 4:
		if _lagen.has("tisch%d" % i):
			var o := _lage("tisch%d" % i).origin
			stelle("teller", c, o + Vector3(0.16, 0.0005, 0.12), 0.0, bunt[3])
			stelle("untersetzer", c, o + Vector3(-0.20, 0.0003, -0.10))
			stelle("tumbler" if i % 2 else "tasse", c, o + Vector3(-0.20, 0.0065, -0.10), 0.8, Color.WHITE if i % 2 else bunt[i], "wasser" if i % 2 else "kaffee", 0.6)
			if i % 2 == 0:
				stelle("vase", c, o + Vector3(0.02, 0.0005, -0.22))
	if _lagen.has("snack"):
		_dann(c, func() -> void:
			snack = Kueche.Snackautomat.new()
			snack.transform = _lage("snack")
			_raum[c].add_child(snack))
	if _lagen.has("aquarium"):
		_dann(c, func() -> void:
			aquarium = Spielereien.Aquarium.new(c)
			aquarium.transform = _lage("aquarium")
			_raum[c].add_child(aquarium))
	if _lagen.has("automat_schirm"):
		_dann(c, func() -> void:
			automat = Spielereien.Automat.new(greifer)
			automat.transform = _lage("automat_schirm")
			_raum[c].add_child(automat)
			haupt._schirme_sammeln())


func _wc() -> void:
	var c := "wc"
	for i in 3:
		if _lagen.has("hahn%d" % i):
			_dann(c, func() -> void:
				var h := Wasser.Hahn.new(greifer)
				h.transform = _lage("hahn%d" % i)
				_raum[c].add_child(h))
		if _lagen.has("spuelung%d" % i) and _lagen.has("schuessel%d" % i):
			_dann(c, func() -> void:
				var s := Wasser.Spuelung.new(_lage("schuessel%d" % i).origin)
				s.transform = _lage("spuelung%d" % i)
				_raum[c].add_child(s))
	if _lagen.has("trockner"):
		_dann(c, func() -> void:
			var f := Wasser.Foehn.new(greifer)
			f.transform = _lage("trockner")
			_raum[c].add_child(f))


## Teamräume, Büroleitung, Besprechung: ein paar Sachen je Tisch
func _buero() -> void:
	var bunt := [_lin(0.55, 0.19, 0.055), _lin(0.04, 0.16, 0.18), _lin(0.55, 0.36, 0.10), _lin(0.62, 0.60, 0.56)]
	var was := ["ente", "blechrobo", "stifthalter", "wuerfel"]
	for r: String in ["team_west", "team_ost"]:
		var t := Transform3D() if r == "team_west" else Transform3D(Basis(Vector3.UP, PI), Vector3(14.4, 0, 22))
		for i in 4:
			if _lagen.has("platz%d" % i):
				var z := _lage("platz%d" % i).origin.z
				var dreh := 0.0 if r == "team_west" else PI
				stelle("tasse", r, t * Vector3(-0.78, 0.7525, z + 0.56), dreh - 1.2, bunt[(i + int(r == "team_ost")) % 4], "kaffee", 0.6)
				stelle(was[(i + 2 * int(r == "team_ost")) % 4], r, t * Vector3(-0.98, 0.7525, z - 0.58), dreh + PI / 2 - 0.3)
				stelle("papierball", r, t * Vector3(-0.72, 0.7835, z - 0.72), i)
	if _lagen.has("platz_leiter"):
		stelle("tasse", "leiter", Vector3(0.66, 0.7555, 20.78), 0.6, bunt[1], "kaffee", 0.7)
		stelle("kristall", "leiter", Vector3(0.40, 0.7555, 18.92), PI / 2)
		stelle("buch", "leiter", Vector3(0.52, 0.7555, 21.08), 0.2, bunt[0])
		stelle("vase", "leiter", Vector3(3.55, 0.7405, 21.6), 0.0, _lin(0.5, 0.75, 0.8))
	if _lagen.has("server"):
		_dann("leiter", func() -> void:
			var s := Spielereien.Server.new()
			s.transform = _lage("server")
			_raum["leiter"].add_child(s))
	if _lagen.has("treff_tisch"):
		var o := _lage("treff_tisch").origin
		for i in 4:
			var x := -0.42 if i % 2 else 0.42
			stelle("untersetzer", "treff", o + Vector3(x, 0.0003, -0.9 + i * 0.6))
			stelle("tumbler", "treff", o + Vector3(x, 0.0065, -0.9 + i * 0.6), 0.0, Color.WHITE, "wasser" if i < 2 else "", 0.5)
		stelle("flasche_c", "treff", o + Vector3(0.2, 0.0005, 1.25), 0.0, Color.WHITE, "wasser", 0.95)
