extends Node
## Offene Fenster der Brille und die Bildrate aller Spiegelungen. Autoload "Fenster".

var _grenze := 60
var _aktive: Array[Fensterspiegel] = []


func _ready() -> void:
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "bildrate":
			_verteilen())


func helfer() -> String:
	var p := OS.get_executable_path().get_base_dir().path_join("fenster")
	if FileAccess.file_exists(p):
		return p
	return ProjectSettings.globalize_path("res://").path_join("../helfer/build/fenster").simplify_path()


func verfuegbar() -> bool:
	return FileAccess.file_exists(helfer())


## Fragt die offenen Fenster ab, ohne die Darstellung anzuhalten.
func liste() -> Array[Dictionary]:
	var aus := []
	var id := WorkerThreadPool.add_task(func() -> void: OS.execute("timeout", ["6", helfer(), "liste"], aus))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	var erg: Array[Dictionary] = []
	for z in ("".join(aus)).split("\n", false):
		var t := z.split("\t")
		if t.size() < 6 or t[4] == "Frame Office" or t[5] == "Frame Office":
			continue
		erg.append({"display": t[0], "id": t[1], "breite": int(t[2]), "hoehe": int(t[3]), "klasse": t[4], "titel": t[5] if t[5] else t[4]})
	return erg


func ist_stream(e: Dictionary) -> bool:
	var s := (String(e.klasse) + " " + String(e.titel)).to_lower()
	return "streaming_client" in s or "steam link" in s or "steamlink" in s or "moonlight" in s


## Obergrenze aus der Leistungsregelung
func hoechstens(n: int) -> void:
	_grenze = n
	_verteilen()


## Mehrere Spiegelungen teilen sich das Budget, damit die Brille flüssig bleibt
func rate() -> int:
	var r := mini(int(Einst.hole("bildrate")), _grenze)
	return maxi(r / maxi(_aktive.size() - 1, 1), 12) if _aktive.size() > 2 else r


func anmelden(s: Fensterspiegel) -> void:
	if s not in _aktive:
		_aktive.append(s)
	_verteilen()


func abmelden(s: Fensterspiegel) -> void:
	_aktive.erase(s)
	_verteilen()


func _verteilen() -> void:
	for s in _aktive:
		s.takt_setzen()
