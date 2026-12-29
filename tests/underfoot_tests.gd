extends SceneTree
## Her foot on you with no scene running: after a stomp, and while you stick to her sole.
## You stay where it caught you, your head is under it, and you turn with it and not with her.
## godot --headless --path . --fixed-fps 72 -s tests/underfoot_tests.gd -- MODEL

const CLEAR := 0.005  # metres from either eye to her skin
const HERE := Vector3(-28, 0.05, 0)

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


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Character.chosen = args[0] if not args.is_empty() else "evelyn"
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_underfoot_run.cfg"
	game.SETTINGS = "user://test_underfoot_settings.cfg"
	root.add_child(game)
	pl = game.player
	fr = game.friend
	await wait(0.3)
	for side in 2:
		if args.size() > 1: break
		for on: Array in [["the ball", 0.0, 0.7], ["her toes", 0.06, 0.9], ["the edge of her heel", 0.05, 0.08], ["her arch", -0.03, 0.4]]:
			await _stomped(side, on[0], on[1], on[2])
	for side in 2:
		await _stuck(side, false)
		await _stuck(side, true)
	print("%d failed" % failed)
	quit(mini(failed, 1))


func fresh() -> void:
	game.to_menu()
	await wait(0.1)
	game.start(Friend.Mode.HUNTER)
	fr.traits = Friend.PLAIN
	fr._place_at(Vector3(-28, 0, 16), 0.0)
	fr.knows = true
	pl.global_position = HERE
	pl.health.hp.fill(400.0)
	fr._grace = 0.0
	await wait(0.2)


func gap(i: int) -> float:
	var least := INF
	for eye in pl.eyes():
		least = minf(least, fr.underfoot._press.nearest(i, eye))
	return least


func _stomped(side: int, what: String, aside: float, along: float) -> void:
	await fresh()
	var yaw := 0.7 if side == 0 else -0.4
	var was := pl.head()
	fr.body.foot_yaw[side] = yaw
	var spot := SolePress.spot(side, along)
	spot.x += aside
	fr.body.feet[side] = SolePress.over(side, Basis(Vector3.UP, yaw), spot, was, 0.0) * Vector3(1, 0, 1)
	fr._stomp_foot = side
	fr._land_foot(side, Friend.STOMP_FORCE, "stomp")
	var name_ := "%s of her %s foot" % [what, ["left", "right"][side]]
	var least := INF
	var moved := 0.0
	var inside := 0
	for n in 72 * 2:
		await physics_frame
		moved = maxf(moved, ((pl.head() - was) * Vector3(1, 0, 1)).length())
		if n > 36 and n % 12 == 0:
			least = minf(least, gap(side))
			inside += int(fr.underfoot._press.inside(side, pl.head()))
	check(pl.is_pinned and fr.underfoot.foot == side, "%s has you" % name_)
	check(moved < 0.3, "%s: you stay where it caught you (%.2f m)" % [name_, moved])
	check(Footprint.contains(pl.head() * Vector3(1, 0, 1), fr.body.feet[side] * Vector3(1, 0, 1), yaw, side), "%s: your head is under it" % name_)
	check(least > CLEAR and least < 0.3 and inside == 0, "%s: right before your eyes and not in them (%.3f m, %d inside)" % [name_, least, inside])
	fr._lift_off()
	fr._set_state(Friend.State.ROUTINE)
	var t := 0.0
	while t < 5.0 and fr.underfoot.foot >= 0:
		await physics_frame
		t += 1.0 / 72
	check(not pl.is_pinned and fr.underfoot.foot < 0, "%s: and it leaves" % name_)


## Straight on, or with a sharp turn first, where you have to get past her other leg.
func _stuck(side: int, sharp: bool) -> void:
	await fresh()
	fr.reset(Friend.Mode.CLUELESS)
	fr._place_at(HERE + (Vector3(3, 0, 5) if sharp else Vector3(3, 0, 30)), 0.0)
	pl.global_position = fr.body.feet[side] + Vector3(0, 0.05, -1.5 * Kitchen.K)
	pl._set_prone(true, Vector3.FORWARD)
	var ac: Accidents = game.accidents
	ac.glue(side)
	ac._limit = 1000
	fr._path = game.kitchen.path(fr.body.ground, Vector3(-8, 0, 10 if sharp else -6) * Kitchen.K)
	fr._spot = 3
	await wait(0.7)
	var name_ := "stuck to her %s sole%s" % [["left", "right"][side], ", round a corner" if sharp else ""]
	var least := INF
	var inside := 0
	var apart := 0.0
	var turned := 0.0
	var swung := 0.0
	var foot := fr.underfoot._press.now(side)
	var rested := foot.basis.get_euler().y - pl.origin.rotation.y
	var first := foot.basis.get_euler().y
	for n in 72 * 7:
		await physics_frame
		if not pl.glued:
			break
		foot = fr.underfoot._press.now(side)
		var yaw := foot.basis.get_euler().y
		apart = maxf(apart, absf(angle_difference(rested, yaw - pl.origin.rotation.y)))
		turned = maxf(turned, absf(angle_difference(first, yaw)))
		var on := foot.affine_inverse() * pl.head() / Kitchen.K
		swung = maxf(swung, Vector2(on.x, on.z).distance_to(fr.underfoot.spot()) * Kitchen.K)
		if n % 6 == 0:
			least = minf(least, minf(gap(0), gap(1)))
			inside += int(fr.underfoot._press.inside(side, pl.head()))
	check(pl.glued and ac._steps > 1, "%s: she walks with you (%d steps)" % [name_, ac._steps])
	check(turned > 0.1 and apart < 0.06, "%s: your view turns as that foot does (%.2f of %.2f rad off)" % [name_, apart, turned])
	check(swung < 0.6 or sharp, "%s: and you hang in one place of it (%.2f m)" % [name_, swung])
	check(least > CLEAR and inside == 0, "%s: never in your eyes (%.3f m, %d inside)" % [name_, least, inside])
	ac._limit = 0
	await wait(8.0)
	check(not pl.glued and pl.global_position.y < 3.0 and pl.leaning.is_equal_approx(Basis.IDENTITY), "%s: afterwards you are level again" % name_)
