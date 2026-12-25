# Art

The repository holds no third-party art. Units, ability icons and item icons are 8x8 pixel
art written out in `scripts/sprites.gd`, and the board draws its own grass, rocks and effects.

Optionally the game uses the "Tiny Swords" packs by Pixel Frog
(https://pixelfrog-assets.itch.io/tiny-swords) for animated units, rocks and effects. Those
packs are free to download and use in a game, but their terms do not allow redistributing
the files, so they are not committed here and `godot/assets/ts/` is ignored by git. Run
`tools/install_art.sh` to copy them in from your own download.

Do not commit anything under `godot/assets/ts/`, and do not add art to the repository unless
its licence allows redistribution (CC0 or similar). Say where it came from in this file.

# Sound credits

Everything under `audio/` comes from the "Ninja Adventure" asset pack by Pixel-boy and AAA
(https://pixel-boy.itch.io/ninja-adventure-asset-pack), which is CC0: free to use and share,
no credit required. Its licence is kept beside the files in `audio/LICENSE.txt`. Which file plays
for which event is listed in `scripts/sfx.gd`.
