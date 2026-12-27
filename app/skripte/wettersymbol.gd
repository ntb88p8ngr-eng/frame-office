class_name Wettersymbol
extends Control

var code: int
var tag: bool


func _init(c := 0, t := true) -> void:
	code = c
	tag = t
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := size / 2
	var klar := code <= 2
	var wolke := code >= 1
	if klar or code == 80:
		var m := o + (Vector2(-0.14, -0.14) * s if wolke else Vector2.ZERO)
		var r := s * (0.19 if wolke else 0.23)
		if tag:
			draw_circle(m, r, Color(1, 0.82, 0.32), true, -1, true)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8)
				draw_line(m + d * r * 1.32, m + d * r * 1.68, Color(1, 0.82, 0.32), s * 0.045, true)
		else:
			# Mondsichel aus zwei Kreisen
			var d := r * 0.55
			var r2 := r * 0.86
			var a := (d * d + r * r - r2 * r2) / (2 * d)
			var h := sqrt(r * r - a * a)
			var dreh := -0.6
			var p := PackedVector2Array()
			for i in 33:
				p.append(m + Vector2.from_angle(dreh + lerpf(atan2(h, a), TAU - atan2(h, a), i / 32.0)) * r)
			for i in range(1, 24):
				p.append(m + Vector2.from_angle(dreh) * d + Vector2.from_angle(dreh + lerpf(TAU - atan2(h, a - d), atan2(h, a - d), i / 24.0)) * r2)
			draw_colored_polygon(p, Color(0.95, 0.93, 0.82))
	if wolke:
		var f := Color(0.93, 0.95, 0.98) if code <= 3 else Color(0.72, 0.77, 0.85)
		var m := o + Vector2(0, 0.04 if code <= 3 else -0.10) * s
		draw_circle(m + Vector2(-0.19, 0.04) * s, s * 0.14, f, true, -1, true)
		draw_circle(m + Vector2(0.02, -0.07) * s, s * 0.19, f, true, -1, true)
		draw_circle(m + Vector2(0.22, 0.03) * s, s * 0.15, f, true, -1, true)
		draw_rect(Rect2(m + Vector2(-0.19, 0.0) * s, Vector2(0.41, 0.18) * s), f)
		if code >= 95:
			draw_colored_polygon(PackedVector2Array([m + Vector2(0.04, 0.2) * s, m + Vector2(-0.10, 0.40) * s, m + Vector2(0.0, 0.40) * s, m + Vector2(-0.05, 0.56) * s, m + Vector2(0.13, 0.33) * s, m + Vector2(0.03, 0.33) * s, m + Vector2(0.12, 0.2) * s]), Color(1, 0.8, 0.25))
		elif code >= 45 and code <= 48:
			for i in 3:
				draw_line(m + Vector2(-0.28, 0.27 + i * 0.09) * s, m + Vector2(0.30, 0.27 + i * 0.09) * s, Color(1, 1, 1, 0.55), s * 0.035, true)
		elif (code >= 71 and code <= 77) or code >= 85:
			for i in 3:
				draw_circle(m + Vector2(-0.17 + i * 0.19, 0.30 + 0.09 * (i % 2)) * s, s * 0.035, Color.WHITE, true, -1, true)
		elif code >= 51:
			for i in 3:
				var a := m + Vector2(-0.14 + i * 0.18, 0.26) * s
				draw_line(a, a + Vector2(-0.05, 0.16) * s, Color(0.45, 0.75, 1.0), s * 0.045, true)
