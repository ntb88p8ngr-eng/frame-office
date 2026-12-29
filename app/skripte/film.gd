class_name Film
extends Node
## Spielt einen Film (MP4, WebM, OGV). Ein eigener Prozess (helfer/film.c) entpackt die Bilder in einen gemeinsamen Speicher,
## hier kommt nur das gerade passende auf die Grafikkarte: Das Büro läuft dabei unverändert flüssig weiter.
## Taktgeber ist der Ton, ohne Ton die Uhr. Bilder liegen als YUV in einer Textur, shader/film.gdshader rechnet sie um.

signal geaendert                   ## Zustand hat gewechselt
signal neues_bild
signal zu_ende

const ENDUNGEN := ["mp4", "m4v", "mov", "webm", "mkv", "ogv"]
const VORLAUF := 0.012             ## so viel früher darf ein Bild kommen: Bis es zu sehen ist, vergeht noch ein Bild der Brille

var pfad := ""
var zustand := "leer"              ## leer, laedt, laeuft, pause, ende, fehler
var meldung := ""
var mass := Vector2i.ZERO
var dauer := 0.0
var takt := 24.0
var ton := false
var textur := ImageTexture.new()
var farbraum := Vector2(709, 0)    ## 709 oder 601, 1: voller Wertebereich
var farbe := Color.BLACK           ## mittlere Farbe des Bildes, linear, ruhig nachgeführt: das Licht der Leinwand
var lautstaerke := 0.8
var raumanteil := 1.0              ## wie viel vom Ton dort ankommt, wo der Chef gerade ist
var schleife := false
var gezeigt := 0                   ## Bilder bisher, für den Selbsttest
var _uhr := 0.0
var _sprung := 0
var _rohr := {}
var _speicher := ""
var _faden: Thread
var _halt := false
var _schloss := Mutex.new()
var _bild: Image
var _bild_farbe := Color.BLACK
var _ziel_farbe := Color.BLACK
var _letztes_kam := false
var _steht := true                 ## die Uhr steht: angehalten oder nach einem Sprung noch ohne Bild
var _wartet := false               ## nach einem Sprung: Uhr und Ton gehen erst mit dem ersten Bild weiter
var _wartet_seit := 0
var _bild_sprung := 0
var _spieler: AudioStreamPlayer
var _nummer := 0


static func helfer() -> String:
	var p := OS.get_executable_path().get_base_dir().path_join("frame-office-film")
	return p if FileAccess.file_exists(p) else ProjectSettings.globalize_path("res://").path_join("../helfer/build/frame-office-film").simplify_path()


static func ist_film(name_: String) -> bool:
	return name_.get_extension().to_lower() in ENDUNGEN


func _ready() -> void:
	_spieler = AudioStreamPlayer.new()
	add_child(_spieler)


func _exit_tree() -> void:
	schliessen()


## Ein Standbild, höchstens so breit. null, wenn die Datei kein Film ist.
static func standbild(datei: String, sekunde: float, breite: int) -> Image:
	var aus := OS.get_user_data_dir().path_join("standbild-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var e := await Shell.warte(["timeout", "20", helfer(), "bild", datei, "%.3f" % sekunde, str(breite), aus])
	var t := String(e.text).strip_edges().split(" ")
	var b := FileAccess.get_file_as_bytes(aus) if FileAccess.file_exists(aus) else PackedByteArray()
	DirAccess.remove_absolute(aus)
	if int(e.code) != 0 or t.size() != 2 or b.size() != int(t[0]) * int(t[1]) * 3 or b.is_empty():
		return null
	return Image.create_from_data(int(t[0]), int(t[1]), false, Image.FORMAT_RGB8, b)


## {"mass", "takt", "dauer", "ton"} oder leer, wenn sich die Datei nicht lesen lässt
static func angaben(datei: String) -> Dictionary:
	var e := await Shell.warte(["timeout", "20", helfer(), "info", datei])
	var t := String(e.text).strip_edges().split(" ")
	if int(e.code) != 0 or t.size() != 5 or int(t[0]) < 2:
		return {}
	return {"mass": Vector2i(int(t[0]), int(t[1])), "takt": float(t[2]), "dauer": float(t[3]), "ton": t[4] == "1"}


func laeuft() -> bool:
	return zustand == "laeuft"


func offen() -> bool:
	return zustand in ["laeuft", "pause", "ende"]


func _wechsel(z: String, text := "") -> void:
	zustand = z
	_steht = z != "laeuft" or _wartet
	meldung = text
	geaendert.emit()


# ------------------------------------------------------------------ Öffnen und schließen
func oeffnen(datei: String, ab := 0.0) -> bool:
	schliessen()
	_nummer += 1
	var nr := _nummer
	pfad = datei
	_wechsel("laedt")
	if not FileAccess.file_exists(helfer()):
		_wechsel("fehler", "Der Filmhelfer fehlt in dieser Fassung.")
		return false
	var a := await angaben(datei)
	if nr != _nummer:
		return false
	if a.is_empty():
		_wechsel("fehler", "Diese Datei lässt sich nicht abspielen. Es gehen MP4 (H.264), WebM und OGV.")
		return false
	mass = a.mass
	takt = a.takt
	dauer = a.dauer
	ton = a.ton
	var klang: AudioStreamWAV
	if ton:
		var wav := OS.get_user_data_dir().path_join("filmton-%d-%d.wav" % [OS.get_process_id(), nr])
		await Shell.warte(["timeout", "120", helfer(), "ton", datei, wav])
		klang = await Shell.im_hintergrund(_wav.bind(wav))
		DirAccess.remove_absolute(wav)
		if nr != _nummer:
			return false
	_spieler.stream = klang
	_speicher = "/dev/shm/frame-office-film-%d-%d" % [OS.get_process_id(), nr]
	_rohr = OS.execute_with_pipe(helfer(), ["spielen", datei, _speicher], false)
	if _rohr.is_empty():
		_wechsel("fehler", "Der Filmhelfer ließ sich nicht starten.")
		return false
	_uhr = clampf(ab, 0.0, maxf(0.0, dauer - 0.1))
	_sprung = 1 if _uhr > 0.0 else 0
	gezeigt = 0
	_halt = false
	_wartet = false
	_letztes_kam = false
	_faden = Thread.new()
	_faden.start(_lesen.bind(_speicher))
	# Mit dem ersten Bild geht es los, nicht vorher
	var frist := Time.get_ticks_msec() + 8000
	while nr == _nummer and gezeigt == 0 and Time.get_ticks_msec() < frist and OS.is_process_running(int(_rohr.get("pid", 0))):
		await get_tree().process_frame
	if nr != _nummer:
		return false
	if gezeigt == 0:
		schliessen()
		_wechsel("fehler", "Der Film ließ sich nicht lesen.")
		return false
	_wechsel("pause")
	return true


static func _wav(p: String) -> AudioStreamWAV:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() < 48:
		return null
	f.seek(44)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 48000
	w.stereo = true
	w.data = f.get_buffer(f.get_length() - 44)
	return w


func schliessen() -> void:
	_nummer += 1
	if _faden:
		_halt = true
		_faden.wait_to_finish()
		_faden = null
	if _rohr:
		(_rohr.stdio as FileAccess).close()
		if OS.is_process_running(_rohr.pid):
			OS.kill(_rohr.pid)
		_rohr = {}
	if _speicher and FileAccess.file_exists(_speicher):
		DirAccess.remove_absolute(_speicher)
	_speicher = ""
	if _spieler:
		_spieler.stop()
		_spieler.stream = null
	_bild = null
	_ziel_farbe = Color.BLACK
	pfad = ""
	if zustand != "leer":
		_wechsel("leer")


# ------------------------------------------------------------------ Steuern
func spielen() -> void:
	if not offen() or zustand == "laeuft":
		return
	if zustand == "ende":
		springen(0.0)
		_wartet = true
		_wartet_seit = Time.get_ticks_msec()
	_wechsel("laeuft")
	if not _wartet:
		_ton_ab(_uhr)


func pause() -> void:
	if zustand == "laeuft":
		_spieler.stop()
		_wechsel("pause")


func umschalten() -> void:
	if laeuft():
		pause()
	else:
		spielen()


func springen(t: float) -> void:
	if not offen():
		return
	_uhr = clampf(t, 0.0, maxf(0.0, dauer - 0.05))
	_schloss.lock()
	_sprung += 1
	_letztes_kam = false
	_schloss.unlock()
	if laeuft():
		_spieler.stop()
		_wartet = true
		_steht = true
		_wartet_seit = Time.get_ticks_msec()
	elif zustand == "ende":
		_wechsel("pause")


func stelle() -> float:
	return _uhr


func _ton_ab(t: float) -> void:
	var w := _spieler.stream as AudioStreamWAV
	if w and t < w.get_length() - 0.02:
		_spieler.play(t)
	else:
		_spieler.stop()


func _process(dt: float) -> void:
	_schloss.lock()
	var b := _bild
	_bild = null
	var vom := _bild_sprung
	if b:
		_ziel_farbe = _bild_farbe
	_schloss.unlock()
	if b:
		if Vector2i(textur.get_size()) == b.get_size():
			textur.update(b)
		else:
			textur.set_image(b)
		gezeigt += 1
		neues_bild.emit()
	farbe = farbe.lerp(_ziel_farbe if offen() else Color.BLACK, 1.0 - exp(-dt * 9.0))
	if zustand != "laeuft":
		return
	if _wartet:
		if (b == null or vom != _sprung) and Time.get_ticks_msec() - _wartet_seit < 2500:
			return
		_wartet = false
		_steht = false
		_ton_ab(_uhr)
	_spieler.volume_db = linear_to_db(maxf(lautstaerke * lautstaerke * raumanteil, 0.0001))
	_uhr += dt
	if _spieler.playing:
		var t := _spieler.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		var ab := t - _uhr
		_uhr = t if absf(ab) > 0.15 else _uhr + ab * minf(1.0, dt * 4.0)      # sanft an den Ton angleichen, sonst springen einzelne Bilder
	if _uhr >= dauer + 0.05 or _letztes_kam and _uhr >= dauer - 1.0 / takt and not _spieler.playing:
		if schleife:
			springen(0.0)
			return
		_uhr = dauer
		_spieler.stop()
		_wechsel("ende")
		zu_ende.emit()


# ------------------------------------------------------------------ Bilder holen (eigener Faden)
func _lesen(datei: String) -> void:
	var letzte := 0
	while not _halt:
		OS.delay_msec(4)
		if not FileAccess.file_exists(datei):
			continue
		var f := FileAccess.open(datei, FileAccess.READ_WRITE)
		if f == null or f.get_length() < 4096:
			continue
		_schloss.lock()
		var sprung := _sprung
		_schloss.unlock()
		var jetzt := _uhr + (0.0 if _steht else VORLAUF)
		f.seek(64)
		f.store_double(jetzt)
		f.store_32(sprung)
		f.flush()
		f.seek(0)
		var k := f.get_buffer(128 + 32 * 6)
		if k.size() < 320 or k.decode_u32(0) != 0x4d4c4946:
			continue
		var w := k.decode_u32(4)
		var h := k.decode_u32(8)
		var best := -1
		var zeit := -1.0
		var frueh := -1                     # nach einem Sprung: das erste Bild, auch wenn es erst gleich dran wäre
		for i in mini(k.decode_u32(12), 6):
			var o := 128 + 32 * i
			if k.decode_u32(o) == 0 or k.decode_u32(o + 4) != sprung:
				continue
			var t := k.decode_double(o + 8)
			if t <= jetzt + 0.0005 and t > zeit:
				best = i
				zeit = t
			elif frueh < 0 or t < k.decode_double(128 + 32 * frueh + 8):
				frueh = i
		if k.decode_u32(24) == 1:
			_letztes_kam = true
		if best < 0 and _steht:
			best = frueh
		if best < 0:
			continue
		var nummer := k.decode_u32(128 + 32 * best)
		if nummer == letzte:
			continue
		f.seek(4096 + best * (w * h * 3 / 2))
		var daten := f.get_buffer(w * h * 3 / 2)
		f.seek(128 + 32 * best)
		if daten.size() != w * h * 3 / 2 or f.get_32() != nummer:
			continue                          # inzwischen überschrieben
		letzte = nummer
		var b := Image.create_from_data(w, h * 3 / 2, false, Image.FORMAT_L8, daten)
		var mittel := _mittel(daten, w, h, k.decode_u32(16), k.decode_u32(20) == 1)
		_schloss.lock()
		_bild = b
		_bild_sprung = sprung
		_bild_farbe = mittel
		farbraum = Vector2(k.decode_u32(16), k.decode_u32(20))
		_schloss.unlock()


## Mittlere Farbe aus 12 x 8 Stellen, linear
static func _mittel(d: PackedByteArray, w: int, h: int, raum: int, voll: bool) -> Color:
	var y := 0.0
	var u := 0.0
	var v := 0.0
	for j in 8:
		for i in 12:
			var px := w * (2 * i + 1) / 24
			var py := h * (2 * j + 1) / 16
			y += d[py * w + px]
			var z := w * h + (py / 2) * w + px / 2
			u += d[z]
			v += d[z + w / 2]
	y = y / 96.0 / 255.0
	u = u / 96.0 / 255.0 - 0.5
	v = v / 96.0 / 255.0 - 0.5
	if not voll:
		y = (y - 0.0627) * 1.1644
		u *= 1.1384
		v *= 1.1384
	var c := Color(y + 1.402 * v, y - 0.344 * u - 0.714 * v, y + 1.772 * u) if raum == 601 else Color(y + 1.5748 * v, y - 0.1873 * u - 0.4681 * v, y + 1.8556 * u)
	return c.clamp().srgb_to_linear()
