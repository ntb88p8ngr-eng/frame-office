class_name Fensterspiegel
extends Node
## Spiegelt ein anderes Linux-Fenster, z. B. den Steam-Stream. Jedes Chef-OS hat einen eigenen.

signal verbunden(eintrag: Dictionary)
signal getrennt(grund: String)
signal neues_bild

var textur := ImageTexture.new()
var eintrag := {}
var bilder_pro_s := 0.0
var abgriff_ms := 0.0             ## so lange dauert es, ein Bild vom Fenster zu holen
var fein := 100                   ## Größe der übertragenen Bilder in Prozent; bei viel Bewegung kleiner
var fenstermass := Vector2.ZERO   ## Maß des Fensters selbst, unabhängig vom übertragenen Bild
var _letztes: Image
var vollbild := false             ## das Programm hat sich selbst auf Vollbild geschaltet
var vollbild_wechsel := 0
var flaechen: Array[Control] = [] ## Flächen im Chef-OS, die dieses Fenster zeigen können
var _rohr := {}
var _faden: Thread
var _halt := false
var _schloss := Mutex.new()
var _bild: Image
var _voll := Vector2i.ZERO
var _ziel := 0
var _angezeigt := 0
var _bild_bis := 0
var _meldung := ""
var _pfad := ""
var _pause := 6
var _rate := 0
var _maus := Vector2i(-9999, -9999)
var _taste_unten := false
var _text := ""                   ## wartet noch aufs Tippen
var _gehalten := {}               ## Stelle der Taste -> Befehl, der sie wieder loslässt


func laeuft() -> bool:
	return not eintrag.is_empty()


## Ist das Fenster gerade irgendwo zu sehen?
func zu_sehen() -> bool:
	var s := get_parent() as Schirm
	if s:
		return s.is_visible_in_tree()
	return flaechen.any(func(f: Control) -> bool: return is_instance_valid(f) and f.is_visible_in_tree())


## Zeigt dieser Bildschirm das Fenster?
func gehoert_zu(s: Schirm) -> bool:
	return s != null and (get_parent() == s or s.ansicht != get_tree().root and is_inside_tree() and get_viewport() == s.ansicht)


func takt_setzen() -> void:
	var r: int = Fenster.rate(self)
	if r == _rate and laeuft():
		return
	_rate = r
	_pause = clampi(300 / r, 3, 20)
	if laeuft():
		_befehl("r %d" % r)


## 0: so fein wie möglich, höher: bei Bewegung immer kleiner übertragen
func grob_setzen(stufe: int) -> void:
	if laeuft():
		_befehl("s %d" % stufe)


func verbinden(e: Dictionary) -> void:
	if laeuft() and Programme.gleich(e, eintrag):
		aktivieren()
		return
	trennen("")
	_pfad = "/dev/shm/frame-office-%d-%d-%d" % [OS.get_process_id(), get_instance_id(), Time.get_ticks_usec()]
	_rate = Fenster.rate(self)
	_rohr = OS.execute_with_pipe(Fenster.helfer(), ["spiegeln", e.display, e.id, _pfad, str(_rate)], false)
	if _rohr.is_empty():
		getrennt.emit("Der Fensterhelfer ließ sich nicht starten.")
		return
	eintrag = e
	_bild_bis = Time.get_ticks_msec() + 6000
	fenstermass = Vector2(e.get("breite", 0), e.get("hoehe", 0))
	_halt = false
	_maus = Vector2i(-9999, -9999)
	_taste_unten = false
	_gehalten.clear()
	_text = ""
	_meldung = ""
	vollbild = false
	_faden = Thread.new()
	_faden.start(_lesen)
	Fenster.anmelden(self)
	verbunden.emit(e)
	aktivieren()


func bereit() -> bool:
	return _letztes != null


func aktivieren() -> void:
	if laeuft():
		if _angezeigt:
			_befehl("z %d" % _angezeigt)
		_senden("v")


func ruhen() -> void:
	_text = ""
	_gehalten.clear()
	_taste_unten = false
	_maus = Vector2i(-9999, -9999)
	if laeuft():
		_befehl("l")


func dialog_offen() -> bool:
	return laeuft() and (_angezeigt > 0 and _angezeigt != String(eintrag.id).hex_to_int() or eintrag.get("dialog", false))


func trennen(grund := "Getrennt.") -> void:
	if _rohr:
		_befehl("l")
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
	abgriff_ms = 0
	_letztes = null
	_bild = null
	_ziel = 0
	_angezeigt = 0
	_text = ""
	if textur.get_width() > 0:
		textur.set_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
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
		if k and k.get_length() >= 32:
			var b := k.get_buffer(mini(36, k.get_length()))
			if b.size() < 32 or b.decode_u32(0) != 0x46454e54:
				OS.delay_msec(_pause)
				continue
			var nummer := b.decode_u32(4)
			var platz := b.decode_u32(8)
			var w := b.decode_u32(12)
			var h := b.decode_u32(16)
			var voll := Vector2i(b.decode_u32(20), b.decode_u32(24))
			var ziel := b.decode_u32(32) if b.size() >= 36 else 0
			if nummer != letzte and b.decode_u32(28) == (nummer ^ platz ^ w ^ h ^ voll.x ^ voll.y ^ ziel) and platz < 3 and w > 0 and h > 0 and w * h <= 33554432:
				var f := FileAccess.open("%s.%d" % [_pfad, platz], FileAccess.READ)
				if f:
					var daten := f.get_buffer(w * h * 4)
					if daten.size() == w * h * 4:
						letzte = nummer
						var bild := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, daten)
						_schloss.lock()
						_bild = bild
						_voll = voll
						_ziel = ziel
						_schloss.unlock()
		OS.delay_msec(_pause)


func _process(_dt: float) -> void:
	if not laeuft():
		return
	_schloss.lock()
	var bild := _bild
	var ziel := _ziel
	_bild = null
	if bild:
		if ziel != _angezeigt:
			_angezeigt = ziel
			_maus = Vector2i(-9999, -9999)
			_taste_unten = false
			_text = ""
			_befehl("z %d" % ziel)
		fenstermass = Vector2(_voll)
	_schloss.unlock()
	if bild:
		if textur.get_size() == Vector2(bild.get_size()):
			textur.update(bild)
		else:
			textur.set_image(bild)
		_letztes = bild
		neues_bild.emit()
	if not laeuft():
		return
	if not bereit() and Time.get_ticks_msec() > _bild_bis:
		trennen("Kein Bild vom Fensterhelfer. Über „Fenster“ kannst du das Programm erneut auswählen.")
		return
	if _text:
		_weiter_tippen()
	var aus := (_rohr.stdio as FileAccess).get_buffer(512).get_string_from_utf8()
	for z in aus.split("\n", false):
		if z.begins_with("fps "):
			var t := z.split(" ")
			bilder_pro_s = float(t[1])
			if t.size() > 3:
				if float(t[2]) > 0.0:
					abgriff_ms = float(t[2])
				fein = int(t[3])
		elif z.begins_with("voll "):
			vollbild = z.ends_with("1")
			vollbild_wechsel += 1
		elif z.begins_with("fehler ") or z.begins_with("ende "):
			_meldung = z.substr(z.find(" ") + 1) + "."
	if not OS.is_process_running(_rohr.pid):
		trennen("Das Fenster wurde geschlossen." if _meldung.is_empty() or "geschlossen" in _meldung else _meldung)


## Grober Abdruck des Bildes, um zu sehen, ob sich etwas getan hat
func abdruck() -> PackedInt32Array:
	var a := PackedInt32Array()
	if _letztes:
		var g := _letztes.get_size()
		for y in 14:
			for x in 24:
				var c := _letztes.get_pixel(int((x + 0.5) * g.x / 24.0), int((y + 0.5) * g.y / 14.0))
				a.append(int(c.r * 31) << 10 | int(c.g * 31) << 5 | int(c.b * 31))
	return a


func _senden(z: String) -> void:
	if laeuft() and Einst.hole("eingaben"):
		_befehl(z)


func _befehl(z: String) -> void:
	var f: FileAccess = _rohr.stdio
	f.store_string(z + "\n")
	f.flush()


## Zeiger in Anteilen der Fensterfläche (0..1). Zittern um einen Punkt bleibt hier hängen: sonst blendet ein Video seine
## Bedienung nie aus. Vor einem Klick zählt die genaue Stelle.
func zeiger(p: Vector2, genau := false) -> void:
	if not bereit():
		return
	var q := Vector2i(p * fenstermass + Vector2(0.01, 0.01)).clamp(Vector2i.ZERO, Vector2i(fenstermass) - Vector2i.ONE)
	if not genau and (q == _maus or not _taste_unten and (q - _maus).length_squared() < 5):
		return
	_maus = q
	_senden("m %d %d" % [q.x, q.y])


func klick(knopf: int, an: bool) -> void:
	if knopf < 4:
		_taste_unten = an
	_senden("%s %d" % ["d" if an else "u", knopf])


func rad(hoch: bool) -> void:
	klick(4 if hoch else 5, true)
	klick(4 if hoch else 5, false)


## Waagerecht: Für X11 sind das die Knöpfe 6 und 7
func rad_quer(rechts: bool) -> void:
	klick(7 if rechts else 6, true)
	klick(7 if rechts else 6, false)


func taste(e: InputEventKey) -> void:
	# Beim Loslassen fehlt das Zeichen im Ereignis. Darum merkt sich jede Taste, was sie gedrückt hat, und lässt genau das los.
	# Sonst gälte „a“ im Helfer als gehalten, und jedes weitere „a“ ginge verloren.
	var stelle := int(e.physical_keycode)
	if not e.pressed:
		if _gehalten.has(stelle):
			var los: String = _gehalten[stelle]
			_gehalten.erase(stelle)
			if los:
				_senden(los)
			return
	elif _gehalten.has(stelle) and not e.echo:         # das Loslassen kam nie an
		if _gehalten[stelle]:
			_senden(_gehalten[stelle])
		_gehalten.erase(stelle)
	if e.unicode and Fenster.ist_stream(eintrag):      # dort zählt die Stelle der Taste, nicht das Zeichen
		var w := Tastenlayout.weg(Tastenlayout.aktuell(), String.chr(e.unicode))
		if w.size() == 1 and not w[0][1] and not w[0][2]:
			_senden("c %d %d" % [w[0][0], 1 if e.pressed else 0])
			if e.pressed:
				_gehalten[stelle] = "c %d 0" % w[0][0]
		elif e.pressed:
			_senden(_nach_stellen(String.chr(e.unicode)))
			_gehalten[stelle] = ""                     # schon losgelassen
		return
	var s := _keysym(e)
	if s:
		_senden("k %d %d" % [s, 1 if e.pressed else 0])
		if e.pressed:
			_gehalten[stelle] = "k %d 0" % s


## Schreibt Text ins Programm, Zeichen für Zeichen wie eine Tastatur. Das geht überall, auch wo Einfügen fehlt.
func tippen(t: String) -> void:
	t = t.replace("\r", "")
	var vorher := eintrag
	if "moonlight" in (String(eintrag.get("klasse", "")) + String(eintrag.get("titel", ""))).to_lower():
		Gemeinsam.setzen(t)                              # Moonlight tippt die Zwischenablage selbst auf dem PC
		await get_tree().create_timer(0.5).timeout
		if not is_same(vorher, eintrag):
			return
		for s: int in [0xffe3, 0xffe9, 0xffe1, 0x76]:
			_senden("k %d 1" % s)
		for s: int in [0x76, 0xffe1, 0xffe9, 0xffe3]:
			_senden("k %d 0" % s)
		return
	_text += t.left(20000)


## Zeichen als Tastenstellen, so wie die eingestellte Belegung sie hat
static func _nach_stellen(t: String) -> String:
	var z := ""
	for c in t:
		for w: Array in Tastenlayout.weg(Tastenlayout.aktuell(), c):
			var halten: Array = ([50] if w[1] else []) + ([108] if w[2] else [])
			for h: int in halten:
				z += "c %d 1\n" % h
			z += "c %d 1\nc %d 0\n" % [w[0], w[0]]
			for h: int in halten:
				z += "c %d 0\n" % h
	return z.strip_edges()


func _weiter_tippen() -> void:
	if Fenster.ist_stream(eintrag):                    # langsamer: Die Tasten gehen einzeln durchs Netz
		var stueck := _nach_stellen(_text.left(4))
		_text = _text.substr(4)
		if stueck:
			_senden(stueck)
		return
	var z := ""
	for c in _text.left(24):
		var u := c.unicode_at(0)
		var s := 0xff0d if u == 10 else 0xff09 if u == 9 else u if u < 0x100 else 0x01000000 + u
		z += "k %d 1\nk %d 0\n" % [s, s]
	_text = _text.substr(24)
	_senden(z.strip_edges())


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
	# Kürzel wie Strg+C: Der Tastencode ist immer groß, ein großes C hieße im Programm Strg+Umschalt+C
	if e.keycode >= KEY_A and e.keycode <= KEY_Z and not e.shift_pressed:
		return int(e.keycode) + 32
	return int(e.keycode) if e.keycode < 0x100 else 0
