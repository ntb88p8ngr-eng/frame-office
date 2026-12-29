class_name Originaltastatur
extends Tischtastatur
## Die Tastatur auf dem Schreibtisch im Apartment. Sie bleibt, wie sie im Originalmodell ist, samt Beschriftung; hier werden ihre Tasten
## drückbar. Lage und Reihenfolge der Kappen stehen in wohnung.json: sechs Reihen von links nach rechts, deutsche Belegung.

const REIHEN: Array = [
	[KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12, KEY_INSERT, KEY_DELETE],
	[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, KEY_BACKSPACE, KEY_DELETE],
	[KEY_TAB, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, KEY_ENTER, KEY_HOME],
	[KEY_CAPSLOCK, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, KEY_ENTER, KEY_PAGEDOWN],
	[KEY_SHIFT, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, KEY_SHIFT, KEY_UP, KEY_END],
	[KEY_CTRL, KEY_META, KEY_ALT, KEY_SPACE, -1, KEY_NONE, KEY_CTRL, KEY_LEFT, KEY_DOWN, KEY_RIGHT],
]                                   ## Zahlen: soundsovielte Zeichentaste der Reihe; -1: Alt Gr
const HOCH := 0.0001                ## Die Ebene liegt auf den Kappen

var _plaetze: Array                 ## [x, z, Breite, Tiefe] je Taste
var _gross := Vector2.ONE
var _kappenstoffe: Array[ShaderMaterial] = []
var _werte := PackedFloat32Array()


func _init(lage: Array, plaetze: Array, stoffe: Array[ShaderMaterial]) -> void:
	_plaetze = plaetze
	_kappenstoffe = stoffe
	_gross = Vector2(lage[4], lage[5])
	_werte.resize(96)
	super("wohnen")


func _bild_bauen() -> void:
	bild = MeshInstance3D.new()                  # zu sehen ist das Original im Raum
	add_child(bild)
	_stoff = ShaderMaterial.new()
	_ebene = Node3D.new()
	_ebene.position.y = -OBEN + HOCH
	bild.add_child(_ebene)
	_tast = Flaeche.new()
	(_tast as Flaeche).halter = self
	_tast.mass = Vector3(_gross.x, _gross.y, 0.012)
	_tast.weite = 2.5
	_tast.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	add_child(_tast)
	_tast.gedrueckt.connect(func(h: Hand, wo: Vector3) -> void:
		var n := taste_bei(Vector2(wo.x, -wo.y))
		_gezeigt[h] = n
		druecken(n, h))
	_tast.losgelassen.connect(func(h: Hand) -> void:
		los(_gezeigt.get(h, -1))
		_gezeigt.erase(h))
	bauen()


static func _zeichenreihe(r: int) -> Array:
	var l := Tastenlayout._zeichenreihe("de", r - 1)
	return l


func bauen() -> void:
	alles_los()
	tasten.clear()
	var nr := 0
	for r in REIHEN.size():
		var zeichen_: Array = _zeichenreihe(r) if r in [1, 2, 3, 4] else []
		for k: int in REIHEN[r]:
			var t: Dictionary
			if k == -1:
				t = Tastenlayout._altgr("de")
			elif r in [1, 2, 3, 4] and k < zeichen_.size():
				t = zeichen_[k]
			elif k == KEY_SPACE:
				t = Tastenlayout._leer(6.25)
			else:
				t = Tastenlayout._sonder("Taste", k as Key, 1.0, k in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK])
			var p: Array = _plaetze[nr]
			tasten.append({"t": t, "r": Rect2(p[0] - p[2] / 2, p[1] - p[3] / 2, p[2], p[3]).grow(0.0009)})
			nr += 1
	_druck.resize(tasten.size())
	_soll.resize(tasten.size())
	_druck.fill(0)
	_soll.fill(0)


func _malen(n: int) -> void:
	var t: Dictionary = tasten[n].t
	var haftet := 0.0
	if t.halten:
		haftet = float(_fest) * 0.6 if t.keycode == KEY_CAPSLOCK else 0.4 * int(_sonder.get(_code(t), {}).get("haftet", 0))
	_werte[n] = maxf(_druck[n], minf(haftet, 0.8))
	for m in _kappenstoffe:
		m.set_shader_parameter("druck", _werte)


func _beschriften() -> void:
	pass


func hervorheben(_w: float) -> void:
	pass


func umziehen(r: String) -> void:
	raum = r


func _licht() -> void:
	pass


func ueber(p: Vector3, hoch: float) -> bool:
	var q := _ebene.global_transform.affine_inverse() * p
	return absf(q.x) < _gross.x / 2 + 0.02 and absf(q.z) < _gross.y / 2 + 0.03 and q.y > -0.05 and q.y < hoch


## Steht fest auf dem Tisch
func greifbar(_h: Hand) -> bool:
	return false


func woanders() -> bool:
	return false


func _schatten() -> void:
	pass
