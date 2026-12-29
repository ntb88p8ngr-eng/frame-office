extends Node
## Eine Zwischenablage für alles: Chef-OS, jedes Linux-Programm, der Linux-Desktop und SteamOS. Autoload "Gemeinsam".
## Jedes Programm hat seinen eigenen X-Server, darum hält ein kleiner Dienst (fenster ablage-dienst) den Text überall bereit.
## Mit „Eine Zwischenablage für alle Programme“ wandert auch weiter, was in einem Programm kopiert wird; was ein Passwortmanager
## als geheim kennzeichnet, bleibt, wo es ist. Der Text bleibt auf der Brille und wird nirgends gespeichert.

var _dienst := {}
var _desktop_zuletzt := ""
var _naechste := 0.0


func _ready() -> void:
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "ablage_teilen":
			_aus())


func _an() -> bool:
	if _dienst and OS.is_process_running(_dienst.pid):
		return true
	if not Fenster.verfuegbar() or DisplayServer.get_name() == "headless":
		return false
	_dienst = OS.execute_with_pipe(Fenster.helfer(), PackedStringArray(["ablage-dienst"]) + (PackedStringArray(["teilen"]) if Einst.hole("ablage_teilen") else PackedStringArray()), false)
	return not _dienst.is_empty()


func _aus() -> void:
	if _dienst:
		(_dienst.stdio as FileAccess).close()
		if OS.is_process_running(_dienst.pid):
			OS.create_process("kill", [str(_dienst.pid)])
		_dienst = {}


func _exit_tree() -> void:
	_aus()


## Legt den Text überall ab
func setzen(t: String) -> void:
	if t.is_empty():
		return
	if _an():
		var b := t.to_utf8_buffer()
		if b.size() <= 200000:
			(_dienst.stdio as FileAccess).store_buffer(("%d\n" % b.size()).to_utf8_buffer() + b)
			(_dienst.stdio as FileAccess).flush()
	if _desktop_laeuft():
		_desktop_zuletzt = t
		Shell.warte(["bash", Programme.skript("desktop-ablage.sh"), "setzen", t.left(100000)])


func _desktop_laeuft() -> bool:
	return Fenster.offene().any(func(q: Fensterspiegel) -> bool: return q.get_meta("programm", "") == "Desktop")


## Der Plasma-Desktop hat eine eigene Zwischenablage: Was dort neu kopiert wurde, kommt zu den anderen
func desktop_holen() -> void:
	if not _desktop_laeuft():
		return
	var e := await Shell.warte(["bash", Programme.skript("desktop-ablage.sh"), "holen"])
	var t := String(e.text)
	if e.code == 0 and t and t != _desktop_zuletzt:
		_desktop_zuletzt = t
		if _an():
			var b := t.to_utf8_buffer()
			if b.size() <= 200000:
				(_dienst.stdio as FileAccess).store_buffer(("%d\n" % b.size()).to_utf8_buffer() + b)
				(_dienst.stdio as FileAccess).flush()
				await get_tree().create_timer(0.3).timeout


func _process(dt: float) -> void:
	_naechste -= dt
	if _naechste > 0.0:
		return
	_naechste = 2.5
	if Einst.hole("ablage_teilen") and not Fenster.offene().is_empty():
		_an()
		desktop_holen()
