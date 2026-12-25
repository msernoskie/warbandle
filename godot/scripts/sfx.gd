extends Node
## Sound effects and music (autoload "Sfx"). Every sound is named for what happens in the game,
## not for its file, so a sound can be swapped here without touching the callers:
##
##     Sfx.play("hit")        Sfx.music("battle")
##
## The files are from the Ninja Adventure asset pack by Pixel-boy and AAA, which is CC0 (see
## assets/audio/LICENSE.txt). A missing file is simply silent.
##
## The player's volume and whether sound is muted are kept in the profile.

const DIR := "res://assets/audio/"
## Several files for one name: one is picked at random each time.
const SOUNDS := {
	"pick": ["sfx/Menu1.wav"],
	"place": ["sfx/Menu3.wav"],
	"give": ["sfx/Bonus.wav"],
	"sell": ["sfx/Coin.wav"],
	"merge": ["sfx/PowerUp1.wav"],
	"split": ["sfx/Menu5.wav"],
	"error": ["sfx/Cancel.wav"],
	"start": ["sfx/Accept.wav"],
	"hit": ["sfx/Hit1.wav", "sfx/Hit2.wav", "sfx/Hit3.wav", "sfx/Hit4.wav"],
	"die": ["sfx/Kill.wav"],
	"cast": ["sfx/Magic1.wav"],
	"buff": ["sfx/PowerUp2.wav"],
	"heal": ["sfx/Magic2.wav"],
	"boom": ["sfx/Explosion.wav", "sfx/Explosion2.wav", "sfx/Explosion3.wav"],
	"fizz": ["sfx/MiniImpact.wav"],
	"fuse": ["sfx/Alert.wav"],
	"win": ["sfx/Success1.wav"],
	"lose": ["sfx/GameOver.wav"],
}
const MUSIC := {"setup": "music/Village.wav", "battle": "music/Fight.wav"}
## The least time, in seconds, between two plays of the same sound. A battle can land a dozen
## hits in one frame; played all at once they are only noise.
const GAP := {"hit": 0.07, "die": 0.09, "boom": 0.12, "cast": 0.12, "fizz": 0.12, "heal": 0.2, "pick": 0.03}
## How loud each sound is beside the others, in decibels.
const TRIM := {"hit": -6.0, "die": -3.0, "pick": -4.0, "place": -4.0, "fizz": -6.0}
const SFX_DB := -8.0
const MUSIC_DB := -17.0
## Where the slider stands until the player moves it.
const DEFAULT := 0.5

var _streams := {}
var _last := {}
var _pool: Array = []
var _music: AudioStreamPlayer
var _track := ""
## The volume the player chose, above 0 and up to 1, and whether sound is muted. Muting keeps
## the volume, so that unmuting brings it back.
var volume := DEFAULT
var muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	volume = clampf(float(Store.data.profile.get("volume", DEFAULT)), 0.0, 1.0)
	if volume <= 0.0:
		volume = DEFAULT
	# "sound" is the older three-way choice; its last value meant everything off.
	muted = bool(Store.data.profile.get("muted", int(Store.data.profile.get("sound", 0)) == 2))
	for k in SOUNDS:
		var list: Array = []
		for f in SOUNDS[k]:
			if ResourceLoader.exists(DIR + f):
				list.append(load(DIR + f))
		_streams[k] = list
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)
	_apply()


func play(sound: String) -> void:
	if level() <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var list: Array = _streams.get(sound, [])
	if list.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -10.0)) < float(GAP.get(sound, 0.0)):
		return
	_last[sound] = now
	for p: AudioStreamPlayer in _pool:
		if not p.playing:
			p.stream = list[randi() % list.size()]
			p.volume_db = SFX_DB + float(TRIM.get(sound, 0.0)) + _gain_db()
			p.pitch_scale = randf_range(0.94, 1.06) if sound == "hit" else 1.0
			p.play()
			return


## Play a track on a loop. Asking for the track that is already playing changes nothing.
func music(track: String) -> void:
	_track = track
	if level() <= 0.0 or DisplayServer.get_name() == "headless":
		_music.stop()
		return
	var f := DIR + str(MUSIC.get(track, ""))
	if not MUSIC.has(track) or not ResourceLoader.exists(f):
		_music.stop()
		return
	var s: AudioStream = load(f)
	if s == null:
		_music.stop()
		return
	if _music.stream == s and _music.playing:
		return
	# Looping is set on the stream itself. No stream class is named here: the slim web engine
	# leaves out formats it does not need, and a class that is not there would stop this whole
	# script from loading.
	if "loop" in s:
		s.set("loop", true)
	elif "loop_mode" in s:
		s.set("loop_mode", 1)
	_music.stream = s
	_music.play()


## What the slider shows: nothing while muted, else the chosen volume.
func level() -> float:
	return 0.0 if muted else volume


## The slider's place as decibels added to every sound. The ear hears loudness in ratios, so the
## slider is squared: each step down sounds like a step. Half way is 6 dB under the sounds' own
## levels and the top is 6 dB over.
func _gain_db() -> float:
	var l := level()
	return linear_to_db(maxf(l * l * 2.0, 0.00001))


## The level goes onto each player itself, the playing music included, and at nothing the music
## stops: a browser does not reliably pass a bus's volume on to sounds that are already playing.
func _apply() -> void:
	_music.volume_db = MUSIC_DB + _gain_db()
	if level() <= 0.0:
		for p: AudioStreamPlayer in _pool:
			p.stop()
	music(_track)


## Set by the slider. Dragged to nothing it mutes, and the level from before is kept for the
## note to bring back.
func set_volume(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if v <= 0.0:
		muted = true
	else:
		volume = v
		muted = false
	_save()
	_apply()


func set_muted(on: bool) -> void:
	muted = on
	if not muted and volume <= 0.0:
		volume = DEFAULT
	_save()
	_apply()


func _save() -> void:
	Store.data.profile["volume"] = volume
	Store.data.profile["muted"] = muted
	Store.save()
