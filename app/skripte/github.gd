extends Node
## Verbindung zu GitHub: Anmeldung, freigegebene Repos, Commits der Agents, Pull Requests. Autoload "Github".
## Der Token liegt nur in der geschützten Schlüsseldatei. Agents schreiben nur in Repos, die der Nutzer einzeln freigibt.

signal geaendert                       ## Anmeldung, Repos, Commits oder Pull Requests
signal geraetecode(stand: Dictionary)  ## Anmeldung mit Code: {"art": code, fertig, fehler; "code", "bis", "text"}

const TAKT := 60.0                     ## Sekunden, bis Commits neu geholt werden
const JE_ZWEIG := 30
const MAX_ZWEIGE := 8
const GEDULD := 20000

static var seite := "https://github.com"

var nutzer := {}                       ## {"login", "name"}
var repos: Array[Dictionary] = []      ## {"name", "privat", "darf", "haupt", "zeit"}
var commits: Array[Dictionary] = []    ## neueste zuerst: {"sha", "repo", "zweig", "titel", "text", "agent", "rolle", "wer", "zeit"}
var prs: Array[Dictionary] = []        ## {"repo", "nr", "titel", "von", "nach", "zeit", "wer"}
var schutz := {}                       ## repo -> Hauptzweig auf GitHub geschützt?
var fehler := ""
var laedt := false
var geholt := 0.0
var _merk := {}                        ## Pfad -> [ETag, Daten]: unveränderte Antworten kosten kein Kontingent
var _versuch := 0
var _erneuert := false


func _ready() -> void:
	Ki.schluessel_geaendert.connect(func(a: String) -> void:
		if a == "github" and not _erneuert:
			_merk.clear()
			nutzer = {}
			repos.clear()
			commits.clear()
			prs.clear()
			geholt = 0.0
			geaendert.emit())
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "github_repos":
			geaendert.emit())


func verbunden() -> bool:
	return Ki.github_token() != ""


# ------------------------------------------------------------------ Freigaben
## Freigaben liegen im Einst-Schlüssel "github_repos": repo -> {"schreiben", "haupt", "zweig"}. Voreinstellung: nichts erlaubt.
static func _regel(repo: String) -> Dictionary:
	var d: Dictionary = Einst.hole("github_repos")
	for r: String in d:
		if r.to_lower() == repo.to_lower() and d[r] is Dictionary:
			return d[r]
	return {}


## Dürfen Agents in dieses Repo schreiben?
static func erlaubt(repo: String) -> bool:
	return repo != "" and _regel(repo).get("schreiben") == true


## Dürfen sie das auch direkt im Hauptzweig?
static func haupt_erlaubt(repo: String) -> bool:
	return erlaubt(repo) and _regel(repo).get("haupt") == true and hauptzweig(repo) != ""


static func hauptzweig(repo: String) -> String:
	return str(_regel(repo).get("zweig", ""))


static func freigegebene() -> Array:
	return (Einst.hole("github_repos") as Dictionary).keys().filter(func(r: String) -> bool: return erlaubt(r))


func freigeben(repo: String, was: String, an: bool) -> void:
	if Projekt.repo_name(repo).is_empty() or was not in ["schreiben", "haupt"]:
		return
	var d: Dictionary = (Einst.hole("github_repos") as Dictionary).duplicate(true)
	for r: String in d.keys():
		if r != repo and r.to_lower() == repo.to_lower():
			d[repo] = d[r]
			d.erase(r)
	var e: Dictionary = d.get_or_add(repo, {"schreiben": false, "haupt": false, "zweig": ""})
	e[was] = an
	if was == "schreiben" and not an:
		e["haupt"] = false
	for r in repos:
		if r.name == repo:
			e["zweig"] = r.haupt
	Einst.setze("github_repos", d)
	geholt = 0.0


# ------------------------------------------------------------------ Anmelden
func client_id() -> String:
	return Ki.geheimnis("github", "client_id")


## Client-IDs: OAuth-Apps (20 Zeichen, heute oft "Ov23…"), GitHub-Apps ("Iv1." oder "Iv23…")
static func id_gueltig(t: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9.]{16,40}$").search(t.strip_edges()) != null


static func token_gueltig(t: String) -> bool:
	return RegEx.create_from_string("^(github_pat_|ghp_|gho_|ghu_)[A-Za-z0-9_]{16,250}$").search(t.strip_edges()) != null


## Vorbereitete Seite für einen fein begrenzten Token: Inhalte und Pull Requests schreiben
static func tokenseite() -> String:
	return "https://github.com/settings/personal-access-tokens/new?name=Frame+Office&description=Agents+im+Frame+Office&contents=write&pull_requests=write"


func mit_token(t: String) -> String:
	if not token_gueltig(t):
		return "Das sieht nicht nach einem GitHub-Token aus. Er beginnt mit github_pat_."
	Ki.setze_github_token(t)
	return await pruefen()


## Wem gehört der Token? Rückgabe: Fehlertext oder "".
func pruefen() -> String:
	var a := await rufen(HTTPClient.METHOD_GET, "/user")
	if a.code != 200 or not a.d is Dictionary:
		return fehler
	nutzer = {"login": str(a.d.get("login", "")), "name": str(a.d.name) if a.d.get("name") != null else ""}
	geaendert.emit()
	return ""


func abmelden() -> void:
	_versuch += 1
	Ki.setze_github_token("")


func anmeldung_abbrechen() -> void:
	_versuch += 1


## Anmeldung mit Code (Device Flow): Der Nutzer tippt den Code auf github.com/login/device ein, die App wartet auf die Bestätigung.
func anmelden() -> void:
	_versuch += 1
	var nr := _versuch
	var a := await _anmeldeseite("/login/device/code", {"client_id": client_id(), "scope": "repo"})
	if nr != _versuch:
		return
	if not a.has("device_code") or not a.has("user_code"):
		geraetecode.emit({"art": "fehler", "text": _anmeldefehler(a)})
		return
	var bis := Time.get_unix_time_from_system() + float(a.get("expires_in", 900))
	var pause := maxf(float(a.get("interval", 5)), 1.0)
	geraetecode.emit({"art": "code", "code": str(a.user_code).left(20), "bis": bis})
	while nr == _versuch and Time.get_unix_time_from_system() < bis:
		await get_tree().create_timer(pause).timeout
		if nr != _versuch:
			return
		var t := await _anmeldeseite("/login/oauth/access_token", {"client_id": client_id(), "device_code": a.device_code, "grant_type": "urn:ietf:params:oauth:grant-type:device_code"})
		if nr != _versuch:
			return
		if t.has("access_token"):
			_token_nehmen(t)
			var f := await pruefen()
			geraetecode.emit({"art": "fehler" if f else "fertig", "text": f})
			return
		match str(t.get("error", "")):
			"authorization_pending", "":            # leer: kurz kein Netz
				pass
			"slow_down":
				pause = maxf(pause + 5.0, float(t.get("interval", 0)))
			_:
				geraetecode.emit({"art": "fehler", "text": _anmeldefehler(t)})
				return
	if nr == _versuch:
		geraetecode.emit({"art": "fehler", "text": "Der Code ist abgelaufen. Hol dir einen neuen."})


func _anmeldeseite(pfad: String, werte: Dictionary) -> Dictionary:
	var k := "&".join(werte.keys().map(func(n: String) -> String: return n + "=" + String(werte[n]).uri_encode()))
	var a := await Netz.rufen(seite + pfad, ["Accept: application/json", "Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, k)
	var d: Variant = Netz.lesen(a.text)
	return d if d is Dictionary else {}


static func _anmeldefehler(d: Dictionary) -> String:
	return {"device_flow_disabled": "In deiner App auf GitHub ist „Enable Device Flow“ noch aus. Schalte es dort ein.", "access_denied": "Du hast die Anmeldung auf GitHub abgelehnt.", "expired_token": "Der Code ist abgelaufen. Hol dir einen neuen.",
		"incorrect_client_credentials": "GitHub kennt diese Client-ID nicht.", "Not Found": "GitHub kennt diese Client-ID nicht."}.get(str(d.get("error", "")), "GitHub ist gerade nicht erreichbar oder kennt die Client-ID nicht.")


## Tokens von GitHub-Apps gelten acht Stunden und lassen sich mit dem zweiten Token erneuern
func _token_nehmen(t: Dictionary) -> void:
	Ki.setze_github_token(str(t.access_token))
	Ki.setze_geheimnisse("github", {"refresh": str(t.get("refresh_token", "")), "ablauf": str(int(Time.get_unix_time_from_system() + float(t.expires_in) - 300)) if t.has("expires_in") else ""})


## Vor jeder Anfrage: abgelaufenen Token erneuern
func frisch() -> void:
	var ab := int(Ki.geheimnis("github", "ablauf"))
	if ab == 0 or Time.get_unix_time_from_system() < ab or _erneuert or Ki.geheimnis("github", "refresh").is_empty():
		return
	_erneuert = true
	var t := await _anmeldeseite("/login/oauth/access_token", {"client_id": client_id(), "grant_type": "refresh_token", "refresh_token": Ki.geheimnis("github", "refresh")})
	if t.has("access_token"):
		_token_nehmen(t)
	_erneuert = false


# ------------------------------------------------------------------ Anfragen
## {"code", "d"}; der Grund eines Fehlers steht danach in "fehler"
func rufen(art: int, pfad: String, inhalt: Variant = null) -> Dictionary:
	if not verbunden():
		fehler = "Du bist nicht bei GitHub angemeldet."
		return {"code": 0, "d": null}
	await frisch()
	var k := PackedStringArray(["Authorization: Bearer " + Ki.github_token(), "Accept: application/vnd.github+json", "X-GitHub-Api-Version: 2022-11-28", "User-Agent: frame-office", "Content-Type: application/json"])
	var alt: Array = _merk.get(pfad, []) if art == HTTPClient.METHOD_GET else []
	if alt:
		k.append("If-None-Match: " + String(alt[0]))
	var e: Dictionary = await KiAnfrage.new().anfragen(art, Projekt.github + pfad, k, JSON.stringify(inhalt) if inhalt != null else "")
	fehler = ""
	if e.code == 304 and alt:
		return {"code": 200, "d": alt[1]}
	var d: Variant = Netz.lesen(e.text)
	if e.code >= 200 and e.code < 300:
		if art == HTTPClient.METHOD_GET and e.kopf.has("etag") and RegEx.create_from_string("^(W/)?\"[A-Za-z0-9]+\"$").search(str(e.kopf.etag)):
			if _merk.size() > 200:
				_merk.clear()
			_merk[pfad] = [str(e.kopf.etag), d]
		return {"code": e.code, "d": d}
	fehler = Projekt.gh_fehler(e).trim_prefix("Fehler: ")
	if e.code == 401:
		fehler = "GitHub nimmt die Anmeldung nicht mehr an. Melde dich neu an."
	elif e.code == 422 and d is Dictionary and d.get("errors") is Array and d.errors and d.errors[0] is Dictionary and d.errors[0].get("message"):
		fehler = "GitHub sagt: " + str(d.errors[0].message).left(200)
	return {"code": e.code, "d": d}


func repos_laden() -> void:
	if not verbunden():
		return
	if nutzer.is_empty() and await pruefen():
		geaendert.emit()
		return
	var l: Array[Dictionary] = []
	for s in range(1, 6):
		var a := await rufen(HTTPClient.METHOD_GET, "/user/repos?per_page=100&sort=pushed&page=%d" % s)
		if a.code != 200 or not a.d is Array:
			break
		for r: Variant in a.d:
			if r is Dictionary and Projekt.repo_name(str(r.get("full_name", ""))) and r.get("archived") != true:
				l.append({"name": str(r.full_name), "privat": r.get("private") == true, "haupt": str(r.get("default_branch", "main")), "zeit": zeit(str(r.get("pushed_at", ""))),
					"darf": r.permissions.get("push") == true if r.get("permissions") is Dictionary else true})
		if a.d.size() < 100:
			break
	if l:
		repos = l
	geaendert.emit()


static func zeit(t: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(t.trim_suffix("Z").left(19))) if t.length() >= 19 else 0


## Holt Commits und Pull Requests aller freigegebenen Repos, höchstens einmal je Minute
func laden(zwang := false) -> void:
	var jetzt := Time.get_unix_time_from_system()
	if laedt or not verbunden() or (not zwang and jetzt - geholt < TAKT):
		return
	laedt = true
	geholt = jetzt
	geaendert.emit()
	var da := {}
	var pl: Array[Dictionary] = []
	var problem := ""
	for repo: String in freigegebene():
		var z := await _zweige(repo)
		if z.is_empty():
			problem = "%s: %s" % [repo, fehler]
			continue
		for zweig: String in z:
			var a := await rufen(HTTPClient.METHOD_GET, "/repos/%s/commits?per_page=%d&sha=%s" % [repo, JE_ZWEIG, zweig.uri_encode()])
			if a.code == 200 and a.d is Array:
				for c: Variant in a.d:
					var e := commit(c, repo, zweig)
					if e and not da.has(e.sha):          # der Hauptzweig kommt zuerst und behält seine Commits
						da[e.sha] = e
		var p := await rufen(HTTPClient.METHOD_GET, "/repos/%s/pulls?state=open&per_page=30" % repo)
		if p.code == 200 and p.d is Array:
			for x: Variant in p.d:
				if x is Dictionary:
					pl.append({"repo": repo, "nr": int(x.get("number", 0)), "titel": str(x.get("title", "")).left(200), "von": str(x.get("head", {}).get("ref", "")), "nach": str(x.get("base", {}).get("ref", "")), "zeit": zeit(str(x.get("created_at", ""))), "wer": str(x.get("user", {}).get("login", "")) if x.get("user") is Dictionary else ""})
	var l: Array[Dictionary] = []
	l.assign(da.values())
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.zeit > b.zeit)
	if l or problem.is_empty():
		commits = l
		prs = pl
	fehler = problem
	laedt = false
	Chronik.commits(commits)
	geaendert.emit()


## Hauptzweig zuerst, dann die Arbeitszweige der Agents
func _zweige(repo: String) -> Array:
	var a := await rufen(HTTPClient.METHOD_GET, "/repos/%s/branches?per_page=100" % repo)
	if a.code != 200 or not a.d is Array:
		return []
	var haupt := hauptzweig(repo)
	var l := []
	for z: Variant in a.d:
		if not z is Dictionary or not zweig_ok(str(z.get("name", ""))):
			continue
		if z.name == haupt:
			schutz[repo] = z.get("protected") == true
			l.push_front(z.name)
		elif String(z.name).begins_with("frame-office/") and l.size() < MAX_ZWEIGE:
			l.append(z.name)
	return l


static func zweig_ok(z: String) -> bool:
	return z.length() < 200 and not ".." in z and RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9._/-]*$").search(z) != null


## Eine Antwort von GitHub in unsere Form. Wer es war, steht in den Zeilen "Agent:" und "Agent-Rolle:" am Ende der Nachricht.
static func commit(c: Variant, repo: String, zweig: String) -> Dictionary:
	if not c is Dictionary or not c.get("commit") is Dictionary or RegEx.create_from_string("^[0-9a-f]{7,64}$").search(str(c.get("sha", ""))) == null:
		return {}
	var text := str(c.commit.get("message", "")).left(4000)
	var wer: Dictionary = c.commit.author if c.commit.get("author") is Dictionary else {}
	var name_ := str(wer.get("name", "")).left(80)
	var agent := ""
	var rolle := ""
	var m := RegEx.create_from_string("(?m)^Agent: *(.{1,40})$").search(text)
	if m:
		agent = m.get_string(1).strip_edges()
	elif name_.ends_with(" (Frame Office)"):
		agent = name_.trim_suffix(" (Frame Office)")
	m = RegEx.create_from_string("(?m)^Agent-Rolle: *(.{1,60})$").search(text)
	if m:
		rolle = m.get_string(1).strip_edges()
	return {"sha": str(c.sha), "repo": repo, "zweig": zweig, "titel": text.get_slice("\n", 0).strip_edges(), "text": RegEx.create_from_string("(?m)^Agent(-Rolle)?: .*$").sub(text.substr(text.find("\n") + 1) if "\n" in text else "", "", true).strip_edges(), "agent": agent, "rolle": rolle,
		"wer": agent if agent else name_, "zeit": zeit(str(wer.get("date", "")))}


## Geänderte Dateien eines Commits: [{"name", "stand", "plus", "minus", "diff"}]; leer bei Fehler
func dateien(c: Dictionary) -> Array[Dictionary]:
	var a := await rufen(HTTPClient.METHOD_GET, "/repos/%s/commits/%s" % [c.repo, c.sha])
	var l: Array[Dictionary] = []
	if a.d is Dictionary and a.d.get("files") is Array:
		for f: Variant in a.d.files:
			if f is Dictionary:
				l.append({"name": str(f.get("filename", "")), "stand": str(f.get("status", "")), "plus": int(f.get("additions", 0)), "minus": int(f.get("deletions", 0)), "diff": str(f.get("patch", "")).left(40000) if f.get("patch") != null else ""})
	return l


## Wie weit ist ein Zweig dem Hauptzweig voraus? -1, wenn es ihn nicht gibt.
func voraus(repo: String, zweig: String) -> int:
	var a := await rufen(HTTPClient.METHOD_GET, "/repos/%s/compare/%s...%s" % [repo, hauptzweig(repo).uri_encode(), zweig.uri_encode()])
	return int(a.d.get("ahead_by", 0)) if a.code == 200 and a.d is Dictionary else -1


## Nur auf Tippen des Nutzers. Rückgabe: Fehlertext oder "".
func pull_request(repo: String, zweig: String, titel: String, text: String) -> String:
	if not erlaubt(repo) or not zweig_ok(zweig) or zweig == hauptzweig(repo):
		return "Für dieses Repo ist kein Pull Request möglich."
	var a := await rufen(HTTPClient.METHOD_POST, "/repos/%s/pulls" % repo, {"title": titel.strip_edges().left(200), "head": zweig, "base": hauptzweig(repo), "body": text})
	if a.code == 201:
		geholt = 0.0
		laden(true)
		return ""
	return fehler if fehler else "Der Pull Request ließ sich nicht anlegen."


## Wie Agents in Commits heißen
static func autor(name_: String) -> Dictionary:
	return {"name": sauber(name_) + " (Frame Office)", "email": "%s@agents.frame-office.invalid" % Projekt._kennung(name_)}


static func anhang(name_: String, rolle: String) -> String:
	return "\n\nAgent: %s%s" % [sauber(name_), "\nAgent-Rolle: " + sauber(rolle) if rolle.strip_edges() else ""]


## Namen und Rollen landen in Git-Befehlen und Nachrichten: nur Buchstaben, Ziffern und harmlose Zeichen
static func sauber(t: String) -> String:
	return RegEx.create_from_string("[^\\p{L}\\p{N} ._+-]").sub(t.replace("\n", " "), "", true).strip_edges().left(60)
