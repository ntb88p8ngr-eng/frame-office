# Nachgestelltes GitHub: python3 server.py PORT ORDNER KBPS ; Ordner: tag.txt, datei.tgz
import http.server,sys,os,json,time,hashlib
P,O,K=int(sys.argv[1]),sys.argv[2],int(sys.argv[3])
N="frame-office-linux-arm64.tar.gz"
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        tag=open(O+"/tag.txt").read().strip(); d=open(f"{O}/{tag}.tgz","rb").read()
        if s.path.endswith("/releases/latest"):
            b=json.dumps({"tag_name":tag,"assets":[{"name":N,"size":len(d),"url":f"http://127.0.0.1:{P}/a"},{"name":N+".sha256","size":98,"url":f"http://127.0.0.1:{P}/s"}]}).encode(); s.send_response(200)
        elif s.path=="/s": b=(hashlib.sha256(d).hexdigest()+"  "+N+"\n").encode(); s.send_response(200)
        else:
            r=s.headers.get("Range"); a=int(r[6:].split("-")[0]) if r else 0; b=d[a:]; s.send_response(206 if r else 200)
            if r: s.send_header("Content-Range",f"bytes {a}-{len(d)-1}/{len(d)}")
            open(O+"/zugriffe","a").write(f"{a}\n")
        s.send_header("Content-Length",str(len(b))); s.end_headers()
        try:
            for i in range(0,len(b),K*100): s.wfile.write(b[i:i+K*100]); s.path=="/a" and time.sleep(.1)
        except Exception: pass
    def log_message(s,*a): pass
http.server.ThreadingHTTPServer(("127.0.0.1",P),H).serve_forever()
