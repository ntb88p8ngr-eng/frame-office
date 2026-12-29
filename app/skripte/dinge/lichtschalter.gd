class_name Lichtschalter
extends Node3D
## Wandschalter mit zwei Wippen: links Lampen, rechts Lichtlinien. Antippen schaltet, Ziehen nach oben oder unten dimmt.

signal geschaltet(raum: String, lampen: float, linien: float)

var raum := "chef"
var werte: Array[float] = [1.0, 1.0]
var _gemerkt: Array[float] = [1.0, 1.0]
var _wippe: Array[MeshInstance3D] = []
var _zug := -1
var _zug_y := 0.0
var _zug_w := 0.0
var _gezogen := false


func _init(raum_: String) -> void:
	raum = raum_
	name = "Lichtschalter"
	Lager.bild("schalter_platte", raum, self)
	for i in 2:
		var x := -0.027 if i == 0 else 0.027
		var w := Lager.bild("schalter_wippe", raum, self, Vector3(x, 0, 0.0095))
		_wippe.append(w)
		var t := Taster.neu(self, Vector3(x, 0, 0.014), Vector3(0.050, 0.124, 0.022), Callable())
		t.gedrueckt.connect(_drueck.bind(i))
		t.gezogen.connect(_zieh.bind(i))
		t.losgelassen.connect(_los.bind(i))
	if raum in Grundriss.HEIM:                     # dort hängen schon die Schalter des Originals an der Wand
		for k: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			k.visible = false
	_zeigen()


func setzen(lampen: float, linien: float) -> void:
	werte = [lampen, linien]
	for i in 2:
		if werte[i] > 0.04:
			_gemerkt[i] = werte[i]
	_zeigen()


func _drueck(_h: Hand, wo: Vector3, i: int) -> void:
	_zug = i
	_zug_y = wo.y
	_zug_w = werte[i]
	_gezogen = false


func _zieh(h: Hand, wo: Vector3, i: int) -> void:
	if _zug != i:
		return
	var d := wo.y - _zug_y
	if not _gezogen and absf(d) < 0.022:
		return
	if not _gezogen:
		_zug_y = wo.y
		d = 0
	_gezogen = true
	var neu := clampf(_zug_w + d * 9.0, 0.0, 1.0)
	if absf(neu - werte[i]) > 0.02:
		if int(neu * 12) != int(werte[i] * 12):
			h.puls(0.12, 0.008)
		werte[i] = neu
		if neu > 0.04:
			_gemerkt[i] = neu
		_melden()


func _los(h: Hand, i: int) -> void:
	if _zug == i and not _gezogen:
		umschalten(i)
		h.puls(0.6, 0.02)
	_zug = -1


func umschalten(i: int) -> void:
	werte[i] = 0.0 if werte[i] > 0.0 else maxf(_gemerkt[i], 0.15)
	Klang.spiele("schalter_an" if werte[i] > 0 else "schalter_aus", global_position, 0.7)
	_melden()


func _melden() -> void:
	_zeigen()
	geschaltet.emit(raum, werte[0], werte[1])


func _zeigen() -> void:
	for i in 2:
		_wippe[i].rotation.x = 0.075 if werte[i] > 0 else -0.075
		_wippe[i].set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.25 + 0.75 * minf(werte[i], 1.0)))
