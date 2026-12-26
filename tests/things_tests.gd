extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/things_tests.gd [-- cat | pad | cup | figures]
## The lucky cat, the controller on the floor, her headphones and the three figures.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend
var hints: Array[String] = []
var K := 1.0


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


func until(done: Callable, most: float) -> bool:
	for i in int(most * 72):
		if done.call():
			return true
		await physics_frame
	return done.call()


## `at` is in layout units.
func fresh(at: Vector3, mode := Friend.Mode.CLUELESS) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.enabled = false
	pl.put(at * K + Vector3(0, 0.1, 0), 0.0)
	pl.flat = false
	pl.health.stamina = 100.0
	for h in pl.hands:
		h.forced_grip = false
	hints.clear()
	await wait(0.3)


func grip(h: Hand, at: Vector3) -> void:
	h.position = pl.origin.to_local(at)
	h.forced_grip = true
	await wait(0.06)


## Hand over hand along `line`, in metres.
func climb(line: Array, done: Callable, pulls := 90) -> bool:
	for i in pulls:
		pl.health.stamina = 100.0
		var h := pl.hands[i % 2]
		var want := pl.head().y + 0.3
		var spot: Vector3 = line[0]
		var way := Vector3.UP
		if want > (line[-1] as Vector3).y + 0.4:
			break
		for n in line.size() - 1:
			if (line[n + 1] as Vector3).y >= want or n == line.size() - 2:
				way = (line[n + 1] - line[n]).normalized()
				spot = (line[n] as Vector3).lerp(line[n + 1], clampf(inverse_lerp(line[n].y, line[n + 1].y, want), 0.0, 1.0))
				break
		await grip(h, spot)
		pl.hands[1 - i % 2].forced_grip = false
		if h.climbing == null:
			h.forced_grip = false
		else:
			for n in 12:
				h.position = pl.origin.to_local(h.global_position - way * 0.06)
				await physics_frame
				if h.climbing == null:
					break
		if done.call():
			return true
	await wait(0.4)
	return done.call()


func key(down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_W
	e.physical_keycode = KEY_W
	e.pressed = down
	return e


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_things.cfg"
	game.SETTINGS = "user://test_things_settings.cfg"
	root.add_child(game)
	pl = game.player
	fr = game.friend
	K = Kitchen.K
	pl.hinted.connect(func(text: String) -> void: hints.append(text))
	await wait(0.3)
	var parts := OS.get_cmdline_user_args()
	for part: String in ["cat", "pad", "cup", "figures"]:
		if parts.is_empty() or part in parts:
			await call("_" + part)
	for file: String in [game.SAVE, game.SETTINGS]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _cat() -> void:
	print("-- the lucky cat")
	var cat: LuckyCat = game.kitchen.living.cat
	await fresh(LuckyCat.AT + Vector3(2.9, 0, 4.2))
	cat.settle()
	await wait(0.2)
	var low := cat.paw()
	pl.put(Vector3(low.x + 0.3, 0.1, low.z + 0.6), 0.0)
	await wait(0.2)
	check(low.y > 0.3 and low.y < 2.0, "its paw hangs where you can reach it (%.2f m)" % low.y)
	await grip(pl.hands[0], pl.global_position + (low - pl.global_position).limit_length(1.7))
	check(pl.hands[0].climbing != null, "and you can hold on to it")
	var fastest := 0.0
	var top := 0.0
	var was := pl.global_position
	for i in 72 * 9:
		await physics_frame
		fastest = maxf(fastest, was.distance_to(pl.global_position))
		was = pl.global_position
		top = maxf(top, was.y / K)
		if pl.hands[0].climbing == null and pl.is_on_floor():
			break
	var at := pl.global_position / K
	check(absf(at.y - 7.0) < 0.3 and at.x > 60.0, "it throws you onto the cabinet (%s, highest %.1f, fastest %.0f m/s)" % [at.snappedf(0.1), top, fastest * 72])
	check(pl.health.hp.min() > 0.0 and pl.health.total() > 0.97 * pl.health.most() if pl.health.has_method("most") else not pl.health.dead, "unhurt")
	pl.hands[0].forced_grip = false
	await fresh(LuckyCat.AT + Vector3(2.9, 0, 4.2))
	cat.settle()
	await wait(0.1)
	low = cat.paw()
	cat.time = LuckyCat.HANGS + LuckyCat.RISES + 0.4
	pl.put(Vector3(low.x, 0.1, low.z), 0.0)
	var before: float = pl.health.hp[BodyHealth.Part.THORAX]
	await wait(2.2)
	check(pl.health.hp[BodyHealth.Part.THORAX] < before and not pl.health.dead, "under it you get hit (%.0f)" % (before - pl.health.hp[BodyHealth.Part.THORAX]))


func _pad() -> void:
	print("-- the controller")
	var pad: BigPad = game.kitchen.living.pad
	await fresh(BigPad.AT + Vector3(0.05, 0, -1.75))
	pl.rotation.y = PI
	var s := BigPad.AT * K
	var up := await climb([s + Vector3(0, 0.3, -1.7 * K), s + Vector3(0, 1.6 * K, -1.7 * K)], func() -> bool: return pl.is_on_floor() and pl.global_position.y > 1.0 * K, 30)
	check(up, "you climb it by its cable (%s)" % (pl.global_position / K - BigPad.AT).snappedf(0.1))
	pl.put(pad.button() + Vector3(0, 0.05, 0), 0.0)
	await wait(0.5)
	check(pad.on <= 0.0, "standing on the button does nothing (%s)" % (pl.global_position - pad.button()).snappedf(0.01))
	check(hints.any(func(t: String) -> bool: return t.contains("Jump")), "and you are told to jump")
	fr.stage(Vector3(54, 0, 75) * K, Vector3(44, 0, 80) * K, 0.0)
	fr.enabled = true
	fr._set_state(Friend.State.ROUTINE)
	pl.jump()
	await wait(0.2)
	check(await until(func() -> bool: return pad.on > 0.0, 2.0), "jumping on it starts her console")
	check(game.kitchen.living.lounge.tv, "and the television")
	var seen := await until(func() -> bool: return fr.trick is ConsoleTrick, 6.0)
	check(seen, "she notices (%s, %s)" % [Friend.State.keys()[fr.state], fr.trick])
	var t := 0.0
	var close := 99.0
	while fr.trick is ConsoleTrick and t < 40.0:
		await physics_frame
		t += 1.0 / 72
		if fr._path.is_empty():
			close = minf(close, fr.body.grip_point().distance_to(BigPad.CONSOLE * K) / K)
	check(close < 2.5, "her hand gets there (%.1f)" % close)
	check(pad.on <= 0.0 and not game.kitchen.living.lounge.tv, "and switches it off (%.0f s, stands at %s, her hand %.1f away)" % [t, (fr.body.ground / K).snappedf(0.1), close])
	await fresh(BigPad.AT + Vector3(0, 0, 6), Friend.Mode.HUNTER)
	fr.knows = true
	pad.presses = 2
	pad._press(pl, game.kitchen.living.sofa, game.kitchen.living.lounge, game.sfx)
	pl.put(Vector3(100, 0, 85) * K, 0.0)
	fr.stage(Vector3(54, 0, 75) * K, Vector3(44, 0, 80) * K, 0.0)
	fr.enabled = true
	fr._set_state(Friend.State.ROUTINE)
	await until(func() -> bool: return fr.trick is ConsoleTrick, 6.0)
	await until(func() -> bool: return not fr.trick is ConsoleTrick, 40.0)
	check(fr.suspicion.last_known.distance_to(pad.button()) < 1.0, "the third time she looks for you at the controller")


func _cup() -> void:
	print("-- the headphones")
	var place := Headphones.place()
	await fresh(place * Vector3(0, 0.1, 0.4))
	check(pl.global_position.y > 11.5 * K, "you can stand between the cups (%s)" % (pl.global_position / K).snappedf(0.1))
	check(game.around_you() == "", "where you hear everything")
	for side: float in [-1.0, 1.0]:
		var seat := place * (Headphones.CUP * Vector3(side, 1, 1)) * K
		pl.put(place * Vector3(0, 0.05, Headphones.CUP.z) * K, 0.0)
		await wait(0.2)
		var lip := place * Vector3(0.84 * side, 0, Headphones.CUP.z) * K
		var up := await climb([lip + Vector3(0, 0.2, 0), lip + Vector3(0, 1.0 * K, 0)], func() -> bool: return Headphones.inside(pl.head()) and pl.is_on_floor(), 30)
		await wait(0.3)
		check(up, "you climb into the %s cup (%s from the seat)" % ["left" if side < 0 else "right", ((pl.global_position - seat) / K).snappedf(0.01)])
		check(game.around_you() == "cup", "it is quiet in there")
		var room := pl._touching(pl.global_position + Vector3(0, 0.9, 0), 0.2, Layers.WORLD)
		check(room.is_empty(), "and there is room for you")
	pl.mind.level = 40.0
	pl.dread = 0.0
	pl.rest.clear_up(5.0)
	var here := pl.mind.level - 40.0
	pl.put(place * Vector3(0, 0.05, Headphones.CUP.z) * K, 0.0)
	await wait(0.1)
	pl.mind.level = 40.0
	pl.dread = 0.0
	pl.rest.clear_up(5.0)
	check(here > (pl.mind.level - 40.0) * 1.5, "meditating helps more in there (%.1f, not %.1f)" % [here, pl.mind.level - 40.0])


func _figures() -> void:
	print("-- the figures")
	var figures: Figures = game.kitchen.bedroom.figures
	await fresh(Vector3(-48.6, 0, 46.9))
	var s := Vector3(-50.3, 0, 46.9) * K
	var up := await climb([s + Vector3(0, 0.4, 0), s + Vector3(0, Figures.SHELF * K, 0)], func() -> bool: return pl.is_on_floor() and pl.global_position.y > 17.5 * K, 130)
	check(up, "the ribbon takes you up to the shelf (%s)" % (pl.global_position / K).snappedf(0.1))
	for part: String in Figures.PARTS:
		check(figures.whole(part), part + " is where it belongs")
	for part: String in Figures.PARTS:
		var who: String = Figures.PARTS[part].of
		var at := Figures.mount(part)
		var front := Figures.place(who)
		if part == "sword":
			pl.put(Vector3(at.origin.x + 0.7, (Figures.SHELF + 0.05) * K, at.origin.z), PI / 2.0)
			await wait(0.3)
		else:
			var line := []
			for p: Vector3 in Figures.NETS[who][0]:
				line.append(front * p * K)
			pl.put(line[0] + Vector3(0.6, 0.3, 0), PI / 2.0)
			await wait(0.3)
			await climb(line, func() -> bool: return figures._on[part].gap_to(pl.head() - Vector3(0, 0.25, 0)) < 0.95, 26)
		var free: Hand = pl.hands[0] if pl.hands[0].climbing == null else pl.hands[1]
		var item: Item = figures._on[part]
		# The nearest point of it that an arm can reach.
		var shoulder := pl.head() - Vector3(0, 0.25, 0)
		var near := item.to_global(item.to_local(shoulder).clamp(-item._size / 2.0, item._size / 2.0))
		var far := near.distance_to(shoulder)
		check(far < 1.1, "%s is within your reach (%.2f m)" % [part, far])
		await grip(free, near)
		await wait(0.1)
		check(free.item == item and not figures.whole(part), part + " comes off")
		check(figures.gap != Vector3.INF, "she will see that")
		figures.gap = Vector3.INF
		if part == "wand":
			for h in pl.hands:
				h.forced_grip = h == free
			pl.put(Vector3(-20, 0, 40) * K, 0.0)
			pl.health.hp[BodyHealth.Part.L_LEG] = 60.0
			pl.health.fractured[BodyHealth.Part.L_LEG] = true
			await wait(0.2)
			check(pl.health.locomotion() == BodyHealth.Move.LIMP, "with a broken leg")
			var speeds := []
			for held in 2:
				pl.flat = true
				Input.parse_input_event(key(true))
				free.item = item if held == 0 else null
				await wait(0.5)
				speeds.append(Vector2(pl.velocity.x, pl.velocity.z).length())
			Input.parse_input_event(key(false))
			pl.flat = false
			check(speeds[0] > speeds[1] * 1.4, "you walk better with the wand (%.2f, not %.2f m/s)" % speeds)
			pl.health.fractured[BodyHealth.Part.L_LEG] = false
		for h in pl.hands:
			h.forced_grip = false
			h.let_go()
		await wait(0.3)
	# She comes by.
	await fresh(Vector3(0, 0, 40), Friend.Mode.HUNTER)
	figures.gap = Vector3(-50 * K, 19 * K, 48 * K)
	fr.stage(Vector3(-9, 0, 68) * K, Vector3(-30, 0, 68) * K, 0.0)
	fr.enabled = true
	fr._set_state(Friend.State.ROUTINE)
	pl.put(Kitchen.HOME, 0.0)
	check(await until(func() -> bool: return fr.trick is Tricks.Check, 12.0), "she notices that a piece is missing (%s, %s, %d)" % [Friend.State.keys()[fr.state], (fr.body.ground / K).snappedf(0.1), fr.wits.habits.size()])
	game.to_menu()
	await wait(0.2)
	check(figures.whole("sword") and figures.whole("wand") and figures.whole("robot_arm"), "in a new game they are whole again")
