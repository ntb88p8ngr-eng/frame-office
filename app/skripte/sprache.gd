extends Node
## Sprechen und zuhören. Autoload "Sprache".
## Zuhören: mit dem Spracherkenner auf der Brille (starter/sprache-holen.sh, ohne Netz), sonst über einen OpenAI-Key.
## Vorlesen: über den OpenAI-Key.
## Vorgelesen wird immer nacheinander, nie gleichzeitig, und nie während das Mikrofon an ist.

signal zustand(z: String)
signal spricht(wer: Object, an: bool)      ## jemand beginnt oder endet, für Mundbewegung und Anzeige
signal vorgelesen(nr: int)                 ## dieser Text ist durch, auch wenn er übersprungen wurde

const STIMMEN := ["alloy", "ash", "coral", "echo", "fable", "nova", "onyx", "sage", "shimmer"]
const MAX_AUFNAHME := 60.0

var besitzer: Object
var _z := ""
var _mikro: AudioStreamPlayer
var _aufnahme: AudioEffectRecord
var _fertig := Callable()
var _seit := 0.0
var ort := Callable()              ## (wer) -> Node3D: von dort kommt die Stimme. Ohne Ort klingt sie direkt am Ohr.
var pegel := 0.0
var _selbst := false               ## hört nach einer Sprechpause von allein auf
var _ruhepegel := 1.0
var _gesprochen := 0.0
var _still := 0.0
var _lausch: AudioEffectCapture
var _reihe: Array[Dictionary] = []
var _nr := 0
var _redet := {}
var _spieler: Node
var _holt := false
var _geduld := 1.5                 ## so lange Stille beendet eine Aufnahme, die von selbst aufhört
var laedt := false                 ## der Spracherkenner wird gerade geladen
var ladefehler := ""
var hoerfehler := ""               ## warum die letzte Aufnahme keinen Text ergab, wenn es nicht an der Stille lag


func _ready() -> void:
	Ki.schluessel_geaendert.connect(func(_a: String) -> void: zustand.emit(_z))


## Kann vorlesen
func bereit() -> bool:
	return Ki.schluessel("openai") != ""


## Kann zuhören
func hoert() -> bool:
	return offline() or bereit()


# ------------------------------------------------------------------ Spracherkenner auf der Brille
func ordner() -> String:
	var o := OS.get_environment("FRAME_OFFICE_SPRACHE")
	if o:
		return o
	o = OS.get_environment("XDG_DATA_HOME")
	return (o if o else OS.get_environment("HOME").path_join(".local/share")).path_join("frame-office-sprache")


func offline() -> bool:
	return FileAccess.file_exists(ordner().path_join("fertig"))


## Lädt den Spracherkenner. Leer, wenn es geklappt hat, sonst der Grund.
func laden() -> String:
	if laedt:
		return ""
	laedt = true
	ladefehler = ""
	zustand.emit(_z)
	var e := await Shell.warte(["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "bash", Programme.skript("sprache-holen.sh")], true)
	laedt = false
	if e.code != 0:
		var z := String(e.text).strip_edges().split("\n")
		ladefehler = z[-1].left(200) if z[-1] else "Der Download hat nicht geklappt."
	zustand.emit(_z)
	return ladefehler


## Anteil des Downloads, 0 bis 1
func geladen() -> float:
	var n := 0
	for d: String in ["programm.tar.bz2", "modell.tar.bz2"]:
		var f := FileAccess.open(ordner().path_join("laden").path_join(d), FileAccess.READ)
		if f:
			n += f.get_length()
	return clampf(n / 516.2e6, 0.0, 1.0)


func entfernen() -> void:
	await Shell.warte(["bash", Programme.skript("sprache-holen.sh"), "weg"], true)
	zustand.emit(_z)


func nimmt_auf() -> bool:
	return _z == "auf"


func text_zustand() -> String:
	return {"auf": "Ich höre zu … tippe nochmal aufs Mikrofon, wenn du fertig bist.", "schreibt": "Verstehe …"}.get(_z, "")


func _setze(z: String) -> void:
	_z = z
	zustand.emit(z)


## Fängt gleich an zuzuhören und hört nach einer Sprechpause selbst auf
func zuhoeren(wer: Object, fertig: Callable) -> void:
	if _z == "" and hoert():
		umschalten(wer, fertig)
		_selbst = true


## Diktat: Der erste Aufruf nimmt auf, ein zweiter beendet. Eine längere Sprechpause beendet auch.
func diktieren(wer: Object, fertig: Callable) -> void:
	var neu := _z == ""
	umschalten(wer, fertig)
	if neu and _z == "auf":
		_selbst = true
		_geduld = 2.2


## Aufnahme verwerfen, z. B. wenn die Tafel zugeht
func abbrechen(wer: Object) -> void:
	if _z == "auf" and besitzer == wer:
		_fertig = Callable()
		_aufnahme.set_recording_active(false)
		_mikro.stop()
		_setze("")


func umschalten(wer: Object, fertig: Callable) -> void:
	_selbst = false
	_geduld = 1.5
	if _z == "auf":
		_stoppen()
	elif _z == "":
		besitzer = wer
		_fertig = fertig
		_starten()


func _starten() -> void:
	if AudioServer.get_bus_index("Mikro") < 0:
		AudioServer.add_bus()
		var b := AudioServer.bus_count - 1
		AudioServer.set_bus_name(b, "Mikro")
		_aufnahme = AudioEffectRecord.new()
		AudioServer.add_bus_effect(b, _aufnahme)
		_lausch = AudioEffectCapture.new()
		AudioServer.add_bus_effect(b, _lausch)
		AudioServer.set_bus_mute(b, true)
		_mikro = AudioStreamPlayer.new()
		_mikro.stream = AudioStreamMicrophone.new()
		_mikro.bus = "Mikro"
		add_child(_mikro)
	_mikro.play()
	_aufnahme.set_recording_active(true)
	_seit = 0
	_ruhepegel = 1.0
	_gesprochen = 0.0
	_still = 0.0
	_lausch.clear_buffer()
	_setze("auf")


func _process(dt: float) -> void:
	if _z == "auf":
		_seit += dt
		var s := _lausch.get_buffer(_lausch.get_frames_available())
		var laut := 0.0
		for i in range(0, s.size(), 8):
			laut += s[i].x * s[i].x
		if s and _pause_erkannt(sqrt(laut / ceilf(s.size() / 8.0)), dt) and _selbst:
			_stoppen()
		elif _seit > MAX_AUFNAHME or not is_instance_valid(besitzer):
			_stoppen()


## Merkt, wann jemand gesprochen hat und dann still ist. Der Grundpegel passt sich dem Raum an.
func _pause_erkannt(laut: float, dt: float) -> bool:
	pegel = clampf(laut * 6.0, 0, 1)
	_ruhepegel = minf(_ruhepegel, laut + 0.0005) if _seit < 0.4 or laut < _ruhepegel else minf(_ruhepegel * (1.0 + dt * 0.4), 0.05)
	if laut > maxf(0.012, _ruhepegel * 3.0):
		_gesprochen += dt
		_still = 0.0
	else:
		_still += dt
	return (_gesprochen > 0.35 and _still > _geduld) or (_gesprochen <= 0.35 and _seit > 9.0)


func _stoppen() -> void:
	var w := _aufnahme.get_recording()
	_aufnahme.set_recording_active(false)
	_mikro.stop()
	hoerfehler = ""
	if w == null or w.data.size() < 8000 or not is_instance_valid(besitzer) or (_selbst and _gesprochen <= 0.35):
		hoerfehler = "Ich habe nichts gehört."
		_setze("")
		return
	_setze("schreibt")
	var t := await hoeren(wav(w))
	_setze("")
	if _fertig.is_valid():
		_fertig.call(t)
	_naechster()


## WAV mit 16 Bit, mono und 16 kHz: klein genug für schnelles Hochladen
static func wav(w: AudioStreamWAV) -> PackedByteArray:
	var kanaele := 2 if w.stereo else 1
	var breite := 2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1
	var schritt := float(w.mix_rate) / 16000.0
	var n := int(w.data.size() / (kanaele * breite) / schritt)
	var d := PackedByteArray()
	d.resize(44 + n * 2)
	d.encode_u32(0, 0x46464952); d.encode_u32(4, 36 + n * 2); d.encode_u32(8, 0x45564157); d.encode_u32(12, 0x20746d66)
	d.encode_u32(16, 16); d.encode_u16(20, 1); d.encode_u16(22, 1); d.encode_u32(24, 16000); d.encode_u32(28, 32000)
	d.encode_u16(32, 2); d.encode_u16(34, 16); d.encode_u32(36, 0x61746164); d.encode_u32(40, n * 2)
	for i in n:
		var q := int(i * schritt) * kanaele * breite
		d.encode_s16(44 + i * 2, w.data.decode_s16(q) if breite == 2 else w.data.decode_s8(q) * 256)
	return d


func hoeren(ton: PackedByteArray) -> String:
	if offline():
		return await _hier(ton)
	for m in ["gpt-4o-mini-transcribe", "whisper-1"]:
		var g := "frameoffice%d" % Time.get_ticks_usec()
		var b := PackedByteArray()
		for f: Array in [["model", m], ["response_format", "json"]]:
			b.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [g, f[0], f[1]]).to_utf8_buffer())
		b.append_array(("--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"a.wav\"\r\nContent-Type: audio/wav\r\n\r\n" % g).to_utf8_buffer())
		b.append_array(ton)
		b.append_array(("\r\n--%s--\r\n" % g).to_utf8_buffer())
		var e: Dictionary = await KiAnfrage.new().senden_roh(Ki.url("openai") + "/audio/transcriptions",
			["Authorization: Bearer " + Ki.schluessel("openai"), "Content-Type: multipart/form-data; boundary=" + g], b)
		if e.code == 200:
			var d: Variant = JSON.parse_string(e.text)
			return String(d.get("text", "")).strip_edges() if d is Dictionary else ""
		if e.code not in [400, 403, 404]:
			break
	hoerfehler = "OpenAI hat nicht geantwortet."
	return ""


## Erkennt die Aufnahme auf der Brille. Sie liegt nur dafür kurz im Arbeitsspeicher.
func _hier(ton: PackedByteArray) -> String:
	var p := "/dev/shm/frame-office-sprache-%d.wav" % OS.get_process_id()
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		hoerfehler = "Die Aufnahme ließ sich nicht ablegen."
		return ""
	FileAccess.set_unix_permissions(p, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	f.store_buffer(ton)
	f.close()
	var m := ordner().path_join("modell")
	var e := await Shell.warte(["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "timeout", "90", ordner().path_join("bin/sherpa-onnx-offline"),
		"--num-threads=%d" % clampi(OS.get_processor_count() / 2, 2, 4), "--model-type=nemo_transducer", "--encoder=" + m.path_join("encoder.int8.onnx"),
		"--decoder=" + m.path_join("decoder.int8.onnx"), "--joiner=" + m.path_join("joiner.int8.onnx"), "--tokens=" + m.path_join("tokens.txt"), p], true)
	DirAccess.remove_absolute(p)
	for z in String(e.text).split("\n"):
		if z.begins_with("{"):
			var d: Variant = JSON.parse_string(z)
			if d is Dictionary and d.has("text"):
				var t := String(d.text).strip_edges()
				if t.is_empty():
					hoerfehler = "Ich habe nichts verstanden."
				return t
	hoerfehler = "Der Spracherkenner ist nicht angelaufen."
	return ""


# ------------------------------------------------------------------ Vorlesen
## Stellt den Text in die Reihe. Rückgabe: Nummer für das Signal vorgelesen, 0 = keine Stimme verfügbar.
func vorlesen(text: String, stimme: String, wer: Object = null) -> int:
	if not bereit():
		return 0
	_nr += 1
	_reihe.append({"nr": _nr, "text": text, "stimme": stimme, "wer": wer})
	_naechster()
	return _nr


## Alles von dieser Person abbrechen, auch was noch wartet
func verstummen(wer: Object) -> void:
	for r in _reihe.filter(func(x: Dictionary) -> bool: return x.wer == wer):
		_reihe.erase(r)
		vorgelesen.emit(r.nr)
	if _redet and _redet.wer == wer:
		if is_instance_valid(_spieler):
			_spieler.queue_free()
		_ende_rede()


func redet(wer: Object) -> bool:
	return not _redet.is_empty() and _redet.wer == wer


func _naechster() -> void:
	if _redet or _holt or _reihe.is_empty() or _z != "":
		return
	var r: Dictionary = _reihe.pop_front()
	_redet = r
	_holt = true
	var s := await _ton(r.text, r.stimme)
	_holt = false
	if _redet != r:                # inzwischen abgebrochen
		_naechster()
		return
	if s == null:
		_ende_rede()
		return
	while _z != "":                # nicht ins Mikrofon hineinreden
		await zustand
	if _redet != r:
		_naechster()
		return
	var wo: Variant = ort.call(r.wer) if ort.is_valid() and is_instance_valid(r.wer) else null
	if wo is Node3D:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 24.0
		_spieler = p
		wo.add_child(p)
	else:
		_spieler = AudioStreamPlayer.new()
		add_child(_spieler)
	_spieler.set("stream", s)
	_spieler.connect("finished", _ende_rede)
	_spieler.tree_exiting.connect(func() -> void:
		if _redet == r:
			_ende_rede())
	_spieler.call("play")
	spricht.emit(r.wer, true)


func _ende_rede() -> void:
	if _redet.is_empty():
		return
	var r := _redet
	_redet = {}
	if is_instance_valid(_spieler):
		_spieler.queue_free()
	_spieler = null
	spricht.emit(r.wer if is_instance_valid(r.wer) else null, false)
	vorgelesen.emit(r.nr)
	_naechster.call_deferred()


## Text als Tonspur. Code und Überlänge fallen weg.
func _ton(text: String, stimme: String) -> AudioStream:
	var t := RegEx.create_from_string("```[\\s\\S]*?```").sub(text, " ", true)
	t = RegEx.create_from_string("[*_#`>|]").sub(t, "", true).strip_edges()
	if t.length() > 1200:
		t = t.left(1200).rsplit(".", true, 1)[0] + "."
	if t.is_empty():
		return null
	for m in ["gpt-4o-mini-tts", "tts-1"]:
		var e: Dictionary = await KiAnfrage.new().senden(Ki.url("openai") + "/audio/speech", Ki.kopf("openai"),
			{"model": m, "voice": stimme if stimme in STIMMEN else "alloy", "input": t, "response_format": "mp3"})
		if e.code == 200:
			var s := AudioStreamMP3.new()
			s.data = e.roh
			return s if s.get_length() > 0 else null
		if e.code not in [400, 403, 404]:
			break
	return null
