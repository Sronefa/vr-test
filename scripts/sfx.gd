class_name Sfx
extends Node3D
## Plays every sound, and works out how it gets to your ears. Walls and closed doors
## dull it, and through an open doorway it comes from the doorway. The files in sounds/
## are made by tools/make_sounds.py. What the house and she sound like is in soundscape.gd.
##
## recorded/ holds real recordings, with all takes of a sound as name_1, name_2 and so on. Each
## replaces everything of the same name in sounds/. They are locked in sounds/recorded.bin, see
## tools/lock_sounds.py, and without the key the game has only the sounds in sounds/.

const FOLDER := "res://sounds"
const RECORDED := "res://recorded"
## Sounds that exist only as recordings, and what you hear instead where there are none.
const ONLY_RECORDED := {
	kneel = "", heel_turn = "", foot_peel = "", spit = "squelch", lips = "", in_sock = "", toes = "", sole_press = "press",
	scrub = "", foot_rag = "wipe", nail_scratch = "", fist = "", drag_legs = "crawl", land = "slap", crackle = "",
	weight = "", scale = "springs", soles_rub = "", skull_press = "", nail_dig = "grind", tooth = "", arm_bite = "",
	engine = "", engine_rug = "", roof_off = "car_door", big_bite = "munch", chew_open = "munch", chew_shut = "munch",
	slurp = "munch", sip = "", gulps = "munch", tear_meat = "munch", lick_fingers = "", lick_lips = "", candy = "squelch",
	bite_hard = "munch", tongue_click = "", fork = ""}
const VOICES := 24
const LOOPS := ["heart", "breath", "hum_a", "hum_b", "hum_c", "tune", "motor", "fan", "fridge", "clock", "her_breath",
	"draught", "street", "night", "air_kitchen", "air_bath", "air_bedroom", "air_hall", "air_living",
	"tv_tune", "tv_talk", "tv_hiss", "printer", "roll", "scrape", "whirr", "beat", "engine_race", "engine_van", "engine_city", "skid",
	"in_sock", "crackle", "engine", "engine_rug", "crowd", "tram", "drum"]
## Up to this distance, in layout units, a sound keeps its full loudness.
const REACH := 11.2
const REACHES := {step_tile = 9.0, step_wood = 9.0, step_bath = 9.0, stomp = 12.0, creep = 4.0, creak = 5.0, cloth = 4.0,
	joint = 4.0, sniff = 5.0, sigh = 6.0, munch = 6.0, door_open = 8.0, drip = 3.5,
	foot_peel = 4.0, heel_turn = 5.0, lips = 6.0, lick_lips = 6.0, tongue_click = 6.0, sip = 6.0, chew_shut = 6.0, fork = 6.0}
const SIDES := 1.8  # how far a sound leans to one ear; Godot's own 1 is hard to place
const FULL := 3.0  # dB, the most that a sound may gain by being asked for loudly

## For sound the bathroom and the stairs outside count as rooms. The first four are Kitchen's.
enum { KITCHEN, BEDROOM, HALL, LIVING, BATH, OUTSIDE }
## From every room one door leads toward the kitchen, so a room and its door share a number.
const TOWARD := [-1, KITCHEN, KITCHEN, HALL, KITCHEN, HALL]
const DEPTH := [0, 1, 1, 2, 1, 2]
const AJAR := 0.12  # radians; a door this far open lets sound through
const FRAME := 7.0  # layout units; so close to a door, a sound counts as being in both rooms
const LISTEN := 5.0  # this close to a closed door you hear more of what is behind it
const WALLS := [&"World", &"Wall", &"Walls"]
const CLOSE := &"Close"  # what is in there with you: your own heart, breath and hands
const OWN := ["heart", "bowl", "inhale", "exhale", "bone", "crush", "crush_slow", "grind", "skull", "strain", "press", "chew", "groan", "gag",
	"toes", "sole_press", "fist", "skull_press", "candy",
	"tooth", "arm_bite", "tooth_scrape", "tooth_rock", "tooth_out", "gargle", "needle_pop", "needle_punch", "thread_drag", "stitch_tear", "skin_off", "foam", "bone_grate", "rib_out",
	"clipper", "fluff", "tongue_stretch", "thanks_wet", "suck_off"]  # nothing ever comes between you and these
const BONES := {bone = 5.0, crack = 4.0, crush = 5.0, crush_slow = 5.0, grind = 5.0, skull = 5.0, skull_press = 3.0, strain = 3.0}  # dB more: you hear them through your own body
const PEELS := 9.0  # layout units; so near you hear her bare sole come off the floor
const ARM := 1.9  # metres; so near, a sound is in there with you
const CLEAR := 20500.0  # Hz
const WRAP_TIME := 0.25  # seconds
## What you can be inside of. How it changes everything outside: `top` in Hz is all that comes
## through, `ring` how much it rings there (0.5 is not at all), `loud` in dB, and `low` is what
## happens to the deep part, 1 for nothing. `echo` is how your own noises come back to you.
const AROUND := {
	"": {top = CLEAR, ring = 0.5, loud = 0.0, low = 1.0, echo = 0.0, size = 0.1, damp = 0.5},
	"jar": {top = 950.0, ring = 1.3, loud = -3.0, low = 0.8, echo = 0.4, size = 0.3, damp = 0.05},
	"hand": {top = 3600.0, ring = 0.5, loud = 0.0, low = 1.5, echo = 0.0, size = 0.1, damp = 0.5},
	"sock": {top = 1300.0, ring = 0.5, loud = -3.0, low = 1.0, echo = 0.0, size = 0.1, damp = 1.0},
	"boot": {top = 750.0, ring = 0.7, loud = -4.0, low = 1.3, echo = 0.22, size = 0.15, damp = 0.8},
	"shoe": {top = 900.0, ring = 0.6, loud = -4.0, low = 1.3, echo = 0.12, size = 0.1, damp = 0.95},
	"cup": {top = 420.0, ring = 0.5, loud = -12.0, low = 0.8, echo = 0.0, size = 0.1, damp = 1.0},
	"laundry": {top = 2400.0, ring = 0.5, loud = -2.0, low = 1.0, echo = 0.0, size = 0.1, damp = 1.0},
}

static var dice := RandomNumberGenerator.new()  # its own, so that no sound changes what happens
static var _made := {}
static var _single := {}
static var _veil := AudioEffectLowPassFilter.new()
static var _boom := AudioEffectLowShelfFilter.new()
static var _echo := AudioEffectReverb.new()
static var _hush := AudioEffectLowPassFilter.new()

var sounds := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _next := 0
var _snapped := -1000  # when a bone was last heard, in ms
var _filter := AudioEffectLowPassFilter.new()
var _limiter := AudioEffectHardLimiter.new()
var _panner := AudioEffectPanner.new()
var _ghost := AudioStreamPlayer3D.new()  # steps that only one of your ears hears
var _kitchen: Kitchen
var trod := -1000  # the physics frame in which a foot of hers was last heard
var _stepped := Vector3.INF  # where she stepped last
var _rubbed := 0.0  # seconds until the wool around you lies still
var _doors := {}  # room: [its door, the middle of the frame in layout units]
var _ears := Vector3.ZERO
var _around := ""
var _now: Dictionary = AROUND[""].duplicate()
## How far the world has gone away because you are lost in thought. At 1 you hear nothing
## but yourself.
var focus := 0.0:
	set(to):
		focus = clampf(to, 0.0, 1.0)
		_apply()
var heart := AudioStreamPlayer.new()
var breath := AudioStreamPlayer.new()
var wool := AudioStreamPlayer.new()  # the sock that you are in, on her foot
var hum := AudioStreamPlayer3D.new()
var motor := AudioStreamPlayer3D.new()  # the vacuum cleaner
var fan := AudioStreamPlayer3D.new()  # on the bedroom floor
var tune := AudioStreamPlayer3D.new()  # her records, and the music of a film
var room := AudioStreamPlayer.new()  # the air of the room you are in; you notice it when it stops


func _ready() -> void:
	if _made.is_empty():
		_made = _load()
	sounds = _made
	_make_buses()
	AudioServer.add_bus_effect(0, _filter)
	_filter.cutoff_hz = 20500.0
	# A stomp on top of everything else would be too much for the speakers.
	_limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, _limiter)
	AudioServer.add_bus_effect(0, _panner)
	_ghost.panning_strength = SIDES
	_ghost.bus = CLOSE
	add_child(_ghost)
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 158.0 * Kitchen.K
		p.panning_strength = SIDES
		add_child(p)
		_pool.append(p)
	heart.stream = sounds.heart
	breath.stream = sounds.breath
	heart.bus = CLOSE
	breath.bus = CLOSE
	wool.stream = sounds.get("in_sock")
	wool.bus = CLOSE
	room.bus = WALLS[0]
	hum.stream = sounds.hum_a
	hum.unit_size = 14.0 * Kitchen.K
	room.stream = sounds.air_kitchen
	motor.stream = sounds.motor
	motor.unit_size = 16.0 * Kitchen.K
	fan.stream = sounds.fan
	fan.unit_size = 7.0 * Kitchen.K
	tune.stream = sounds.tune
	tune.unit_size = 12.0 * Kitchen.K
	for p: Node in [heart, breath, wool, hum, room, motor, fan, tune]:
		add_child(p)
		if p is AudioStreamPlayer3D:
			p.panning_strength = SIDES
			p.bus = WALLS[0]
	_apply()


## Only once, because the world is built again when a setting changes.
static func _load() -> Dictionary:
	var takes := _takes(FOLDER)
	takes.merge(_takes(RECORDED), true)
	var out := {}
	for sound: String in takes:
		if takes[sound].size() == 1:
			out[sound] = takes[sound][0]
			continue
		var several := AudioStreamRandomizer.new()
		several.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		for stream: AudioStream in takes[sound]:
			several.add_stream(-1, stream)
		out[sound] = several
	return out


## {sound: [every take of it]}
static func _takes(folder: String) -> Dictionary:
	var takes := {}
	for file in ResourceLoader.list_directory(folder):
		var stream := load(folder.path_join(file)) as AudioStreamWAV
		if stream == null:
			continue  # recorded.bin
		var sound := file.get_basename()
		if sound in LOOPS:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		if sound.right(1).is_valid_int():
			sound = sound.left(-2)
		takes.get_or_add(sound, []).append(stream)
	return takes


## Everything outside of what you are in goes through World. Wall and Walls are what you
## hear through one wall, and through more than one.
static func _make_buses() -> void:
	if AudioServer.get_bus_index(WALLS[0]) < 0:
		_veil.cutoff_hz = CLEAR
		_boom.cutoff_hz = 220.0
		_echo.dry = 1.0
		_echo.hipass = 0.2
		_echo.spread = 0.6
		for made: Array in [[WALLS[0], [_boom, _veil, _hush]], [CLOSE, [_echo]]]:
			var at := AudioServer.bus_count
			AudioServer.add_bus(at)
			AudioServer.set_bus_name(at, made[0])
			AudioServer.set_bus_send(at, &"Master")
			for effect: AudioEffect in made[1]:
				AudioServer.add_bus_effect(at, effect)
	for wall: Array in [[WALLS[1], 800.0, 2.0], [WALLS[2], 480.0, 0.0]]:
		if AudioServer.get_bus_index(wall[0]) >= 0:
			continue
		var bus := AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, wall[0])
		AudioServer.set_bus_send(bus, WALLS[0])
		AudioServer.set_bus_volume_db(bus, wall[2])
		var dull := AudioEffectLowPassFilter.new()
		dull.cutoff_hz = wall[1]
		AudioServer.add_bus_effect(bus, dull)


func _exit_tree() -> void:
	for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) in [_filter, _limiter, _panner]:
			AudioServer.remove_bus_effect(0, i)


func setup(kitchen: Kitchen) -> void:
	_kitchen = kitchen
	for d: Array in kitchen._doors():
		_doors[d[1]] = [d[2], d[3]]
	_doors[BATH] = [kitchen.door, SwingDoor.HINGE - Vector3(0, 0, SwingDoor.WIDTH / 2.0)]
	_doors[OUTSIDE] = [kitchen.hall.front, Vector3(27.5, 0, 93)]


## Call this every frame with where your head is.
func listen(ears: Vector3) -> void:
	_ears = ears


func play(sound: String, pos: Vector3, volume := 0.0, pitch := 1.0) -> void:
	if not sounds.has(sound) and ONLY_RECORDED.has(sound):
		sound = ONLY_RECORDED[sound]
		if sound == "":
			return
	# A silent voice if there is one, otherwise the one that started first.
	for i in VOICES:
		if not _pool[(_next + i) % VOICES].playing:
			_next = (_next + i) % VOICES
			break
	var p := _pool[_next]
	_next = (_next + 1) % VOICES
	p.stop()
	p.stream = _once(sound)
	p.unit_size = float(REACHES.get(sound, REACH)) * Kitchen.K
	p.pitch_scale = pitch
	carry(p, pos, volume + BONES.get(sound, 0.0))
	if BONES.has(sound):
		p.max_db = clampf(p.volume_db, -24.0, FULL + BONES[sound])
	if sound in OWN:
		p.bus = CLOSE
	p.play()


## One of your ears is dull: -1 none, 0 the left one, 1 the right one. What is left of that side
## you hear in the other ear, so you can't tell any more where it comes from.
func dull(side: int) -> void:
	_panner.pan = 0.0 if side < 0 else (0.86 if side == 0 else -0.86)


## Her foot, far away, in one of your ears and nowhere else.
func ghost_step(side: int, volume: float) -> void:
	if focus > 0.5:
		return
	_ghost.stream = _once("step_wood")
	_ghost.volume_db = volume
	_ghost.pitch_scale = vary(0.72, 0.8)
	var right := get_viewport().get_camera_3d().global_basis.x.normalized()
	_ghost.global_position = _ears + right * (1.5 if side == 1 else -1.5)
	_ghost.play()


static func vary(low: float, high: float) -> float:
	return dice.randf_range(low, high)


## Some sounds are made to go round and round. Played like this they end.
func _once(sound: String) -> AudioStream:
	if sound not in LOOPS:
		return sounds[sound]
	if not _single.has(sound):
		var stream: AudioStreamWAV = sounds[sound].duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		_single[sound] = stream
	return _single[sound]


## Bones of yours that broke. Several at once make one bigger noise, not a pile of them.
func snap(at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _snapped < 180:
		return
	_snapped = now
	play("bone", at, 2.0, randf_range(0.88, 1.08))


## One of her steps. The floor tells you which room she is in.
func step(pos: Vector3, heavy: bool, hush: bool, volume := 0.0) -> void:
	var wood := place_of(pos) in [BEDROOM, LIVING]
	if not wood and not heavy and _stepped.distance_to(_ears) < PEELS * Kitchen.K and _stepped.distance_to(pos) < 12.0 * Kitchen.K:
		play("foot_peel", _stepped, volume - 6.0, vary(0.9, 1.1))  # the other foot comes off the tiles
	_stepped = pos
	trod = Engine.get_physics_frames()
	if heavy:
		play("stomp", pos, 6.0, randf_range(0.92, 1.05))
	elif hush:
		play("creep", pos, -5.0, randf_range(0.9, 1.1))
		if wood and randf() < 0.2:
			play("creak", pos, -8.0, randf_range(0.8, 1.1))  # so much for tiptoeing
	else:
		play("step_wood" if wood else ("step_bath" if place_of(pos) == BATH else "step_tile"), pos, volume, randf_range(0.94, 1.04))


## Her bare foot comes down on you, or right beside you, with all that is above it.
func tread(pos: Vector3, volume := 0.0, pitch := 0.8) -> void:
	trod = Engine.get_physics_frames()
	play("stomp", pos, volume, pitch * vary(0.95, 1.05))
	play("sole_press", pos, volume - 2.0, vary(0.8, 0.95))


## Puts a player where its sound seems to come from. Its volume is what you hear up close.
func carry(p: AudioStreamPlayer3D, pos: Vector3, volume: float) -> void:
	var how := way(pos)
	p.global_position = how.pos
	p.volume_db = volume + how.gain
	# Without this, everything close by would be equally loud, whatever its volume.
	p.max_db = clampf(p.volume_db, -24.0, FULL)
	var bus: StringName = CLOSE if _around != "" and pos.distance_to(_ears) < ARM else WALLS[how.walls]
	if p.bus != bus:
		p.bus = bus


## Where a sound at `pos` seems to come from, how many walls dull it, and what it gains
## in dB when you have your ear to the door.
func way(pos: Vector3) -> Dictionary:
	var out := {pos = pos, walls = 0, gain = 0.0}
	if _kitchen == null:
		return out
	var through := _doors_between(place_of(_ears), place_of(pos))
	if through.is_empty():
		return out
	if _flat(pos, _middle(through[-1])) < FRAME * Kitchen.K:
		through.pop_back()
		if through.is_empty():
			return out
	var shut := through.filter(func(r: int) -> bool: return (_doors[r][0] as SwingDoor).angle < AJAR).size()
	if shut > 0:
		out.walls = mini(shut, 2)
		out.gain = 5.0 if _flat(_ears, _middle(through[0])) < LISTEN * Kitchen.K else 0.0
		return out
	# Around the corners: from the direction of the first doorway, but as far as the whole way.
	var at := _ears
	var length := 0.0
	for r in through:
		var middle := _middle(r)
		middle.y = clampf(pos.y, 0.0, 30.0 * Kitchen.K)
		length += at.distance_to(middle)
		at = middle
	length += at.distance_to(pos)
	var first := _middle(through[0]) + Vector3(0, clampf(pos.y, 0.0, 30.0 * Kitchen.K), 0)
	var close := clampf(_flat(_ears, first) / (6.0 * Kitchen.K), 0.0, 1.0)
	var from := (pos - _ears).normalized().lerp((first - _ears).normalized(), close)
	if from.length() > 0.1:
		out.pos = _ears + from.normalized() * length
	return out


## Kitchen.room_of(), with the bathroom and the stairs outside as places of their own.
static func place_of(p: Vector3) -> int:
	if Bathroom.holds(p):
		return BATH
	var here := Kitchen.room_of(p)
	return OUTSIDE if here == HALL and p.z > 93.0 * Kitchen.K else here


static func _doors_between(a: int, b: int) -> Array[int]:
	var out: Array[int] = []
	var back: Array[int] = []
	while a != b:
		if DEPTH[a] >= DEPTH[b]:
			out.append(a)
			a = TOWARD[a]
		else:
			back.push_front(b)
			b = TOWARD[b]
	return out + back


func _middle(r: int) -> Vector3:
	return _doors[r][1] * Kitchen.K


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## What you are inside of: a key of AROUND. Call this every frame.
func wrap(what: String) -> void:
	_around = what


## You are in there with her foot. Call it every tick for as long as it moves.
func rub(volume := 0.0) -> void:
	if wool.stream == null:
		return
	_rubbed = 0.25
	set_loop(wool, true, volume)


func _process(dt: float) -> void:
	if _rubbed > 0.0:
		_rubbed -= dt
		if _rubbed <= 0.0:
			wool.stop()
	var to: Dictionary = AROUND[_around]
	if _now == to:
		return
	var t := 1.0 - exp(-dt * 3.0 / WRAP_TIME)
	var left := 0.0
	for key: String in to:
		if key == "top":
			_now.top = exp(lerpf(log(_now.top), log(to.top), t))
			left = maxf(left, absf(log(_now.top / to.top)))
		else:
			_now[key] = lerpf(_now[key], to[key], t)
			left = maxf(left, absf(_now[key] - to[key]))
	if left < 0.01:
		_now = to.duplicate()
	_apply()


## In the open the effects are switched off, so they cost nothing.
func _apply() -> void:
	var world := AudioServer.get_bus_index(WALLS[0])
	var near := AudioServer.get_bus_index(CLOSE)
	_veil.cutoff_hz = minf(_now.top, CLEAR * pow(0.02, focus))
	_veil.resonance = _now.ring
	_boom.gain = _now.low
	_echo.room_size = _now.size
	_echo.damping = _now.damp
	_echo.wet = _now.echo
	AudioServer.set_bus_volume_db(world, _now.loud + linear_to_db(maxf(1.0 - focus, 0.001)))
	AudioServer.set_bus_mute(world, focus >= 1.0)
	AudioServer.set_bus_effect_enabled(world, 0, _now.low != 1.0)
	AudioServer.set_bus_effect_enabled(world, 1, _now.top < CLEAR or focus > 0.0)
	AudioServer.set_bus_effect_enabled(near, 0, _now.echo > 0.0)


## 0 is clear, 1 is as if a foot were over your ears.
func muffle(amount: float) -> void:
	_hush.cutoff_hz = lerpf(CLEAR, 260.0, sqrt(clampf(amount, 0.0, 1.0)))
	_filter.cutoff_hz = lerpf(CLEAR, 260.0, sqrt(smoothstep(0.8, 1.0, amount)))


func set_loop(player: Node, on: bool, volume := 0.0, pitch := 1.0) -> void:
	player.volume_db = volume
	if player is AudioStreamPlayer3D:
		player.max_db = clampf(volume, -24.0, FULL)
	player.pitch_scale = pitch
	if on != player.playing:
		if on:
			player.play()
		else:
			player.stop()
