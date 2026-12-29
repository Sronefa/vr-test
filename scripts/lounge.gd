class_name Lounge
extends Node3D
## Everything in the living room that hurts without her meaning it: the heater, the
## loudspeaker, the record, the rocking chair, her flytraps and a candle. Every one of them
## gives a warning, and most can be cheated. Positions are in layout units.

const HEATER := Vector3(43.2, 0, 47)
const HEATER_WIDE := 10.0
const HEATER_REACH := 10.0
const HEATER_CYCLE := Vector2(20.0, 15.0)  # seconds off and on
const TICKING := 2.0  # seconds of warning

const SPEAKER := Vector3(97.5, 0, 41.2)  # the mouth of its port, on the floor
const PORT := Vector3(2.4, 1.7, 5.4)
const BEAT := 2.4
const BOOM := 0.3
const BOOM_REACH := 15.0

const DISC := Vector3(44.9, 13.0, 80.6)
const DISC_RADIUS := 2.9
const DISC_SPEED := 3.49  # radians a second: 33 turns a minute
const DISC_THROWS := 10.0  # metres a second, at most
const SONG := 100.0

const CHAIR := Vector3(102.4, 0, 53)
const CHAIR_SEAT := 8.0
const RUNNERS := 3.3  # on either side of the middle
const RUNNER := 7.0  # half its length
const CURVE := 22.0  # radius of the runners
const ROCK := 0.2
const ROCKS := 2.4  # radians a second

const POT := Vector3(103.2, 0, 71)
const TRAPS := [Vector3(97.6, 0, 69.4), Vector3(98.6, 0, 73.2), Vector3(102.6, 0, 76.2), Vector3(107.0, 0, 76.6)]
const HAIRS := 3
const HAIR_AT := 0.52  # from the middle of a trap
const HAIR_FEEL := 0.17
const FORGETS := 20.0  # seconds after which a touched hair no longer counts
const SHUT_FOR := 70.0

const CANDLE := Vector3(81, 7, 63.4)
const CANDLE_BURNS := 200.0

var tv := false  # set by Sofa
var music := 0.0  # seconds of the record left
var candle := 0.0  # seconds it still burns
var rock := 0.0  # how far the chair swings now
var plants: Array[Dictionary] = []  # each flytrap: pos, touched, last, shut, lobes, bait
var held := -1  # which flytrap has you
var _clock := 0.0
var _swing := 0.0
var _crushed := 0.0
var _hit := 0.0
var _boomed := false
var _told := 0.0
var _stage := 0
var _stage_time := 0.0
var _screen := StandardMaterial3D.new()
var _bars := Toon.room(Toon.Kind.METAL, Color("6a5a5e")).duplicate() as ShaderMaterial
var _cone: MeshInstance3D
var _disc := Node3D.new()
var _arm := Node3D.new()
var _chair := AnimatableBody3D.new()
var _flame := Node3D.new()


func _ready() -> void:
	_build_heater()
	_build_speaker()
	_build_player()
	_build_chair()
	_build_plants()
	_build_candle()
	settle()


func settle() -> void:
	tv = false
	music = 0.0
	candle = 0.0
	rock = 0.0
	_swing = 0.0
	held = -1
	for t in plants:
		t.touched = -1
		t.shut = 0.0
		_open_lobes(t, 1.0)
	_place_chair(0.0)


func lay_bait(add: Callable) -> void:
	for t in plants:
		if t.shut <= 0.0:
			add.call("sugar", t.pos * Kitchen.K + Vector3(0, 0.4, 0))


func tick(dt: float, player: Player, friend: Friend, items: Array, sfx: Sfx) -> void:
	_clock += dt
	_hit -= dt
	_crushed -= dt
	_told -= dt
	var here := Living.holds(player.global_position)
	var near: bool = here or is_visible_in_tree()
	_glow(dt, near, sfx)
	_boom(player, here, sfx)
	_spin(dt, near)
	_rock_chair(dt, player, friend, here, sfx)
	_burn_down(dt)
	if here or held >= 0:
		_feel(player, sfx)
	_digest(dt, player, items, sfx)


## The same for the heater alone, while something has hold of you and the rest of the house waits.
func glow_on(dt: float, sfx: Sfx) -> void:
	_clock += dt
	_glow(dt, true, sfx)


## 0 to 1: how much of what she would hear is lost in the noise.
func drowns(at: Vector3) -> float:
	if not Living.holds(at):
		return 0.0
	return 0.65 if tv else (0.45 if music > 0.0 else 0.0)


func hint(player: Player, text: String) -> void:
	if _told <= 0.0:
		_told = 6.0
		player.hinted.emit(text)


# --- Heat -----------------------------------------------------------------

func heater_on() -> float:
	var into := fmod(_clock, HEATER_CYCLE.x + HEATER_CYCLE.y) - HEATER_CYCLE.x
	return clampf(minf(into / 1.5, 1.0), 0.0, 1.0)


## 0 to 1, for skin at `at`.
func heat_at(at: Vector3) -> float:
	var p := at / Kitchen.K
	var out := 0.0
	var d := p - HEATER
	if d.x > -1.0 and d.x < HEATER_REACH + 1.5 and absf(d.z) < HEATER_WIDE / 2.0 + 0.4 and p.y < 9.0:
		out = heater_on() * clampf(1.25 - maxf(0.0, d.x - 1.4) / HEATER_REACH, 0.0, 1.0)
	if candle > 0.0 and p.y > CANDLE.y - 0.3 and p.y < CANDLE.y + 4.0:
		var gap := Vector2(p.x - CANDLE.x, p.z - CANDLE.z).length()
		if gap < 1.5:
			out = maxf(out, 0.8)
	return out


func _glow(_dt: float, near: bool, sfx: Sfx) -> void:
	if not near:
		return
	var into := fmod(_clock, HEATER_CYCLE.x + HEATER_CYCLE.y)
	var ticks := into > HEATER_CYCLE.x - TICKING and into < HEATER_CYCLE.x
	var beat := int(_clock * 5.0)
	if ticks and beat != _stage:
		_stage = beat
		sfx.play("pop", (HEATER + Vector3(0, 4, 0)) * Kitchen.K, -4.0, 2.4)
	_bars.set_shader_parameter("color", Color("6a5a5e").lerp(Color("ff6a2a"), heater_on()))


func _build_heater() -> void:
	var k := Kitchen.K
	var root := _root(HEATER)
	var white := Toon.room(Toon.Kind.PAINT, Color("f4f1ea"))
	var steel := Toon.room(Toon.Kind.METAL, Kitchen.STEEL)
	_put(root, Toon.bevel(Vector3(1.0, 7.4, 10.4), white), Vector3(-0.8, 4.6, 0))
	_put(root, Toon.bevel(Vector3(0.1, 6.0, 9.2), Toon.room(Toon.Kind.METAL, Color("e8d2b0"))), Vector3(-0.25, 4.7, 0))
	for y: float in [1.4, 7.9]:
		_put(root, Toon.bevel(Vector3(2.4, 0.5, 10.4), white), Vector3(0, y, 0))
	for z: float in [-5.0, 5.0]:
		_put(root, Toon.bevel(Vector3(2.4, 7, 0.4), white), Vector3(0, 4.6, z))
		_put(root, Toon.bevel(Vector3(3.4, 1.2, 0.7), Toon.room(Toon.Kind.METAL, Color("3a3d4e"))), Vector3(0, 0.6, z * 0.86))
	for y: float in [3.0, 4.7, 6.4]:
		var bar := Toon.cylinder(0.3, 9.4, _bars)
		bar.rotation.x = PI / 2.0
		_put(root, bar, Vector3(0.3, y, 0))
	for i in 12:
		_put(root, Toon.cylinder(0.05, 6, steel), Vector3(1.1, 4.6, -4.6 + 0.84 * i))
	_put(root, Toon.ball(0.4, Toon.room(Toon.Kind.PAINT, Color("e0405a"))), Vector3(1.0, 8.3, 4.2))
	Toon.fuse(root)
	_solid(Vector3(2.4, 7, 10.4), HEATER + Vector3(0, 4.7, 0), Layers.WORLD)
	for z: float in [-4.3, 4.3]:
		_solid(Vector3(3.4, 1.2, 0.7), HEATER + Vector3(0, 0.6, z), Layers.WORLD)


# --- The loudspeaker ------------------------------------------------------

func in_port(at: Vector3) -> bool:
	var d := at / Kitchen.K - SPEAKER
	return absf(d.x) < PORT.x / 2.0 and d.z < 0.1 and d.z > -PORT.z and d.y < PORT.y


## Bass, for as long as the film lasts. The port breathes in and out like a storm.
func _boom(player: Player, here: bool, sfx: Sfx) -> void:
	if not tv:
		_cone.position.z = 0.3
		_boomed = false
		return
	var into := fmod(_clock, BEAT)
	_cone.position.z = 0.3 + (0.35 * sin(into / BOOM * PI) if into < BOOM else 0.0)
	# Shapes and colours of a film.
	var scene := int(_clock / 1.7)
	var tint := Color.from_hsv(fposmod(scene * 0.618, 1.0), 0.45, 0.75 + 0.2 * sin(_clock * 3.1))
	_screen.albedo_color = _screen.albedo_color.lerp(tint, 0.2)
	if into >= BOOM:
		_boomed = false
		return
	if _boomed:
		return
	_boomed = true
	sfx.play("thud", SPEAKER * Kitchen.K, 4.0, 0.55)
	if not here:
		return
	if in_port(player.global_position):
		for h in player.hands:
			h.buzz(1.0, 0.3)
		player.health.damage(BodyHealth.Part.THORAX, 24.0, "the bass")
		player.health.damage(BodyHealth.Part.HEAD, 9.0, "the bass")
		if not player.health.dead:
			hint(player, "The bass goes right through you. OUT!")
	elif (player.global_position / Kitchen.K - SPEAKER).length() < BOOM_REACH * 0.6:
		for h in player.hands:
			h.buzz(0.4, 0.15)


func wind(at: Vector3) -> Vector3:
	var out := Vector3.ZERO
	var p := at / Kitchen.K
	if tv and fmod(_clock, BEAT) < BOOM and p.y < 4.0:
		var d := (p - SPEAKER + Vector3(0, 0, PORT.z)) * Vector3(1, 0, 1)
		var power := clampf(1.0 - (d.length() - PORT.z) / BOOM_REACH, 0.0, 1.0)
		if d.z > 0.0:
			out += d.normalized() * 13.0 * power
	if on_disc(at):
		var off := (p - DISC) * Vector3(1, 0, 1)
		var round_ := Vector3.UP.cross(off) * -DISC_SPEED
		out += ((round_ + off * 1.6) * Kitchen.K).limit_length(DISC_THROWS)
	return out


func _build_speaker() -> void:
	var k := Kitchen.K
	var root := _root(Vector3(SPEAKER.x, 0, 37.2))
	var dark := Toon.room(Toon.Kind.PAINT, Color("2b2d3c"))
	var inside := Toon.room(Toon.Kind.CLOTH, Color("4a4456"))
	var side_ := (7.4 - PORT.x) / 2.0
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (PORT.x + side_) / 2.0, PORT.y / 2.0, 0)
		_put(root, Toon.bevel(Vector3(side_, PORT.y, 8), dark), at)
		_solid(Vector3(side_, PORT.y, 8), Vector3(SPEAKER.x, 0, 37.2) + at, Layers.WORLD)
	_put(root, Toon.bevel(Vector3(7.4, 7.6, 8), dark), Vector3(0, PORT.y + 3.8, 0))
	_solid(Vector3(7.4, 7.6, 8), Vector3(SPEAKER.x, PORT.y + 3.8, 37.2), Layers.WORLD)
	var back := 8.0 - PORT.z
	_put(root, Toon.bevel(Vector3(PORT.x, PORT.y, back), inside), Vector3(0, PORT.y / 2.0, -4.0 + back / 2.0))
	_solid(Vector3(PORT.x, PORT.y, back), Vector3(SPEAKER.x, PORT.y / 2.0, 33.2 + back / 2.0), Layers.WORLD)
	for side: float in [-1.0, 1.0]:
		_put(root, Toon.bevel(Vector3(0.1, PORT.y, 0.3), Toon.room(Toon.Kind.METAL, Living.BRASS), 0.02), Vector3(side * PORT.x / 2.0, PORT.y / 2.0, 4.0))
	_put(root, Toon.bevel(Vector3(PORT.x + 0.2, 0.12, 0.3), Toon.room(Toon.Kind.METAL, Living.BRASS), 0.02), Vector3(0, PORT.y, 4.0))
	var ring := Toon.cylinder(2.7, 0.3, Toon.room(Toon.Kind.METAL, Color("6a6f86")))
	ring.rotation.x = PI / 2.0
	_put(root, ring, Vector3(0, 5.6, 4.0))
	var cone_root := Node3D.new()
	cone_root.position = Vector3(0, 5.6, 4.0)
	root.add_child(cone_root)
	_cone = Toon.cylinder(2.3, 0.4, Toon.room(Toon.Kind.CLOTH, Color("51495e")), 1.2)
	_cone.rotation.x = PI / 2.0
	cone_root.add_child(_cone)
	Toon.fuse(root, [cone_root])
	(get_parent().get_parent() as Kitchen)._cover(Rect2((SPEAKER.x - PORT.x / 2.0) * k, (SPEAKER.z - PORT.z) * k, PORT.x * k, PORT.z * k), PORT.y * k, Vector3(0, 0, 1))
	# The screen, here because it lights up.
	_screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen.albedo_color = Color("12141d")
	var glass := Toon.box(Vector3(25.6, 14.2, 0.06) * k, _screen)
	_put(self, glass, Vector3(75, Living.CABINET + 9.6, 36.1) * k)


func switch_tv(on: bool) -> void:
	tv = on
	if not on:
		_screen.albedo_color = Color("12141d")


## Switched off, it can still show a dim picture of the city, from 0 to 1. Does nothing to a
## running film.
func idle(amount: float) -> void:
	var picture: Texture2D = preload("res://props/light/street_night.png") if amount > 0.0 and not tv else null
	if _screen.albedo_texture != picture:
		_screen.albedo_texture = picture
		_screen.uv1_scale = Vector3(3, 2, 1)  # each side of a box uses a part of the picture
	if not tv:
		_screen.albedo_color = Color("12141d").lerp(Color.WHITE, minf(amount * 2.0, 1.0))


# --- The record -----------------------------------------------------------

func play_record() -> void:
	music = SONG


func on_disc(at: Vector3) -> bool:
	var d := at / Kitchen.K - DISC
	return music > 0.0 and absf(d.y) < 0.6 and Vector2(d.x, d.z).length() < DISC_RADIUS


func _spin(dt: float, near: bool) -> void:
	music = maxf(0.0, music - dt)
	if near:
		_arm.rotation.y = move_toward(_arm.rotation.y, 0.42 if music > 0.0 else 0.0, dt)
		if music > 0.0:
			_disc.rotate_y(-DISC_SPEED * dt)


func _build_player() -> void:
	var root := _root(Vector3(DISC.x, Living.SIDEBOARD, DISC.z))
	var wood := Living._wood()
	_put(root, Toon.bevel(Vector3(6.0, 0.8, 7.4), wood), Vector3(0, 0.4, 0.2))
	_solid(Vector3(6.0, 0.8, 7.4), Vector3(DISC.x, Living.SIDEBOARD + 0.4, DISC.z + 0.2), Layers.WORLD)
	# Low enough to step on, from a stack of singles on either side.
	for z: float in [-4.3, 4.7]:
		for i in 2:
			var single := Vector3((4.4 if z > 0.0 else 2.8) - 0.4 * i, 0.4, 1.4 - 0.7 * i)
			var at := Vector3(0.0 if z > 0.0 else -1.4, 0.2 + 0.4 * i, z + signf(-z) * 0.35 * i)
			_put(root, Toon.bevel(single, Toon.room(Toon.Kind.PAPER, [Color("ffd36a"), Color("d86a5a")][i], Color.WHITE, 0.8), 0.02), at)
			_solid(single, Vector3(DISC.x, Living.SIDEBOARD, DISC.z) + at, Layers.WORLD)
	_solid(Vector3(DISC_RADIUS * 1.75, 0.2, DISC_RADIUS * 1.75), DISC + Vector3(0, -0.1, 0), Layers.WORLD)
	_disc.position = Vector3(0, 0.9, 0)
	root.add_child(_disc)
	_put(_disc, Toon.cylinder(DISC_RADIUS, 0.16, Toon.room(Toon.Kind.METAL, Color("25222e"))), Vector3.ZERO)
	for r: float in [1.5, 2.1, 2.6]:
		var groove := TorusMesh.new()
		groove.inner_radius = r - 0.03
		groove.outer_radius = r + 0.03
		groove.rings = 24
		groove.ring_segments = 4
		_put(_disc, Toon.mesh(groove, Toon.room(Toon.Kind.METAL, Color("4a4658"))), Vector3(0, 0.07, 0))
	_put(_disc, Toon.cylinder(1.0, 0.18, Toon.room(Toon.Kind.PAPER, Color("e0705a"))), Vector3(0, 0.01, 0))
	_put(_disc, Toon.bevel(Vector3(0.9, 0.2, 0.3), Toon.room(Toon.Kind.PAPER, Color("fff8ea")), 0.02), Vector3(0.4, 0.02, 0))
	_put(_disc, Toon.cylinder(0.09, 0.6, Toon.room(Toon.Kind.METAL, Kitchen.STEEL)), Vector3(0, 0.2, 0))
	Toon.fuse(_disc)
	_arm.position = Vector3(2.5, 1.3, -3.0)
	root.add_child(_arm)
	_put(_arm, Toon.cylinder(0.4, 1.0, Toon.room(Toon.Kind.METAL, Kitchen.STEEL)), Vector3(0, -0.1, 0))
	_put(_arm, Toon.bevel(Vector3(0.16, 0.16, 4.2), Toon.room(Toon.Kind.METAL, Kitchen.STEEL), 0.03), Vector3(0, 0.3, 2.0))
	_put(_arm, Toon.bevel(Vector3(0.4, 0.5, 0.7), Toon.room(Toon.Kind.PAINT, Color("2b2d3c")), 0.05), Vector3(0, 0.1, 4.2))
	Toon.fuse(_arm)
	Toon.fuse(root, [_disc, _arm])


# --- The rocking chair ----------------------------------------------------

func nudge(how_far: float) -> void:
	if rock < how_far:
		rock = how_far


## How far above the floor a runner is, at a distance along it from the middle.
func runner_height(along: float, tilt: float) -> float:
	var d := along - CURVE * tilt
	return d * d / (2.0 * CURVE)


func _tilt() -> float:
	return rock * sin(_swing)


func _rock_chair(dt: float, player: Player, friend: Friend, here: bool, sfx: Sfx) -> void:
	if not friend.away and friend._speed > Kitchen.K and (friend.body.ground / Kitchen.K - CHAIR).length() < 13.0:
		nudge(ROCK * 0.7)
	if here and player.hands.any(func(h: Hand) -> bool: return h.climbing != null and h.climbing.has_meta("rocks")):
		nudge(0.06)
	if rock <= 0.0:
		return
	var before := _tilt()
	_swing += dt * ROCKS
	rock = maxf(0.0, rock * exp(-dt * 0.085) - dt * 0.0008)
	var tilt := _tilt()
	_place_chair(tilt)
	if signf(before) != signf(tilt) and rock > 0.04 and here:
		sfx.play("thud", CHAIR * Kitchen.K, -14.0, 1.7)
	if not here or _crushed > 0.0 or rock < 0.03 or player.health.dead:
		return
	var p := player.global_position / Kitchen.K - CHAIR
	var tall := 0.1 if player.prone else 0.3
	if p.y > 0.5 or absf(p.z) > RUNNER or minf(absf(p.x - RUNNERS), absf(p.x + RUNNERS)) > 0.36:
		return
	if runner_height(p.z, tilt) > tall:
		return
	_crushed = 1.5
	for h in player.hands:
		h.let_go()
		h.buzz(1.0, 0.6)
	sfx.play("crush", player.head(), 3.0)
	if player.prone:
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "a rocking chair")
		return
	for leg: int in BodyHealth.LEGS:
		player.health.damage(leg, 90.0, "a rocking chair")
	if not player.health.dead:
		player.knock_down()
		# It rolls you off to the side.
		player.global_position.x += (0.8 if absf(p.x) > RUNNERS else -0.8) * signf(p.x) * Kitchen.K


## It rolls on its runners, so the middle of their curve moves with it.
func _place_chair(tilt: float) -> void:
	var turn := Basis(Vector3.RIGHT, tilt)
	_chair.transform = Transform3D(turn, (CHAIR + Vector3(0, CURVE, CURVE * tilt) + turn * Vector3(0, -CURVE, 0)) * Kitchen.K)


func _build_chair() -> void:
	var k := Kitchen.K
	_chair.sync_to_physics = false
	_chair.collision_layer = Layers.WORLD
	_chair.collision_mask = 0
	add_child(_chair)
	var look := Node3D.new()
	look.scale = Vector3.ONE * k
	_chair.add_child(look)
	var wood := Toon.room(Toon.Kind.WOOD, Color("b5713c"), Color("7d4722"))
	for side: float in [-1.0, 1.0]:
		for i in 14:
			var z := -RUNNER + (i + 0.5) * RUNNER / 7.0
			var bit := Toon.bevel(Vector3(0.7, 0.6, 1.06), wood, 0.05)
			bit.rotation.x = -z / CURVE
			_put(look, bit, Vector3(side * RUNNERS, runner_height(z, 0.0) + 0.3, z))
		for z: float in [-3.6, 3.6]:
			_put(look, Toon.cylinder(0.4, CHAIR_SEAT - 0.8, wood, 0.32), Vector3(side * RUNNERS, CHAIR_SEAT / 2.0, z))
		_put(look, Toon.bevel(Vector3(0.9, 0.5, 8.4), wood), Vector3(side * 3.9, CHAIR_SEAT + 5.4, 0))
		_put(look, Toon.cylinder(0.3, 5.2, wood), Vector3(side * 3.9, CHAIR_SEAT + 2.7, -3.4))
		_put(look, Toon.cylinder(0.45, 18, wood, 0.35), Vector3(side * 3.6, CHAIR_SEAT + 8.4, 4.4 + 0.6))
	_put(look, Toon.bevel(Vector3(8.6, 0.8, 9.2), wood), Vector3(0, CHAIR_SEAT - 0.4, 0))
	_put(look, Toon.bevel(Vector3(7.2, 0.5, 7.4), Toon.room(Toon.Kind.CLOTH, Color("ffd3a0"), Color("d86a5a"), 0.9), 0.15), Vector3(0, CHAIR_SEAT + 0.05, -0.4))
	for i in 5:
		_put(look, Toon.bevel(Vector3(0.6, 14, 0.4), wood), Vector3(-2.4 + 1.2 * i, CHAIR_SEAT + 7, 4.8))
	for y: float in [8.0, 15.6]:
		_put(look, Toon.bevel(Vector3(7.8, 1.6, 0.6), wood), Vector3(0, CHAIR_SEAT + y, 5.0))
	# Knitting she has given up on hangs from the seat.
	_put(look, Toon.bevel(Vector3(3.0, 7.0, 0.2), Toon.room(Toon.Kind.CLOTH, Color("ff8fab"), Color("fff0f3"), 0.5), 0.02), Vector3(1.0, CHAIR_SEAT - 3.4, -4.75))
	Toon.fuse(look)
	for part: Array in [[Vector3(8.6, 0.9, 9.2), Vector3(0, CHAIR_SEAT - 0.35, 0)], [Vector3(7.8, 17, 0.7), Vector3(0, CHAIR_SEAT + 8, 5.0)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[0] * k
		shape.shape = box
		shape.position = part[1] * k
		_chair.add_child(shape)
	var rope := _solid(Vector3(3.0, CHAIR_SEAT - 0.3, 0.3), CHAIR + Vector3(1.0, CHAIR_SEAT / 2.0, -4.75), Layers.CLIMB)
	rope.set_meta("mantle", (CHAIR_SEAT + 0.3) * k)
	rope.set_meta("inward", Vector3(0, 0, 1.7))
	rope.set_meta("rocks", true)


# --- Flytraps -------------------------------------------------------------

## Three hairs stand in each. The first one you brush does nothing. The second closes it.
func _feel(player: Player, sfx: Sfx) -> void:
	if held >= 0 or player.health.dead:
		return
	var p := player.global_position / Kitchen.K
	for t in plants:
		if t.shut > 0.0 or p.distance_to(t.pos) > 1.3 or p.y > 0.8:
			continue
		if t.touched >= 0 and _clock - t.last > FORGETS:
			t.touched = -1
		for i in HAIRS:
			if i == t.touched or p.distance_to(hair(t, i)) > HAIR_FEEL:
				continue
			sfx.play("pop", t.pos * Kitchen.K, -4.0, 2.6)
			if t.touched < 0:
				t.touched = i
				t.last = _clock
				hint(player, "A hair on the leaf trembles. Don't touch another one.")
				return
			_close_on(t, player, sfx)
			return


static func hair(t: Dictionary, i: int) -> Vector3:
	var a := 0.6 + i * TAU / HAIRS
	return t.pos + Vector3(cos(a), 0, sin(a)) * HAIR_AT


func _close_on(t: Dictionary, player: Player, sfx: Sfx) -> void:
	t.shut = SHUT_FOR
	t.touched = -1
	held = plants.find(t)
	player.stuck = 1.0
	player.global_position = Vector3(t.pos.x * Kitchen.K, player.global_position.y, t.pos.z * Kitchen.K)
	sfx.play("slap", t.pos * Kitchen.K, 4.0, 0.6)
	for h in player.hands:
		h.let_go()
		h.buzz(1.0, 0.5)
	_told = 0.0
	hint(player, "SNAP. It thinks you're a fly. Yank your arms!")


func _digest(dt: float, player: Player, _items: Array, _sfx: Sfx) -> void:
	for i in plants.size():
		var t := plants[i]
		if t.shut <= 0.0:
			continue
		if i != held:
			t.shut = maxf(0.0, t.shut - dt)
		_open_lobes(t, clampf((3.0 - t.shut) / 3.0, 0.0, 1.0) if i != held else 0.0)
	if held < 0:
		return
	var gone: bool = (player.global_position / Kitchen.K - plants[held].pos).length() > 2.0
	if player.stuck <= 0.0 or player.health.dead or gone:
		if not gone and not player.health.dead:
			player.velocity = Vector3(-2.5, 3.0, 0)
		held = -1
		player.fx.set_layer("leaf", 0.0)
		return
	player.velocity = Vector3.ZERO
	player.fx.set_layer("leaf", 0.55, Color(0.35, 0.1, 0.16))
	if _hit <= 0.0:
		_hit = 0.8
		player.health.damage([BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM][randi() % 6], 4.5, "a houseplant")


func _open_lobes(t: Dictionary, open: float) -> void:
	for i in 2:
		(t.lobes[i] as Node3D).rotation.x = (1.0 if i == 0 else -1.0) * lerpf(1.35, 0.12, open)


func _build_plants() -> void:
	var k := Kitchen.K
	var root := _root(POT)
	var clay := Toon.room(Toon.Kind.PAINT, Color("d9774f"))
	var leaf := Toon.room(Toon.Kind.PAINT, Color("6fb34f"))
	var red := Toon.room(Toon.Kind.CLOTH, Color("e0506a"), Color("f0859a"), 0.3)
	_put(root, Toon.cylinder(2.7, 3.0, clay, 3.4), Vector3(0, 1.5, 0))
	_put(root, Toon.cylinder(3.6, 0.6, clay), Vector3(0, 3.0, 0))
	_put(root, Toon.cylinder(3.2, 0.1, Toon.room(Toon.Kind.CLOTH, Color("5a4338"))), Vector3(0, 3.3, 0))
	_solid(Vector3(5.6, 3.3, 5.6), POT + Vector3(0, 1.65, 0), Layers.WORLD)
	for i in 9:
		# Small traps that never reached the floor.
		var a := i * TAU / 9.0 + 0.3
		var way := Vector3(cos(a), 0, sin(a))
		_strut(root, Vector3(0, 3.2, 0) + way * 0.6, way * 2.4 + Vector3(0, 6.0 + sin(i * 2.0), 0), 0.24, leaf)
		var pad := Toon.ball(0.8, red)
		pad.scale = Vector3(1, 0.3, 1)
		_put(root, pad, way * 2.5 + Vector3(0, 6.2 + sin(i * 2.0), 0))
	for at: Vector3 in TRAPS:
		var from := at - POT
		_strut(root, Vector3(0, 3.3, 0) + from.normalized() * 1.0, from * 0.55 + Vector3(0, 4.4, 0), 0.34, leaf)
		_strut(root, from * 0.55 + Vector3(0, 4.4, 0), from - from.normalized() * 1.2 + Vector3(0, 0.15, 0), 0.34, leaf)
		var trap := _root(at)
		trap.rotation.y = atan2(from.x, from.z) + PI / 2.0
		var lobes: Array[Node3D] = []
		for side: float in [1.0, -1.0]:
			var lobe := Node3D.new()
			lobe.position.y = 0.05
			trap.add_child(lobe)
			var pad := Toon.ball(1.0, red)
			pad.scale = Vector3(1.25, 0.05, 0.62)
			_put(lobe, pad, Vector3(0, 0, -side * 0.6))
			var back := Toon.ball(1.0, leaf)
			back.scale = Vector3(1.32, 0.05, 0.66)
			_put(lobe, back, Vector3(0, -0.02, -side * 0.62))
			for i in 9:
				var tooth := Toon.cylinder(0.05, 0.55, leaf, 0.01)
				var x := -1.0 + 0.25 * i
				tooth.rotation.x = -side * 1.1
				_put(lobe, tooth, Vector3(x * 1.1, 0.12, -side * (0.62 + 0.62 * sqrt(maxf(0.0, 1.0 - x * x)))))
			Toon.fuse(lobe)
			lobes.append(lobe)
		var t := {pos = at, touched = -1, last = 0.0, shut = 0.0, lobes = lobes}
		plants.append(t)
		var hairs := Node3D.new()
		hairs.scale = Vector3.ONE * k
		add_child(hairs)
		for i in HAIRS:
			_put(hairs, Toon.cylinder(0.02, 0.5, Toon.mat(Color("ffe9a0")), 0.008), hair(t, i) + Vector3(0, 0.28, 0))
		Toon.fuse(hairs)
	Toon.fuse(root)
	(get_parent().get_parent() as Kitchen)._keep_off(96.4, 67.6, 12.4, 10.6)


# --- The candle -----------------------------------------------------------

func light_candle() -> void:
	candle = CANDLE_BURNS


func _burn_down(dt: float) -> void:
	candle = maxf(0.0, candle - dt)
	_flame.visible = candle > 0.0
	if _flame.visible:
		_flame.scale = Vector3(1, 1.0 + 0.12 * sin(_clock * 11.0) + 0.06 * sin(_clock * 27.0), 1) * Kitchen.K


func _build_candle() -> void:
	var root := _root(CANDLE)
	var wax := Toon.room(Toon.Kind.PAINT, Color("fff0d0"))
	_put(root, Toon.cylinder(1.5, 0.08, wax), Vector3(0, 0.04, 0))
	_put(root, Toon.cylinder(0.8, 1.7, wax, 0.74), Vector3(0, 0.85, 0))
	for i in 5:
		var a := i * 1.3
		var drip := Toon.ball(0.2, wax)
		drip.scale.y = 2.6
		_put(root, drip, Vector3(cos(a) * 0.76, 1.2 - 0.12 * i, sin(a) * 0.76))
	_put(root, Toon.cylinder(0.05, 0.4, Toon.mat(Color("2b2430"))), Vector3(0, 1.85, 0))
	Toon.fuse(root)
	_solid(Vector3(1.4, 1.7, 1.4), CANDLE + Vector3(0, 0.85, 0), Layers.WORLD)
	add_child(_flame)
	_flame.position = (CANDLE + Vector3(0, 1.9, 0)) * Kitchen.K
	for part: Array in [[0.32, Color("ff9a3a"), 0.45], [0.2, Color("fff2b0"), 0.35]]:
		var fire := Toon.ball(part[0], Bedroom._glow(part[1]))
		fire.scale = Vector3(1, 2.0, 1)
		_put(_flame, fire, Vector3(0, part[2], 0))


# --- Helpers --------------------------------------------------------------

func _root(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at * Kitchen.K
	root.scale = Vector3.ONE * Kitchen.K
	add_child(root)
	return root


func _put(parent: Node3D, m: MeshInstance3D, at: Vector3) -> void:
	m.position = at
	parent.add_child(m)


func _strut(parent: Node3D, from: Vector3, to: Vector3, radius: float, mat: Material) -> void:
	var m := Toon.cylinder(radius, from.distance_to(to), mat)
	m.basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	_put(parent, m, (from + to) / 2.0)


## Something to bump into or hold, without a look of its own.
func _solid(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size * Kitchen.K
	shape.shape = box
	body.add_child(shape)
	body.position = at * Kitchen.K
	add_child(body)
	return body
