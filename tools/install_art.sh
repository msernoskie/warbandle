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
#   "Tiny Swords (Free Pack).zip"   knights (blue, black, and yellow for 2-star units), effects,
#                                   rocks, arrow, water foam, and the UI: buttons, panels,
#                                   wooden frame, ribbons, coin, pointer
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
for colour in Blue Black Yellow; do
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
take "$FREE" "$F/Particle FX/Fire_03.png" "fx/fire3.png"
take "$FREE" "$F/Particle FX/Water Splash.png" "fx/splash.png"
for i in 1 2 3 4; do
	take "$FREE" "$F/Terrain/Decorations/Rocks/Rock$i.png" "rocks/rock$i.png"
done

take "$FREE" "$F/Terrain/Tileset/Water Foam.png" "water_foam.png"
for i in 1 2 3 4; do
	take "$FREE" "$F/Terrain/Decorations/Bushes/Bushe$i.png" "deco/bush$i.png"
	take "$FREE" "$F/Terrain/Resources/Wood/Trees/Tree$i.png" "deco/tree$i.png"
done
take "$FREE" "$F/Terrain/Resources/Wood/Trees/Stump 1.png" "deco/stump.png"
U="$F/UI Elements/UI Elements"
take "$FREE" "$U/Buttons/BigBlueButton_Regular.png" "ui/button_blue.png"
take "$FREE" "$U/Buttons/BigBlueButton_Pressed.png" "ui/button_blue_pressed.png"
take "$FREE" "$U/Buttons/BigRedButton_Regular.png" "ui/button_red.png"
take "$FREE" "$U/Buttons/BigRedButton_Pressed.png" "ui/button_red_pressed.png"
take "$FREE" "$U/Papers/RegularPaper.png" "ui/paper.png"
take "$FREE" "$U/Papers/SpecialPaper.png" "ui/paper_special.png"
take "$FREE" "$U/Banners/Banner.png" "ui/banner.png"
take "$FREE" "$U/Wood Table/WoodTable.png" "ui/wood.png"
take "$FREE" "$U/Ribbons/SmallRibbons.png" "ui/ribbons_small.png"
take "$FREE" "$U/Ribbons/BigRibbons.png" "ui/ribbons_big.png"
take "$FREE" "$U/Bars/BigBar_Base.png" "ui/bar_big.png"
take "$FREE" "$U/Bars/BigBar_Fill.png" "ui/bar_big_fill.png"
take "$FREE" "$U/Bars/SmallBar_Base.png" "ui/bar_small.png"
take "$FREE" "$U/Bars/SmallBar_Fill.png" "ui/bar_small_fill.png"
take "$FREE" "$U/Icons/Icon_03.png" "ui/coin.png"
take "$FREE" "$U/Icons/Icon_04.png" "items/meat.png"
take "$FREE" "$F/Terrain/Resources/Gold/Gold Stones/Gold Stone 3.png" "items/crystal.png"
# The mana orb comes from the paid Enemy Pack, if you have it: pass its zip as a third argument
# or keep it in ~/Downloads. Without it the mana potion keeps its pixel icon.
ENEMY="${3:-$HOME/Downloads/Tiny Swords (Enemy Pack).zip}"
take "$ENEMY" "Tiny Swords (Enemy Pack)/Enemy Pack/Hex Shaman/Hex Shaman_Projectile.png" "items/orb.png"
take "$FREE" "$U/Icons/Icon_07.png" "ui/arrow.png"
take "$FREE" "$U/Icons/Icon_01.png" "ui/hammer.png"
take "$FREE" "$U/Icons/Icon_06.png" "ui/shield.png"
take "$FREE" "$U/Icons/Icon_11.png" "ui/info.png"
take "$FREE" "$U/Icons/Icon_12.png" "ui/music.png"
take "$FREE" "$U/Icons/Icon_09.png" "ui/cross.png"
take "$FREE" "$U/Swords/Swords.png" "ui/swords.png"
take "$FREE" "$U/Cursors/Cursor_01.png" "ui/cursor.png"
take "$FREE" "$U/Cursors/Cursor_02.png" "ui/cursor_hand.png"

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
