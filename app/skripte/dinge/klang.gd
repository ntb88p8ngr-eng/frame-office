class_name Klang
extends Node3D
## Geräusche: ein kleiner Vorrat an Abspielern für kurze Töne, dazu Schleifen, die an Dingen hängen.

const VORRAT := 14
static var buehne: Klang
static var _toene := {}
var _spieler: Array[AudioStreamPlayer3D] = []
var _seit := PackedInt64Array()
var gespielt := {}                 ## Name -> Anzahl, für die Prüfung


func _enter_tree() -> void:
	buehne = self


func _ready() -> void:
	for i in VORRAT:
		var s := AudioStreamPlayer3D.new()
		_einrichten(s)
		add_child(s)
		_spieler.append(s)
		_seit.append(0)


static func _einrichten(s: AudioStreamPlayer3D) -> void:
	s.unit_size = 1.6
	s.max_distance = 16.0
	s.max_db = 3.0
	s.attenuation_filter_cutoff_hz = 9000
	s.panning_strength = 1.0


static func ton(name_: String, endlos := false) -> AudioStream:
	var k := name_ + ("*" if endlos else "")
	if not _toene.has(k):
		var p := "res://assets/toene/%s.ogg" % name_
		var a: AudioStreamOggVorbis = load(p) if ResourceLoader.exists(p) else null
		if a and endlos:
			a = a.duplicate()
			a.loop = true
		_toene[k] = a
	return _toene[k]


static func laut() -> float:
	return float(Einst.hole("effekte"))


## Kurzer Ton an einem Ort; kraft 0..1, hoehe = Tonhöhe
static func spiele(name_: String, ort: Vector3, kraft := 1.0, hoehe := 1.0) -> void:
	if not is_instance_valid(buehne) or not buehne.is_inside_tree() or kraft < 0.01:
		return
	buehne.gespielt[name_] = int(buehne.gespielt.get(name_, 0)) + 1
	var l := laut()
	if l <= 0.0:
		return
	var nr := 0
	for i in VORRAT:
		if not buehne._spieler[i].playing:
			nr = i
			break
		if buehne._seit[i] < buehne._seit[nr]:
			nr = i
	var s := buehne._spieler[nr]
	buehne._seit[nr] = Time.get_ticks_msec()
	s.stream = ton(name_)
	if s.stream == null:
		push_warning("Ton fehlt: " + name_)
		return
	s.global_position = ort
	s.volume_db = linear_to_db(clampf(kraft, 0.0, 1.5) * l)
	s.pitch_scale = clampf(hoehe, 0.3, 3.0)
	s.play()


## Abspieler für einen Dauerton, hängt an einem Knoten. Einschalten mit dauer(s, true).
static func schleife(name_: String, an_: Node3D, kraft := 1.0, weite := 1.6) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	_einrichten(s)
	s.unit_size = weite
	s.stream = ton(name_, true)
	s.set_meta("kraft", kraft)
	an_.add_child(s)
	return s


static func dauer(s: AudioStreamPlayer3D, an_: bool, kraft := 1.0, hoehe := 1.0) -> void:
	if not an_ or kraft < 0.01:
		if s.playing:
			s.stop()
		return
	s.volume_db = linear_to_db(maxf(kraft * float(s.get_meta("kraft")) * laut(), 0.0001))
	s.pitch_scale = clampf(hoehe, 0.3, 3.0)
	if not s.playing and s.is_inside_tree():
		s.play(randf() * 0.5)
