extends Node
## Sprechen und zuhören über einen OpenAI-Key (Transkription und Sprachausgabe). Autoload "Sprache".

signal zustand(z: String)

const STIMMEN := ["alloy", "ash", "coral", "echo", "fable", "nova", "onyx", "sage", "shimmer"]
const MAX_AUFNAHME := 60.0

var besitzer: Object
var _z := ""
var _mikro: AudioStreamPlayer
var _aufnahme: AudioEffectRecord
var _fertig := Callable()
var _seit := 0.0


func _ready() -> void:
	Ki.schluessel_geaendert.connect(func(_a: String) -> void: zustand.emit(_z))


func bereit() -> bool:
	return Ki.schluessel("openai") != ""


func nimmt_auf() -> bool:
	return _z == "auf"


func text_zustand() -> String:
	return {"auf": "Ich höre zu … tippe nochmal aufs Mikrofon, wenn du fertig bist.", "schreibt": "Verstehe …"}.get(_z, "")


func _setze(z: String) -> void:
	_z = z
	zustand.emit(z)


func umschalten(wer: Object, fertig: Callable) -> void:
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
		AudioServer.set_bus_mute(b, true)
		_mikro = AudioStreamPlayer.new()
		_mikro.stream = AudioStreamMicrophone.new()
		_mikro.bus = "Mikro"
		add_child(_mikro)
	_mikro.play()
	_aufnahme.set_recording_active(true)
	_seit = 0
	_setze("auf")


func _process(dt: float) -> void:
	if _z == "auf":
		_seit += dt
		if _seit > MAX_AUFNAHME or not is_instance_valid(besitzer):
			_stoppen()


func _stoppen() -> void:
	var w := _aufnahme.get_recording()
	_aufnahme.set_recording_active(false)
	_mikro.stop()
	if w == null or w.data.size() < 8000 or not is_instance_valid(besitzer):
		_setze("")
		return
	_setze("schreibt")
	var t := await hoeren(wav(w))
	_setze("")
	if _fertig.is_valid():
		_fertig.call(t)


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
	return ""


## Liest den Text vor. Code und Überlänge fallen weg.
func sagen(text: String, stimme: String, wo: Node3D) -> AudioStreamPlayer3D:
	if not bereit():
		return null
	var t := RegEx.create_from_string("```[\\s\\S]*?```").sub(text, " ", true)
	t = RegEx.create_from_string("[*_#`>|]").sub(t, "", true).strip_edges()
	if t.length() > 700:
		t = t.left(700).rsplit(".", true, 1)[0] + "."
	if t.is_empty():
		return null
	for m in ["gpt-4o-mini-tts", "tts-1"]:
		var e: Dictionary = await KiAnfrage.new().senden(Ki.url("openai") + "/audio/speech", Ki.kopf("openai"),
			{"model": m, "voice": stimme if stimme in STIMMEN else "alloy", "input": t, "response_format": "mp3"})
		if e.code == 200 and is_instance_valid(wo):
			var s := AudioStreamMP3.new()
			s.data = e.roh
			var p := AudioStreamPlayer3D.new()
			p.stream = s
			p.unit_size = 4.0
			p.max_distance = 16.0
			wo.add_child(p)
			p.play()
			p.finished.connect(p.queue_free)
			return p
		if e.code not in [400, 403, 404]:
			break
	return null
