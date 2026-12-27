"""Nachgebaute Dienste für Finanzen, FruitBasket und Spotify im Selbsttest. Aufruf: python3 apps_attrappe.py PORT [PID, mit der sie endet]

Antwortet unter /yahoo, /gecko, /ezb, /flathub, /fdroid, /katalog, /konto und /spotify. Die Kurse sind erfunden.
Aufbau der Antworten wie bei den echten Diensten (Stand Dezember 2026). Kein echter Anbieter, kein Konto nötig.
"""
import hashlib
import json
import math
import os
import random
import struct
import sys
import threading
import time
import urllib.parse
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

gesehen = []
BASIS = ""


def png(b, h, farbe):
    """Einfarbiges Bild mit hellem Kreis, damit man Cover und Symbole sieht"""
    roh = bytearray()
    for y in range(h):
        roh.append(0)
        for x in range(b):
            d = math.hypot(x - b / 2, y - h / 2) / b
            f = 1.5 if d < 0.22 else 0.6 + 0.6 * y / h
            roh += bytes(min(255, int(c * f)) for c in farbe)

    def teil(art, inhalt):
        return struct.pack(">I", len(inhalt)) + art + inhalt + struct.pack(">I", zlib.crc32(art + inhalt))
    return b"\x89PNG\r\n\x1a\n" + teil(b"IHDR", struct.pack(">IIBBBBB", b, h, 8, 2, 0, 0, 0)) + teil(b"IDAT", zlib.compress(bytes(roh))) + teil(b"IEND", b"")


def lauf(start, n, seed, schwung=0.01):
    z = random.Random(seed)
    w = [start]
    for _ in range(n - 1):
        w.append(w[-1] * (1 + z.uniform(-schwung, schwung * 1.12)))
    k = start / w[-1]
    return [round(x * k, 4) for x in w]


WERTE = {"EUNL.DE": ("EUR", 131.24, 130.275, "iShares Core MSCI World UCITS ETF USD (Acc)", "ETF"), "AAPL": ("USD", 287.4, 290.1, "Apple Inc.", "EQUITY"), "SAP.DE": ("EUR", 214.65, 211.9, "SAP SE", "EQUITY"),
         "SHEL.L": ("GBp", 2815.0, 2790.0, "Shell plc", "EQUITY"), "BTC-EUR": ("EUR", 46259, 45990, "Bitcoin EUR", "CRYPTOCURRENCY")}
SPANNEN = {"1d": (90, 300), "5d": (80, 1800), "1mo": (22, 86400), "1y": (250, 86400 * 1.45), "5y": (260, 604800)}


def yahoo(pfad, q):
    if pfad.startswith("/v1/finance/search"):
        t = q.get("q", [""])[0].lower()
        l = [{"symbol": s, "shortname": w[3], "longname": w[3], "quoteType": w[4], "exchDisp": "XETRA" if s.endswith(".DE") else "NASDAQ"} for s, w in WERTE.items() if t in w[3].lower() or t in s.lower()]
        l.append({"symbol": "^990100-USD-STRD", "shortname": "MSCI WORLD", "quoteType": "INDEX"})
        return 200, {"quotes": l}
    s = urllib.parse.unquote(pfad.rsplit("/", 1)[1])
    if s not in WERTE:
        return 404, {"chart": {"result": None, "error": {"code": "Not Found"}}}
    wae, preis, vortag, name, art = WERTE[s]
    n, schritt = SPANNEN[q["range"][0]]
    jetzt = 1798043746
    k = lauf(preis, n, s + q["range"][0], 0.0016 if n == 90 else 0.02)
    if len(k) > 5:
        k[3] = None                     # Lücke wie im echten Leben
    return 200, {"chart": {"result": [{"meta": {"currency": wae, "symbol": s, "regularMarketTime": jetzt, "regularMarketPrice": preis, "longName": name, "previousClose": vortag, "chartPreviousClose": vortag},
                                       "timestamp": [int(jetzt - (n - 1 - i) * schritt) for i in range(n)], "indicators": {"quote": [{"close": k}]}}], "error": None}}


KRYPTO = {"bitcoin": ("BTC", "Bitcoin", 46259, 0.60124), "ethereum": ("ETH", "Ethereum", 1687.2, -2.314)}


def gecko(pfad, q):
    if pfad.endswith("/coins/markets"):
        return 200, [{"id": i, "symbol": KRYPTO[i][0].lower(), "name": KRYPTO[i][1], "current_price": KRYPTO[i][2], "price_change_percentage_24h": KRYPTO[i][3],
                      "sparkline_in_7d": {"price": lauf(KRYPTO[i][2], 168, i)}} for i in q["ids"][0].split(",") if i in KRYPTO]
    if pfad.endswith("/market_chart"):
        i = pfad.split("/")[-2]
        t = int(q["days"][0])
        n = {1: 288, 7: 168, 30: 720, 365: 365}[t]
        return 200, {"prices": [[(1798043746 - (n - 1 - k) * t * 86400 / n) * 1000, p] for k, p in enumerate(lauf(KRYPTO[i][2], n, i + str(t), 0.03 if t == 365 else 0.004))]}
    if pfad.endswith("/search"):
        t = q["query"][0].lower()
        return 200, {"coins": [{"id": i, "symbol": w[0], "name": w[1], "market_cap_rank": 1} for i, w in KRYPTO.items() if t in i or t == w[0].lower()]}
    return 404, {}


def treffer(id_, name, kurz, arches):
    return {"app_id": id_, "id": id_.replace(".", "_"), "name": name, "summary": kurz, "icon": BASIS + "/bild/" + id_ + ".png", "type": "desktop-application", "developer_name": "Beispiel", "arches": arches, "verification_verified": True}


FLAT = {"org.example.Malkasten": ("Malkasten", "Malen mit vielen Pinseln", ["x86_64", "aarch64"]), "org.example.NurPC": ("Nur für PCs", "Läuft nicht auf ARM", ["x86_64"]), "org.example.Radio": ("Radio", "Sender aus aller Welt hören", ["aarch64", "x86_64"])}


def flathub(pfad, q, d):
    if pfad.startswith("/search"):
        t = d["query"].lower()
        return 200, {"hits": [treffer(i, *w) for i, w in FLAT.items() if t in w[0].lower() or t in w[1].lower()]}
    if pfad.startswith("/collection/category/"):
        return 200, {"hits": [treffer(i, *w) for i, w in FLAT.items()]}
    id_ = pfad.rsplit("/", 1)[1]
    w = FLAT.get(id_, (id_.rsplit(".", 1)[-1], "Beispiel", ["x86_64", "aarch64"]))
    if pfad.startswith("/appstream/"):
        return 200, {"id": id_, "name": w[0], "summary": w[1], "description": "<p>Ein <em>Beispiel</em> für die Beschreibung &amp; ihre Absätze.</p><ul><li>Erster Punkt</li><li>Zweiter Punkt</li></ul>", "developer_name": "Beispiel", "project_license": "GPL-3.0-or-later",
                     "icon": BASIS + "/bild/" + id_ + ".png", "releases": [{"version": "2.4.1"}], "screenshots": [{"sizes": [{"width": "1248", "height": "702", "src": BASIS + "/bild/foto.png"}]}]}
    if pfad.startswith("/summary/"):
        return 200, {"arches": w[2], "download_size": 134914941, "installed_size": 313761792, "metadata": {"runtime": "org.freedesktop.Platform/x86_64/26.08"}}
    return 404, {}


APK = b"PK\x03\x04 kein echtes Paket " * 400
APKSUM = hashlib.sha256(APK).hexdigest()


def fassung(code, name, abi=None, sha=APKSUM, **mehr):
    m = {"versionName": name, "versionCode": code, "usesSdk": {"minSdkVersion": 21}}
    if abi:
        m["nativecode"] = abi
    return {"added": 1, "file": {"name": "/%s_%d.apk" % (mehr.pop("paket"), code), "sha256": sha, "size": len(APK)}, "manifest": m, **mehr}


def verzeichnis():
    p = {"org.example.zuerst": {"metadata": {"name": {"en-US": "Klammern } im { Text \"org.wikipedia\""}}, "versions": {}}}
    for i in range(400):                # Füllstoff, damit die Suche über Blockgrenzen muss
        p["org.example.app%d" % i] = {"metadata": {"summary": {"de": "ü" * 6000}}, "versions": {"x": fassung(1, "1", paket="org.example.app%d" % i)}}
    p["org.wikipedia"] = {"metadata": {"name": {"en-US": "Wikipedia"}}, "versions": {
        "a": fassung(50, "5.0", paket="org.wikipedia"), "b": fassung(60, "6.0-x86", ["x86_64"], paket="org.wikipedia"), "c": fassung(55, "5.5", ["armeabi-v7a", "arm64-v8a"], paket="org.wikipedia"), "d": fassung(70, "7.0-beta", releaseChannels=["Beta"], paket="org.wikipedia")}}
    p["org.breezyweather"] = {"metadata": {}, "versions": {"a": fassung(3, "falsch", sha="0" * 64, paket="org.breezyweather")}}
    return json.dumps({"repo": {}, "packages": p}, ensure_ascii=False).encode()


VERZEICHNIS = verzeichnis()

spieler = {"is_playing": True, "progress_ms": 42000, "shuffle_state": False, "repeat_state": "off", "device": {"id": "d1", "name": "Küche", "volume_percent": 40, "supports_volume": True},
           "item": {"name": "Nachtfahrt", "type": "track", "uri": "spotify:track:abc", "duration_ms": 214000, "artists": [{"name": "Die Probe"}], "album": {"name": "Testlauf", "images": []}}}


class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def roh(self, code, art, b):
        self.send_response(code)
        self.send_header("Content-Type", art)
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        if code != 204:
            self.wfile.write(b)

    def antwort(self, code, d):
        self.roh(code, "application/json", b"" if d is None else json.dumps(d).encode())

    def spotify(self, m, pfad, q, d):
        if self.headers.get("Authorization") != "Bearer zugang-2":
            return self.antwort(401, {"error": {"status": 401}})
        if pfad == "/me/player" and m == "GET":
            spieler["item"]["album"]["images"] = [{"url": BASIS + "/bild/cover.png"}]
            return self.antwort(200, spieler)
        if pfad == "/me/player/devices":
            return self.antwort(200, {"devices": [dict(spieler["device"], type="Speaker", is_active=True), {"id": "d2", "name": "Handy", "type": "Smartphone", "is_active": False}]})
        if pfad == "/me/playlists":
            return self.antwort(200, {"items": [{"name": n, "type": "playlist", "uri": "spotify:playlist:p%d" % i, "images": [{"url": BASIS + "/bild/p%d.png" % i}], "owner": {"display_name": "Fk"}} for i, n in enumerate(["Segeln", "Büro", "Abends", "Lange Fahrt"])]})
        if pfad == "/search":
            return self.antwort(200, {"tracks": {"items": [dict(spieler["item"])]}, "albums": {"items": []}, "playlists": {"items": [None]}})
        if pfad == "/me/player/pause":
            spieler["is_playing"] = False
        elif pfad == "/me/player/play":
            spieler["is_playing"] = True
        elif pfad == "/me/player/shuffle":
            spieler["shuffle_state"] = q["state"][0] == "true"
        elif pfad == "/me/player/volume":
            spieler["device"]["volume_percent"] = int(q["volume_percent"][0])
        elif pfad == "/me/player/next":
            spieler["item"]["name"] = "Zweites Lied"
        return self.antwort(204, None)

    def alles(self, m):
        n = int(self.headers.get("Content-Length", 0))
        inhalt = self.rfile.read(n).decode() if n else ""
        u = urllib.parse.urlsplit(self.path)
        q = urllib.parse.parse_qs(u.query)
        teil, _, rest = u.path[1:].partition("/")
        rest = "/" + rest
        if teil != "gesehen":
            gesehen.append([m, self.path, inhalt])
        if teil == "gesehen":
            return self.antwort(200, gesehen)
        if teil == "bild":
            z = random.Random(rest)
            return self.roh(200, "image/png", png(64, 64, [z.randint(60, 200) for _ in range(3)]) if "foto" not in rest else png(320, 180, (60, 90, 130)))
        if teil == "yahoo":
            return self.antwort(*yahoo(rest, q))
        if teil == "gecko":
            return self.antwort(*gecko(rest, q))
        if teil == "ezb":
            return self.antwort(200, {"base": "EUR", "rates": {"USD": 1.0695, "GBP": 0.83718}})
        if teil == "flathub":
            return self.antwort(*flathub(rest, q, json.loads(inhalt) if inhalt else {}))
        if teil == "katalog":
            return self.antwort(200, {"stand": 2099010101, "apps": [{"id": "neu", "art": "web", "name": "Neu im Katalog", "adresse": "https://example.org/", "kurz": "Nachgeladen"}, {"id": "boese", "art": "web", "name": "Böse", "adresse": "https://example.org/$(id)"},
                                                                  {"id": "x; rm -rf ~", "art": "flathub", "name": "Schlimm"}, {"id": "org.wikipedia", "art": "android", "name": "Wikipedia", "befehl": "rm"}]})
        if teil == "fdroid":
            if rest == "/entry.json":
                return self.antwort(200, {"index": {"name": "/index-v2.json", "sha256": hashlib.sha256(VERZEICHNIS).hexdigest(), "size": len(VERZEICHNIS)}})
            if rest == "/index-v2.json":
                return self.roh(200, "application/json", VERZEICHNIS)
            return self.roh(200, "application/octet-stream", APK)
        if teil == "konto":
            f = urllib.parse.parse_qs(inhalt)
            if f.get("grant_type") == ["authorization_code"] and f.get("code") == ["gut"]:
                return self.antwort(200, {"access_token": "zugang-1", "refresh_token": "frisch", "expires_in": 3600})
            if f.get("refresh_token") == ["frisch"]:
                return self.antwort(200, {"access_token": "zugang-2", "expires_in": 3600})
            return self.antwort(400, {"error": "invalid_grant"})
        if teil == "spotify":
            return self.spotify(m, rest, q, inhalt)
        self.antwort(404, {})

    def do_GET(self):
        self.alles("GET")

    def do_POST(self):
        self.alles("POST")

    def do_PUT(self):
        self.alles("PUT")


def wache(pid):
    """Endet mit dem Selbsttest, auch wenn der abstürzt"""
    while os.path.exists("/proc/%d" % pid):
        time.sleep(2)
    os._exit(0)


if __name__ == "__main__":
    os.closerange(3, 256)               # nichts vom Aufrufer offen halten, z. B. Sperrdateien
    if len(sys.argv) > 2:
        threading.Thread(target=wache, args=(int(sys.argv[2]),), daemon=True).start()
    BASIS = "http://127.0.0.1:" + sys.argv[1]
    ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
