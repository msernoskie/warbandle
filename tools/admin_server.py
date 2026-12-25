#!/usr/bin/env python3
"""The helper that runs beside a local admin copy of the game. Started by ./run_admin.sh.

    python3 tools/admin_server.py [port]        default 8780

It serves the browser build (godot/export) on two ports of this machine only:

  port      the admin copy. Open it with ?admin to get the Scenarios and Units tabs and the
            "Publish to live" button.
  port + 1  a preview of what players get tomorrow. Open it with ?server. The game there talks
            to this helper as if it were the site, and the helper answers with tomorrow's date,
            the days just checked and the featured levels just checked.

Publishing is two steps, both asked for by the button in the game:

  POST /local/check   takes the admin's working copy (scheduled levels, unit stats, effects,
                      looks, featured levels), writes it to godot/data/published.json, proves
                      the coming days beatable under those stats, and writes the SQL that would
                      go out. Nothing leaves this machine.
  POST /local/send    runs the site's loader on that SQL. The loader is named by the environment
                      variable WARBANDLE_PUBLISH (a script that takes the .sql file); extra
                      arguments come from WARBANDLE_PUBLISH_ARGS (for example --local). Without
                      WARBANDLE_PUBLISH nothing is sent.

Everything published starts with tomorrow's battle (Eastern time). A day that has started is
never rewritten. The helper only listens on 127.0.0.1 and only takes posts from its own pages.

To reach it from other machines on a private network (the admin panel in the warbandle-nightly
container), set WARBANDLE_BIND=0.0.0.0. It then listens on every address of the machine, and
still only takes posts from its own pages. There is no sign-in: anyone who can reach the port can
publish, so never put it on a public address.

A browser only runs the game from localhost or over HTTPS. For any other address, name a
certificate and its key in WARBANDLE_TLS_CERT and WARBANDLE_TLS_KEY and both ports are served over
HTTPS (a self-signed certificate works: the browser asks once whether to go on).
"""
import datetime, http.server, json, os, re, shlex, ssl, subprocess, sys, threading, time, urllib.parse, zoneinfo

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT_DIR = os.path.join(ROOT, "godot")
EXPORT = os.path.join(GODOT_DIR, "export")
DATA = os.path.join(GODOT_DIR, "data")
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8780
GODOT = os.environ.get("GODOT", "godot")
BIND = os.environ.get("WARBANDLE_BIND", "127.0.0.1")
TLS_CERT = os.environ.get("WARBANDLE_TLS_CERT", "")
TLS_KEY = os.environ.get("WARBANDLE_TLS_KEY", "")
SCHEME = "https" if TLS_CERT else "http"
EAST = zoneinfo.ZoneInfo("America/New_York")
SHARED = ["scenarios", "units", "looks2", "effects", "curated", "names"]
## Left behind once a publish that carried renames has been sent (see check()).
NAMES_SENT = os.path.join(DATA, "names_sent")
DATE = r"\d{4}-\d{2}-\d{2}"

job = {"running": False, "text": "", "can_send": False}
lock = threading.Lock()
scores = {}   # (board, rules) -> {device: row}, kept in memory for the preview


def eastern_today(shift=0):
    return (datetime.datetime.now(EAST).date() + datetime.timedelta(days=shift)).isoformat()


def next_midnight():
    now = datetime.datetime.now(EAST)
    nxt = datetime.datetime.combine(now.date() + datetime.timedelta(days=1), datetime.time(), EAST)
    return int(nxt.timestamp())


def read_json(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def say(line):
    with lock:
        job["text"] += line + "\n"


def run(cmd, cwd):
    say("$ " + " ".join(shlex.quote(c) for c in cmd[:6]) + (" ..." if len(cmd) > 6 else ""))
    p = subprocess.Popen(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    for line in p.stdout:
        line = line.rstrip()
        # Godot prints engine chatter; keep the lines that say something about a level or a failure.
        if line and not line.startswith(("Godot Engine", "OpenGL", "Vulkan", "Metal")):
            say("  " + line)
    return p.wait()


def check(payload):
    try:
        start = eastern_today(1)
        say("Everything below starts with the battle of %s (tomorrow, Eastern time)." % start)
        with open(os.path.join(DATA, "published.json"), "w") as f:
            json.dump({k: payload[k] for k in SHARED}, f, indent="\t")
        say("Saved the working copy to godot/data/published.json.")
        say("")
        say("Proving the coming days under these stats:")
        code = run([GODOT, "--headless", "-s", "tools/generate.gd", "--", "--days=7", "--from=" + start], GODOT_DIR)
        cmd = [sys.executable, os.path.join(ROOT, "tools", "days_sql.py"), os.path.join(DATA, "days.json"),
               "--from", start, "--config", os.path.join(DATA, "published.json"), "--start", start]
        # Renames are sent as a whole set, which starts by clearing the site's table. That part is
        # left out until there has been a rename to send, so a site that does not have the table
        # yet is never asked to clear it. Once renames have gone out it is always included, so
        # undoing the last rename clears it on the site too.
        if payload["names"] or os.path.exists(NAMES_SENT):
            cmd += ["--names", os.path.join(DATA, "published.json")]
        sql = subprocess.run(cmd, capture_output=True, text=True)
        if sql.returncode != 0:
            say("Could not write the SQL: " + sql.stderr.strip()[-400:])
            return
        with open(os.path.join(DATA, "publish.sql"), "w") as f:
            f.write(sql.stdout)
        days = read_json(os.path.join(DATA, "days.json")).get("days", {})
        going = sorted(d for d in days if d >= start)
        say("")
        say("What would go out:")
        for d in going:
            say("  %s  %-10s %s, %d gold" % (d, "scheduled" if days[d].get("scheduled") else "generated", days[d]["name"], int(days[d]["gold"])))
        say("  featured levels: %d" % len(payload["curated"]))
        for d in sorted(payload["names"]):
            say("  renamed   %s  now \"%s\" (words only, takes effect at once)" % (d, str(payload["names"][d].get("name", ""))[:60]))
        say("  unit stat changes: %d units, %d effects" % (len(payload["units"]), len(payload["effects"])))
        say("")
        if code != 0:
            say("NOT READY: a level above could not be proven beatable. Fix it and check again.")
            return
        say("Preview it as a player would see it tomorrow: http://localhost:%d/?server" % (PORT + 1))
        if os.environ.get("WARBANDLE_PUBLISH"):
            say("Ready. Press Send to live to load this into the site's database.")
            with lock:
                job["can_send"] = True
        else:
            say("No publish script is set (WARBANDLE_PUBLISH), so this copy can check but not send.")
    except Exception as e:   # the game is waiting on this job, so it must always end with a message
        say("The check failed: %r" % e)
    finally:
        with lock:
            job["running"] = False


def send():
    try:
        loader = os.environ["WARBANDLE_PUBLISH"]
        extra = shlex.split(os.environ.get("WARBANDLE_PUBLISH_ARGS", ""))
        say("")
        say("Sending to the site's database:")
        code = run([loader] + extra + [os.path.join(DATA, "publish.sql")], ROOT)
        say("")
        if code == 0 and "warbandle_names" in open(os.path.join(DATA, "publish.sql")).read():
            open(NAMES_SENT, "w").write("renames have been published from this machine\n")
        say("Sent. Players get levels and stats with tomorrow's battle, and renames within the hour." if code == 0 else "FAILED: the loader stopped with code %d. Nothing may have been written." % code)
    except Exception as e:
        say("The send failed: %r" % e)
    finally:
        with lock:
            job["running"] = False
            job["can_send"] = False


class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=EXPORT, **k)

    def log_message(self, *a):
        pass

    def preview(self):
        return self.server.server_address[1] != PORT

    def end_headers(self):
        # The build changes between runs; never let the browser keep an old one.
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def send_json(self, code, obj):
        b = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def own_origin(self):
        port = self.server.server_address[1]
        origin = self.headers.get("Origin", "")
        if origin in ("http://localhost:%d" % port, "http://127.0.0.1:%d" % port):
            return True
        # Served to the network: a post must come from a page this same helper served, which is
        # one whose address is the address the request was sent to.
        host = self.headers.get("Host", "")
        return BIND != "127.0.0.1" and host.endswith(":%d" % port) and origin == SCHEME + "://" + host

    def do_GET(self):
        u = urllib.parse.urlparse(self.path)
        q = urllib.parse.parse_qs(u.query)
        if u.path == "/local/ping" and not self.preview():
            return self.send_json(200, {"ok": True})
        if u.path == "/local/job" and not self.preview():
            with lock:
                return self.send_json(200, dict(job))
        if u.path.startswith("/local/"):
            return self.send_json(404, {"error": "none"})
        if u.path.startswith("/api/warbandle/"):
            print("GET", self.path, flush=True)
            # The preview port plays tomorrow; the admin port, if asked, plays today.
            today = eastern_today(1 if self.preview() else 0)
        if u.path == "/api/warbandle/state":
            pub = read_json(os.path.join(DATA, "published.json"))
            units, effects = pub.get("units") or {}, pub.get("effects") or {}
            curated = {k: dict(c, units=units, effects=effects) for k, c in (pub.get("curated") or {}).items()}
            return self.send_json(200, {"today": today, "until": next_midnight(), "names": pub.get("names") or {},
                                        "config": {"curated": curated, "looks2": pub.get("looks2") or {}}})
        if u.path == "/api/warbandle/day":
            date = q.get("date", [""])[0]
            if not re.fullmatch(DATE, date) or date > today:
                return self.send_json(400, {"error": "date"})
            d = read_json(os.path.join(DATA, "days.json")).get("days", {}).get(date)
            if not d:
                return self.send_json(404, {"error": "none"})
            return self.send_json(200, {"day": {k: v for k, v in d.items() if k not in ("proof", "salt", "scheduled")}})
        if u.path == "/api/warbandle/scores":
            board, rules = q.get("board", [""])[0], q.get("rules", [""])[0]
            if rules == "":
                held = [k[1] for k in scores if k[0] == board and scores[k]]
                rules = held[-1] if held else ""
            r = sorted(scores.get((board, rules), {}).values(), key=lambda x: (x["attempts"], x["time"], x["name"]))
            return self.send_json(200, {"rules": rules, "rows": r})
        if u.path == "/api/warbandle/admin/whoami":
            return self.send_json(403, {"admin": False})
        if u.path.startswith("/api/"):
            return self.send_json(404, {"error": "none"})
        return super().do_GET()

    def do_POST(self):
        if not self.own_origin():
            return self.send_json(403, {"error": "origin"})
        n = int(self.headers.get("Content-Length", 0))
        if n > 2_000_000:
            return self.send_json(413, {"error": "too_large"})
        try:
            d = json.loads(self.rfile.read(n) or b"{}")
        except ValueError:
            return self.send_json(400, {"error": "body"})
        if self.path == "/api/warbandle/scores":
            if not re.fullmatch(r"[A-Za-z0-9]{1,16}", str(d.get("name", ""))):
                return self.send_json(400, {"error": "name"})
            b = scores.setdefault((str(d["board"]), str(d["rules"])), {})
            old = b.get(d["device"])
            b[d["device"]] = {"name": d["name"], "attempts": min(d["attempts"], old["attempts"]) if old else d["attempts"],
                              "time": min(d["time"], old["time"]) if old else d["time"]}
            return self.send_json(200, {"ok": True})
        if self.preview() or self.path not in ("/local/check", "/local/send"):
            return self.send_json(404, {"error": "none"})
        with lock:
            if job["running"]:
                return self.send_json(409, {"error": "busy"})
            if self.path == "/local/check":
                if not isinstance(d, dict) or any(not isinstance(d.get(k), dict) for k in SHARED):
                    return self.send_json(400, {"error": "body"})
                if any(not re.fullmatch(DATE, k) for k in d["scenarios"]):
                    return self.send_json(400, {"error": "scenarios"})
                if any(not re.fullmatch(DATE, k) or not isinstance(v, dict) for k, v in d["names"].items()):
                    return self.send_json(400, {"error": "names"})
                job.update(running=True, text="", can_send=False)
                threading.Thread(target=check, args=(d,), daemon=True).start()
            else:
                if not job["can_send"]:
                    return self.send_json(409, {"error": "check_first"})
                job.update(running=True)
                threading.Thread(target=send, daemon=True).start()
        return self.send_json(200, {"ok": True})


if __name__ == "__main__":
    for port in (PORT, PORT + 1):
        s = http.server.ThreadingHTTPServer((BIND, port), H)
        if TLS_CERT:
            ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            ctx.load_cert_chain(TLS_CERT, TLS_KEY or None)
            s.socket = ctx.wrap_socket(s.socket, server_side=True)
        threading.Thread(target=s.serve_forever, daemon=True).start()
    print("admin copy:      http://localhost:%d/?admin" % PORT)
    print("player preview:  http://localhost:%d/?server   (tomorrow, after a check)" % (PORT + 1))
    print("publish script:  %s" % (os.environ.get("WARBANDLE_PUBLISH") or "not set, so checking works but sending does not"))
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        pass
