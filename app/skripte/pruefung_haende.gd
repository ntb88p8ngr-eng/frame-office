class_name PruefungHaende
extends RefCounted
## Prüft die sichtbaren Hände: Haltung aus den Werten des Controllers, Finger am gegriffenen Ding, Antippen mit der Kuppe.

var d: PruefungDinge
var p: Node


func _init(d_: PruefungDinge) -> void:
	d = d_
	p = d_.p


func _ein(q: Dictionary, werte: Dictionary) -> void:
	var t: XRControllerTracker = d._t[q.ziel.tracker]
	for n: String in ["trigger", "grip"]:
		t.set_input(n, float(werte.get(n, 0.0)))
	for n: String in ["trigger_touch", "primary_touch", "thumb_touch"]:
		t.set_input(n, werte.get(n, false))


func _warten(s: float) -> void:
	await p.get_tree().create_timer(s).timeout


func lauf(r: Dictionary, li: Dictionary) -> void:
	await _haltungen(r)
	await _gelenke()
	await _am_ding(r)
	await _am_ding(li)
	await _zigarette(r)
	await _tippen(r)


func _haltungen(q: Dictionary) -> void:
	var m: HandModell = q.modell
	d._hin(q, Vector3(-0.6, 1.4, -0.3))
	_ein(q, {})
	await _warten(0.5)
	p._soll("Ruhende Hand ist locker gebeugt", m.visible and m.ist[5] > 30 and m.ist[5] < 45 and m.ist[1] > 20 and m.ist[1] < 40, m.ist)
	_ein(q, {"trigger": 1.0, "grip": 0.5, "trigger_touch": true, "primary_touch": true})
	await _warten(0.5)
	var halb := m.ist[5]
	_ein(q, {"trigger": 1.0, "grip": 1.0, "trigger_touch": true, "primary_touch": true})
	var groesst := 0.0
	var vor := m.ist.duplicate()
	for i in 40:
		await d._bild()
		for k in 21:
			groesst = maxf(groesst, absf(m.ist[k] - vor[k]) / maxf(p.get_process_delta_time(), 0.001))
		vor = m.ist.duplicate()
	await _warten(0.2)
	p._soll("Faust aus Greiftaste und Abzug", m.ist[1] > 85 and m.ist[5] > 90 and m.ist[13] > 85, m.ist)
	p._soll("Greiftaste schließt stufenlos", halb > 40 and halb < 85, halb)
	p._soll("Finger bewegen sich weich", groesst < 1400.0, groesst)
	_ein(q, {"grip": 1.0, "primary_touch": true})
	await _warten(0.5)
	p._soll("Finger vom Abzug: Zeigen", m.ist[1] < 15 and m.ist[5] > 85, m.ist)
	var s := (m.global_transform.basis.orthonormalized() * Vector3(0, -1, 0)).dot((m.spitze() - m.global_position).normalized())
	p._soll("Kuppe liegt vorn", s > 0.6 and m.spitze().distance_to(m.global_position) > 0.09, [s, m.spitze().distance_to(m.global_position)])
	_ein(q, {"trigger": 1.0, "grip": 1.0, "trigger_touch": true})
	await _warten(0.5)
	p._soll("Daumen hoch", m.ist[16] < 5 and m.ist[17] < 12 and m.ist[1] > 80, m.ist)
	await _warten(1.2)
	var a := m.ist.duplicate()
	await _warten(0.3)
	p._soll("Ruhige Hand zittert nicht", a == m.ist)
	_ein(q, {})
	await _warten(0.4)


## Winkel aus nachgestellten Gelenken des Hand-Trackings
func _gelenke() -> void:
	var t := XRHandTracker.new()
	t.set_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM, Transform3D(Basis(), Vector3(0, 0, 0.02)))
	var soll: Array[float] = [35, 50, 20]
	for f in 4:
		var o := Vector3(f * 0.02 - 0.03, 0, 0.05)
		var w := 0.0
		var lang: Array[float] = [0.06, 0.045, 0.027, 0.02]
		var erstes: int = [XRHandTracker.HAND_JOINT_INDEX_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_MIDDLE_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_RING_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_PINKY_FINGER_METACARPAL][f]
		for k in 5:
			t.set_hand_joint_transform(erstes + k, Transform3D(Basis(), o))
			if k < 4:
				if k > 0:
					w += deg_to_rad(soll[k - 1])
				o += Vector3(0, -sin(w), -cos(w)) * lang[k]
	var h := PackedFloat32Array(HandHaltung.HALTUNGEN.offen)
	HandHaltung.aus_tracker(t, h)
	p._soll("Gelenke des Hand-Trackings", absf(h[0] - 35) < 1 and absf(h[1] - 50) < 1 and absf(h[2] - 20) < 1 and absf(h[13] - 50) < 1, h)


## Finger liegen am Ding an und stecken nicht darin
func _am_ding(q: Dictionary) -> void:
	var m: HandModell = q.modell
	var hand := d.g.hand_von(q)
	var laengste := 0
	for art: String in ["tasse", "tumbler", "dose", "papierball", "buch", "feuerzeug", "hantel_6", "kugelhantel_8", "riegel", "eiswuerfel"]:
		var x: Ding = Lebendig.neues_ding(art, "chef")
		x.fluechtig = true
		var ort := Vector3(-0.55, 1.35, -0.3)
		x.global_transform = Transform3D(Basis(), ort - (x.info.g as Vector3))
		x.reset_physics_interpolation()
		d._hin(q, ort + Vector3(0.02, 0.01, 0.0))
		await d._bild()
		await d._bild()
		hand.lesen(0.01)
		x.nehmen(hand)
		_ein(q, {"grip": 1.0})
		if m._form:
			var f := Griffform.new(m, x, x._griff_soll, q.modell.links)
			var t0 := Time.get_ticks_usec()
			f.schritt()
			laengste = maxi(laengste, Time.get_ticks_usec() - t0)
		await _warten(0.55)
		var um := x.sicht().affine_inverse() * m.global_transform
		var tief := 0.0
		var beruehrt := 0
		var liste: PackedStringArray = []
		for f in 5:
			var pp := m.finger(f, m.ist)
			var nah := INF
			var wo := -1
			for g in range(1 if f == 4 else 0, 3):
				for z: float in [0.5, 1.0]:
					var n := Griffform.abstand(x, um * pp[g].lerp(pp[g + 1], z)) - (Griffform.DAUMEN_DICKE[g] if f == 4 else Griffform.DICKE[g])
					if n < nah:
						nah = n
						wo = g
			liste.append("%d:%.4f" % [wo, nah])
			tief = minf(tief, nah)
			if nah < 0.004:
				beruehrt += 1
		var viele := 2 if Griffform.ist_klein(x) or x is Feuerzeug else 3
		p._soll("%s in der %s Hand" % [art, "linken" if hand.links else "rechten"], x.haende.size() == 1 and tief > -0.003 and beruehrt >= viele, "tief %.4f berührt %d, je Finger Glied:Abstand %s" % [tief, beruehrt, " ".join(liste)])
		d.h.spieler.greifen.emit(q, false)
		x.loslassen(hand, false)
		_ein(q, {})
		x.queue_free()
		await d._bild()
	p._soll("Ein Finger schließt schnell genug", laengste < 6000, laengste)


func _zigarette(q: Dictionary) -> void:
	var m: HandModell = q.modell
	var hand := d.g.hand_von(q)
	var x: Ding = Lebendig.neues_ding("zigarette", "chef")
	x.fluechtig = true
	x.global_position = Vector3(-0.55, 1.35, -0.3)
	d._hin(q, x.global_position)
	await d._bild()
	await d._bild()
	hand.lesen(0.01)
	x.nehmen(hand)
	await _warten(0.5)
	var um := m.global_transform.affine_inverse() * x.sicht()
	var a := m.finger(0, m.ist)
	var b := m.finger(1, m.ist)
	var ab := INF
	var ab2 := INF
	for i in 12:
		var s: Vector3 = um * Vector3(0, i * 0.007, 0)
		for k in 9:
			ab = minf(ab, s.distance_to(a[1].lerp(a[2], k / 8.0)))
			ab2 = minf(ab2, s.distance_to(b[1].lerp(b[2], k / 8.0)))
	p._soll("Zigarette zwischen Zeige- und Mittelfinger", absf(ab - 0.0122) < 0.004 and absf(ab2 - 0.0122) < 0.004, [ab, ab2])
	x.loslassen(hand, false)
	x.queue_free()
	await d._bild()


## Schalter mit der Fingerkuppe drücken
func _tippen(q: Dictionary) -> void:
	var m: HandModell = q.modell
	var hand := d.g.hand_von(q)
	var gedrueckt := [0]
	var halter := Node3D.new()
	d.h.add_child(halter)
	halter.global_position = Vector3(-0.55, 1.4, -0.3)
	Taster.neu(halter, Vector3.ZERO, Vector3(0.05, 0.05, 0.02), func(_h: Hand, _p: Vector3) -> void: gedrueckt[0] += 1)
	_ein(q, {"trigger_touch": true, "primary_touch": true})
	var start := Transform3D(Basis.looking_at(Vector3(0, 0, -1)), Vector3(-0.55, 1.42, 0.0))
	d._lage(q, start)
	await d._bild()
	await d._bild()
	d._lage(q, start.translated(Vector3(-0.55, 1.4, -0.22) - m.spitze(true)))
	await _warten(0.4)
	p._soll("Vor einem Schalter streckt sich der Finger", hand.tippt and m.ist[1] < 14, m.ist[1])
	await d._fahren(q, start.translated(Vector3(-0.55, 1.4, -0.292) - m.spitze(true) + (d._wo(q).origin - start.origin)), 0.25)
	await _warten(0.1)
	p._soll("Fingerkuppe drückt den Schalter", gedrueckt[0] == 1, gedrueckt)
	halter.queue_free()
	_ein(q, {})
	d._lage(q, start)
	await d._bild()
