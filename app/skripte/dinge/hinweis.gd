class_name Hinweis
extends Node3D
## Kurze schwebende Schrift, die zum Betrachter schaut und von selbst verschwindet.

static var ort_: Node3D
static var _liste := []


static func zeigen(text: String, wo: Vector3, gr := 0.0011, dauer := 1.6, farbe := Color(1, 0.86, 0.66)) -> void:
	if not is_instance_valid(ort_):
		return
	_liste = _liste.filter(func(l: Variant) -> bool: return is_instance_valid(l))
	if _liste.size() > 5:
		_liste.pop_front().queue_free()
	var l := Label3D.new()
	l.text = text
	l.font = UI.schrift(700)
	l.font_size = 64
	l.pixel_size = gr
	l.modulate = farbe
	l.outline_size = 14
	l.outline_modulate = Color(0.02, 0.02, 0.03, 0.75)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.shaded = false
	l.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	ort_.add_child(l)
	l.global_position = wo
	_liste.append(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", wo.y + 0.06, dauer)
	tw.parallel().tween_property(l, "modulate:a", 0.0, dauer * 0.4).set_delay(dauer * 0.6)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, dauer * 0.4).set_delay(dauer * 0.6)
	tw.tween_callback(l.queue_free)
