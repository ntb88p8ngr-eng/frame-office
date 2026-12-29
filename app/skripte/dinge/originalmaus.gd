class_name Originalmaus
extends Tischmaus
## Die Maus auf dem Schreibtisch im Apartment: das Netz aus dem Originalmodell, geführt wie die Maus im Büro.

var _original: MeshInstance3D
var _lage: Transform3D


## original: Netz mit Ecken in Weltkoordinaten; lage: Mitte unten, Nase nach -z
func _init(original: MeshInstance3D, lage: Transform3D) -> void:
	_original = original
	_lage = lage
	super("wohnen")


func _bild_bauen() -> void:
	bild = MeshInstance3D.new()
	bild.mesh = _original.mesh
	for i in _original.mesh.get_surface_count():
		bild.set_surface_override_material(i, _original.get_surface_override_material(i))
	bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bild.transform = _lage.affine_inverse()
	add_child(bild)
	_gr = Vector2(0.06, 0.09)
	for n: String in ["maus_links", "maus_rechts", "maus_rad"]:
		_teile[n] = Node3D.new()
		add_child(_teile[n])


func umziehen(r: String) -> void:
	raum = r


func hervorheben(_w: float) -> void:
	pass


## Ein Abheben gibt es hier nicht: Sie hängt am Kabel
func greifbar(_h: Hand) -> bool:
	return false


func _ende() -> void:
	super()
	freeze = true
