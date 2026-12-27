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
var _farbton := 0.0


func _ready() -> void:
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
	monitor.kamera = func() -> Camera3D: return spieler.kamera
	monitor.rate = os_.bildrate
	Fenster.neues_bild.connect(func() -> void:
		if os_.offen and os_.offen.info.id in ["steamlink", "fenster"]:
			monitor.zeichnen())
	leistung = Leistung.new(welt, spieler.vr)
	add_child(leistung)
	os_.set_meta("leistung", leistung)
	spieler.menue.connect(func() -> void: os_.nach_hause())
	os_.hinsetzen.connect(spieler.zum_schreibtisch)
	os_.beenden.connect(func() -> void: _schluss(0))
	os_.neustart.connect(func() -> void: _schluss(NEUSTART))
	Einst.geaendert.connect(_anwenden)
	for n in ["akzent", "warm_kraft", "monitor_groesse", "helligkeit", "wand_an", "drehschritt", "tempo"]:
		_anwenden(n)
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


func _schluss(code: int) -> void:
	Fenster.trennen("")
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
		"wand_an":
			wand.visible = Einst.hole(n)
		"spiegelung", "leistung", "randschaerfe":
			leistung.neu_einstellen()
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
