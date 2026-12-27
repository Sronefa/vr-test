extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/den_tests.gd [-- power | screen | games | print | save | console | tv | computer | boot | battery | way | home | clean | place | neon | photo | shop | room]
## The mouse hole with a battery in it, the four things you take from her, and how you get
## them home.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var den: Den
var heists: Heists
var heard := 0.0
var fell: Array[Vector3] = []
var hints: Array[String] = []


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


func fresh(pos: Vector3, mode := Friend.Mode.CLUELESS) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	game.friend.enabled = false
	pl.put(pos, 0.0)
	pl.flat = false
	pl.health.stamina = 100.0
	for h in pl.hands:
		h.forced_grip = false
		h.forced_trigger = 0.0
	hints.clear()
	heard = 0.0
	fell.clear()
	await wait(0.3)


func told(part: String) -> bool:
	return hints.any(func(t: String) -> bool: return part in t) or part in game._hint.text


func to(h: Hand, at: Vector3) -> void:
	h.position = pl.origin.to_local(at)


func hold(kind: String, hand := 1) -> Item:
	var item: Item = game._add_item(kind, pl.hands[hand].global_position, 1)
	item.grab(pl.hands[hand])
	pl.hands[hand].item = item
	pl.hands[hand].forced_grip = true
	return item


## Set down in the mouse hole, `at` in its own metres.
func place(kind: String, at: Vector3, yaw := 0.0) -> Item:
	for i: Item in get_nodes_in_group("items"):
		if i.kind == kind and kind != "battery":
			i.queue_free()
	var i: Item = game._add_item(kind, Kitchen.HOME + at)
	i.rotation.y = yaw
	if heists.loose.has(kind):
		heists.loose[kind] = true
		heists._items[kind] = i
	return i


func battery(share := 1.0, yaw := PI / 2.0) -> Item:
	var i := place("battery", Den.CRADLE + Vector3(0, 0.45, 0), yaw)
	i.uses = roundi(share * 1000.0)
	return i


func home() -> Vector3:
	return Kitchen.HOME + Vector3(-3.4, 0.05, 0)


func furnish() -> void:
	battery()
	place("den_tv", Vector3(-5.0, 0.7, -2.0), PI)
	place("den_console", Vector3(-3.6, 0.2, -2.0), PI)
	place("den_computer", Vector3(-2.8, 0.4, -2.0), PI)
	await wait(2.0)


func walk(from: Vector3, goal: Vector3, speed: float) -> void:
	var left := from.distance_to(goal) / speed
	while left > 0.0:
		pl.global_position += ((goal - pl.global_position) * Vector3(1, 0, 1)).limit_length(speed / 72.0)
		left -= 1.0 / 72.0
		await physics_frame


## Hand over hand along something to climb, until `done`.
func climb(at: Vector3, done: Callable, pulls := 60) -> void:
	pl.flat = false
	for i in pulls:
		var h := pl.hands[i % 2]
		pl.health.stamina = 100.0
		var spot := Vector3(at.x, pl.global_position.y + 1.75, at.z)
		h.position = pl.origin.to_local(spot)
		h.forced_grip = true
		await wait(0.06)
		pl.hands[1 - i % 2].forced_grip = false
		if h.climbing == null:
			h.forced_grip = false
			await wait(0.05)
			if done.call():
				break
			continue
		for n in 12:
			h.position = pl.origin.to_local(h.global_position - Vector3(0, 0.075, 0))
			await physics_frame
			if h.climbing == null:
				break
		if done.call():
			break
	for h in pl.hands:
		h.forced_grip = false
	await wait(0.4)


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_den.cfg"
	game.SETTINGS = "user://test_den_settings.cfg"
	Photos.FOLDER = "user://test_photos/"
	for id in Photos.all():
		Photos.remove(id)
	root.add_child(game)
	pl = game.player
	den = game.den
	heists = game.heists
	pl.noise.connect(func(_at: Vector3, loud: float) -> void: heard = maxf(heard, loud))
	pl.hinted.connect(func(text: String) -> void: hints.append(text))
	await wait(0.3)
	var parts := OS.get_cmdline_user_args()
	for part: String in ["power", "screen", "games", "print", "save", "console", "tv", "computer", "hugged", "boot", "battery", "way", "home", "clean", "place", "neon", "photo", "shop", "room"]:
		if parts.is_empty() or part in parts:
			print("-- " + part)
			await call("_" + part)
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _power() -> void:
	await fresh(home())
	check(not den.powered() and den.lamp.light_energy < 0.5, "the mouse hole starts dim")
	var wrong := battery(1.0, -PI / 2.0)
	await wait(1.0)
	check(not den.powered() and told("wrong way") and heard > 0.5, "the wrong way round it sparks, loudly")
	wrong.queue_free()
	var cell := battery()
	await wait(1.0)
	check(den.powered() and den.cell == cell and cell.freeze, "plus to the red sign, and it snaps in")
	check(den.lamp.light_energy > 1.0, "there is light")
	# An ordinary day: the light all day, and three hours of everything else.
	var day := Needs.DAY * Den.DRAIN.lamp + Needs.DAY * 0.2 * (Den.DRAIN.den_tv + Den.DRAIN.den_console) + Needs.DAY * 0.1 * Den.DRAIN.den_computer + 60.0 * Den.PRINTS
	check(Den.FULL / day > 6.0 and Den.FULL / day < 9.0, "a full one lasts about a week (%.1f days)" % (Den.FULL / day))
	place("den_tv", Vector3(-5.0, 0.7, -2.0), PI)
	await wait(1.5)
	check(den.runs("den_tv") and den._here.den_tv.freeze, "the television stands and runs")
	var drain := den.draws()
	den.on.den_tv = false
	den.on.lamp = false
	check(den.draws() < drain * 0.01, "what is off uses nothing")
	den.on.lamp = true
	var h := pl.hands[1]
	to(h, Kitchen.HOME + Den.CORD)
	h.forced_grip = true
	await wait(0.2)
	check(not den.on.lamp and den.lamp.light_energy < 0.5, "you pull a string and it is dark")
	h.forced_grip = false
	to(h, Kitchen.HOME + Vector3(-3, 1, 0))
	await wait(0.2)
	to(h, den._here.den_tv.to_global(DenGear.SWITCH.den_tv))
	await wait(0.2)
	check(den.on.den_tv, "a finger on its button switches the television on")
	den.on.lamp = true
	cell.uses = 61
	den._spent = 0.0
	await wait(12.0)
	check(cell.uses < 61 and den._weak >= 0.0 and told("almost empty"), "near the end it warns you (%d left)" % cell.uses)
	cell.uses = 1
	den._spent = Den.FULL / 1000.0 - 1.0
	await wait(1.0)
	check(not den.powered() and told("Dark"), "then it is dark")
	cell.uses = 500
	var before := cell.uses
	den.slept(Needs.DAY * 0.3)
	check(cell.uses < before, "what you leave on in the night costs you")
	pl.global_position = Kitchen.HOME + Den.CRADLE + Vector3(0.9, 0.05, -0.4)
	to(h, cell.global_position + Vector3(0, 0.1, -0.5))
	h.forced_grip = true
	await wait(0.2)
	check(den.cell == null, "you can take it out again")
	pl.hands[1].let_go()


func _screen() -> void:
	await fresh(home())
	await furnish()
	check(den.channels().size() == 9, "nine channels: a game, the computer, three shows, four cameras")
	pl.put(Kitchen.HOME + Vector3(-5.0, 0.05, 0.4), 0.0)
	pl.camera.global_basis = Basis.looking_at(Vector3(0, -0.4, -1))
	den.channel = 2
	den.change(0)
	await wait(1.0)
	check(den._screen.get_shader_parameter("power") > 0.9, "the picture is on")
	pl.mind.level = 50.0
	var was: float = pl.mind.level
	den.calm(5.0)
	check(pl.mind.level > was, "it does your mind good")
	den.channel = 6
	await wait(1.5)
	check(den._film.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "the cameras take one picture at a time")
	den.channel = 1
	den.change(0)
	await wait(0.5)
	check(den.now()[0] == "computer" and den.desktop.letters_in.size() >= 1 or den._mail().size() >= 2, "the computer has her mail")
	check(den._mail().any(func(m: Array) -> bool: return "decorations" in m[1]), "where she misses three of her things")
	den.on.den_computer = false
	check(den.channels().size() == 8, "without the computer there is no channel for it")
	check(den.kitchen_hidden() if den.has_method("kitchen_hidden") else game.kitchen.filming == -1, "no room is left open for the camera")


func _games() -> void:
	await fresh(home())
	await furnish()
	pl.put(Kitchen.HOME + Vector3(-5.0, 0.05, 0.4), 0.0)
	den.channel = 0
	den.change(0)
	await wait(0.3)
	var pad: Item = null
	for i: Item in get_nodes_in_group("items"):
		if i.kind == "den_pad" and not i.is_queued_for_deletion():
			pad = i
	check(pad != null, "the controller came with the console")
	pad.grab(pl.hands[1])
	pl.hands[1].item = pad
	pl.hands[1].forced_grip = true
	await wait(0.3)
	check(den.playing and pl.playing, "with it in your hands you play")
	var beads := den.printer.beads
	var g := den.games
	for which in [DenGames.DRIFT, DenGames.DUST, DenGames.CURTAIN]:
		g.open(which)
		var n := 0
		while g.done == 0.0 and n < 72 * 400:
			g.step(1.0 / 72.0, Vector2.ZERO, n % 80 == 0)
			n += 1
		check(g.done > 0.0, "%s ends when you only press the button (after %.0f s)" % [DenGames.NAMES[which], n / 72.0])
		check(pl.health.hp[0] > 0 and not game.testing, "and nothing bad happens")
	for which in [DenGames.DRIFT, DenGames.DUST, DenGames.CURTAIN]:
		var far := 0
		for turn in 6:
			g.open(which)
			var n := 0
			while g.done == 0.0 and n < 72 * 400:
				var move: Array = _bot(which, g)
				g.step(1.0 / 72.0, move[0], move[1])
				n += 1
			far = maxi(far, g.score)
			if g._won:
				break
		check(far > 0, "%s can be played: %d points, %s" % [DenGames.NAMES[which], far, "won" if g._won else "not won"])
	check(den.printer.beads >= beads, "a win pays a bead")
	pl.hands[1].forced_grip = false
	pl.hands[1].let_go()
	await wait(0.3)
	check(not den.playing, "put it down and you can walk again")


func _bot(which: int, g: DenGames) -> Array:
	var s := g.state
	match which:
		DenGames.DRIFT: return [Vector2(clampf(-float(s.get("x", 0.0)) * 2.0 + float(s.get("bend", 0.0)), -1, 1), 0), int(g._t * 72) % 40 == 0]
		DenGames.DUST: return [Vector2.from_angle(g._t * 0.9), int(g._t * 72) % 30 == 0]
	return [Vector2(sin(g._t * 1.3), -1), int(g._t * 72) % 26 == 0]


func _print() -> void:
	await fresh(home())
	await furnish()
	var p := place("den_printer", Vector3(-6.4, 0.6, -1.0), PI / 2.0)
	await wait(1.5)
	check(den.printer.works() and den.printer.visible and not p._visual.visible, "the printer stands and works")
	var shard: Item = game._add_item("shard", den.printer.to_global(Workshop.SPOT + Workshop.HOPPER))
	await wait(0.3)
	check(den.printer.plastic == 1 and (not is_instance_valid(shard) or shard.is_queued_for_deletion()), "it eats plastic")
	game._add_item("bead", den._here.den_computer.global_position + Vector3(0.3, 0.2, 0.3))
	await wait(0.3)
	check(den.printer.beads == 1, "the computer takes beads")
	den.printer.order("bandage" if Item.KINDS.has("bandage") else "rope", 6.0, 1, 1)
	den.printer.job.jam = -1.0
	heard = 0.0
	await wait(3.0)
	check(den.printer.printing() and heard > 0.1, "it prints, and it is loud")
	var left: float = den.printer.job.left
	den.cell.uses = 0
	await wait(2.0)
	check(not den.printer.printing() and absf(den.printer.job.left - left) < 0.1, "without current it waits")
	den.cell.uses = 900
	await wait(6.0)
	check(den.printer.job.is_empty() and den.printer.made.size() == 1, "and goes on afterwards")


func _save() -> void:
	await fresh(home())
	await furnish()
	place("den_printer", Vector3(-6.4, 0.6, -1.0), PI / 2.0)
	await wait(1.5)
	den.cell.uses = 640
	den.on.lamp = false
	den.records[1] = 77
	den.printer.beads = 4
	den.printer.order("rope" if Item.KINDS.has("rope") else "bandage", 300.0, 0, 0)
	heists.empty = {"clock": 1}
	game._save_run()
	var at: Vector3 = den._here.den_tv.global_position
	game.to_menu()
	await wait(0.2)
	game.resume()
	game.friend.enabled = false
	await wait(1.5)
	check(den.powered() and den.cell.uses in [639, 640], "the battery is still in (%s)" % [den.cell.uses if den.cell != null else "none"])
	check(den._here.has("den_tv") and den._here.den_tv.global_position.distance_to(at) < 0.1 and den.runs("den_tv"), "the television stands where it stood")
	check(absf(angle_difference(den._here.den_tv.global_rotation.y, PI)) < 0.1, "and faces the same way")
	check(not den.on.lamp and den.records[1] == 77 and den.printer.beads == 4, "switches, records and beads are kept")
	check(den.printer.job.get("left", 0.0) > 200.0, "and what was printing")
	check(heists.empty.has("clock") and heists.missing(game) == 4, "she still misses all four")
	for kind: String in Heists.ORIGINS:
		var n := 0
		for i: Item in get_nodes_in_group("items"):
			n += int(i.kind == kind and not i.is_queued_for_deletion())
		check(n == 1, "there is one %s" % kind)
	await fresh(home())
	game._save_run()
	var f := ConfigFile.new()
	f.load(game.SAVE)
	f.erase_section_key("run", "den")
	f.erase_section_key("run", "heists")
	f.set_value("run", "things", [["thread", Kitchen.HOME, 0, 0, 0]])
	f.save(game.SAVE)
	game.to_menu()
	game.resume()
	game.friend.enabled = false
	await wait(0.5)
	check(heists.item("den_tv") != null and heists.item("den_printer") != null and heists.missing(game) == 0, "an older save gets them too")


func _console() -> void:
	var bowl := Hall.BOWL * Kitchen.K
	var stand := bowl + Vector3(4.0 * Kitchen.K, 0.1, 0)
	await fresh(stand)
	check(heists.keys_there() and heists._charm.visible, "the console hangs on her keys")
	pl.global_position = heists._hook() + Vector3(0.9, -1.2, 0)
	var ring := pl.hands[0]
	var hand := pl.hands[1]
	ring.forced_grip = true
	hand.forced_grip = true
	var t := 0.0
	while not heists.loose.den_console and t < 12.0:
		to(ring, heists._ring())
		to(hand, heists._charm.global_position + Vector3(0, 0.03 * sin(t * 6.0), 0))
		t += 1.0 / 72.0
		await physics_frame
	check(heists.loose.den_console and hand.item != null and hand.item.kind == "den_console", "steady and slow, it comes off (%.1f s)" % t)
	check(not told("JINGLE"), "without a sound")
	await fresh(stand)
	pl.global_position = heists._hook() + Vector3(0.9, -1.2, 0)
	hand.forced_grip = true
	t = 0.0
	while not told("JINGLE") and t < 6.0:
		to(hand, heists._charm.global_position + Vector3(0, 0.12 * sin(t * 14.0), 0))
		t += 1.0 / 72.0
		await physics_frame
	check(told("JINGLE") and not heists.loose.den_console, "ripped off with one hand, she hears it")
	hand.forced_grip = false


func _tie(thing: Item) -> Item:
	var h := pl.hands[1]
	h.forced_grip = false
	to(h, pl.head() + Vector3(0, 1.5, 0))
	await wait(0.1)
	var reel := hold("thread")
	await wait(0.1)
	to(h, thing.global_position + (pl.head() - thing.global_position).normalized() * 0.3)
	for i in 40:
		if thing.gap_to(h.global_position) < 0.2:
			break
		to(h, h.global_position.move_toward(thing.global_position, 0.05))
	await wait(0.1)
	h.forced_trigger = 1.0
	await wait(0.15)
	h.forced_trigger = 0.0
	await wait(0.1)
	check(heists.tow.to == thing and heists.tow.reel == reel, "a pull of the trigger ties the thread to %s" % thing.kind)
	return reel


func _tv() -> void:
	var k := Kitchen.K
	await fresh((Heists.TV_AT + Vector3(5.0, 0, 0)) * k + Vector3(0, 0.1, 0))
	await wait(0.5)
	check(absf(pl.global_position.y - Heists.SHELF * k) < 0.2, "you can stand on the shelf")
	var tv := heists.item("den_tv")
	check(tv.freeze and not heists.loose.den_tv, "the television stands on it")
	pl.global_position = tv.global_position + Vector3(1.6, -0.6, 0)
	await _tie(tv)
	pl.hands[1].position = Vector3(0.3, 1.0, -0.3)
	var from := tv.global_position
	await walk(pl.global_position, Vector3(92.0, 0, 90.0) * k, 1.4)
	await wait(0.5)
	check(tv.global_position.x > from.x + 6.0 and heists.loose.den_tv, "it comes along (%.1f m)" % (tv.global_position.x - from.x))
	check(absf(tv.global_position.y - from.y) < 0.4, "and stays on the shelf")
	# With the reel on your belt you carry it over the edge, and let it down on the thread.
	var reel := heists.tow.reel
	pl.hands[1].forced_grip = false
	await wait(0.05)
	pl.global_position = Vector3(92.5, Heists.SHELF, 88.95) * k + Vector3(0, 0.05, 0)
	tv.global_position = pl.global_position + Vector3(0, 0.7, -0.8)
	tv.linear_velocity = Vector3.ZERO
	await wait(0.05)
	pl.carry.put(reel, pl.carry.slots[0])
	await wait(0.05)
	for h in pl.hands:
		to(h, tv.global_position + Vector3(0.6 * (h.index * 2 - 1), 0, 0))
		h.forced_grip = true
	await wait(0.03)
	await wait(0.3)
	check(tv.lifted() and heists.tow.to == tv, "two hands lift it, still tied to the reel on your belt")
	for i in 64:
		for h in pl.hands:
			to(h, h.global_position + Vector3(0, 0, -0.025))
		await physics_frame
	for h in pl.hands:
		h.forced_grip = false
	await wait(1.5)
	var y := tv.global_position.y
	check(tv.global_position.y > Heists.SHELF * k - 4.0 and pl.global_position.y > Heists.SHELF * k - 1.0, "let go, it hangs on the thread (%.1f m under you)" % (pl.global_position.y - tv.global_position.y))
	await wait(1.0)
	check(absf(tv.global_position.y - y) < 0.3, "and stays there (%.2f m)" % (tv.global_position.y - y))
	to(pl.hands[1], pl.carry.slots[0].global_position)
	await wait(0.05)
	pl.hands[1].forced_grip = true
	await wait(0.1)
	check(pl.hands[1].item == reel, "you take the reel off your belt")
	to(pl.hands[1], pl.global_position + Vector3(0, 1.2, -0.4))
	await wait(0.2)
	pl.hands[1].forced_trigger = 1.0
	await wait(3.0)
	check(y - tv.global_position.y > 4.0 and not told("CRASH"), "the trigger lets it down (%.1f m)" % (y - tv.global_position.y))
	for i in 25:
		if tv.global_position.y < 0.7 * k:
			break
		await wait(1.0)
	await wait(1.0)
	check(tv.global_position.y < 12.0 * k and not told("CRASH"), "to the sofa or the floor, softly (%.1f units up)" % (tv.global_position.y / k))
	pl.hands[1].forced_trigger = 0.0
	await wait(0.5)
	pl.hands[1].let_go()
	pl.hands[1].forced_grip = false
	tv.global_position = Vector3(92.5, 12, 70) * k
	heists.tow.clear()
	await wait(4.0)
	check(told("CRASH"), "let go, it falls, and she hears it")
	tv.found = true
	await wait(8.0)
	tv = heists.item("den_tv")
	check(not heists.loose.den_tv and tv.global_position.distance_to(from) < 0.3 and tv.freeze, "she puts it back where it belongs")


func _computer() -> void:
	var k := Kitchen.K
	await fresh(Heists.TOWER_AT * k + Vector3(-1.4, 0.1, -0.6))
	var pc := heists.item("den_computer")
	var h := pl.hands[1]
	h.forced_grip = true
	var back := pc.to_global(Vector3(0, -0.12, 0.36))
	var t := 0.0
	while not heists.loose.den_computer and t < 15.0:
		to(h, back + Vector3(0, 0.05 * sin(t * 8.0), 0))
		t += 1.0 / 72.0
		await physics_frame
	check(heists.loose.den_computer and t > 3.0, "slowly the plug comes out (%.1f s)" % t)
	check(heard < 0.3, "quietly (%.2f)" % heard)
	h.forced_grip = false
	await wait(0.1)
	pl.global_position = pc.global_position + Vector3(-1.2, -0.3, 0)
	await _tie(pc)
	to(h, pl.global_position + Vector3(0.2, 1.1, 0))
	var from := pc.global_position
	await walk(pl.global_position, pl.global_position + Vector3(-3.5, 0, 0), 1.2)
	check(pc.global_position.distance_to(from) > 1.5, "and it comes along (%.1f m)" % pc.global_position.distance_to(from))
	h.let_go()


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


## In both arms: as fast as you walk, and you can run with it, at a price.
func _hugged() -> void:
	for kind: String in ["den_computer", "computer"]:
		await fresh(Vector3(-20, 0.05, 25) * Kitchen.K)
		var pc := game._add_item(kind, pl.global_position + Vector3(0, 0.5, -0.5)) as Item
		pl.rotation.y = 0.0
		for h in pl.hands:
			h.forced_grip = true
			h.gripping = true
			h.item = pc
			pc.grab(h)
			h.global_position = pl.head() + pl.facing() * 0.4 + pl.facing().cross(Vector3.UP) * (-0.24 + 0.48 * h.index) - Vector3(0, 0.4, 0)
		await wait(0.2)
		check(pc.lifted() and pl.hauling(), "%s: you have it in both arms" % kind)
		var half := pc._size / 2.0
		var near := pc.to_local(pl.camera.global_position)
		check(absf(near.x) > half.x + 0.15, "%s: right in front of you, not in your face (%.2f)" % [kind, absf(near.x) - half.x])
		var hid := 0
		for x in 9:
			for y in 9:
				var ray := pl.camera.global_basis * Vector3(tan(deg_to_rad(-40.0 + 10.0 * x)), tan(deg_to_rad(-40.0 + 10.0 * y)), -1.0)
				hid += int(AABB(-half, pc._size).intersects_ray(near, pc.global_basis.inverse() * ray) != null)
		print("%s hides %d of 81" % [kind, hid])
		check(hid > (40 if kind == "den_computer" else 16), "%s: it takes up most of your view (%d of 81)" % [kind, hid])
		pl.health.stamina = 100.0
		pl.flat = true
		_key(KEY_W, true)
		var from := pl.global_position
		await wait(1.0)
		check(pl.global_position.distance_to(from) > Player.WALK * 0.85, "%s: at walking speed (%.1f m)" % [kind, pl.global_position.distance_to(from)])
		check(pl.health.stamina > 99.0, "%s: without getting tired" % kind)
		_key(KEY_SHIFT, true)
		heard = 0.0
		from = pl.global_position
		await wait(1.0)
		var spent: float = 100.0 - pl.health.stamina
		check(pl.global_position.distance_to(from) > Player.SPRINT * 0.8, "%s: running works (%.1f m)" % [kind, pl.global_position.distance_to(from)])
		check(spent > 30.0 and heard > 0.7, "%s: it costs a lot and is loud (%.0f, %.2f)" % [kind, spent, heard])
		_key(KEY_W, false)
		_key(KEY_SHIFT, false)
		for h in pl.hands:
			h.forced_grip = false
		await wait(0.3)


func _boot() -> void:
	var line := heists._line
	await fresh(line[0] + Vector3(0, 0.1, -1.5))
	check(not heists.in_boot(pl.global_position), "in front of the boot is not inside")
	pl.global_position = line[3]
	await wait(0.2)
	check(heists.in_boot(pl.global_position), "round the heel you are in it")
	check(game.kitchen.smell_at(pl.head()).strength > 0.6, "and it reeks (%.2f)" % game.kitchen.smell_at(pl.head()).strength)
	check(told("old boot") or game._hint.text != "", "you are told what it is")
	check(game.around_you() == "boot", "and it sounds like a boot")
	var it := heists.item("den_printer")
	check(not it.touched and it.global_position.distance_to(line[line.size() - 1]) < 1.6 * Kitchen.K, "the printer is in the toe")
	pl.prone = true
	pl.global_position = it.global_position + (line[4] - it.global_position).normalized() * 1.2 * Vector3(1, 0, 1)
	pl.global_position.y = 0.05
	var walked := pl.global_position
	await wait(0.5)
	check(pl.global_position.distance_to(walked) < 0.6, "there is room for you next to it")
	await _tie(it)
	# Out in one go, on the thread. In the game you come back several times.
	pl.global_position = line[0] + Vector3(0, 0.1, -2.6)
	pl.prone = false
	heists.tow.long = 1.3
	to(pl.hands[1], pl.global_position + Vector3(0, 1.0, 0.2))
	var t := 0.0
	while not heists.loose.den_printer and t < 60.0:
		t += 1.0 / 72.0
		await physics_frame
	check(heists.loose.den_printer and t > 15.0, "it takes a while to come out (%.0f s)" % t)
	await wait(1.0)
	check(it.global_position.y > 0.2 and it.global_position.distance_to(line[0]) < 3.0, "and stands in front of the boot")
	var at := it.global_position
	await walk(pl.global_position, pl.global_position + Vector3(8.0, 0, 0), 2.0)
	var slow := it.global_position.distance_to(at)
	check(slow > 3.5, "on the thread it keeps up with you (%.1f m)" % slow)
	pl.hands[1].let_go()
	await fresh(line[3])
	var her: Friend = game.friend
	var trick: Trick = her.tricks.filter(func(x: Trick) -> bool: return x.id == "old boot")[0]
	check(trick.appeal(her) > 0.0, "one day she wants it out")
	var hp: float = 0.0
	for p in pl.health.hp:
		hp += p
	heists.shake_boot()
	var after: float = 0.0
	for p in pl.health.hp:
		after += p
	check(after < hp and not pl.health.dead, "and shakes it with you inside (%.0f points)" % (hp - after))


func _battery() -> void:
	var k := Kitchen.K
	await fresh(Vector3(-10, 0.02, 4) * k)
	var cell: Item = heists._cell(Vector3(-10, 0.1, 2) * k, 1.0, PI / 2.0)
	await wait(0.5)
	heard = 0.0
	cell.linear_velocity = Vector3(0, 0, -3.0)
	var from := cell.global_position
	await wait(1.5)
	check(from.distance_to(cell.global_position) > 1.0, "a push and it rolls (%.1f m)" % from.distance_to(cell.global_position))
	check(heard > 0.25, "and on tiles she can hear it (%.2f)" % heard)
	var loud: Array = []
	for at: Vector3 in [Vector3(-10, 0, 0), Vector3(23, 0, 60), Vector3(-10, 0, 60)]:
		loud.append(Heists._loud(at * k))
	check(loud[0] > loud[1] and loud[1] > loud[2], "wood is quieter, and carpet the quietest")
	var legs: float = pl.health.hp[BodyHealth.LEGS[0]] + pl.health.hp[BodyHealth.LEGS[1]]
	pl.put(Vector3(-10, 0.02, 4) * k, 0.0)
	cell.global_position = pl.global_position + Vector3(0, 0.3, -1.2)
	cell.global_basis = Basis(Vector3.UP, PI / 2.0)
	for i in 60:
		cell.linear_velocity = Vector3(0, minf(cell.linear_velocity.y, 0.0), 2.5)
		await physics_frame
	check(pl.health.hp[BodyHealth.LEGS[0]] + pl.health.hp[BodyHealth.LEGS[1]] < legs, "over your foot it hurts")
	for what: String in Heists.CELLS:
		var at: Vector3 = Heists.CELLS[what].at * k
		await fresh(at + Vector3(0.6, -0.8, 0.6))
		game.kitchen.living._on_table.visible = true
		var h := pl.hands[1]
		h.forced_grip = true
		var n := get_nodes_in_group("items").filter(func(i: Item) -> bool: return i.kind == "battery").size()
		var t := 0.0
		while not heists.empty.has(what) and t < 12.0:
			pl.global_position = at + Vector3(0.6, -0.8, 0.6)
			to(h, at + Vector3(0, 0.15 * sin(t * 7.0), 0))
			t += 1.0 / 72.0
			await physics_frame
		h.forced_grip = false
		check(heists.empty.has(what) and get_nodes_in_group("items").filter(func(i: Item) -> bool: return i.kind == "battery").size() == n + 1, "%s gives up its battery (%.1f s)" % [what, t])
	await fresh(home())
	var junk: Array = get_nodes_in_group("items").filter(func(i: Item) -> bool: return i.kind == "battery" and not i.is_queued_for_deletion())
	check(junk.size() == 3 and junk.any(func(i: Item) -> bool: return i.uses == 0) and junk.any(func(i: Item) -> bool: return i.uses >= 800), "three lie about, one good and one dead")
	await wait(2.0)
	check(junk.all(func(i: Item) -> bool: return i.global_position.y > 14.0 * k), "and stay on her dressing table")
	heists.empty = {"clock": 1}
	game.day = 3
	heists.morning()
	check(heists.empty.is_empty(), "two days later she has bought new ones")


func _way() -> void:
	var k := Kitchen.K
	await fresh(Vector3(82.8, Living.CUSHION + 0.1, 86.4) * k)
	await wait(0.3)
	check(absf(pl.global_position.y - Living.CUSHION * k) < 1.2, "you stand on the sofa")
	await climb(Vector3(82.8, 0, 87.02) * k, func() -> bool: return pl.global_position.y > 17.2 * k)
	check(pl.global_position.y > 17.0 * k, "the throw takes you up to the top of the cushions (%.1f)" % (pl.global_position.y / k))
	await walk(pl.global_position, Vector3(86.0, 0, 87.75) * k, 3.0)
	check(pl.global_position.y > 17.0 * k, "you can walk along there")
	await climb(Vector3(86.0, 0, 88.08) * k, func() -> bool: return pl.global_position.y > (Heists.SHELF - 0.3) * k)
	check(pl.global_position.y > (Heists.SHELF - 0.4) * k, "and the ivy to the shelf (%.1f)" % (pl.global_position.y / k))
	await walk(pl.global_position, Vector3(79.2, 0, 89.8) * k, 3.0)
	check(absf(pl.global_position.y - Heists.SHELF * k) < 0.4 and pl.global_position.distance_to(heists.item("den_tv").global_position) < 5.0, "where the television stands")
	# The smallest and the largest you can be: nothing is out of place.
	for kind: String in Heists.ORIGINS:
		if kind != "den_console":
			var i := heists.item(kind)
			check(i.freeze and i.global_position.is_equal_approx(heists._origin(kind).origin), "%s stays where it belongs" % kind)


func _home() -> void:
	var k := Kitchen.K
	# Through the door of the living room, across the kitchen and into the mouse hole.
	var door: SwingDoor = game.kitchen.living.door
	for kind: String in ["den_tv", "den_computer", "den_printer", "battery"]:
		await fresh(Vector3(-32, 0.02, 15) * k)
		var i: Item = place(kind, Vector3.ZERO) if kind != "battery" else game._add_item("battery", Vector3.ZERO)
		i.global_position = Vector3(-31.2, 0.3, 15) * k
		i.rotation.y = PI / 2.0
		await wait(0.4)
		await _tie(i)
		to(pl.hands[1], pl.global_position + Vector3(-0.2, 1.0, 0.3))
		await walk(pl.global_position, Kitchen.HOME + Vector3(-3.6, 0, 0.3), 1.6)
		await wait(2.0)
		check(Kitchen.in_hole(i.global_position, 0.0) and pl.global_position.distance_to(Kitchen.HOME) < 5.0, "%s comes home on its thread (%.1f m from the middle)" % [kind, i.global_position.distance_to(Kitchen.HOME)])
		if kind == "battery":
			check(heists.tow.to == i, "still tied")
	var frame: Vector3 = door.global_position
	var tv := heists.item("den_tv")
	check(tv.get_collision_exceptions().has(door), "a door is no obstacle for them (%s)" % frame)


# --- The room -------------------------------------------------------------

func things(kind: String) -> Array:
	return get_nodes_in_group("items").filter(func(i: Item) -> bool: return i.kind == kind and not i.is_queued_for_deletion())


## Moves the hand so that the end of what it holds is at `at`, in metres of the mouse hole.
func point(h: Hand, at: Vector3) -> void:
	h.global_position += Kitchen.HOME + at - DenThings.tip(h.item.kind, h)


## Into an empty hand, wherever that is.
func take(kind: String, hand := 1) -> Item:
	var h := pl.hands[hand]
	var at := h.position
	h.global_position = Kitchen.HOME + Vector3(0, 2.4, 0)
	h.forced_grip = true
	await wait(0.05)
	if h.item != null:
		h.drop(Vector3.ZERO)
	var item: Item = game._add_item(kind, h.global_position, 1)
	item.grab(h)
	h.item = item
	h.position = at
	await wait(0.05)
	return item


## Moves you without emptying your hands.
func stand(pos: Vector3, _yaw := 0.0) -> void:
	pl.global_position = pos
	pl.velocity = Vector3.ZERO


func look_at_wall(h: Hand, way: Vector3) -> void:
	h.global_basis = Basis.looking_at(way)


func squeeze(h: Hand) -> void:
	h.forced_trigger = 1.0
	await wait(0.06)
	h.forced_trigger = 0.0
	await wait(0.06)


func let_go(h: Hand) -> void:
	h.forced_grip = false
	if h.item != null:
		h.drop(Vector3.ZERO)
	await wait(0.1)


func _clean() -> void:
	await fresh(home())
	var d := den.decor
	var h := pl.hands[1]
	check(d.dirt.clean() == 0.0 and things("nest_broom").size() == 1 and things("nest_rug").size() == 1, "it starts dirty, with a broom")
	for f: Array in DenDecor.FOUND:
		check(things(f[0]).size() >= 1, "%s is somewhere in the house" % f[0])
	await wait(2.0)
	for f: Array in DenDecor.FOUND:
		var at: Vector3 = f[1] * Kitchen.K
		var near := things(f[0]).filter(func(i: Item) -> bool: return Vector2(i.global_position.x - at.x, i.global_position.z - at.z).length() < 0.6 and absf(i.global_position.y) < 0.6)
		check(near.size() == 1, "%s lies on the floor where it should (%s)" % [f[0], things(f[0]).map(func(i: Item) -> Vector3: return i.global_position / Kitchen.K)])
	await take("nest_broom")
	var swept := 0
	for p: Dictionary in d.dirt.pieces:
		if p.what != DenDirt.SWEEP or swept > 11:
			continue
		swept += 1
		stand(Kitchen.HOME + Vector3(p.at.x + 0.8, 0.05, 0), 0.0)
		for n in 40:
			point(h, p.at + Vector3(sin(n * 0.7) * 0.15, 0.06, 0))
			await physics_frame
		check(p.left <= 0.0, "sweeping takes piece %d away" % swept)
	var web: Dictionary = d.dirt.pieces.filter(func(p: Dictionary) -> bool: return p.what == DenDirt.WEB)[0]
	for n in 40:
		point(h, web.at + Vector3(0, sin(n * 0.7) * 0.15, 0))
		await physics_frame
	check(web.left <= 0.0, "the broom pulls cobwebs down")
	await let_go(h)
	var pad := await take("nest_cotton")
	var stain: Dictionary = d.dirt.pieces.filter(func(p: Dictionary) -> bool: return p.what == DenDirt.WIPE)[2]
	stand(Kitchen.HOME + Vector3(stain.at.x + 0.6, 0.05, 0), 0.0)
	for n in 40:
		point(h, stain.at + Vector3(sin(n * 0.7) * 0.2, 0.02, 0))
		await physics_frame
	check(stain.left == 1.0 and told("Dry cotton"), "dry cotton wipes nothing")
	var water: Item = game._add_item("water", pad.global_position)
	await wait(0.1)
	check(pad.uses == DenDecor.WET and not is_instance_valid(water), "it soaks up a bead of water")
	for n in 40:
		point(h, stain.at + Vector3(sin(n * 0.7) * 0.2, 0.02, 0))
		await physics_frame
	check(stain.left <= 0.0 and pad.uses < DenDecor.WET, "wet cotton wipes the stain (%d left in it)" % pad.uses)
	await let_go(h)
	var sheet: Dictionary = d.dirt.pieces.filter(func(p: Dictionary) -> bool: return p.what == DenDirt.TEAR)[2]
	stand(Kitchen.HOME + Vector3(-7.2, 0.05, 0), 0.0)
	h.forced_grip = true
	for n in 30:
		h.global_position = Kitchen.HOME + sheet.at + Vector3(0.05 + n * 0.02, -n * 0.02, 0)
		await physics_frame
	h.forced_grip = false
	check(sheet.left <= 0.0, "newspaper comes off with your hands")
	var share := d.dirt.clean()
	game._save_run()
	game.to_menu()
	game.resume()
	game.friend.enabled = false
	await wait(0.3)
	check(absf(d.dirt.clean() - share) < 0.02 and share > 0.1, "what is clean stays clean (%.2f)" % share)
	check(things("nest_broom").size() == 2, "nothing is laid out twice (%d brooms, one of them mine)" % things("nest_broom").size())


func _place() -> void:
	await fresh(home())
	var d := den.decor
	# Each thing from the house becomes furniture, stands and can carry you.
	for f: Array in [["nest_matchbox", "nest_bed"], ["nest_ruler", "nest_desk"], ["nest_earbud", "nest_speaker"], ["kit_chair", "nest_chair"], ["kit_shelf", "nest_shelf"], ["kit_sign", "nest_sign"], ["kit_fairy", "nest_fairy"], ["nest_cloth", "nest_curtain"]]:
		var i: Item = game._add_item(f[0], Kitchen.HOME + Vector3(-3.0, 0.8, 0.9))
		i.rotation.y = 0.7
		await wait(2.0)
		var out := things(f[1])
		check(out.size() == 1 and not is_instance_valid(i), "%s unfolds into %s" % [f[0], f[1]])
		if out.is_empty():
			continue
		var o: Item = out[0]
		await wait(1.0)
		var low := o.global_position.y - o._size.y / 2.0
		if f[1] not in DenThings.HANGS:
			check(o.freeze and absf(low) < 0.08 and absf(angle_difference(o.rotation.y, 0.7)) < 0.15, "it stands as you turned it (%.2f m up, %s)" % [low, o.freeze])
		if f[1] == "nest_bed":
			stand(o.global_position + Vector3(0, 0.6, 0), 0.0)
			await wait(0.8)
			check(absf(pl.global_position.y - (low + o._size.y)) < 0.12, "you can stand on the bed (%.2f)" % pl.global_position.y)
			check(not game.kitchen.home_bed.visible, "the tissue is gone now that you have a bed")
			stand(home(), 0.0)
		o.queue_free()
		await wait(0.3)
	check(game.kitchen.home_bed.visible, "without a bed the tissue is back")
	# Things stand on each other.
	var desk: Item = game._add_item("nest_desk", Kitchen.HOME + Vector3(-4.0, 0.5, -2.0))
	await wait(1.0)
	var tv := place("den_tv", Vector3(-4.0, 1.4, -2.0), PI)
	await wait(1.6)
	check(tv.freeze and tv.global_position.y - tv._size.y / 2.0 > 0.6, "a television on the desk (%.2f m up)" % (tv.global_position.y - tv._size.y / 2.0))
	battery()
	await wait(0.8)
	check(den.runs("den_tv"), "and it runs there")
	var h := pl.hands[1]
	stand(Kitchen.HOME + Vector3(-4.0, 0.05, -0.8), 0.0)
	desk.grab(h)
	h.item = desk
	h.forced_grip = true
	await wait(0.2)
	check(not tv.freeze, "pull at the desk and what stands on it is loose")
	await let_go(h)
	desk.position.x += 2.4
	await wait(1.5)
	check(tv.global_position.y - tv._size.y / 2.0 < 0.2, "take the desk away and it comes down")
	desk.queue_free()
	# Hanging.
	for way: Array in [[Vector3(-4.2, 1.6, -2.0), Vector3.FORWARD, Vector3.BACK], [Vector3(-2.0, 1.5, 2.0), Vector3.BACK, Vector3.FORWARD], [Vector3(-7.5, 1.4, 0.4), Vector3.LEFT, Vector3.RIGHT]]:
		for kind: String in ["nest_shelf", "nest_sign", "nest_photo"]:
			stand(Kitchen.HOME + way[0] * Vector3(1, 0, 1) - way[1] * 0.3 + Vector3(0, 0.05, 0), 0.0)
			var i := await take(kind)
			look_at_wall(h, way[1])
			h.global_position = Kitchen.HOME + way[0]
			await wait(0.15)
			await let_go(h)
			var n: Vector3 = way[2]
			var off := (i.global_position - Kitchen.HOME).dot(n) + (DenRoom.SIDE if n.z != 0.0 else -DenRoom.WEST)
			check(DenDecor.hung(i) and i.freeze and i.global_basis.z.dot(-n) > 0.99 and i.global_basis.y.y > 0.99 and off < i._size.z / 2.0 + 0.2, "%s hangs straight on the wall (%.2f m off it)" % [kind, off])
			if kind == "nest_shelf":
				await wait(0.3)
				var figure: Item = game._add_item("nest_figure", i.global_position + Vector3(0, 0.4, 0))
				await wait(1.5)
				check(figure.freeze and figure.global_position.y > i.global_position.y, "and carries a figure")
				figure.queue_free()
			var at := i.global_transform
			game._save_run()
			i.grab(h)
			h.item = i
			await wait(0.1)
			check(not DenDecor.hung(i), "it comes off again")
			h.drop(Vector3.ZERO)
			i.queue_free()
			if kind == "nest_photo":
				game.to_menu()
				game.resume()
				game.friend.enabled = false
				await wait(0.5)
				var back := things(kind)
				check(back.size() == 1 and back[0].global_transform.is_equal_approx(at) or back.size() == 1 and back[0].global_position.distance_to(at.origin) < 0.02, "after a save it hangs there again")
				for i_: Item in back:
					i_.queue_free()
	var bed: Item = game._add_item("nest_bed", Kitchen.HOME + Vector3(-6.0, 0.4, 0))
	await wait(1.5)
	stand(bed.global_position + Vector3(0, 0.4, 0), 0.0)
	pl.mind.level = 40.0
	d._cosy = 0.0
	d.slept()
	check(absf(pl.mind.level - 64.0) < 0.5, "a real bed is a better night")


func _neon() -> void:
	await fresh(home())
	var d := den.decor
	var h := pl.hands[1]
	battery()
	await wait(1.0)
	# A strip along the wall and around the corner.
	await take("nest_leds")
	stand(Kitchen.HOME + Vector3(-6.0, 0.05, -1.0), 0.0)
	point(h, Vector3(-5.8, 1.8, -2.55))
	h.forced_trigger = 1.0
	await wait(0.1)
	for n in 30:
		point(h, Vector3(-5.8 - n * 0.05, 1.8, -2.55))
		await physics_frame
	h.forced_trigger = 0.0
	await wait(0.1)
	check(d.strips.size() == 1 and absf(d._strip_length() - 1.45) < 0.15, "a strip of light as long as you pull it (%.2f m)" % d._strip_length())
	point(h, Vector3(-7.0, 2.4, -2.55))
	h.forced_trigger = 1.0
	await wait(0.1)
	point(h, Vector3(-7.95, 2.4, -1.8))
	await wait(0.1)
	h.forced_trigger = 0.0
	await wait(0.1)
	check(d.strips.size() == 2 and d.strips[1].size() == 3, "also around a corner")
	point(h, Vector3(-6.4, 1.8, -2.55))
	await squeeze(h)
	check(d.strips.size() == 1, "and off again")
	await let_go(h)
	await wait(0.4)
	check(d.shines() and d.draws() > 0.0, "it uses current")
	# The switch for everything.
	place("den_tv", Vector3(-5.0, 0.7, -2.0), PI)
	await wait(1.5)
	stand(Kitchen.HOME + Vector3(1.6, 0.05, 1.6), 0.0)
	h.global_position = Kitchen.HOME + DenDecor.SWITCH - h.fingers().x * 0.05
	await wait(0.1)
	check(not d.neon and not den.on.lamp and not den.on.den_tv and den.draws() < 0.01, "one switch turns every light off")
	h.global_position += Vector3(-0.8, 0, -0.8)
	await wait(0.3)
	h.global_position = Kitchen.HOME + DenDecor.SWITCH - h.fingers().x * 0.05
	await wait(0.1)
	check(d.neon and den.on.lamp and den.on.den_tv, "and on again")
	h.global_position = Kitchen.HOME + DenDecor.KNOB - h.fingers().x * 0.05
	await wait(0.1)
	check(d.tint == 1, "the knob changes the colour")
	# Glow sticks and paint.
	await take("nest_glow")
	stand(Kitchen.HOME + Vector3(-6.0, 0.05, 1.0), 0.0)
	look_at_wall(h, Vector3.BACK)
	for n in 40:
		point(h, Vector3(-6.0 + n * 0.02, 1.5 + sin(n * 0.3) * 0.2, 2.57))
		await physics_frame
	point(h, Vector3(-6.0, 1.5, 1.6))
	await wait(0.1)
	check(d.lines.size() == 1 and d.lines[0].points.size() > 10, "you can draw on the wall")
	var was := h.item.look
	await squeeze(h)
	check(h.item.look != was, "the trigger changes its colour")
	await let_go(h)
	var pad := await take("nest_cotton")
	pad.uses = DenDecor.WET
	for n in 40:
		point(h, Vector3(-6.0 + n * 0.02, 1.5 + sin(n * 0.3) * 0.2, 2.57))
		await physics_frame
	check(d.lines.is_empty(), "wet cotton wipes it off")
	await let_go(h)
	var brush := await take("nest_polish")
	var old := d._colour_of("walls")
	for n in 150:
		point(h, Vector3(-6.0 + sin(n * 0.2) * 0.4, 1.5, 2.57))
		await physics_frame
	check(d.paint.walls.tint == DenThings.color(brush.look).to_html(false) and not d._colour_of("walls").is_equal_approx(old), "nail polish paints the walls")
	await let_go(h)
	# Words on the sign.
	var sign_: Item = game._add_item("nest_sign", Kitchen.HOME + Vector3(-3.0, 1.8, -2.3))
	d._hang(sign_)
	await wait(0.5)
	d.words = "GAMER"
	await wait(0.1)
	var face := sign_._visual.get_child(0).get_node("LampWords") as MeshInstance3D
	check((face.mesh as TextMesh).text == "GAMER", "the sign says what you want")
	game._save_run()
	game.to_menu()
	game.resume()
	game.friend.enabled = false
	await wait(0.8)
	check(d.words == "GAMER" and d.strips.size() == 1 and d.tint == 1 and d.paint.has("walls") and d.shines(), "all of it is saved")
	check(d.cosy() > 0.1, "it is cosier (%.2f)" % d.cosy())
	# At rest in there, your mind heals.
	d._cosy = 1.0
	pl.mind.level = 50.0
	var before := pl.mind.level
	stand(home(), 0.0)
	await wait(4.0)
	check(pl.mind.level > before + 0.5, "a home heals your mind (%.1f)" % (pl.mind.level - before))


func _photo() -> void:
	await fresh(home())
	var d := den.decor
	var ph := d.photo
	var h := pl.hands[1]
	# Put together by hand.
	for s: Array in [["cam_body", "cam_lens", "cam_flash", "nest_polaroid"], ["pho_body", "pho_roller", "pho_ink", "nest_photo_printer"]]:
		var body: Item = game._add_item(s[0], Kitchen.HOME + Vector3(-5.0, 0.4, 0))
		await wait(1.0)
		for part: String in [s[1], s[2]]:
			h.global_position = Kitchen.HOME + Vector3(-2.0, 1.5, 0)
			await take(part)
			await wait(0.05)
			h.global_position = body.to_global(DenPhoto.PLACES[part])
			await wait(1.0)
		h.forced_grip = false
		check(things(s[3]).size() == 1 and things(s[0]).is_empty(), "two parts make a %s" % s[3])
		await wait(1.0)
	var cam: Item = things("nest_polaroid")[0]
	cam.queue_free()
	cam = await take("nest_polaroid")
	cam.uses = 1
	await squeeze(h)
	check(Photos.count() == 0 and told("out of paper"), "without paper it only clicks")
	var paper := await take("nest_paper", 0)
	await wait(0.6)
	pl.hands[0].global_position = cam.global_position
	await wait(0.2)
	pl.hands[0].forced_grip = false
	check(cam.uses == 9 and (not is_instance_valid(paper) or paper.uses < 9), "paper goes in (%d)" % cam.uses)
	pl.hands[0].drop(Vector3.ZERO)
	pl.hands[0].global_position = Kitchen.HOME + Vector3(-1.0, 1.5, 0)
	if is_instance_valid(paper):
		paper.queue_free()
	await squeeze(h)
	await wait(1.2)
	var out := things("nest_instant")
	check(Photos.count() == 1 and out.size() == 1 and cam.uses == 8, "a picture comes out (%d, %d, %d, %s)" % [Photos.count(), out.size(), cam.uses, h.item])
	var print_: Item = out[0]
	check(ph._developing.has(print_) and ph._developing[print_] < 0.2, "blank at first")
	print_.grab(pl.hands[0])
	pl.hands[0].item = print_
	pl.hands[0].forced_grip = true
	await wait(DenPhoto.DEVELOPS + 1.0)
	check(not ph._developing.has(print_), "then it develops")
	await let_go(pl.hands[0])
	await let_go(h)
	# The phone takes pictures too.
	var phone := await take("smartphone")
	await wait(0.2)
	var glass: Smartphone = phone.find_children("*", "Smartphone", true, false)[0]
	var had := Photos.count()
	glass.finger = Vector2(0.9, 0.02)
	glass._p = pl
	glass._press(pl.hands[0])
	check(glass.camera, "the phone has a camera")
	glass.finger = Vector2(0.5, 0.5)
	glass._press(pl.hands[0])
	await wait(0.2)
	check(Photos.count() == had + 1, "a touch on its glass takes a picture")
	glass.finger = Vector2(0.1, 0.02)
	glass._press(pl.hands[0])
	check(not glass.camera, "and back to the browser")
	await let_go(h)
	phone.queue_free()
	Photos.remove(Photos.all()[-1])
	# The computer orders prints.
	battery()
	place("den_computer", Vector3(-2.8, 0.4, -2.0), PI)
	place("den_tv", Vector3(-5.4, 0.7, -2.0), PI)
	await wait(2.0)
	var pc := den.desktop
	check(pc.icons.size() == 7, "two more programs on the computer")
	den.change(0)
	check(den.channels().any(func(c: Array) -> bool: return c[0] == "photos"), "the television shows your pictures")
	ph.capture()
	check(Photos.count() == 2, "the yellow button keeps what is on the screen")
	pc.page = Desktop.Page.PHOTOS
	pc.apps.open(pc.page)
	pc.apps.click(pc, "look", 0)
	ph.device().uses = 3
	pc.apps.click(pc, "poster", 0)
	check(pc.apps.said == "It needs more paper.", "a poster needs paper (%s)" % pc.apps.said)
	ph.device().uses = 5
	pc.apps.click(pc, "poster", 0)
	check(ph.printing() and ph.device().uses == 2, "three sheets for a poster")
	await wait(DenPhoto.FEED * 2.0 + 2.5)
	check(things("nest_poster").size() == 1, "and there it is")
	pc.apps.click(pc, "forget", 0)
	check(Photos.count() == 2, "what is on paper can't be deleted")
	# Red string between two pictures.
	var a: Item = print_
	var b: Item = things("nest_poster")[0]
	for p: Array in [[a, Vector3(-5.0, 1.6, 2.3)], [b, Vector3(-3.6, 1.6, 2.3)]]:
		p[0].freeze = false
		p[0].global_transform = Transform3D(Basis(Vector3.UP, PI), Kitchen.HOME + p[1])
		d._hang(p[0])
	stand(Kitchen.HOME + Vector3(-4.3, 0.05, 1.4), 0.0)
	await take("thread")
	for i: Item in [a, b]:
		h.global_position = i.global_position + Vector3(0, 0, -0.1)
		await squeeze(h)
	await wait(0.4)
	check(d.links.size() == 1, "red string from one picture to the other")
	b.grab(pl.hands[0])
	pl.hands[0].item = b
	pl.hands[0].forced_grip = true
	await wait(0.6)
	check(d.links.is_empty(), "it falls off with the picture")


func _shop() -> void:
	await fresh(home())
	battery()
	place("den_printer", Vector3(-6.4, 0.6, -1.0), PI / 2.0)
	place("den_computer", Vector3(-2.8, 0.4, -2.0), PI)
	await wait(2.0)
	var m := den.desktop.market as DenMarket
	den.printer.beads = 30
	den.printer.plastic = 30
	check(m != null and m.goods().size() > 14, "the market has more to sell in here")
	for s in DenMarket.SHELVES.size():
		check(m.offers().size() <= 7, "%s fits on the page (%d)" % [m.title(), m.offers().size()])
		for g: Array in m.offers():
			check(Item.KINDS.has(g[0]), "%s is a real thing" % g[0])
		m.turn()
	m.turn()
	m.click(0)
	check(den.printer.job.get("kind", "") == "kit_chair", "a gaming chair is on order (%s)" % [den.printer.job])


## All of it at once, to see that nothing gets in the way.
func _room() -> void:
	await fresh(home())
	var d := den.decor
	for p: Dictionary in d.dirt.pieces:
		p.left = 0.0
	d.dirt._refresh()
	await furnish()
	for f: Array in [["nest_bed", Vector3(-6.4, 0.5, 1.7)], ["nest_chair", Vector3(-3.0, 0.5, -0.9)], ["nest_spool", Vector3(-6.9, 0.6, -0.6)], ["nest_cap", Vector3(-1.4, 0.4, 1.6)],
			["nest_button", Vector3(-3.2, 0.2, 0.6)], ["nest_speaker", Vector3(-7.4, 0.7, -2.0)]]:
		game._add_item(f[0], Kitchen.HOME + f[1])
	d.strips = [PackedVector3Array([Vector3(-7.9, 2.8, -2.58), Vector3(0, 2.8, -2.58)])]
	for f: Array in [["nest_sign", Vector3(-4.0, 2.2, -2.3)], ["nest_fairy", Vector3(-4.0, 2.2, 2.3)], ["nest_curtain", Vector3(-7.7, 1.4, 0)], ["nest_shelf", Vector3(-1.9, 1.4, 2.4)]]:
		var i: Item = game._add_item(f[0], Kitchen.HOME + f[1])
		d._hang(i)
	await wait(3.0)
	check(d.cosy() > 0.75, "a real home (%.2f)" % d.cosy())
	check(told("best room") or d._stage >= 2, "and the game says so")
	heard = 0.0
	await wait(2.0)
	check(d._beat.playing, "the speaker plays")
	var day := Needs.DAY * (Den.DRAIN.lamp + 0.5 * d.draws() + 0.2 * (Den.DRAIN.den_tv + Den.DRAIN.den_console) + 0.1 * Den.DRAIN.den_computer) + 60.0 * Den.PRINTS
	check(Den.FULL / day > 5.5, "with neon and music for half of the day a battery still lasts %.1f days" % (Den.FULL / day))
