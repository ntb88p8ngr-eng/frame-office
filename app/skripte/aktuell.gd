extends Node
## Updates. Der Starter lädt sie nebenher und schreibt nach "stand", was er gerade tut. Autoload "Aktuell".

signal status(text: String, bereit: bool)

var text := ""
var bereit := false
var version := ""                   ## worum es gerade geht
var _alt := ""
var _uhr: Timer


func _ready() -> void:
	if starter().is_empty():
		return
	_uhr = Timer.new()
	_uhr.wait_time = 1.0
	_uhr.autostart = true
	_uhr.timeout.connect(_schauen)
	add_child(_uhr)


func starter() -> String:
	return OS.get_environment("FRAME_OFFICE_STARTER")


func ordner() -> String:
	return starter().get_base_dir()


## von_hand: auch eine Version noch einmal versuchen, die beim Start schon abgestürzt ist
func pruefen(von_hand := false) -> void:
	if starter().is_empty():
		_melden("Updates gibt es nur in der installierten Fassung.", false)
		return
	if bereit:
		return
	var s := _stand()
	if s and s[0] in ["suche", "laden", "auspacken"] and Time.get_unix_time_from_system() - FileAccess.get_modified_time(ordner().path_join("stand")) < 90:
		return                                    # läuft schon
	DirAccess.remove_absolute(ordner().path_join("stand"))
	_alt = ""
	_melden("Suche nach Updates …", false)
	var a := ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "bash", starter(), "--aktualisieren"]
	if von_hand:
		a.append("--neu")
	OS.create_process("env", a)


func _stand() -> PackedStringArray:
	var p := ordner().path_join("stand")
	return FileAccess.get_file_as_string(p).strip_edges().split(" ", false) if FileAccess.file_exists(p) else PackedStringArray()


func _schauen() -> void:
	var s := _stand()
	if s.is_empty() or " ".join(s) == _alt:
		return
	_alt = " ".join(s)
	version = s[1] if s.size() > 1 else ""
	match s[0]:
		"suche":
			_melden("Suche nach Updates …", false)
		"laden":
			_melden("Version %s wird geladen: %s %%" % [version, s[2] if s.size() > 2 else "0"], false)
		"auspacken":
			_melden("Version %s wird eingerichtet …" % version, false)
		"geladen", "aktuell":
			if version == Einst.version():
				_melden("Du hast die neueste Version.", false)
			else:
				_melden("Version %s ist bereit und startet beim nächsten Mal." % version, true)
		"gesperrt":
			_melden("Version %s ist beim Start abgestürzt, darum läuft weiter diese. „Nach Updates suchen“ versucht es noch einmal. Bericht: %s" % [version, ordner().path_join("absturz.txt")], false)
		"kein-zugang":
			_melden("Kein Zugriff auf das GitHub-Repo, oder GitHub nimmt gerade keine Anfragen an. Versuch es später noch einmal.", false)
		"platz":
			_melden("Zu wenig Speicherplatz. Für ein Update muss etwa 1 GB frei sein.", false)
		"offline":
			_melden("Die Verbindung ist abgebrochen. Was schon geladen ist, bleibt, und beim nächsten Mal geht es dort weiter.", false)
		_:
			_melden("Das Update hat nicht geklappt. Versuch es später noch einmal.", false)


func _melden(t: String, b: bool) -> void:
	text = t
	bereit = b
	status.emit(t, b)
