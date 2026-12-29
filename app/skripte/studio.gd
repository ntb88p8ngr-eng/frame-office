class_name Studio
extends Node3D
## Zweiter Schreibtisch: ein bis sechs Monitore in einstellbarer Größe, jeder mit eigenem Chef-OS.

signal neuer_monitor(schirm: Schirm, os: ChefOS)
signal geaendert
signal hinsetzen

const MIN_ZOLL := 24.0
const MAX_ZOLL := 50.0
const TISCH := Vector2(3.0, 0.95)
const FUGE := 0.022
const AUGE := Vector3(0, 0.47, 0.78)      ## Augenpunkt, gemessen von der Tischmitte aus

var ort := Vector3.ZERO                    ## Mitte der Tischplatte
var _monitore: Array[Dictionary] = []
var _gestell: MeshInstance3D
var _auftrag := []                         ## nächste Halterung: [Lagen, Breite]
var _baut := false
var _feld: Schirm
var _feld_zahl: Label
var _feld_zoll: Label
var _feld_regler: HSlider


func _ready() -> void:
	position = ort
	_gestell = MeshInstance3D.new()
	_gestell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gestell)
	_bedienfeld()
	Einst.geaendert.connect(func(n: String) -> void:
		if n in ["studio_anzahl", "studio_zoll", "helligkeit"]:
			aufbauen())
	aufbauen()


func schirme() -> Array[Schirm]:
	var l: Array[Schirm] = [_feld]
	for m in _monitore:
		l.append(m.schirm)
	return l


func paare() -> Array:
	return _monitore.map(func(m: Dictionary) -> Array: return [m.schirm, m.os])


func schliessen() -> void:
	for m in _monitore:
		m.os.fenster.trennen("")


static func reihen_von(anzahl: int) -> Array:
	return [[1], [2], [3], [2, 2], [3, 2], [3, 3]][clampi(anzahl, 1, 6) - 1]


## Lage und Größe der Monitore, von der Tischmitte aus. Reihen von unten nach oben, je von links nach rechts.
static func anordnen(anzahl: int, zoll: float) -> Array[Transform3D]:
	var b := zoll * 0.0254 * 0.8716
	var h := b * 9.0 / 16.0
	var reihen := reihen_von(anzahl)
	var spalten: int = reihen[0]
	# Im Bogen um den Sitzplatz, höchstens 150 Grad breit
	var radius := maxf(0.92, (b + FUGE) / 2 / tan(1.3 / spalten)) if spalten > 1 else 0.92
	var winkel := 2 * atan((b + FUGE) / 2 / radius)
	var unten := maxf(0.075 + h / 2, 0.36 if reihen.size() == 1 else 0.0)
	var erg: Array[Transform3D] = []
	for r in reihen.size():
		var neigung := deg_to_rad(14) * r
		for i: int in reihen[r]:
			var a: float = (i - (int(reihen[r]) - 1) / 2.0) * winkel
			var vor := Vector3(sin(a), 0, -cos(a))
			var p := Vector3(AUGE.x, 0, AUGE.z) + vor * radius
			p.y = unten
			if r == 1:
				p.y += h / 2 + FUGE + h / 2 * cos(neigung)
				p += vor * (h / 2 * sin(neigung))      # Oberkante bleibt auf dem Bogen, sonst überlappen die Ränder
			erg.append(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, neigung), p))
	return erg


func aufbauen() -> void:
	var anzahl: int = clampi(Einst.hole("studio_anzahl"), 1, 6)
	var zoll: float = clampf(Einst.hole("studio_zoll"), MIN_ZOLL, MAX_ZOLL)
	var lagen := anordnen(anzahl, zoll)
	while _monitore.size() > anzahl:
		var m: Dictionary = _monitore.pop_back()
		m.os.fenster.trennen("")
		m.schirm.queue_free()
	var neu := false
	while _monitore.size() < anzahl:
		_hinzufuegen(_monitore.size())
		neu = true
	var b := zoll * 0.0254 * 0.8716
	for i in anzahl:
		var s: Schirm = _monitore[i].schirm
		s.transform = lagen[i]
		s.groesse(b / s.mass.x)
		s.helligkeit = Einst.hole("helligkeit")
	_gestell_bauen(lagen, b)
	_feld_zahl.text = str(anzahl)
	_feld_zoll.text = "%d Zoll" % roundi(zoll)
	_feld_regler.set_value_no_signal(zoll)
	_feld.zeichnen()
	if neu or schirme().size() != get_meta("zahl", 0):
		set_meta("zahl", schirme().size())
		geaendert.emit()


func _hinzufuegen(nr: int) -> void:
	var s := Schirm.new(Vector2i(1920, 1080), Vector2(1.0, 0.5625))
	add_child(s)
	var o := ChefOS.new()
	o.nebenan = true
	o.kennung = "studio%d" % (nr + 1)
	s.ansicht.add_child(o)
	_monitore.append({"schirm": s, "os": o})
	neuer_monitor.emit(s, o)
	# Zuletzt offene App wiederherstellen und merken
	var app: String = Einst.hole("studio_apps")[nr]
	if app and o.info(app) and ChefOS.start_app(o.kennung).is_empty():
		o.oeffnen.call_deferred(app)
	o.app_gewechselt.connect(func(id: String) -> void:
		var l: Array = Array(Einst.hole("studio_apps")).duplicate()
		l[nr] = id
		Einst.setze("studio_apps", l))


# ------------------------------------------------------------------ Rahmen und Halter
static func _stoff(art: String, farbe: Color, rau: float, metall: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shader/raum.gdshader")
	var g := Image.create_empty(1, 1, false, Image.FORMAT_RGBH)
	g.set_pixel(0, 0, Color(0.16, 0.16, 0.16))
	var t := ImageTexture.create_from_image(g)
	m.set_shader_parameter("licht_a", t)
	m.set_shader_parameter("licht_b", t)
	for k in ["a", "b"]:
		m.set_shader_parameter("spiegel_" + k, Welt.karte("spiegel_" + k))
	m.set_shader_parameter("toenung", Vector3(farbe.r, farbe.g, farbe.b))
	m.set_shader_parameter("rauheit", rau)
	m.set_shader_parameter("metall", metall)
	m.set_shader_parameter("glanz", 0.05)
	m.resource_name = art
	return m


## Alle Rahmen und die ganze Halterung in einem Netz: vier Zeichenaufrufe, egal wie viele Monitore
func _gestell_bauen(lagen: Array[Transform3D], b: float) -> void:
	_auftrag = [lagen, b]
	if _baut:                                  # der Regler läuft noch: gleich danach mit dem neuesten Stand
		return
	_baut = true
	while _auftrag:
		var a := _auftrag
		_auftrag = []
		var l: Array[Transform3D] = a[0]
		var felder: Array = await Shell.im_hintergrund(func() -> Array: return Monitorarm.bauen(Monitorarm.planen(l, reihen_von(l.size()), a[1]), l, a[1]))
		if not is_inside_tree():
			return
		_gestell_zeigen(felder)
	_baut = false


func _gestell_zeigen(felder: Array) -> void:
	var netz := ArrayMesh.new()
	for f: Array in felder:
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f)
	_gestell.mesh = netz
	if not has_meta("stoffe"):
		var led := ShaderMaterial.new()
		led.shader = load("res://shader/leuchte.gdshader")
		led.set_shader_parameter("art", 1.0)
		set_meta("stoffe", [_stoff("lack", Color(0.016, 0.016, 0.019), 0.10, 0.0), _stoff("alu", Color(0.74, 0.74, 0.77), 0.34, 1.0), _stoff("kunststoff", Color(0.045, 0.046, 0.052), 0.45, 0.0), led])
	for i in 4:
		netz.surface_set_material(i, get_meta("stoffe")[i])


# ------------------------------------------------------------------ Bedienfeld auf dem Tisch
func _bedienfeld() -> void:
	_feld = Schirm.new(Vector2i(720, 440), Vector2(0.27, 0.165))
	_feld.position = Vector3(0.60, 0.045, 0.33)
	_feld.rotation = Vector3(deg_to_rad(-60), deg_to_rad(-16), 0)
	_feld.rate = func() -> float: return 1.0
	add_child(_feld)
	var r := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(0.286, 0.181, 0.012)
	r.mesh = q
	r.material_override = _stoff("lack", Color(0.012, 0.012, 0.014), 0.07, 0.0)
	r.position.z = -0.009                   # drei Millimeter Luft: weniger flackert in der Brille
	_feld.add_child(r)
	var p := PanelContainer.new()
	p.theme = UI.thema()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", UI.box(UI.GRUND, 0, 34))
	var v := UI.spalte(20)
	p.add_child(v)
	var z := UI.zeile(22)
	z.add_child(UI.dehnen(UI.text("Monitore", 40, 680)))
	var kn := func(t: String, d: int) -> Button:
		var b := UI.knopf(t, func() -> void: Einst.setze("studio_anzahl", clampi(int(Einst.hole("studio_anzahl")) + d, 1, 6)), false, 52)
		b.custom_minimum_size = Vector2(104, 92)
		return b
	z.add_child(kn.call("−", -1))
	_feld_zahl = UI.text("3", 60, 650)
	_feld_zahl.custom_minimum_size.x = 60
	_feld_zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z.add_child(_feld_zahl)
	z.add_child(kn.call("+", 1))
	v.add_child(z)
	var y := UI.zeile(22)
	y.add_child(UI.dehnen(UI.text("Größe", 40, 680)))
	_feld_zoll = UI.text("", 40, 560, UI.LEISE)
	y.add_child(_feld_zoll)
	v.add_child(y)
	_feld_regler = UI.regler(MIN_ZOLL, MAX_ZOLL, 34, func(w: float) -> void: Einst.setze("studio_zoll", w), 1)
	v.add_child(_feld_regler)
	v.add_child(UI.knopf("Hinsetzen", func() -> void: hinsetzen.emit(), true, 34))
	_feld.ansicht.add_child(p)
