extends SceneTree
## Schreibt die ganze Welt als Dreiecke nach /tmp/welt.json und /tmp/welt.bin, dazu die Pflanzen. Für blender/pflanzen_platz.py.
## Aufruf: Godot --path app -s res://werkzeuge/welt_schreiben.gd -- --flach
func _init() -> void:
	await process_frame
	var h: Node = load("res://haupt.tscn").instantiate()
	root.add_child(h); current_scene = h
	await create_timer(3.0).timeout
	load("res://skripte/wohnung.gd").jetzt.sofort()
	await process_frame
	var f := FileAccess.open("/tmp/welt.bin", FileAccess.WRITE)
	var l := []
	var weg := [h.welt._spiegel, h.spieler, h.helfer, h.durchsicht, h.tastatur, h.sitze]
	for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
		if weg.any(func(w: Node) -> bool: return w and w.is_ancestor_of(m)) or m.mesh == null: continue
		var pfl: bool = h.pflanzen.is_ancestor_of(m)
		var pfad := String(h.get_path_to(m))
		if "Himmel" in pfad or "Stadt" in pfad: continue
		if m.name.begins_with("_spiegel") or (m.top_level and not pfl): continue
		var g := m.global_transform
		for s in m.mesh.get_surface_count():
			if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var i: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
			if v.is_empty(): continue
			v = g * v
			var mat: Material = m.get_active_material(s)
			var art := ""
			if a[Mesh.ARRAY_TEX_UV2] and pfl:
				var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
				art = "uv2"
			l.append({"name": pfad, "teil": s, "mat": (mat.resource_name if mat else ""), "pflanze": pfl, "nv": v.size(), "ni": i.size(), "ov": f.get_position(), "sichtbar": m.visible,
				"ort": [g.origin.x, g.origin.y, g.origin.z], "mass": g.basis.x.length(), "uv2": art})
			f.store_buffer(v.to_byte_array()); f.store_buffer(i.to_byte_array())
			if art: f.store_buffer((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).to_byte_array())
	FileAccess.open("/tmp/welt.json", FileAccess.WRITE).store_string(JSON.stringify(l))
	# Reihenfolge der Pflanzen
	var p := []
	for r in h.pflanzen.get_children():
		for k in r.get_children(): p.append([String(r.name), String(h.get_path_to(k)), k.get_meta("nr", -1)])
	FileAccess.open("/tmp/pfl.json", FileAccess.WRITE).store_string(JSON.stringify(p))
	FileAccess.open("/tmp/pflanzen_stand.json", FileAccess.WRITE).store_string(FileAccess.get_file_as_string("res://assets/pflanzen.json"))
	print("Geschrieben: ", l.size(), " Netze")
	quit()
