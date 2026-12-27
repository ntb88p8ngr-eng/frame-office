"""Nachgebaute Managed Agents, Files und GitHub-Inhalte für den Selbsttest. Wird von ki_attrappe.py benutzt.

Was ein Agent tut, steckt in Stichworten im Auftrag:
  FRAGE     stellt dem Chef eine Frage und macht nach der Antwort weiter
  LANGSAM   arbeitet ein paar Sekunden mit Zwischenschritten
  BUDGET    stößt an die Kostengrenze der Sitzung
  FEHLER    die Sitzung meldet einen Fehler
Ohne Stichwort: ein Werkzeugaufruf mit Bild, eine Datei in outputs, fertig.
"""
import base64
import re
import struct
import threading
import time
import zlib
from datetime import datetime, timezone
from urllib.parse import parse_qs, unquote, urlparse

BETA = "managed-agents-2026-04-01"
umgebungen, agents, sitzungen, dateien, repo = {}, {}, {}, {}, {}
schloss = threading.RLock()
zaehler = [0]


def nr(vorsatz):
    with schloss:
        zaehler[0] += 1
        return f"{vorsatz}_{zaehler[0]:04d}"


def jetzt():
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def png(n, b=480, h=270):
    """Kleines Spielbild: Himmel, Boden, ein paar Klötze"""
    f = [((60 + n * 53) % 200, 110, 200), ((230 + n * 31) % 255, 160, 70), (70, 170, 95 + n * 17 % 100)]
    z = bytearray()
    for y in range(h):
        z.append(0)
        for x in range(b):
            c = f[2] if y > h * 0.78 else f[1] if (x // 60 + n) % 3 == 0 and y > h * (0.45 + (x // 60 % 3) * 0.1) else tuple(min(255, k + y // 3) for k in f[0])
            z += bytes(c)

    def stueck(art, d):
        return struct.pack(">I", len(d)) + art + d + struct.pack(">I", zlib.crc32(art + d))
    return b"\x89PNG\r\n\x1a\n" + stueck(b"IHDR", struct.pack(">IIBBBBB", b, h, 8, 2, 0, 0, 0)) + stueck(b"IDAT", zlib.compress(bytes(z), 6)) + stueck(b"IEND", b"")


class Sitzung:
    def __init__(self, d):
        self.id = nr("sesn")
        self.d = d
        self.status = "idle"
        self.ereignisse = []
        self.hoerer = []
        self.cent = 0
        self.ein = self.aus = 0
        self.grenze = int(d["budget"]["max_list_cost"]["amount"]) if d.get("budget") else None
        self.antworten = {}
        self.halt = threading.Event()
        self.mehr = threading.Event()
        self.post = []
        self.laeuft = False
        self.archiviert = False

    def json(self):
        return {"id": self.id, "type": "session", "status": self.status, "budget": self.d.get("budget"), "usage": self.verbrauch(), "agent": {"id": self.d["agent"]}, "metadata": {}, "resources": []}

    def verbrauch(self):
        return {"input_tokens": self.ein, "output_tokens": self.aus, "cache_read_input_tokens": 0, "cache_creation": {"ephemeral_5m_input_tokens": 0, "ephemeral_1h_input_tokens": 0},
                "list_cost": {"amount": str(self.cent), "currency": "USD"}, "active_seconds": 3.5}

    def sag(self, art, **mehr):
        e = {"id": nr("sevt"), "type": art, "processed_at": jetzt(), **mehr}
        with schloss:
            self.ereignisse.append(e)
            for q in self.hoerer:
                q.append(e)
        return e

    def fluechtig(self, e):
        with schloss:
            for q in self.hoerer:
                q.append(e)

    def text(self, t):
        i = nr("sevt")
        self.fluechtig({"type": "event_start", "event": {"type": "agent.message", "id": i}})
        for k in range(0, len(t), 12):
            self.fluechtig({"type": "event_delta", "event_id": i, "delta": {"type": "content_delta", "index": 0, "content": {"type": "text", "text": t[k:k + 12]}}})
            time.sleep(0.01)
        e = {"id": i, "type": "agent.message", "processed_at": jetzt(), "content": [{"type": "text", "text": t}]}
        with schloss:
            self.ereignisse.append(e)
            for q in self.hoerer:
                q.append(e)

    def kosten(self, cent, ein=2000, aus=300):
        self.cent += cent
        self.ein += ein
        self.aus += aus
        self.sag("span.model_request_end", model_request_start_id="x", is_error=False, model_usage={"input_tokens": ein, "output_tokens": aus, "cache_read_input_tokens": 0, "cache_creation_input_tokens": 0})

    def ruhe(self, grund, **mehr):
        self.sag("session.usage", usage=self.verbrauch(), budget=self.d.get("budget"))
        self.status = "idle"
        self.sag("session.status_idle", stop_reason={"type": grund, **mehr})

    def werkzeug(self, name, angaben, inhalt):
        e = self.sag("agent.tool_use", name=name, input=angaben, evaluated_permission="allow")
        time.sleep(0.05)
        self.sag("agent.tool_result", tool_use_id=e["id"], content=inhalt, is_error=False)

    def eigenes(self, name, angaben):
        """Eigenes Werkzeug: wartet auf die Antwort der App"""
        e = self.sag("agent.custom_tool_use", name=name, input=angaben, evaluated_permission="allow")
        self.ruhe("requires_action", event_ids=[e["id"]])
        while e["id"] not in self.antworten:
            if self.halt.is_set():
                return None
            time.sleep(0.02)
        self.status = "running"
        self.sag("session.status_running")
        return self.antworten[e["id"]]

    def ablegen(self, name, inhalt, art="image/png"):
        i = nr("file")
        dateien[i] = {"id": i, "type": "file", "filename": name, "mime_type": art, "size_bytes": len(inhalt), "created_at": jetzt(), "downloadable": True, "scope": {"type": "session", "id": self.id}, "_": inhalt}

    def anstossen(self):
        with schloss:
            if self.laeuft or not self.post:
                return
            self.laeuft = True
        threading.Thread(target=self.lauf, daemon=True).start()

    def lauf(self):
        while self.post:
            e = self.post.pop(0)
            self.halt.clear()
            self.status = "running"
            self.sag("user.message", content=e["content"])
            self.sag("session.status_running")
            self.arbeiten(e["content"][0]["text"])
        self.laeuft = False

    def arbeiten(self, t):
        self.sag("agent.thinking")
        self.kosten(4)
        kurz = t.split("Deine Aufgabe:\n")[-1][:60]
        if "FEHLER" in kurz:
            self.sag("session.error", error={"type": "billing_error", "message": "Your credit balance is too low", "retry_status": {"type": "terminal"}})
            return self.ruhe("retries_exhausted")
        if "FRAGE" in kurz:
            a = self.eigenes("chef_fragen", {"frage": "Soll der Himmel blau oder rot sein?", "optionen": ["Blau", "Rot"]})
            if a is None:
                return self.ruhe("end_turn")
            self.text(f"Gut, ich nehme: {a}")
        if "LANGSAM" in kurz:
            for i in range(6):
                self.werkzeug("bash", {"command": f"python3 bauen.py schritt{i}"}, [{"type": "text", "text": f"Schritt {i + 1} von 6 ist gebaut"}])
                for _ in range(10):
                    time.sleep(0.03)
                    if self.halt.is_set():
                        return self.ruhe("end_turn")
        if "BUDGET" in kurz:
            self.cent = self.grenze or 300
            self.mehr.clear()
            self.ruhe("budget_reached")
            while not self.mehr.is_set():
                if self.halt.is_set():
                    return
                time.sleep(0.02)
            self.status = "running"
            self.sag("session.status_running")
        self.eigenes("stand_melden", {"taetigkeit": "Baut das erste Level", "fortschritt": 0.4})
        n = zaehler[0]
        self.werkzeug("write", {"file_path": "/mnt/session/outputs/level.png", "content": "…"}, [{"type": "text", "text": "ok"}])
        self.werkzeug("read", {"file_path": "/workspace/projekt/skizze.png"}, [{"type": "image", "source": {"type": "base64", "media_type": "image/png", "data": base64.b64encode(png(n)).decode()}}])
        self.ablegen(f"level{n}.png", png(n + 1))
        self.ablegen("spieler.gd", b"extends CharacterBody2D\n# springt\n", "text/plain")
        self.kosten(8)
        self.text(f"Fertig: {kurz}. Das Level liegt bei den Ergebnissen, getestet ist es auch.")
        self.ruhe("end_turn")


def fehler(h, code, text, art="invalid_request_error"):
    h.antwort(code, {"type": "error", "error": {"type": art, "message": text}})


def zustaendig(pfad):
    return pfad.startswith(("/v1/agents", "/v1/environments", "/v1/sessions", "/v1/files", "/repos/"))


def bearbeiten(h, methode, roh):
    """Beantwortet eine Anfrage. h ist der Handler mit antwort() und den Kopfzeilen."""
    u = urlparse(h.path)
    q = parse_qs(u.query)
    p = unquote(u.path).strip("/").split("/")
    if p[0] == "repos":
        return github(h, methode, p, q, roh)
    if "ohne-zugang" in h.headers.get("x-api-key", "") and p[1] != "files":
        return fehler(h, 403, "Your organization does not have access to this beta feature.", "permission_error")
    if BETA not in h.headers.get("anthropic-beta", ""):
        return fehler(h, 400, "This endpoint requires the anthropic-beta header")
    d = h.json_inhalt(roh)
    if p[1] == "environments":
        i = nr("env")
        umgebungen[i] = d
        return h.antwort(200, {"id": i, "type": "environment", **d})
    if p[1] == "agents":
        i = nr("agent")
        agents[i] = d
        return h.antwort(200, {"id": i, "type": "agent", "version": 1, **d})
    if p[1] == "files":
        return files(h, methode, p, q, roh)
    if len(p) == 2:
        if d.get("agent") not in agents or d.get("environment_id") not in umgebungen:
            return fehler(h, 404, "agent or environment not found", "not_found_error")
        s = Sitzung(d)
        sitzungen[s.id] = s
        return h.antwort(200, s.json())
    s = sitzungen.get(p[2])
    if s is None:
        return fehler(h, 404, "session not found", "not_found_error")
    if len(p) == 3:
        if methode == "POST" and d.get("budget"):
            neu = int(d["budget"]["max_list_cost"]["amount"])
            if neu <= s.cent:
                return fehler(h, 400, "budget.max_list_cost must be greater than the session's consumed list cost")
            s.grenze = neu
            s.d["budget"] = d["budget"]
            s.mehr.set()
        return h.antwort(200, s.json())
    if p[3] == "archive":
        s.archiviert = True
        return h.antwort(200, s.json())
    if p[3] == "resources":
        s.d.setdefault("resources", []).append(d)
        return h.antwort(200, d)
    if p[-1] == "stream":
        return strom(h, s)
    if methode == "POST":
        for e in d["events"]:
            if e["type"] == "user.message":
                s.post.append(e)
                s.anstossen()
            elif e["type"] == "user.interrupt":
                s.halt.set()
                s.sag("user.interrupt")
            elif e["type"] == "user.custom_tool_result":
                s.sag(**{"art": e["type"], "custom_tool_use_id": e["custom_tool_use_id"], "content": e["content"]})
                s.antworten[e["custom_tool_use_id"]] = e["content"][0]["text"]
        return h.antwort(200, {"data": d["events"]})
    l = list(s.ereignisse)
    ab = q.get("created_at[gte]", [""])[0]
    l = [e for e in l if e["processed_at"] >= ab and (not q.get("types[]") or e["type"] in q["types[]"])]
    if q.get("order") == ["desc"]:
        l.reverse()
    von, n = int(q.get("page", ["0"])[0]), int(q.get("limit", ["100"])[0])
    return h.antwort(200, {"data": l[von:von + n], "next_page": str(von + n) if von + n < len(l) else None})


def strom(h, s):
    import json
    q = []
    with schloss:
        s.hoerer.append(q)
    h.send_response(200)
    h.send_header("Content-Type", "text/event-stream")
    h.send_header("Connection", "close")
    h.end_headers()
    ende = time.time() + 60
    try:
        while time.time() < ende:
            while q:
                e = q.pop(0)
                h.wfile.write(f"event: {e['type']}\ndata: {json.dumps(e)}\n\n".encode())
                h.wfile.flush()
            time.sleep(0.02)
            if int(time.time() * 50) % 100 == 0:
                h.wfile.write(b"event: ping\ndata: {\"type\": \"ping\"}\n\n")
                h.wfile.flush()
    except OSError:
        pass
    with schloss:
        s.hoerer.remove(q)
    h.close_connection = True


def files(h, methode, p, q, roh):
    ohne = lambda f: {k: v for k, v in f.items() if k != "_"}
    if methode == "POST":
        i = nr("file")
        name = re.search(rb'filename="([^"]+)"', roh)
        teil = roh.split(b"\r\n\r\n", 1)[1].rsplit(b"\r\n--", 1)[0]
        dateien[i] = {"id": i, "type": "file", "filename": name.group(1).decode() if name else "unnamed", "size_bytes": len(teil), "mime_type": "application/octet-stream", "downloadable": False, "_": teil}
        return h.antwort(200, ohne(dateien[i]))
    if len(p) == 2:
        s = q.get("scope_id", [""])[0]
        return h.antwort(200, {"data": [ohne(f) for f in dateien.values() if f.get("scope", {}).get("id") == s], "next_page": None})
    f = dateien.get(p[2])
    if f is None:
        return fehler(h, 404, "file not found", "not_found_error")
    h.roh(200, f["mime_type"], f["_"])


def github(h, methode, p, q, roh):
    """Nur, was die App braucht: Zweige, Baum, Inhalte lesen und schreiben"""
    if "gh-test" not in h.headers.get("Authorization", ""):
        return h.antwort(401, {"message": "Bad credentials"})
    rest = p[3:]
    zweige = repo.setdefault("_zweige", {"main": "abc"})
    if not rest:
        return h.antwort(200, {"default_branch": "main"})
    if rest[:3] == ["git", "ref", "heads"]:
        n = "/".join(rest[3:])
        return h.antwort(200, {"object": {"sha": zweige[n]}}) if n in zweige else h.antwort(404, {"message": "Not Found"})
    if rest[:2] == ["git", "refs"]:
        d = h.json_inhalt(roh)
        zweige[d["ref"].removeprefix("refs/heads/")] = d["sha"]
        return h.antwort(201, d)
    if rest[:2] == ["git", "trees"]:
        return h.antwort(200, {"tree": [{"path": k, "type": "blob", "size": len(v)} for k, v in repo.items() if k != "_zweige"]})
    if rest[0] == "contents":
        n = "/".join(rest[1:])
        if methode == "PUT":
            d = h.json_inhalt(roh)
            if n in repo and d.get("sha") != str(zlib.crc32(repo[n])):
                return h.antwort(409, {"message": "sha mismatch"})
            repo[n] = base64.b64decode(d["content"])
            return h.antwort(201, {"content": {"path": n}, "branch": d.get("branch")})
        if n not in repo:
            return h.antwort(404, {"message": "Not Found"})
        return h.antwort(200, {"content": base64.encodebytes(repo[n]).decode(), "sha": str(zlib.crc32(repo[n]))})
    h.antwort(404, {"message": "Not Found"})
