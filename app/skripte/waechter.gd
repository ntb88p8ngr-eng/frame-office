extends Node
## Merkt sich auf der Platte, was gerade zum ersten Mal läuft. Stürzt die App dabei ab, bleibt genau das beim nächsten
## Start aus, statt dass Frame Office gar nicht mehr startet. Autoload "Waechter".

const DATEI := "user://waechter.cfg"
const RUHE := 20.0                  ## so lange muss etwas laufen, bis es als sicher gilt

var sicher := OS.get_environment("FRAME_OFFICE_SICHER") == "1"   ## der Starter hat den sicheren Modus gewählt
var ebenen_frei := false            ## dürfen Bildschirme als eigene Ebenen direkt auf die Linsen?
var meldung := ""
var datei := DATEI
var _cfg := ConfigFile.new()


func _ready() -> void:
	laden()
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "schirm_ebenen" and Einst.hole(n) and ebenen_frei:
			_probe_ebenen())


func laden() -> void:
	_cfg = ConfigFile.new()
	_cfg.load(datei)
	ebenen_frei = false
	meldung = ""
	var war := _proben()
	for was in war:
		_probe(was, false)
	if "klarbild" in war:
		Einst.setze("durchsicht_bild", "system")
		meldung = "Das Klarbild der Durchsicht hat Frame Office abstürzen lassen. Ich habe auf das Bild von SteamVR umgestellt. Unter Einstellungen → Durchsicht kannst du es wieder einschalten."
	elif "ebenen" in war:
		Einst.setze("schirm_ebenen", false)
		meldung = "Die Bildschirme direkt auf den Linsen haben Frame Office abstürzen lassen. Ich habe sie ausgeschaltet. Unter Einstellungen → Bildschirme kannst du sie wieder einschalten."
	elif sicher:
		meldung = "Sicherer Start am Schreibtisch mit einfacher Grafik. Start-Apps, Handverfolgung, Mikrofon und zusätzliche VR-Ebenen pausieren."
	if not sicher and _cfg.get_value("gut", "ebenen", "") == _kennung():
		ebenen_frei = true


## Die App läuft seit ein paar Sekunden stabil: jetzt das Heiklere dazunehmen
func stabil() -> void:
	if sicher or ebenen_frei:
		return
	ebenen_frei = true
	if Einst.hole("schirm_ebenen"):
		_probe_ebenen()


func _kennung() -> String:
	var x := XRServer.find_interface("OpenXR")
	return "%s %s" % [Einst.version(), (x.get_system_info() as Dictionary).get("XRRuntimeVersion", "") if x and x.is_initialized() else ""]


func _probe_ebenen() -> void:
	probieren("ebenen", func() -> bool: return Einst.hole("schirm_ebenen"))


## Etwas Heikles geht jetzt los. Läuft es eine Weile, gilt es für diese Version als sicher; stürzt die App vorher ab, bleibt es aus.
func probieren(was: String, noch_an := Callable()) -> void:
	if _cfg.get_value("gut", was, "") == _kennung():
		return
	print("Wächter: Probe für ", was)
	_probe(was, true)
	await get_tree().create_timer(RUHE).timeout
	if was in _proben():
		if not noch_an.is_valid() or noch_an.call():
			_cfg.set_value("gut", was, _kennung())
			print("Wächter: ", was, " läuft")
		_probe(was, false)


func _proben() -> Array:
	return Array(String(_cfg.get_value("probe", "was", "")).split(",", false))


func _probe(was: String, an: bool) -> void:
	var l := _proben()
	l.erase(was)
	if an:
		l.append(was)
	_cfg.set_value("probe", "was", ",".join(l))
	_cfg.save(datei)


func _exit_tree() -> void:             # ordentlich beendet
	for was in _proben():
		_probe(was, false)


## Bericht des Starters über den letzten Absturz
func bericht() -> String:
	var p := Aktuell.ordner().path_join("absturz.txt")
	return FileAccess.get_file_as_string(p) if Aktuell.starter() and FileAccess.file_exists(p) else ""


## Beim nächsten Start wieder alles einschalten
func normal() -> void:
	DirAccess.remove_absolute(Aktuell.ordner().path_join("sicher"))
