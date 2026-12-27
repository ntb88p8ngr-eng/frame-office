class_name HandMenue
extends Schirm
## Reisemenü: kleine Tafel vor der Hand mit allen Orten im Büro.

signal reisen(ort: String)
signal heim

var _gitter: GridContainer
var _spieler: Spieler
var _hoehe: Label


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
	var h := UI.zeile(14)
	_hoehe = UI.text("", 32, 600)
	_hoehe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_hoehe)
	for k: Array in [["−", -0.05], ["+", 0.05]]:
		var b := UI.knopf(k[0], func() -> void:
			_spieler.hoeher(k[1])
			_hoehe_zeigen(), false, 44)
		b.custom_minimum_size = Vector2(110, 84)
		h.add_child(b)
	h.add_child(UI.knopf("Zurück auf 0", func() -> void:
		Einst.setze("kopfhoehe", 0.0)
		_hoehe_zeigen(), false, 28))
	v.add_child(h)
	_gitter = GridContainer.new()
	_gitter.columns = 2
	_gitter.add_theme_constant_override("h_separation", 16)
	_gitter.add_theme_constant_override("v_separation", 16)
	v.add_child(UI.rolle(_gitter))
	visible = false


func _hoehe_zeigen() -> void:
	_hoehe.text = "Augenhöhe %s m" % ("%.2f" % _spieler.augenhoehe()).replace(".", ",")
	wecken()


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
	_hoehe_zeigen()
	var k := _spieler.kamera
	var vor := -k.global_basis.z
	vor.y = 0
	vor = vor.normalized() if vor.length() > 0.1 else Vector3.FORWARD
	global_position = hand.global_position + Vector3(0, 0.16, 0) + vor * 0.12 if hand else k.global_position + vor * 0.55 + Vector3(0, -0.02, 0)
	var d := global_position - k.global_position
	if d.length() > 0.05:
		look_at(global_position + d, Vector3.UP)
	wecken()
