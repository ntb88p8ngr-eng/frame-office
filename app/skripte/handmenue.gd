class_name HandMenue
extends Schirm
## Handmenü wie im SteamVR Home: Schnellzugriffe, Orte zum Hinspringen, schwebende Fenster, Raum und Körperhöhe.
## Öffnet sich mit A oder X vor der Hand, lässt sich greifen und verschieben. Es wird nie als scharfe Ebene gezeigt,
## damit es auch dann sichtbar bleibt, wenn SteamVR die Ebenen anders behandelt als erwartet.

signal reisen(ort: String)

const FLAECHE := Vector2i(1240, 900)

var haupt: Node3D
var _spieler: Spieler
var _reiter := "schnell"
var _koepfe: VBoxContainer
var _inhalt: VBoxContainer
var _titel: Label
var _strom := []                   ## so zeigt der Schnellzugriff gerade Stromsparen und Flugmodus
var _status: Label
var _hoehe: Label
var _gepackt: Node3D
var _griff: Transform3D
var _galerie: Array[Dictionary] = []     ## Modelle für den Baukasten, beim Öffnen des Reiters gelesen
var _kacheln_bild := {}                  ## Pfad -> Knopf, der auf sein Vorschaubild wartet


func _init(s: Spieler = null) -> void:
	super(FLAECHE, Vector2(0.496, 0.36))
	_spieler = s
	nimmt_tasten = false


func _ready() -> void:
	super()
	rate = func() -> float: return 2.0
	var p := PanelContainer.new()
	p.theme = UI.thema()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", UI.box(Color(0.045, 0.05, 0.068), 0, 26))
	ansicht.add_child(p)
	var z := UI.zeile(24)
	p.add_child(z)
	_koepfe = UI.spalte(12)
	_koepfe.custom_minimum_size.x = 236
	z.add_child(_koepfe)
	var v := UI.spalte(18)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z.add_child(v)
	var k := UI.zeile(14)
	_titel = UI.text("", 40, 700)
	_titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_child(_titel)
	_status = UI.text("", 26, 500, UI.LEISE)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	k.add_child(_status)
	k.add_child(AkkuSymbol.new(36.0))
	Strom.geaendert.connect(func() -> void:
		wecken()
		if visible and _reiter == "schnell" and _strom != [Strom.sparen(), Strom.flug]:
			_zeigen("schnell"))
	k.add_child(UI.symbol("zu", func() -> void: visible = false, 68))
	v.add_child(k)
	_inhalt = UI.spalte(16)
	_inhalt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.rolle(_inhalt))
	visible = false
	_baukasten_verbinden.call_deferred()


func _baukasten_verbinden() -> void:
	Galerie.bild_da.connect(func(pfad: String) -> void:
		var b: Variant = _kacheln_bild.get(pfad)
		if is_instance_valid(b) and visible:
			for e in _galerie:
				if e.pfad == pfad:
					(b as Button).icon = Galerie.bild(e)
			wecken())
	if Baukasten.jetzt:
		Baukasten.jetzt.geaendert.connect(func() -> void:
			if visible and _reiter == "baukasten":
				_zeigen("baukasten"))


func ebenenmass() -> Dictionary:
	return {}


func umschalten(hand: Node3D) -> void:
	if visible:
		visible = false
		return
	visible = true
	_zeigen(_reiter)
	var k := _spieler.kamera
	var vor := -k.global_basis.z
	vor.y = 0
	vor = vor.normalized() if vor.length() > 0.1 else Vector3.FORWARD
	global_position = hand.global_position + Vector3(0, 0.20, 0) + vor * 0.16 if hand else k.global_position + vor * 0.55 + Vector3(0, -0.02, 0)
	var d := global_position - k.global_position
	if d.length() > 0.05:
		look_at(global_position + d, Vector3.UP)
	wecken()


func packen(hand_: Node3D) -> void:
	_gepackt = hand_
	_griff = hand_.global_transform.affine_inverse() * global_transform


func loslassen() -> void:
	_gepackt = null


func _process(dt: float) -> void:
	super(dt)
	if is_instance_valid(_gepackt):
		global_transform = (_gepackt.global_transform * _griff).orthonormalized()


# ------------------------------------------------------------------ Aufbau
func _zeigen(r: String) -> void:
	_reiter = r
	UI.leeren(_koepfe)
	for a: Array in [["schnell", "Schnellzugriff"], ["orte", "Orte"], ["fenster", "Fenster"], ["bilder", "Bilder"], ["baukasten", "Baukasten"], ["raum", "Raum"]]:
		var b := UI.knopf(a[1], func() -> void:
			if a[0] == "baukasten":
				_galerie = Galerie.modelle()
			_zeigen(a[0]), a[0] == r, 28)
		b.custom_minimum_size = Vector2(236, 84)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_koepfe.add_child(b)
		if a[0] == r:
			_titel.text = a[1]
	var platz := Control.new()
	platz.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_koepfe.add_child(platz)
	var t := Time.get_time_dict_from_system()
	_status.text = "%02d:%02d" % [t.hour, t.minute]
	UI.leeren(_inhalt)
	call("_" + r)
	wecken()


func _kacheln(l: Array, spalten := 3) -> GridContainer:
	var g := GridContainer.new()
	g.columns = spalten
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	for a: Array in l:
		var b := UI.knopf(a[0], func() -> void:
			(a[1] as Callable).call()
			wecken(), a.size() > 2 and a[2], 28)
		b.custom_minimum_size = Vector2((920 - 14 * (spalten - 1)) / float(spalten), 106)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.add_child(b)
	_inhalt.add_child(g)
	return g


func _dann(tun: Callable) -> Callable:
	return func() -> void:
		visible = false
		tun.call()


## Alle Schnellzugriffe. Welche erscheinen und in welcher Reihenfolge, steht in den Einstellungen; Apps sind auch möglich.
const SCHNELL := {"os": "Chef-OS schwebend", "durchsicht": "Durchsicht", "tastatur": "Tastatur", "desktop": "Linux-Desktop", "platz": "Zurück an den Platz", "licht": "Licht an / aus", "foto": "Foto machen", "sparen": "Stromsparen", "flug": "Flugmodus", "bild": "Bild schwebend", "poster": "Poster aufhängen", "handy": "Vom Handy holen", "helfer": "ChefAI rufen", "fern": "Fernbedienung", "app:aufgaben": "Taskmanager",
	"app:claude": "Claude", "app:chatgpt": "ChatGPT", "app:spotify": "Spotify", "app:ueberwachung": "Überwachung", "app:insight": "Insight", "app:fenster": "Fenster", "app:einstellungen": "Einstellungen", "ort:statistik": "Zum Statistikraum", "ort:medi": "Zum Meditationsraum", "ort:kammer": "Zur Gaming-Kammer", "ort:test": "Zum Testraum", "app:testraum": "Spiele testen", "ort:atelier": "Ins Animationsstudio", "ort:kino": "Ins Kino", "app:kino": "Kino-App", "ort:galerie": "In die Modellgalerie", "ort:garage": "In die Tiefgarage", "app:modelle": "3D-Modelle"}


static func name_von(id: String) -> String:
	return SCHNELL.get(id, id)


static func reihe() -> Array:
	var l := (Einst.hole("handmenue_reihe") as Array).filter(func(x: Variant) -> bool: return x is String and x in SCHNELL)
	for id: String in SCHNELL:
		if id not in l:
			l.append(id)
	return l


func _schnelltaste(id: String) -> Callable:
	if id.begins_with("app:"):
		return _dann(func() -> void: haupt.os_fenster(id.trim_prefix("app:")))
	if id.begins_with("ort:"):
		return _dann(func() -> void: reisen.emit(id.trim_prefix("ort:")))
	return {"os": _dann(func() -> void: haupt.os_fenster()), "tastatur": func() -> void: SchwebeTastatur.jetzt.umschalten(), "desktop": _dann(func() -> void: haupt.desktop()),
		"platz": _dann(func() -> void: _spieler.setzen("chef")), "licht": func() -> void: haupt.licht_umschalten(), "foto": _dann(func() -> void: haupt.foto()), "sparen": func() -> void: Strom.sparen_umschalten(), "flug": func() -> void: Strom.flug_setzen(not Strom.flug),
		"durchsicht": _dann(func() -> void: haupt.durchsicht.umschalten()), "bild": func() -> void: _zeigen("bilder"), "poster": _dann(func() -> void: haupt.poster_app()), "handy": _dann(func() -> void: SchwebeTastatur.jetzt.empfangen()), "helfer": _dann(func() -> void: haupt.helfer.rufen()), "fern": func() -> void: SchwebeTastatur.jetzt.fern()}[id]


func _schnell() -> void:
	_strom = [Strom.sparen(), Strom.flug]
	var aus: Array = Einst.hole("handmenue_aus")
	_kacheln(reihe().filter(func(id: String) -> bool: return id not in aus).map(func(id: String) -> Array: return ["Zurück ins Büro" if id == "durchsicht" and haupt.durchsicht.an else name_von(id), _schnelltaste(id), id == "os" or id == "durchsicht" and haupt.durchsicht.an or id == "sparen" and Strom.sparen() or id == "flug" and Strom.flug]))
	_inhalt.add_child(UI.trenner())
	var z := UI.zeile(16)
	var l := UI.text("Lautstärke", 28, 500)
	l.custom_minimum_size.x = 250
	z.add_child(l)
	var r := UI.regler(0, 1, 0.5, func(w: float) -> void: OS.create_process("wpctl", ["set-volume", "@DEFAULT_AUDIO_SINK@", "%.2f" % w]))
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z.add_child(r)
	_inhalt.add_child(z)
	_lautstaerke(r)
	_regler("Lampen", 0, 1.6, "warm_kraft")
	_regler("Lichtlinien", 0, 2, "akzent_kraft")


func _lautstaerke(r: HSlider) -> void:
	var e := await Shell.warte(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
	if is_instance_valid(r) and String(e.text).begins_with("Volume:"):
		r.set_value_no_signal(float(String(e.text).get_slice(" ", 1)))


func _regler(name_: String, von: float, bis: float, schluessel: String) -> void:
	var z := UI.zeile(16)
	var l := UI.text(name_, 28, 500)
	l.custom_minimum_size.x = 250
	z.add_child(l)
	var r := UI.regler(von, bis, Einst.hole(schluessel), func(w: float) -> void: Einst.setze(schluessel, w))
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z.add_child(r)
	_inhalt.add_child(z)


func _orte() -> void:
	var l := []
	for o: String in Grundriss.orte:
		l.append([Grundriss.orte[o][0], _dann(func() -> void: reisen.emit(o))])
	if Einst.hole("wald_gefunden"):
		l.append(["Geheimer Wald", _dann(func() -> void: haupt.in_den_wald())])
	_kacheln(l)
	_inhalt.add_child(UI.trenner())
	var z := UI.zeile(14)
	z.add_child(UI.dehnen(UI.text("Eigene Punkte", 32, 650)))
	z.add_child(UI.knopf("Diesen Ort merken", func() -> void:
		var liste: Array = (Einst.hole("eigene_orte") as Array).duplicate(true)
		var k := _spieler.kamera
		liste.append({"name": "%s %d" % [Grundriss.NAMEN.get(Grundriss.zimmer(Vector2(k.global_position.x, k.global_position.z)), "Punkt"), liste.size() + 1], "x": k.global_position.x, "z": k.global_position.z, "gier": k.global_rotation.y})
		Einst.setze("eigene_orte", liste)
		_zeigen("orte"), true, 27))
	_inhalt.add_child(z)
	var eigene: Array = Einst.hole("eigene_orte")
	if eigene.is_empty():
		_inhalt.add_child(UI.text("Stell dich an eine Stelle und merke sie dir. Sie erscheint dann hier.", 25, 430, UI.LEISE))
	for i in eigene.size():
		var e: Dictionary = eigene[i]
		var y := UI.zeile(12)
		var b := UI.knopf(e.name, _dann(func() -> void: _spieler.springen(Vector3(e.x, 0, e.z), e.gier)), false, 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 84
		y.add_child(b)
		y.add_child(UI.symbol("loeschen", func() -> void:
			var liste: Array = (Einst.hole("eigene_orte") as Array).duplicate(true)
			liste.remove_at(i)
			Einst.setze("eigene_orte", liste)
			_zeigen("orte"), 84))
		_inhalt.add_child(y)


## Neue Fenster mit gewählter Größe, darunter die offenen zum Holen, Ändern und Schließen
func _fenster() -> void:
	var offen: Array[SchwebeSchirm] = haupt.schwebende
	var m: Array = (Einst.hole("fenster_neu") as Array).duplicate()
	var neu := func(i: int, w: float) -> void:
		m[i] = w
		Einst.setze("fenster_neu", m.duplicate())
	for s: SchwebeSchirm in offen.duplicate():
		if s.has_meta("pfad"):
			continue
		var k := UI.karte(18, UI.KARTE, 24)
		_inhalt.add_child(k)
		var v := UI.spalte(10)
		k.add_child(v)
		var y := UI.zeile(12)
		v.add_child(y)
		var t := UI.text(s.titel(), 28, 620)
		t.clip_text = true
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		y.add_child(t)
		y.add_child(UI.knopf("Holen", _dann(func() -> void: s.vor_blick()), false, 25))
		y.add_child(UI.knopf("Schließen", func() -> void:
			s.beenden()
			_zeigen("fenster"), false, 25))
		var z := UI.zeile(14)
		v.add_child(z)
		var g := UI.text("%.1f m" % s.breite, 26, 560, UI.LEISE)
		g.custom_minimum_size.x = 90
		z.add_child(g)
		var r := UI.regler(0.35, 4.0, s.breite, func(w: float) -> void:
			if is_instance_valid(s):
				s.setze(w)
				g.text = "%.1f m" % w)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z.add_child(r)
		z.add_child(UI.knopf("Wölben", func() -> void: s._woelben(), false, 25))
	if offen.any(func(s: SchwebeSchirm) -> bool: return not s.has_meta("pfad")):
		_kacheln([["Alle zu mir holen", func() -> void:
			for i in offen.size():
				offen[i].vor_blick()
				offen[i].global_position += _spieler.kamera.global_basis.x * (i - (offen.size() - 1) / 2.0) * 0.5
			visible = false], ["Alle schließen", func() -> void:
			for s: SchwebeSchirm in offen.duplicate():
				if not s.has_meta("pfad"):
					s.beenden()
			_zeigen("fenster")]])
		_inhalt.add_child(UI.trenner())
	_inhalt.add_child(UI.text("Neues Fenster", 32, 650))
	var g2 := UI.zeile(10)
	_inhalt.add_child(g2)
	for a: Array in [["Klein", 0.7, 0.9], ["Mittel", 1.4, 1.5], ["Groß", 2.2, 2.2], ["Kino", 3.8, 3.4]]:
		var b := UI.knopf(a[0], func() -> void:
			neu.call(0, a[1])
			neu.call(2, a[2])
			_zeigen("fenster"), is_equal_approx(m[0], a[1]), 27)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g2.add_child(b)
	for a: Array in [["Breite", 0.4, 4.0, 0, "%.1f m"], ["Abstand", 0.5, 5.0, 2, "%.1f m"], ["Wölbung", 0.0, 0.9, 1, "%.2f"]]:
		var z := UI.zeile(14)
		var l := UI.text(a[0], 27, 500)
		l.custom_minimum_size.x = 150
		z.add_child(l)
		var w_ := UI.text(a[4] % m[a[3]], 26, 520, UI.LEISE)
		w_.custom_minimum_size.x = 100
		var r := UI.regler(a[1], a[2], m[a[3]], func(w: float) -> void:
			neu.call(a[3], w)
			w_.text = a[4] % w)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z.add_child(r)
		z.add_child(w_)
		_inhalt.add_child(z)
	var l := [["Leeres Chef-OS", _dann(func() -> void: haupt.fenster_neu()), true], ["Linux-Desktop", _dann(func() -> void: haupt.desktop())]]
	for a: Dictionary in ChefOS.APPS:
		if a.id != "desktop":
			l.append([a.name, _dann(func() -> void: haupt.fenster_neu(a.id))])
	_kacheln(l, 4)
	var pr: Array = Programme.auf_startseite()
	if pr:
		_inhalt.add_child(UI.text("Linux-Programme", 32, 650))
		_kacheln(pr.map(func(p: Dictionary) -> Array: return [p.name, _dann(func() -> void: haupt.os_.programm(p, true))]), 4)


func _bilder() -> void:
	var heim := OS.get_environment("HOME")
	var l := AppBasis.dateien([OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), heim.path_join("Pictures"), heim.path_join("Bilder"), heim.path_join("FrameOffice"), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)], ["png", "jpg", "jpeg", "webp"], 4, 60)
	if l.is_empty():
		_inhalt.add_child(UI.text("Keine Bilder gefunden. Leg welche in den Ordner Bilder oder mach ein Foto.", 27, 430, UI.LEISE))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	_inhalt.add_child(g)
	for p in l:
		if _reiter != "bilder" or not is_instance_valid(g):
			return
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(218, 150)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, UI.box(Color(1, 1, 1, {"normal": 0.06, "hover": 0.2, "pressed": 0.3}[s]), 14, 6))
		b.pressed.connect(_dann(func() -> void: haupt.bild_aufhaengen(p)))
		g.add_child(b)
		var bild: Array = [null]
		var id := WorkerThreadPool.add_task(func() -> void:
			var i := Image.load_from_file(p)
			if i and not i.is_empty():
				var f := 300.0 / maxi(i.get_width(), i.get_height())
				i.resize(maxi(int(i.get_width() * f), 1), maxi(int(i.get_height() * f), 1), Image.INTERPOLATE_BILINEAR)
				bild[0] = i)
		while not WorkerThreadPool.is_task_completed(id):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(id)
		if is_instance_valid(b) and bild[0]:
			b.icon = ImageTexture.create_from_image(bild[0])
			zeichnen()


## Eigene Props: Bausteine, Farben, Werkzeuge fürs gewählte Teil, Vorlagen und die Modelle der Galerie
func _baukasten() -> void:
	var k := Baukasten.jetzt
	if k == null:
		return
	if _galerie.is_empty():
		_galerie = Galerie.modelle()
	if k.meldung:
		_inhalt.add_child(UI.text(k.meldung, 26, 560, UI.AKZENT))
	_kacheln(Bauteil.FORMEN.keys().map(func(f: String) -> Array: return [Bauteil.FORMEN[f], func() -> void: k.baustein(f)]), 6)
	var farben := UI.zeile(10)
	for f: String in Baukasten.FARBEN:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(66, 66)
		for s in ["normal", "hover", "pressed"]:
			var kasten := UI.box(Color(f), 33, 0, Color.WHITE if f == k.farbe or s != "normal" else Color(1, 1, 1, 0.12))
			b.add_theme_stylebox_override(s, kasten)
		b.pressed.connect(func() -> void: k.anmalen(f, k.stoff))
		farben.add_child(b)
	_inhalt.add_child(farben)
	var stoffe := UI.zeile(10)
	for s: String in Bauteil.STOFFE:
		var b := UI.knopf(Bauteil.STOFFE[s][0], func() -> void: k.anmalen(k.farbe, s), s == k.stoff, 25)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stoffe.add_child(b)
	_inhalt.add_child(stoffe)
	_inhalt.add_child(UI.trenner())
	if k.hat_wahl():
		_baukasten_wahl(k)
	else:
		_inhalt.add_child(UI.text("Greif ein Teil, um es zu bewegen. Mit zwei Händen änderst du die Größe. Abzug beim Halten stempelt eine Kopie.", 25, 450, UI.LEISE))
		(_inhalt.get_child(-1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var z := UI.zeile(16)
	z.add_child(UI.dehnen(UI.text("Einrasten (5 cm, 15°)", 28, 480)))
	z.add_child(UI.schalter(k.raster, func(w: bool) -> void: k.raster = w))
	_inhalt.add_child(z)
	_kacheln([["Rückgängig", func() -> void: k.rueckgaengig()], ["Alles wegräumen", func() -> void: k.alles_weg()]], 2)
	if k.vorlagen:
		_inhalt.add_child(UI.text("Meine Props", 32, 650))
		for i in k.vorlagen.size():
			var y := UI.zeile(12)
			var b := UI.knopf(str(k.vorlagen[i].get("name", "Prop")), func() -> void: k.vorlage_stellen(i), false, 28)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			y.add_child(b)
			y.add_child(UI.symbol("loeschen", func() -> void: k.vorlage_weg(i), 72))
			_inhalt.add_child(y)
	_inhalt.add_child(UI.text("Aus der Modellgalerie", 32, 650))
	_kacheln_bild.clear()
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	_inhalt.add_child(g)
	for e: Dictionary in _galerie.slice(0, 40):
		var b := UI.knopf(e.titel, func() -> void: k.modell_stellen(e), false, 22)
		b.custom_minimum_size = Vector2(218, 190)
		b.clip_text = true
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon = Galerie.bild(e)
		_kacheln_bild[e.pfad] = b
		g.add_child(b)


func _baukasten_wahl(k: Baukasten) -> void:
	var b := k.gewaehlt
	var l: Array = b.daten.teile
	_inhalt.add_child(UI.text("Gewählt: " + (str(b.daten.name) if b.daten.get("name") else "Modell" if l[0].f == "modell" else str(Bauteil.FORMEN.get(l[0].f, "Teil")) if l.size() == 1 else "Prop aus %d Teilen" % l.size()), 30, 620))
	if b.einzeln():
		var rund: bool = l[0].f in ["zylinder", "kugel", "kegel", "ring"]
		for a: Array in [["Durchmesser" if rund else "Breite", 0], ["Höhe", 1]] + ([] if rund else [["Tiefe", 2]]):
			var z := UI.zeile(14)
			var n := UI.text(a[0], 26, 500)
			n.custom_minimum_size.x = 170
			z.add_child(n)
			var w_ := UI.text("%d cm" % roundi(float(l[0].g[a[1]]) * 100), 26, 520, UI.LEISE)
			w_.custom_minimum_size.x = 110
			var r := UI.regler(0.02, 3.0, float(l[0].g[a[1]]), func(w: float) -> void:
				k.masse_setzen(a[1], w)
				w_.text = "%d cm" % roundi(w * 100))
			r.drag_started.connect(k.merken)
			r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			z.add_child(r)
			z.add_child(w_)
			_inhalt.add_child(z)
	var fest: bool = b.daten.get("fest", true)
	var werkzeug := [["Kopieren", func() -> void: k.kopieren()], ["Löschen", func() -> void: k.loeschen()], ["Schwerkraft an" if fest else "Schwerkraft aus", func() -> void: k.schwerkraft(fest)],
		["Berührende verbinden", func() -> void: k.verbinden()], ["Als Prop speichern", func() -> void: k.vorlage_sichern(), true]]
	if l.size() > 1:
		werkzeug.append(["Zerlegen", func() -> void: k.trennen()])
	_kacheln(werkzeug)
	_inhalt.add_child(UI.trenner())


func _raum() -> void:
	var h := UI.zeile(14)
	_hoehe = UI.text("", 30, 600)
	_hoehe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_hoehe)
	for k: Array in [["−", -0.05], ["+", 0.05]]:
		var b := UI.knopf(k[0], func() -> void:
			_spieler.hoeher(k[1])
			_hoehe_zeigen(), false, 44)
		b.custom_minimum_size = Vector2(110, 84)
		h.add_child(b)
	h.add_child(UI.knopf("Auf 0", func() -> void:
		Einst.setze("kopfhoehe", 0.0)
		_hoehe_zeigen(), false, 28))
	_inhalt.add_child(h)
	_hoehe_zeigen()
	_inhalt.add_child(UI.trenner())
	_schalter("Bildschirme direkt auf die Linsen (Versuch)", "schirm_ebenen")
	_inhalt.add_child(UI.text("Schärfer, auf der Steam Frame zittern sie dabei aber.", 23, 430, UI.LEISE))
	_schalter("Beim Laufen das Sichtfeld verengen", "blende")
	_schalter("Schritte hören", "schritte")
	_inhalt.add_child(UI.trenner())
	_kacheln([
		["Alles aufräumen", func() -> void: haupt.lebendig.aufraeumen()],
		["Neu starten", func() -> void: haupt._schluss(haupt.NEUSTART)],
		["Büro verlassen", func() -> void: haupt._schluss(0)],
	])


func _schalter(text: String, schluessel: String) -> void:
	var z := UI.zeile(16)
	z.add_child(UI.dehnen(UI.text(text, 28, 480)))
	z.add_child(UI.schalter(Einst.hole(schluessel), func(w: bool) -> void: Einst.setze(schluessel, w)))
	_inhalt.add_child(z)


func _hoehe_zeigen() -> void:
	if is_instance_valid(_hoehe):
		_hoehe.text = "Augenhöhe %s m" % ("%.2f" % _spieler.augenhoehe()).replace(".", ",")
		wecken()
