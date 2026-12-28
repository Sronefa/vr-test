extends SceneTree
## Tied to her foot: she goes about her day for more than a minute, nothing of her gets into
## your eyes and nothing throws you about. At her toe she steps on you over and over, and it is
## a matter of luck whether she stops in time, except for those who were hurt already.
## godot --headless --path . --fixed-fps 72 -s tests/walkies_tests.gd -- MODEL [ankle|lucky|unlucky|hurt]

const CASES := ["ankle", "lucky", "unlucky", "hurt"]
const CLEAR := 0.005  # metres from either eye to her skin
const JUMP := 0.95  # metres in a tick: her foot is as fast as a foot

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
			seed(5)
			await _play(case_)
	print("%d failed" % failed)
	quit(mini(failed, 1))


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
							var gap := w.press.nearest(i, eye)
							if gap < near:
								near = gap
								fastest = t
						off = maxf(off, w.press.drawn_off(i, pl.head()))
					if w.press.inside(i, pl.head()):
						inside += 1
						print("        inside of foot %d at %.1f s, %s" % [i, t, SolePress.foot_of(fr.body, i).affine_inverse() * pl.head() / Kitchen.K])
	check(near > CLEAR, "%s: never in your eyes (%.3f m at %.1f s)" % [case_, near, fastest])
	check(inside == 0, "%s: you are never inside of her foot (%d times)" % [case_, inside])
	check(off < 0.015, "%s: and her foot is drawn where it is (%.1f mm)" % [case_, off * 1000.0])
	check(jump < JUMP, "%s: you never jump (%.2f m)" % [case_, jump])
	check(low > 0.15, "%s: your eyes stay above the floor (%.2f m)" % [case_, low])
	match case_:
		"ankle":
			check(t > 60.0 and places.size() >= 5, "ankle: she does half of her chores with you there (%.0f s, %d places)" % [t, places.size() - 1])
			check(float(floor_) / n > 0.3, "ankle: your feet are on the floor much of the time (%d%%)" % (100 * floor_ / n))
			check(not pl.health.dead, "ankle: you live")
		"lucky":
			check(most == Walkies.STEPS and t > 55.0, "lucky: she steps on you again and again (%d times, %.0f s)" % [most, t])
			check(not pl.health.dead and pl.health.hp[BodyHealth.Part.THORAX] < 15.0, "lucky: and stops just before it kills you (%.0f left)" % pl.health.hp[BodyHealth.Part.THORAX])
		"unlucky", "hurt":
			check(pl.health.dead and pl.health.cause == Walkies.CAUSE, "%s: it kills you after %d steps, %.0f s (%s)" % [case_, most, t, pl.health.cause])
	game.leave()
	pl.flat = true
