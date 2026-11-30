# Size-first web export template for Warbandle: a 2D game built entirely from UI nodes and
# custom drawing. Everything the game does not use is left out of the engine.
optimize = "size"
lto = "full"
debug_symbols = "no"
threads = "no"
# Deprecated functions stay in. With them removed, a release build silently ignores any call to
# one (no error), which made every animation loop forever until it was tracked down.
deprecated = "yes"

disable_3d = "yes"
disable_physics_2d = "yes"
disable_navigation_2d = "yes"
disable_xr = "yes"
minizip = "no"
brotli = "yes"  # the built-in font is stored as WOFF2, which needs Brotli to unpack
graphite = "no"
vulkan = "no"
openxr = "no"

# Modules: start from none and add back only what the game needs.
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"      # the game's code
module_regex_enabled = "yes"         # RegEx in the info panel
module_freetype_enabled = "yes"      # fonts
module_text_server_fb_enabled = "yes"  # simple text engine (Latin text only)
module_svg_enabled = "yes"           # built-in theme icons (arrows, checkboxes)
module_webp_enabled = "yes"          # imported textures are stored as WebP
