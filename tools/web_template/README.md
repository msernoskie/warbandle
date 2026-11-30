# Slim web export template

The stock Godot web engine file (`index.wasm`) is about 39.5 MB. Cloudflare Worker static assets
allow 25 MiB per file, so the game is exported with a size-first engine build instead. Built with
the settings in `custom.py`, `index.wasm` comes out at about 22.6 MB.

## Build it

On Linux (or anywhere Godot's web build works), with `scons` installed:

    git clone --depth 1 --branch 4.7.2-stable https://github.com/godotengine/godot.git
    git clone --depth 1 https://github.com/emscripten-core/emsdk.git
    cd emsdk && ./emsdk install 4.0.11 && ./emsdk activate 4.0.11 && . ./emsdk_env.sh && cd ..
    cp tools/web_template/custom.py godot/custom.py
    cd godot && scons platform=web target=template_release

Use the Godot tag that matches the editor you export with, and the Emscripten version named in
that tag's `.github/workflows/web_builds.yml`. About 15 minutes on 4 cores. The result is
`godot/bin/godot.web.template_release.wasm32.nothreads.zip`.

## Use it

Save the zip as `godot/templates/web_nothreads_release.zip` (ignored by git) and set it as the
release custom template of the Web export preset, or pass its path in `export_presets.cfg` under
`custom_template/release`.

## What was left out, and what must stay

Left out: 3D, 2D physics and navigation, XR, and every module the game does not use.
Kept, each for a reason found by testing: Brotli (the built-in font is WOFF2), SVG (theme icons),
WebP (imported textures), RegEx, FreeType, the simple text server and GDScript.
Deprecated engine functions are kept. An earlier build left them out, and a release build then
ignores any call to one without an error: `SpriteFrames.set_animation_loop` did nothing, so every
animation looped forever. Prefer the current functions anyway (`set_animation_loop_mode`,
`Image.create_empty`).
