class_name PruefungTasten
extends RefCounted
## Prüft Tastatur und Maus auf den Schreibtischen mit nachgestellten Händen: Tasten, Belegungen, Sondertasten, Ziel, Zeiger, Knöpfe.

const VORN := Vector3(-1, -0.55, 0)         ## Blick beim Tippen am Chef-Schreibtisch

var d: PruefungDinge
var p: Node
var h: Node3D
var _ereignisse: Array[InputEvent] = []


func _init(d_: PruefungDinge) -> void:
	d = d_
	p = d_.p
	h = d_.h


func _warten(s: float) -> void:
	await p.get_tree().create_timer(s).timeout


func _such(art: String, bei: Vector3) -> Ding:
	for x in Ding.alle:
		if x.art == art and x.heim.origin.distance_to(bei) < 0.4:
			return x
	return null


func _feld(s: Schirm) -> Control:
	var c := Control.new()
	c.size = Vector2(s.spanne(), s.spanne() * s.mass.y / s.mass.x)
	c.z_index = 90
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(e: InputEvent) -> void: _ereignisse.append(e))
	s.ansicht.add_child(c)
	var l := LineEdit.new()
	l.name = "Text"
	l.position = Vector2(40, 900)
	l.size = Vector2(900, 80)
	c.add_child(l)
	return c


func lauf(r: Dictionary, li: Dictionary) -> void:
	h.spieler.setzen("chef")
	var ta := _such("tastatur", Vector3(-1.02, 0.76, -0.09)) as Tischtastatur
	var ma := _such("maus", Vector3(-1.02, 0.76, -0.48)) as Tischmaus
	p._soll("Tastatur und Maus stehen auf dem Chef-Schreibtisch", ta != null and ma != null)
	var ta2 := _such("tastatur", Vector3(2.19, 0.76, 1.19)) as Tischtastatur
	p._soll("Tastatur und Maus stehen auf dem Studio-Tisch", ta2 != null and _such("maus", Vector3(2.58, 0.76, 1.19)) != null)
	if ta == null or ma == null or ta2 == null:
		return
	ta.set_process(true)
	ma.set_process(true)
	_belegungen(ta)
	await _tippen(ta, r, li)
	await _studio(ta2)
	await _maus(ma, r)
	Einst.setze("tastatur_layout", "de")
	h.spieler.aktiv = h.monitor


func _belegungen(ta: Tischtastatur) -> void:
	var gut := true
	var zahlen := []
	for id: String in Tastenlayout.NAMEN:
		Einst.setze("tastatur_layout", id)
		zahlen.append(ta.tasten.size())
		for n in ta.tasten.size():
			var r: Rect2 = ta.tasten[n].r
			var m := r.get_center() + (Vector2(0, -Tischtastatur.U / 2) if ta.tasten[n].t.has("hoch") else Vector2.ZERO)
			gut = gut and ta.taste_bei(m) == n and absf(r.end.x) <= Tischtastatur.FELD.x / 2 + 0.0001
	p._soll("Jede Taste jeder Belegung ist zu treffen", gut and zahlen[0] == zahlen[2] and zahlen[1] == zahlen[0] - 1, zahlen)
	Einst.setze("tastatur_layout", "de")
	p._soll("Großes Enter: unten links gehört # dazu", ta.tasten[ta.taste_bei(Vector2(ta.tasten[ta.nummer(KEY_ENTER)].r.position.x + 0.002, ta.tasten[ta.nummer(KEY_ENTER)].r.end.y - 0.004))].t.normal == "#")


## Taste mit der Fingerkuppe drücken und loslassen
func _taste(ta: Tischtastatur, q: Dictionary, n: int, halten := 0.0) -> void:
	var o := ta.ort_von(n)
	d._tipp(q, o + Vector3(0, 0.02, 0), VORN)
	await d._bild()
	await d._bild()
	d._tipp(q, o - Vector3(0, 0.004, 0), VORN)
	await d._bild()
	await d._bild()
	if halten > 0:
		await _warten(halten)
	d._tipp(q, o + Vector3(0, 0.02, 0), VORN)
	await d._bild()
	await d._bild()


func _tippen(ta: Tischtastatur, r: Dictionary, li: Dictionary) -> void:
	var c := _feld(h.monitor)
	var l: LineEdit = c.get_node("Text")
	h.spieler.aktiv = h.monitor
	l.grab_focus()
	Tischtastatur.warten = 4000                    # ein Bild dauert hier manchmal länger als die Zeit bis zur Wiederholung
	d._hin(li, Vector3(-0.3, 1.0, 1.0))
	var ort := ta.global_transform
	d._tipp(r, ta.ort_von(ta.nummer(KEY_H)) + Vector3(0, 0.03, 0), VORN)
	await _warten(0.45)
	p._soll("Über den Tasten zeigt die Hand", d.g.hand_von(r).tippt and r.modell.ist[1] < 14, r.modell.ist)
	for z: Key in [KEY_H, KEY_A, KEY_L, KEY_L, KEY_O]:
		await _taste(ta, r, ta.nummer(z))
	p._soll("Finger tippt ein Wort in den Bildschirm", l.text == "hallo", l.text)
	await _taste(ta, r, ta.nummer(KEY_SHIFT))
	p._soll("Umschalt haftet nach dem Antippen", ta.an(KEY_SHIFT))
	await _taste(ta, r, ta.nummer(KEY_A))
	await _taste(ta, r, ta.nummer(KEY_B))
	p._soll("Umschalt gilt für ein Zeichen", l.text == "halloAb", l.text)
	await _taste(ta, r, ta.nummer(KEY_ALT, 1))
	await _taste(ta, r, ta.nummer(KEY_Q))
	p._soll("Alt Gr und Q ergibt @", l.text.ends_with("@"), l.text)
	await _taste(ta, r, ta.nummer("´".unicode_at(0) as Key))
	await _taste(ta, r, ta.nummer(KEY_E))
	p._soll("Akzent wartet auf den Buchstaben", l.text.ends_with("@é"), l.text)
	var vorher := l.text.length()
	Tischtastatur.warten = 440
	await _taste(ta, r, ta.nummer(KEY_BACKSPACE), 0.75)
	p._soll("Gehaltene Taste wiederholt", vorher - l.text.length() >= 5, [vorher, l.text])
	Tischtastatur.warten = 4000
	l.text = "weg damit"
	await _taste(ta, r, ta.nummer(KEY_CTRL))
	await _taste(ta, r, ta.nummer(KEY_A))
	await _taste(ta, r, ta.nummer(KEY_X))
	p._soll("Strg und A markiert alles, X ersetzt es", l.text == "x", l.text)
	# beide Hände zugleich, Hand liegt auf statt durchzutauchen
	var f := ta.nummer(KEY_F)
	var j := ta.nummer(KEY_J)
	d._tipp(li, ta.ort_von(f) + Vector3(0, 0.02, 0), VORN)
	d._tipp(r, ta.ort_von(j) + Vector3(0, 0.02, 0), VORN)
	await _warten(0.4)
	d._tipp(li, ta.ort_von(f) - Vector3(0, 0.008, 0), VORN)
	d._tipp(r, ta.ort_von(j) - Vector3(0, 0.008, 0), VORN)
	await _warten(0.15)
	p._soll("Beide Zeigefinger tippen zugleich", ta._unten.has(f) and ta._unten.has(j) and l.text.length() == 3, [ta._unten.keys(), l.text])
	p._soll("Taste ist sichtbar gedrückt", ta._druck[j] > 0.9 and ta._druck[ta.nummer(KEY_K)] == 0.0)
	p._soll("Hand liegt auf der Tastatur auf", r.modell.auflage.y > 0.003 and r.modell._innen.position.length() > 0.003, r.modell.auflage)
	# Greiftaste beim Tippen nimmt die Tastatur nicht mit
	h.spieler.greifen.emit(r, true)
	await d._bild()
	p._soll("Greiftaste beim Tippen lässt die Tastatur liegen", ta.haende.is_empty() and d.g.hand_von(r).haelt == null)
	h.spieler.greifen.emit(r, false)
	d._hin(li, Vector3(-0.3, 1.0, 1.0))
	# Zeigen und Abzug
	l.text = ""
	var ziel := ta.ort_von(ta.nummer(KEY_M))
	var von := ziel + Vector3(0.45, 0.40, 0.0)
	d._hin(r, von, ziel - von)
	await _warten(0.2)
	d._abzug(r, 1.0)
	await d._bild()
	await d._bild()
	d._abzug(r, 0.0)
	await d._bild()
	await d._bild()
	p._soll("Zeigen und Abzug drückt eine Taste", l.text == "m", l.text)
	# Maus am Bildschirm
	var m: Vector2 = ta.tasten[ta.nummer(KEY_N)].r.get_center()
	ta._tast.gedrueckt.emit(d.g.maus, Vector3(m.x, -m.y, 0))
	ta._tast.losgelassen.emit(d.g.maus)
	p._soll("Mausklick drückt eine Taste", l.text == "mn", l.text)
	p._soll("Beim Tippen rutscht nichts weg", ta.global_position.distance_to(ort.origin) < 0.001 and ta._unten.is_empty(), ta.global_position - ort.origin)
	var licht: bool = Einst.hole("tastatur_licht")
	ta.druecken(ta.nummer(KEY_NONE))
	ta.los(ta.nummer(KEY_NONE))
	p._soll("Fn schaltet die Beleuchtung", Einst.hole("tastatur_licht") != licht)
	Einst.setze("tastatur_licht", licht)
	c.queue_free()
	await d._bild()


func _studio(ta: Tischtastatur) -> void:
	var paare: Array = h.studio.paare()
	p._soll("Studio hat Bildschirme", paare.size() > 1, paare.size())
	if paare.size() < 2:
		return
	var s: Schirm = paare[1][0]
	h.spieler.aktiv = s
	var c := _feld(s)
	var l: LineEdit = c.get_node("Text")
	l.grab_focus()
	ta.druecken(ta.nummer(KEY_S))
	ta.los(ta.nummer(KEY_S))
	p._soll("Studio-Tastatur schreibt in den zuletzt benutzten Monitor", l.text == "s" and Tischtastatur.ziel_bei(ta.global_position) == s, l.text)
	h.spieler.aktiv = h.monitor
	var z := Tischtastatur.ziel_bei(ta.global_position)
	p._soll("Ohne benutzten Monitor nimmt sie den nächsten im Studio", paare.any(func(x: Array) -> bool: return x[0] == z), z)
	c.queue_free()


func _zahl(knopf: MouseButton, an: bool) -> int:
	return _ereignisse.filter(func(e: InputEvent) -> bool: return e is InputEventMouseButton and e.button_index == knopf and e.pressed == an).size()


func _maus(ma: Tischmaus, r: Dictionary) -> void:
	var c := _feld(h.monitor)
	h.spieler.aktiv = h.monitor
	var hand := d.g.hand_von(r)
	var t: XRControllerTracker = d._t[r.ziel.tracker]
	# Handfläche nach unten, Finger nach -x, erst darüber, dann auflegen
	var b := Basis(Vector3(0, 1, 0), Vector3(1, 0.08, 0).normalized(), Vector3(0, 1, 0).cross(Vector3(1, 0.08, 0).normalized())).orthonormalized()
	d._lage(r, Transform3D(b, Vector3(-0.8, 1.1, -0.48)) * PruefungDinge.GRIFF.affine_inverse())
	await _warten(0.3)
	var g: Transform3D = r.griff.global_transform
	var auf := g.translated(ma.global_transform * Tischmaus.HANDFLAECHE + Vector3(0, 0.008, 0) - Tischmaus.flaeche(hand))
	d._lage(r, auf * PruefungDinge.GRIFF.affine_inverse())
	await _warten(1.2)
	p._soll("Hand liegt auf der Maus", ma.hand == hand and hand.auf_maus and h.spieler.stick_belegt[1], [ma.steht(), Tischmaus._nach_unten(hand), Tischmaus.flaeche(hand) - ma.global_position])
	if ma.hand != hand:
		return
	var px: Vector2 = h.monitor._letzte
	var ort := ma.global_position
	await d._fahren(r, (auf * PruefungDinge.GRIFF.affine_inverse()).translated(Vector3(-0.03, 0, -0.05)), 0.5)      # vor und nach rechts
	await _warten(0.15)
	var weg: Vector2 = h.monitor._letzte - px
	p._soll("Maus läuft unter der Hand mit", (ma.global_position - ort).distance_to(Vector3(-0.03, 0, -0.05)) < 0.006, ma.global_position - ort)
	p._soll("Zeiger läuft nach rechts oben", weg.x > 150 and weg.y < -60, weg)
	_ereignisse.clear()
	d._abzug(r, 1.0)
	await d._bild()
	await d._bild()
	p._soll("Abzug ist die linke Taste", _zahl(MOUSE_BUTTON_LEFT, true) == 1 and ma._teile.maus_links.rotation.x < -0.01, _ereignisse)
	d._abzug(r, 0.0)
	await d._bild()
	await d._bild()
	ma._klick_ab = maxi(ma._klick_ab, Time.get_ticks_msec() - 150)       # langsamer Prüfrechner: zählt trotzdem als schnell
	d._abzug(r, 1.0)
	await d._bild()
	await d._bild()
	d._abzug(r, 0.0)
	await d._bild()
	await d._bild()
	p._soll("Zweimal klicken ist ein Doppelklick", _ereignisse.any(func(e: InputEvent) -> bool: return e is InputEventMouseButton and e.double_click))
	var menue: bool = h.spieler.menue_tafel.visible
	t.set_input(&"ax_button", true)
	await d._bild()
	await d._bild()
	t.set_input(&"ax_button", false)
	await d._bild()
	await d._bild()
	p._soll("A ist die rechte Taste und öffnet kein Menü", _zahl(MOUSE_BUTTON_RIGHT, true) == 1 and _zahl(MOUSE_BUTTON_RIGHT, false) == 1 and h.spieler.menue_tafel.visible == menue, [menue, h.spieler.menue_tafel.visible, _ereignisse])
	d._stick(r, Vector2(0, -1))
	await _warten(0.3)
	d._stick(r, Vector2.ZERO)
	p._soll("Stick ist das Rad", _zahl(MOUSE_BUTTON_WHEEL_DOWN, true) >= 2, _zahl(MOUSE_BUTTON_WHEEL_DOWN, true))
	# Hand weg
	var wo := d._wo(r)
	d._lage(r, wo.translated(Vector3(0, 0.12, 0)))
	await _warten(0.3)
	p._soll("Hand hoch: Maus bleibt liegen", ma.hand == null and not hand.belegt and not h.spieler.stick_belegt[1] and ma.steht(), ma.global_position)
	# Mit der Greiftaste fassen und anheben
	d._lage(r, wo)
	await _warten(0.02)
	h.spieler.greifen.emit(r, true)
	await _warten(0.1)
	p._soll("Greiftaste fasst die Maus zum Schieben", ma.hand == hand and ma.haende.is_empty() and hand.griff == ma, [ma.hand, hand.haelt])
	await d._fahren(r, wo.translated(Vector3(0, 0.22, 0)), 0.3)
	await _warten(0.1)
	p._soll("Angehoben hält man sie in der Hand", ma.haende.size() == 1 and ma.global_position.y > 0.85, ma.global_position)
	h.spieler.greifen.emit(r, false)
	await _warten(0.2)
	d.l.aufraeumen()
	await _warten(0.2)
	p._soll("Aufräumen stellt sie zurück", ma.global_position.distance_to(ma.heim.origin) < 0.02 and ma.steht(), ma.global_position)
	c.queue_free()
