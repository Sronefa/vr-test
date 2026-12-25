extends "res://tools/shots.gd"
## Pictures of the soft things in the house, with you in them: tools/cloth_shots.gd -- FOLDER


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var k := Kitchen.K
	await wait(0.3)
	game.start(Friend.Mode.HUNTER)
	game.friend.enabled = false
	await _crawl(Vector3(-9.0, 0, 24.9), Vector3(-8.8, 0, 24.95))
	pl.fx.get_parent().remove_child(pl.fx)
	game.add_child(pl.fx)
	await shot("a_mouth", Vector3(-10, 1.3, 23) * k, Vector3(-4, 0.3, 25.6) * k)
	await shot("b_above", Vector3(-6, 4.0, 19.5) * k, Vector3(-2.6, 0.2, 25.6) * k)
	await _crawl(Vector3(-7.0, 0, 25.2), Vector3(-3.0, 0, 25.6))
	await shot("c_lump", Vector3(-5, 1.6, 22.8) * k, Vector3(-3.4, 0.2, 25.6) * k)
	look(pl.head() + Vector3(1, 0.05, 0))
	await wait(0.1)
	await shot("d_eyes")
	await _crawl(pl.global_position / k, Vector3(-0.3, 0, 25.5))
	look(pl.head() + Vector3(-1, 0.1, 0.1))
	await wait(0.1)
	await shot("e_back")
	pl._set_prone(false, Vector3.RIGHT)
	await wait(0.8)
	await shot("f_standing", Vector3(-3, 1.4, 22.8) * k, Vector3(-0.6, 0.3, 25.6) * k)
	pl._set_prone(true, Vector3.LEFT)
	var fr: Friend = game.friend
	var mouth := Vector3(-7.4, 0, 25.3) * k
	fr.stage(mouth - Vector3(6 * k, 0, 0), mouth, 0.0)
	fr.body.yaw = -PI / 2.0
	for i in 40:
		fr.body.feet[1] = Vector3(-4.0 * k, 0.06, 25.5 * k)
		fr.body.foot_yaw[1] = -PI / 2.0
		fr.body.feet[0] = Vector3(-6.0 * k, 0, 21.5 * k)
		fr.body.ground = Vector3(-5.0, 0, 23.5) * k
		await physics_frame
	await shot("f_foot", Vector3(-3, 5, 18) * k, Vector3(-4, 0.8, 25.6) * k)
	look(pl.head() + Vector3(-1, 0.1, 0))
	await shot("f_foot_in")
	fr.stage(Vector3(32, 0, 22) * k, Vector3.ZERO, 0.0)
	pl.global_position = Vector3(74.5, 0.02, 23.0) * k
	pl._set_prone(true, Vector3.RIGHT)
	await wait(0.6)
	look(pl.head() + Vector3(1, 0.15, 0.3))
	await wait(0.1)
	await shot("g_laundry")
	pl.global_position = Vector3(1.0, 0.02, 22) * k
	pl._set_prone(false, Vector3.RIGHT)
	await wait(0.3)
	await shot("h_tablecloth", Vector3(1.0, 5, 26) * k, Vector3(4, 7, 18) * k)
	pl.global_position = Vector3(-20, 0.02, 45) * k
	await wait(0.3)
	await shot("i_wardrobe", Vector3(-6, 12, 62) * k, Vector3(9, 19, 66) * k)
	pl.global_position = Vector3(8, 3.4, 64) * k
	await shot("j_wardrobe_in", Vector3(4.5, 24, 69.5) * k, Vector3(9, 17, 62) * k)
	quit()


## On your belly from one place to another, in layout units.
func _crawl(from: Vector3, to: Vector3) -> void:
	var pl: Player = game.player
	pl.global_position = from * Kitchen.K + Vector3(0, 0.06, 0)
	pl._set_prone(true, (to - from).normalized())
	await wait(0.2)
	RenderingServer.render_loop_enabled = false
	for i in 600:
		var way := (to * Kitchen.K - pl.global_position) * Vector3(1, 0, 1)
		if way.length() < 0.2:
			break
		pl.velocity = way.normalized() * 2.0 + Vector3(0, -2, 0)
		pl.move_and_slide()
		await physics_frame
	RenderingServer.render_loop_enabled = true


## Nothing is drawn while time passes, which makes this many times faster.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true
