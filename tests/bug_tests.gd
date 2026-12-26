extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/bug_tests.gd
## Things that once went wrong where two parts of the game meet: saving, passing out, being
## carried, other sizes, and taking the headset off at an odd moment.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend
var hands: Array[XRControllerTracker] = []


func _initialize() -> void:
	Rig.use_packed = false
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func fresh(pos: Vector3, mode := Friend.Mode.HUNTER) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.traits = Friend.PLAIN
	fr.enabled = false
	fr.stage(Vector3(32, 0, 22) * Kitchen.K, Vector3(40, 0, 22) * Kitchen.K, 0.0)
	pl.put(pos, 0.0)
	await wait(0.3)


func build(size: float) -> void:
	if game != null:
		game.queue_free()
		await wait(0.1)
	Kitchen.size_cm = size
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_bugs.cfg"
	game.SETTINGS = "user://test_bugs_settings.cfg"
	game.made_up_headset = true
	root.add_child(game)
	pl = game.player
	fr = game.friend
	await wait(0.3)


func _run() -> void:
	for i in 2:
		var t := XRControllerTracker.new()
		t.name = ["left_hand", "right_hand"][i]
		t.type = XRServer.TRACKER_CONTROLLER
		XRServer.add_tracker(t)
		hands.append(t)
		t.set_pose("grip", Transform3D(Basis.IDENTITY, Vector3(-0.25 + 0.5 * i, 1.1, -0.35)), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	await build(3.0)
	pl.camera.position.y = 1.6
	_check_floor()
	await _check_saving()
	await _check_scraps()
	await _check_passing_out()
	await _check_dying_in_her_hand()
	await _check_her_ways()
	await _check_kneeling()
	await _check_lifted()
	await _check_hands()
	await _check_headset_off()
	await _check_climbs()
	for size: float in [1.5, 6.0, 8.5]:
		await build(size)
		await _check_climbs()
		if size > 3.0:
			await _check_doors()
	await _check_bars()
	for file: String in [game.SAVE, game.SETTINGS]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _kinds(stays: bool) -> Array:
	var out := []
	for i: Item in game._items.filter(func(i: Variant) -> bool: return is_instance_valid(i) and not i.is_queued_for_deletion()):
		if game._stays(i) == stays:
			out.append(i.kind)
	out.sort()
	return out


## What you brought home is still there after a break, and nothing is there twice.
func _check_saving() -> void:
	await fresh(Kitchen.HOME, Friend.Mode.CLUELESS)
	game._add_item("cheese", Kitchen.HOME + Vector3(0.8, 0.3, 0.5))
	var grape: Item = game._add_item("grape", Kitchen.HOME + Vector3(-0.8, 0.4, 0.5))
	grape.bite()
	for i: Item in game._items:
		if i.kind == "nail":
			i.queue_free()
	await wait(0.5)
	game.best = 1
	game._begin_ending("slept")
	await wait(4.0)
	check(game.day == 2 and game.best == 2, "a night at home counts for the record at once")
	var before := _kinds(true)
	check("cheese" in before and "nail" not in before, "home holds what you stored")
	game.to_menu()
	await wait(0.2)
	game.resume()
	await wait(0.5)
	check(_kinds(true) == before, "and still does when you continue (%d of %d things)" % [_kinds(true).size(), before.size()])
	var left: Array = game._items.filter(func(i: Variant) -> bool:
		return is_instance_valid(i) and not i.is_queued_for_deletion() and i.kind == "grape" and Kitchen.in_hole(i.global_position, 0.0))
	check(left.size() == 1 and left[0].bites == 3, "with the bites you had taken")


## Whatever held you when you passed out has let go in the morning.
func _check_passing_out() -> void:
	await fresh(Vector3(-28, 0.05, 0))
	game.accidents.glue(1)
	await wait(0.1)
	check(pl.glued, "stuck under her foot")
	pl.needs.level.energy = 0.0
	await wait(0.2)
	check(game.phase == game.Phase.ENDING and not pl.glued, "passing out there, you come loose")
	game._wake_up()
	fr.enabled = false
	var at := pl.global_position
	await wait(0.5)
	check(pl.global_position.distance_to(at) < 1.0, "and wake up where you fell")
	await fresh(Vector3(90, 0, 57) * Kitchen.K)
	var lounge: Lounge = game.kitchen.living.lounge
	lounge._close_on(lounge.plants[0], pl, game.sfx)
	await wait(0.3)
	check(pl.fx.narrow_of("leaf") > 0.0, "caught in a flytrap")
	pl.needs.level.energy = 0.0
	await wait(0.2)
	game._wake_up()
	fr.enabled = false
	await wait(0.3)
	check(pl.fx.narrow_of("leaf") == 0.0 and pl.stuck == 0.0, "the morning after, nothing darkens your view")


## Bleeding to death while her hand closes used to leave you stuck between the two.
func _check_dying_in_her_hand() -> void:
	await fresh(Vector3(-28, 0.05, 0))
	fr.reset(Friend.Mode.HUNTER)
	fr._place_at(Vector3(-28, 0, 14), 0.0)
	fr._start_reach()
	pl.active = false
	fr._set_state(Friend.State.GRAB)
	await wait(0.5)
	pl.health.die_of("blood loss")
	await wait(2.5)
	check(game.phase == game.Phase.ENDING and game.captivity == null, "dead is dead, even in her hand")
	await wait(9.0)
	check(game.phase == game.Phase.CARD, "and the card comes")


func _check_her_ways() -> void:
	var k: Kitchen = game.kitchen
	var s := Kitchen.K
	var lost := 0
	for x in range(-28, 54):
		for z in range(-13, 46):
			var p := Vector3(x, 0, z) * Kitchen.CELL
			if k.can_stand(p) and k.path(Kitchen.SPOTS[0].pos * s, p)[-1].distance_to(p) > 0.1:
				lost += 1
	check(lost == 0, "she can walk to every place she could stand (%d lost)" % lost)
	var astray := []
	for c in k.covers:
		var r: Rect2 = c.rect
		var under := Vector3(r.get_center().x, 0.1, r.get_center().y)
		var way := k.path(Kitchen.SPOTS[0].pos * s, k.lookout(under))
		if Kitchen._between_walls(way[-1]) != Kitchen._between_walls(under):
			astray.append((under / s).round())
	check(astray.is_empty(), "she looks for you from the room you are in %s" % [astray])


## Picked up from under or behind something, you don't pass through it.
## Every doorway has floor from one room to the next, across its whole width.
func _check_floor() -> void:
	var space := pl.get_world_3d().direct_space_state
	for way: Array in [["kitchen and hallway", Vector3(24.5, 0, 31), Vector3.BACK], ["kitchen and bedroom", Vector3(-20.5, 0, 31), Vector3.BACK],
			["hallway and living room", Vector3(40, 0, 62.5), Vector3.RIGHT], ["kitchen and bathroom", Vector3(41, 0, 21.5), Vector3.RIGHT],
			["hallway and doorstep", Vector3(27.5, 0, 93), Vector3.BACK]]:
		var along: Vector3 = way[2]
		var holes := 0
		for step in range(-24, 25):
			for side: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
				var p: Vector3 = way[1] + along * step * 0.125 + along.cross(Vector3.UP) * side
				var ray := PhysicsRayQueryParameters3D.create((p + Vector3.UP * 0.15) * Kitchen.K, (p - Vector3.UP * 0.1) * Kitchen.K, Layers.WORLD)
				ray.hit_from_inside = true
				holes += int(space.intersect_ray(ray).is_empty())
		check(holes == 0, "there is floor between %s (%d holes)" % [way[0], holes])


## Up the last metres of every cloth, cord and hair in the house, once pulling yourself well
## over the edge and once letting go as soon as your eyes are level with it.
func _check_climbs() -> void:
	await fresh(Vector3(-28, 0.05, 0))
	for i in game.kitchen.hooks.size():
		game.kitchen.hang_hair(i)
	var fell: Array[String] = []
	var count := 0
	var on_paper := 0
	var ways := game.find_children("*", "CollisionObject3D", true, false).filter(func(b: Node) -> bool:
		# The tower of books falls over when you climb it, as it should.
		return b.has_meta("mantle") and b.collision_layer & Layers.CLIMB != 0 and b != game.kitchen.bedroom.traps.tower)
	# Nothing to drop through between a cloth and what it hangs from.
	var cracks: Array[Vector3] = []
	for way: Array in game.kitchen._ways_up:
		var box: AABB = way[0]
		for step in 24:
			var p: Vector3 = box.get_center() + way[3] * step * 0.05
			p.y = way[2] + 0.1
			var ray := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 0.75 * Kitchen.K, 0), Layers.WORLD | Layers.LEDGE)
			if absf((p - box.get_center()).dot(way[3])) > (box.size * way[3].abs()).length() / 2.0 + 0.03 \
					and pl.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				cracks.append((p / Kitchen.K).snapped(Vector3.ONE * 0.1))
				break
	check(cracks.is_empty(), "no cracks behind the cloths at %.1f cm %s" % [Kitchen.size_cm, cracks])
	pl.flat = false
	for way: CollisionObject3D in ways:
		var shape: CollisionShape3D = way.get_children().filter(func(c: Node) -> bool: return c is CollisionShape3D)[0]
		var into: Vector3 = way.get_meta("inward").normalized()
		var top: float = way.get_meta("mantle")
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var grip := minf(top, shape.global_position.y + size.y / 2.0) - 0.05
		var along := into.cross(Vector3.UP)
		for spot: float in [-0.45, 0.0, 0.45]:
			var at := shape.global_position + along * spot * (size * along.abs()).length() - into * ((size * into.abs()).length() / 2.0 + 0.05)
			# Where the kitchen paper hangs over the edge you slide down again, as you should.
			var lies := PaperSlide.EDGE * Kitchen.K
			if absf(at.z - lies) < 1.5 * Kitchen.K and absf(at.x - PaperSlide.X * Kitchen.K) < PaperSlide.HALF * Kitchen.K + 0.3:
				on_paper += 1
				continue
			for early: bool in [false, true]:
				count += 1
				if not await _over_the_top(at, into, top, grip, early):
					fell.append("%s%s" % [(at / Kitchen.K).snapped(Vector3.ONE * 0.1), " letting go" if early else ""])
	pl.flat = true
	check(on_paper <= 1, "the kitchen paper is in the way of one climb at most (%d)" % on_paper)
	check(fell.is_empty(), "at %.1f cm you get onto the furniture from all %d climbs (%d tries, fell at: %s)" % [Kitchen.size_cm, ways.size(), count, ", ".join(fell)])


func _over_the_top(at: Vector3, into: Vector3, top: float, grip: float, early: bool) -> bool:
	if pl.health.dead or pl.prone:
		await fresh(Vector3(-28, 0.05, 0))
	for h in pl.hands:
		h.forced_grip = false
		h.let_go()
	pl.velocity = Vector3.ZERO
	pl.origin.rotation.y = atan2(-into.x, -into.z)
	pl.camera.position = Vector3(0, 1.6, 0)
	pl.global_position = Vector3(at.x, maxf(0.05, grip - 1.9), at.z) - into * 0.4
	for i in 72 * 8:
		var h := pl.hands[(i / 24) % 2]
		var other := pl.hands[1 - h.index]
		var phase := i % 24
		if phase == 0:
			h.global_position = Vector3(at.x, minf(pl.head().y + 0.35, grip), at.z)
			h.forced_grip = true
		elif phase == 3:
			other.forced_grip = false
		elif phase > 3:
			h.global_position.y -= 0.05
		pl.health.stamina = 100.0
		await physics_frame
		if early and phase > 4 and pl.head().y > top:
			break
		if i > 4 and pl.global_position.y > top - 0.7 * Kitchen.K and pl.hands[0].climbing == null and pl.hands[1].climbing == null:
			break
	for h in pl.hands:
		h.forced_grip = false
	await wait(0.7)
	return pl.is_on_floor() and pl.global_position.y > top - 0.75 * Kitchen.K


## The bars lie on the back of your sleeve and face away from it.
func _check_bars() -> void:
	Rig.use_packed = true
	await build(3.0)
	await fresh(Vector3(-28, 0.05, 0))
	pl.camera.position.y = 1.6
	await wait(1.0)
	check(pl.own != null, "you have a body")
	if pl.own == null:
		return
	var wrist: Vector3 = pl.own.rig.joint("leftHand")
	var up_arm: Vector3 = (pl.own.rig.joint("leftLowerArm") - wrist).normalized()
	for bar in pl._bars:
		var off := bar.global_position - wrist
		off -= up_arm * off.dot(up_arm)
		var out := bar.global_basis.z.normalized()
		check(absf(out.dot(up_arm)) < 0.1 and off.dot(out) > 0.03, "a bar on your wrist is outside the sleeve (%.0f mm from the bone)" % (off.dot(out) * 1000.0))


## Hiding while she knows exactly where you are: she kneels once and stays down, and if her
## arm is too short she tries again from nearer by.
func _check_kneeling() -> void:
	await fresh(Vector3(-20, 0.02, -20.2) * Kitchen.K)
	fr._place_at(Vector3(-20, 0, -7) * Kitchen.K, 0.0)
	fr.enabled = true
	fr.knows = true
	fr._since_hunt = 0.0
	fr.suspicion.see(1.0, pl.global_position, 5.0)
	var changes := 0
	var last := fr.state
	var tries := 0
	for i in 72 * 25:
		await physics_frame
		if fr.state != last:
			changes += 1
			tries += int(fr.state == Friend.State.REACH)
			last = fr.state
		if fr.state == Friend.State.GRAB:
			break
	check(changes < 12, "she doesn't bob up and down when you hide in front of her (%d changes)" % changes)
	check(fr.state == Friend.State.GRAB and tries <= 2, "an arm too short the first time reaches the second (%d tries, %s)" % [tries, Friend.State.keys()[fr.state]])


func _check_lifted() -> void:
	var s := Kitchen.K
	var space := game.get_world_3d().direct_space_state
	for at: Vector3 in [Vector3(-5, 0, -24), Vector3(58, 0, -13), Vector3(12, 0, 74), Vector3(-43, 0, 62), Vector3(-52, 0, 66)]:
		await fresh(at * s + Vector3(0, 0.05, 0))
		fr._place_at(Trip.new(Captivity.new(game), game)._beside(at * s), 0.0)
		fr._caught()
		var trip: Trip = game.captivity.trip
		trip.stops = 0
		var inside := 0
		var through := 0.0
		var t := 0.0
		while trip.step != Trip.Step.PUT and t < 100.0:
			await physics_frame
			t += 1.0 / 72
			var q := PhysicsPointQueryParameters3D.new()
			q.position = pl.head()
			q.collision_mask = Layers.WORLD
			for hit in space.intersect_point(q, 2):
				inside += int(hit.collider is not SwingDoor)
			if trip.step == Trip.Step.WALK:
				for r: Rect2 in game.kitchen._blocked:
					var g := Vector2(fr.body.ground.x, fr.body.ground.z)
					if r.has_point(g):
						through = maxf(through, minf(minf(g.x - r.position.x, r.end.x - g.x), minf(g.y - r.position.y, r.end.y - g.y)) / s)
		check(trip.step == Trip.Step.PUT and inside < 36, "from %s: your head stays out of the furniture (%.1f s)" % [at, inside / 72.0])
		check(through < 0.3, "and she walks around it")


func _check_hands() -> void:
	await fresh(Vector3(-28, 0.05, 0))
	var h := pl.hands[1]
	var crumb: Item = game._add_item("crumb", h.global_position)
	crumb.grab(h)
	h.item = crumb
	h.gripping = true
	pl.wake_from_pause(pl.head(), pl.facing())
	check(h.kept, "after a pause you still hold it")
	h.drop(Vector3.ZERO).queue_free()
	await wait(0.1)
	check(not h.kept and not h.gripping, "an empty hand opens again")
	pl.carry.give_bag()
	var packed: Item = game._add_item("crumb", pl.head())
	pl.carry.put(packed, pl.carry.slots[Carry.BELT])
	await wait(1.0)
	check(not packed.visible, "what is in your bag doesn't stick out of it")
	pl.carry.clear()
	pl.in_water = true
	game._on_captured()
	game.captivity.trip.arrive()
	check(not pl.in_water, "there is no puddle in the dollhouse")


## Take it off, sit down somewhere else, put it back on.
func _check_headset_off() -> void:
	await fresh(Vector3(-28, 0.05, 0))
	var eye := pl.head()
	var way := pl.facing()
	game._on_headset_off()
	check(paused, "taking the headset off stops the game")
	pl.camera.transform = Transform3D(Basis(Vector3.UP, 1.2), Vector3(1.5, 1.6, 0.8))
	await game._on_headset_ready()
	await wait(0.2)
	check(not paused and pl.head().distance_to(eye) < 0.05 and pl.facing().dot(way) > 0.99,
		"and you go on where you were (%.2f m off)" % pl.head().distance_to(eye))
	pl.camera.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))


## Bigger players have to get around the house as well.
func _check_doors() -> void:
	var k: Kitchen = game.kitchen
	await fresh(Vector3(0, 0.05, 6) * Kitchen.K)
	pl._set_prone(true, Vector3.FORWARD)
	for d: Array in [["bathroom", k.door], ["bedroom", k.bedroom.door], ["hallway", k.hall.door], ["living room", k.living.door]]:
		var door: SwingDoor = d[1]
		var through := Vector3.RIGHT.rotated(Vector3.UP, door.turn)
		var middle := (door.hinge * Vector3(1, 0, 1) - Vector3(0, 0, door.wide / 2.0).rotated(Vector3.UP, door.turn)) * Kitchen.K
		var from := Transform3D(Basis.IDENTITY, middle - through * 2.0 * Kitchen.K + Vector3(0, 0.03, 0))
		check(not pl.test_move(from, through * 4.0 * Kitchen.K), "%.1f cm: you can crawl under the door of the %s" % [Kitchen.size_cm, d[0]])


## The sculpted food: every one different, the tiny crumbs edible, and never too many.
func _check_scraps() -> void:
	await fresh(Kitchen.HOME, Friend.Mode.CLUELESS)
	var spot := Vector3(-14, 0, 7) * Kitchen.K
	pl.put(spot, 0.0)
	var seen := {}
	for i in 40:
		var one := Item.create("crumb")
		seen[one._size.snapped(Vector3.ONE * 0.001)] = true
		one.free()
	check(seen.size() > 35, "hardly two crumbs are the same (%d of 40)" % seen.size())
	var a := Item.create("stale", 1234)
	var b := Item.create("stale", 1234)
	check(a._size == b._size, "a scrap can be made again as it was")
	a.free()
	b.free()
	var lying: Array = get_nodes_in_group("tiny").filter(func(t: Item) -> bool: return not t.is_queued_for_deletion())
	check(lying.size() >= 8 and lying.size() <= game.TINY_MOST, "tiny crumbs lie around the food (%d)" % lying.size())
	await wait(2.0)
	check(lying.all(func(t: Item) -> bool: return t.global_position.y > -0.05), "and none fell through the floor")
	var sunk := 0
	for kind: String in Item.LOOKS:
		for n in 4:
			var item: Item = game._add_item(kind, spot + Vector3(n * 1.6 - 2.4, 0.6, 2.5))
			await wait(1.0)
			var low := item.global_position.y - item._size.y / 2.0
			if absf(low) > 0.05 and item.global_basis.y.y > 0.99:
				sunk += 1
			item.queue_free()
	check(sunk == 0, "every kind of scrap lies on the floor (%d do not)" % sunk)
	for t: Item in get_nodes_in_group("tiny"):
		t.queue_free()
	await wait(0.1)
	var tiny: Item = game._add_item("tiny", pl.head())
	var hand: Hand = pl.hands[0]
	tiny.grab(hand)
	hand.item = tiny
	hand.forced_grip = true
	pl.needs.level.food = 40.0
	for n in 72:
		hand.global_position = pl.head() - Vector3(0, 0.08, 0)
		await physics_frame
	hand.forced_grip = false
	check(not is_instance_valid(tiny) and absf(pl.needs.level.food - 43.0) < 0.5, "a tiny crumb feeds you very little (%.1f)" % pl.needs.level.food)
	for n in 40:
		friend_drops(spot + Vector3(0, 0.5, 0))
	await wait(0.1)
	lying = get_nodes_in_group("tiny").filter(func(t: Item) -> bool: return not t.is_queued_for_deletion())
	check(lying.size() == game.TINY_MOST, "after many meals the oldest tiny ones are gone (%d left)" % lying.size())


func friend_drops(at: Vector3) -> void:
	fr.dropped_crumb.emit(at)
