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
var helfer: Helfer
var poster: PosterWand
var wald: Wald
var durchsicht: Durchsicht
var fahrstuhl: Fahrstuhl
var sitze: Sitze
var lebendig: Lebendig
var scharf: Scharf
var pflanzen: Pflanzen
var steuerung: Steuerung
var tastatur: SchwebeTastatur


func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF     # nur fliegende Dinge werden geglättet
	_spur()
	if Aktuell.starter() and not OS.get_cmdline_user_args().has("--flach"):
		var xr := XRServer.find_interface("OpenXR")
		if not xr or not xr.is_initialized():
			print("Start: OpenXR ist nicht bereit. SteamVR prüfen oder mit --flach starten.")
			set_process(false)
			get_tree().quit(75)
			return
	Schirm.faktor = 1.0 if Waechter.sicher else Einst.hole("schirm_schaerfe")
	Kino.haupt = self
	Galerie.haupt = self
	welt = Welt.new()
	add_child(welt)
	pflanzen = Pflanzen.new()
	add_child(pflanzen)
	pflanzen.aufbauen(welt)
	add_child(Wohnung.new(self))
	monitor = Schirm.new(Vector2i(1920, 1080), Vector2(1.7, 0.956))
	_monitor_ort = welt.ort("pc_schirm") + Vector3(0.002, 0, 0)
	monitor.rotation.y = PI / 2
	add_child(monitor)
	os_ = ChefOS.new()
	os_.kennung = "chef"
	monitor.ansicht.add_child(os_)
	wand = Schirm.new(Vector2i.ZERO, Vector2(2.9, 1.631), monitor.ansicht)
	wand.position = welt.ort("wand_schirm") + Vector3(0, 0, -0.004)
	wand.rotation.y = PI
	add_child(wand)
	_schild()
	spieler = Spieler.new()
	spieler.schirme = [monitor, wand]
	add_child(spieler)
	spieler.menue_tafel.haupt = self
	steuerung = Steuerung.new(spieler)
	add_child(steuerung)
	steuerung.geaendert.connect(_steuerung_sagen)
	Fenster.blick = func(q: Fensterspiegel) -> bool: return not spieler.vr or spieler.schirme.any(func(s: Schirm) -> bool:
		return is_instance_valid(s) and s.is_visible_in_tree() and q.gehoert_zu(s) and s.blickwinkel(spieler.kamera) < 52.0)
	Fenster.winkel = func(q: Fensterspiegel) -> float:
		var w := INF
		for s: Schirm in spieler.schirme:
			if spieler.vr and is_instance_valid(s) and s.is_visible_in_tree() and q.gehoert_zu(s):
				w = minf(w, s.blickwinkel(spieler.kamera))
		return w
	tastatur = SchwebeTastatur.new(spieler)
	tastatur.ziel = func() -> Schirm: return spieler.aktiv if is_instance_valid(spieler.aktiv) and spieler.aktiv.nimmt_tasten else monitor
	add_child(tastatur)
	spieler.aktiv = monitor
	monitor.geschwister = [wand]
	wand.geschwister = [monitor]
	leistung = Leistung.new(welt, spieler.vr)
	add_child(leistung)
	koppeln(monitor, os_)
	print("Start: Raum und Spieler stehen")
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
	fahrstuhl = Fahrstuhl.new(self)
	add_child(fahrstuhl)
	print("Start: Einrichtung steht")
	lebendig = Lebendig.new()
	add_child(lebendig)
	_lebendig()
	sitze = Sitze.new(self)
	add_child(sitze)
	spieler.sitze = sitze
	poster = PosterWand.new(self)
	add_child(poster)
	helfer = Helfer.new(self)
	add_child(helfer)
	print("Start: Etage steht")
	durchsicht = Durchsicht.new(self)
	add_child(durchsicht)
	scharf = Scharf.new(spieler)
	add_child(scharf)
	_schirme_sammeln()
	for b: Dictionary in Einst.hole("bilder"):
		_bild_hin(b)
	spieler.menue.connect(func() -> void: _os_im_blick().nach_hause())
	Einst.geaendert.connect(_anwenden)
	for n in ["akzent", "warm_kraft", "monitor_groesse", "helligkeit", "wand_inhalt", "drehschritt", "tempo"]:
		_anwenden(n)
	get_tree().create_timer(5.0).timeout.connect(_reste_melden)
	if not Waechter.sicher and Einst.hole("moonlight_start") and Einst.hole("moonlight_pc"):
		get_tree().create_timer(3.0).timeout.connect(func() -> void: os_.oeffnen("steamlink", "moonlight"))
	print("Start: Bildschirme eingerichtet")
	_start_pruefen()
	if Einst.hole("auto_update") and Aktuell.starter():           # beim Start sucht schon der Starter
		var t := Timer.new()
		t.wait_time = 1800
		t.autostart = true
		t.timeout.connect(func() -> void: Aktuell.pruefen())
		add_child(t)
		Aktuell.status.connect(func(_t: String, bereit: bool) -> void:
			if bereit:
				t.stop()
				os_.hinweis("Update bereit", "Version %s ist geladen und läuft ab dem nächsten Start." % Aktuell.version, "Neu starten", func() -> void: _schluss(NEUSTART), 12))
	if OS.get_cmdline_user_args().has("--test"):
		add_child(load("res://skripte/pruefung.gd").new())


## Erst sichtbare, gezeichnete Bilder zählen. Ein Fenster bestätigt kein VR-Update.
func _start_pruefen() -> void:
	await RenderingServer.frame_post_draw
	print("Start: erstes Bild gezeichnet")
	if spieler.vr:
		var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
		if not xr:
			return
		var sichtbar := 0.0
		var angepasst := false
		while sichtbar < 13.0:
			await RenderingServer.frame_post_draw
			if xr.get_session_state() not in [OpenXRInterface.SESSION_STATE_VISIBLE, OpenXRInterface.SESSION_STATE_FOCUSED]:
				continue
			if sichtbar == 0.0:
				print("Start: OpenXR-Sitzung sichtbar")
			sichtbar += minf(get_process_delta_time(), 0.1)
			if not angepasst and sichtbar >= 1.0:
				angepasst = true
				await get_tree().process_frame
				leistung.xr_bereit()
				print("Start: VR-Grafik eingerichtet")
		var p := OS.get_environment("FRAME_OFFICE_OK")
		if p:
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f:
				f.store_string(Einst.version())
				f.close()
	else:
		await get_tree().create_timer(12.0).timeout
	print("Start: läuft stabil")
	Waechter.stabil()
	if Waechter.meldung:
		os_.hinweis("Sicherer Start" if Waechter.sicher else "Etwas ausgeschaltet", Waechter.meldung, "Ansehen", func() -> void: os_.oeffnen("einstellungen", "allgemein"), 20)


## Schreibt ins Protokoll, worauf Frame Office läuft. Hilft, wenn eine Brille beim Start abstürzt.
func _spur() -> void:
	print("Frame Office ", Einst.version(), ", sicherer Modus" if Waechter.sicher else "")
	print("Grafik: ", RenderingServer.get_video_adapter_name(), ", ", RenderingServer.get_video_adapter_api_version(), ", ", OS.get_video_adapter_driver_info())
	var x := XRServer.find_interface("OpenXR")
	print("Brille: ", x.get_system_info() if x and x.is_initialized() else "keine")
	RenderingServer.frame_pre_draw.connect(func() -> void: print("Start: erstes Bild begonnen"), CONNECT_ONE_SHOT)


func _schirme_sammeln() -> void:
	var l: Array[Schirm] = [monitor, wand, spieler.menue_tafel, tastatur]
	l.append_array(studio.schirme())
	if einrichtung:
		l.append_array(einrichtung.schirme())
	for s in schwebende:
		l.append(s)
		l.append(s.leiste)
		l.append(s.ecke)
	if fahrstuhl:
		l.append_array(fahrstuhl.schirme)
	if poster and poster.tafel.visible:
		l.append(poster.tafel)
	if helfer:
		l.append_array(helfer.schirme())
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


## Schwebende Fenster haben keine Mitteilungen: Was die Controller jetzt tun, steht kurz davor in der Luft
func _steuerung_sagen() -> void:
	var s := steuerung.quelle.get_parent() as SchwebeSchirm if is_instance_valid(steuerung.quelle) else null
	if s and steuerung.meldung and s.is_inside_tree():
		Hinweis.zeigen(steuerung.meldung.replace(". ", ".\n"), s.global_position + s.global_basis.z * 0.12, 0.00075 * clampf(s.breite, 0.6, 3.0), 5.0)


## Zeigt ein Linux-Fenster frei im Raum
func schweben(fenster_: Dictionary, programm: Dictionary) -> void:
	var s := SchwebeSchirm.new(programm, spieler)
	add_child(s)
	s.verbinden(fenster_)
	_mass_geben(s)
	steuerung.wie_immer(s.quelle, programm)
	s.geschlossen.connect(func(_s: SchwebeSchirm) -> void: _schweben_weg(s))
	s.auf_monitor.connect(func(_s: SchwebeSchirm) -> void:
		_schweben_weg(s)
		_os_im_blick().anzeigen(fenster_))
	schwebende.append(s)
	_schirme_sammeln()


func _dazu(s: SchwebeSchirm) -> void:
	s.geschlossen.connect(func(_s: SchwebeSchirm) -> void: _schweben_weg(s))
	schwebende.append(s)
	_schirme_sammeln()


## Ein weiteres Chef-OS, das frei im Raum schwebt
func os_fenster(app := "", kennung := "schwebend") -> SchwebeSchirm:
	var o := ChefOS.new()
	o.nebenan = true
	o.kennung = kennung
	var s := SchwebeSchirm.new({}, spieler, o)
	s.set_meta("titel", "Chef-OS")
	add_child(s)
	koppeln(s, o)
	s.vor_blick()
	_dazu(s)
	if app:
		o.oeffnen.call_deferred(app)
	return s


## Poster-App in einem schwebenden Fenster; nr: das hängende Poster, das geändert wird
func poster_app(nr := -1) -> void:
	var s: SchwebeSchirm
	for x in schwebende:
		if x.inhalt is ChefOS and x.get_meta("poster", false):
			s = x
	if s == null:
		s = os_fenster()
		s.set_meta("poster", true)
		s.set_meta("titel", "Poster")
	s.setze(1.2, 0.0, 1.3)
	(s.inhalt as ChefOS).oeffnen.call_deferred("poster", nr if nr >= 0 else null)


## Neues Fenster aus dem Handmenü, mit den dort gewählten Maßen
func fenster_neu(app := "") -> void:
	_mass_geben(os_fenster(app))


func _mass_geben(s: SchwebeSchirm) -> void:
	var m: Array = Einst.hole("fenster_neu")
	var frei := schwebende.filter(func(x: SchwebeSchirm) -> bool: return x != s and x.global_position.distance_to(spieler.kamera.global_position) < 3.5).size()
	s.setze(m[0], m[1], m[2])
	if frei:                                     # nicht genau auf ein anderes legen
		s.global_position += spieler.kamera.global_basis.x * 0.35 * ceilf(frei / 2.0) * (1 if frei % 2 else -1)


## Der Linux-Desktop als schwebendes Fenster; läuft er schon, kommt er zu dir
func desktop() -> void:
	for s in schwebende:
		if s.programm.get("id", "") == "desktop":
			s.vor_blick()
			return
	os_.programm(Programme.desktop(), true)


## Anmeldung mit einem eigenen Browserfenster auf dem gerade benutzten Bildschirm.
func web_fenster(adresse: String) -> void:
	_os_im_blick().webapp({"id": "web:claude-konto", "name": "Claude-Anmeldung", "anmeldung": true,
		"web": adresse, "symbol": "kachel:chat:c25a34"})


func bild_aufhaengen(pfad: String) -> void:
	_bild_hin({"pfad": pfad})
	_bilder_merken()


func _bild_hin(b: Dictionary) -> void:
	var i := Image.load_from_file(b.pfad) if FileAccess.file_exists(b.pfad) else null
	if i == null or i.is_empty():
		return
	var f := 1920.0 / maxi(i.get_width(), i.get_height())
	if f < 1.0:
		i.resize(maxi(int(i.get_width() * f), 1), maxi(int(i.get_height() * f), 1), Image.INTERPOLATE_LANCZOS)
	var t := UI.bildflaeche(ImageTexture.create_from_image(i))
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	var s := SchwebeSchirm.new({}, spieler, t, i.get_size())
	s.set_meta("titel", String(b.pfad).get_file())
	s.set_meta("pfad", b.pfad)
	s.woelbung = 0.0
	s.breite = b.get("breite", 0.9)
	s.rate = func() -> float: return 0.2
	add_child(s)
	if b.has("lage"):
		s.global_transform = b.lage
	else:
		s.vor_blick()
	_dazu(s)


func _bilder_merken() -> void:
	var l := []
	for s in schwebende:
		if s.has_meta("pfad"):
			l.append({"pfad": s.get_meta("pfad"), "lage": s.global_transform, "breite": s.breite})
	Einst.setze("bilder", l)


## Foto aus Sicht des Spielers, landet bei den Bildern
func foto() -> void:
	await get_tree().create_timer(0.35).timeout
	var v := SubViewport.new()
	v.size = Vector2i(1920, 1080)
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	v.world_3d = get_world_3d()
	var k := Camera3D.new()
	k.fov = 62
	k.near = 0.05
	k.far = 200
	v.add_child(k)
	add_child(v)
	k.global_transform = spieler.kamera.global_transform
	k.make_current()
	Klang.spiele("schalter_an", k.global_position, 0.6, 1.5)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var b := v.get_texture().get_image()
	v.queue_free()
	var o := OS.get_environment("HOME").path_join("FrameOffice/Fotos")
	DirAccess.make_dir_recursive_absolute(o)
	var p := o.path_join("Büro %s.jpg" % Time.get_datetime_string_from_system(false, true).replace(":", "-"))
	if b and b.save_jpg(p, 0.92) == OK:
		_os_im_blick().hinweis("Foto gespeichert", p.get_file(), "Aufhängen", func() -> void: bild_aufhaengen(p))


## Der Traumfänger führt an einen geheimen Ort
func in_den_wald() -> void:
	while wald == null and not Wald.geladen():
		await get_tree().process_frame
	if wald == null:
		wald = Wald.new(self)
		add_child(wald)
		wald.zurueck.connect(aus_dem_wald)
	spieler.mit_blende(wald.betreten)


func aus_dem_wald() -> void:
	spieler.mit_blende(func() -> void:
		wald.verlassen()
		spieler.setzen("medi"))


## Licht in dem Zimmer, in dem man steht
func licht_umschalten() -> void:
	var z := Grundriss.zimmer(Vector2(spieler.kamera.global_position.x, spieler.kamera.global_position.z))
	var r: String = Welt.RAUM_VON.get(z, z)
	var an := welt.schalter(r).length() > 0.3
	welt.licht(r, 0.0 if an else 1.0, 0.0 if an else 1.0)


func _schweben_weg(s: SchwebeSchirm) -> void:
	if s not in schwebende:
		return
	schwebende.erase(s)
	_schirme_sammeln()
	s.quelle.trennen("")
	if s.has_meta("pfad"):
		_bilder_merken()
	s.queue_free()


func _greifen(h: Dictionary, an: bool) -> void:
	var nr: int = h.ziel.get_instance_id()
	if not an:
		if is_instance_valid(_gehalten.get(nr)):
			_gehalten[nr].loslassen()
			if _gehalten[nr].has_meta("pfad"):
				_bilder_merken()
		_gehalten.erase(nr)
		return
	# Wie die Fenster über _gehalten reservieren, damit die Hand nichts dahinter greift.
	if helfer and not h.get("voll", false) and not h.has("ruht"):
		var nah: bool = h.schirm == null and helfer.global_position.distance_to(h.ziel.global_position) < 0.17
		if (h.schirm == helfer.ziel or nah) and helfer.packen(h.ziel):
			_gehalten[nr] = helfer
			return
	for t: Schirm in [spieler.menue_tafel, tastatur]:
		if t.visible and (h.schirm == t or t.global_position.distance_to(h.ziel.global_position) < 0.22):
			_gehalten[nr] = t
			t.call("packen", h.ziel)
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
	s.direkt = o.direkt
	o.set_meta("leistung", leistung)
	o.fenster.neues_bild.connect(func() -> void:
		if o.fenster.zu_sehen():
			s.zeichnen())
	o.hinsetzen.connect(func(wo: String) -> void: spieler.setzen(wo))
	o.tastatur_gewuenscht.connect(func(an: bool) -> void:
		if an:
			spieler.aktiv = s
			tastatur.auf(true)
		elif tastatur.von_selbst:
			tastatur.zu())
	o.beenden.connect(func() -> void: _schluss(0))
	o.neustart.connect(func() -> void: _schluss(NEUSTART))


## Sind von früher noch unsichtbare Programme übrig?
func _reste_melden() -> void:
	var n := 0
	for a in await Aufgaben.liste():
		if a.art == "eigen" and Aufgaben.aufraeumbar(a):
			n += 1
	if n:
		os_.hinweis("Taskmanager", "Ein Programm läuft noch unsichtbar im Hintergrund." if n == 1 else "%d Programme laufen noch unsichtbar im Hintergrund." % n, "Ansehen", func() -> void: os_.oeffnen("aufgaben"), 14)


func _schluss(code: int) -> void:
	os_.fenster.trennen("")
	studio.schliessen()
	_bilder_merken()
	spieler.ort_merken()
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
			Schirm.faktor = 1.0 if Waechter.sicher else Einst.hole(n)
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
func os_im_blick() -> ChefOS:
	return _os_im_blick()


func _os_im_blick() -> ChefOS:
	var k := spieler.kamera
	var bestes := os_
	var wert := -2.0
	var alle: Array = [[monitor, os_]] + studio.paare()
	if durchsicht and durchsicht.an:
		alle = schwebende.filter(func(s: SchwebeSchirm) -> bool: return s.inhalt is ChefOS).map(func(s: SchwebeSchirm) -> Array: return [s, s.inhalt])
	for p: Array in alle:
		var w := (-k.global_basis.z).dot(((p[0] as Schirm).global_position - k.global_position).normalized())
		if w > wert:
			wert = w
			bestes = p[1]
	return bestes
