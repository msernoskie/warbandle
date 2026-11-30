#!/bin/sh
# Copies the optional Tiny Swords art into godot/assets/ts from your own downloads.
#
#   tools/install_art.sh [free-pack.zip] [older-pack.zip]
#
# The game runs without this: every unit has built-in pixel art. The Tiny Swords packs by
# Pixel Frog are free to download and use, but may not be redistributed, so they are not in
# this repository and godot/assets/ts is ignored by git. Get them from
# https://pixelfrog-assets.itch.io/tiny-swords and pass the zip files here. With no arguments
# the script looks in ~/Downloads. Either pack may be missing: whatever it would have supplied
# stays as pixel art.
#   "Tiny Swords (Free Pack).zip"   knights, effects, rocks, arrow
#   "Tiny Swords.zip" (Update 010)  goblins, dynamite, death skull
set -e
FREE="${1:-$HOME/Downloads/Tiny Swords (Free Pack).zip}"
OLD="${2:-$HOME/Downloads/Tiny Swords.zip}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/godot/assets/ts"
n=0

# take <zip> <path inside the zip> <path under assets/ts>
take() {
	[ -f "$1" ] || return 0
	mkdir -p "$(dirname "$OUT/$3")"
	if unzip -p "$1" "$2" > "$OUT/$3.tmp" 2>/dev/null && [ -s "$OUT/$3.tmp" ]; then
		mv "$OUT/$3.tmp" "$OUT/$3"
		n=$((n + 1))
	else
		rm -f "$OUT/$3.tmp"
		echo "not found in $(basename "$1"): $2"
	fi
}

[ -f "$FREE" ] || echo "skipping the free pack, no file at: $FREE"
[ -f "$OLD" ] || echo "skipping the older pack, no file at: $OLD"

F="Tiny Swords (Free Pack)"
for colour in Blue Black; do
	c=$(echo "$colour" | tr 'A-Z' 'a-z')
	U="$F/Units/$colour Units"
	take "$FREE" "$U/Warrior/Warrior_Idle.png" "warrior_$c/Idle.png"
	take "$FREE" "$U/Warrior/Warrior_Run.png" "warrior_$c/Run.png"
	take "$FREE" "$U/Warrior/Warrior_Attack1.png" "warrior_$c/Attack.png"
	take "$FREE" "$U/Lancer/Lancer_Idle.png" "lancer_$c/Idle.png"
	take "$FREE" "$U/Lancer/Lancer_Run.png" "lancer_$c/Run.png"
	take "$FREE" "$U/Lancer/Lancer_Right_Attack.png" "lancer_$c/Attack.png"
	take "$FREE" "$U/Lancer/Lancer_Right_Defence.png" "lancer_$c/Defence.png"
	take "$FREE" "$U/Archer/Archer_Idle.png" "archer_$c/Idle.png"
	take "$FREE" "$U/Archer/Archer_Run.png" "archer_$c/Run.png"
	take "$FREE" "$U/Archer/Archer_Shoot.png" "archer_$c/Shoot.png"
	take "$FREE" "$U/Monk/Idle.png" "monk_$c/Idle.png"
	take "$FREE" "$U/Monk/Run.png" "monk_$c/Run.png"
	take "$FREE" "$U/Monk/Heal.png" "monk_$c/Heal.png"
	take "$FREE" "$U/Pawn/Pawn_Idle Knife.png" "pawn_$c/Idle.png"
	take "$FREE" "$U/Pawn/Pawn_Run Knife.png" "pawn_$c/Run.png"
	take "$FREE" "$U/Pawn/Pawn_Interact Knife.png" "pawn_$c/Attack.png"
done
take "$FREE" "$F/Units/Blue Units/Archer/Arrow.png" "arrow.png"
take "$FREE" "$F/Units/Blue Units/Monk/Heal_Effect.png" "fx/heal.png"
take "$FREE" "$F/Particle FX/Dust_02.png" "fx/dust.png"
take "$FREE" "$F/Particle FX/Explosion_01.png" "fx/explosion.png"
take "$FREE" "$F/Particle FX/Fire_01.png" "fx/fire.png"
for i in 1 2 3 4; do
	take "$FREE" "$F/Terrain/Decorations/Rocks/Rock$i.png" "rocks/rock$i.png"
done

G="Tiny Swords (Update 010)/Factions"
for colour in Red Purple Yellow; do
	c=$(echo "$colour" | tr 'A-Z' 'a-z')
	take "$OLD" "$G/Goblins/Troops/Torch/$colour/Torch_$colour.png" "torch_$c.png"
	take "$OLD" "$G/Goblins/Troops/TNT/$colour/TNT_$colour.png" "tnt_$c.png"
done
take "$OLD" "$G/Goblins/Troops/TNT/Dynamite/Dynamite.png" "dynamite.png"
take "$OLD" "$G/Knights/Troops/Dead/Dead.png" "fx/dead.png"

echo "installed $n art files in $OUT"
echo "open the project in Godot once (or run: godot --headless --import) so it picks them up"
