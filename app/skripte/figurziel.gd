class_name FigurZiel
extends Schirm
## Macht eine Figur anklickbar: verhält sich für Zeiger und Hände wie ein Schirm, hat aber kein Bild.

signal gewaehlt
signal gezeigt_auf

var figur: Figur


func _init(f: Figur = null) -> void:
	super(Vector2i(8, 8), Vector2(0.1, 0.1))
	_eigen = false
	ansicht.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_quad.visible = false
	figur = f


func _ready() -> void:
	pass


func _spiegeln() -> void:
	pass


func treffer(von: Vector3, richtung: Vector3) -> Dictionary:
	if not figur.is_visible_in_tree():
		return {}
	var h := 1.25 if figur.sitzt else 1.62
	var a := figur.global_position + Vector3(0, 0.25, 0)
	var b := figur.global_position + Vector3(0, h, 0)
	var p := Geometry3D.get_closest_points_between_segments(von, von + richtung * 12.0, a, b)
	if p[0].distance_to(p[1]) > 0.24:
		return {}
	return {"abstand": von.distance_to(p[0]) - 0.2, "punkt": p[0] - richtung * 0.2, "pixel": Vector2.ZERO}


func finger(spitze: Vector3) -> Dictionary:
	var a := figur.global_position
	if not figur.is_visible_in_tree() or absf(spitze.y - a.y - 0.8) > 0.8 or Vector2(spitze.x - a.x, spitze.z - a.z).length() > 0.26:
		return {}
	return {"tiefe": Vector2(spitze.x - a.x, spitze.z - a.z).length() - 0.2, "pixel": Vector2.ZERO, "punkt": spitze}


func zeigen(_pixel: Vector2) -> void:
	gezeigt_auf.emit()


func druecken(an: bool, _pixel := Vector2.ZERO, _doppelt := false) -> void:
	if an and not _gedrueckt:
		gewaehlt.emit()
	_gedrueckt = an


func rollen(_richtung: float) -> void:
	pass


func rollen_quer(_richtung: float) -> void:
	pass


func taste(_e: InputEvent) -> void:
	pass


func schreibt() -> bool:
	return false
