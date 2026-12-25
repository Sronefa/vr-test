extends "res://tools/shots.gd"
## Pictures of the food scraps on the kitchen floor: tools/scrap_shots.gd -- FOLDER [close] [scene]

const NAMES := ["bread", "toast", "cornflake", "rice", "cheese", "crisp", "biscuit", "chocolate",
	"pepperoni", "spaghetti", "lettuce", "grape", "mouldy", "chewed", "trodden", "grime"]
var made: Array[Node] = []


func put(name: String, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var m := Scraps.create(name)
	var box := m.mesh.get_aabb().size
	game.add_child(m)
	m.position = at - Vector3(0, 0.008, 0)
	m.rotation.y = turn
	var s := Scraps.shade(Vector2(box.x, box.z))
	game.add_child(s)
	s.position = at - Vector3(0, 0.004, 0)
	s.rotation.y = turn
	made.append_array([m, s])
	return m


func clear() -> void:
	for n in made:
		n.queue_free()
	made.clear()


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	await wait(0.3)
	game.start(Friend.Mode.HUNTER)
	game._hint.visible = false
	var fr: Friend = game.friend
	fr.enabled = false
	pl.fx.get_parent().remove_child(pl.fx)
	game.add_child(pl.fx)
	var args := OS.get_cmdline_user_args()
	var spot := Vector3(-14, 0.02, 7) * Kitchen.K
	spot.y = 0.01
	if "close" in args:
		pl.global_position = spot + Vector3(30, 0, 0)
		await wait(0.2)
		for n: String in NAMES:
			if args.size() > 2 and not n in args:
				continue
			var m := put(n, spot)
			var r := m.mesh.get_aabb().size.length()
			await shot(n, spot + Vector3(0.12, 0.78, 0.7).normalized() * r * 0.86, spot + Vector3(0, 0.09 * r, 0.02))
			clear()
	if "scene" in args:
		await scene(spot)
	quit()


func scene(spot: Vector3) -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k := Kitchen.K
	game.hint("", 0.0)
	game._hint.scale = Vector3.ONE * 0.001
	# The old ones and the new ones, in the same places.
	pl.global_position = spot + Vector3(60, 0, 0)
	await wait(0.2)
	var pairs := [["crumb", "bread"], ["stale", "mouldy"], ["cheese", "cheese"], ["biscuit", "biscuit"], ["chocolate", "chocolate"],
		["leftover", "chewed"], ["solecrumb", "trodden"], ["grime", "grime"], ["grape", "grape"]]
	for part in 2:
		var old: Array[Item] = []
		for i in pairs.size():
			var at := spot + Vector3((i % 5 - 2 + (0.5 if i > 4 else 0.0) + (0.25 if i == 8 else 0.0)) * 1.15, 0, -0.55 if i < 5 else 0.6)
			if part == 0:
				var item: Item = game._add_item(pairs[i][0], at + Vector3(0, 0.42 if pairs[i][0] == "grape" else 0.2, 0))
				item.freeze = pairs[i][0] == "grape"
				old.append(item)
			else:
				put(pairs[i][1], at, [0.3, -0.4, 0.2, 0.0, 0.1, -0.3, 0.2, 0.4, 0.0][i])
		await wait(1.5)
		await shot("s1_old" if part == 0 else "s1_new", spot + Vector3(0.12, 2.0, 2.5), spot + Vector3(0.12, 0, 0.15))
		for item in old:
			game._items.erase(item)
			item.queue_free()
		clear()
	# You beside them, for the size.
	pl.global_position = spot
	pl._set_prone(false, Vector3.RIGHT)
	look(pl.head() + Vector3(0.4, -0.35, 1))
	await wait(0.8)
	put("pepperoni", spot + Vector3(1.05, 0, 0.55), 0.5)
	put("spaghetti", spot + Vector3(-1.15, 0, 0.5), 0.3)
	put("crisp", spot + Vector3(0.15, 0, 1.0), 0.4)
	put("lettuce", spot + Vector3(1.7, 0, -0.7), 1.0)
	put("rice", spot + Vector3(-0.35, 0, 1.45), 0.4)
	put("cornflake", spot + Vector3(0.75, 0, 1.55), 2.4)
	put("toast", spot + Vector3(-1.0, 0, 1.45), 1.4)
	await shot("s2_you", spot + Vector3(0.5, 1.5, 3.2), spot + Vector3(0.1, 0.6, 0.3))
	look(spot + Vector3(0.25, 0.0, 1.35))
	await wait(0.1)
	await shot("s3_eyes")
	clear()
	# Under the table, at her feet, after a meal.
	fr._place_at(Vector3(-4, 0, 6) * k, 0.0)
	var foot: Vector3 = fr.body.feet[0]
	foot.y = 0.01
	fr.stage(Vector3(-4, 0, 6) * k, foot + Vector3(-3, 0, 20), 0.0)
	await wait(0.5)
	foot = (fr.body.feet[0] + fr.body.feet[1]) / 2.0
	foot.y = 0.01
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var ahead := Vector3(0, 0, 1).rotated(Vector3.UP, fr.body.yaw)
	if (fr.body.feet[0] - fr.body.ground).dot(ahead) < -0.5:
		ahead = -ahead
	var side := ahead.cross(Vector3.UP)
	var list := NAMES + ["toast", "bread", "cornflake", "rice"]
	for i in list.size():
		put(list[i], foot + ahead * (10.5 + 1.25 * (i % 5) + g.randf_range(-0.3, 0.3)) + side * ((i / 5 - 1.5) * 1.7 + g.randf_range(-0.4, 0.4)), g.randf() * 6.0)
	pl.global_position = foot + ahead * 17.6
	look(foot + ahead * 8.0 + Vector3(0, 0.5, 0))
	await wait(0.3)
	await shot("s4_feet", foot + ahead * 17.5 + Vector3(0, 1.75, 0), foot + ahead * 10.0)
	clear()
	# In your hand.
	fr.stage(Vector3(32, 0, 22) * k, Vector3.ZERO, 0.0)
	pl.global_position = spot
	look(pl.head() + Vector3(0, -0.5, -1))
	await wait(0.4)
	for n: String in ["chewed", "bread", "cheese"]:
		var m := put(n, Vector3.ZERO)
		made[1].visible = false
		game.hint("", 0.0)
		var hand: Node3D = pl.hands[1]
		m.global_transform = hand.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, -0.14))
		await shot("s5_" + n)
		clear()


func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true
