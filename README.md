# Warbandle

A daily auto battler, in the spirit of a daily word puzzle. Each day there is one enemy group
and a fixed amount of gold. Buy units, place them, press Start and watch the fight. The game
tracks how many attempts you needed and how fast your winning clear was.

Built with Godot 4 (made on 4.7.2) in GDScript. The whole interface is built in code, so there
are almost no scene files to merge.

## Quick start

You need [Godot 4.7 or newer](https://godotengine.org/download) (on a Mac: `brew install --cask godot`)
and python3, which Macs and most Linux systems already have.

    git clone https://github.com/msernoskie/warbandle.git
    cd warbandle
    ./run_debug.sh

`run_debug.sh` seeds the next 7 days of challenges (proving each one beatable, which takes a
minute), builds the browser version, serves it on your machine and opens it in a browser tab.
The tab opens with `?admin`, so the developer tabs (Scenarios and Units) are there. Press
Ctrl+C in the terminal to stop it.

| Command | What it does |
| --- | --- |
| `./run_debug.sh` | Seed 7 days, build, serve, open the browser. |
| `./run_debug.sh 14` | The same with 14 days. |
| `./run_debug.sh --desktop` | Seed the days and open the game as a desktop window. No browser build needed. |
| `PORT=8790 ./run_debug.sh` | Use another port if 8780 is taken. |

The browser build needs Godot's web export templates. If the script says the build failed,
open `godot/project.godot` in the Godot editor once and use Editor > Manage Export Templates >
Download and Install, then run the script again. `--desktop` works without them.

On Windows, run the script from Git Bash, or open `godot/project.godot` in the Godot editor
and press Play.

Seeding rewrites `godot/data/days.json`. Leave that file out of your commits unless you
changed the battle rules.

## Working on it with Claude

The repository has a `CLAUDE.md` that Claude Code reads on its own: the layout, the commands,
the rules the battle code must keep, and how to check a change. Start Claude Code in the
repository folder and ask for what you want. For a movement or targeting bug, press the Debug
button in the game (it copies the board to the clipboard), save that as a file, and give Claude
the path: `godot/tools/replay.gd` replays it exactly.

## Contributing

Make a branch, push it, and open a pull request against `main`.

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
| `godot/scripts/leaderboard.gd` | The Leaderboard tab. |
| `godot/scripts/scenario_editor.gd`, `unit_admin.gd`, `challenges.gd` | The scenario editor with its calendar, the unit stat editor, and the curated challenges tab. |
| `godot/scripts/store.gd` | Saved data: progress on this device, and the published data shipped with the game. |
| `godot/tests/balance.gd` | Calibrates 14 days and checks that fights are deterministic. |
| `godot/tools/generate.gd` | Generates coming days and proves each one beatable. |
| `godot/tools/replay.gd` | Replays a board exported with the in-game Debug button and reports what each unit did. |
| `run_debug.sh` | Seeds the coming days, builds the browser version, serves and opens it. |
| `tools/release.sh` | Generates the coming days and builds the browser version into `godot/export`. |

## Checks before you push

    cd godot
    godot --headless --import
    godot --headless -s tests/balance.gd

If you change the battle rules in `sim.gd`, raise `Sim.VERSION`. It is part of each challenge's
key, so saved gold and attempts reset instead of carrying over to a fight that now plays
differently.

## Things that are not done

- The shared leaderboard only works on a hosted copy with the API in `docs/server-api.md`. Local copies keep scores on the device.
- Nothing runs `tools/release.sh` on a schedule.
- Ability icons, the field guide and buttons are drawn in code.
