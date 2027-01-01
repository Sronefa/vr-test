extends SceneTree
## What she ruins of your senses, and that it stays ruined:
## godot --headless --path . --fixed-fps 72 -s tests/sense_tests.gd -- "small", "five", "dark" or ids

const LEAVES := {"needle": "eye", "bud": "ear", "glue": "lips", "mask": "mask", "burnt": "nose", "savour": "taste",
	"ear": "steps", "stuck": "raw", "blind": "print_", "spun": "dizzy"}

var failed := 0
var count := 0
var game: Node3D
var pl: Player
var fr: Friend


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	_run()


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	count += 1
	failed += int(not ok)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var own := "".join(args)
	load("res://scripts/game.gd").SETTINGS = "user://test_sense_settings_%s.cfg" % own
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://test_sense_run_%s.cfg" % own
	for i in 20:
		await physics_frame
	pl = game.player
	fr = game.friend
	for what: String in Array(args) if not args.is_empty() else ["small", "dark", "hot", "five"] + LEAVES.keys():
		seed(5)
		match what:
			"small": await _small()
			"dark": await _dark()
			"hot": await _hot()
			"five": await _five()
			_: await _leaves(what)
	game.leave()
	print("%d checks, %d failed" % [count, failed])
	quit(mini(failed, 1))


func _has(of: Senses, what: String) -> bool:
	var v: Variant = of.get(what)
	return v if v is bool else v >= 0 if what in ["eye", "ear", "steps"] else v > 0.0


## Plays it until it is over.
func _leaves(what: String) -> void:
	game.rehearse(what, "touch" if what == "needle" else "")
	check(not _has(pl.senses, LEAVES[what]), "%s: nothing is ruined yet" % what)
	var t := 0.0
	var had := false
	while t < 420.0 and game.captivity != null and game.phase == game.Phase.KEPT and not (had and game.captivity.act != what) and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
		had = had or game.captivity != null and game.captivity.act == what
	check(had and not pl.health.dead, "%s: you live through it (%.0f s)" % [what, t])
	check(_has(pl.senses, LEAVES[what]), "%s: and it stays with you" % what)
	if what in ["savour", "burnt"]:
		check(game.phase == game.Phase.ENDING, "%s: you pass out" % what)
	# That is part of the saved morning.
	var then := Senses.new()
	then.from_dict(pl.senses.to_dict())
	check(then.to_dict() == pl.senses.to_dict(), "%s: also after a night" % what)


func _five() -> void:
	game.rehearse("five", "")
	var order := []
	var t := 0.0
	while t < 420.0 and game.captivity != null and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
		var c: Captivity = game.captivity
		if c.act in FootSenses.EVENING and (order.is_empty() or order[-1] != c.act):
			order.append(c.act)
		if order.size() == 5 and c.act != order[-1]:
			break
	var s := pl.senses
	check(order == FootSenses.EVENING, "she takes all five, one after the other (%s, %.0f s)" % [", ".join(order), t])
	check(not pl.health.dead, "and you live through it (%s)" % pl.health.cause)
	check(s.steps >= 0 and s.raw > 0.0 and s.dizzy > 0.0 and s.print_ > 0.0 and s.mask > 0.0, "all of them stay with you")
	check(not game.captivity.evening and game.captivity.queue.is_empty(), "and then the evening is over")


## Hot and cold: crawling brings you nearer, only the right way, and she eats you in the end.
func _hot() -> void:
	for crawls: bool in [true, false]:
		game.rehearse("hotcold", "")
		pl.flat = false
		var t := 0.0
		var began := -1.0
		var took := -1.0
		var near := 9.0
		var jump := 0.0
		var where := ""
		var was := pl.head()
		var right := 0.0
		var wrong := 0.0
		while t < 260.0 and not pl.health.dead and game.captivity != null:
			await physics_frame
			t += 1.0 / 72
			var c: Captivity = game.captivity
			if pl.head().distance_to(was) > jump:
				jump = pl.head().distance_to(was)
				where = "%s %.1f s %s" % [c.act, c.time, c.tasting.eating.part if c.tasting.eating != null else ""]
			was = pl.head()
			if fr.body.rig != null and (c.tasting.maw == null or not c.tasting.maw.inside):
				near = minf(near, fr.body.eye_room(pl.eyes()))
			if c.act != "hotcold":
				continue
			if began < 0.0:
				began = t
			if c.tasting.eating != null:
				if took < 0.0:
					took = t - began
				continue
			var hot: HotCold = c.tasting.hot
			if hot == null or not crawls:
				continue
			for h in pl.hands:
				h.position += Vector3(0, 0, cos(t * 9.0)) * 0.03
			# First away from where it is warm, and then after her voice.
			var off := hot.off()
			if c.time < HotCold.TIES + 8.0:
				pl.origin.rotate_y(0.02 if absf(off) < 1.0 else 0.0)
				wrong = hot.far
			else:
				pl.origin.rotate_y(clampf(off, -0.02, 0.02))
				right = maxf(right, hot.far)
		var how := "crawling" if crawls else "staying where you are"
		if crawls:
			check(wrong < 0.2 and right > 0.9, "hot and cold: you only get nearer the warm way (%.2f, then %.2f)" % [wrong, right])
		check(took > 0.0 and (took < 60.0 if crawls else took > 60.0), "hot and cold, %s: you end up in there (%.0f s)" % [how, took])
		check(pl.health.dead and "swallowed" in pl.health.cause, "hot and cold, %s: and she eats you (%s)" % [how, pl.health.cause])
		check(near > 0.005 and jump < 0.95, "hot and cold, %s: nothing in your eyes, and no jump (%.2f m, %.2f m, %s)" % [how, near, jump, where])


## Alone in the dark. She is only there if you look.
func _dark() -> void:
	for turns: bool in [false, true]:
		game.rehearse("alone", "")
		var t := 0.0
		var after := ""
		while t < 200.0 and not pl.health.dead:
			await physics_frame
			t += 1.0 / 72
			var c: Captivity = game.captivity
			# She tells you to turn your back to the window, so you do.
			if c.act == "alone" and c.time > 4.0 and c.time < 4.0 + PI / 1.44:
				pl.origin.rotate_y(0.02)
			if turns and c.act == "alone" and c.time > 40.0:
				pl.origin.rotate_y(0.02)
			if c.act == "alone":
				after = "in it"
			elif after == "in it":
				after = c.act
				break
		if turns:
			check(after != "" and after != "in it", "turn around, and she is there: %s (%.0f s)" % [after, t])
		else:
			check(not game.captivity.ruining.turned and after == "" and t > 120.0, "stand still for two minutes, and nothing comes of it (%.0f s)" % t)


func _small() -> void:
	game.start(Friend.Mode.CLUELESS)
	for i in 30:
		await physics_frame
	var s := pl.senses
	check(not s.any(), "a new run begins with all your senses")
	# Lips: only your own hand gets them apart.
	s.lips = 1.0
	pl.flat = false
	for i in 72:
		await physics_frame
	check(s.lips == 1.0, "glued lips stay shut by themselves")
	var h := pl.hands[0]
	for i in 72 * 12:
		h.gripping = true
		h.global_position = pl.head() - pl.camera.global_basis.orthonormalized() * Vector3(0, 0.08, 0.03) + Vector3(0.09 * sin(i * 0.25), 0, 0)
		s._pull_lips(pl, 1.0 / 72) if h.velocity.length() > 0.25 else null
		await physics_frame
		if s.lips <= 0.0:
			break
	check(s.lips <= 0.0 and not pl.health.dead, "and come apart when you pull at them")
	# Food and clean air.
	s.taste = true
	check(s.portion() == Senses.HALF, "food gives you half with the taste of her feet on it")
	s.rinsed = 5.0
	check(s.portion() == 1.0, "and all of it for a few minutes after water")
	s.mask = Senses.WEARS
	check(s.mending() == 0.0, "no clean air under her sock")
	s.pass_time(1.01)
	check(s.mask == 0.0 and s.mending() == Senses.HALF, "and after it your mind mends half as fast")
	s.pass_time(Senses.WRONG + 0.1)
	check(s.mending() == 1.0, "until that has worn off")
	check(s.taste, "but the taste never goes")
	# Dizzy: your steps go astray, and what you see stays still.
	pl.flat = true
	s.dizzy = Senses.DIZZY
	var view := pl.camera.global_basis
	var most := 0.0
	for i in 72 * 6:
		most = maxf(most, absf(s.sway()))
		await physics_frame
	check(most > 0.1, "dizzy: your steps drift (%.2f rad)" % most)
	check(pl.camera.global_basis.is_equal_approx(view), "dizzy: your view stays still")
	s.pass_time(Senses.DIZZY)
	check(s.sway() == 0.0, "dizzy: for a day")
