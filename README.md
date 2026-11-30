# Warbandle

A daily auto battler, in the spirit of a daily word puzzle. Each day there is one enemy group
and a fixed amount of gold. Buy units, place them, press Start and watch the fight. The game
tracks how many attempts you needed and how fast your winning clear was.

Built with Godot 4 (made on 4.7.2) in GDScript. The whole interface is built in code, so there
are almost no scene files to merge.

## Run it

1. Install Godot 4.7 or newer.
2. Open `godot/project.godot` in the editor and press Play, or run `godot --path godot`.

The desktop project always shows the developer tabs (Scenarios and Units). In a browser build
they show when the address ends in `?admin`.

## Art

The game runs as it is with built-in pixel art. For the animated units, get the free Tiny
Swords packs and run `tools/install_art.sh`. The art is not in the repository because its
terms do not allow redistribution: see `godot/assets/CREDITS.md`.

## Where things are

| Path | What it holds |
| --- | --- |
| `godot/scripts/sim.gd` | The battle rules: units, stats, abilities, items, terrain, movement. Fixed step and seeded, so the same board always plays out the same way. |
| `godot/scripts/daily.gd` | Daily challenge generation from the date, and the search for a fair amount of gold. |
| `godot/scripts/play.gd`, `board.gd`, `unit_view.gd` | The play screen, the battlefield and the unit visuals. |
| `godot/scripts/book.gd` | The in-game field guide. |
| `godot/scripts/scenario_editor.gd`, `unit_admin.gd`, `challenges.gd` | The scenario editor with its calendar, the unit stat editor, and the curated challenges tab. |
| `godot/scripts/store.gd` | Saved data: progress on this device, and the published data shipped with the game. |
| `godot/tests/balance.gd` | Calibrates 14 days and checks that fights are deterministic. |
| `godot/tools/generate.gd` | Generates coming days and proves each one beatable. |
| `godot/tools/replay.gd` | Replays a board exported with the in-game Debug button and reports what each unit did. |
| `tools/release.sh` | Generates the coming days and builds the browser version into `godot/export`. |

## Checks before you push

    cd godot
    godot --headless --import
    godot --headless -s tests/balance.gd

If you change the battle rules in `sim.gd`, raise `Sim.VERSION`. It is part of each challenge's
key, so saved gold and attempts reset instead of carrying over to a fight that now plays
differently.

## Browser build

Install the Godot web export templates, then run `tools/release.sh`. Serve `godot/export` with
any static file server.

## Things that are not done

- The leaderboard is local to each device. There is no score server yet.
- Nothing runs `tools/release.sh` on a schedule.
- Ability icons, the field guide and buttons are drawn in code.
