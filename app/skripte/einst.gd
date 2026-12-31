extends Node
## Einstellungen, dauerhaft gespeichert. Autoload "Einst".

signal geaendert(name_: String)

const DATEI := "user://einstellungen.cfg"
const STANDARD := {
	"akzent": Color(1.0, 0.33, 0.07), "akzent_kraft": 1.0, "warm_kraft": 1.0, "farbwechsel": false,
	"monitor_groesse": 1.0, "monitor_abstand": 0.0, "wand_an": true, "boden_spiegel": false, "kopfhoehe": 0.0, "moonlight_pc": "", "moonlight_start": false, "helligkeit": 1.0,
	"drehschritt": 30.0, "tempo": 2.0, "lautstaerke": 0.8, "hintergrund": 0, "wetter_ort": {}, "auto_update": true,
	"eingaben": true, "bildrate": 60, "programm_hoehe": 1080, "video_hoehe": 720, "youtube_hoehe": 720, "steuerung_neu": false, "steuerung_medien": false, "video_anhalten": true, "ablage_teilen": true, "strom_sparen": "auto", "strom_ab": 20, "test_spiel": "", "kino_ton": 0.8, "kino_licht": true, "kino_letzter": "", "modell_art": "echt", "zeichnung": 0, "rekord_schlange": 0,
	"studio_anzahl": 3, "studio_zoll": 34.0, "studio_apps": ["", "", "", "", "", ""],
	"programme": [], "programme_eigen": true, "stick_links": "laufen", "stick_rechts": "teleport", "sitzpunkte": true, "blende": true, "stehhoehe": true,
	"claude_modell": "", "claude_zugriff": true, "claude_alles_erlauben": false,
	"tastatur_layout": "de", "tastatur_licht": true, "maus_tempo": 1.0, "hand_haut": "hell", "hand_neigung": 12, "tastatur_art": "schwebend", "eigene_orte": [], "startpunkt": "chef", "letzter_ort": {}, "steuerung_je_programm": {}, "bilder": [],
	"effekte": 0.8, "umgebung": 0.5, "schritte": true, "flipper_ton": 0.9, "flipper_liste": [], "rekord_boxsack": 0, "rekord_papier": 0.0,
	"licht_raeume": {}, "wand_inhalt": "dashboard",
	"schirm_schaerfe": 1.3333, "schirm_ebenen": false, "ebenen_erprobt": false,
	"leistung": 0, "stufe": 2, "randschaerfe": false,
	"frage_geduld": 180.0, "leiter_ohne_frage": 3, "leiter_takt": 15.0, "leiter_anbieter": "", "leiter_modell": "", "agent_anbieter": "", "agent_modell": "", "budget_auftrag": 3.0, "budget_ziel": 15.0, "tokens_auftrag": 600000,
	"claude_weg": "auto", "claude_abo_modell": "", "stimme_agents": true, "sprechen_sofort": true, "mikrofon": "", "sprache_mit": "auto", "sprache_sprachen": "de,en", "sprechpause": 1.6, "tafeln": {},
	"widgets_hoch": [["system", "mittel"], ["uhr", "mittel"], ["musik", "mittel"], ["wetter", "mittel"], ["schnell", "mittel"]],
	"widgets": [["uhr", "mittel"], ["wetter", "mittel"], ["musik", "mittel"], ["finanzen", "klein"], ["system", "klein"], ["agents", "mittel"], ["schnell", "mittel"]],
	"finanzen": [{"art": "etf", "id": "EUNL.DE", "name": "iShares Core MSCI World"}, {"art": "krypto", "id": "bitcoin", "kurz": "BTC", "name": "Bitcoin"}, {"art": "krypto", "id": "ethereum", "kurz": "ETH", "name": "Ethereum"}, {"art": "aktie", "id": "AAPL", "name": "Apple"}, {"art": "aktie", "id": "SAP.DE", "name": "SAP"}],
	"fenster_neu": [1.4, 0.0, 1.5], "poster": [],
	"menue": {}, "menue_eigen": {}, "os_farbe": "ff8533", "handmenue_aus": ["app:claude", "app:chatgpt", "app:spotify", "app:ueberwachung", "app:insight", "app:fenster", "app:einstellungen", "ort:statistik", "ort:medi", "ort:kammer", "ort:test", "app:testraum", "ort:atelier", "ort:kino", "app:kino", "ort:galerie", "app:modelle", "ort:garage"], "handmenue_reihe": [],
	"figur_team": "robo", "figur_helfer": "funke", "helfer_platz": Vector3(0.55, -0.10, -0.95), "helfer_fenster": 1.0,
	"durchsicht_bild": "system", "durchsicht_haende": false, "klar_schaerfe": 1.0, "klar_kontrast": 1.25, "klar_helligkeit": 1.0, "klar_ruhe": 16.0, "klar_fein": 1.5, "klar_versatz": 0.0, "klar_tiefe": true, "klar_ton": "neutral",
	"helfer": "tisch", "helfer_ohne_nachfrage": false, "helfer_anbieter": "", "helfer_modell": "", "helfer_stimme": false, "wald_gefunden": false, "heim_gefunden": false,
	"helfer_direkt": false, "direkt_modell": "gpt-realtime-2.1-mini", "direkt_stimme": "marin", "direkt_ton": true, "direkt_weiter": false,
	"app_preise": {}, "app_zeiten": true,
	"start_apps": {}, "insight": {}, "github_repos": {},
	"weltuhr": ["America/New_York", "Asia/Tokyo", "Europe/London", "America/Los_Angeles", "Asia/Dubai", "Australia/Sydney"],
}

var _cfg := ConfigFile.new()
var _schmutzig := false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ordner())
	_cfg.load(DATEI)
	if not hole("ebenen_erprobt"):              # auf der Steam Frame zittern die Ebenen: einmal ausschalten, wer mag, schaltet sie wieder ein
		_cfg.set_value("allgemein", "schirm_ebenen", false)
		_cfg.set_value("allgemein", "ebenen_erprobt", true)
	if not hole("steuerung_neu"):               # Wer beim Umschalten hängen blieb, hat „Eingaben: aus“ oder ein Gamepad gemerkt: einmal zurücksetzen
		_cfg.set_value("allgemein", "eingaben", true)
		_cfg.set_value("allgemein", "steuerung_je_programm", {})
		_cfg.set_value("allgemein", "steuerung_neu", true)
	if not hole("steuerung_medien"):            # Für Videoseiten gibt es jetzt eine eigene Steuerung: alte Notlösungen dort vergessen
		var d: Dictionary = (hole("steuerung_je_programm") as Dictionary).duplicate()
		for n: String in ["Twitch", "ZDF Mediathek", "ARD Mediathek", "YouTube", "YouTube Music", "Netflix", "Spotify Web", "VLC", "FreeTube", "Jellyfin"]:
			d.erase(n)
		_cfg.set_value("allgemein", "steuerung_je_programm", d)
		_cfg.set_value("allgemein", "steuerung_medien", true)
	anwenden_ton()


func hole(name_: String) -> Variant:
	return _cfg.get_value("allgemein", name_, STANDARD.get(name_))


func setze(name_: String, wert: Variant) -> void:
	_cfg.set_value("allgemein", name_, wert)
	geaendert.emit(name_)
	if name_ == "lautstaerke":
		anwenden_ton()
	if not _schmutzig:
		_schmutzig = true
		get_tree().create_timer(0.8).timeout.connect(sichern)


func sichern() -> void:
	if _schmutzig:
		_schmutzig = false
		_cfg.save(DATEI)


func anwenden_ton() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(hole("lautstaerke"), 0.0001)))


func _exit_tree() -> void:
	sichern()


## Ordner für Notizen, Zeichnungen und später Projekte
func ordner(unter := "") -> String:
	var p := OS.get_environment("HOME").path_join("FrameOffice").path_join(unter)
	if unter:
		DirAccess.make_dir_recursive_absolute(p)
	return p


func version() -> String:
	var p := OS.get_executable_path().get_base_dir().path_join("version.txt")
	return FileAccess.get_file_as_string(p).strip_edges() if FileAccess.file_exists(p) else "Entwicklung"
