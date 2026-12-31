class_name PruefungDinge
extends RefCounted
## Prüft alles Bewegliche mit nachgestellten Händen: greifen, werfen, zerbrechen, trinken, rauchen, schalten, flippern, boxen, putzen.

var p: Node                        ## pruefung.gd: _soll(was, gut, zusatz)
var h: Node3D
var l: Lebendig
var g: Greifer
var _wurzel: Node3D
var _t := {}
const GRIFF := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.6428, 0.7660), Vector3(0, -0.7660, 0.6428)), Vector3.ZERO)


func lauf(pruefung: Node, haupt: Node3D) -> void:
	p = pruefung
	h = haupt
	l = haupt.lebendig
	g = l.greifer
	_wurzel = h.spieler._wurzel
	print(" Dinge")
	h.spieler.setzen("chef")
	Einst.setze("flipper_liste", [])
	var r := _neue_hand(&"right_hand")
	var li := _neue_hand(&"left_hand")
	for i in 4:
		await _bild()
	for teil: Array in [["Ordnung", _ordnung], ["Hände", _haende.bind(r, li)], ["Tasten", _tasten.bind(r, li)], ["Greifen", _greifen_werfen.bind(r, li)], ["Bruch", _zerbrechen.bind(r)], ["Trinken", _trinken.bind(r, li)], ["Rauchen", _rauchen.bind(r, li)],
		["Schalter", _schalter.bind(r)], ["Maus", _maus], ["Kleines", _kleines.bind(r)], ["Roboter", _roboter], ["Physik", _flipper_physik], ["Flipper", _flipper.bind(r, li)], ["Räume", _raeume.bind(r)]]:
		var t0 := Time.get_ticks_msec()
		await (teil[1] as Callable).call()
		print("        %s: %.1f s" % [teil[0], (Time.get_ticks_msec() - t0) / 1000.0])
	for q: Dictionary in [r, li]:
		h.spieler.greifen.emit(q, false)
		XRServer.remove_tracker(_t[q.ziel.tracker])
	for i in 3:
		await _bild()
	for x in g.haende.duplicate():
		if not x.maus:
			g.haende.erase(x)
	for f in g._faust:
		f.queue_free()
	g._faust.clear()
	for q: Dictionary in [r, li]:
		q.ziel.queue_free()
		q.griff.queue_free()
	l.aufraeumen()
	h.spieler.setzen("chef")


func _haende(r: Dictionary, li: Dictionary) -> void:
	await PruefungHaende.new(self).lauf(r, li)


func _tasten(r: Dictionary, li: Dictionary) -> void:
	await PruefungTasten.new(self).lauf(r, li)


# ------------------------------------------------------------------ Handwerkszeug
func _bild() -> void:
	await p.get_tree().process_frame


func _takt(n: int) -> void:
	for i in n:
		await p.get_tree().physics_frame


func _warte_auf(was: Callable, takte := 300) -> bool:
	for i in takte:
		if was.call():
			return true
		await p.get_tree().physics_frame
	return was.call()


func _neue_hand(name_: StringName) -> Dictionary:
	var t := XRControllerTracker.new()
	t.name = name_
	t.type = XRServer.TRACKER_CONTROLLER
	XRServer.add_tracker(t)
	_t[name_] = t
	var q: Dictionary = h.spieler._hand(name_)
	_lage(q, Transform3D(Basis(), Vector3(0, 1.0, 1.2 if name_ == &"left_hand" else -2.0)))
	g.hand_von(q)
	return q


## Hand an einen Ort bringen; blick = Zeigerichtung
func _lage(q: Dictionary, t: Transform3D) -> void:
	var tr: XRControllerTracker = _t[q.ziel.tracker]
	var lokal := _wurzel.global_transform.affine_inverse() * t
	tr.set_pose(&"aim", lokal, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	tr.set_pose(&"grip", lokal * GRIFF, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)      # Stiel steht schräg zum Zeigestrahl


func _hin(q: Dictionary, ort: Vector3, blick := Vector3(-1, -0.4, 0)) -> void:
	_lage(q, Transform3D(Basis.looking_at(blick), ort))


## Mit der Kuppe des gestreckten Zeigefingers auf einen Punkt
func _tipp(q: Dictionary, punkt: Vector3, blick: Vector3) -> void:
	var m: HandModell = q.modell
	var f := m.finger(0, PackedFloat32Array(HandHaltung.HALTUNGEN.zeigen))
	var b := Basis.looking_at(blick)
	_lage(q, Transform3D(b, punkt - b * (GRIFF * (m.transform * (f[3] + (f[3] - f[2]).normalized() * 0.0045)))))


func _abzug(q: Dictionary, w: float) -> void:
	(_t[q.ziel.tracker] as XRControllerTracker).set_input(&"trigger", w)


func _stick(q: Dictionary, v: Vector2) -> void:
	(_t[q.ziel.tracker] as XRControllerTracker).set_input(&"primary", v)


func _wo(q: Dictionary) -> Transform3D:
	return q.ziel.global_transform


## Hand in gleichmäßiger Bewegung, sekunden lang
func _fahren(q: Dictionary, nach: Transform3D, sekunden: float) -> void:
	var von := _wo(q)
	var t := 0.0
	while t < sekunden:
		await _bild()
		t += p.get_process_delta_time()
		_lage(q, von.interpolate_with(nach, minf(t / sekunden, 1.0)))
	await _bild()


func _ding(art: String, raum := "chef", nr := 0) -> Ding:
	var n := 0
	for d in Ding.alle:
		if d.art == art and d.heim_raum == raum and not d.fluechtig:
			if n == nr:
				return d
			n += 1
	return null


func _nimm(q: Dictionary, d: Ding, blick := Vector3(-1, -0.2, 0)) -> void:
	_hin(q, d.griffpunkt(d.global_position + Vector3(0, 0.03, 0)) + Vector3(0.01, 0.01, 0), blick)
	await _bild()
	await _bild()
	h.spieler.greifen.emit(q, true)
	await _takt(14)


func _los(q: Dictionary) -> void:
	h.spieler.greifen.emit(q, false)
	await _bild()


# ------------------------------------------------------------------ Prüfungen
func _ordnung() -> void:
	var schlaeft := Ding.alle.filter(func(d: Ding) -> bool: return d.raum == "chef" and not d.sleeping and d.art != "w20")
	p._soll("Dinge schlafen, wenn niemand sie anfasst", schlaeft.is_empty(), schlaeft)
	var weg := Ding.alle.filter(func(d: Ding) -> bool: return d.raum == "chef" and d.art != "w20" and d.global_position.distance_to(d.heim.origin) > 0.03)
	p._soll("Dinge stehen an ihrem Platz", weg.is_empty(), weg.map(func(d: Ding) -> String: return "%s %s" % [d.name, d.global_position]))
	for art: String in Ding.KATALOG:
		if art != "schwamm" and art != "zigarette":
			if Lager.netz(art) == null:
				p._soll("Netz für " + art, false)
			if Ding.KATALOG[art].has("b") and art != "buch" and Lager.scherben(art).size() < 6:
				p._soll("Scherben für " + art, false, Lager.scherben(art).size())
	for t: String in Ding.KLOPF.values() + ["glas_bruch", "fl_hebel", "raumton", "radio", "sack"]:
		if Klang.ton(t) == null:
			p._soll("Ton " + t, false)


func _greifen_werfen(r: Dictionary, li: Dictionary) -> void:
	var d := _ding("ente")
	await _nimm(r, d)
	p._soll("Greifen aus der Nähe", d.haende.size() == 1, d.haende)
	await _fahren(r, Transform3D(Basis.looking_at(Vector3(-1, 0, 0)), Vector3(-0.6, 1.25, 0.6)), 0.3)
	await _takt(12)
	p._soll("Ding folgt der Hand", d.griffpunkt(Vector3.ZERO).distance_to(Vector3(-0.6, 1.25, 0.6)) < 0.08, d.global_position)
	_abzug(r, 1.0)
	await _takt(4)
	p._soll("Ente quietscht", (d as Spielereien.Ente).gequietscht > 0)
	_abzug(r, 0.0)
	# Weitergeben
	_hin(li, d.global_position + Vector3(0.02, 0.02, 0.03))
	await _bild()
	await _bild()
	h.spieler.greifen.emit(li, true)
	await _takt(2)
	await _los(r)
	p._soll("Von Hand zu Hand", d.haende.size() == 1 and d.haende[0].links, d.haende)
	# Werfen: 3 m/s nach Süden
	var von := _wo(li)
	await _fahren(li, von.translated(Vector3(0.0, 0.12, 0.75)), 0.25)
	await _los(li)
	var v := d.linear_velocity
	p._soll("Werfen übernimmt den Schwung", v.z > 1.6 and v.z < 6.5, v)
	p._soll("Ding kommt zur Ruhe", await _warte_auf(func() -> bool: return d.sleeping, 900), d.linear_velocity)
	p._soll("Bleibt im Raum und auf dem Boden", d.global_position.y > -0.01 and Grundriss.innen(Vector2(d.global_position.x, d.global_position.z)), d.global_position)
	# Aus der Ferne holen; der Wurf landet jedes Mal woanders, darum von einem festen Platz
	_hin(r, Vector3(-0.3, 1.2, 0.2))
	d.linear_velocity = Vector3.ZERO
	d.global_position = Vector3(-0.3, 0.8, 1.5)
	d.gravity_scale = 0.0                      # auf einem langsamen Rechner fiele es sonst weg, bevor die Hand zielt
	await _takt(2)
	var hin := (d.global_transform * (d.info.g as Vector3)) - Vector3(-0.3, 1.2, 0.2)
	if Kollision.strahl(h.get_world_3d(), Vector3(-0.3, 1.2, 0.2), d.global_position + Vector3(0, 0.05, 0)).is_empty():
		_hin(r, Vector3(-0.3, 1.2, 0.2), hin)
		await _bild()
		await _bild()
		h.spieler.greifen.emit(r, true)
		p._soll("Aus der Ferne in die Hand", await _warte_auf(func() -> bool: return d.haende.size() == 1, 200), d.global_position)
		d.gravity_scale = 1.0
		await _los(r)
		await _takt(10)
	d.gravity_scale = 1.0
	d.zurueck()
	await _takt(3)
	p._soll("Zurück am Platz", d.global_position.distance_to(d.heim.origin) < 0.01 and not d.woanders(), d.global_position)
	# Hartes Tempo: nichts fällt durch Boden oder Scheiben
	var w := _ding("wuerfel")
	var raus := 0
	for i in 8:
		w.global_position = Vector3(-2.4, 1.3, 1.8)
		w.reset_physics_interpolation()
		w.continuous_cd = true
		w.sleeping = false
		w.linear_velocity = Vector3(cos(i * TAU / 8), 0.1 - 0.07 * i, sin(i * TAU / 8)) * 13
		await _takt(32)
		if w.global_position.y < -0.02 or not Rect2(-5.1, -4.1, 10.2, 8.2).has_point(Vector2(w.global_position.x, w.global_position.z)):
			raus += 1
	p._soll("Schnelle Würfe bleiben im Raum", raus == 0, raus)
	w.zurueck()


func _zerbrechen(r: Dictionary) -> void:
	var d := _ding("tumbler", "chef", 1)
	await _nimm(r, d)
	await _fahren(r, Transform3D(Basis.looking_at(Vector3(-1, -0.4, 0)), Vector3(-2.6, 1.5, 1.6)), 0.3)
	await _takt(10)
	await _los(r)
	d.linear_velocity = Vector3(0, -3.5, 0)
	p._soll("Glas zerspringt am Boden", await _warte_auf(func() -> bool: return d.kaputt, 200), d.global_position)
	await _takt(2)
	p._soll("Scherben fliegen", l.scherben.liegende().size() >= 8, l.scherben.liegende().size())
	p._soll("Scherben begrenzt", l.scherben.stuecke.size() <= Scherben.VORRAT)
	var b := _ding("buch")
	b.zerbrechen(b.global_position)
	p._soll("Buch verliert Seiten", l.scherben.liegende().size() >= 20, l.scherben.liegende().size())
	for x: String in ["radio", "vase", "topfpflanze", "blechrobo", "kristall"]:
		_ding(x).zerbrechen(_ding(x).global_position)
	await _takt(5)
	p._soll("Viele Scherben: höchstens %d" % Scherben.VORRAT, l.scherben.stuecke.size() <= Scherben.VORRAT)
	p._soll("Funken und Staub", Dunst.luft.anzahl() > 5, Dunst.luft.anzahl())
	d.zurueck()
	p._soll("Zerbrochenes kommt heil wieder", not d.kaputt and d.visible and d.global_position.distance_to(d.heim.origin) < 0.01)


func _trinken(r: Dictionary, li: Dictionary) -> void:
	l.aufraeumen()
	h.spieler.setzen("chef")
	await _takt(30)
	var fl := _ding("flasche_a") as Gefaess
	var gl := _ding("tumbler") as Gefaess
	var war := gl.menge
	var voll := fl.menge
	# Glas neben den Untersetzer halten und loslassen: rastet ein
	var u := _ding("untersetzer")
	await _nimm(r, gl)
	p._soll("Glas in der Hand", gl.haende.size() == 1)
	var ziel := _wo(r)
	await _fahren(r, ziel.translated(u.global_position + Vector3(0.035, 0.05, 0.03) - gl.global_position), 0.2)
	await _takt(8)
	await _los(r)
	await _takt(40)
	p._soll("Glas rastet auf dem Untersetzer ein", Vector2(gl.global_position.x - u.global_position.x, gl.global_position.z - u.global_position.z).length() < 0.012, gl.global_position - u.global_position)
	# Einschenken
	await _nimm(li, fl)
	p._soll("Flasche in der linken Hand", fl.haende.size() == 1)
	var rel := _wo(li).affine_inverse() * fl.global_transform
	var kipp := Basis(Vector3(1, 0, 0), 1.95)
	var hoehe := kipp * Vector3(0, fl.mund_y, 0)
	var soll := Transform3D(kipp, gl.global_position + Vector3(0, 0.19, -0.018) - hoehe)
	await _fahren(li, soll * rel.affine_inverse(), 0.45)
	p._soll("Einschenken füllt das Glas", await _warte_auf(func() -> bool: return gl.menge > war + 0.04, 260), [gl.menge, fl.menge, fl.global_transform])
	p._soll("Nichts entsteht aus dem Nichts", absf((voll - fl.menge) - (gl.menge - war)) < 0.05, [voll - fl.menge, gl.menge - war])
	await _fahren(li, _wo(li).translated(Vector3(0, 0.1, -0.2)), 0.15)
	fl.zurueck()
	await _los(li)
	# Eis
	var k := _ding("eiskuebel")
	var e := g.d_oder_gabe(k, k.global_transform * Vector3(0, 0.12, 0))
	p._soll("Eiskübel gibt Eis", e != k and e.art == "eiswuerfel")
	e.global_position = gl.global_position + Vector3(0, 0.13, 0)
	e.sleeping = false
	p._soll("Eis fällt ins Glas", await _warte_auf(func() -> bool: return gl.eis.size() == 1, 150), e if is_instance_valid(e) else "")
	# Trinken
	await _nimm(r, gl)
	rel = _wo(r).affine_inverse() * gl.global_transform
	var blick: Basis = h.spieler.kamera.global_basis
	var kopf := Basis(Vector3.UP, h.spieler.kamera.global_rotation.y)
	kipp = kopf * Basis(Vector3.RIGHT, 1.65)
	soll = Transform3D(kipp, Lebendig.mund() - kipp * Vector3(0, gl.mund_y, 0) - blick.z * 0.035)
	var davor := gl.menge
	await _fahren(r, soll * rel.affine_inverse(), 0.5)
	p._soll("Trinken leert das Glas", await _warte_auf(func() -> bool: return gl.getrunken > davor * 0.5, 400), [gl.getrunken, gl.menge, davor])
	await _fahren(r, Transform3D(Basis.looking_at(Vector3(-1, -0.4, 0)), Vector3(-0.7, 1.1, -0.6)), 0.2)
	await _los(r)
	gl.zurueck()
	await _takt(3)
	# Ring ohne Untersetzer
	var ringe := Flecken.liste.nasse(1)
	gl._stand = {"ort": Vector3(-0.9, 0.75, 0.2), "seit": Time.get_ticks_msec() - 4000, "unter": false}
	gl.im_griff_neu(g.maus)
	p._soll("Ohne Untersetzer bleibt ein Ring", Flecken.liste.nasse(1) == ringe + 1)
	gl.zurueck()
	await _takt(2)


func _rauchen(r: Dictionary, li: Dictionary) -> void:
	h.spieler.setzen("chef")
	var s := _ding("schachtel")
	_hin(r, s.global_transform * Vector3(0, 0.075, 0))
	await _bild()
	await _bild()
	h.spieler.greifen.emit(r, true)
	await _takt(4)
	var z := g.hand_von(r).haelt as Zigarette
	p._soll("Zigarette aus der Schachtel", z != null, g.hand_von(r).haelt)
	if z == null:
		return
	await _fahren(r, Transform3D(Basis.looking_at(Vector3(-1, 0.1, 0)), Vector3(-0.72, 1.12, -0.35)), 0.3)
	var f := _ding("feuerzeug") as Feuerzeug
	await _nimm(li, f)
	p._soll("Feuerzeug in der Hand", f.haende.size() == 1)
	var rel := _wo(li).affine_inverse() * f.global_transform
	await _fahren(li, Transform3D(Basis(), z.spitze() - Feuerzeug.DOCHT - Vector3(0, 0.014, 0)) * rel.affine_inverse(), 0.3)
	for versuch in 6:
		_abzug(li, 1.0)
		if await _warte_auf(func() -> bool: return f.brennt, 40):
			break
		_abzug(li, 0.0)
		await _takt(12)
	p._soll("Feuerzeug brennt", f.brennt)
	p._soll("Zigarette angezündet", await _warte_auf(func() -> bool: return z.an, 220), z.spitze().distance_to(f.flamme()))
	_abzug(li, 0.0)
	await _warte_auf(func() -> bool: return not f.brennt, 30)
	p._soll("Flamme aus, wenn der Finger loslässt", not f.brennt)
	f.zurueck()
	await _los(li)
	# Zum Mund, ziehen, ausatmen
	var rest := z.rest
	rel = _wo(r).affine_inverse() * z.sicht()
	var y: Vector3 = -h.spieler.kamera.global_basis.z
	var x := y.cross(Vector3.UP).normalized()
	await _fahren(r, Transform3D(Basis(x, y, x.cross(y)), Lebendig.mund()) * rel.affine_inverse(), 0.3)
	p._soll("Zug: Glut wird heller", await _warte_auf(func() -> bool: return z.glut > 0.7 and z._zug > 0.8, 200), [z.glut, z._zug, z.sicht().origin.distance_to(Lebendig.mund())])
	await _fahren(r, Transform3D(Basis.looking_at(Vector3(-1, 0.1, 0)), Vector3(-0.75, 1.0, -0.6)), 0.25)
	p._soll("Zigarette wird kürzer", z.rest < rest - 0.001, [rest, z.rest])
	p._soll("Ausatmen macht Rauch", await _warte_auf(func() -> bool: return z.zuege == 1 and Dunst.luft.anzahl() > 6, 120), [z.zuege, Dunst.luft.anzahl()])
	# Am Mund loslassen: Sie bleibt dort, zieht von selbst und lässt sich wieder nehmen
	var am_mund := Transform3D(Basis(x, y, x.cross(y)), Lebendig.mund()) * rel.affine_inverse()
	await _fahren(r, am_mund, 0.3)
	await _los(r)
	p._soll("Am Mund losgelassen bleibt sie im Mund", z.im_mund and z.get_parent() == h.spieler.kamera and z.haende.is_empty(), [z.im_mund, z.get_parent()])
	await _fahren(r, Transform3D(Basis.looking_at(Vector3(-1, 0.1, 0)), Vector3(-0.75, 1.0, -0.6)), 0.2)
	var zuege := z.zuege
	z._paff = 0.0
	p._soll("Im Mund zieht man von selbst", await _warte_auf(func() -> bool: return z.zuege > zuege, 400), [z.zuege, z._paff])
	z.ausmachen(false)
	await _nimm(li, f)
	rel = _wo(li).affine_inverse() * f.global_transform
	await _fahren(li, Transform3D(Basis(), z.spitze() - Feuerzeug.DOCHT - Vector3(0, 0.040, 0)) * rel.affine_inverse(), 0.3)
	for versuch in 6:
		_abzug(li, 1.0)
		if await _warte_auf(func() -> bool: return f.brennt, 40):
			break
		_abzug(li, 0.0)
		await _takt(12)
	p._soll("Im Mund mit dem Feuerzeug angezündet", await _warte_auf(func() -> bool: return z.an, 220) and z.im_mund, z.spitze().distance_to(f.flamme()))
	_abzug(li, 0.0)
	f.zurueck()
	await _los(li)
	await _fahren(r, am_mund, 0.3)
	h.spieler.greifen.emit(r, true)
	await _takt(14)
	p._soll("Aus dem Mund wieder in die Hand", not z.im_mund and z.haende.size() == 1 and not z.freeze, [z.im_mund, z.haende.size()])
	# Abaschen und ausdrücken
	var a := _ding("aschenbecher")
	z.asche = 0.006
	rel = _wo(r).affine_inverse() * z.sicht()
	var unten := Basis(Vector3.RIGHT, PI * 0.86)
	await _fahren(r, Transform3D(unten, a.global_position + Vector3(0, 0.016, 0) - unten * Vector3(0, Zigarette.FILTER + z.rest, 0)) * rel.affine_inverse(), 0.35)
	p._soll("Asche fällt in den Aschenbecher, Zigarette brennt weiter", await _warte_auf(func() -> bool: return a.bild.get_children().any(func(k: Node) -> bool: return k.is_in_group("asche")), 30) and z.an, [z.asche, z.an])
	p._soll("Im Aschenbecher ausgedrückt", await _warte_auf(func() -> bool: return not z.an, 120), a.global_transform.affine_inverse() * z.spitze())
	await _los(r)
	await _takt(5)
	z.zurueck()


func _schalter(r: Dictionary) -> void:
	var s: Lichtschalter = l.schalter.chef
	var signale := []
	var merk := func(raum: String, a: float, b: float) -> void: signale.append([raum, a, b])
	l.licht_geschaltet.connect(merk)
	h.spieler.versetzen(Vector3(4.1, 0, 2.36), -PI / 2)
	await _bild()
	h.welt.licht("chef", 1.0, 1.0)
	var vor := s.global_transform
	for i in 2:
		var x := -0.027 if i == 0 else 0.027
		_tipp(r, vor * Vector3(x, 0, 0.10), -vor.basis.z)
		await p.get_tree().create_timer(0.3).timeout
		for t: float in [0.10, 0.05, 0.0, 0.0, 0.06, 0.12]:
			_tipp(r, vor * Vector3(x, 0, t), -vor.basis.z)
			await _bild()
			await _bild()
	p._soll("Schalter: Lampen wirklich aus", is_zero_approx(h.welt.schalter("chef").x), h.welt.schalter("chef"))
	p._soll("Schalter: Lichtlinien wirklich aus", is_zero_approx(h.welt.schalter("chef").y), h.welt.schalter("chef"))
	p._soll("Schalter wirkt auf die Dinge", Lager.stoff("chef", "ding").get_shader_parameter("schalter") == Vector2.ZERO, Lager.stoff("chef", "ding").get_shader_parameter("schalter"))
	p._soll("Schalter meldet Raum und Werte", signale.size() == 2 and signale[1] == ["chef", 0.0, 0.0], signale)
	# Zeigen und Abzug
	for i in 2:
		_hin(r, vor * Vector3(-0.027 if i == 0 else 0.027, 0, 1.0), -vor.basis.z)
		await _bild()
		await _bild()
		_abzug(r, 1.0)
		await _bild()
		await _bild()
		_abzug(r, 0.0)
		await _bild()
		await _bild()
	p._soll("Zeigen und Abzug schaltet wieder ein", h.welt.schalter("chef").is_equal_approx(Vector2.ONE), h.welt.schalter("chef"))
	# Dimmen durch Ziehen
	_tipp(r, vor * Vector3(-0.027, 0.03, 0.05), -vor.basis.z)
	await p.get_tree().create_timer(0.3).timeout
	_tipp(r, vor * Vector3(-0.027, 0.03, 0.0), -vor.basis.z)
	await _bild()
	await _bild()
	for y: float in [0.02, 0.0, -0.02, -0.04, -0.045]:
		_tipp(r, vor * Vector3(-0.027, y, 0.0), -vor.basis.z)
		await _bild()
		await _bild()
	var gedimmt: float = h.welt.schalter("chef").x
	_hin(r, vor * Vector3(-0.027, 0, 0.3), -vor.basis.z)
	await _bild()
	p._soll("Ziehen dimmt", gedimmt < 0.85 and gedimmt > 0.0, gedimmt)
	h.welt.licht("chef", 1.0, 1.0)
	l.licht_geschaltet.disconnect(merk)
	var la := l.lampe
	la.schalten()
	p._soll("Tischlampe aus", not la.an and not la._schein.visible)
	la.schalten()
	h.spieler.setzen("chef")


## Am Bildschirm: nehmen mit E, benutzen mit Klick, werfen mit F, trinken mit T
func _maus() -> void:
	h.spieler.setzen("chef")
	await _bild()
	var k: Camera3D = h.spieler.kamera
	var d := _ding("ente")
	d.zurueck()
	k.look_at(d.global_position + Vector3(0, 0.04, 0))
	await _bild()
	var mitte := k.unproject_position(d.global_position + Vector3(0, 0.04, 0))
	h.spieler._maus = mitte
	await _bild()
	var taste := func(c: Key) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = c
		e.pressed = true
		g._unhandled_input(e)
	taste.call(KEY_E)
	p._soll("Maus: E holt das Ding", await _warte_auf(func() -> bool: return g.maus.haelt == d, 200), g.maus.haelt)
	await _takt(20)
	p._soll("Maus: Ding schwebt vor der Kamera", d.griffpunkt(Vector3.ZERO).distance_to(g.maus.lage.origin) < 0.06, d.global_position)
	taste.call(KEY_F)
	await _takt(6)
	p._soll("Maus: F wirft", g.maus.haelt == null and d.linear_velocity.length() > 2.0, d.linear_velocity)
	d.zurueck()
	var gl := _ding("tumbler") as Gefaess
	gl.zurueck()
	await _takt(3)
	g.maus.weite = 0.6
	gl.nehmen(g.maus)
	g.maus.zum_mund = 1.0
	var war := gl.getrunken
	for i in 160:
		g.maus.zum_mund = 1.0
		await _bild()
		if gl.getrunken > war + 0.02:
			break
	p._soll("Maus: am Mund wird getrunken", gl.getrunken > war + 0.02, [gl.getrunken, gl.menge])
	g.oeffnen(g.maus, false)
	gl.zurueck()
	h.spieler.setzen("chef")


func _kleines(r: Dictionary) -> void:
	l.pendel.anstossen(0, 0.7)
	p._soll("Kugelpendel klackert", await _warte_auf(func() -> bool: return l.pendel.klicks >= 3, 300), l.pendel.klicks)
	var w := _ding("w20")
	w.global_position = Vector3(-2.4, 1.0, 2.2)
	w.reset_physics_interpolation()
	w._geworfen = Time.get_ticks_msec()
	w.sleeping = false
	w.angular_velocity = Vector3(4, 2, 5)
	p._soll("Zwanzigflächer zeigt eine Zahl", await _warte_auf(func() -> bool: return w.has_meta("zahl"), 900) and int(w.get_meta("zahl")) in range(1, 21))
	var b := _ding("papierball") as Spielereien.Papierball
	var k := _ding("papierkorb")
	var vorher := Spielereien.Papierball.im_korb
	b._von = k.global_position + Vector3(2, 1, 0)
	b.global_position = k.global_position + Vector3(0.02, 0.6, 0.01)
	b.reset_physics_interpolation()
	b.sleeping = false
	p._soll("Papierkorb zählt", await _warte_auf(func() -> bool: return Spielereien.Papierball.im_korb == vorher + 1, 700), b.global_position - k.global_position)
	# Schwere Dinge
	var kg := Lebendig.neues_ding("hantel_12", "chef")
	kg.fluechtig = true
	kg.hinstellen(Transform3D(Basis(), Vector3(-2.6, 0.075, 1.4)), false)
	await _takt(60)
	p._soll("Hantel liegt ruhig", kg.linear_velocity.length() < 0.05, kg.linear_velocity)
	await _nimm(r, kg)
	p._soll("Hantel gegriffen", kg.haende.size() == 1, kg.global_position)
	var von := kg.global_position.y
	var t0 := _wo(r)
	_lage(r, t0.translated(Vector3(0, 0.5, 0)))
	await _takt(4)
	var frueh := kg.global_position.y - von
	await _takt(110)
	p._soll("Schweres hinkt hinterher und kommt doch", frueh < 0.35 and kg.global_position.y - von > 0.40, [frueh, kg.global_position.y - von])
	await _los(r)
	kg.queue_free()
	var lh := Lebendig.neues_ding("langhantel", "chef")
	lh.fluechtig = true
	lh.hinstellen(Transform3D(Basis(), Vector3(-2.7, 0.21, 2.2)), false)
	await _takt(30)
	await _nimm(r, lh, Vector3(-1, -1.19, 0))
	_lage(r, _wo(r).translated(Vector3(0, 0.5, 0)))
	await _takt(40)
	p._soll("Langhantel ist einer Hand zu schwer", lh.global_position.y < 0.45, lh.global_position.y)
	await _los(r)
	lh.queue_free()
	await _bild()
	# Boxsack
	var bs := Boxsack.new("chef", g)
	bs.position = Vector3(-2.7, 3.15, 1.9)
	l._raum.chef.add_child(bs)
	await _bild()
	_hin(r, Vector3(-2.7, 1.5, 1.9) + Vector3(0.6, 0, 0))
	for i in 4:
		await _bild()
	await _fahren(r, Transform3D(Basis.looking_at(Vector3(-1, 0, 0)), Vector3(-2.7 + 0.10, 1.5, 1.9)), 0.12)
	await _takt(6)
	p._soll("Boxsack zählt den Schlag", bs.treffer == 1 and bs.letzte > 60, [bs.treffer, bs.letzte])
	p._soll("Boxsack schwingt weg", bs._w.x < -0.01, bs._w)
	bs.queue_free()


func _roboter() -> void:
	var r := l.roboter
	for s in l.scherben.liegende():
		l.scherben.weg(s)
	r._unerreichbar.clear()
	var t := _ding("tasse")
	t.global_position = Vector3(-2.6, 0.4, 0.6)
	await _takt(2)
	t.zerbrechen(t.global_position)
	await _takt(100)
	var n := l.scherben.liegende().size()
	for s in l.scherben.liegende():
		s.alter = 3.0
	h.spieler.versetzen(Vector3(-3.4, 0, 2.2), 0)
	for i in 900:                         # noch auf dem Heimweg von vorhin?
		if r.zustand != Putzroboter.HEIM:
			break
		r._process(0.05)
		await _takt(1)
	r._pause = 0
	p._soll("Putzroboter fährt los", await _warte_auf(func() -> bool: return r.zustand == Putzroboter.FAEHRT, 600), r.zustand)
	var eng := []
	var fertig := false
	for i in 1500:
		await p.get_tree().physics_frame
		for k in 3:                      # Zeitraffer
			r._process(0.05)
		for s in l.scherben.liegende():
			s.alter = minf(s.alter, 8.0)
		var o := Vector2(r.global_position.x, r.global_position.z)
		if r.zustand == Putzroboter.FAEHRT and not Grundriss.frei(o, 0.10) and o.distance_to(Vector2(-4.6, 0.55)) > 0.5:
			eng.append([o, Grundriss.platz(o)])
		if l.scherben.liegende().size() == 0:
			fertig = true
			break
	p._soll("Putzroboter räumt die Scherben weg", fertig, [n, l.scherben.liegende().size(), r.global_position, r.zustand])
	p._soll("Putzroboter fährt um Möbel herum", eng.is_empty(), eng.slice(0, 8))
	t.zurueck()


# ------------------------------------------------------------------ Flipper
func _bot(f: FlipperFeld, z: RandomNumberGenerator) -> void:
	for i in 2:
		var s := f._dp[i]
		f.hebel[i] = f.kugeln.any(func(q: FlipperFeld.Kugel) -> bool: return q.bahn < 0 and q.p.y < 0.185 and q.p.y > 0.09 and absf(q.p.x - s.x) < 0.085 and absf(q.p.x - s.x) > z.randf_range(0.02, 0.075) and q.v.y < 0.1) or (f.hebel[i] and z.randf() < 0.85)


func _flipper_physik() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/flipper.json"))
	var z := RandomNumberGenerator.new()
	z.seed = 11
	var raus := 0
	var hoch := 0
	var lang := 0.0
	var weg := 0
	var fest := 0.0
	var ziele := {}
	# Viele Kugeln mit Höchsttempo in alle Richtungen
	for n in 70:
		var f := FlipperFeld.new(plan)
		f._zufall.seed = n
		var k := f.neue_kugel()
		k.p = Vector2(z.randf_range(0.10, 0.40), z.randf_range(0.36, 0.48))
		k.v = Vector2.from_angle(z.randf() * TAU) * FlipperFeld.VMAX
		f.ereignis.connect(func(a: String, id: String, _k: FlipperFeld.Kugel, _w: float) -> void:
			ziele[a + id] = true
			if a == "aufzug":
				f.aufzug_fahren())
		var t := 0.0
		var ruhe := 0.0
		var alt := k.p
		while f.kugeln.size() and t < 90.0:
			f.lauf(1.0 / 60)
			t += 1.0 / 60
			_bot(f, z)
			if k.p.x < 0.009 or k.p.x > 0.511 or k.p.y > 1.036 or not k.p.is_finite():
				weg += 1
			if k.p.distance_to(alt) > 0.02 or k.gefangen:
				alt = k.p
				ruhe = 0
			else:
				ruhe += 1.0 / 60
				fest = maxf(fest, ruhe)
			if f.in_bahn(k) and k.v.length() < 0.02:
				f.abschuss(0.8)
		lang += t
		if f.kugeln.is_empty():
			raus += 1
	p._soll("Flipper: keine Kugel verlässt das Feld", weg == 0, weg)
	p._soll("Flipper: jede Kugel geht irgendwann aus", raus >= 66, raus)
	p._soll("Flipper: keine Kugel hängt länger als 9 s", fest < 9.0, fest)
	for q: String in ["bumperbumper0", "bumperbumper1", "bumperbumper2", "schleuderschleuder_l", "schleuderschleuder_r", "zielzug0", "zielzug1", "zielzug2", "zielz4", "zielz2", "aufzug", "ramperampe", "sensordrehkreuz", "sensorumlauf_r", "sensorgasse0", "sensorgasse1", "sensorgasse2", "sensorinnen_l", "sensorinnen_r", "sensoraussen_l", "sensoraussen_r"]:
		if not ziele.has(q):
			p._soll("Flipper: %s wird erreicht" % q, false, ziele.keys())
	# Schüsse vom Flipper: rollende Kugel, verschiedene Zeitpunkte
	var orte := {}
	for seite in 2:
		for i in 26:
			var f := FlipperFeld.new(plan)
			f._zufall.seed = i
			var k := f.neue_kugel()
			var x := 0.069 if seite == 0 else 2 * float(plan.mitte) - 0.069
			k.p = Vector2(x, 0.30)
			k.v = Vector2(0, -0.35)
			f.ereignis.connect(func(a: String, id: String, _k: FlipperFeld.Kugel, _w: float) -> void: orte[a + id] = true)
			var oben := 0.0
			var schlag := 0.40 + i * 0.013
			var t := 0.0
			while t < 2.6 and f.kugeln.size():
				f.lauf(1.0 / 90)
				t += 1.0 / 90
				f.hebel[seite] = t > schlag and t < schlag + 0.25
				if t > schlag:
					oben = maxf(oben, k.p.y)
			if oben > 0.6:
				hoch += 1
	p._soll("Flipper: Schüsse erreichen das obere Feld", hoch >= 18, hoch)
	p._soll("Flipper: Rampe und Aufzug sind anspielbar", orte.has("ramperampe") and orte.has("aufzug"), orte.keys())
	# Kolben: zu schwach kommt zurück, stark kommt heraus
	for w: Array in [[0.15, false], [0.75, true], [1.0, true]]:
		var f := FlipperFeld.new(plan)
		var k := f.neue_kugel()
		f.abschuss(w[0])
		for i in 150:
			f.lauf(1.0 / 60)
		p._soll("Flipper: Kolben %d %%" % int(w[0] * 100), f.in_bahn(k) != w[1] or f.kugeln.is_empty(), k.p)
	print("        Flipper: %.1f s je Kugel" % (lang / 70))


func _flipper(r: Dictionary, li: Dictionary) -> void:
	var f := l.flipper
	h.spieler.setzen("flipper")
	await _bild()
	p._soll("Flipper ist aus: dunkel und still", not f.an and f._stoff.get_shader_parameter("an") == 0.0 and not f.anzeige.an)
	var knopf := f.global_transform * Vector3(-0.215, 0.755, Flipper.FRONT + 0.014)
	_tipp(r, knopf + f.global_basis.z * 0.1, -f.global_basis.z)
	await p.get_tree().create_timer(0.3).timeout
	for t: float in [0.10, 0.04, 0.0, 0.0, 0.1]:
		_tipp(r, knopf + f.global_basis.z * t, -f.global_basis.z)
		await _bild()
		await _bild()
	p._soll("Knopf schaltet ein", f.an)
	await _warte_auf(func() -> bool: return f.schau < 0, 400)
	p._soll("Lichter an", float(f._stoff.get_shader_parameter("an")) > 0.9, f._stoff.get_shader_parameter("an"))
	f.starten()
	p._soll("Spiel läuft", f.regeln.zustand == FlipperRegeln.SPIEL and f.feld.kugeln.size() == 1)
	# Hände an die Seiten, Abzüge schlagen die Flipper
	_hin(li, f.global_transform * Vector3(-0.36, 0.86, 0.55), -f.global_basis.z)
	_hin(r, f.global_transform * Vector3(0.36, 0.86, 0.55), -f.global_basis.z)
	await _bild()
	_abzug(li, 1.0)
	await _takt(8)
	p._soll("Linker Abzug: linker Flipper", f.feld.winkel[0] > 20 and f.feld.winkel[1] < 0, f.feld.winkel)
	_abzug(li, 0.0)
	_abzug(r, 1.0)
	await _takt(10)
	p._soll("Rechter Abzug: rechter Flipper", f.feld.winkel[1] > 20 and f.feld.winkel[0] < 0, f.feld.winkel)
	_abzug(r, 0.0)
	# Kolben von Hand ziehen
	var griff := f.global_transform * Vector3(0.236, 0.835, Flipper.FRONT + 0.075)
	_hin(r, griff, -f.global_basis.z)
	await _bild()
	await _bild()
	h.spieler.greifen.emit(r, true)
	await _bild()
	p._soll("Kolben gegriffen", g.hand_von(r).griff == f)
	await _fahren(r, _wo(r).translated(f.global_basis.z * 0.075), 0.25)
	p._soll("Kolben gezogen", f.feld.kolben > 0.8, f.feld.kolben)
	await _los(r)
	p._soll("Kugel fliegt los", await _warte_auf(func() -> bool: return f.feld.kugeln.size() > 0 and not f.feld.in_bahn(f.feld.kugeln[0]), 200), f.feld.kugeln.map(func(k: FlipperFeld.Kugel) -> Vector2: return k.p))
	p._soll("Punkte zählen", await _warte_auf(func() -> bool: return f.regeln.punkte > 0, 900), f.regeln.punkte)
	# Stoßen bis zum Tilt
	var warn := 0
	for i in 40:
		f._stoss_ab = 0
		f._stossen(Vector2(0.3, 0.1))
		warn = maxi(warn, f.regeln.warnungen)
		if f.regeln.tilt:
			break
	p._soll("Zu viel Stoßen: Tilt", f.regeln.tilt and warn == 3, warn)
	f.regeln.tilt = false
	# Ganzes Spiel im Schnelldurchlauf mit allen Regeln
	h.spieler.setzen("chef")
	await _bild()
	f.set_process(false)
	var z := RandomNumberGenerator.new()
	z.seed = 3
	var hoechste := 0
	var viele := 0
	for spiel in 6:
		f.regeln.ausschalten()
		f.regeln.einschalten()
		f.regeln.start()
		var t := 0.0
		while f.regeln.zustand == FlipperRegeln.SPIEL and t < 900:
			f.regeln.lauf(1.0 / 60)
			f.feld.lauf(1.0 / 60)
			t += 1.0 / 60
			_bot(f.feld, z)
			if f.feld.wartet() and f.feld.wartet().v.length() < 0.02:
				f.feld.abschuss(z.randf_range(0.6, 1.0))
			hoechste = maxi(hoechste, f.regeln.etage + 8 * (f.regeln.runde - 1))
			viele = maxi(viele, f.feld.kugeln.size())
		if f.regeln.zustand != FlipperRegeln.ENDE:
			p._soll("Flipperspiel endet", false, [t, f.feld.kugeln.map(func(k: FlipperFeld.Kugel) -> Array: return [k.p, k.v, k.bahn, k.gefangen])])
	p._soll("Flipper: Spiele enden mit Punkten", f.regeln.punkte > 1000, f.regeln.punkte)
	p._soll("Flipper: Aufzug fährt höher", hoechste >= 1, hoechste)
	f.regeln.ausschalten()
	f.regeln.einschalten()
	f.regeln.start()
	f.regeln._mehrkugel(3, "Probe")
	for i in 600:
		f.regeln.lauf(1.0 / 60)
		f.feld.lauf(1.0 / 60)
		viele = maxi(viele, f.feld.kugeln.size())
	p._soll("Flipper: Mehrkugel", viele >= 3, viele)
	var liste: Array = Einst.hole("flipper_liste")
	p._soll("Flipper: Bestenliste gespeichert und sortiert", liste.size() >= 3 and int(liste[0][0]) >= int(liste[1][0]), liste)
	f.set_process(true)
	f.schalten(false)
	await _bild()
	p._soll("Flipper wieder dunkel", f._stoff.get_shader_parameter("an") == 0.0 and f.feld.kugeln.is_empty())


## Alle Räume: aufgebaut, nur sichtbare rechnen, Geräte arbeiten
func _raeume(r: Dictionary) -> void:
	var x := l
	var bau := 0
	while x._bau.values().any(func(b: Array) -> bool: return not b.is_empty()) and bau < 3000:
		bau += 1
		await _bild()
	p._soll("Alle Räume bauen sich auf", bau < 3000, x._bau)
	var n := {}
	for d in Ding.alle:
		n[d.heim_raum] = n.get(d.heim_raum, 0) + 1
	p._soll("Jeder Raum hat seine Dinge", n.get("gym", 0) >= 20 and n.get("kantine", 0) >= 30 and n.get("team_ost", 0) >= 10 and n.get("treff", 0) >= 8 and n.get("chef2", 0) >= 10, n)
	p._soll("Schalter in jedem Raum", x.schalter.size() == Lebendig.RAEUME.size(), x.schalter.keys())
	for raum: String in ["gym", "team_ost", "leiter", "treff", "chef2", "kantine"]:
		h.spieler.setzen(raum)
		await _bild()
		h.welt.sicht(Vector2(h.spieler.kamera.global_position.x, h.spieler.kamera.global_position.z))
		await _takt(150)
		var weg := Ding.alle.filter(func(d: Ding) -> bool: return d.heim_raum == raum and (d.kaputt or d.global_position.distance_to(d.heim.origin) > 0.06)).map(func(d: Ding) -> String: return "%s %s -> %s" % [d.art, d.heim.origin, d.global_position])
		p._soll("Alles steht fest: " + raum, x.ist_aktiv(raum) and weg.is_empty(), weg)
		var wach := Ding.alle.filter(func(d: Ding) -> bool: return d.heim_raum == raum and not d.sleeping).size()
		p._soll("Alles schläft: " + raum, wach <= 1, wach)
	# Kaffee
	var k := x.kaffee
	var t: Gefaess
	for d in Gefaess.gefaesse:
		if d.art == "tasse" and d.global_position.distance_to(k.global_transform * Vector3(0.11, 0, 0)) < 0.05:
			t = d
	p._soll("Tasse steht unter dem Auslauf", t != null)
	if t:
		k.start()
		await _warte_auf(func() -> bool: return k.laeuft <= 0, 1200)
		p._soll("Kaffee läuft in die Tasse", t.menge > 0.12 and t.stoff.name == "Kaffee" and t.heiss > 0, [t.menge, t.stoff])
	x.snack.waehlen(Vector3(0, -0.5, 0))
	p._soll("Snackautomat wirft etwas aus", await _warte_auf(func() -> bool: return x.snack.ausgegeben == 1, 400))
	h.spieler.setzen("wc")
	await _bild()
	h.welt.sicht(Vector2(h.spieler.kamera.global_position.x, h.spieler.kamera.global_position.z))
	var hahn: Wasser.Hahn = x._raum.wc.get_node("Hahn")
	hahn.schalten(true, true)
	await _takt(5)
	p._soll("Wasserhahn läuft", hahn.an and hahn._strahl.visible)
	hahn.schalten(false)
	var sp: Wasser.Spuelung = x._raum.wc.get_node("Spuelung")
	sp.spuelen()
	p._soll("Spülung", sp.spuelt > 3)
	# Spielautomat mit Stick
	h.spieler.setzen("kantine")
	await _bild()
	h.welt.sicht(Vector2(h.spieler.kamera.global_position.x, h.spieler.kamera.global_position.z))
	h.spieler.versetzen(Vector3(x.automat.global_position.x, 0, x.automat.global_position.z) + x.automat.global_basis.z * 0.65, 0)
	await _bild()
	_hin(r, h.spieler.kamera.global_position + Vector3(0, -0.4, 0.2), Vector3(0, -1, 0.1))
	await _bild()
	_abzug(r, 1.0)
	await _bild()
	await _bild()
	_abzug(r, 0.0)
	p._soll("Spielautomat startet mit dem Abzug", x.automat.app._laeuft and h.spieler.stick_belegt[0])
	_stick(r, Vector2(0, 1))
	await _takt(30)
	p._soll("Stick lenkt die Schlange", Vector2.from_angle(x.automat.app._winkel).y < -0.7, x.automat.app._winkel)
	_stick(r, Vector2.ZERO)
	h.spieler.setzen("chef")
	await _warte_auf(func() -> bool: return not h.spieler.stick_belegt[0] and not x.automat.app._laeuft, 90)
	p._soll("Weggehen gibt die Sticks frei", not h.spieler.stick_belegt[0] and not x.automat.app._laeuft, [h.spieler.stick_belegt, x.automat.app._laeuft])
	# Stilllegen
	await _takt(80)
	h.welt.sicht(Vector2(h.spieler.kamera.global_position.x, h.spieler.kamera.global_position.z))
	await _takt(2)
	var laeuft := []
	var still := 0
	for raum: String in Lebendig.RAEUME:
		if h.welt.zeigt(raum):
			continue
		still += 1
		for c in x._raum[raum].find_children("*", "", true, false):
			if c.can_process() or c is Node3D and c.is_visible_in_tree() or c is RigidBody3D and PhysicsServer3D.body_get_space(c.get_rid()).is_valid():
				laeuft.append(c)
	p._soll("Unsichtbare Räume rechnen nicht", still >= 6 and laeuft.is_empty(), [still, laeuft.slice(0, 6)])
