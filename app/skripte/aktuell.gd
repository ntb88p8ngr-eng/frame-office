extends Node
## Sucht über den Starter nach Updates. Autoload "Aktuell".

signal status(text: String, bereit: bool)

var text := ""
var bereit := false
var _faden: Thread


func starter() -> String:
	return OS.get_environment("FRAME_OFFICE_STARTER")


func pruefen() -> void:
	if _faden:
		return
	if starter().is_empty():
		_melden("Updates gibt es nur in der installierten Fassung.", false)
		return
	_melden("Suche nach Updates …", false)
	_faden = Thread.new()
	_faden.start(func() -> void:
		var aus := []
		OS.execute("bash", [starter(), "--aktualisieren"], aus)
		_fertig.call_deferred("".join(aus)))


func _fertig(aus: String) -> void:
	_faden.wait_to_finish()
	_faden = null
	var z := aus.strip_edges().split("\n")[-1]
	if z.begins_with("geladen "):
		_melden("Version %s ist bereit und startet beim nächsten Mal." % z.substr(8), true)
	elif z.begins_with("aktuell"):
		_melden("Du hast die neueste Version.", false)
	elif z.begins_with("kein-zugang"):
		_melden("Kein Zugriff auf das GitHub-Repo.", false)
	else:
		_melden("Die Suche hat nicht geklappt. Prüfe das WLAN.", false)


func _melden(t: String, b: bool) -> void:
	text = t
	bereit = b
	status.emit(t, b)


func _exit_tree() -> void:
	if _faden:
		_faden.wait_to_finish()
