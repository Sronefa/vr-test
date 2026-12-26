extends "res://tools/shots.gd"
## Strips of her changing pose, from two sides: tools/change_shots.gd -- FOLDER [kneel|chair|floor] [CHARACTER]
## Needs --fixed-fps, because it only draws the frames it saves.

const EVERY := 13  # frames between two pictures

var cam := Camera3D.new()
var fr: Friend


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 2:
		Character.chosen = args[2]
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	fr = game.friend
	var k := Kitchen.K
	await wait(0.3)
	game.start(Friend.Mode.CLUELESS)
	game._hint.visible = false
	game.player.global_position = Vector3(-60, 0.05, 30)
	game.player.fx.visible = false
	fr.enabled = false
	fr.stage(Vector3(-8, 0, 2) * k, Vector3(40, 0, 2) * k, 0.0)
	game.add_child(cam)
	cam.far = 160 * k
	cam.fov = 42
	var ground := Toon.box(Vector3(80, 0.2, 80) * k, Toon.mat(Color("8899aa")))
	ground.position.y = -0.1 * k
	game.add_child(ground)
	await wait(1.0)
	fr.body.look_at_point = fr.body.ground + Vector3(30, 1, 0) * k
	await call("_" + (args[1] if args.size() > 1 else "kneel"))
	quit()


func _kneel() -> void:
	for goal: float in [1.0, 0.0]:
		fr._crouch_goal = goal
		await _strip("kneel_down" if goal > 0.0 else "kneel_up", 14)


## Down on something as high as a chair, and up again.
func _chair() -> void:
	for up in 2:
		await _strip("chair_up" if up else "chair_down", 10, func(t: float) -> void:
			fr.body.sit = smoothstep(0.0, 1.0, 1.0 - t if up else t)
			for i in 2:
				fr.body.feet[i] = fr._foot_home(i) + fr._forward() * 4.0 * Kitchen.K * fr.body.sit)


## Down on the floor with her knees up, and up again.
func _floor() -> void:
	for up in 2:
		await _strip("floor_up" if up else "floor_down", 12, func(t: float) -> void:
			fr.body.lounge = smoothstep(0.0, 1.0, 1.0 - t if up else t)
			for i in 2:
				fr.body.feet[i] = fr._foot_home(i) + fr._forward() * Visit.DRAWN_UP * Kitchen.K * fr.body.lounge)


func _strip(file: String, count: int, drive := Callable()) -> void:
	for n in count:
		paused = true
		for part in game.kitchen.get_children():
			if part is Node3D:
				part.visible = false
		RenderingServer.render_loop_enabled = true
		for side in 2:
			var middle := fr.body.ground + Vector3(0, 10.5, 0) * Kitchen.K
			cam.look_at_from_position(middle + (Vector3(6, 3, 38) if side == 0 else Vector3(24, 4, -28)) * Kitchen.K, middle)
			cam.current = true
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var shown := root.get_texture().get_image()
			shown.save_jpg(out.path_join("%d_%s_%02d.jpg" % [side, file, n]))
		RenderingServer.render_loop_enabled = false
		paused = false
		for i in EVERY:
			if drive.is_valid():
				drive.call(minf(1.0, (n * EVERY + i + 1.0) / ((count - 1) * EVERY)))
			await physics_frame
