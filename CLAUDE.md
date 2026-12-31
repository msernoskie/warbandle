# Warbandle: notes for Claude

Warbandle is a daily auto battler made with Godot 4 (GDScript). Each day has one enemy group
and a fixed amount of gold. The player buys and places units, presses Start and watches a
deterministic fight. Attempts and the winning clear time are recorded. It is a hobby game for
a small group of friends.

## Layout

The Godot project is in `godot/`. The whole interface is built in code: `main.tscn` only holds
the root node, so nearly every change is a `.gd` edit.

| File | Role |
| --- | --- |
| `scripts/sim.gd` (`Sim`) | Battle rules. Unit definitions (`BASE`), stats, abilities, items, effects (`EFFECTS_BASE`, `Sim.ev`), terrain, pathfinding, melee slots, `step()` and `run()`. |
| `scripts/daily.gd` (`Daily`) | Dates, `gen_day(date, salt)`, army cost, merge and split, gold calibration (`Daily.Calib`). |
| `scripts/store.gd` (autoload `Store`) | Saved data. Published data in `res://data/published.json`, bundled proven days in `res://data/days.json`, per-device data in `user://warband.json`. `is_admin()`. |
| `scripts/net.gd` (autoload `Net`) | Shared leaderboard and admin check against the hosting site's API. Inactive on desktop and localhost. |
| `scripts/play.gd` (`Play`) | The play screen: unit and item cards, Start, the controls, results, debug export. |
| `scripts/info_card.gd` (`InfoCard`) | The small card with a unit's or an item's stats and ability. It comes up beside whatever the pointer rests on for half a second, over the screen and outside the layout. |
| `scripts/board.gd` | The battlefield: drawing, clicks and drags, battle playback from sim events. |
| `scripts/unit_view.gd` | One unit on the board: sprite, bars, item badge, hit and death tweens. |
| `scripts/sprites.gd` (`Sprites`) | Built-in 8x8 pixel art and the optional Tiny Swords sheets (`SKINS`, `FX`). |
| `scripts/ts_ui.gd` (`TsUi`) | The optional Tiny Swords interface art: buttons, panels, wooden frame, ribbon, coin, pointer. `TsUi.on()` is false without it. |
| `scripts/book.gd` | The collapsible field guide on the right. |
| `scripts/leaderboard.gd` | The Leaderboard tab: a day's clears, with a calendar to pick the day. |
| `scripts/date_picker.gd` | The day picker (calendar) used in the header and the Leaderboard tab. |
| `scripts/scenario_editor.gd`, `unit_admin.gd`, `challenges.gd` | Developer tabs and the curated challenges tab. |
| `scripts/ui.gd` (`UI`) | Colours, the theme and small widget helpers. Use these instead of styling by hand. |
| `tests/balance.gd` | Calibrates 14 days and checks determinism. |
| `tools/generate.gd` | Generates coming days into `data/days.json`, each with a winning proof army. |
| `tools/replay.gd` | Replays a Debug export and reports each unit's movement and first attack. |
| `../tools/admin_server.py`, `../run_admin.sh` | Local admin copy with a "Publish to live" button: checks the working copy and loads the hosting site's database. |

## Commands

Run these from `godot/`. `godot` must be Godot 4.7 or newer.

    godot --headless --import                      # after adding or renaming files
    godot --headless -s tests/balance.gd           # takes a minute or two; must end with "determinism mismatches: 0"
    godot --path .                                 # run the desktop game
    godot --headless -s tools/replay.gd -- --file=/path/to/debug.json [--trace]

From the repository root, `./run_debug.sh` seeds the next 7 days, builds the browser version,
serves it on localhost and opens it. `./run_debug.sh --desktop` skips the browser build.

To see a change, capture frames and read them:

    godot --path . --write-movie /tmp/frames/f.png --fixed-fps 10 --quit-after 70 -- --demo --terrain

Flags after `--` (see the end of `main.gd`): `--demo`, `--terrain`, `--merge`, `--units`,
`--units2`, `--scenarios`, `--book=<page>`, `--longhint`, `--print-debug`.

## Rules to keep

- **The sim must stay deterministic.** Fixed step (`Sim.DT`), a seeded `RandomNumberGenerator`,
  and only `+ - * /` and `sqrt` on floats. No `randf()`, no time, no frame delta, no trig in
  `sim.gd`. Iterate arrays, not dictionaries, where order affects the result. The same board
  must play out the same on every machine, because the leaderboard depends on it.
- **Raise `Sim.VERSION` when battle rules change** (stats, movement, targeting, abilities). It
  is part of each challenge's key, so saved gold and attempts reset. Then rerun
  `tests/balance.gd`, and regenerate `data/days.json` with `tools/generate.gd`.
- **Sim and view stay separate.** `sim.gd` knows nothing about nodes. The board reads
  `sim.units` and `sim.events` and animates from them.
- **Tunable numbers go in the tables** (`BASE`, `EFFECTS_BASE`) so the Units tab can edit them,
  not as constants buried in `step()`.
- **No third-party art in the repository.** `godot/assets/ts/` is ignored by git and filled by
  `tools/install_art.sh`. Everything must still work when it is empty: `Sprites.skin_of`
  returns `""` and `Sprites.fx_ok(anim)` returns false, and callers fall back to pixel art or
  drawn shapes. Only commit art whose licence allows redistribution, and credit it in
  `godot/assets/CREDITS.md`.
- **No secrets or credentials in the code.** There is no password anywhere. The developer tabs
  show on desktop always, on a local browser copy with `?admin`, and on the hosted game only
  when its server confirms an admin sign-in (`Store.is_admin`). They only change data on that
  device.
- **The server trusts nothing the game sends.** `scripts/net.gd` is the only code that talks to
  it, and `docs/server-api.md` is the contract. Change both together, and test with
  `tools/mock_api.py` and `?server` on localhost.
- **A level carries its own stats.** A day or featured level from the site's database has the
  unit stat changes it was proven under (`units`, `effects`). Apply them with `Store.apply_day`
  before playing it and use `Store.key_for` for its leaderboard key, not `Daily.key_of` alone.
- **The hosted game's date comes from the site** (midnight Eastern for everyone): use
  `Daily.today()`, never the system date directly. Nothing published may change a day that has
  started.
- GDScript is typed where practical and indented with tabs.
- Work on a branch and open a pull request. Do not push to `main`.

## Verifying a change

1. `godot --headless --import` and check for parse errors.
2. `godot --headless -s tests/balance.gd` if anything in `sim.gd` or `daily.gd` changed.
3. Capture frames for anything visible and look at them, once with the art installed and,
   if the change touches drawing, once with `godot/assets/ts` moved aside.
4. For movement or targeting bugs, press Debug in the game, save the JSON it copies, and run
   `tools/replay.gd` on it before and after the fix.

## Known gaps

- The shared leaderboard only exists on the hosted game. Local and desktop copies keep scores on
  the device.
- Day generation on a schedule and publishing to a live site are the site owner's own setup
  (`tools/days_sql.py`, `tools/admin_server.py`); a fresh clone has neither.
- "Suggest gold" in the scenario editor is slow (about 10 seconds).
- Bomb squad days calibrate to very low gold (3 to 5) because bombers are fragile.
