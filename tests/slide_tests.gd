extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/slide_tests.gd [-- size in cm]
## The way down from the worktop after an escape: a kitchen roll to slide down on.

const P := BodyHealth.Part

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var heard := 0.0
var hints: Array[String] = []


func _initialize() -> void:
	Rig.use_packed = false
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func _run() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://test_slide_settings.cfg"
	var asked := OS.get_cmdline_user_args()
	for cm: float in [1.5, 3.0, 8.5] if asked.is_empty() else [float(asked[0])]:
		Kitchen.size_cm = cm
		game = load("res://scenes/main.tscn").instantiate()
		game.SAVE = "user://test_slide_%.1f.cfg" % cm
		root.add_child(game)
		Kitchen.size_cm = cm
		pl = game.player
		pl.noise.connect(func(_pos: Vector3, loud: float) -> void: heard = maxf(heard, loud))
		pl.hinted.connect(func(text: String) -> void: hints.append(text))
		await wait(0.3)
		await _escape("%.1f cm" % cm)
		await _ways("%.1f cm" % cm)
		if cm == 3.0:
			await _her()
		game.queue_free()
		await wait(0.1)
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func fresh() -> void:
	game.to_menu()
	await wait(0.1)
	game.start(Friend.Mode.HUNTER)
	game.friend.enabled = false
	pl.flat = true
	for h in pl.hands:
		h.forced_grip = false
	heard = 0.0
	await wait(0.2)


## Walks to a spot, as somebody does with the stick.
func walk_to(to: Vector3, seconds: float) -> void:
	_forward(true)
	for i in int(seconds * 72):
		var way := (to - pl.global_position) * Vector3(1, 0, 1)
		if pl.sliding or way.length() < 0.2:
			break
		pl.origin.rotation.y = atan2(-way.x, -way.z)
		await physics_frame
	_forward(false)


func _forward(on: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = on
	Input.parse_input_event(key)
	Input.flush_buffered_events()


## Until you are on the floor: seconds, and the fastest you went.
func ride() -> Vector2:
	var t := 0.0
	var fastest := 0.0
	var was := pl.global_position
	while pl.sliding and t < 60.0:
		await physics_frame
		t += 1.0 / 72.0
		fastest = maxf(fastest, was.distance_to(pl.global_position) * 72.0)
		was = pl.global_position
	await wait(1.0)
	return Vector2(t, fastest)


func _escape(size: String) -> void:
	await fresh()
	game._on_captured()
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	await wait(0.6)
	game.captivity._break_out()
	await wait(0.2)
	game.friend.enabled = false
	check(game.phase == game.Phase.PLAYING and absf(pl.global_position.y - Kitchen.COUNTER_TOP) < 0.3, "%s: out of the dollhouse, on the worktop" % size)
	check("kitchen roll" in game._hint.text, "%s: and told where to go" % size)
	var k := Kitchen.K
	await walk_to(Vector3(PaperSlide.X, 18, -18.6) * k, 60.0)
	check(absf(pl.global_position.x / k - PaperSlide.X) < 0.5 and pl.global_position.y > 17.5 * k, "%s: nothing is in the way there" % size)
	var hp := pl.health.hp.duplicate()
	await walk_to(Vector3(PaperSlide.X, 18, -14) * k, 10.0)
	check(pl.sliding, "%s: over the edge you slide" % size)
	var went := await ride()
	check(went.x > 1.5 and went.x < 20.0 and went.y < PaperSlide.FASTEST + 1.5, "%s: down in %.1f s, at most %.1f m/s" % [size, went.x, went.y])
	check(absf(pl.global_position.y) < 0.4 and pl.floored <= 0.0 and pl.health.hp == hp and pl.is_on_floor(), "%s: on your feet on the floor, unhurt (%.2f)" % [size, pl.global_position.y])
	var here := pl.global_position
	var aside := pl.move_and_collide(Vector3(0, 0, 1.0), true)
	check(aside == null and here.z / k < -4.0, "%s: and free to go" % size)


func _ways(size: String) -> void:
	var k := Kitchen.K
	# At its rim, and falling onto it.
	for off: float in [-1.0, 1.0]:
		await fresh()
		pl.put(Vector3(PaperSlide.X + off * (PaperSlide.HALF - 0.15), 18.02, -18.3) * k, PI)
		await wait(0.1)
		await walk_to(pl.global_position + Vector3(0, 0, 4.0 * k), 10.0)
		var slid := pl.sliding
		await ride()
		check(slid and pl.floored <= 0.0 and absf(pl.global_position.y) < 0.4, "%s: also at its rim" % size)
	await fresh()
	pl.put(Vector3(PaperSlide.X, 18.02, -18.3) * k, PI)
	pl.health.hp[P.L_LEG] = 0.0
	pl.health.hp[P.R_LEG] = 0.0
	await wait(0.3)
	await walk_to(pl.global_position + Vector3(0, 0, 4.0 * k), 10.0)
	heard = 0.0
	for h in pl.hands:
		h.forced_grip = true
	var held := await ride()
	check(pl.prone and not pl.health.dead and pl.floored <= 0.0 and absf(pl.global_position.y) < 0.4, "%s: with broken legs too" % size)
	check(heard < 0.1, "%s: with closed hands it hardly makes a sound (%.2f, %.1f s)" % [size, heard, held.x])
	# Dropping off right at the brink, without another step.
	await fresh()
	pl.put(Vector3(PaperSlide.X, 17.99, -17.9) * k, PI)
	await wait(0.6)
	var caught := pl.sliding
	await ride()
	check(caught and pl.floored <= 0.0 and absf(pl.global_position.y) < 0.4, "%s: nobody falls between the cupboard and the paper" % size)
	# From below it leads nowhere.
	await fresh()
	pl.put(Vector3(PaperSlide.X * k, 0.05, -5.0 * k), 0.0)
	await wait(0.2)
	await walk_to(Vector3(PaperSlide.X, 0, -17) * k, 12.0)
	check(pl.global_position.y < 9.0 * k and not pl.sliding, "%s: nobody walks up (%.1f)" % [size, pl.global_position.y / k])


## She walks around it, and what happens to you on the way down ends it.
func _her() -> void:
	var k := Kitchen.K
	var area := Rect2(PaperSlide.X - PaperSlide.HALF, -18, PaperSlide.HALF * 2.0, 11)
	var crossed := 0
	for a: Dictionary in Kitchen.SPOTS:
		for b: Dictionary in Kitchen.SPOTS:
			for p: Vector3 in game.kitchen.path(a.pos * k, b.pos * k):
				crossed += int(area.has_point(Vector2(p.x, p.z) / k))
	check(crossed == 0, "she never walks through the paper")
	await fresh()
	pl.put(Vector3(PaperSlide.X, 18.02, -18.3) * k, PI)
	await wait(0.1)
	await walk_to(pl.global_position + Vector3(0, 0, 4.0 * k), 10.0)
	await wait(1.0)
	var on := pl.sliding
	game._on_captured()
	await wait(0.2)
	check(on and not pl.sliding, "she can pick you off it")
	await fresh()
	check(not pl.sliding, "and nothing of it is left in the next run")
