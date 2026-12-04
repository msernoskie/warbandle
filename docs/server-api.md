# Warbandle server API

What the hosted game expects from its site, and what the site must enforce. The game's side is
`godot/scripts/net.gd`. A stand-in for local testing is `tools/mock_api.py`.

The game is a static folder served at some path (for example `/warbandle/`). When it is not on
localhost it calls the API of its own origin at `/api/warbandle`. Everything is same-origin: the
API sends no CORS headers and must not be callable from other sites.

## Security rules

The game is client code and anyone can read or change it, so the server trusts nothing it sends.

1. Validate every field of every request exactly as listed below. Reject anything else with 400.
2. Use parameterised SQL only.
3. `POST` requests must carry an `Origin` header equal to the site's own origin. Otherwise 403.
4. Request bodies over 4 KB are rejected (413) before parsing.
5. No endpoint changes game data, unit stats, or anything other players load. The only writes
   are score rows. Days, featured levels and looks are loaded by the owner's own tooling (see
   "How game data gets in").
6. The admin answer comes only from a verified Cloudflare Access token. There is no password,
   shared secret or query parameter that grants admin. If Access is not configured, the admin
   endpoint answers 403 for everyone.
7. Never store a raw IP address or the raw device id: store SHA-256 hashes (the IP hash salted
   with a secret binding).
8. Names are shown to other players. They are limited to letters and digits, so they cannot
   carry markup. Do not loosen that without also escaping on output.
9. The site decides what day it is. The day changes at midnight Eastern time
   (`America/New_York`) for everyone. A day that has not started is never handed out, whatever
   the visitor's clock says.

## GET /api/warbandle/scores?board=...&rules=...

The leaderboard for one board under one set of battle rules.

- `board`: `^[A-Za-z0-9:_-]{1,40}$`. A date like `2026-11-30` for a daily battle, or `c:<id>`
  for a curated challenge.
- `rules`: `^-?[0-9]{1,20}$`. A hash of the board and the battle rules. Scores only compare
  within the same value, so a balance change starts a fresh board.

Response 200, at most 50 rows, ordered by attempts ascending, then time ascending, then name:

    {"rows": [{"name": "Tester", "attempts": 1, "time": 17.9}]}

May be cached for a few seconds (`Cache-Control: public, max-age=10`).

### Without `rules`

The game's Leaderboard tab lets a player look back at earlier days. After a balance change this
copy of the game can no longer work out the `rules` value an earlier day was played under, so for
days before today it leaves `rules` out:

    GET /api/warbandle/scores?board=2026-11-30

The server then answers for the `rules` value that holds the most recently updated row on that
board (`ORDER BY updated_at DESC LIMIT 1`), and says which one it was:

    {"rules": "671068153", "rows": [{"name": "Tester", "attempts": 1, "time": 17.9}]}

A board nobody has posted to: 200 `{"rules": "", "rows": []}`. `board` is validated as before.
`rules` is also included in the reply when the request gave it. A site that does not offer this
yet answers 400 `{"error": "rules"}`, and the game asks again with the `rules` value it would use
for that date today.

## POST /api/warbandle/scores

A player's clear. JSON body:

| Field | Rule |
| --- | --- |
| `board` | as above. If it is a date, it must be from the launch date (`2026-11-26`) through the site's Eastern date today. Earlier days stay playable, so clears of them are accepted. Future dates are rejected. |
| `rules` | as above |
| `name` | `^[A-Za-z0-9]{1,16}$` |
| `attempts` | integer, 1 to 9999 |
| `time` | number, 0.05 to 45, and a multiple of 0.05 (the battle runs in 0.05 second steps, 45 second limit). Store as integer milliseconds. |
| `army` | array of at most 24 objects; each has `t` (one of `tank`, `fighter`, `archer`, `mage`), `c` (integer 0 to 3), `r` (integer 0 to 5), `s` (1 or 2), and optional `i` (one of `""`, `mana`, `health`, `fire`, `ice`). Stored as JSON text so a suspicious score can be replayed and checked later. |
| `device` | `^[a-f0-9]{32}$`, a random id the game keeps in the browser. Store only its SHA-256. |

Behaviour:

- One row per (`board`, `rules`, device). A second post from the same device updates that row:
  the name is replaced, attempts becomes the smaller value, time becomes the smaller value.
- A name can be held by only one device per (`board`, `rules`), compared without regard to
  case. If another device holds it: 409 `{"error": "name_taken"}`.
- Rate limit per IP hash: 30 posts per UTC day. Over that: 429 `{"error": "rate_limited"}`.
- Success: 200 `{"ok": true}`. Validation failure: 400 `{"error": "<which field>"}`.

Details the server settles:

- `board` and `rules` must be JSON strings, not numbers.
- Unknown keys are rejected: 400 `{"error": "body"}` at the top level, `{"error": "army"}` inside
  a unit. Invalid JSON is also `{"error": "body"}`.
- The stored army is replaced only when the new time is better, so it always matches the best time.
- The rate limit counts every validated post, including ones that end in 409.
- Wrong or missing `Origin`: 403 `{"error": "origin"}`. Body too large: 413 `{"error": "too_large"}`.
- If the secret used to salt IP hashes (`WARBANDLE_IP_SALT`) is missing: 503
  `{"error": "unavailable"}`, so an unsalted hash is never stored.
- Replies may be compressed. The game turns off its own unpacking in the browser
  (`accept_gzip = false`), because the browser has already done it.

What this does not stop: someone who edits the game can post a clear they did not earn. The
stored army makes that checkable after the fact, and the limits keep it from being a way to
flood or deface the board. Stopping it outright would need the server to run the battle.

## GET /api/warbandle/state

What is in force right now. The game keeps the answer until `until`, and within a day asks
again once it is an hour old, so a rename reaches players the same day.

    {"today": "2026-12-01", "until": 1796187600,
     "names": {"2026-12-01": {"name": "The long march", "blurb": "..."}},
     "config": {"curated": {"c1764600000000": {<level>}}, "looks2": {...}}}

- `names`: renamed days, `{"2026-12-04": {"name": "...", "blurb": "..."}}`, every row of
  `warbandle_names` (at most 400, newest dates first). The game lays these words over the day
  it has for that date. A rename is words only: it never changes a battle or its leaderboard.
  No rows: `{}`.
- `today`: the site's date in `America/New_York`.
- `until`: unix seconds of the next midnight in `America/New_York`.
- `config`: the stored JSON, as it is, of the `warbandle_config` row with the latest `start_date`
  that is not after `today`. No such row: `{}`.
- `Cache-Control: public, max-age=60`. It must not be cached across midnight Eastern, so cap the
  max-age at the seconds left in the day.

`curated` holds the featured levels, keyed by id (`^[A-Za-z0-9_-]{1,36}$`); a featured level's
leaderboard is the board `c:<id>`. `looks2` is which art each unit uses. The game checks the shape
of everything in `config` itself and ignores what it does not know.

## GET /api/warbandle/day?date=...

The battle for one date. Days are made and proven beatable ahead of time (that needs the game's
own battle code, so it happens off the site) and stored here, so a new day needs no new build of
the game and no deploy.

- `date`: `^\d{4}-\d{2}-\d{2}$`, from the launch date (`2026-11-26`) through the site's Eastern
  date today. A later date is refused with 400, so days cannot be read ahead. Earlier days stay
  available for good.
- Any other parameter is ignored (older copies of the game send `rules`).

Response 200: `{"day": <level>}`, the stored JSON as it is, from the row for that date with the
latest `created_at`. A level is:

    {"name": "...", "blurb": "...", "gold": 10,
     "enemies": [{"t": "goblin", "x": 5.5, "y": 2.5}],
     "terrain": [{"k": "wall", "c": 4, "r": 2}],
     "units": {"tank": {"hp": 320}}, "effects": {}, "v": 27}

`units` and `effects` are the unit stat changes the level was proven under, and `v` is the version
of the battle code. They travel with the level so it plays the same on any later day, whatever
the stats are by then. That is how a stat change takes effect "from tomorrow": the days from
tomorrow on carry the new stats, and the days already played keep theirs.

No row, or a stored row that cannot be read: 404 `{"error": "none"}`, and the game falls back to
the days in its own files or to generating one. Bad date: 400 `{"error": "date"}`. A 200 for a
date before today never changes and may be cached for a day; today's for one minute; 404 and 400
are `no-store`.

## How game data gets in

There is no endpoint that writes days, featured levels or looks. They are loaded by the site
owner's own tooling. `tools/days_sql.py` in the game repo prints the statements, and the site
runs them against its database (for example `wrangler d1 execute --remote --file`). The site's
loader checks the file before running anything: every line must be a `-- ` comment or exactly one
of these two shapes, one per line:

    INSERT OR REPLACE INTO warbandle_days (date, rules, day, created_at) VALUES ('<date>', '<rules>', '<json>', datetime('now'));
    INSERT OR REPLACE INTO warbandle_config (start_date, config, created_at) VALUES ('<date>', '<json>', datetime('now'));

    DELETE FROM warbandle_names;
    INSERT OR REPLACE INTO warbandle_names (date, name, blurb, updated_at) VALUES ('<date>', '<name>', '<blurb>', datetime('now'));

where `<json>` is JSON with every `'` doubled. `<name>` and `<blurb>` are plain one-line text
with every `'` doubled: the name 1 to 60 characters, the blurb 0 to 240, no control characters.
The `DELETE` line appears at most once and only directly before the `warbandle_names` inserts
(the renamed days are always sent as a whole set). If that output format ever changes, even in
spacing or column order, the site's check has to change with it.

A `warbandle_names` row may be for any date from the launch date on, past days included: it
holds words only, so it cannot change a battle that has been played.

The loader must also refuse the whole file if any `warbandle_days` date or `warbandle_config`
start date is not after the site's Eastern date today. A day that has started is never
rewritten, so nothing published can change the battle people are already playing or its
leaderboard. (The one exception is a first load of today's day when no row for it exists yet,
which the owner does by hand.)

Two things write through the loader, both on the owner's machine: the nightly job
(`tools/nightly.sh`, the coming days) and the "Publish to live" button of a local admin copy
(`./run_admin.sh`, see `tools/admin_server.py`: scheduled levels, stat changes, featured levels
and looks, all starting tomorrow).

## GET /api/warbandle/admin/whoami

Tells the game whether to show the developer tabs (the game only asks when the address has
`?admin`). Those tabs only change data stored in that visitor's browser, so this is a courtesy
gate, not a way into anything. It must still be honest:

- Read the `Cf-Access-Jwt-Assertion` header. Verify the token's signature against the team's
  keys at `https://<team>.cloudflareaccess.com/cdn-cgi/access/certs`, and check its issuer and
  that its audience contains the application's AUD tag. The team domain and AUD come from
  environment variables (`ACCESS_TEAM_DOMAIN`, `ACCESS_AUD`).
- Valid: 200 `{"admin": true}`. Missing or invalid token, or either variable unset:
  403 `{"admin": false}`.
- `Cache-Control: no-store`.

The site owner creates the Cloudflare Access application for the path
`/api/warbandle/admin/*` and limits it to their own email. That step is theirs to do.

Once Access is on, a visitor who is not signed in never reaches this endpoint: Access answers
first with a redirect to its sign-in page on another origin, so the game's request simply fails.
The game treats anything other than a 200 with `{"admin": true}` as not admin. To sign in, the
owner opens `/api/warbandle/admin/whoami` directly in a tab once; after that the Access cookie
goes along with the game's own request.

## Tables (D1)

    CREATE TABLE warbandle_scores (
      board TEXT NOT NULL,
      rules TEXT NOT NULL,
      device_hash TEXT NOT NULL,
      name TEXT NOT NULL,
      attempts INTEGER NOT NULL,
      time_ms INTEGER NOT NULL,
      army TEXT NOT NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (board, rules, device_hash)
    );
    CREATE UNIQUE INDEX warbandle_scores_name
      ON warbandle_scores (board, rules, name COLLATE NOCASE);
    CREATE INDEX warbandle_scores_rank
      ON warbandle_scores (board, rules, attempts, time_ms);

    CREATE TABLE warbandle_days (
      date TEXT NOT NULL,
      rules TEXT NOT NULL,
      day TEXT NOT NULL,
      created_at TEXT NOT NULL,
      PRIMARY KEY (date, rules)
    );

    CREATE TABLE warbandle_config (
      start_date TEXT NOT NULL PRIMARY KEY,
      config TEXT NOT NULL,
      created_at TEXT NOT NULL
    );

    CREATE TABLE warbandle_names (
      date TEXT NOT NULL PRIMARY KEY,
      name TEXT NOT NULL,
      blurb TEXT NOT NULL,
      updated_at TEXT NOT NULL
    );

    CREATE TABLE warbandle_rate (
      ip_hash TEXT NOT NULL,
      day TEXT NOT NULL,
      n INTEGER NOT NULL,
      PRIMARY KEY (ip_hash, day)
    );

Removing a bad name is done by the owner with a D1 query; there is no delete endpoint.
