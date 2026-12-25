extends "res://tools/bedroom_shots.gd"
## Pictures of her lying in wait: tools/ambush_shots.gd -- FOLDER


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k := Kitchen.K
	await wait(0.5)
	game.start(Friend.Mode.HUNTER)
	pl.active = false  # nothing in here may hurt the photographer
	fr.knows = true
	var under := Vector3(2, 0.05, -6) * Vector3(k, 1, k)
	pl.global_position = under
	fr.wits.note(under, 5.0)
	var trick := Tricks.Ambush.new()
	RenderingServer.render_loop_enabled = false
	fr._place_at(Vector3(-20, 0, 6) * k, 0.0)
	fr.perform(trick)
	for i in 72 * 40:
		await physics_frame
		if trick.waiting():
			break
	await wait(2.0)
	RenderingServer.render_loop_enabled = true
	var her := fr.body.ground
	var door := Wits.door_of(game.kitchen, under)
	print("she is at %s, you come out at %s" % [her / k, door / k])
	await still("ambush_from_hiding", under + Vector3(0, 0.6, 0), door + Vector3(0, 0.6, 0))
	await still("ambush_outside", door + (door - her).normalized() * 5.0 * k + Vector3(0, 1.0 * k, 0), her + Vector3(0, 13, 0) * k)
	quit()
