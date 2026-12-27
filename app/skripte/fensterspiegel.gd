class_name Fensterspiegel
extends Node
## Spiegelt ein anderes Linux-Fenster, z. B. den Steam-Stream. Jedes Chef-OS hat einen eigenen.

signal verbunden(eintrag: Dictionary)
signal getrennt(grund: String)
signal neues_bild

var textur := ImageTexture.new()
var eintrag := {}
var bilder_pro_s := 0.0
var _rohr := {}
var _faden: Thread
var _halt := false
var _schloss := Mutex.new()
var _bild: Image
var _meldung := ""
var _pfad := ""
var _pause := 6


func laeuft() -> bool:
	return not eintrag.is_empty()


func takt_setzen() -> void:
	var r: int = Fenster.rate()
	_pause = clampi(300 / r, 3, 20)
	if laeuft():
		_befehl("r %d" % r)


func verbinden(e: Dictionary) -> void:
	trennen("")
	_pfad = "/dev/shm/frame-office-%d-%d" % [OS.get_process_id(), get_instance_id()]
	_rohr = OS.execute_with_pipe(Fenster.helfer(), ["spiegeln", e.display, e.id, _pfad, str(Fenster.rate())], false)
	if _rohr.is_empty():
		getrennt.emit("Der Fensterhelfer ließ sich nicht starten.")
		return
	eintrag = e
	_halt = false
	_meldung = ""
	_faden = Thread.new()
	_faden.start(_lesen)
	Fenster.anmelden(self)
	verbunden.emit(e)


func trennen(grund := "Getrennt.") -> void:
	if _faden:
		_halt = true
		_faden.wait_to_finish()
		_faden = null
	if _rohr:
		(_rohr.stdio as FileAccess).close()
		if OS.is_process_running(_rohr.pid):
			OS.kill(_rohr.pid)
		_rohr = {}
		for endung in [".0", ".1", ".2", ".kopf"]:
			if FileAccess.file_exists(_pfad + endung):
				DirAccess.remove_absolute(_pfad + endung)
	bilder_pro_s = 0
	if eintrag:
		eintrag = {}
		Fenster.abmelden(self)
		getrennt.emit(grund)


func _exit_tree() -> void:
	trennen("")


func _lesen() -> void:
	var letzte := 0
	while not _halt:
		var k := FileAccess.open(_pfad + ".kopf", FileAccess.READ)
		if k and k.get_length() >= 24:
			var b := k.get_buffer(24)
			var nummer := b.decode_u32(4)
			var platz := b.decode_u32(8)
			var w := b.decode_u32(12)
			var h := b.decode_u32(16)
			if nummer != letzte and b.decode_u32(20) == (nummer ^ platz ^ w ^ h) and platz < 3:
				var f := FileAccess.open("%s.%d" % [_pfad, platz], FileAccess.READ)
				if f:
					var daten := f.get_buffer(w * h * 4)
					if daten.size() == w * h * 4:
						letzte = nummer
						var bild := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, daten)
						_schloss.lock()
						_bild = bild
						_schloss.unlock()
		OS.delay_msec(_pause)


func _process(_dt: float) -> void:
	if not laeuft():
		return
	_schloss.lock()
	var bild := _bild
	_bild = null
	_schloss.unlock()
	if bild:
		if textur.get_size() == Vector2(bild.get_size()):
			textur.update(bild)
		else:
			textur.set_image(bild)
		neues_bild.emit()
	var aus := (_rohr.stdio as FileAccess).get_buffer(512).get_string_from_utf8()
	for z in aus.split("\n", false):
		if z.begins_with("fps "):
			bilder_pro_s = float(z.substr(4))
		elif z.begins_with("fehler ") or z.begins_with("ende "):
			_meldung = z.substr(z.find(" ") + 1) + "."
	if not OS.is_process_running(_rohr.pid):
		trennen("Das Fenster wurde geschlossen." if _meldung.is_empty() or "geschlossen" in _meldung else _meldung)


func _senden(z: String) -> void:
	if laeuft() and Einst.hole("eingaben"):
		_befehl(z)


func _befehl(z: String) -> void:
	var f: FileAccess = _rohr.stdio
	f.store_string(z + "\n")
	f.flush()


## Zeiger in Anteilen der Fensterfläche (0..1)
func zeiger(p: Vector2) -> void:
	_senden("m %d %d" % [int(p.x * textur.get_width()), int(p.y * textur.get_height())])


func klick(knopf: int, an: bool) -> void:
	_senden("%s %d" % ["d" if an else "u", knopf])


func rad(hoch: bool) -> void:
	klick(4 if hoch else 5, true)
	klick(4 if hoch else 5, false)


func taste(e: InputEventKey) -> void:
	var s := _keysym(e)
	if s:
		_senden("k %d %d" % [s, 1 if e.pressed else 0])


static func _keysym(e: InputEventKey) -> int:
	var fest := {
		KEY_ENTER: 0xff0d, KEY_KP_ENTER: 0xff8d, KEY_ESCAPE: 0xff1b, KEY_BACKSPACE: 0xff08, KEY_TAB: 0xff09, KEY_DELETE: 0xffff,
		KEY_LEFT: 0xff51, KEY_UP: 0xff52, KEY_RIGHT: 0xff53, KEY_DOWN: 0xff54, KEY_HOME: 0xff50, KEY_END: 0xff57, KEY_PAGEUP: 0xff55,
		KEY_PAGEDOWN: 0xff56, KEY_SHIFT: 0xffe1, KEY_CTRL: 0xffe3, KEY_ALT: 0xffe9, KEY_META: 0xffeb, KEY_SPACE: 0x20,
	}
	if fest.has(e.keycode):
		return fest[e.keycode]
	if e.keycode >= KEY_F1 and e.keycode <= KEY_F12:
		return 0xffbe + int(e.keycode) - int(KEY_F1)
	if e.unicode:
		return e.unicode if e.unicode < 0x100 else 0x01000000 + e.unicode
	return int(e.keycode) if e.keycode < 0x100 else 0
