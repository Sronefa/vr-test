class_name Player
extends CharacterBody3D
## The shrunken player: joystick movement, climbing, grabbing, crawling.
## Without a headset it falls back to mouse and keyboard for quick checks.

signal bled(pos: Vector3, strength: float)  # hard enough to splash
signal crashed(pos: Vector3)  # after a long fall, alive
signal noise(pos: Vector3, loudness: float)
signal touched_her(pos: Vector3)  # she feels where
signal made(what: String, pos: Vector3, loudness: float)  # the same noise, for her: see Ears
signal retched(bad: bool)  # from a smell
signal pinned
signal treated(kind: String, part: int)
signal consumed(kind: String)
signal hinted(text: String)
const TUMBLES := 1.1  # seconds without a say after a kick
var _tumbles := 0.0
signal drew(drawing: Drawing)  # and left it lying on the floor

const EYE_PRONE := 0.35
const PRONE_RANGE := Vector2(0.2, 0.5)  # how low and high your eyes can go while lying down
const EYES := 1.6  # height of your eyes when you stand
const EYE_CROUCHED := 1.02
const CROUCH_RANGE := Vector2(0.72, 1.14)
const HOLD_TO_CROUCH := 0.3  # seconds on the B button
const CROUCHED := 1.3  # metres a second
const LIFTS := Vector2(-0.8, 1.6)  # how far the height option goes down and up
const WALK := 2.2
const SPRINT := 5.5
const QUEASY := 0.3  # smell that you can't take quietly
const EMPTY := 5.0  # stamina at which you can't run any further
const RECOVERED := 25.0  # and at which you can again
const LOOK_STEP := deg_to_rad(15.0)  # up or down for each push of the right stick
const LOOK_AGAIN := 0.25  # seconds until the next step while you keep pushing
const LOOK_MOST := deg_to_rad(85.0)  # short of straight up or down, where the view would turn over
const GRAVITY := 9.8
const JUMP := 4.4

var health := BodyHealth.new()
var rest := Rest.new(self)  # sitting down
var flat := true
var active := false
var prone := false
var crouched := false  # knees bent, between standing and lying
var prone_dir := Vector3.FORWARD  # from the feet towards the head
const SKIN := 0.01  # metres between her skin and the nearest of your eyes: it may come this close
const EYE := 0.032  # from the middle of your head to one eye
const NEAR := 0.04
var _skin_at := INF
var is_pinned := false
var trampled := false  # on your back with her foot on you, so that you see what it does
const OVERHEAD := 0.75  # toes may reach over your face if they are this high above the floor
const UNDER := 0.62  # metres from your eyes to where the foot on you ends
var spin := Basis.IDENTITY  # something rolls you over: your whole view turns around your eyes
var close_up := 0.0  # 1 while her skin is right in front of you: then you get to see it
var leaning := Basis.IDENTITY  # the foot you stick to tilts, and all of you with it. See go_with()
var _with := Basis.IDENTITY
var _with_at := -9
var _leans_at := -9
var squashed := INF  # how high your eyes can get with her foot over your face
var flattened := 0.0  # 1 with nothing left of you but a stain
var dive := 0.0  # 1 while she holds you flat, head first
var held_by := -1  # the BodyHealth.Part her fingers have you by, or -1 for the middle of you
var one_leg := -1  # she only holds this one out: 0 left, 1 right
var legs_up := 0.0  # 1 while she holds your legs out in front of you
var wrapped_in := ""  # one of Sfx.AROUND, for a scene that moves what you are inside of
var held := false  # between her fingers: upright, and nothing under your feet
var pinned_parts: Array[int] = []
var hands: Array[Hand] = []
var neck := Node3D.new()  # tilts your room around your eyes when you look up or down with the stick
var origin := XROrigin3D.new()
var camera := XRCamera3D.new()
var fx := VisionFx.new()
var goo := FaceGoo.new()
var sfx: Sfx
var voice := OwnVoice.new(self)
var own: OwnBody  # your own character model, if there is a file for it
var model_error := ""
var dread := 0.0  # set by the game from what she is doing
var needs := Needs.new()
var mind := Mind.new()
var smell_from := Vector3.INF  # what a broken mind can't walk away from
var still_time := 0.0  # how long the player has been lying still
var carry := Carry.new()
var _belted_at := Vector3.ZERO  # where you were when the belt was put around you
var gadgets := Gadgets.new()  # what you have printed
var slick := 0.0  # how slippery the floor is here, set by the game
var _numb := [false, false]  # a hand that would like to grip and can't
var _refused := ""
var _refused_at := -10000
var _queasy := 2.5  # seconds until the smell makes you groan or gag
var push := Vector3.ZERO  # air dragging you along, set by the game
var drawn := Vector3.ZERO  # a step that your feet take by themselves, in metres a second, set by the game
var riding := false  # holding on to her clothes
var sliding := false  # down the kitchen roll, see PaperSlide
var driving: Car  # the toy car you sit in
var _seat_drop := 0.0  # from your real eyes to the seat
var _seat_high := 1.0  # metres of your eyes above where you are, in a car
var glued := false  # under her sole
var in_gum := false
var stuck := 0.0  # 1 when gum has just caught your foot, 0 when you are free
var mire := 0.0  # 1 with your feet in honey, and less while it wears off
var burrow := 0.0  # 1 with cloth up to your chest
var sticky := 0.0  # seconds that gum on your hands still holds on walls
var _aid := [0.0, 0.0]  # how far each hand is with bandaging
var _slipping := 0.0
var tremor := 0.0  # how much your hands shake
const BAR := 0.055  # length of a full bar on your wrist
const WARMS_UP := 60.0  # seconds
var cold := 0.0  # 1 when you are freezing to death
var weak := 0.0  # 1 just before you pass out
var marks := Marks.new()  # what she has put on you
var senses := Senses.new()  # and what she has ruined of them
var harm := EyeHarm.new(self)  # what you see of that
var in_water := false  # set by the game
var portion := 1.0  # how much was left of what you have just eaten
var lit := 1.0  # how much easier she sees you with a flame in your hand, set by the game
var _rinsed: Array[float] = [0.0, 0.0]
var lift := 0.0  # added to your real height, for playing seated or lying down
var floored := 0.0  # seconds until you can move again after a long fall
var limp := false  # dying: no control, but you can still look around

## What holds you up: the world, or only the walls around you while she carries the house.
var ground_layer := Layers.WORLD:
	set(value):
		ground_layer = value
		collision_mask = _stops()

var _shape := CollisionShape3D.new()
var _stand := CapsuleShape3D.new()
var _low := SphereShape3D.new()
var _bent := CapsuleShape3D.new()
var _fall_speed := 0.0
var _step_distance := 0.0
var _blink := 0.0
var _turning := false  # your view was turned, and your eyes are still closed
var _under := {from = Vector4.INF, yaw = 0.0, at = Vector3.ZERO}
var _eating := 0.0
var _snap_ready := true
var _look := 0.0  # how far the stick tilts the view, up is positive
var _look_way := Vector3.FORWARD  # the way it tilts, in your real room
var _look_wait := 0.0
var playing := false  # your left stick and the jump button go to the game on the television
var pressed := false  # you pushed that button
var _limber := 0.0  # seconds
var _spent := false  # the push that got you up doesn't also walk you off an edge
var _running := false  # one click keeps you running until you let go of the stick
var _no_run := ""  # why you can't run, once you have been told
var _clicked := false
var _winded := false
var _wheeze_timer := 0.0
const FLOORED := Vector2(24.0, 40.0)  # seconds on the floor after a long fall
var _faint_in := 10.0
const PALE := 0.25  # of the way to fainting: only from here on your heart races to keep up
const AIR := 8.0  # seconds you can hold your breath
var air := AIR
var out_of_breath := 0.0  # 0 calm, 1 gasping
var mouth_covered := false
var _gasping := false
var _body_parts: Array[MeshInstance3D] = []
var _board := Node3D.new()  # the little body on your left wrist
var _wrist: Array[MeshInstance3D] = []
var _bars: Array[MeshInstance3D] = []
var _gauge := Node3D.new()  # what the bars sit on
var _pitch := 0.0
var scrolling := false  # you hold the mouse of a computer
var forced_wheel := 0.0  # set by tests
var _flat_pull := [0.0, 0.0]
var _head_last := Vector3.ZERO
var _head_moving := Vector3.ZERO
var _head_speed := 0.0
const CLOSING := 0.2  # seconds in which a fist that closed a little too early still catches hold
var _closing := [0.0, 0.0]
var _sunk := 0.0  # how far lying down lowers the view
var _was_low := false
var _b_held := -1.0  # seconds that B is down, or -1
var _hold_view := 0.0  # seconds left of keeping your place after the headset was recentred
var _hold_yaw := 0.0


func _stops() -> int:
	return ground_layer | Layers.FOOT | (Layers.LEDGE if ground_layer == Layers.WORLD else 0)


func setup(use_flat: bool, sounds: Sfx) -> void:
	flat = use_flat
	sfx = sounds
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = _stops()
	floor_snap_length = 0.15
	_stand.radius = 0.22
	_stand.height = 1.6
	_low.radius = 0.22
	_bent.radius = 0.22
	_bent.height = 1.1
	add_child(_shape)
	add_child(neck)
	neck.add_child(origin)
	origin.add_child(camera)
	origin.current = true
	camera.near = NEAR
	camera.far = 150.0 * Kitchen.K
	camera.current = true
	camera.add_child(fx)
	goo.player = self
	goo.sfx = sfx
	camera.add_child(goo)
	camera.add_child(harm)
	if flat:
		camera.position.y = 1.6
		camera.fov = 85.0
	for i in 2:
		var h := Hand.new()
		h.setup(i, flat)
		origin.add_child(h)
		hands.append(h)
		if flat:
			h.position = Vector3(-0.25 + 0.5 * i, 1.3, -0.4)
		else:
			h.button_pressed.connect(_on_button.bind(i))
	add_child(voice)
	add_child(carry)
	add_child(gadgets)
	gadgets.setup(self)
	_build_body()
	own = OwnBody.create()
	model_error = Rig.last_error
	if own != null:
		add_child(own)
		for h in hands:
			h.show_glove(false)
	_build_wrist()
	_apply_shape()
	Toon.by_lamp(self)


func reset(pos: Vector3, yaw: float) -> void:
	health = BodyHealth.new()
	needs = Needs.new()
	mind = Mind.new()
	marks = Marks.new()
	senses = Senses.new()
	harm.rest()
	rest.fresh()
	cold = 0.0
	carry.clear()
	gadgets.reset()
	put(pos, yaw)


## Somewhere else at once, just as you are.
func put(pos: Vector3, yaw: float) -> void:
	rest.leave()
	rest.soon = -1
	gadgets.loose()
	smell_from = Vector3.INF
	still_time = 0.0
	air = AIR
	_gasping = false
	_eating = 0.0
	_aid = [0.0, 0.0]
	slick = 0.0
	stuck = 0.0
	floored = 0.0
	trampled = false
	squashed = INF
	flattened = 0.0
	spin = Basis.IDENTITY
	leaning = Basis.IDENTITY
	_with_at = -9
	sticky = 0.0
	mire = 0.0
	burrow = 0.0
	riding = false
	sliding = false
	if driving != null:
		driving.vacate()
	glued = false
	in_gum = false
	in_water = false
	push = Vector3.ZERO
	drawn = Vector3.ZERO
	global_position = pos
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	for h in hands:
		h.let_go()
		h.drop(Vector3.ZERO)
	for h in hands:
		h.trapped = null
		h.pushed = Vector3.ZERO
	free_from_pin()
	limp = false
	dread = 0.0
	prone = false
	crouched = false
	_apply_shape()
	if flat:
		_pitch = 0.0
		camera.rotation = Vector3.ZERO
	origin.rotation.y = yaw - (0.0 if flat else camera.rotation.y)
	origin.position = Vector3(0, lift, 0)
	if _look != 0.0:
		_tilt()
		origin.rotate_y(facing().signed_angle_to(Vector3.FORWARD.rotated(Vector3.UP, yaw), Vector3.UP))
	_recentre()
	_running = false
	_winded = false
	fx.clear()
	if own != null:
		own.settle(facing())


## Your eyes seen from your body. The tilt turns around them, so it never moves them.
func _eyes() -> Vector3:
	return origin.transform * camera.position


## Both your eyes, in the world. What is beside you is nearer to one of them than to the
## middle of your head.
func eyes() -> Array[Vector3]:
	var half := camera.global_basis.x.normalized() * EYE
	return [head() - half, head() + half]


## Her skin is this near to one of your eyes, in metres. Call it every tick: what is nearer
## than the camera's near plane would be cut open, so that comes nearer too.
func skin_near(metres: float) -> void:
	_skin_at = minf(_skin_at, metres)


func _bring_near(dt: float) -> void:
	var want := clampf(_skin_at / 3.0, 0.003, NEAR)
	var gap := minf(want, move_toward(camera.near, NEAR, dt * 0.05))
	if gap != camera.near:
		# Set alone, `near` never reaches the renderer.
		camera.set_perspective(camera.fov, gap, camera.far)
	_skin_at = INF


## Everything that can be heard of you goes through here. What it is called decides how much it
## tells her, see Ears.KINDS. `loudness` is for whoever only feels or half hears it.
func sound(what: String, pos: Vector3, loudness: float) -> void:
	noise.emit(pos, loudness)
	made.emit(what, pos, loudness)


func head() -> Vector3:
	return camera.global_position


func facing() -> Vector3:
	var f := -camera.global_basis.z
	# Looking straight up or down leaves no flat direction, so use the top of the head.
	if Vector2(f.x, f.z).length() < 0.2:
		f = camera.global_basis.y * signf(-f.y)
	return Vector3(f.x, 0, f.z).normalized()


## Where your chest points. It can lag behind the way you look.
func front() -> Vector3:
	return own.heading if own != null else facing()


## 0 when frozen, about 1 when running or waving about.
func motion() -> float:
	var hand_speed := maxf(hands[0].velocity.length(), hands[1].velocity.length())
	return clampf(velocity.length() / SPRINT + hand_speed * 0.15, 0.0, 1.0)


func hand_speed() -> float:
	return maxf(maxf(hands[0].velocity.length(), hands[1].velocity.length()), _head_speed)


## How hard you fight a foot that holds you down: flailing helps a little, shoving at
## her toes with your hands, back past your own hips, helps twice as much.
func struggle_speed() -> float:
	var best := hand_speed()
	var away := -prone_dir
	for h in hands:
		var back := away.dot(h.global_position - head())
		var shove := h.velocity.dot(away) + maxf(0.0, h.velocity.y) * 0.5
		if is_pinned and back > 0.15 and shove > 0.5 and health.can_grip(h.index):
			best = maxf(best, shove * 2.0)
			h.buzz(0.5, 0.05)
	return best


## Points along each body part, in BodyHealth.Part order: on the model you wear, or a guess without one.
func body_points() -> Array:
	return own.parts() if own != null and own.fresh(self) else _guess_points()


## Where her fingers take hold of you.
func middle() -> Vector3:
	if held_by >= 0:
		var limb: PackedVector3Array = body_points()[held_by]
		var on := limb[0].lerp(limb[1], 0.6) if held_by < BodyHealth.Part.L_LEG or health.gone[held_by] else limb[2]
		if on.distance_to(head()) < 2.0:
			return on
	var waist: PackedVector3Array = body_points()[BodyHealth.Part.STOMACH]
	var at := waist[0].lerp(waist[waist.size() - 1], 0.3 + 0.7 * dive)
	return at if at.distance_to(head()) < 1.4 else head() - Vector3(0, 0.6, 0)


## Nearest gap between your body and any of `points`, which lie on something's skin.
func gap_to(points: PackedVector3Array) -> float:
	var best := INF
	var parts := body_points()
	for part in parts.size():
		var line: PackedVector3Array = parts[part]
		for i in line.size() - 1:
			for p in points:
				best = minf(best, p.distance_to(Geometry3D.get_closest_point_to_segment(p, line[i], line[i + 1])) - Footprint.THICK[part])
	return best


func _guess_points() -> Array:
	var up := Vector3.UP
	var h := head()
	var down := -up
	if prone:
		down = -prone_dir
		h.y = global_position.y + 0.2
	var side := down.cross(up) if prone else facing().cross(up)
	var length := 1.7 if prone else maxf(0.6, h.y - global_position.y)
	var s := length / 1.7
	var out := []
	out.append(PackedVector3Array([h, h - down * 0.1 * s, h + down * 0.08 * s]))
	out.append(PackedVector3Array([h + down * 0.25 * s, h + down * 0.35 * s, h + down * 0.45 * s]))
	out.append(PackedVector3Array([h + down * 0.55 * s, h + down * 0.65 * s, h + down * 0.75 * s]))
	for i in 2:
		var shoulder := h + down * 0.25 * s + side * (0.2 if i == 1 else -0.2)
		var hand := hands[i].global_position
		out.append(PackedVector3Array([shoulder, shoulder.lerp(hand, 0.35), shoulder.lerp(hand, 0.7), hand]))
	for i in 2:
		var hip := h + down * 0.85 * s + side * (0.1 if i == 1 else -0.1)
		out.append(PackedVector3Array([hip, hip + down * 0.28 * s, hip + down * 0.55 * s, hip + down * 0.82 * s]))
	return out


## Her foot landed. Returns true if it touched the player.
func take_foot(centre: Vector3, yaw: float, force: float, source: String, side := 1) -> bool:
	if not active or health.dead or is_pinned:
		return false
	if absf(global_position.y - centre.y) > 1.5:
		return false
	var cover := Footprint.coverage(body_points(), centre, yaw, side)
	var touched: float = cover.max()
	if not prone:
		# An outstretched hand is brushed aside, not trapped.
		touched = maxf(maxf(cover[0], cover[1]), maxf(cover[2], maxf(cover[5], cover[6])))
	if touched <= 0.0:
		return false
	for h in hands:
		h.let_go()
	if not prone:
		# You throw yourself aside, so near the edge only your legs are caught. But you don't
		# get anywhere: down you go, where you stood.
		var stood := global_position
		var out := Footprint.way_out(global_position, centre, yaw, side)
		_blink = 1.0
		_set_prone(true, out.normalized())
		collision_mask = ground_layer
		move_and_collide(out.normalized() * minf(Footprint.DIVE, out.length() + Footprint.CLEAR))
		# The body you see only gets there on the next frame.
		cover = Footprint.coverage(_guess_points(), centre, yaw, side)
		global_position = stood
	# Whatever is left of you lies along her foot, with your head at her toes.
	lie_back(Footprint.heel_way(yaw))
	sfx.play("crush", head(), 3.0, randf_range(0.92, 1.06))
	for h in hands:
		h.buzz(1.0, 0.5)
	health.crush(cover, force, source)
	bled.emit(global_position, clampf(force / 300.0, 0.0, 1.0))
	if health.dead:
		return true
	pinned_parts.clear()
	for i in cover.size():
		if cover[i] > 0.0:
			pinned_parts.append(i)
			health.compressed[i] = true
	if not pinned_parts.is_empty():
		is_pinned = true
		squashed = 0.3
		velocity = Vector3.ZERO
		collision_mask = ground_layer
		pinned.emit()
	return true


## On your back, looking along your own body. `feet` is the way your legs point. Your view
## turns behind closed eyes.
func lie_back(feet: Vector3) -> void:
	feet = (feet * Vector3(1, 0, 1)).normalized()
	_set_prone(true, -feet)
	trampled = true
	var off := facing().signed_angle_to(feet, Vector3.UP)
	if absf(off) > 0.35:
		_blink = maxf(_blink, 1.6)
		_turning = true
		fx.blackout = 1.0
		var pivot := _eyes()
		origin.rotate_y(off)
		var shift := pivot - _eyes()
		origin.position += Vector3(shift.x, 0, shift.z)
		_tilt()
	if own != null:
		own.settle(feet)


## Where the middle of a foot has to be to lie on your body and not on your face.
func under_foot(yaw: float, side := 1) -> Vector3:
	var feet := -prone_dir if prone else facing()
	var eye := head() * Vector3(1, 0, 1)
	var from := Vector4(eye.x, eye.z, feet.x, feet.z)
	if from.distance_to(_under.from) < 0.03 and absf(yaw - _under.yaw) < 0.01:
		return _under.at
	var across := feet.cross(Vector3.UP) * 0.22
	var at := Footprint.landing(eye + feet * UNDER, yaw, side)
	for i in 160:
		var clear := true
		for n in 5:
			for off: float in [-1.0, 0.0, 1.0]:
				if Footprint.under(eye + feet * UNDER * n / 4.0 + across * off, at, yaw, side) < OVERHEAD:
					clear = false
		if clear:
			break
		at += feet * 0.1
	_under = {from = from, yaw = yaw, at = at}
	return at


## The middle of what lies under her foot then.
func under_middle() -> Vector3:
	return (head() - prone_dir * 1.1) * Vector3(1, 0, 1)


func free_from_pin() -> void:
	is_pinned = false
	held = false
	held_by = -1
	one_leg = -1
	squashed = INF
	legs_up = 0.0
	dive = 0.0
	pinned_parts.clear()
	health.compressed.fill(false)
	collision_mask = _stops()


func _physics_process(dt: float) -> void:
	_read_flat_input(dt)
	_bring_near(dt)
	_come_level(dt)
	_tilt()
	for h in hands:
		h.track(dt)
	goo.tick(dt)
	_head_moving = Hand.smooth(_head_moving, (camera.position - _head_last) / dt, dt)
	_head_speed = _head_moving.length()
	_head_last = camera.position
	if _hold_view > 0.0:
		_hold_view -= dt
		_keep_place()
	if driving != null and (held or limp or health.dead):
		driving.vacate()
	if limp and not is_pinned and not held:
		velocity = Vector3(0, velocity.y - GRAVITY * dt, 0)
		move_and_slide()
	carry.follow(head(), prone_dir if prone else front(), global_position.y, prone,
		own.waist(self) if own != null else Transform3D.IDENTITY)
	_belted_at = global_position
	if rest.soon >= 0 and active and is_on_floor():
		rest.begin(rest.soon)
		rest.soon = -1
	if rest.on and (not active or held or is_pinned or riding or glued or limp or prone or floored > 0.0 or stuck > 0.0):
		rest.leave()
	if not active or is_pinned or glued or floored > 0.0:
		gadgets.loose()
	if crouched and (not active or prone or rest.on or held or is_pinned or riding or sliding or glued or limp or floored > 0.0):
		crouched = false
		_was_low = false
		_apply_shape()
	if not active:
		_b_held = -1.0
		return
	_hold_b(dt)
	if _limber > 0.0:
		_limber -= dt
		if _limber <= 0.0:
			health.stamina_modifiers.erase("limber")
	health.on_the_floor = prone or rest.low()
	if floored > 0.0:
		_lie_there(dt)
		return
	if _tumbles > 0.0 and not is_pinned and driving == null:
		_tumble(dt)
		return
	gadgets.tick(dt)
	_update_grips(dt)
	_craft(dt)
	_gum(dt)
	_first_aid(dt)
	_clean_up(dt)
	_eat(dt)
	_breathe(dt)
	_look_up_or_down(dt)
	still_time = still_time + dt if prone and motion() < 0.05 else 0.0
	if driving != null:
		_turn()
		driving.ride(dt)
		return
	if is_pinned or glued:
		return
	if health.locomotion() == BodyHealth.Move.CRAWL and not prone and not rest.on:
		_set_prone(true, facing())
	if rest.on:
		_turn()
		rest.tick(dt)
		return
	if trampled and (velocity * Vector3(1, 0, 1)).length() > 0.1:
		_set_prone(true, facing())  # over onto your belly again
	if prone and not trampled:
		# Lying still, you can look back at your own legs without rolling over.
		if prone_dir.dot(facing()) > 0.2 or Vector2(velocity.x, velocity.z).length() > 0.1:
			prone_dir = prone_dir.slerp(facing(), minf(1.0, 2.0 * dt)).normalized() \
				if prone_dir.dot(facing()) > -0.95 else facing()
	if not riding:
		_recentre()
	_turn()
	if sliding:
		_fall_speed = 0.0
		for h in hands:
			if h.climbing != null:
				h.let_go()
		return
	if gadgets.reel(dt):
		return
	if _climb(dt):
		return
	_walk(dt)


func _process(dt: float) -> void:
	_blink = maxf(0.0, _blink - dt * 4.0)
	_update_height(dt)
	_tilt()
	var fear := clampf((dread - 0.35) * 1.4, 0.0, 1.0)
	cold = maxf(0.0, cold - dt / WARMS_UP)
	tremor = move_toward(tremor, maxf(maxf(fear, maxf(cold, health.faint() * 0.8)), 0.7 if Mind.Scar.SHAKING in mind.scars else 0.0), dt)
	weak = move_toward(weak, maxf(clampf(mind.broken_for / Mind.BLACKOUT * 4.0 - 3.0, 0.0, 1.0),
		clampf(1.0 - needs.level.energy / 6.0, 0.0, 1.0)), dt * 0.5)
	_update_body(dt)
	_update_effects(dt)
	for h in hands:
		h.show_state(health.can_grip(h.index))


# --- Movement -------------------------------------------------------------

## Keep the body under the head when the player steps around their real room.
func _recentre() -> void:
	var d := _eyes()
	d.y = 0.0
	if d.length() < 0.001:
		return
	var start := global_position
	move_and_collide(d)
	global_position.y = start.y
	var moved := global_position - start
	origin.position -= moved
	# Leaning into furniture pushes the view back out of it.
	var left := d - moved
	if left.length() > 0.25:
		origin.position -= left.normalized() * (left.length() - 0.25)


## The headset's "recentre" button moves the real room, not you in the kitchen.
func hold_view() -> void:
	var f := facing()
	_hold_yaw = atan2(-f.x, -f.z)
	_hold_view = 0.15


func _keep_place() -> void:
	if _look != 0.0:
		_look_way = _real_way(_look_way)
		_tilt()
	var f := facing()
	origin.rotate_y(angle_difference(atan2(-f.x, -f.z), _hold_yaw))
	var off := -_eyes()
	origin.position += Vector3(off.x, 0, off.z)


# --- In a toy car ---------------------------------------------------------

func sit_in(car: Car) -> void:
	rest.leave()
	gadgets.loose()
	prone = false
	crouched = false
	trampled = false
	_was_low = false
	_apply_shape()
	for h in hands:
		h.let_go()
	driving = car
	velocity = Vector3.ZERO
	_running = false
	_blink = 1.0
	if flat:
		_pitch = 0.0
		camera.rotation = Vector3.ZERO
	var f := facing()
	origin.rotate_y(angle_difference(atan2(-f.x, -f.z), car.yaw() + car.seat_yaw()))
	_seat_high = car.eye().y - car.cockpit.p.floor
	_seat_drop = _seat_high - camera.position.y
	origin.position.y = _seat_drop
	var off := -_eyes()
	origin.position += Vector3(off.x, 0, off.z)
	sit_at(car.global_transform * car.eye())


## Your eyes belong at `at`, in the world. Your own head still moves them, but not through
## the metal.
func sit_at(at: Vector3) -> void:
	var lean := origin.global_position + origin.global_basis * camera.position - (global_position + Vector3(0, _seat_high, 0))
	var here := lean.rotated(Vector3.UP, -driving.yaw() - driving.seat_yaw())
	var most := driving.cockpit.room()
	var kept := here.clamp(most.position, most.end)
	if not kept.is_equal_approx(here):
		var back := (kept - here).rotated(Vector3.UP, driving.yaw() + driving.seat_yaw())
		origin.position += back
		_seat_drop += back.y
	global_position = at - Vector3(0, _seat_high, 0)


func turn_with(angle: float) -> void:
	origin.rotate_y(angle)
	origin.position = origin.position.rotated(Vector3.UP, angle)
	_tilt()


func get_out(spot: Vector3, yaw: float) -> void:
	driving = null
	global_position = spot
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	_blink = 1.0
	origin.position.y = lift
	var off := -_eyes()
	origin.position += Vector3(off.x, 0, off.z)
	if own != null:
		own.settle(facing())


## Lying down lowers the view once. From there your own head still moves it, because
## a view that doesn't follow the head makes people sick.
func _update_height(dt: float) -> void:
	var target := lift
	if driving != null:
		_was_low = false
		origin.position.y = _seat_drop
		return
	var low := is_low()
	if low:
		if not _was_low:
			_sunk = (rest.eye() if rest.low() else (EYE_CROUCHED if crouched else EYE_PRONE)) - camera.position.y
		var eye := camera.position.y + _sunk
		var most := rest.eyes() if rest.low() else (CROUCH_RANGE if crouched else PRONE_RANGE)
		_sunk += clampf(eye, minf(most.x, squashed), minf(most.y, squashed)) - eye
		target = _sunk
	_was_low = low
	origin.position.y = lerpf(origin.position.y, target, minf(1.0, dt * 14.0))


func is_low() -> bool:
	return (prone or crouched or is_pinned or rest.low()) and not held


## More stamina for a while.
func limber(by: float, seconds: float) -> void:
	health.stamina_modifiers["limber"] = by
	_limber = seconds


## Down on the floor for a break, see Rest.
func sat_down() -> void:
	_blink = 0.9
	_was_low = false
	_running = false
	velocity = Vector3.ZERO
	_apply_shape()
	if own != null:
		own.settle(rest.way)


func stood_up() -> void:
	_spent = raw_stick().length() >= 0.2
	_blink = maxf(_blink, 0.7)
	if not prone and not held and not is_pinned and is_inside_tree() and active and not _room_to_stand():
		_set_prone(true, facing())
	_apply_shape()


## The game stood still while you moved in your real room. Your view goes back to where it
## was, and your hands keep what they held.
func wake_from_pause(eye: Vector3, way: Vector3) -> void:
	_tilt()
	origin.rotate_y(facing().signed_angle_to(way, Vector3.UP))
	var off := eye - global_position - _eyes()
	origin.position += Vector3(off.x, 0, off.z)
	if not is_low():
		origin.position.y = lift
	_tilt()
	_head_last = camera.position
	_head_moving = Vector3.ZERO
	_head_speed = 0.0
	for h in hands:
		h.wake_from_pause()
	if not flat and hands.any(func(h: Hand) -> bool: return h.kept):
		hinted.emit("Your hands still hold on.\nSqueeze the grips to take over.")


func _stick() -> Vector2:
	if _spent and raw_stick().length() < 0.2:
		_spent = false
	return Vector2.ZERO if playing or _spent else raw_stick()


func raw_stick() -> Vector2:
	if flat:
		return Vector2(
			float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))).limit_length()
	var v := hands[0].get_vector2("primary")
	return v if v.length() > 0.15 else Vector2.ZERO


## The right stick as the wheel of a mouse: -1 to 1, and up is up.
func wheel() -> float:
	if flat:
		return float(Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_DOWN))
	var y := forced_wheel if forced_wheel != 0.0 else hands[1].get_vector2("primary").y
	return y if absf(y) > 0.2 else 0.0


## Click the left stick once and you run until you let go of it. Pushing it over while
## pressing it in is hard on the thumb, so the left trigger does it too.
func _wants_sprint(stick: Vector2) -> bool:
	if flat:
		return Input.is_key_pressed(KEY_SHIFT) and stick != Vector2.ZERO
	var left := hands[0]
	var click := left.is_button_pressed("primary_click") and stick != Vector2.ZERO
	if stick == Vector2.ZERO:
		_running = false
	elif click and not _clicked:
		_running = not _running
	_clicked = click
	return _running or stick != Vector2.ZERO and not left.gripping and left.get_float("trigger") > 0.6


## What keeps you from running, or "".
func _too_much() -> String:
	if health.locomotion() != BodyHealth.Move.NORMAL:
		return "Your legs are too hurt to run"
	if prone or crouched:
		return "Stand up to run"
	if health.faint() > 0.5:
		return "You have lost too much blood to run"
	if hauling() and not hands[0].item.is_computer() or towing():
		return "Too heavy to run with"
	return "Out of breath" if _winded else ""


func _sprints(stick: Vector2) -> bool:
	if health.stamina <= EMPTY:
		_winded = true
	elif health.stamina >= minf(RECOVERED, health.max_stamina() * 0.5):
		_winded = false
	var wants := _wants_sprint(stick)
	var why := _too_much() if wants else ""
	if why != "":
		_running = false
		if why != _no_run:
			hinted.emit(why)
	if why != "" or not wants:
		_no_run = why
	return wants and why == ""


func _turn() -> void:
	if flat:
		return
	var push_to := hands[1].get_vector2("primary")
	if absf(push_to.x) < 0.4:
		_snap_ready = true
	elif absf(push_to.x) > 0.7 and absf(push_to.x) > absf(push_to.y) and _snap_ready:
		_snap_ready = false
		var pivot := _eyes()
		var angle := -signf(push_to.x) * deg_to_rad(30.0)
		origin.rotate_y(angle)
		var shift := pivot - _eyes()
		origin.position += Vector3(shift.x, 0, shift.z)
		_tilt()
		if rest.on:
			rest.turned(angle)


## The same stick up and down, in steps like the turns. Keep pushing to go on.
func _look_up_or_down(dt: float) -> void:
	if flat:
		return
	var push_to := hands[1].get_vector2("primary")
	_look_wait -= dt
	if scrolling:
		_look_wait = LOOK_AGAIN
		return
	if absf(push_to.y) < 0.4:
		_look_wait = 0.0
	elif absf(push_to.y) > 0.7 and absf(push_to.y) > absf(push_to.x) and _look_wait <= 0.0:
		_look_wait = LOOK_AGAIN
		if _look == 0.0:
			_look_way = _real_way(_look_way)
		var real := _real_pitch()
		_look = clampf(real + _look + signf(push_to.y) * LOOK_STEP, -LOOK_MOST, LOOK_MOST) - real
		if absf(_look) < LOOK_STEP * 0.1:
			_look = 0.0
		_tilt()


## Back to the view your own head gives you.
func look_level() -> void:
	_look = 0.0
	_tilt()


## Tilts your view by `angle` for a pose. The next push of the stick goes on from there.
func look_by(angle: float) -> void:
	_look_way = _real_way(_look_way)
	_look = clampf(angle, -LOOK_MOST, LOOK_MOST)
	_tilt()


func look_tilt() -> float:
	return _look


## Turns you on the spot, eyes and all.
func turn_to(dir: Vector3) -> void:
	var pivot := _eyes()
	origin.rotate_y(facing().signed_angle_to(dir, Vector3.UP))
	var shift := pivot - _eyes()
	origin.position += Vector3(shift.x, 0, shift.z)
	_tilt()


## Whether your real head is upright, from 0 (you lie down, or look straight up or down) to 1.
func _upright() -> float:
	return smoothstep(0.35, 0.75, camera.basis.y.normalized().y)


## The way you face in your real room, level. Lying on your back, that is towards your feet.
func _real_way(or_else: Vector3) -> Vector3:
	var f := -camera.basis.z
	if _upright() <= 0.0:
		if absf(f.y) < 0.2:
			return or_else
		f = camera.basis.y * -signf(f.y)
	f.y = 0.0
	return f.normalized() if f.length() > 0.1 else or_else


## How far your real head looks up, along the way the view tilts.
func _real_pitch() -> float:
	var f := -camera.basis.z
	return atan2(f.y, f.dot(_look_way))


## Turns your room around your eyes. Upright, the tilt follows the way you look, so the
## horizon stays level. Lying down it stays put, or the room would swing with every turn of the head.
func _tilt() -> void:
	if _look == 0.0:
		neck.transform = _spun()
		return
	var turn := _look_way.signed_angle_to(_real_way(_look_way), Vector3.UP)
	_look_way = _look_way.rotated(Vector3.UP, turn * _upright()).normalized()
	var real := _real_pitch()
	var most := maxf(LOOK_MOST, absf(real))
	var angle := clampf(real + _look, -most, most) - real
	var side := (origin.basis * _look_way).cross(Vector3.UP).normalized()
	var eyes := _eyes()
	var turned := Basis(side, angle)
	neck.transform = _spun() * Transform3D(turned, eyes - turned * eyes)


func _spun() -> Transform3D:
	if spin == Basis.IDENTITY and leaning == Basis.IDENTITY:
		return Transform3D.IDENTITY
	var eyes := _eyes()
	var turned := leaning * spin
	return Transform3D(turned, eyes - turned * eyes)


## You are stuck to that: as it turns, so do you, around your eyes. `tilt` says how much of the
## way it leans you lean as well. Call it every tick; when nobody does you come level again.
func go_with(there: Basis, tilt := 0.0) -> void:
	var now := Engine.get_physics_frames()
	if _with_at >= now - 1:
		var by := (there * _with.inverse()).get_rotation_quaternion()
		var angle := wrapf(2.0 * atan2(by.y, by.w), -PI, PI)
		if absf(angle) > 0.00001:
			var pivot := _eyes()
			origin.rotate_y(angle)
			var shift := pivot - _eyes()
			origin.position += Vector3(shift.x, 0, shift.z)
			prone_dir = prone_dir.rotated(Vector3.UP, angle)
	_with = there
	_with_at = now
	if tilt > 0.0 or leaning != Basis.IDENTITY:
		var level := Basis(Vector3.UP, there.get_euler().y)
		leaning = Basis(Quaternion.IDENTITY.slerp((there * level.inverse()).get_rotation_quaternion(), tilt))
		_leans_at = now
	_tilt()


## Somebody turns you that way, around your eyes, by this many radians at most.
func face_along(way: Vector3, most: float) -> void:
	var pivot := _eyes()
	origin.rotate_y(clampf(facing().signed_angle_to((way * Vector3(1, 0, 1)).normalized(), Vector3.UP), -most, most))
	var shift := pivot - _eyes()
	origin.position += Vector3(shift.x, 0, shift.z)
	_tilt()


## Whether something has turned you with it in this tick already.
func goes_along() -> bool:
	return _with_at == Engine.get_physics_frames()


func _come_level(dt: float) -> void:
	if leaning == Basis.IDENTITY or _leans_at >= Engine.get_physics_frames() - 1:
		return
	leaning = Basis(leaning.get_rotation_quaternion().slerp(Quaternion.IDENTITY, minf(1.0, dt * 6.0)))
	if leaning.get_rotation_quaternion().get_angle() < 0.005:
		leaning = Basis.IDENTITY


## Where the pause menu's eyes start from. Standing, they are level, so the cards are
## where you look. Lying down they need the tilt, or the cards would be at your feet.
func seat() -> Transform3D:
	return origin.global_transform if _look != 0.0 and _upright() <= 0.0 else global_transform * origin.transform


func _walk(dt: float) -> void:
	var stick := _stick()
	var f := facing()
	# After her soles have spun you, your feet don't go where you send them. Your view stays still.
	var dir := (f * stick.y + f.cross(Vector3.UP) * stick.x).rotated(Vector3.UP, senses.sway())
	var speed := WALK
	var step_noise := 0.12
	var step := "walk"
	var running := _sprints(stick)
	if prone:
		speed = 0.35 if health.locomotion() == BodyHealth.Move.CRAWL else 0.9
		step_noise = 0.03
		step = "crawl"
	elif crouched:
		speed = CROUCHED if health.locomotion() == BodyHealth.Move.NORMAL else 0.8
		step_noise = 0.06
		step = "sneak"
	elif health.locomotion() == BodyHealth.Move.LIMP:
		# With something to lean on it is almost a walk.
		var stick_ := hands.any(func(h: Hand) -> bool: return h.item != null and h.item.kind == "wand")
		speed = 1.5 if stick_ else 0.95
		step_noise = 0.12 if stick_ else 0.16
	elif running:
		speed = SPRINT
		var laden := hauling()
		step_noise = 0.8 if laden else 0.5
		step = "run laden" if laden else "run"
		health.use_stamina((36.0 if laden else 9.0) * dt)
	if hauling():
		speed *= 1.0 if hands[0].item.is_computer() else 0.55
	elif towing():
		speed *= 0.7
	speed *= lerpf(1.0, 0.6, health.faint())
	speed *= lerpf(1.0, 0.3, mire) * lerpf(1.0, 0.45, burrow)
	if stuck > 0.0 or health.limbs() == 0:
		speed = 0.0
	if speed < SPRINT:
		health.rest(dt)
	var grounded := is_on_floor()
	if grounded and slick > 0.0:
		_slide(dir * speed, dt)
	elif grounded:
		velocity.x = dir.x * speed + push.x + drawn.x
		velocity.z = dir.z * speed + push.z + drawn.z
	else:
		velocity.x = move_toward(velocity.x, dir.x * WALK, 4.0 * dt)
		velocity.z = move_toward(velocity.z, dir.z * WALK, 4.0 * dt)
	velocity = _held_back(velocity, Vector3(1, 0, 1))
	velocity.y = gadgets.brake(velocity.y - GRAVITY * dt, dt)
	_fall_speed = -velocity.y
	move_and_slide()
	if is_on_floor() and not grounded and _fall_speed > 2.5:
		_land(_fall_speed)
	if is_on_floor():
		_step_distance += Vector2(velocity.x, velocity.z).length() * dt
		if not prone:
			rest.walked(Vector2(velocity.x, velocity.z).length() * dt)
		if _step_distance > 0.8:
			_step_distance = 0.0
			step_noise = maxf(step_noise, marks.noise(speed >= SPRINT))
			sound("bell" if marks.bell and speed >= SPRINT else step, global_position, step_noise)
			# As loud as she can hear it.
			sfx.play(("drag_legs" if health.fractured[BodyHealth.Part.L_LEG] or health.fractured[BodyHealth.Part.R_LEG] else "crawl") if prone else "pat", global_position, clampf(-26.0 + 45.0 * step_noise, -24.0, -6.0), randf_range(0.9, 1.1))
			if marks.bell:
				sfx.play("bell", global_position, -6.0 if speed >= SPRINT else -20.0, randf_range(0.95, 1.05))


## No grip underfoot: you keep going the way you were, and running ends on your back.
func _slide(want: Vector3, dt: float) -> void:
	var grip := lerpf(14.0, 1.2, slick)
	velocity.x = move_toward(velocity.x, want.x + push.x, grip * dt)
	velocity.z = move_toward(velocity.z, want.z + push.z, grip * dt)
	_slipping = _slipping + dt if not prone and Vector2(velocity.x, velocity.z).length() > WALK * 1.4 else 0.0
	if _slipping > 0.35:
		_slipping = 0.0
		knock_down()
		health.damage(BodyHealth.Part.STOMACH, 6.0, "a slip")
		sound("slip", global_position, 0.35)
		sfx.play("slap", global_position, -2.0, 0.8)


## Kicked, or thrown some other way: over the floor on your belly, and no say in it.
func thrown(by: Vector3) -> void:
	for h in hands:
		h.let_go()
		h.buzz(1.0, 0.5)
	_blink = 0.5
	_set_prone(true, (by * Vector3(1, 0, 1)).normalized())
	velocity = by
	_tumbles = TUMBLES


func _tumble(dt: float) -> void:
	_tumbles -= dt
	var fast := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and velocity.y <= 0.0:
		var slower := move_toward(fast, 0.0, 13.0 * dt)
		velocity.x *= slower / maxf(fast, 0.01)
		velocity.z *= slower / maxf(fast, 0.01)
	velocity.y -= GRAVITY * dt
	move_and_slide()
	if is_on_wall() and fast > 7.0:
		_tumbles = minf(_tumbles, 0.3)
		sfx.play("thud", global_position, 2.0, 1.4)
		health.damage(BodyHealth.Part.L_ARM + randi() % 2, minf(fast, 14.0), "kicked across the floor")
		for h in hands:
			h.buzz(1.0, 0.3)


func knock_down() -> void:
	_blink = 0.8
	for h in hands:
		h.let_go()
	_set_prone(true, facing())


## Gum holds your foot until you tear it loose with your arms, or cut it with a nail.
## Pressed between your hands, it holds on walls instead.
func _gum(dt: float) -> void:
	sticky = maxf(0.0, sticky - dt)
	if sticky > 0.0 and sticky < dt * 1.5:
		hinted.emit("The gum has lost its grip")
	if stuck > 0.0:
		var work := 1.0 if flat and Input.is_key_pressed(KEY_E) else clampf((hand_speed() - 0.8) / 2.0, 0.0, 1.0)
		for h in hands:
			if h.item != null and h.item.kind in Item.SHARP:
				work *= 4.0
		stuck = maxf(0.0, stuck - work * dt / 5.0)
		if work > 0.0 and randf() < dt * 2.0:
			sound("gum", global_position, 0.3)
			sfx.play("slap", global_position, -10.0, 0.6)
		return
	for h in hands:
		var other := hands[1 - h.index]
		if h.item == null or h.item.kind != "gum" or other.item != null:
			continue
		if Input.is_key_pressed(KEY_E) if flat else h.item.global_position.distance_to(other.global_position) < 0.16:
			h.drop(Vector3.ZERO).queue_free()
			sticky = 45.0
			sfx.play("slap", h.global_position, -10.0, 0.7)
			hinted.emit("Sticky hands! Any wall will do, but not for long.")


## Over the top of a wall you climbed with gum. Such a wall has no marked edge, so feel for one.
func _over_edge(h: Hand) -> bool:
	var ahead := (h.anchor - head()) * Vector3(1, 0, 1)
	if ahead.length() < 0.05:
		return false
	var from := h.anchor + ahead.normalized() * 0.8
	from.y = head().y - 0.3
	if from.y <= h.anchor.y - 0.6:
		return false
	var ray := PhysicsRayQueryParameters3D.create(from, Vector3(from.x, h.anchor.y - 0.6, from.z), ground_layer)
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.7:
		return false
	return _hop(Vector3(from.x, hit.position.y + 0.05, from.z))


## Both arms are full.
func hauling() -> bool:
	return hands[0].item != null and hands[0].item == hands[1].item


## You drag the computer along with one hand.
func towing() -> bool:
	return hands.any(func(h: Hand) -> bool: return h.item != null and h.item.kind == "computer" and not h.item.lifted())


## A broken mind lets you go anywhere but away from the smell.
func _held_back(going: Vector3, axes: Vector3) -> Vector3:
	if not mind.broken or mind.smell <= Mind.SAFE or smell_from == Vector3.INF:
		return going
	var away := (global_position - smell_from) * axes
	if away.length() <= 0.5:
		return going
	away = away.normalized()
	return going - away * maxf(0.0, going.dot(away))


## Everything a long fall leaves you is your eyes.
func _lie_there(dt: float) -> void:
	floored -= dt
	_breathe(dt)
	if not is_pinned and not held and not glued:
		velocity = Vector3(push.x, velocity.y - GRAVITY * dt, push.z)
		move_and_slide()
	if floored <= 0.0:
		floored = 0.0
		hinted.emit("You can move again. Crawl.")


func _land(speed: float) -> void:
	sound("long fall" if speed > BodyHealth.LONG_FALL else ("fall" if speed > 5.0 else "hop"), global_position, clampf(speed / 14.0, 0.1, 0.8))
	sfx.play("land", global_position, clampf(speed - 11.0, -8.0, 2.0))
	var before := health.hp[BodyHealth.Part.L_LEG]
	health.fall(speed)
	if speed > 5.0:
		voice.cry("land_hurt" if health.hp[BodyHealth.Part.L_LEG] < before else ("land" if speed > 7.5 else "land_soft"), 0.0, 1.5)
	if speed > BodyHealth.LONG_FALL and not health.dead:
		for h in hands:
			h.let_go()
			h.drop(Vector3.ZERO)
		if not prone:
			_set_prone(true, facing())
		velocity = Vector3.ZERO
		floored = lerpf(FLOORED.x, FLOORED.y, smoothstep(BodyHealth.LONG_FALL, 30.0, speed))
		_faint_in = 12.0
		sfx.play("thud", global_position, 4.0, 1.5)
		hinted.emit("You can't move.")
		bled.emit(global_position, 0.6)
		crashed.emit(global_position)
	if health.hp[BodyHealth.Part.L_LEG] < before:
		sfx.play("crush" if speed > BodyHealth.LONG_FALL else "crack", head())
		_blink = 0.8
		for h in hands:
			h.buzz(0.9, 0.3)


## The body gives out while the player is still aware.
func collapse() -> void:
	limp = true
	velocity = Vector3.ZERO
	for h in hands:
		h.let_go()
		h.drop(Vector3.ZERO)
	if not prone:
		_blink = 1.0
		_set_prone(true, facing())


func jump() -> void:
	if rest.on:
		rest.rise()
		return
	if crouched and active:
		toggle_crouch()
		return
	if not active or playing or not is_on_floor() or is_pinned:
		return
	if health.locomotion() != BodyHealth.Move.NORMAL:
		refuse("Your legs are too hurt to jump")
	elif stuck > 0.0:
		refuse("Your feet are stuck")
	elif prone:
		refuse("Stand up to jump")
	elif health.stamina <= 10.0:
		refuse("Too tired to jump")
	else:
		health.use_stamina(8.0)
		velocity.y = JUMP
		voice.cry("effort", -3.0, 5.0)


## Says why something doesn't work. The same reason only once in a while.
func refuse(why: String) -> void:
	var now := Engine.get_physics_frames()
	if why == _refused and now - _refused_at < 4 * Engine.physics_ticks_per_second:
		return
	_refused = why
	_refused_at = now
	voice.cry("no", 0.0, 45.0)
	hinted.emit(why)


func toggle_prone() -> void:
	if not active or is_pinned:
		return
	if rest.on:
		rest.rise()
		return
	if prone:
		if health.locomotion() == BodyHealth.Move.CRAWL:
			refuse("Your legs won't hold you")
			return
		if not _room_to_stand():
			refuse("There is no room to stand here")
			return
		_set_prone(false, prone_dir)
	else:
		_set_prone(true, facing())


## Down on bent knees, or back up. From the floor it is the first half of getting up.
func toggle_crouch() -> void:
	if not active or is_pinned or held or riding or glued or limp or floored > 0.0:
		return
	if rest.on:
		rest.rise()
		return
	if crouched:
		if not _room_to_stand():
			refuse("There is no room to stand here")
			return
	else:
		if health.locomotion() == BodyHealth.Move.CRAWL:
			refuse("Your legs won't hold you")
			return
		if prone and not _room_for(_bent, 0.6):
			refuse("There is no room to crouch here")
			return
		if prone:
			_set_prone(false, prone_dir)
		for h in hands:
			if h.climbing != null:
				h.let_go()
	crouched = not crouched
	_was_low = false
	_running = false
	_apply_shape()


## A short press of B lies you down or gets you up. Held a moment, it bends your knees.
func _hold_b(dt: float) -> void:
	if _b_held < 0.0:
		return
	_b_held += dt
	if not hands[1].is_button_pressed("by_button"):
		_b_held = -1.0
		toggle_prone()
	elif _b_held >= HOLD_TO_CROUCH:
		_b_held = -1.0
		hands[1].buzz(0.3, 0.05)
		toggle_crouch()


## How easily you are seen by the way you hold yourself.
func shows() -> float:
	return 0.5 if prone else (0.72 if crouched else rest.shows())


func _set_prone(on: bool, dir: Vector3) -> void:
	if crouched:
		_was_low = false  # your view goes down from here as if you stood
	crouched = false
	prone = on
	trampled = false
	squashed = INF
	flattened = 0.0
	prone_dir = dir
	if on:
		rest.leave()
	_apply_shape()


func _apply_shape() -> void:
	var low := prone or rest.low()
	_shape.shape = _low if low else (_bent if crouched else _stand)
	_shape.position.y = 0.24 if low else (0.57 if crouched else 0.82)


func _room_to_stand() -> bool:
	return _room_for(_stand, 0.87)


func _room_for(shape: Shape3D, up: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, up, 0))
	q.collision_mask = ground_layer
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# --- Hands ----------------------------------------------------------------

func _update_grips(dt := 0.0) -> void:
	for h in hands:
		_closing[h.index] -= dt
		var want := _wants_grip(h.index) or gadgets.sucks(h)
		if not health.can_grip(h.index):
			if want and not _numb[h.index]:
				refuse("Your %s is broken, that hand can't hold anything" % BodyHealth.PART_NAMES[BodyHealth.Part.L_ARM + h.index])
			_numb[h.index] = want
			want = false
		if want and not h.gripping:
			h.gripping = true
			_closing[h.index] = CLOSING
			_try_grab(h)
		elif want and _closing[h.index] > 0.0 and h.item == null and h.climbing == null and h.around == 0.0:
			_try_grab(h)
		elif not want and h.gripping:
			h.gripping = false
			_release(h)


func _wants_grip(i: int) -> bool:
	if hands[i].forced_grip:
		return true
	if hands[i].kept:
		if _squeezes(i) or hands[i].item == null and hands[i].climbing == null:
			hands[i].kept = false
		else:
			return true
	return _squeezes(i)


func _squeezes(i: int) -> bool:
	if flat:
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT if i == 0 else MOUSE_BUTTON_RIGHT)
	var v := hands[i].get_float("grip")
	return v > (0.35 if hands[i].gripping else 0.6)


func _touching(pos: Vector3, radius: float, mask: int, most := 4) -> Array[Dictionary]:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	q.shape = s
	q.transform.origin = pos
	q.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_shape(q, most)


func _try_grab(h: Hand) -> void:
	var pos := h.global_position
	if rest.take(h):
		return
	if driving != null and driving.cockpit.take(h):
		return
	var item: Item = null
	for hit in _touching(pos, 0.3, Layers.ITEM | Layers.TINY, 16):
		var other := hit.collider as Item
		if other != null and other.kind == "hand_drill" and other.holder != null:
			return  # that hand is for its crank
		if other != null and (item == null or other.gap_to(pos) < item.gap_to(pos)):
			item = other
	if item != null:
		item.grab(h)
		h.item = item
		h.buzz(0.4, 0.05)
		sfx.play("pop", pos, -8.0)
		if item.is_heavy():
			voice.cry("effort", 0.0, 6.0)
		elif item.is_food() and Sfx.dice.randf() < 0.4:
			voice.cry("found", 0.0, 60.0)
		return
	if is_pinned or rest.on or driving != null:
		return
	var mask := Layers.CLIMB
	if ground_layer == Layers.HOUSE:
		mask = Layers.HOUSE  # the rest of the world only passes by
	elif prone or sticky > 0.0 or gadgets.sucks(h):
		mask |= Layers.WORLD  # drag yourself along the floor
	var best: Node3D = null
	for hit in _touching(pos, 0.2, mask):
		if best == null or hit.collider.has_meta("mantle"):
			best = hit.collider
	if best != null:
		h.climbing = best
		h.anchor = pos
		h.buzz(0.5, 0.06)


func _release(h: Hand) -> void:
	rest.let_go(h)
	var was_climbing := h.climbing != null
	# Letting go at the very top means that you want over the edge, not down.
	if was_climbing and hands[1 - h.index].climbing == null and h.climbing.has_meta("mantle"):
		var top: float = h.climbing.get_meta("mantle")
		if head().y > top - 0.2 and _step_over(h, top):
			return
	h.kept = false
	h.let_go()
	if was_climbing and hands[1 - h.index].climbing == null:
		velocity = velocity.limit_length(3.5)
	if h.item != null:
		if carry.stow(h.item, h.global_position):
			h.item = null
			h.buzz(0.5, 0.08)
			sfx.play("pop", h.global_position, -10.0, 0.6)
			return
		var why := carry.refusal(h.item, h.global_position) if h.velocity.length() < 1.0 else ""
		if why != "":
			refuse(why)
		h.drop(origin.global_basis * h.throw_velocity() + velocity)


func _craft(dt: float) -> void:
	var a := hands[0].item
	var b := hands[1].item
	var together := Input.is_key_pressed(KEY_E) if flat \
		else hands[0].global_position.distance_to(hands[1].global_position) < 0.25
	if carry.craft(a, b, together, dt):
		for h in hands:
			h.drop(Vector3.ZERO).queue_free()
			h.buzz(0.7, 0.2)
		sfx.play("pop", head(), -4.0, 0.5)
		voice.cry("done")
		hinted.emit("A bag! Reach over your shoulder to use it.")


## Wrapping, tying and rinsing take movement around the wound. Setting a bone takes
## a steady hold, and is quicker with both hands on the limb.
func _first_aid(dt: float) -> void:
	for h in hands:
		var part := _wound_at(h) if h.item != null and not carry.crafting() else -1
		if part < 0:
			_aid[h.index] = maxf(0.0, _aid[h.index] - dt)
			continue
		var kind := h.item.kind
		var before: float = _aid[h.index]
		if flat:
			_aid[h.index] += dt / 1.5
		elif kind == "match":
			var steady := h.velocity.length() < 0.35
			var helped := _gap_to(part, hands[1 - h.index].global_position) < 0.35
			_aid[h.index] += dt / (1.5 if helped else 3.5) if steady else 0.0
		else:
			_aid[h.index] += h.velocity.length() * dt / 1.1
		if before <= 0.0:
			hinted.emit({"match": "Hold it still against your %s", "water": "Rub it over your %s"}.get(kind, "Wrap it around your %s") % BodyHealth.PART_NAMES[part])
		if floorf(before * 5.0) != floorf(_aid[h.index] * 5.0):
			h.buzz(0.35, 0.05)
			sfx.play("slap", h.global_position, -18.0, 1.6)
		if _aid[h.index] >= 1.0:
			_aid[h.index] = 0.0
			health.treat(kind, part)
			h.item.uses -= 1
			if h.item.uses <= 0:
				h.drop(Vector3.ZERO).queue_free()
			h.buzz(0.7, 0.2)
			treated.emit(kind, part)


## Washing, sawing through her threads, and getting out of the costume.
func _clean_up(dt: float) -> void:
	if not (marks.messy() or marks.bell or marks.collar or marks.costume):
		return
	var busy := Input.is_key_pressed(KEY_E) if flat else true
	var spots := body_points()
	for h in hands:
		var work := 2.0 * dt if flat else h.velocity.length() * dt
		if not busy or work < 0.2 * dt or _aid[h.index] > 0.0:
			continue
		var kind := h.item.kind if h.item != null else ""
		var at := h.global_position
		if marks.messy() and (kind == "water" and h.item.lifted() or kind == "" and in_water):
			var near := flat or at.distance_to(head()) > 0.28 and spots.any(func(points: PackedVector3Array) -> bool:
				return points[1].distance_to(at) < 0.38)
			if near:
				goo.rinse(minf(work, 3.0 * dt) * (0.6 if kind == "water" else 0.12))
				marks.rinse(minf(work, 3.0 * dt) * (0.6 if kind == "water" else 0.12))
				_rinsed[h.index] += work
				h.buzz(0.15, 0.03)
				if kind == "water" and _rinsed[h.index] > (1.8 if marks.messy() else 1.0):
					_rinsed[h.index] = 0.0
					h.drop(Vector3.ZERO).queue_free()
					sfx.play("pop", at, -8.0, 0.8)
		elif kind in Item.SHARP and (marks.bell or marks.collar):
			_saw(h, work, spots)
	if marks.costume and hands.all(func(h: Hand) -> bool: return h.item == null and h.climbing == null and (flat or h.gripping)):
		var chest: Vector3 = spots[BodyHealth.Part.THORAX][1]
		var pull := 2.0 if flat and busy else 0.0
		if not flat and hands.all(func(h: Hand) -> bool: return h.global_position.distance_to(chest) < 0.75):
			pull = minf(hands[0].velocity.length(), hands[1].velocity.length())
		if pull > 0.3:
			marks.undone += pull * dt
			for h in hands:
				h.buzz(0.3, 0.03)
			if marks.undone >= Marks.PULL:
				marks.costume = false
				sound("costume", global_position, 0.3)
				sfx.play("slap", chest, -8.0, 0.7)
				hinted.emit("The costume is off. Your own clothes are still there.")


## The thread is tight against your skin, so hurrying costs blood.
func _saw(h: Hand, work: float, spots: Array) -> void:
	var foot: Vector3 = own.rig.joint("rightFoot") if own != null else spots[BodyHealth.Part.R_LEG][-1]
	var at_bell := h.global_position.distance_to(foot) < 0.4 or flat
	var at_neck := h.global_position.distance_to(head() - Vector3(0, 0.2, 0)) < 0.25 or flat
	if not (marks.bell and at_bell or marks.collar and at_neck):
		return
	h.buzz(0.3, 0.03)
	if h.velocity.length() > 1.8 and randf() < 0.02:
		health.damage(BodyHealth.Part.R_LEG if at_bell else BodyHealth.Part.THORAX, 4.0, "a slip of the blade")
	if marks.bell and at_bell:
		marks.bell_cut += work
		if marks.bell_cut >= Marks.CUT:
			marks.bell = false
			sfx.play("bell", foot, -10.0, 0.8)
			hinted.emit("The bell is off.")
	else:
		marks.collar_cut += work
		if marks.collar_cut >= Marks.CUT:
			marks.collar = false
			sfx.play("pop", head(), -8.0, 0.6)
			hinted.emit("The collar is off.")


## The body part next to this hand that its item can help, or -1.
func _wound_at(h: Hand) -> int:
	var best := -1
	var near := 0.3
	for part in BodyHealth.Part.size():
		if part == BodyHealth.Part.L_ARM + h.index or health.need(h.item.kind, part) <= 0.0:
			continue  # a hand can't reach its own arm
		var gap := _gap_to(part, h.global_position)
		if flat:
			gap = 0.1 if Input.is_key_pressed(KEY_E) else INF
		if gap < near:
			near = gap
			best = part
	return best


func _gap_to(part: int, pos: Vector3) -> float:
	var points: PackedVector3Array = body_points()[part]
	var best := INF
	for i in points.size() - 1:
		best = minf(best, pos.distance_to(Geometry3D.get_closest_point_to_segment(pos, points[i], points[i + 1])))
	return best


## 0 to 1. Strength that the smell or a broken mind took from you is not breath you lost
## by running: you don't pant for as long as that lasts.
func _puffed(below: float) -> float:
	var left := mind.strength()
	return clampf(1.0 - health.stamina / (below * left), 0.0, 1.0) if left > 0.0 else 0.0


## Out of breath, you pant, and she can hear it. A hand over your mouth keeps
## you quiet until the air runs out and you gasp.
func _breathe(dt: float) -> void:
	var panting := maxf(health.wheeze(), _puffed(45.0))
	out_of_breath = panting
	mouth_covered = false
	for h in hands:
		if h.item != null or h.climbing != null:
			continue
		if Input.is_key_pressed(KEY_Q) if flat else h.global_position.distance_to(head() - Vector3(0, 0.08, 0)) < 0.17:
			mouth_covered = true
	if _gasping:
		mouth_covered = false
	if mouth_covered:
		air -= dt
		health.use_stamina(10.0 * dt)  # you hardly recover while holding it in
		if air <= 0.0:
			_gasping = true
			sound("gasp", global_position, 0.5)
			if not voice.cry("gasp"):
				sfx.play("slap", head(), 0.0, 0.5)
	else:
		air = minf(AIR, air + dt * 2.0)
		if air >= AIR:
			_gasping = false
	_retch(dt)
	_wheeze_timer += dt
	if panting > 0.15 and not mouth_covered and _wheeze_timer > 1.5:
		_wheeze_timer = 0.0
		sound("breath", global_position, panting * 0.35)


## A bad smell turns your stomach, and you can't keep that to yourself. A hand over your mouth
## helps, and so does a mind that is too far gone to mind.
func _retch(dt: float) -> void:
	if mind.broken or mind.smell < QUEASY or Mind.Scar.CRAVING in mind.scars:
		_queasy = maxf(_queasy, 2.5)
		return
	_queasy -= dt * (0.5 if mouth_covered else 1.0)
	if _queasy > 0.0:
		return
	_queasy = lerpf(15.0, 6.0, mind.smell) * randf_range(0.75, 1.3)
	var bad := randf() < smoothstep(0.45, 0.85, mind.smell)
	var quiet := 0.3 if mouth_covered else 1.0
	var pitch := randf_range(0.96, 1.05)
	if not voice.cry(("gag_shut" if mouth_covered else "gag") if bad else "groan"):
		sfx.play("gag" if bad else "groan", head(), (-3.0 if bad else -7.0) - (9.0 if mouth_covered else 0.0), pitch)
	sound(("retch" if bad else "groan") + (", covered" if mouth_covered else ""), global_position, (0.32 if bad else 0.15) * quiet)
	retched.emit(bad)
	for h in hands:
		h.buzz(0.4 if bad else 0.15, 0.2)


## Hold food or water to your mouth for a moment.
func _eat(dt: float) -> void:
	for h in hands:
		if h.item == null or not h.item.is_food() or _aid[h.index] > 0.0:
			continue
		if not h.item.lifted():
			if (Input.is_key_pressed(KEY_E) if flat else h.global_position.distance_to(head() - Vector3(0, 0.08, 0)) < 0.25):
				refuse("You need both hands to lift it")
			continue
		var at_mouth := Input.is_key_pressed(KEY_E) if flat \
			else h.item.global_position.distance_to(head() - Vector3(0, 0.08, 0)) < (0.6 if h.item.is_heavy() or h.item.kind == "popcorn" else 0.27)
		if at_mouth and senses.lips > 0.0:
			refuse("Your lips are glued shut")
			return
		if at_mouth:
			_eating += dt
			if _eating > 0.6:
				_eating = 0.0
				var kind := h.item.kind
				portion = h.item.left
				if h.item.bite():
					h.drop(Vector3.ZERO).queue_free()
				h.buzz(0.4, 0.1)
				sfx.play("pop", head(), -4.0, 0.7)
				consumed.emit(kind)
			return
	_eating = 0.0


func climbing() -> bool:
	return hands.any(func(h: Hand) -> bool: return h.climbing != null)


func _climb(dt: float) -> bool:
	var count := 0
	var pull := Vector3.ZERO
	var tiring := 1.0
	var ground := false
	for h in hands:
		if h.climbing == null:
			continue
		count += 1
		pull += h.anchor - h.global_position - h.slack
		tiring = maxf(tiring, h.climbing.get_meta("tiring", 1.0))
		if h.climbing.collision_layer & Layers.CLIMB == 0 and (prone or sticky <= 0.0) and not gadgets.sucks(h):
			ground = true
	if count == 0:
		if collision_mask & Layers.FOOT and ground_layer == Layers.WORLD:
			collision_mask |= Layers.LEDGE
		return false
	collision_mask &= ~Layers.LEDGE
	pull = _held_back(pull / count, Vector3(1, 0, 1) if ground else Vector3.ONE)
	if ground:
		pull.y = 0.0
		health.use_stamina(1.0 * dt)
	else:
		# Hanging still from both hands is a rest; hauling yourself up is not.
		if count == 2 and pull.length() < 0.004:
			health.rest(dt * 0.4)
		else:
			health.use_stamina((1.0 if count == 2 else 1.6) * (1.6 if Mind.Scar.SHAKING in mind.scars else 1.0) * tiring * dt)
	velocity = (pull / dt).limit_length(1.6 if ground else 5.0)
	if ground:
		velocity.y = -1.0
	move_and_slide()
	_fall_speed = 0.0
	if not ground:
		for h in hands:
			if h.climbing != null and h.climbing.has_meta("mantle"):
				if _try_mantle(h):
					return true
			elif h.climbing != null and not h.climbing.has_meta("hangs") and _over_edge(h):
				return true
	if health.stamina <= 0.0:
		refuse("Your arms give out")
		for h in hands:
			h.let_go()
			h.buzz(0.8, 0.3)
	return true


## Hop onto the surface once your head is well above the edge.
func _try_mantle(h: Hand) -> bool:
	var top: float = h.climbing.get_meta("mantle")
	if head().y < top + 0.3:
		return false
	return _step_over(h, top)


## Onto the nearest firm ground behind the edge: never into the crack in front of it, nor
## onto its brink.
func _step_over(h: Hand, top: float) -> bool:
	var inward: Vector3 = h.climbing.get_meta("inward")
	var into := inward.normalized()
	var side := into.cross(Vector3.UP)
	var far := inward.length() + 1.5 * Kitchen.K
	var space := get_world_3d().direct_space_state
	var ground := func(p: Vector3) -> float:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, top + 0.7, p.z), Vector3(p.x, top - 0.7 * Kitchen.K, p.z), Layers.WORLD)
		var hit := space.intersect_ray(ray)
		return hit.position.y if not hit.is_empty() and hit.normal.y > 0.7 else -INF
	var ahead := 0.3
	while ahead < far:
		for aside: float in [0.0, 0.4, -0.4, 0.8, -0.8]:
			var p := h.anchor + into * ahead + side * aside
			var y: float = ground.call(p)
			if y > -INF and absf(ground.call(p - into * 0.35) - y) < 0.3 and _hop(Vector3(p.x, y + 0.05, p.z)):
				return true
		ahead += 0.15
	return false


func _hop(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _stand
	q.transform.origin = p + Vector3(0, 0.87, 0)
	q.collision_mask = ground_layer
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	for other in hands:
		other.let_go()
	_blink = 0.9
	voice.cry("effort", 0.0, 4.0)
	velocity = Vector3.ZERO
	global_position = p
	var off := _eyes()
	origin.position -= Vector3(off.x, 0, off.z)
	_tilt()
	return true


func _on_button(button: String, hand: int) -> void:
	if get_tree().paused:
		return
	if playing and button == "ax_button":
		pressed = true
	elif hand == 1 and button == "ax_button":
		jump()
	elif hand == 1 and button == "by_button":
		_b_held = 0.0
	elif hand == 1 and button == "primary_click":
		look_level()


# --- Feedback -------------------------------------------------------------

func _update_effects(dt: float) -> void:
	if active and (scrolling or carry.crafting()):
		voice.cry("think" if Sfx.dice.randf() < 0.5 else "busy", 0.0, 60.0)
	if _turning and not health.dead:
		fx.blackout = _blink
		_turning = _blink > 0.0
	if not active:
		return
	fx.blackout = _blink
	var blood_loss := health.faint()
	if blood_loss > 0.6 or floored > 0.0:
		# Your sight goes for a moment, again and again.
		_faint_in -= dt
		if _faint_in <= 0.0:
			_faint_in = randf_range(9.0, 16.0)
			_blink = 2.6
	fx.set_layer("floored", 0.4 if floored > 0.0 else 0.0, Color(0.12, 0.0, 0.02))
	fx.set_layer("blood", blood_loss * 0.75)
	var beat := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.009)
	fx.set_layer("pain", health.pain() * 0.55 * beat, Color(0.45, 0.0, 0.03))
	close_up = move_toward(close_up, 0.0, dt * 2.0)
	var hides := lerpf(1.0, 0.3, minf(1.0, close_up))
	fx.set_layer("pin", 0.35 * hides if is_pinned else 0.0, Color(0.25, 0.0, 0.02))
	fx.set_layer("thirst", clampf(1.0 - needs.level.water / 25.0, 0.0, 1.0) * 0.35, Color(0.35, 0.25, 0.1))
	fx.set_layer("sick", 0.35 + 0.15 * sin(Time.get_ticks_msec() * 0.002) if needs.sick > 0.0 else 0.0, Color(0.2, 0.3, 0.05))
	fx.set_layer("fever", health.fever() * (0.4 + 0.1 * sin(Time.get_ticks_msec() * 0.0015)), Color(0.4, 0.12, 0.02))
	fx.set_layer("failing", clampf(needs.failing / Needs.DESPERATE, 0.0, 1.0) * 0.7)
	if needs.level.energy < 10.0 and fmod(Time.get_ticks_msec() / 1000.0, 9.0) < dt:
		_blink = 1.6  # nodding off
	fx.set_layer("dread", dread * 0.3)
	# Green from the edges in: just there when something smells, and closer the worse it is.
	fx.set_layer("smell", 0.0 if senses.nose > 0.0 else smoothstep(0.05, 0.16, mind.smell) * lerpf(0.34, 0.58, mind.smell) * hides, Color(0.2, 0.62, 0.1))
	fx.set_layer("mind", clampf(1.0 - mind.share() * 2.0, 0.0, 1.0) * 0.45, Color(0.3, 0.08, 0.32))
	fx.set_layer("air", clampf(1.0 - air / AIR, 0.0, 1.0) * 0.5)
	fx.set_layer("ride", 0.45 if riding else 0.0)
	fx.set_layer("tired", clampf(0.3 - health.stamina / 100.0, 0.0, 0.3))
	# Deep in thought it makes way for the slow one that belongs to it.
	var lost := rest.away()
	sfx.set_loop(sfx.heart, lost < 1.0 and (health.adrenaline > 0.0 or blood_loss > PALE or is_pinned or dread > 0.25),
		dread * 5.0 - (9.0 if mind.broken else 0.0) - 30.0 * lost, 1.0 + maxf(health.adrenaline * 0.05, dread * 0.35))
	var wheeze := health.wheeze()
	var puffed := _puffed(60.0)
	voice.breathe(maxf(wheeze, puffed) > 0.1 and not mouth_covered,
		"hurt" if wheeze > 0.1 else ("scared" if dread > 0.4 else ("spent" if puffed > 0.6 else "run")),
		linear_to_db(maxf(maxf(wheeze, puffed), 0.05)) - 4.0, 1.0 + wheeze * 0.4)


func _build_body() -> void:
	var shirt := Toon.mat(Color("4d7cff"), 0.01)
	var trousers := Toon.mat(Color("39406b"), 0.01)
	for i in 4:
		var m := Toon.box(Vector3.ONE, shirt if i < 2 else trousers)
		m.top_level = true
		add_child(m)
		_body_parts.append(m)


## What you see when you look down at yourself.
func _update_body(dt: float) -> void:
	if own != null:
		own.follow(self, dt)
		# When she swings you around, your belt would trail behind and hang before your eyes.
		carry.global_position += global_position - _belted_at
		_belted_at = global_position
		_board.global_transform = own.forearm(0)
	var points := body_points()
	for i in 4:
		if own != null:
			_body_parts[i].visible = false
			continue
		var part: int = [1, 2, 5, 6][i]
		var p: PackedVector3Array = points[part]
		var a := p[0]
		var b := p[p.size() - 1]
		if not prone:
			var back := facing() * 0.12
			a -= back
			b -= back
		var dir := (b - a).normalized()
		var ref := Vector3.UP if absf(dir.y) < 0.9 else facing()
		var crushed := health.is_crushed(part)
		var width := 0.34 if i < 2 else 0.14
		var thick := 0.2 if i < 2 else 0.14
		if crushed:
			width *= 1.35
			thick *= 0.4
		var m := _body_parts[i]
		var basis_ := Basis.looking_at(dir, ref)
		var centre := (a + b) / 2.0
		if crushed and prone:
			centre.y = global_position.y + 0.05
		m.global_transform = Transform3D(basis_ * Basis.from_scale(Vector3(width, thick, a.distance_to(b) + 0.1)), centre)
		m.material_override = Toon.mat(Color("7a1424") if crushed else (Color("4d7cff") if i < 2 else Color("39406b")), 0.01)
		m.visible = not (i < 2 and prone)


func _build_wrist() -> void:
	var board := _board
	board.position = Vector3(0, 0.05, 0.12)
	board.rotation_degrees.x = -90
	hands[0].model.add_child(board)
	var spots := [Vector2(0, 5), Vector2(0, 3), Vector2(0, 1.2), Vector2(-1.9, 2.6), Vector2(1.9, 2.6),
		Vector2(-0.8, -1.4), Vector2(0.8, -1.4)]
	var sizes := [Vector2(1.5, 1.5), Vector2(2.2, 1.8), Vector2(2.0, 1.4), Vector2(1.0, 3.2), Vector2(1.0, 3.2),
		Vector2(1.1, 3.4), Vector2(1.1, 3.4)]
	for i in spots.size():
		var q := QuadMesh.new()
		q.size = sizes[i] * 0.01
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var m := Toon.mesh(q, mat)
		m.position = Vector3(spots[i].x, spots[i].y, 0) * 0.01
		board.add_child(m)
		_wrist.append(m)
	# Under it: food, water, sleep and mind, on a dark strap so that you see how much is gone.
	var strap := StandardMaterial3D.new()
	strap.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strap.albedo_color = Color("1d1a2b")
	_gauge.add_child(Toon.box(Vector3(BAR + 0.01, 0.06, 0.002), strap))
	_gauge.position.y = -0.065
	board.add_child(_gauge)
	for i in 4:
		var q := QuadMesh.new()
		q.size = Vector2(BAR, 0.009)
		q.center_offset.x = BAR / 2.0  # they empty towards one end
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = [Color("ffb347"), Color("5cc8ff"), Color("b59cff"), Color("ff7ad1")][i]
		var m := Toon.mesh(q, mat)
		m.position = Vector3(-BAR / 2.0, 0.0195 - 0.013 * i, 0.002)
		_gauge.add_child(m)
		_bars.append(m)


func update_wrist() -> void:
	# Your body tells you how it is. Only the needs are left on your wrist.
	var little_body := own == null or not own.shows_wounds()
	for m in _wrist:
		m.visible = little_body
	_gauge.position.y = -0.065 if little_body else 0.0
	for i in 3:
		_bars[i].scale.x = maxf(0.02, needs.level[["food", "water", "energy"][i]] / 100.0)
	_bars[3].scale.x = maxf(0.02, mind.share())
	for i in _wrist.size():
		var share: float = health.hp[i] / BodyHealth.MAX_HP[i]
		var c := Color("d02040").lerp(Color("55e08a"), share) if share > 0.0 else Color("241018")
		if health.bleed[i] > 0 and Time.get_ticks_msec() % 600 < 300:
			c = Color("ff1030")
		elif health.infection[i] > BodyHealth.SICK_FROM and Time.get_ticks_msec() % 1600 < 800:
			c = Color("9ad02a")
		elif health.fractured[i] and Time.get_ticks_msec() % 1200 < 400:
			c = Color("ffd23f")
		(_wrist[i].material_override as StandardMaterial3D).albedo_color = c


# --- Mouse and keyboard ---------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not flat:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		origin.rotate_y(-event.relative.x * 0.003)
		_pitch = clampf(_pitch - event.relative.y * 0.003, -1.5, 1.5)
		camera.rotation.x = _pitch
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_C:
				toggle_prone()
			KEY_CTRL:
				toggle_crouch()
			KEY_SPACE:
				if hands[0].climbing == null and hands[1].climbing == null:
					jump()


## Hands follow the view. Hold Space while gripping to pull yourself up.
func _read_flat_input(dt: float) -> void:
	if not flat:
		return
	for i in 2:
		var h := hands[i]
		var pulling := h.gripping and h.climbing != null and Input.is_key_pressed(KEY_SPACE)
		_flat_pull[i] = move_toward(_flat_pull[i], 1.1 if pulling else 0.0, dt * (1.3 if pulling else 6.0))
		var reach := Vector3(-0.2 + 0.4 * i, -0.15, -0.65)
		h.transform = camera.transform * Transform3D(Basis.IDENTITY, reach)
		h.position.y -= _flat_pull[i]
