extends "res://tools/shots.gd"
## Pictures of the litter and the clothes on the kitchen floor: tools/cloth_shots.gd -- FOLDER


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var k := Kitchen.K
	await wait(0.5)
	game.start(Friend.Mode.HUNTER)
	game.friend.enabled = false
	pl.active = false
	pl.global_position = Vector3(-39, 0.05, 28) * Vector3(k, 1, k)
	await shot("floor_above", Vector3(14, 36, 28) * k, Vector3(-12, 0, 2) * k)
	await shot("floor_low", Vector3(-32, 1.2, 9) * k, Vector3(-18, 0.8, 0) * k)
	await shot("sock_mouth", Vector3(-10.5, 1.0, 24.6) * k, Vector3(-4, 0.5, 25.6) * k)
	await shot("sock_side", Vector3(-6, 2.6, 20.5) * k, Vector3(-2.6, 0.5, 25.6) * k)
	await shot("sock_inside", Vector3(-6.4, 0.45, 25.3) * k, Vector3(0, 0.4, 25.6) * k)
	await shot("basket", Vector3(50, 9, 3) * k, Bathroom.BASKET * k + Vector3(3, 2, 0))
	quit()
