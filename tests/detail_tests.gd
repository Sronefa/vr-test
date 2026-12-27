extends "res://tests/nest_tests.gd"
## Run: godot --headless --path . --fixed-fps 72 -s tests/detail_tests.gd [-- smell | clocks | refuse | drawings | bed | move]
## Small things: gagging, clocks, being told why, drawings that last, her bed clothes and
## the dollhouse on its way through her doors.

const PARTS := ["smell", "clocks", "refuse", "drawings", "bed", "move"]


func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	load("res://scripts/game.gd").SETTINGS = "user://test_detail_settings.cfg"
	for part: String in PARTS:
		if not asked.is_empty() and not part in asked:
			continue
		# Only for how she lies in bed does it matter what she looks like.
		Rig.use_packed = part == "bed"
		Character.chosen = "evelyn"
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.SAVE = "user://detail_run.cfg"
		await wait(0.3)
		pl = game.player
		fr = game.friend
		await call("_" + part)
		game.queue_free()
		await wait(0.1)
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _fresh() -> void:
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	fr.body.visible = false
	await wait(0.5)


func _smell() -> void:
	await _fresh()
	var heard := []
	var bads := [0, 0]
	pl.noise.connect(func(_at: Vector3, loud: float) -> void: heard.append(loud))
	pl.retched.connect(func(bad: bool) -> void: bads[int(bad)] += 1)
	var breathe := func(smell: float, seconds: float) -> void:
		heard.clear()
		bads.fill(0)
		pl._queasy = 0.0
		for i in int(seconds * 10):
			pl.mind.smell = smell
			pl._retch(0.1)
	breathe.call(0.15, 120.0)
	check(bads == [0, 0], "a faint smell doesn't make you gag")
	breathe.call(0.4, 120.0)
	check(bads[0] >= 5 and bads[1] == 0, "a bad one makes you groan now and then")
	breathe.call(1.0, 120.0)
	var often: int = bads[1]
	var loud: float = heard.max()
	check(often >= 10, "the worst makes you gag, again and again")
	check(heard.size() == often and loud > 0.25, "and she can hear it")
	pl.mouth_covered = true
	breathe.call(1.0, 120.0)
	check(bads[1] < often and heard.max() < loud * 0.5, "a hand over your mouth keeps it down")
	pl.mouth_covered = false
	pl.mind.broken = true
	breathe.call(1.0, 60.0)
	check(bads == [0, 0], "a broken mind doesn't mind")
	pl.mind.broken = false


func _clocks() -> void:
	check(Dial.read(0.0) == "7:00" and Dial.read(0.5) == "17:00" and Dial.read(0.9) == "1:00", "a day begins at seven and ends in the night")
	await _fresh()
	game.clock = 0.25 * Needs.DAY
	await wait(0.3)
	check(absf(Dial.now - 0.25) < 0.01, "the clocks know the game's time")
	var dials := root.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Dial)
	check(dials.size() >= 4, "%d clocks in the house" % dials.size())
	var right := 0
	for d: Dial in dials:
		d._show()
		right += int(absf(angle_difference(d._hands[0].rotation.z, -TAU * Dial.hour(Dial.now) / 12.0)) < 0.01)
	check(right == dials.size(), "and all of them show it")
	var dial: Dial = dials[0]
	dial.stopped = 0.1
	dial._show()
	check(absf(angle_difference(dial._hands[0].rotation.z, -TAU * 9.0 / 12.0)) < 0.01, "one that has stopped stays where it was")


func _refuse() -> void:
	await _fresh()
	var said := []
	pl.hinted.connect(func(what: String) -> void: said.append(what))
	pl.refuse("No")
	pl.refuse("No")
	check(said == ["No"], "the same reason isn't repeated at once")
	pl.refuse("Because")
	check(said == ["No", "Because"], "another one is")
	await wait(4.2)
	pl.refuse("Because")
	check(said.size() == 3, "after a while it is said again")
	pl.is_pinned = true
	check("pinned" in pl.rest._refusal(null), "you can't rest while pinned, and are told so")
	pl.is_pinned = false
	check(pl.rest._refusal(null) == "", "nothing is refused without a reason")


func _drawings() -> void:
	await _fresh()
	var gallery: Gallery = game.gallery
	var made: Array[Drawing] = []
	for i in 3:
		var d := Drawing.new()
		root.add_child(d)
		d.line(Vector3(-0.1, 0, 0), Vector3(0.1, 0, 0), Color(0.8, 0.1 * i, 0.1))
		d.finish()
		gallery.add(d)
		d.global_position = Vector3(3.0 + i, 0.01, 8.0)
		d.rotation.y = 0.4 * i
		made.append(d)
	made[0].seen = true
	gallery.next_day()
	made[1].seen = true
	var where := made[2].global_transform
	var middle := made[2].dot(Drawing.DOTS.x / 2, Drawing.DOTS.y / 2)
	game.testing = false
	game._save_run()
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	check(gallery.lying.is_empty() and gallery.hung.is_empty(), "a new run starts without drawings")
	game.resume()
	check(gallery.lying.size() == 2 and gallery.hung.size() == 1, "a saved run has yours, on the floor and on the fridge")
	if gallery.lying.size() == 2:
		check(gallery.lying[0].seen and not gallery.lying[1].seen, "it knows which ones she has found")
		var last := gallery.lying[1]
		check(last.global_transform.is_equal_approx(where), "they lie where you left them")
		check(last.dot(Drawing.DOTS.x / 2, Drawing.DOTS.y / 2).is_equal_approx(middle) and middle != Drawing.PAPER, "with your lines on them")
	gallery.next_day()
	check(gallery.hung.size() == 2, "and the found one is hung up the next day")
	gallery.from_dict({})
	check(gallery.lying.is_empty(), "an older save simply has none")
	game._erase_run()


## How far the points of her skin and clothes come through the duvet, in layout units.
func _through(bed: Bed) -> float:
	var rig: Rig = fr.body.rig
	var sk := rig.skeleton
	var most := 0.0
	await rig._sway.modification_processed  # only right now the bones are where her hair and ribbons swing
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or m.mesh == null or not m.is_visible_in_tree():
			continue
		var turn := []
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			if b < 0:
				b = sk.find_bone(m.skin.get_bind_name(i))
			turn.append(sk.global_transform * sk.get_bone_global_pose(maxi(b, 0)) * m.skin.get_bind_pose(i))
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_BONES] == null:
				continue
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var each := bones.size() / points.size()
			for i in range(0, points.size(), 3):
				var p := Vector3.ZERO
				for n in range(i * each, i * each + each):
					if weights[n] > 0.0:
						p += turn[bones[n]] * points[i] * weights[n]
				p = p / Kitchen.K - Bed.CORNER
				if p.z < Bed.SPREAD.y and p.x > 0.0 and p.x < Bed.SPREAD.x:
					most = maxf(most, p.y - bed.height(Vector2(p.x, p.z)))
	return most


func _bed() -> void:
	game.start(Friend.Mode.HUNTER)
	pl.active = false
	var k := Kitchen.K
	var bed: Bed = game.kitchen.bedroom.bed
	fr._place_at(Vector3(-9, 0, 62) * k, 0.0)
	game.clock = 0.82 * Needs.DAY
	fr._go_to_bed()
	pl.global_position = Vector3(-24 * k, 0.05, 37 * k)
	for i in 72 * 40:
		await physics_frame
		if bed.asleep():
			break
	check(bed.asleep(), "she goes to bed")
	for to in [2, 1, 0]:
		if bed.stop != to:
			bed._turn_to(to)
		await wait(4.0)
		bed.warning = -1.0
		var out: float = await _through(bed)
		check(out < 0.15, "nothing of her comes through the duvet, lying at %d (%.2f)" % [to, out])


func _move() -> void:
	for way: String in ["bedroom", "living"]:
		game.rehearse("move", way)
		for i in 72 * 20:
			await physics_frame
			if game.captivity != null and game.captivity.act == "move":
				break
		var c: Captivity = game.captivity
		var house: Node3D = c.housing._house
		var q := PhysicsShapeQueryParameters3D.new()
		q.collision_mask = Layers.WORLD
		q.exclude = c._walls.map(func(w: StaticBody3D) -> RID: return w.get_rid())
		var box := BoxShape3D.new()
		box.size = Vector3(13.0, 5.6, 7.0)
		q.shape = box
		var hits := 0
		var far := 0.0
		var near := INF
		var ticks := 0
		while c.act == "move" and ticks < 72 * 100:
			await physics_frame
			ticks += 1
			if ticks % 4 == 0:
				q.transform.origin = house.position + Vector3(-0.3, 3.0, -1.25)
				hits += int(not root.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty())
				if c.housing._phase == 1:
					near = minf(near, (house.position - fr.body.ground).slide(Vector3.UP).length() / Kitchen.K)
					far = maxf(far, fr.body.grip_point().distance_to(house.position + Vector3(0, Dollhouse.RIDGE, 0)) / Kitchen.K)
		check(c.act != "move", "she carries the house to the %s room" % way)
		check(hits == 0, "no door or frame goes through it on the way (%d)" % hits)
		check(far < 0.5, "it stays in her hand (%.2f)" % far)
		check(near > 5.0, "and doesn't go through her (%.1f)" % near)
		check(not game.kitchen.bedroom.door.held and not game.kitchen.living.door.held, "the doors are free again")
