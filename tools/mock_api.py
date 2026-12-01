"""Stand-in for the site API described in docs/server-api.md, for testing the game client locally.

    python3 tools/mock_api.py godot/export 8767 127.0.0.1      then open http://localhost:8767/?server
    MOCK_ADMIN=1 python3 tools/mock_api.py ...                 to answer yes to the admin check
    MOCK_DAY=1 python3 tools/mock_api.py ...                   to serve a made-up day from /day
    MOCK_OLD=1 python3 tools/mock_api.py ...                   to refuse a scores request without rules, as an older site does

Not the real server: it keeps scores in memory and skips most of the validation. Every board starts
with one player called Rival, so the name-taken message can be tried.
"""
import http.server, json, os, re, sys, urllib.parse
ROOT, PORT, HOST = sys.argv[1], int(sys.argv[2]), sys.argv[3]
ADMIN = os.environ.get("MOCK_ADMIN") == "1"
rows = {}   # (board, rules) -> {device: row}
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k): super().__init__(*a, directory=ROOT, **k)
    def log_message(self, *a): pass
    def send_json(self, code, obj):
        b = json.dumps(obj).encode(); self.send_response(code)
        self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(b)))
        self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        u = urllib.parse.urlparse(self.path); q = urllib.parse.parse_qs(u.query)
        if u.path == "/api/warbandle/scores":
            print("GET", self.path, flush=True)
            board, rules = q.get("board", [""])[0], q.get("rules", [""])[0]
            if rules == "":
                # No rules given: the board this day was last played on, whatever rules that was.
                if os.environ.get("MOCK_OLD") == "1": return self.send_json(400, {"error": "rules"})
                held = [k[1] for k in rows if k[0] == board and rows[k]]
                rules = held[-1] if held else ""
            r = list(rows.get((board, rules), {}).values())
            r.sort(key=lambda x: (x["attempts"], x["time"], x["name"]))
            return self.send_json(200, {"rules": rules, "rows": [{"name": x["name"], "attempts": x["attempts"], "time": x["time"]} for x in r]})
        if u.path.startswith("/api/"): print("GET", self.path, flush=True)
        if u.path == "/api/warbandle/day":
            if os.environ.get("MOCK_DAY") != "1": return self.send_json(404, {"error": "none"})
            return self.send_json(200, {"day": {"name": "Day from the database", "blurb": "Served by the stand-in server.", "gold": 12,
                "enemies": [{"t": "brute", "x": 7.5, "y": 2.5}, {"t": "goblin", "x": 8.5, "y": 1.5}, {"t": "goblin", "x": 8.5, "y": 3.5}],
                "terrain": [{"k": "chasm", "c": 5, "r": 2}, {"k": "chasm", "c": 5, "r": 3}]}})
        if u.path == "/api/warbandle/admin/whoami":
            return self.send_json(200, {"admin": True}) if ADMIN else self.send_json(403, {"admin": False})
        return super().do_GET()
    def do_POST(self):
        if self.path != "/api/warbandle/scores": return self.send_json(404, {})
        d = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        print("POST", json.dumps(d)[:300], flush=True)
        if not re.fullmatch(r"[A-Za-z0-9]{1,16}", str(d.get("name", ""))): return self.send_json(400, {"error": "bad_name"})
        b = rows.setdefault((d["board"], d["rules"]), {})
        for dev, x in b.items():
            if dev != d["device"] and x["name"].lower() == d["name"].lower(): return self.send_json(409, {"error": "name_taken"})
        old = b.get(d["device"])
        b[d["device"]] = {"name": d["name"], "attempts": min(d["attempts"], old["attempts"]) if old else d["attempts"], "time": min(d["time"], old["time"]) if old else d["time"]}
        self.send_json(200, {"ok": True})
# A past day that was played under rules this copy of the game does not have.
rows[("2026-11-29", "111")] = {"a": {"name": "Oldtimer", "attempts": 1, "time": 12.35}, "b": {"name": "Veteran", "attempts": 3, "time": 8.0}}
s = http.server.ThreadingHTTPServer((HOST, PORT), H)
# one existing player on every board that gets asked for, so name clashes can be tested
orig = H.do_GET
def seeded(self):
    u = urllib.parse.urlparse(self.path); q = urllib.parse.parse_qs(u.query)
    if u.path == "/api/warbandle/scores" and q.get("rules"):
        rows.setdefault((q.get("board", [""])[0], q.get("rules", [""])[0]), {}).setdefault("other-device", {"name": "Rival", "attempts": 2, "time": 9.5})
    return orig(self)
H.do_GET = seeded
s.serve_forever()
