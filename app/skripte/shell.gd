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
	return await im_hintergrund(lauf.bind(argumente, mit_fehlern))


static var _offen := {}                 ## laufende Aufgaben, damit beim Beenden keine übrig bleibt


## Rechnet etwas in einem anderen Faden und liefert das Ergebnis
static func im_hintergrund(tun: Callable) -> Variant:
	var erg := []
	var id := WorkerThreadPool.add_task(func() -> void: erg.append(tun.call()))
	_offen[id] = true
	while not WorkerThreadPool.is_task_completed(id):
		await Engine.get_main_loop().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	_offen.erase(id)
	return erg[0]


## Beim Beenden: Läuft noch ein Befehl, bricht Godot sonst hart ab, und der Starter sieht nicht mehr, ob neu gestartet werden soll
static func abschliessen(ms := 4000) -> void:
	var ende := Time.get_ticks_msec() + ms
	for id: int in _offen.keys():
		while not WorkerThreadPool.is_task_completed(id) and Time.get_ticks_msec() < ende:
			OS.delay_msec(5)
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
	_offen.clear()
