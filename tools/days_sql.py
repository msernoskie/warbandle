#!/usr/bin/env python3
"""Turns godot/data/days.json into SQL that puts the proven days into the site's database.

    python3 tools/days_sql.py [days.json] > days.sql

One row per day, keyed by date and by the rules the day was proven under. Running it again with the
same days changes nothing. The site runs the SQL against its D1 database (see docs/server-api.md).
Only the day itself is written: the proof army stays out, so the answer is not handed to players.

The site's loader accepts only this exact statement shape, one per line. Do not change the output
format (spacing, column order, line endings) without changing the site's check to match.
"""
import json, re, sys
path = sys.argv[1] if len(sys.argv) > 1 else "godot/data/days.json"
data = json.load(open(path))
rules = str(data["rules"])
assert re.fullmatch(r"-?[0-9]{1,20}", rules), "unexpected rules value"
print("-- Warbandle days proven under rules %s, made %s" % (rules, data.get("made", "")))
for date in sorted(data["days"]):
    assert re.fullmatch(r"\d{4}-\d{2}-\d{2}", date), date
    d = data["days"][date]
    day = {"name": d["name"], "blurb": d.get("blurb", ""), "enemies": d["enemies"], "terrain": d.get("terrain", []), "gold": int(d["gold"])}
    text = json.dumps(day, separators=(",", ":")).replace("'", "''")
    print("INSERT OR REPLACE INTO warbandle_days (date, rules, day, created_at) VALUES ('%s', '%s', '%s', datetime('now'));" % (date, rules, text))
