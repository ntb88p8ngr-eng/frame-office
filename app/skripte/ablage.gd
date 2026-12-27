class_name Ablage
extends RefCounted
## Schreibt größere JSON-Dateien im Hintergrund, damit das Sichern kein Bild kostet.

static var _laeuft := {}
static var _naechste := {}


static func schreiben(pfad: String, daten: Variant) -> void:
	daten = daten.duplicate(true)
	if _laeuft.has(pfad):
		_naechste[pfad] = daten        # nur der neueste Stand zählt
		return
	_laeuft[pfad] = WorkerThreadPool.add_task(func() -> void:
		jetzt(pfad, daten)
		_fertig.call_deferred(pfad))


static func _fertig(pfad: String) -> void:
	if not _laeuft.has(pfad):
		return
	WorkerThreadPool.wait_for_task_completion(_laeuft[pfad])
	_laeuft.erase(pfad)
	if _naechste.has(pfad):
		var d: Variant = _naechste[pfad]
		_naechste.erase(pfad)
		schreiben(pfad, d)


## Erst daneben schreiben, dann tauschen: Ein Absturz mittendrin kostet so nichts
static func jetzt(pfad: String, daten: Variant) -> void:
	pfad = ProjectSettings.globalize_path(pfad)
	DirAccess.make_dir_recursive_absolute(pfad.get_base_dir())
	var f := FileAccess.open(pfad + ".neu", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(daten))
		f.close()
		DirAccess.rename_absolute(pfad + ".neu", pfad)


## Wartet auf alles, was noch schreibt
static func abschliessen() -> void:
	for pfad: String in _laeuft.keys():
		WorkerThreadPool.wait_for_task_completion(_laeuft[pfad])
		_laeuft.erase(pfad)
		if _naechste.has(pfad):
			jetzt(pfad, _naechste[pfad])
			_naechste.erase(pfad)
