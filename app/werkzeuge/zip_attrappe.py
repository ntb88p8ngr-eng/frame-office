"""Stellt für den Selbsttest das Archiv eines Repos bereit wie GitHub: erst eine Weiterleitung, dann die Datei. Aufruf: zip_attrappe.py PORT DATEI.zip"""
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT, DATEI = int(sys.argv[1]), sys.argv[2]


class H(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/repos/chef/spiel/zipball/main" and self.headers.get("Authorization", "").startswith("Bearer "):
            self.send_response(302)
            self.send_header("Location", f"http://127.0.0.1:{PORT}/archiv.zip")
            self.send_header("Content-Length", "0")
            self.end_headers()
        elif self.path == "/archiv.zip" and "Authorization" not in self.headers:      # der Token darf hier nicht mehr mitkommen
            b = open(DATEI, "rb").read()
            self.send_response(200)
            self.send_header("Content-Length", str(len(b)))
            self.end_headers()
            self.wfile.write(b)
        else:
            self.send_response(404)
            self.send_header("Content-Length", "2")
            self.end_headers()
            self.wfile.write(b"{}")

    def log_message(self, *_):
        pass


HTTPServer(("127.0.0.1", PORT), H).serve_forever()
