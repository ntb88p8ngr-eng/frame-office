extends Node3D
## Setzt Büro, Chef-PC und Spieler zusammen.

const NEUSTART := 42

var welt: Welt
var spieler: Spieler
var os_: ChefOS
var monitor: Schirm
var wand: Schirm
var _monitor_ort: Vector3
var leistung: Leistung
var studio: Studio
var schwebende: Array[SchwebeSchirm] = []
var _gehalten := {}
var einrichtung: Einrichtung
var _farbton := 0.0
var lebendig: Lebendig
var scharf: Scharf


func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF     # nur fliegende Dinge werden geglättet
	Schirm.faktor = Einst.hole("schirm_schaerfe")
	welt = Welt.new()
	add_child(welt)
	monitor = Schirm.new(Vector2i(1920, 1080), Vector2(1.7, 0.956))
	_monitor_ort = welt.ort("pc_schirm") + Vector3(0.002, 0, 0)
	monitor.rotation.y = PI / 2
	add_child(monitor)
	os_ = ChefOS.new()
	monitor.ansicht.add_child(os_)
	wand = Schirm.new(Vector2i.ZERO, Vector2(2.9, 1.631), monitor.ansicht)
	wand.position = welt.ort("wand_schirm") + Vector3(0, 0, -0.004)
	wand.rotation.y = PI
	add_child(wand)
	_schild()
	spieler = Spieler.new()
	spieler.schirme = [monitor, wand]
	add_child(spieler)
	spieler.aktiv = monitor
	monitor.geschwister = [wand]
	wand.geschwister = [monitor]
	leistung = Leistung.new(welt, spieler.vr)
	add_child(leistung)
	koppeln(monitor, os_)
	studio = Studio.new()
	studio.ort = welt.ort("studio")
	studio.neuer_monitor.connect(koppeln)
	studio.geaendert.connect(_schirme_sammeln)
	studio.hinsetzen.connect(func() -> void: spieler.setzen("studio"))
	add_child(studio)
	einrichtung = Einrichtung.new(self)
	einrichtung.schirme_geaendert.connect(_schirme_sammeln)
	add_child(einrichtung)
	Programme.schweben_gewuenscht.connect(schweben)
	spieler.greifen.connect(_greifen)
	lebendig = Lebendig.new()
	add_child(lebendig)
	_lebendig()
	scharf = Scharf.new(spieler)
	add_child(scharf)
	_schirme_sammeln()
	spieler.menue.connect(func() -> void: _os_im_blick().nach_hause())
	Einst.geaendert.connect(_anwenden)
	for n in ["akzent", "warm_kraft", "monitor_groesse", "helligkeit", "wand_inhalt", "drehschritt", "tempo"]:
		_anwenden(n)
	get_tree().create_timer(5.0).timeout.connect(_reste_melden)
	if Einst.hole("moonlight_start") and Einst.hole("moonlight_pc"):
		get_tree().create_timer(3.0).timeout.connect(func() -> void: os_.oeffnen("steamlink", "moonlight"))
	# Meldet dem Starter nach ein paar Sekunden, dass diese Version läuft
	get_tree().create_timer(12).timeout.connect(func() -> void:
		var p := OS.get_environment("FRAME_OFFICE_OK")
		if p:
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f:
				f.store_string(Einst.version()))
	if Einst.hole("auto_update") and Aktuell.starter():
		var t := Timer.new()
		t.wait_time = 1800
		t.autostart = true
		t.timeout.connect(Aktuell.pruefen)
		add_child(t)
		Aktuell.status.connect(func(_t: String, bereit: bool) -> void:
			if bereit:
				t.stop()
				os_.hinweis("Update bereit", "Beim nächsten Start läuft die neue Version.", "Neu starten", func() -> void: _schluss(NEUSTART), 12))
	if OS.get_cmdline_user_args().has("--test"):
		add_child(load("res://skripte/pruefung.gd").new())


func _schirme_sammeln() -> void:
	var l: Array[Schirm] = [monitor, wand, spieler.menue_tafel]
	l.append_array(studio.schirme())
	if einrichtung:
		l.append_array(einrichtung.schirme())
	for s in schwebende:
		l.append(s)
		l.append(s.leiste)
	if lebendig:
		l.append_array(lebendig.schirme())
	spieler.schirme = l


## Bewegliche Dinge: rechnen nur in den Räumen, die man gerade sieht
func _lebendig() -> void:
	lebendig.aufbauen(self, welt.alle_lagen())
	lebendig.licht_geschaltet.connect(func(r: String, lampen: float, linien: float) -> void: welt.licht(r, lampen, linien))
	welt.sicht_geaendert.connect(func(_s: Dictionary) -> void: lebendig.sicht())
	welt.licht_geaendert.connect(lebendig.licht_neu)
	lebendig.sicht()


## Zeigt ein Linux-Fenster frei im Raum
func schweben(fenster_: Dictionary, programm: Dictionary) -> void:
	var s := SchwebeSchirm.new(programm, spieler)
	add_child(s)
	s.verbinden(fenster_)
	s.vor_blick()
	s.geschlossen.connect(func(_s: SchwebeSchirm) -> void: _schweben_weg(s))
	s.auf_monitor.connect(func(_s: SchwebeSchirm) -> void:
		_schweben_weg(s)
		_os_im_blick().oeffnen("fenster", fenster_))
	schwebende.append(s)
	_schirme_sammeln()


func _schweben_weg(s: SchwebeSchirm) -> void:
	if s not in schwebende:
		return
	schwebende.erase(s)
	_schirme_sammeln()
	s.quelle.trennen("")
	s.queue_free()


func _greifen(h: Dictionary, an: bool) -> void:
	var nr: int = h.ziel.get_instance_id()
	if not an:
		if is_instance_valid(_gehalten.get(nr)):
			_gehalten[nr].loslassen()
		_gehalten.erase(nr)
		return
	for s in schwebende:
		if h.schirm == s or h.schirm == s.leiste or s.global_position.distance_to(h.ziel.global_position) < 0.25:
			_gehalten[nr] = s
			s.packen(h.ziel)
			return


## Verbindet einen Monitor mit seinem Chef-OS und der übrigen App
func koppeln(s: Schirm, o: ChefOS) -> void:
	s.kamera = func() -> Camera3D: return spieler.kamera
	s.rate = o.bildrate
	o.set_meta("leistung", leistung)
	o.fenster.neues_bild.connect(func() -> void:
		if o.offen and o.offen.info.id in ["steamlink", "fenster"]:
			s.zeichnen())
	o.hinsetzen.connect(func(wo: String) -> void: spieler.setzen(wo))
	o.beenden.connect(func() -> void: _schluss(0))
	o.neustart.connect(func() -> void: _schluss(NEUSTART))


## Sind von früher noch unsichtbare Programme übrig?
func _reste_melden() -> void:
	var n := 0
	for a in await Aufgaben.liste():
		if a.art == "eigen" and not a.fenster:
			n += 1
	if n:
		os_.hinweis("Taskmanager", "Ein Programm läuft noch unsichtbar im Hintergrund." if n == 1 else "%d Programme laufen noch unsichtbar im Hintergrund." % n, "Ansehen", func() -> void: os_.oeffnen("aufgaben"), 14)


func _schluss(code: int) -> void:
	os_.fenster.trennen("")
	studio.schliessen()
	Programme.alle_beenden()
	for s in schwebende:
		s.quelle.trennen("")
	Einst.sichern()
	get_tree().quit(code)


func _schild() -> void:
	var l := Label3D.new()
	l.text = "42"
	l.font = UI.schrift(300)
	l.font_size = 160
	l.pixel_size = 0.0016
	l.modulate = Color(1, 0.86, 0.68)
	l.outline_size = 0
	l.shaded = false
	l.position = welt.ort("etage")
	l.rotation.y = -PI / 2
	add_child(l)


func _anwenden(n: String) -> void:
	match n:
		"akzent", "akzent_kraft", "farbwechsel":
			_akzent(Einst.hole("akzent"))
		"warm_kraft":
			RenderingServer.global_shader_parameter_set("warm_staerke", float(Einst.hole(n)))
		"monitor_groesse", "monitor_abstand":
			var g: float = Einst.hole("monitor_groesse")
			monitor.groesse(g)
			# Unterkante bleibt über dem Tisch
			monitor.position = _monitor_ort + Vector3(float(Einst.hole("monitor_abstand")), 0.478 * (g - 1.0) if g > 1 else 0.0, 0)
		"helligkeit":
			monitor.helligkeit = Einst.hole(n)
			wand.helligkeit = float(Einst.hole(n)) * 0.9
		"wand_inhalt":
			wand.visible = Einst.hole(n) == "pc"
		"boden_spiegel", "leistung", "randschaerfe":
			leistung.neu_einstellen()
		"schirm_schaerfe":
			Schirm.faktor = Einst.hole(n)
			for s: Schirm in find_children("*", "Schirm", true, false):
				s.schaerfen()
		"drehschritt":
			spieler.drehschritt = Einst.hole(n)
		"tempo":
			spieler.tempo = Einst.hole(n)


func _akzent(c: Color) -> void:
	var v := Vector3(c.r, c.g, c.b)
	var hell := v.dot(Vector3(0.35, 0.5, 0.15))
	v *= clampf(0.55 / maxf(hell, 0.08), 0.8, 2.2) * float(Einst.hole("akzent_kraft"))   # Farben ähnlich hell
	RenderingServer.global_shader_parameter_set("akzent_licht", v)


func _process(dt: float) -> void:
	if Einst.hole("farbwechsel"):
		_farbton = fmod(_farbton + dt * 0.04, 1.0)
		_akzent(Color.from_hsv(_farbton, 0.92, 1.0))


## Das Chef-OS, das der Spieler gerade ansieht
func _os_im_blick() -> ChefOS:
	var k := spieler.kamera
	var bestes := os_
	var wert := -2.0
	for p: Array in [[monitor, os_]] + studio.paare():
		var w := (-k.global_basis.z).dot(((p[0] as Schirm).global_position - k.global_position).normalized())
		if w > wert:
			wert = w
			bestes = p[1]
	return bestes
