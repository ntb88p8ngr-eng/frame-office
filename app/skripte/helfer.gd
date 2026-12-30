class_name Helfer
extends Node3D
## ChefAI: ein kleiner fliegender Helfer mit Plasmatriebwerk. Sitzt auf dem Schreibtisch oder fliegt mit.
## Anklicken: Er kommt näher und hört zu. Ohne Mikrofon öffnet sich nur seine Sprechblase zum Schreiben.

const MODELLE := [["funke", "Funke", "helfer"], ["kugel", "Kugeldrohne", "helfer_kugel"], ["geist", "Lichtgeist", "helfer_geist"]]
const HOCH := 0.094                 ## Mitte über der Standfläche
const FARBEN := {"": Color(0.45, 0.88, 1.0), "hoert": Color(0.45, 1.0, 0.62), "denkt": Color(0.72, 0.62, 1.0), "fragt": Color(1.0, 0.72, 0.28), "redet": Color(0.45, 0.88, 1.0)}

var kopf: HelferKopf
var tafel: Schirm
var ziel: HelferZiel
var inhalt: HelferTafel
var art := "funke"
var begleiten := false                ## Durchsicht: der Schreibtisch ist nicht zu sehen
var zustand := ""                   ## "", hoert, denkt, fragt, redet
var _haupt: Node3D
var _koerper: Node3D
var _fluegel: Array[Node3D] = []
var _haende: Array[Node3D] = []
var _ring: Node3D
var _antenne: Node3D
var _gesicht: ShaderMaterial
var _strahl: ShaderMaterial
var _strahlnetz: MeshInstance3D
var _netze: Array[MeshInstance3D] = []
var _summen: AudioStreamPlayer3D
var _tempo := Vector3.ZERO
var _t := 0.0
var _lid := 1.0
var _lid_naechst := 2.0
var _blick := Vector2.ZERO
var _raum := ""
var _funke := 0.0
var _schub := 0.0
var _freut := 0.0
var _nah := false                   ## beim Gespräch vor dem Chef
var _platz := Vector3(0.62, -0.10, -0.95)
var _platz_naechst := 0.0
var _winken := 0.0
var _an_schreibtisch: Vector3
var _gesessen := 0.0
var _folge := 0


func _init(h: Node3D) -> void:
	_haupt = h


func _ready() -> void:
	name = "Helfer"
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
	ziel.gezeigt_auf.connect(func() -> void:
		if _winken <= 0.0 and zustand == "":
			_winken = 1.6)
	tafel = Schirm.new(Vector2i(820, 620), Vector2(0.50, 0.378))
	tafel.top_level = true
	tafel.visible = false
	inhalt = HelferTafel.new(kopf)
	inhalt.theme = UI.thema()
	tafel.ansicht.add_child(inhalt)
	inhalt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tafel.kamera = func() -> Camera3D: return _haupt.spieler.kamera
	add_child(tafel)
	inhalt.an_schirm(tafel)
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
			_modus()
		elif n == "helfer_stimme" and not Einst.hole("helfer_stimme"):
			Sprache.verstummen(kopf)
		elif n == "figur_helfer":
			_bauen()
			_freut = 1.5
			Dunst.funken(global_position, 14, 0.7, Color(0.5, 0.85, 1.0)))
	# Neben dem Chef-PC, mit freiem Blick
	_an_schreibtisch = _tischplatz()
	global_position = _an_schreibtisch
	_modus()


## Die Figur aus ihren Teilen, je nach gewähltem Modell. Kann jederzeit neu gebaut werden.
func _bauen() -> void:
	if _koerper:
		_koerper.queue_free()
	_fluegel.clear()
	_haende.clear()
	_netze.clear()
	art = String(Einst.hole("figur_helfer"))
	var datei := "helfer"
	for m: Array in MODELLE:
		if m[0] == art:
			datei = m[2]
	var szene: Node = (load("res://assets/%s.glb" % datei) as PackedScene).instantiate()
	_koerper = Node3D.new()
	add_child(_koerper)
	_teil(szene, "koerper", _koerper)
	_teil(szene, "rahmen", _koerper)
	_teil(szene, "duese", _koerper)
	var v := _teil(szene, "visier", _koerper)
	_gesicht = ShaderMaterial.new()
	_gesicht.shader = load("res://shader/helfer_gesicht.gdshader")
	v.material_override = _gesicht
	_netze.erase(v)
	for s in [1, -1]:
		var a := Node3D.new()
		a.position = Vector3(s * 0.064, 0.012, -0.004)
		a.scale.x = s
		_koerper.add_child(a)
		_teil(szene, "fluegel", a)
		_fluegel.append(a)
		var h := Node3D.new()
		h.position = Vector3(s * 0.105, -0.03, 0.03)
		h.scale.x = s
		_koerper.add_child(h)
		_teil(szene, "hand", h)
		_haende.append(h)
	_ring = Node3D.new()
	_koerper.add_child(_ring)
	_teil(szene, "ring", _ring)
	_antenne = Node3D.new()
	_antenne.position.y = 0.084
	_koerper.add_child(_antenne)
	_teil(szene, "antenne", _antenne)
	szene.free()
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.12)
	q.center_offset = Vector3(0, -0.06, 0)
	_strahlnetz = MeshInstance3D.new()
	_strahlnetz.mesh = q
	_strahl = ShaderMaterial.new()
	_strahl.shader = load("res://shader/plasma.gdshader")
	_strahlnetz.material_override = _strahl
	_strahlnetz.position.y = -0.079
	_strahlnetz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strahlnetz.custom_aabb = AABB(Vector3(-0.15, -0.25, -0.15), Vector3(0.3, 0.3, 0.3))
	_koerper.add_child(_strahlnetz)
	_raum = ""


func _teil(szene: Node, n: String, eltern: Node3D) -> MeshInstance3D:
	var m: MeshInstance3D = szene.find_child(n, true, false).duplicate()
	m.transform = Transform3D()
	eltern.add_child(m)
	_netze.append(m)
	return m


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
			_nah = true
	_freut = 1.2


## Aus dem Handmenü: herkommen und zuhören
func rufen() -> void:
	if Einst.hole("helfer") == "aus":
		Einst.setze("helfer", "folgt")
	if global_position.distance_to(_haupt.spieler.kamera.global_position) > 6.0:
		_einfliegen()
	_oeffnen()
	hoeren()


func klick() -> void:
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
	_freut = 0.7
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
	_nah = true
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
		tafel.visible = false
		_haupt._schirme_sammeln()


func _neuer_stand(z: String) -> void:
	zustand = z


func _antwort(t: String) -> void:
	_freut = 1.0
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
	return l


## Kommt mit einem Funkenschweif an, wenn der Chef weit weg ist (Aufzug, Teleport über Etagen)
func _einfliegen() -> void:
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	global_position = _erlaubt(k.origin + Basis(Vector3.UP, k.basis.get_euler().y) * Vector3(1.3, 0.4, -1.6), k.origin)
	_tempo = Vector3.ZERO
	Dunst.funken(global_position, 10, 0.8, Color(0.4, 0.8, 1.0))


# ------------------------------------------------------------------ Fliegen
func _wunsch(k: Transform3D) -> Vector3:
	var gier := Basis(Vector3.UP, k.basis.get_euler().y)
	if _nah:
		return _erlaubt(k.origin + gier * Vector3(-0.34, -0.05, -0.72), k.origin)
	if begleiten or Einst.hole("helfer") == "folgt":
		_platz_naechst -= get_process_delta_time()
		if _platz_naechst <= 0.0:             # sucht sich ab und zu einen anderen Platz im Blickfeldrand
			_platz_naechst = randf_range(6.0, 14.0)
			_platz = Vector3([-1.0, 1.0].pick_random() * randf_range(0.55, 0.85), randf_range(-0.22, 0.16), -randf_range(0.8, 1.25))
		return _erlaubt(k.origin + gier * _platz, k.origin)
	return _an_schreibtisch


## Nicht durch Wände: so weit Richtung Ziel, wie der Raum frei ist
func _erlaubt(p: Vector3, k: Vector3) -> Vector3:
	p.y = clampf(p.y, 0.35, 2.6)
	if not Grundriss.innen(Vector2(k.x, k.z)):
		return p                               # draußen im Wald ist überall Platz
	for i in 7:
		var a := Vector2(p.x, p.z).lerp(Vector2(k.x, k.z), i * 0.11)
		if Grundriss.innen(a, 0.14):
			return Vector3(a.x, p.y, a.y)
	return Vector3(k.x, p.y, k.z)


func _process(dt: float) -> void:
	if not visible:
		return
	dt = minf(dt, 0.05)
	_t += dt
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	var am_tisch: bool = not _nah and not begleiten and Einst.hole("helfer") == "tisch"
	if am_tisch and global_position.distance_to(_an_schreibtisch) > 9.0:
		global_position = _an_schreibtisch      # weit weg: kein Flug durch die Wände
		_tempo = Vector3.ZERO
	elif not am_tisch and global_position.distance_to(k.origin) > 7.0:
		_einfliegen()
	var w := _wunsch(k)
	var weg := w - global_position
	var sitzt := am_tisch and weg.length() < 0.02
	if am_tisch and not sitzt and Vector2(weg.x, weg.z).length() > 0.03:
		w.y += 0.12                             # erst darüber, dann absetzen
		weg = w - global_position
	if not sitzt:
		w += Vector3(sin(_t * 0.9) * 0.03, sin(_t * 1.7) * 0.022, cos(_t * 0.7) * 0.03) * (0.2 if am_tisch else 1.0)
		weg = w - global_position
	# Feder mit Dämpfung, nah am Ziel weich
	_tempo += (weg * 15.0 - _tempo * 6.4) * dt
	_tempo = _tempo.limit_length(4.5)
	if sitzt:
		_tempo = _tempo.lerp(Vector3.ZERO, minf(dt * 14.0, 1.0))
		global_position = global_position.lerp(_an_schreibtisch, minf(dt * 12.0, 1.0))
		_gesessen += dt
	else:
		global_position += _tempo * dt
		_gesessen = 0.0
	_drehen(k, dt, sitzt)
	_leben(k, dt, sitzt)
	if tafel.visible:
		_tafel_folgt(k, dt)
	if Engine.get_process_frames() % 20 == 0:
		_licht()


func _drehen(k: Transform3D, dt: float, sitzt: bool) -> void:
	var zu_ihm := k.origin - global_position
	var v := Vector2(_tempo.x, _tempo.z)
	var schau := zu_ihm
	if v.length() > 0.7 and zustand == "":
		schau = _tempo.lerp(zu_ihm.normalized(), 0.35)
	var soll := Basis(Vector3.UP, atan2(schau.x, schau.z))
	var nick := clampf(atan2(zu_ihm.y, Vector2(zu_ihm.x, zu_ihm.z).length()), -0.5, 0.6)
	if not sitzt:                                # legt sich in die Kurve
		var lokal := soll.inverse() * _tempo
		soll = soll * Basis.from_euler(Vector3(clampf(lokal.z * 0.22, -0.5, 0.5) - nick * 0.6, 0, clampf(-lokal.x * 0.25, -0.5, 0.5)))
	else:
		soll = soll * Basis.from_euler(Vector3(-nick * 0.35, 0, 0))
	_koerper.basis = Basis(_koerper.basis.get_rotation_quaternion().slerp(soll.get_rotation_quaternion(), minf(dt * 6.0, 1.0)))


func _leben(k: Transform3D, dt: float, sitzt: bool) -> void:
	_freut = maxf(_freut - dt, 0.0)
	_winken = maxf(_winken - dt, 0.0)
	var schub := 0.0 if sitzt else clampf(0.35 + _tempo.length() * 0.35 + _tempo.y * 0.3, 0.2, 1.0)
	_schub = lerpf(_schub, schub, minf(dt * 5.0, 1.0))
	_strahl.set_shader_parameter("schub", _schub)
	_strahlnetz.visible = _schub > 0.03 and art != "geist"
	Klang.dauer(_summen, _schub > 0.05, _schub, 0.8 + 0.5 * _schub)
	_funke -= dt * _schub
	if _funke <= 0.0 and _tempo.length() > 0.6:
		_funke = 0.035
		Dunst.aus(Dunst.FUNKE, global_position - _koerper.basis.y * 0.12, -_koerper.basis.y * 0.25 + Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)), 0.0045, randf_range(0.35, 0.7), 0.9, Color(0.35, 0.72, 1.0))
	# Flügel, Ring, Hände, Antenne
	var schlag := 0.10 * sin(_t * (3.0 + 16.0 * _schub)) * (0.3 + _schub) if not sitzt else 0.03 * sin(_t * 1.4)
	for i in 2:
		if art == "kugel":                          # Gondeln kippen in Flugrichtung
			_fluegel[i].rotation = Vector3(clampf((_koerper.global_basis.inverse() * _tempo).z * 0.35, -0.7, 0.7), 0, 0.05 * sin(_t * 1.6 + i))
		elif art == "geist":                        # große weiche Flügel schlagen langsam
			_fluegel[i].rotation = Vector3(0, 0.35 + 0.30 * sin(_t * (2.2 + 7.0 * _schub)), schlag * 1.4 - (0.55 if sitzt else 0.0) + 0.25 * _freut)
		else:
			_fluegel[i].rotation = Vector3(0, 0.25 * _schub, schlag - (0.35 if sitzt else 0.0) + 0.25 * _freut)
	_ring.rotation = Vector3(0.16 * sin(_t * 0.8), _ring.rotation.y + dt * (0.5 + _schub * 1.5 + (5.0 if zustand == "denkt" else 0.0)), 0.14 * cos(_t * 0.6))
	_ring.position.y = -0.014 + 0.006 * sin(_t * 1.3)
	_antenne.rotation = Vector3(0.10 * sin(_t * 2.3) - _tempo.length() * 0.10, 0, 0.12 * sin(_t * 1.9))
	for i in 2:
		var s := 1.0 - i * 2.0
		var p := Vector3(s * 0.108, -0.030 + 0.006 * sin(_t * 1.8 + i * 2.0), 0.028)
		var d := Vector3(0, 0, s * -0.9)
		if i == 0 and (_winken > 0.0 or _freut > 0.0):
			p = Vector3(0.118, 0.045, 0.03)
			d = Vector3(0, 0, 1.2 + 0.5 * sin(_t * 13.0))
		elif zustand == "denkt" and i == 1:
			p = Vector3(-0.045, -0.018, 0.085)      # Hand am Kinn
			d = Vector3(0, 0.6, -1.5)
		elif zustand == "hoert":
			p = Vector3(s * 0.098, 0.030, 0.012)    # Hände an die Ohren
			d = Vector3(0, 0, s * 1.4)
		elif zustand == "redet":
			p += Vector3(0, 0.022 * sin(_t * 4.1 + i * 1.7), 0.02 + 0.012 * sin(_t * 3.3 + i))
		_haende[i].position = _haende[i].position.lerp(p, minf(dt * 9.0, 1.0))
		_haende[i].rotation = _haende[i].rotation.lerp(d, minf(dt * 9.0, 1.0))
	# Gesicht
	_lid_naechst -= dt
	if _lid_naechst < 0.0:
		_lid_naechst = randf_range(1.8, 5.5)
	_lid = lerpf(_lid, 0.0 if _lid_naechst < 0.12 else 1.0, minf(dt * 30.0, 1.0))
	var schlaeft := sitzt and zustand == "" and _gesessen > 90.0 and k.origin.distance_to(global_position) > 2.6
	var miene: float = 4.0 if _freut > 0.0 and zustand in ["", "denkt"] else {"hoert": 1.0, "denkt": 2.0, "redet": 3.0, "fragt": 6.0}.get(zustand, 5.0 if schlaeft else 0.0)
	_gesicht.set_shader_parameter("miene", miene)
	_gesicht.set_shader_parameter("lid", _lid)
	_gesicht.set_shader_parameter("laut", Sprache.pegel if zustand == "hoert" else 0.5 + 0.5 * sin(_t * 11.0) * sin(_t * 7.3))
	var f: Color = FARBEN.get(zustand, FARBEN[""])
	_gesicht.set_shader_parameter("farbe", Vector3(f.r, f.g, f.b))
	var l := (_koerper.global_basis.inverse() * (k.origin - global_position)).normalized()
	_blick = _blick.lerp(Vector2(l.x, l.y - 0.1).limit_length(1.0), minf(dt * 5.0, 1.0))
	_gesicht.set_shader_parameter("blick", _blick)


func _tafel_folgt(k: Transform3D, dt: float) -> void:
	# rechts neben ihm, zum Chef gedreht; ruht, solange man sie benutzt
	var soll := global_position + Basis(Vector3.UP, k.basis.get_euler().y) * Vector3(0.40, 0.0, 0.0)
	soll.y = maxf(global_position.y, 0.6)
	if tafel.global_position.distance_to(soll) > (0.14 if tafel.has_meta("da") else 0.0):
		if not tafel.has_meta("da") or tafel.global_position.distance_to(soll) > 3.0:
			tafel.global_position = soll
		tafel.set_meta("da", true)
		tafel.global_position = tafel.global_position.lerp(soll, minf(dt * 3.0, 1.0))
	var r := tafel.global_position - k.origin
	if r.length() > 0.1:
		var b := Basis.looking_at(r, Vector3.UP)
		tafel.global_basis = Basis(tafel.global_basis.orthonormalized().get_rotation_quaternion().slerp(b.get_rotation_quaternion(), minf(dt * 4.0, 1.0)))


func _licht() -> void:
	var r := Lager.raum_von(global_position)
	if r != _raum:
		_raum = r
		for m in _netze:
			Lager.beleuchten(m, r)
