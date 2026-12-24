class_name Friend
extends Node3D
## The friend, 94 m tall from where the player stands. She walks foot by foot,
## and every landing can crush. When hostile she looks, listens, hunts, stomps
## and grabs.

signal captured
signal stepped(pos: Vector3, weight: float)

enum Mode { CLUELESS, HUNTER, UNPREDICTABLE }
enum State { ROUTINE, INVESTIGATE, PEEK, HUNT, STOMP, REACH, PINNING, STUNNED, GRAB, IDLE, NOTICED, PRETEND }

const K := Kitchen.K
const VIEW_ANGLE := 0.82  # radians either side of where she looks
const VIEW_RANGE := 80.0 * K
const STOMP_RANGE := 8.0 * K
const WALK_FORCE := 220.0
const STOMP_FORCE := 300.0
const NOTICE_TIME := 3.2  # she goes still and only her head turns
const NOTICE_AGAIN := 25.0  # lost sight for this long before it happens again

var mode := Mode.HUNTER
var hostile := true
var state := State.ROUTINE
var suspicion := Suspicion.new()
var pin: PinState
var body := FriendBody.new()
var kitchen: Kitchen
var player: Player
var sfx: Sfx
var rng := RandomNumberGenerator.new()
var enabled := false
var sees_player := 0.0
var captured_count := 0
## Chance that she acts as if she had not seen you, and comes for you later.
var pretend_chance := 0.35
## Where her words appear when her head is out of view, or INF for above her head.
var bubble_at := Vector3.INF

var _time := 0.0  # time spent in the current state
var _mood_timer := 0.0
var _path := PackedVector3Array()
var _repath := 0.0
var _spot := 0
var _wait := 0.0
var _swing_foot := -1
var _swing_t := 0.0
var _swing_len := 0.55
var _swing_from := Vector3.ZERO
var _swing_to := Vector3.ZERO
var _last_foot := 1
var _speed := 0.0
var _stomp_foot := 0
var _stomp_from := Vector3.ZERO
var _stomp_target := Vector3.ZERO
var _hand := Vector3.ZERO
var _crouch_goal := 0.0
var _grace := 0.0
var _since_hunt := INF
var _pretend_time := 0.0
var _patience := 0.0  # seconds of searching left, different every time
var alertness := 1.0  # grows by the day
var _shadows: Array[MeshInstance3D] = []
var _foot_bodies: Array[StaticBody3D] = []
var _bubble := Label3D.new()
var _bubble_time := 0.0


func setup(k: Kitchen, p: Player, s: Sfx) -> void:
	kitchen = k
	player = p
	sfx = s
	add_child(body)
	var blob := GradientTexture2D.new()
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	blob.gradient = Gradient.new()
	blob.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	blob.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)])
	for i in 2:
		var plane := PlaneMesh.new()
		plane.size = Vector2(3.4, 7.2) * K
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = blob
		var m := Toon.mesh(plane, mat)
		add_child(m)
		_shadows.append(m)
		var foot := StaticBody3D.new()
		foot.collision_layer = Layers.FOOT
		foot.collision_mask = 0
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(Footprint.HALF.x * 2.0, 2.0, Footprint.HALF.y * 2.0)
		shape.shape = b
		shape.position.y = 1.0
		foot.add_child(shape)
		add_child(foot)
		_foot_bodies.append(foot)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 96
	_bubble.outline_size = 28
	_bubble.pixel_size = 0.022
	_bubble.modulate = Color("fff7fb")
	_bubble.outline_modulate = Color("5a1840")
	add_child(_bubble)


func reset(new_mode: Mode) -> void:
	mode = new_mode
	hostile = mode == Mode.HUNTER or (mode == Mode.UNPREDICTABLE and rng.randf() < 0.5)
	_mood_timer = rng.randf_range(90.0, 150.0)
	suspicion = Suspicion.new()
	bubble_at = Vector3.INF
	pin = null
	_grace = 0.0
	_since_hunt = INF
	_patience = 0.0
	alertness = 1.0
	body.reach_point = null
	body.crouch = 0.0
	_crouch_goal = 0.0
	_place_at(Kitchen.SPOTS[0].pos * K, 0.0)
	_spot = 0
	_wait = 6.0
	_swing_foot = -1
	_path.clear()
	_set_state(State.ROUTINE)
	enabled = true


## Put her somewhere at once, for scenes such as the dollhouse.
func stage(pos: Vector3, look: Vector3, crouch: float) -> void:
	enabled = false
	bubble_at = Vector3.INF
	pin = null
	var d := look - pos
	_place_at(pos, atan2(-d.x, -d.z))
	body.crouch = crouch
	_crouch_goal = crouch
	body.look_at_point = look
	body.reach_point = null
	body.angry = 0.0
	_set_state(State.IDLE)


func say(text: String, time := 3.0) -> void:
	_bubble.text = text
	_bubble_time = time


func hear(pos: Vector3, loudness: float) -> void:
	if not enabled or not hostile or state in [State.PINNING, State.GRAB]:
		return
	var reach := 110.0 * loudness
	var d := Vector2(pos.x - body.ground.x, pos.z - body.ground.z).length()
	if d < reach:
		suspicion.hear(loudness * (1.0 - d / reach) + 0.05, pos)


## How exposed the player is to her eyes right now, 0 to 1.
func visibility() -> float:
	var eye := body.eye()
	var gaze := body.gaze()
	var space := get_world_3d().direct_space_state
	var points := player.body_points()
	var seen := 0.0
	for part: int in [0, 1, 5]:
		var p: Vector3 = points[part][1]
		var d := p - eye
		if d.length() > VIEW_RANGE or gaze.angle_to(d) > VIEW_ANGLE:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, p, Layers.WORLD)
		if space.intersect_ray(ray).is_empty():
			seen += 1.0 / 3.0
	if seen <= 0.0:
		return 0.0
	var near := 1.0 - eye.distance_to(player.head()) / (VIEW_RANGE * 1.2)
	var stance := 0.5 if player.prone else 1.0
	return seen * near * stance * lerpf(0.4, 1.0, player.motion())


## How much the player should fear her right now, 0 to 1.
func dread() -> float:
	if not enabled or not hostile:
		return 0.0
	match state:
		State.NOTICED: return 1.0
		State.HUNT, State.STOMP, State.REACH, State.PINNING, State.GRAB: return 0.7
		State.PEEK: return 0.6
		State.INVESTIGATE: return 0.3
	return 0.0  # PRETEND stays silent on purpose


## True while the whole kitchen holds its breath.
func holds_breath() -> bool:
	return enabled and state in [State.NOTICED, State.GRAB]


func foot_over_player() -> float:
	var best := 0.0
	for i in 2:
		var f := body.feet[i]
		if f.y < 0.4:
			continue
		var flat_d := Vector2(f.x - player.global_position.x, f.z - player.global_position.z).length()
		best = maxf(best, clampf(1.0 - (flat_d - 1.5 * K) / (3.0 * K), 0.0, 1.0) * clampf(1.3 - f.y / (9.0 * K), 0.0, 1.0))
	return best


func _physics_process(dt: float) -> void:
	if enabled:
		_think(dt)
	var calm_face := state in [State.NOTICED, State.PRETEND]
	body.crouch = move_toward(body.crouch, _crouch_goal, dt * 0.8)
	body.angry = move_toward(body.angry, 1.0 if enabled and hostile and not calm_face and suspicion.level >= Suspicion.Level.SEARCHING else 0.0, dt * 2.0)
	body.stare = move_toward(body.stare, 1.0 if state == State.NOTICED else 0.0, dt * 1.5)
	body.neck_speed = 1.3 if state == State.NOTICED else 5.0
	body.pose(dt, _speed > 0.5)
	_update_feet_nodes()
	_bubble_time -= dt
	_bubble.visible = _bubble_time > 0.0
	var indoors := bubble_at != Vector3.INF
	_bubble.position = bubble_at if indoors else body.eye() + Vector3(0, 5.5, 0) * K
	_bubble.pixel_size = 0.0024 if indoors else 0.022 * K


func _think(dt: float) -> void:
	_time += dt
	_grace -= dt
	if mode == Mode.UNPREDICTABLE:
		_mood_timer -= dt
		if _mood_timer <= 0.0 and state == State.ROUTINE:
			_mood_timer = rng.randf_range(90.0, 150.0)
			hostile = not hostile
			suspicion.calm()
			say("..." if hostile else "What a lovely day~")
	var humming := (not hostile and state == State.ROUTINE) or state == State.PRETEND
	sfx.set_loop(sfx.hum, humming, -8.0)
	sfx.hum.global_position = body.eye()

	sees_player = visibility() * alertness if hostile and player.active else 0.0
	if hostile:
		var before := suspicion.level
		suspicion.see(sees_player, player.global_position, dt)
		suspicion.tick(dt)
		_react(before)
	_patience -= dt
	if suspicion.level == Suspicion.Level.HUNTING:
		if _since_hunt > 0.0:
			# Once she has lost the player she may look for one minute or for ten.
			_patience = 60.0 * pow(10.0, rng.randf())
		_since_hunt = 0.0
	else:
		_since_hunt += dt
	match state:
		State.ROUTINE: _routine(dt)
		State.INVESTIGATE: _investigate(dt)
		State.PEEK: _peek()
		State.HUNT: _hunt(dt)
		State.NOTICED: _noticed(dt)
		State.PRETEND: _pretend(dt)
		State.STOMP: _stomp(dt)
		State.REACH: _reach(dt)
		State.PINNING: _pinning(dt)
		State.GRAB: _grab(dt)
		State.STUNNED:
			_walk(dt, 0.0)
			if _time > 2.5:
				_set_state(State.ROUTINE)


func _react(before: int) -> void:
	if state in [State.STOMP, State.REACH, State.PINNING, State.GRAB, State.STUNNED,
			State.NOTICED, State.PRETEND]:
		return
	var level := suspicion.level
	if level == Suspicion.Level.HUNTING and state != State.HUNT and _since_hunt > NOTICE_AGAIN:
		# No shout and no warning: everything just goes quiet.
		_bubble_time = 0.0
		_path.clear()
		_set_state(State.NOTICED)
		return
	if level > before:
		match level:
			Suspicion.Level.CURIOUS: say("Hm? What was that?")
			Suspicion.Level.SEARCHING: say("I know I heard something...")
			Suspicion.Level.HUNTING: say("FOUND YOU~!", 2.5)
	if level == Suspicion.Level.HUNTING:
		if state != State.HUNT:
			_set_state(State.HUNT)
	elif state == State.HUNT:
		say("Where did you go, little thing?")
		_set_state(State.INVESTIGATE)
	elif level >= Suspicion.Level.CURIOUS and state == State.ROUTINE:
		_set_state(State.INVESTIGATE)


func _set_state(s: State) -> void:
	state = s
	_time = 0.0
	_repath = 0.0
	if s != State.PEEK and s != State.REACH and s != State.IDLE:
		_crouch_goal = 0.0
	if s != State.REACH and s != State.GRAB:
		body.reach_point = null
	if s == State.ROUTINE:
		_path.clear()


# --- Behaviour ------------------------------------------------------------

func _routine(dt: float) -> void:
	var spot: Dictionary = Kitchen.SPOTS[_spot]
	if _path.is_empty():
		_wait -= dt
		_face(spot.look * K, dt)
		body.look_at_point = (spot.look + Vector3(0, 14, 0)) * K
		_walk(dt, 0.0)
		if _wait <= 0.0:
			_spot = (_spot + rng.randi_range(1, Kitchen.SPOTS.size() - 1)) % Kitchen.SPOTS.size()
			_path = kitchen.path(body.ground, Kitchen.SPOTS[_spot].pos * K)
			_wait = rng.randf_range(5.0, 11.0)
	else:
		body.look_at_point = body.ground + (_forward() * 30.0 + Vector3(0, 12, 0)) * K
		_walk(dt, 8.0 * K)
		if _path.is_empty():
			say(Kitchen.SPOTS[_spot].text)


func _investigate(dt: float) -> void:
	var spot := suspicion.last_known
	body.look_at_point = spot
	if suspicion.level == Suspicion.Level.CALM:
		say("Must have been nothing.")
		_set_state(State.ROUTINE)
		return
	if suspicion.level == Suspicion.Level.CURIOUS:
		# Not sure enough to walk over yet: she stops and stares.
		_face(spot, dt)
		_path.clear()
		_walk(dt, 0.0)
		return
	_repath -= dt
	if _repath <= 0.0:
		_repath = 1.0
		_path = kitchen.path(body.ground, kitchen.lookout(spot))
	_walk(dt, 7.5 * K)
	if _path.is_empty():
		_face(spot, dt)
		if _time > 2.0 and _facing(spot):
			_set_state(State.PEEK)
			_crouch_goal = 1.0 if spot.y < 6.0 * K else 0.0
			say("Are you under there...?" if kitchen.cover_at(spot) >= 0 else "Come out, come out~")


func _peek() -> void:
	_walk(0.0, 0.0)
	# Sweep her eyes from side to side along the floor.
	var side := _forward().cross(Vector3.UP) * sin(_time * 1.3) * 9.0 * K
	body.look_at_point = suspicion.last_known + side + Vector3(0, 0.5, 0)
	if sees_player > 0.05 and _time > 1.5:
		body.look_at_point = player.head()
		if _can_reach():
			_start_reach()
			return
	if _time > 7.0 and _patience > 0.0:
		_search_on()
		return
	if _time > 7.0:
		suspicion.calm()
		say("Fine. You'll get hungry sooner or later~" if sees_player > 0.0 else "Hmph. I'll get you next time.")
		_set_state(State.ROUTINE)


## Nothing here, so she tries another hiding place nearby.
func _search_on() -> void:
	var near: Array[Vector3] = []
	for c in kitchen.covers:
		var r: Rect2 = c.rect
		var g := Vector2(body.ground.x, body.ground.z).clamp(r.position, r.end)
		var p := Vector3(g.x, 0.5, g.y)
		if _flat(p).length() < 70.0 and p.distance_to(suspicion.last_known) > 8.0:
			near.append(p)
	if sees_player > 0.0:
		say("I can wait~")
		_time = 1.5
		return
	if not near.is_empty():
		suspicion.last_known = near[rng.randi() % near.size()]
	suspicion.persistent = true
	suspicion.value = Suspicion.SEARCH_AT + 15.0
	suspicion.level = Suspicion.Level.SEARCHING
	say(["Not here...", "I've got all evening, you know.", "I can hear you breathing~"][rng.randi() % 3])
	_set_state(State.INVESTIGATE)


## She has seen the player. She goes still, then only her head turns.
func _noticed(dt: float) -> void:
	_walk(dt, 0.0)
	suspicion.unseen = 0.0
	if sees_player > 0.0 or _time < 0.5:
		suspicion.last_known = player.global_position
	body.look_at_point = suspicion.last_known + Vector3(0, 0.8, 0)
	if _time > NOTICE_TIME - 1.0:
		_face(suspicion.last_known, dt * 0.4)
	if _time < NOTICE_TIME:
		return
	if rng.randf() < pretend_chance:
		_pretend_time = rng.randf_range(5.0, 9.0)
		_wait = 0.0
		say("...")
		_set_state(State.PRETEND)
	else:
		say(["There you are.", "Oh. It's you.", "Don't run. It's more fun if you don't run."][rng.randi() % 3], 3.0)
		_set_state(State.HUNT)


## She hums and turns back to her chores, knowing exactly where the player is.
func _pretend(dt: float) -> void:
	suspicion.unseen = 0.0
	if sees_player > 0.0:
		suspicion.last_known = player.global_position
	var spot: Dictionary = Kitchen.SPOTS[_spot]
	_face(spot.look * K, dt)
	body.look_at_point = (spot.look + Vector3(0, 14, 0)) * K
	_walk(dt, 0.0)
	if _time > _pretend_time:
		say("Did you think I didn't see you?", 3.0)
		_set_state(State.HUNT)


func _hunt(dt: float) -> void:
	var goal := suspicion.last_known
	body.look_at_point = goal + Vector3(0, 0.5, 0)
	_repath -= dt
	if _repath <= 0.0:
		_repath = 0.35
		_path = kitchen.path(body.ground, kitchen.lookout(goal))
	var d := _flat(goal).length()
	var sure := suspicion.unseen < 0.6
	var covered := kitchen.is_covered(player.global_position)
	if sure and not covered and player.global_position.y < 1.5 and d < STOMP_RANGE and _swing_foot < 0:
		_start_stomp()
		return
	if _path.is_empty():
		_face(goal, dt)
		if (covered or player.global_position.y >= 1.5) and _facing(goal) and _swing_foot < 0:
			if goal.y < 6.0 * K:
				say("You can't hide from me~")
				_set_state(State.PEEK)
				_crouch_goal = 1.0
				return
			if _can_reach():
				_start_reach()
				return
	_walk(dt, 0.0 if d < 5.0 * K and not covered else 11.0 * K)


func _start_stomp() -> void:
	_set_state(State.STOMP)
	# Use the foot on the player's side.
	_stomp_foot = 1 if _flat(player.global_position).dot(_forward().cross(Vector3.UP)) > 0.0 else 0
	_stomp_from = body.feet[_stomp_foot]
	_stomp_target = player.global_position
	_path.clear()
	say(["Squish~!", "Hold still!", "Got you!"][rng.randi() % 3], 1.5)


func _stomp(dt: float) -> void:
	const RAISE := 1.0
	const LOCK := 0.55  # after this she commits, so a late dodge works
	const SLAM := 0.22
	const REST := 0.8
	_speed = 0.0
	body.look_at_point = player.global_position
	if _time < LOCK:
		_face(player.global_position, dt)
		var want := player.global_position
		var off := _flat(want)
		if off.length() < STOMP_RANGE + 1.5 * K and not kitchen.is_covered(want):
			_stomp_target = Vector3(want.x, 0, want.z)
	var foot := body.feet[_stomp_foot]
	if _time < RAISE:
		var t := smoothstep(0.0, 1.0, _time / RAISE)
		foot = _stomp_from.lerp(_stomp_target, t)
		foot.y = 6.5 * K * sin(t * PI / 2.0)
	elif _time < RAISE + SLAM:
		var t := (_time - RAISE) / SLAM
		foot = _stomp_target
		foot.y = 6.5 * K * (1.0 - t * t)
	elif foot.y > 0.0:
		foot = _stomp_target
		body.feet[_stomp_foot] = foot
		_land_foot(_stomp_foot, STOMP_FORCE, "stomp")
		return
	elif _time > RAISE + SLAM + REST:
		_set_state(State.HUNT if suspicion.level == Suspicion.Level.HUNTING else State.INVESTIGATE)
		return
	body.feet[_stomp_foot] = foot
	body.foot_yaw[_stomp_foot] = lerp_angle(body.foot_yaw[_stomp_foot], body.yaw, minf(1.0, dt * 6.0))


func _can_reach() -> bool:
	# The mouse hole is too small for her hand.
	return player.global_position.x > -Kitchen.HALF_X + 0.5 \
		and body.right_shoulder().distance_to(player.global_position) < 14.0 * K


func _start_reach() -> void:
	_set_state(State.REACH)
	_hand = body.hand_rest()
	body.reach_point = _hand
	say("Gotcha... come here...")


func _reach(dt: float) -> void:
	body.look_at_point = player.head()
	var target := player.global_position + Vector3(0, 0.6, 0)
	# Fast from above, slower and more careful near the floor.
	_hand = _hand.move_toward(target, dt * (5.0 + _hand.distance_to(target) * 0.6))
	var shoulder := body.right_shoulder()
	_hand = shoulder + (_hand - shoulder).limit_length(FriendBody.ARM * 2.0 * K)
	_hand.y = maxf(_hand.y, 0.9 * K)
	body.reach_point = _hand
	if _hand.distance_to(player.global_position + Vector3(0, 0.6, 0)) < 1.4 * K and player.active:
		player.active = false
		_set_state(State.GRAB)
	elif _time > 7.0:
		say("Tch. Slippery.")
		_set_state(State.HUNT if suspicion.level == Suspicion.Level.HUNTING else State.INVESTIGATE)


func _pinning(dt: float) -> void:
	_speed = 0.0
	body.look_at_point = player.head()
	var out := pin.tick(dt, player.hand_speed())
	if player.health.dead:
		return
	match out:
		PinState.Outcome.ESCAPED:
			say("Eh?! It slipped out!")
			_lift_off()
			_set_state(State.STUNNED)
		PinState.Outcome.RELEASED:
			if hostile:
				say("Aww... already broken?")
				suspicion.calm()
			else:
				say("Did I step on something? ...Whatever.")
			_lift_off()
			_set_state(State.ROUTINE)
		PinState.Outcome.CAPTURED:
			say("You're coming with me~")
			player.active = false
			_hand = body.hand_rest()
			_set_state(State.GRAB)
		PinState.Outcome.KILLED:
			say("Bye-bye, little bug.")
			player.health.damage(BodyHealth.Part.THORAX, 999.0, "slipper, slowly")


func _grab(dt: float) -> void:
	_hand = _hand.move_toward(player.global_position + Vector3(0, 0.8, 0), dt * 14.0 * K)
	body.reach_point = _hand
	body.look_at_point = player.head()
	if _time > 1.6:
		enabled = false
		captured_count += 1
		captured.emit()


func _lift_off() -> void:
	player.free_from_pin()
	pin = null
	_grace = 2.0
	_begin_swing(_stomp_foot, _foot_home(_stomp_foot), 0.6)


# --- Walking --------------------------------------------------------------

func _place_at(pos: Vector3, yaw: float) -> void:
	body.ground = pos
	body.yaw = yaw
	for i in 2:
		body.feet[i] = _foot_home(i)
		body.foot_yaw[i] = yaw
	_swing_foot = -1
	_speed = 0.0


func _forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, body.yaw)


func _foot_home(i: int) -> Vector3:
	return body.ground + Vector3(1.9 * K if i == 1 else -1.9 * K, 0, 0).rotated(Vector3.UP, body.yaw)


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x - body.ground.x, 0, p.z - body.ground.z)


func _face(p: Vector3, dt: float) -> void:
	var d := _flat(p)
	if d.length() > 1.0:
		body.yaw = rotate_toward(body.yaw, atan2(-d.x, -d.z), dt * 2.6)


func _facing(p: Vector3) -> bool:
	return _flat(p).length() < 1.0 or _forward().angle_to(_flat(p)) < 0.35


## Follow the path at `speed`; with no path or speed 0 she just settles.
func _walk(dt: float, speed: float) -> void:
	var want := 0.0 if _path.is_empty() else speed
	_speed = move_toward(_speed, want, dt * 14.0 * K)
	if not _path.is_empty() and speed > 0.0:
		_face(_path[0], dt)
		if not _facing(_path[0]):
			_speed = minf(_speed, speed * 0.35)
		# In corners a planted foot can lag, so she waits for it to catch up.
		var lag := maxf(_flat(body.feet[0]).length(), _flat(body.feet[1]).length())
		var pace := _speed * clampf(1.0 - (lag - 5.5 * K) / (2.0 * K), 0.0, 1.0)
		body.ground = body.ground.move_toward(_path[0], pace * dt)
		if _flat(_path[0]).length() < 1.2 * K:
			_path.remove_at(0)
	if _swing_foot >= 0:
		_swing_t += dt / _swing_len
		var i := _swing_foot
		var t := minf(_swing_t, 1.0)
		var p := _swing_from.lerp(_swing_to, smoothstep(0.0, 1.0, t))
		p.y = sin(t * PI) * 2.6 * K
		body.feet[i] = p
		body.foot_yaw[i] = lerp_angle(body.foot_yaw[i], body.yaw, minf(1.0, dt * 9.0))
		if t >= 1.0:
			p.y = 0.0
			body.feet[i] = p
			_swing_foot = -1
			_last_foot = i
			_land_foot(i, WALK_FORCE, "footstep")
		return
	var i := 1 - _last_foot
	var off := _foot_home(i).distance_to(body.feet[i])
	if _speed <= K and off < 1.2 * K:
		# The other foot may be the one out of place.
		i = _last_foot
		off = _foot_home(i).distance_to(body.feet[i])
	if off > 1.2 * K:
		var length := 0.42 if _speed > 9.0 * K else 0.55
		var lead := Vector3.ZERO
		if not _path.is_empty():
			var stride := minf(_speed * length * 1.3, _flat(_path[_path.size() - 1]).length())
			lead = _flat(_path[0]).normalized() * stride
		_begin_swing(i, _foot_home(i) + lead, length)


func _begin_swing(i: int, to: Vector3, length: float) -> void:
	_swing_foot = i
	_swing_t = 0.0
	_swing_len = length
	_swing_from = body.feet[i]
	_swing_to = Vector3(to.x, 0, to.z)


func _land_foot(i: int, force: float, kind: String) -> void:
	var pos := body.feet[i]
	pos.y = 0.0
	body.feet[i] = pos
	var heavy := kind == "stomp"
	sfx.play("thud", pos, 6.0 if heavy else 0.0, rng.randf_range(0.85, 1.0) * (0.8 if heavy else 1.0))
	stepped.emit(pos, 1.0 if heavy else 0.6)
	if _grace > 0.0:
		return
	if not player.take_foot(pos, body.foot_yaw[i], force, "slipper" if heavy else "stepped on"):
		return
	_stomp_foot = i
	_path.clear()
	if player.is_pinned:
		pin = PinState.new(hostile, rng)
		_set_state(State.PINNING)
		say("Mine now. Wriggle for me~" if hostile else "Huh? What did I step in?", 4.0)
	else:
		say("Ew. All over my slipper." if hostile else "Huh? Something crunched.", 4.0)


func _update_feet_nodes() -> void:
	for i in 2:
		var f := body.feet[i]
		var toe := Basis(Vector3.UP, body.foot_yaw[i])
		_shadows[i].transform = Transform3D(toe, Vector3(f.x, 0.03 + 0.01 * i, f.z))
		(_shadows[i].material_override as StandardMaterial3D).albedo_color.a = clampf(1.0 - f.y / (9.0 * K), 0.15, 1.0)
		_foot_bodies[i].transform = Transform3D(toe, Vector3(f.x, 0, f.z))
		_foot_bodies[i].collision_layer = Layers.FOOT if f.y < 0.05 else 0
