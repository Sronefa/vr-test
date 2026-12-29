extends SceneTree
## Tied to her foot: she goes about her day for more than a minute, nothing of her gets into
## your eyes and nothing throws you about. At her toe she steps on you over and over, and it is
## a matter of luck whether she stops in time, except for those who were hurt already.
## godot --headless --path . --fixed-fps 72 -s tests/walkies_tests.gd -- MODEL [ankle|lucky|unlucky|hurt] [SEED]

const CASES := ["ankle", "lucky", "unlucky", "hurt"]
const CLEAR := 0.005  # metres from either eye to her skin
const JUMP := 0.95  # metres in a tick: her foot is as fast as a foot
const KICKED := 1.25  # and at her ankle, where one of her feet can hit you while the other one pulls
const ANKLES := {"evelyn": [5, 7, 9, 13, 16, 22], "kafka": [5, 7, 27, 40]}  # walks on which her heel, her shin or her other foot went through you once

var game: Node3D
var pl: Player
var fr: Friend
var failed := 0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	_run()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	failed += int(not ok)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Character.chosen = args[0] if not args.is_empty() else "evelyn"
	load("res://scripts/game.gd").SETTINGS = "user://test_walkies_settings.cfg"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://test_walkies_run.cfg"
	for i in 20:
		await physics_frame
	pl = game.player
	fr = game.friend
	for case_: String in CASES:
		if args.size() < 2 or case_ in args:
			var walks: Array = ANKLES.get(Character.chosen, [5]) if case_ == "ankle" else [5]
			for arg in args:
				if arg.is_valid_int():
					walks = [int(arg)]
			for walk: int in walks:
				seed(walk)
				await _play(case_)
	print("%d failed" % failed)
	quit(mini(failed, 1))


## Whether your eyes are in her foot, her ankle or her shin, all of it as it is drawn: a level line
## from there goes out through her skin one more time than it comes in, whichever way it goes.
func _in_skin(w: Walkies, i: int) -> bool:
	var at := SolePress.foot_of(fr.body, i).affine_inverse() * pl.head() / Kitchen.K
	if at.y < 0.0 or at.y > 5.0 or absf(at.x) > 2.0 or absf(at.z) > 2.6 or w._t < Walkies.TIES:
		return false
	var skin := fr.body.rig.skin_of(["leftLowerLeg", "rightLowerLeg"][i], PackedInt32Array(), PackedFloat32Array(), true)
	var eyes := fr.body.rig.global_transform.affine_inverse() * pl.head()
	var times := PackedInt32Array()
	times.resize(8)
	for t in range(0, skin.size(), 3):
		var a := skin[t]
		var b := skin[t + 1]
		var c := skin[t + 2]
		if minf(a.y, minf(b.y, c.y)) > eyes.y or maxf(a.y, maxf(b.y, c.y)) < eyes.y:
			continue
		for n in 8:
			times[n] += int(Geometry3D.ray_intersects_triangle(eyes, Vector3.RIGHT.rotated(Vector3.UP, 0.1 + TAU * n / 8.0), a, b, c) != null)
	var odd := 0
	for n in times:
		odd += n % 2
	return odd >= 7


## Metres from there to the skin of that foot and shin, as it is drawn.
func _drawn_gap(w: Walkies, i: int, eye: Vector3) -> float:
	if w._t < Walkies.TIES:
		return w.press.nearest(i, eye)
	var skin := fr.body.rig.skin_of(["leftLowerLeg", "rightLowerLeg"][i], PackedInt32Array(), PackedFloat32Array(), true)
	var to := fr.body.rig.global_transform
	var at := to.affine_inverse() * eye
	var out := INF
	for t in range(0, skin.size(), 3):
		if skin[t].distance_squared_to(at) < 0.25:
			out = minf(out, eye.distance_to(SolePress._closest(eye, to * skin[t], to * skin[t + 1], to * skin[t + 2])))
	return out


func _play(case_: String) -> void:
	game.rehearse("leash", "ankle" if case_ == "ankle" else "toe")
	var wait := 0.0
	while wait < 60.0 and (game.captivity.act != "leash" or game.captivity.owning.walkies == null):
		await physics_frame
		wait += 1.0 / 72
		if case_ == "hurt" and game.captivity.act != "leash":
			pl.health.hp[BodyHealth.Part.L_ARM] = 20.0
	var w: Walkies = game.captivity.owning.walkies
	if case_ == "hurt":
		check(w.fatal and w.most == Walkies.HURT, "hurt: whoever is hurt already will not live")
	elif case_ != "ankle":
		w.fatal = case_ == "unlucky"
	var t := 0.0
	var near := INF
	var jump := 0.0
	var fastest := 0.0
	var was := pl.head()
	var n := 0
	var inside := 0
	var low := INF
	var most := 0
	var floor_ := 0
	var places := {}
	var off := 0.0
	while t < 150.0 and game.captivity != null and game.captivity.act == "leash" and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
		n += 1
		if pl._blink < 0.9:  # it is black while you are knocked out from between her feet
			jump = maxf(jump, pl.head().distance_to(was))
		was = pl.head()
		low = minf(low, pl.head().y)
		floor_ += int(pl.global_position.y < 0.1)
		if game.captivity == null or w.press == null or game.captivity.act != "leash":
			break
		most = maxi(most, w.steps)
		places[w._spot] = true
		if n % 6 == 0:
			for i in 2:
				if SolePress.foot_of(fr.body, i).origin.distance_to(pl.head()) < 9.0:
					if n % 12 == 0:
						for eye in pl.eyes():
							var gap := _drawn_gap(w, i, eye) if case_ == "ankle" else w.press.nearest(i, eye)
							if gap < near:
								near = gap
								fastest = t
						if case_ != "ankle":  # there it is her skin as drawn that counts
							off = maxf(off, w.press.drawn_off(i, pl.head()))
					if _in_skin(w, i) if case_ == "ankle" else w.press.inside(i, pl.head()):
						inside += 1
						print("        inside of foot %d at %.1f s, %s" % [i, t, SolePress.foot_of(fr.body, i).affine_inverse() * pl.head() / Kitchen.K])
	check(near > CLEAR, "%s: never in your eyes (%.3f m at %.1f s)" % [case_, near, fastest])
	check(inside == 0, "%s: you are never inside of her foot (%d times)" % [case_, inside])
	check(off < 0.015, "%s: and her foot is drawn where it is (%.1f mm)" % [case_, off * 1000.0])
	check(jump < (KICKED if case_ == "ankle" else JUMP), "%s: you never jump (%.2f m)" % [case_, jump])
	check(low > 0.15, "%s: your eyes stay above the floor (%.2f m)" % [case_, low])
	match case_:
		"ankle":
			check(near < 0.15, "ankle: and yet right up against her skin (%.3f m)" % near)
			check(t > 60.0 and places.size() >= 4, "ankle: she does half of her chores with you there (%.0f s, %d places)" % [t, places.size() - 1])
			check(float(floor_) / n > 0.3, "ankle: your feet are on the floor much of the time (%d%%)" % (100 * floor_ / n))
			check(not pl.health.dead, "ankle: you live")
		"lucky":
			check(most == Walkies.STEPS and t > 55.0, "lucky: she steps on you again and again (%d times, %.0f s)" % [most, t])
			check(not pl.health.dead and pl.health.hp[BodyHealth.Part.THORAX] < 15.0, "lucky: and stops just before it kills you (%.0f left)" % pl.health.hp[BodyHealth.Part.THORAX])
		"unlucky", "hurt":
			check(pl.health.dead and pl.health.cause == Walkies.CAUSE, "%s: it kills you after %d steps, %.0f s (%s)" % [case_, most, t, pl.health.cause])
	game.leave()
	pl.flat = true
