class_name Bogenschirm
extends Schirm
## Gebogener Monitor: Die Bildfläche folgt einem Kreisbogen, Zeiger und Finger treffen genau die Stelle, die man sieht.
## Der Ursprung liegt in der Mitte des Bogens, die Ränder kommen dem Betrachter entgegen.

const TEILE := 28
var radius := 1.0


func _init(pixel: Vector2i, mass_: Vector2, radius_: float) -> void:
	super(pixel, mass_)
	radius = radius_
	var bogen := 2.0 * asin(minf(mass_.x / 2.0 / radius, 1.0)) * radius      # mass_.x kommt als gerade Breite, gebraucht wird die Länge des Bogens
	mass = Vector2(bogen, mass_.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in TEILE + 1:
		var u := float(i) / TEILE
		for y in 2:
			st.set_uv(Vector2(u, y))
			st.set_normal(Vector3.BACK)
			st.add_vertex(_punkt((u - 0.5) * mass.x, mass.y * (0.5 - y)))
	for i in TEILE:
		var a := i * 2
		for q: int in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(q)
	_quad.mesh = st.commit()


func _punkt(x: float, y: float) -> Vector3:
	var a := x / radius
	return Vector3(sin(a) * radius, y, radius - cos(a) * radius)


func ebenenmass() -> Dictionary:
	var d := super()
	if not d.is_empty():
		d.radius = radius
	return d


func treffer(von: Vector3, richtung: Vector3) -> Dictionary:
	if not is_visible_in_tree():
		return {}
	var t := _quad.global_transform.affine_inverse()
	var o := t * von
	var d := t.basis * richtung
	# Schnitt mit dem Zylinder um (0, y, radius); die hintere Lösung ist die Innenseite, auf die man schaut
	var p := Vector2(o.x, o.z - radius)
	var q := Vector2(d.x, d.z)
	var a := q.dot(q)
	var b := p.dot(q)
	var w := b * b - a * (p.dot(p) - radius * radius)
	if a < 1e-9 or w < 0.0:
		return {}
	var s := (-b + sqrt(w)) / a
	var wo := o + d * s
	var x := atan2(wo.x, radius - wo.z) * radius
	if s <= 0.0 or wo.z > radius or absf(x) > mass.x / 2 or absf(wo.y) > mass.y / 2 or d.z >= -1e-6:
		return {}
	return {"abstand": s, "punkt": _quad.global_transform * wo, "pixel": _pixel(Vector3(x, wo.y, 0))}


func finger(spitze: Vector3) -> Dictionary:
	var p := _quad.global_transform.affine_inverse() * spitze
	var x := atan2(p.x, radius - p.z) * radius
	var tiefe := radius - Vector2(p.x, radius - p.z).length()
	if absf(x) > mass.x / 2 or absf(p.y) > mass.y / 2 or tiefe > 0.12 or tiefe < -0.06:
		return {}
	return {"tiefe": tiefe, "pixel": _pixel(Vector3(x, p.y, 0)), "punkt": _quad.global_transform * _punkt(x, p.y)}
