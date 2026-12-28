extends "res://tools/shots.gd"
## Pictures of the toy cars: tools/car_shots.gd -- FOLDER [around | open | wrecks | inside]

const VIEWS := [[35, 0.25], [145, 0.25], [-35, 0.35], [-145, 0.35], [90, 0.12], [0, 0.1], [180, 0.12], [60, 1.0]]
const SPOT := Vector3(0, 0.02, -2)

var cars := {}


func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	game.player.global_position = SPOT * Kitchen.K + Vector3(0, 0.05, 30)
	var parts := OS.get_cmdline_user_args().slice(1)
	for kind: String in ["race", "van", "city"]:
		if ("race" in parts or "van" in parts or "city" in parts) and kind not in parts:
			continue
		var car := CarModel.new()
		game.add_child(car)
		car.setup(kind)
		car.position = SPOT * Kitchen.K
		car.visible = false
		cars[kind] = car
	game._hint_time = 0.0
	for part: String in ["around", "wheels", "open", "wrecks"]:
		if part in parts:
			for kind: String in cars:
				for other: String in cars:
					cars[other].visible = other == kind
				await call("_" + part, cars[kind])
	quit()


func view(file: String, car: CarModel, turn: float, high: float, far := 10.5) -> void:
	var a := deg_to_rad(turn)
	var from := Vector3(sin(a) * cos(high), sin(high), -cos(a) * cos(high)) * far
	var mid := car.position + Vector3(0, car.size().size.y * 0.5, 0)
	await close(file, mid + from, mid, 36.0)


func close(file: String, from: Vector3, at: Vector3, fov: float) -> void:
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.look_at_from_position(from, at)
	cam.near = 0.02
	cam.cull_mask &= ~FaceGoo.HIDDEN
	cam.far = 160.0 * Kitchen.K
	cam.fov = fov
	cam.current = true
	game.player.fx.visible = false
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(file + ".jpg"), 0.93)
	game.player.camera.current = true
	cam.queue_free()


func _around(car: CarModel) -> void:
	for i in VIEWS.size():
		await view("%s_%d" % [car.kind, i], car, VIEWS[i][0], VIEWS[i][1])


func _open(car: CarModel) -> void:
	car.watch(car.global_position)
	for door: String in car.open:
		car.swing(door, 1.0)
	car.show_lights(true, true)
	await view("%s_open_front" % car.kind, car, 40, 0.35)
	await view("%s_open_back" % car.kind, car, 160, 0.3)


func _wrecks(car: CarModel) -> void:
	car.dent(Vector3(-0.6, 0.6, -2.1), Vector3(0.2, 0, 1), 0.3, 0.8)
	car.dent(Vector3(0.95, 0.7, 0.4), Vector3(-1, 0, 0), 0.22, 0.7)
	car.dent(Vector3(-0.95, 0.6, 1.2), Vector3(1, 0, -0.2), 0.2, 0.6)
	car.hang("bumper", 1)
	car.hang("mirror_l", 2)
	car.crack("g_wind", Vector2(0.2, 0.0), 0.6)
	car.goo = 0.5
	car.show_goo()
	await view("%s_dents" % car.kind, car, -30, 0.3)
	await view("%s_dents2" % car.kind, car, 50, 0.3)
	car.flatten(0.9, Vector2(0.0, 0.0))
	await view("%s_flat" % car.kind, car, -40, 0.3)


func _wheels(car: CarModel) -> void:
	var at := car.position + car.wheels[1].position
	await close("%s_wheel" % car.kind, at + Vector3(2.0, 0.3, -1.0), at, 36.0)
	at = car.position + car.wheels[0].position
	car.steer(0.5)
	await close("%s_wheel2" % car.kind, at + Vector3(-2.0, 0.3, -1.0), at, 36.0)
