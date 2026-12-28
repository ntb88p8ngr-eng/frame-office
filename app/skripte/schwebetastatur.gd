class_name SchwebeTastatur
extends Schirm
## Schwebende Tastatur wie bei SteamVR: frei verschiebbar, mit beiden Händen gleichzeitig zu tippen, per Strahl oder Finger.
## Schreibt in den Bildschirm, den man zuletzt benutzt hat, egal ob Chef-OS oder Linux-Programm. Zweite Seite: TV-Fernbedienung.

const FLAECHE := Vector2i(1560, 640)
const OBEN := 92.0
const RAND := 14.0
const LUFT := 8.0

static var jetzt: SchwebeTastatur
var spieler: Spieler
var ziel := Callable()              ## liefert den Bildschirm, der die Tasten bekommt
var von_selbst := false             ## durch ein Textfeld geöffnet, geht mit ihm wieder zu
var folgt := true                   ## kommt mit, wenn man den Platz wechselt
var seite := "tasten"
var _malen: Control
var _tasten: Array[Dictionary] = []     ## {"r": Rect2, "t": Taste oder {}, "tun": Callable, "text"}
var _unten := {}                        ## Nummer -> [seit, nächste Wiederholung, Ereignis-Zeichen]
var _finger: Array = []                 ## [Punkt, Zeit]
var _haftet := {}                       ## Keycode -> 1 einmal, 2 dauerhaft
var _fest := false
var _tot := ""
var _groesse := 1.0
var _greift := {}
var _gepackt: Node3D
var _griff: Transform3D
var _ort := Vector3.ZERO
var _fn := false


func _init(s: Spieler = null) -> void:
	super(FLAECHE, Vector2(0.78, 0.32))
	spieler = s
	mehrere_zeiger = true
	nimmt_tasten = false
	jetzt = self


func _ready() -> void:
	super()
	if _spiegelquad:
		_spiegelquad.queue_free()
		_spiegelquad = null
	rate = func() -> float: return 1.0
	_malen = Control.new()
	_malen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_malen.draw.connect(_zeichnen)
	ansicht.add_child(_malen)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "tastatur_layout":
			_bauen())
	_bauen()
	visible = false


# ------------------------------------------------------------------ Aufbau
func _bauen() -> void:
	_tasten.clear()
	_unten.clear()
	var x: Array[float] = [RAND]            # als Liste, damit die Funktion darin weiterzählen kann
	var oben := func(text: String, breite: float, tun: Callable, an := false) -> void:
		_tasten.append({"r": Rect2(x[0], RAND, breite, OBEN - 24), "t": {}, "tun": tun, "text": text, "an": an})
		x[0] += breite + LUFT
	oben.call("Verschieben", 270.0, _greifen, true)
	oben.call("−", 84.0, func() -> void: _groesser(1 / 1.12))
	oben.call("+", 84.0, func() -> void: _groesser(1.12))
	oben.call(Tastenlayout.NAMEN[Tastenlayout.aktuell()], 200.0, _naechstes_layout)
	oben.call("F1–F12", 150.0, func() -> void:
		_fn = not _fn
		_bauen(), _fn)
	oben.call("Tasten" if seite == "fern" else "Fernbedienung", 270.0, func() -> void:
		seite = "tasten" if seite == "fern" else "fern"
		_bauen())
	oben.call("Kommt mit" if folgt else "Bleibt hier", 200.0, func() -> void:
		folgt = not folgt
		_bauen(), folgt)
	_tasten.append({"r": Rect2(FLAECHE.x - RAND - 90, RAND, 90, OBEN - 24), "t": {}, "tun": zu, "text": "✕", "an": false})
	if seite == "fern":
		_fern_bauen()
	else:
		var reihen := Tastenlayout.kompakt(Tastenlayout.aktuell())
		if _fn:
			reihen = [Tastenlayout.reihen(Tastenlayout.aktuell())[0]] + reihen
		var h := (FLAECHE.y - OBEN - RAND) / reihen.size()
		for i in reihen.size():
			var summe := 0.0
			for t: Dictionary in reihen[i]:
				summe += t.breite
			var e := (FLAECHE.x - 2 * RAND + LUFT) / summe
			var p := RAND
			for t: Dictionary in reihen[i]:
				_tasten.append({"r": Rect2(p, OBEN + i * h, t.breite * e - LUFT, h - LUFT), "t": t})
				p += t.breite * e
	_neu()


func _fern_bauen() -> void:
	var t := func(r: Rect2, text: String, k: Key) -> void:
		_tasten.append({"r": r, "t": {"normal": "", "umschalt": "", "altgr": "", "keycode": k, "physisch": k, "breite": 1.0, "name": text, "halten": false, "tot": ""}})
	var m := Vector2(420, OBEN + 268)
	for a: Array in [["▲", KEY_UP, Vector2(0, -176)], ["▼", KEY_DOWN, Vector2(0, 176)], ["◀", KEY_LEFT, Vector2(-232, 0)], ["▶", KEY_RIGHT, Vector2(232, 0)], ["OK", KEY_ENTER, Vector2.ZERO]]:
		t.call(Rect2(m + a[2] - Vector2(108, 80), Vector2(216, 160)), a[0], a[1])
	var y := OBEN + 12
	for r: Array in [[["Zurück", KEY_ESCAPE], ["Start", KEY_HOME]], [["Abspielen / Pause", KEY_SPACE], ["Vollbild", KEY_F]], [["Zurückspulen", KEY_J], ["Vorspulen", KEY_L]]]:
		for i in 2:
			t.call(Rect2(800 + i * 376, y, 360, 160), r[i][0], r[i][1])
		y += 176


func _naechstes_layout() -> void:
	var l := Tastenlayout.NAMEN.keys()
	Einst.setze("tastatur_layout", l[(l.find(Tastenlayout.aktuell()) + 1) % l.size()])


func _beschriftung(k: Dictionary) -> String:
	if k.has("text"):
		return k.text
	var t: Dictionary = k.t
	if t.name:
		return t.name
	if t.keycode == KEY_SPACE:
		return ""
	return Tastenlayout.zeichen(t, _an(KEY_SHIFT), _an(-1), _fest)


func _zeichnen() -> void:
	var f := UI.schrift(520)
	_malen.draw_style_box(UI.box(Color(0.055, 0.06, 0.08), 0), Rect2(Vector2.ZERO, FLAECHE))
	var jetzt_ := Time.get_ticks_msec()
	for i in _tasten.size():
		var k := _tasten[i]
		var t: Dictionary = k.t
		var hell := 0.13 if t.is_empty() or t.name == "" else 0.075
		var schwebt := _finger.any(func(p: Array) -> bool: return jetzt_ - int(p[1]) < 90 and (k.r as Rect2).has_point(p[0]))
		var farbe := Color(1, 1, 1, hell + (0.10 if schwebt else 0.0))
		var haft: int = _haftet.get(_code(t), 0) if t else 0
		if haft or (t and t.keycode == KEY_CAPSLOCK and _fest) or k.get("an", false):
			farbe = Color(UI.AKZENT, 0.75 if haft != 1 else 0.45)
		if _unten.has(i):
			farbe = Color(UI.AKZENT.lightened(0.15), 0.95)
		_malen.draw_style_box(UI.box(farbe, 16), k.r)
		var s := _beschriftung(k)
		var g := 40 if s.length() == 1 else 27
		var m := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, g)
		if m.x > k.r.size.x - 10:
			g = int(g * (k.r.size.x - 10) / m.x)
			m = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, g)
		_malen.draw_string(f, k.r.get_center() + Vector2(-m.x / 2, g * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, g, Color.WHITE)
		if t and not t.name and t.altgr and not _an(-1):
			_malen.draw_string(f, k.r.position + Vector2(k.r.size.x - 26, k.r.size.y - 12), t.altgr, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, 0.45))
		if t and not t.name and t.umschalt and (t.normal as String).to_upper() != t.umschalt and not _an(KEY_SHIFT):
			_malen.draw_string(f, k.r.position + Vector2(12, 28), t.umschalt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, 0.45))
	if _tot:
		_malen.draw_string(f, Vector2(FLAECHE.x - 190, 66), _tot, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UI.AKZENT)


func _neu() -> void:
	if _malen:
		_malen.queue_redraw()
	zeichnen()


# ------------------------------------------------------------------ Eingabe
func _nummer(p: Vector2) -> int:
	for i in _tasten.size():
		if (_tasten[i].r as Rect2).grow(LUFT / 2).has_point(p):
			return i
	return -1


func zeigen(p: Vector2) -> void:
	var jetzt_ := Time.get_ticks_msec()
	var vorher := _finger.map(func(x: Array) -> int: return _nummer(x[0]))
	_finger = _finger.filter(func(x: Array) -> bool: return jetzt_ - int(x[1]) < 90 and (x[0] as Vector2).distance_to(p) > 60)
	_finger.append([p, jetzt_])
	if _nummer(p) not in vorher:
		_neu()


func druecken(an_: bool, p := _letzte, _doppelt := false) -> void:
	_letzte = p
	if an_:
		var i := _nummer(p)
		if i < 0 or _unten.has(i):
			return
		var k := _tasten[i]
		_unten[i] = [Time.get_ticks_msec(), Time.get_ticks_msec() + 430, p]
		if k.has("tun"):
			(k.tun as Callable).call()
		else:
			_tippen(k.t, false)
		_klang()
	else:
		var beste := -1
		for i: int in _unten:
			if beste < 0 or (_unten[i][2] as Vector2).distance_to(p) < (_unten[beste][2] as Vector2).distance_to(p):
				beste = i
		_unten.erase(beste)
	_neu()


func rollen(_richtung: float) -> void:
	pass


func schreibt() -> bool:
	return false


func _klang() -> void:
	Klang.spiele("taste", global_position, 0.35, randf_range(0.94, 1.06))


## AltGr teilt sich den Code mit Alt; hier steht -1 für AltGr
func _code(t: Dictionary) -> int:
	return -1 if t.get("altgr_taste", false) else int(t.keycode)


func _an(code: int) -> bool:
	return _haftet.get(code, 0) > 0


func _tippen(t: Dictionary, wieder: bool) -> void:
	if t.keycode == KEY_CAPSLOCK:
		_fest = not _fest
		return
	if t.halten:
		var c := _code(t)
		_haftet[c] = (int(_haftet.get(c, 0)) + 1) % 3
		return
	var z := ""
	if not t.name:
		z = Tastenlayout.zeichen(t, _an(KEY_SHIFT), _an(-1), _fest)
	if z and not wieder and z in (t.tot as String) and not _tot:
		_tot = z
		_einmal_los()
		return
	if _tot and z:
		z = Tastenlayout.verbinden(_tot, z)
		_tot = ""
	var s := _ziel()
	if s == null:
		return
	var strg := _an(KEY_CTRL)
	var alt := _an(KEY_ALT)
	var meta := _an(KEY_META)
	var um := _an(KEY_SHIFT)
	var halter: Array = []
	for h: Array in [[strg, KEY_CTRL], [alt, KEY_ALT], [meta, KEY_META], [um and (not z or strg or alt), KEY_SHIFT]]:
		if h[0]:
			halter.append(h[1])
	for h: Key in halter:
		_roh(s, h, true)
	for zeichen_ in (z if z else " "):
		for an_ in [true, false]:
			var e := Tastenlayout.ereignis(t, an_, zeichen_ if z else "", um, strg, alt, meta, wieder)
			e.set_meta("schirm", true)
			s.taste(e)
	halter.reverse()
	for h: Key in halter:
		_roh(s, h, false)
	if not wieder:
		_einmal_los()


func _roh(s: Schirm, k: Key, an_: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = an_
	e.set_meta("schirm", true)
	s.taste(e)


func _einmal_los() -> void:
	for c: int in _haftet.keys():
		if _haftet[c] == 1:
			_haftet.erase(c)


func _ziel() -> Schirm:
	var s: Variant = ziel.call() if ziel.is_valid() else null
	return s if is_instance_valid(s) else null


# ------------------------------------------------------------------ Lage
func auf(selbst := false) -> void:
	if visible:
		von_selbst = von_selbst and selbst
		return
	von_selbst = selbst
	visible = true
	if _ort == Vector3.ZERO or global_position.distance_to(spieler.kamera.global_position) > 1.6:
		vor_mich()
	_neu()


func zu() -> void:
	visible = false
	von_selbst = false
	_unten.clear()
	_haftet.clear()
	_tot = ""


## Direkt die Seite für TV-Oberflächen
func fern() -> void:
	seite = "fern"
	_bauen()
	visible = false
	auf()


func umschalten() -> void:
	if visible:
		zu()
	else:
		auf()


func vor_mich() -> void:
	var k := spieler.kamera
	var vor := -k.global_basis.z
	vor.y = 0
	vor = vor.normalized() if vor.length() > 0.1 else Vector3.FORWARD
	global_position = k.global_position + vor * 0.56 + Vector3(0, -0.40, 0)
	_zum_kopf()
	_ort = k.global_position


func _zum_kopf() -> void:
	var d := global_position - spieler.kamera.global_position
	if d.length() > 0.05:
		look_at(global_position + d, Vector3.UP)


func _groesser(f: float) -> void:
	_groesse = clampf(_groesse * f, 0.5, 2.6)
	groesse(_groesse)


func groesse(faktor_: float) -> void:
	_quad.scale = Vector3(faktor_, faktor_, 1)


func packen(hand_: Node3D) -> void:
	_gepackt = hand_
	_griff = hand_.global_transform.affine_inverse() * global_transform


func loslassen() -> void:
	_gepackt = null


func _greifen() -> void:
	var s: Array = spieler.strahl()
	if s:
		_greift = {"abstand": maxf((global_position - s[0]).length(), 0.25), "versatz": global_position - (s[0] + s[1] * maxf((global_position - s[0]).length(), 0.25))}


func _process(dt: float) -> void:
	super(dt)
	if not visible:
		return
	var jetzt_ := Time.get_ticks_msec()
	for i: int in _unten:
		var t: Dictionary = _tasten[i].t if i < _tasten.size() else {}
		if t and not t.halten and jetzt_ >= int(_unten[i][1]):
			_unten[i][1] = jetzt_ + 45
			_tippen(t, true)
	if is_instance_valid(_gepackt):
		global_transform = (_gepackt.global_transform * _griff).orthonormalized()
		_ort = spieler.kamera.global_position
	elif _greift:
		var s: Array = spieler.strahl()
		if s.is_empty() or not s[2]:
			_greift = {}
			_unten.clear()
			_neu()
		else:
			_greift.abstand = clampf(_greift.abstand * (1.0 + s[3] * dt * 1.6), 0.25, 4.0)
			global_position = s[0] + s[1] * _greift.abstand + _greift.versatz
			_zum_kopf()
			_ort = spieler.kamera.global_position
	elif folgt and _ort != Vector3.ZERO and spieler.kamera.global_position.distance_to(_ort) > 1.4:
		vor_mich()
