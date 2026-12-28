extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/dollhouse_tests.gd
## The dollhouse: its rooms, tape, pictures, plastic food, bath, attic, and moving it.

var game: Node3D
var _count := 0
var _failed := 0


func _initialize() -> void:
	# "above evelyn": with her own model.
	var args := OS.get_cmdline_user_args()
	Rig.use_packed = args.size() > 1
	if args.size() > 1:
		Character.chosen = args[1]
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func capture() -> Captivity:
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	game.player.health = BodyHealth.new()
	game._be_taken(false)
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	game.captivity.alone_for = 9999.0
	await wait(0.3)
	return game.captivity


## Walks as the player would, bumping into what is in the way.
func walk(way: Vector3, seconds: float) -> void:
	var pl: Player = game.player
	for i in int(seconds * 72):
		pl.velocity = way * 3.0 + Vector3(0, -1, 0)
		pl.move_and_slide()
		await physics_frame


func look(at: Vector3) -> void:
	var pl: Player = game.player
	pl.origin.rotation.y = 0.0
	pl.camera.look_at(at)
	pl._pitch = pl.camera.rotation.x


func _run() -> void:
	# Its own, or a test that runs beside it changes the size of everything.
	load("res://scripts/game.gd").SETTINGS = "user://test_dollhouse_settings_%s.cfg" % "".join(OS.get_cmdline_user_args())
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	var part := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "all"
	Captivity.hurry = true
	if part in ["all", "rooms"]:
		await _rooms()
		await _sizes()
	if part in ["all", "outside"]:
		await _outside()
	if part in ["all", "filth"]:
		await _filth()
	if part in ["all", "pastimes"]:
		await _pastimes()
	if part in ["all", "console"]:
		_games()
		await _console()
	if part in ["all", "attic"]:
		await _attic()
		await _fainting()
	Captivity.hurry = false
	if part in ["all", "filth"]:
		await _housewarming()
	if part in ["all", "acts"]:
		await _acts()
	if part == "above":
		await _above()
	if part in ["all", "recover"]:
		await _recover()
	if part in ["all", "move"]:
		await _move()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed else 0)


## Or she takes the roof off that room, and gets you out from above.
func _above() -> void:
	var c: Captivity
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	for room: String in ["kitchen", "bathroom", "living"]:
		c = await capture()
		c.housing.above = 1.0
		game.stage_at_window()
		pl.global_position = h.way_back(room)[0]
		await wait(0.2)
		c.start("order")
		var body: FriendBody = game.friend.body
		var open := false
		var room_left := 9.0
		var fast := 0.0
		var hand := 0.0
		var was := pl.global_position
		var wrist: Vector3 = body.grip_point()
		var t := 0.0
		while t < 60.0 and not (c.act == "order" and h.room_at(pl.global_position) == "bedroom"):
			await physics_frame
			t += 1.0 / 72
			open = open or h.is_open(room)
			if c.visit != null:
				room_left = minf(room_left, body.eye_room(pl.eyes()))
				hand = maxf(hand, body.grip_point().distance_to(wrist) * 72.0)
			wrist = body.grip_point()
			fast = maxf(fast, pl.global_position.distance_to(was))
			was = pl.global_position
		check(open and t < 60.0, "%s: she takes the roof off it and has you out (%.0f s)" % [room, t])
		check(not h.is_open(room) and h.lids[room].position == Vector3.ZERO, "%s: and puts it back" % room)
		check(body.rig == null or room_left > 0.005 and fast < 0.5 and hand < 120.0, "%s: nothing in your eyes (%.2f m), no jumps (%.2f m, her hand %.0f m a second)" % [room, room_left, fast, hand])


## However she caught you, and whatever is left of you, you can get your mind back here.
func _recover() -> void:
	var c: Captivity = await capture()
	var pl: Player = game.player
	pl.dread = 0.7  # as it is when she grabs you
	await wait(2.0)
	check(pl.dread == 0.0 and not game.sfx.heart.playing, "alone in the dollhouse your fear and your heart calm down")
	pl.mind.level = 0.0
	pl.mind.broken = true
	pl.health.hp[BodyHealth.Part.L_LEG] = 0.0
	pl.health.hp[BodyHealth.Part.R_LEG] = 0.0
	await wait(0.3)
	check(pl.prone and pl.rest.begin(Rest.Kind.CALM), "even with crushed legs you can sit down to meditate")
	for i in 72 * 20:
		if pl.rest.on:
			pl.rest.now.harmony = 1.0
		await physics_frame
	check(pl.rest.on and not pl.mind.broken and pl.mind.level > 80.0, "which mends a broken mind (%.0f)" % pl.mind.level)
	pl.rest.leave()
	await wait(0.3)
	check(pl.prone, "and then you crawl again")
	c.act = "order"
	pl.mind.level = 50.0
	var before := pl.mind.level
	pl.dread = 1.0
	pl.rest.clear_up(10.0)
	check(is_equal_approx(pl.mind.level - before, 10.0 * Rest.SCARED), "fear makes it slower and never stops it (%.1f)" % (pl.mind.level - before))
	check(c.dread() > 0.25, "she does frighten you while she is busy with you")
	c.act = ""


## Both stand in the house while you are free, and you can walk up to them.
func _outside() -> void:
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	game.friend.enabled = false
	var k: Kitchen = game.kitchen
	var h: Dollhouse = k.dollhouse
	var jar: SpareJar = k.spare_jar
	var pl: Player = game.player
	await wait(0.2)
	check(h.far.visible and not h.visible and jar.visible, "from the floor you see the dollhouse, a simple one, and the jar")
	var corners := h.far.mesh.get_faces().size()
	check(h.far.mesh.get_surface_count() == 1 and corners < 15000, "it is a single mesh (%d triangles)" % (corners / 3))
	for way: Array in [[Vector3(0, 0.05, 5), Vector3.FORWARD], [Vector3(-9.5, 0.05, 0), Vector3.RIGHT], [Vector3(8.6, 0.05, 0), Vector3.LEFT], [Vector3(-5, 0.05, 4.5), Vector3.FORWARD]]:
		pl.global_position = h.position + way[0]
		await walk(way[1], 2.0)
		if h.room_at(pl.global_position) != "" or absf(pl.global_position.y - h.position.y) > 0.6:
			check(false, "you can't walk into it (%s)" % (pl.global_position - h.position))
	check(h.visible and not h.far.visible, "close by it is the real one, and solid")
	pl.global_position = h.position + Vector3(1.0, 6.3, 1.2)
	await walk(Vector3.ZERO, 0.5)
	check(pl.global_position.y - h.position.y > 4.5, "its roof carries you")
	for i in 6:
		var from := Vector3.BACK.rotated(Vector3.UP, i * TAU / 6.0)
		pl.global_position = jar.position + from * 3.4 + Vector3(0, 0.05, 0)
		await walk(-from, 1.0)
		var off := (pl.global_position - jar.position) * Vector3(1, 0, 1)
		if off.length() < Jar.OUTER or off.length() > 3.1:
			check(false, "you reach the jar but don't get in (%.2f)" % off.length())
	# It doesn't stand in anything, however big you are.
	var before := Kitchen.size_cm
	for cm: float in game.SIZES:
		Kitchen.size_cm = cm
		var at := Kitchen.house_stands("kitchen") / Kitchen.K
		var left := at.x - 6.9 / Kitchen.K
		var right := at.x + 6.3 / Kitchen.K
		check(left > -40.1 and right < Sink.AT.x - Sink.HOLE.x + 0.01 and at.z + 2.4 / Kitchen.K < -17.8 and at.z - 5.0 / Kitchen.K > -30.0,
			"at %.1f cm it stands beside the sink" % cm)
	Kitchen.size_cm = before
	# She puts you in the jar: the house makes room, and there is only one jar.
	var c := await capture()
	check(h.visible and h.out_there.collision_layer == 0, "inside, the walls of its rooms take over")
	var cake: Item = game._add_item("cheese", h.position + Vector3(1.0, 0.3, 0.5))
	await wait(0.3)
	c.go_to("jar")
	await wait(0.3)
	check(jar.is_away and not jar.visible and jar.collision_layer == 0, "you are in the jar, so the other one is gone")
	check((h.visible or h.far.visible) and h.position.distance_to(Kitchen.DOLLHOUSE) > 12.0 and h.room_at(cake.global_position) != "", "the dollhouse stands behind it, with what lies in it")
	c.go_to("dollhouse")
	await wait(0.3)
	check(h.visible and h.position == Kitchen.DOLLHOUSE and jar.visible and h.room_at(cake.global_position) == "bedroom", "and everything goes back")
	c.go_to("jar")
	game.rehearse("tease")
	await wait(0.3)
	check(h.position == Kitchen.DOLLHOUSE and not jar.is_away, "also when a run ends in there")
	await capture()
	game._get_away()
	await wait(0.5)
	check(h.visible and h.out_there.collision_layer != 0 and h.room_at(pl.global_position) == "", "you got out, and it still stands there")


func _rooms() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := Kitchen.DOLLHOUSE
	check(h.room_at(pl.global_position) == "bedroom", "you start in your bedroom")
	for door: String in Dollhouse.DOORS:
		var at: Vector3 = Dollhouse.DOORS[door][0]
		var way: Vector3 = Dollhouse.DOORS[door][1]
		for shut: bool in [true, false]:
			h.tape(door, shut)
			pl.global_position = d + at - way * 0.8 + Vector3(0, 0.05, 0)
			await walk(way, 0.7)
			var here := h.room_at(pl.global_position)
			check(here == ("bedroom" if shut else door), "%s, %s: you get to the %s" % [door, "taped" if shut else "open", here])
	for room: String in Dollhouse.ROOMS:
		var mid: Vector2 = Dollhouse.ROOMS[room].get_center()
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			for aside: float in [-0.7, 0.0, 0.7]:
				pl.global_position = d + Vector3(mid.x, 0.05, mid.y) + way.cross(Vector3.UP) * aside
				await walk(way, 1.2)
				if h.room_at(pl.global_position) == "" or absf(pl.global_position.y - d.y) > 0.6:
					check(false, "no way out of the %s (%s)" % [room, pl.global_position - d])
	check(true, "the walls of every room hold")
	# Tape comes off by hand, and she minds.
	pl.flat = false
	h.tape("kitchen", true)
	pl.global_position = d + Vector3(-2.6, 0.05, -1.35)
	var hand := pl.hands[0]
	hand.forced_grip = true
	for i in 72 * 20:
		if not h.taped.kitchen:
			break
		hand.global_position = d + Vector3(-3.0, 1.1 + 0.25 * sin(i * 0.15), -1.35)
		await physics_frame
	hand.forced_grip = false
	pl.flat = true
	check(not h.taped.kitchen, "you can pull the tape off")
	c.anger = 0.1
	c.housing.check_tape()
	check(c.anger > 0.25, "and she minds")
	# What she tapes depends on her mood.
	pl.global_position = d + Vector3(0, 0.05, 0)
	c.anger = 0.9
	c.housing.close_doors()
	# She may leave the bathroom open, for its pictures.
	check(h.taped.living and h.taped.kitchen, "angry, she tapes your rooms shut")
	c.anger = 0.0
	c.boredom = 0.0
	c.housing.close_doors()
	check(not h.taped.values().has(true), "in a good mood they are all open")
	c.anger = 0.9
	pl.global_position = d + Vector3(5, 0.05, 0)
	c.housing.close_doors()
	check(not h.taped.bathroom, "she never shuts you in by accident")
	# The pictures.
	c.act = ""
	pl.global_position = d + Dollhouse.TV + Vector3(0.1, 0.05, -1.2)
	pl.mind.level = 90.0
	for turn in 12:
		look(pl.head() + Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 12.0))
		await wait(0.15)
		check(h.looked_at(pl.head(), -pl.camera.global_basis.z) < 0, "nothing by the television pulls at your eyes (%d)" % turn)
	pl.global_position = d + Vector3(4.7, 0.05, -0.4)
	for p: Array in Dollhouse.PICTURES:
		look(d + p[0])
		await wait(0.2)
		check(h.looked_at(pl.head(), -pl.camera.global_basis.z) >= 0, "you can look at picture %s" % p[0])
	h.change_picture(0)
	for i in 3:
		look(d + Dollhouse.PICTURES[Dollhouse.CHANGING][0])
		await wait(1.0)
		check(h.changed == i, "the picture stays as it is while you look (%d)" % h.changed)
		look(d + Vector3(4.7, 0.0, -0.6))
		await wait(1.8)
		check(h.changed == mini(i + 1, 2), "and has changed when you look back (%d)" % h.changed)
	look(d + Dollhouse.PICTURES[0][0])
	pl.mind.level = 90.0
	await wait(3.0)
	var lost: float = 90.0 - pl.mind.level
	check(lost > 9.0, "looking at the pictures eats your mind (%.0f)" % lost)
	pl.global_position = d + Vector3(5.2, 0.05, -1.1)  # away from the mould
	look(d + Vector3(5.2, 0.0, -1.3))
	pl.mind.level = 60.0
	await wait(2.0)
	check(pl.mind.level > 59.0, "looking at the floor doesn't (%.1f)" % pl.mind.level)
	pl.global_position = d + Vector3(0.4, 0.05, 0.5)
	look(d + Dollhouse.PICTURES[0][0])
	await wait(0.2)
	check(h.looked_at(pl.head(), -pl.camera.global_basis.z) < 0, "from the bedroom they do nothing")
	# Food.
	var kinds := {}
	for i in 60:
		c.housing.lay_food()
		for item in c.housing._food:
			kinds[item.kind.get_slice("_", 0)] = kinds.get(item.kind.get_slice("_", 0), 0) + 1
		await physics_frame
	check(kinds.toy > 150 and kinds.get("real", 0) > 5 and kinds.get("foul", 0) > 2, "mostly plastic, now and then real or dirty (%s)" % kinds)
	await wait(1.5)
	check(c.housing._food.slice(0, 5).all(func(i: Item) -> bool: return i.global_position.y > d.y + 0.7), "it stays on the counter")
	pl.needs.level.food = 40.0
	game._on_consumed("toy_cake")
	check(pl.needs.level.food < 41.0, "plastic feeds nobody")
	for kind: String in Item.KINDS:
		if kind.begins_with("real_") or kind.begins_with("foul_"):
			pl.needs.level.food = 40.0
			game._on_consumed(kind)
			check(pl.needs.level.food > 55.0, "%s does" % kind)
	# The attic.
	c.go_to("attic")
	pl.mind.level = 90.0
	pl.global_position = d + Vector3(-1.4, Dollhouse.ATTIC + 0.05, 0.9)
	await wait(1.0)
	check(h.room_at(pl.global_position) == "attic" and pl.global_position.y > d.y + 3.2, "the attic floor holds you")
	var near: float = c.smell(pl.head()).strength
	check(near > 0.6 and c.smell(d + Vector3(2.8, 4.8, 0)).strength < 0.2, "it stinks by the insoles, less by the knot hole (%.2f)" % near)
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		pl.global_position = d + Vector3(0.6, Dollhouse.ATTIC + 0.05, 0.6)
		await walk(way, 1.5)
		check(h.room_at(pl.global_position) == "attic", "and its walls hold too")
	pl.flat = false
	pl.global_position = d + Vector3(-1.4, Dollhouse.ATTIC + 0.05, 0.8)
	await wait(5.0)
	hand.forced_grip = true
	for i in 72 * 40:
		if not is_instance_valid(c) or c.free or game.captivity == null:
			break
		pl.health.stamina = 50.0
		hand.global_position = c._weak.global_position + Vector3(0.1 * sin(i * 0.15), 0, -0.1)
		await physics_frame
	hand.forced_grip = false
	pl.flat = true
	await wait(0.5)
	check(game.captivity == null and pl.active, "the loose board lets you out")
	check(game._items.all(func(i: Variant) -> bool: return not is_instance_valid(i) or i.is_queued_for_deletion() or not i.kind.begins_with("toy_")), "the toys are gone")


## Her collection, the shoe, the mould and the pillow.
func _filth() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := h.position
	c.filth.shocked = false
	var stink := func(at: Vector3) -> float: return c.smell(d + at).strength
	check(stink.call(Vector3(-2.3, 1.5, -3.0)) > 0.35, "her nail clippings smell from close by (%.2f)" % stink.call(Vector3(-2.3, 1.5, -3.0)))
	check(stink.call(Vector3(2.6, 1.5, -4.0)) < Mind.SAFE, "and not across the room")
	check(stink.call(Vector3(0.3, 1.5, 0.5)) == 0.0, "nor in your bedroom")
	pl.global_position = d + Vector3(4.7, 0.05, -0.4)
	look(d + Vector3(4.7, 0.0, -0.6))
	pl.mind.level = 90.0
	await wait(1.0)
	check(not c.filth.shocked, "the shoe does nothing while you don't look")
	var before: float = pl.mind.level
	look(d + Dollhouse.PICTURES[5][0])
	await wait(1.3)
	check(c.filth.shocked and before - pl.mind.level > Filth.SHOCK, "then you see the shoe (%.0f)" % (before - pl.mind.level))
	look(d + Vector3(4.7, 0.0, -0.6))
	await wait(0.5)
	before = pl.mind.level
	look(d + Dollhouse.PICTURES[6][0])
	await wait(1.3)
	check(before - pl.mind.level < Filth.SHOCK, "that hard it hits only once (%.0f)" % (before - pl.mind.level))
	# The mould.
	look(d + Vector3(4.6, 0.0, -1.0))
	pl.needs.sick = 0.0
	pl.global_position = d + Vector3(4.1, 0.05, 0.2)
	await wait(0.2)
	check(c.smell(pl.head()).strength > 0.4, "the mould smells (%.2f)" % c.smell(pl.head()).strength)
	await wait(10.0)
	check(pl.needs.sick <= 0.0 and c.filth.breathed > 5.0, "a while next to it is only unpleasant")
	pl.mind.level = 90.0
	await wait(18.0)
	check(pl.needs.sick > 0.0, "a long while makes you sick")
	pl.needs.sick = 0.0
	pl.mind.level = 90.0
	c.filth.breathed = 8.0
	pl.global_position = d + Vector3(0.5, 0.05, 0.5)
	await wait(3.0)
	check(c.filth.breathed < 7.5, "outside you cough it up again (%.1f)" % c.filth.breathed)
	# Your pillow.
	var pad := c.filth.pillow
	check(is_instance_valid(pad) and pad.global_position.distance_to(d + Dollhouse.PILLOW) < 0.4, "the pad lies on your bed")
	check(c.smell(pad.global_position + Vector3(0, 0.2, 0)).strength > 0.3, "and stinks")
	for with: bool in [true, false]:
		pl.global_position = d + Vector3(1.0, 0.05, 0.5)
		pl._set_prone(true, Vector3.BACK)
		await wait(0.6)
		pad.global_position = pl.head() * Vector3(1, 0, 1) + Vector3(0.0 if with else 1.6, d.y + 0.15, 0)
		pad.linear_velocity = Vector3.ZERO
		await wait(0.3)
		check(c.filth.on_the_pad() == with, "your head is %s it" % ("on" if with else "off"))
		pl.mind.level = 80.0
		pl.needs.level.energy = 100.0
		var chest: float = pl.health.hp[BodyHealth.Part.THORAX]
		c.filth.slept()
		if with:
			check(pl.mind.level < 72.0 and pl.health.hp[BodyHealth.Part.THORAX] == chest, "sleeping on it wears your mind")
		else:
			check(pl.mind.level > 79.0 and pl.health.hp[BodyHealth.Part.THORAX] < chest and pl.needs.level.energy < 80.0, "sleeping without it hurts")
	pl._set_prone(false, Vector3.BACK)
	await wait(0.5)


## Plays all three games, well and badly.
func _games() -> void:
	const DT := 1.0 / 72.0
	for game_: int in [Arcade.Game.RUN, Arcade.Game.RAIN, Arcade.Game.WAKE]:
		for well: bool in [true, false]:
			var a := Arcade.new()
			a._luck.seed = 4
			var out := [null, 0.0]
			a.ended.connect(func(won: bool, share: float) -> void:
				if out[0] == null:
					out[0] = won
					out[1] = share)
			a.open(game_)
			var t := 0.0
			while out[0] == null and t < 200.0:
				t += DT
				var stick := Vector2.ZERO
				var press := false
				match game_:
					Arcade.Game.RUN:
						press = well and a.things.any(func(b: Vector3) -> bool: return b.x - a.you.x > 0.0 and b.x - a.you.x < 14.0 + 0.14 * (72.0 + 3.2 * a.score))
					Arcade.Game.RAIN:
						if well:
							# Away from the lowest shoe that would hit.
							var low := Vector3(0, -99, 0)
							for s in a.things:
								if s.y > low.y and absf(s.x - a.you.x) < 24.0:
									low = s
							if low.y > -40.0:
								stick.x = signf(a.you.x - low.x + 0.01)
								if a.you.x < 25.0 or a.you.x > 167.0:
									stick.x = signf(96.0 - a.you.x)
						else:
							stick.x = 0.0
					Arcade.Game.WAKE:
						stick.x = float(not well or a._watching == 0)
				a.step(DT, stick, press)
			check(out[0] == well, "%s can be %s (%.0f s, %.0f%%)" % [Arcade.NAMES[game_], "won" if well else "lost", t, out[1] * 100.0])
			a.free()


## Finding the console and the controller, plugging them in, playing and losing.
## Up the rope, through the honey, into the socks, and back with the computer.
func _attic() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var loft := h.loft
	var d := h.position
	var con := c.pastimes.console
	pl.flat = false
	# The rope.
	pl.global_position = d + Vector3(1.75, 0.05, 0.4)
	var arm := pl.hands[0]
	var other := pl.hands[1]
	for i in 72 * 40:
		var turn := i % 72
		var one := pl.hands[(i / 72) % 2]
		var two := pl.hands[1 - (i / 72) % 2]
		if turn == 0:
			one.global_position = d + Loft.ROPE + Vector3(0, pl.head().y - d.y + 0.35, 0)
			one.forced_grip = true
		elif turn == 14:
			two.forced_grip = false
		elif turn > 14:
			one.position.y -= 0.9 / 58.0
		pl.health.stamina = 100.0
		await physics_frame
		if c.place == "attic" and pl.is_on_floor():
			break
	arm.forced_grip = false
	other.forced_grip = false
	await wait(0.3)
	check(c.place == "attic" and pl.is_on_floor() and h.room_at(pl.global_position) == "attic", "you climb up through the hatch (%s)" % (pl.global_position - d))
	# And down again: no edge pulls you back up.
	pl.global_position = d + Vector3(1.9, Dollhouse.ATTIC + 0.05, 0.75)
	await wait(0.1)
	arm.global_position = d + Loft.ROPE + Vector3(0, Dollhouse.ATTIC + 1.2, 0)
	arm.forced_grip = true
	await wait(0.1)
	check(arm.climbing != null, "you can reach the rope from the boards")
	for i in 100:
		arm.global_position.z += 0.008
		await physics_frame
	for i in 72:
		arm.position.y += 0.022
		await physics_frame
	check(pl.global_position.y < d.y + Dollhouse.ATTIC - 0.6, "and go down on it (%.1f)" % (pl.global_position.y - d.y))
	arm.forced_grip = false
	await wait(1.5)
	check(c.place == "dollhouse" and pl.is_on_floor(), "down in your bedroom (%s, %s)" % [c.place, pl.global_position - d])
	pl.health = BodyHealth.new()
	pl._set_prone(false, Vector3.FORWARD)
	# The air.
	var at := func(p: Vector3) -> Vector3: return d + p + Vector3(0, Dollhouse.ATTIC + 0.05, 0)
	pl.global_position = at.call(Vector3(1.0, 0, -0.75))
	await wait(0.2)
	c._reek = 0.4
	check(c.smell(at.call(Vector3(-0.9, 1, 0.3))).strength > 0.9, "the heap is as bad as it gets")
	check(c.smell(at.call(Vector3(2.9, 1, 0.2))).strength < Mind.SAFE, "by the knot hole you can breathe")
	check(h.room_at(con.box.global_position) == "attic" and loft.depth(Vector2(-1.45, 0.62)) > 0.7, "the console lies open, the computer deep in her socks")
	# The honey.
	var free := []
	for x in 40:
		for z in 26:
			if loft._puddle(Vector2(-1.0 + 0.05 * x, -1.3 + 0.1 * z)) < 0:
				free.append(Vector2(-1.0 + 0.05 * x, -1.3 + 0.1 * z))
	var reached := [Vector2(0.95, -0.7)]
	for spot: Vector2 in reached:
		for n: Vector2 in free:
			if n not in reached and n.distance_to(spot) < 0.08 + 0.03:
				reached.append(n)
	check(reached.any(func(v: Vector2) -> bool: return v.x < -0.35), "there is a dry way between the puddles")
	pl.global_position = at.call(Vector3(0.7, 0, 0.55))
	await wait(0.3)
	check(pl.mire == 1.0 and pl.stuck == 0.0, "honey makes every step hard")
	await wait(Loft.SINK + 0.3)
	check(pl.stuck > 0.0, "and holds whoever stays in it")
	for i in 72 * 12:
		arm.position.x = 0.35 * sin(i * 0.25)
		await physics_frame
		if pl.stuck <= 0.0:
			break
	check(pl.stuck <= 0.0, "until you tear loose")
	pl.global_position = at.call(Vector3(1.0, 0, -0.75))
	await wait(Loft.WIPED + 0.3)
	check(pl.mire == 0.0 and pl.stuck == 0.0, "it wears off")
	# You go in to the computer and it comes out with you, with all the socks where they were.
	var spot := con.tower.global_position
	pl.global_position = at.call(Vector3(-0.95, 0, 0.6))
	arm.global_position = spot + Vector3(0.4, 0.4, 0.0)
	await wait(0.1)
	check(pl.burrow > 0.3 and con.tower.global_position.distance_to(spot) < 0.01, "you have to go into the sock for it (%.2f)" % pl.burrow)
	arm.forced_grip = true
	await wait(0.1)
	check(arm.item == con.tower and pl.towing(), "one hand is enough to hold on")
	var began_at := pl.global_position
	var lagged := 0.0
	for i in 72 * 3:
		var goal: Vector3 = at.call(Vector3(1.0, 0, -0.3))
		pl.global_position = pl.global_position.move_toward(Vector3(goal.x, pl.global_position.y, goal.z), Player.WALK * 0.7 / 72.0)
		pl.stuck = 0.0
		pl.health.stamina = 100.0
		await physics_frame
		lagged = maxf(lagged, con.tower.global_position.distance_to(arm.global_position))
	check(began_at.distance_to(pl.global_position) > 1.9 and arm.item == con.tower and lagged < 1.5, "you walk out and it comes with you (up to %.2f m behind)" % lagged)
	check(loft.depth(Vector2(con.tower.global_position.x - d.x, con.tower.global_position.z - d.z)) == 0.0, "it is out of the socks (%s)" % (con.tower.global_position - d))
	var still := true
	for sheet in loft.heap:
		still = still and sheet.drift.count(Vector2.ZERO) == sheet.drift.size()
	check(still, "without moving a sock aside")
	arm.forced_grip = false
	await wait(0.3)
	check(not con.tower.freeze and h.computer == Console.HIDDEN, "it isn't yours until you have it downstairs")
	con.tower.global_position = at.call(Vector3(2.8, 0.3, -1.0))  # out of the way
	pl.stuck = 0.0
	# The heap: haul first one sock aside, then the other.
	pl.mind.level = 100.0
	check(loft.depth(Vector2(-1.45, 0.62)) > 0.7 and loft.depth(Vector2(1.6, 0.0)) == 0.0, "her socks lie %.1f m deep on it" % loft.depth(Vector2(-1.45, 0.62)))
	var hauls := 0
	var slowest := 0
	var deep := Vector3(-1.45, 0, 0.62)
	while not loft.uncovered(deep) and hauls < 24:
		hauls += 1
		pl.health.stamina = 100.0
		pl.stuck = 0.0
		var from := Vector3(-1.45, 0.4, 0.62 - 0.35 * (hauls % 2))
		pl.global_position = at.call(Vector3(-0.8, 0, 0.3))
		arm.global_position = at.call(from)
		arm.forced_grip = true
		await wait(0.05)
		if hauls == 1:
			check(loft._held_by[0].get("sheet") == loft.heap[1], "you get hold of the one on top")
			check(pl.burrow > 0.3, "you stand in cloth to your hips (%.2f)" % pl.burrow)
		for i in 110:
			pl.global_position = at.call(Vector3(-0.8 + 1.6 * i / 110.0, 0, 0.3 - 0.4 * i / 110.0))
			pl.stuck = 0.0
			var began := Time.get_ticks_usec()
			loft._drag(pl, game, 0.0)
			slowest = maxi(slowest, Time.get_ticks_usec() - began)
			await physics_frame
		arm.forced_grip = false
		await wait(0.1)
	check(loft.uncovered(deep) and hauls >= 3, "you uncover what lies below (%d hauls, %.2f m left)" % [hauls, loft.depth(Vector2(-1.45, 0.62))])
	print("      hauling costs %.2f ms at most" % (slowest / 1000.0))
	check(pl.mind.level < 90.0, "and pay for it (%.0f)" % pl.mind.level)
	for go in 4:
		pl.health.stamina = 100.0
		pl.global_position = at.call(Vector3(0.5, 0, 0.3))
		var edge := 1.4
		while edge > -1.5 and loft.depth(Vector2(edge, 0.4)) < 0.2:
			edge -= 0.05
		pl.global_position = at.call(Vector3(edge + 0.4, 0, 0.3))
		arm.global_position = at.call(Vector3(edge, 0.1, 0.4))
		arm.forced_grip = true
		await wait(0.05)
		for i in 90:
			pl.global_position = at.call(Vector3(edge + 0.4 + 1.2 * i / 90.0, 0, 0.3))
			pl.stuck = 0.0
			await physics_frame
		arm.forced_grip = false
		await wait(0.1)
	var bridge := false
	for x in 10:
		for z in 14:
			var v := Vector2(0.2 + 0.1 * x, -0.15 + 0.1 * z)
			bridge = bridge or loft._puddle(v) >= 0 and not loft.honey_at(Vector3(v.x, Dollhouse.ATTIC, v.y))
	check(bridge, "where the cloth lies over the honey you can walk")
	# The leg of it, down the hatch.
	pl.global_position = at.call(Vector3(1.0, 0, -0.7))
	pl.health.stamina = 100.0
	for go in 30:
		arm.global_position = d + loft._leg_end()
		arm.forced_grip = true
		await wait(0.05)
		for i in 30:
			arm.position.z += 0.012
			await physics_frame
		arm.forced_grip = false
		await wait(0.05)
		pl.health.stamina = 100.0
		if loft.hang >= 1.0:
			break
	check(loft.hang >= 1.0 and loft._tail.visible, "the leg of the sock slides down the hatch")
	# Both arms.
	pl.global_position = at.call(Vector3(-0.6, 0, 0.6))
	var tower := con.tower
	tower.grab(arm)
	arm.item = tower
	check(not tower.lifted(), "one arm is not enough")
	tower.grab(other)
	other.item = tower
	check(tower.lifted() and pl.hauling(), "two are")
	arm.forced_grip = true
	other.forced_grip = true
	arm.gripping = true
	other.gripping = true
	c.alone_for = c.time + 200.0
	var due := c.alone_for
	arm.forced_grip = false
	other.forced_grip = false
	await wait(0.05)
	tower.global_position = at.call(Vector3(1.9, 0.3, 0.1))
	tower.linear_velocity = Vector3.ZERO
	await wait(1.6)
	check(h.computer == Console.FOUND and h.room_at(tower.global_position) == "bedroom", "the computer falls down the hatch (%s)" % (tower.global_position - d))
	check(c.alone_for == due, "and the sock catches it")
	con._fell = 1.0
	loft.hang = 0.0
	await wait(0.1)
	check(c.alone_for < due, "without one she hears it")
	pl.global_position = d + Vector3(-1.5, 0.05, -3.6)
	await wait(0.2)
	tower.global_position = d + Dollhouse.COMPUTER + Vector3(0.3, 0.2, -0.3)
	await wait(0.2)
	check(h.computer == Console.PLUGGED and h.computer_box.visible, "by the television it is plugged in")
	# She finds you up there.
	h.computer = Console.HIDDEN
	c.anger = 0.1
	pl.global_position = at.call(Vector3(1.0, 0, -0.75))
	await wait(0.2)
	loft.heap[1].drift.fill(Vector2(1.0, 0.0))
	game.clock = 0.0
	c.start("order")
	check(c.anger > 0.2 and loft.shut_for == 1 and loft.heap[1].drift[100] == Vector2.ZERO, "she catches you up there and piles the socks again")
	c._finish(0.0, 0.0)
	check(c.place == "dollhouse" and loft.bolted, "the hatch stays shut (%s)" % c.place)
	c.start("order")
	c._finish(0.0, 0.0)
	check(not loft.bolted, "until her next visit")
	c.go_to("attic")
	await wait(0.3)
	check(loft.bolted and c.place == "attic", "and when she puts you up there herself")
	pl.global_position = at.call(Vector3(1.9, 0, 0.1))
	await wait(0.4)
	check(h.room_at(pl.global_position) == "attic", "the lid holds you (%s, %s)" % [pl.global_position - d, h.position - d])
	pl.flat = true


## Passing out from the smell up there: the roof comes off, and she has you.
func _fainting() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	Captivity.hurry = false
	c._vanish()
	var day: int = game.day
	pl.global_position = h.position + Vector3(-0.5, Dollhouse.ATTIC + 0.05, 0.3)
	await wait(0.3)
	pl.mind.level = 0.5
	var t := 0.0
	while game.phase != game.Phase.ENDING and t < 40.0:
		await physics_frame
		t += 1.0 / 72
	check(game.phase == game.Phase.ENDING and t < 25.0, "with your mind gone you soon pass out up there (%.0f s)" % t)
	t = 0.0
	while not (pl.held and h.is_open("attic")) and t < 12.0:
		await physics_frame
		t += 1.0 / 72
	check(pl.held and h.is_open("attic") and c.visit != null, "she lifts the roof off and takes you (%.0f s)" % t)
	check(game.day == day and not game.friend.away, "right away, not the next morning")
	await wait(4.0)
	check(pl.fx.blackout < 0.05 and h.is_open("attic") or pl.global_position.y > h.position.y + 5.0, "you come to in her hand")
	t = 0.0
	while c.act != "" and t < 120.0 and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
	check(pl.health.dead or c.act == "" and c.place != "hand", "and it ends like her other visits (%s, %.0f s)" % [c.place, t])
	# Some visits kill you, and then there is nobody left to shut in.
	check(pl.health.dead or h.loft.bolted, "the hatch is shut")
	Captivity.hurry = true


func _console() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := h.position
	var con := c.pastimes.console
	check(h.console == Console.HIDDEN and h.stuck_pad.visible and not h.console_box.visible, "nothing is plugged in at first")
	c.go_to("attic")
	await wait(1.0)
	check(is_instance_valid(con.box) and h.room_at(con.box.global_position) == "attic", "the console lies in the attic")
	var hand := pl.hands[0]
	pl.flat = false
	pl.global_position = d + Vector3(-1.2, Dollhouse.ATTIC + 0.05, 0.8)
	hand.global_position = con.box.global_position
	hand.forced_grip = true
	await wait(0.5)
	hand.forced_grip = false
	check(h.console == Console.FOUND, "you can take it")
	await wait(0.2)
	c.go_to("dollhouse")
	await wait(0.5)
	check(is_instance_valid(con.box) and h.room_at(con.box.global_position) == "bedroom", "and still have it afterwards")
	con.box.global_position = d + Dollhouse.CONSOLE + Vector3(0.3, 0.3, -0.4)
	await wait(0.2)
	check(h.console == Console.PLUGGED and h.console_box.visible, "next to the television it is plugged in")
	pl.global_position = d + Vector3(4.2, 0.05, 0.3)
	hand.forced_grip = true
	for i in 72 * 10:
		if h.gamepad != Console.HIDDEN:
			break
		hand.global_position = d + Dollhouse.MOULD + Dollhouse.PAD_STUCK + Vector3(0.1, 0.15 * sin(i * 0.2), 0)
		await physics_frame
	check(h.gamepad == Console.FOUND and not h.stuck_pad.visible, "the controller comes out of the mould")
	pl.global_position = d + Vector3(-2.0, 0.05, -4.0)
	hand.global_position = d + Vector3(-1.9, 1.1, -3.7)
	con.pad.release(Vector3.ZERO)
	con.pad.global_position = hand.global_position
	hand.forced_grip = false
	await wait(0.1)
	con.pad.global_position = hand.global_position
	hand.forced_grip = true
	await wait(0.4)
	check(h.gamepad == Console.PLUGGED and c.pastimes.channel == Pastimes.Channel.GAME, "near the console it is plugged in, and the game comes on")
	check(con.playing and pl.playing, "holding it, you play")
	pl._on_button("ax_button", 1)
	await wait(0.6)
	check(con.arcade.now == Arcade.Game.RUN and pl.is_on_floor(), "the button starts a game, and you don't jump")
	pl.mind.level = 60.0
	con.arcade._end(false)
	check(con.spiral <= 0.0 and con.arcade.now == Arcade.Game.RUN, "you get another chance")
	con.arcade._end(false)
	check(con.spiral > 10.0 and not pl.playing, "then comes the spiral (%.0f s)" % con.spiral)
	pl.flat = true
	look(d + Dollhouse.TV + Vector3(0, 0.6, 0))
	await wait(3.0)
	check(pl.mind.level < 50.0, "it eats your mind while you look (%.0f)" % pl.mind.level)
	look(d + Vector3(2.0, 0.5, -4.4))
	await wait(0.3)
	var left: float = pl.mind.level
	await wait(1.8)
	check(con.spiral <= 0.0 and pl.mind.level > left - 1.0, "looking away sets you free")
	# The computer.
	pl.flat = true
	h.computer = Console.FOUND
	await wait(0.1)
	check(is_instance_valid(con.tower), "you have the computer")
	con.tower.global_position = d + Dollhouse.COMPUTER + Vector3(0.3, 0.2, -0.3)
	await wait(0.2)
	check(h.computer == Console.PLUGGED and con.channels() == [6, 7], "both are plugged in")
	c.pastimes.switch_to(Pastimes.Channel.COMPUTER)
	await wait(0.2)
	check(con.playing and con.desktop.visible and not con.arcade.visible, "the computer is on")
	var pc := con.desktop
	var press := func(what: String) -> void:
		for spot: Array in pc.spots():
			if spot[1] == what:
				pc.arrow = (spot[0] as Rect2).get_center()
				pc.step(0.01, Vector2.ZERO, true)
				return
		check(false, "there is a button for %s" % what)
	press.call("search")
	press.call("ask 0")
	check(pc.page == Desktop.Page.ANSWER and pc.history == ["how to escape a dollhouse"], "you can look things up")
	press.call("back")
	press.call("more")
	press.call("back")
	press.call("videos")
	press.call("watch 2")
	await wait(0.5)
	check(pc.live != null, "a video shows your own house, live")
	press.call("back")
	press.call("back")
	c.anger = 0.1
	con.read_history()
	check(c.anger > 0.15 and pc.unread > 1, "she reads what you looked for, and writes (%d)" % pc.unread)
	press.call("mail")
	press.call("read 0")
	check("escape" in pc._box()[0][1], "about that")
	for i in 8:
		con.read_history()
	pl.mind.level = 60.0
	press.call("back")
	press.call("read 5")
	check(pc._box()[5][1] == "Turn around." and pl.mind.level < 53.0, "her last mail is the worst (%.0f)" % pl.mind.level)
	for i in Desktop.ANSWERS.size():
		for line: String in Desktop.ANSWERS[i][1].split("\n"):
			if ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > 182.0:
				check(false, "'%s' fits on the screen" % line)
	con.arcade.now = Arcade.Game.WAKE
	con.arcade.score = 3
	pl.mind.level = 40.0
	con._on_ended(true, 1.0)
	check(pl.mind.level > 55.0, "winning is good for you (%.0f)" % pl.mind.level)
	c.anger = 0.9
	c.pastimes.caught()
	await wait(0.2)
	check(h.gamepad == Console.HIDDEN and h.stuck_pad.visible and h.console == Console.PLUGGED and not pl.playing, "angry, she puts the controller back into the mould")
	hand.forced_grip = false
	game.to_menu()
	await wait(0.2)
	check(not pl.playing, "nothing holds your stick afterwards")


## The television and the ball.
func _pastimes() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := h.position
	var fun := c.pastimes
	pl.flat = false
	pl.global_position = d + Vector3(-2.0, 0.05, -3.7)
	var hand := pl.hands[0]
	hand.forced_grip = true
	for turn in 6:
		check(fun.channel == turn, "the knob stands on %d" % fun.channel)
		for i in 30:
			hand.global_transform = Transform3D(Basis(Vector3.BACK, i / 29.0 * 0.75), d + Dollhouse.KNOB)
			await physics_frame
		hand.global_position = d + Vector3(-2.0, 1.0, -3.7)
		await wait(0.1)
	check(fun.channel == 0, "and after the last one it is off again")
	hand.forced_grip = false
	pl.flat = true
	look(d + Dollhouse.TV + Vector3(0, 0.6, 0))
	pl.mind.level = 50.0
	fun.switch_to(Pastimes.Channel.CARTOON)
	c.alone_for = 100.0
	await wait(5.0)
	check(fun.watching() and pl.mind.level > 53.0, "the cartoon calms you (%.1f)" % pl.mind.level)
	check(c.alone_for < 99.5, "she hears it (%.1f)" % c.alone_for)
	check(h.caption.text != "", "somebody talks")
	fun.switch_to(Pastimes.Channel.NEWS)
	await wait(5.5)
	check("3" in h.caption.text, "the news knows how tall you are: %s" % h.caption.text)
	fun.switch_to(Pastimes.Channel.CAMERA)
	await wait(1.0)
	check(fun._view != null, "the camera is on")
	fun.switch_to(Pastimes.Channel.NOISE)
	pl.mind.level = 40.0
	await wait(11.0)
	check(fun.channel == 0 and pl.mind.level < 35.0, "something looks out of the noise (%.0f)" % pl.mind.level)
	fun.switch_to(Pastimes.Channel.CARTOON)
	c.anger = 0.8
	fun.caught()
	check(fun.no_knob and fun.channel == 0 and not h.knob.visible, "she takes the knob when she is angry")
	c.anger = 0.1
	fun.left()
	check(not fun.no_knob and h.knob.visible, "and gives it back")
	# The bell.
	pl.flat = false
	for thirsty: bool in [false, true]:
		c.rung = false
		c.alone_for = 9999.0
		pl.needs.level.water = 20.0 if thirsty else 90.0
		c._since.food = 0
		c.next = ""
		c.anger = 0.0
		c.boredom = 0.3
		look(d + Dollhouse.BELL)
		hand.global_position = d + Dollhouse.BELL + Vector3(0, 0.6, 0)
		await wait(0.2)
		check(not c.rung, "nobody touches the bell")
		for i in 20:
			hand.global_position.y -= 0.028
			await physics_frame
		check(c.rung and c.alone_for < c.time + 30.0, "ring the bell and she comes soon (%.0f s)" % (c.alone_for - c.time))
		if thirsty:
			check(c.choose() == "gift", "and when you are thirsty she brings something")
	var cross := c.anger
	for n in 6:
		hand.global_position = d + Dollhouse.BELL + Vector3(0, 0.5, 0)
		await wait(0.4)
		for i in 15:
			hand.global_position.y -= 0.03
			await physics_frame
	check(c.anger > cross, "ringing on and on annoys her (%.2f)" % c.anger)
	c.rung = false
	c.anger = 0.1
	pl.flat = true
	pl.needs.level.water = 90.0
	# The ball.
	c.alone_for = 100.0
	pl.global_position = d + Vector3(-5.0, 0.05, 0.6)
	pl.mind.level = 50.0
	for i in 4:
		fun.ball.holder = pl.hands[0]
		await wait(0.1)
		fun.ball.holder = null
		var from := d + Vector3(-5.0, 1.4, 0.0)
		var to := fun._pan(i)
		var time := 0.35
		fun.ball.global_position = from
		fun.ball.linear_velocity = (to - from) / time + Vector3(0, 4.9 * time, 0)
		await wait(1.0)
	check(fun.streak == 4, "every throw hits its pan (%d)" % fun.streak)
	check(pl.mind.level > 57.0 and c.alone_for < 95.0, "that is fun, and loud (%.0f, %.0f)" % [pl.mind.level, c.alone_for])
	for i in 2:
		fun.ball.holder = pl.hands[0]
		await wait(0.1)
		fun.ball.holder = null
		fun.ball.global_position = d + Vector3(-5.0, 1.0, 0.8)
		fun.ball.linear_velocity = Vector3(0, 0, 1)
		await wait(0.6)
	check(fun.streak == 0, "a miss ends it")
	fun.ball.global_position = d + Vector3(0, -2.0, 9.0)
	await wait(5.0)
	check(h.room_at(fun.ball.global_position) == "bedroom", "the ball comes back when it is lost")
	c.go_to("attic")
	fun.switch_to(Pastimes.Channel.NEWS)
	await wait(0.2)
	check(fun.channel == 0, "the television doesn't run without you")
	game.to_menu()
	await wait(0.2)


## She sneezes in, and comes back to see whether you cleaned up.
func _housewarming() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := h.position
	check(c.filth.possible("housewarming"), "she has yet to see your new home")
	pl.global_position = d + Vector3(0.0, 0.05, -0.8)
	game.stage_at_window()
	c.start("housewarming")
	for i in 72 * 20:
		if c.act != "housewarming":
			break
		if i == 72 * 7:
			var inside := 0
			for n in Sneeze.BLOBS:
				inside += int(h.room_at(c.filth._sneeze._at[n]) == "bedroom")
			check(inside > 30, "it comes in through the window (%d of %d)" % [inside, Sneeze.BLOBS])
		await physics_frame
	check(c.act == "" and c.filth.mess() == 1.0 and h.coat.all(func(b: Node3D) -> bool: return b.visible), "everything is covered in it")
	check(pl.marks.snot > 0.5, "and so are you")
	check(not c.filth.possible("housewarming"), "one housewarming is enough")
	c.anger = 0.2
	c.filth.inspect()
	check(c.anger > 0.5, "she minds when it is still there (%.2f)" % c.anger)
	c.filth.left()
	pl.flat = false
	var hand := pl.hands[0]
	for i in Dollhouse.COATED.size():
		var spot: Array = Dollhouse.COATED[i]
		pl.global_position = d + (spot[0] as Vector3) * Vector3(0.7, 0, 0.6) + Vector3(0, 0.05, 0)
		for n in 72 * 8:
			if c.filth.left_on[i] <= 0.0:
				break
			pl.health.stamina = 50.0
			hand.global_position = d + spot[0] + (spot[1] as Vector3) * 0.1 + Vector3(0.2 * sin(n * 0.12), 0, 0)
			await physics_frame
		check(c.filth.left_on[i] <= 0.0 and not h.coat[i].visible, "blob %d can be rubbed off" % i)
	pl.flat = true
	c.anger = 0.5
	c.filth.inspect()
	check(c.anger < 0.3, "and when it is clean she is pleased (%.2f)" % c.anger)
	game.to_menu()
	await wait(0.2)
	check(not h.coat.any(func(b: Node3D) -> bool: return b.visible), "nothing of it is left for the next one")


## Wherever it stands, and however small you are, it fits, and there is a way out.
func _sizes() -> void:
	for cm: float in [1.5, 8.5, 3.0]:
		Kitchen.size_cm = cm
		game.free()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		await wait(0.2)
		for where: String in Kitchen.HOUSE_SPOTS:
			var c := await capture()
			game.kitchen.house_to(where)
			c.go_to("dollhouse")
			await wait(0.3)
			var pl: Player = game.player
			var h: Dollhouse = game.kitchen.dollhouse
			var pose: Dictionary = game.window_pose()
			check(h.room_at(pl.global_position) == "bedroom" and absf(pl.global_position.y - h.position.y) < 0.2, "%.1f cm, %s: you stand in it" % [cm, where])
			game.stage_at_window()
			await wait(0.2)
			var eye: Vector3 = game.friend.body.eye() - h.position
			check(absf(eye.y - 1.95) < 2.2 * Kitchen.K and eye.z > 2.4 and eye.z < 13.0 * Kitchen.K, "%.1f cm, %s: her eye is at the window (%s, bent %.2f)" % [cm, where, eye, pose.crouch])
			check(game.kitchen.can_stand(pose.at) or where != "kitchen", "%.1f cm, %s: there is room for her" % [cm, where])
			c.free = true
			await wait(1.5)
			var top := Kitchen.house_stands(where).y
			check(game.captivity == null and absf(pl.global_position.y - top) < 0.4, "%.1f cm, %s: out, you stand beside it (%.1f)" % [cm, where, pl.global_position.y - top])


func _until(done: Callable, seconds: float) -> float:
	var t := 0.0
	while t < seconds and not done.call():
		await physics_frame
		t += 1.0 / 72
	return t


func _acts() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := Kitchen.DOLLHOUSE
	# Called out of another room: you come, or you are shaken out.
	pl.global_position = d + Vector3(5, 0.05, -0.5)
	c.start("order")
	check(c.act == "fetch", "in another room, she calls you first")
	await wait(2.0)
	pl.global_position = d + Vector3(0, 0.05, 0)
	await wait(0.2)
	check(c.act == "order", "you come, and she goes on")
	c._finish(0.0, 0.0)
	c.alone_for = 9999.0
	pl.global_position = d + Vector3(0.4, 0.05, -3.6)
	c.anger = 0.1
	c.housing.above = 0.0
	c.start("gift")
	await wait(Housing.COME + 3.5)
	check(h.room_at(pl.global_position) == "bedroom" and pl.active and c.anger > 0.05, "you don't, and she shakes you out")
	# Or the whole room comes out with you in it.
	for room: String in ["kitchen", "bathroom"]:
		c = await capture()
		c.housing.above = 0.0
		c.housing.drawer = 1.0
		game.stage_at_window()
		pl.global_position = d + Vector3(-5.0 if room == "kitchen" else 4.5, 0.05, -0.9)
		pl._set_prone(true, Vector3.FORWARD)
		await wait(0.2)
		c.start("order")
		var spot := pl.global_position - d
		var gone := 0.0
		var inside := true
		var slip := 0.0
		for i in 72 * 40:
			await physics_frame
			if c.housing._pull >= 0.0:
				gone = maxf(gone, h.pulled_by.length())
				inside = inside and h.room_at(pl.global_position) == room
				slip = maxf(slip, (pl.global_position - d - h.pulled_by).distance_to(spot))
			if c.act == "order":
				break
		check(gone > 4.0 and inside and slip < 0.3, "she pulls the %s out like a drawer, with you in it (%.1f m, %.2f)" % [room, gone, slip])
		check(c.act == "order" and h.room_at(pl.global_position) == "bedroom" and h.pulled == "" and pl.ground_layer == Layers.WORLD, "%s: and pushes it back, and has you" % room)
		pl._set_prone(false, Vector3.FORWARD)
	await _above()
	# Four fingers in the doorway.
	c = await capture()
	game.stage_at_window()
	c.start("order")
	c.time = 0.0
	pl.global_position = d + Vector3(-1.5, 0.05, -1.35)
	await walk(Vector3.LEFT, 0.2)
	pl.velocity = Vector3.ZERO
	await wait(1.4)
	pl.velocity = Vector3.ZERO
	check(c.housing.fence != null and pl.prone, "she pulls the attic off, and you fall over")
	var stood: float = c.time
	for i in 72 * 5:
		await physics_frame
		if h._blocked != "":
			break
	check(h.is_open("bedroom") and h._blocked == "kitchen" and is_equal_approx(c.time, stood), "she blocks the door with four fingers, and the rest waits")
	await walk(Vector3.LEFT, 1.5)
	check(h.room_at(pl.global_position) == "bedroom", "nobody gets past them")
	for i in 72 * 12:
		await physics_frame
		if c.housing.fence == null:
			break
	check(c.housing.fence == null and h._blocked == "" and not h.is_open("bedroom") and c.act == "order", "and takes them away")
	pl._set_prone(false, Vector3.FORWARD)
	# Out before her fingers are there: then from above.
	pl.global_position = d + Vector3(-1.5, 0.05, -1.35)
	await walk(Vector3.LEFT, 0.4)
	check(c.housing.fence != null, "she sees it again")
	pl.global_position = d + Vector3(-4.6, 0.05, -1.0)
	for i in 72 * 8:
		await physics_frame
		if c.visit != null:
			break
	check(c.housing.fence == null and c.visit != null, "too late for her fingers, so she comes for you from above")
	c = await capture()
	game.stage_at_window()
	c.start("order")
	pl.global_position = d + Vector3(-2.4, 0.05, -1.35)
	c.act = ""
	await walk(Vector3.LEFT, 0.8)
	check(h.room_at(pl.global_position) == "kitchen", "then the way is free")
	# The bed and the sock.
	c = await capture()
	for i in 30:
		c.anger = 0.5
		c.housing.close_doors()
	check(h.no_bed and h.sock.visible and not h.bed.visible, "in a mood she takes your bed")
	check(c.smell(d + Vector3(-2.4, 1.0, 0.8)).strength > 0.6 and c.smell(d + Vector3(2.5, 1.5, 0)).strength < 0.05, "and leaves you something that stinks")
	pl.global_position = d + Vector3(-2.4, 1.0, 0.8)
	await wait(1.0)
	check(absf(pl.global_position.y - d.y - 0.43) < 0.1, "you can lie on it")
	c.anger = 0.1
	c.housing.close_doors()
	check(not h.no_bed and h.bed.visible, "when you are good you get it back")
	# Bath time.
	c = await capture()
	pl.marks.smear("snot")
	pl.marks.smear("dirt", 0.6)
	h.tape("bathroom", true)
	c.start("spit")
	check(not h.taped.bathroom, "she opens the bathroom for you")
	await wait(1.0)
	pl.global_position = d + Vector3(4.6, 0.05, 0.2)
	await wait(4.2)
	check(pl.marks.saliva > 0.9 and h.puddle.visible, "she spits on you")
	var off: Vector3 = game.friend.body.eye() - d
	check(absf(off.x - Dollhouse.BATH_WINDOW) < 1.6 * Kitchen.K, "through the bathroom window (%.1f)" % off.x)
	pl.flat = false
	for i in 72 * 24:
		if c.act != "spit":
			break
		for s in 2:
			pl.hands[s].global_position = pl.middle() + Vector3(0.12 * (s * 2 - 1), 0.12 * sin(i * 0.2), 0.12)
		await physics_frame
	pl.flat = true
	check(pl.marks.snot + pl.marks.dirt < 0.05 and pl.marks.saliva > 0.5 and c.act == "", "rubbing it in takes the rest off, and leaves you covered in her spit (%.2f, %.2f)" % [pl.marks.snot, pl.marks.dirt])
	# Up into the attic by hand, and out of it again.
	c = await capture()
	c.anger = 0.9
	game.stage_at_window()
	c.start("attic")
	var fast := 0.0
	var was := pl.global_position
	var t := 0.0
	while t < 60.0 and c.act != "":
		await physics_frame
		t += 1.0 / 72
		fast = maxf(fast, pl.global_position.distance_to(was) * 72.0 / Kitchen.K)
		was = pl.global_position
	check(c.place == "attic" and h.room_at(pl.global_position) == "attic" and pl.active and not h.is_open("attic"), "she puts you in the attic (%.0f s, %.1f units a second)" % [t, fast])
	check(fast < 18.0, "without a jump")
	c.start("order")
	t = await _until(func() -> bool: return c.place == "dollhouse" and c.act == "order", 60.0)
	check(c.act == "order" and h.room_at(pl.global_position) == "bedroom", "and takes you out again (%.0f s)" % t)


func _move() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	for to: String in ["bedroom", "living", "kitchen"]:
		c.anger = 0.0
		c.boredom = 0.0
		pl.global_position = h.position + Vector3(0.5, 0.05, 0.3)
		pl._set_prone(true, Vector3.FORWARD)
		await wait(0.3)
		var health: float = pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b)
		game.stage_at_window()
		c.housing._to = to
		c.start("move")
		var t := 0.0
		var fast := 0.0
		var slip := 0.0
		var from := pl.global_position - h.position
		var was := h.position
		while t < 120.0 and c.act == "move":
			await physics_frame
			t += 1.0 / 72
			fast = maxf(fast, h.position.distance_to(was) * 72.0 / Kitchen.K)
			was = h.position
			slip = maxf(slip, (pl.global_position - h.position).distance_to(from))
		check(Kitchen.house_at == to and h.position.distance_to(Kitchen.house_stands(to)) < 0.01, "she carries the house to the %s (%.0f s, up to %.1f units a second)" % [to, t, fast])
		check(slip < 0.25 and fast < 14.0, "%s: and you stay where you lie in it (%.2f)" % [to, slip])
		check(pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b) >= health - 0.1, "%s: lying down, nothing happens to you" % to)
		check(c._weak.global_position.distance_to(h.position + Vector3(0.84, 1.35, 2.15)) < 0.05, "%s: the loose bar comes along" % to)
		pl._set_prone(false, Vector3.FORWARD)
		c.alone_for = 9999.0
		await wait(0.5)
		await walk(Vector3.LEFT, 2.0)
		check(h.room_at(pl.global_position) != "", "%s: the walls still hold" % to)
		# What she does on the floor happens in the same room.
		pl.global_position = h.position + Vector3(0, 0.05, 0)
		game.friend.dirt = 0.8
		c.start("tease")
		t = await _until(func() -> bool: return c.act == "tease", 60.0)
		var room := Kitchen.room_of(h.position)
		check(c.act == "tease" and Kitchen.room_of(pl.global_position) == room and pl.global_position.y < 1.0, "%s: she shows you her feet right there (%.0f s)" % [to, t])
		t = await _until(func() -> bool: return c.act == "", 90.0)
		check(c.place == "dollhouse" and h.room_at(pl.global_position) == "bedroom", "%s: and puts you back (%.0f s)" % [to, t])
		await wait(26.0)
		check(c._gone, "%s: then she leaves" % to)
		c.alone_for = c.time + 11.0
		t = await _until(func() -> bool: return c.act != "", 45.0)
		check(c.act != "" and game.friend.body.ground.distance_to(game.window_pose().at) < 2.0 * Kitchen.K, "%s: and finds her way back (%.0f s)" % [to, t])
		if c.act != "":
			c = await capture()
			game.kitchen.house_to(to)
			c.go_to("dollhouse")
	game.to_menu()
	await wait(0.1)
	check(Kitchen.house_at == "kitchen" and Kitchen.house_carried == Vector3.INF, "a new run finds it in the kitchen")
