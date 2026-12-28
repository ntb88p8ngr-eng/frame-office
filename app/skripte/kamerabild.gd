class_name Kamerabild
extends Node
## Bringt die Bilder der Brillenkameras zum Klarbild: startet den Helfer, liest neue Bilder, sucht die Kopfhaltung zum Zeitpunkt der
## Aufnahme und verteilt die Rechenschritte auf mehrere gezeigte Bilder. Die Aufnahmen bleiben im Arbeitsspeicher der Brille.

signal stand_geaendert

const TEXTE := {
	"aus": "", "suche": "Verbinde mit den Kameras …", "erlaubnis": "Die Brille fragt gleich, ob Frame Office die Kameras sehen darf. Bitte dort erlauben.",
	"abgelehnt": "Der Kamerazugriff ist abgelehnt. Du kannst ihn in Frame Camera Access wieder erlauben.", "fehlt": "Der Kameradienst Frame Camera Access ist nicht installiert oder läuft nicht.",
	"wartet": "Verbunden, warte auf das erste Bild …", "laeuft": "Klarbild läuft.", "grafik": "Diese Grafik kann das Klarbild nicht rechnen."}

var stand := "aus"
var genauer := ""
var klar: Klarbild
var bilder_pro_s := 0.0
var letztes := -1.0                      ## Sekunden seit dem letzten Bild, unter 0: noch keins
var kopf_quelle: Callable                ## Welt aus Kopf, jetzt
var boden_quelle: Callable
var gebraucht_ms := 0.0
var _rohr := {}
var _faden: Thread
var _halt := false
var _schloss := Mutex.new()
var _neu := []                           # [links, rechts, Zeit in µs der App-Uhr]
var _versatz := INF                      # App-Uhr minus CLOCK_MONOTONIC, in µs
var _haltungen: Array = []               # [App-Uhr in µs, Anzeigezeit der Brille in µs oder -1, Haltung]
var _schlange: Array[Callable] = []
var _pfad := ""
var _api: Object
var _zahl := 0
var _uhr := 0.0
var _neustart := 0.0


static func helfer() -> String:
	var p := OS.get_executable_path().get_base_dir().path_join("frame-office-kamera")
	if not FileAccess.file_exists(p):
		p = ProjectSettings.globalize_path("res://").path_join("../helfer/build/frame-office-kamera").simplify_path()
	return p if FileAccess.file_exists(p) else ""


## Der Kameradienst merkt sich die Erlaubnis je Programmpfad. Darum liegt der Helfer immer am selben Platz, auch nach Updates.
static func _bereitlegen() -> String:
	var von := helfer()
	if von.is_empty():
		return ""
	var ordner := OS.get_user_data_dir().path_join("helfer")
	DirAccess.make_dir_recursive_absolute(ordner)
	var nach := ordner.path_join("frame-office-kamera")
	if not FileAccess.file_exists(nach) or FileAccess.get_sha256(nach) != FileAccess.get_sha256(von):
		var zwischen := nach + ".neu"
		if DirAccess.copy_absolute(von, zwischen, 0x1c0) != OK or DirAccess.rename_absolute(zwischen, nach) != OK:
			return ""
	FileAccess.set_unix_permissions(nach, 0x1c0)          # nur für den eigenen Benutzer
	return nach


func starten() -> void:
	if stand != "aus":
		return
	_melden("suche")
	var m := Kameramass.new()
	m.laden()
	klar = Klarbild.new(m)
	klar.fein = Einst.hole("klar_fein")
	regler()
	RenderingServer.call_on_render_thread(func() -> void:
		klar.fehler = klar.aufbauen()
		if klar.fehler:
			(func() -> void: _melden("grafik", klar.fehler)).call_deferred())
	var x := XRServer.find_interface("OpenXR")
	if x != null and x.is_initialized() and ClassDB.class_exists("OpenXRAPIExtension") and ClassDB.can_instantiate("OpenXRAPIExtension"):
		_api = ClassDB.instantiate("OpenXRAPIExtension")
	_verbinden()


func _verbinden() -> void:
	var h := _bereitlegen()
	if h.is_empty():
		_melden("fehlt", "Der Kamerahelfer fehlt in dieser Fassung.")
		return
	var ort := OS.get_environment("XDG_RUNTIME_DIR")
	if ort.is_empty() or not DirAccess.dir_exists_absolute(ort):
		ort = "/dev/shm"
	_pfad = ort.path_join("frame-office-kamera-%d" % OS.get_process_id())
	_rohr = OS.execute_with_pipe(h, [_pfad], false)
	if _rohr.is_empty():
		_melden("fehlt", "Der Kamerahelfer ließ sich nicht starten.")
		return
	_halt = false
	_faden = Thread.new()
	_faden.start(_lesen.bind(Vector2i(klar.mass.mass)))


func beenden() -> void:
	_trennen()
	_schlange.clear()
	_neu.clear()
	_haltungen.clear()
	letztes = -1.0
	_versatz = INF
	if klar:
		var k := klar
		klar = null
		RenderingServer.call_on_render_thread(k.abbauen)
	_api = null
	_melden("aus")


func _trennen() -> void:
	_halt = true
	if _faden:
		_faden.wait_to_finish()
		_faden = null
	if _rohr:
		(_rohr.stdio as FileAccess).close()         # der Helfer räumt dann selbst auf und endet
		if OS.is_process_running(_rohr.pid):
			OS.kill(_rohr.pid)
		_rohr = {}


func _exit_tree() -> void:
	if stand != "aus":
		beenden()


func regler() -> void:
	if klar:
		klar.regler = Vector4(Einst.hole("klar_schaerfe"), Einst.hole("klar_kontrast"), Einst.hole("klar_helligkeit"), Einst.hole("klar_ruhe"))
		klar.feste_tiefe = -1.0 if Einst.hole("klar_tiefe") else 0.6


func _melden(s: String, t := "") -> void:
	if s == stand and t == genauer:
		return
	stand = s
	genauer = t
	stand_geaendert.emit()


func text() -> String:
	return TEXTE.get(stand, "") + ("\n" + genauer if genauer else "")


# ------------------------------------------------------------------ Bilder holen
func _lesen(mass: Vector2i) -> void:
	var letzte := 0
	var n := mass.x * mass.y
	while not _halt:
		var k := FileAccess.open(_pfad + ".kopf", FileAccess.READ)
		if k and k.get_length() >= 48:
			var b := k.get_buffer(48)
			var gesehen := Time.get_ticks_usec()
			var nummer := b.decode_u32(4)
			var platz := b.decode_u32(8)
			var g := Vector2i(b.decode_u32(12), b.decode_u32(16))
			if b.decode_u32(0) == 0x414b4f46 and nummer != letzte and g == mass and platz < 3 and b.decode_u32(44) == (nummer ^ platz ^ g.x ^ g.y ^ 0x414b4f46):
				var f := FileAccess.open("%s.%d" % [_pfad, platz], FileAccess.READ)
				if f and f.get_length() >= 2 * n:
					var l := f.get_buffer(n)
					var r := f.get_buffer(n)
					letzte = nummer
					einspeisen(l, r, b.decode_s64(24) / 1000, float(gesehen - b.decode_s64(32) / 1000))
		OS.delay_msec(2)


## Ein Bildpaar; mono_us: Zeitpunkt der Aufnahme nach CLOCK_MONOTONIC. Darf aus jedem Faden kommen.
func einspeisen(links: PackedByteArray, rechts: PackedByteArray, mono_us: int, uhr_ab: float) -> void:
	_schloss.lock()
	# Übergabe und Lesen liegen mal mehr, mal weniger auseinander: der kleinste Abstand ist der wahre. Langsam nachgeben, falls Uhren driften.
	_versatz = minf(_versatz + 2.0, uhr_ab) if is_finite(_versatz) else uhr_ab
	_neu = [links, rechts, mono_us]
	_schloss.unlock()


# ------------------------------------------------------------------ Haltung und Rechnen
func _merken() -> void:
	_haltungen.append([float(Time.get_ticks_usec()), float(_api.get_predicted_display_time()) / 1000.0 if _api else -1.0, kopf_quelle.call()])
	if _haltungen.size() > 60:
		_haltungen.pop_front()


## Für welchen Moment gilt eine Haltung? Die Brille sagt sie für den Augenblick voraus, in dem das Bild zu sehen ist.
func _wann(h: Array) -> float:
	if h[1] > 0 and is_finite(_versatz):
		var t: float = h[1] + _versatz
		if t > h[0] - 5e3 and t < h[0] + 1e5:
			return t
	return h[0] + 1.5e6 / maxf(Engine.get_frames_per_second(), 30.0)


## Haltung zu einer Zeit der App-Uhr, zwischen den gemerkten gemittelt
func haltung(t: float) -> Transform3D:
	var n := _haltungen.size()
	if n == 0:
		return kopf_quelle.call()
	for i in range(n - 1, -1, -1):
		var a := _wann(_haltungen[i])
		if t >= a or i == 0:
			if i == n - 1 or t < a:
				return _haltungen[i][2]
			return (_haltungen[i][2] as Transform3D).interpolate_with(_haltungen[i + 1][2], clampf((t - a) / maxf(_wann(_haltungen[i + 1]) - a, 1.0), 0.0, 1.0))
	return _haltungen[n - 1][2]


func _process(dt: float) -> void:
	if stand == "aus":
		return
	if _rohr:
		for z in (_rohr.stdio as FileAccess).get_buffer(512).get_string_from_utf8().split("\n", false):
			if z.begins_with("stand ") and stand != "grafik":
				var s := z.substr(6).split(" ", true, 1)
				_melden(s[0] if s[0] in TEXTE else "suche", s[1] if s.size() > 1 else "")
		if not OS.is_process_running(_rohr.pid):
			_trennen()
			_neustart = 3.0
	elif _neustart > 0:
		_neustart -= dt
		if _neustart <= 0:
			_verbinden()
	_merken()
	if letztes >= 0:
		letztes += dt
	_uhr += dt
	if _uhr >= 1.0:
		bilder_pro_s = _zahl / _uhr
		_zahl = 0
		_uhr = 0.0
	if klar == null or klar.fehler:
		return
	if _schlange.is_empty():
		_schloss.lock()
		var b := _neu
		_neu = []
		_schloss.unlock()
		if b:
			_planen(b)
	if _schlange:
		RenderingServer.call_on_render_thread(_schlange.pop_front())


func _planen(b: Array) -> void:
	var k := klar
	var h := haltung(float(b[2]) + _versatz + float(Einst.hole("klar_versatz")) * 1000.0)
	var boden: float = boden_quelle.call()
	_zahl += 1
	letztes = 0.0
	if not k.bereit:
		_schlange.append(func() -> void:
			k.hochladen(b[0], b[1])
			k.tiefe_rechnen(h, boden))
		_schlange.append(k.kamera_rechnen.bind(0, h))
		_schlange.append(k.kamera_rechnen.bind(1, h))
		return
	_schlange.append(func() -> void:
		k.hochladen(b[0], b[1])
		k.kamera_rechnen(0, h))
	_schlange.append(k.kamera_rechnen.bind(1, h))
	_schlange.append(k.tiefe_rechnen.bind(h, boden))
