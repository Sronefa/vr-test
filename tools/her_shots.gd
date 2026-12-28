extends "res://tools/ride_shots.gd"
## Pictures of what she does with the toy cars: tools/her_shots.gd -- FOLDER [parts]


## Nothing is drawn while time passes. This needs --fixed-fps.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	for i in int(seconds * 72.0):
		await physics_frame
	RenderingServer.render_loop_enabled = true


func _run() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://her_shots.cfg"
	Character.chosen = "kafka" if "kafka" in OS.get_cmdline_user_args() else "evelyn"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	for part in OS.get_cmdline_user_args().slice(1):
		if has_method("_" + part):
			game.player.reset(Kitchen.HOME, 0.0)
			game.start(Friend.Mode.HUNTER)
			game.friend.enabled = false
			await call("_" + part)
	quit()


## You in a car, and she does `plan` with it: a picture from outside and one through your eyes
## every so often.
func _scene(plan: String, kind := "city", every := 1.2, most := 26.0) -> void:
	var f: Friend = game.friend
	var c := whole(kind, Vector3(-30, 0.03, -4), 0.6)
	c.enter("front")
	f.stage(Vector3(-30, 0, 22), c.global_position, 0.0)
	f.enabled = true
	f.knows = true
	f._set_state(Friend.State.ROUTINE)
	var t: CarTrick = f.tricks.filter(func(x: Trick) -> bool: return x is CarTrick)[0]
	t.asked = plan
	t.sure = true
	t.come(c, ["go"])
	var n := 0
	var spent := 0.0
	while spent < most and not t.steps.is_empty() and game.captivity == null:
		await wait(every)
		spent += every
		if t.steps.is_empty():
			break
		print("SAY %02d %s %.1f car %s eye room %.2f hp %s" % [n, t.steps[0], t.time, c.global_position.round(), f.body.eye_room(game.player.eyes()), game.player.health.hp])
		var at := c.global_position
		var side := f._forward().cross(Vector3.UP)
		var far := 22.0 if at.y > 20.0 else 17.0
		var signs: Array = game.player.camera.get_children().filter(func(x: Node) -> bool: return x is Node3D and x.visible)
		for x: Node3D in signs:
			x.visible = false
		await close("%s_%02d_out" % [plan, n], at + (f._forward() * 0.8 - side * 0.8).normalized() * far + Vector3(0, 5.0, 0), at + Vector3(0, 1.5, 0), 62.0)
		for x: Node3D in signs:
			x.visible = true
		var pl: Player = game.player
		pl.camera.current = true
		var way := (f.body.rig.eye(1) * Kitchen.K - pl.head()) if c.held or n % 2 == 1 else -c.global_basis.z
		pl.camera.look_at(pl.head() + way)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("%s_%02d_you.jpg" % [plan, n]), 0.93)
		pl.camera.rotation = Vector3.ZERO
		n += 1


func _pick() -> void:
	await _scene("pick")


func _play() -> void:
	await _scene("play")


func _trample() -> void:
	await _scene("trample")


func _kick() -> void:
	await _scene("kick", "city", 0.5, 8.0)
