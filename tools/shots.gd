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
		cam.far = 200.0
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
	await shot("1_menu")
	await shot("2_kitchen", Vector3(37, 40, 28), Vector3(-6, 6, -8))
	await shot("3_front", Vector3(-6, 24, 16), Vector3(2, 18, -11))
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.global_position = Vector3(-10, 0.05, 6)
	fr.stage(Vector3(-8, 0, -11), Vector3(-10, 0, 6), 0.0)
	fr.body.angry = 1.0
	await wait(1.5)
	look(Vector3(-8.5, 15, -9))
	await shot("4_seen")
	fr.enabled = true
	fr.suspicion.value = 100.0
	for i in 72 * 12:
		await physics_frame
		if fr.state == Friend.State.STOMP and fr._time > 0.75:
			break
	look(fr.body.feet[fr._stomp_foot] + Vector3(0, 0, -1.0))
	await shot("5_stomp")
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	fr._place_at(Vector3(-10, 0, 6), 0.0)
	pl.global_position = Vector3(-10, 0.05, 0)
	await wait(0.2)
	fr.body.feet[0] = Vector3(-10.7, 0, 0)
	fr._land_foot(0, Friend.STOMP_FORCE, "stomp")
	await wait(1.0)
	look(pl.head() - pl.prone_dir * 2.0 + Vector3(0, 0.1, 0))
	await wait(0.2)
	await shot("6_pinned")
	await shot("7_pinned_side", pl.head() + Vector3(2.5, 2.0, 2.5), pl.head() - pl.prone_dir)
	fr.pin.keep_chance = 1.0
	fr.pin.elapsed = 8.9
	fr.pin.still = -100.0
	await wait(7.0)
	look(fr.body.eye())
	await wait(1.0)
	await shot("8_dollhouse")
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.global_position = Vector3(-10, 0.05, -26)
	fr.stage(Vector3(-10, 0, -13), Vector3(-10, 0.5, -26), 1.0)
	await wait(2.5)
	look(fr.body.eye())
	await shot("9_peek")
	quit()
