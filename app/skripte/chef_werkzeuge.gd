class_name ChefWerkzeuge
extends Node
## Was Claude im Chefbüro tun darf: Chef-OS bedienen und, nach Erlaubnis, Befehle im Linux der Brille ausführen.

const LANG := 14000               ## so viele Zeichen Ausgabe gehen höchstens zurück

var os: ChefOS
var fragen := Callable()           ## (titel, inhalt) -> bool, fragt den Nutzer


func liste() -> Array[Dictionary]:
	var t := func(text: String) -> Dictionary: return {"type": "string", "description": text}
	var w := func(n: String, text: String, felder: Dictionary, pflicht: Array) -> Dictionary:
		return {"name": n, "text": text, "felder": {"type": "object", "properties": felder, "required": pflicht}}
	var apps := ", ".join(ChefOS.APPS.map(func(a: Dictionary) -> String: return a.id))
	return [
		w.call("befehl", "Führt einen Bash-Befehl im Linux der Steam Frame aus (SteamOS, ARM64, normaler Benutzer, kein sudo, Zeitlimit 120 s). Der Nutzer sieht den Befehl und muss ihn erlauben. Für Dauerläufer nohup und & benutzen.", {"befehl": t.call("Der Befehl"), "zweck": t.call("Ein kurzer Satz für den Nutzer: was passiert und warum")}, ["befehl", "zweck"]),
		w.call("datei_schreiben", "Schreibt eine Textdatei im Benutzerordner. Braucht die Erlaubnis des Nutzers.", {"pfad": t.call("Absoluter Pfad oder ~/…"), "inhalt": t.call("Vollständiger Inhalt")}, ["pfad", "inhalt"]),
		w.call("datei_lesen", "Liest eine Textdatei. Braucht die Erlaubnis des Nutzers.", {"pfad": t.call("Absoluter Pfad oder ~/…")}, ["pfad"]),
		w.call("app_oeffnen", "Öffnet eine App im Chef-OS. Apps: " + apps, {"app": t.call("Kennung der App"), "monitor": {"type": "integer", "description": "0 = Chef-PC, 1 bis 6 = Monitore am Studio-Schreibtisch"}}, ["app"]),
		w.call("programm_starten", "Startet ein installiertes Linux-Programm und zeigt es auf einem Monitor oder schwebend im Raum.", {"name": t.call("Name oder Teil des Namens"), "schwebend": {"type": "boolean"}, "monitor": {"type": "integer"}}, ["name"]),
		w.call("programme_auflisten", "Listet die installierten Linux-Programme.", {}, []),
		w.call("bildschirm_ansehen", "Macht ein Bild von einem Monitor im Büro, um zu sehen, was dort gezeigt wird.", {"monitor": {"type": "integer", "description": "0 = Chef-PC, 1 bis 6 = Studio"}}, ["monitor"]),
		w.call("licht", "Stellt das Licht im Büro ein.", {"farbe": t.call("Akzentfarbe als Hex, z. B. #ff5511"), "linien": {"type": "number", "description": "Stärke der Lichtlinien 0 bis 2"}, "lampen": {"type": "number", "description": "Stärke der Lampen 0.02 bis 1.6"}}, []),
		w.call("monitore", "Anzahl (1 bis 6) und Größe (24 bis 50 Zoll) am Studio-Schreibtisch.", {"anzahl": {"type": "integer"}, "zoll": {"type": "number"}}, []),
	] + Team.chef_werkzeuge()


func _erlaubt(titel: String, inhalt: String) -> bool:
	return await fragen.call(titel, inhalt)


static func _pfad(p: String) -> String:
	p = p.strip_edges()
	return OS.get_environment("HOME").path_join(p.substr(2)) if p.begins_with("~/") else p


func _os_auf(nr: int) -> ChefOS:
	var h := get_tree().current_scene
	if nr <= 0 or not h.get("studio"):
		return h.os_ if h.get("os_") else os
	var p: Array = h.studio.paare()
	return p[mini(nr, p.size()) - 1][1]


## Rückgabe: Text, oder {"text", "bild"} mit JPEG-Bytes
func ausfuehren(name_: String, a: Dictionary) -> Variant:
	match name_:
		"team_stand", "ziel_an_buero", "auftrag_an_agent":
			return await Team.chef_werkzeug(name_, a, _erlaubt)
		"befehl":
			var b := String(a.get("befehl", ""))
			if not await _erlaubt(String(a.get("zweck", "Befehl ausführen")), b):
				return "Der Nutzer hat diesen Befehl abgelehnt. Frag nach, was er stattdessen möchte."
			return await _befehl(b)
		"datei_schreiben":
			var p := _pfad(String(a.get("pfad", "")))
			var t := String(a.get("inhalt", ""))
			if not await _erlaubt("Datei schreiben: " + p, t.left(1200) + ("\n…" if t.length() > 1200 else "")):
				return "Der Nutzer hat das Schreiben abgelehnt."
			DirAccess.make_dir_recursive_absolute(p.get_base_dir())
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f == null:
				return "Fehler: %s ist nicht beschreibbar." % p
			f.store_string(t)
			return "Geschrieben: %s (%d Zeichen)" % [p, t.length()]
		"datei_lesen":
			var p := _pfad(String(a.get("pfad", "")))
			if p.simplify_path().ends_with("schluessel.cfg"):
				return "Diese Datei enthält API-Keys und bleibt gesperrt."
			if not await _erlaubt("Datei lesen", p):
				return "Der Nutzer hat das Lesen abgelehnt."
			if not FileAccess.file_exists(p):
				return "Fehler: %s gibt es nicht." % p
			return _kurz(FileAccess.get_file_as_string(p))
		"app_oeffnen":
			var id := String(a.get("app", ""))
			if ChefOS.APPS.filter(func(x: Dictionary) -> bool: return x.id == id).is_empty():
				return "Fehler: Diese App gibt es nicht."
			_os_auf(int(a.get("monitor", 0))).oeffnen(id)
			return "Geöffnet."
		"programme_auflisten":
			return "\n".join(Programme.liste().map(func(e: Dictionary) -> String: return "%s: %s" % [e.name, e.text]))
		"programm_starten":
			var n := String(a.get("name", "")).to_lower()
			for e in Programme.liste():
				if n in e.name.to_lower():
					var f: Dictionary = await Programme.starten(e)
					if f.is_empty():
						return "%s ist gestartet, aber ich finde kein Fenster dazu." % e.name
					if a.get("schwebend", false):
						Programme.schweben_gewuenscht.emit(f, e)
						return "%s schwebt jetzt im Raum." % e.name
					var o := _os_auf(int(a.get("monitor", 1)))
					o.oeffnen("fenster", f)
					return "%s läuft auf dem Monitor." % e.name
			return "Fehler: Kein Programm mit diesem Namen gefunden."
		"bildschirm_ansehen":
			var o := _os_auf(int(a.get("monitor", 0)))
			await RenderingServer.frame_post_draw
			var b := o.get_viewport().get_texture().get_image()
			if b == null:
				return "Fehler: Das Bild ließ sich nicht holen."
			b.convert(Image.FORMAT_RGB8)
			b.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
			return {"text": "Bild vom Monitor:", "bild": b.save_jpg_to_buffer(0.8)}
		"licht":
			if a.has("farbe") and Color.html_is_valid(String(a.farbe)):
				Einst.setze("farbwechsel", false)
				Einst.setze("akzent", Color.html(String(a.farbe)))
			if a.has("linien"):
				Einst.setze("akzent_kraft", clampf(float(a.linien), 0, 2))
			if a.has("lampen"):
				Einst.setze("warm_kraft", clampf(float(a.lampen), 0.02, 1.6))
			return "Licht eingestellt."
		"monitore":
			if a.has("anzahl"):
				Einst.setze("studio_anzahl", clampi(int(a.anzahl), 1, 6))
			if a.has("zoll"):
				Einst.setze("studio_zoll", clampf(float(a.zoll), Studio.MIN_ZOLL, Studio.MAX_ZOLL))
			return "Eingestellt."
	return "Fehler: unbekanntes Werkzeug."


static func _kurz(t: String) -> String:
	return t if t.length() <= LANG else t.left(LANG / 2) + "\n… (%d Zeichen ausgelassen) …\n" % (t.length() - LANG) + t.right(LANG / 2)


func _befehl(b: String) -> String:
	var aus := []
	var code := [0]
	var id := WorkerThreadPool.add_task(func() -> void:
		code[0] = OS.execute("timeout", ["120", "bash", "-c", "cd \"$HOME\"; exec </dev/null; " + b], aus, true))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	var t := "".join(aus).strip_edges()
	return _kurz("%s%s" % [t if t else "(keine Ausgabe)", "\n[Zeitlimit von 120 s erreicht]" if code[0] == 124 else "\n[Fehlercode %d]" % code[0] if code[0] != 0 else ""])
