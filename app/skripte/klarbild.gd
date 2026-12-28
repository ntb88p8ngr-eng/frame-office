class_name Klarbild
extends RefCounted
## Rechnet aus den Rohbildern der beiden Kameras ein möglichst scharfes Bild der echten Umgebung, alles auf der Grafikeinheit:
## 1. Abstand jeder Richtung aus dem Unterschied beider Kameras, 2. neues Bild auf einen Bruchteil eines Bildpunkts genau an die
## vorigen anlegen, 3. viele Bilder zu einem feineren zusammenrechnen, 4. schärfen und Kontrast. Nichts davon verlässt die Brille.

const TIEFE := Vector3i(160, 128, 32)
const SCHRITTE := ["vor", "kosten", "glatt", "wege", "wahl", "fuellen", "abgleich", "loesen", "super", "klein", "fertig"]

var mass: Kameramass
var fein := 2.0                      ## Überabtastung
var regler := Vector4(1.0, 1.25, 1.0, 22.0)
var feste_tiefe := -1.0              ## 1/m, unter 0: messen
var bilder: Array[Texture2DRD] = [Texture2DRD.new(), Texture2DRD.new()]
var tiefe := Texture2DRD.new()
var kopf: Array[Transform3D] = [Transform3D(), Transform3D()]      ## Welt aus Kopf zum Zeitpunkt des gezeigten Bildes
var kopf_tiefe := Transform3D()
var bereit := false
var fehler := ""

var _rd: RenderingDevice
var _s := {}                          # Name -> [Shader, Pipeline]
var _t := {}                          # Texturen
var _b := {}                          # Puffer
var _abtaster: RID
var _pp := [0, 0]                     # welches der beiden Gedächtnisse zuletzt beschrieben wurde
var _tp := 0
var _voll := [false, false]
var _tiefe_voll := false
var _gross := Vector2i.ZERO


func _init(m: Kameramass) -> void:
	mass = m


## Auf dem Render-Faden. Gibt "" zurück oder sagt, warum es nicht geht.
func aufbauen() -> String:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return "Diese Grafik rechnet keine eigenen Schritte."
	var n := RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	for f: int in [RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, RenderingDevice.DATA_FORMAT_R8_UNORM]:
		if not _rd.texture_is_format_supported_for_usage(f, n):
			return "Der Grafiktreiber kann ein nötiges Bildformat nicht beschreiben."
	for name_: String in SCHRITTE:
		var datei: RDShaderFile = load("res://shader/klar/%s.glsl" % name_)
		var sp := datei.get_spirv() if datei else null
		if sp == null or sp.compile_error_compute:
			return "Rechenschritt %s: %s" % [name_, sp.compile_error_compute if sp else "fehlt"]
		var r := _rd.shader_create_from_spirv(sp, name_)
		if not r.is_valid():
			return "Rechenschritt %s lässt sich nicht laden." % name_
		_s[name_] = [r, _rd.compute_pipeline_create(r)]
	var a := RDSamplerState.new()
	a.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	a.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_abtaster = _rd.sampler_create(a)
	_gross = Vector2i((mass.mass * fein).round())
	var klein := Vector2i(mass.mass) / 4
	const H := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	for i in 2:
		_t["roh%d" % i] = _bild(Vector2i(mass.mass), RenderingDevice.DATA_FORMAT_R8_UNORM, false)
		_t["klein%d" % i] = _bild(klein, H)
		_t["norm%d" % i] = _bild(klein, H)
		_t["grob%d" % i] = _bild(klein / 4, H)
		_t["bezug%d" % i] = _bild(klein, H)
		_t["fertig%d" % i] = _bild(_gross, RenderingDevice.DATA_FORMAT_R8_UNORM)
		for j in 2:
			_t["super%d%d" % [i, j]] = _bild(_gross, RenderingDevice.DATA_FORMAT_R16G16_SFLOAT)
		_t["tiefe%d" % i] = _bild(Vector2i(TIEFE.x, TIEFE.y), H)
		_t["wahl%d" % i] = _bild(Vector2i(TIEFE.x, TIEFE.y), H)
		_t["kosten%d" % i] = _bild(Vector2i(TIEFE.x, TIEFE.y), H, true, TIEFE.z)
	_b.werte = _rd.uniform_buffer_create(_werte().size() * 4)
	_b.lage = _rd.storage_buffer_create(64)
	var gruppen := Vector2i(ceili(klein.x / 8.0), ceili(klein.y / 8.0))
	_b.summen = _rd.storage_buffer_create(gruppen.x * gruppen.y * 18 * 4)
	return ""


func _bild(g: Vector2i, format: int, schreiben := true, lagen := 0) -> RID:
	var f := RDTextureFormat.new()
	f.width = g.x
	f.height = g.y
	f.format = format
	if lagen:
		f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
		f.depth = lagen
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	if schreiben:
		f.usage_bits |= RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	var t := _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return t


func abbauen() -> void:
	bereit = false
	if _rd == null:
		return
	for t: Texture2DRD in bilder + [tiefe]:
		t.texture_rd_rid = RID()
	for r: RID in _t.values() + _b.values():
		if r.is_valid():
			_rd.free_rid(r)
	if _abtaster.is_valid():
		_rd.free_rid(_abtaster)
	for a: Array in _s.values():
		_rd.free_rid(a[0])
	_t.clear()
	_b.clear()
	_s.clear()
	_rd = null


# ------------------------------------------------------------------ Werte
static func _mat(l: Array, t: Transform3D) -> void:
	var b := t.basis
	l.append_array([b.x.x, b.x.y, b.x.z, 0.0, b.y.x, b.y.y, b.y.z, 0.0, b.z.x, b.z.y, b.z.z, 0.0, t.origin.x, t.origin.y, t.origin.z, 1.0])


static func _v4(l: Array, v: Vector4) -> void:
	l.append_array([v.x, v.y, v.z, v.w])


func _werte(alt: Array[Transform3D] = [Transform3D(), Transform3D()], tiefe_alt := Transform3D(), boden := Vector4(0, 1, 0, -1), neu := true) -> PackedFloat32Array:
	var l := []
	for i in 2:
		_mat(l, mass.kopf_aus[i])
		_mat(l, mass.kopf_aus[i].affine_inverse())
		_v4(l, mass.fc[i])
		_v4(l, mass.k[i])
		_v4(l, Vector4(mass.mass.x, mass.mass.y, 1.52, 0))
	_mat(l, alt[0])
	_mat(l, alt[1])
	_mat(l, tiefe_alt)
	_v4(l, boden)
	_v4(l, regler)
	_v4(l, Vector4(fein, 1.0 if neu else 0.0, feste_tiefe, 0))
	return PackedFloat32Array(l)


# ------------------------------------------------------------------ Rechnen
func _einheit(art: int, platz: int, r: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = art as RenderingDevice.UniformType
	u.binding = platz
	if art == RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE:
		u.add_id(_abtaster)
	u.add_id(r)
	return u


## Ein Rechenschritt. ein: abgetastete Texturen, aus: beschriebene, Zahl davor: Bindung
func _los(l: int, name_: String, u: Array[RDUniform], groesse: Vector3i, druck: Array = [0]) -> void:
	var s: Array = _s[name_]
	_rd.compute_list_bind_compute_pipeline(l, s[1])
	_rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(s[0], 0, u), 0)
	var p := PackedInt32Array(druck + [0, 0, 0]).slice(0, 4).to_byte_array()
	_rd.compute_list_set_push_constant(l, p, p.size())
	_rd.compute_list_dispatch(l, groesse.x, groesse.y, groesse.z)
	_rd.compute_list_add_barrier(l)


func _ein(platz: int, name_: String) -> RDUniform:
	return _einheit(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, platz, _t[name_])


func _aus(platz: int, name_: String) -> RDUniform:
	return _einheit(RenderingDevice.UNIFORM_TYPE_IMAGE, platz, _t[name_])


func _kern() -> Array[RDUniform]:
	return [_einheit(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 0, _b.werte), _einheit(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, _b.lage)]


static func _gruppen(g: Vector2i) -> Vector3i:
	return Vector3i(ceili(g.x / 8.0), ceili(g.y / 8.0), 1)


## Rohbilder beider Kameras auf die Grafikeinheit und vorbereiten
func hochladen(links: PackedByteArray, rechts: PackedByteArray) -> void:
	_rd.texture_update(_t.roh0, 0, links)
	_rd.texture_update(_t.roh1, 0, rechts)
	var klein := Vector2i(mass.mass) / 4
	var l := _rd.compute_list_begin()
	for i in 2:
		_los(l, "vor", _kern() + ([_ein(2, "roh%d" % i), _aus(3, "klein%d" % i)] as Array[RDUniform]), _gruppen(klein), [0, i])
		_los(l, "vor", _kern() + ([_ein(2, "klein%d" % i), _aus(3, "norm%d" % i)] as Array[RDUniform]), _gruppen(klein), [1, i])
		_los(l, "vor", _kern() + ([_ein(2, "klein%d" % i), _aus(3, "grob%d" % i)] as Array[RDUniform]), _gruppen(klein / 4), [2, i])
	_rd.compute_list_end()


## Abstände messen. jetzt: Welt aus Kopf bei der Aufnahme, boden_y: Höhe des Bodens in der Welt
func tiefe_rechnen(jetzt: Transform3D, boden_y: float) -> void:
	var rueck := jetzt.affine_inverse()
	var nb := rueck.basis * Vector3.UP
	var w := _werte([Transform3D(), Transform3D()], kopf_tiefe.affine_inverse() * jetzt, Vector4(nb.x, nb.y, nb.z, jetzt.origin.y - boden_y), not _tiefe_voll).to_byte_array()
	_rd.buffer_update(_b.werte, 0, w.size(), w)
	var g := Vector2i(TIEFE.x, TIEFE.y)
	var raum := Vector3i(TIEFE.x / 8, TIEFE.y / 8, TIEFE.z / 4)
	var l := _rd.compute_list_begin()
	if feste_tiefe < 0:
		_los(l, "kosten", _kern() + ([_ein(2, "norm0"), _ein(3, "norm1"), _aus(4, "kosten0")] as Array[RDUniform]), raum)
		_los(l, "glatt", [_aus(0, "kosten0"), _aus(1, "kosten1")] as Array[RDUniform], raum, [1, 0, 0, 0])
		_los(l, "glatt", [_aus(0, "kosten1"), _aus(1, "kosten0")] as Array[RDUniform], raum, [0, 1, 0, 0])
		for i in 4:
			_los(l, "wege", _kern() + ([_aus(2, "kosten0"), _aus(3, "kosten1"), _ein(4, "tiefe%d" % _tp), _ein(5, "klein0")] as Array[RDUniform]), Vector3i(ceili((g.y if i < 2 else g.x) / 8.0), 1, 1), [i])
	_los(l, "wahl", _kern() + ([_aus(2, "kosten1"), _aus(3, "wahl0"), _ein(4, "tiefe%d" % _tp)] as Array[RDUniform]), _gruppen(g))
	var von := "wahl0"
	var schritte := [0, 1, 2, 4, 2, 1]
	_tp = 1 - _tp
	for i in schritte.size():
		var nach := "tiefe%d" % _tp if i == schritte.size() - 1 else "wahl%d" % (1 - int(von.right(1)))
		_los(l, "fuellen", [_aus(0, von), _aus(1, nach)] as Array[RDUniform], _gruppen(g), [schritte[i], 1 if i == 0 else 0])
		von = nach
	_rd.compute_list_end()
	kopf_tiefe = jetzt
	_tiefe_voll = true
	tiefe.texture_rd_rid = _t["tiefe%d" % _tp]


## Eine Kamera: anlegen, zusammenrechnen, schärfen
func kamera_rechnen(i: int, jetzt: Transform3D) -> void:
	var alt: Array[Transform3D] = [Transform3D(), Transform3D()]
	alt[i] = kopf[i].affine_inverse() * jetzt
	var w := _werte(alt, Transform3D(), Vector4(0, 1, 0, -1), not _voll[i]).to_byte_array()
	_rd.buffer_update(_b.werte, 0, w.size(), w)
	var klein := Vector2i(mass.mass) / 4
	var gr := _gruppen(klein)
	var t := "tiefe%d" % _tp
	var vor := "super%d%d" % [i, _pp[i]]
	_pp[i] = 1 - _pp[i]
	var nach := "super%d%d" % [i, _pp[i]]
	var summen := _einheit(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 5, _b.summen)
	var summen2 := _einheit(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 2, _b.summen)
	var l := _rd.compute_list_begin()
	for n in (3 if _voll[i] else 1):
		_los(l, "abgleich", _kern() + ([_ein(2, "klein%d" % i), _ein(3, "bezug%d" % i), _ein(4, t), summen] as Array[RDUniform]), gr, [i, gr.x, 1 if n == 0 else 0])
		_los(l, "loesen", _kern() + ([summen2] as Array[RDUniform]), Vector3i.ONE, [i, gr.x * gr.y, 1 if n == 0 else 0])
	_los(l, "super", _kern() + ([_ein(2, "roh%d" % i), _ein(3, vor), _ein(4, t), _aus(5, nach)] as Array[RDUniform]), _gruppen(_gross), [i])
	_los(l, "klein", [_ein(0, nach), _aus(1, "bezug%d" % i)] as Array[RDUniform], gr)
	_los(l, "fertig", _kern() + ([_ein(2, nach), _ein(3, "grob%d" % i), _aus(4, "fertig%d" % i)] as Array[RDUniform]), _gruppen(_gross), [i])
	_rd.compute_list_end()
	kopf[i] = jetzt
	_voll[i] = true
	bilder[i].texture_rd_rid = _t["fertig%d" % i]
	bereit = _voll[0] and _voll[1]


func vergessen() -> void:
	_voll = [false, false]
	_tiefe_voll = false
	bereit = false


## Nur für Prüfungen: Texturen und Zustand zurücklesen
func lesen(name_: String) -> PackedByteArray:
	return _rd.texture_get_data(_t[name_], 0)


func lage() -> PackedFloat32Array:
	return _rd.buffer_get_data(_b.lage).to_float32_array()
