#!/usr/bin/env python3
"""Turns the proven days, and optionally the featured levels, into SQL for the site's database.

    python3 tools/days_sql.py [days.json] [--from YYYY-MM-DD] [--config published.json --start YYYY-MM-DD]
                              [--names published.json]

Days: one row per day, keyed by date and by the rules the day was proven under. Each day carries
the unit stat changes it was proven with (units, effects) and the battle code version (v), so it
plays the same on any later day. --from leaves out earlier dates: a day that has started is never
rewritten. The proof army stays out, so the answer is not handed to players.

--config adds one row for what is not tied to a day: the featured levels (each with the stats in
force when it was published) and the unit looks. It takes effect on the --start date.

--names writes the renamed days: the file's "names" ({date: {name, blurb}}) replace the whole
warbandle_names table. A rename is words only, so it may be for any date, past ones included.

Running it again with the same input changes nothing. The site runs the SQL against its D1
database (see docs/server-api.md). The site's loader accepts only these exact statement shapes, one
per line. Do not change the output format (spacing, column order, line endings) without changing
the site's check to match.
"""
import json, re, sys
args = sys.argv[1:]
def opt(name):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]; return v
    return None
start_from, cfg_path, cfg_start, names_path = opt("--from"), opt("--config"), opt("--start"), opt("--names")
path = args[0] if args else "godot/data/days.json"
DATE = r"\d{4}-\d{2}-\d{2}"
data = json.load(open(path))
rules = str(data["rules"])
assert re.fullmatch(r"-?[0-9]{1,20}", rules), "unexpected rules value"
def q(obj):
    return json.dumps(obj, separators=(",", ":")).replace("'", "''")
def level(d, v):
    return {"name": d["name"], "blurb": d.get("blurb", ""), "enemies": d["enemies"], "terrain": d.get("terrain", []),
            "gold": int(d["gold"]), "units": d.get("units", {}), "effects": d.get("effects", {}), "v": int(d.get("v", v))}
v = int(data.get("v", 0))
print("-- Warbandle days proven under rules %s, made %s" % (rules, data.get("made", "")))
for date in sorted(data["days"]):
    assert re.fullmatch(DATE, date), date
    if start_from and date < start_from:
        continue
    print("INSERT OR REPLACE INTO warbandle_days (date, rules, day, created_at) VALUES ('%s', '%s', '%s', datetime('now'));" % (date, rules, q(level(data["days"][date], v))))
if cfg_path:
    assert cfg_start and re.fullmatch(DATE, cfg_start), "--config needs --start YYYY-MM-DD"
    pub = json.load(open(cfg_path))
    units, effects = pub.get("units") or {}, pub.get("effects") or {}
    curated = {}
    for cid, c in sorted((pub.get("curated") or {}).items()):
        assert re.fullmatch(r"[A-Za-z0-9_-]{1,36}", cid), cid
        curated[cid] = level(dict(c, units=units, effects=effects), v)
    cfg = {"curated": curated, "looks2": pub.get("looks2") or {}}
    print("-- Warbandle featured levels and looks, in force from %s" % cfg_start)
    print("INSERT OR REPLACE INTO warbandle_config (start_date, config, created_at) VALUES ('%s', '%s', datetime('now'));" % (cfg_start, q(cfg)))
if names_path:
    names = json.load(open(names_path)).get("names") or {}
    def text(v, most):
        v = " ".join(str(v).split())[:most]   # one line, no control characters, bounded
        return v.replace("'", "''")
    print("-- Warbandle renamed days (the whole table is replaced)")
    print("DELETE FROM warbandle_names;")
    for date in sorted(names):
        assert re.fullmatch(DATE, date), date
        name = text(names[date].get("name", ""), 60)
        if not name:
            continue
        print("INSERT OR REPLACE INTO warbandle_names (date, name, blurb, updated_at) VALUES ('%s', '%s', '%s', datetime('now'));" % (date, name, text(names[date].get("blurb", ""), 240)))

