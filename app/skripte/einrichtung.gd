class_name Einrichtung
extends Node3D
## Bildschirme in allen Räumen. Sie entstehen erst, wenn man ihren Raum zum ersten Mal sieht,
## und zeichnen nur, wenn sich etwas ändert.

signal schirme_geaendert

const BREIT := Vector2i(1920, 1080)
const STATISTIK := 12               ## Bildschirme im Statistikraum
const KLEIN := Vector2i(1280, 720)

var belegschaft: Belegschaft
var gespraech: Schirm
var vorfuehrung: Vorfuehrung
var _haupt: Node3D
var _welt: Welt
var _gebaut := {}
var _schirme := {}                  ## Raum -> Array[Schirm]
var _knoten := {}
var _gespraech_mit: Mitarbeiter


func _init(haupt: Node3D = null) -> void:
	_haupt = haupt
	_welt = haupt.welt if haupt else null


func _ready() -> void:
	belegschaft = Belegschaft.new(_welt, _haupt.spieler)
	belegschaft.angesprochen.connect(ansprechen)
	belegschaft.ziele_geaendert.connect(schirme_geaendert.emit)
	add_child(belegschaft)
	_welt.sicht_geaendert.connect(func(_s: Dictionary) -> void: _sicht())
	_sicht()


func schirme() -> Array[Schirm]:
	var l: Array[Schirm] = belegschaft.ziele()
	for r: String in _schirme:
		if _knoten[r].visible:
			l.append_array(_schirme[r])
	if is_instance_valid(gespraech):
		l.append(gespraech)
	return l


func _sicht() -> void:
	for r in ["chef", "team_west", "team_ost", "leiter", "gym", "archiv", "treff", "kantine", "wc", "chef2", "statistik", "medi", "kammer", "test", "filmfoyer", "kino", "atelier", "galerie", "wohnen"]:
		var an := _welt.zeigt(r)
		if an and not _gebaut.has(r):
			_gebaut[r] = true
			_knoten[r] = Node3D.new()
			add_child(_knoten[r])
			_schirme[r] = [] as Array[Schirm]
			_bauen(r)
		if _knoten.has(r) and _knoten[r].visible != an:
			_knoten[r].visible = an
	schirme_geaendert.emit()


func _bauen(r: String) -> void:
	match r:
		"team_west", "team_ost":
			for i in 4:
				_setze(r, "team_pc%d" % i, KLEIN, ArbeiterSchirm.new(i + (4 if r == "team_ost" else 0), r))
			_setze(r, "tv_team", BREIT, Dashboard.new(r))
		"leiter":
			for i in 3:
				_setze(r, "leiter_pc%d" % i, KLEIN, LeiterSchirm.new(i))
			_setze(r, "ziel_tafel", BREIT, ZielTafel.new())
			_setze(r, "tv_leiter", BREIT, Dashboard.new(r))
		"archiv":
			vorfuehrung = Vorfuehrung.new()
			_setze(r, "praesentation", BREIT, vorfuehrung)
			var a := ArchivSchirm.new()
			_setze(r, "archiv_pc", KLEIN, a)
			vorfuehrung.redner.connect(belegschaft.redner)
			vorfuehrung.ende.connect(belegschaft.redner.bind(null))
		"chef":
			var w := Schirm.new(BREIT, Vector2(2.9, 1.631))
			w.transform = Transform3D(Basis(Vector3.UP, PI), _welt.ort("wand_schirm") + Vector3(0, 0, -0.004))
			_fuellen(w, Dashboard.new("chef"))
			_knoten[r].add_child(w)
			_schirme[r].append(w)
			w.visible = Einst.hole("wand_inhalt") == "dashboard"
			Einst.geaendert.connect(func(n: String) -> void:
				if n == "wand_inhalt":
					w.visible = Einst.hole(n) == "dashboard")
		"chef2":
			var t := Welt.lage_von("chef2")
			var s := Schirm.new(BREIT, Vector2(1.7, 0.956))
			s.transform = t * Transform3D(Basis(Vector3.UP, PI / 2), _welt.ort("pc_schirm") + Vector3(0.002, 0, 0))
			var o := ChefOS.new()
			o.nebenan = true
			o.kennung = "chef2"
			s.ansicht.add_child(o)
			_knoten[r].add_child(s)
			_haupt.koppeln(s, o)
			_schirme[r].append(s)
			var w := Schirm.new(BREIT, Vector2(2.9, 1.631))
			w.transform = t * Transform3D(Basis(Vector3.UP, PI), _welt.ort("wand_schirm") + Vector3(0, 0, -0.004))
			_fuellen(w, Dashboard.new("chef"))
			_knoten[r].add_child(w)
			_schirme[r].append(w)
		"statistik":
			for i in STATISTIK:
				_chefos(r, "stat%d" % i, "statistik%d" % (i + 1), 1.0 if i < 9 else 1.2)
			var m := StatistikModell.new()
			m.transform = _welt.lage("stat_modell")
			_knoten[r].add_child(m)
		"medi":
			_chefos(r, "tv_medi", "medi", 1.0)
			var me := Meditation.new(_haupt)
			_knoten[r].add_child(me)
			me.traum.connect(_haupt.in_den_wald)
		"kammer":
			_chefos(r, "tv_kammer", "kammer", 0.0)
		"test":
			var s := _chefos(r, "test1", "test1", 1.0)
			_chefos(r, "test2", "test2", 0.0)
			_knoten[r].add_child(Testpult.new(s.ansicht.get_child(0) as ChefOS, _welt))
		"atelier":
			for i in Team.PLAETZE:
				_setze(r, "atelier_pc%d" % i, KLEIN, ArbeiterSchirm.new(i, r))
			_setze(r, "tv_atelier", BREIT, Dashboard.new(r))
			_setze(r, "storyboard", BREIT, Storyboard.new())
			_chefos(r, "schnitt1", "schnitt1", 1.0)
			_knoten[r].add_child(Wundertrommel.new(_welt))
		"filmfoyer":
			for i in 3:
				var b: float = _welt.lagen["filmplakat%d" % i][4]
				var s := Schirm.new(Vector2i(520, 780), Vector2(b, b * 1.5))
				s.nimmt_tasten = false
				s.transform = _welt.lage("filmplakat%d" % i)
				_fuellen(s, Filmplakat.new(i))
				_knoten[r].add_child(s)
				_schirme[r].append(s)
		"galerie":
			_setze(r, "modell_tafel", BREIT, Modelltafel.new())
			var pult := _setze(r, "modell_pult", KLEIN, Modellpult.new())
			pult.transform = pult.transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-52.0)), Vector3.ZERO)      # liegt schräg im Pult
			pult.nimmt_tasten = false
			_knoten[r].add_child(Modellbuehne.new(_haupt))
		"wohnen":
			_chefos(r, "tv_wohnen", "wohnen", 1.0)
			var l: Array = _welt.lagen["pc_wohnen"]                  # der gebogene Monitor am Schreibtisch
			var s := Bogenschirm.new(Vector2i(2552, 1080), Vector2(l[4], l[6]), l[5])
			s.transform = _welt.lage("pc_wohnen")
			_os_drauf(r, s, "atelier07")
			l = _welt.lagen["pc2_wohnen"]                         # daneben der zweite, hochkant
			var z := Schirm.new(Vector2i(900, 1596), Vector2(l[4], l[5]))
			z.transform = _welt.lage("pc2_wohnen")
			z.eigener_faktor = 1.0
			_os_drauf(r, z, "hochkant07")
		"kino":
			var s := _setze(r, "kino1", BREIT, Leinwand.new())
			s.eigener_faktor = 1.0
			s.schaerfen()
			_knoten[r].add_child(Kinosaal.new(_haupt, s))
		_:
			_setze(r, "tv_" + r, BREIT, Dashboard.new(r))


## Ein Bildschirm mit eigenem Chef-OS
func _chefos(r: String, ort: String, kennung: String, schaerfe: float) -> Schirm:
	var b: float = _welt.lagen[ort][4]
	var s := Schirm.new(BREIT, Vector2(b, b * 9.0 / 16.0))
	s.eigener_faktor = schaerfe
	s.transform = _welt.lage(ort)
	return _os_drauf(r, s, kennung)


func _os_drauf(r: String, s: Schirm, kennung: String) -> Schirm:
	var o := ChefOS.new()
	o.nebenan = true
	o.schlicht = r == "statistik"
	o.kennung = kennung
	s.ansicht.add_child(o)
	_knoten[r].add_child(s)
	_haupt.koppeln(s, o)
	_schirme[r].append(s)
	return s


func _setze(r: String, ort: String, pixel: Vector2i, inhalt: Control) -> Schirm:
	var b: float = _welt.lagen[ort][4]
	var s := Schirm.new(pixel, Vector2(b, b * 9.0 / 16.0))
	s.transform = _welt.lage(ort, r if r == "team_ost" else "")
	_fuellen(s, inhalt)
	_knoten[r].add_child(s)
	_schirme[r].append(s)
	return s


func _fuellen(s: Schirm, inhalt: Control) -> void:
	inhalt.theme = UI.thema()
	s.ansicht.add_child(inhalt)
	inhalt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.kamera = func() -> Camera3D: return _haupt.spieler.kamera
	(inhalt as MitTastatur).an_schirm(s)


# ------------------------------------------------------------------ Gespräch neben der Figur
func ansprechen(m: Mitarbeiter, f: Figur) -> void:
	if is_instance_valid(gespraech):
		var gleich := _gespraech_mit == m
		gespraech.queue_free()
		gespraech = null
		if gleich:
			schirme_geaendert.emit()
			return
	_gespraech_mit = m
	gespraech = Schirm.new(Vector2i(900, 700), Vector2(0.72, 0.56))
	var g := GespraechsTafel.new(m)
	_fuellen(gespraech, g)
	g.schliessen.connect(func() -> void:
		if is_instance_valid(gespraech):
			gespraech.queue_free()
			gespraech = null
			schirme_geaendert.emit())
	add_child(gespraech)
	var k: Vector3 = _haupt.spieler.kamera.global_position
	var a := f.global_position + Vector3(0, 1.18 if f.sitzt else 1.42, 0)
	var zu := k - a
	zu.y = 0
	var weit := zu.length()
	zu = zu.normalized() if weit > 0.1 else Vector3.BACK
	var seite := zu.cross(Vector3.UP)
	gespraech.global_position = a + zu * clampf(weit * 0.35, 0.25, 0.9) - seite * 0.58
	var d := gespraech.global_position - k
	gespraech.look_at(gespraech.global_position + d, Vector3.UP)
	schirme_geaendert.emit()
