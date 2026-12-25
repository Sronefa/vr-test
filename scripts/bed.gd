class_name Bed
extends Node3D
## Her bed and her nights in it. She gets in at bedtime, turns over in her sleep, breathes,
## slaps the alarm clock without waking, and gets up for a snack or because she heard you.
## The duvet follows her body, for the eye in the shader and for your feet in here.

enum Phase { OUT, GOING, SITTING, DOWN, ASLEEP, UP, STANDING }

const TOP := 10.0  # of the mattress
const STAND_TOP := 10.0  # of the nightstand
const DUVET := Color("8f6fd0")
const DUVET_SECOND := Color("d9c6ff")
const CHECK := 2.6
const CORNER := Vector3(-44, TOP, 53)
const SPREAD := Vector2(28, 24.5)
const CELL := 1.75
const BESIDE := Vector3(-10.5, 0, 68)
const EDGE := Vector3(-18.3, 0, 68)
## The places she turns between: how far across the bed, and which way her front points.
const STOPS := [Vector2(-36.5, -PI / 2.0), Vector2(-30, 0), Vector2(-23.5, PI / 2.0)]
const LEAN := 2.3  # how far she shifts to reach the clock
const NIGHTSTAND_SIDE := 2
const WARNING := 2.4
const TURN := 1.3
const FORCE := 260.0
const BREATH := 4.6
const BLOWS := 16.0
const RINGS := 3.2
const HOLDS := 1.3
const CLOCK := Vector3(-13.3, STAND_TOP, 82.6)
const PALM := 2.3

signal tucked_in

var friend: Friend
var phase := Phase.OUT
var after := ""  # why she gets up: "snack", "noise"
var stop := NIGHTSTAND_SIDE
var turning := -1.0  # seconds into turning over, or -1
var warning := -1.0  # seconds until she turns, or -1
var ringing := -1.0  # seconds since the alarm went off, or -1
var stir := 0.0  # 1 wakes her
var _t := 0.0
var _next_turn := 0.0
var _next_ring := 0.0
var _from := Vector2.ZERO
var _to := 0
var _slapped := false
var _breath := 0.0
var _snored := false
var _hit := 0.0
var _heard_at := Vector3.ZERO
var _duvet := ShaderMaterial.new()
var _cloth := StaticBody3D.new()  # the duvet and what of her is not under it
var _cloth_shape := CollisionShape3D.new()
var _solid_her: Array[CollisionShape3D] = []
var _clock := Node3D.new()
var _shown := false


func _ready() -> void:
	var k := Kitchen.K
	var plane := PlaneMesh.new()
	plane.size = SPREAD
	plane.center_offset = Vector3(SPREAD.x / 2.0, 0, SPREAD.y / 2.0)
	plane.subdivide_width = 42
	plane.subdivide_depth = 36
	_duvet.shader = preload("res://shaders/duvet.gdshader")
	_duvet.set_shader_parameter("color", DUVET)
	_duvet.set_shader_parameter("second", DUVET_SECOND)
	_duvet.set_shader_parameter("size", CHECK)
	var m := Toon.mesh(plane, _duvet)
	m.position = CORNER * k
	m.scale = Vector3.ONE * k
	m.custom_aabb = AABB(Vector3.ZERO, Vector3(SPREAD.x, 8, SPREAD.y))
	add_child(m)
	_cloth.collision_layer = Layers.WORLD
	_cloth.collision_mask = 0
	_cloth.add_child(_cloth_shape)
	for i in 2:
		var shape := CollisionShape3D.new()
		shape.disabled = true
		_cloth.add_child(shape)
		_solid_her.append(shape)
	add_child(_cloth)
	_build_clock()
	_smooth_over()


func _build_clock() -> void:
	var k := Kitchen.K
	_clock.position = CLOCK * k
	_clock.rotation.y = -0.9
	add_child(_clock)
	var red := Toon.room(Toon.Kind.METAL, Color("ff5a6e"))
	var brass := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	var body := Toon.cylinder(1.1 * k, 0.8 * k, red)
	body.rotation.x = PI / 2.0
	body.position.y = 1.35 * k
	_clock.add_child(body)
	for side: float in [-1.0, 1.0]:
		var face := Toon.cylinder(0.95 * k, 0.05 * k, Toon.mat(Color("fffdf0")))
		face.rotation.x = PI / 2.0
		face.position = Vector3(0, 1.35, side * 0.41) * k
		_clock.add_child(face)
		for hand: Vector2 in [Vector2(0.7, 0.5), Vector2(0.45, 2.3)]:
			var pointer := Toon.box(Vector3(0.08, hand.x, 0.04) * k, Toon.mat(Color("2b1a30")))
			pointer.position = Vector3(sin(hand.y) * hand.x / 2.0, 1.35 + cos(hand.y) * hand.x / 2.0, side * 0.46) * k
			pointer.rotation.z = -hand.y
			_clock.add_child(pointer)
		var bell := Toon.ball(0.5 * k, brass)
		bell.position = Vector3(side * 0.65, 2.5, 0) * k
		_clock.add_child(bell)
		var leg := Toon.cylinder(0.12 * k, 0.6 * k, brass)
		leg.position = Vector3(side * 0.6, 0.3, 0) * k
		_clock.add_child(leg)
	Toon.fuse(_clock)


# --- Nights ---------------------------------------------------------------

func go(f: Friend) -> void:
	friend = f
	phase = Phase.GOING
	after = ""
	_t = 0.0
	friend._path = friend.kitchen.path(friend.body.ground, BESIDE * Kitchen.K)


func in_it() -> bool:
	return phase >= Phase.SITTING


func asleep() -> bool:
	return phase == Phase.ASLEEP


## She is needed somewhere else at once.
func leave() -> void:
	phase = Phase.OUT
	turning = -1.0
	warning = -1.0
	ringing = -1.0
	stir = 0.0
	if friend != null:
		friend.body.bed = 0.0
		friend.body.slap = null
	_clock.rotation.z = 0.0
	_smooth_over()


func tick(dt: float) -> void:
	_t += dt
	_hit -= dt
	var body := friend.body
	match phase:
		Phase.GOING:
			body.look_at_point = body.ground + (friend._forward() * 30.0 + Vector3(0, 12, 0)) * Kitchen.K
			friend._walk(dt, 6.0 * Kitchen.K)
			if friend._path.is_empty():
				var away := body.ground + Vector3(20, 0, 0) * Kitchen.K
				friend._face(away, dt)
				if friend._facing(away) and friend._speed < 1.0 and friend._swing_foot < 0:
					_next(Phase.SITTING)
					body.edge_feet = [body.feet[0], body.feet[1]]
					_from = Vector2(body.ground.x, body.ground.z)
					friend.say("Finally... bed.", 3.0)
		Phase.SITTING:
			var t := smoothstep(0.0, 1.0, minf(1.0, _t / 1.6))
			_perch(t, dt)
			if _t > 1.6:
				friend.sfx.play("thud", EDGE * Kitchen.K, 2.0, 0.9)
				_crush("her, sitting down")
				stop = NIGHTSTAND_SIDE
				_lie_at(STOPS[stop])
				_next(Phase.DOWN)
		Phase.DOWN:
			body.sit = 1.0
			body.bed = smoothstep(0.0, 1.0, minf(1.0, _t / 2.4))
			_crush("her, lying down")
			if _t > 2.4:
				friend.sfx.play("thud", STOPS[stop].x * Vector3.RIGHT * Kitchen.K, 4.0, 0.7)
				_next(Phase.ASLEEP)
				_next_turn = friend.rng.randf_range(12.0, 22.0)
				_next_ring = friend.rng.randf_range(35.0, 60.0)
				friend.say("...zzz", 3.0)
				_settle_cloth()
				tucked_in.emit()
		Phase.ASLEEP:
			_sleep(dt)
		Phase.UP:
			body.bed = 1.0 - smoothstep(0.0, 1.0, minf(1.0, _t / 1.7))
			_crush("her, getting up")
			if _t > 1.7:
				# Both feet come down beside the bed, whoever stands there.
				_next(Phase.STANDING)
				_from = Vector2(body.ground.x, body.ground.z)
				for i in 2:
					body.feet[i] = body.edge_feet[i]
					friend._land_foot(i, Friend.WALK_FORCE, "footstep")
					if friend.state != Friend.State.BED:
						return
		Phase.STANDING:
			_perch(1.0 - smoothstep(0.0, 1.0, minf(1.0, _t / 1.2)), dt)
			if _t > 1.2:
				body.sit = 0.0
				_up_again()
				return
	if in_it():
		for i in 2:
			body.feet[i] = body.bed_foot(i)
		_drape()


func _next(p: Phase) -> void:
	phase = p
	_t = 0.0


## Between standing beside the bed (0) and sitting on its edge (1).
func _perch(t: float, _dt: float) -> void:
	var body := friend.body
	body.ground = Vector3(lerpf(BESIDE.x, EDGE.x, t), 0, EDGE.z) * Kitchen.K
	body.yaw = lerp_angle(body.yaw, -PI / 2.0, 0.2)
	body.sit = t
	body.look_at_point = Vector3(4, 14, 68) * Kitchen.K


func _up_again() -> void:
	var why := after
	friend._set_state(Friend.State.ROUTINE)  # which calls leave()
	if why == "snack":
		friend.start_snack()
	elif why == "noise" and friend.hostile:
		friend.suspicion.last_known = _heard_at
		friend.suspicion.persistent = true
		friend.suspicion.value = Suspicion.SEARCH_AT + 15.0
		friend.suspicion.level = Suspicion.Level.SEARCHING
		friend.come_back_to_bed = true
		friend._set_state(Friend.State.INVESTIGATE)


func get_up(why: String) -> void:
	if not asleep() or turning >= 0.0:
		return
	after = why
	warning = -1.0
	ringing = -1.0
	friend.body.slap = null
	_lie_still(false)
	if stop != NIGHTSTAND_SIDE:
		_turn_to(NIGHTSTAND_SIDE)  # she gets out on this side, over anyone who is there
		return
	friend.say("Mmh... cheese..." if why == "snack" else ("WHO'S THERE?!" if friend.hostile else "Huh? Is it morning?"), 3.0)
	_next(Phase.UP)


## Noises go into her dreams until there have been too many.
func hear(pos: Vector3, loudness: float) -> void:
	if not asleep():
		return
	var head := friend.body.eye()
	var reach := 45.0 * Kitchen.K * float(friend.traits.hearing)
	var near := clampf(1.0 - pos.distance_to(head) / reach, 0.0, 1.0)
	stir += loudness * near * 0.55
	if loudness * near > 0.05:
		_heard_at = pos


func _sleep(dt: float) -> void:
	var body := friend.body
	stir = maxf(0.0, stir - dt * 0.035)
	if after != "" and turning < 0.0:
		get_up(after)
		return
	if stir >= 1.0 and turning < 0.0 and ringing < 0.0:
		stir = 0.0
		if friend.hostile:
			get_up("noise")
		else:
			_warn("Mmh... five more minutes...")
		return
	# Her breath stops when something has almost woken her.
	var held := stir > 0.55
	if not held:
		_breath = fmod(_breath + dt, BREATH)
		if _breath < dt * 2.0:
			_snored = false
		if not _snored and _breath > 0.1:
			_snored = true
			friend.sfx.play("snore", body.eye(), -2.0, 1.0)
	if warning >= 0.0:
		warning -= dt
		_buzz_mattress(0.35)
		if warning < 0.0:
			var other := (stop + 1 + friend.rng.randi() % 2) % 3
			_turn_to(NIGHTSTAND_SIDE if ringing >= 0.0 else other)
	elif turning >= 0.0:
		_turn_over(dt)
	elif ringing >= 0.0:
		_ring(dt)
	else:
		_next_turn -= dt
		_next_ring -= dt
		if _next_ring < 0.0:
			_next_ring = friend.rng.randf_range(60.0, 110.0)
			ringing = 0.0
			_slapped = false
		elif _next_turn < 0.0:
			_next_turn = friend.rng.randf_range(14.0, 30.0)
			_warn("Mmh...")
	_breathe_in(friend.player)


func _warn(words: String) -> void:
	warning = WARNING
	friend.say(words, WARNING)
	friend.sfx.play("thud", friend.body.eye(), -10.0, 2.2)


func _turn_to(there: int) -> void:
	_from = Vector2(friend.body.bed_x, friend.body.bed_turn)
	_to = there
	turning = 0.0
	_lie_still(false)


func _turn_over(dt: float) -> void:
	turning += dt
	var t := smoothstep(0.0, 1.0, minf(1.0, turning / TURN))
	_lie_at(_from.lerp(STOPS[_to], t))
	_crush("her, turning over in her sleep")
	if turning < TURN:
		return
	turning = -1.0
	stop = _to
	friend.sfx.play("thud", friend.body.bed_x * Vector3.RIGHT * Kitchen.K + Vector3(0, TOP, 70) * Kitchen.K, 5.0, 0.8)
	_buzz_mattress(1.0)
	_settle_cloth()


func _lie_at(place: Vector2) -> void:
	friend.body.bed_x = place.x
	friend.body.bed_turn = place.y


## Your knees feel the mattress before you see her move.
func _buzz_mattress(strength: float) -> void:
	if on_bed(friend.player.global_position):
		for h in friend.player.hands:
			h.buzz(strength, 0.06)


static func on_bed(p: Vector3) -> bool:
	var at := p / Kitchen.K
	return at.y > TOP - 0.5 and at.y < TOP + 9.0 and at.x > -44.5 and at.x < -15.5 and at.z > 51.5 and at.z < 92.0


# --- The alarm ------------------------------------------------------------

func _ring(dt: float) -> void:
	var before := ringing
	ringing += dt
	var k := Kitchen.K
	var body := friend.body
	if ringing < RINGS:
		_clock.rotation.z = 0.14 * sin(ringing * 70.0)
		if floorf(before / 0.4) != floorf(ringing / 0.4):
			friend.sfx.play("bell", _clock.global_position, 3.0, 0.7)
		if friend.player.global_position.distance_to(_clock.global_position) < 6.0 * k:
			for h in friend.player.hands:
				h.buzz(0.4, 0.05)
			if before == 0.0:
				friend.player.hinted.emit("Her alarm! Get away from the clock!")
		if before < 0.6 and ringing >= 0.6 and stop != NIGHTSTAND_SIDE:
			_warn("Nnngh...")
			warning = 1.0
		return
	_clock.rotation.z = 0.0
	var above := CLOCK + Vector3(0, 9.5, 0)
	var down := CLOCK + Vector3(0, 2.6, 0)
	var t := ringing - RINGS
	_lie_at(STOPS[stop] + Vector2(LEAN * smoothstep(0.0, 0.6, t) * (1.0 - smoothstep(1.0 + HOLDS, 1.9 + HOLDS, t)), 0))
	_crush("her, reaching for the clock")
	if t < 0.7:
		var rest := body.sleeping_hand(0)
		body.slap = rest.lerp(above, smoothstep(0.0, 1.0, t / 0.7))
	elif t < 0.85:
		body.slap = above.lerp(down, pow((t - 0.7) / 0.15, 2.0))
	elif not _slapped:
		_slapped = true
		body.slap = down
		_slam()
	elif t < 0.85 + HOLDS:
		body.slap = down
	elif t < 1.9 + HOLDS:
		body.slap = down.lerp(body.sleeping_hand(0), smoothstep(0.0, 1.0, (t - 0.85 - HOLDS) / 1.05))
	else:
		body.slap = null
		ringing = -1.0


## Palm down on the clock, without opening her eyes.
func _slam() -> void:
	var player := friend.player
	var at := _clock.global_position
	friend.sfx.play("slap", at, 6.0, 0.5)
	friend.sfx.play("thud", at, 6.0, 1.1)
	friend.say(["Snooze...", "Shut up...", "Five more minutes..."][friend.rng.randi() % 3], 2.5)
	var parts := player.body_points()
	var cover: Array[float] = []
	for points: PackedVector3Array in parts:
		var hit := 0
		for p in points:
			var gap := (p - at) / Kitchen.K
			hit += int(Vector2(gap.x, gap.z).length() < PALM and gap.y > -0.5 and gap.y < 3.0)
		cover.append(float(hit) / points.size())
	if cover.max() > 0.0:
		player.sfx.play("crack", player.head(), 4.0)
		player.health.crush(cover, Friend.STOMP_FORCE, "the snooze button")
	var off := player.global_position - at
	if not player.health.dead and absf(off.y) < 3.0 * Kitchen.K and off.length() < 6.0 * Kitchen.K:
		player.knock_down()
		player.velocity += (off * Vector3(1, 0, 1)).normalized() * 3.0 + Vector3(0, 2.5, 0)


# --- Her breath -----------------------------------------------------------

func mouth() -> Vector3:
	return friend.body.eye() / Kitchen.K + friend.body.lying_up() * -1.1


## In and out: the nightstand is a windy ledge while she sleeps next to it.
func wind(at: Vector3) -> Vector3:
	if not asleep() or stir > 0.55 or turning >= 0.0:
		return Vector3.ZERO
	var d := at / Kitchen.K - mouth()
	var ahead := friend.body.lying_front()
	if d.length() > BLOWS or absf(d.y) > 5.0 or d.angle_to(ahead) > 1.0:
		return Vector3.ZERO
	var power := 1.0 - d.length() / BLOWS
	var flat := (d * Vector3(1, 0, 1)).normalized()
	if _breath < 1.8:
		return -flat * 7.0 * power * sin(_breath / 1.8 * PI)
	if _breath > 2.1 and _breath < 4.0:
		return flat * 8.5 * power * sin((_breath - 2.1) / 1.9 * PI)
	return Vector3.ZERO


func _breathe_in(player: Player) -> void:
	if player.active and _breath < 1.8 and turning < 0.0 and stir <= 0.55 and (player.head() / Kitchen.K).distance_to(mouth()) < 1.5:
		friend.sfx.play("burp", player.head(), 0.0, 1.6)
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "a deep breath")
		friend.say("*cough* ...mmh. Dust.", 3.0)


# --- Weight ---------------------------------------------------------------

## Everything of you that is where she is now gets flattened. The rest is shoved aside.
func _crush(source: String) -> void:
	var player := friend.player
	if _hit > 0.0 or not player.active or player.health.dead or not on_bed(player.global_position):
		return
	var cover := covered_by_her(player.body_points())
	if cover.max() <= 0.0:
		return
	_hit = 2.0
	for h in player.hands:
		h.let_go()
		h.buzz(1.0, 0.6)
	player.sfx.play("crack", player.head(), 5.0)
	player.health.crush(cover, FORCE, source)
	if player.health.dead:
		return
	player.knock_down()
	var x := friend.body.bed_x
	var side := signf(player.global_position.x / Kitchen.K - x)
	if turning >= 0.0:
		side = signf(STOPS[_to].x - _from.x)
		x = STOPS[_to].x
	# Pushed ahead of her, which near the edge means over it.
	player.global_position = Vector3((x + side * 5.6) * Kitchen.K, (TOP + 1.2) * Kitchen.K, player.global_position.z)


func covered_by_her(parts: Array) -> Array[float]:
	var out: Array[float] = []
	for part in parts.size():
		var points: PackedVector3Array = parts[part]
		var hit := 0
		for p in points:
			var at := p / Kitchen.K
			for lump: Array in friend.body.lumps:
				if at.distance_to(Geometry3D.get_closest_point_to_segment(at, lump[0], lump[1])) < lump[2] + Footprint.THICK[part] / Kitchen.K:
					hit += 1
					break
		out.append(float(hit) / points.size())
	return out


# --- The duvet ------------------------------------------------------------

## Tells the shader where she is.
func _drape() -> void:
	var from: Array[Vector4] = []
	var to: Array[Vector3] = []
	var body := friend.body
	var full := smoothstep(0.55, 1.0, body.bed)
	var swell := 0.12 * sin(clampf(_breath / BREATH, 0.0, 1.0) * TAU) if asleep() else 0.0
	for i in 7:
		if i >= body.lumps.size() or full <= 0.0:
			from.append(Vector4.ZERO)
			to.append(Vector3.ZERO)
			continue
		var lump: Array = body.lumps[i]
		var a: Vector3 = lump[0] - CORNER
		var b: Vector3 = lump[1] - CORNER
		var r: float = lump[2] * full + (swell if i == 0 else 0.0)
		a.y *= full
		b.y *= full
		from.append(Vector4(a.x, a.y, a.z, r))
		to.append(b)
	_duvet.set_shader_parameter("lump_from", from)
	_duvet.set_shader_parameter("lump_to", to)
	_duvet.set_shader_parameter("tense", 1.0 if warning >= 0.0 else 0.0)


## Height of the duvet above the mattress, in layout units, at a point from its corner.
## The same sum as in duvet.gdshader.
func height(p: Vector2) -> float:
	var top := 0.0
	if asleep() and friend != null:
		for lump: Array in friend.body.lumps:
			var a: Vector3 = lump[0] - CORNER
			var b: Vector3 = lump[1] - CORNER
			var r: float = lump[2]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var t := clampf((p - Vector2(a.x, a.z)).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			var d := p.distance_to(Vector2(a.x, a.z) + ab * t)
			top = maxf(top, (lerpf(a.y, b.y, t) + r) * (1.0 - smoothstep(r * 0.4, r + 3.0, d)))
	return (top + 0.4 + 0.13 * sin(p.x * 1.3 + 2.0 * sin(p.y * 0.55)) + 0.08 * sin(p.y * 2.1 + p.x * 0.6)) * minf(p.x / 0.8, 1.0) * minf((SPREAD.x - p.x) / 0.8, 1.0)


## An empty bed.
func _smooth_over() -> void:
	var none: Array[Vector4] = []
	none.resize(7)
	none.fill(Vector4.ZERO)
	_duvet.set_shader_parameter("lump_from", none)
	_duvet.set_shader_parameter("tense", 0.0)
	_lie_still(true)
	for shape in _solid_her:
		shape.disabled = true


## She lies still again: what you walk on takes the shape of what you see.
func _settle_cloth() -> void:
	_drape()
	_lie_still(true)
	var k := Kitchen.K
	var body := friend.body
	for i in 2:
		var lump: Array = body.lumps[i]
		var a: Vector3 = lump[0]
		var b: Vector3 = lump[1]
		var capsule := CapsuleShape3D.new()
		capsule.radius = lump[2] * k
		capsule.height = (a.distance_to(b) + lump[2] * 2.0) * k
		_solid_her[i].shape = capsule
		_solid_her[i].disabled = false
		var up := (b - a).normalized() if a.distance_to(b) > 0.01 else Vector3.UP
		_solid_her[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), (a + b) / 2.0 * k)
	# Nobody ends up below the cloth.
	var p := friend.player.global_position / k - CORNER
	if on_bed(friend.player.global_position) and p.x > 0.0 and p.x < SPREAD.x and p.z > 0.0 and p.z < SPREAD.y:
		var least := (height(Vector2(p.x, p.z)) + TOP) * k + 0.05
		friend.player.global_position.y = maxf(friend.player.global_position.y, least)


func _lie_still(on: bool) -> void:
	_cloth_shape.disabled = not on
	if not on:
		for shape in _solid_her:
			shape.disabled = true
		return
	var across := int(SPREAD.x / CELL)
	var along := int(SPREAD.y / CELL)
	var tall := PackedFloat32Array()
	for z in along + 1:
		for x in across + 1:
			tall.append(height(Vector2(x, z) * CELL))
	var faces := PackedVector3Array()
	for z in along:
		for x in across:
			var i := x + z * (across + 1)
			var a := Vector3(x * CELL, tall[i], z * CELL)
			var b := Vector3((x + 1) * CELL, tall[i + 1], z * CELL)
			var c := Vector3(x * CELL, tall[i + across + 1], (z + 1) * CELL)
			var d := Vector3((x + 1) * CELL, tall[i + across + 2], (z + 1) * CELL)
			for v: Vector3 in [a, b, c, b, d, c]:
				faces.append((v + CORNER) * Kitchen.K)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	_cloth_shape.shape = shape
