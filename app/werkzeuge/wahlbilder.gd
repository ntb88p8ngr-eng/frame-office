extends SceneTree
## Malt die Bilder für die Auswahl der Figuren. Aufruf mit Fenster: godot --path app -s werkzeuge/wahlbilder.gd -- ZIELORDNER

func _init() -> void:
	await process_frame
	var ziel: String = OS.get_cmdline_user_args()[0]
	var F: GDScript = load("res://skripte/figur.gd")
	RenderingServer.global_shader_parameter_set("warm_staerke", 1.0)
	RenderingServer.global_shader_parameter_set("akzent_licht", Vector3(1, 1, 1))
	var nr := {"robo": [0], "mensch": [31, 108], "astro": [0], "gemischt": [0, 26, 0]}
	for m: String in ["robo", "mensch", "astro", "gemischt"]:
		var v := _buehne(Vector2i(420, 380))
		var l: Array = nr[m]
		for i in l.size():
			var art: String = m if m != "gemischt" else ["robo", "mensch", "astro"][i]
			var f: Node3D = F.new([Color("ff8533"), Color("2f8fd8"), Color("e0608a")][i], "z_kopfhoerer" if art == "robo" else "", art, l[i])
			v.add_child(f)
			f.position = Vector3((i - (l.size() - 1) / 2.0) * 0.62, 0, -0.25 * absf(i - (l.size() - 1) / 2.0) if l.size() > 2 else 0.0)
			f.rotation.y = 0.25 if l.size() == 1 else -0.2 * (i - (l.size() - 1) / 2.0)
			f.beleuchten([Vector3(0.42, 0.38, 0.33), Vector3(0.10, 0.10, 0.11), Vector3(0.05, 0.05, 0.07)])
			f.haltung = "winken" if i == 0 else "stehen"
		var k := _kamera(v, Vector3(0, 1.36, [2.3, 3.0, 3.9][l.size() - 1]), Vector3(0, 1.36, 0), 24)
		await _bild(v, ziel.path_join("wahl_team_%s.webp" % m))
	var modell: GDScript = load("res://skripte/helfer_figur.gd")
	for m: Array in modell.MODELLE:
		var v := _buehne(Vector2i(420, 380))
		var f: Node3D = modell.new(m[0])
		v.add_child(f)
		f.rotation.y = 0.24
		f.bewegen(0.32, 1.0, 0.45, false, false, "", Vector2.ZERO)
		_kamera(v, Vector3(0, 0.04, 0.78), Vector3(0, -0.012, 0), 24)
		await _bild(v, ziel.path_join("wahl_helfer_%s.webp" % m[0]))
	quit()


func _buehne(g: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = g
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	return v


func _kamera(v: SubViewport, von: Vector3, auf: Vector3, winkel: float) -> Camera3D:
	var k := Camera3D.new()
	v.add_child(k)
	k.fov = winkel
	k.near = 0.02
	k.position = von
	k.look_at(auf)
	k.make_current()
	return k


func _bild(v: SubViewport, pfad: String) -> void:
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var i := v.get_texture().get_image()
	i.save_webp(pfad, true, 0.92)
	print("DRUCK ", pfad)
	v.queue_free()
