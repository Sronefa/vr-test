extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/nest_tests.gd [-- clues | wall | scenes | sock | out | finger | breath | tape | siege | guard | night | save | eyes MODEL | solid MODEL]
## Evelyn finds the mouse hole: what gives you away, what she does there, how you get
## through it, and that nothing of her ever goes through your eyes.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend
var nest: NestHunt
var caught := 0


func _initialize() -> void:
	var asked := OS.get_cmdline_user_args()
	Rig.use_packed = "eyes" in asked or "solid" in asked
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	load("res://scripts/game.gd").SETTINGS = "user://test_nest_settings.cfg"
	if "eyes" in asked or "solid" in asked:
		Character.chosen = asked[1] if asked.size() > 1 else "evelyn"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://nest_run.cfg"
	await wait(0.3)
	pl = game.player
	fr = game.friend
	nest = game.nest
	fr.captured.disconnect(game._on_captured)
	fr.captured.connect(func() -> void: caught += 1)
	for part: String in ["clues", "wall", "scenes", "sock", "out", "finger", "breath", "tape", "siege", "guard", "night", "save"]:
		if asked.is_empty() or part in asked:
			print("--- " + part)
			await call("_" + part)
	if "eyes" in asked:
		await _eyes()
	if "solid" in asked:
		await _solid()
	game._erase_run()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


## At home, with her in the kitchen and up to nothing.
func fresh(at := Vector3(-3.0, 0.05, 0.3), her := Vector3(-18, 0, 4)) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(Friend.Mode.HUNTER)
	pl.put(Kitchen.HOME + at, -PI / 2.0)
	pl.flat = false
	for h in pl.hands:
		h.forced_grip = false
		h.forced_trigger = 0.0
		h.position = Vector3(-0.2 + 0.4 * h.index, 1.0, -0.2)
	fr.stage(her * Kitchen.K, Vector3(0, 0, 0), 0.0)
	fr.state = Friend.State.ROUTINE
	fr.enabled = false
	fr.knows = true
	caught = 0
	game._hint.text = ""
	await wait(0.2)


func begin(plan: String) -> void:
	fr.enabled = true
	fr.state = Friend.State.ROUTINE
	fr.suspicion.calm()
	check(nest.come(plan), "%s: she comes" % plan)


## Until this step of the scene, or for `most` seconds.
func until(step: String, most := 60.0) -> bool:
	var t := 0.0
	while t < most:
		if not nest.scene.on:
			return step == ""
		if not nest.scene.steps.is_empty() and nest.scene.steps[0] == step:
			return true
		await physics_frame
		t += 1.0 / 72.0
	return false


func to(h: Hand, at: Vector3) -> void:
	h.position = pl.origin.to_local(Kitchen.HOME + at)


# --- What gives you away --------------------------------------------------

func _clues() -> void:
	await fresh(Vector3(-3, 0.05, 0.3), Vector3(-26, 0, 12))
	check(nest.sum() == 0.0 and not nest.found, "a new run: she knows nothing")
	await wait(3.0)
	check(nest.sum() == 0.0, "a quiet dark hole gives nothing away")
	game.clock = 0.9 * Needs.DAY
	var cell: Item = game._add_item("battery", Kitchen.HOME + Den.CRADLE + Vector3(0, 0.45, 0))
	cell.rotation.y = PI / 2.0
	cell.uses = 1000
	await wait(1.5)
	check(game.den.powered(), "there is light in there")
	fr.body.ground = Vector3(-26, 0, 12) * Kitchen.K
	nest.clues.light = 0.0
	await wait(4.0)
	var open: float = nest.clues.light
	check(open > 0.01, "at night it falls out onto her floor (%.3f)" % open)
	nest.guard.door = true
	nest.clues.light = 0.0
	await wait(4.0)
	check(nest.clues.light < open * 0.3, "with a door it hardly does (%.3f)" % nest.clues.light)
	nest.guard.door = false
	game.clock = 0.2 * Needs.DAY
	nest.clues.light = 0.0
	await wait(2.0)
	check(nest.clues.light == 0.0, "by day nobody sees it")
	for i in 6:
		game._add_item("crumb", Kitchen.HOME + Vector3(9.0 + i, 0.3, 2.0))
	await wait(2.0)
	check(nest.clues.trail == 0.0, "what always lay on the doorstep is no trail")
	for i: Item in get_nodes_in_group("items"):
		i.touched = i.touched or i.global_position.distance_to(Kitchen.HOME + Vector3(12, 0, 2)) < 6.0
	await wait(4.0)
	check(nest.clues.trail > 0.01, "rubbish on the doorstep is a trail (%.3f)" % nest.clues.trail)
	# Running home before her eyes.
	pl.put(Kitchen.HOME + Vector3(9, 0.05, 0), PI / 2.0)
	fr.suspicion.value = 1.0
	fr.suspicion.level = Suspicion.Level.HUNTING
	fr.sees_player = 1.0
	await physics_frame
	pl.put(Kitchen.HOME + Vector3(-1, 0.05, 0), 0.0)
	await physics_frame
	check(nest.clues.seen > 0.6, "she sees where you run to")
	# One mistake alone, however often.
	await fresh()
	nest.clues.light = NestHunt.MOST
	nest._since = 1000.0
	fr.enabled = true
	nest.tick(0.01)
	var walls := nest.scene.on
	nest.leave()
	check(walls and nest.scene.plan == "warn" and nest.warned == 1 and not nest.found, "one kind of mistake only brings her to the wall")
	nest._since = 1000.0
	fr.state = Friend.State.ROUTINE
	nest.tick(0.01)
	check(not nest.scene.on, "and never any further")
	nest.clues = {"light": 1.0, "noise": 0.9, "trail": 0.0, "seen": 0.0}
	nest.tick(0.01)
	check(nest.scene.on and nest.scene.plan == "warn" and nest.warned == 2, "a second kind: she stops there again")
	nest.leave()
	nest._since = 1000.0
	fr.state = Friend.State.ROUTINE
	nest.clues = {"light": 1.0, "noise": 0.9, "trail": 0.0, "seen": 0.0}
	nest.tick(0.01)
	check(not nest.scene.on, "two kinds are still not enough")
	nest.clues.trail = 0.7
	pl.put(Kitchen.HOME + Vector3(14, 0.05, 0), 0.0)
	nest.tick(0.01)
	check(not nest.scene.on, "nor three, while you are out")
	pl.put(Kitchen.HOME + Vector3(-3, 0.05, 0), 0.0)
	nest.tick(0.01)
	check(nest.scene.on and nest.scene.plan in AtNest.FIRST, "three kinds, two warnings and you at home: she gets down (%s)" % nest.scene.plan)
	nest.leave()
	await fresh()
	for i in 400:
		nest.clues.light = 1.0
		nest._notice(Needs.DAY / 400.0)
	nest.clues.light = 1.0
	fr.body.ground = Vector3(60, 0, 60) * Kitchen.K
	for i in 100:
		nest._notice(Needs.DAY / 100.0 * 1.2)
	check(nest.clues.light == 0.0, "she forgets a mistake in about a day")
	game.friend.mode = Friend.Mode.CLUELESS
	nest.clues = {"light": 1.1, "noise": 1.1, "trail": 1.1, "seen": 1.1}
	nest._since = 1000.0
	nest.tick(0.01)
	check(not nest.scene.on, "someone who has no idea of you never looks")


func _wall() -> void:
	await fresh()
	begin("warn")
	check(await until("wonder", 40.0), "she walks to the wall")
	check(fr.body.ground.distance_to(Wits.door_of(null, Kitchen.HOME)) < 16.0 * Kitchen.K, "and stops right at your hole")
	check(await until("", 20.0) and not nest.found and fr.state == Friend.State.ROUTINE, "then she goes on with her day")


## All of them from beginning to end.
func _scenes() -> void:
	for plan: String in ["eye", "talk", "empty", "tape", "finger", "breath"]:
		await fresh(Vector3(-6.8, 0.05, 1.2) if plan != "empty" else Vector3(-3, 0.05, 0))
		if plan == "breath":
			to(pl.hands[0], Vector3(-7.9, 1.0, 1.2))
			pl.hands[0].forced_grip = true
		if plan == "finger":
			pl._set_prone(true, Vector3.LEFT)
		begin(plan)
		var over := await until("", 130.0)
		check(over and fr.state == Friend.State.ROUTINE, "%s: it ends, and she leaves" % plan)
		check(fr.body.lie == 0.0 and fr.body.probe == null, "%s: she is on her feet again" % plan)
		check(caught == 0 and not pl.health.dead and pl.active, "%s: you got through it" % plan)
		check(nest.scene.blows == Vector3.ZERO and not nest.plug.cork, "%s: nothing holds you any more" % plan)
		check(plan in ["talk", "empty"] or nest.found, "%s: now she knows" % plan)
		check(nest.next > nest.now() and nest.last == plan, "%s: she will be back in %.1f days" % [plan, nest.next - nest.now()])
	await fresh()
	nest.found = true
	nest.next = nest.now() - 0.1
	fr.enabled = true
	nest.tick(0.01)
	check(nest.scene.on and nest.scene.plan in AtNest.LATER, "she remembers, and comes by herself (%s)" % nest.scene.plan)
	nest.leave()
	var seen := {}
	for i in 200:
		var c := nest.scene.choose(true)
		check(c != nest.last, "never the same twice") if c == nest.last else null
		seen[c] = true
	check(seen.size() == AtNest.LATER.size() - int(nest.last in AtNest.LATER), "in the end she does all of them (%d)" % seen.size())


# --- The sock -------------------------------------------------------------

func _sock() -> void:
	await fresh()
	begin("sock")
	check(await until("guard", 70.0), "she stuffs it in")
	check(nest.plug.has_sock() and nest.blocked(), "the way out is shut")
	check(nest.found, "and she knows where you live")
	pl.put(Kitchen.HOME + Vector3(2.0, 0.05, 0), 0.0)
	pl.velocity = Vector3.ZERO
	for i in 60:
		nest.scene.blows = Vector3(6, 0, 0)
		await physics_frame
	nest.scene.blows = Vector3.ZERO
	check(pl.global_position.x < Kitchen.HOME.x + DenRoom.EAST, "you can't walk through it (%.1f)" % (pl.global_position.x - Kitchen.HOME.x))
	check(not game.can_sleep(), "nobody sleeps next to that")
	var early: float = nest.smell(pl.head()).strength
	nest._air = 0.9
	var late: float = nest.smell(pl.head()).strength
	check(early > 0.2 and late > 0.8, "it fills the room (%.2f to %.2f)" % [early, late])
	check(game._found_asleep(), "if you pass out now, she has you")
	pl.mind.level = 0.0
	pl.mind.broken = true
	var t := 0.0
	while game.phase == game.Phase.PLAYING and t < 60.0:
		await physics_frame
		t += 1.0 / 72.0
	check(game.phase == game.Phase.ENDING and game._ending_kind == "mind gave out", "in the end you pass out (%.0f s)" % t)
	await wait(12.0)  # with what you see while you are gone
	check(game.phase == game.Phase.KEPT and pl.held, "and wake up in her hand")
	check(not nest.plug.has_sock() and nest.stink > 0.5 and nest.found, "the sock is gone, the smell isn't, and she remembers")
	game.leave()


func _tear(count: int) -> void:
	var h: Hand = pl.hands[0]
	for i in count:
		var l: Dictionary = nest.plug._loops[nest.plug._loops.find_custom(func(x: Dictionary) -> bool: return x.there)]
		pl.put(Kitchen.HOME + Vector3(1.9, 0.05, l.z), -PI / 2.0)
		var root: Vector3 = nest.plug._root(l)
		h.forced_grip = false
		h.drop(Vector3.ZERO)
		to(h, root - Vector3(0.15, 0, 0))
		await wait(0.1)
		h.forced_grip = true
		await wait(0.1)
		for n in 70:
			to(h, root - Vector3(0.15 + 0.012 * n, 0, 0))
			await physics_frame
		h.forced_grip = false
		await wait(0.1)


func _out() -> void:
	await fresh()
	begin("sock")
	await until("guard", 70.0)
	await wait(4.0)
	nest.scene.listening = false
	nest.scene._until = 1000.0
	var before := nest.plug.threads
	await _tear(3)
	check(nest.plug.threads == before - 3, "slowly pulled, a thread comes out each time (%d of %d)" % [nest.plug.threads, before])
	check(get_nodes_in_group("items").any(func(i: Item) -> bool: return i.kind == "thread" and Kitchen.in_hole(i.global_position)), "and it is yours to keep")
	nest.scene.listening = true
	nest.scene._until = 1000.0
	await _tear(1)
	check(nest.plug.threads > before - 4, "while she listens she pushes it back in (%d)" % nest.plug.threads)
	nest.scene.listening = false
	nest.scene._until = 1000.0
	await _tear(nest.plug.threads - NestPlug.LOOSE)
	check(not nest.blocked(), "with enough of them gone it sags")
	pl.put(Kitchen.HOME + Vector3(2.0, 0.05, -1.4), 0.0)
	var t := 0.0
	while pl.global_position.x < Kitchen.HOME.x + 6.5 and t < 5.0:
		nest.scene.blows = Vector3(5, 0, 0)
		await physics_frame
		t += 1.0 / 72.0
	nest.scene.blows = Vector3.ZERO
	check(pl.global_position.x > Kitchen.HOME.x + 6.0, "and you squeeze past it (%.1f)" % (pl.global_position.x - Kitchen.HOME.x))
	await wait(1.0)
	check(not nest.scene.on, "after that she isn't guarding anything")
	await fresh()
	begin("sock")
	await until("guard", 70.0)
	await wait(1.0)
	nest.scene._spent = AtNest.GIVES_UP
	var gone := await until("", 14.0)
	check(gone and not nest.plug.has_sock(), "hold out long enough and she wants her sock back")


# --- Finger, breath, tape, siege ------------------------------------------

func _finger() -> void:
	await fresh(Vector3(0.4, 0.05, 0.3))
	begin("finger")
	check(await until("feel", 60.0), "her finger comes in")
	pl._set_prone(true, Vector3.LEFT)
	for h in pl.hands:
		h.position = Vector3(-0.2 + 0.4 * h.index, 0.3, -0.2)
	check(await until("", 60.0) and caught == 0, "flat and still she takes you for furniture")
	await fresh(Vector3(0.4, 0.05, 0.3))
	begin("finger")
	await until("feel", 60.0)
	check(await until("hook", 30.0), "standing in her way she has you")
	var t := 0.0
	var was := pl.head()
	var fastest := 0.0
	var dark := 0.0
	while caught == 0 and t < 12.0:
		await physics_frame
		t += 1.0 / 72.0
		fastest = maxf(fastest, was.distance_to(pl.head()))
		dark = maxf(dark, pl.fx.blackout)
		was = pl.head()
	check(caught == 1 and pl.held and not Kitchen.in_hole(pl.global_position, 0.0), "and that same hand takes you out through your door")
	check(fastest < 0.35 and dark == 0.0, "you see all of it, without a jump (%.2f m in a frame)" % fastest)
	check(not nest.scene.on, "the rest happens in her hand")
	# One touch is enough.
	await fresh(Vector3(-1.6, 0.05, 0.3))
	begin("finger")
	await until("feel", 60.0)
	await wait(1.5)
	pl.hands[1].global_position = fr.body.fingertips_flat()
	var soon := 0.0
	while soon < 3.0 and nest.scene.on and nest.scene.steps[0] == "feel":
		pl.global_position.x = move_toward(pl.global_position.x, Kitchen.HOME.x + 0.9, 0.05)
		for p in fr.body.hand_skin():
			if p.x < Kitchen.HOME.x + 2.0:
				pl.hands[1].global_position = p
		await physics_frame
		soon += 1.0 / 72.0
	check(nest.scene.on and nest.scene.steps[0] == "hook" and soon < 1.5, "touch her hand and it closes on you there and then (%.1f s)" % soon)


func _breath() -> void:
	await fresh(Vector3(-3.0, 0.05, 1.9))
	var ball := game._add_item("bead", Kitchen.HOME + Vector3(-2.0, 0.3, 0.0)) as Item
	to(pl.hands[0], Vector3(-3.0, 1.1, 2.5))
	pl.hands[0].forced_grip = true
	await wait(0.6)
	check(nest.scene.holding(), "a fist on the wall is a hold")
	begin("breath")
	check(await until("breathe", 60.0), "her lips are at the hole")
	var from := pl.global_position
	var least := ball.global_position.x
	while nest.scene.on and nest.scene.steps[0] == "breathe":
		await physics_frame
		least = minf(least, ball.global_position.x)
	check(pl.global_position.distance_to(from) < 0.5 and caught == 0, "you hold on (%.2f m)" % pl.global_position.distance_to(from))
	check(least < Kitchen.HOME.x - 3.0, "your things fly about (%.1f)" % (least - Kitchen.HOME.x))
	check(Kitchen.in_hole(ball.global_position, 0.0), "but none of them leave")
	await fresh(Vector3(0.5, 0.05, 0.0))
	begin("breath")
	await until("breathe", 60.0)
	var t := 0.0
	while caught == 0 and t < 20.0:
		await physics_frame
		t += 1.0 / 72.0
	check(caught == 1, "without a hold you end up between her lips (%.0f s)" % t)


func _tape() -> void:
	await fresh()
	begin("tape")
	check(await until("", 90.0) and nest.plug.tape == 1.0 and nest.blocked(), "she tapes it shut and goes away")
	pl.put(Kitchen.HOME + Vector3(3.7, 0.05, 0), -PI / 2.0)
	var h: Hand = pl.hands[1]
	var i: Item = game._add_item("match", h.global_position, 1)
	i.grab(h)
	h.item = i
	h.forced_grip = true
	var t := 0.0
	while nest.plug.tape > 0.0 and t < 30.0:
		to(h, Vector3(4.25, 1.0 + 0.5 * sin(t * 4.0), 0.0))
		await physics_frame
		t += 1.0 / 72.0
	check(nest.plug.tape == 0.0 and not nest.blocked(), "a splinter cuts it (%.0f s)" % t)
	nest.plug.stick()
	h.drop(Vector3.ZERO)
	var bare := 0.0
	while nest.plug.tape > 0.0 and bare < 90.0:
		to(h, Vector3(4.45, 1.0 + 0.5 * sin(bare * 4.0), 0.0))
		await physics_frame
		bare += 1.0 / 72.0
	check(nest.plug.tape == 0.0 and bare > t * 2.0, "fingers do it too, slowly (%.0f s)" % bare)


func _siege() -> void:
	await fresh()
	begin("siege")
	check(await until("siege", 70.0), "she settles down")
	var water: float = pl.needs.level.water
	var clock: float = game.clock
	await wait(20.0)
	check(water - pl.needs.level.water > 2.0 * Needs.PER_DAY.water / Needs.DAY * 20.0, "hours go by, and you get thirsty")
	check(game.clock - clock > 50.0, "the day goes on faster too")
	check(nest.blocked() and not game.can_sleep(), "nobody gets out, nobody sleeps")
	nest.scene._spent = AtNest.HOURS
	check(await until("", 15.0) and caught == 0, "outlast her and she leaves")


# --- What helps -----------------------------------------------------------

func _guard() -> void:
	await fresh(Vector3(1.0, 0.05, -1.4))
	var g := nest.guard
	for i: Item in get_nodes_in_group("items"):
		if i.kind == "nest_lid":
			i.global_position = Kitchen.HOME + Vector3(2.6, 0.4, 0.2)
			i.linear_velocity = Vector3.ZERO
	await wait(1.5)
	check(g.door, "a big bottle cap by the hole becomes a door")
	pl.put(Kitchen.HOME + Vector3(-3, 0.05, 0), 0.0)
	await wait(2.0)
	check(g.shut(), "it falls shut behind you")
	pl.put(Kitchen.HOME + Vector3(2.6, 0.05, 0), 0.0)
	await wait(1.5)
	check(not g.shut(), "and opens for you")
	pl.put(Kitchen.HOME + Vector3(-5, 0.05, 0), 0.0)
	begin("eye")
	await until("knock", 40.0)
	var t := 0.0
	while g.door and t < 20.0:
		await physics_frame
		t += 1.0 / 72.0
	check(t > 6.0 and not g.door, "she has to knock first (%.0f s)" % t)
	check(get_nodes_in_group("items").any(func(i: Item) -> bool: return i.kind == "nest_lid" and not i.is_queued_for_deletion() and Kitchen.in_hole(i.global_position)), "the cap is still yours")
	nest.leave()
	# Mint.
	await fresh()
	nest.stink = 1.0
	var bad: float = nest.smell(pl.head()).strength
	var leaf: Item = game._add_item("nest_mint", Kitchen.HOME + Vector3(-1.8, 1.4, 2.4), 1)
	leaf.global_basis = Basis.looking_at(Vector3.FORWARD)
	await physics_frame
	check(game.den.decor._hang(leaf), "a mint leaf hangs on the wall")
	check(nest.smell(pl.head()).strength < bad * 0.5, "and takes the edge off the smell (%.2f to %.2f)" % [bad, nest.smell(pl.head()).strength])
	for i in 6:
		g.slept()
	await physics_frame
	check(g.mints().is_empty(), "after six nights it has withered")
	# Scrubbing.
	pl.put(Kitchen.HOME + Vector3(1.6, 0.05, 0), 0.0)
	var h: Hand = pl.hands[1]
	var pad: Item = game._add_item("nest_cotton", h.global_position, 1)
	pad.grab(h)
	h.item = pad
	h.forced_grip = true
	pad.uses = DenDecor.WET
	t = 0.0
	while nest.stink > 0.0 and t < 60.0:
		pad.uses = DenDecor.WET
		to(h, Vector3(2.4 + 0.5 * sin(t * 4.0), 0.25, 0.2))
		await physics_frame
		t += 1.0 / 72.0
	check(nest.stink == 0.0, "wet cotton scrubs it out (%.0f s)" % t)
	# Beads.
	await fresh(Vector3(2.2, 0.05, 0))
	var put := func(kind: String, n: int) -> void:
		var i: Item = game._add_item(kind, pl.hands[n].global_position, 1)
		i.grab(pl.hands[n])
		pl.hands[n].item = i
		pl.hands[n].forced_grip = true
	put.call("bead", 0)
	put.call("thread", 1)
	await wait(0.3)
	pl.hands[1].forced_trigger = 1.0
	await wait(0.3)
	pl.hands[1].forced_trigger = 0.0
	check(g.beads and pl.hands[0].item == null, "a bead on a thread is an alarm")
	fr.stage(Vector3(-8, 0, 4) * Kitchen.K, Vector3.ZERO, 0.0)
	g._next = 0.0
	begin("eye")
	t = 0.0
	while g._swing == 0.0 and t < 30.0:
		await physics_frame
		t += 1.0 / 72.0
	check(g._swing > 0.0 and nest.scene.steps[0] == "go", "it rattles while she is still on her way")
	nest.leave()


func _night() -> void:
	await fresh()
	var had := {"sock": 0, "tape": 0}
	for i in 400:
		nest.reset()
		nest.slept()
		check(false, "she comes at night without knowing") if nest.plug.shut() else null
		nest.found = true
		nest.slept()
		had.sock += int(nest.plug.has_sock())
		had.tape += int(nest.plug.tape > 0.0)
	check(had.sock > 14 and had.tape > 14 and had.sock + had.tape < 233, "some nights she was here (sock %d, tape %d of 400)" % [had.sock, had.tape])
	var any := false
	for i in 60:
		nest.reset()
		nest.found = true
		nest.guard.beads = true
		nest.slept()
		any = any or nest.plug.shut()
	check(not any, "the beads wake you before that")
	nest.reset()


func _save() -> void:
	await fresh()
	nest.found = true
	nest.next = 7.5
	nest.stink = 0.4
	nest.clues.noise = 0.6
	nest.plug.stuff(1.0)
	for i in 5:
		nest.plug._lose(i)
	nest.guard.door = true
	nest.guard.beads = true
	game.testing = false
	game._save_run()
	game.to_menu()
	nest.reset()
	check(not nest.found and not nest.plug.has_sock(), "a new run starts clean")
	game.resume()
	check(nest.found and nest.next == 7.5 and nest.guard.door and nest.guard.beads, "a saved run remembers what she knows, and your door")
	check(nest.plug.threads == NestPlug.THREADS - 5 and is_equal_approx(nest.stink, 0.4) and is_equal_approx(nest.clues.noise, 0.6), "and the sock, the smell and your mistakes")
	game._erase_run()


# --- With a real model: her skin and your eyes ----------------------------

## Points on part of her, as the model has them now. `most` of them at the most.
func _points(bone: String, most := 100000) -> Array:
	var rig: Rig = fr.body.rig
	var owners := PackedInt32Array()
	var skin := rig.skin_of(bone, owners)
	var out := []
	for i in range(0, skin.size(), maxi(1, skin.size() / most)):
		if not rig._is_loose(owners[i]) and not ["Sleeve", "Belt"].any(func(w: String) -> bool: return w in rig.skeleton.get_bone_name(owners[i])):
			out.append([owners[i], (rig._to_rig * rig.skeleton.get_bone_global_rest(owners[i])).affine_inverse() * skin[i]])
	return out


func _where(p: Array) -> Vector3:
	var rig: Rig = fr.body.rig
	return rig.global_transform * (rig._to_rig * rig.skeleton.get_bone_global_pose(p[0]) * (p[1] as Vector3))


## How deep a place is inside the kitchen wall, the skirting board or the floor, in metres.
func _inside(at: Vector3) -> float:
	var h := at - Kitchen.HOME
	var deep := -at.y
	if h.x > DenRoom.EAST and h.x < DenRoom.EAST + 1.0 and (absf(h.z) > DenRoom.HOLE.x or h.y > DenRoom.HOLE.y):
		deep = maxf(deep, minf(DenRoom.EAST + 1.0 - h.x, maxf(absf(h.z) - DenRoom.HOLE.x, h.y - DenRoom.HOLE.y)))
	var along := h.z / Kitchen.K
	if (along < DenRoom.BARE.x or along > DenRoom.BARE.y) and at.y > Kitchen.GAP and at.y < Kitchen.GAP + 4.6 * Kitchen.K:
		deep = maxf(deep, -40.0 * Kitchen.K + 1.4 * Kitchen.K - at.x)
	return deep


func _eyes() -> void:
	var rig: Rig = fr.body.rig
	check(rig != null, "%s is here" % Character.chosen)
	var points := _points("rightHand")
	check(points.size() > 100, "her hand has skin (%d)" % points.size())
	for at: Array in [[Vector3(0.4, 0.05, 0.3), false], [Vector3(1.5, 0.05, -0.8), false], [Vector3(0.0, 0.05, 0.0), true], [Vector3(-0.6, 0.05, 1.2), true], [Vector3(2.0, 0.05, 0.4), true]]:
		await fresh(at[0])
		begin("finger")
		await until("poke", 60.0)
		if at[1]:
			pl._set_prone(true, Vector3.LEFT)
		var least := INF
		var when := ""
		var sunk := 0.0
		var under := ""
		var far := 0.0
		var deep := 0.0
		var hit := ""
		var tick := 0
		while nest.scene.on and caught == 0:
			await physics_frame
			tick += 1
			if fr.body.probe == null or pl.fx.blackout > 0.95 or tick % 3 != 0:
				continue
			for p: Array in points:
				var here := _where(p)
				far = maxf(far, Kitchen.HOME.x + DenRoom.EAST - here.x)
				if here.y < sunk and nest.scene.steps[0] in ["feel", "hook", "out"]:
					sunk = here.y
					under = "%s %.1f s, %s at %s" % [nest.scene.steps[0], nest.scene.time, rig_name(p[0]), here - Kitchen.HOME]
				if here.y > 0.5 and _inside(here) > deep:
					deep = _inside(here)
					hit = "%s %.1f s, %s at %s" % [nest.scene.steps[0], nest.scene.time, rig_name(p[0]), here - Kitchen.HOME]
				var d := here.distance_to(pl.head())
				if d < least:
					least = d
					when = "%s %.1f s" % [nest.scene.steps, nest.scene.time]
		check(least > 0.02, "hand: her skin stays %.2f m off your eyes (%s)" % [least, when])
		check(sunk > -0.15, "and hardly any of it goes into the floor (%.2f m, %s)" % [sunk, under])
		check(deep < 0.15, "and %.2f m into the wall at the most (%s)" % [deep, hit])
		check(far > 1.0, "and it comes %.1f m into the room" % far)
		check((caught == 0) if at[1] else true, "lying flat: %s" % ("safe" if caught == 0 else "caught"))
	# Up against the hole, with her face in it.
	var face := _points("head", 1500)
	for plan: String in ["eye", "breath"]:
		await fresh(Vector3(2.4, 0.05, 0.0))
		to(pl.hands[0], Vector3(2.4, 1.2, 2.5))
		begin(plan)
		await until("eye" if plan == "eye" else "breathe", 60.0)
		var near := INF
		var t := 0.0
		while t < 9.0 and nest.scene.on and pl.active:
			for i in 6:
				await physics_frame
			t += 6.0 / 72.0
			for p: Array in face:
				var here := _where(p)
				here.x = maxf(here.x, fr.body.gap_wall)  # the shader does this
				near = minf(near, here.distance_to(pl.head()))
		check(near > 0.16, "%s: her face stays %.2f m off your eyes" % [plan, near])



## Nothing of her is inside the floor, the wall or the skirting board.
## Her cheek and her hair may be pressed flat: the shader spreads them out on the floor.
func _solid() -> void:
	var parts := {}
	for bone: String in ["head", "rightUpperArm", "leftUpperArm", "hips"]:
		parts[bone] = _points(bone, 700)
	for plan: String in ["finger", "breath", "tape", "sock"]:
		await fresh(Vector3(-6.8, 0.05, 1.2))
		if plan == "breath":
			to(pl.hands[0], Vector3(-7.9, 1.0, 1.2))
			pl.hands[0].forced_grip = true
		nest.found = true
		begin(plan)
		await until("kneel", 60.0)
		var worst := {}
		while nest.scene.on and nest.scene.steps[0] != "guard":
			for i in 9:
				await physics_frame
			if not nest.scene.on or nest.scene.steps.is_empty():
				break
			for bone: String in parts:
				for p: Array in parts[bone]:
					var here := _where(p)
					if bone == "head":
						here.x = maxf(here.x, fr.body.gap_wall)  # the shader does this
					var deep := _inside(here)
					if deep > float(worst.get(bone, [0.0])[0]):
						worst[bone] = [deep, nest.scene.steps[0], nest.scene.time, rig_name(p[0]), _where(p) - Kitchen.HOME]
		for bone: String in worst:
			check(worst[bone][0] < (3.5 if bone in ["head", "hips"] else 2.2), "%s: her %s goes at most %.2f m into something solid (%s %.1f s, %s at %s)" % ([plan, bone] + worst[bone]))


func rig_name(bone: int) -> String:
	return fr.body.rig.skeleton.get_bone_name(bone)
