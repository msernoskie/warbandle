class_name Sim
extends RefCounted
## Deterministic battle simulation. No rendering and no randomness:
## the same army against the same enemies always plays out the same way.

## Bump when battle rules change, so saved gold and attempts for the old rules are not reused.
const VERSION := 27
const DT := 0.05
const MAXT := 45.0
const COLS := 10
const ROWS := 6
const ZONE := 4
const PLAYER_TYPES := ["tank", "fighter", "archer", "mage"]
const FOE_TYPES := ["goblin", "slinger", "wolf", "brute", "warlord"]

## Editable stats: key, label, spin step, spin max.
const STATS := [
	["cost", "Cost", 1.0, 20.0],
	["hp", "Health", 5.0, 9000.0],
	["atk", "Attack", 1.0, 900.0],
	["aspd", "Attack speed", 0.05, 5.0],
	["def", "Defence", 1.0, 400.0],
	["mr", "Magic resist", 1.0, 400.0],
	["mana", "Mana", 5.0, 400.0],
	["mgen", "Mana / sec", 1.0, 100.0],
	["range", "Range", 0.1, 9.0],
	["speed", "Move speed", 0.05, 5.0],
	["slots", "Melee slots", 1.0, 8.0],
]

const BASE := {
	"tank": {"name": "Tank", "cost": 4.0, "hp": 300.0, "atk": 9.0, "aspd": 1.0, "def": 40.0, "mr": 20.0, "mana": 80.0, "mgen": 0.0, "range": 0.0, "speed": 1.2, "slots": 8.0,
		"r": 0.36, "taunt": 1.5, "hold": true, "about": "Soaks damage. Nearby enemies attack it first. Tanks standing together hold their line; a lone tank advances.",
		"ability": "Shield Wall", "ability_text": "Gains a shield worth 35% of max health for 4 seconds."},
	"fighter": {"name": "Fighter", "cost": 3.0, "hp": 140.0, "atk": 20.0, "aspd": 1.4, "def": 15.0, "mr": 10.0, "mana": 50.0, "mgen": 0.0, "range": 0.0, "speed": 1.6, "slots": 8.0,
		"r": 0.32, "about": "Front-line damage dealer.",
		"ability": "Whirlwind", "ability_text": "Spins for 3 seconds, hitting every enemy within 1.4 squares for 70% attack twice a second. No normal attacks while spinning."},
	"archer": {"name": "Archer", "cost": 3.0, "hp": 65.0, "atk": 17.0, "aspd": 1.0, "def": 5.0, "mr": 5.0, "mana": 60.0, "mgen": 10.0, "range": 4.2, "speed": 1.2, "slots": 8.0,
		"r": 0.28, "proj": 9.0, "about": "Long range, one target at a time.",
		"ability": "Volley", "ability_text": "Fires at the three nearest enemies for 130% attack each."},
	"mage": {"name": "Mage", "cost": 5.0, "hp": 55.0, "atk": 14.0, "aspd": 0.7, "def": 0.0, "mr": 25.0, "mana": 70.0, "mgen": 14.0, "range": 3.6, "speed": 1.1, "slots": 8.0,
		"r": 0.28, "proj": 7.0, "magic": true, "element": "arcane", "about": "Arcane bolts that ignore defence.",
		"ability": "Meteor", "ability_text": "300% attack as magic damage to everything within 1.5 squares of the target."},
	"goblin": {"name": "Goblin", "cost": 0.0, "hp": 90.0, "atk": 10.0, "aspd": 1.1, "def": 0.0, "mr": 0.0, "mana": 40.0, "mgen": 0.0, "range": 0.0, "speed": 1.7, "slots": 8.0,
		"r": 0.26, "about": "Weak and quick. Dangerous in numbers.",
		"ability": "Frenzy", "ability_text": "Attacks 60% faster for 3 seconds."},
	"slinger": {"name": "Bomber", "cost": 0.0, "hp": 40.0, "atk": 70.0, "aspd": 1.0, "def": 0.0, "mr": 0.0, "mana": 0.0, "mgen": 0.0, "range": 0.0, "speed": 1.6, "slots": 8.0,
		"r": 0.26, "bomber": true, "fuse": 1.5, "blast": 1.5, "about": "Runs at your units, stops and lights a fuse. Kill it before it blows.",
		"ability": "Short Fuse", "ability_text": "1.5 seconds after reaching a target it explodes, dealing its attack to your units within 1.5 squares and a share of it to its own side. Killed first, it does nothing."},
	"wolf": {"name": "Cutthroat", "cost": 0.0, "hp": 130.0, "atk": 16.0, "aspd": 1.4, "def": 5.0, "mr": 0.0, "mana": 50.0, "mgen": 0.0, "range": 0.0, "speed": 2.6, "slots": 8.0,
		"r": 0.30, "hunter": true, "about": "Fast. Slips past the front line to stab archers and mages.",
		"ability": "Ambush", "ability_text": "Leaps onto the weakest enemy within 5 squares for 200% attack."},
	"brute": {"name": "Brute", "cost": 0.0, "hp": 750.0, "atk": 36.0, "aspd": 0.6, "def": 30.0, "mr": 10.0, "mana": 80.0, "mgen": 0.0, "range": 0.0, "speed": 0.95, "slots": 8.0,
		"r": 0.42, "about": "Slow, tough, hits very hard.",
		"ability": "Ground Slam", "ability_text": "120% attack to every enemy within 1.4 squares and a 0.8 second stun."},
	"warlord": {"name": "Warlord", "cost": 0.0, "hp": 2600.0, "atk": 60.0, "aspd": 0.65, "def": 40.0, "mr": 30.0, "mana": 100.0, "mgen": 0.0, "range": 0.0, "speed": 0.85, "slots": 8.0,
		"r": 0.60, "cleave": 1.1, "about": "Huge. Each swing also hits everyone beside its target.",
		"ability": "War Cry", "ability_text": "Heals 15% of max health and gives all allies +30% attack for 5 seconds."},
}

## Terrain kinds. "move" stops units walking through the square, "shot" stops arrows, stones and spells.
const TERRAIN := {
	"chasm": {"name": "Deep water", "move": true, "shot": false, "color": Color("47abaa"), "about": "Units cannot cross it. Arrows, dynamite and spells fly over."},
	"barrier": {"name": "Magic barrier", "move": false, "shot": true, "color": Color("8d6be8"), "about": "Units walk through it. Arrows, dynamite and spells are stopped."},
	"wall": {"name": "Rocks", "move": true, "shot": true, "color": Color("6b6676"), "about": "Blocks units and stops arrows, dynamite and spells."},
}

## Items a unit can carry, one each. Their numbers live in EFFECTS so they can be tuned in the admin page.
const ITEMS := {
	"mana": {"name": "Mana potion"},
	"health": {"name": "Health potion"},
	"fire": {"name": "Fire augment"},
	"ice": {"name": "Ice augment"},
}

## Every buff, debuff and item effect with the numbers behind it. All editable in the Units admin tab.
const EFFECTS_BASE := {
	"burn": {"name": "Burn", "kind": "Debuff", "from": "Fire augment", "p": {"pct": 1.0, "secs": 5.0, "detonate": 2.5}},
	"chill": {"name": "Chilled", "kind": "Debuff", "from": "Ice augment", "p": {"pct": 30.0, "secs": 4.0}},
	"bomb": {"name": "Bomber blast", "kind": "Rule", "from": "Bomber: Short Fuse", "p": {"friendly": 30.0}},
	"stun": {"name": "Stun", "kind": "Debuff", "from": "Brute: Ground Slam", "p": {"secs": 0.8}},
	"haste": {"name": "Frenzy", "kind": "Buff", "from": "Goblin ability", "p": {"pct": 60.0, "secs": 3.0}},
	"rage": {"name": "War Cry", "kind": "Buff", "from": "Warlord ability", "p": {"pct": 30.0, "secs": 5.0, "heal": 15.0}},
	"shield": {"name": "Shield Wall", "kind": "Buff", "from": "Tank ability", "p": {"pct": 35.0, "secs": 4.0}},
	"managain": {"name": "Mana from fighting", "kind": "Rule", "from": "All units", "p": {"melee_hit": 7.0, "melee_taken": 2.0, "ranged_hit": 4.0}},
	"aim": {"name": "Targeting", "kind": "Rule", "from": "Your units and ranged units", "p": {"row": 1.0, "unstick": 1.5}},
	"whirl": {"name": "Whirlwind", "kind": "Ability", "from": "Fighter ability", "p": {"pct": 70.0, "secs": 3.0, "every": 0.5, "radius": 1.4}},
	"mana": {"name": "Mana potion", "kind": "Item", "from": "Item shop", "p": {"cost": 2.0, "bonus": 10.0, "secs": 6.0}},
	"health": {"name": "Health potion", "kind": "Item", "from": "Item shop", "p": {"cost": 2.0, "regen": 25.0, "secs": 4.0}},
	"fire": {"name": "Fire augment", "kind": "Item", "from": "Item shop", "p": {"cost": 3.0}},
	"ice": {"name": "Ice augment", "kind": "Item", "from": "Item shop", "p": {"cost": 3.0}},
}
## What each number means, per effect, for the admin table.
const PARAM_LABELS := {
	"burn": {"pct": "% of max health a second", "secs": "Seconds", "detonate": "Burning bomber explodes after (s)"},
	"chill": {"pct": "% slower movement and attacks", "secs": "Seconds"},
	"bomb": {"friendly": "% of the blast its own side takes"},
	"stun": {"secs": "Seconds"},
	"haste": {"pct": "% faster attacks", "secs": "Seconds"},
	"rage": {"pct": "% more attack", "secs": "Seconds", "heal": "Heals % of max health"},
	"shield": {"pct": "Shield, % of max health", "secs": "Seconds"},
	"managain": {"melee_hit": "Melee: mana per basic attack", "melee_taken": "Melee: mana each time it is hit", "ranged_hit": "Ranged: mana per basic attack"},
	"aim": {"row": "An enemy in the same row counts as this many squares closer", "unstick": "Ranged: seconds boxed in before routing round allies"},
	"whirl": {"pct": "% of attack per hit", "secs": "Seconds spinning", "every": "Seconds between hits", "radius": "Reach in squares"},
	"mana": {"cost": "Gold", "bonus": "Extra mana a second", "secs": "Seconds"},
	"health": {"cost": "Gold", "regen": "Health a second", "secs": "Seconds"},
	"fire": {"cost": "Gold"},
	"ice": {"cost": "Gold"},
}

static var effects: Dictionary = EFFECTS_BASE.duplicate(true)


## How a unit type fills its mana, in words. Melee units earn it by fighting: a flat amount for each
## basic attack and each hit taken. Ranged units gain it over time, plus a little for each basic attack.
static func mana_note(type: String) -> String:
	var d: Dictionary = defs[type]
	if float(d.get("mana", 0.0)) <= 0.0:
		return "no mana"
	var parts: Array = []
	if float(d.mgen) > 0.0:
		parts.append("%s a second" % _n(float(d.mgen)))
	if float(d.range) > 0.0:
		parts.append("+%s per attack" % _n(ev("managain", "ranged_hit")))
	else:
		parts.append("+%s per attack" % _n(ev("managain", "melee_hit")))
		parts.append("+%s when hit" % _n(ev("managain", "melee_taken")))
	return ", ".join(parts)


## One number of one effect, for example ev("burn", "secs").
static func ev(effect: String, param: String) -> float:
	return float(effects[effect].p[param])


static func apply_effects(o: Dictionary) -> void:
	effects = EFFECTS_BASE.duplicate(true)
	for e in o:
		if not effects.has(e):
			continue
		for p in o[e]:
			if effects[e].p.has(p):
				effects[e].p[p] = float(o[e][p])


static func item_cost(k: String) -> int:
	return int(ev(k, "cost")) if ITEMS.has(k) else 0


static func _n(v: float) -> String:
	return str(int(round(v))) if is_equal_approx(v, round(v)) else str(snappedf(v, 0.1))


static func item_about(k: String) -> String:
	match k:
		"mana":
			return "+%s mana a second for the first %s seconds." % [_n(ev("mana", "bonus")), _n(ev("mana", "secs"))]
		"health":
			return "At half health, heals %s a second for %s seconds." % [_n(ev("health", "regen")), _n(ev("health", "secs"))]
		"fire":
			return "Attacks and abilities set enemies burning: %s%% of max health a second for %s seconds." % [_n(ev("burn", "pct")), _n(ev("burn", "secs"))]
		"ice":
			return "Attacks and abilities chill enemies: %s%% slower movement and attacks for %s seconds." % [_n(ev("chill", "pct")), _n(ev("chill", "secs"))]
	return ""


static var defs: Dictionary = BASE.duplicate(true)

## What a unit's damage stat is. Every unit has one damage number ("atk" in the tables). For most
## it is attack damage (AD): physical, cut by the target's defence. For a unit marked "magic" it is
## magic damage (MD): cut by magic resist instead, and its bolts and spells are what the word
## "magic" means everywhere else (magic barriers, magic resist). Either kind takes on fire or ice
## when the unit carries that augment. Returns "MD" or "AD".
static func dmg_tag(type: String) -> String:
	return "MD" if bool(defs[type].get("magic", false)) else "AD"


## The ability in real numbers for a unit at 1 star (m = 1) or 2 stars (m = 3). Damage is before defence or magic resist.
static func ability_desc(type: String, m: float) -> String:
	var d: Dictionary = defs[type]
	var a := star_stat(type, "atk", 2 if m > 1.0 else 1)
	var hp := star_stat(type, "hp", 2 if m > 1.0 else 1)
	match type:
		"tank":
			return "Gains a %d point shield (%s%% of max health) for %s seconds." % [int(round(hp * ev("shield", "pct") / 100.0)), _n(ev("shield", "pct")), _n(ev("shield", "secs"))]
		"fighter":
			return "Spins %s seconds, hitting enemies within %s squares for %d physical damage (%s%% AD) every %ss." % [_n(ev("whirl", "secs")), _n(ev("whirl", "radius")), int(round(a * ev("whirl", "pct") / 100.0)), _n(ev("whirl", "pct")), _n(ev("whirl", "every"))]
		"archer":
			return "Fires at the three nearest enemies for %d physical damage each (130%% AD)." % int(round(a * 1.3))
		"mage":
			return "%d magic damage (300%% MD) to everything within 1.5 squares of the target." % int(round(a * 3.0))
		"goblin":
			return "Attacks %s%% faster for %s seconds." % [_n(ev("haste", "pct")), _n(ev("haste", "secs"))]
		"slinger":
			return "%s seconds after reaching a target it explodes for %d physical damage to your units within %s squares, and %s%% of that to its own side. Once lit it stands still. Killed first, it does nothing. Set on fire, it goes off after %s seconds of burning." % [_n(float(d.get("fuse", 1.5))), int(round(a)), _n(float(d.get("blast", 1.5))), _n(ev("bomb", "friendly")), _n(ev("burn", "detonate"))]
		"wolf":
			return "Leaps onto the weakest enemy within 5 squares for %d physical damage (200%% AD)." % int(round(a * 2.0))
		"brute":
			return "%d physical damage (120%% AD) to every enemy within 1.4 squares and a %s second stun." % [int(round(a * 1.2)), _n(ev("stun", "secs"))]
		"warlord":
			return "Heals %d health (%s%% of max) and gives all allies +%s%% attack for %s seconds." % [int(round(hp * ev("rage", "heal") / 100.0)), _n(ev("rage", "heal")), _n(ev("rage", "pct")), _n(ev("rage", "secs"))]
	return str(d.ability_text)


## One stat of a unit at 1 star or 2 stars. A 2-star unit has triple health, attack and cost
## unless that stat has been set by hand for its 2-star version in the admin tab.
static func star_stat(type: String, key: String, star: int) -> float:
	var d: Dictionary = defs[type]
	var base := float(d.get(key, 0.0))
	if star != 2:
		return base
	var s2 = d.get("star2")
	if s2 is Dictionary and s2.has(key):
		return float(s2[key])
	return base * 3.0 if (key == "hp" or key == "atk" or key == "cost") else base


static func apply_overrides(o: Dictionary) -> void:
	defs = BASE.duplicate(true)
	for t in o:
		if not defs.has(t):
			continue
		for row in STATS:
			if o[t].has(row[0]):
				defs[t][row[0]] = float(o[t][row[0]])
		# Stats set by hand for the 2-star version of this unit.
		if o[t].get("star2") is Dictionary:
			var s2 := {}
			for row in STATS:
				if o[t].star2.has(row[0]):
					s2[row[0]] = float(o[t].star2[row[0]])
			defs[t]["star2"] = s2


class U:
	var id: int
	var type: String
	var team: int
	var star: int = 1
	var x: float
	var y: float
	var r: float
	var hp: float
	var mhp: float
	var atk: float
	var aspd: float
	var defn: float
	var mr: float
	var maxmana: float
	var mgen: float
	var mana: float = 0.0
	var rng: float
	var spd: float
	var proj: float
	var taunt: float
	var cleave: float
	var magic: bool
	var hunter: bool
	var cd: float
	var stun: int = 0
	var shield: float = 0.0
	var shield_t: int = 0
	var haste_t: int = 0
	var rage_t: int = 0
	## Ranged units: where and when this unit last made a full square of progress, and until which tick
	## it is routing round its own side.
	var anchor_x: float = 0.0
	var anchor_y: float = 0.0
	var anchor_t: int = 0
	var detour_t: int = 0
	## Whirlwind: the tick the spin ends, and the tick of its next hit.
	var whirl_t: int = 0
	var whirl_next: int = 0
	var item: String = ""
	var item_used: bool = false
	var boost_t: int = 0
	var regen_t: int = 0
	## How many melee attackers fit around this unit, and which enemy this unit is in melee with (-1: none).
	var slots: int = 4
	var eng: int = -1
	## Which slot of that enemy this unit holds, who holds each of this unit's own slots, and which are open.
	var slot: int = -1
	var claim := PackedInt32Array()
	var open := PackedByteArray()
	var free_n: int = 0
	## Tanks hold their square while enemies are about, so a formation keeps its shape.
	var hold: bool = false
	var near_t: int = 0
	var act_t: int = 0
	## Bombers: seconds of fuse, blast radius, and the tick the lit fuse runs out (-1: not lit).
	var bomber: bool = false
	var fuse: float = 1.5
	var blast: float = 1.5
	var fuse_t: int = -1
	## Element carried by this unit's damage (0 none, 1 fire, 2 ice). Until which tick it is burning, since when
	## without a break, and until which tick it is chilled.
	var elem: int = 0
	var chill_t: int = 0
	var burn_t: int = 0
	var burn_since: int = -1
	## For drawing only: the last tick this unit actually walked, and which way it faces.
	var walk: int = -99
	## Which way round an obstacle this unit last went (index into SLIDE, 0 for straight ahead).
	var sl: int = 0
	var face_left: bool = false
	var dead: int = -1


class Shot:
	var x: float
	var y: float
	var tg: U
	var tx: float
	var ty: float
	var team: int
	var dmg: float
	var aoe: float = 0.0
	var sp: float
	var magic: bool = false
	var stun: int = 0
	var elem: int = 0
	var c0: int = -1
	var done: bool = false


## Directions to try when walking, as cos and sin of 0, 45, 90, -45 and -90 degrees off the straight line.
## Where attackers stand around a unit: its four sides first, then the diagonals.
const DX8 := [1.0, -1.0, 0.0, 0.0, -0.70710678, -0.70710678, 0.70710678, 0.70710678]
const DY8 := [0.0, 0.0, 1.0, -1.0, 0.70710678, -0.70710678, 0.70710678, -0.70710678]
## The attacker size a slot is measured for when checking whether it is blocked.
const SLOT_R := 0.3
const HOLD_TICKS := 80
const STEPS := [[1, 0], [-1, 0], [0, 1], [0, -1]]
const SLIDE := [[1.0, 0.0], [0.70710678, 0.70710678], [0.0, 1.0], [0.70710678, -0.70710678], [0.0, -1.0]]

var units: Array = []
var shots: Array = []
var events: Array = []
var record := false
var tick := 0
var result := ""
var foes_left := 0
var has_terrain := false
var no_walk := PackedByteArray()
var no_shot := PackedByteArray()
var _fields := {}
## Per tick: squares holding a standing unit of each team, and walking distances worked out this tick.
var _dyn := {}
var _occ0 := PackedByteArray()
var _occ1 := PackedByteArray()


static func make(army: Array, enemies: Array, rec: bool, terrain: Array = []) -> Sim:
	var s := Sim.new()
	s.record = rec
	s._set_terrain(terrain)
	for p in army:
		s._add(str(p.t), 0, float(p.c) + 0.5, float(p.r) + 0.5, 3.0 if int(p.get("s", 1)) == 2 else 1.0)
		var it := str(p.get("i", ""))
		if ITEMS.has(it):
			var u: U = s.units[s.units.size() - 1]
			u.item = it
			if it == "mana":
				u.boost_t = int(ev("mana", "secs") / DT)
			elif it == "fire":
				u.elem = 1
			elif it == "ice":
				u.elem = 2
	for e in enemies:
		s._add(str(e.t), 1, float(e.x), float(e.y), 1.0)
	return s


func _set_terrain(terrain: Array) -> void:
	no_walk.resize(COLS * ROWS)
	no_walk.fill(0)
	no_shot.resize(COLS * ROWS)
	no_shot.fill(0)
	for t in terrain:
		var k := int(t.c) * ROWS + int(t.r)
		if k < 0 or k >= COLS * ROWS or not TERRAIN.has(t.k):
			continue
		if TERRAIN[t.k].move:
			no_walk[k] = 1
		if TERRAIN[t.k].shot:
			no_shot[k] = 1
		has_terrain = true


static func cell_of(x: float, y: float) -> int:
	return clampi(int(x), 0, COLS - 1) * ROWS + clampi(int(y), 0, ROWS - 1)


## Is the straight line between two points free of blocking squares? The squares the two
## ends stand on do not count, so a unit inside a magic barrier can still shoot out of it.
func _clear_line(grid: PackedByteArray, x0: float, y0: float, x1: float, y1: float) -> bool:
	if not has_terrain:
		return true
	var dx := x1 - x0
	var dy := y1 - y0
	var a := cell_of(x0, y0)
	var b := cell_of(x1, y1)
	var n := int(ceil(sqrt(dx * dx + dy * dy) / 0.2))
	for i in range(1, n):
		var k := cell_of(x0 + dx * i / n, y0 + dy * i / n)
		if k != a and k != b and grid[k] == 1:
			return false
	return true


## Walking distance in squares from every square to the target square, around chasms and walls.
func _field(target: int, avoid: int = -1) -> PackedInt32Array:
	var fkey := target + (avoid + 1) * 1000
	if _fields.has(fkey):
		return _fields[fkey]
	var d := PackedInt32Array()
	d.resize(COLS * ROWS)
	d.fill(9999)
	d[target] = 0
	var q: Array = [target]
	var head := 0
	while head < q.size():
		var k: int = q[head]
		head += 1
		var c := k / ROWS
		var r := k % ROWS
		for o in STEPS:
			var nc: int = c + o[0]
			var nr: int = r + o[1]
			if nc < 0 or nc >= COLS or nr < 0 or nr >= ROWS:
				continue
			var nk := nc * ROWS + nr
			if no_walk[nk] == 1 or nk == avoid or d[nk] <= d[k] + 1:
				continue
			d[nk] = d[k] + 1
			q.append(nk)
	_fields[fkey] = d
	return d


## Walking distance to a square for someone attacking the given team: around terrain and around
## that team's units that are standing still (a wall of tanks is as solid as a wall of rock).
## Worked out at most once per square per tick.
func _field_dyn(target: int, team: int) -> PackedInt32Array:
	var fkey := target * 2 + team
	if _dyn.has(fkey):
		return _dyn[fkey]
	var occ := _occ0 if team == 0 else _occ1
	var d := PackedInt32Array()
	d.resize(COLS * ROWS)
	d.fill(9999)
	d[target] = 0
	var q: Array = [target]
	var head := 0
	while head < q.size():
		var k: int = q[head]
		head += 1
		var c := k / ROWS
		var r := k % ROWS
		for o in STEPS:
			var nc: int = c + o[0]
			var nr: int = r + o[1]
			if nc < 0 or nc >= COLS or nr < 0 or nr >= ROWS:
				continue
			var nk := nc * ROWS + nr
			if d[nk] <= d[k] + 1:
				continue
			d[nk] = d[k] + 1
			# A blocked square can be the start of a walk (someone standing beside it) but not part of one.
			if no_walk[nk] == 0 and occ[nk] == 0:
				q.append(nk)
	_dyn[fkey] = d
	return d


## Can u walk to slot k of v, going around v and its side's standing units?
func _slot_reach(u: U, v: U, k: int) -> bool:
	var off := v.r + u.r + 0.04
	var sc := cell_of(v.x + DX8[k] * off, v.y + DY8[k] * off)
	# A big attacker stands further out than a small one, so its spot can land inside rocks or water
	# even though the slot is open for smaller units. That spot cannot be stood on: without this
	# check the unit walked up to the far side of the rock and dithered there.
	if has_terrain and no_walk[sc] == 1:
		return false
	var here := cell_of(u.x, u.y)
	if sc == here:
		return true
	return _field_dyn(sc, v.team)[here] < 9999


## Where to walk next toward a slot: the neighbouring square closest to it by that same walking distance.
func _waypoint_dyn(u: U, target: int, team: int) -> Vector2:
	var d := _field_dyn(target, team)
	var k := cell_of(u.x, u.y)
	var c := k / ROWS
	var r := k % ROWS
	var bk := k
	for o in STEPS:
		var nc: int = c + o[0]
		var nr: int = r + o[1]
		if nc < 0 or nc >= COLS or nr < 0 or nr >= ROWS:
			continue
		var nk := nc * ROWS + nr
		var occ := _occ0 if team == 0 else _occ1
		if (no_walk[nk] == 1 or occ[nk] == 1) and nk != target:
			continue
		if d[nk] < d[bk]:
			bk = nk
	return Vector2(float(bk / ROWS) + 0.5, float(bk % ROWS) + 0.5)


## Like _clear_line, but always checked (terrain or not).
func _line_free(grid: PackedByteArray, x0: float, y0: float, x1: float, y1: float) -> bool:
	var dx := x1 - x0
	var dy := y1 - y0
	var a := cell_of(x0, y0)
	var b := cell_of(x1, y1)
	var n := int(ceil(sqrt(dx * dx + dy * dy) / 0.2))
	for i in range(1, n):
		var k := cell_of(x0 + dx * i / n, y0 + dy * i / n)
		if k != a and k != b and grid[k] == 1:
			return false
	return true


## With terrain about, is there an open, unclaimed slot around v that u can walk to?
## A unit standing between two rocks can only be fought from its front, unless an attacker
## can walk all the way round to its back.
func _can_reach_slot(u: U, v: U) -> bool:
	for k in v.slots:
		if v.open[k] == 1 and v.claim[k] < 0 and _slot_reach(u, v, k):
			return true
	return false


## Does the straight walk from u to (gx, gy) run through unit b?
func _crosses(u: U, gx: float, gy: float, b: U) -> bool:
	var dx := gx - u.x
	var dy := gy - u.y
	var len2 := dx * dx + dy * dy
	if len2 < 0.0001:
		return false
	var t := clampf(((b.x - u.x) * dx + (b.y - u.y) * dy) / len2, 0.0, 1.0)
	var px := u.x + dx * t - b.x
	var py := u.y + dy * t - b.y
	var lim := b.r + u.r * 0.6
	return px * px + py * py < lim * lim


## Where to walk next when terrain is in the way: the middle of the neighbouring square
## that is closest, by walking, to the target square.
func _waypoint(u: U, target: int, avoid: int = -1) -> Vector2:
	var d := _field(target, avoid)
	var k := cell_of(u.x, u.y)
	var c := k / ROWS
	var r := k % ROWS
	var bk := k
	for o in STEPS:
		var nc: int = c + o[0]
		var nr: int = r + o[1]
		if nc < 0 or nc >= COLS or nr < 0 or nr >= ROWS:
			continue
		var nk := nc * ROWS + nr
		if d[nk] < d[bk]:
			bk = nk
	return Vector2(float(bk / ROWS) + 0.5, float(bk % ROWS) + 0.5)


## Can a unit of this size walk in a straight line between the two points?
func _walk_clear(u: U, x1: float, y1: float) -> bool:
	if not has_terrain:
		return true
	var dx := x1 - u.x
	var dy := y1 - u.y
	var len := sqrt(dx * dx + dy * dy)
	if len < 0.0001:
		return true
	var px := -dy / len * u.r * 0.6
	var py := dx / len * u.r * 0.6
	return _clear_line(no_walk, u.x, u.y, x1, y1) and _clear_line(no_walk, u.x + px, u.y + py, x1 + px, y1 + py) and _clear_line(no_walk, u.x - px, u.y - py, x1 - px, y1 - py)


func _add(type: String, team: int, x: float, y: float, m: float) -> void:
	var d: Dictionary = defs[type]
	var u := U.new()
	u.id = units.size()
	u.type = type
	u.team = team
	u.star = 2 if m > 1.0 else 1
	u.x = x
	u.y = y
	u.r = float(d.r)
	u.mhp = star_stat(type, "hp", u.star)
	u.hp = u.mhp
	u.atk = star_stat(type, "atk", u.star)
	u.aspd = maxf(0.05, star_stat(type, "aspd", u.star))
	u.defn = star_stat(type, "def", u.star)
	u.mr = star_stat(type, "mr", u.star)
	u.maxmana = star_stat(type, "mana", u.star)
	u.mgen = star_stat(type, "mgen", u.star)
	u.rng = star_stat(type, "range", u.star)
	u.spd = star_stat(type, "speed", u.star)
	u.slots = clampi(int(star_stat(type, "slots", u.star)), 1, 8)
	u.claim.resize(8)
	u.claim.fill(-1)
	u.open.resize(8)
	u.open.fill(0)
	u.bomber = bool(d.get("bomber", false))
	u.hold = bool(d.get("hold", false))
	u.fuse = float(d.get("fuse", 1.5))
	u.blast = float(d.get("blast", 1.5))
	u.proj = float(d.get("proj", 0.0))
	if u.rng > 0.0 and u.proj <= 0.0:
		u.proj = 8.0
	u.taunt = float(d.get("taunt", 0.0))
	u.cleave = float(d.get("cleave", 0.0))
	u.magic = bool(d.get("magic", false))
	u.hunter = bool(d.get("hunter", false))
	u.cd = 0.3 + float(u.id % 5) * 0.06
	units.append(u)


func time() -> float:
	return tick * DT


func hurt(v: U, amt: float, magic: bool, elem: int = 0) -> void:
	if v.hp <= 0.0:
		return
	var dmg := amt * 100.0 / maxf(10.0, 100.0 + (v.mr if magic else v.defn))
	if v.shield > 0.0 and tick < v.shield_t:
		var ab := minf(v.shield, dmg)
		v.shield -= ab
		dmg -= ab
	v.hp -= dmg
	v.act_t = tick
	# Melee units earn mana from every hit they take (not while spinning).
	if v.rng <= 0.0 and v.maxmana > 0.0 and v.hp > 0.0 and tick >= v.whirl_t:
		v.mana = minf(v.maxmana, v.mana + ev("managain", "melee_taken"))
	if record:
		events.append({"e": "hit", "id": v.id, "amt": dmg, "magic": magic})
	if v.hp <= 0.0:
		v.dead = tick
		if record:
			events.append({"e": "die", "id": v.id})
	elif v.item == "health" and not v.item_used and v.hp <= v.mhp * 0.5:
		v.item_used = true
		v.regen_t = tick + int(ev("health", "secs") / DT)
		if record:
			events.append({"e": "item", "id": v.id})
	# Fire: set the target burning, or restart the clock if it already is. It never stacks.
	if elem == 1 and v.hp > 0.0:
		if tick >= v.burn_t:
			v.burn_since = tick
		v.burn_t = tick + int(ev("burn", "secs") / DT)
	# Ice: chill the target, slowing its feet and its attacks. A new hit restarts the clock.
	elif elem == 2 and v.hp > 0.0:
		v.chill_t = tick + int(ev("chill", "secs") / DT)


func _fire(u: U, tg: U, dmg: float, aoe: float, stun: int) -> void:
	var p := Shot.new()
	p.x = u.x
	p.y = u.y
	p.tg = tg
	p.tx = tg.x
	p.ty = tg.y
	p.team = u.team
	p.dmg = dmg
	p.aoe = aoe
	p.sp = u.proj
	p.magic = u.magic
	p.elem = u.elem
	p.stun = stun
	p.c0 = cell_of(u.x, u.y)
	shots.append(p)


func _near(u: U, radius: float) -> Array:
	var out: Array = []
	for v: U in units:
		if v.hp <= 0.0 or v.team == u.team:
			continue
		var dx := v.x - u.x
		var dy := v.y - u.y
		if dx * dx + dy * dy <= radius * radius:
			out.append(v)
	return out


## Cast the unit's ability. Returns false when it has to wait (nothing in reach).
func _cast(u: U, best: U, bd: float) -> bool:
	var ring := 0.0
	match u.type:
		"tank":
			u.shield = ev("shield", "pct") / 100.0 * u.mhp
			u.shield_t = tick + int(ev("shield", "secs") / DT)
		"fighter":
			# Starts the spin. The hits themselves are dealt in step(), one every few ticks until it ends.
			if bd > ev("whirl", "radius"):
				return false
			ring = ev("whirl", "radius")
			u.whirl_t = tick + maxi(1, int(ev("whirl", "secs") / DT))
			u.whirl_next = tick
		"archer":
			if bd > u.rng + 0.5:
				return false
			var foes: Array = []
			for v: U in units:
				if v.hp > 0.0 and v.team != u.team and _clear_line(no_shot, u.x, u.y, v.x, v.y):
					var dx := v.x - u.x
					var dy := v.y - u.y
					foes.append([dx * dx + dy * dy, v.id])
			foes.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
			if foes.is_empty():
				return false
			for i in mini(3, foes.size()):
				_fire(u, units[foes[i][1]], u.atk * 1.3, 0.0, 0)
		"mage":
			if bd > u.rng + 0.5 or not _clear_line(no_shot, u.x, u.y, best.x, best.y):
				return false
			_fire(u, best, u.atk * 3.0, 1.5, 0)
		"goblin":
			u.haste_t = tick + int(ev("haste", "secs") / DT)
		"slinger":
			return false
		"wolf":
			var prey: U = best
			var low := 1e9
			for v: U in _near(u, 5.0):
				if v.hp < low:
					low = v.hp
					prey = v
			var dx2 := u.x - prey.x
			var dy2 := u.y - prey.y
			var d2 := sqrt(dx2 * dx2 + dy2 * dy2)
			if d2 < 0.001:
				dx2 = 1.0
				dy2 = 0.0
				d2 = 1.0
			var gap := u.r + prey.r + 0.05
			var lx := clampf(prey.x + dx2 / d2 * gap, u.r, COLS - u.r)
			var ly := clampf(prey.y + dy2 / d2 * gap, u.r, ROWS - u.r)
			if has_terrain and no_walk[cell_of(lx, ly)] == 1:
				return false
			u.x = lx
			u.y = ly
			hurt(prey, u.atk * 2.0, false)
		"brute":
			if bd > 1.5:
				return false
			ring = 1.4
			for v: U in _near(u, 1.4):
				hurt(v, u.atk * 1.2, false)
				if v.hp > 0.0:
					v.stun = tick + int(ev("stun", "secs") / DT)
		"warlord":
			u.hp = minf(u.mhp, u.hp + ev("rage", "heal") / 100.0 * u.mhp)
			ring = 2.0
			for v: U in units:
				if v.hp > 0.0 and v.team == u.team:
					v.rage_t = tick + int(ev("rage", "secs") / DT)
		_:
			return false
	if record:
		events.append({"e": "cast", "id": u.id, "name": str(defs[u.type].ability), "r": ring})
	return true


## Would moving u to (nx, ny) walk it into another unit? Moves that ease an existing overlap are allowed.
func _blocked(u: U, nx: float, ny: float) -> bool:
	if has_terrain:
		var q := u.r * 0.6
		if no_walk[cell_of(nx, ny)] == 1 or no_walk[cell_of(nx - q, ny)] == 1 or no_walk[cell_of(nx + q, ny)] == 1 or no_walk[cell_of(nx, ny - q)] == 1 or no_walk[cell_of(nx, ny + q)] == 1:
			return true
	for v: U in units:
		if v == u or v.hp <= 0.0:
			continue
		var mn := (u.r + v.r) * 0.98
		var ax := v.x - nx
		var ay := v.y - ny
		var dn := ax * ax + ay * ay
		if dn >= mn * mn:
			continue
		var bx := v.x - u.x
		var by := v.y - u.y
		if dn < bx * bx + by * by:
			return true
	return false


## Walk toward the target without shoving anyone: straight if the way is clear,
## otherwise step around whoever is in the way, otherwise wait. Units never move each other.
func _advance(u: U, dx: float, dy: float, mv: float) -> void:
	var side := 1.0 if u.id % 2 == 0 else -1.0
	# Straight ahead first. If that is blocked, keep going round the same way as last tick before trying
	# the other detours: switching sides every tick is what made units shuffle on the spot.
	for n in SLIDE.size() + 1:
		var i := n
		if n == 1:
			i = u.sl
			if i <= 0:
				continue
		elif n > 1:
			i = n - 1
			if i == u.sl:
				continue
		var c: float = SLIDE[i][0]
		var sn: float = SLIDE[i][1] * side
		var nx := clampf(u.x + (dx * c - dy * sn) * mv, u.r, COLS - u.r)
		var ny := clampf(u.y + (dx * sn + dy * c) * mv, u.r, ROWS - u.r)
		if not _blocked(u, nx, ny):
			u.x = nx
			u.y = ny
			u.walk = tick
			u.sl = i
			return


func step() -> void:
	# Burning: a slice of max health every tick, straight through defence and shields.
	# A bomber that has burned long enough without a break goes off early.
	for u: U in units:
		if u.hp <= 0.0 or u.burn_since < 0:
			continue
		if tick >= u.burn_t:
			u.burn_since = -1
			continue
		u.hp -= u.mhp * ev("burn", "pct") / 100.0 * DT
		if u.hp <= 0.0:
			u.dead = tick
			if record:
				events.append({"e": "die", "id": u.id})
		elif u.bomber and (tick - u.burn_since) * DT >= ev("burn", "detonate"):
			u.fuse_t = tick
	for u: U in units:
		if u.hp > 0.0 and tick < u.regen_t:
			u.hp = minf(u.mhp, u.hp + ev("health", "regen") * DT)
	# Bombers whose fuse has burned down go off. One killed before then never reaches this point.
	for u: U in units:
		if u.hp <= 0.0 or u.fuse_t < 0 or tick < u.fuse_t:
			continue
		# The blast does not pick sides: other enemies caught in it are hurt too.
		for v: U in units:
			if v.hp <= 0.0 or v == u:
				continue
			var bx := v.x - u.x
			var by := v.y - u.y
			if bx * bx + by * by <= u.blast * u.blast:
				# Its own side takes only a share of the blast.
				var share := ev("bomb", "friendly") / 100.0 if v.team == u.team else 1.0
				if share > 0.0:
					hurt(v, u.atk * share, false)
		if record:
			events.append({"e": "boom", "x": u.x, "y": u.y, "r": u.blast})
			events.append({"e": "die", "id": u.id})
		u.hp = 0.0
		u.dead = tick
	_dyn.clear()
	_occ0.resize(COLS * ROWS)
	_occ0.fill(0)
	_occ1.resize(COLS * ROWS)
	_occ1.fill(0)
	for u: U in units:
		if u.hp > 0.0 and tick - u.walk > 2:
			if u.team == 0:
				_occ0[cell_of(u.x, u.y)] = 1
			else:
				_occ1[cell_of(u.x, u.y)] = 1
	# Melee attackers stand in slots around their target: its four sides and four corners.
	# A slot is closed when one of the target's own side is standing there, or terrain, or the board edge.
	# So a wall of tanks shows only its front, a V of tanks shows more, and spaced tanks can be surrounded.
	for v: U in units:
		if v.hp <= 0.0:
			continue
		for k in 8:
			v.claim[k] = -1
			v.open[k] = 0
		var n := v.slots
		var off := v.r + SLOT_R + 0.04
		for k in n:
			var qx: float = v.x + DX8[k] * off
			var qy: float = v.y + DY8[k] * off
			if qx < 0.25 or qx > COLS - 0.25 or qy < 0.25 or qy > ROWS - 0.25:
				continue
			if has_terrain and no_walk[cell_of(qx, qy)] == 1:
				continue
			v.open[k] = 1
		for w: U in units:
			if w.hp <= 0.0 or w == v or w.team != v.team:
				continue
			var ax := w.x - v.x
			var ay := w.y - v.y
			if ax > 1.7 or ax < -1.7 or ay > 1.7 or ay < -1.7:
				continue
			var lim := (w.r + SLOT_R) * 0.8
			for k in n:
				if v.open[k] == 0:
					continue
				var wx: float = ax - DX8[k] * off
				var wy: float = ay - DY8[k] * off
				if wx * wx + wy * wy < lim * lim:
					v.open[k] = 0
		v.free_n = 0
		for k in n:
			v.free_n += v.open[k]
	# Attackers keep the slot they already hold while it stays open. One attacker per slot.
	for u: U in units:
		if u.hp <= 0.0 or u.eng < 0:
			continue
		var tg: U = units[u.eng]
		if tg.hp <= 0.0 or u.slot < 0 or tg.open[u.slot] == 0 or tg.claim[u.slot] >= 0:
			u.eng = -1
			u.slot = -1
		else:
			tg.claim[u.slot] = u.id
			tg.free_n -= 1
	for u: U in units:
		if u.hp <= 0.0 or tick < u.stun:
			continue
		if u.fuse_t >= 0:
			# A bomber with a lit fuse plants its feet and waits.
			continue
		var melee := u.proj <= 0.0
		var fb: U = null
		var fe := 1e9
		var fd := 0.0
		var best: U = null
		var be := 1e9
		var bd := 0.0
		var dn := 1e9
		for v: U in units:
			if v.hp <= 0.0 or v.team == u.team:
				continue
			var dx := v.x - u.x
			var dy := v.y - u.y
			var d := sqrt(dx * dx + dy * dy)
			if d < dn:
				dn = d
			var e := d
			if u.hunter:
				if v.rng > 0.0:
					e -= 3.0
			elif v.taunt > 0.0 and d < 4.0:
				e -= v.taunt
			# A ranged unit would rather shoot an enemy it can hit right now than walk toward a nearer
			# one that is out of range or behind something that stops shots.
			if not melee and (d > u.rng or not _clear_line(no_shot, u.x, u.y, v.x, v.y)):
				e += 100.0
			# The player's units favour an enemy in their own row: it counts as that much closer.
			if u.team == 0 and int(u.y) == int(v.y):
				e -= ev("aim", "row")
			if v.id == u.eng:
				e -= 1.0
			elif melee:
				if v.free_n <= 0 or not _can_reach_slot(u, v):
					# No open slot around this enemy: keep it only as a last resort and look past it.
					if e < fe:
						fe = e
						fb = v
						fd = d
					continue
			if e < be:
				be = e
				best = v
				bd = d
		u.cd -= DT
		if best == null and fb != null:
			best = fb
			bd = fd
		if best == null:
			continue
		u.face_left = best.x < u.x
		if u.maxmana > 0.0 and tick >= u.whirl_t:
			u.mana = minf(u.maxmana, u.mana + (u.mgen + (ev("mana", "bonus") if tick < u.boost_t else 0.0)) * DT)
			if u.mana >= u.maxmana and _cast(u, best, bd):
				u.mana = 0.0
				if best.hp <= 0.0:
					continue
				var ddx := best.x - u.x
				var ddy := best.y - u.y
				bd = sqrt(ddx * ddx + ddy * ddy)
		# A spinning fighter hits everything around it on a timer and makes no attacks of its own.
		var spinning := tick < u.whirl_t
		if spinning and tick >= u.whirl_next:
			u.whirl_next = tick + maxi(1, int(ev("whirl", "every") / DT))
			u.act_t = tick
			var wa := u.atk * ((1.0 + ev("rage", "pct") / 100.0) if tick < u.rage_t else 1.0) * ev("whirl", "pct") / 100.0
			for v: U in _near(u, ev("whirl", "radius")):
				hurt(v, wa, false, u.elem)
			if record:
				events.append({"e": "spin", "id": u.id, "r": ev("whirl", "radius")})
			if best.hp <= 0.0:
				continue
		var reach := maxf(u.rng, u.r + best.r + 0.2)
		var can := bd <= reach
		if can and u.proj > 0.0 and not _clear_line(no_shot, u.x, u.y, best.x, best.y):
			can = false
		var gx := best.x
		var gy := best.y
		var walk := not can and bd > 0.0
		if melee:
			if u.eng != best.id:
				# Let go of the old slot and take the nearest open one on the new target.
				if u.eng >= 0 and u.slot >= 0 and units[u.eng].claim[u.slot] == u.id:
					units[u.eng].claim[u.slot] = -1
					units[u.eng].free_n += 1
				u.eng = -1
				u.slot = -1
				var bk := -1
				var bq := 1e9
				for k in mini(best.slots, 8):
					if best.open[k] == 0:
						continue
					var sx: float = best.x + DX8[k] * (best.r + u.r + 0.04)
					var sy: float = best.y + DY8[k] * (best.r + u.r + 0.04)
					var q2: float = (sx - u.x) * (sx - u.x) + (sy - u.y) * (sy - u.y)
					if q2 >= bq:
						continue
					if best.claim[k] >= 0:
						# A slot someone is still walking to goes to whoever is clearly closer to it. Without
						# this, attackers stuck behind the crowd kept slots they could never get to, and the
						# ones standing right beside the target just watched.
						var h: U = units[best.claim[k]]
						var hr: float = h.r + best.r + 0.2
						if (h.x - best.x) * (h.x - best.x) + (h.y - best.y) * (h.y - best.y) <= hr * hr:
							continue
						if sqrt(q2) + 0.3 >= sqrt((h.x - sx) * (h.x - sx) + (h.y - sy) * (h.y - sy)):
							continue
					if not _slot_reach(u, best, k):
						continue
					bq = q2
					bk = k
				if bk >= 0:
					if best.claim[bk] >= 0:
						units[best.claim[bk]].eng = -1
						units[best.claim[bk]].slot = -1
					else:
						best.free_n -= 1
					u.eng = best.id
					u.slot = bk
					best.claim[bk] = u.id
			if u.eng == best.id:
				# Walk to the slot itself, and fight from wherever it is within reach on the way.
				gx = best.x + DX8[u.slot] * (best.r + u.r + 0.04)
				gy = best.y + DY8[u.slot] * (best.r + u.r + 0.04)
				# Walk right onto the slot. Stopping short of it could leave the unit a hair out of reach for good.
				# Once the target is in reach the unit plants its feet and fights. Two units fighting each other
				# must not both keep stepping toward a spot beside the other: that made the whole melee drift
				# across the field as if they were shoving one another.
				walk = bd > reach
			else:
				# No slot anywhere: hang back near the closest enemy until one opens.
				can = false
				walk = bd > reach + 0.5
		if u.hold:
			# Stand fast while enemies are close and the tank is actually in the fight (hitting or being hit
			# within the last four seconds). Otherwise go looking for one, so nothing ends in a standoff.
			if dn <= 3.0:
				u.near_t = tick
			# Only a tank with another tank close by is holding a line. One on its own goes to meet the enemy.
			var in_line := false
			for w: U in units:
				if w == u or w.hp <= 0.0 or w.team != u.team or not w.hold:
					continue
				var lx := w.x - u.x
				var ly := w.y - u.y
				if lx * lx + ly * ly <= 4.84:
					in_line = true
					break
			if in_line and tick - u.near_t < HOLD_TICKS and (tick < 120 or tick - u.act_t < HOLD_TICKS):
				walk = false
		if can and u.bomber:
			if u.fuse_t < 0:
				u.fuse_t = tick + int(u.fuse / DT)
				if record:
					events.append({"e": "fuse", "id": u.id})
		elif can and not spinning:
			if u.cd <= 0.0:
				var slow := maxf(0.1, 1.0 - ev("chill", "pct") / 100.0) if tick < u.chill_t else 1.0
				u.cd = 1.0 / (u.aspd * slow * ((1.0 + ev("haste", "pct") / 100.0) if tick < u.haste_t else 1.0))
				var a := u.atk * ((1.0 + ev("rage", "pct") / 100.0) if tick < u.rage_t else 1.0)
				u.act_t = tick
				# Every basic attack earns mana: the main source for melee units, a top-up for ranged ones.
				if u.maxmana > 0.0:
					u.mana = minf(u.maxmana, u.mana + ev("managain", "melee_hit" if u.rng <= 0.0 else "ranged_hit"))
				if record:
					events.append({"e": "atk", "id": u.id, "tx": best.x, "ty": best.y})
				if u.proj > 0.0:
					_fire(u, best, a, 0.0, 0)
				else:
					if u.cleave > 0.0:
						for v: U in units:
							if v == best or v.hp <= 0.0 or v.team == u.team:
								continue
							var cx := v.x - best.x
							var cy := v.y - best.y
							if cx * cx + cy * cy <= u.cleave * u.cleave:
								hurt(v, a * 0.6, u.magic)
					hurt(best, a, u.magic, u.elem)
		if not melee:
			# A ranged unit that wants to move but has not got a full square from where it was for a while
			# is boxed in, usually by its own side standing in the way. It then routes round them for a few
			# seconds instead of pushing straight at the enemy.
			var ax := u.x - u.anchor_x
			var ay := u.y - u.anchor_y
			if not walk or ax * ax + ay * ay >= 1.0:
				u.anchor_x = u.x
				u.anchor_y = u.y
				u.anchor_t = tick
			elif tick - u.anchor_t >= int(ev("aim", "unstick") / DT):
				u.detour_t = tick + int(4.0 / DT)
				u.anchor_t = tick
		if walk and u.fuse_t < 0:
			var detour := false
			if not melee and tick < u.detour_t:
				var dg := cell_of(gx, gy)
				if dg != cell_of(u.x, u.y) and _field_dyn(dg, u.team)[cell_of(u.x, u.y)] < 9999:
					var dw := _waypoint_dyn(u, dg, u.team)
					gx = dw.x
					gy = dw.y
					detour = true
			# Heading for a slot on the far side of the target means walking round it, not into it.
			if detour:
				pass
			elif melee and u.eng == best.id:
				var goal := cell_of(gx, gy)
				if goal != cell_of(u.x, u.y) and (not _walk_clear(u, gx, gy) or not _line_free(_occ0 if best.team == 0 else _occ1, u.x, u.y, gx, gy)):
					if _field_dyn(goal, best.team)[cell_of(u.x, u.y)] >= 9999:
						# The way to that spot has closed, usually because one of the target's side now
						# stands in the only gap. Let go of it, so next step this unit picks someone it
						# can get to (often the unit in the gap) instead of standing and taking hits.
						units[u.eng].claim[u.slot] = -1
						units[u.eng].free_n += 1
						u.eng = -1
						u.slot = -1
						continue
					var wd := _waypoint_dyn(u, goal, best.team)
					gx = wd.x
					gy = wd.y
			elif not _walk_clear(u, gx, gy):
				var wp := _waypoint(u, cell_of(gx, gy))
				gx = wp.x
				gy = wp.y
			var gd := sqrt((gx - u.x) * (gx - u.x) + (gy - u.y) * (gy - u.y))
			if gd > 0.0001:
				var pace := u.spd * (maxf(0.1, 1.0 - ev("chill", "pct") / 100.0) if tick < u.chill_t else 1.0)
				_advance(u, (gx - u.x) / gd, (gy - u.y) / gd, minf(pace * DT, gd))

	var live: Array = []
	for p: Shot in shots:
		if p.tg.hp > 0.0:
			p.tx = p.tg.x
			p.ty = p.tg.y
		var dx := p.tx - p.x
		var dy := p.ty - p.y
		var d := sqrt(dx * dx + dy * dy)
		var mv := p.sp * DT
		if d <= mv:
			if p.aoe > 0.0:
				for v: U in units:
					if v.hp <= 0.0 or v.team == p.team:
						continue
					var ex := v.x - p.tx
					var ey := v.y - p.ty
					if ex * ex + ey * ey <= p.aoe * p.aoe:
						hurt(v, p.dmg, p.magic, p.elem)
				if record:
					events.append({"e": "boom", "x": p.tx, "y": p.ty, "r": p.aoe, "magic": p.magic, "elem": p.elem, "team": p.team})
			elif p.tg.hp > 0.0:
				hurt(p.tg, p.dmg, p.magic, p.elem)
				if p.stun > 0 and p.tg.hp > 0.0:
					p.tg.stun = tick + p.stun
		else:
			p.x += dx / d * mv
			p.y += dy / d * mv
			var pc := cell_of(p.x, p.y)
			if has_terrain and no_shot[pc] == 1 and pc != p.c0 and pc != cell_of(p.tx, p.ty):
				if record:
					events.append({"e": "fizz", "x": p.x, "y": p.y})
			else:
				live.append(p)
	shots = live

	var allies := 0
	var foes := 0
	for u: U in units:
		if u.hp <= 0.0:
			continue
		u.x = clampf(u.x, u.r, COLS - u.r)
		u.y = clampf(u.y, u.r, ROWS - u.r)
		if u.team == 1:
			foes += 1
		else:
			allies += 1
	tick += 1
	foes_left = foes
	if foes == 0:
		result = "win"
	elif allies == 0:
		result = "lose"
	elif tick * DT >= MAXT:
		result = "timeout"


func run() -> void:
	while result == "":
		step()
