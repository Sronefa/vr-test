extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/calm_tests.gd -- [startle|feet] [evelyn|kafka]
## Meditating isn't safe any more: she can creep up on you, and with little of your mind left
## her feet wait for you behind your eyelids. Neither ever goes through your eyes.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	Character.chosen = "kafka" if "kafka" in args else "evelyn"
	_run("feet" not in args, "startle" not in args)


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func _run(startle: bool, feet: bool) -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://calm_test.cfg"
	root.add_child(game)
	await wait(0.3)
	pl = game.player
	fr = game.friend
	if startle:
		await _startle()
		await _whole_scene()
	if feet:
		await _feet()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


## You sit on the kitchen floor and breathe, she stands close by.
func fresh(mind := 150.0, mode := Friend.Mode.HUNTER) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.traits = Friend.PLAIN
	fr.rng.seed = 3
	fr.enabled = false
	pl.put(Vector3(-4 * Kitchen.K, 0.05, 6 * Kitchen.K), 0.0)
	fr._place_at(Vector3(-8, 0, -16) * Kitchen.K, PI)
	fr.enabled = true
	fr._wait = 1000.0
	pl.mind.level = mind
	pl.rest.soon = Rest.Kind.CALM
	await wait(0.3)


## Keeps you in it, as someone who breathes well.
func breathe() -> void:
	if pl.rest.now is Pose.Calm:
		pl.rest.now.harmony = 0.9


func _startle() -> void:
	await fresh()
	check(Startle.breathing(pl), "you sit and breathe")
	fr.knows = false
	fr.sees_player = 0.5
	for i in 72:
		fr.startle.watch(fr, 1.0 / 72)
	check(fr.trick == null and not fr.startle._decided, "to her you are an insect: she doesn't bother")
	fr.knows = true
	fr.hostile = false
	fr.startle.watch(fr, 1.0)
	check(not fr.startle._decided, "nor when she likes you")
	fr.hostile = true
	fr.sees_player = 0.0
	fr.startle.watch(fr, 1.0)
	check(not fr.startle._decided, "nor when she hasn't seen you")
	var dared := 0
	for i in 200:
		fr.startle._decided = false
		fr.sees_player = 0.5
		fr.startle.watch(fr, 1.0)
		if fr.trick != null:
			dared += 1
			fr._set_state(Friend.State.ROUTINE)
			fr._end_trick() if fr.trick != null else null
	check(dared > 80 and dared < 160, "she knows, and she sees you: sometimes she tries it (%d of 200)" % dared)
	# You look up in time.
	await fresh()
	fr.knows = true
	check(fr.startle.dare(fr), "here she comes")
	await wait(1.0)
	check(fr.quiet_feet and not fr.talking() and fr.dread() == 0.0, "without a sound, and nothing warns you")
	pl.rest.leave()
	await wait(0.1)
	check(fr.trick == null and fr.state == Friend.State.HUNT, "you get up, so she drops the game and hunts you")


## All of it, with an eye on where her face is.
func _whole_scene() -> void:
	await fresh()
	fr.knows = true
	var rig: Rig = fr.body.rig
	var owners := PackedInt32Array()
	var skin := rig.skin_of("head", owners)
	var face := []
	for i in range(0, skin.size(), maxi(1, skin.size() / 2500)):
		if not rig._is_loose(owners[i]):
			face.append([owners[i], (rig._to_rig * rig.skeleton.get_bone_global_rest(owners[i])).affine_inverse() * skin[i]])
	fr.startle._decided = true
	check(fr.startle.dare(fr), "%s sees you breathing" % Character.chosen)
	var least := INF
	var before := pl.mind.level
	var t := 0.0
	var last := Vector3.INF
	var fastest := 0.0
	var eye := INF
	while fr.trick == fr.startle and t < 40.0:
		await physics_frame
		t += 1.0 / 72
		if fr.startle._step in ["sneak", "kneel", "wait"]:
			breathe()
			before = pl.mind.level
		elif fr.trick == fr.startle:
			# You sway a little, towards her as well.
			pl.camera.position += pl.origin.global_basis.inverse() * fr.startle._way * 0.004 * sin(t * 5.0)
			for p: Array in face:
				var here: Vector3 = rig.global_transform * (rig._to_rig * rig.skeleton.get_bone_global_pose(p[0]) * (p[1] as Vector3))
				here.y = maxf(here.y, 0.03)  # the shader does this
				least = minf(least, here.distance_to(pl.head()))
			eye = minf(eye, (rig.eye(1) * Kitchen.K).distance_to(pl.head()))
			var head := rig.joint("head") * Kitchen.K
			if last != Vector3.INF:
				fastest = maxf(fastest, head.distance_to(last))
			last = head
	check(t > 3.0 and t < 39.0, "she took her time (%.0f s)" % t)
	check(least > 0.16, "her face stays %.2f m off your eyes" % least)
	check(eye < 3.6, "and her eye comes as close as %.1f m" % eye)
	check(fastest < 1.6, "fast, but she never jumps (%.2f m at once)" % fastest)
	check(pl.mind.level < before - Startle.HURTS * 0.5, "it costs you some of your mind (%.0f to %.0f)" % [before, pl.mind.level])
	check(fr.state == Friend.State.HUNT, "and then she is after you")
	check(fr.body.lie == 0.0 and fr.body.clear_of == null and fr.body.gap_haste == 1.0, "nothing of it stays behind")


func _closest(feet: MindFeet) -> float:
	var least := INF
	for p in feet.points():
		least = minf(least, p.distance_to(pl.camera.global_position))
	return least


## Until they are there, or `most` seconds.
func _until_there(most: float) -> float:
	var t := 0.0
	while t < most:
		await physics_frame
		t += 1.0 / 72
		breathe()
		if pl.rest.now is Pose.Calm and pl.rest.now.haunted():
			return t
	return INF


func _feet() -> void:
	await fresh(150.0)
	fr.enabled = false
	check(await _until_there(15.0) == INF, "with most of your mind left you are alone in there")
	check(MindFeet.rest_for(0.02) < MindFeet.rest_for(0.25) * 0.5, "the lower the bar, the more often they come")
	await fresh(20.0)
	fr.enabled = false
	var after := await _until_there(15.0)
	check(after < 12.0, "with next to nothing left, her feet are there after %.1f s" % after)
	var feet: MindFeet = pl.rest.now.feet
	check(feet.points().size() > 2000 and feet._paint.get_shader_parameter("dirt") != null, "%s's own, with the dirt on them" % Character.chosen)
	# You turn your head away.
	var level := pl.mind.level
	var t := 0.0
	while feet.there() and t < 12.0:
		await physics_frame
		t += 1.0 / 72
		breathe()
		pl.camera.rotation.y += 1.6 / 72
		pl.camera.rotation.y = wrapf(pl.camera.rotation.y, -PI, PI)
	check(t < 5.0 and pl.mind.level >= level - 1.0 and pl.rest.now.harmony > 0.5, "turn your head away and they fall apart (%.1f s)" % t)
	pl.camera.rotation.y = 0.0
	# You stay, and lean into them.
	pl.mind.level = 20.0
	check(await _until_there(15.0) < 15.0, "they come back")
	level = pl.mind.level
	var least := INF
	var slow := 0.0
	var from := pl.camera.position
	var was := feet.global_position
	t = 0.0
	var pressed := false
	while feet.now != MindFeet.Now.AWAY and t < 20.0:
		await physics_frame
		t += 1.0 / 72
		if feet.now in [MindFeet.Now.FORM, MindFeet.Now.COME, MindFeet.Now.STAY]:
			breathe()
			slow = maxf(slow, feet.global_position.distance_to(was) * 72.0)
		pl.camera.position = from + Vector3(0.05 * sin(t * 2.1), 0.05 * sin(t * 1.3), -0.12 + 0.12 * cos(t * 1.7))
		was = feet.global_position
		pressed = pressed or feet.now == MindFeet.Now.PRESS
		least = minf(least, _closest(feet))
	check(pressed and pl.mind.level < level - MindFeet.HURTS * 0.5, "stay, and some of your mind goes with them (%.0f to %.0f)" % [level, pl.mind.level])
	check(pl.rest.now == null or pl.rest.now.harmony < 0.4, "and your peace too")
	check(least > 0.16 and least < 0.4, "they come as close as %.2f m, never through your eyes" % least)
	check(slow < 2.0, "slowly (%.1f m a second at most)" % slow)
	pl.camera.position = from
	pl.rest.leave()
	await wait(0.1)
	check(not is_instance_valid(feet), "gone when you open your eyes")
