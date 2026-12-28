extends "res://tools/den_shots.gd"
## What you see from your nest once she has found it:
## tools/gap_shots.gd -- FOLDER MODEL [poses | sock | eye | finger | breath | siege | tape | guard]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Character.chosen = args[1]
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	game.start(Friend.Mode.HUNTER)
	game.friend.enabled = false
	game.player.health.died.disconnect(game._on_died)
	game._hint_time = 0.0
	game.player.global_position = Kitchen.HOME + Vector3(-4.0, 0.05, 0.6)
	await furnish()
	for part: String in args.slice(2):
		await call("_" + part)
	quit()


func save(file: String, from: Vector3, at: Vector3) -> void:
	await _inside(Character.chosen + "_" + file, from, at)


func down(part: String, gap: Vector3) -> void:
	var b: FriendBody = game.friend.body
	b.by_knees = true
	b.crouch = 1.0
	b.lie = 1.0
	b.gap_part = part
	b.cheek = 0.3 if part == "chin" else 1.0
	b.gap = Kitchen.HOME + gap
	b.gap_wall = Kitchen.HOME.x + AtNest.FRONT
	b.gap_hole = Vector3(Kitchen.HOME.z, DenRoom.HOLE.x, DenRoom.HOLE.y)
	for i in 2:
		b.plant[i] = AtNest.HANDS[i] * Kitchen.K


func _poses() -> void:
	var b: FriendBody = game.friend.body
	game.friend.stage(AtNest.SPOT * Kitchen.K, (AtNest.SPOT + AtNest.AHEAD * 30.0) * Kitchen.K, 1.0)
	b.watching = null
	for p: Array in [["eye", AtNest.EYE], ["mouth", AtNest.LIPS]]:
		down(p[0], p[1])
		b.watching = game.player.head()
		b.look_at_point = game.player.head()
		await wait(5.0)
		await save(p[0] + "_near", Vector3(1.4, 1.4, 0.0), Vector3(3.5, 1.4, 0))
		await save(p[0] + "_far", Vector3(-4.0, 1.5, 0.6), Vector3(4.5, 1.4, 0))
		await save(p[0] + "_out", Vector3(60, 24, 24), Vector3(12, 6, -10))
	down("chin", AtNest.ASIDE)
	b.probe = Kitchen.HOME + Vector3(-0.4, 0.55, 0.0)
	await wait(5.0)
	await save("hand_near", Vector3(-3.0, 1.6, 1.6), Vector3(1.5, 0.9, 0))
	await save("hand_out", Vector3(60, 24, 24), Vector3(12, 6, -10))
	b.probe = null


func _staged() -> NestHunt:
	var n: NestHunt = game.nest
	n.reset()
	n.found = true
	var f: Friend = game.friend
	f.stage(AtNest.SPOT * Kitchen.K, Kitchen.HOME, 0.0)
	f.state = Friend.State.ROUTINE
	f.enabled = false
	f.knows = true
	game._hint_time = 0.0
	return n


func _call_her(n: NestHunt, plan: String) -> void:
	game.friend.suspicion.calm()
	game.friend.enabled = true
	print("# %s %s" % [plan, n.come(plan)])


func _until(step: String, most := 40.0) -> void:
	for i in int(most * 4):
		var s: AtNest = game.nest.scene
		if not s.on or s.steps[0] == step:
			return
		await wait(0.25)


## As you see it yourself, hands and all.
func mine(file: String, at: Vector3) -> void:
	look(Kitchen.HOME + at)
	game._hint_time = 0.0
	await wait(0.05)
	await shot(Character.chosen + "_" + file)


func at_home(at: Vector3) -> void:
	game.player.put(Kitchen.HOME + at, 0.0)
	await wait(0.2)


func _sock() -> void:
	var n := _staged()
	await at_home(Vector3(0.2, 0.05, 0.4))
	_call_her(n, "sock")
	await _until("stuff")
	await wait(3.2)
	await mine("sock_going_in", Vector3(3.5, 1.2, 0))
	await _until("guard")
	await wait(3.0)
	await mine("sock_in", Vector3(3.5, 1.2, 0))
	for i in 7:
		n.plug._lose(i)
	await at_home(Vector3(1.9, 0.05, -0.2))
	await mine("sock_near", Vector3(3.5, 1.1, 0))
	for i in range(7, 11):
		n.plug._lose(i)
	await at_home(Vector3(0.6, 0.05, 0.0))
	await mine("sock_loose", Vector3(3.5, 1.0, 0))
	n.leave()
	n.plug.take_out()
	n.stink = 1.0
	n._show()
	await mine("stain", Vector3(3.0, 0.2, 0))


func _finger() -> void:
	var n := _staged()
	await at_home(Vector3(-2.4, 0.05, 1.0))
	_call_her(n, "finger")
	await _until("feel")
	for i in 3:
		await wait(3.0)
		await mine("finger_%d" % i, Vector3(1.0, 0.9, 0))
	await at_home(Vector3(0.6, 0.05, 0.9))
	game.player._set_prone(true, Vector3.LEFT)
	n.scene.time = 0.0
	await wait(4.0)
	await mine("finger_over_you", Vector3(3.0, 1.0, 0.0))
	game.player._set_prone(false, Vector3.LEFT)
	await _until("out")
	await wait(0.6)
	await mine("finger_hook", n.scene._tip)
	n.leave()


func _breath() -> void:
	var n := _staged()
	await at_home(Vector3(0.6, 0.05, 1.9))
	game.player.flat = false
	for h: Hand in game.player.hands:
		h.position = game.player.origin.to_local(Kitchen.HOME + Vector3(0.9 + 0.3 * h.index, 1.1, 2.5))
		h.forced_grip = true
	_call_her(n, "breath")
	await _until("breathe")
	await wait(4.4)
	await mine("breath_in", Vector3(3.5, 1.2, 0))
	await wait(2.6)
	await mine("breath_out", Vector3(3.5, 1.2, 0))
	n.leave()


func _tape() -> void:
	var n := _staged()
	n.plug.stick()
	await at_home(Vector3(1.4, 0.05, 0.0))
	await mine("tape", Vector3(3.5, 1.2, 0))
	n.plug.tape = 0.4
	n.plug._show_all()
	await mine("tape_cut", Vector3(3.5, 1.2, 0))


func _guard() -> void:
	var n := _staged()
	game.friend.enabled = false
	n.guard.door = true
	n.guard.beads = true
	n.guard._show()
	add("nest_mint", Vector3(0.6, 1.5, -2.4))
	hang("nest_mint", Vector3(1.6, 1.5, 2.35))
	await at_home(Vector3(-0.8, 0.05, 0.0))
	await wait(1.0)
	await mine("door_shut", Vector3(3.5, 1.2, 0))
	await _inside(Character.chosen + "_mint", Vector3(0.4, 1.5, 0.4), Vector3(1.6, 1.4, 2.6))
	await at_home(Vector3(2.3, 0.05, 0.0))
	await wait(1.5)
	await _inside(Character.chosen + "_door_open", Vector3(-0.4, 1.5, -0.6), Vector3(3.5, 1.0, 0.4))
	await _inside(Character.chosen + "_outside", Vector3(11.0, 1.5, 3.0), Vector3(3.5, 1.0, 0))
