extends SceneTree
## Saves pictures of key moments to the folder given after "--".

var game: Node3D
var out := ""


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()


func shot(file: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	var cam := Camera3D.new()
	if from != Vector3.INF:
		game.add_child(cam)
		cam.look_at_from_position(from, at)
		cam.far = 160.0 * Kitchen.K
		cam.fov = 70.0
		cam.current = true
		game.player.fx.visible = false
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	game.player.camera.current = true
	cam.queue_free()


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func look(at: Vector3) -> void:
	var pl: Player = game.player
	pl.origin.rotation.y = 0.0
	pl.camera.look_at(at)
	pl._pitch = pl.camera.rotation.x


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var fr: Friend = game.friend
	await wait(1.0)
	var k := Kitchen.K
	await shot("1_menu")
	await shot("2_kitchen", Vector3(37, 40, 28) * k, Vector3(-6, 6, -8) * k)
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	var spot := Vector3(-30, 0.05, 14)
	pl.global_position = spot
	fr.stage(Vector3(-8, 0, -8) * k, spot, 0.0)
	fr.body.stare = 1.0
	await wait(1.5)
	look(Vector3(-23, 48, -18))
	await shot("3_seen")
	fr.enabled = true
	fr._since_hunt = 0.0
	fr.suspicion.see(1.0, spot, 5.0)
	for i in 72 * 20:
		await physics_frame
		if fr.state == Friend.State.STOMP and fr._time > 0.75:
			break
	look(fr.body.feet[fr._stomp_foot] + Vector3(0, 0, -1.0))
	await shot("4_stomp")
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	fr._place_at(Vector3(-28, 0, 16), 0.0)
	pl.global_position = Vector3(-28, 0.05, 0)
	await wait(0.2)
	fr.body.feet[0] = Vector3(-27.65 - Footprint.HALF.x, 0, 0)
	fr._land_foot(0, Friend.STOMP_FORCE, "stomp")
	await wait(1.0)
	look(pl.head() - pl.prone_dir * 2.0 + Vector3(0, 0.1, 0))
	await wait(0.2)
	await shot("5_pinned")
	fr.pin.keep_chance = 1.0
	fr.pin.elapsed = 8.9
	fr.pin.still = -100.0
	await wait(9.9)
	look(Kitchen.DOLLHOUSE + Vector3(0, 1.6, 3))
	await wait(0.4)
	await shot("6_dollhouse")
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.global_position = Vector3(-57, 0.05, -72)
	fr.stage(Vector3(-57, 0, -14.3), Vector3(-57, 0.5, -72), 1.0)
	await wait(2.5)
	look(fr.body.eye() - Vector3(0, 4, 0))
	await shot("7_peek")
	pl.global_position = Kitchen.HOME + Vector3(2.6, 0, 0)
	look(Vector3(-20, 8, 20))
	fr.stage(Vector3(-22, 0, 8) * k, Vector3(-40, 0, 15) * k, 0.0)
	await wait(0.5)
	await shot("8_from_home")
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	fr._place_at(Vector3(30, 0, 22) * k, 0.0)
	fr.hungry = true
	pl.global_position = Friend.UNDER_TABLE + Vector3(-26, 0.05, -14)
	await wait(22.0)
	look(Friend.UNDER_TABLE + Vector3(0, 7, 0))
	await shot("a_meal")
	await shot("b_meal_side", Vector3(-6, 24, 34) * k, Vector3(16, 12, 14) * k)
	fr.enabled = false
	fr.body.sit = 0.0
	game.clock = 890.0
	game._set_daylight()
	pl.global_position = Vector3(-105, 0.05, 60)
	look(Vector3(-20, 30, 0))
	await shot("9_evening")
	quit()
