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
	b.floored = true
	b.bed = 1.0
	b.gap_part = part
	b.gap = Kitchen.HOME + gap
	b.gap_wall = Kitchen.HOME.x + DenRoom.EAST + 0.12


func _poses() -> void:
	var b: FriendBody = game.friend.body
	game.friend.stage(Kitchen.HOME + Vector3(12, 0, -4), Kitchen.HOME, 1.0)
	b.watching = null
	for p: Array in [["eye", Vector3(4.0, 1.2, 0)], ["mouth", Vector3(4.0, 1.15, 0)]]:
		down(p[0], p[1])
		b.watching = game.player.head()
		b.look_at_point = game.player.head()
		await wait(5.0)
		await save(p[0] + "_near", Vector3(1.4, 1.4, 0.0), Vector3(3.5, 1.15, 0))
		await save(p[0] + "_far", Vector3(-4.0, 1.5, 0.6), Vector3(4.5, 1.1, 0))
		await save(p[0] + "_out", Vector3(30, 22, 4), Vector3(8, 4, -8))
	down("chest", Vector3(4.5, 1.1, 0))
	b.poke = Kitchen.HOME + Vector3(-0.8, 0.9, 0.0)
	await wait(4.0)
	await save("finger_near", Vector3(-3.0, 1.6, 1.6), Vector3(1.5, 0.9, 0))
	await save("finger_out", Vector3(30, 26, 4), Vector3(8, 4, -4))
	print("tip ", b.rig.fingertip() * Kitchen.K - (b.poke as Vector3), " knuckle ", b.rig.finger_joint() * Kitchen.K - Kitchen.HOME)
