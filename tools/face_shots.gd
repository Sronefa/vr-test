extends "res://tools/shots.gd"
## Her face up close: tools/face_shots.gd -- FOLDER [evelyn|kafka]
## Eyes at you while her head lags behind, a line of speech, and the smile as it grows.
## Needs --fixed-fps 72: nothing is drawn between the pictures.


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Character.chosen = args[1] if args.size() > 1 else "evelyn"
	RenderingServer.render_loop_enabled = false
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var fr: Friend = game.friend
	var k := Kitchen.K
	await wait(0.3)
	game.start(Friend.Mode.HUNTER)
	game._hint.visible = false
	fr.enabled = false
	game.player.global_position = Vector3(-60, 0.05, 30)
	var at := Vector3(-8, 0, 10) * k
	var ahead := at + Vector3(-40, 14, 0) * k
	fr.stage(at, ahead, 0.0)
	await wait(1.5)
	var b := fr.body
	var face := b.eye() + Vector3(0, -0.6, 0) * k
	var from := face + Vector3(-4.6, -1.4, 0) * k
	# Unaware: her eyes wander around what she looks at.
	for i in 3:
		await wait(1.1)
		await _still("1_wander%d" % i, from, face)
	# Her eyes go first and stay on the place, her head barely moves.
	fr.set_physics_process(false)
	b.neck_speed = 0.0
	for spot: Array in [["left", Vector3(-9, -1, 6)], ["right", Vector3(-9, -1, -6)], ["down", Vector3(-9, -7, 0)], ["at_us", Vector3(-4.6, -1.4, 0)]]:
		b.look_at_point = face + (spot[1] as Vector3) * k
		for i in 40:
			b.pose(1.0 / 72.0, false)
			await physics_frame
		await _still("2_eyes_" + spot[0], from, face)
	fr.cut_in("Oh, look at you. So small. Did you think I would never find you?", 3.0)
	for i in 14:
		for j in 9:
			b.pose(1.0 / 72.0, false)
		await _still("3_talk%02d" % i, from, face)
	for i in 100:
		b.pose(1.0 / 72.0, false)
	for i in 4:
		b.living.smile = i / 3.0
		b.hostile = true
		b.living._blink = 2.0
		b.pose(1.0 / 72.0, false)
		await _still("4_smile%d" % i, from, face)
	quit()


func _still(file: String, from: Vector3, at: Vector3) -> void:
	paused = true
	RenderingServer.render_loop_enabled = true
	await shot(file, from, at)
	RenderingServer.render_loop_enabled = false
	paused = false
