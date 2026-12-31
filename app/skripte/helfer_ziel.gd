class_name HelferZiel
extends Schirm
## Macht den Helfer anklickbar, wie FigurZiel bei den Agents

signal gewaehlt

var helfer: Node3D


func _init(h: Node3D = null) -> void:
	super(Vector2i(8, 8), Vector2(0.1, 0.1))
	_eigen = false
	nimmt_tasten = false
	ansicht.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_quad.visible = false
	helfer = h


func _ready() -> void:
	pass


func _spiegeln() -> void:
	pass


func treffer(von: Vector3, richtung: Vector3) -> Dictionary:
	if not helfer.is_visible_in_tree():
		return {}
	var m := helfer.global_position
	var s := richtung.normalized().dot(m - von)
	if s < 0.05 or s > 9.0:
		return {}
	var p := von + richtung.normalized() * s
	if p.distance_to(m) > 0.105 + 0.006 * s:
		return {}
	return {"abstand": s - 0.06, "punkt": p, "pixel": Vector2.ZERO}


func finger(spitze: Vector3) -> Dictionary:
	var d := spitze.distance_to(helfer.global_position)
	if not helfer.is_visible_in_tree() or d > 0.14:
		return {}
	return {"tiefe": d - 0.085, "pixel": Vector2.ZERO, "punkt": spitze}


func zeigen(_pixel: Vector2) -> void:
	pass


func druecken(an: bool, _pixel := Vector2.ZERO, _doppelt := false) -> void:
	if an == _gedrueckt:
		return
	_gedrueckt = an
	if an:
		if not helfer.maus_start():
			gewaehlt.emit()
	else:
		helfer.maus_ende()


func rollen(_richtung: float) -> void:
	pass


func rollen_quer(_richtung: float) -> void:
	pass


func taste(_e: InputEvent) -> void:
	pass
