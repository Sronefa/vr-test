extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/object_tests.gd [-- held | sink | table]
## What the small things in your hands do, the kitchen sink, her popcorn and her coffee.

const P := BodyHealth.Part

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var heard := 0.0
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


func fresh(pos: Vector3) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	pl.put(pos, 0.0)
	pl.flat = true
	pl.health.stamina = 100.0
	for h in pl.hands:
		h.forced_grip = false
	hints.clear()
	heard = 0.0
	await wait(0.3)


func hold(kind: String, hand := 1) -> Item:
	var item: Item = game._add_item(kind, pl.hands[hand].global_position, 1)
	item.grab(pl.hands[hand])
	pl.hands[hand].item = item
	pl.hands[hand].forced_grip = true
	return item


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
	game.SAVE = "user://test_objects.cfg"
	game.SETTINGS = "user://test_objects_settings.cfg"
	root.add_child(game)
	pl = game.player
	pl.noise.connect(func(_at: Vector3, loud: float) -> void: heard = maxf(heard, loud))
	pl.hinted.connect(func(text: String) -> void: hints.append(text))
	await wait(0.3)
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "held" in parts:
		await _held()
	if parts.is_empty() or "sink" in parts:
		await _sink()
	if parts.is_empty() or "table" in parts:
		await _table()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _held() -> void:
	var k: Kitchen = game.kitchen
	var made := true
	for kind: String in Item.KINDS:
		var item := Item.create(kind, 3)
		made = made and item.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.mesh != null)
		item.free()
	check(made, "everything you can carry has a look")
	await fresh(Vector3(-24.2, 0.05, -20.4) * Kitchen.K)
	var wet: Item = game._add_item("sugar", pl.global_position + Vector3(0.8, 0.2, 0), 1)
	var dry: Item = game._add_item("sugar", Vector3(-10, 0.1, 0) * Kitchen.K, 1)
	await wait(8.0)
	check(is_instance_valid(wet) and wet.left < 0.8 and wet.left > 0.5, "sugar in a puddle melts slowly (%.2f left)" % wet.left)
	check(dry.left == 1.0, "and not on dry ground")
	wet.left = 0.06
	await wait(0.6)
	check(not is_instance_valid(wet), "until nothing is left")
	pl.needs.level.food = 20.0
	pl.portion = 0.5
	pl.consumed.emit("sugar")
	pl.portion = 1.0
	check(is_equal_approx(pl.needs.level.food, 32.5), "half a cube feeds half as much")

	await fresh(Vector3(-10, 0.05, 0) * Kitchen.K)
	var drop: Item = game._add_item("sweat", pl.global_position + Vector3(0, 2.5, -1.5), 1)
	var most := 0.0
	for i in 72:
		await physics_frame
		most = maxf(most, drop._visual.scale.x)
	check(most > 1.03, "a drop that lands wobbles (%.2f)" % most)
	check(game.handling._spots.any(func(s: Dictionary) -> bool: return s.left > 0.0), "and leaves a wet spot")
	await wait(3.0)
	check(is_equal_approx(drop._visual.scale.x, 1.0) or drop._visual.scale.x > 0.98, "then it is round again")

	await fresh(Vector3(-10, 0.05, 0) * Kitchen.K)
	pl.flat = false
	var match_ := hold("match")
	await wait(0.3)
	check(game.handling.flame == 0.0, "a match in your hand doesn't light by itself")
	# Its head along the floor, fast.
	pl.hands[1].position = Vector3(0.3, 0.12, -0.4)
	await wait(0.2)
	for i in 14:
		pl.hands[1].position.x -= 0.05
		await physics_frame
	check(game.handling.flame > 0.0, "scraped along the floor it does")
	await wait(0.1)
	check(pl.lit > 1.0, "and she sees you better")
	var arm: float = pl.health.hp[P.R_ARM]
	await wait(Handling.BURNS + 0.5)
	check(pl.health.hp[P.R_ARM] < arm and pl.lit == 1.0 and not is_instance_valid(match_), "it burns your fingers and is gone")
	pl.put(Vector3(-24.2, 0.05, -20.4) * Kitchen.K, 0.0)
	pl.hands[1].position = Vector3(0.3, 0.3, -0.4)
	await wait(0.1)
	match_ = hold("match")
	game.handling.light(match_, pl, game.sfx)
	await wait(0.5)
	check(game.handling.flame == 0.0, "water puts it out")
	pl.put(Lounge.CANDLE * Kitchen.K + Vector3(0, 0.1, 5.0), 0.0)
	await wait(0.1)
	match_ = hold("match")
	game.handling.light(match_, pl, game.sfx)
	pl.hands[1].global_position = (Lounge.CANDLE + Vector3(0, 1.9, 0)) * Kitchen.K + Vector3(0, 0, 0.8)
	await wait(0.3)
	check(k.living.lounge.candle > 0.0, "it lights her candle")

	await fresh(Vector3(-10, 0.05, 0) * Kitchen.K)
	pl.flat = false
	pl.sticky = 20.0
	pl.hands[0].position = Vector3(-0.1, 1.2, -0.4)
	pl.hands[1].position = Vector3(0.05, 1.2, -0.4)
	await wait(0.1)
	pl.hands[1].position = Vector3(0.5, 1.2, -0.4)
	await wait(0.1)
	check(game.handling._strings.all(func(m: Node3D) -> bool: return m.visible), "gum pulls strings between your hands")
	pl.hands[1].position = Vector3(1.6, 1.2, -0.4)
	await wait(0.1)
	check(not game.handling._strings[0].visible, "that snap when you stretch them too far")

	pl.sticky = 0.0
	pl.health.damage(P.L_LEG, 25.0, "test")
	pl.health.bleed[P.L_LEG] = BodyHealth.Bleed.LIGHT
	var cloth := hold("bandage")
	pl._aid[1] = 0.6
	await physics_frame
	await physics_frame
	check(cloth.has_meta("blot"), "a bandage soaks up blood")
	pl.flat = true


func _sink() -> void:
	var k: Kitchen = game.kitchen
	var u := Kitchen.K
	await fresh((Sink.AT + Vector3(-6.0, 0.3, 3.5)) * u)
	check(pl.is_on_floor() and pl.global_position.y > Kitchen.COUNTER_TOP - 0.1, "you can stand on its edge")
	pl.global_position = (Sink.AT + Vector3(0.5, 0.1, 1.5)) * u
	pl.velocity = Vector3.ZERO
	await wait(4.0)
	check(Sink.holds(pl.global_position) and pl.is_on_floor() and pl.global_position.y < (Sink.AT.y + Sink.FLOOR + 0.6) * u, "falling in ends on the bottom")
	check(pl.health.hp[P.L_LEG] == BodyHealth.MAX_HP[P.L_LEG], "and hurts nothing")
	check(pl.in_water and pl.slick > 0.0, "it is wet and slippery in there")
	check(game._items.any(func(i: Item) -> bool: return i.kind == "water" and Sink.holds(i.global_position)), "there is water to drink")
	for side: Vector3 in [Vector3(5, 0.5, 2.0), Vector3(0, 0.5, 2.2), Vector3(-1.5, 0.5, -2.0)]:
		pl.global_position = (Sink.AT + side + Vector3(0, Sink.FLOOR, 0)) * u
		for i in 72 * 2:
			pl.velocity += Vector3(side.x, 0, side.z).normalized() * 0.4
			if i % 40 == 0:
				pl.jump()
			await physics_frame
		check(Sink.holds(pl.global_position), "nobody walks out (%s)" % side)

	var out := func() -> bool: return pl.global_position.y > Kitchen.COUNTER_TOP - 0.1 and not Sink.holds(pl.global_position)
	pl.put((Sink.AT + Vector3(Sink.CHAIN.x, Sink.FLOOR + 0.2, Sink.CHAIN.z + 0.45)) * u, 0.0)
	await wait(0.4)
	await climb((Sink.AT + Sink.CHAIN) * u, out)
	check(out.call(), "the chain leads out (%s)" % (pl.global_position / u - Sink.AT))
	pl.put((Sink.AT + Vector3(Sink.PLATES.x + Sink.PLATE + 0.5, Sink.FLOOR + 0.2, Sink.PLATES.z)) * u, PI / 2.0)
	await wait(0.4)
	await climb((Sink.AT + Sink.PLATES + Vector3(Sink.PLATE + 0.02, 0, 0)) * u, func() -> bool: return pl.global_position.y > (Sink.AT.y + 0.0) * u)
	check(pl.is_on_floor() and pl.global_position.y > Sink.AT.y * u - 0.2, "and so do the plates (%s)" % (pl.global_position / u - Sink.AT))

	await fresh((Sink.AT + Vector3(0, Sink.FLOOR + 0.2, -1.0)) * u)
	k.visited(Kitchen.AT_SINK, game._add_item)
	await wait(1.0)
	check(hints.any(func(t: String) -> bool: return "tap" in t), "you hear the tap before it opens")
	var chest: float = pl.health.hp[P.THORAX]
	check(chest == BodyHealth.MAX_HP[P.THORAX], "so far it is dry")
	await wait(3.0)
	check(pl.health.hp[P.THORAX] < chest and pl.prone and not pl.health.dead, "under the jet it knocks you down")
	await wait(3.5)
	check(k.sink.surface() - (Sink.AT.y + Sink.FLOOR) * u > 1.0, "the water rises to your chest")
	await wait(26.0)
	check(k.sink.level < Sink.LOW + 0.01 and k.sink.running < 0.0, "and runs out again")


func _table() -> void:
	var k: Kitchen = game.kitchen
	var u := Kitchen.K
	var snacks := k.living.snacks
	await fresh((Snacks.BUCKET + Vector3(Snacks.LONG + 3.6, 0.1, 0)) * u)
	pl.flat = false
	var piece: Dictionary = snacks.flakes.filter(func(f: Dictionary) -> bool: return f.table)[0]
	pl.global_position = piece.pos + Vector3(0, 0.1, 0.9)
	pl.hands[1].global_position = piece.pos + Vector3(0, 0.4, 0)
	await wait(0.05)
	pl.hands[1].global_position = piece.pos + Vector3(0, 0.4, 0)
	pl.hands[1].forced_grip = true
	await wait(0.15)
	check(piece.gone and pl.hands[1].item != null and pl.hands[1].item.kind == "popcorn", "you can pick a piece of popcorn")
	if pl.hands[1].item != null:
		check(not pl.hands[1].item.is_small() and pl.hands[1].item._size.x > 0.5, "and it is as big as your chest")
	pl.needs.level.food = 20.0
	for i in 72 * 5:
		pl.hands[1].global_position = pl.head() + Vector3(0, -0.1, -0.2)
		await physics_frame
	check(pl.needs.level.food > 45.0 and pl.hands[1].item == null, "three bites and it is gone (%.0f)" % pl.needs.level.food)
	pl.flat = true
	await fresh((Snacks.BUCKET + Vector3(Snacks.LONG + 2.4, 0.1, 0)) * u)
	for i in 72 * 3:
		pl.global_position.x -= 1.6 / 72.0
		await physics_frame
	check(heard > 0.6, "walking through it is loud (%.2f)" % heard)
	pl.global_position = (Snacks.BUCKET + Vector3(1.8, 0.4, 0)) * u
	await wait(1.0)
	check(pl.is_on_floor() and pl.global_position.y < (Living.TABLE + 1.2) * u, "you can stand inside the bucket")

	# Later in the day the coffee is cold.
	await fresh((Snacks.MUG + Vector3(Snacks.HANDLE + 0.4, 0.05, 0)) * u)
	game.clock = Needs.DAY * 0.5
	await wait(0.2)
	check(snacks.hot == 0.0 and snacks.clears((Snacks.MUG + Vector3(1.6, 0.5, 0)) * u) < 0.6 and snacks.clears((Snacks.MUG + Vector3(6, 0.5, 0)) * u) == 1.0,
		"close to the mug you smell nothing but coffee")
	var inside := func() -> bool: return snacks.in_coffee(pl.global_position)
	await climb((Snacks.MUG + Vector3(Snacks.HANDLE - 0.05, 0, 0)) * u, inside)
	await wait(0.6)
	check(inside.call(), "up the handle and in (%s)" % (pl.global_position / u - Snacks.MUG))
	await wait(1.0)
	check(pl.head().y > (Snacks.MUG.y + Snacks.COFFEE) * u + 0.1 and pl.in_water, "your head stays above it")
	pl.flat = false
	pl.health.stamina = 20.0
	for i in 72 * 2:
		pl.hands[0].global_position = pl.head() - Vector3(0, 0.08, 0.02)
		await physics_frame
	check(pl.health.stamina > 60.0 and snacks.sips == Snacks.SIPS - 1, "a sip wakes you up (%.0f)" % pl.health.stamina)
	var free := func() -> bool: return not snacks.in_coffee(pl.global_position)
	pl.global_position = Vector3((Snacks.MUG.x - 0.1) * u, pl.global_position.y, Snacks.MUG.z * u)
	await climb((Snacks.MUG + Vector3(-0.45, 0, 0)) * u, free)
	check(free.call() and pl.is_on_floor() and absf(pl.global_position.y - Living.TABLE * u) < 0.2 and pl.mire == 0.0, "the spoon leads out (%s)" % (pl.global_position / u - Snacks.MUG))
	pl.flat = true

	await fresh((Snacks.MUG + Vector3(0, Snacks.COFFEE, 0)) * u)
	game.clock = 0.0
	var leg: float = pl.health.hp[P.L_LEG]
	await wait(1.5)
	check(pl.health.hp[P.L_LEG] < leg - 5.0, "in the morning it burns")
	k.living.clear_table(true)
	pl.global_position = (Snacks.MUG + Vector3(0, 0.3, 0)) * u
	await wait(0.5)
	check(absf(pl.global_position.y - Living.TABLE * u) < 0.2 and not pl.in_water, "a cleared table is empty")
	k.living.clear_table(false)
	await wait(0.1)
	var climbs := k.living._on_table.find_children("*", "StaticBody3D", true, false).filter(func(b: StaticBody3D) -> bool: return b.collision_layer == Layers.CLIMB)
	check(climbs.size() == 2, "and what you climb comes back with it")
