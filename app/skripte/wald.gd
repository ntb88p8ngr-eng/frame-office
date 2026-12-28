class_name Wald
extends Node3D
## Der geheime Platz: Man sitzt auf einem Baumstamm am Bach. Der Traumfänger im Meditationsraum führt her, ein kleiner Traumfänger im Moos zurück.
## Das Bild kommt aus fünf vorgerechneten Rundbildern auf Tiefengittern. Darum ist es sehr fein und kostet trotzdem wenig.

const ORT := Vector3(0, 0, 420)
const AUGE := Vector3(0, 1.18, 0)
const WASSER := -0.17
const SONNE := Vector3(-0.33, 0.62, -0.70)
const HEIMWEG := Vector3(0.62, 0.068, -0.86)   ## im Moos vor dem Stamm
const STIMMEN := [["vogel_meise", 0.5, 4.0, 11.0], ["vogel_amsel", 0.6, 7.0, 18.0], ["vogel_kuckuck", 0.55, 20.0, 50.0], ["specht", 0.5, 16.0, 40.0], ["eule", 0.22, 60.0, 140.0]]

signal zurueck

const BILDER := ["wald_fern.webp", "wald_mitte.webp", "wald_boden.webp", "wald_kraut.webp", "wald_vorn.webp", "wald_spiegel.webp", "tiere.glb"]
static var _vorrat := {}            ## im Hintergrund geladen, bis der Wald sie übernimmt

var drin := false
var _haupt: Node3D
var _schichten: Array[ShaderMaterial] = []
var _toene: Array[AudioStreamPlayer3D] = []
var _uhr := []
var _t := 0.0
var _reh: Node3D
var _reh_kopf: Node3D
var _reh_schwanz: Node3D
var _hoernchen: Node3D
var _hschwanz: Node3D
var _frosch: Node3D
var _blase: Node3D
var _vogel: Node3D
var _falter: Array[Dictionary] = []
var _libelle: Node3D
var _lfluegel: Array[Node3D] = []
var _schwarm: Array[Dictionary] = []
var _schwarm_t := -20.0
var _fenster: SchwebeSchirm
var _faenger: Node3D
var _himmel_alt := Environment.BG_SKY
var _tiere: Node
var _fell: ShaderMaterial


func _init(h: Node3D) -> void:
	_haupt = h


## Lädt die großen Bilder nebenher, damit beim Betreten nichts stockt
static func vorladen() -> void:
	for b: String in BILDER:
		if not _vorrat.has(b):
			_vorrat[b] = null
			ResourceLoader.load_threaded_request("res://assets/" + b)


static func geladen() -> bool:
	vorladen()
	for b: String in BILDER:
		if _vorrat[b] == null:
			if ResourceLoader.load_threaded_get_status("res://assets/" + b) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return false
			_vorrat[b] = ResourceLoader.load_threaded_get("res://assets/" + b)
	return true


func _ready() -> void:
	name = "Wald"
	position = ORT
	Lager.raum_licht("wald", {"flaeche": Rect2(ORT.x - 30, ORT.z - 30, 60, 60), "a": Vector3.ZERO, "b": Vector3.ZERO, "c": Vector3(0.62, 0.60, 0.48), "stadt": SONNE, "schalter": Vector2.ONE})
	_schichten_bauen()
	_strahlen()
	_schwaden()
	_tiere = (load("res://assets/tiere.glb") as PackedScene).instantiate()
	_rehe()
	_kleine()
	_fluegler()
	_tiere.free()
	_vorrat.clear()
	_heimweg()
	for a: Array in [["bach", Vector3(-1.5, 0, -3.8), 0.75, 2.4], ["bach", Vector3(4.5, 0, -4.6), 0.5, 2.0], ["wind_wald", Vector3(0, 7, -3), 0.35, 9.0]]:
		var s := Klang.schleife(a[0], self, a[2], a[3])
		s.position = a[1]
		_toene.append(s)
	for s: Array in STIMMEN:
		_uhr.append(randf_range(1.0, s[3] * 0.6))
	visible = false
	set_process(false)


# ------------------------------------------------------------------ Bild
func _schichten_bauen() -> void:
	var d := FileAccess.get_file_as_bytes("res://assets/wald.bin").to_float32_array()
	var spiegel: Texture2D = load("res://assets/wald_spiegel.webp")
	var i := 0
	var nr := 0
	for n: String in ["fern", "mitte", "boden", "kraut", "vorn"]:
		var lo := d[i]
		var hi := d[i + 1]
		var sp := int(d[i + 2])
		var ze := int(d[i + 3])
		i += 4
		var ecken := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		ecken.resize((sp + 1) * (ze + 1))
		uv.resize((sp + 1) * (ze + 1))
		for z in ze + 1:
			var la := deg_to_rad(hi - (hi - lo) * z / ze)
			for s in sp + 1:
				var lg := (float(s) / sp - 0.5) * TAU
				var k := z * (sp + 1) + s
				ecken[k] = Vector3(cos(la) * sin(lg), sin(la), -cos(la) * cos(lg)) * d[i + k]
				uv[k] = Vector2(float(s) / sp, float(z) / ze)
		i += (sp + 1) * (ze + 1)
		for z in ze:
			for s in sp:
				if d[i + z * sp + s] > 0.5:
					var a := z * (sp + 1) + s
					idx.append_array([a, a + 1, a + sp + 1, a + 1, a + sp + 2, a + sp + 1])
		i += sp * ze
		var f := []
		f.resize(Mesh.ARRAY_MAX)
		f[Mesh.ARRAY_VERTEX] = ecken
		f[Mesh.ARRAY_TEX_UV] = uv
		f[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f)
		var o := MeshInstance3D.new()
		o.name = n
		o.mesh = m
		o.position = AUGE
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.extra_cull_margin = 5.0
		var s := ShaderMaterial.new()
		s.shader = load("res://shader/wald_fern.gdshader" if n == "fern" else "res://shader/wald.gdshader")
		s.set_shader_parameter("bild", load("res://assets/wald_%s.webp" % n))
		s.set_shader_parameter("spiegel", spiegel)
		s.set_shader_parameter("ferne", load("res://assets/wald_fern.webp"))
		s.set_shader_parameter("art", 2 if n == "vorn" else nr)
		s.set_shader_parameter("auge", ORT + AUGE)
		s.set_shader_parameter("wasser", ORT.y + WASSER)
		s.render_priority = [0, -90, -100, -80, -97][nr]
		o.material_override = s
		_schichten.append(s)
		add_child(o)
		nr += 1


func _strahlen() -> void:
	var s := ShaderMaterial.new()
	s.shader = load("res://shader/strahlen.gdshader")
	s.render_priority = -70
	_schichten.append(s)
	var r := SONNE.normalized()
	for i in 7:
		var q := QuadMesh.new()
		q.size = Vector2(0.9 + 0.5 * (i % 3), 11.0)
		var m := MeshInstance3D.new()
		m.mesh = q
		m.material_override = s
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p := Vector3(-5.6 + i * 1.75, 2.6, -7.4 - (i % 3) * 1.3)
		var x := r.cross(p - AUGE).normalized()
		m.transform = Transform3D(Basis(x, r, x.cross(r)), p)
		add_child(m)


## Nebelschwaden ziehen über den Bach und zwischen den fernen Bäumen hindurch
func _schwaden() -> void:
	var s := _im_nebel("wald_schwaden")
	s.render_priority = -95                                   # hinter Bäumen und Kraut der Nähe
	_schichten.append(s)
	for a: Array in [[-2.0, 9.6, 8.0, 1.2, 0.55], [5.0, 12.2, 10.0, 1.7, 0.75], [-7.0, 13.6, 11.0, 2.0, 0.85], [1.0, 16.5, 13.0, 2.6, 1.1], [58.0, 12.5, 9.0, 1.7, 0.7], [44.0, 15.5, 11.0, 2.3, 0.9], [-58.0, 12.5, 9.0, 1.6, 0.65]]:
		var q := QuadMesh.new()
		q.size = Vector2(a[2], a[3])
		var m := MeshInstance3D.new()
		m.mesh = q
		m.material_override = s
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var g := Basis(Vector3.UP, deg_to_rad(a[0]))
		m.transform = Transform3D(g, g * Vector3(0, a[4], -a[1]))
		add_child(m)


func _im_nebel(shader: String) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://shader/%s.gdshader" % shader)
	s.set_shader_parameter("spiegel", load("res://assets/wald_spiegel.webp"))
	s.set_shader_parameter("ferne", load("res://assets/wald_fern.webp"))
	s.set_shader_parameter("auge", ORT + AUGE)
	s.set_shader_parameter("wasser", ORT.y + WASSER)
	return s


func _einkleiden(m: MeshInstance3D, s: ShaderMaterial, sonne: float) -> void:
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, s)
	m.set_instance_shader_parameter("schatten", sonne)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


# ------------------------------------------------------------------ Tiere
func _teil(n: String, eltern: Node3D, ort := Vector3.ZERO) -> MeshInstance3D:
	var m: MeshInstance3D = _tiere.find_child(n, true, false).duplicate()
	m.transform = Transform3D(Basis(), ort)
	eltern.add_child(m)
	if _fell == null:
		_fell = _im_nebel("wald_tier")
	_einkleiden(m, _fell, 0.45 if n in ["frosch", "frosch_blase", "vogel"] else 0.22)
	return m


func _knoten(eltern: Node3D, ort: Vector3, gier := 0.0, mass := 1.0) -> Node3D:
	var k := Node3D.new()
	k.position = ort
	k.rotation.y = gier
	k.scale = Vector3.ONE * mass
	eltern.add_child(k)
	return k


func _rehe() -> void:
	_reh = _knoten(self, Vector3(-3.35, 0.05, -13.6), 1.95)      # steht weit hinten im Dunst
	_teil("reh", _reh)
	_reh_kopf = _knoten(_reh, Vector3(0, 0.765, 0.655))
	_teil("reh_kopf", _reh_kopf)
	_reh_schwanz = _knoten(_reh, Vector3(0, 0.775, -0.062))
	_teil("reh_schwanz", _reh_schwanz)


func _kleine() -> void:
	_hoernchen = _knoten(self, Vector3(1.05, 0.462, -0.05), -2.3)
	_teil("hoernchen", _hoernchen)
	_hschwanz = _knoten(_hoernchen, Vector3(0, 0.03, -0.045))
	_teil("hoernchen_schwanz", _hschwanz)
	_frosch = _knoten(self, Vector3(1.75, 0.13, -2.72), 2.6)
	_teil("frosch", _frosch)
	_blase = _knoten(_frosch, Vector3(0, 0.017, 0.026))
	_teil("frosch_blase", _blase)
	_vogel = _knoten(self, Vector3(-1.55, 0.215, -2.52), 2.5)
	_teil("vogel", _vogel)


func _paar(n: String, eltern: Node3D, ort := Vector3.ZERO) -> Array[Node3D]:
	var l: Array[Node3D] = []
	for s in [1, -1]:
		var k := _knoten(eltern, ort)
		k.scale.x = s
		_teil(n, k)
		l.append(k)
	return l


func _fluegler() -> void:
	for i in 4:
		var k := _knoten(self, Vector3(-1.0 + i * 0.8, 0.7, -1.5), 0.0, 1.25)
		_teil("falter", k)
		_falter.append({"k": k, "f": _paar("falter_fluegel", k), "p": randf() * 60.0, "m": [Vector3(-1.5, 0.62, -1.7), Vector3(1.9, 0.75, -1.4), Vector3(0.7, 0.55, -2.3), Vector3(-2.3, 0.9, -0.6)][i]})
	_libelle = _knoten(self, Vector3(0, 0.2, -4))
	_teil("libelle", _libelle)
	_lfluegel = _paar("libelle_fluegel", _libelle, Vector3(0, 0.004, 0.006))
	_lfluegel.append_array(_paar("libelle_fluegel", _libelle, Vector3(0, 0.004, -0.002)))
	for i in 7:
		var k := _knoten(self, Vector3(0, 30, -60))
		_teil("ferner_vogel", k)
		_schwarm.append({"k": k, "f": _paar("ferner_vogel_fluegel", k), "v": Vector3((i % 2 * 2 - 1) * ceilf(i / 2.0) * 1.1, sin(i * 2.0) * 0.4, -ceilf(i / 2.0) * 1.0), "p": i * 0.7})


## Der kleine Traumfänger liegt vor dem Stamm im Moos, die Federn zum Bach hin aufgefächert
func _heimweg() -> void:
	_faenger = _knoten(self, HEIMWEG)
	_faenger.basis = Basis(Vector3.UP, 2.5) * Basis(Vector3.RIGHT, -PI / 2 + 0.07) * Basis(Vector3.UP, 0.05)
	var m := MeshInstance3D.new()
	m.mesh = Meditation.traumfaenger_netz(0.12, true)
	_faenger.add_child(m)
	var s := _im_nebel("wald_tier")
	s.set_shader_parameter("grundnebel", 0.0)
	s.set_shader_parameter("kraft", 0.85)
	s.set_shader_parameter("bunt", 0.9)
	_einkleiden(m, s, 0.7)
	# Weicher Schatten im Moos, damit er wirklich liegt
	var verlauf := Gradient.new()
	verlauf.colors = PackedColorArray([Color(0.01, 0.02, 0.0, 0.62), Color(0.01, 0.02, 0.0, 0.5), Color(0.01, 0.02, 0.0, 0.0)])
	verlauf.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var bild := GradientTexture2D.new()
	bild.gradient = verlauf
	bild.width = 64
	bild.height = 64
	bild.fill = GradientTexture2D.FILL_RADIAL
	bild.fill_from = Vector2(0.5, 0.5)
	bild.fill_to = Vector2(1.0, 0.5)
	var dunkel := StandardMaterial3D.new()
	dunkel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dunkel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dunkel.albedo_texture = bild
	dunkel.render_priority = -75
	for a: Array in [[Vector3(0, 0, -0.022), Vector2(0.34, 0.34)], [Vector3(0, -0.22, -0.022), Vector2(0.34, 0.36)]]:
		var q := QuadMesh.new()
		q.size = a[1]
		var o := MeshInstance3D.new()
		o.mesh = q
		o.position = a[0]
		o.material_override = dunkel
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_faenger.add_child(o)
	Taster.neu(_faenger, Vector3(0, -0.09, 0.02), Vector3(0.36, 0.50, 0.12), func(h: Hand, _w: Vector3) -> void:
		h.puls(0.5, 0.2)
		Klang.spiele("windspiel", _faenger.global_position, 0.8)
		zurueck.emit())


# ------------------------------------------------------------------ Kommen und Gehen
func betreten() -> void:
	drin = true
	visible = true
	set_process(true)
	var w: Welt = _haupt.welt
	w.draussen(true)
	var sp: Spieler = _haupt.spieler
	sp.boden = 0.0
	sp.versetzen(ORT, 0.0, true)
	sp.boden = AUGE.y - sp.kamera.global_position.y          # Augen genau dort, wo das Bild gerechnet wurde
	sp.versetzen(ORT, 0.0, true)
	_haupt.lebendig.versetzt()
	if _fenster == null or not is_instance_valid(_fenster):
		_fenster = _haupt.os_fenster("", "wald")
	_fenster._groesser(0.76)
	_fenster.global_transform = Transform3D(Basis(Vector3.UP, 0.62), ORT + Vector3(-0.92, 1.12, -1.18))
	Einst.setze("wald_gefunden", true)


func verlassen() -> void:
	if not drin:
		return
	drin = false
	visible = false
	set_process(false)
	for s in _toene:
		Klang.dauer(s, false)
	_haupt.spieler.boden = 0.0
	_haupt.welt.draussen(false)
	if is_instance_valid(_fenster):
		_haupt._schweben_weg(_fenster)
	_fenster = null


func _process(dt: float) -> void:
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	if k.origin.distance_to(ORT) > 40.0:                       # über das Handmenü woandershin gereist
		verlassen()
		return
	_t += dt
	for s in _toene:
		Klang.dauer(s, true)
	for i in STIMMEN.size():
		_uhr[i] -= dt
		if _uhr[i] <= 0.0:
			_uhr[i] = randf_range(STIMMEN[i][2], STIMMEN[i][3])
			var w := randf() * TAU
			Klang.spiele(STIMMEN[i][0], ORT + Vector3(cos(w), 0, sin(w)) * randf_range(3.0, 7.0) + Vector3(0, randf_range(2.5, 6.0), 0), STIMMEN[i][1], randf_range(0.94, 1.06))
	_tierleben(k.origin - ORT, dt)
	if Engine.get_process_frames() % 90 == 0:                  # ab und zu glitzert es im Moos: dort geht es zurück
		Dunst.aus(Dunst.FUNKE, _faenger.global_position + Vector3(randf_range(-0.1, 0.1), 0.03, randf_range(-0.1, 0.1)), Vector3(0, 0.09, 0), 0.003, 1.4, 0.7, Color(1.0, 0.82, 0.5))
	if Engine.get_process_frames() % 8 == 0:
		var p := ORT + Vector3(randf_range(-1.8, 1.8), randf_range(0.7, 2.1), randf_range(-2.4, -0.5))
		Dunst.aus(Dunst.FUNKE, p, Vector3(randf_range(-0.03, 0.03), 0.02, randf_range(-0.02, 0.02)), 0.0022, randf_range(2.5, 5.0), 0.5, Color(1.0, 0.9, 0.65))


func _tierleben(kopf: Vector3, dt: float) -> void:
	# Reh: grast, hebt den Kopf, schaut herüber
	var r := fposmod(_t, 26.0)
	var hoch := smoothstep(9.0, 11.0, r) * (1.0 - smoothstep(20.0, 22.5, r))
	var kau := 0.05 * sin(_t * 5.0) * (1.0 - hoch)
	_reh_kopf.rotation = Vector3(lerpf(1.45, 0.0, hoch) + kau, -0.95 * smoothstep(12.0, 13.0, r) * (1.0 - smoothstep(18.0, 19.0, r)), 0)
	_reh_schwanz.rotation = Vector3(0, 0, 0.5 * sin(_t * 16.0) * smoothstep(0.93, 0.99, sin(_t * 0.7)))
	# Eichhörnchen knabbert, Schwanz zuckt; kommt man ihm nah, duckt es sich weg
	var nah := smoothstep(0.55, 0.30, kopf.distance_to(_hoernchen.position + Vector3(0, 0.1, 0)))
	_hoernchen.scale = Vector3(1, 1.0 - 0.18 * nah + 0.012 * sin(_t * 13.0) * float(fposmod(_t, 9.0) < 4.0), 1)
	_hschwanz.rotation.x = 0.10 * sin(_t * 1.1) + 0.25 * smoothstep(0.96, 1.0, sin(_t * 0.83)) * sin(_t * 22.0)
	# Frosch
	var q := fposmod(_t, 13.0)
	var bl := absf(sin(q * 4.2)) if q < 1.5 else 0.08 + 0.05 * sin(_t * 9.0)
	_blase.scale = Vector3.ONE * (0.35 + 1.25 * bl)
	if q < dt:
		Klang.spiele("frosch", _frosch.global_position, 0.5)
	# Vogel hüpft auf dem Stein und dreht sich ruckartig
	var v := fposmod(_t, 7.0)
	var sprung := 0.0
	for a in [1.2, 1.55, 4.1]:
		if v > a and v < a + 0.22:
			sprung = sin((v - a) / 0.22 * PI) * 0.028
	_vogel.position = Vector3(-1.55 + 0.05 * sin(floorf(_t / 7.0) * 2.4), 0.215 + sprung, -2.52)
	_vogel.rotation = Vector3(0.12 * sin(floorf(_t * 1.3) * 3.1), 2.5 + 0.7 * sin(floorf(_t * 0.8) * 1.9), 0)
	for f in _falter:
		var t: float = _t * 0.5 + f.p
		var alt: Vector3 = f.k.position
		var neu: Vector3 = f.m + Vector3(sin(t * 1.3) * 0.5 + sin(t * 3.1) * 0.12, sin(t * 2.1) * 0.16 + absf(sin(t * 7.0)) * 0.05, cos(t * 1.1) * 0.4)
		f.k.position = neu
		var weg := neu - alt
		if weg.length() > 0.0005:
			f.k.rotation = Vector3(-0.3, atan2(weg.x, weg.z), 0)
		var s := 0.25 + 1.0 * absf(sin(_t * 11.0 + f.p * 5.0))
		(f.f[0] as Node3D).rotation.z = -s
		(f.f[1] as Node3D).rotation.z = s
	# Libelle: steht in der Luft und schießt weiter
	var ab := floorf(_t / 2.6)
	var ziel := Vector3(sin(ab * 2.3) * 1.9, 0.10 + 0.14 * sin(ab * 1.7), -3.9 + 0.7 * cos(ab * 3.1))
	var weit := ziel - _libelle.position
	_libelle.position += weit * minf(dt * 7.0, 1.0) + Vector3(0, sin(_t * 6.0) * 0.0006, 0)
	if weit.length() > 0.05:
		_libelle.rotation.y = lerp_angle(_libelle.rotation.y, atan2(weit.x, weit.z), minf(dt * 12.0, 1.0))
	for i in 4:
		_lfluegel[i].rotation.z = 0.35 * sin(_t * 90.0 + i * 1.6)
	# Vogelschwarm zieht hin und wieder über die Wipfel
	_schwarm_t += dt
	if _schwarm_t > 55.0:
		_schwarm_t = -randf_range(10, 40)
	var an := _schwarm_t > 0.0
	for s in _schwarm:
		s.k.visible = an
		if an:
			s.k.position = Vector3(-42.0 + _schwarm_t * 3.2, 17.0 + sin(_schwarm_t * 0.4) * 1.5, -21.0) + Basis(Vector3.UP, PI / 2) * (s.v as Vector3)
			s.k.rotation.y = PI / 2
			var h: float = 0.55 * sin(_t * 7.5 + s.p) * (0.4 + 0.6 * float(sin(_t * 0.7 + s.p) > -0.3))
			(s.f[0] as Node3D).rotation.z = -h
			(s.f[1] as Node3D).rotation.z = h
