class_name Shell
extends RefCounted
## Führt Befehle aus und liest ihre Ausgabe.
## Godot reicht Argumente beim Mitlesen durch eine zweite Shell. Ohne diesen Schutz würden $, " und ` darin schon vorher ausgewertet.


static func schutz(s: String) -> String:
	return s.replace("\\", "\\\\").replace("\"", "\\\"").replace("$", "\\$").replace("`", "\\`")


## Wartet auf das Ende. Aus einem WorkerThread aufrufen, wenn es länger dauern kann.
static func lauf(argumente: PackedStringArray, mit_fehlern := false) -> Dictionary:
	var a := PackedStringArray()
	for x in argumente.slice(1):
		a.append(schutz(x))
	var aus := []
	var code := OS.execute(argumente[0], a, aus, mit_fehlern)
	return {"code": code, "text": "".join(aus)}


## Wie lauf(), aber ohne das Bild anzuhalten
static func warte(argumente: PackedStringArray, mit_fehlern := false) -> Dictionary:
	var erg := {}
	var id := WorkerThreadPool.add_task(func() -> void: erg.merge(lauf(argumente, mit_fehlern)))
	while not WorkerThreadPool.is_task_completed(id):
		await Engine.get_main_loop().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	return erg
