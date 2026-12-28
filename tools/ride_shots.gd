extends "res://tools/car_shots.gd"
## Pictures of the toy cars in use, from your own eyes and from outside:
## tools/ride_shots.gd -- FOLDER [seat | van | homes | garage | repair]

const RIDES := ["seat", "van", "homes", "garage", "repair"]


func _run() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://ride_shots.cfg"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	for part in OS.get_cmdline_user_args().slice(1):
		if part in RIDES:
			game.player.reset(Kitchen.HOME, 0.0)
			game.start(Friend.Mode.CLUELESS)
			game.friend.enabled = false
			game.friend.stage(Vector3(6, 0, -13) * Kitchen.K, Vector3(6, 14, -30) * Kitchen.K, 0.0)
			await call("_" + part)
	quit()


func whole(kind: String, at: Vector3, yaw: float) -> Car:
	var c: Car = game.cars.one(kind)
	c.bolted.assign([1.0, 1.0, 1.0, 1.0])
	c.motor = true
	c.wires = 3
	c.charge = 0.8
	c.freeze = true
	c.model.dirty(0.0)
	c.fixed_glass()
	c.model.dents.clear()
	c.model.hang("bumper", 0)
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	c.show_state()
	return c


## What you see: `way` in degrees from straight ahead, to the left and up.
func mine(file: String, way: Vector2, fov := 78.0) -> void:
	var pl: Player = game.player
	pl.camera.current = true
	pl._pitch = deg_to_rad(way.y)
	pl.camera.rotation = Vector3(deg_to_rad(way.y), deg_to_rad(way.x), 0)
	pl.camera.fov = fov
	game._hint_time = 0.0
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(file + ".png"))


func _seat() -> void:
	for kind: String in ["race", "van", "city"]:
		var c := whole(kind, Vector3({"race": -75, "van": -60, "city": -45}[kind], 0.03, 0), -PI / 2.0)
		c.enter("front")
		c.turn_key()
		await wait(0.6)
		await mine(kind + "_seat_ahead", Vector2(0, -6))
		await mine(kind + "_seat_dash", Vector2(-14, -32))
		await mine(kind + "_seat_aside", Vector2(-65, -14))
		await mine(kind + "_seat_back", Vector2(-150, -10))
		c.leave()


func _van() -> void:
	var c := whole("van", Vector3(-60, 0.03, 0), -PI / 2.0)
	for where: String in ["bench", "bed"]:
		c.enter(where)
		await wait(0.6)
		await mine("van_%s_a" % where, Vector2(0, -8))
		await mine("van_%s_b" % where, Vector2(60, -12))
		await mine("van_%s_c" % where, Vector2(-60, -12))
		c.leave()
		await wait(0.2)
		c.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-60, 0.03, 0))


func _homes() -> void:
	for kind: String in ["race", "van", "city"]:
		var c: Car = game.cars.one(kind)
		var out: Vector3 = {"race": Vector3(9, 2.4, 9), "van": Vector3(-7, 2.4, -11), "city": Vector3(8, 2.2, -8)}[kind]
		game.player.global_position = c.global_position + out + Vector3(3, -2.3, 0)
		await wait(0.4)
		await close("home_" + kind, c.global_position + out, c.global_position + Vector3(0, 0.6, 0), 50.0)


func _garage() -> void:
	var g: Garage = game.cars.garage
	var h := Kitchen.HOME
	var pl: Player = game.player
	pl.put(h + Vector3(1.4, 0.05, -0.6), 0.0)
	var drill: Item = game._add_item("hand_drill", pl.hands[1].global_position)
	drill.grab(pl.hands[1])
	pl.hands[1].item = drill
	pl.hands[1].forced_grip = true
	g.drilled = 0.4
	await wait(0.5)
	await mine("garage_1_drill", Vector2(0, -4))
	g._through(pl.hands[1])
	await wait(0.4)
	pl.put(h + Vector3(1.6, 0.05, -0.4), 0.0)
	await wait(0.5)
	await mine("garage_2_door", Vector2(0, -4))
	pl.put(h + GarageRoom.BOX * Vector3(1, 0, 1) + Vector3(0.1, 0.05, -1.5), PI)
	await wait(0.5)
	await mine("garage_3_wires", Vector2(0, -12))
	g._wire(2)
	g.mains = true
	game.den._light()
	whole("race", h + Vector3(-4.2, 0.05, -8.8), -PI / 2.0)
	whole("van", h + Vector3(-4.2, 0.03, -5.0), PI / 2.0)
	whole("city", h + Vector3(-4.2, 0.03, -12.6), PI / 2.0)
	pl.put(h + Vector3(2.9, 0.05, -3.8), 0.0)
	await wait(0.8)
	await mine("garage_4_inside", Vector2(38, -8), 88.0)
	pl.put(h + Vector3(-1.0, 0.05, -11.0), PI)
	await wait(0.4)
	await mine("garage_5_back", Vector2(-40, -6), 88.0)
	g.want = 1.0
	pl.put(h + Vector3(11.0, 0.05, -8.8), PI / 2.0)
	g._idle = -9.0
	await wait(1.6)
	await mine("garage_6_kitchen", Vector2(0, 2), 84.0)
	g.want = 0.0
	g.gate = 0.0
	g._move_gate()
	await close("garage_7_closed", h + Vector3(24.0, 5.5, 4.0), h + Vector3(4.5, 2.0, -6.0), 55.0)


func _repair() -> void:
	var c: Car = game.cars.one("race")
	c.global_transform = Transform3D(Basis(Vector3.UP, 0.3), Vector3(-60, 0.03, 0))
	game.player.put(Vector3(-55, 0.05, 6), 0.0)
	await wait(0.3)
	await close("repair_1_wreck", c.global_position + Vector3(4.5, 2.2, -5.5), c.global_position + Vector3(0, 0.5, 0), 42.0)
	game.cars.prop(c, true)
	c.motor = true
	c.wires = 1
	game.player.put(c.global_position + Vector3(2.0, 0.05, 3.0), 0.0)
	await wait(0.4)
	await close("repair_2_propped", c.global_position + Vector3(5.0, 1.0, 5.0), c.global_position + Vector3(0, 0.6, 0.8), 42.0)
	var m := c.to_global(Cars.MOTOR)
	await close("repair_3_wires", m + Vector3(0.25, -0.35, 1.25), m + Vector3(0, -0.12, 0), 62.0)
