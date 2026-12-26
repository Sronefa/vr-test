extends "res://tools/shots.gd"
## What she does with a sock that moves, from your eyes and from outside:
## tools/sock_shots.gd -- FOLDER PLAN SOCK SECONDS SECONDS ...

var trick: SockTrick


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	seed(3)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var fr: Friend = game.friend
	await wait(0.3)
	game.start(Friend.Mode.HUNTER)
	fr.knows = true
	trick = fr.tricks.filter(func(t: Trick) -> bool: return t is SockTrick)[0]
	var sock: Sock = game.kitchen.smells.socks[int(args[2])]
	var way := sock.way()
	pl.global_position = sock.home.origin + way * 1.5 * Kitchen.K + Vector3(0, 0.05, 0)
	pl._set_prone(true, -way)
	fr._place_at(game.kitchen.lookout(sock.home.origin), 0.0)
	await wait(0.4)
	trick.sock = sock
	trick._called = true
	fr.perform(trick)
	trick.steps = Array(args[1].split(","))
	pl.fx.get_parent().remove_child(pl.fx)
	game.add_child(pl.fx)
	RenderingServer.render_loop_enabled = false
	var step := ""
	var taken := []
	for i in 72 * 90:
		await physics_frame
		if trick.steps.is_empty():
			break
		if trick.steps[0] != step:
			step = trick.steps[0]
			print("%6.2f  %s" % [i / 72.0, step])
		for n in range(3, args.size()):
			var want := args[n].split(":")
			if step == want[0] and trick._begun and (step != "trample" or trick._foot_from != Vector3.INF) and trick.time >= float(want[1]) and n not in taken:
				taken.append(n)
				RenderingServer.render_loop_enabled = true
				await _both("%s_%s" % [want[0], want[1]], sock)
				RenderingServer.render_loop_enabled = false
	print("done ", fr.state, " kept ", game.captivity != null, " at ", (pl.global_position / Kitchen.K), " health ", pl.health.hp)
	quit()


func _both(file: String, sock: Sock) -> void:
	paused = true
	var k := Kitchen.K
	var her := game.friend as Friend
	var mid := (sock.global_position + her.body.eye()) / 2.0
	mid.y = clampf(mid.y, 6.0 * k, 22.0 * k) if trick.steps[0] != "trample" else 5.0 * k
	# From whichever way has the most room for the camera.
	var up := Vector3(0, 5, 0) * k
	var best := Vector3.ZERO
	var most := 0.0
	for i in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * 24.0 * k + up
		var hit := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid, mid + way, Layers.WORLD))
		var room := 1.0 if hit.is_empty() else mid.distance_to(hit.position) / way.length() * 0.9
		room *= 1.0 + 0.3 * absf(way.normalized().dot(her._forward().cross(Vector3.UP)))
		if room > most:
			most = room
			best = way * minf(1.0, room)
	await shot(file + "_out", mid + best, mid)
	var pl: Player = game.player
	pl.fx.visible = true
	look(sock.mouth() if game.player.held else pl.head() - sock.way() + Vector3(0, 0.2, 0))
	await shot(file + "_eyes")
	paused = false
