extends SceneTree
## The older scenes with her foot: it comes as near as it can, and never into your eyes.
## godot --headless --path . --fixed-fps 72 -s tests/foot_tests.gd -- MODEL [IDS]

const CLEAR := 0.005  # metres from either eye to her skin
const ON_YOU := 0.03
## [action, way, seconds at most, how near it has to get]
const SCENES := [["nudge", "", 45.0, ON_YOU], ["hover", "", 40.0, 0.2], ["hover", "run", 40.0, ON_YOU], ["wipe", "", 60.0, ON_YOU], ["underfoot", "", 45.0, ON_YOU]]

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
	load("res://scripts/game.gd").SETTINGS = "user://test_foot_settings.cfg"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://test_foot_run.cfg"
	for i in 20:
		await physics_frame
	pl = game.player
	fr = game.friend
	for scene: Array in SCENES:
		if args.size() < 2 or scene[0] in args:
			seed(5)
			await _play(scene[0], scene[1], scene[2], scene[3])
	print("%d failed" % failed)
	quit(mini(failed, 1))


func _there(id: String) -> bool:
	var c: Captivity = game.captivity
	return c != null and (c.trip != null and c.trip.at_her_feet() and not pl.held if id == "underfoot" else c.act == id)


func _play(id: String, way: String, most: float, close: float) -> void:
	var name_ := ActionList.title(id, "") + (", and you run" if way == "run" else "")
	Trample.only = "flat"
	game.rehearse(id, "")
	var wait := 0.0
	while wait < 60.0 and not _there(id):
		await physics_frame
		wait += 1.0 / 72
	var press := SolePress.new(pl, fr)
	var c: Captivity = game.captivity
	var t := 0.0
	var near := INF
	var at := 0.0
	var inside := 0
	var touched := INF
	var over := Vector2(INF, -INF)
	var n := 0
	while t < most and _there(id) and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
		n += 1
		if way == "run" and not pl.is_pinned and t > 4.0:
			pl.global_position.x += 2.0 / 72
		if id == "nudge":
			touched = minf(touched, c.teasing.near)
		if c.owning.doormat != null:
			over = Vector2(minf(over.x, c.owning.doormat.covered.x), maxf(over.y, c.owning.doormat.covered.y))
		if n % 6 != 0:
			continue
		for i in 2:
			if SolePress.foot_of(fr.body, i).origin.distance_to(pl.head()) < 9.0:
				for eye in pl.eyes():
					var gap := press.nearest(i, eye)
					if gap < near:
						near = gap
						at = t
				if n % 72 == 0:
					inside += int(press.inside(i, pl.head()))
	check(t > 5.0 and t < most, "%s: it begins and ends (%.0f s)" % [name_, t])
	check(near > CLEAR, "%s: never in your eyes (%.3f m at %.1f s)" % [name_, near, at])
	check(near < close, "%s: but right on you (%.3f m)" % [name_, near])
	check(inside == 0, "%s: you are never inside of her foot (%d times)" % [name_, inside])
	check(not pl.health.dead, "%s: and you live" % name_)
	if id == "nudge":
		check(touched < 0.05, "%s: her toes really touch you when they push (%.3f m)" % [name_, touched])
	if id == "wipe":
		check(over.x < 0.1 and over.y >= 1.0, "%s: all of her sole goes over your face, from %.2f to %.2f" % [name_, over.x, over.y])
	game.leave()
	pl.flat = true
