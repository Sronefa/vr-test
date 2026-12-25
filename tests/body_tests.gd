extends "res://tests/headset_tests.gd"
## Run: godot --headless --path . --fixed-fps 72 -s tests/body_tests.gd
## Your own body in both outfits: clothes, steps and sitting down.

var hem := Vector3.ZERO  # the lowest skirt bone once the springs have moved it, from the hips
var skirt := -1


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
	for outfit: String in ["everyday", "stars_and_smoke"]:
		print("-- ", outfit)
		Character.outfit = outfit
		player = Player.new()
		root.add_child(player)
		player.setup(false, sfx)
		player.active = true
		await _afresh()
		_check_seams()
		await _check_steps()
		await _check_backwards()
		await _check_sitting()
		await _check_getting_up()
		player.queue_free()
		await process_frame
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _afresh() -> void:
	for k in 2:
		grip(k, false)
		hands[k].set_input("primary", Vector2.ZERO)
		hands[k].set_input("trigger", 0.0)
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	at = [Vector3(-0.3, 1.0, -0.15), Vector3(0.3, 1.0, -0.15)]
	player.reset(Vector3(-10, 0.05, 20), 0.0)
	await step(100)


## No scrap of cloth may be sewn to a shin at one corner and to the waist at another.
func _check_seams() -> void:
	var rig := player.own.rig
	var low := []
	for side: String in ["left", "right"]:
		for b: String in ["LowerLeg", "Foot"]:
			low.append(rig.bones[side + b])
	var torn := 0
	for m: MeshInstance3D in rig.find_children("Outfit*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var order: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var each := on.size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var share := PackedFloat32Array()
			for i in on.size() / each:
				var sum := 0.0
				for n in range(i * each, (i + 1) * each):
					var bone := m.skin.get_bind_bone(on[n])
					if bone < 0:
						bone = rig.skeleton.find_bone(m.skin.get_bind_name(on[n]))
					if bone in low:
						sum += weights[n]
				share.append(sum)
			for t in range(0, order.size(), 3):
				var c := [share[order[t]], share[order[t + 1]], share[order[t + 2]]]
				if c.max() - c.min() > 0.6:
					torn += 1
	check(torn == 0, "no cloth is torn between legs and waist (%d scraps)" % torn)


func _knee(k: int) -> float:
	var rig := player.own.rig
	var side: String = OwnBody.SIDES[k]
	var knee := rig.joint(side + "LowerLeg")
	return PI - (rig.joint(side + "UpperLeg") - knee).angle_to(rig.joint(side + "Foot") - knee)


func _watch_hem() -> void:
	var sk := player.own.rig.skeleton
	for i in sk.get_bone_count():
		if "skirtn05_4" in sk.get_bone_name(i).to_lower() or "skirtc04_l" in sk.get_bone_name(i).to_lower():
			skirt = i
	player.own.rig._sway.modification_processed.connect(func() -> void:
		hem = player.own.rig._to_rig * sk.get_bone_global_pose(skirt).origin - player.own.rig.joint("hips"))


func _check_steps() -> void:
	_watch_hem()
	await step(20)
	var still := hem
	hands[0].set_input("primary", Vector2(0, 1))
	await step(80)
	var most := [0.0, 0.0]
	var least := [9.0, 9.0]
	var slip := 0.0
	var both_up := 0
	var last := [Vector3.INF, Vector3.INF]
	for i in 100:
		await step()
		var up := 0
		for k in 2:
			most[k] = maxf(most[k], _knee(k))
			least[k] = minf(least[k], _knee(k))
			var foot: OwnBody.Foot = player.own._feet[k]
			if foot.time >= 1.0:
				if last[k] != Vector3.INF:
					slip = maxf(slip, last[k].distance_to(foot.at))
				last[k] = foot.at
			else:
				up += 1
				last[k] = Vector3.INF
		both_up += int(up == 2)
	check(most.min() > 0.75 and least.max() < 0.45, "knees bend and stretch in every stride (%.0f to %.0f degrees)" % [rad_to_deg(least.max()), rad_to_deg(most.min())])
	check(slip < 0.02, "a foot on the floor stays where it is (%.3f)" % slip)
	check(both_up == 0, "walking, one foot is always on the floor")
	check(hem.distance_to(still) > 0.03, "the skirt swings when you walk (%.2f)" % hem.distance_to(still))
	hands[0].set_input("trigger", 1.0)
	await step(80)
	both_up = 0
	for i in 60:
		await step()
		both_up += int(player.own._feet.all(func(f: OwnBody.Foot) -> bool: return f.time < 1.0))
	check(both_up > 5, "running, both feet leave the floor")
	hands[0].set_input("trigger", 0.0)
	hands[0].set_input("primary", Vector2.ZERO)
	await step(90)
	var rig := player.own.rig
	check(rig.joint("leftFoot").distance_to(rig.joint("rightFoot")) < 0.35 and _knee(0) < 0.5, "you come to rest with your feet under you")


func _check_backwards() -> void:
	hands[0].set_input("primary", Vector2(-0.6, -0.8))
	await step(60)
	var far := 0.0
	for i in 60:
		await step()
		for side: String in OwnBody.SIDES:
			var off := player.own.rig.joint(side + "Foot") - player.global_position
			far = maxf(far, Vector2(off.x, off.z).length())
	check(far < 0.95, "walking back and aside keeps the feet close (%.2f)" % far)
	hands[0].set_input("primary", Vector2.ZERO)
	await step(40)


## Brings a hand to a place, seen from where you sit.
func _reach(k: int, to: Vector3, steps := 30) -> void:
	var into := player.origin.global_transform.affine_inverse()
	var start := at[k]
	for i in steps:
		at[k] = start.lerp(into * (player.global_position + to), (i + 1.0) / steps)
		await step()


func _check_sitting() -> void:
	await _afresh()
	var rest := player.rest
	var own := player.own
	check(rest.sit(), "you can sit down on a free floor")
	await step(70)
	var seat := player.global_position
	var hips := own.rig.joint("leftUpperLeg").y - seat.y
	check(hips > 0.05 and hips < 0.2, "you sit on the floor (%.2f)" % hips)
	check(own.rig.joint("leftFoot").distance_to(own.rig.joint("rightFoot")) < 0.35, "your soles face each other")
	check(own.rig.joint("leftLowerLeg").distance_to(own.rig.joint("rightLowerLeg")) > 0.5, "your knees point outward")
	player.mind.level = 40.0
	player.mind.broken = false
	var shin := own.rig.joint("leftLowerLeg").lerp(own.rig.joint("leftFoot"), 0.4) - seat
	await _reach(0, shin)
	grip(0, true)
	await step(5)
	check(rest.held[0] == Rest.Hold.LEG, "a hand on your shin takes hold of the leg")
	await _reach(0, shin + Vector3(0.05, 0.1, -0.5))
	await step(300)
	check(rest.stretch(0) > 0.8 and rest.stiff[0] <= 0.0, "pulling it out in front of you stretches it")
	check(player.mind.level > 42.0, "stretching does your mind good (%.1f)" % player.mind.level)
	grip(0, false)
	await step(100)
	check(rest.ankles[0].distance_to(rest.home(0)) < 0.03, "the leg folds back")
	check(own.has_shoes(), "the shoes can come off")
	for k in 2:
		var foot := rest.ankles[k] + rest.way * 0.08
		await _reach(k, foot)
		grip(k, true)
		await step(5)
		check(rest.held[k] == Rest.Hold.SHOE and not rest.bare[k], "a hand on your foot takes the shoe")
		await _reach(k, foot + Vector3(0.45 * (k * 2 - 1), 0.2, 0.1))
		check(rest.bare[k] and own._loose[k].global_position.distance_to(player.hands[k].global_position) < 0.3, "the shoe comes off in your hand")
		grip(k, false)
		await step(10)
		check(absf(own._loose[k].global_position.y - seat.y) < 0.12, "and lies on the floor when you let go")
	check(own._shoes[0].all(func(m: Node3D) -> bool: return not m.visible), "your feet are bare")
	var before := player.mind.level
	await _rub(200)
	check(player.mind.level > before + 2.5 and rest.sore[0] < 0.5, "rubbing your feet calms you (%.1f)" % (player.mind.level - before))
	player.dread = 1.0
	before = player.mind.level
	await _rub(60)
	check(player.mind.level < before + 0.4, "not while you are terrified")
	player.dread = 0.0
	await _rub(1400)
	before = player.mind.level
	await _rub(144)
	check(rest.sore.max() <= 0.0 and player.mind.level - before < 0.8, "rested feet give nothing more")
	# One shoe back on by hand.
	await _reach(0, rest.shoes[0].origin)
	grip(0, true)
	await step(5)
	check(rest.held[0] == Rest.Hold.LOOSE, "a loose shoe can be picked up")
	await _reach(0, rest.ankles[0] + rest.way * 0.08)
	grip(0, false)
	await step(5)
	check(not rest.bare[0] and own._shoes[0][0].visible, "and put back on")
	check(player.global_position.distance_to(seat) < 0.05, "you stay where you sat down")


func _rub(steps: int) -> void:
	var rest := player.rest
	for i in steps:
		for k in 2:
			at[k] = player.origin.global_transform.affine_inverse() * (player.global_position + rest.ankles[k] + rest.side(k) * 0.08 \
				+ rest.way * (0.08 + 0.05 * sin(i * 0.12)) + Vector3(0, 0.05, 0))
		await step()


func _check_getting_up() -> void:
	var rest := player.rest
	hands[0].set_input("primary", Vector2(0, 1))
	await step(20)
	hands[0].set_input("primary", Vector2.ZERO)
	check(not rest.on, "pushing the stick gets you up")
	await step(40)
	check(player.head().y - player.global_position.y > 1.45 and player.own._shoes[1][0].visible and not player.own._loose[1].visible, "standing, with both shoes on")
	rest.sit()
	await step(30)
	player.toggle_prone()
	check(not rest.on and not player.prone, "so does the lie down button")
	await step(30)
	rest.sit()
	await step(30)
	var lands := Footprint.landing(player.global_position, 0.0, 1)
	player.take_foot(lands, 0.0, 60.0, "a test")
	await step(3)
	check(not rest.on, "her foot ends every break")
	await _afresh()
	player.health.hp[BodyHealth.Part.L_LEG] = 0.0
	player.health.hp[BodyHealth.Part.R_LEG] = 0.0
	check(player.health.locomotion() == BodyHealth.Move.CRAWL and not rest.sit(), "crushed legs can't sit like that")
	await _afresh()
	rest.sit()
	await step(20)
	player.put(Vector3(-10, 0.05, 20), 0.0)
	check(not rest.on, "being put somewhere else ends it too")
	await step(30)
