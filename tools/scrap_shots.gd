extends "res://tools/shots.gd"
## Pictures of the food scraps on the kitchen floor: tools/scrap_shots.gd -- FOLDER [close] [family] [scene] [played]

const NAMES := ["bread", "toast", "cornflake", "rice", "cheese", "crisp", "biscuit", "chocolate",
	"pepperoni", "spaghetti", "lettuce", "grape", "mouldy", "chewed", "trodden", "grime"]
var made: Array[Node] = []


func put(name: String, at: Vector3, turn := 0.0, version := 0) -> MeshInstance3D:
	var m := Scraps.create(name, version)
	var box := (m.get_child(0) as MeshInstance3D).mesh.get_aabb().size * 0.45 if m.get_child_count() > 0 else m.mesh.get_aabb().size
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
	if "family" in args:
		await family(spot)
	if "played" in args:
		await played(spot)
	if "scene" in args:
		await scene(spot)
	quit()


## All versions of a few kinds in rows, and the tiny ones.
func family(spot: Vector3) -> void:
	game.hint("", 0.0)
	game._hint.scale = Vector3.ONE * 0.001
	game.player.global_position = spot + Vector3(60, 0, 0)
	await wait(0.2)
	for page: Array in [["v1", ["bread", "mouldy"]], ["v2", ["trodden", "chewed"]], ["v3", ["cheese", "toast", "biscuit"]], ["v4", ["crisp", "cornflake", "rice"]], ["v5", ["lettuce", "grape", "grime"]]]:
		for row in page[1].size():
			var kind: String = page[1][row]
			var n := Scraps.versions(kind)
			for i in n:
				put(kind, spot + Vector3((i - (n - 1) / 2.0) * 0.95, 0, (row - (page[1].size() - 1) / 2.0) * 1.0), 0.0, i)
		await shot(page[0], spot + Vector3(0, 2.0, 1.75), spot + Vector3(0, 0, 0.12))
		clear()
	for i in Scraps.versions("tiny"):
		put("tiny", spot + Vector3((i % 6 - 2.5) * 0.27, 0, (floori(i / 6.0) - 1.5) * 0.27), i * 1.3, i)
	await shot("tiny", spot + Vector3(0, 1.05, 0.8), spot + Vector3(0, 0, 0.05))
	clear()


## A spill: a few big ones, more small ones, and many tiny ones around them.
func spill(at: Vector3, kinds: Array, spread: float, tiny: int, g: RandomNumberGenerator) -> void:
	for i in kinds.size():
		var a := i * 2.4 + g.randf_range(-0.3, 0.3)
		put(kinds[i], at + Vector3(cos(a), 0, sin(a)) * spread * sqrt((i + 0.3) / kinds.size()), g.randf() * 6.0, g.randi() % 8)
	for i in tiny:
		var a := g.randf() * TAU
		var m := put("tiny", at + Vector3(cos(a), 0, sin(a)) * spread * 1.25 * sqrt(g.randf()), g.randf() * 6.0, g.randi() % 24)
		m.scale = Vector3.ONE * g.randf_range(0.7, 1.35)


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
	var g := RandomNumberGenerator.new()
	g.seed = 11
	put("chewed", spot + Vector3(1.15, 0, 0.75), 0.5)
	put("trodden", spot + Vector3(-1.05, 0, 0.55), 0.3, 1)
	put("bread", spot + Vector3(0.1, 0, 0.95), 0.4, 2)
	put("bread", spot + Vector3(-0.55, 0, 1.4), 2.4, 3)
	put("biscuit", spot + Vector3(0.45, 0, 1.6), 1.0, 1)
	put("crisp", spot + Vector3(-1.35, 0, 1.45), 1.0, 1)
	put("lettuce", spot + Vector3(1.9, 0, -0.5), 1.0, 1)
	spill(spot + Vector3(0.1, 0, 0.9), [], 1.5, 70, g)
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
	g.seed = 5
	var ahead := Vector3(0, 0, 1).rotated(Vector3.UP, fr.body.yaw)
	if (fr.body.feet[0] - fr.body.ground).dot(ahead) < -0.5:
		ahead = -ahead
	var side := ahead.cross(Vector3.UP)
	spill(foot + ahead * 12.6, ["trodden", "bread", "chewed", "toast", "crisp", "bread", "biscuit", "rice", "cheese", "trodden", "cornflake", "lettuce",
		"trodden", "bread", "mouldy", "crisp", "spaghetti", "cheese", "toast", "grime"], 3.6, 150, g)
	pl.global_position = foot + ahead * 17.6
	look(foot + ahead * 8.0 + Vector3(0, 0.5, 0))
	await wait(0.3)
	await shot("s4_feet", foot + ahead * 17.5 + Vector3(0, 1.75, 0), foot + ahead * 10.0)
	clear()
	# The spit, up close.
	fr.stage(Vector3(32, 0, 22) * k, Vector3.ZERO, 0.0)
	pl.global_position = spot + Vector3(60, 0, 0)
	await wait(0.3)
	put("chewed", spot)
	put("chewed", spot + Vector3(-1.05, 0, -0.55), 1.0, 1)
	put("chewed", spot + Vector3(1.15, 0, -0.75), 0.4, 2)
	await shot("s5_spit", spot + Vector3(0, 1.0, 1.15), spot + Vector3(0, 0, -0.1))
	clear()
	put("trodden", spot + Vector3(-0.5, 0, 0.25), 0.2, 0)
	put("trodden", spot + Vector3(0.5, 0, 0.35), 0.0, 1)
	put("trodden", spot + Vector3(-0.45, 0, -0.55), 0.3, 2)
	put("trodden", spot + Vector3(0.5, 0, -0.45), 0.0, 3)
	await shot("s6_trodden", spot + Vector3(0, 1.1, 1.2), spot + Vector3(0, 0, -0.05))
	clear()


func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true


## As they lie in the game: real items, that fell and scattered by themselves.
func played(spot: Vector3) -> void:
	var pl: Player = game.player
	pl.global_position = spot + Vector3(2.0, 0, 1.0)
	var i := 0
	for kind: String in ["crumb", "stale", "cheese", "biscuit", "chocolate", "leftover", "solecrumb", "grime", "grape", "crumb", "crumb", "biscuit"]:
		var item: Item = game._add_item(kind, spot + Vector3((i % 4 - 1.5) * 1.3, 0.5, (i / 4 - 1) * 1.2))
		game._scatter(item, 4)
		i += 1
	await wait(3.0)
	await shot("p1_items", spot + Vector3(0.2, 2.6, 3.6), spot)
	await shot("p2_close", spot + Vector3(-1.6, 0.9, 0.6), spot + Vector3(-1.2, 0, -0.9))
	game.clock = 0.85 * Needs.DAY
	await wait(0.5)
	await shot("p3_evening", spot + Vector3(0.2, 2.6, 3.6), spot)
