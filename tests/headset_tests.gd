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
	await _check_climb()
	await _check_throw()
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
