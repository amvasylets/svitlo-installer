# Імітація бота: /p/3.2/espN → 200 OK, інші черги → 404. Кожен запит пишемо в hits.log (час, шлях, ключ, версія, User-Agent).
# Запуск: server.py порт [сертифікат ключ] — з сертифікатом працює через https.
# Якщо є файл gate.txt — місце захищене: приймаємо лише записаний там ключ, решті 403 (як бот після підтвердження).
import http.server, os, ssl, sys, time
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        key = self.headers.get("X-Svitlo-Key", "")
        code = 200 if self.path.startswith("/p/3.2/") or self.path.startswith("/extra") else 404
        if code == 200 and self.path.startswith("/p/") and os.path.exists("gate.txt") and open("gate.txt").read().strip() != key: code = 403
        with open("hits.log", "a") as f: f.write(f"{time.time():.1f} {self.path} key={key} ver={self.headers.get('X-Svitlo-Ver', '')} {PROTO}:{code} {self.headers.get('User-Agent','')}\n")
        b = {200: b"OK", 403: b"wrong key", 404: b"unknown queue"}[code]
        self.send_response(code); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def log_message(self, *a): pass
PROTO = "https" if len(sys.argv) > 3 else "http"
s = http.server.ThreadingHTTPServer(("0.0.0.0", int(sys.argv[1])), H)
if PROTO == "https":
    c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(sys.argv[2], sys.argv[3]); c.set_ciphers("ALL:@SECLEVEL=0")   # старі Android 4.4 знають лише старі шифри
    s.socket = c.wrap_socket(s.socket, server_side=True, do_handshake_on_connect=False)
s.serve_forever()
