extends "res://tools/shots.gd"
## A strip of her walking and stomping: tools/walk_shots.gd -- FOLDER


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var fr: Friend = game.friend
	var k := Kitchen.K
	await wait(0.3)
	game.start(Friend.Mode.HUNTER)
	game._hint.visible = false
	game.player.global_position = Vector3(-60, 0.05, 30)
	fr.enabled = false
	fr.stage(Vector3(-22, 0, -12) * k, Vector3(40, 0, -12) * k, 0.0)
	fr._path = PackedVector3Array([Vector3(30, 0, -12) * k])
	for i in 100:
		fr._walk(1.0 / 72.0, 11.0 * k)
		await physics_frame
	for n in 10:
		for i in 6:
			fr._walk(1.0 / 72.0, 11.0 * k)
			await physics_frame
		var g := fr.body.ground
		await _still("walk%d" % n, g + Vector3(0, 13, 34) * k, g + Vector3(0, 13, 0) * k)
		await _still("foot%d" % n, g + Vector3(0, 1.6, 13) * k, g + Vector3(0, 1.6, 0) * k)
	fr.stage(Vector3(-22, 0, -8) * k, Vector3(40, 0, -8) * k, 0.0)
	for i in 72:
		fr._path.clear()
		fr._walk(1.0 / 72.0, 0.0)
		await physics_frame
	var prey := fr.body.ground + Vector3(5, 0, 1.9) * k
	game.player.global_position = prey + Vector3(0, 0.05, 0)
	fr._start_stomp()
	fr._time = 0.0
	for n in 10:
		for i in 10:
			fr._time += 1.0 / 72.0
			if fr.state == Friend.State.STOMP:
				fr._stomp(1.0 / 72.0)
			await physics_frame
		var g := fr.body.ground
		await _still("stomp%d" % n, g + Vector3(4, 13, 34) * k, g + Vector3(2, 13, 0) * k)
		await _still("sole%d" % n, prey + Vector3(9, 1.5, 6) * k, prey + Vector3(0, 3, 0) * k)
	quit()


## Freezes her, so that taking the picture doesn't move her on.
func _still(file: String, from: Vector3, at: Vector3) -> void:
	paused = true
	await shot(file, from, at)
	paused = false
