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
   are score rows.
6. The admin answer comes only from a verified Cloudflare Access token. There is no password,
   shared secret or query parameter that grants admin. If Access is not configured, the admin
   endpoint answers 403 for everyone.
7. Never store a raw IP address or the raw device id: store SHA-256 hashes (the IP hash salted
   with a secret binding).
8. Names are shown to other players. They are limited to letters and digits, so they cannot
   carry markup. Do not loosen that without also escaping on output.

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
| `board` | as above. If it is a date, it must be within one day of the server's UTC date (players are in different time zones). Older or future dates are rejected. |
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

## GET /api/warbandle/day?date=...&rules=...

The battle for one date. Days are generated and proven beatable ahead of time (that needs the
game's own battle code, so it happens off the site) and stored here, so a new day needs no new
build of the game and no deploy.

- `date`: `^\d{4}-\d{2}-\d{2}$`, and no later than the day after the server's UTC date, so
  future days cannot be read ahead. Otherwise 400.
- `rules`: `^-?[0-9]{1,20}$`. The rules this copy of the game plays by. A day proven under other
  rules is not returned, because its gold would be wrong.

Response 200: `{"day": {"name": "...", "blurb": "...", "gold": 10, "enemies": [{"t": "goblin",
"x": 5.5, "y": 2.5}], "terrain": [{"k": "wall", "c": 4, "r": 2}]}}`, the stored JSON as it is.
No row, or a stored row that cannot be read: 404 `{"error": "none"}`, and the game falls back to
the days in its own files or to generating one. Bad parameters: 400 `{"error": "date"}` or
`{"error": "rules"}`. Only the 200 may be cached (one minute); 404 and 400 are `no-store`.

There is no endpoint that writes days. They are loaded by the site owner's own tooling:
`tools/days_sql.py` in the game repo prints `INSERT OR REPLACE` statements for the table below,
and the site runs them against its database (for example `wrangler d1 execute --remote --file`).
The site's loader checks the file before running anything: every line must be a `-- ` comment or
exactly the statement shape `days_sql.py` prints, one per line. If that output format ever
changes, even in spacing or column order, the site's check has to change with it.
The nightly job on the owner's machine does this for the coming days.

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

    CREATE TABLE warbandle_rate (
      ip_hash TEXT NOT NULL,
      day TEXT NOT NULL,
      n INTEGER NOT NULL,
      PRIMARY KEY (ip_hash, day)
    );

Removing a bad name is done by the owner with a D1 query; there is no delete endpoint.
