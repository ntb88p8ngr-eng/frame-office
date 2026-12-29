class_name Modellbuehne
extends Node3D
## Die Projektionsbühne in der Modellgalerie: das gewählte Modell groß in der Mitte, die neuesten sechs klein auf den Sockeln.
## Auf das Modell zeigen, Abzug halten und ziehen dreht es. Ein Sockel holt sein Modell auf die Bühne.

const PLATZ := Vector2(2.25, 2.35)       ## Breite und Höhe auf der Bühne
const HOECHSTENS := 3.9                  ## so hoch reicht der Raum
const KLEIN := Vector2(0.44, 0.52)

var projektion: Projektion
var sockel: Array[Projektion] = []
var _welt: Welt
var _strahl: MeshInstance3D
var _strahl_stoff: ShaderMaterial
var _taster: Taster
var _griff := {}
var _pfad := ""
var _alt := []
var _namen: Array[Label3D] = []
var _belegt: Array[String] = ["", "", "", "", "", ""]
var _schein := Vector3.ZERO
var _haupt: Node3D
var _titel: Label3D


func _init(haupt: Node3D) -> void:
	_haupt = haupt
	_welt = haupt.welt


func _ready() -> void:
	projektion = Projektion.new()
	projektion.position = _welt.lage("modell_buehne").origin + Vector3(0, 0.03, 0)
	add_child(projektion)
	_lichtkegel()
	_taster = Taster.neu(self, projektion.position + Vector3(0, 1.15, 0), Vector3(2.1, 2.3, 2.1), Callable(), 0.0, 6.0)
	_taster.haptik = 0.15
	_taster.gedrueckt.connect(func(h: Hand, wo: Vector3) -> void: _griff[h] = _quer(wo))
	_taster.gezogen.connect(func(h: Hand, wo: Vector3) -> void:
		if _griff.has(h):
			var q := _quer(wo)
			projektion.gedreht((q - float(_griff[h])) * 1.9)
			_griff[h] = q)
	_taster.losgelassen.connect(func(h: Hand) -> void: _griff.erase(h))
	_titel = _schild(0.0011, 60)
	_titel.position = projektion.position + Vector3(0, 0.04, 0)
	for i in 6:
		var t := _welt.lage("modell_sockel%d" % i)
		var p := Projektion.new()
		p.tempo = 0.45
		p.position = t.origin + Vector3(0, 0.02, 0)
		add_child(p)
		sockel.append(p)
		var l := _schild(0.0006, 46)
		l.transform = t.translated_local(Vector3(0, -0.075, 0.272))
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_namen.append(l)
		var k := Taster.neu(self, t.origin + Vector3(0, 0.22, 0), Vector3(0.44, 0.60, 0.44), func(_h: Hand = null, _w := Vector3.ZERO) -> void: _holen(i), 0.0, 6.0)
		k.set_meta("nr", i)
	Galerie.geaendert.connect(_neu)
	visibility_changed.connect(_neu)
	_welt.sicht_geaendert.connect(func(_s: Dictionary) -> void: _neu())
	_welt.schein("galerie", Vector3.ZERO)
	_neu()


func _schild(pixel: float, gr: int) -> Label3D:
	var l := Label3D.new()
	l.font = UI.schrift(640)
	l.font_size = gr
	l.pixel_size = pixel
	l.outline_size = 0
	l.shaded = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.modulate = Color(0.75, 0.88, 1.0, 0.9)
	add_child(l)
	return l


## Ort auf dem Quader als Strecke quer zur Blickrichtung
func _quer(wo: Vector3) -> float:
	var k: Camera3D = _haupt.spieler.kamera
	return (_taster.global_transform * wo).dot(k.global_basis.x)


## Schwacher Lichtkegel von der Bühne nach oben, damit man die Projektion als Projektion sieht
func _lichtkegel() -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.98
	m.bottom_radius = 1.17
	m.height = 2.6
	m.radial_segments = 64
	m.rings = 1
	m.cap_top = false
	m.cap_bottom = false
	_strahl = MeshInstance3D.new()
	_strahl.mesh = m
	_strahl.position = projektion.position + Vector3(0, 1.3, 0)
	_strahl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_add, cull_disabled, depth_draw_never;
#include "res://shader/gemeinsam.gdshaderinc"
uniform vec3 farbe = vec3(0.3, 0.7, 1.0);
uniform float kraft = 1.0;
void fragment() {
	float h = 1.0 - UV.y * 2.0;
	float rand = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float streif = 0.75 + 0.25 * sin(UV.x * 150.8 + sin(TIME * 0.4) * 2.0);
	ALBEDO = farbe * kraft * (0.035 + 0.10 * rand) * streif * exp(-h * 3.2) * (1.0 - h) * (1.0 - dunst(length(VERTEX)));
}
"""
	_strahl_stoff = ShaderMaterial.new()
	_strahl_stoff.shader = s
	_strahl.material_override = _strahl_stoff
	add_child(_strahl)


func _holen(i: int) -> void:
	if _belegt[i]:
		for e in Galerie.modelle():
			if e.pfad == _belegt[i]:
				Klang.spiele("dumpf", sockel[i].global_position, 0.4, 1.5)
				Galerie.zeigen(e)


func _neu() -> void:
	if not is_visible_in_tree() or not _welt.sichtbar.has("galerie"):
		return
	var g := Galerie
	projektion.drehen = g.drehen
	var p := String(g.gewaehlt.get("pfad", ""))
	if g.modell and not g.laedt and (p != _pfad or projektion.modell != g.modell):
		_pfad = p
		projektion.art = g.art
		projektion.zeigen(g.modell, PLATZ)
	elif g.modell.is_empty() and not g.laedt and projektion.modell:
		_pfad = ""
		projektion.zeigen({}, PLATZ)
	if projektion.art != g.art:
		projektion.aussehen(g.art)
	if projektion.modell:
		var b: AABB = projektion.modell.kasten
		if g.echte_groesse:
			projektion.massstab(minf(1.0, HOECHSTENS / maxf(b.size.y, 1e-4)))
		else:
			projektion.passend(PLATZ, minf(g.gross, HOECHSTENS / maxf(b.size.y * minf(PLATZ.x / maxf(Vector2(b.size.x, b.size.z).length(), 1e-5), PLATZ.y / maxf(b.size.y, 1e-5)), 1e-4)))
	_titel.text = "Wird geladen …" if g.laedt else g.meldung if g.modell.is_empty() and g.meldung else "Zeig auf einen Sockel oder such dir an der Tafel ein Modell aus" if g.modell.is_empty() else ""
	_titel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_titel.position.y = projektion.position.y + 1.15
	_sockel()
	if (g.gewaehlt.is_empty() or g.von_selbst) and not g.laedt:
		var l := g.modelle()
		if l and l[0].pfad != p:
			g.zeigen.call_deferred(l[0], true)      # es soll gleich etwas zu sehen sein, am liebsten das Neueste


## Die neuesten sechs auf die Sockel, eins nach dem anderen geladen
func _sockel() -> void:
	var l := Galerie.modelle().filter(func(e: Dictionary) -> bool:
		var a := Galerie.angaben(e)
		return not a.has("fehler") and int(a.dreiecke) <= 160000).slice(0, 6)
	var stand := l.map(func(e: Dictionary) -> String: return "%s@%d" % [e.pfad, e.zeit])
	if stand == _alt:
		return
	_alt = stand
	for i in 6:
		_belegt[i] = String(l[i].pfad) if i < l.size() else ""
		_namen[i].text = String(l[i].titel).left(26) if i < l.size() else ""
		if i >= l.size():
			sockel[i].zeigen({}, KLEIN)
			continue
		var m := await Modell.laden(l[i].pfad)
		if _alt != stand:
			return
		if not m.has("fehler"):
			sockel[i].zeigen(m, KLEIN)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var an := projektion.modell.size() > 0
	var f := Vector3(projektion.farbe.r, projektion.farbe.g, projektion.farbe.b)
	if projektion.art == "holo" or projektion.art == "gitter" or not an:
		f = Vector3(0.16, 0.45, 0.70)
	elif projektion.art == "ton":
		f = Vector3(0.45, 0.40, 0.36)
	var hell := maxf(f.x, maxf(f.y, f.z))
	f = f / maxf(hell, 0.05) * clampf(hell, 0.25, 0.8) * ((0.35 + 0.65 * projektion.aufbau()) if an else 0.22)
	_schein = _schein.lerp(f, 1.0 - exp(-dt * 3.0))
	_welt.schein("galerie", _schein)
	_strahl_stoff.set_shader_parameter("farbe", _schein * 1.3 + Vector3(0.04, 0.12, 0.2))
	_strahl_stoff.set_shader_parameter("kraft", 1.0 if an else 0.6)
