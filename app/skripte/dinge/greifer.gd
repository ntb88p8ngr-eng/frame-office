class_name Greifer
extends Node3D
## Verbindet die Hände mit Dingen, Griffen und Tastern. Am Bildschirm ist die Maus die Hand.
##
## VR:         Greiftaste nah am Ding oder darauf zeigend, Abzug benutzt das Gehaltene, Abzug auf Schaltern drückt.
## Bildschirm: E nimmt und legt ab, mittlere Maustaste halten und werfen, F wirft weit, Linksklick benutzt oder drückt,
##             Mausrad holt näher, Q halten kippt, T führt zum Mund.

const NAH := 0.10
const FERN := 5.0

var spieler: Spieler
var haupt: Node3D
var haende: Array[Hand] = []
var maus: Hand
var griffe: Array[Object] = []       ## Dinge mit griffweite(p) -> float, packen(h), fuehren(h, dt), lassen(h), griffstrahl(von, nach) -> float
var _hell := {}
var _bild := 0
var _faust: Array[AnimatableBody3D] = []
var _mitte := false
var _letzter_kopf := Vector3.ZERO


func _init(haupt_: Node3D) -> void:
	haupt = haupt_
	spieler = haupt.spieler
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	if spieler.vr:
		for h: Dictionary in spieler._haende:
			hinzu(h)
	else:
		maus = Hand.new()
		maus.maus = true
		maus.da = true
		haende.append(maus)
	spieler.greifen.connect(_greifen)


## Hand aus einem Eintrag des Spielers anlegen
func hinzu(q: Dictionary) -> Hand:
	var h := Hand.new()
	h.quelle = q
	h.links = String(q.ziel.tracker) == "left_hand"
	haende.append(h)
	var f := AnimatableBody3D.new()    # Faust: stößt an, was im Weg liegt
	f.collision_layer = 0
	f.collision_mask = 0
	f.sync_to_physics = false
	var c := CollisionShape3D.new()
	c.shape = SphereShape3D.new()
	c.shape.radius = 0.045
	f.add_child(c)
	add_child(f)
	f.set_meta("hand", h)
	_faust.append(f)
	return h


func hand_von(q: Dictionary) -> Hand:
	for h in haende:
		if h.quelle.get("ziel") == q.ziel:
			return h
	return hinzu(q)


func _greifen(q: Dictionary, an: bool) -> void:
	var h := hand_von(q)
	if an and haupt._gehalten.has(q.ziel.get_instance_id()):
		return                          # hält schon ein schwebendes Fenster
	h.greift = an
	if an:
		h.lesen(0.011)
		zugreifen(h)
	else:
		oeffnen(h)


# ------------------------------------------------------------------ Greifen
## Was würde diese Hand nehmen? {"ding" | "griff", "abstand", "fern", "punkt"}
func suche(h: Hand) -> Dictionary:
	var ort := h.lage.origin
	var best := {}
	var weit := NAH + 0.06
	if not h.maus:
		for g in griffe:
			if not is_instance_valid(g):
				continue
			var d: float = g.griffweite(ort)
			if d < 0.13 and d < weit:
				weit = d
				best = {"griff": g, "abstand": d, "fern": false}
		var z := Zigarette.mundstueck
		if is_instance_valid(z) and z != h.haelt and z.greifbar(h) and z.mitte().distance_to(ort) * 0.5 < weit:
			weit = z.mitte().distance_to(ort) * 0.5
			best = {"ding": z, "abstand": weit, "fern": false, "punkt": ort}
		var f := PhysicsShapeQueryParameters3D.new()
		f.shape = SphereShape3D.new()
		f.shape.radius = NAH
		f.transform.origin = ort
		f.collision_mask = Kollision.DINGE
		for t in get_world_3d().direct_space_state.intersect_shape(f, 12):
			var d := t.collider as Ding
			if d == null or d.kaputt or h.haelt == d or not d.greifbar(h):
				continue
			var a := d.griffpunkt(ort).distance_to(ort) * 0.6 + _abstand(d, ort) * 0.4 + (0.02 if d.haende else 0.0)
			if a < weit:
				weit = a
				best = {"ding": d, "abstand": a, "fern": false, "punkt": ort}
		if best:
			return best
	var weiter := _fern(h)
	if weiter.is_empty() and h.maus and is_instance_valid(Zigarette.mundstueck):
		return {"ding": Zigarette.mundstueck, "abstand": 0.42, "fern": false, "punkt": h.von}
	return weiter


func _abstand(d: Ding, p: Vector3) -> float:
	var a := d.kasten()
	var l := d.global_transform.affine_inverse() * p
	return l.distance_to(l.clamp(a.position, a.end))


func _fern(h: Hand) -> Dictionary:
	var grenze := FERN
	if not h.maus:
		if h.quelle.get("schirm") != null:
			grenze = minf(grenze, h.quelle.abstand)
	else:
		for s in spieler.schirme:
			var t := s.treffer(h.von, h.richtung)
			if t:
				grenze = minf(grenze, t.abstand)
	var ohne: Array[RID] = []
	if h.haelt:
		ohne.append(h.haelt.get_rid())
	var t := Kollision.strahl(get_world_3d(), h.von, h.von + h.richtung * grenze, Kollision.WELT | Kollision.DINGE, ohne)
	var weit := grenze
	if t:
		weit = (t.position as Vector3).distance_to(h.von)
		if t.collider is Ding and not (t.collider as Ding).kaputt and (t.collider as Ding).greifbar(h):
			return {"ding": t.collider, "abstand": weit, "fern": true, "punkt": t.position}
	var best := {}
	for g in griffe:
		if is_instance_valid(g) and h.maus:
			var d: float = g.griffstrahl(h.von, h.richtung)
			if d >= 0 and d < weit + 0.1:
				best = {"griff": g, "abstand": d, "fern": true}
				weit = d
	if best:
		return best
	var kegel := 0.9965 if not h.maus else 0.9996       # etwas Zielhilfe
	for d in Ding.alle:
		if d.kaputt or d.haende or not d.is_visible_in_tree() or d == h.haelt or not d.greifbar(h):
			continue
		var m := d.global_transform * (d.info.g as Vector3)
		var r := m - h.von
		var l := r.length()
		if l > grenze or l < 0.05:
			continue
		var c := r.dot(h.richtung) / l
		if c > kegel and l < weit + 0.35:
			var s := Kollision.strahl(get_world_3d(), h.von, m, Kollision.WELT)
			if s.is_empty() or (s.position as Vector3).distance_to(m) < 0.10:
				kegel = c
				best = {"ding": d, "abstand": l, "fern": true, "punkt": m}
	return best


func zugreifen(h: Hand) -> void:
	if h.haelt or h.griff:
		return
	var t := suche(h)
	if t.is_empty():
		return
	_licht_aus(h)
	if t.has("griff"):
		h.griff = t.griff
		h.griff.packen(h)
		h.puls(0.3, 0.03)
		return
	var d: Ding = t.ding
	d = d_oder_gabe(d, t.punkt)
	if d == null:
		return
	if d is Zigarette and (d as Zigarette).im_mund:
		h.weite = 0.42
		d.nehmen(h)
		return
	if d is Bauteil:                       # bleibt auf Abstand an der Hand, die zweite Hand ändert die Größe
		d.nehmen(h)
		return
	if h.maus:
		h.weite = clampf(t.abstand, 0.42, 0.85 if d.mass < 3 else 1.1)
		h.neigung = 0.0
		_maus_lage(0.016)
		if d.haende:
			return
		_holen(h, d)
	elif t.fern:
		if not d.haende.is_empty():
			return
		_holen(h, d)
	else:
		if d.fliegt_zu:
			d.fliegt_zu = null
		d.nehmen(h)


## Schachtel und Eiskübel geben oben etwas heraus, statt selbst mitzukommen
func d_oder_gabe(d: Ding, punkt: Vector3) -> Ding:
	if d.info.has("gibt") and (d.global_transform.affine_inverse() * punkt).y > float(d.info.gibt_ab):
		var n: Ding = Lebendig.neues_ding(d.info.gibt, d.raum)
		n.fluechtig = true
		var t := d.global_transform
		n.global_transform = Transform3D(t.basis, t * Vector3(0, float(d.info.gibt_ab) - 0.02, 0))
		n.reset_physics_interpolation()
		Klang.spiele("papier" if d.info.t == "papier" else "eis", punkt, 0.4)
		return n
	return d


func _holen(h: Hand, d: Ding) -> void:
	if d.mass > 3.0 and not h.maus:            # Schweres kommt nicht geflogen
		h.puls(0.6, 0.06)
		Klang.spiele("dumpf", d.global_position, 0.25)
		return
	d.fliegt_zu = h
	h.haelt = null
	d.collision_layer = 0
	d.collision_mask = 0
	d.sleeping = false
	d.gravity_scale = 0.0
	d.set_physics_process(true)
	h.set_meta("holt", d)
	set_physics_process(true)
	h.puls(0.25, 0.03)


func oeffnen(h: Hand, wurf := true) -> void:
	if h.griff:
		var g := h.griff
		h.griff = null
		g.lassen(h)
	if h.has_meta("holt"):
		var d: Variant = h.get_meta("holt")
		h.remove_meta("holt")
		if is_instance_valid(d) and d.fliegt_zu == h:
			_flug_ende(d)
	if h.haelt:
		h.haelt.loslassen(h, wurf)


func _flug_ende(d: Ding) -> void:
	d.fliegt_zu = null
	d.collision_layer = Kollision.DINGE
	d.collision_mask = Kollision.WELT | Kollision.DINGE | Kollision.BEWEGT | Kollision.FAUST
	d.gravity_scale = 1.0


func _physics_process(dt: float) -> void:
	var arbeit := false
	for h in haende:
		if h.has_meta("holt"):
			var v: Variant = h.get_meta("holt")
			if not is_instance_valid(v) or v.fliegt_zu != h:
				h.remove_meta("holt")
				continue
			var d: Ding = v
			arbeit = true
			var p := d.griffpunkt(h.lage.origin)
			var weg := h.lage.origin - p
			if weg.length() < 0.09 or h.maus and weg.length() < 0.2:
				h.remove_meta("holt")
				d.linear_velocity = Vector3.ZERO
				d.nehmen(h)
				continue
			d.linear_velocity = weg.normalized() * minf(1.4 + weg.length() * 9.0, 12.0)
			var q := (Basis(Vector3.UP, atan2(h.richtung.x, h.richtung.z) + PI).get_rotation_quaternion() * d.global_basis.get_rotation_quaternion().inverse()).normalized()
			if q.w < 0:
				q = -q
			d.angular_velocity = q.get_axis() * q.get_angle() * 10.0 if q.get_angle() > 0.01 else Vector3.ZERO
		elif h.haelt and h.haelt.haende and h.haelt.haende[0] == h:
			arbeit = true
			h.haelt.folgen(dt)
	for f in _faust:
		var h: Hand = f.get_meta("hand")
		var an := h.greift and h.haelt == null and h.griff == null and not h.has_meta("holt")
		f.collision_layer = Kollision.FAUST if an else 0
		if an:
			arbeit = true
			f.global_position = h.lage.origin
	if not arbeit:
		set_physics_process(false)


# ------------------------------------------------------------------ Jedes Bild
func _process(dt: float) -> void:
	_bild += 1
	var kopf := spieler.kamera.global_position
	var sprung := kopf.distance_to(_letzter_kopf) > 0.45
	_letzter_kopf = kopf
	for h in haende:
		if h.maus:
			_maus_lage(dt)
		h.lesen(dt)
		if h.quelle.has("modell"):
			if (_bild + (1 if h.links else 0)) % 3 == 0:
				h.tippt = h.da and not h.druck and not h.auf_maus and h.haelt == null and h.griff == null and _nah_am_finger(h.quelle.modell.spitze(true))
			h.quelle["nah"] = h.tippt
			(h.quelle.modell as HandModell).aktualisieren(h, dt)
		if sprung:
			h.vergessen()
			if h.haelt:                    # beim Teleport kommt mit, was man hält
				h.haelt.global_transform = h.haelt.ziel_lage()
				h.haelt.reset_physics_interpolation()
		if not h.da:
			continue
		if not h.maus:                         # der Abzug gehört dann nicht den Bildschirmen
			h.quelle["voll"] = h.haelt != null or h.griff != null or h.belegt
		if h.greift and not is_physics_processing():
			set_physics_process(true)
		if h.haelt:
			set_physics_process(true)
			h.haelt.im_griff(h, dt)
			if h.haelt and h.druck_neu:
				h.haelt.benutzen(h, true)
			elif h.haelt and h.los_neu:
				h.haelt.benutzen(h, false)
		elif h.griff:
			h.griff.fuehren(h, dt)
		elif not h.has_meta("holt"):
			_taster(h)
			if (_bild + (1 if h.links else 0)) % 3 == 0 and not h.greift and h.fuer == null:
				_vorschau(h)


## Ist etwas zum Antippen in Reichweite? Dann streckt sich der Zeigefinger.
func _nah_am_finger(p: Vector3) -> bool:
	for t in Taster.alle:
		if t.nahe(p) and t.bereit():
			return true
	for s in spieler.schirme:
		if s.is_visible_in_tree() and s.global_position.distance_squared_to(p) < 6.0 and s.finger(p):
			return true
	return false


func _vorschau(h: Hand) -> void:
	var d: Ding = suche(h).get("ding")
	var alt: Variant = _hell.get(h)
	if alt == d:
		return
	_licht_aus(h)
	if d:
		d.hervorheben(1.0)
		_hell[h] = d


func _licht_aus(h: Hand) -> void:
	var alt: Variant = _hell.get(h)
	if alt != null and is_instance_valid(alt):
		alt.hervorheben(0.0)
	_hell.erase(h)


func _taster(h: Hand) -> void:
	if h.fuer:
		if not is_instance_valid(h.fuer):
			h.fuer = null
			return
		var t := h.fuer as Taster
		if h.has_meta("finger"):
			var q: Variant = t.finger(h.spitze, true)
			if q == null or (q as Vector3).z > t.mass.z / 2 + 0.018:
				h.fuer = null
				h.remove_meta("finger")
				t.losgelassen.emit(h)
			else:
				t.gezogen.emit(h, q)
		elif h.druck:
			t.gezogen.emit(h, t.punkt(h.von, h.richtung))
		else:
			h.fuer = null
			t.losgelassen.emit(h)
		return
	if not h.maus:                            # antippen
		for t in Taster.alle:
			if t.global_position.distance_squared_to(h.spitze) < 0.09 and t.bereit():
				var q: Variant = t.finger(h.spitze)
				if q != null and h.tempo.dot(t.global_basis.z) < 0.15:
					h.fuer = t
					h.set_meta("finger", true)
					h.puls(t.haptik, 0.02)
					t.gedrueckt.emit(h, q)
					return
	if h.druck_neu and not h.belegt:
		var best: Taster = null
		var weit := FERN
		if not h.maus and h.quelle.get("schirm") != null:
			weit = h.quelle.abstand
		elif h.maus:
			for s in spieler.schirme:
				var tr := s.treffer(h.von, h.richtung)
				if tr:
					weit = minf(weit, tr.abstand)
		for t in Taster.alle:
			if t.bereit():
				var a := t.strahl(h.von, h.richtung)
				if a >= 0 and a < weit:
					weit = a
					best = t
		if best:
			var hin := h.von + h.richtung * weit
			var s := Kollision.strahl(get_world_3d(), h.von, hin, Kollision.WELT)
			if s and (s.position as Vector3).distance_to(h.von) < weit - 0.06:
				return
			h.fuer = best
			h.puls(best.haptik, 0.02)
			best.gedrueckt.emit(h, best.punkt(h.von, h.richtung))


# ------------------------------------------------------------------ Bildschirm: Maus als Hand
func _maus_lage(dt: float) -> void:
	var s := spieler.strahl()
	maus.von = s[0]
	maus.richtung = s[1]
	maus._druck(1.0 if s[2] and not spieler._schreibt() else 0.0)
	if maus.haelt or maus.has_meta("holt"):
		var frei := not spieler._schreibt()
		var q := frei and Input.is_physical_key_pressed(KEY_Q)
		var t := frei and Input.is_physical_key_pressed(KEY_T)
		maus.neigung = move_toward(maus.neigung, 1.95 if q else 0.0, dt * 1.9)
		maus.zum_mund = move_toward(maus.zum_mund, 1.0 if t else 0.0, dt * 2.6)
	else:
		maus.neigung = 0.0
		maus.zum_mund = 0.0
	var k := spieler.kamera
	var b := Basis(Vector3.UP, k.global_rotation.y)
	var o := maus.von + maus.richtung * maus.weite
	var m := smoothstep(0.0, 1.0, maus.zum_mund)
	if m > 0:
		var an_: Array = maus.haelt.zum_mund(k, m) if maus.haelt and maus.haelt.has_method("zum_mund") else [k.global_transform * Vector3(0, -0.12, -0.16), 0.0]
		o = o.lerp(an_[0], m)
		b = b * Basis(Vector3.RIGHT, float(an_[1]) * m)
	b = b * Basis(Vector3.BACK, maus.neigung)
	maus.lage = Transform3D(b, o)
	maus.spitze = o


func _unhandled_input(e: InputEvent) -> void:
	if maus == null or spieler._schreibt():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_E:
			if maus.haelt or maus.has_meta("holt"):
				maus.vergessen()
				oeffnen(maus, false)
			else:
				zugreifen(maus)
			get_viewport().set_input_as_handled()
		elif e.physical_keycode == KEY_F and maus.haelt:
			var d := maus.haelt
			maus.tempo = maus.richtung * 7.0 + Vector3(0, 1.0, 0)
			oeffnen(maus)
			if is_instance_valid(d):
				d.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_MIDDLE:
			if e.pressed:
				zugreifen(maus)
				_mitte = true
			elif _mitte:
				_mitte = false
				oeffnen(maus)
			get_viewport().set_input_as_handled()
		elif e.pressed and maus.haelt and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			maus.weite = clampf(maus.weite + (0.05 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.05), 0.3, 1.6)
			get_viewport().set_input_as_handled()


## Ist eine Hand in der Nähe von p? (Maus nur, wenn sie etwas hält) Für Wasserhahn, Föhn und Boxsack
func hand_bei(p: Vector3, r: float) -> Hand:
	for h in haende:
		if h.da and h.lage.origin.distance_to(p) < r and (not h.maus or h.haelt):
			return h
	return null
