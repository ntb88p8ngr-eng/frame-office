class_name Aufgaben
extends RefCounted
## Laufende Programme der Brille, zusammengefasst nach dem, was man gestartet hat.

const ABFRAGE := "id -u; echo ==; ps -eo pid=,ppid=,uid=,etimes=,pcpu=,rss=,comm:40=,args=; echo ==; for f in $(grep -lzs '^FRAME_OFFICE_PROGRAMM=' /proc/[0-9]*/environ 2>/dev/null); do p=${f#/proc/}; p=${p%/environ}; printf '%s\\t' \"$p\"; tr '\\0' '\\n' <$f 2>/dev/null | sed -n 's/^FRAME_OFFICE_PROGRAMM=//p; s/^DISPLAY=/D:/p' | tr '\\n' '\\t'; echo; done; echo ==; timeout 2 flatpak ps --columns=pid,child-pid,application 2>/dev/null"
## Teile von SteamOS und Frame Office selbst, die man nicht beenden sollte
const SYSTEM := ["steam", "steamwebhelper", "vrserver", "vrcompositor", "vrmonitor", "vrdashboard", "vrwebhelper", "vrstartup", "vrlink", "gamescope", "gamescope-wl", "gamescopereaper", "mangoapp", "systemd", "(sd-pam)",
	"dbus-daemon", "dbus-broker", "dbus-broker-lau", "pipewire", "pipewire-pulse", "wireplumber", "xwayland", "kwin_wayland", "kwin_x11", "plasmashell", "ksmserver", "kded6", "kded5", "startplasma-way", "xdg-desktop-por", "xdg-document-po",
	"xdg-permission-", "frame-office.arm", "frame-office.sh", "godot", "sshd", "bash", "sh", "sleep", "ps", "grep", "tr", "sed", "timeout", "fenster", "reaper", "srt-bwrap", "pv-adverb", "flatpak-session", "flatpak-portal", "gvfsd", "ibus-daemon", "agent"]


## Je Programm: {"name", "art" (eigen, rest, flatpak, sonst), "pids", "seit", "cpu", "mb", "display", "fenster", "system"}
static func liste(alle := false) -> Array[Dictionary]:
	var roh := await Shell.warte(["sh", "-c", ABFRAGE])
	var stand := {}
	var fenster := await Programme.offene_fenster(stand)
	var l := auswerten(roh.text, fenster, OS.get_process_id(), alle, Programme.gezeigt)
	for a in l:
		a["geprueft"] = stand.ok
	return l


static func aufraeumbar(a: Dictionary) -> bool:
	return a.art in ["eigen", "rest"] and not a.fenster and a.get("geprueft", false) and not a.system and a.seit >= 30 and not Programme.startet(a.name)


static func auswerten(roh: String, fenster: Array[Dictionary], ich: int, alle: bool, bekannt := {}) -> Array[Dictionary]:
	var teile := roh.split("==\n")
	if teile.size() < 4:
		return []
	var uid := teile[0].strip_edges()
	var p := {}
	for z in teile[1].split("\n", false):
		var w := z.strip_edges().split(" ", false)
		if w.size() < 7 or w[2] != uid:
			continue
		p[int(w[0])] = {"pid": int(w[0]), "ppid": int(w[1]), "seit": int(w[3]), "cpu": float(w[4]), "mb": int(w[5]) / 1024.0, "comm": w[6], "args": " ".join(w.slice(7))}
	var marke := {}
	for z in teile[2].split("\n", false):
		var w := z.split("\t", false)
		if w.size() >= 2 and p.has(int(w[0])):
			var m := {"name": "", "display": ""}
			for x in w.slice(1):
				if x.begins_with("D:"):
					m.display = x.substr(2)
				else:
					m.name = x
			marke[int(w[0])] = m
	var flat := {}
	for z in teile[3].split("\n", false):
		var w := z.replace("\t", " ").split(" ", false)
		if w.size() >= 3:
			for x in w.slice(0, 2):
				flat[int(x)] = w[2]
	# Oberster Vorfahr mit derselben Zugehörigkeit bestimmt die Gruppe
	var gruppen := {}
	for q: int in p:
		var g := _gruppe(q, p, marke, flat)
		if g.is_empty() or _verwandt(ich, q, p):
			continue
		if not alle and g.art == "sonst":
			continue
		var a: Dictionary = gruppen.get_or_add(g.key, {"name": g.name, "art": g.art, "pids": [] as Array[int], "seit": 0, "cpu": 0.0, "mb": 0.0, "display": "", "fenster": {}, "system": g.system, "flatpak": g.get("flatpak", "")})
		a.pids.append(q)
		a.seit = maxi(a.seit, p[q].seit)
		a.cpu += p[q].cpu
		a.mb += p[q].mb
		if marke.has(q) and marke[q].display and Programme._display(marke[q].display) != Programme._display(OS.get_environment("DISPLAY")):
			a.display = Programme._display(marke[q].display)
	var erg: Array[Dictionary] = []
	for a: Dictionary in gruppen.values():
		var passend: Array[Dictionary] = []
		for f in fenster:
			if f.get("menue", false):
				continue
			if f.get("xpid", 0) in a.pids or (a.display and f.display == a.display) or bekannt.get(a.name, "") == Fenster.schluessel(f):
				passend.append(f)
		a.fenster = Fenster.hauptfenster(passend)
		a["anzahl"] = passend.size()
		erg.append(a)
	erg.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var r := ["eigen", "rest", "flatpak", "sonst"]
		return r.find(x.art) < r.find(y.art) if x.art != y.art else x.mb > y.mb)
	return erg


static func _gruppe(q: int, p: Dictionary, marke: Dictionary, flat: Dictionary) -> Dictionary:
	if marke.has(q):
		return {"key": "m" + marke[q].name, "name": marke[q].name, "art": "eigen", "system": false, "flatpak": flat.get(q, "")}
	var x := q
	var tiefe := 0
	while p.has(x) and tiefe < 40:
		if flat.has(x):
			return {"key": "f" + String(flat[x]), "name": String(flat[x]).get_slice(".", String(flat[x]).get_slice_count(".") - 1), "art": "flatpak", "system": false, "flatpak": flat[x]}
		if p[x].comm == "gamescope" and ("--backend headless" in p[x].args or "--backend=headless" in p[x].args):
			return {"key": "h%d" % x, "name": _innen(p[x].args), "art": "rest", "system": false}      # übrig von früher
		x = p[x].ppid
		tiefe += 1
	var c: String = p[q].comm
	return {"key": "s" + c, "name": c, "art": "sonst", "system": c.to_lower() in SYSTEM or c.to_lower().begins_with("frame-office") or c.begins_with("kworker")}


static func _innen(args: String) -> String:
	var i := args.find(" -- ")
	var w := (args.substr(i + 4) if i >= 0 else args).replace("sh -c", "").strip_edges()
	for t in w.split(" ", false):
		if "." in t and not t.begins_with("-") and not "/" in t:
			return t.get_slice(".", t.get_slice_count(".") - 1)
	return w.left(30) if w else "Programm"


## Gehört q zu Frame Office selbst (die App, ihre Eltern, ihr Helfer)?
static func _verwandt(ich: int, q: int, p: Dictionary) -> bool:
	var x := ich
	for i in 30:
		if x == q:
			return true
		if not p.has(x):
			break
		x = p[x].ppid
	return p[q].comm == "fenster"


static func beenden(a: Dictionary) -> void:
	if a.system or a.pids.is_empty():
		return
	if a.flatpak and a.art == "flatpak":
		OS.create_process("flatpak", ["kill", a.flatpak])
	var l := " ".join((a.pids as Array).map(func(x: int) -> String: return str(x)))
	OS.create_process("sh", ["-c", "kill -TERM %s 2>/dev/null; sleep 3; kill -KILL %s 2>/dev/null; true" % [l, l]])
