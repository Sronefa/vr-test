extends "res://tests/headset_tests.gd"
## Run: godot --headless --path . --fixed-fps 72 -s tests/pose_tests.gd
## Every pose but the first (that one is in body_tests), and what becomes of a drawing.

const OPEN := Vector3(-10, 0.05, 20)
var said := ""
var heard := 0.0
var drawn: Array[Drawing] = []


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
	player.hinted.connect(func(text: String) -> void: said = text)
	player.noise.connect(func(_pos: Vector3, loud: float) -> void: heard = maxf(heard, loud))
	player.drew.connect(func(d: Drawing) -> void:
		d.reparent(root)
		drawn.append(d))
	await _check_back()
	await _check_hug()
	await _check_edge()
	await _check_calm()
	await _check_tidy()
	await _check_wall()
	await _check_doodle()
	await _check_routine()
	await _check_common()
	await _check_gallery()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _afresh(pos := OPEN, yaw := 0.0) -> void:
	for k in 2:
		grip(k, false)
		hands[k].set_input("primary", Vector2.ZERO)
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	at = [Vector3(-0.3, 1.0, -0.15), Vector3(0.3, 1.0, -0.15)]
	held = [Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)]
	player.reset(pos, yaw)
	player.mind.level = 40.0
	heard = 0.0
	await step(80)


func _begin(kind: Rest.Kind, steps := 70) -> bool:
	var ok := player.rest.begin(kind)
	await step(steps)
	return ok and player.rest.on


## Moves a hand to a place in the world.
func _hand(k: int, to: Vector3) -> void:
	at[k] = player.origin.global_transform.affine_inverse() * to


func _reach(k: int, to: Vector3, steps := 20) -> void:
	var start := at[k]
	var goal := player.origin.global_transform.affine_inverse() * to
	for i in steps:
		at[k] = start.lerp(goal, (i + 1.0) / steps)
		await step()


func _above_floor(bones: Array) -> bool:
	return bones.all(func(b: String) -> bool: return player.own.rig.joint(b).y > player.global_position.y - 0.03)


const LIMBS := ["leftUpperLeg", "rightUpperLeg", "leftLowerLeg", "rightLowerLeg", "leftFoot", "rightFoot"]


func _check_back() -> void:
	await _afresh()
	check(await _begin(Rest.Kind.BACK), "you can lie down on your back")
	var up := -player.camera.global_basis.z
	check(player.head().y - player.global_position.y < 0.4 and up.y > 0.6, "low, looking up at the room")
	check(_above_floor(LIMBS) and player.own.rig.joint("rightFoot").distance_to(player.head()) > 1.1, "your legs lie in front of you")
	at = [head.origin + Vector3(-0.15, -0.05, 0.1), head.origin + Vector3(0.15, -0.05, 0.1)]
	await step(20)
	player.health.stamina = 10.0
	await step(72)
	check(player.health.stamina > 45.0, "hands behind your head, you recover fast (%.0f)" % player.health.stamina)
	check(player.mind.level > 40.2, "and calm down")
	player.jump()
	await step(30)
	check(player.rest.on, "getting up takes a moment")
	await step(90)
	check(not player.rest.on and absf(player.camera.global_basis.z.y) < 0.05, "then you stand and look ahead again")


func _check_hug() -> void:
	await _afresh()
	check(await _begin(Rest.Kind.HUG), "you can sit with your knees up")
	var rig := player.own.rig
	check(rig.joint("leftLowerLeg").y - player.global_position.y > 0.35 and _above_floor(LIMBS), "knees up, feet on the floor")
	var loose := player.rest.shows()
	for k in 2:
		_hand(k, rig.joint(["left", "right"][k] + "LowerLeg").lerp(rig.joint(["left", "right"][k] + "Foot"), 0.5))
	await step(3)
	for k in 2:
		grip(k, true)
	await step(10)
	check(player.rest.now.small() and player.rest.shows() < loose, "hands on your shins make you smaller")
	var a := Mind.new()
	var b := Mind.new()
	for i in 100:
		a.tick(0.1, 0.8, 0.1)
		b.tick(0.1, 0.8, 0.1, player.rest.shelter())
	check(100.0 - b.level < (100.0 - a.level) * 0.5, "smell and grief get to you less")
	grip(0, false)
	await step(5)
	check(not player.rest.now.small() and player.rest.shelter() == 1.0, "until you let go")


func _check_edge() -> void:
	await _afresh()
	check(not await _begin(Rest.Kind.EDGE, 5) and "edge" in said, "no sitting on an edge where there is none")
	# On the seat of the kitchen chair.
	var k := Kitchen.K
	var top := Vector3(13.5 * k + 0.4, 9.2 * k + 0.05, 20.0 * k)
	await _afresh(top, PI / 2.0)
	var firm := player.global_position
	check(await _begin(Rest.Kind.EDGE), "at the edge of the chair you can sit down (%s)" % said.replace("\n", " "))
	var seat := player.global_position
	var rig := player.own.rig
	var foot := rig.joint("leftFoot")
	check(foot.y < seat.y - 0.2 and rig.joint("leftLowerLeg").y > seat.y - 0.05, "your legs hang over it")
	var far := 0.0
	for i in 100:
		await step()
		far = maxf(far, rig.joint("leftFoot").distance_to(foot))
	check(far > 0.08, "and swing (%.2f)" % far)
	var calm := player.mind.level
	player.rest.shaken(0.5)
	await step(72)
	check(player.mind.level - calm < 0.01 and "close" in said, "her steps end the calm")
	hands[0].set_input("primary", Vector2(0, 1))
	await step(150)
	check(not player.rest.on and player.global_position.y > seat.y - 0.1, "pushing the stick to get up doesn't walk you off the edge")
	hands[0].set_input("primary", Vector2.ZERO)
	await step(10)
	check(Vector2(player.global_position.x - firm.x, player.global_position.z - firm.z).length() < 0.5, "you stand back from it")


func _check_calm() -> void:
	await _afresh()
	check(await _begin(Rest.Kind.CALM), "you can sit cross-legged")
	var now: Pose.Calm = player.rest.now
	var rig := player.own.rig
	check(_above_floor(LIMBS) and rig.joint("leftLowerLeg").distance_to(rig.joint("rightLowerLeg")) > 0.45, "knees out, nothing in the floor")
	for k in 2:
		_hand(k, now.knee(k) + Vector3(0, 0.08, 0))
	await step(5)
	for i in 72 * 14:
		for k in 2:
			hands[k].set_input("grip", now.breath())
		await step()
	check(now.harmony > 0.8, "breathing with the ring brings harmony (%.2f)" % now.harmony)
	check(player.mind.level > 60.0, "which does your mind good (%.1f)" % player.mind.level)
	var world := AudioServer.get_bus_index(&"World")
	check(player.fx.slit > 0.8, "you see through a slit (%.2f)" % player.fx.slit)
	check(player.rest.away() == 1.0 and AudioServer.is_bus_mute(world), "and hear nothing of the house")
	player.sfx.play("heart", player.head())
	player.sfx.play("bowl", player.head())
	check(player.sfx._pool.filter(func(v: AudioStreamPlayer3D) -> bool: return v.playing and v.bus == Sfx.CLOSE).size() >= 2, "but yourself")
	player.rest.shaken(0.5)
	check(now.harmony > 0.8, "her steps don't reach you")
	check(Tremor.passes(player) == 0.0, "not even through the floor")
	check((player.sfx._once("heart") as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "a single heartbeat ends")
	player.rest.shaken(1.0)
	check(now.harmony == 0.0, "a stomp breaks it")
	player.rest.ease = 0.0
	var before := player.mind.level
	await _press_along(now, 72 * 60)
	var gained := player.mind.level - before
	check(gained > 100.0, "simply pressing and letting go is enough, and it never runs out (%.0f)" % gained)
	await _press_along(now, 72 * 40)
	check(player.mind.level == Mind.FULL and "clear." in said, "until your mind is whole (%.0f)" % player.mind.level)
	for how: float in [0.5, 1.0, 0.0]:
		for k in 2:
			hands[k].set_input("grip", how)
		await step(72 * 20)
		check(now.harmony < 0.1, "holding still at %.1f is no use (%.2f)" % [how, now.harmony])
	player.mind.level = 0.0
	player.mind.broken = true
	await _press_along(now, 72 * 27)
	check(not player.mind.broken, "it mends a broken mind")
	player.rest.leave()
	check(player.fx.slit == 0.0 and not AudioServer.is_bus_mute(world) and AudioServer.get_bus_volume_db(world) > -0.1, "getting up brings the world back")
	# A mind that took all your strength is not a run you are out of breath from.
	player.mind.level = 0.0
	player.mind.broken = true
	player.health.stamina = 0.0
	await step(5)
	check(player.out_of_breath == 0.0 and not player.sfx.breath.playing, "a broken mind doesn't pant")
	player.mind.broken = false
	player.mind.level = 100.0
	player.health.stamina = 0.0
	await step(1)
	check(player.out_of_breath > 0.5 and player.sfx.breath.playing, "running until you drop does")


## Like someone who only knows open and closed, and is always a little late.
func _press_along(now: Pose.Calm, steps: int) -> void:
	for i in steps:
		for k in 2:
			_hand(k, now.knee(k) + Vector3(0.12, 0.2, 0.1))
			hands[k].set_input("grip", 1.0 if fmod(now._time - 0.4 + 9.0, 9.0) < Pose.Calm.IN else 0.0)
		await step()


func _check_tidy() -> void:
	await _afresh()
	player.marks.smear("saliva", 0.8)
	player.marks.smear("snot", 0.5)
	check(await _begin(Rest.Kind.TIDY), "you can kneel")
	check(_above_floor(LIMBS), "without knees in the floor")
	var now: Pose.Tidy = player.rest.now
	for i in 72 * 3:
		at[0] = head.origin + Vector3(-0.15, 0.08 + 0.08 * sin(i * 0.1), 0.05)
		await step()
	check(now.combed > 0.1 and player.mind.level > 41.0, "combing your hair calms you (%.2f)" % now.combed)
	var spit := player.marks.saliva
	var chest := player.own.rig.joint("neck").lerp(player.own.rig.joint("hips"), 0.6)
	for i in 72 * 14:
		_hand(0, chest + Vector3(0, 0.07 * sin(i * 0.1), -0.12))
		await step()
	check(absf(spit - player.marks.saliva - Pose.Tidy.WIPED) < 0.03, "rubbing takes off some spit, not all (%.2f)" % (spit - player.marks.saliva))
	check(player.marks.snot == 0.5, "and never snot")


func _check_wall() -> void:
	await _afresh()
	check(not await _begin(Rest.Kind.WALL, 5) and "wall" in said, "no leaning on nothing")
	# Facing a wall of the kitchen.
	var side := -76.95
	await _afresh(Vector3(side + 0.55, 0.05, 86.95), PI / 2.0)
	check(await _begin(Rest.Kind.WALL), "you can lean on it (%s)" % said.replace("\n", " "))
	check(player.facing().x > 0.95 and absf(player.head().y - player.global_position.y - 1.6) < 0.05, "standing, your back to it")
	var gap := player.head().x - side
	check(gap > 0.15 and gap < 0.45, "close to it (%.2f)" % gap)
	var foot := player.own.rig.joint("rightFoot")
	check(foot.y - player.global_position.y > 0.25 and foot.x > side, "one foot up against it, not in it")
	heard = 0.0
	await step(150)
	check(heard == 0.0, "silent with your arms down")
	at = [head.origin + Vector3(0.1, -0.36, -0.12), head.origin + Vector3(-0.1, -0.4, -0.2)]
	var before := player.mind.level
	await step(72 * 4)
	check(player.rest.now.humming and heard > 0.1 and heard < 0.2, "with your arms crossed you hum, and it can be heard")
	check(player.mind.level > before + 1.0, "humming calms you")


func _check_doodle() -> void:
	await _afresh()
	check(await _begin(Rest.Kind.DOODLE), "you can lie on your stomach")
	var now: Doodle = player.rest.now
	var rig := player.own.rig
	check(_above_floor(LIMBS) and rig.joint("leftFoot").y - player.global_position.y > 0.3, "feet in the air")
	check(rig.joint("leftUpperLeg").y - player.global_position.y < 0.3, "hips on the floor")
	_hand(1, now.crayons[2].global_position + Vector3(0, 0.05, 0))
	await step(3)
	grip(1, true)
	await step(5)
	check(now.holds[1] == 2, "a hand picks up the nearest crayon")
	# Straight across the paper, pressing a little too hard.
	var off := now.pen(player.hands[1]).origin - player.hands[1].global_position
	var a := now.sheet.global_transform * Vector3(-0.15, -0.02, 0)
	var b := now.sheet.global_transform * Vector3(0.15, -0.02, 0)
	await _reach(1, player.hands[1].global_position + Vector3(0, 0.15, 0))
	await _reach(1, a + Vector3(0, 0.1, 0) - off)
	check(now.sheet.ink == 0.0, "above the paper it draws nothing")
	await _reach(1, a - off, 6)
	await _reach(1, b - off, 40)
	check(now.sheet.ink > 0.28 and now.sheet.ink < 0.4, "a line of 30 cm (%.2f)" % now.sheet.ink)
	var mid := Drawing.dot_at(Vector3(0.0, 0, 0))
	check(now.sheet.dot(int(mid.x), int(mid.y)).is_equal_approx(Doodle.COLORS[2]), "in the color you chose")
	check(now.crayons[2].global_position.y > player.global_position.y - 0.005, "the crayon stops at the paper")
	check(player.mind.level > 40.3, "drawing does you good")
	var sheet := now.sheet
	var lies := sheet.global_position
	player.jump()
	await step(40)
	check(drawn == [sheet] and sheet.global_position.distance_to(lies) < 0.01, "your drawing stays where it is")
	await _begin(Rest.Kind.DOODLE, 10)
	player.jump()
	await step(5)
	check(drawn.size() == 1, "an empty sheet doesn't")


func _check_routine() -> void:
	await _afresh()
	check(await _begin(Rest.Kind.ROUTINE, 10), "you can start the stretching routine")
	var now: Routine = player.rest.now
	var most := player.health.max_stamina()
	var moves := []
	var high := 0.0
	for i in 72 * 60:
		if not player.rest.on:
			break
		# A person of flesh: hands glide to the rings, and they bow for the low ones.
		var bow := 1.0 if now.move == 4 and now._pause <= 0.0 else 0.0
		head.origin = head.origin.lerp(Vector3(0, 1.6 - 0.5 * bow, -0.3 * bow), 0.08)
		for k in 2:
			var to := now.goal(k) if now._pause <= 0.0 else player.global_position + Vector3(0.3 * (k * 2 - 1), 1.0, -0.1)
			at[k] = at[k].lerp(player.origin.global_transform.affine_inverse() * to, 0.1)
		if now.move not in moves:
			moves.append(now.move)
		if now.move == 1 and now.kept > 1.0:
			high = maxf(high, player.own.rig.joint("leftFoot").y - player.global_position.y)
		await step()
	check(moves == range(8) and now.done == 8, "eight moves, one after the other (%d done)" % now.done)
	check(high > 0.0 and high < 0.2, "your feet stay on the floor")
	check(not player.rest.on, "then it is over")
	check(player.health.max_stamina() > most * 1.3, "and you are limber")
	player.active = true
	player._limber = 0.05
	await step(20)
	check(absf(player.health.max_stamina() - most) < 1.0, "for a while")


func _check_common() -> void:
	for kind: int in Rest.Kind.values():
		if kind in [Rest.Kind.CIRCLE, Rest.Kind.EDGE, Rest.Kind.WALL]:
			continue
		await _afresh()
		await _begin(kind as Rest.Kind, 30)
		var children := player.get_child_count()
		player.take_foot(Footprint.landing(player.global_position, 0.0, 1), 0.0, 60.0, "a test")
		await step(3)
		check(not player.rest.on and player.rest.now == null and player.get_child_count() <= children, "her foot ends it: " + Rest.Kind.keys()[kind])
	await _afresh()
	player.toggle_prone()
	await step(20)
	check(await _begin(Rest.Kind.HUG, 20) and not player.prone, "you can go from crawling to sitting")
	check(await _begin(Rest.Kind.CALM, 20) and player.rest.kind() == Rest.Kind.CALM, "and from one pose to another")
	player.rest.ease = 0.0
	var before := player.mind.level
	player.rest.unwind(5.0)
	check(player.mind.level == before and "walk" in said, "poses can't mend everything without a walk")


func _check_gallery() -> void:
	var friend := Friend.new()
	root.add_child(friend)
	friend.setup(kitchen, player, player.sfx)
	friend.reset(Friend.Mode.HUNTER)
	friend._place_at(Vector3(-8, 0, 12) * Kitchen.K, 0.0)  # away from the counter, looking at it
	friend.body.look_at_point = Vector3(-8, 14, -20) * Kitchen.K
	await step(100)
	friend._path.clear()
	var gallery := Gallery.new()
	root.add_child(gallery)
	var d := drawn[0]
	gallery.add(d)
	var ahead := friend.body.gaze()
	var floor_ := friend.body.ground + Vector3(ahead.x, 0, ahead.z).normalized() * 7.0 * Kitchen.K
	d.global_position = floor_ - Vector3(ahead.x, 0, ahead.z).normalized() * 14.0 * Kitchen.K
	gallery.tick(1.0, friend)
	check(not d.seen, "she doesn't find a drawing behind her")
	d.global_position = Vector3(floor_.x, 0.01, floor_.z)
	gallery.tick(1.0, friend)
	check(d.seen and friend.suspicion.value > 0.0, "one in front of her she does, and wonders")
	gallery.next_day()
	check(gallery.hung == [d] and gallery.lying.is_empty(), "the next day it hangs on the fridge")
	check(d.global_basis.y.normalized().dot(Vector3.BACK) > 0.99 and d.global_position.y < 6.0, "picture side out, low enough for you")
	gallery.clear()
	friend.enabled = false
