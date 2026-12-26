extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/reach_tests.gd [-- 1.5]
## Can she take you off whatever you climbed? With her own model, because its arms are
## shorter than the stand-in's.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func fresh(pos: Vector3, mode := Friend.Mode.HUNTER) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.traits = Friend.PLAIN
	fr.enabled = false
	fr.stage(Vector3(32, 0, 22) * Kitchen.K, Vector3(40, 0, 22) * Kitchen.K, 0.0)
	pl.put(pos, 0.0)
	await wait(0.3)


func build(size: float) -> void:
	if game != null:
		game.queue_free()
		await wait(0.1)
	Kitchen.size_cm = size
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_reach.cfg"
	game.SETTINGS = "user://test_reach_settings.cfg"
	root.add_child(game)
	pl = game.player
	fr = game.friend
	await wait(0.3)


func _run() -> void:
	var sizes: Array[float] = [1.5, 3.0, 6.0, 8.5]
	if not OS.get_cmdline_user_args().is_empty():
		sizes = [float(OS.get_cmdline_user_args()[0])]
	for size in sizes:
		await build(size)
		pl.camera.position.y = 1.6
		await _check_reach()
	for file: String in [game.SAVE, game.SETTINGS]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


## Standing on something does not save you: where her hands reach, she takes you.
func _check_reach() -> void:
	var k := Kitchen.K
	var cm := "%.1f cm: " % Kitchen.size_cm
	for spot: Array in [["living room table", Vector3(74, 7, 65)], ["kitchen table", Vector3(12, 15, 13)],
			["kitchen counter", Vector3(-10, 18, -20)], ["bottom of the sink", Vector3(-19, 14, -22.4)], ["vanity", Vector3(6, 15, 43)], ["hall console", Vector3(17, 15, 48)],
			["edge of the bed", Vector3(-24, 10, 75)], ["skirting board", Vector3(38, 5, 71)],
			["shelf with the figures", Vector3(-51.4, 18, 44)], ["television cabinet", Vector3(61.4, 7, 37)], ["sideboard", Vector3(46.8, 12, 74.5)]]:
		var at := _top_of(spot[1] * k)
		await fresh(at + Vector3(0, 0.05, 0))
		var near: Vector2i = game.kitchen._nearest_free(at)
		fr._place_at(Vector3(near.x, 0, near.y) * Kitchen.CELL, 0.0)
		fr._set_state(Friend.State.ROUTINE)
		fr.knows = true
		fr.enabled = true
		pl.health.hp.fill(9999.0)
		var took := 0.0
		while took < 25.0 and fr.state != Friend.State.GRAB:
			fr.suspicion.see(1.0, pl.global_position, 5.0)
			await physics_frame
			took += 1.0 / 72.0
		check(fr.state == Friend.State.GRAB, cm + "she grabs you on the %s (%.1f s, %s)" % [spot[0], took, (at / k).round()])
		if spot[0] == "living room table" and fr.state == Friend.State.GRAB:
			check(fr.body.bend > 0.3 and fr.body.crouch < 0.1, cm + "she bows over the low table for it (%.1f)" % fr.body.bend)
			await wait(12.0)
			check(fr.body.bend < 0.05 and fr.body.squat < 0.1, cm + "and stands up straight with you")
	if Kitchen.size_cm != 3.0:
		return
	# Her own eyes, on her own feet. The popcorn bucket would hide you.
	await fresh(_top_of(Vector3(69.6, 7, 62.5) * k) + Vector3(0, 0.05, 0))
	fr.knows = true
	fr._place_at(Vector3(74, 0, 48) * k, PI)
	fr._set_state(Friend.State.ROUTINE)
	fr.suspicion.hear(1.0, pl.global_position)
	fr.enabled = true
	var time := 0.0
	while time < 60.0 and fr.state != Friend.State.GRAB:
		await physics_frame
		time += 1.0 / 72.0
	check(fr.state == Friend.State.GRAB, "she finds you on the living room table and takes you (%.0f s)" % time)
	# Too far back on the bed she talks, and in the end she gives up.
	var far := _top_of(Vector3(-42, 10, 77) * k)
	await fresh(far + Vector3(0, 0.05, 0))
	fr.knows = true
	fr._place_at(Vector3(-14, 0, 75) * k, 0.0)
	fr.enabled = true
	var hunted := false
	time = 0.0
	while time < 60.0 and not (hunted and fr.state == Friend.State.ROUTINE):
		if not hunted:
			fr.suspicion.see(1.0, pl.global_position, 5.0)
		hunted = hunted or fr._out_of_reach > 0.0
		await physics_frame
		time += 1.0 / 72.0
	check(hunted and fr.state == Friend.State.ROUTINE, "out of her reach on the bed she does not stare forever (%.0f s)" % time)
	# At her own dinner.
	await fresh(_top_of(Vector3(18, 15, 13) * k) + Vector3(0, 0.05, 0))
	pl.active = false
	fr._place_at(Friend.STAND, 0.0)
	fr._set_state(Friend.State.ROUTINE)
	fr.hungry = true
	fr.enabled = true
	time = 0.0
	while time < 40.0 and fr.state != Friend.State.GRAB:
		if fr.state == Friend.State.MEAL and fr._meal > 4.0:
			pl.active = true
			fr.suspicion.see(1.0, pl.global_position, 5.0)
		await physics_frame
		time += 1.0 / 72.0
	check(fr.state == Friend.State.GRAB and fr.body.sit > 0.9, "she takes you off the table without getting up from dinner (%.0f s)" % time)
	await wait(14.0)
	check(fr.body.sit < 0.1 and fr.body.bend < 0.05, "then she gets up with you")


## The surface at `p`, from a little above it.
func _top_of(p: Vector3) -> Vector3:
	var space := game.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0 * Kitchen.K, 0), p - Vector3(0, 4.0 * Kitchen.K, 0), Layers.WORLD))
	return p if hit.is_empty() else hit.position
