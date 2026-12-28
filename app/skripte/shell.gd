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


static var _offen := {}                 ## laufende Fäden, damit beim Beenden keiner übrig bleibt


## Rechnet etwas in einem eigenen Faden und liefert das Ergebnis. Nicht im gemeinsamen Vorrat von Godot: dort warten schnelle
## Befehle sonst, bis ein langer Download fertig ist.
static func im_hintergrund(tun: Callable) -> Variant:
	var erg := []
	var f := Thread.new()
	if f.start(func() -> void: erg.append(tun.call())) != OK:
		return tun.call()
	_offen[f] = true
	while f.is_alive():
		await Engine.get_main_loop().process_frame
	if f.is_started():
		f.wait_to_finish()
	_offen.erase(f)
	return erg[0]


## Beim Beenden: Läuft noch ein Befehl, bricht Godot sonst hart ab, und der Starter sieht nicht mehr, ob neu gestartet werden soll
static func abschliessen(ms := 4000) -> void:
	var ende := Time.get_ticks_msec() + ms
	for f: Thread in _offen.keys():
		while f.is_alive() and Time.get_ticks_msec() < ende:
			OS.delay_msec(5)
		if f.is_started() and not f.is_alive():
			f.wait_to_finish()
	_offen.clear()
