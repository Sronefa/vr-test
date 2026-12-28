extends SceneTree
## The toy cars: driving, crashing, repairing by hand, towing, loading, the garage with its
## drill and its outlet, saving, and what she does when she sees one. Parts can run alone.
## godot --headless --path . --fixed-fps 72 -s tests/car_tests.gd -- [MODEL] [parts]

const PARTS := ["drive", "crash", "repair", "tow", "garage", "save"]

var game: Node3D
var pl: Player
var fr: Friend
var cars: Cars
var failed := 0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	_run()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	failed += int(not ok)


func wait(seconds: float) -> void:
	for i in int(seconds * 72.0):
		await physics_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Character.chosen = "kafka" if "kafka" in args else "evelyn"
	load("res://scripts/game.gd").SETTINGS = "user://test_car_settings.cfg"
	load("res://scripts/game.gd").made_up_headset = true
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://test_car_run.cfg"
	await wait(0.3)
	pl = game.player
	fr = game.friend
	cars = game.cars
	var some: Array = PARTS.filter(func(p: String) -> bool: return p in args)
	for part: String in PARTS if some.is_empty() else some:
		print(part)
		seed(5)
		_fresh()
		await wait(0.2)
		await call("_test_" + part)
	print("%d failed" % failed)
	quit(mini(failed, 1))


func _fresh() -> void:
	for h in pl.hands:
		h.forced_grip = false
		h.forced_trigger = 0.0
	pl.reset(Kitchen.HOME, 0.0)
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	fr.stage(Vector3(2, 0, -11) * Kitchen.K, Vector3(2, 14, -30) * Kitchen.K, 0.0)


## On four wheels with everything it needs, on the kitchen floor, looking east.
func ready_car(kind: String, at := Vector3(-97, 0.03, 0), yaw := -PI / 2.0) -> Car:
	var c := cars.one(kind)
	c.bolted.assign([1.0, 1.0, 1.0, 1.0])
	c.motor = true
	c.wires = 3
	c.charge = 1.0
	c.freeze = true
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	c.show_state()
	return c


## In the seat with the engine on and the lever forward.
func off_we_go(c: Car) -> void:
	c.enter("front")
	c.turn_key()
	c.cockpit.brake = 0.0
	c.cockpit.gear = 2


func _test_drive() -> void:
	for kind: String in ["city", "van", "race"]:
		var c := ready_car(kind)
		off_we_go(c)
		check(c.on and c.driven(), "%s: it starts" % kind)
		pl.hands[1].forced_trigger = 1.0
		var top := 0.0
		var low := 1.0
		var start := c.global_position
		for i in 72 * 4:
			await physics_frame
			top = maxf(top, c.speed())
			low = minf(low, c.upright())
			if c.global_position.x > 40.0:
				break
		print("    %s: top %.1f m/s, %.0f m, upright %.2f, head %s car %s" % [kind, top, c.global_position.distance_to(start), low, pl.head(), c.to_local(pl.head())])
		check(top > float(Car.KINDS[kind].fast) * 0.55, "%s: it gets up to speed" % kind)
		check(low > 0.95, "%s: it stays level" % kind)
		check(c.to_local(pl.head()).distance_to(c.eye()) < 0.03, "%s: you sit in it" % kind)
		pl.hands[1].forced_trigger = 0.0
		pl.hands[0].forced_trigger = 1.0
		await wait(3.0)
		check(c.speed() < 0.5, "%s: it brakes (%.2f)" % [kind, c.speed()])
		pl.hands[0].forced_trigger = 0.0
		c.leave()
		await wait(0.5)
		check(not c.driven() and pl.global_position.distance_to(c.global_position) < 4.0 and pl.global_position.y < 0.5, "%s: and you get out" % kind)
		c.global_position = Vector3(0, -5, 0)
		c.gone = true
		c.collision_layer = 0


## Into the wall at a speed, and what it costs.
func _test_crash() -> void:
	var before := 0.0
	for speed: float in [5.0, 16.0, 40.0]:
		_fresh()
		var c := ready_car("race", Vector3(70, 0.03, 0))
		off_we_go(c)
		c.wake()
		await wait(0.3)
		var heard := [0.0]
		var ear := func(_p: Vector3, loud: float) -> void: heard[0] = maxf(heard[0], loud)
		pl.noise.connect(ear)
		before = pl.health.hp[BodyHealth.Part.THORAX]
		for i in 72 * 6:
			if i < 8 or c.last_hit > 1.0 and i < 200:
				c.linear_velocity = Vector3(speed, c.linear_velocity.y, 0)
			await physics_frame
		pl.noise.disconnect(ear)
		var lost: float = before - pl.health.hp[BodyHealth.Part.THORAX]
		print("    at %.0f m/s: chest %.0f, dents %d, cracks %d, heard %.2f, driven %s, upright %.2f, at %s, player %s" % [speed, lost, c.model.dents.size(), c.model.cracks.size(), heard[0], c.driven(), c.upright(), c.global_position, pl.global_position])
		if speed < 6.0:
			check(lost <= 0.0, "a bump doesn't hurt")
		elif speed < 20.0:
			check(lost > 0.0 and c.driven() and not c.model.dents.is_empty(), "your chest hits the wheel, and it has a dent")
			check(heard[0] > 0.8, "she can't miss that")
		else:
			check(not c.driven() and lost > 0.0, "through the windscreen")
			check(pl.health.dead or pl.global_position.y < 3.0, "and onto the floor")


## A hand of yours, at a place, for a number of ticks.
func hold_at(i: int, at: Vector3, ticks := 1) -> void:
	for n in ticks:
		pl.hands[i].global_position = at
		await physics_frame


func give(i: int, kind: String) -> Item:
	var item: Item = game._add_item(kind, pl.hands[i].global_position)
	item.grab(pl.hands[i])
	pl.hands[i].item = item
	pl.hands[i].forced_grip = true
	pl.hands[i].gripping = true
	return item


func _test_repair() -> void:
	var c := cars.one("race")
	check(c.missing() == 1 + int(c.bolted[2] <= 0.0) and not c.motor, "it starts as a wreck")
	c.bolted.assign([0.0, 1.0, 1.0, 1.0])
	c.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, 0.03, 0))
	pl.put(Vector3(-2, 0.05, -1.4), 0.0)
	await wait(0.3)
	give(1, "car_wheel")
	await hold_at(1, cars.hub(c, 0), 4)
	check(c.bolted[0] > 0.0 and pl.hands[1].item == null, "the wheel goes on")
	pl.hands[1].forced_grip = true
	var n := 0
	while c.bolted[0] < 1.0 and n < 900:
		n += 1
		var turn := n * 0.12
		await hold_at(1, cars.hub(c, 0) + Vector3(-0.05, 0.25 * sin(turn), 0.25 * cos(turn)))
	pl.hands[1].forced_grip = false
	check(c.bolted[0] >= 1.0, "and is screwed tight by hand (%.1f s)" % (n / 72.0))
	# The tail up.
	pl.put(Vector3(0, 0.05, 3.2), 0.0)
	await wait(0.2)
	var low := c.global_transform * Vector3(0, 0.45, 2.3)
	for h in pl.hands:
		h.forced_grip = true
	for i in 60:
		for h in pl.hands:
			h.global_position = low + Vector3(-0.4 + 0.8 * h.index, 0.006 * i, 0)
		await physics_frame
	for h in pl.hands:
		h.forced_grip = false
	check(c.propped, "both hands lift its tail, and it stays up")
	await wait(0.3)
	give(0, "car_motor")
	await hold_at(0, c.to_global(Cars.MOTOR), 4)
	check(c.motor and c.wires == 0, "the motor goes in from below")
	await wait(0.1)
	check(cars.wires.visible, "and has three loose wires")
	var hp: float = pl.health.hp[BodyHealth.Part.L_ARM]
	await _connect(cars.wires, 0, 1)
	check(pl.health.hp[BodyHealth.Part.L_ARM] < hp and c.wires == 0, "the wrong terminal bites")
	await wait(1.2)
	for i in 3:
		await _connect(cars.wires, i, i)
	check(c.wires == 3, "all three connected")
	cars.prop(c, false)
	await wait(0.5)
	check(not c.propped and c.upright() > 0.98 and c.runs(), "back on its wheels, and it would run")
	give(1, "car_panel")
	var many := c.model.dents.size()
	await hold_at(1, c.to_global(Vector3(-1.05, 0.6, 0)), 3)
	check(c.model.dents.size() < many, "sheet metal takes out dents")
	give(1, "car_glass")
	await hold_at(1, c.to_global(CarModel.v(CarModel.facts.race.g_wind.mid)), 3)
	check(c.model.cracks.is_empty(), "a new windscreen")
	for kind: String in ["car_boost", "car_quiet", "car_glow"]:
		give(1, kind)
		await hold_at(1, c.to_global(Vector3(-1.05, 0.6, 0.4)), 3)
	check(c.extras.size() == 3, "all three upgrades")


func _connect(w: Wires, from: int, to: int, round_ := Vector3.ZERO) -> void:
	pl.hands[0].forced_grip = true
	await hold_at(0, w.to_global(w.tips[from]), 3)
	if round_ != Vector3.ZERO:  # not past the other one
		for i in 40:
			await hold_at(0, w.to_global(w.tips[from].lerp(w.sockets[to] + round_, 0.15)))
	for i in 30:
		await hold_at(0, w.to_global(w.tips[from].lerp(w.sockets[to], 0.12)) if w._held[0] >= 0 else pl.hands[0].global_position)
	pl.hands[0].forced_grip = false
	await wait(0.1)


## The city car pulls the van, and something heavy.
func _test_tow() -> void:
	var c := ready_car("city", Vector3(-60, 0.03, 0))
	var v := cars.one("van")
	v.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-66.5, 0.03, 0))
	pl.put(Vector3(-63.2, 0.05, 1.2), 0.0)
	await wait(0.3)
	give(1, "thread")
	await hold_at(1, cars.hook(c, true), 3)
	pl.hands[1].forced_trigger = 1.0
	await hold_at(1, cars.hook(c, true), 3)
	pl.hands[1].forced_trigger = 0.0
	await hold_at(1, cars.hook(v, false), 3)
	pl.hands[1].forced_trigger = 1.0
	await hold_at(1, cars.hook(v, false), 3)
	pl.hands[1].forced_trigger = 0.0
	check(not cars.link.is_empty() and cars.link.to == v, "tied to each other")
	pl.hands[1].item.queue_free()
	pl.hands[1].lose_item()
	off_we_go(c)
	var was := v.global_position.x
	pl.hands[1].forced_trigger = 1.0
	await wait(7.0)
	pl.hands[1].forced_trigger = 0.0
	print("    pulled %.0f m, gap %.1f, upright %.2f %.2f" % [v.global_position.x - was, c.global_position.distance_to(v.global_position), c.upright(), v.upright()])
	check(v.global_position.x - was > 12.0, "the van comes along")
	check(v.upright() > 0.95 and c.upright() > 0.95, "and both stay level")
	# Things in the van.
	c.leave()
	cars.drop_link()
	v.linear_velocity = Vector3.ZERO
	v.cockpit.brake = 1.0
	await wait(0.6)
	var item: Item = game._add_item("shard", v.to_global(Vector3(0, 1.0, 1.0)))
	await wait(1.5)
	check(v.cargo.any(func(a: Array) -> bool: return a[0] == item), "what you put in it stays in it (%s)" % v.to_local(item.global_position))
	v.global_position += Vector3(5, 0, 0)
	await wait(0.1)
	check(v.inside(item.global_position), "and comes along")


func _test_garage() -> void:
	var g := cars.garage
	var h := Kitchen.HOME
	check(not g.ready_ and not g.holds(h + Vector3(0, 1, -8)), "there is none at first")
	pl.put(h + Vector3(1.6, 0.05, -1.9), 0.0)
	await wait(0.3)
	var drill := give(0, "hand_drill")
	var n := 0
	var tired := 0.0
	pl.hands[1].forced_grip = true
	while not g.ready_ and n < 72 * 90:
		n += 1
		var left := pl.hands[0]
		left.global_basis = Gadgets.aim(left).inverse() * left.global_basis  # it points at the wall
		left.global_position = h + Vector3(1.6, 1.2, -1.93)
		if n % 72 == 0:
			tired = maxf(tired, 100.0 - pl.health.stamina)
		var turn := n * 0.16
		pl.hands[1].global_position = drill.to_global(Vector3(0.1, 0.16 * sin(turn), 0.05 + 0.16 * cos(turn)))
		await physics_frame
	pl.hands[1].forced_grip = false
	print("    drilled %.2f in %.0f s, stamina down by %.0f" % [g.drilled, n / 72.0, tired])
	check(g.ready_, "you drill through")
	check(pl.hands[0].item == null, "and the drill is finished")
	await wait(1.0)
	# Walk in.
	pl.put(h + Vector3(1.6, 0.05, -4.4), 0.0)
	await wait(0.5)
	check(g.holds(pl.head()) and pl.global_position.y > -0.2, "you are in the garage")
	check(not game.nest.at_home(), "and that isn't the nest")
	check(not game.den.powered(), "no current yet")
	pl.put(h + GarageRoom.BOX * Vector3(1, 0, 1) + Vector3(0.1, 0.05, -1.3), PI)
	await wait(0.2)
	var hp: float = pl.health.hp[BodyHealth.Part.L_ARM]
	await _connect(g.wires, 0, 1)
	check(pl.health.hp[BodyHealth.Part.L_ARM] < hp - 10.0, "the wrong one hurts")
	pl.health.from_dict(BodyHealth.new().to_dict())
	await wait(1.0)
	await _connect(g.wires, 0, 0, Vector3(0, 0, -0.35))
	await _connect(g.wires, 1, 1, Vector3(0, 0, -0.35))
	check(g.mains and game.den.powered(), "the outlet powers the nest")
	# Drive in from the kitchen, and turn round.
	var c := ready_car("race", Vector3(h.x + 24.0, 0.03, h.z + GarageRoom.PLATE.z), PI / 2.0)
	off_we_go(c)
	c.charge = 0.5
	for i in 72 * 9:
		var x := c.global_position.x - h.x
		pl.hands[1].forced_trigger = 0.35 if x > 6.0 and c.speed() < 8.0 else (0.2 if x > -2.5 and c.speed() < 3.0 else 0.0)
		pl.hands[0].forced_trigger = 1.0 if x < -3.4 or x < 9.0 and c.speed() > 5.0 else 0.0
		await physics_frame
		if x < -3.4 and c.speed() < 0.2:
			break
	pl.hands[0].forced_trigger = 0.0
	pl.hands[1].forced_trigger = 0.0
	print("    parked at %s, dents %d" % [c.global_position - h, c.model.dents.size()])
	check(g.holds(c.global_position), "the door opens, and the car is inside")
	c.leave()
	await wait(3.0)
	check(g.gate < 0.1 or g.want == 0.0, "the door comes down behind you")
	g._start_turn(pl.hands[0])
	await wait(4.5)
	check(absf(angle_difference(c.yaw(), -PI / 2.0)) < 0.2, "the lid turns it round")
	await wait(3.0)
	check(c.charge > 0.5, "and it charges")
	pl.put(h + Vector3(0, 0.05, 0), 0.0)
	await wait(0.3)
	check(game.nest.at_home(), "the nest is still the nest")


func _test_save() -> void:
	var c := ready_car("van", Vector3(0, 0.03, 0), 0.4)
	c.model.dent(Vector3(1, 0.6, 0), Vector3(-1, 0, 0), 0.2, 0.6)
	c.crushed = 2
	c.charge = 0.4
	c.extras = {"glow": true}
	cars.garage.drilled = 0.6
	var wrote := cars.to_dict()
	var f := ConfigFile.new()
	f.set_value("a", "b", wrote)
	var back := ConfigFile.new()
	back.parse(f.encode_to_text())
	game.start(Friend.Mode.HUNTER)
	check(cars.one("van").crushed == 0 and cars.garage.drilled == 0.0, "a new run starts anew")
	cars.from_dict(back.get_value("a", "b"))
	c = cars.one("van")
	check(c.crushed == 2 and absf(c.charge - 0.4) < 0.01 and c.motor and c.missing() == 0 and c.extras.glow, "its state comes back")
	check(c.global_position.length() < 0.2 and c.model.dents.size() > 0, "where it was, with its dents")
	check(absf(cars.garage.drilled - 0.6) < 0.01, "and how far you had drilled")
