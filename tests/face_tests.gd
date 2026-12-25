extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/face_tests.gd
## Her eyes, her lips and her smile, on every friend that comes with the app and on the
## simple figure in a run.

const DT := 1.0 / 72.0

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


func _run() -> void:
	await process_frame
	_check_words()
	_check_smile()
	for id: String in DirAccess.get_directories_at(Rig.PACKED.path_join("friends")):
		_check_model(id)
	Rig.use_packed = false
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_face%d.cfg" % OS.get_process_id()
	game.SETTINGS = "user://test_face_settings%d.cfg" % OS.get_process_id()
	root.add_child(game)
	pl = game.player
	fr = game.friend
	await wait(0.3)
	await _check_secret()
	await _check_scene()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _roles(text: String) -> Array:
	return Face.spell(text).map(func(s: Array) -> String: return s[0])


func _check_words() -> void:
	check(_roles("Mama") == ["", "open", "", "open"], "her lips meet for every m: %s" % [_roles("Mama")])
	check(_roles("you").has("oh") and _roles("food").has("ou") and _roles("me").has("ee"), "each vowel has its shape")
	check(not _roles("come").has("ee"), "a silent e stays silent")
	check(Face.spell("...").is_empty() and Face.spell("").is_empty(), "dots alone don't move her mouth")
	check(_roles("*yawn* Bed.")[0] == "open" and Face.spell("*sniff*").is_empty(), "she yawns, and doesn't read out what she does")
	var f := Face.new()
	var rest: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	f.say("Did you really think that I would never find you down there, little one?", 3.0)
	var most := 0.0
	var turns := 0
	var was := 0.0
	var rising := false
	for i in 216:
		f.tick(DT, rest, false, false, 0.0)
		var now := f.openness()
		most = maxf(most, now)
		if rising and now < was - 0.002:
			turns += 1
		if absf(now - was) > 0.002:
			rising = now > was
		was = now
	check(most > 0.3 and turns >= 6, "a line opens her mouth again and again: %.2f, %d times" % [most, turns])
	check(not f.talking(), "and she is done with it in time")
	f.say("Aaaaaaaaaaaaah", 3.0)
	for i in 20:
		f.tick(DT, rest, false, false, 0.0)
	f.hush()
	for i in 20:
		f.tick(DT, rest, false, false, 0.0)
	check(f.openness() < 0.02, "falling silent closes her mouth")


func _check_smile() -> void:
	var f := Face.new()
	var rest: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	for i in 72 * 5:
		f.tick(DT, rest, true, false, 1.0)
	var early := f.smile
	for i in 72 * 21:
		f.tick(DT, rest, true, false, 1.0)
	check(early > 0.1 and early < 0.3 and f.smile > 0.99, "her smile grows slowly: %.2f after 5 seconds" % early)
	for i in 72 * 7:
		f.tick(DT, rest, false, false, 0.0)
	check(f.smile < 0.01, "and goes when there is nothing to enjoy")


func _check_model(id: String) -> void:
	Character.chosen = id
	var body := FriendBody.new()
	root.add_child(body)
	var rig := body.rig
	check(rig != null and rig.has_eyes(), "%s has eyes that turn" % id)
	if rig == null or not rig.has_eyes():
		body.free()
		return
	check(rig.eye(0).distance_to(rig.eye(1)) > 0.5, "%s has one on each side" % id)
	body.look_at_point = Vector3(0, 27, -40) * FriendBody.K
	for i in 100:
		body.pose(DT, false)
	# Her head stays where it is. Only her eyes may go.
	body.neck_speed = 0.0
	var seen := []
	for x: float in [-1.0, 1.0]:
		body.watching = body.eye() + (body.gaze() * 20.0 + body.gaze().cross(Vector3.UP) * 7.0 * x) * FriendBody.K
		for i in 40:
			body.pose(DT, false)
		var turn := rig.head_turn()
		var irises: Array[Vector3] = []
		for i in 2:
			var bone: int = rig._eyes[i].bone
			irises.append(turn.inverse() * (rig._to_rig * rig.skeleton.get_bone_global_pose(bone).origin - rig.joint("head")))
		seen.append([body.living.eyes[0].x, irises])
	check(seen[0][0] < -0.2 and seen[1][0] > 0.2, "%s follows you to both sides: %.2f and %.2f" % [id, seen[0][0], seen[1][0]])
	for i in 2:
		var moved: float = seen[1][1][i].x - seen[0][1][i].x
		check(moved > 0.03 * rig.eye(0).distance_to(rig.eye(1)), "%s, eye %d: the iris slides along, %.2f" % [id, i, moved])
	body.watching = null
	body.living.say("Oh, look at you. Hahaha!", 3.0)
	var open := 0.0
	for i in 200:
		body.pose(DT, false)
		for role: String in Face.SHAPES:
			for shape: Array in rig._faces.get(role, []):
				open = maxf(open, shape[0].get_blend_shape_value(shape[1]))
	check(open > 0.3, "%s moves her lips when she speaks: %.2f" % [id, open])
	body.free()


## While she hasn't noticed you, nothing in her eyes depends on where you are.
func _check_secret() -> void:
	game.start(Friend.Mode.HUNTER)
	fr.traits = Friend.PLAIN
	fr._place_at(Vector3(-20, 0, -13) * Kitchen.K, 0.0)
	pl.global_position = Vector3(-20, 0.05, 6) * Vector3(Kitchen.K, 1, Kitchen.K)
	fr.alertness = 0.0
	var leaked := false
	for i in 72 * 6:
		await physics_frame
		leaked = leaked or fr.body.watching != null
	check(not leaked, "you are near, she hasn't seen you, and her eyes don't tell on you")
	check(fr.body.living.smile == 0.0, "and there is no smile")
	fr.alertness = 1.0
	fr.knows = true
	fr._path.clear()
	fr._set_state(Friend.State.NOTICED)
	fr.body.look_at_point = pl.head()
	fr.suspicion.last_known = pl.global_position
	fr.suspicion.value = Suspicion.HUNT_AT
	fr.suspicion.level = Suspicion.Level.HUNTING
	fr._place_at(fr.body.ground, PI)
	var on_you := 0
	for i in 72:
		await physics_frame
		on_you += int(fr.body.watching != null and (fr.body.watching as Vector3).distance_to(pl.head()) < 0.5)
	check(on_you > 20, "once she has noticed you, they stay on you: %d of 72" % on_you)
	fr.stage(Vector3(-20, 0, -13) * Kitchen.K, pl.head(), 0.0)
	fr.hostile = false


func _check_scene() -> void:
	pl.active = true
	await wait(1.0)
	check(fr.body.watching != null, "in a scene she watches you when nothing is in the way")
	fr.body.look_at_point = fr.body.eye() + Vector3(0, 0, -30) * Kitchen.K
	await wait(0.2)
	check(fr.body.watching == null, "but not when she looks somewhere else")
	fr.hostile = true
	fr.body.smug = 1.0
	await physics_frame
	check(fr.body.smug == 0.0 and fr.body.living.smile > 0.0, "a scene can make her smile, for as long as it asks")
	pl.active = false
	await wait(0.1)
	check(fr.body.watching == null, "and in the menu she looks past you")
