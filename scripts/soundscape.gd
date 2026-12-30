class_name Soundscape
extends Node3D
## What you hear without anything happening: the air of each room, the fridge, clocks,
## drips and the street, and her, breathing, humming and shifting her weight. When she
## has seen you, all of it stops at once.

const FALLS := 0.5  # metres a second; slower than that a foot isn't coming down
const TOUCHES := 0.6  # metres; lower than that it stands on the floor, or on you
const FADE := 40.0  # dB a second
const SILENT := -60.0
const AIR_LEVEL := -13.0  # hardly there, so that it never hides a step
const AIR := ["air_kitchen", "air_bedroom", "air_hall", "air_living", "air_bath", "air_hall"]
## In layout units. The bathroom has no window.
const WINDOWS := {Sfx.KITCHEN: Vector3(-20, 33, -29), Sfx.BEDROOM: Vector3(-57, 31, 62), Sfx.LIVING: Vector3(108, 22, 60)}
const FRONT_DOOR := Vector3(27.5, 0.5, 91)
const FRIDGE := Vector3(31, 3, -28)
const FRIDGE_ON := 50.0  # seconds
const FRIDGE_OFF := 35.0
const WALL_CLOCK := Vector3(39, 36, 10)
const DRIPS := [Vector3(-24.2, 0, -20.4), Vector3(79.6, 0.5, -4)]  # under the sink, and in the shower
const HOLD := [Friend.State.HUNT, Friend.State.STOMP, Friend.State.REACH, Friend.State.GRAB, Friend.State.PINNING]

var _sfx: Sfx
var _kitchen: Kitchen
var _friend: Friend
var _loops := {}  # AudioStreamPlayer3D: how loud it is now
var _fridge := AudioStreamPlayer3D.new()
var _clock := AudioStreamPlayer3D.new()
var _outside := AudioStreamPlayer3D.new()
var _crackle := AudioStreamPlayer3D.new()  # the needle in the groove
var _her_breath := AudioStreamPlayer3D.new()
var _spots := {}  # and where the ones that stand still are
var _air := SILENT
var _bedroom_fan: AudioStreamPlayer3D
var _music: AudioStreamPlayer3D
var _time := 0.0
var _drip := 3.0
var _settle := 30.0
var _foot_was := [0.0, 0.0]  # how high they were
var _falls := [0.0, 0.0]  # metres a second on the way down
var _down := [0.0, 0.0]  # and how far
var _rests := [true, true]
var _hum_in := 12.0  # seconds until she starts to hum
var _hum_left := 0.0
var _was_pretending := false
var _sniff := 5.0
var _sigh := 40.0
var _shift := 10.0
var _alarmed := false
var _was := [0.0, 0.0]  # how far she was down, and how far she sat


func setup(sfx: Sfx, kitchen: Kitchen, friend: Friend) -> void:
	_sfx = sfx
	_kitchen = kitchen
	_friend = friend
	for l: Array in [[_fridge, "fridge", 5.0], [_clock, "clock", 6.0], [_outside, "street", 9.0], [_her_breath, "her_breath", 6.0],
			[_crackle, "crackle", 10.0]]:
		var p: AudioStreamPlayer3D = l[0]
		p.stream = sfx.sounds.get(l[1])
		p.unit_size = l[2] * Kitchen.K
		p.max_distance = 158.0 * Kitchen.K
		p.panning_strength = Sfx.SIDES
		add_child(p)
		_loops[p] = SILENT
	_bedroom_fan = sfx.fan
	_music = sfx.tune
	_loops[_bedroom_fan] = SILENT
	_loops[_music] = SILENT


## `house`: you are somewhere you can hear it. `hers`: she is about.
func tick(dt: float, house: bool, hers: bool) -> void:
	var hush := _friend.holds_breath()
	_play_air(dt, house and not hush)
	_play_house(dt, house and not hush)
	_play_machines(dt, house and hers and not hush)
	_play_her(dt, hers and not _friend.away)


# --- The house --------------------------------------------------------------

func _play_air(dt: float, on: bool) -> void:
	if not on:
		_sfx.room.stop()
		_air = SILENT
		return
	var want: AudioStream = _sfx.sounds[AIR[Sfx.place_of(_sfx._ears)]]
	var same: bool = _sfx.room.stream == want
	_air = move_toward(_air, AIR_LEVEL if same else SILENT, dt * FADE)
	if not same and _air <= SILENT + 10.0:
		_sfx.room.stop()
		_sfx.room.stream = want
	_sfx.set_loop(_sfx.room, true, _air)


func _play_house(dt: float, on: bool) -> void:
	if not on:
		for p: AudioStreamPlayer3D in [_fridge, _clock, _outside]:
			_loop(p, p.stream, p.global_position, SILENT, INF)
		return
	_time += dt
	var here := Sfx.place_of(_sfx._ears)
	var k := Kitchen.K
	var cooling := fmod(_time, FRIDGE_ON + FRIDGE_OFF) < FRIDGE_ON
	if cooling != (fmod(_time - dt, FRIDGE_ON + FRIDGE_OFF) < FRIDGE_ON):
		_sfx.play("thud", FRIDGE * k, -16.0, 1.6)  # it shudders as it starts and stops
	_loop(_fridge, _sfx.sounds.fridge, FRIDGE * k, -5.0 if cooling else SILENT, dt)
	# Her alarm clock ticks in the bedroom, the one on the wall everywhere else.
	var bedside := here == Sfx.BEDROOM
	_stand(_clock, _sfx.sounds.clock, (Bed.CLOCK if bedside else WALL_CLOCK) * k, -8.0 if bedside else -3.0, dt)
	var outside := FRONT_DOOR
	var stream: AudioStream = _sfx.sounds.draught
	if here not in [Sfx.HALL, Sfx.OUTSIDE]:
		outside = WINDOWS.get(here, WINDOWS[Sfx.KITCHEN])
		stream = _sfx.sounds.night if _kitchen.evening else _sfx.sounds.street
	_stand(_outside, stream, outside * k, -4.0, dt)
	_drip -= dt
	if _drip <= 0.0:
		_drip = randf_range(1.8, 6.0)
		_sfx.play("drip", DRIPS[1 if here == Sfx.BATH else 0] * k, -9.0, randf_range(0.9, 1.1))
	_settle -= dt
	if _settle <= 0.0:
		# At night the house creaks by itself. Or is that her?
		_settle = randf_range(35.0, 100.0)
		if _kitchen.evening:
			_sfx.play("creak", _sfx._ears + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)) * k, -16.0, randf_range(0.6, 0.8))


## The bedroom fan, her records and the television, wherever you are in the house.
func _play_machines(dt: float, on: bool) -> void:
	var lounge := _kitchen.living.lounge
	var record: bool = lounge.music > 0.0
	_loop(_bedroom_fan, _sfx.sounds.fan, _kitchen.bedroom.traps._head.global_position, -6.0 if on else SILENT, dt if on else INF)
	var level := SILENT
	if on and (record or lounge.tv):
		level = -8.0 if record else -14.0
	_loop(_music, _sfx.sounds.tune, (Lounge.DISC if record else Vector3(75, 14, 36)) * Kitchen.K, level, dt if on else INF, 1.0 if record else 0.6)
	if _crackle.stream != null:
		_loop(_crackle, _crackle.stream, Lounge.DISC * Kitchen.K, -6.0 if on and record else SILENT, dt if on else INF)
	if not _friend.enabled and _sfx.motor.playing:
		_sfx.set_loop(_sfx.motor, false)


# --- Her --------------------------------------------------------------------

func _play_her(dt: float, about: bool) -> void:
	var f := _friend
	var eye := f.body.eye()
	var state := f.state
	var pretending := f.enabled and state == Friend.State.PRETEND
	var snoring := f.in_bed() and _kitchen.bedroom.bed.asleep()
	var hunting: bool = f.enabled and state in HOLD
	var level := SILENT
	if about and not snoring and not f.holds_breath():
		level = 0.0 if hunting else (-9.0 if f.quiet_feet else -4.0)
	if f.trick != null and f.trick.has_method("mute"):
		level = SILENT
	if f.holds_breath() or not about:
		_loop(_her_breath, _her_breath.stream, eye, SILENT, INF)
	else:
		_loop(_her_breath, _her_breath.stream, eye, level, dt, 1.35 if hunting else (0.85 if f.quiet_feet else 1.0))
	if not f.enabled or f.trick != null:
		_tread(dt)
	if not f.enabled:
		return  # a scene of its own, which hums when it wants to
	_hum(dt, about, pretending)
	if _sfx.hum.playing:
		_sfx.carry(_sfx.hum, _kitchen.phone.global_position if f.phone_hums else eye, -2.0)
	if not about or f.holds_breath():
		return
	_move(f)
	# She heard something, and swings round on her heel.
	var alarmed := state in [Friend.State.INVESTIGATE, Friend.State.HUNT]
	if alarmed and not _alarmed and not f.quiet_feet and f.body.crouch < 0.1:
		_sfx.play("heel_turn", f.body.feet[1], 0.0, Sfx.vary(0.85, 1.0))
	_alarmed = alarmed
	if f.body.bed > 0.0 or f.trick != null and f.trick.has_method("mute"):
		return
	_sniff -= dt
	if _sniff <= 0.0:
		_sniff = randf_range(6.0, 15.0)
		if f.hostile and state in [Friend.State.INVESTIGATE, Friend.State.PEEK]:
			var pitch := randf_range(0.85, 0.95)
			if f.voice.has("sniff"):
				f.voice.utter("sniff")
			else:
				_sfx.play("sniff", eye, 0.0, pitch)
	_sigh -= dt
	if _sigh <= 0.0:
		_sigh = randf_range(50.0, 120.0)
		if state in [Friend.State.ROUTINE, Friend.State.SOFA] and not _sfx.hum.playing:
			if f.voice.has("tired"):
				f.voice.utter("tired", -2.0)
			else:
				_sfx.play("sigh", eye, -4.0, 0.9)
	# Standing still, she moves her weight from one foot to the other.
	_shift -= dt
	if _shift <= 0.0:
		_shift = randf_range(8.0, 20.0)
		if f._speed < 0.5 and f.body.sit < 0.1 and Sfx.place_of(f.body.ground) in [Sfx.BEDROOM, Sfx.LIVING]:
			_sfx.play("creak", f.body.feet[randi() % 2], -10.0, randf_range(0.7, 0.9))


## Friendly, she hums at her chores all day. Otherwise only now and then, and it stops in
## the middle of a note when she notices something. The third tune is for pretending.
func _hum(dt: float, about: bool, pretending: bool) -> void:
	var f := _friend
	var on := pretending
	if f.phone_hums:
		on = true
	elif f.state == Friend.State.ROUTINE and not pretending and not f.quiet_feet and (not f.hostile or f.moods.now() in [Moods.FINE, Moods.BORED]):
		if _hum_left > 0.0:
			_hum_left -= dt
			on = true
		else:
			_hum_in -= dt * (1.0 if f.hostile else 8.0)
			if _hum_in <= 0.0:
				_hum_in = randf_range(30.0, 75.0)
				_hum_left = randf_range(14.0, 30.0)
				_sfx.hum.stream = f.voice.tune(["hum_a", "hum_b"][randi() % 2])
	elif not pretending:
		_hum_left = 0.0
	if pretending and not _was_pretending:
		_sfx.hum.stop()
		_sfx.hum.stream = f.voice.tune("hum_c")
	_was_pretending = pretending
	on = on and about and (f.phone_hums or not f.talking())
	if on != _sfx.hum.playing:
		_sfx.set_loop(_sfx.hum, on, -2.0)


## In a scene her feet go wherever it moves them, and nobody tells when one of them comes down.
## You hear it all the same: how hard from how fast it came, and on you as well as on the floor.
func _tread(dt: float) -> void:
	for i in 2:
		var at: Vector3 = _friend.body.feet[i]
		var by: float = (at.y - _foot_was[i]) / maxf(dt, 0.001)
		_foot_was[i] = at.y
		if absf(by) > 60.0 or _friend._swing_foot == i:
			_falls[i] = 0.0  # she was put there, or walks and tells it herself
			continue
		if by < -FALLS:
			_falls[i] = maxf(_falls[i], -by)
			_down[i] -= by * dt
			continue
		var fell: float = _falls[i]
		var deep: float = _down[i]
		_falls[i] = 0.0
		_down[i] = 0.0
		var heard_it := Engine.get_physics_frames() - _sfx.trod < 0.8 * Engine.physics_ticks_per_second
		var beside := Vector2(at.x - _sfx._ears.x, at.z - _sfx._ears.z).length() < 1.6 * Kitchen.K
		if deep > 0.35 and at.y < TOUCHES and not heard_it:
			var loud := lerpf(-9.0, 2.0, clampf(fell / 12.0, 0.0, 1.0))
			if beside:
				_sfx.tread(at, loud)
			else:
				_sfx.step(at, fell > 14.0, false, loud)
		elif by > FALLS and _rests[i] and beside and not heard_it:
			_sfx.play("foot_peel", at, 0.0, Sfx.vary(0.75, 0.9))
		_rests[i] = at.y < TOUCHES and absf(by) < 0.2


## Her clothes and her knees, when she goes down or gets up.
func _move(f: Friend) -> void:
	var now := [f.body.crouch, f.body.sit]
	var hip := f.body.ground + Vector3(0, 12, 0) * Kitchen.K
	for i in 2:
		if (now[i] > 0.12) != (_was[i] > 0.12):
			_sfx.play("cloth", hip, -2.0, randf_range(0.8, 0.95))
			if i == 0 and now[i] > _was[i]:
				_sfx.play("joint", hip, -4.0, 0.8)
				_sfx.play("kneel", f.body.ground, 0.0, Sfx.vary(0.9, 1.0))
	_was = now


# --- Loops ------------------------------------------------------------------

## Like _loop(), for one that has to fall silent before it moves somewhere else.
func _stand(p: AudioStreamPlayer3D, stream: AudioStream, pos: Vector3, volume: float, dt: float) -> void:
	if _loops[p] <= SILENT:
		_spots[p] = pos
	var there: bool = _spots[p] == pos
	_loop(p, stream, _spots[p], volume if there else SILENT, dt)


## Fades `p` to a volume, and swaps what it plays while it is silent.
func _loop(p: AudioStreamPlayer3D, stream: AudioStream, pos: Vector3, volume: float, dt: float, pitch := 1.0) -> void:
	var level: float = _loops[p]
	if p.stream != stream:
		volume = SILENT
		if level <= SILENT:
			p.stop()
			p.stream = stream
	level = move_toward(level, volume, dt * FADE if dt != INF else INF)
	_loops[p] = level
	if level <= SILENT:
		if p.playing:
			p.stop()
		return
	p.pitch_scale = pitch
	_sfx.carry(p, pos, level)
	if not p.playing:
		p.play()
