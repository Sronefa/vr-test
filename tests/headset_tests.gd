extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/headset_tests.gd
## The player as in the headset, moved by made-up controllers and a made-up head.
## Poses follow the OpenXR rules for a grip pose: +X out of the left palm and out of the
## back of the right hand, -Z toward the thumb.

var _failed := 0
var _count := 0
var kitchen := Kitchen.new()
var player := Player.new()
var hands: Array[XRControllerTracker] = []
var head := Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
var at: Array[Vector3] = [Vector3(-0.25, 1.1, -0.35), Vector3(0.25, 1.1, -0.35)]
## Upright fists, thumbs up, fingers forward.
var held: Array[Basis] = [Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)]


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func step(n := 1) -> void:
	for i in n:
		for k in 2:
			hands[k].set_pose("grip", Transform3D(held[k], at[k]), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
		player.camera.transform = head
		await physics_frame


func _check_crouch() -> void:
	player.reset(Vector3(-10, 0.05, 20), 0.0)
	at = [Vector3(-0.25, 1.1, -0.35), Vector3(0.25, 1.1, -0.35)]
	await step(60)
	var tall := player.head().y - player.global_position.y
	hands[1].set_input("by_button", true)
	await step(30)
	hands[1].set_input("by_button", false)
	await step(60)
	var bent := player.head().y - player.global_position.y
	check(player.crouched and not player.prone and bent > 0.9 and bent < 1.15, "holding B bends your knees (%.2f instead of %.2f m)" % [bent, tall])
	check(player.shows() < 1.0 and player.shows() > 0.5, "and you are harder to see, but not as hard as on the floor")
	var from := player.global_position
	hands[0].set_input("primary", Vector2(0, 1))
	await step(72)
	hands[0].set_input("primary", Vector2.ZERO)
	var went := player.global_position.distance_to(from)
	check(went > 0.9 and went < 1.6, "and you go slower (%.1f m in a second)" % went)
	hands[1].set_input("by_button", true)
	await step(4)
	hands[1].set_input("by_button", false)
	await step(60)
	check(player.prone and not player.crouched, "a short press lies you down")
	hands[1].set_input("by_button", true)
	await step(30)
	hands[1].set_input("by_button", false)
	await step(60)
	check(player.crouched and not player.prone, "holding it gets you half up again")
	var roof := StaticBody3D.new()
	var over := CollisionShape3D.new()
	over.shape = BoxShape3D.new()
	(over.shape as BoxShape3D).size = Vector3(2, 0.1, 2)
	roof.add_child(over)
	roof.collision_layer = Layers.WORLD
	root.add_child(roof)
	roof.global_position = player.global_position + Vector3(0, 1.35, 0)
	await step(3)
	player.toggle_crouch()
	check(player.crouched, "under something low you stay down")
	roof.free()
	await step(3)
	hands[1].set_input("ax_button", true)
	await step(4)
	hands[1].set_input("ax_button", false)
	await step(60)
	check(not player.crouched and absf(player.head().y - player.global_position.y - tall) < 0.05, "and A stands you up")


func grip(k: int, on: bool) -> void:
	hands[k].set_input("grip", 1.0 if on else 0.0)


func _run() -> void:
	await process_frame
	for k in 2:
		var t := XRControllerTracker.new()
		t.name = ["left_hand", "right_hand"][k]
		t.type = XRServer.TRACKER_CONTROLLER
		t.hand = XRPositionalTracker.TRACKER_HAND_LEFT if k == 0 else XRPositionalTracker.TRACKER_HAND_RIGHT
		XRServer.add_tracker(t)
		hands.append(t)
	var sfx := Sfx.new()
	root.add_child(sfx)
	root.add_child(kitchen)
	root.add_child(player)
	player.setup(false, sfx)
	player.active = true
	player.reset(Vector3(-10, 0.05, 20), 0.0)
	await step(100)
	_check_hands()
	await _check_view()
	await _check_run()
	await _check_crouch()
	await _check_look()
	await _check_climb()
	await _check_throw()
	await _check_steps()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _check_hands() -> void:
	check(player.hands[0].position.distance_to(at[0]) < 0.001, "controllers move the hands")
	var own := player.own
	check(own != null, "the packed body is worn")
	for k in 2:
		var f := player.hands[k].fingers()
		check(f.x.dot(player.facing()) > 0.99 and f.y.y > 0.99, "fingers forward, thumb up (%d)" % k)
		check((-player.hands[k].model.global_basis.z).dot(player.facing()) > 0.99, "the simple glove points the same way (%d)" % k)
		if own == null:
			continue
		var side: String = OwnBody.SIDES[k]
		var wrist := own.rig.joint(side + "Hand")
		var knuckles := Vector3.ZERO
		for i in own.rig.skeleton.get_bone_count():
			var low := own.rig.skeleton.get_bone_name(i).to_lower()
			if "middle" in low and own.rig._is_under(i, own.rig.bones[side + "Hand"]):
				knuckles = own.rig._to_rig * own.rig.skeleton.get_bone_global_pose(i).origin
				break
		check((knuckles - wrist).normalized().dot(player.facing()) > 0.9, "the model's knuckles are in front of its wrist (%d)" % k)
		check(wrist.distance_to(player.hands[k].global_position) < 0.16, "the wrist is behind the controller (%.2f m)" % wrist.distance_to(player.hands[k].global_position))


func _check_view() -> void:
	player.toggle_prone()
	await step(60)
	var low := player.head().y - player.global_position.y
	check(absf(low - Player.EYE_PRONE) < 0.03, "lying down lowers the eyes (%.2f)" % low)
	head.origin.y += 0.1
	await step(60)
	check(absf(player.head().y - player.global_position.y - low - 0.1) < 0.02, "the view follows a raised head while lying down")
	head.origin.y -= 1.0
	await step(60)
	check(player.head().y - player.global_position.y > 0.15, "really lying down doesn't put the eyes in the floor")
	head.origin.y = 1.6
	await step(60)
	player.toggle_prone()
	await step(60)
	check(absf(player.head().y - player.global_position.y - 1.6) < 0.03, "and up again")
	var before := player.global_position
	var way := player.facing()
	player.hold_view()
	var moved := Transform3D(Basis(Vector3.UP, 1.2), Vector3(1.0, 0, -0.7))
	head = moved * head
	for k in 2:
		at[k] = moved * at[k]
		held[k] = moved.basis * held[k]
	await step(30)
	check(player.global_position.distance_to(before) < 0.05 and player.facing().dot(way) > 0.99,
		"recentring the headset leaves you where you are (%.2f m)" % player.global_position.distance_to(before))


func stick(k: int, to: Vector2) -> void:
	hands[k].set_input("primary", to)


func pace() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func rested() -> void:
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	held = [Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)]
	at = [Vector3(-0.25, 1.1, -0.35), Vector3(0.25, 1.1, -0.35)]
	player.camera.transform = head
	player.look_level()
	player.reset(Vector3(-10, 0.05, 20), 0.0)
	await step(30)


func _check_run() -> void:
	var said: Array[String] = []
	var listen := func(text: String) -> void: said.append(text)
	player.hinted.connect(listen)
	await rested()
	stick(0, Vector2(0, 1))
	await step(10)
	check(absf(pace() - Player.WALK) < 0.2, "the left stick walks (%.1f m/s)" % pace())
	hands[0].set_input("primary_click", true)
	await step(5)
	check(absf(pace() - Player.SPRINT) < 0.3, "a click runs (%.1f m/s)" % pace())
	hands[0].set_input("primary_click", false)
	await step(20)
	check(absf(pace() - Player.SPRINT) < 0.3, "and goes on without holding it in")
	stick(0, Vector2.ZERO)
	await step(5)
	stick(0, Vector2(0, 1))
	await step(5)
	check(absf(pace() - Player.WALK) < 0.2, "until the stick is let go")
	hands[0].set_input("trigger", 1.0)
	await step(5)
	check(absf(pace() - Player.SPRINT) < 0.3, "the left trigger runs too")
	hands[0].set_input("trigger", 0.0)
	await step(5)
	check(absf(pace() - Player.WALK) < 0.2, "while it is held")
	check(said.is_empty(), "nothing to complain about")
	hands[0].set_input("trigger", 1.0)
	player.health.stamina = 6.0
	await step(30)
	check(absf(pace() - Player.WALK) < 0.2 and said == ["Out of breath"], "no running without breath, and it says so once (%.1f m/s, %s)" % [pace(), said])
	await step(90)
	check(absf(pace() - Player.SPRINT) < 0.3, "until you have some again")
	hands[0].set_input("trigger", 0.0)
	player.health.fractured[BodyHealth.Part.L_LEG] = true
	player.health.adrenaline = 0.0
	hands[0].set_input("primary_click", true)
	await step(5)
	hands[0].set_input("primary_click", false)
	check(pace() < Player.WALK and said.size() == 2, "a broken leg doesn't run, and it says so (%.1f m/s, %s)" % [pace(), said])
	stick(0, Vector2.ZERO)
	player.hinted.disconnect(listen)


func gaze() -> float:
	return rad_to_deg(asin(clampf(-player.camera.global_basis.orthonormalized().z.y, -1.0, 1.0)))


func flick(to: Vector2, frames := 4) -> void:
	stick(1, to)
	await step(frames)
	stick(1, Vector2.ZERO)
	await step(4)


func _check_look() -> void:
	await rested()
	var eye := player.head()
	var way := player.facing()
	await flick(Vector2(0.2, -1))
	check(absf(gaze() + 15.0) < 0.5, "the right stick looks down one step (%.0f)" % gaze())
	check(player.head().distance_to(eye) < 0.01 and player.facing().dot(way) > 0.999, "around your eyes, without turning")
	await flick(Vector2(0, -1), 30)
	check(absf(gaze() + 45.0) < 0.5, "holding it goes on (%.0f)" % gaze())
	head.basis = Basis(Vector3.UP, 1.2)
	await step(3)
	check(absf(gaze() + 45.0) < 0.5 and absf(player.camera.global_basis.x.y) < 0.01, "the horizon stays level when you turn your head")
	await flick(Vector2(1, 0.2))
	check(absf(gaze() + 45.0) < 0.5 and absf(player.camera.global_basis.x.y) < 0.01, "and when you turn with the stick")
	check(player.head().distance_to(eye) < 0.02, "still on the same spot (%.3f m)" % player.head().distance_to(eye))
	head.basis = Basis.IDENTITY
	await step(3)
	way = player.facing()
	var from := player.global_position
	stick(0, Vector2(0, 1))
	await step(36)
	stick(0, Vector2.ZERO)
	await step(5)
	var gone := player.global_position - from
	check(gone.normalized().dot(way) > 0.99 and absf(gone.y) < 0.05 and gone.length() > 0.8, "walking stays level (%.2f m)" % gone.length())
	check(absf(player.head().y - player.global_position.y - 1.6) < 0.02, "at the same height")
	# Leaning and stepping about in the real room.
	head.origin += Vector3(0.3, 0, -0.2)
	await step(5)
	check(absf(player.head().y - player.global_position.y - 1.6) < 0.02 and ((player.head() - player.global_position) * Vector3(1, 0, 1)).length() < 0.03, "a real step takes the body along")
	head.basis = Basis(Vector3.RIGHT, deg_to_rad(-60))
	await step(3)
	check(gaze() < -80.0 and player.facing().dot(way) > 0.99, "looking down yourself as well never turns the view over (%.0f)" % gaze())
	head.basis = Basis.IDENTITY
	await flick(Vector2(0, 1), 100)
	check(absf(gaze() - 45.0) < 0.5, "up works the same (%.0f)" % gaze())
	hands[1].set_input("primary_click", true)
	await step(3)
	hands[1].set_input("primary_click", false)
	check(absf(gaze()) < 0.5 and player.neck.transform == Transform3D.IDENTITY, "a click looks straight again")
	# On your back in bed, with your feet the way you faced.
	await rested()
	head = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.4, 0))
	await step(30)
	check(gaze() > 89.0, "on your back you see the ceiling")
	await flick(Vector2(0, -1), 105)
	check(absf(gaze()) < 1.0, "the stick brings the room in front of you (%.0f)" % gaze())
	check(player.facing().dot(Vector3.FORWARD) > 0.99, "with your feet ahead")
	var level := gaze()
	head.basis = Basis(Vector3.FORWARD, 0.5) * Basis(Vector3.RIGHT, PI / 2.0)
	await step(3)
	check(absf(gaze() - level) < 4.0 and absf(player.facing().angle_to(Vector3.FORWARD) - 0.5) < 0.05 and absf(player.camera.global_basis.x.y) < 0.15,
		"and turning your head on the pillow looks aside (%.0f, %.2f)" % [gaze(), player.facing().angle_to(Vector3.FORWARD)])
	await rested()


## Hand over hand up the towel by the oven, with trembling hands and arms of a normal length.
func _check_climb() -> void:
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	held = [Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)]
	var k := Kitchen.K
	player.camera.transform = head
	player.reset(Vector3(4.0 * k, 0.05, Kitchen.COUNTER_FRONT * k + 1.15), 0.0)
	at = [Vector3(-0.2, 1.7, -0.45), Vector3(0.2, 1.7, -0.45)]
	await step(30)
	var up := false
	var highest := 0.0
	for pull in 260:
		var hand := pull % 2
		at[hand] = Vector3(-0.2 + 0.4 * hand, 1.75, -0.45)
		await step(6)
		grip(hand, true)
		await step(4)
		if pull == 0:
			check(player.hands[0].climbing != null, "a hand on the towel holds on")
		grip(1 - hand, false)
		for i in 24:
			at[hand].y = lerpf(1.75, 0.95, (i + 1) / 24.0) + 0.001 * sin(i * 2.0)
			await step()
		highest = maxf(highest, player.global_position.y)
		player.health.stamina = 100.0
		if player.is_on_floor() and player.global_position.y > Kitchen.COUNTER_TOP - 0.2:
			up = true
			break
	grip(0, false)
	grip(1, false)
	check(up, "hand over hand to the worktop (%.1f of %.1f m)" % [highest, Kitchen.COUNTER_TOP])


func _check_throw() -> void:
	player.reset(Vector3(-10, 0.05, 20), 0.0)
	at = [Vector3(-0.25, 1.1, -0.3), Vector3(0.25, 1.1, -0.3)]
	await step(30)
	var item := Item.create("sugar")
	item.gravity_scale = 0.0
	item.position = player.hands[1].global_position
	root.add_child(item)
	at[1].z += 0.6
	await step(5)
	grip(1, true)
	await step(3)
	check(player.hands[1].item == null, "nothing within reach yet")
	at[1].z -= 0.6
	await step(3)
	check(player.hands[1].item == item, "a fist closed a moment too early still catches")
	for i in 12:
		at[1] += Vector3(0, 0.01, -0.05)
		# A frame without a new pose, as when two physics steps share one.
		await step()
		if i == 11:
			await step()
	grip(1, false)
	await step(2)
	check(item.linear_velocity.dot(player.facing()) > 2.5, "a throw goes forward (%.1f m/s)" % item.linear_velocity.dot(player.facing()))
	at[1] += Vector3(3, 0, 0)
	await step(2)
	check(player.hand_speed() < 2.0, "a controller that jumps is no yank (%.1f)" % player.hand_speed())
	for i in 90:
		at[0] += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.001
		at[1] += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.001
		await step()
	check(player.hand_speed() < PinState.STILL_SPEED, "trembling hands still count as still (%.2f)" % player.hand_speed())


## Her steps in your hands.
func _felt(from: Vector3, weight := 0.6) -> Vector2:
	for h in player.hands:
		h.still()
	var t := Tremor.new()
	t.step(player, player.global_position + from * Kitchen.K, weight)
	t.tick(player, 0.0)
	return Vector2(player.hands[0].shaking(), player.hands[1].shaking())


func _check_steps() -> void:
	player.reset(Vector3(-10, 0.05, 20), 0.0)
	await step(60)
	var ahead := player.facing()
	var right := ahead.cross(Vector3.UP)
	var before := 0.0
	var grows := true
	for d: float in [59.0, 45.0, 30.0, 15.0, 5.0, 1.0]:
		var s := _felt(ahead * d).x
		grows = grows and s > before
		before = s
	check(grows and before > 0.7, "her steps get stronger as she comes closer (%.2f beside you)" % before)
	check(_felt(ahead * 59.0).x >= 0.1 and _felt(ahead * 61.0).x == 0.0, "you feel her from the other side of the kitchen, and no farther")
	check(_felt(ahead * 30.0, 1.0).x > _felt(ahead * 30.0).x * 1.5, "a stomp is stronger")
	check(_felt(ahead * 20.0, 0.08).x == 0.0 and _felt(ahead * 6.0, 0.08).x > 0.0, "tiptoeing you only feel up close")
	var beside := _felt(right * 20.0)
	check(beside.y > beside.x * 1.5, "stronger in the hand on her side (%s)" % beside)
	beside = _felt(-right * 20.0)
	check(beside.x > beside.y * 1.5, "on the left too")
	player.velocity.y = 6.0
	player.global_position.y += 1.0
	await step(3)
	check(_felt(ahead * 10.0) == Vector2.ZERO, "not while you are in the air")
	await step(90)
	for h in player.hands:
		h.still()
		h.buzz(0.9, 0.3)
	var t := Tremor.new()
	t.step(player, player.global_position + ahead * 40.0 * Kitchen.K, 0.6)
	t.tick(player, 0.0)
	check(is_equal_approx(player.hands[0].shaking(), 0.9), "a far step does not cut off something stronger")
	await step(30)
	check(player.hands[0].shaking() == 0.0, "and it ends")
	var pulses := 0
	t = Tremor.new()
	t.step(player, player.global_position + ahead * 4.0 * Kitchen.K, 1.0)
	var was := 0.0
	for i in 72:
		t.tick(player, 1.0 / 72.0)
		await step()
		var now := player.hands[0].shaking()
		pulses += int(now > 0.0 and was == 0.0)
		was = now
	check(pulses == 3 and t._due.is_empty(), "a stomp rolls on (%d pulses)" % pulses)
