extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/smooth_tests.gd
## Whatever she does, no part of her body may jump. It follows her joints from frame to frame
## and complains about any that suddenly go somewhere else. Names of parts after -- run only those.

const PARTS := ["kneel", "chores", "sofa", "bed", "search", "visit", "table", "nest", "mind"]
const JUMP := 0.9  # how far a joint may stray in one frame from where it was going. One is 5 cm on her.
const JOINTS := ["hips", "head", "leftHand", "rightHand", "leftFoot", "rightFoot", "leftLowerLeg", "rightLowerLeg", "leftLowerArm", "rightLowerArm",
	"leftToes", "rightToes"]

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend
var _at: PackedVector3Array = []
var _going: PackedVector3Array = []
var _worst := {}  # joint: [jump, when]
var _clock := 0.0
var _last := -1.0
var _seen: Array[String] = []


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func _run() -> void:
	var parts: Array = OS.get_cmdline_user_args()
	# Its own, or a test that runs beside it changes the size of everything.
	load("res://scripts/game.gd").SETTINGS = "user://test_smooth_settings_%s.cfg" % "".join(parts)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://smooth_run_%s.cfg" % "".join(parts)
	for i in 20:
		await physics_frame
	pl = game.player
	fr = game.friend
	for part: String in PARTS if parts.is_empty() else parts:
		await call("_" + part)
		_report(part)
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


## One frame, in which every joint is compared with where it was heading.
func _tick() -> void:
	await physics_frame
	_clock += 1.0 / 72.0
	var body := fr.body
	var now := PackedVector3Array()
	for j: String in JOINTS:
		now.append(body.rig.joint(j if body.rig.bones.has(j) else "hips"))
	if fr.away or _at.is_empty():
		_at = now if not fr.away else PackedVector3Array()
		_going.clear()
		return
	var going := PackedVector3Array()
	for i in now.size():
		going.append(now[i] - _at[i])
	if not _going.is_empty():
		for i in now.size():
			var off := (going[i] - _going[i]).length()
			if off > float(_worst.get(JOINTS[i], [0.0])[0]):
				_worst[JOINTS[i]] = [off, _what()]
			if off > JUMP and _clock - _last > 0.4:
				_last = _clock
				_seen.append("%s jumped %.2f, %s" % [JOINTS[i], off, _what()])
	_at = now
	_going = going


func _what() -> String:
	var b := fr.body
	return "%s %s at %.1f s (crouch %.2f, sit %.2f, lounge %.2f, bed %.2f)" % [Friend.State.keys()[fr.state].to_lower(),
		game.captivity.act if game.captivity != null else " ".join(game.nest.scene.steps.slice(0, 1)) if game.nest.scene.on else "", _clock, b.crouch, b.sit, b.lounge, b.bed]


func _follow(seconds: float, until := Callable()) -> void:
	for i in int(seconds * 72):
		await _tick()
		if until.is_valid() and until.call():
			return


func _report(part: String) -> void:
	for s in _seen:
		print("      " + s)
	var most := 0.0
	var who := ""
	for j: String in _worst:
		if _worst[j][0] > most:
			most = _worst[j][0]
			who = "%s, %s" % [j, _worst[j][1]]
	check(_seen.is_empty(), "%s: no part of her jumps (%.2f at most: %s)" % [part, most, who])
	_seen.clear()
	_worst.clear()
	_at.clear()
	_going.clear()


func _start(mode := Friend.Mode.CLUELESS) -> void:
	game.to_menu()
	game.start(mode)
	pl.global_position = Vector3(-60, 0.05, 30)
	pl.active = false  # nobody to look at or to step on
	for i in 72:
		await physics_frame
	_at.clear()
	_going.clear()


# --- Parts ----------------------------------------------------------------

func _kneel() -> void:
	await _start()
	var k := Kitchen.K
	fr.stage(Vector3(-8, 0, 2) * k, Vector3(40, 0, 2) * k, 0.0)
	await _follow(0.5)
	_at.clear()
	_going.clear()
	for goal: float in [1.0, 0.0, 1.0]:
		fr._crouch_goal = goal
		await _follow(1.3 if goal == 0.0 else 3.6)
	fr.body.reach_point = fr.body.ground + Vector3(8, 1, 3) * k
	await _follow(1.0)
	fr.body.reach_point = null
	fr.rise()
	await _follow(4.0)
	fr._crouch_goal = 0.45
	await _follow(2.0)
	fr.rise()
	await _follow(2.0)


func _chores() -> void:
	await _start()
	fr.hungry = true
	await _follow(30.0)
	# Crumbs for her to wipe up on her knees.
	for i in 6:
		fr.dropped_crumb.emit(Friend.UNDER_TABLE + Vector3(i - 3, 3, 0) * Kitchen.K)
	await _follow(60.0, func() -> bool: return fr.state == Friend.State.ROUTINE)
	fr.washing = true
	await _follow(40.0)


func _sofa() -> void:
	await _start()
	fr.film = true
	await _follow(100.0, func() -> bool: return fr.state == Friend.State.SOFA and fr.kitchen.living.sofa.phase == Sofa.Phase.RISING)
	await _follow(5.0)


func _bed() -> void:
	await _start()
	fr.sleepy = true
	await _follow(60.0, func() -> bool: return fr.kitchen.bedroom.bed.asleep())
	await _follow(5.0)
	fr.peckish = true
	await _follow(12.0)


func _search() -> void:
	await _start(Friend.Mode.HUNTER)
	pl.active = true
	pl.global_position = Friend.UNDER_TABLE + Vector3(-2, 0.05, -2)
	fr._since_hunt = 0.0
	fr.suspicion.see(1.0, pl.global_position, 5.0)
	await _follow(45.0, func() -> bool:
		if fr.state in [Friend.State.PINNING, Friend.State.GRAB]:
			return true
		return pl.health.dead)


func _visit() -> void:
	for what: String in ["tease", "crush"]:
		await _start(Friend.Mode.HUNTER)
		pl.active = true
		game._on_captured()
		game.captivity.trip.arrive()
		game.captivity.trip_over()
		for i in 36:
			await physics_frame
		game.captivity._at_the_window()
		_at.clear()
		_going.clear()
		game.captivity.start(what)
		await _follow(90.0, func() -> bool: return game.captivity.act == "" or pl.health.dead)


## Taking you off a low table, a counter and a skirting board, and standing up with you.
func _table() -> void:
	for spot: Vector3 in [Vector3(74, 7.1, 65), Vector3(-10, 18.1, -20), Vector3(12, 15.1, 13), Vector3(38, 5.1, 71)]:
		await _start(Friend.Mode.HUNTER)
		pl.active = true
		pl.global_position = spot * Kitchen.K
		var near: Vector2i = game.kitchen._nearest_free(pl.global_position)
		fr.traits = Friend.PLAIN
		fr._place_at(Vector3(near.x, 0, near.y) * Kitchen.CELL, 0.0)
		fr._set_state(Friend.State.ROUTINE)
		fr.knows = true
		for i in 36:
			await physics_frame
		_at.clear()
		_going.clear()
		await _follow(25.0, func() -> bool:
			fr.suspicion.see(1.0, pl.global_position, 5.0)
			return fr.state == Friend.State.GRAB)
		check(fr.state == Friend.State.GRAB, "table: she takes you at %s" % spot)
		await _follow(12.0)


## At your mouse hole: down on the floor, her hand through the hole, tape, the sock, and up.
func _nest() -> void:
	for plan: String in ["eye", "finger", "tape", "sock"]:
		await _start(Friend.Mode.HUNTER)
		pl.active = true
		pl.put(Kitchen.HOME + Vector3(-6.8, 0.05, 1.2), -PI / 2.0)
		pl._set_prone(true, Vector3.LEFT)
		fr.stage(Vector3(-20, 0, 12) * Kitchen.K, Kitchen.HOME, 0.0)
		fr.state = Friend.State.ROUTINE
		fr.enabled = true
		fr.knows = true
		fr.suspicion.calm()
		game.nest.found = true
		if plan == "eye":
			game.nest.guard.door = true
		check(game.nest.come(plan), "nest: she comes to do the %s" % plan)
		var still := 0
		var low := 0
		var was := Vector3.ZERO
		var scene: AtNest = game.nest.scene
		for i in 72 * 75:
			await _tick()
			if not scene.on or scene.steps.is_empty() or plan == "sock" and scene.steps[0] == "guard" and scene.time > 14.0:
				break
			if fr.body.lie > 0.9:
				low += 1
				var now := fr.body.rig.joint("head") + fr.body.rig.joint("hips")
				still += int(now.distance_to(was) * 72.0 < 0.02)
				was = now
		check(low > 72 and still < low * 0.2, "nest: she is never quite still down there (%d%% of the time, %s)" % [100 * still / maxi(1, low), plan])
		game.nest.leave()


## Her tricks, and what her foot does after a stomp that missed.
func _mind() -> void:
	for what: Array in [["free kick", 5.0], ["free toes", 7.0], ["free feint", 0.4], ["free flour", 22.0], ["free back", 22.0], ["free dumb", 24.0],
			["free let go", 7.0], ["free follow", 7.0], ["free ponder", 8.0], ["break", 26.0], ["eat limb", 40.0]]:
		game.rehearse(what[0])
		pl.health.hp.fill(1000.0)
		# A stomp ends on the floor from one frame to the next, that is what a stomp is.
		for i in 72 * 3:
			if i > 5 and (fr.state != Friend.State.STOMP or what[0] == "free feint" and fr._re_aim > 0.0):
				break
			await physics_frame
		_at.clear()
		_going.clear()
		_last = -1.0
		await _follow(what[1])
	game.leave()
