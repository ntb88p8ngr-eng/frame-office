class_name Helfer
extends Node3D
## ChefAI: ein kleiner fliegender Helfer mit Plasmatriebwerk. Sitzt auf dem Schreibtisch oder fliegt mit.
## Er reagiert auf Klicks und lässt sich im Flug mit der Greiftaste oder der Maus verschieben.

const MODELLE := HelferFigur.MODELLE
const HOCH := 0.094                 ## Mitte über der Standfläche
const FARBEN := {"": Color(0.45, 0.88, 1.0), "hoert": Color(0.45, 1.0, 0.62), "denkt": Color(0.72, 0.62, 1.0), "fragt": Color(1.0, 0.72, 0.28), "redet": Color(0.45, 0.88, 1.0)}

const NACHZUG := 8.0                ## Folgt mit rund 2 / NACHZUG Sekunden Verzögerung; größer = straffer
const RUECKSTAND := 0.45            ## weiter bleibt er nie hinter seinem Platz zurück (Meter)
const FENSTER := Vector2(0.50, 0.378)
const FENSTER_MIN := 0.6
const FENSTER_MAX := 2.4

var kopf: HelferKopf
var tafel: Schirm
var ecke: Schirm                    ## Griff zum Aufziehen des Chatfensters
var _eckt := false
var _fenster := 1.0                 ## Größe des Chatfensters als Faktor
var ziel: HelferZiel
var inhalt: HelferTafel
var art := "funke"
var begleiten := false                ## Durchsicht: der Schreibtisch ist nicht zu sehen
var zustand := ""                   ## "", hoert, denkt, fragt, redet
var _haupt: Node3D
var _koerper: HelferFigur
var _summen: AudioStreamPlayer3D
var _tempo := Vector3.ZERO
var _t := 0.0
var _lid := 1.0
var _lid_naechst := 2.0
var _blick := Vector2.ZERO
var _funke := 0.0
var _schub := 0.0
var _nah := false                   ## beim Gespräch vor dem Chef
var _platz: Vector3                  ## dauerhaft relativ zur Kamera
var _anflug := 0.65
var _griff: Node3D
var _griff_start: Vector3
var _versatz: Vector3
var _maus_zug := false
var _maus_tiefe := 0.0
var _zieht := false
var _vorschau: Vector3
var _an_schreibtisch: Vector3
var _gesessen := 0.0
var _folge := 0


func _init(h: Node3D) -> void:
	_haupt = h


func _ready() -> void:
	name = "Helfer"
	_platz_laden()
	_bauen()
	_summen = Klang.schleife("plasma", self, 0.16, 0.5)
	kopf = HelferKopf.new(_haupt)
	add_child(kopf)
	kopf.stand.connect(_neuer_stand)
	kopf.antwort.connect(_antwort)
	kopf.fehler.connect(func(t: String) -> void:
		if t != "Abgebrochen.":
			_oeffnen())
	kopf.frage.connect(func(titel: String, _i: String) -> void:
		_oeffnen()
		Klang.spiele("taste", global_position, 0.7, 1.6)
		_vorlesen("Darf ich? " + titel))
	kopf.bewegen.connect(schicken)
	ziel = HelferZiel.new(self)
	add_child(ziel)
	ziel.gewaehlt.connect(klick)
	tafel = Schirm.new(Vector2i(820, 620), FENSTER)
	tafel.top_level = true
	tafel.visible = false
	inhalt = HelferTafel.new(kopf)
	inhalt.theme = UI.thema()
	tafel.ansicht.add_child(inhalt)
	inhalt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tafel.kamera = func() -> Camera3D: return _haupt.spieler.kamera
	add_child(tafel)
	inhalt.an_schirm(tafel)
	_ecke_bauen()
	inhalt.schliessen.connect(zu)
	inhalt.wohin.connect(schicken)
	inhalt.gesprochen.connect(func(_t3: String) -> void: hoeren())
	Sprache.zustand.connect(func(_z: String) -> void:
		if Sprache.besitzer == kopf:
			_neuer_stand("hoert" if Sprache.nimmt_auf() else "denkt" if Sprache.text_zustand() else "denkt" if kopf.laeuft() else ""))
	Sprache.spricht.connect(func(wer: Object, an: bool) -> void:
		if wer == kopf:
			_neuer_stand("redet" if an else "denkt" if kopf.laeuft() else ""))
	var alt := Sprache.ort
	Sprache.ort = func(wer: Object) -> Variant: return self if wer == kopf else alt.call(wer) if alt.is_valid() else null
	Einst.geaendert.connect(func(n: String) -> void:
		if n in ["helfer_direkt", "direkt_ton", "direkt_weiter", "direkt_modell", "direkt_stimme"]:
			_folge += 1
		if n == "helfer":
			_abbrechen()
			_nah = false
			_modus()
		elif n == "helfer_platz":
			_platz_laden()
			_anflug = 0.40
		elif n == "helfer_stimme" and not Einst.hole("helfer_stimme"):
			Sprache.verstummen(kopf)
		elif n == "figur_helfer":
			_bauen()
			Dunst.funken(global_position, 14, 0.7, Color(0.5, 0.85, 1.0)))
	# Neben dem Chef-PC, mit freiem Blick
	_an_schreibtisch = _tischplatz()
	global_position = _an_schreibtisch
	_modus()


## Die Figur aus ihren Teilen, je nach gewähltem Modell. Kann jederzeit neu gebaut werden.
func _bauen() -> void:
	if _koerper:
		_koerper.queue_free()
	art = String(Einst.hole("figur_helfer"))
	_koerper = HelferFigur.new(art)
	add_child(_koerper)
	_koerper.beleuchten(Lager.raum_von(global_position))


## Freie Stelle auf dem Chef-Schreibtisch, rechts vom Monitor
func _tischplatz() -> Vector3:
	return _haupt.welt.ort("helfer") if (_haupt.welt.anker as Dictionary).has("helfer") else Vector3(-0.86, 0.752 + HOCH, 0.90)


func _modus() -> void:
	visible = Einst.hole("helfer") != "aus"
	if not visible:
		zu()


func schicken(was: String) -> void:
	match was:
		"folgen":
			Einst.setze("helfer", "folgt")
		"setzen":
			Einst.setze("helfer", "tisch")
			_nah = false
		"herkommen":
			_anflug = 0.65
			_nah = true


## Aus dem Handmenü: herkommen und zuhören
func rufen() -> void:
	if Einst.hole("helfer") == "aus":
		Einst.setze("helfer", "folgt")
	if global_position.distance_to(_haupt.spieler.kamera.global_position) > 6.0:
		_einfliegen()
	_oeffnen()
	hoeren()


func klick() -> void:
	if is_instance_valid(_griff) or _maus_zug:
		return
	Klang.spiele("taste", global_position, 0.6, 1.9)
	if Einst.hole("helfer_direkt"):
		_oeffnen()
		hoeren()
		return
	if zustand == "redet":
		Sprache.verstummen(kopf)
		return
	if zustand == "hoert":
		Sprache.umschalten(kopf, _gehoert)
		return
	if tafel.visible and not Sprache.hoert():
		zu()
		return
	_oeffnen()
	hoeren()


func hoeren() -> void:
	_folge += 1
	if Einst.hole("helfer_direkt"):
		if kopf.offen:
			return
		if Sprache.nimmt_auf() and Sprache.besitzer == kopf:
			Sprache.direkt_fertig(kopf)
			return
		if kopf.g == kopf.direkt and kopf.direkt.ton.spielt():
			kopf.abbrechen()
		if not kopf.laeuft():
			inhalt.verlauf(false)
			kopf.direkt_start()
		return
	if not Sprache.hoert() or kopf.laeuft():
		return
	Sprache.verstummen(kopf)
	if Sprache.nimmt_auf():
		Sprache.umschalten(kopf, _gehoert)
	else:
		Sprache.zuhoeren(kopf, _gehoert)


func _gehoert(t: String) -> void:
	if Einst.hole("helfer_direkt") or not tafel.visible:
		return
	if t.strip_edges():
		inhalt.sagen(t.strip_edges())
	else:
		_neuer_stand("")


func _oeffnen() -> void:
	if not _folgt():
		_nah = true
		_anflug = 0.65
	if not tafel.visible:
		tafel.visible = true
		tafel.zeichnen()
		_haupt._schirme_sammeln()


func zu() -> void:
	_folge += 1
	_nah = false
	if tafel and tafel.visible:
		if kopf.g == kopf.direkt:
			kopf.abbrechen()
		Sprache.abbrechen(kopf)
		_ecke_loslassen()
		tafel.visible = false
		_haupt._schirme_sammeln()


func _neuer_stand(z: String) -> void:
	zustand = z


func _antwort(t: String) -> void:
	if kopf.g == kopf.direkt:
		if kopf.direkt.per_mikro and Einst.hole("direkt_weiter") and Einst.hole("direkt_ton"):
			var nr := _folge
			await get_tree().create_timer(0.35).timeout
			if nr == _folge and tafel.visible and not inhalt._liste and not kopf.laeuft() and kopf.direkt.in_sitzung():
				hoeren()
		return
	_vorlesen(t)


func _vorlesen(t: String) -> void:
	if not Einst.hole("helfer_direkt") and Einst.hole("helfer_stimme") and Sprache.bereit():
		Sprache.vorlesen(t, "shimmer", kopf)


func schirme() -> Array[Schirm]:
	var l: Array[Schirm] = [ziel]
	if tafel.visible:
		l.append(tafel)
		l.append(ecke)
	return l


# ------------------------------------------------------------------ Größe des Chatfensters
## Ecke unten rechts, wie bei den schwebenden Fenstern: anfassen und ziehen
func _ecke_bauen() -> void:
	ecke = Schirm.new(Vector2i(96, 96), Vector2(0.045, 0.045))
	ecke.nimmt_tasten = false
	ecke.rate = func() -> float: return 2.0
	tafel.add_child(ecke)
	var e := Button.new()
	e.set_anchors_preset(Control.PRESET_FULL_RECT)
	e.focus_mode = Control.FOCUS_NONE
	e.icon = load("res://icons/z_groesse.svg")
	e.expand_icon = true
	for x: Array in [["normal", Color(0.10, 0.11, 0.14)], ["hover", UI.AKZENT.darkened(0.1)], ["pressed", UI.AKZENT]]:
		e.add_theme_stylebox_override(x[0], UI.box(x[1], 22, 20))
	e.button_down.connect(func() -> void: _eckt = true)
	ecke.ansicht.add_child(e)
	_fenster_setzen(float(Einst.hole("helfer_fenster")))


func _fenster_setzen(f: float) -> void:
	_fenster = clampf(f, FENSTER_MIN, FENSTER_MAX) if is_finite(f) else 1.0
	tafel.groesse(_fenster)
	ecke.position = Vector3(FENSTER.x * _fenster / 2 + 0.012, -FENSTER.y * _fenster / 2 - 0.012, 0.012)


## Die Ecke folgt dem Strahl, die Mitte des Fensters bleibt stehen
func _ecke_ziehen() -> void:
	var s: Array = _haupt.spieler.strahl()
	if s.is_empty() or not s[2]:
		_ecke_loslassen()
		return
	var p: Variant = Plane(tafel.global_basis.z.normalized(), ecke.global_position).intersects_ray(s[0], s[1])
	if p != null:
		var q := tafel.global_transform.affine_inverse() * (p as Vector3)
		_fenster_setzen(lerpf(_fenster, maxf((q.x - 0.012) * 2.0 / FENSTER.x, (-q.y - 0.012) * 2.0 / FENSTER.y), 0.5))


func _ecke_loslassen() -> void:
	if not _eckt:
		return
	_eckt = false
	ecke.druecken(false)
	Einst.setze("helfer_fenster", _fenster)


## Kommt mit einem Funkenschweif an, wenn der Chef weit weg ist (Aufzug, Teleport über Etagen)
func _einfliegen() -> void:
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	global_position = _erlaubt(k.origin + Basis(Vector3.UP, k.basis.get_euler().y) * Vector3(1.3, 0.4, -1.6), k.origin)
	_tempo = Vector3.ZERO
	Dunst.funken(global_position, 10, 0.8, Color(0.4, 0.8, 1.0))


# ------------------------------------------------------------------ Fliegen
## Der Platz wird im Koordinatensystem der Kamera gespeichert, vor der Wandkorrektur.
## Damit stellen auch Neigen, Drehen und Teleportieren den gewünschten Bildausschnitt wieder her.
func _folgt() -> bool:
	return begleiten or Einst.hole("helfer") == "folgt"


func _platz_laden() -> void:
	var wert: Variant = Einst.hole("helfer_platz")
	_platz = wert if wert is Vector3 and wert.is_finite() and wert.z < -0.1 else Einst.STANDARD.helfer_platz


func _beweglich() -> bool:
	return visible and (_nah or _folgt()) and not _maus_zug and not is_instance_valid(_griff)


## Greiftaste in VR. Der Abstand zum Controller bleibt beim Anfassen erhalten.
func packen(hand: Node3D) -> bool:
	if not _beweglich():
		return false
	_griff = hand
	_versatz = hand.to_local(global_position)
	_griff_start = global_position
	_zieht = false
	return true


func loslassen() -> void:
	if is_instance_valid(_griff) and (not _griff is XRController3D or (_griff as XRController3D).get_has_tracking_data()):
		_verschieben(_griff.to_global(_versatz))
		_ablegen()
	_abbrechen()


## Am Bildschirm steckt hinter dem Mauszeiger eine Ebene parallel zur Kamera.
func _mauspunkt() -> Vector3:
	var strahl: Array = _haupt.spieler.strahl()
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	var richtung: Vector3 = k.basis.inverse() * strahl[1]
	return k * (richtung * (_maus_tiefe / maxf(0.01, -richtung.z)))


func maus_start() -> bool:
	if _haupt.spieler.vr or not _beweglich():
		return false
	_maus_tiefe = maxf(0.4, -_haupt.spieler.kamera.to_local(global_position).z)
	_maus_zug = true
	_zieht = false
	_griff_start = global_position
	_versatz = global_position - _mauspunkt()
	return true


func maus_ende() -> void:
	if not _maus_zug:
		return
	_verschieben(_mauspunkt() + _versatz)
	var klicken := not _zieht
	_ablegen()
	_abbrechen()
	if klicken:
		klick()


func _verschieben(punkt: Vector3) -> void:
	if not _zieht and punkt.distance_to(_griff_start) < (0.012 if _maus_zug else 0.024):
		return
	_zieht = true
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	var lokal := k.affine_inverse() * punkt
	var tiefe := clampf(-lokal.z, 0.48, 1.45)
	var rand := Vector2(1.05, 0.74) * tiefe
	_vorschau = Vector3(clampf(lokal.x, -rand.x, rand.x), clampf(lokal.y, -rand.y, rand.y), -tiefe)
	global_position = _erlaubt(k * _vorschau, k.origin)
	_tempo = Vector3.ZERO


func _ablegen() -> void:
	if not _zieht:
		return
	_nah = false
	Einst.setze("helfer_platz", _vorschau)
	if not _folgt():
		Einst.setze("helfer", "folgt")
	_anflug = 0.0


func _abbrechen() -> void:
	_griff = null
	_maus_zug = false
	_zieht = false


func _wunsch(k: Transform3D) -> Vector3:
	if _nah:
		return _erlaubt(k * Vector3(-0.34, -0.05, -0.72), k.origin)
	if _folgt():
		return _erlaubt(k * _platz, k.origin)
	return _an_schreibtisch


## Den Abstand entlang der Blickrichtung verkürzen, damit der Bildpunkt an der Wand erhalten bleibt.
func _erlaubt(p: Vector3, k: Vector3) -> Vector3:
	var hoehe := clampf(p.y, 0.35, 2.6)
	if hoehe != p.y and k.y > 0.35 and k.y < 2.6:
		p = k.lerp(p, (hoehe - k.y) / (p.y - k.y))
	if not Grundriss.innen(Vector2(k.x, k.z)):
		return p                               # draußen im Wald ist überall Platz
	for i in 9:
		var a := p.lerp(k, i * 0.10)
		if Grundriss.innen(Vector2(a.x, a.z), 0.14):
			return a
	return k.lerp(p, 0.15)


## Gedämpfte Feder ohne Überschwingen, bei jeder Bildrate gleich: Er zieht weich hinterher.
func _hinterher(w: Vector3, k: Vector3, dt: float) -> void:
	var weg := global_position - w
	var j := (_tempo + weg * NACHZUG) * dt
	var e := exp(-NACHZUG * dt)
	_tempo = ((_tempo - j * NACHZUG) * e).limit_length(4.5)
	global_position = _erlaubt(w + ((weg + j) * e).limit_length(RUECKSTAND), k)


func _process(dt: float) -> void:
	if not visible:
		return
	dt = minf(dt, 0.05)
	_t += dt
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	var am_tisch := not _nah and not _folgt()
	if _maus_zug:
		_verschieben(_mauspunkt() + _versatz)
	elif is_instance_valid(_griff):
		if _griff is XRController3D and not (_griff as XRController3D).get_has_tracking_data():
			_abbrechen()
		else:
			_verschieben(_griff.to_global(_versatz))
	elif _zieht:
		_abbrechen()

	var sitzt := false
	if _zieht:
		_anflug = 0.65
	elif not am_tisch:
		var w := _wunsch(k)
		if global_position.distance_to(k.origin) > 7.0:
			_einfliegen()
			_anflug = 0.65
		# Beim Rufen weich anfliegen. Danach leicht verzögert mit der Kamera mitgehen.
		_anflug = maxf(0.0, _anflug - dt)
		if _anflug == 0.0 or global_position.distance_to(w) < 0.025:
			_anflug = 0.0
			_hinterher(w, k.origin, dt)
		else:
			var vorher := global_position
			global_position = vorher.lerp(w, maxf(1.0 - exp(-7.5 * dt), dt / (_anflug + dt)))
			_tempo = ((global_position - vorher) / maxf(dt, 0.001)).limit_length(4.5)
	else:
		_anflug = 0.65
		if global_position.distance_to(_an_schreibtisch) > 9.0:
			global_position = _an_schreibtisch
			_tempo = Vector3.ZERO
		var weg := _an_schreibtisch - global_position
		sitzt = weg.length() < 0.02
		if sitzt:
			_tempo = _tempo.lerp(Vector3.ZERO, minf(dt * 14.0, 1.0))
			global_position = global_position.lerp(_an_schreibtisch, minf(dt * 12.0, 1.0))
		else:
			if Vector2(weg.x, weg.z).length() > 0.03:
				weg.y += 0.12
			_tempo = (_tempo + (weg * 15.0 - _tempo * 6.4) * dt).limit_length(4.5)
			global_position += _tempo * dt
	_gesessen = _gesessen + dt if sitzt else 0.0
	_koerper.position.y = _koerper.schweben(_t) if not sitzt and not _zieht else 0.0
	_drehen(k, dt, sitzt)
	_leben(k, dt, sitzt, am_tisch and global_position.distance_to(_an_schreibtisch) < 0.22)
	if tafel.visible:
		_tafel_folgt(k, dt)
	if Engine.get_process_frames() % 20 == 0:
		_koerper.beleuchten(Lager.raum_von(global_position))


func _drehen(k: Transform3D, dt: float, sitzt: bool) -> void:
	var zu_ihm := k.origin - global_position
	var v := Vector2(_tempo.x, _tempo.z)
	var schau := zu_ihm
	if v.length() > 0.7 and zustand == "" and _anflug > 0.0:      # beim Mitfliegen schaut er weiter zum Chef
		schau = _tempo.lerp(zu_ihm.normalized(), 0.35)
	var soll := Basis(Vector3.UP, atan2(schau.x, schau.z))
	var nick := clampf(atan2(zu_ihm.y, Vector2(zu_ihm.x, zu_ihm.z).length()), -0.5, 0.6)
	if not sitzt:                                # legt sich in die Kurve
		var lokal := soll.inverse() * _tempo
		soll = soll * Basis.from_euler(Vector3(clampf(lokal.z * 0.22, -0.5, 0.5) - nick * 0.6, 0, clampf(-lokal.x * 0.25, -0.5, 0.5)))
	_koerper.basis = Basis(_koerper.basis.get_rotation_quaternion().slerp(soll.get_rotation_quaternion(), minf(dt * 6.0, 1.0)))


func _leben(k: Transform3D, dt: float, sitzt: bool, landet: bool) -> void:
	var schub := 0.0 if sitzt else clampf(0.35 + _tempo.length() * 0.35 + _tempo.y * 0.3, 0.2, 1.0)
	_schub = lerpf(_schub, schub, minf(dt * 5.0, 1.0))
	Klang.dauer(_summen, _schub > 0.05, _schub, 0.8 + 0.5 * _schub)
	_funke -= dt * _schub
	if _funke <= 0.0 and _tempo.length() > (0.6 if _anflug > 0.0 else 1.6):
		_funke = 0.035
		Dunst.aus(Dunst.FUNKE, global_position - _koerper.basis.y * 0.12, -_koerper.basis.y * 0.25 + Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)), 0.0045, randf_range(0.35, 0.7), 0.9, _koerper.farbe)
	# Gesicht
	_lid_naechst -= dt
	if _lid_naechst < 0.0:
		_lid_naechst = randf_range(1.8, 5.5)
	_lid = lerpf(_lid, 0.0 if _lid_naechst < 0.12 else 1.0, minf(dt * 30.0, 1.0))
	var schlaeft := sitzt and zustand == "" and _gesessen > 90.0 and k.origin.distance_to(global_position) > 2.6
	var miene: float = {"hoert": 1.0, "denkt": 2.0, "redet": 3.0, "fragt": 6.0}.get(zustand, 5.0 if schlaeft else 0.0)
	_koerper.gesicht.set_shader_parameter("miene", miene)
	_koerper.gesicht.set_shader_parameter("lid", _lid)
	_koerper.gesicht.set_shader_parameter("laut", Sprache.pegel if zustand == "hoert" else 0.5 + 0.5 * sin(_t * 11.0) * sin(_t * 7.3))
	var f: Color = _koerper.farbe if zustand in ["", "redet"] else FARBEN.get(zustand, _koerper.farbe)
	_koerper.gesicht.set_shader_parameter("farbe", Vector3(f.r, f.g, f.b))
	var l := (_koerper.global_basis.inverse() * (k.origin - global_position)).normalized()
	_blick = _blick.lerp(Vector2(l.x, l.y - 0.1).limit_length(1.0), minf(dt * 5.0, 1.0))
	_koerper.gesicht.set_shader_parameter("blick", _blick)
	_koerper.bewegen(_t, dt, _schub, sitzt, "schlaeft" if schlaeft else zustand, _blick, landet)


func _tafel_folgt(k: Transform3D, dt: float) -> void:
	# Die Sprechblase braucht auf der zur Bildmitte gewandten Seite Platz.
	# Maßgeblich ist sein Platz, nicht wo er gerade nachzieht: Sonst spränge sie bei schnellen Drehungen hin und her.
	if _eckt:
		_ecke_ziehen()
		return
	var platz := global_position if _zieht else _wunsch(k)
	var seite := -1.0 if (k.affine_inverse() * platz).x > 0.0 else 1.0
	var soll := global_position + k.basis.x * ((0.15 + FENSTER.x * _fenster / 2) * seite)
	soll.y = maxf(global_position.y, 0.411 + FENSTER.y * _fenster / 2)
	if tafel.global_position.distance_to(soll) > (0.14 if tafel.has_meta("da") else 0.0):
		if not tafel.has_meta("da") or tafel.global_position.distance_to(soll) > 3.0:
			tafel.global_position = soll
		tafel.set_meta("da", true)
		tafel.global_position = tafel.global_position.lerp(soll, minf(dt * 3.0, 1.0))
	var r := tafel.global_position - k.origin
	if r.length() > 0.1:
		var b := Basis.looking_at(r, Vector3.UP)
		tafel.global_basis = Basis(tafel.global_basis.orthonormalized().get_rotation_quaternion().slerp(b.get_rotation_quaternion(), minf(dt * 4.0, 1.0)))
