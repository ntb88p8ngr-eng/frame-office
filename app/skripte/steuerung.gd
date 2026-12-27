class_name Steuerung
extends Node
## Reicht die Controller an ein Linux-Programm weiter, statt sie zum Laufen und Zielen zu benutzen.
##   fern   Fernbedienung: Stick und Knöpfe werden zu Pfeiltasten, Enter, Zurück. Geht mit jedem Programm und ist ideal für TV-Oberflächen.
##   pad    Gamepad: ein virtueller Controller, den Spiele und Medienprogramme von selbst erkennen.
## Lösen: beide Greiftasten eine halbe Sekunde halten, oder die Taste „Controller“ an der Leiste.

signal geaendert

const TASTEN := {"a": 0, "b": 1, "x": 2, "y": 3, "lb": 4, "rb": 5, "select": 6, "start": 7, "ls": 9, "rs": 10}
const RICHTUNG := {"hoch": KEY_UP, "runter": KEY_DOWN, "links": KEY_LEFT, "rechts": KEY_RIGHT}

static var jetzt: Steuerung
var spieler: Spieler
var quelle: Fensterspiegel
var art := ""                      ## "", "fern" oder "pad"
var meldung := ""
var _pad := {}
var _stand := {}
var _richtung := ""
var _naechste := 0
var _loesen := 0.0


func _init(s: Spieler) -> void:
	spieler = s
	jetzt = self


func an(q: Fensterspiegel) -> String:
	return art if quelle == q else ""


## Beim Start eines Programms: so, wie es zuletzt eingestellt war
func wie_immer(q: Fensterspiegel, programm: Dictionary) -> void:
	q.set_meta("programm", String(programm.get("name", "")))
	var w: String = (Einst.hole("steuerung_je_programm") as Dictionary).get(programm.get("name", ""), programm.get("steuerung", ""))
	if w:
		nehmen(q, w)


func _merken(q: Fensterspiegel) -> void:
	var n: String = q.get_meta("programm", "")
	if n:
		var d: Dictionary = (Einst.hole("steuerung_je_programm") as Dictionary).duplicate()
		d[n] = art
		Einst.setze("steuerung_je_programm", d)


## Reihum: aus, Fernbedienung, Gamepad
func weiter(q: Fensterspiegel) -> void:
	nehmen(q, {"": "fern", "fern": "pad", "pad": ""}[an(q)])
	_merken(q)


func nehmen(q: Fensterspiegel, wie: String) -> void:
	_alles_los()
	quelle = q if wie else null
	art = wie
	meldung = ""
	if art == "pad" and not _pad_an():
		art = "fern"
	spieler.tasten_belegt = art != ""
	spieler.griffe_belegt = art == "pad"
	if not art:
		spieler.stick_belegt = [false, false]
	_loesen = 0
	geaendert.emit()


func _pad_an() -> bool:
	if _pad and OS.is_process_running(_pad.pid):
		return true
	_pad = OS.execute_with_pipe(Fenster.helfer(), ["gamepad"], true)
	if _pad.is_empty():
		meldung = "Der Fensterhelfer fehlt."
		return false
	var z: String = (_pad.stdio as FileAccess).get_line()
	if z != "bereit":
		meldung = z.trim_prefix("fehler ") if z else "Virtueller Controller geht hier nicht"
		_pad_aus()
		return false
	return true


func _pad_aus() -> void:
	if _pad:
		(_pad.stdio as FileAccess).close()
		if OS.is_process_running(_pad.pid):
			OS.kill(_pad.pid)
		_pad = {}


func _exit_tree() -> void:
	_pad_aus()


func _process(dt: float) -> void:
	if not art:
		return
	if not is_instance_valid(quelle) or not quelle.laeuft():
		nehmen(null, "")
		return
	spieler.stick_belegt = [true, true]
	var l := spieler.hand("left_hand")
	var r := spieler.hand("right_hand")
	if l == null or r == null:
		return
	auswerten({"ls": l.get_vector2("primary"), "rs": r.get_vector2("primary"), "lt": l.get_float("trigger"), "rt": r.get_float("trigger"),
		"lg": l.get_float("grip"), "rg": r.get_float("grip"), "a": r.is_button_pressed("ax_button"), "b": r.is_button_pressed("by_button"),
		"x": l.is_button_pressed("ax_button"), "y": l.is_button_pressed("by_button"), "lk": l.is_button_pressed("primary_click"), "rk": r.is_button_pressed("primary_click"),
		"menue": l.is_button_pressed("menu_button") or r.is_button_pressed("menu_button")}, dt)


## w: Werte beider Controller. Getrennt vom Lesen, damit es sich prüfen lässt.
func auswerten(w: Dictionary, dt: float) -> void:
	if w.lg > 0.7 and w.rg > 0.7:
		_loesen += dt
		if _loesen > 0.5:
			nehmen(null, "")
			return
	else:
		_loesen = 0
	if art == "fern":
		_fern(w)
	else:
		_gamepad(w)


func _fern(w: Dictionary) -> void:
	var s: Vector2 = w.ls if (w.ls as Vector2).length() > (w.rs as Vector2).length() else w.rs
	var neu := ""
	if s.length() > (0.4 if _richtung else 0.6):
		neu = ("rechts" if s.x > 0 else "links") if absf(s.x) > absf(s.y) else ("hoch" if s.y > 0 else "runter")
	var jetzt := Time.get_ticks_msec()
	if neu != _richtung:
		_richtung = neu
		_naechste = jetzt + 420
		if neu:
			_antippen(RICHTUNG[neu])
	elif neu and jetzt >= _naechste:
		_naechste = jetzt + 130
		_antippen(RICHTUNG[neu])
	for t: Array in [["a", w.a or w.lk or w.rk, KEY_ENTER], ["b", w.b or w.menue, KEY_ESCAPE], ["x", w.x, KEY_SPACE], ["y", w.y, KEY_F]]:
		if bool(t[1]) != bool(_stand.get(t[0], false)):
			_stand[t[0]] = t[1]
			_taste(t[2], t[1])


func _antippen(k: Key) -> void:
	_taste(k, true)
	_taste(k, false)


func _taste(k: Key, an_: bool) -> void:
	if not is_instance_valid(quelle):
		return
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = an_
	quelle.taste(e)


func _gamepad(w: Dictionary) -> void:
	var z := ""
	var werte := {"a0": roundi(w.ls.x * 1000), "a1": roundi(-w.ls.y * 1000), "a2": roundi(w.rs.x * 1000), "a3": roundi(-w.rs.y * 1000),
		"a4": roundi(w.lt * 1000), "a5": roundi(w.rt * 1000)}
	for k: String in ["a", "b", "x", "y"]:
		werte["k%d" % TASTEN[k]] = int(w[k])
	werte["k%d" % TASTEN.lb] = int(w.lg > 0.6)
	werte["k%d" % TASTEN.rb] = int(w.rg > 0.6)
	werte["k%d" % TASTEN.ls] = int(w.lk)
	werte["k%d" % TASTEN.rs] = int(w.rk)
	werte["k%d" % TASTEN.start] = int(w.menue)
	for k: String in werte:
		if _stand.get(k, 0) != werte[k]:
			_stand[k] = werte[k]
			z += "%s %s %d\n" % [k[0], k.substr(1), werte[k]]
	if z:
		_ins_pad(z + "s\n")


func _ins_pad(z: String) -> void:
	if _pad:
		var f: FileAccess = _pad.stdio
		f.store_string(z)
		f.flush()


func _alles_los() -> void:
	if art == "fern":
		for t: Array in [["a", KEY_ENTER], ["b", KEY_ESCAPE], ["x", KEY_SPACE], ["y", KEY_F]]:
			if _stand.get(t[0], false):
				_taste(t[1], false)
	elif art == "pad":
		_gamepad({"ls": Vector2.ZERO, "rs": Vector2.ZERO, "lt": 0.0, "rt": 0.0, "lg": 0.0, "rg": 0.0, "a": false, "b": false, "x": false, "y": false, "lk": false, "rk": false, "menue": false})
	_stand.clear()
	_richtung = ""


func text() -> String:
	return {"": "Controller", "fern": "Fernbedienung", "pad": "Gamepad"}[art]
