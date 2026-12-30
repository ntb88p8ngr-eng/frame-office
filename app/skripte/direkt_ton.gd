class_name DirektTon
extends RefCounted
## Realtime liefert PCM16 mono. Ein kleiner Puffer gleicht Jitter aus, während weitere Daten eintreffen.
const RATE := 24000

var _spieler: Node
var _ton: AudioStreamGeneratorPlayback
var _frei := 0
var _pakete: Array[PackedByteArray] = []
var _seite := 0
var _offen := 0
var _start := 0
var _ende := 0


## Das Frame-Mikrofon liefert 16 kHz. Gerade Blocklängen vermeiden Drift an der 3:2-Grenze.
static func pcm(p: PackedFloat32Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(p.size() * 3)
	for i in range(0, p.size() - 1, 2):
		var x := p[i]
		var y := p[i + 1]
		var z := p[mini(i + 2, p.size() - 1)]
		b.encode_s16(i * 3, int(clampf(x, -1.0, 1.0) * 32767))
		b.encode_s16(i * 3 + 2, int(clampf((x + 2 * y) / 3, -1.0, 1.0) * 32767))
		b.encode_s16(i * 3 + 4, int(clampf((2 * y + z) / 3, -1.0, 1.0) * 32767))
	return b


func anhaengen(b: PackedByteArray) -> bool:
	if not b or b.size() % 2 or _offen + b.size() > RATE * 2 * 90:
		return false
	if not _offen:
		_start = Time.get_ticks_msec()
	_pakete.append(b)
	_offen += b.size()
	return true


func spielt() -> bool:
	return is_instance_valid(_spieler)


func _starten(wer: Node) -> bool:
	var ort: Variant = Sprache.ort.call(wer) if Sprache.ort.is_valid() else null
	var g := AudioStreamGenerator.new()
	g.mix_rate = RATE
	g.buffer_length = 0.32
	if ort is Node3D:
		var s := AudioStreamPlayer3D.new()
		s.unit_size = 4.0
		s.max_distance = 24.0
		ort.add_child(s)
		_spieler = s
	else:
		_spieler = AudioStreamPlayer.new()
		wer.add_child(_spieler)
	_spieler.set("stream", g)
	_spieler.call("play")
	_ton = _spieler.call("get_stream_playback") as AudioStreamGeneratorPlayback
	if not _ton:
		return false
	_frei = _ton.get_frames_available()
	Sprache.spricht.emit(wer, true)
	return true


## 0 wartet auf den Rest, 1 ist fertig, -1 bedeutet Fehler.
func pumpen(wer: Node, fertig: bool) -> int:
	var jetzt := Time.get_ticks_msec()
	if not spielt():
		if not _offen:
			return 1 if fertig else 0
		if not fertig and _offen < 3840 and jetzt - _start < 80:
			return 0
		if not _starten(wer):
			return -1
	var n := mini(_ton.get_frames_available(), _offen >> 1)
	if n > 0:
		var stereo := PackedVector2Array()
		stereo.resize(n)
		var bis := 0
		while bis < n:
			var daten := _pakete[0]
			var ende := mini(n, bis + ((daten.size() - _seite) >> 1))
			for i in range(bis, ende):
				var wert := daten.decode_s16(_seite) / 32768.0
				stereo[i] = Vector2(wert, wert)
				_seite += 2
			bis = ende
			if _seite == daten.size():
				_pakete.pop_front()
				_seite = 0
		_offen -= n * 2
		if not _ton.push_buffer(stereo):
			return -1
		_ende = jetzt + 120
	if fertig and _offen == 0 and _ton.get_frames_available() >= _frei:
		if jetzt >= _ende:
			return 1
	return 0


func stoppen(wer: Node) -> void:
	if spielt():
		_spieler.call("stop")
		_spieler.queue_free()
		_spieler = null
		Sprache.spricht.emit(wer, false)
	_ton = null
	_pakete.clear()
	_seite = 0
	_offen = 0
