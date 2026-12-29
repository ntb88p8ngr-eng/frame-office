class_name Wohnung
extends Node3D
## Das Apartment „Atelier 07“ und der Weg dorthin: Man tippt in der Tiefgarage den weißen Wagen an, die Lichter blinken, es wird schwarz,
## und man steht zu Hause. Durch die Wohnungstür geht es zurück. Geladen wird das Apartment erst, wenn man in der Garage steht.
## Räume, Möbel, Pflanzen und Aussicht stammen aus dem Originalmodell (blender/original.py, blender/atelier.py).

const GIER_WAGEN := -0.30                ## so schräg steht er auf seinem Platz (blender/garage.py)
const HALT := Vector3(1.35, 0, 177.55)   ## hier steigt man wieder aus
const BLICK := -0.55
const SPIEGEL_Z := 243.959               ## Vorderseite der Badspiegel

static var jetzt: Wohnung
static var _vorrat := {}                 ## Datei -> Ressource oder null, solange sie noch lädt

var _haupt: Node3D
var _wagen: Taster
var _tuer: Taster
var _blinker: Array[MeshInstance3D] = []
var _schild: Label3D
var _unterwegs := false
var _stadt: AudioStreamPlayer3D
var _teller: Node3D
var _platte: AudioStreamPlayer3D
var _dreht := false
var _gestellt := 0
var _aussicht: Node3D
var tastatur: Originaltastatur
var maus: Originalmaus


func _init(h: Node3D) -> void:
	_haupt = h
	jetzt = self
	name = "Wohnung"


func _ready() -> void:
	if Einst.hole("heim_gefunden"):
		Grundriss.heim_zeigen()
	var w: Welt = _haupt.welt
	var t := w.lage("wagen")
	var g := Node3D.new()
	add_child(g)
	g.transform = Transform3D(Basis(Vector3.UP, GIER_WAGEN), t.origin)      # Nase nach vorn, +z
	_wagen = Taster.neu(g, Vector3.ZERO, Vector3(2.05, 1.12, 4.3), func(h: Hand, _w: Vector3) -> void: einsteigen(h), 0.0, 9.0)
	_wagen.haptik = 0.3
	for s: float in [-1.0, 1.0]:
		for v: Array in [[Vector3(s * 0.52, -0.142, 2.185), Vector2(0.34, 0.07), Color(1.0, 0.93, 0.80)], [Vector3(s * 0.56, 0.15, -2.175), Vector2(0.52, 0.14), Color(1.0, 0.16, 0.06)]]:
			var m := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = v[1] * 2.6
			m.mesh = q
			m.position = v[0]
			if v[0].z < 0.0:
				m.rotation.y = PI
			m.material_override = _schein(v[2])
			m.visible = false
			g.add_child(m)
			_blinker.append(m)
	_schild = Label3D.new()
	_schild.text = "Nach Hause fahren"
	_schild.font = UI.schrift(620)
	_schild.font_size = 64
	_schild.outline_size = 0
	_schild.pixel_size = 0.0011
	_schild.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_schild.modulate = Color(1, 0.92, 0.80, 0)
	_schild.position = Vector3(0, 0.86, 0.3)
	_schild.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	g.add_child(_schild)
	var d := w.lage("wohnungstuer")
	_tuer = Taster.neu(self, d.origin + Vector3(0, 0, 0), Vector3(0.96, 2.05, 0.10), func(h: Hand, _w: Vector3) -> void: hinunter(h), d.basis.get_euler().y, 5.0)
	w.sicht_geaendert.connect(_sicht)


static func _schein(f: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var s := Shader.new()
	s.code = "shader_type spatial; render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, cull_disabled; uniform vec3 farbe; void fragment() { vec2 p = abs(UV - 0.5) * 2.0; float k = pow(max(0.0, 1.0 - length(p)), 1.6); ALBEDO = farbe * k * 2.2; }"
	m.shader = s
	m.set_shader_parameter("farbe", Vector3(f.r, f.g, f.b))
	return m


# ------------------------------------------------------------------ Laden
static func dateien() -> Array[String]:
	var l: Array[String] = ["res://assets/raum_aussicht.glb", "res://assets/spiegel_flur.res"]
	for t in ["klein.jpg", "gross.jpg", "schrift.png", "himmel.jpg", "fassade.jpg"]:
		l.append("res://assets/atelier_" + t)
	for t in ["see", "nacht"]:
		l.append("res://assets/apartment_%s.jpg" % t)
	for r in Grundriss.HEIM:
		l.append("res://assets/raum_%s.glb" % r)
		for k in ["licht_%s_a", "licht_%s_b", "licht_%s_c", "punkt_%s_a", "punkt_%s_b", "punkt_%s_c", "spiegel_%s_a", "spiegel_%s_b"]:
			l.append("res://assets/%s.res" % (k % r))
	return l


static func vorladen() -> void:
	for d in dateien():
		if not _vorrat.has(d):
			_vorrat[d] = null
			ResourceLoader.load_threaded_request(d)


## Alles da? Holt dabei ab, was fertig geladen ist.
static func geladen() -> bool:
	vorladen()
	for d: String in _vorrat:
		if _vorrat[d] == null:
			if ResourceLoader.load_threaded_get_status(d) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return false
			_vorrat[d] = ResourceLoader.load_threaded_get(d)
	return true


static func steht() -> bool:
	return jetzt != null and jetzt._haupt.welt.raeume.has(Grundriss.HEIM[-1])


## Stellt die Räume auf, je Bild einen: Das Hochladen der Lichtkarten soll nichts zum Stocken bringen
func _aufstellen() -> void:
	while _gestellt < Grundriss.HEIM.size():
		_eins()
		await get_tree().process_frame
	_fertig()


func _eins() -> void:
	_haupt.welt.nachstellen(Grundriss.HEIM[_gestellt])
	_gestellt += 1


func _fertig() -> void:
	if _teller:
		return
	Lager.von_welt(_haupt.welt)
	_aussicht_bauen()
	_spiegel()
	_haupt.welt.rohbau()
	_plattenspieler()
	_schreibtisch()
	_stadt = Klang.schleife("abendstadt", self, 0.5, 5.0)
	_stadt.global_position = Vector3(3.6, 0.5, 231.0)


## Wenn es sofort sein muss: Startpunkt im Apartment
func sofort() -> void:
	if steht():
		return
	for d in dateien():
		if _vorrat.get(d) == null:
			_vorrat[d] = load(d)
	while _gestellt < Grundriss.HEIM.size():
		_eins()
	_fertig()


func _sicht(s: Dictionary) -> void:
	if s.has("garage"):
		vorladen()
	if _aussicht:
		_aussicht.visible = Array(Grundriss.HEIM).any(func(r: String) -> bool: return s.has(r))


# ------------------------------------------------------------------ Hin und zurück
func einsteigen(h: Hand = null) -> void:
	if _unterwegs:
		return
	if h:
		h.puls(0.4, 0.15)
	var o := _wagen.global_position
	Klang.spiele("wagen_auf", o, 0.9)
	for i in 4:
		for b in _blinker:
			b.visible = i % 2 == 0
		await get_tree().create_timer(0.16).timeout
	Klang.spiele("wagen_start", o, 1.0)
	for b in _blinker:
		b.visible = b.position.z > 0.0            # Licht bleibt an, bis es schwarz ist
	hin("wohnung", 1.5)


## Schwarz, laden, da sein
func hin(platz := "wohnung", blende := 0.5) -> void:
	if _unterwegs:
		return
	_unterwegs = true
	vorladen()
	var sp: Spieler = _haupt.spieler
	await sp.abdunkeln(blende)
	while not geladen():
		await get_tree().process_frame
	await _aufstellen()
	Einst.setze("heim_gefunden", true)
	Grundriss.heim_zeigen()
	for b in _blinker:
		b.visible = false
	sp.setzen(platz)
	_haupt.lebendig.versetzt()
	if sp.vr:
		await get_tree().create_timer(0.7).timeout
	Klang.spiele("wohnungstuer", _tuer.global_position, 0.6)
	await sp.aufhellen(1.2)
	_unterwegs = false


## Durch die Wohnungstür zurück zum Wagen
func hinunter(h: Hand = null) -> void:
	if _unterwegs:
		return
	_unterwegs = true
	if h:
		h.puls(0.4, 0.15)
	Klang.spiele("wohnungstuer", _tuer.global_position, 0.8)
	var sp: Spieler = _haupt.spieler
	await sp.abdunkeln(0.8)
	sp.versetzen(HALT, BLICK, false)
	_haupt.lebendig.versetzt()
	if sp.vr:
		await get_tree().create_timer(0.5).timeout
	Klang.spiele("wagen_zu", _wagen.global_position, 0.8)
	await sp.aufhellen(0.9)
	_unterwegs = false


# ------------------------------------------------------------------ Was sich im Apartment bewegt
## Himmel und Häuser des Originals stehen als Rundbau um das Apartment
func _aussicht_bauen() -> void:
	_aussicht = (load("res://assets/raum_aussicht.glb") as PackedScene).instantiate()
	for k: MeshInstance3D in _aussicht.find_children("*", "MeshInstance3D", true, false):
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in k.mesh.get_surface_count():
			var art := k.mesh.surface_get_material(i).resource_name.get_slice("_", 1)
			var m := ShaderMaterial.new()
			m.shader = load("res://shader/aussicht.gdshader")
			if art in ["sonnenhimmel", "fassade"]:
				m.set_shader_parameter("mit_bild", 1.0)
				m.set_shader_parameter("bild", load("res://assets/atelier_%s.jpg" % ("himmel" if art == "sonnenhimmel" else art)))
			k.set_surface_override_material(i, m)
	add_child(_aussicht)
	_aussicht.visible = false


## Die Badspiegel sind runde Löcher in der Wand, dahinter steht das Bad noch einmal gespiegelt. So stimmt das Spiegelbild für jedes Auge.
## Was im echten Raum hinter der Spiegelfläche liegt (Waschtisch an der Wand), wird im Spiegelbild abgeschnitten.
func _spiegel() -> void:
	var bad: Node3D = _haupt.welt.raeume["bad"]
	var ebene := SPIEGEL_Z
	var k: Node3D = bad.duplicate()
	k.name = "Spiegelbad"
	k.visible = true
	k.transform = Transform3D(Basis.from_scale(Vector3(1, 1, -1)), Vector3(0, 0, 2.0 * ebene))
	var stoffe := {}
	for m: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var alt := m.get_surface_override_material(i) as ShaderMaterial
			if alt == null or not alt.shader.code.contains("atelier_kern"):
				continue
			if not stoffe.has(alt):
				var neu := alt.duplicate() as ShaderMaterial
				neu.shader = Shader.new()
				neu.shader.code = alt.shader.code.replace("#include \"res://shader/atelier_kern", "#define SCHNITT\n#include \"res://shader/atelier_kern")
				neu.set_shader_parameter("ebene_z", ebene)
				stoffe[alt] = neu
				(_haupt.welt._stoffe.bad as Array).append(neu)
			m.set_surface_override_material(i, stoffe[alt])
	bad.add_child(k)
	# Im Spiegel ist die Schiebetür zu, sonst sähe man durch sie ins Freie
	var t := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(0.03, 2.50, 1.10)          # rundum in die Wand hinein, sonst bliebe ein Spalt
	t.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.36, 0.25, 0.15)
	t.material_override = m
	t.position = Vector3(7.56, 1.15, 2.0 * ebene - 242.535)
	bad.add_child(t)


## Der Plattenspieler hinter dem Sofa: antippen startet oder hält die Musik an, der Teller dreht mit
func _plattenspieler() -> void:
	var w: Welt = _haupt.welt
	var o := w.lage("plattenteller").origin
	_teller = Node3D.new()
	_teller.position = o
	add_child(_teller)
	var p: MeshInstance3D = w.raeume["wohnen"].find_child("Platte", true, false)
	p.reparent(_teller)
	Taster.neu(self, o + Vector3(0, 0.02, -0.02), Vector3(0.36, 0.14, 0.44), func(h: Hand, _w: Vector3) -> void:
		if h:
			h.puls(0.4, 0.1)
		Klang.spiele("nadel", _teller.global_position, 0.6)
		if Medien.jetzt.is_empty():                # keine Musik auf der Brille: Dann liegt hier eine eigene Platte
			_dreht = not _dreht
		else:
			_dreht = false
			Medien.tun("umschalten"), 0.0, 3.0)
	_platte = Klang.schleife("platte", _teller, 0.8, 2.6)


## Tastatur und Maus aus dem Original werden benutzbar. Sie bedienen den Monitor darüber wie die im Büro.
func _schreibtisch() -> void:
	var w: Welt = _haupt.welt
	var hin: Node3D = _haupt.lebendig._raum["wohnen"]
	var kappen: MeshInstance3D = w.raeume["wohnen"].find_child("Tasten", true, false)
	var stoffe: Array[ShaderMaterial] = []
	for i in kappen.mesh.get_surface_count():
		stoffe.append(kappen.get_surface_override_material(i))
	tastatur = Originaltastatur.new(w.lagen["tastatur07"], w.heim.tasten, stoffe)
	hin.add_child(tastatur)
	tastatur.hinstellen(w.lage("tastatur07"))
	tastatur.freeze = true
	var m: MeshInstance3D = w.raeume["wohnen"].find_child("Maus", true, false)
	m.visible = false
	maus = Originalmaus.new(m, w.lage("maus07"))
	hin.add_child(maus)
	maus.hinstellen(w.lage("maus07"))
	maus.freeze = true


func _process(dt: float) -> void:
	var w: Welt = _haupt.welt
	var k: Vector3 = _haupt.spieler.kamera.global_position
	if w.sichtbar.has("garage"):
		var nah := clampf((6.2 - k.distance_to(_wagen.global_position)) / 1.4, 0.0, 1.0) if not _unterwegs else 0.0
		_schild.modulate.a = move_toward(_schild.modulate.a, nah * 0.95, dt * 2.5)
	_schild.visible = _schild.modulate.a > 0.01 and w.sichtbar.has("garage")
	_tuer.an = not _unterwegs and w.sichtbar.has("wohnen")
	_wagen.an = not _unterwegs and w.sichtbar.has("garage")
	if _teller:
		var da := w.sichtbar.has("wohnen") or w.sichtbar.has("balkon")
		Klang.dauer(_stadt, da, 1.0 if Grundriss.zimmer(Vector2(k.x, k.z)) == "balkon" else 0.35)
		_teller.visible = da
		if _dreht and Medien.jetzt.get("laeuft", false):      # inzwischen läuft Musik von woanders
			_dreht = false
		Klang.dauer(_platte, da and _dreht, 1.0)
		if da and (_dreht or Medien.jetzt.get("laeuft", false)):
			_teller.rotate_y(-dt * 3.49)               # 33 1/3 Umdrehungen in der Minute
