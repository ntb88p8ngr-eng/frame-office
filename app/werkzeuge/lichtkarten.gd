extends SceneTree
## Wandelt die Rohdaten aus Blender in kompakte HDR-Texturen um.
## Aufruf: godot --headless --path app -s werkzeuge/lichtkarten.gd -- ORDNER_MIT_RAW

func _init() -> void:
	var quelle: String = OS.get_cmdline_user_args()[0]
	for datei in DirAccess.get_files_at(quelle):
		if not datei.ends_with(".raw"):
			continue
		var teile := datei.trim_suffix(".raw").rsplit("_", true, 1)
		var mass := teile[1].split("x")
		var bild := Image.create_from_data(int(mass[0]), int(mass[1]), false, Image.FORMAT_RGBH, FileAccess.get_file_as_bytes(quelle.path_join(datei)))
		# Apartment: Licht ändert sich langsam, Stufen mischten nur fremde Karten. Spiegelbilder brauchen sie für den weichen Glanz.
		if not (OS.get_cmdline_user_args().has("scharf") and (datei.begins_with("licht_") or datei.begins_with("punkt_"))):
			bild.generate_mipmaps()
		bild.convert(Image.FORMAT_RGBE9995)
		var fehler := ResourceSaver.save(bild, "res://assets/%s.res" % teile[0], ResourceSaver.FLAG_COMPRESS)
		print(teile[0], " ", mass, " ", error_string(fehler))
	quit()
