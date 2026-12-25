extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/sock_tests.gd
## A sock with you in it moves, and she comes to see. Every reaction, in all three socks, from
## the moment she notices until you are free, kept or dead.

var _failed := 0
var game: Node3D
var pl: Player
var fr: Friend
var trick: SockTrick
var most_jump := 0.0
var hand_gap := INF  # from her fingers to the edge of the opening, in layout units


func _initialize() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://test_sock_settings.cfg"
	load("res://scripts/game.gd").SAVE = "user://test_sock_run.cfg"
	_run()


func check(ok: bool, what: String) -> void:
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


## A new run with you deep in sock `i`, and her beside it.
func fresh(i: int, mode := Friend.Mode.HUNTER, knows := true) -> Sock:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.traits = Friend.PLAIN
	fr.rng.seed = 7
	fr.knows = knows
	fr._wait = 1000.0
	fr._scheme_in = 1000.0
	var sock: Sock = game.kitchen.smells.socks[i]
	pl.put(sock.home * Vector3(1.0 * Kitchen.K, 0.05, 0), 0.0)
	pl._set_prone(true, -sock.way())
	fr._place_at(game.kitchen.lookout(sock.home.origin), 0.0)
	fr.body.look_at_point = sock.home.origin
	await wait(0.3)
	return sock


## Lets her do these steps, and returns once she is done with them.
func play(sock: Sock, steps: Array, most := 100.0) -> void:
	trick.sock = sock
	trick._called = true
	fr.perform(trick)
	trick.steps = steps.duplicate()
	most_jump = 0.0
	hand_gap = INF
	var was := pl.head()
	for i in int(most * 72):
		await physics_frame
		if not trick.steps.is_empty() and trick.steps[0] == "reach":
			hand_gap = minf(hand_gap, fr.body.grip_point().distance_to(trick._rim()) / Kitchen.K)
		if pl.held:
			most_jump = maxf(most_jump, was.distance_to(pl.head()))
		was = pl.head()
		if fr.trick != trick:
			return


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	pl = game.player
	fr = game.friend
	trick = fr.tricks.filter(func(t: Trick) -> bool: return t is SockTrick)[0]
	await _where_they_lie()
	await _noticing()
	await _reactions()
	await _on_her_foot()
	await _ends()
	print("%d failed" % _failed)
	quit(mini(_failed, 1))


func _where_they_lie() -> void:
	var smells: Smells = game.kitchen.smells
	check(smells.socks.size() == 3, "a sock in the kitchen, the bedroom and the living room")
	for sock in smells.socks:
		var name_ := "sock in room %d" % sock.room
		var free := true
		for s: AABB in game.kitchen._solids:
			free = free and not (Rect2(s.position.x, s.position.z, s.size.x, s.size.z).intersects(sock.area()) and s.position.y < 3.0 and s.end.y > 0.05)
		check(free, name_ + ": nothing stands on it")
		game.to_menu()
		game.start(Friend.Mode.CLUELESS)
		fr.enabled = false
		var line := sock.line()
		pl.put(line[0] * Vector3(1, 0, 1) - sock.way() * 2.2 + Vector3(0, 0.1, 0), 0.0)
		pl._set_prone(true, sock.way())
		await wait(0.2)
		check(not sock.open, name_ + ": in front of it is outside")
		for i in 1000:
			var to := (line[7] - pl.global_position) * Vector3(1, 0, 1)
			if to.length() < 0.4:
				break
			pl.velocity = to.normalized() * 2.5 + Vector3(0, -2, 0)
			pl.move_and_slide()
			await physics_frame
		check(sock.open and smells.sock == sock and pl.global_position.distance_to(line[7]) < 2.0, name_ + ": you can crawl in to the toes")
		check(smells.at(pl.head()).inside == "sock" and smells.at(pl.head()).strength > 0.6, name_ + ": and it reeks")


func _noticing() -> void:
	for i in 3:
		var sock := await fresh(i)
		fr.enabled = false
		trick._wait = 0.0
		trick.doubt = 0.0
		fr.body.look_at_point = sock.home.origin
		fr.body.settle()
		check(trick.sees(sock) > 0.2, "she sees a lump in sock %d (%.2f)" % [i, trick.sees(sock)])
		check(fr.visibility() == 0.0, "but not you")
		for n in 200:
			trick.watch(fr, 1.0 / 72)
		check(trick.doubt == 0.0, "lie still and she thinks nothing of it")
	var sock := await fresh(0)
	fr.body.look_at_point = sock.home.origin
	fr.body.settle()
	trick._wait = 0.0
	for i in 400:
		for h in pl.hands:
			h.velocity = Vector3(5.0, 0, 0)
		trick.watch(fr, 1.0 / 72)
		if fr.trick == trick:
			break
	check(fr.trick == trick and trick.sock == sock, "move, and she comes")
	pl.put(Kitchen.HOME, 0.0)
	fr.suspicion.calm()
	for i in 72 * 40:
		await physics_frame
		if fr.trick != trick:
			break
	check(fr.trick != trick and not sock.carried and sock.transform.is_equal_approx(sock.home), "if you are gone by then, it ends and the sock lies where it lay")


func _reactions() -> void:
	for i in 3:
		var sock := await fresh(i)
		await play(sock, ["go", "reach", "lift", "knot", "lower", "tied"])
		check(game.captivity != null and game.captivity.place == "sock" and game.phase == game.Phase.KEPT, "sock %d: tied shut, and you are hers" % i)
		check(sock.knot == 1.0 and not sock.carried and not pl.held and pl.active, "you can move in there")
		check(hand_gap < 1.0, "her fingers get to the opening (%.2f)" % hand_gap)
		check(most_jump < 1.2, "carried without a jump (%.2f m in one tick)" % most_jump)
		await wait(0.3)
		check(sock.open and game.kitchen.smells.sock == sock, "in that sock")
		var c: Captivity = game.captivity
		check(c._weak != null and c._weak.global_position.distance_to(sock.mouth()) < 2.0, "the thread to pull is at its opening")
		c._break_out()
		await wait(0.2)
		check(game.captivity == null and pl.global_position.distance_to(sock.mouth()) < 4.0 and not sock.open and sock.knot == 0.0, "and outside once you have pulled it loose")

		sock = await fresh(i)
		await play(sock, ["go", "reach", "lift", "shake", "drop"])
		await wait(0.8)
		check(pl.active and not pl.held and not sock.open and game.captivity == null, "sock %d: shaken out" % i)
		check(pl.global_position.y < 0.5 and pl.global_position.y > -0.1 and not pl.health.dead, "onto the floor, alive (%.2f)" % pl.global_position.y)
	# She has never seen you before.
	var sock := await fresh(0, Friend.Mode.HUNTER, false)
	await play(sock, ["go", "reach", "lift", "look"], 14.0)
	check(fr.knows, "one look and she knows what you are")
	# Empty.
	sock = await fresh(0)
	pl.put(Kitchen.HOME, 0.0)
	await wait(0.1)
	await play(sock, ["go", "reach", "lift", "look"])
	check(fr.trick == null and not sock.carried and game.captivity == null and pl.active, "an empty sock is put back")
	# Under her foot.
	sock = await fresh(0)
	pl.health.hp.fill(1000.0)
	fr.rng.seed = 1
	trick.sock = sock
	trick._called = true
	fr.perform(trick)
	trick.steps = ["trample"]
	var least := 1000.0
	for i in 72 * 12:
		pl.hands[0].velocity = Vector3(3, 0, 0)
		pl.hands[1].velocity = Vector3(3, 0, 0)
		await physics_frame
		for hp in pl.health.hp:
			least = minf(least, hp)
		if fr.trick != trick or not trick.steps.is_empty() and trick.steps[0] != "trample":
			break
	check(least < 960.0, "she tramples what moves (%d)" % least)


func _on_her_foot() -> void:
	for mode: Friend.Mode in [Friend.Mode.HUNTER, Friend.Mode.CLUELESS]:
		var sock := await fresh(0, mode)
		var before := 0.0
		for hp in pl.health.hp:
			before += hp
		trick.sock = sock
		trick._called = true
		check(fr.perform(trick), "she puts it on")
		trick.steps = ["go", "reach", "lift", "wear", "walk", "off", "drop"]
		var worst := 0.0
		var lowest := INF
		var walked := 0.0
		var last := fr.body.ground
		for i in 72 * 120:
			await physics_frame
			if fr.trick != trick or trick.steps.is_empty():
				break
			if trick.steps[0] == "walk" and trick._begun and trick.time > 0.1:
				var foot := fr.body.feet[SockTrick.TOES]
				worst = maxf(worst, pl.head().distance_to(foot))
				lowest = minf(lowest, pl.head().y)
				walked += last.distance_to(fr.body.ground)
				if mode == Friend.Mode.CLUELESS and trick.time > 4.0:
					trick._felt = maxf(trick._felt, SockTrick.FELT - 0.01)
					pl._head_speed = 3.0
			last = fr.body.ground
		check(walked > 10.0 * Kitchen.K, "and walks about in it (%d units)" % (walked / Kitchen.K))
		check(worst < Footprint.HALF.y + 5.0 and lowest > 0.0, "you stay in front of her toes and above the floor (%.1f, %.2f)" % [worst, lowest])
		var after := 0.0
		for hp in pl.health.hp:
			after += hp
		check(after < before and not pl.health.dead, "it hurts, but you live (%d of %d)" % [after, before])
		check(not sock.carried and sock.transform.is_equal_approx(sock.home) and sock.ankle == 0.0, "then the sock is back")
		if mode == Friend.Mode.CLUELESS:
			check(game.captivity == null and pl.active, "someone clueless never keeps you")


## Dying in it, leaving the run in the middle of it, and being carried through traps.
func _ends() -> void:
	var sock := await fresh(0)
	trick.sock = sock
	trick._called = true
	fr.perform(trick)
	trick.steps = ["go", "reach", "lift", "wear", "walk", "off", "drop"]
	for i in 72 * 40:
		await physics_frame
		if trick.steps[0] == "walk" and trick.time > 2.0 and trick._begun:
			break
	pl.health.damage(BodyHealth.Part.THORAX, 999.0, "a test")
	await wait(3.0)
	check(pl.health.dead and not sock.carried and game.phase == game.Phase.ENDING, "dying in it lets go of the sock")
	sock = await fresh(1)
	trick.sock = sock
	trick._called = true
	fr.perform(trick)
	trick.steps = ["go", "reach", "lift", "look"]
	for i in 72 * 20:
		await physics_frame
		if trick.steps[0] == "look" and trick._begun:
			break
	check(sock.carried and pl.held, "in her hand")
	game.leave()
	await wait(0.2)
	check(not sock.carried and not pl.held and pl.global_position.distance_to(Kitchen.HOME) < 3.0, "leaving the run then puts everything back")
