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
func _scene(plan: String, kind := "city", every := 1.2, most := 26.0, place := "front", fate := "") -> void:
	var f: Friend = game.friend
	var c := whole(kind, Vector3(-30, 0.03, -4), 0.6)
	c.enter(place)
	c.cockpit.curtains = 1.0
	f.stage(Vector3(-30, 0, 22), c.global_position, 0.0)
	f.enabled = true
	f.knows = true
	f._set_state(Friend.State.ROUTINE)
	var t: VanTrick = game.van_trick
	t.asked = plan
	t.doom = fate
	t.sure = true
	t.come(c, ["go"])
	var n := 0
	var spent := 0.0
	# "skip" leaves out what is the same in all of them.
	while "skip" in OS.get_cmdline_user_args() and not (t.steps.size() > 0 and (t.steps[0] in ["put", "lips", "carry", "shake", "over", "kick"])):
		await wait(0.1)
	while spent < most and (not t.steps.is_empty() or place == "bed") and not game.player.health.dead:
		await wait(every if game.captivity != null or t.steps.is_empty() or t.steps[0] not in ["reach", "go", "lift"] else 2.4)
		spent += every
		if t.steps.is_empty() and place != "bed":
			break
		var doing: String = t.steps[0] if not t.steps.is_empty() else "captivity"
		print("SAY %02d %s %.1f car %s eye room %.2f hp %s" % [n, doing, t.time, c.global_position.round(), f.body.eye_room(game.player.eyes()), game.player.health.hp])
		var at := c.global_position
		var side := f._forward().cross(Vector3.UP)
		var far := 22.0 if at.y > 20.0 else 17.0
		var signs: Array = game.player.camera.get_children().filter(func(x: Node) -> bool: return x is Node3D and x.visible)
		for x: Node3D in signs:
			x.scale = Vector3.ONE * 0.001
		await close("%s_%02d_out" % [plan, n], at + (f._forward() * 0.8 - side * 0.8).normalized() * far + Vector3(0, 5.0, 0), at + Vector3(0, 1.5, 0), 62.0)
		for x: Node3D in signs:
			x.scale = Vector3.ONE
		var pl: Player = game.player
		pl.camera.current = true
		var way := (f.body.rig.eye(1) * Kitchen.K - pl.head()) if c.held or n % 2 == 1 or game.captivity != null else -c.global_basis.z
		if doing in ["poke", "hook", "pour", "tip", "bowl"]:
			way = c.to_global(VanTrick.REAR + Vector3(0, 0, 0.5)) - pl.head()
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


func _fingers() -> void:
	await _scene("fingers", "van", 1.0, 40.0, "bed")


func _mouth() -> void:
	await _scene("mouth", "van", 1.0, 40.0, "bed", "spat")


func _toilet() -> void:
	await _scene("toilet", "van", 1.3, 48.0, "bed")


## You come down the kitchen as fast as it goes. `after`: how often she has missed you by then.
func _chase_scene(name: String, kind: String, after: int, her: Vector3) -> void:
	var pl: Player = game.player
	pl.made_up_headset = true
	pl.reset(Kitchen.HOME, 0.0)
	var f: Friend = game.friend
	var c := whole(kind, Vector3(-95, 0.03, 0), -PI / 2.0)
	c.enter("front")
	c.turn_key()
	c.cockpit.brake = 0.0
	c.cockpit.gear = 2
	f.stage(her, Vector3(-60, 0, 0), 0.0)
	f.enabled = true
	f.knows = true
	f._set_state(Friend.State.ROUTINE)
	await wait(0.4)
	var t: VanTrick = game.van_trick
	t.sure = true
	t.come(c, ["chase"])
	t.dodges = after
	pl.hands[1].forced_trigger = 1.0
	for n in 26:
		await wait(0.35)
		if c.held or c.global_position.x > 90.0:
			pl.hands[1].forced_trigger = 0.0
		print("SAY %02d %s %.1f foot %d %s low %s car %s %.1f m/s hp %s" % [n, t.steps, t.time, t._foot, t._foot_kind, t.low, c.global_position.round(), c.speed(), pl.health.hp])
		if n % 2 == 1:
			await close("%s_%02d_out" % [name, n], c.global_position + Vector3(-9, 7, 13), c.global_position + Vector3(4, 1.5, 0), 70.0)
			pl.camera.current = true
			await mine_now("%s_%02d_you" % [name, n])


func mine_now(file: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(file + ".jpg"), 0.93)


func _block() -> void:
	await _chase_scene("block", "race", 0, Vector3(0, 0, 14))


func _crawl() -> void:
	await _chase_scene("crawl", "van", 3, Vector3(-20, 0, 16))
