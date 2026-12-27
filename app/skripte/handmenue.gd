class_name HandMenue
extends Schirm
## Reisemenü: kleine Tafel vor der Hand mit allen Orten im Büro.

signal reisen(ort: String)
signal heim

var _gitter: GridContainer
var _spieler: Spieler


func _init(s: Spieler = null) -> void:
	super(Vector2i(900, 760), Vector2(0.36, 0.304))
	_spieler = s


func _ready() -> void:
	super()
	rate = func() -> float: return 2.0
	var p := PanelContainer.new()
	p.theme = UI.thema()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", UI.box(UI.GRUND, 0, 34))
	ansicht.add_child(p)
	var v := UI.spalte(22)
	p.add_child(v)
	var z := UI.zeile(16)
	z.add_child(UI.dehnen(UI.text("Wohin?", 44, 700)))
	z.add_child(UI.knopf("Schließen", func() -> void: visible = false, false, 30))
	v.add_child(z)
	_gitter = GridContainer.new()
	_gitter.columns = 2
	_gitter.add_theme_constant_override("h_separation", 16)
	_gitter.add_theme_constant_override("v_separation", 16)
	v.add_child(UI.rolle(_gitter))
	visible = false


func umschalten(hand: Node3D) -> void:
	if visible:
		visible = false
		return
	UI.leeren(_gitter)
	for o: String in Grundriss.orte:
		var b := UI.knopf(Grundriss.orte[o][0], func() -> void:
			visible = false
			reisen.emit(o), false, 34)
		b.custom_minimum_size = Vector2(404, 92)
		_gitter.add_child(b)
	visible = true
	var k := _spieler.kamera
	var vor := -k.global_basis.z
	vor.y = 0
	vor = vor.normalized() if vor.length() > 0.1 else Vector3.FORWARD
	global_position = hand.global_position + Vector3(0, 0.16, 0) + vor * 0.12 if hand else k.global_position + vor * 0.55 + Vector3(0, -0.02, 0)
	var d := global_position - k.global_position
	if d.length() > 0.05:
		look_at(global_position + d, Vector3.UP)
	wecken()
