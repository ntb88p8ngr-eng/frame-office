class_name Mikrofon
extends RefCounted
## Eine Aufnahme vom Mikrofon: mono, 16 kHz, dazu die Lautstärke je 20 Millisekunden.
## Geht über den eigenen Helfer direkt an den Tondienst. Die Aufnahme der Engine lieferte nach einem schnellen Neustart nur Stille und
## hängte am Anfang Reste der vorigen Aufnahme an; sie springt nur ein, wenn der Helfer nicht läuft.

const RATE := 16000
const BLOCK := 320                          ## 20 ms

var proben := PackedFloat32Array()
var stufen := PackedFloat32Array()          ## Lautstärke (RMS) je Block, ohne Brummen
var fehler := ""
var zu_laut := 0                            ## Werte am Anschlag
var _pid := 0
var _rohr: FileAccess
var _rest := PackedByteArray()
var _motor: AudioStreamPlayer
var _hoerer: AudioEffectCapture
var _verwerfen := 0.0
var _faktor := 1.0
var _stelle := 0.0
var _x1 := 0.0
var _y1 := 0.0
var _z1 := 0.0
var _seit := 0.0
var _summe := 0.0
var _zahl := 0
static var _zuletzt := -100000


## vorne: der Knoten, an dem die Aufnahme der Engine hängt, falls sie gebraucht wird
func start(quelle: String, vorne: Node) -> void:
	_seit = Time.get_ticks_msec() / 1000.0
	if Fenster.verfuegbar():
		var e := OS.execute_with_pipe(Fenster.helfer(), PackedStringArray(["mikro"]) + (PackedStringArray([quelle]) if quelle else PackedStringArray()), false)
		if e:
			_pid = e.pid
			_rohr = e.stdio
			return
	_motor_an(vorne)


## Es kam schon Ton an, ab jetzt geht nichts mehr verloren
func bereit() -> bool:
	return not proben.is_empty()


func stopp() -> void:
	if _pid:
		lesen(null)
		OS.kill(_pid)
		_rohr = null
		_pid = 0
	if _motor:
		_motor.stop()
		_motor.queue_free()
		_motor = null
		_zuletzt = Time.get_ticks_msec()


## Holt, was seit dem letzten Mal ankam. Liefert false, wenn das Mikrofon nichts mehr liefern kann.
func lesen(vorne: Node) -> bool:
	if _pid:
		for i in 40:
			var b := _rohr.get_buffer(16384)
			if b.is_empty():
				break
			_rest.append_array(b)
		var n := _rest.size() / 4 * 4
		if n:
			_aufnehmen(_rest.slice(0, n).to_float32_array())
			_rest = _rest.slice(n)
		elif vorne and not OS.is_process_running(_pid):
			_pid = 0
			_rohr = null
			if proben:
				return false
			_motor_an(vorne)                       # gar nicht erst angelaufen
	elif _motor:
		_motor_lesen()
	if proben.is_empty() and Time.get_ticks_msec() / 1000.0 - _seit > 5.0:
		fehler = "Das Mikrofon antwortet nicht. In den Einstellungen unter Tastatur und Sprache kannst du ein anderes wählen."
		return false
	return true


## Filtert Brummen und Gleichanteil heraus (zweimal Hochpass bei 70 Hz) und misst die Lautstärke
func _aufnehmen(neu: PackedFloat32Array) -> void:
	const A := 0.9732
	for i in neu.size():
		var x := neu[i]
		if absf(x) > 0.985:
			zu_laut += 1
		var y := A * (_y1 + x - _x1)
		_x1 = x
		var z := A * (_z1 + y - _y1)
		_y1 = y
		_z1 = z
		neu[i] = z
		_summe += z * z
		_zahl += 1
		if _zahl == BLOCK:
			stufen.append(sqrt(_summe / BLOCK))
			_summe = 0.0
			_zahl = 0
	proben.append_array(neu)


# ------------------------------------------------------------------ Aufnahme der Engine als Ersatz
func _motor_an(vorne: Node) -> void:
	if AudioServer.get_bus_index("Mikro") < 0:
		AudioServer.add_bus()
		var b := AudioServer.bus_count - 1
		AudioServer.set_bus_name(b, "Mikro")
		AudioServer.add_bus_effect(b, AudioEffectCapture.new())
		AudioServer.set_bus_mute(b, true)
	_hoerer = AudioServer.get_bus_effect(AudioServer.get_bus_index("Mikro"), 0)
	_motor = AudioStreamPlayer.new()
	_motor.stream = AudioStreamMicrophone.new()
	_motor.bus = "Mikro"
	vorne.add_child(_motor)
	_faktor = AudioServer.get_mix_rate() / RATE
	_verwerfen = -1.0


func _motor_lesen() -> void:
	if not _motor.playing:
		if Time.get_ticks_msec() - _zuletzt > 1200:        # ein zu schneller Neustart liefert nur Stille
			_motor.play()
			_verwerfen = Time.get_ticks_msec() + 250.0
		return
	var s := _hoerer.get_buffer(_hoerer.get_frames_available())
	if Time.get_ticks_msec() < _verwerfen or s.is_empty():     # am Anfang stecken Reste der vorigen Aufnahme
		return
	var neu := PackedFloat32Array()
	while _stelle + _faktor <= s.size():                       # Mittel über die Werte, die auf einen neuen fallen
		var von := int(_stelle)
		var bis := maxi(int(_stelle + _faktor), von + 1)
		var w := 0.0
		for i in range(von, bis):
			w += s[i].x + s[i].y
		neu.append(w * 0.5 / (bis - von))
		_stelle += _faktor
	_stelle = maxf(_stelle - s.size(), 0.0)
	_aufnehmen(neu)


# ------------------------------------------------------------------ Auswerten
## Wann wurde gesprochen? Der Maßstab ist die Aufnahme selbst, nicht eine feste Lautstärke: Leise Mikrofone zählen genauso.
## {"gesprochen", "still"} in Sekunden, {"erst", "letzt"} als Blocknummern, {"boden", "oben"} als Lautstärke
static func auswerten(st: PackedFloat32Array) -> Dictionary:
	var e := {"gesprochen": 0.0, "still": st.size() * 0.02, "erst": -1, "letzt": -1, "boden": 0.0, "oben": 0.0}
	if st.size() < 8:
		return e
	var zuletzt := st.slice(maxi(0, st.size() - 400))
	zuletzt.sort()
	var ganz := st.duplicate()
	ganz.sort()
	var boden := maxf(minf(zuletzt[int(zuletzt.size() * 0.12)], ganz[int(ganz.size() * 0.3)]), 0.00002)
	var oben := ganz[int((ganz.size() - 1) * 0.97)]
	e.boden = boden
	e.oben = oben
	if oben < boden * 3.0:
		return e
	var ab := boden * maxf(pow(oben / boden, 0.4), 1.9)
	var lauf := 0
	var luecke := 0
	for i in st.size():
		if st[i] > ab:
			lauf += 1 + (luecke if lauf else 0)
			luecke = 0
			if lauf == 4:                                  # kürzer als 80 ms ist ein Klick
				e.gesprochen += 0.06
				if e.erst < 0:
					e.erst = i - 3
			if lauf >= 4:
				e.gesprochen += 0.02
				e.letzt = i
		else:
			luecke += 1
			if luecke > 3:
				lauf = 0
	if e.letzt >= 0:
		e.still = (st.size() - 1 - e.letzt) * 0.02
	return e


## WAV für den Erkenner: Stille an den Rändern weg, Sprache auf eine gute Lautstärke gebracht. Zu leise Aufnahmen waren
## der häufigste Grund für falsch verstandene Wörter.
static func wav(p: PackedFloat32Array, st: PackedFloat32Array, e: Dictionary) -> PackedByteArray:
	var von := 0
	var bis := p.size()
	if e.erst >= 0:
		von = maxi(0, (e.erst - 18) * BLOCK)
		bis = mini(p.size(), (e.letzt + 26) * BLOCK)
	var kraft := 1.0
	var laute: Array[float] = []
	for i in range(von / BLOCK, mini(bis / BLOCK, st.size())):
		laute.append(st[i])
	if laute:
		laute.sort()
		kraft = clampf(0.13 / maxf(laute[int((laute.size() - 1) * 0.92)], 0.00001), 0.2, 400.0)
	const RAND := 3200
	var n := bis - von + RAND * 2
	var d := PackedByteArray()
	d.resize(44 + n * 2)
	d.encode_u32(0, 0x46464952); d.encode_u32(4, 36 + n * 2); d.encode_u32(8, 0x45564157); d.encode_u32(12, 0x20746d66)
	d.encode_u32(16, 16); d.encode_u16(20, 1); d.encode_u16(22, 1); d.encode_u32(24, RATE); d.encode_u32(28, RATE * 2)
	d.encode_u16(32, 2); d.encode_u16(34, 16); d.encode_u32(36, 0x61746164); d.encode_u32(40, n * 2)
	var q := 44 + RAND * 2
	for i in range(von, bis):
		var x := p[i] * kraft
		if absf(x) > 0.7:                                    # Spitzen weich begrenzen
			x = signf(x) * (0.7 + 0.29 * tanh((absf(x) - 0.7) / 0.29))
		d.encode_s16(q, int(x * 32767.0))
		q += 2
	return d


## Nur für Tests: tut so, als käme das vom Mikrofon
func fuettern(p: PackedFloat32Array) -> void:
	_aufnehmen(p)
