extends "res://tools/shots.gd"
## Pictures of the mouse hole with everything in it, and of where you get it:
## tools/den_shots.gd -- FOLDER [den | screen | heists]


## Nothing is drawn while it waits, which takes a fraction of the time. Needs --fixed-fps.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	await wait(0.3)
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	pl.health.died.disconnect(game._on_died)
	var parts := OS.get_cmdline_user_args().slice(1)
	pl.global_position = Kitchen.HOME + Vector3(-3.4, 0.05, 0.3)
	await wait(0.3)
	if parts.is_empty() or "den" in parts:
		await _den()
	if parts.is_empty() or "screen" in parts:
		await _screen()
	if parts.is_empty() or "heists" in parts:
		await _heists()
	quit()


func _inside(file: String, from: Vector3, at: Vector3) -> void:
	await shot(file, Kitchen.HOME + from, Kitchen.HOME + at)


func furnish() -> void:
	for i: Item in get_nodes_in_group("items"):
		if i.kind in Item.DEN:
			i.queue_free()
	for f: Array in [["battery", Den.CRADLE + Vector3(0, 0.45, 0), PI / 2.0], ["den_tv", Vector3(-4.0, 0.7, -2.1), PI], ["den_console", Vector3(-2.5, 0.2, -2.0), PI - 0.3],
			["den_computer", Vector3(-1.9, 0.4, -2.1), PI + 0.2], ["den_printer", Vector3(-6.9, 0.6, 0.4), -PI / 2.0]]:
		var i: Item = game._add_item(f[0], Kitchen.HOME + f[1])
		i.rotation.y = f[2]
		i.uses = 1000
		if game.heists.loose.has(f[0]):
			game.heists.loose[f[0]] = true
			game.heists._items[f[0]] = i
	await wait(2.0)


func _den() -> void:
	await _inside("den_empty", Vector3(-1.0, 1.5, 1.6), Vector3(-6.5, 0.8, -1.0))
	await furnish()
	game._hint_time = 0.0
	await _inside("den_from_door", Vector3(-1.0, 1.6, 1.4), Vector3(-6.0, 0.7, -1.0))
	await _inside("den_from_bed", Vector3(-7.0, 1.7, -0.9), Vector3(-2.0, 0.6, 0.6))
	await _inside("den_battery", Vector3(-4.2, 1.1, 0.7), Vector3(-5.3, 0.3, 1.9))
	await _inside("den_printer", Vector3(-5.4, 1.1, 0.3), Vector3(-7.0, 0.5, 0.4))
	await _inside("den_machines", Vector3(-3.4, 1.1, -0.5), Vector3(-3.2, 0.3, -2.1))
	print("draws %d, triangles %d k" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _screen() -> void:
	await furnish()
	var den: Den = game.den
	game.player.global_position = Kitchen.HOME + Vector3(-4.0, 0.05, 0.6)
	var from := Vector3(-4.0, 1.0, -0.35)
	var at := Vector3(-4.0, 0.8, -2.1)
	for n in den.channels().size():
		if "games" in OS.get_cmdline_user_args():
			break
		den.channel = n
		den.change(0)
		game.friend._place_at(Den.CAMERAS[clampi(n - 5, 0, 3)][3] * Kitchen.K * Vector3(1, 0, 1), 0.6)
		await wait(6.0)
		for i in 30:
			await process_frame  # the hidden cameras need a few
		await _inside("tv_%d_%s" % [n, den.now()[0]], from, at)
	den.channel = 0
	den.change(0)
	for which in [1, 2, 3]:
		den.games.open(which)
		for i in 72 * 24:
			den.games.step(1.0 / 72.0, Vector2(sin(i * 0.02) * 0.6, 0.8 if which == 2 else 0.0), i % 45 == 0)
			if den.games.done > 0.0:
				break
		await wait(0.6)
		await _inside("game_%d" % which, from, at)


func _heists() -> void:
	var parts := OS.get_cmdline_user_args().slice(1)
	var k := Kitchen.K
	var pl: Player = game.player
	game.den.leave()
	for s: Array in [["heist_keys", Vector3(24, 0, 70), Hall.BOWL + Vector3(3.2, 0.7, 0.9), Hall.BOWL + Vector3(1.9, 0.35, 0)],
			["heist_shelf", Vector3(80, 0, 60), Vector3(84, 23, 62), Vector3(80, 18, 90)],
			["heist_tv", Vector3(80, 0, 60), Vector3(80.0, 22.9, 88.7), Vector3(77.9, 22.3, 90)],
			["heist_computer", Vector3(-20, 0, 60), Vector3(-13.3, 10.5, 86.0), Vector3(-12.5, 10.1, 87.2)],
			["heist_boot", Vector3(-20, 0, 60), Vector3(-34.5, 1.9, 70.5), Vector3(-37, 0.9, 78)],
			["heist_boot_inside", Vector3(-38, 0, 78), Vector3(-37.2, 0.7, 79.9), Vector3(-32.6, 0.3, 80.9)],
			["heist_junk", Vector3(-10, 0, 50), Vector3(8.2, 16.0, 47.2), Vector3(10.4, 15.1, 47.6)],
			["heist_remote", Vector3(80, 0, 60), Vector3(75.6, 7.7, 69.2), Vector3(74.6, 7.2, 67.6)]]:
		pl.global_position = s[1] * k + Vector3(0, 0.05, 0)
		pl.velocity = Vector3.ZERO
		await wait(0.3)
		if parts.size() < 2 or s[0] in parts:
			await shot(s[0], s[2] * k, s[3] * k)
