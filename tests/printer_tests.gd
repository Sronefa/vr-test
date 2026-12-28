extends "res://tests/dollhouse_tests.gd"
## Run: godot --headless --path . --fixed-fps 72 -s tests/printer_tests.gd [parts|market|gadgets|gloves|shots]
## The 3D printer: finding and assembling it, buying and printing, and what it prints.


func _run() -> void:
	var part := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "all"
	load("res://scripts/game.gd").SETTINGS = "user://test_printer_settings_%s.cfg" % part
	load("res://scripts/game.gd").SAVE = "user://test_printer_run_%s.cfg" % part
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	Captivity.hurry = true
	if part in ["all", "parts"]:
		await _parts()
	if part in ["all", "market"]:
		await _market()
	if part in ["all", "gloves"]:
		await _tight()
	if part in ["all", "shots"]:
		await _shots()
	Captivity.hurry = false
	if part in ["all", "gadgets"]:
		await _hook()
		await _chute()
		await _gloves()
		await _bandage()
		await _saved()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed else 0)


func clear_hands() -> void:
	for h: Hand in game.player.hands:
		h.forced_grip = false
		h.drop(Vector3.ZERO)
		h.let_go()


## Holds on to `at` and shakes, as somebody who pulls does, until `done`.
func tug(at: Vector3, stand: Vector3, done: Callable, seconds := 12.0) -> float:
	var pl: Player = game.player
	var arm := pl.hands[0]
	pl.global_position = stand
	arm.global_position = at
	arm.forced_grip = true
	var t := 0.0
	while not done.call() and t < seconds:
		pl.global_position = stand
		pl.health.stamina = 100.0
		arm.global_position = at + Vector3(0, 0.1 * sin(t * 12.0), 0)
		await physics_frame
		t += 1.0 / 72
	arm.forced_grip = false
	await wait(0.05)
	return t


func hold(item: Item, h: Hand) -> void:
	item.grab(h)
	h.item = item
	h.gripping = true
	h.forced_grip = true


func _parts() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var w := h.workshop
	var d := h.position
	pl.flat = false
	await wait(0.5)
	check(w.found() == 0, "nothing is found by itself")
	await tug(d + Workshop.DRAWER + Vector3(0, 0, 0.1), d + Vector3(2.5, 0.05, -1.2), func() -> bool: return w.parts.plate != Workshop.HIDDEN)
	check(w.parts.plate == Workshop.FOUND, "the plate is in the drawer that opens")
	await tug(d + Workshop._rail(), d + Vector3(5.1, 0.05, 0.3), func() -> bool: return w.parts.arm != Workshop.HIDDEN)
	check(w.parts.arm == Workshop.FOUND, "the rail comes out from behind the picture")
	await tug(d + Workshop.LID + Vector3(0, 0.03, 0.55), d + Vector3(4.6, 0.05, -1.0), func() -> bool: return w.parts.nozzle != Workshop.HIDDEN)
	check(w.parts.nozzle == Workshop.FOUND and w.lid.rotation.x < -1.0, "the nozzle is in the toilet")
	check(c.smell(d + Vector3(5.0, 1.0, -1.4)).strength > 0.3, "which stinks")
	var cake: Item = w._items.cake
	check(is_instance_valid(cake) and cake.global_position.y > d.y + 1.8, "the cake stays on the fridge (%s)" % (cake.global_position - d))
	check(Vector3(-4.6, 0, 1.0).distance_to(Workshop.CAKE * Vector3(1, 0, 1)) < 1.2, "within reach")
	cake.global_position = d + Vector3(-5.2, 1.4, 0.3)
	cake.linear_velocity = Vector3(1.0, -5.0, 0)
	await wait(1.0)
	check(w.parts.motor == Workshop.FOUND, "thrown on the floor it breaks, with the motor in it")
	# The frame, below the socks.
	check(w.parts.frame == Workshop.HIDDEN and h.loft.depth(Vector2(Workshop.BURIED.x, Workshop.BURIED.z)) > 0.4, "the frame lies deep (%.2f m)" % h.loft.depth(Vector2(Workshop.BURIED.x, Workshop.BURIED.z)))
	var arm := pl.hands[0]
	var frame: Item = w._items.frame
	check(frame.freeze and frame.global_position.distance_to(d + Workshop.BURIED) < 0.05, "it lies there from the start")
	pl.global_position = d + Vector3(-0.95, Dollhouse.ATTIC + 0.05, -0.45)
	arm.global_position = frame.global_position + Vector3(0.1, 0.15, 0.1)
	await wait(0.1)
	check(w.parts.frame == Workshop.HIDDEN and pl.burrow > 0.3, "you have to go into the socks for it (%.2f)" % pl.burrow)
	arm.forced_grip = true
	await wait(0.1)
	check(w.parts.frame == Workshop.FOUND and arm.item == frame, "you take it, without moving any cloth")
	arm.forced_grip = false
	await wait(0.1)
	clear_hands()
	w.bury(h)
	await wait(0.1)
	check(w.parts.frame == Workshop.HIDDEN and (w._items.frame as Item).global_position.distance_to(d + Workshop.BURIED) < 0.05, "she puts it back if she finds you up there")
	w.parts.frame = Workshop.FOUND
	(w._items.frame as Item).freeze = false
	(w._items.frame as Item).global_position = d + Vector3(0, 0.5, 0)
	h.loft.settle()
	pl.put(d + Vector3(-1.4, 0.05, -1.0), 0.0)
	await wait(0.3)
	# Putting it together.
	var other := pl.hands[1]
	hold(w._items.plate, arm)
	arm.global_position = d + Workshop.SPOT + Workshop.PLACES.plate
	await wait(0.2)
	check(w.parts.plate == Workshop.FOUND, "without a frame nothing holds")
	clear_hands()
	for part: String in ["frame", "nozzle", "plate", "motor", "arm", "nozzle"]:
		var early: bool = part == "nozzle" and w.parts.arm == Workshop.FOUND
		hold(w._items[part], arm)
		await physics_frame
		pl.global_position = d + Vector3(-1.4, 0.05, -1.0)
		arm.global_position = d + w._place(part) + Vector3(0, 0, 0.12)
		await wait(0.2)
		if early:
			check(w.parts.nozzle == Workshop.FOUND, "the nozzle needs its rail")
			clear_hands()
			continue
		check(w.parts[part] == Workshop.FITTED and arm.item == null, "the %s clicks into its place" % part)
		clear_hands()
		await wait(0.05)
		var still := 0.0
		for go in 2:
			arm.global_position = d + w._place(part) + Workshop._screw_at(part)
			await wait(0.03)
			arm.forced_grip = true
			for i in 72 * 4:
				if go == 1:
					arm.rotation.z = 0.7 * sin(i * 0.12)
				await physics_frame
				if w.parts[part] == Workshop.FIXED:
					break
			if go == 0:
				still = w._tight[part]
		arm.forced_grip = false
		arm.rotation = Vector3.ZERO
		await wait(0.05)
		check(still < 0.1 and w.parts[part] == Workshop.FIXED, "and turning your hand tightens it (%s, %.2f, %.2f)" % [part, still, w._tight[part]])
	check(w.works() and w.stands(), "the printer works")
	pl.put(d + Vector3(-1.75, 0.05, -0.8), 0.0)
	await walk(Vector3.FORWARD, 0.8)
	check(pl.global_position.z - d.z > -1.5, "you can't walk through it")
	check(other.item == null, "your other hand was never needed")
	# She takes you somewhere else and back.
	c.go_to("jar")
	await wait(0.1)
	c.go_to("dollhouse")
	await wait(0.2)
	check(w.works(), "it stays")
	pl.flat = true


func built() -> Workshop:
	var w: Workshop = game.kitchen.dollhouse.workshop
	for p: String in Workshop.PARTS:
		w.parts[p] = Workshop.FIXED
	w.show_parts()
	return w


func _market() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var w := h.workshop
	var d := h.position
	var pc := c.pastimes.console.desktop
	pl.global_position = d + Vector3(0.5, 0.05, 0)
	h.computer = Console.PLUGGED
	pc.start()
	pc.arrow = Vector2(-9, -9)
	for s: Array in pc.spots():
		if s[1] == "market":
			pc.arrow = (s[0] as Rect2).get_center()
	pc._click()
	check(pc.page == Desktop.Page.MARKET, "the market opens")
	check(pc.market.spots().is_empty(), "without a printer it sells nothing")
	built()
	check(pc.market.spots().size() >= 4, "with one it does (%d)" % pc.market.spots().size())
	check(pc.market.offers().all(func(g: Array) -> bool: return g[0] != "smartphone"), "the phone comes last")
	# Beads.
	for i: Variant in game._items:
		if is_instance_valid(i) and i.kind == "bead":
			i.queue_free()
	await wait(0.1)
	w.scatter(game)
	await wait(1.0)
	var lying: Array = game._items.filter(func(i: Variant) -> bool: return is_instance_valid(i) and i.kind == "bead" and h.room_at(i.global_position) != "")
	check(lying.size() == Workshop.LYING, "beads lie about (%d)" % lying.size())
	w.scatter(game)
	await wait(0.1)
	check(game._items.filter(func(i: Variant) -> bool: return is_instance_valid(i) and i.kind == "bead").size() == Workshop.LYING, "but never too many")
	for at: Vector3 in Workshop.BEADS:
		var bead: Item = game._add_item("bead", d + at)
		await wait(0.5)
		check(h.room_at(bead.global_position) != "" and bead.global_position.distance_to(d + at) < 0.9, "a bead stays where it was dropped (%s, %s)" % [at, bead.global_position - d])
		bead.queue_free()
	game._add_item("bead", d + Workshop.SLOT)
	game._add_item("earring", d + Workshop.SLOT)
	await wait(0.1)
	check(w.beads == 7, "the computer takes beads and the earring (%d)" % w.beads)
	# Plastic.
	for kind: String in ["toy_cake", "toy_apple", "shard", "real_apple"]:
		game._add_item(kind, d + Workshop.SPOT + Workshop.HOPPER)
		await wait(0.1)
	check(w.plastic == 3, "the hopper takes plastic, not food (%d)" % w.plastic)
	var row := func(kind: String) -> int:
		var goods: Array = pc.market.offers()
		for i in goods.size():
			if goods[i][0] == kind:
				return i
		return -1
	pc.market.click(row.call("bandage"))
	check(w.job.get("kind") == "bandage" and w.beads == 6 and w.plastic == 2, "you order bandages")
	pc.market.click(row.call("gloves"))
	check(w.job.kind == "bandage", "one at a time")
	w.job.jam = 0.5
	var due := c.alone_for
	await wait(12.0)
	check(w.job.stuck and w.progress() > 0.45 and w.progress() < 0.6, "it jams half way (%.2f)" % w.progress())
	check(c.alone_for < due - 2.0, "and she hears it running (%.0f s sooner)" % (due - c.alone_for))
	pl.flat = false
	pl.global_position = d + Vector3(-1.5, 0.05, -1.1)
	for i in 40:
		pl.hands[0].global_position = d + Workshop.SPOT + Vector3(0.15 * sin(i * 0.4), 0.6, 0.1)
		await physics_frame
	check(not w.job.is_empty() and not w.job.stuck, "a slap helps")
	await wait(11.0)
	check(w.job.is_empty() and is_instance_valid(w._done) and w._done.kind == "bandage" and w.busy(), "bandages lie on the plate")
	var arm := pl.hands[0]
	arm.global_position = w._done.global_position
	arm.forced_grip = true
	await wait(0.1)
	check(arm.item == w._done and not w.busy(), "you take them")
	clear_hands()
	pl.flat = true
	# Every kind can be printed, and only what is on sale once goes off the shelf.
	for g: Array in Market.GOODS:
		if not Item.KINDS.has(g[0]):
			continue
		w.beads = 20
		w.plastic = 9
		var at: int = row.call(g[0])
		check(at >= 0, "%s is on sale" % g[0])
		pc.market.click(at)
		w.job.left = 0.05
		w.job.jam = -1.0
		await wait(0.2)
		check(is_instance_valid(w._done) and w._done.kind == g[0], "%s comes out" % g[0])
		w._done.queue_free()
		await wait(0.05)
	check(row.call("bandage") >= 0 and (row.call("mouse") < 0 or not Item.KINDS.has("mouse")), "you can buy bandages again")
	# She comes back.
	c.pastimes.console.read_history()
	check(w.orders.is_empty() and not pc.receipts.is_empty(), "she reads what you ordered")
	pc.page = Desktop.Page.MAIL
	check("order" in pc._box()[0][0], "and writes about it")
	for angry: bool in [false, true]:
		w.beads = 9
		w.plastic = 9
		pc.market.click(row.call("bandage"))
		c.anger = 0.8 if angry else 0.1
		c.pastimes.caught()
		check(w.job.is_empty() == angry, "in a bad mood she stops it" if angry else "in a good mood she lets it run")
		w._stop()
	# A new run starts from nothing.
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	check(w.found() == 0 and w.beads == 0 and w.made.is_empty(), "a new run starts without it")


## With gloves and a hook, the house still has to hold you.
func _tight() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := h.position
	pl.flat = false
	pl.gadgets.gloves = true
	c.housing.lay_food()
	for room: String in Dollhouse.ROOMS:
		var mid: Vector2 = Dollhouse.ROOMS[room].get_center()
		var out := false
		var most := 0.0
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			pl.put(d + Vector3(mid.x, 0.05, mid.y), 0.0)
			await walk(way, 1.0)
			for i in 72 * 4:
				# Hand over hand.
				var one := pl.hands[(i / 36) % 2]
				var two := pl.hands[1 - (i / 36) % 2]
				if i % 36 == 0:
					one.global_position = pl.head() + way * 0.42 + Vector3(0, 0.45, 0)
					pl.gadgets.pulled[one.index] = true
				elif i % 36 == 6:
					pl.gadgets.pulled[two.index] = false
				elif i % 36 > 6:
					one.position.y -= 0.03
				pl.mind.level = 100.0  # the pictures in the bathroom would take your strength
				pl.health.stamina = 100.0
				await physics_frame
				most = maxf(most, pl.global_position.y - d.y)
				out = out or h.room_at(pl.global_position) == ""
			pl.gadgets.pulled = [false, false]
			clear_hands()
			await wait(0.6)
		check(not out, "suction gloves don't get you out of the %s (%.1f m up)" % [room, most])
		check(most > 0.8, "but up its walls")
	pl.gadgets.gloves = false
	pl.flat = true


## Shots in all directions.
func _shots() -> void:
	var c := await capture()
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var d := h.position
	pl.flat = false
	var free := false
	for room: String in Dollhouse.ROOMS.keys() + ["attic"]:
		var mid: Vector2 = Vector2(1.0, 0.2) if room == "attic" else Dollhouse.ROOMS[room].get_center()
		for n in 14:
			pl.put(d + Vector3(mid.x, 0.05 + (Dollhouse.ATTIC if room == "attic" else 0.0), mid.y), 0.0)
			var gun: Item = game._add_item("grapple", pl.head())
			hold(gun, pl.hands[1])
			pl.hands[1].global_position = pl.head() + Vector3(0, -0.2, 0)
			pl.hands[1].rotation = Vector3(0.2 + 0.22 * (n % 5), n * TAU / 14.0, 0)
			await physics_frame
			pl.gadgets.pulled[1] = true
			for i in 72:
				await physics_frame
				free = free or h.room_at(pl.global_position) == ""
			pl.gadgets.pulled[1] = false
			clear_hands()
			gun.queue_free()
	check(not free, "nor does the hook")
	c.go_to("jar")
	for n in 6:
		var gun: Item = game._add_item("grapple", pl.head())
		hold(gun, pl.hands[1])
		pl.hands[1].global_position = pl.head()
		pl.hands[1].rotation = Vector3(0.4 + 0.2 * n, n, 0)
		await physics_frame
		pl.gadgets.pulled[1] = true
		await wait(1.5)
		check((pl.global_position - d).y < 4.0 and (pl.global_position - d).length() < 5.0, "the jar holds you too")
		pl.gadgets.pulled[1] = false
		clear_hands()
		gun.queue_free()
	pl.flat = true


func outside(at: Vector3) -> Player:
	game.to_menu()
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	var pl: Player = game.player
	pl.flat = false
	pl.put(at, 0.0)
	await wait(0.2)
	return pl


## Points a hand without a headset: -Z goes where it aims.
func point(h: Hand, at: Vector3) -> void:
	h.look_at(at)


func _hook() -> void:
	var k := Kitchen.K
	var pl := await outside(Vector3(-7.5, 0.05, -8) * Vector3(k, 1, k))
	var h := pl.hands[1]
	var gun: Item = game._add_item("grapple", pl.head())
	hold(gun, h)
	h.global_position = pl.head() + Vector3(0.2, -0.2, -0.3)
	var goal := Vector3(-7.5, 17.6, -18) * k
	point(h, goal)
	await physics_frame
	var hit := pl.gadgets._look_along(h)
	check(not hit.is_empty() and pl.gadgets.edge(hit.position, hit.normal) != Vector3.INF, "aimed at the edge of the counter")
	pl.gadgets.pulled[1] = true
	var t := 0.0
	while t < 20.0 and not (pl.is_on_floor() and pl.global_position.y > 10.0):
		await physics_frame
		t += 1.0 / 72
		if not pl.gadgets.hook.is_empty():
			point(h, goal)
	check(absf(pl.global_position.y - 18.0 * k) < 0.3, "the hook pulls you onto the counter (%.1f of %.1f m, %.1f s)" % [pl.global_position.y, 18.0 * k, t])
	check(gun.uses == Item.KINDS.grapple.uses - 1, "which wears the thread")
	check(pl.health.hp[BodyHealth.Part.L_LEG] == BodyHealth.MAX_HP[BodyHealth.Part.L_LEG], "and doesn't hurt")
	pl.gadgets.pulled[1] = false
	# Low on the furniture it only hangs, and letting go drops you.
	pl.put(Vector3(-20, 0.05, -12) * Vector3(k, 1, k), 0.0)
	await wait(0.1)
	hold(gun, h)
	h.global_position = pl.head() + Vector3(0.2, 0, -0.3)
	point(h, Vector3(-20, 6.0, -18) * k)
	await physics_frame
	pl.gadgets.pulled[1] = true
	await wait(5.0)
	var high := pl.global_position.y
	check(high > 2.0 * k and not pl.gadgets.hook.is_empty(), "half way up you hang there (%.1f m)" % high)
	pl.gadgets.pulled[1] = false
	await wait(0.4)
	check(pl.global_position.y < high - 0.3 and pl.gadgets.hook.is_empty(), "until you let go of the trigger")
	# Worn out.
	pl.put(Vector3(-20, 0.05, -12) * Vector3(k, 1, k), 0.0)
	pl.health = BodyHealth.new()
	await wait(0.1)
	hold(gun, h)
	gun.uses = 1
	h.global_position = pl.head() + Vector3(0.2, 0, -0.3)
	point(h, Vector3(-20, 6.0, -18) * k)
	await physics_frame
	pl.gadgets.pulled[1] = true
	await wait(3.0)
	check(gun.uses == 0 and pl.gadgets.hook.is_empty(), "the last shot snaps")
	pl.gadgets.pulled[1] = false
	await wait(2.0)
	pl.health = BodyHealth.new()
	hold(gun, h)
	hold(game._add_item("thread", pl.head()), pl.hands[0])
	pl.hands[0].global_position = h.global_position
	await wait(0.1)
	check(gun.uses == Item.KINDS.grapple.uses and pl.hands[0].item == null, "a thread mends it")
	# Never into her.
	var fr: Friend = game.friend
	fr._place_at(Vector3(11, 0, -2) * k, 0.0)
	fr._update_feet_nodes()
	await wait(0.2)
	pl.global_position = Vector3(11, 0.05, -13) * Vector3(k, 1, k)
	h.global_position = pl.head()
	point(h, fr.body.feet[0] + Vector3(0, 0.5, 0))
	await physics_frame
	pl.gadgets.pulled[1] = true
	await physics_frame
	await physics_frame
	check(pl.gadgets.hook.is_empty(), "it doesn't hold in her foot")
	pl.gadgets.pulled[1] = false
	clear_hands()


func _chute() -> void:
	var k := Kitchen.K
	var pl := await outside(Vector3(-10, 0.05, 0) * Vector3(k, 1, k))
	var item: Item = game._add_item("parachute", pl.head())
	hold(item, pl.hands[0])
	pl.hands[0].global_position = pl.gadgets._shoulders()
	await wait(0.8)
	check(pl.gadgets.chute == Gadgets.CHUTES, "you put the parachute on")
	clear_hands()
	pl.global_position = Vector3(-10, 18, 0) * k
	var fastest := 0.0
	var t := 0.0
	while t < 60.0:
		await physics_frame
		t += 1.0 / 72
		if t > 2.0:
			fastest = maxf(fastest, -pl.velocity.y)
		if pl.is_on_floor() and t > 1.0:
			break
	check(t > 8.0 and t < 40.0 and fastest < 3.5, "from the counter you float down (%.0f s)" % t)
	await wait(0.1)
	check(pl.health.hp == BodyHealth.new().hp, "unhurt")
	check(pl.gadgets.chute == Gadgets.CHUTES - 1 and pl.gadgets.open == 0.0, "and it folds again")
	pl.global_position.y += 1.5
	await wait(1.0)
	check(pl.gadgets.chute == Gadgets.CHUTES - 1, "a small drop doesn't open it")
	pl.gadgets.chute = 0
	pl.global_position = Vector3(-10, 12, 0) * k
	await wait(4.0)
	check(pl.health.hp[BodyHealth.Part.L_LEG] < 10.0, "without one it hurts")


func _gloves() -> void:
	var k := Kitchen.K
	var pl := await outside(Vector3(-31, 0.05, 19) * Vector3(k, 1, k))
	var item: Item = game._add_item("gloves", pl.head())
	hold(item, pl.hands[0])
	pl.hands[0].global_position = pl.hands[1].global_position + Vector3(0, 0, 0.1)
	await wait(0.1)
	check(pl.gadgets.gloves, "you put the gloves on")
	clear_hands()
	await walk(Vector3.BACK, 4.0)
	pl.velocity = Vector3.ZERO
	var from := pl.global_position.y
	for i in 72 * 6:
		var one := pl.hands[(i / 36) % 2]
		var two := pl.hands[1 - (i / 36) % 2]
		if i % 36 == 0:
			one.global_position = pl.head() + Vector3(0, 0.45, 0.35)
			pl.gadgets.pulled[one.index] = true
		elif i % 36 == 6:
			pl.gadgets.pulled[two.index] = false
		elif i % 36 > 6:
			one.position.y -= 0.03
		await physics_frame
	check(pl.global_position.y > from + 4.0, "they carry you up the bin (%.1f m)" % (pl.global_position.y - from))
	var held := 0.0
	pl.health.stamina = 100.0
	while pl.hands.any(func(h: Hand) -> bool: return h.climbing != null) and held < 20.0:
		pl.health.stamina = 100.0
		await physics_frame
		held += 1.0 / 72
	check(held > 5.0 and held < Gadgets.HOLDS + 1.0, "for a few seconds (%.1f)" % held)
	pl.gadgets.pulled = [false, false]


func _bandage() -> void:
	var pl := await outside(Vector3(-10, 0.05, 0) * Vector3(Kitchen.K, 1, Kitchen.K))
	pl.health.damage(BodyHealth.Part.L_LEG, 30.0, "a test")
	check(pl.health.bleed[BodyHealth.Part.L_LEG] > 0, "you bleed")
	var before := pl.health.hp[BodyHealth.Part.L_LEG]
	var item: Item = game._add_item("bandage", pl.head())
	var h := pl.hands[1]
	hold(item, h)
	for i in 72 * 5:
		var leg: PackedVector3Array = pl.body_points()[BodyHealth.Part.L_LEG]
		h.global_position = leg[2] + Vector3(0.1 * sin(i * 0.3), 0, 0.1 * cos(i * 0.3))
		await physics_frame
		if item.uses < 3:
			break
	check(item.uses == 2 and is_instance_valid(item) and h.item == item, "a bandage has more than one turn in it")
	check(pl.health.bleed[BodyHealth.Part.L_LEG] == 0 and pl.health.hp[BodyHealth.Part.L_LEG] > before, "it stops the blood and helps")
	clear_hands()


func _saved() -> void:
	var pl := await outside(Kitchen.HOME)
	var w: Workshop = game.kitchen.dollhouse.workshop
	built()
	w.beads = 4
	w.made.assign(["gloves"])
	game.kitchen.dollhouse.computer = Console.PLUGGED
	pl.gadgets.gloves = true
	pl.gadgets.chute = 3
	var gun: Item = game._add_item("grapple", pl.head())
	gun.uses = 5
	pl.carry.put(gun, pl.carry.slots[0])
	var roll: Item = game._add_item("bandage", Kitchen.HOME + Vector3(0.4, 0.2, 0))
	roll.uses = 1
	await wait(0.2)
	game._save_run()
	game.to_menu()
	check(not pl.gadgets.gloves, "gone in the menu")
	game.resume()
	await wait(0.2)
	check(w.works() and w.beads == 4 and w.made == ["gloves"] and game.kitchen.dollhouse.computer == Console.PLUGGED, "the printer is still there the next morning")
	check(pl.gadgets.gloves and pl.gadgets.chute == 3, "so is what you wear")
	var back: Item = pl.carry.slots[0].item
	check(back != null and back.kind == "grapple" and back.uses == 5, "and the hook on your belt")
	check(game._items.any(func(i: Variant) -> bool: return is_instance_valid(i) and not i.is_queued_for_deletion() and i.kind == "bandage" and i.uses == 1), "and the bandage on the floor")
	game._erase_run()
	pl.flat = true
