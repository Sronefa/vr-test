extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/run_tests.gd
## Pure rules first, then the real game scene driven by simulated play.

const P := BodyHealth.Part
const HALF_IN := 38.0  # layout units, just inside the wall

var _failed := 0
var _count := 0
var game: Node3D


func _initialize() -> void:
	Rig.use_packed = false  # tools/pack_check.gd looks at those
	Talk.fixed = true  # the lines as they are in the scripts. tests/talk_tests.gd has the rest
	Captivity.hurry = true  # tests/visit_tests.gd has every step in between
	_rules()
	_run_scene()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func cover(parts: Dictionary) -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for k: int in parts:
		out[k] = parts[k]
	return out


## The card at the end of a run.
func _recap_rules() -> void:
	var kinds := {"her bare foot, slowly": "foot", "stepped on": "foot", "ground into the floor under her bare foot": "foot",
		"her heels, on the table": "foot", "her, sitting down": "sat on", "swallowed alive": "eaten", "spat out and stepped on": "eaten",
		"flushed down her toilet": "flushed", "wiped up with the crumbs": "wiped", "her feet, wiped on you": "foot", "her fingers": "hand",
		"musical feet": "game", "Simon's finger": "game", "an infected left leg": "infected", "thirst": "thirst", "a long fall": "fall",
		"the snooze button": "slap", "a mouse trap": "house", "her keys": "house"}
	var right := true
	for killer: String in kinds:
		if Recap.kind_of(killer) != kinds[killer]:
			right = false
			print("      %s: %s" % [killer, Recap.kind_of(killer)])
	check(right, "her comment is about what killed you")
	var every := true
	for k: Array in Recap.KINDS:
		every = every and Recap.KNOWING.has(k[1])
		for i in 6:
			every = every and Recap.remark(k[0], i * 3, true) != "" and Recap.remark(k[0], i * 3, false) != ""
	check(every, "she has something to say about every way to go")
	var before := ""
	var twice := false
	for i in 40:
		var line := Recap.remark("her bare foot", 3, false)
		twice = twice or line == before
		before = line
	check(not twice, "and not the same thing twice in a row")
	var card := Recap.new()
	root.add_child(card)
	card.show_run(4, 6, 0.7, "a mouse trap", true, "Evelyn", "A")
	var words := card.words()
	check("3 DAYS" in words and "day 4, in the evening" in words and "Best: 5 days" in words and "A mouse trap" in words and "Evelyn" in words,
		"the recap has the days, the cause and her name")
	card.show_run(1, 1, 0.1, "thirst", true, "Evelyn", "A")
	check("0 DAYS" in card.words() and not "est" in card._when.text, "a first run that ends on its first day is no record")
	card.hang(Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.1), Vector3(1, 0.3, 0)), Vector3.FORWARD)
	var to := (card.position - Vector3(1, 0.3, 0)).normalized()
	check(to.y > 0.8 and card.basis.z.dot(to) < -0.99, "lying on your back, it hangs above you and faces you")
	card.free()


func _rules() -> void:
	var h := BodyHealth.new()
	h.crush(cover({P.L_LEG: 1.0, P.R_LEG: 1.0}), 300.0, "stomp")
	check(not h.dead and h.locomotion() == BodyHealth.Move.CRAWL, "both legs crushed: alive, crawling")
	check(h.can_grip(0) and h.can_grip(1), "crushed legs leave the hands working")
	for i in 72 * 240:
		h.tick(1.0 / 72)
	check(not h.dead and h.blood < 3.5, "crushed legs bleed badly but clot in time (%.2f L)" % h.blood)
	check(h.treat("match") >= P.L_LEG and h.locomotion() == BodyHealth.Move.LIMP, "a splint turns crawling into limping")
	_recap_rules()
	var m := Marks.new()
	for what: String in ["saliva", "snot", "dirt"]:
		m.smear(what)
	var young := m.grief()
	for i in 950:
		m.tick(1.0)
	check(m.saliva == 0.0 and m.snot == 1.0 and m.dirt == 1.0, "spit dries in half a day, the rest stays")
	check(m.reek() > Marks.REEK.x + 0.08 and m.grief() > young - 0.05, "her dirt smells worse with time")
	m.rinse(1.0)
	check(m.snot == 0.0 and m.dirt == 0.5, "water takes snot off faster than dirt")
	m.bell = true
	check(m.noise(true) > 0.3 and m.noise(false) < 0.1, "the bell rings when you run")
	var kept := Marks.new()
	kept.from_dict(m.to_dict())
	check(kept.bell and kept.dirt == 0.5, "marks are saved")
	check(h.splinted.has(true) and h.bruised[P.L_LEG] > 0.0, "the splint and the bruises show")
	h.crooked[P.L_LEG] = true
	h.scarred[P.L_ARM] = 0.7
	for day in 20:
		h.sleep()
	var again := BodyHealth.new()
	again.from_dict(h.to_dict())
	check(again.bruised[P.L_LEG] < 0.01 and again.scarred[P.L_ARM] == 0.7, "bruises fade, scars stay for good")
	check(again.locomotion() == BodyHealth.Move.LIMP, "a bone that was set wrong limps for the rest of the run")
	h.crooked[P.L_LEG] = false

	h = BodyHealth.new()
	h.crush(cover({P.L_ARM: 1.0}), 300.0, "stomp")
	check(not h.can_grip(0) and h.can_grip(1), "a crushed arm cannot grip")
	check(h.treat("thread") == P.L_ARM and h.bleed[P.L_ARM] == 0, "a tourniquet stops the bleeding")
	h = BodyHealth.new()
	h.crush(cover({P.HEAD: 1.0}), 300.0, "her bare foot")
	check(h.dead and h.cause == "her bare foot", "a crushed head kills")
	h = BodyHealth.new()
	h.damage(P.THORAX, 60.0, "stomp")
	check(not h.dead and h.wheeze() > 0.3 and h.max_stamina() < 60.0, "a hurt chest wheezes and saps stamina")
	h = BodyHealth.new()
	h.fall(18.8)
	check(not h.dead and h.locomotion() == BodyHealth.Move.CRAWL, "a fall from a chair seat breaks both legs")
	h = BodyHealth.new()
	h.fall(5.0)
	check(h.hp[P.L_LEG] == 65.0, "a small drop is harmless")

	_infection()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	check(_pin(true, rng, 1.0, 0.7) == PinState.Outcome.ESCAPED, "pulling hard slips out")
	check(_pin(true, rng, 0.0, 0.7) == PinState.Outcome.RELEASED, "playing dead works")
	check(_pin(true, rng, 0.4, 1.0) == PinState.Outcome.CAPTURED, "hostile and undecided: captured")
	check(_pin(true, rng, 0.4, 0.0) == PinState.Outcome.KILLED, "hostile and undecided: killed")
	check(_pin(false, rng, 0.4, 0.7) == PinState.Outcome.RELEASED, "clueless: she walks on")

	for pair: Array in [["mixamorig_LeftUpLeg", "leftUpperLeg"], ["mixamorig:RightForeArm", "rightLowerArm"], ["J_Bip_C_Head", "head"],
			["J_Bip_L_LowerLeg", "leftLowerLeg"], ["thigh.L", "leftUpperLeg"], ["shin.R", "rightLowerLeg"],
			["Hips", "hips"], ["Left arm", "leftUpperArm"], ["Right knee", "rightLowerLeg"], ["LeftHandThumb1", ""]]:
		check(Rig.guess(pair[0]) == pair[1], "bone %s is '%s'" % [pair[0], Rig.guess(pair[0])])

	var clean := _breathe_in(0.3)
	var filthy := _breathe_in(1.0)
	check(filthy.level < clean.level and filthy.strength() < clean.strength(), "a stronger smell wears the mind down faster and saps more strength")
	for i in 72 * 90:
		filthy.tick(1.0 / 72, 1.0)
	check(filthy.broken and filthy.passing_out(), "staying in it breaks the mind, then you pass out")
	check(not filthy.black_out() and filthy.most == 150.0 and not filthy.broken, "a blackout takes some of the mind for good")
	var scar: int = filthy.scars[0]
	filthy.scars.clear()
	for i in 72 * 600:
		filthy.tick(1.0 / 72, 0.0)
	check(is_equal_approx(filthy.level, 150.0), "clean air heals the rest, but never past the scar")
	filthy.scars.assign([Mind.Scar.CRAVING])
	for i in 72 * 800:
		filthy.tick(1.0 / 72, 0.0)
	check(is_equal_approx(filthy.level, 60.0), "unless you crave the smell, then clean air wears you down")
	filthy.scars.assign([scar])
	filthy.level = 10.0
	filthy.broken = true
	filthy.pain(20.0)
	var first := filthy.level
	check(first > 25.0 and not filthy.broken, "sharp pain brings a broken mind back (%.0f)" % first)
	filthy.pain(20.0)
	check(filthy.level - first < first - 10.0, "but less each time")
	filthy.pain(5000.0)
	check(filthy.level <= filthy.most, "and never past the scar")
	filthy.level = 1.0
	filthy.broken = true
	filthy.tick(1.0 / 72, 0.0)
	check(filthy.broken and filthy.strength() == 0.0, "a broken mind in clean air has no strength")
	filthy.black_out()
	check(filthy.scars.size() == 2 and filthy.scars[0] != filthy.scars[1], "each blackout leaves another scar")
	var saved := Mind.new()
	saved.from_dict(filthy.to_dict())
	check(saved.scars == filthy.scars and saved.most == filthy.most, "which stay with a saved run")
	saved.from_dict({"level": 40.0, "most": 75.0})
	check(saved.level == 80.0 and saved.most == 150.0, "a run saved with the short bar keeps its share")
	check(filthy.black_out(), "the third blackout is the last")
	filthy.level = 5.0
	filthy.pain(50.0)
	check(filthy.level == 5.0, "after which pain changes nothing")

	var s := Suspicion.new()
	for i in 20:
		s.hear(0.5, Vector3.ZERO)
		s.tick(0.01)
	check(s.level == Suspicion.Level.SEARCHING, "noise alone never makes her hunt")
	for i in 100:
		s.see(0.5, Vector3.ZERO, 0.02)
		s.tick(0.02)
	check(s.level == Suspicion.Level.HUNTING, "seeing the player does")


func _pin(hostile: bool, rng: RandomNumberGenerator, speed: float, keep: float) -> int:
	var p := PinState.new(hostile, rng)
	p.keep_chance = keep
	for i in 2000:
		var o := p.tick(0.01, speed)
		if o != PinState.Outcome.NONE:
			return o
	return -1


## How far the player gets by walking away from the smell for a moment.
func _step_away(pl: Player) -> float:
	var before := pl.global_position.distance_to(pl.smell_from)
	var away := pl.global_position - pl.smell_from
	pl.origin.global_rotation.y = atan2(-away.x, -away.z)
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await wait(1.0)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await wait(0.1)
	return pl.global_position.distance_to(pl.smell_from) - before


func _breathe_in(strength: float) -> Mind:
	var m := Mind.new()
	for i in 72 * 20:
		m.tick(1.0 / 72, strength)
	return m


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


## New round with the friend parked far away.
func fresh(mode: int, pos: Vector3) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	game.friend.traits = Friend.PLAIN
	game.friend.enabled = false
	game.friend.stage(Vector3(32, 0, 22) * Kitchen.K, Vector3(40, 0, 22) * Kitchen.K, 0.0)
	game.player.global_position = pos
	await wait(0.3)


func _run_scene() -> void:
	# Its own, or a test that runs beside it changes the size of everything.
	load("res://scripts/game.gd").SETTINGS = "user://test_run_settings_%s.cfg" % "".join(OS.get_cmdline_user_args())
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.5)
	# Give a letter from "a" to "k" after -- to run one part, so they can run side by side.
	# Every part also repeats _rules(), so the counts of the parts add up to more than one full run.
	var part := "".join(OS.get_cmdline_user_args())
	game.SAVE = "user://test_run_%s.cfg" % part
	if part in ["", "a"]:
		await _harm()
	if part in ["", "b"]:
		await _life()
	if part in ["", "e"]:
		await _her_things()
	if part in ["", "g"]:
		await _kept()
	if part in ["", "j"]:
		await _carried()
	if part in ["", "c"]:
		await _sizes()
	if part in ["", "d"]:
		await _gear()
	if part in ["", "f"]:
		await _mishaps()
	if part in ["", "h"]:
		await _own_body()
		await _words()
	if part in ["", "i"]:
		await _games()
	if part in ["", "j"]:
		await _bedroom()
	if part in ["", "k"]:
		await _rooms()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


## What she says is never behind her head, never outside your view and never behind a table.
func _words() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k := Kitchen.K
	await fresh(Friend.Mode.HUNTER, Vector3(0, 0.05, 6) * k)
	var words := fr._bubble
	check(words.no_depth_test, "nothing in the room is drawn over her words")
	for gap: float in [40.0, 12.0, 5.0, 3.0]:
		for turn: float in [0.0, 0.7, 2.5, -1.6]:
			fr.stage(Vector3(0, 0, 6.0 - gap) * k, pl.head(), 0.0)
			await wait(0.3)
			var her := fr.body.eye()
			pl.camera.look_at(her)
			pl.camera.global_basis = Basis(Vector3.UP, turn) * pl.camera.global_basis
			fr.cut_in("Well, well. What do we have here?", 9.0)
			await wait(0.6)
			her = fr.body.eye()
			var eyes := pl.camera.global_transform
			var seen := (words.global_position - eyes.origin).normalized()
			var head := (her - eyes.origin).normalized()
			var middle := (-eyes.basis.z).angle_to(seen)
			var clear := head.angle_to(seen) - asin(minf(1.0, Speech.HEAD * k / eyes.origin.distance_to(her))) - words._half
			if not (middle < 0.5 and clear > -0.02):
				check(false, "her words are in view and off her face (%d away, turned %.1f: %.2f from the middle, %.2f clear)" % [gap, turn, middle, clear])
			fr.hush()
			await process_frame
			await process_frame
	check(not words.visible, "her words go when she has said them")
	fr.set_physics_process(false)
	fr.cut_in("Let me see what I can do with you.", 3.0)
	fr._speak(0.5)
	fr.say("You're all slimy~", 3.0)
	fr.say("There. Now you know your place.", 2.0)
	check(words.text.begins_with("Let me") and not fr.quiet(), "her next line waits for the one she is on")
	for i in 30:
		fr._speak(0.1)
	check(words.text == "You're all slimy~", "and comes after it")
	for i in 20:
		fr._speak(0.1)
	check(words.text.begins_with("There. Now"), "and so does the one after that")
	fr.say("Hm.")
	fr.cut_in("FOUND YOU~!", 1.0)
	check(words.text == "FOUND YOU~!", "a shout cuts in")
	for i in 16:
		fr._speak(0.1)
	check(not fr.talking() and not fr.quiet(), "what she was about to say is forgotten, and no joke comes right behind")
	fr.set_physics_process(true)


## Feet, deaths, being seen, hunting and capture.
func _harm() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var open := Vector3(-28, 0.05, 0)

	# Her foot against a standing player.
	await fresh(Friend.Mode.HUNTER, open)
	check(pl.is_on_floor(), "player stands on the floor")
	pl.take_foot(_edge_on(open, 1), 0.0, Friend.STOMP_FORCE, "her bare foot")
	check(not pl.health.dead and pl.health.locomotion() == BodyHealth.Move.CRAWL and pl.is_pinned,
		"caught by the edge of the foot: legs gone, alive, pinned")
	pl.free_from_pin()
	await wait(0.2)
	pl.toggle_prone()
	check(pl.prone, "crushed legs cannot stand up again")
	await fresh(Friend.Mode.HUNTER, open)
	pl.take_foot(Footprint.landing(open, 0.0), 0.0, Friend.STOMP_FORCE, "her bare foot")
	check(pl.health.dead and pl.health.instant, "caught under the middle of a stomp: dead at once")
	await wait(0.1)
	check(pl.fx.blackout == 1.0, "a full stomp goes dark straight away")
	await wait(4.0)
	check(game.phase == game.Phase.CARD and "Her bare foot" in game.recap.words(), "death ends on the recap, with the cause")
	await fresh(Friend.Mode.HUNTER, open)
	check(not pl.take_foot(open + Vector3(Footprint.HALF.x + 0.7, 0, 0), 0.0, Friend.STOMP_FORCE, "her bare foot"), "a near miss does nothing")

	# Any other death leaves a few aware seconds.
	await fresh(Friend.Mode.HUNTER, open)
	pl.health.damage(P.THORAX, 999.0, "her fingers")
	await wait(3.0)
	check(pl.health.dead and pl.limp and pl.prone and pl.fx.blackout < 0.1, "dying slowly: no control, still seeing")
	await wait(7.0)
	check(game.phase == game.Phase.CARD and "Her fingers" in game.recap.words(), "then the card")

	# Being seen.
	for pretend: float in [0.0, 1.0]:
		await fresh(Friend.Mode.HUNTER, open)
		fr.reset(Friend.Mode.HUNTER)
		fr.pretend_chance = pretend
		fr.knows = true
		fr.suspicion.see(1.0, open, 5.0)
		await wait(1.0)
		check(fr.state == Friend.State.NOTICED and not game.sfx.room.playing and pl.dread > 0.5,
			"when she sees you she goes still and the room falls silent")
		await wait(Friend.NOTICE_TIME)
		var expected := Friend.State.HUNT if pretend == 0.0 else Friend.State.PRETEND
		check(fr.state == expected, "then she hunts" if pretend == 0.0 else "or pretends she saw nothing")
	pl.global_position = Kitchen.HOME  # out of reach, to see her drop the act
	var acting := 0.0
	while fr.state == Friend.State.PRETEND and acting < 12.0:
		await physics_frame
		acting += 1.0 / 72
	check(fr.state == Friend.State.HUNT and acting > 4.0, "and comes for you later (%.1f s)" % acting)
	fr.pretend_chance = 0.35

	# She reaches every place she likes to stand.
	for mode: int in [Friend.Mode.CLUELESS]:
		await fresh(mode, Kitchen.HOME)
		fr.reset(mode)
		game.clock = 0.68 * Needs.DAY  # after the film, before bedtime
		var visited := {}
		var stretch := 0.0
		for i in 72 * 150:
			await physics_frame
			if fr._path.is_empty():
				visited[fr._spot] = fr.body.ground.distance_to(Kitchen.SPOTS[fr._spot].pos * Kitchen.K)
			for f in 2:
				var far := Vector2(fr.body.feet[f].x - fr.body.ground.x, fr.body.feet[f].z - fr.body.ground.z).length()
				stretch = maxf(stretch, far)
		check(visited.size() >= 4 and visited.values().max() < 8.0, "she walks her routine (%s)" % [visited])
		check(stretch < 8.0 * Kitchen.K, "her feet stay under her (max %.1f m)" % stretch)

	# A walk in a straight line: both legs do the same, and a foot never lifts high.
	fr.stage(Vector3(-34, 0, -12) * Kitchen.K, Vector3(40, 0, -12) * Kitchen.K, 0.0)
	fr._path = PackedVector3Array([Vector3(34, 0, -12) * Kitchen.K])
	var front := [0.0, 0.0]
	var back := [0.0, 0.0]
	var both := 0
	var high := 0.0
	for i in 420:
		fr._walk(1.0 / 72, 8.0 * Kitchen.K)
		await physics_frame
		if i < 190:
			continue
		both += 1 if fr._swing_foot < 0 else 0
		for f in 2:
			var ahead := (fr.body.feet[f] - fr.body.ground).dot(fr._forward()) / Kitchen.K
			front[f] = maxf(front[f], ahead)
			back[f] = maxf(back[f], -ahead)
			high = maxf(high, fr.body.feet[f].y / Kitchen.K)
	check(absf(front[0] - front[1]) < 0.5 and absf(back[0] - back[1]) < 0.5 and front[0] > 3.0 and back[0] > 3.0,
		"her steps are even (%s ahead, %s behind)" % [front, back])
	check(both > 40 and high < 1.2, "she walks with both feet down part of the time and barely lifts them (%d, %.1f)" % [both, high])
	if fr.body.rig != null and fr.body.rig._sway != null:
		var unit := fr.body.rig._center.global_basis.get_scale().y / fr.body.rig.skeleton.global_basis.get_scale().y
		check(absf(unit - 1.0) < 0.01, "her hair swings at her own size (%.3f)" % unit)

	# Hunting a player who stands still in the open.
	await fresh(Friend.Mode.HUNTER, open)
	fr.reset(Friend.Mode.HUNTER)
	fr.suspicion.hear(1.0, open)
	var t := 0.0
	while t < 80.0 and not pl.is_pinned and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
	check(t < 80.0, "she finds and stomps a player in the open (%.1f s, %s)" % [t, "pinned" if pl.is_pinned else pl.health.cause])

	# Pinned while hostile, never pulling free: the dollhouse.
	await fresh(Friend.Mode.HUNTER, open)
	fr.reset(Friend.Mode.HUNTER)
	fr._place_at(open + Vector3(0, 0, 15), 0.0)
	fr.body.feet[0] = _edge_on(open, 0)
	fr._land_foot(0, Friend.STOMP_FORCE, "stomp")
	check(fr.state == Friend.State.PINNING, "landing on the player starts the pin")
	fr.pin.keep_chance = 1.0
	fr.pin.elapsed = 8.0
	fr.pin.still = -100.0
	await wait(1.0)
	check(game.phase == game.Phase.KEPT and game.captivity.trip != null and pl.fx.blackout == 0.0, "she takes you, and you are awake for it")
	game.captivity.trip.arrive()
	await wait(1.0)
	check(game.kitchen.dollhouse.visible and pl.global_position.distance_to(Kitchen.DOLLHOUSE) < 1.5, "capture leads to the dollhouse")
	var face := (fr.body.eye() - pl.head())
	print("      face offset in dollhouse: ", face)
	await wait(12.0)
	check(game.phase == game.Phase.KEPT and pl.active, "and there she keeps you")


## Where to put her foot, facing -Z, so that its right edge just catches whoever stands at `p`.
func _edge_on(p: Vector3, side: int) -> Vector3:
	var at := Footprint.landing(Vector3(p.x, 0, p.z), 0.0, side)
	while Footprint.contains(p + Vector3(0.35, 0, 0), at, 0.0, side):
		at.x -= 0.1
	return at


## Being mistaken for a bug, meals, hiding, climbing and staying alive.
func _life() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k: Kitchen = game.kitchen
	var open := Vector3(-28, 0.05, 0)

	# At first she takes the player for an insect.
	await fresh(Friend.Mode.HUNTER, open)
	fr.reset(Friend.Mode.HUNTER)
	fr.suspicion.see(1.0, open, 5.0)
	await wait(0.2)
	check(fr.state == Friend.State.HUNT and not fr.knows and "BUG" in fr._bubble.text, "a first glimpse is just a bug to stomp")
	fr._place_at(open + Vector3(0, 0, 15), 0.0)
	fr.body.feet[0] = _edge_on(open, 0)
	fr._set_state(Friend.State.STUNNED)
	fr._land_foot(0, Friend.STOMP_FORCE, "stomp")
	fr.pin.still = -100.0
	await wait(3.0)
	check(fr.knows, "with the player under her foot she finds out who it is")

	# Dinner.
	await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
	fr.reset(Friend.Mode.HUNTER)
	fr.hungry = true
	var spent := 0.0
	while spent < 40.0 and not (fr.state == Friend.State.MEAL and fr._meal > 2.1):
		await physics_frame
		spent += 1.0 / 72
	check(fr.body.sit == 1.0 and fr.body.ground.distance_to(Friend.SEAT) < 1.0, "she sits down to eat (after %.0f s)" % spent)
	await wait(40.0)
	check(fr._crumbs_left().size() >= 4, "crumbs land by her feet (%d)" % fr._crumbs_left().size())
	var landed := 0
	var nearest := INF
	for c: Item in fr._crumbs_left():
		if c.global_position.y < 1.0 and k.is_covered(c.global_position):
			landed += 1
			nearest = minf(nearest, c.global_position.distance_to(Friend.UNDER_TABLE))
	# One may still be falling.
	check(landed >= 3 and landed >= fr._crumbs_left().size() - 1 and nearest < 20.0,
		"on the floor under the table (closest %.0f m from her feet)" % nearest)
	pl.global_position = Friend.UNDER_TABLE + Vector3(0, 0.05, -14)
	fr.suspicion.hear(1.0, pl.global_position)
	fr.suspicion.value = 80.0
	var hits := 0.0
	while hits < 6.0 and not pl.is_pinned and not pl.health.dead:
		await physics_frame
		hits += 1.0 / 72
	check(hits < 6.0, "a noisy player under the table gets stamped on (%.1f s)" % hits)
	await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
	fr.reset(Friend.Mode.HUNTER)
	fr._place_at(Vector3(30, 0, 22) * Kitchen.K, 0.0)
	for n in 8:
		fr.dropped_crumb.emit(Friend.UNDER_TABLE + Vector3(n * 3.0 - 10.0, 1.0, n - 4.0))
	fr._sweep = 0
	fr._set_state(Friend.State.CLEAN)
	await wait(32.0)
	check(fr._crumbs_left().is_empty() and fr.state != Friend.State.CLEAN, "too many crumbs and she wipes them all up")

	# Hiding.
	await fresh(Friend.Mode.HUNTER, Vector3(-57, 0.05, -80))
	fr._place_at(Vector3(-57, 0, -37), 0.0)
	fr.body.look_at_point = pl.head()
	await wait(1.0)
	check(fr.visibility() == 0.0, "she cannot see under the counter while standing")
	fr._place_at(k.lookout(pl.global_position), 0.0)
	fr._crouch_goal = 1.0
	await wait(3.0)
	check(fr.visibility() > 0.0, "but she can from her hands and knees (eyes at %.1f m)" % fr.body.eye().y)
	pl.global_position.z = -55.0
	fr.enabled = true
	fr.knows = true
	fr._since_hunt = 0.0
	fr.suspicion.see(1.0, pl.global_position, 5.0)
	var grab := 0.0
	while grab < 25.0 and fr.captured_count == 0:
		await physics_frame
		grab += 1.0 / 72
	check(fr.captured_count == 1, "hiding near the front edge gets you grabbed (%.0f s)" % grab)
	check(k.is_covered(pl.global_position), "under the counter counts as cover")

	# Climbing: pull hand over hand up the towel and onto the worktop.
	await fresh(Friend.Mode.CLUELESS, Vector3(11.4, 0.05, Kitchen.COUNTER_FRONT * Kitchen.K + 1.25))
	pl.flat = false  # drive the hands directly
	pl.health.stamina = 100.0
	var hand := 0
	for step in 120:
		if pl.global_position.y > 51.0:
			break
		await _pull_up(pl, hand)
		hand = 1 - hand
	check(pl.global_position.y > 51.0, "climbs the towel onto the worktop (y %.1f, stamina %.0f)" % [pl.global_position.y, pl.health.stamina])
	pl.hands[0].forced_grip = false
	pl.hands[1].forced_grip = false
	await wait(0.5)
	check(pl.is_on_floor() and pl.global_position.y > 51.0, "and stands there")
	pl.flat = true

	# Eating, sleeping and the day count.
	await fresh(Friend.Mode.CLUELESS, Kitchen.HOME)
	pl.needs.level.food = 20.0
	pl.consumed.emit("crumb")
	check(pl.needs.level.food == 45.0, "a crumb fills the stomach")
	pl.health.damage(P.L_LEG, 999.0, "stomp")
	pl.needs.level.energy = 30.0
	pl._set_prone(true, Vector3.RIGHT)
	await wait(8.0)
	check(game.day == 2 and game.phase == game.Phase.PLAYING and pl.needs.level.energy > 95.0, "lying still at home sleeps until day 2")
	check(pl.health.is_crushed(P.L_LEG) and pl.health.bleed[P.L_LEG] == 0, "sleep closes wounds but does not mend a crushed leg")
	check(game._items.any(func(i: Variant) -> bool: return is_instance_valid(i) and i.kind == "water"), "a new day brings water")
	check(FileAccess.file_exists(game.SAVE), "sleeping saves the run")
	fr = game.friend
	check(fr.dirt > 0.0, "her soles get dirtier overnight")
	var grime: float = fr.dirt
	game.to_menu()
	check(game._buttons[3].visible, "and the menu offers to continue")
	game.resume()
	check(game.day == 2 and pl.health.is_crushed(P.L_LEG), "with the same day and the same wounds")
	fr = game.friend
	check(is_equal_approx(fr.dirt, grime), "and the same dirt on her soles")
	fr.dirt = 1.0
	for i in 100:
		fr.pass_night()
		if fr.dirt == 0.0:
			break
	check(fr.dirt == 0.0, "until she washes them")
	pl.needs.level.water = 0.0
	pl.needs.failing = Needs.DESPERATE - 0.5
	await wait(10.0)
	check(game.phase == game.Phase.CARD and "Thirst" in game.recap.words() and game.recap.days == 1 and "day 2" in game.recap.words(), "thirst kills, and the recap counts the days")

	check(not FileAccess.file_exists(game.SAVE), "death erases the save")

	# Smell.
	await fresh(Friend.Mode.CLUELESS, open)
	fr = game.friend
	fr.stage(open + Vector3(14, 0, 0), open + Vector3(14, 0, -60), 0.0)
	var foot: Vector3 = fr.nearest_foot(open)
	var beside := foot + Vector3(-Footprint.HALF.x - 1.5, 1.5, 0)
	fr.dirt = 0.0
	var fresh_smell: float = fr.foot_smell(beside)
	fr.dirt = 1.0
	check(fr.foot_smell(beside) > fresh_smell * 2.0 and fr.foot_smell(foot + Vector3(-100, 0, 0)) == 0.0,
		"dirty feet smell much stronger (%.2f, clean %.2f), and not from afar" % [fr.foot_smell(beside), fresh_smell])
	pl.global_position = beside * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)
	await wait(3.0)
	check(pl.mind.smell > 0.4 and pl.mind.level < Mind.FULL and pl.health.max_stamina() < 90.0, "next to them your mind and strength drain")
	var sane := await _step_away(pl)
	pl.mind.level = 0.0
	await wait(0.2)
	var stuck_at := await _step_away(pl)
	check(sane > 1.0 and pl.mind.broken and stuck_at < 0.3, "a broken mind can't walk out of it (%.2f, sane %.2f)" % [stuck_at, sane])
	pl.mind.broken_for = Mind.BLACKOUT
	await wait(0.3)
	check(pl.limp and game._ending_kind == "mind gave out", "too long, and you pass out")

	# Exhaustion.
	await fresh(Friend.Mode.CLUELESS, open)
	pl.needs.level.energy = 0.0
	await wait(1.0)
	check(pl.limp and game._ending_kind == "passed out", "no sleep for too long: down on the spot")
	await wait(6.0)
	check(game.day == 2 and pl.active and pl.global_position.distance_to(open) < 3.0, "waking up where you fell")

	# Breath.
	var heard: Array[float] = []
	var listen := func(_p: Vector3, loud: float) -> void: heard.append(loud)
	await fresh(Friend.Mode.CLUELESS, open)
	pl.noise.connect(listen)
	pl.flat = false
	pl.hands[0].position = pl.camera.position + Vector3(0, 1.0, 0)
	pl.hands[1].position = pl.camera.position + Vector3(0, 1.0, 0)
	pl.health.stamina = 0.0
	await wait(2.0)
	check(not heard.is_empty(), "panting can be heard")
	heard.clear()
	pl.hands[1].position = pl.camera.position - Vector3(0, 0.08, 0)
	pl.health.stamina = 0.0
	await wait(5.0)
	check(heard.is_empty() and pl.mouth_covered, "a hand over the mouth silences it")
	await wait(4.0)
	check(heard.has(0.5), "until the air runs out")
	pl.noise.disconnect(listen)
	pl.flat = true

	# Night, and tricks.
	await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
	fr.reset(Friend.Mode.HUNTER)
	fr.sleepy = true
	var gone := 0.0
	while gone < 60.0 and not k.bedroom.bed.asleep():
		await physics_frame
		gone += 1.0 / 72
	check(k.bedroom.bed.asleep() and fr.body.bed == 1.0, "she goes to bed (%.0f s)" % gone)
	fr.dirt = 0.0
	fr.peckish = true
	gone = 0.0
	while gone < 60.0 and not (fr.state == Friend.State.SNACK and fr._meal > 0.0):
		await physics_frame
		gone += 1.0 / 72
	await wait(20.0)
	check(fr.state == Friend.State.SNACK and fr.quiet_feet and fr._crumbs_left().size() > 2, "and comes down quietly, dropping food (%d)" % fr._crumbs_left().size())
	check(fr.dirt > 0.0 and fr.dirt < 0.5, "picking up dirt as she walks (%.2f)" % fr.dirt)
	fr._sneak_in = 0.5
	fr._lost_at = Vector3(-57, 0, -60)
	fr.knows = true
	fr.away = true
	fr._set_state(Friend.State.AWAY)
	await wait(2.0)
	check(fr.visible and fr.quiet_feet and fr.state == Friend.State.INVESTIGATE, "or creeps back on tiptoe to where she lost you")

	# There is always somewhere to run.
	var worst := 0.0
	for x in range(-105, 106, 5):
		for z in range(-45, 81, 5):
			var here := Vector2(x, z)
			var near := INF
			for c in k.covers:
				var r: Rect2 = c.rect
				near = minf(near, here.distance_to(here.clamp(r.position, r.end)))
			worst = maxf(worst, near)
	check(worst < 45.0, "a hiding place is never more than %.0f m away" % worst)
	# She really does get to a player anywhere in the open.
	var stuck := 0
	for i in 12:
		var p := Vector3(randf_range(-100, 100), 0, randf_range(-45, 78))
		if k.can_stand(p) and k.path(Kitchen.SPOTS[0].pos * Kitchen.K, p)[-1].distance_to(p) > 9.0:
			stuck += 1
	check(stuck == 0, "she can walk to any open spot")
	pl.flat = true


## The same kitchen for players of other sizes.
func _sizes() -> void:
	for cm: float in [1.5, 6.0, 8.5]:
		game.queue_free()
		await process_frame
		Kitchen.size_cm = cm
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		Kitchen.size_cm = cm  # whatever the settings file says
		await wait(0.3)
		var pl: Player = game.player
		var fr: Friend = game.friend
		var k: Kitchen = game.kitchen
		var big := Kitchen.K
		var open := Vector3(-10 * big, 0.05, 0)
		await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
		check(pl.is_on_floor() and k.is_covered(pl.head()), "%.1f cm: home is a safe floor" % cm)
		var ahead := Kitchen.HOME
		var low := minf(1.0, Kitchen.GAP * 0.8)  # the tallest players have to crawl
		var params := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * low, Vector3(-HALF_IN * big, low, ahead.z), Layers.WORLD)
		check(game.get_world_3d().direct_space_state.intersect_ray(params).is_empty(), "%.1f cm: the way out of home is open" % cm)
		await fresh(Friend.Mode.HUNTER, open)
		check(pl.is_on_floor() and not k.is_covered(pl.head()), "%.1f cm: stands in the open" % cm)
		fr.reset(Friend.Mode.HUNTER)
		fr.pretend_chance = 0.0
		fr.suspicion.hear(1.0, open)
		var t := 0.0
		while t < 60.0 and not pl.is_pinned and not pl.health.dead:
			await physics_frame
			t += 1.0 / 72
		check(t < 60.0, "%.1f cm: she finds and stomps a player in the open (%.1f s)" % [cm, t])
		await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
		fr.reset(Friend.Mode.HUNTER)
		fr.hungry = true
		t = 0.0
		while t < 40.0 and not (fr.state == Friend.State.MEAL and fr._meal > 2.1):
			await physics_frame
			t += 1.0 / 72
		check(fr.body.sit == 1.0 and fr.body.ground.distance_to(Friend.SEAT) < big, "%.1f cm: she sits at the table" % cm)
		await fresh(Friend.Mode.HUNTER, open)
		game._on_captured()
		await wait(0.2)
		game.captivity.trip.arrive()
		await wait(1.0)
		check(pl.global_position.distance_to(Kitchen.DOLLHOUSE) < 1.5, "%.1f cm: capture leads to the dollhouse" % cm)
		var face := fr.body.eye() - pl.head()
		check(absf(rad_to_deg(atan2(face.y, Vector2(face.x, face.z).length()))) < 25.0,
			"%.1f cm: her eye is level with the dollhouse window (%s)" % [cm, face])

	# Changing the size rebuilds the world and is remembered.
	var had := FileAccess.get_file_as_bytes(game.SETTINGS)
	current_scene = game
	game.set_size(4.5)
	await wait(0.5)
	game = current_scene
	check(Kitchen.size_cm == 4.5 and is_equal_approx(Kitchen.K, 1.9) and game.phase == game.Phase.MENU,
		"choosing a size rebuilds the kitchen for it")
	var kept := ConfigFile.new()
	kept.load(game.SETTINGS)
	check(kept.get_value("player", "size_cm") == 4.5, "the chosen size is remembered")
	await _swap_looks()
	if had.is_empty():
		DirAccess.remove_absolute(game.SETTINGS)
	else:
		FileAccess.open(game.SETTINGS, FileAccess.WRITE).store_buffer(had)
	# Back to the main size for whatever runs next.
	game.set_size(3.0)
	await wait(0.5)
	game = current_scene
	if had.is_empty():
		DirAccess.remove_absolute(game.SETTINGS)
	else:
		FileAccess.open(game.SETTINGS, FileAccess.WRITE).store_buffer(had)


## The boots and the sock by the door, and what they do to you in the end.
func _her_things() -> void:
	var pl: Player = game.player
	var smells: Smells = game.kitchen.smells
	for place: String in ["sock", "boot"]:
		var line: PackedVector3Array = smells.places.filter(func(p: Dictionary) -> bool: return p.name == place)[0].line
		var out := (line[0] - line[1]).normalized()
		await fresh(Friend.Mode.CLUELESS, line[0] * Vector3(1, 0, 1) + out * 2.0 + Vector3(0, 0.05, 0))
		pl._set_prone(true, -out)
		check(smells.at(pl.head()).inside == "", "in front of the %s is not in it" % place)
		# Crawl along the middle to the deepest point.
		for goal in line.slice(1, -1):
			for i in 400:
				var to := (goal - pl.global_position) * Vector3(1, 0, 1)
				if to.length() < 0.4:
					break
				pl.velocity = to.normalized() * 6.0 + Vector3(0, -2, 0)
				pl.move_and_slide()
				await physics_frame
		var end := line[line.size() - 2] * Vector3(1, 0, 1)
		check((pl.global_position * Vector3(1, 0, 1)).distance_to(end) < 0.8, "you can crawl to the end of the %s (%s)" % [place, pl.global_position - end])
		var here := smells.at(pl.head())
		check(here.inside == place and here.strength > 0.8 and game.kitchen.is_covered(pl.global_position), "it hides you, and it reeks (%.2f)" % here.strength)
		pl.velocity = Vector3.ZERO
		pl.global_position.y += 0.1
		await wait(1.0)
		check(pl.global_position.y > -0.05 and pl.global_position.y < (0.5 if place == "sock" else 1.8), "and holds you up (%.2f)" % pl.global_position.y)
		if place == "boot":
			break
		# Climbing or dragging yourself out does not work either.
		pl.mind.level = 0.0
		await wait(0.2)
		var pull := pl._held_back(out * 2.0, Vector3.ONE)
		check(pl.mind.broken and pull.dot(out) < 0.4, "with a broken mind your arms won't pull you out (%.2f)" % pull.dot(out))
		check(pl._held_back(-out, Vector3.ONE).dot(-out) > 0.6, "only further in")
		pl.mind.blackouts = 2
		pl.mind.broken_for = Mind.BLACKOUT
		await wait(6.0)
		check(game._ending_kind == "enthralled" and not FileAccess.file_exists(game.SAVE), "the third time the run is over")
		await wait(5.0)
		check(pl.fx.blackout == 1.0, "and you wake only when she comes")
		await wait(17.0)
		var toes: float = game.friend.body.feet[1].distance_to(pl.global_position)
		check(toes < Footprint.HALF.y + 1.2 and pl.limp and not pl.active, "with her foot in the sock (%.1f)" % toes)
		var stuck := pl.global_position
		await wait(60.0)
		check(game.phase == game.Phase.ENDING and pl.global_position.distance_to(stuck) < 0.3, "it does not end, and there is no way out")
		game._enthralled.held = Enthralled.HOLD - 0.001
		check(game._enthralled.run(1.0 / 72, true), "until you let go")
		game._enthralled = null
		game._show_recap("your own mind: you never left her")
		check(Recap.kind_of(game.recap.cause) == "mind" and game.recap.comment in Recap.KNOWING.mind, "and she has something to say about it")
	# Food for the desperate.
	await fresh(Friend.Mode.CLUELESS, Vector3(-28, 0.05, 0))
	pl.needs.level.water = 10.0
	game._on_consumed("sweat")
	check(pl.needs.level.water > 30.0 and pl.mind.level < Mind.FULL - 20.0, "her sweat keeps you alive and costs you some of your mind")
	pl.mind.level = 40.0
	await wait(0.1)
	pl.health.damage(BodyHealth.Part.L_ARM, 15.0, "a squeeze")
	await wait(0.1)
	check(pl.mind.level > 50.0, "pain clears your head")
	pl.mind.scars.assign([Mind.Scar.STEPS, Mind.Scar.VOICE])
	game._phantom = 0.1
	await wait(1.5)
	check(game._phantom_steps >= 1, "you hear steps that aren't there")


## Kept by her, act by act.
## Teasing you comes in several ways, and `choose` names the one she picked.
func _fits(what: String, acts: Array) -> bool:
	return what in acts or "tease" in acts and what in Teasing.WAYS


func _kept() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var c := await _capture()
	check(c.place == "dollhouse" and pl.active and c.act == "", "kept in the dollhouse, alone at first")
	await wait(5.0)
	check(fr.away and not fr.visible, "she goes away")
	# The walls hold.
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		pl.global_position = Kitchen.DOLLHOUSE + Vector3(0, 0.05, 0)
		for i in 150:
			pl.velocity = way * 5.0 + Vector3(0, -1, 0)
			pl.move_and_slide()
		var off := pl.global_position - Kitchen.DOLLHOUSE
		check(game.kitchen.dollhouse.room_at(pl.global_position) != "" and absf(off.y) < 0.5, "you can't walk out of it (%s)" % off)

	c.boredom = 0.0
	c.anger = 0.0
	check(_fits(c.choose(), Captivity.ACTS[Captivity.Mood.FINE]), "a calm her gives orders and work")
	c.boredom = 0.9
	check(_fits(c.choose(), Captivity.ACTS[Captivity.Mood.BORED]), "a bored her plays with you")
	c.anger = 0.9
	check(_fits(c.choose(), Captivity.ACTS[Captivity.Mood.ANGRY]), "an angry her punishes you")
	for i in 30:
		c.last_act = "crush"
		if c.choose() == "crush":
			check(false, "never the same twice")
	check(true, "never the same twice in a row")

	# Orders.
	c.boredom = 0.2
	c.anger = 0.3
	c.start("order")
	check(fr.visible and not fr.away, "she comes back to the window")
	c._order = "down"
	pl._set_prone(true, Vector3.BACK)
	await wait(9.0)
	check(c.act == "" and c.anger < 0.2 and c.boredom > 0.3, "obeying calms her and bores her")
	c.start("order")
	c._order = "dance"
	await wait(14.0)
	check(c.act == "" and c.anger > 0.35, "ignoring her makes her angry")
	c.start("gift")
	await wait(3.5)
	check(game._items.any(func(i: Variant) -> bool: return is_instance_valid(i) and i.kind == "water" and i.global_position.distance_to(Kitchen.DOLLHOUSE) < 4.0), "being good gets you fed")

	# Pain.
	pl.mind.level = 20.0
	var before: float = pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b)
	c.start("squeeze")
	await wait(6.0)
	check(_face_to_face(), "she holds you up in the open, clear of the counter")
	await wait(3.5)
	check(pl.mind.level > 25.0 and not pl.health.dead, "a squeeze hurts and clears your head (%.0f)" % pl.mind.level)
	check(pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b) < before, "and costs you health")
	check(c.act == "" and pl.active and not pl.is_pinned, "then she lets go")

	# The three ways a tasting ends.
	for fate: String in ["spat", "swallowed", "finished"]:
		c = await _capture()
		c.start("taste")
		await wait(4.0)
		check(pl.held and not pl.active, "nothing you do matters in her hand")
		c._fate = fate
		await wait(2.0)
		check(_face_to_face(), "you see her face up close")
		for i in 72 * 45:
			if c.act == "" or pl.health.dead:
				break
			if c.time > 9.0 and c.time < 9.1 and not c.tasting.legs:
				check(c.tasting.maw.inside and c.tasting.maw.to_local(pl.head()).z < -0.1, "your head is behind her lips")
			await physics_frame
		await wait(0.2)
		if fate == "spat":
			check(not pl.health.dead and c.act == "" and pl.active, "she spits you out")
		else:
			check(pl.health.dead and game._ending_kind == "died", "or it kills you: %s" % pl.health.cause)

	# Crushed slowly, lying still.
	c = await _capture()
	c.anger = 0.8
	c.start("crush")
	await wait(12.0)
	check(fr.body.feet[1].y < 0.6 and pl.limp, "her foot comes down slowly")
	await wait(4.0)
	check(not pl.health.dead and c.act == "" and c.anger < 0.4, "lying still, you live and she calms down")

	# Cleaning.
	pl.flat = false
	fr.dirt = 0.8
	for tongue: bool in [false, true]:
		c = await _capture()
		fr.dirt = 0.8
		c.start("lick" if tongue else "scrub")
		await wait(1.0)
		var gap := c._sole_centre().x - pl.head().x
		check(c.spots.size() == Captivity.SPOTS and absf(gap) < 13.0, "her sole is there in front of you (%.1f)" % gap)
		for s in c.spots:
			for i in 72 * 12:
				if s.left <= 0.0 or c.act == "":
					break
				if tongue:
					pl.global_position = Vector3(s.pos.x + 0.4, 0.05, s.pos.z)
					pl.camera.global_position = s.pos + Vector3(0.35, 0, 0)
				else:
					pl.global_position = Vector3(s.pos.x + 0.6, 0.05, s.pos.z)
					pl.hands[0].global_position = s.pos + Vector3(0.05, 0.12 * sin(i * 0.5), 0)
				await physics_frame
		await wait(0.2)
		check(c.act == "" and fr.dirt < 0.4, "the dirt comes off %s (%.2f left)" % ["with your tongue" if tongue else "with your hands", fr.dirt])
		pl.camera.position = Vector3(0, 1.6, 0)
	pl.flat = true
	c = await _capture()
	fr.dirt = 0.8
	c.anger = 0.0
	c.start("scrub")
	await wait(102.0)
	check(c.act == "" and c.anger > 0.4 and fr.dirt > 0.75, "doing nothing makes her angry")

	# Teasing.
	c = await _capture()
	c.start("tease")
	await wait(3.2)
	pl.origin.look_at(pl.origin.global_position + Vector3.RIGHT)
	var calm: float = pl.mind.level
	await wait(3.0)
	var away: float = calm - pl.mind.level
	pl.origin.look_at(pl.origin.global_position + Vector3.LEFT)
	calm = pl.mind.level
	await wait(3.0)
	check(calm - pl.mind.level > away + 15.0, "looking at her feet eats your mind (%.0f, away %.0f)" % [calm - pl.mind.level, away])
	check(pl.fx.narrowness() > 0.2, "and you see it happening")
	pl.origin.look_at(pl.origin.global_position + Vector3.RIGHT)
	await wait(1.2)
	calm = pl.mind.level
	await wait(1.0)
	check(calm - pl.mind.level < 0.5 and not pl.fx._narrow.has("tease"), "looking away stops it (%.1f, %s)" % [calm - pl.mind.level, pl.fx._narrow])
	pl.origin.look_at(pl.origin.global_position + Vector3.LEFT)
	pl.mind.hurt(Mind.FULL)
	pl.global_position += Vector3(0, 0, -6)
	await wait(0.3)
	var from := pl.global_position.z
	await wait(4.5)  # she turns her foot over first
	check(pl.global_position.z > from + 1.0, "once it breaks, you walk to her toes (%.1f)" % (pl.global_position.z - from))

	# Her foot over you: harmless if you stay and look down.
	c = await _capture()
	c.start("hover")
	pl.camera.rotation = Vector3(-0.8, 0, 0)
	var lowest := INF
	for i in 72 * 16:
		await physics_frame
		if c.time > 4.0:
			lowest = minf(lowest, fr.body.feet[1].y - pl.head().y)
	check(lowest > 0.3 and lowest < 0.6, "her foot stops just above your head (%.2f m)" % lowest)
	check(c.teasing._caught < 0.0 and not pl.is_pinned, "and stays off you while you stay where you are")
	pl.camera.rotation = Vector3.ZERO
	c = await _capture()
	c.start("hover")
	await wait(5.0)
	pl.global_position.z += 2.0 * Kitchen.K
	await wait(4.0)
	check(c._on_you and pl.is_pinned, "but it comes down on you if you run")

	# Toes that push you over and stay on you.
	c = await _capture()
	c.start("nudge")
	var start_at := pl.global_position
	await wait(10.0)
	check(pl.global_position.distance_to(start_at) > 1.5, "her toes push you along (%.1f m)" % pl.global_position.distance_to(start_at))
	await wait(5.0)
	check(pl.is_pinned and pl.prone, "and then you lie under them")

	# The rag.
	c = await _capture()
	fr.dirt = 0.8
	pl.marks.dirt = 0.0
	c.start("rag")
	await wait(12.0)
	check(pl.held and pl.marks.dirt > 0.5, "she wipes her sole with you (%.2f)" % pl.marks.dirt)
	check(c.teasing._shows >= 1, "and holds you up to look at it")
	await wait(33.0)
	check(fr.dirt < 0.6, "and her foot is cleaner for it (%.2f)" % fr.dirt)
	check(not c._possible("rag") if fr.dirt < 0.15 else c._possible("rag"), "she only needs a rag when her feet are dirty")

	# How often you meet her feet, whatever her mood.
	c = await _capture()
	for mood: Vector2 in [Vector2(0.2, 0.0), Vector2(0.8, 0.0), Vector2(0.2, 0.8)]:
		c.boredom = mood.x
		c.anger = mood.y
		var gap := 0
		var worst := 0
		for i in 60:
			c.last_act = c.choose()
			gap = 0 if c.last_act in ["tease"] + Teasing.WAYS else gap + 1
			worst = maxi(worst, gap)
			c._since.tease = gap
		check(worst <= Captivity.TEASE_EVERY, "her feet come back at least every %d visits (%d)" % [Captivity.TEASE_EVERY + 1, worst])
	c._since = {tease = 0, food = 9}
	pl.needs.level.water = 20.0
	check(c.choose() == "slop", "in a bad mood, what she feeds you is disgusting")
	c.anger = 0.0
	check(c.choose() == "gift", "in a good mood it isn't")

	# What she feeds you in a bad mood.
	for meal: String in Owning.SLOP:
		for obey: bool in [true, false]:
			c = await _capture()
			c.anger = 0.6
			pl.needs.level = {"food": 30.0, "water": 30.0, "energy": 100.0}
			pl.mind.level = 90.0
			c.start("slop")
			c.owning._meal = meal
			await wait(8.2)
			for kind: String in [meal, "saliva"]:
				check(game._items.any(func(i: Item) -> bool: return is_instance_valid(i) and i.kind == kind and i.global_position.distance_to(Kitchen.DOLLHOUSE) < 4.0), "%s is served" % kind)
				if obey:
					game._on_consumed(kind)
			await wait(0.3 if obey else 28.0)
			check(c.act == "" and pl.needs.level.water > 45.0 and pl.mind.level < 88.0, "%s: you drink, and it costs you some of your mind (%s, %.0f, %.0f)" % ["obeying" if obey else "refusing", c.act, pl.needs.level.water, pl.mind.level])
			check((c.anger < 0.6 and pl.needs.level.food > 40.0) if obey else (c.anger > 0.6 and pl.needs.level.food < 31.0), "eating calms her, refusing doesn't (%.2f)" % c.anger)
			for i in game._items:
				if is_instance_valid(i) and i.kind in [meal, "saliva"]:
					i.queue_free()

	# Marked as hers.
	c = await _capture()
	for what: String in ["smear", "snot", "wipe", "bell", "collar", "dress"]:
		fr.dirt = 0.7
		c.start(what)
		await wait(5.6)
		if what != "wipe":
			check(_face_to_face(), "%s: up at her face" % what)
		await wait(10.5)
		check(c.act == "" and pl.active and not pl.is_pinned and not pl.health.dead, "%s ends and she lets go" % what)
	var m := pl.marks
	check(m.saliva > 0.7 and m.snot > 0.9 and m.dirt > 0.5, "three kinds of filth on you (%.2f, %.2f, %.2f)" % [m.saliva, m.snot, m.dirt])
	check(m.bell and m.collar and m.costume and not c.owning.possible("bell"), "a bell, a collar and a costume")
	pl.mind.level = 60.0
	c.time = 5.0
	calm = pl.mind.level
	await wait(4.0)
	check(pl.mind.level < calm - 0.5, "it wears you down, even alone (%.1f)" % (calm - pl.mind.level))
	c.start("order")
	c._order = "still"
	c.owning._wait = 0.0
	fr.cut_in("Now, hold still for me.", 1.0)
	calm = pl.mind.level
	await wait(1.6)
	check(fr._bubble.text == "Now, hold still for me." and c.owning._wait <= 0.0, "she doesn't insult you in the middle of what she is saying")
	c._order = "still"
	c.time = 0.0
	fr.hush()
	fr._silent = 99.0
	c.owning._wait = 0.0
	calm = pl.mind.level
	await wait(0.2)
	check(calm - pl.mind.level > Marks.MOCKERY * 0.8, "her laughing at you hurts more")
	for knot: String in ["ankle", "toe"]:
		c.start("leash")
		c.owning.tied_to = knot
		await wait(16.0)
		check(c.act == "leash" and c.owning.dragged > 1.0, "tied to her %s, you are dragged along (%.1f)" % [knot, c.owning.dragged])
		var apart := (c.owning.anchor() - pl.global_position) * Vector3(1, 0, 1)
		check(apart.length() < Owning.ROPE[knot] + 2.5, "the thread doesn't stretch (%.1f)" % apart.length())
		check(pl.global_position.y > -0.1, "and you stay above the floor (%.2f)" % pl.global_position.y)
		await wait(14.0)
		check(c.act == "" and pl.active and not pl.health.dead, "and back home alive")
	pl.health = BodyHealth.new()
	pl.health.fractured[P.L_LEG] = true
	pl.health.wounded[P.L_LEG] = true
	c.start("nurse")
	await wait(14.0)
	check(not pl.health.fractured[P.L_LEG] and pl.health.splinted[P.L_LEG] and pl.health.covered[P.L_LEG], "she can put you back together")
	pl.health.fractured[P.R_LEG] = true
	c.owning.mend(P.R_LEG, true)
	check(pl.health.crooked[P.R_LEG] and pl.health.locomotion() == BodyHealth.Move.LIMP, "and sometimes a bone ends up wrong for good")

	# The jar, her boot, and the night.
	for where: Array in [["jar", "jar"], ["shoe", "boot"]]:
		c = await _capture()
		c.start(where[0])
		await wait(6.0)
		check(c.place == where[1] and pl.active, "she puts you in the %s" % where[1])
		await wait(3.0)
		check(pl.mind.smell > 0.15, "where it smells (%.2f)" % pl.mind.smell)
		if where[0] == "jar":
			check(c._weak == null and c._jar.lid.visible, "nothing in the jar is loose, and the lid is on")
			check(pl.burrow > 0.5, "you wade through her sock (%.2f)" % pl.burrow)
			for i in 8:
				pl.velocity = Vector3.ZERO
				var way := Vector3.BACK.rotated(Vector3.UP, i * 0.8)
				for n in 72:
					pl.velocity = way * 5.0
					pl.move_and_slide()
					await physics_frame
				var off := (pl.global_position - Kitchen.DOLLHOUSE) * Vector3(1, 0, 1)
				if off.length() > Jar.INNER or off.length() < 1.0:
					check(false, "you reach the glass and no further (%.2f)" % off.length())
	c = await _capture()
	game.clock = Needs.DAY * 0.9
	c.start("gift")
	await wait(3.5)
	check(c.place == "sock", "in the evening it is her sock")
	pl._set_prone(true, pl.facing())
	await wait(8.0)
	check(game.day == 2 and game.phase == game.Phase.KEPT and game.captivity == c, "sleeping there, you wake up still hers")
	check(not FileAccess.file_exists(game.SAVE), "and nothing is saved")

	# Out.
	pl.flat = false
	for place: String in ["dollhouse", "sock", "boot"]:
		c = await _capture()
		c.go_to(place)
		await wait(4.5)
		var h := pl.hands[0]
		h.forced_grip = true
		for i in 72 * 40:
			if not is_instance_valid(c) or c.free:
				break
			c.time = 5.0
			pl.health.stamina = 50.0
			h.global_position = c._weak.global_position + Vector3(0, 0.1 * sin(i * 0.12), 0.1)
			await physics_frame
		h.forced_grip = false
		await wait(0.2)
		check(game.phase == game.Phase.PLAYING and game.captivity == null and pl.active, "the loose spot in the %s gives way" % place)
		check(fr.enabled and fr.knows and pl.global_position.y > -0.2, "and she will be looking for you")
	pl.flat = true


## Straight to being kept.
## Neither of you is over or inside the counter.
func _face_to_face() -> bool:
	var front := Kitchen.COUNTER_FRONT * Kitchen.K
	# Her arm is over the edge of the counter, well above it, and she is not.
	return game.player.head().z > front - 1.0 and game.friend.body.eye().z > front + 1.0 and game.friend.body.crouch < 0.05


func _capture() -> Captivity:
	await fresh(Friend.Mode.HUNTER, Vector3(-28, 0.05, 0))
	game._on_captured()
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	game.captivity.filth.new_home = false  # or she may come for the housewarming instead
	await wait(0.6)
	return game.captivity


## From being caught to the dollhouse, with nothing cut out.
func _carried() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k := Kitchen.K
	var under := Vector3(-8, 0.05, Kitchen.COUNTER_FRONT * k + 0.5)
	for start: Array in [["the kitchen", Vector3(-5, 0.05, 0) * k, "underfoot"], ["the bedroom", Vector3(-9, 0.05, 60) * k, "smear"],
			["the bathroom, asleep", Vector3(60, 0.05, 10) * k, "bell"], ["under the counter", under, "squeeze"]]:
		var at: Vector3 = start[1]
		await fresh(Friend.Mode.HUNTER, at)
		fr.stage(at * Vector3(1, 0, 1) + Vector3(1, 0, 5) * k, at, 0.0)
		await wait(0.2)
		var asleep: bool = "asleep" in start[0]
		if asleep:
			game._be_taken(true)
		else:
			fr._caught()
		var c: Captivity = game.captivity
		var trip := c.trip
		trip._done.assign((Trip.IN_HAND + ["underfoot"]).filter(func(a: String) -> bool: return a != start[2]))
		trip.stops = 1
		var t := 0.0
		var dark := 0.0
		var fastest := 0.0
		var far := 0.0
		var turned := 0.0
		var was := pl.global_position
		var view := pl.origin.rotation.y
		var did := ""
		var low := INF
		while t < 150.0 and trip.step != Trip.Step.HOME and not pl.health.dead:
			if start[2] == "underfoot":
				trip._next_stop = 0.0  # not before there is room for it, see below
			await physics_frame
			t += 1.0 / 72
			if trip.step == Trip.Step.HOME:
				break
			if t > 2.5:
				dark = maxf(dark, pl.fx.blackout)
			fastest = maxf(fastest, pl.global_position.distance_to(was) * 72.0 / k)
			was = pl.global_position
			if trip.step in [Trip.Step.LIFT, Trip.Step.WALK] and trip.time > 1.0:
				far = maxf(far, (fr.body.grasp as Vector3).distance_to(pl.middle()))
				low = minf(low, pl.global_position.y) if trip.step == Trip.Step.WALK else low
			turned = maxf(turned, absf(angle_difference(view, pl.origin.rotation.y)))
			view = pl.origin.rotation.y
			if start[2] == "underfoot" and trip.stops > 0 and trip.step == Trip.Step.WALK and trip.time > 1.5 and trip._room_below():
				trip._start("underfoot")  # wherever there is room for it on the way
			if trip.step == Trip.Step.ACT:
				did = trip.act
		check(trip.step == Trip.Step.HOME, "%s: she gets you to the dollhouse (%.0f s, %s)" % [start[0], t, Trip.Step.keys()[trip.step]])
		check(dark == 0.0, "%s: and nothing goes dark on the way (%.2f)" % [start[0], dark])
		check(did == start[2], "%s: she stops to do something with you (%s)" % [start[0], did])
		check(far < 0.45 and low > 15.0 * k, "%s: you are between her fingers (%.2f m off), up high (%.0f)" % [start[0], far, low / k])
		check(fastest < 16.0 and turned < 0.07, "%s: calm enough for the stomach (%.1f, turned %.2f in a frame)" % [start[0], fastest, turned])
		await wait(2.0)
		check(pl.active and not pl.is_pinned and game.kitchen.bars.visible and pl.global_position.distance_to(Kitchen.DOLLHOUSE) < 1.5,
			"%s: awake in there, behind bars" % start[0])
		await wait(10.5)
		check(c.trip == null and c.act == "" and c.place == "dollhouse", "%s: then she leaves you" % start[0])
	# Leaving in the middle puts everything back.
	await fresh(Friend.Mode.HUNTER, Vector3(-5, 0.05, 0) * k)
	fr._caught()
	await wait(6.0)
	game.to_menu()
	await wait(0.2)
	check(fr.body.reach_point == null and fr.body.grasp == null and not pl.held and game.kitchen.bars.visible and pl.fx.narrow_of("carried") == 0.0,
		"back in the menu she holds nothing")


## Two made-up characters with odd names for everything, chosen from the menu.
func _swap_looks() -> void:
	var friends := "user://models/friends"
	for who: String in ["test_a", "test_b"]:
		DirAccess.make_dir_recursive_absolute(friends.path_join(who))
		_write_doll(friends.path_join(who).path_join("model.glb"))
	var f := ConfigFile.new()
	f.set_value("character", "name", "Second one")
	f.set_value("character", "hide", ["Sword"])
	f.set_value("bones", "hips", "Lump")
	f.set_value("materials", "metal", ["plain"])
	f.set_value("feet", "smell", 0.5)
	f.save(friends.path_join("test_b/character.cfg"))
	var ids := Character.all().map(func(c: Character) -> String: return c.id)
	check("test_a" in ids and "test_b" in ids and ids[-1] == Character.SHAPES, "each folder is a character (%s)" % [ids])
	check(Character.after("test_a").id == "test_b" and Character.after(Character.SHAPES).id == ids[0], "the card goes round all of them")
	game.set_character("test_b")
	await wait(0.5)
	game = current_scene
	var her: FriendBody = game.friend.body
	check(her.rig != null and her.who.title == "Second one" and her.model_error == "", "a chosen character is used (%s)" % her.model_error)
	if her.rig != null:
		check(her.rig.skeleton.get_bone_name(her.rig.bones.hips) == "Lump", "with bones named in its settings")
		check(her.rig.find_children("Sword*", "MeshInstance3D", true, false).is_empty()
			and not her.rig.find_children("Skin*", "MeshInstance3D", true, false).is_empty(), "and without the parts it hides")
		check(her.rig._look._kind("Plain") == AnimeLook.Kind.METAL, "and its own material names")
	game.friend.away = false
	var near: float = game.friend.foot_smell(her.feet[0])
	check(near > 0.0 and near < 0.3, "and its own smell (%.2f)" % near)
	game.set_character("test_a")
	await wait(0.5)
	game = current_scene
	check(game.friend.body.rig == null and "hips" in game.friend.body.model_error, "one that can't be used says why, and she still appears")
	game.set_character("gone")
	await wait(0.5)
	game = current_scene
	check(game.friend.body.who.id == ids[0], "a deleted character falls back to the first")
	for who: String in ["test_a", "test_b"]:
		for file in DirAccess.get_files_at(friends.path_join(who)):
			DirAccess.remove_absolute(friends.path_join(who).path_join(file))
		DirAccess.remove_absolute(friends.path_join(who))
	Character.chosen = ""
	await _swap_outfits()
	_shape_of_a_foot()
	await _reach_and_touch()


## Two outfits of your own, and the card that switches them.
func _swap_outfits() -> void:
	var mine := "user://models/player"
	DirAccess.make_dir_recursive_absolute(mine)
	for look: String in ["test_day", "test_night"]:
		_write_doll(mine.path_join(look + ".glb"), "Hips")
	var ids := Character.outfits().map(func(c: Character) -> String: return c.id)
	check("test_day" in ids and "test_night" in ids, "each file is an outfit (%s)" % [ids])
	game.set_outfit("test_day")
	await wait(0.5)
	game = current_scene
	check(game.player.own != null and Character.wearing().id == "test_day", "the chosen outfit is worn (%s)" % game.player.model_error)
	check(game._outfit_button.visible, "with more than one, the menu has a card for it")
	var next := Character.outfit_after("test_day")
	check(next != "test_day" and next in ids, "the card goes on to the next one")
	var saved := ConfigFile.new()
	saved.load(game.SETTINGS)
	check(saved.get_value("player", "outfit", "") == "test_day", "the choice is kept for the next time")
	for look: String in ["test_day", "test_night"]:
		DirAccess.remove_absolute(mine.path_join(look + ".glb"))
	Character.outfit = ""
	check(Character.outfits().size() == ids.size() - 2, "outfits that are gone are off the list")


## A made-up sole: a heel, a ball and an arch between them, all 1 wide.
func _shape_of_a_foot() -> void:
	var skin := PackedVector3Array()
	for part: Array in [[-2.0, -0.5, 0.0], [-0.5, 1.0, 0.3], [1.0, 2.0, 0.0]]:
		var a := Vector3(-0.5, part[2], part[0])
		var b := Vector3(0.5, part[2], part[1])
		skin.append_array([a, Vector3(b.x, a.y, a.z), b, a, b, Vector3(a.x, a.y, b.z)])
	var had := Footprint.soles.duplicate()
	Footprint.soles[1] = Footprint.Sole.from(skin)
	var big := Kitchen.K
	var lying := func(z: float) -> Array:
		return [PackedVector3Array([Vector3(-0.3, 0.2, z * big), Vector3(0.3, 0.2, z * big)])]
	check(Footprint.coverage(lying.call(-1.2), Vector3.ZERO, 0.0)[0] == 1.0, "the ball of the foot crushes")
	check(Footprint.coverage(lying.call(0.2), Vector3.ZERO, 0.0)[0] == 0.0, "whoever lies under the arch is spared")
	check(Footprint.contains(Vector3(0.45, 0, -1) * big, Vector3.ZERO, 0.0) and not Footprint.contains(Vector3(0.7, 0, -1) * big, Vector3.ZERO, 0.0),
		"the outline is the skin's, not a box around it")
	check(Footprint.contains(Vector3(-1, 0, 0.45) * big, Vector3.ZERO, PI / 2.0), "and it turns with the foot")
	var ball := Footprint.landing(Vector3.ZERO, 0.0)
	check(Footprint.under(Vector3.ZERO, ball, 0.0) == 0.0, "a stomp lands with solid skin on the spot")
	var out := Footprint.way_out(Vector3(0.3, 0, -1.2) * big, Vector3.ZERO, 0.0)
	check(out.x > 0.0 and out.length() < 0.5 * big, "the shortest way out is sideways (%s)" % out)
	Footprint.soles.assign(had)


## Her hand has to arrive before it grabs.
func _reach_and_touch() -> void:
	await fresh(Friend.Mode.HUNTER, Vector3(-28, 0.05, 0))
	var pl: Player = game.player
	var fr: Friend = game.friend
	fr.reset(Friend.Mode.HUNTER)
	fr._place_at(pl.global_position + Vector3(0, 0, 6.0) * Kitchen.K, 0.0)
	fr.body.crouch = 1.0
	fr._crouch_goal = 1.0
	await wait(0.2)
	fr._start_reach()
	var gap := INF
	for i in 72 * 6:
		if fr.state != Friend.State.REACH:
			break
		gap = pl.gap_to(fr.body.hand_skin())
		await physics_frame
	check(fr.state == Friend.State.GRAB and gap < 1.0, "she grabs once her hand is on you (%.2f away, %d)" % [gap, fr.state])


## A stick figure as the player's own body: it has to follow head, hands and floor.
## Her games and what losing them costs.
func _games() -> void:
	var pl: Player = game.player
	var c := await _capture()
	var g := c.games
	check(g.possible("music") and Games.INVITE.has("music"), "she knows some games")

	# Musical feet, played well, then badly.
	c.start("music")
	check(g._squares.size() == 4, "four squares on the floor")
	for name_: String in g._squares:
		var up := PhysicsRayQueryParameters3D.create(g._squares[name_].position + Vector3(0, 0.5, 0), g._squares[name_].position + Vector3(0, 12, 0), Layers.WORLD)
		check(pl.get_world_3d().direct_space_state.intersect_ray(up).is_empty(), "nothing in her way over %s" % name_)
	var bold: float = pl.health.hp[P.THORAX]
	for i in 72 * 90:
		if c.act == "" or not is_instance_valid(c):
			break
		if g._phase in ["run", "stomp"] and not g.safe():
			for name_: String in Games.COLORS:
				if (name_ != g.called) == g.forbidden:
					pl.global_position = g._squares[name_].position + Vector3(0, 0.05, 0)
					break
		await physics_frame
	check(c.act == "" and g.streak == 1 and pl.health.hp[P.THORAX] == bold, "always on the right square, you win unhurt")
	check(c.next == "" and c.alone_for > Captivity.ALONE.x * 1.5, "and she leaves you alone for longer")
	c.start("music")
	for i in 72 * 90:
		if c.act == "":
			break
		await physics_frame
	check(c.act == "" and g.streak == 0 and c.next in Games.FORFEITS, "standing still loses, and losing costs (%s)" % c.next)
	check(pl.health.hp[P.THORAX] < bold and not pl.health.dead, "her foot came down on you")
	var due := c.next
	check(c.choose() == due and c.next == "", "the punishment comes next")

	# Red light, green light.
	c = await _capture()
	g = c.games
	c.start("redlight")
	var goal := 0.0
	for i in 72 * 80:
		if c.act == "":
			break
		if g._phase == "green":
			pl.global_position.x += 1.4 / 72.0
			goal = pl.global_position.x
		await physics_frame
	check(c.act == "" and g.streak == 1 and g.missed == 0, "walking on green and freezing on red gets you to her toes (%.1f, missed %d)" % [goal, g.missed])
	c.start("redlight")
	while g._phase != "red":
		await physics_frame
	await wait(0.7)
	for i in 30:
		pl.velocity.x = 2.0
		pl.move_and_slide()
		if g.missed > 0:
			break
		await physics_frame
	await wait(1.6)
	check(g.missed == 1 and pl.global_position.distance_to(g._start_at) < 0.5, "moving on red sends you back to the start")

	# Simon says.
	c = await _capture()
	g = c.games
	pl.flat = false
	c.start("simon")
	var h := pl.hands
	pl.camera.position.y = 1.6
	for n: Hand in h:
		n.position = Vector3(0.3 if n.index == 1 else -0.3, 2.0, -0.1)
	check(g.doing("up") and not g.doing("head"), "hands up counts")
	h[0].position = Vector3(0, 1.68, 0)
	h[1].position = Vector3(0.3, 1.0, -0.2)
	check(g.doing("head") and not g.doing("up"), "so does touching your head")
	h[0].position = Vector3(-0.3, 1.0, -0.2)
	await wait(0.2)
	g._enter("do", 3.0)
	g.called = "up"
	g.truly = false
	await wait(3.2)
	check(g.missed == 0 and g.round_ == 1, "ignoring an order Simon didn't give is right")
	g._enter("do", 1.0)
	g.called = "up"
	g.truly = true
	await wait(1.2)
	check(g.missed == 1, "ignoring Simon is wrong")
	pl.flat = true

	# The staring contest.
	c = await _capture()
	g = c.games
	pl.flat = false
	c.start("stare")
	for i in 72 * 40:
		if c.act == "":
			break
		pl.camera.look_at(game.friend.body.eye())
		await physics_frame
	check(g.streak == 1, "looking into her eyes to the end wins")
	c.start("stare")
	for i in 72 * 40:
		if c.act == "" or g._phase == "stare" and g._clock > 4.0:
			break
		pl.camera.look_at(game.friend.body.eye())
		await physics_frame
	pl.camera.rotation = Vector3(0, PI, 0)
	pl.camera.look_at(pl.head() * 2.0 - game.friend.body.eye())
	await wait(1.0)
	check(c.act == "" and g.streak == 0, "looking away loses")
	pl.camera.rotation = Vector3.ZERO

	# The freezer: keep moving or die.
	for moving: bool in [true, false]:
		c = await _capture()
		c.start("ice")
		check(c._walls.size() >= 4, "the ice tray has walls you can not walk through")
		for i in 72 * 80:
			if c.act == "" or pl.health.dead:
				break
			if moving:
				pl.hands[0].position = Vector3(-0.3, 1.0 + 0.35 * sin(i * 0.13), -0.3)
			await physics_frame
		if moving:
			check(not pl.health.dead and c.act == "", "moving keeps you alive in the freezer (%.2f cold)" % pl.cold)
		else:
			check(pl.cold > 0.9 or pl.health.dead, "lying still, you freeze (%.2f cold, chest %d)" % [pl.cold, pl.health.hp[P.THORAX]])

	# The shaker.
	var left := []
	for brace: bool in [true, false]:
		c = await _capture()
		c.start("shaker")
		var worst := 0.0
		for i in 72 * 45:
			if c.act == "" or pl.health.dead:
				break
			for n: Hand in pl.hands:
				n.position = Vector3((0.6 if brace else 0.1) * (1.0 if n.index == 1 else -1.0), 1.4, 0)
			worst = maxf(worst, absf(pl.camera.global_basis.y.angle_to(Vector3.UP)))
			await physics_frame
		check(worst < 0.01, "the box shakes, your view doesn't")
		check(not pl.health.dead, "you live through it")
		left.append(pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b))
	check(left[0] > left[1] + 50.0, "bracing saves a lot of it (%d or %d left)" % left)

	# Flypaper.
	c = await _capture()
	var hour: float = game.clock
	var whole: float = pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b)
	c.start("flypaper")
	await wait(20.0)
	check(pl.glued and game.clock > hour + 100.0, "stuck, the day goes by")
	for i in 72 * 20:
		if c.act == "":
			break
		pl.hands[0].position = Vector3(-0.3, 0.8 + 0.3 * sin(i * 0.1), -0.3)
		await physics_frame
	check(c.act == "" and not pl.glued and pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b) < whole - 20.0, "pulling free costs skin (%s, %.1f)" % [c.act, c.punishments.torn])
	pl.flat = true

	# Which hand.
	for bad: bool in [false, true]:
		c = await _capture()
		c.start("fists")
		c.punishments.contents.assign(["punishment", "treat"] if not bad else ["treat", "punishment"])
		await wait(4.6)
		pl.global_position.x = Kitchen.DOLLHOUSE.x + 1.6
		await wait(5.5)
		check(c.act == "" and (c.next != "") == bad, "the right fist holds %s" % ("something bad" if bad else "a treat"))


func _own_body() -> void:
	var pl: Player = game.player
	await fresh(Friend.Mode.HUNTER, Vector3(-28, 0.05, 0))
	var had := pl.own
	var file := "user://models/player.glb"
	if had == null:
		DirAccess.make_dir_recursive_absolute("user://models")
		_write_doll(file, "Hips")
		pl.own = OwnBody.create()
		check(pl.own != null, "a model for the player is found (%s)" % Rig.last_error)
		pl.add_child(pl.own)
	pl.flat = false  # drive head and hands directly
	var own := pl.own
	var rig := own.rig
	var place := func(low: float, reach: Vector3) -> void:
		pl.camera.position = Vector3(pl.camera.position.x, 1.6 - low, pl.camera.position.z)
		pl.camera.rotation = Vector3.ZERO
		for h in pl.hands:
			h.position = pl.camera.position + reach * Vector3(1.0 if h.index == 1 else -1.0, 1, 1)
	place.call(0.0, Vector3(0.25, -0.4, -0.3))
	await wait(2.0)
	check(absf(own.tall - 1.6) < 0.08, "it learns how tall you stand (%.2f)" % own.tall)
	var ribs := {}
	var had_stamina: float = pl.health.stamina
	for tired: bool in [false, true]:
		var low := INF
		var high := -INF
		for n in 72 * 5:
			pl.health.stamina = 1.0 if tired else had_stamina
			await physics_frame
			low = minf(low, own._chest)
			high = maxf(high, own._chest)
		ribs[tired] = high - low
	pl.health.stamina = had_stamina
	check(ribs[false] > 0.01 and ribs[true] > ribs[false] * 1.5, "you breathe, and harder when exhausted (%.3f, %.3f)" % [ribs[false], ribs[true]])
	check(own.rig.joint("head").distance_to(pl.camera.global_position) < 0.6, "and your eyes don't move with it")
	var apart := func(k: int) -> float: return rig.joint(OwnBody.SIDES[k] + "Hand").distance_to(pl.hands[k].global_position)
	check(apart.call(0) < 0.14 and apart.call(1) < 0.14, "its hands are where yours are (%.2f, %.2f)" % [apart.call(0), apart.call(1)])
	check(rig.joint("head").distance_to(pl.head()) < 0.3 and rig.joint("head").y < pl.head().y, "its head is on your shoulders")
	var ankle := func(k: int) -> float: return rig.joint(OwnBody.SIDES[k] + "Foot").y - rig.ankle_height
	check(absf(ankle.call(0)) < 0.05 and absf(ankle.call(1)) < 0.05, "both feet stand on the floor (%.2f, %.2f)" % [ankle.call(0), ankle.call(1)])
	var hips := rig.joint("hips").y

	# A step at a time: the foot you stand on must not slide.
	var slid := 0.0
	var steps := [0, 0]
	for i in 144:
		var before: Array = own._feet.map(func(f: OwnBody.Foot) -> Vector3: return f.at)
		var standing: Array = own._feet.map(func(f: OwnBody.Foot) -> bool: return f.time >= 1.0)
		pl.global_position.x += 1.5 / 72.0
		await wait(1.0 / 72.0)
		for k in 2:
			if standing[k] and own._feet[k].time >= 1.0:
				slid = maxf(slid, own._feet[k].at.distance_to(before[k]))
			elif standing[k]:
				steps[k] += 1
	check(slid < 0.01, "a planted foot doesn't slide (%.3f)" % slid)
	check(steps[0] >= 3 and absi(steps[0] - steps[1]) <= 1, "the feet take turns (%s)" % [steps])

	place.call(0.6, Vector3(0.25, -0.3, -0.3))
	await wait(1.0)
	check(rig.joint("hips").y < hips - 0.3 and absf(ankle.call(0)) < 0.12, "ducking bends the knees (%.2f)" % rig.joint("hips").y)
	place.call(0.0, Vector3(0.25, 0.3, -0.3))
	pl.set_physics_process(false)
	pl.global_position.y = 4.0
	await wait(0.5)
	check(rig.joint("leftFoot").y > 3.5 and rig.joint("leftFoot").y < rig.joint("hips").y - 0.5, "in the air the legs hang")
	pl.global_position.y = 0.05
	pl.set_physics_process(true)

	pl.toggle_prone()
	await wait(0.8)
	check(rig.joint("hips").y < 0.35 and rig.joint("leftFoot").y < 0.25, "lying down puts it on its belly (%.2f)" % rig.joint("hips").y)
	var way := pl.prone_dir
	pl.camera.rotation.y = 2.6
	await wait(1.0)
	check(pl.prone_dir.dot(way) > 0.95, "you can look back at your legs without turning over")
	pl.camera.rotation.y = 0.0
	pl.health.damage(P.L_LEG, 500.0, "a test")
	await wait(0.5)
	check(own._crushed[2] > 0.9 and own._crushed[3] == 0.0, "a crushed leg shows as one")
	pl.health.damage(P.R_ARM, 8.0, "a test")
	pl.health.splinted[P.R_LEG] = true
	await wait(0.1)
	var painted: PackedFloat32Array = own._painted.bruise
	check(painted.size() == P.size() and painted[P.R_ARM] > 0.1 and painted[P.STOMACH] == 0.0, "a bruise shows where you were hit")
	check(own._splints[3].visible and not own._splints[2].visible, "a splint is on the leg that has one")
	check(own._splints[3].global_position.distance_to(rig.joint("rightLowerLeg")) < 0.4, "and sits on the shin")
	pl.health.splinted[P.R_LEG] = false
	var at: Vector3 = own._feet[0].at
	pl.global_position += way * 0.6
	await wait(0.3)
	var foot := own._feet[0].at
	check((foot - at).length() > 0.1 and foot.distance_to(rig.joint("leftUpperLeg")) < (rig.leg[0] + rig.leg[1]) * 1.02, "and is dragged along")

	# Her marks, and getting rid of them by hand.
	pl.health = BodyHealth.new()
	pl.set_physics_process(true)
	if pl.prone:
		pl.toggle_prone()
	place.call(0.0, Vector3(0.25, -0.4, -0.3))
	var m := pl.marks
	m.bell = true
	m.collar = true
	m.costume = true
	m.smear("snot")
	await wait(0.4)
	check(own._bell.visible and own._bell.global_position.distance_to(rig.joint("rightFoot")) < 0.3, "a bell hangs on your ankle")
	check(own._frills.visible and own._collar.visible and own._painted.snot > 0.9, "and the rest shows on you too")
	var rub := func(h: Hand, at: Callable, seconds: float) -> void:
		for i in int(seconds * 72.0):
			h.global_position = at.call() + Vector3(0, 0.1 * sin(i * 0.2), 0)
			await physics_frame
	var belly := func() -> Vector3: return pl.body_points()[P.STOMACH][1] + Vector3(0, 0, -0.1)
	var give := func(kind: String) -> void:
		var it: Item = game._add_item(kind, pl.hands[0].global_position)
		pl.hands[0].item = it
		it.grab(pl.hands[0])
	give.call("water")
	await rub.call(pl.hands[0], belly, 3.0)
	check(m.snot < 0.4 and pl.hands[0].item == null, "a drop of water washes the snot off (%.2f)" % m.snot)
	give.call("nail")
	await rub.call(pl.hands[0], func() -> Vector3: return rig.joint("rightFoot") + Vector3(0, 0.05, 0), 4.0)
	check(not m.bell and m.collar, "a sharp edge cuts the bell off")
	pl.hands[0].drop(Vector3.ZERO).queue_free()
	for h in pl.hands:
		h.forced_grip = true
	for i in 72 * 8:
		for h in pl.hands:
			h.global_position = pl.body_points()[P.THORAX][1] + Vector3(0.1 * (1 if h.index == 1 else -1), 0.1 * sin(i * 0.2), -0.15)
		await physics_frame
	for h in pl.hands:
		h.forced_grip = false
	check(not m.costume, "both hands pull the costume off (%.1f)" % m.undone)
	m.collar = false

	pl.set_physics_process(true)
	pl.flat = true
	pl.own = had
	if had == null:
		own.queue_free()
		DirAccess.remove_absolute(file)
	await fresh(Friend.Mode.HUNTER, Vector3(-28, 0.05, 0))


## A stick figure whose hips have a name the game can't guess.
func _write_doll(path: String, hips := "Lump") -> void:
	var bones := [[hips, -1, Vector3(0, 1, 0)], ["Head", 0, Vector3(0, 0.5, 0)]]
	for side: String in ["L", "R"]:
		var x := 0.1 if side == "L" else -0.1
		var n := bones.size()
		bones.append_array([["Thigh." + side, 0, Vector3(x, 0, 0)], ["Shin." + side, n, Vector3(0, -0.45, 0)],
			["Foot." + side, n + 1, Vector3(0, -0.45, 0)], ["UpperArm." + side, 0, Vector3(x * 1.5, 0.4, 0)],
			["Forearm." + side, n + 3, Vector3(x * 2.5, 0, 0)], ["Hand." + side, n + 4, Vector3(x * 2.5, 0, 0)]])
	var root := Node3D.new()
	var skeleton := Skeleton3D.new()
	root.add_child(skeleton)
	skeleton.owner = root
	for b: Array in bones:
		var i := skeleton.add_bone(b[0])
		if b[1] >= 0:
			skeleton.set_bone_parent(i, b[1])
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, b[2]))
	skeleton.reset_bone_poses()
	for part: String in ["Skin", "Sword"]:
		var m := MeshInstance3D.new()
		m.name = part
		var box := BoxMesh.new()
		box.material = StandardMaterial3D.new()
		box.material.resource_name = "Plain"
		var st := SurfaceTool.new()
		st.create_from(box, 0)
		var arrays := st.commit_to_arrays()
		var ids := PackedInt32Array()
		var weights := PackedFloat32Array()
		for v in arrays[Mesh.ARRAY_VERTEX].size():
			ids.append_array([0, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
		arrays[Mesh.ARRAY_BONES] = ids
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, box.material)
		m.mesh = mesh
		skeleton.add_child(m)
		m.owner = root
		m.skin = skeleton.create_skin_from_rest_transforms()
		m.skeleton = NodePath("..")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_scene(root, state)
	doc.write_to_filesystem(state, path)
	root.free()


## One reach and pull with one hand, moving it the way a controller would.
func _pull_up(pl: Player, i: int) -> void:
	var h := pl.hands[i]
	var x := -0.15 + 0.3 * i
	h.position = pl.camera.position + Vector3(x, 0.25, -0.6)
	h.position = pl.origin.to_local(Vector3(pl.global_position.x + x, pl.head().y + 0.25, Kitchen.COUNTER_FRONT * Kitchen.K + 0.5))
	await physics_frame
	h.forced_grip = true
	pl.hands[1 - i].forced_grip = false
	await physics_frame
	await physics_frame
	for n in 50:
		if h.climbing == null:
			return
		h.position.y -= 0.02
		await physics_frame


func _days(h: BodyHealth, days: float) -> void:
	for i in int(days * Needs.DAY):
		h.tick(1.0)


func _infection() -> void:
	var h := BodyHealth.new()
	h.damage(P.L_LEG, 30.0, "a cut")
	h._set_bleed(P.L_LEG, BodyHealth.Bleed.LIGHT, true)
	h.treat("tissue", P.L_LEG)
	_days(h, 1.0)
	check(not h.dead and h.infection[P.L_LEG] == 0.0, "a wound wrapped at once stays clean")
	h = BodyHealth.new()
	h._set_bleed(P.R_ARM, BodyHealth.Bleed.LIGHT, true)
	h.treat("thread", P.R_ARM)
	_days(h, 0.7)
	var first := h.max_stamina()
	_days(h, 0.7)
	check(not h.dead and h.fever() > 0.1 and h.max_stamina() < first, "a bare wound festers and weakens you day by day")
	var cured := BodyHealth.new()
	cured.from_dict(h.to_dict())
	_days(h, 3.0)
	check(h.dead and "infected" in h.cause, "left alone, an infection kills")
	check(cured.treat("ointment") == P.R_ARM and cured.fever() == 0.0, "ointment cures it")


## Brings a hand to a place, over and over, so it stays there while the body moves.
func _hold(pl: Player, i: int, at: Vector3, seconds: float, rub := 0.0) -> void:
	for n in int(seconds * 72):
		pl.hands[i].global_position = at + Vector3(0, sin(n * 0.35) * rub, 0)
		await physics_frame


func _take(pl: Player, i: int, kind: String) -> Item:
	pl.hands[i].forced_grip = false
	await _hold(pl, i, pl.hands[i].global_position, 0.05)
	var item: Item = game._add_item(kind, pl.hands[i].global_position)
	pl.hands[i].forced_grip = true
	await _hold(pl, i, pl.hands[i].global_position, 0.1)
	return item


## Carrying, first aid by hand and what the house does to you.
func _gear() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k: Kitchen = game.kitchen
	var open := Vector3(-28, 0.05, 0)

	# Belt and bag.
	await fresh(Friend.Mode.HUNTER, open)
	pl.flat = false  # drive the hands directly
	for h in pl.hands:
		h.global_position = pl.head() + pl.facing() * 0.4 + Vector3(-0.25 + 0.5 * h.index, -0.4, 0)
	var thread: Item = await _take(pl, 0, "thread")
	check(pl.hands[0].item == thread, "a hand picks up a thread")
	await _hold(pl, 0, pl.carry.slots[0].global_position, 0.1)
	pl.hands[0].forced_grip = false
	await wait(0.2)
	check(pl.carry.slots[0].item == thread and pl.hands[0].item == null, "let go at the hip: it hangs on the belt")
	pl.global_position += Vector3(3, 0, 0)
	await wait(0.2)
	check(thread.global_position.distance_to(pl.carry.slots[0].global_position) < 0.2, "and comes along")
	await _hold(pl, 0, pl.carry.slots[0].global_position, 0.05)
	pl.hands[0].forced_grip = true
	await wait(0.1)
	check(pl.hands[0].item == thread and pl.carry.slots[0].item == null, "and can be taken again")
	pl.hands[1].global_position = pl.head() + pl.facing() * 0.5
	await _take(pl, 1, "tissue")
	for n in 72 * 2:
		pl.hands[0].global_position = pl.head() + pl.facing() * 0.5 + Vector3(-0.05, -0.2, 0)
		pl.hands[1].global_position = pl.head() + pl.facing() * 0.5 + Vector3(0.05, -0.2, 0)
		await physics_frame
	check(pl.carry.has_bag and pl.hands[0].item == null and pl.hands[1].item == null, "tissue and thread held together become a bag")
	pl.hands[1].global_position = pl.head() + pl.facing() * 0.5
	var stick := await _take(pl, 1, "match")
	await _hold(pl, 1, pl.carry.slots[Carry.BELT + 1].global_position, 0.1)
	pl.hands[1].forced_grip = false
	await wait(0.2)
	check(stick.stowed and stick.visible, "a match fits in the bag over your shoulder and sticks out")
	var crumb: Item = game._add_item("crumb", pl.head())
	pl.carry.put(crumb, pl.carry.slots[Carry.BELT])
	check(not crumb.visible, "smaller things disappear in the bag")
	crumb.release(Vector3.ZERO)
	check(crumb.visible, "and show again once they are out")
	crumb.queue_free()

	# Saved with the run.
	game._save_run()
	game.to_menu()
	await wait(0.1)
	game.resume()
	await wait(0.2)
	check(pl.carry.has_bag and pl.carry.to_dict().kinds.count("match") == 1, "the bag and what is in it are saved")

	# Big food.
	await fresh(Friend.Mode.HUNTER, open)
	check(not pl.carry.has_bag, "a new run starts without a bag")
	var front := pl.head() + pl.facing() * 0.5 - Vector3(0, 0.5, 0)
	pl.hands[0].global_position = front + Vector3(-0.2, 0, 0)
	pl.hands[1].global_position = front + Vector3(0.2, 0, 0)
	var grape: Item = await _take(pl, 0, "grape")
	check(not grape.lifted(), "one hand cannot lift a grape")
	grape.global_position = front
	for h in pl.hands:
		h.forced_grip = true
	await wait(0.2)
	check(grape.lifted() and pl.hauling(), "two hands can")
	pl.needs.level.food = 20.0
	var before: float = pl.needs.level.food
	for n in 72 * 6:
		for h in pl.hands:
			h.global_position = pl.head() + pl.facing() * 0.3 + Vector3(-0.2 + 0.4 * h.index, -0.1, 0)
		await physics_frame
	check(pl.needs.level.food > before + 10.0, "and it is eaten in several bites (%d left)" % (grape.bites if is_instance_valid(grape) else 0))

	# First aid.
	await fresh(Friend.Mode.HUNTER, open)
	pl.health.hp[P.L_LEG] = 0.0
	pl.health.fractured[P.L_LEG] = true
	pl.health._set_bleed(P.R_LEG, BodyHealth.Bleed.LIGHT, true)
	await wait(0.2)
	pl.hands[0].global_position = pl.head() + pl.facing() * 0.5
	await _take(pl, 0, "tissue")
	var limb: PackedVector3Array = pl.body_points()[P.R_LEG]
	var at := (limb[0] + limb[1]) / 2.0
	await _hold(pl, 0, at, 0.5)
	check(pl.health.bleed[P.R_LEG] > 0, "holding a tissue on a wound is not enough")
	await _hold(pl, 0, at, 2.5, 0.1)
	check(pl.health.bleed[P.R_LEG] == 0 and pl.health.covered[P.R_LEG], "wrapping it stops the blood")
	pl.hands[0].global_position = pl.head() + pl.facing() * 0.5
	await _take(pl, 0, "match")
	limb = pl.body_points()[P.L_LEG]
	await _hold(pl, 0, (limb[0] + limb[1]) / 2.0, 4.5)
	check(not pl.health.fractured[P.L_LEG], "a match held still sets the bone")

	# Wet floor.
	await fresh(Friend.Mode.HUNTER, open)
	k.spill(open, 6.0, 0.9, 5.0, Color.WHITE)
	await wait(0.1)
	check(pl.slick > 0.8, "a puddle is slippery")
	pl.velocity = Vector3(Player.SPRINT, 0, 0)
	await wait(0.6)
	check(pl.prone, "running over it ends on your back")
	await wait(5.0)
	check(k.slick_at(open) == 0.0, "it dries")

	# Hot hob.
	await fresh(Friend.Mode.HUNTER, Vector3(2, 18.4, -24) * Kitchen.K)
	k.hot = 1.0
	await wait(1.0)
	check(pl.health.hp[P.L_LEG] < 65.0, "the hob burns your feet while she cooks")
	k.hot = 0.0
	var hp: float = pl.health.hp[P.L_LEG]
	await wait(1.0)
	check(pl.health.hp[P.L_LEG] == hp, "and is harmless when cold")

	# The vacuum cleaner.
	await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
	fr.reset(Friend.Mode.HUNTER)
	fr.dusty = true
	await wait(3.0)
	check(fr.state == Friend.State.VACUUM and game.sfx.motor.playing, "she starts to vacuum")
	fr.suspicion.value = 0.0
	fr.hear(pl.global_position, 1.0)
	check(fr.suspicion.value == 0.0, "the motor covers your noise")
	check(fr.suction(pl.global_position) == Vector3.ZERO, "the mouse hole is safe from it")
	var mouth := fr.nozzle_mouth()
	pl.global_position = Vector3(mouth.x, 0.05, mouth.z) + fr._forward() * 4.0 * Kitchen.K
	await wait(0.1)
	check(pl.push.length() > 1.0, "near the nozzle the air drags you (%.1f m/s)" % pl.push.length())
	var t := 0.0
	while t < 10.0 and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
	check(pl.health.dead and pl.health.cause == "the vacuum cleaner", "and standing in its way kills")
	await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
	fr.reset(Friend.Mode.HUNTER)
	fr.dusty = true
	t = 0.0
	await wait(1.0)
	while t < 170.0 and fr.state == Friend.State.VACUUM:
		await physics_frame
		t += 1.0 / 72
	check(t > 20.0 and fr.state == Friend.State.ROUTINE and not game.sfx.motor.playing, "she finishes the floor and stops (%.0f s)" % t)

	# Every run she is someone else.
	var seen := {}
	for i in 12:
		fr.roll_traits()
		seen[fr.traits.patience] = true
	check(seen.size() == 12 and fr.pretend_chance == fr.traits.pretend, "her character changes with every run")
	pl.flat = true
	await _bathroom()


## Hand over hand up something whose front is at `z`, until the player hops off at the top.
func _climb_front(pl: Player, x: float, z: float, top: float) -> bool:
	pl.global_position = Vector3(x, pl.global_position.y, z + 0.35)
	await wait(0.1)
	for n in 60:
		var h := pl.hands[n % 2]
		h.global_position = Vector3(x - 0.08 + 0.16 * (n % 2), pl.head().y + 0.3, z)
		await physics_frame
		h.forced_grip = true
		pl.hands[1 - n % 2].forced_grip = false
		await physics_frame
		await physics_frame
		for step in 35:
			if h.climbing == null:
				break
			h.position.y -= 0.02
			await physics_frame
		if pl.is_on_floor() and absf(pl.global_position.y - top) < 0.2:
			break
	for h in pl.hands:
		h.forced_grip = false
	await wait(0.3)
	return absf(pl.global_position.y - top) < 0.2


## The second room, and hair, gum and nails.
func _bathroom() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k: Kitchen = game.kitchen
	var s := Kitchen.K
	var open := Vector3(-28, 0.05, 0)

	# The door.
	var way := k.path(Vector3(32, 0, 22) * s, Vector3(51, 0, 2) * s)
	check(way.size() > 3 and way[-1].distance_to(Vector3(51, 0, 2) * s) < 3.0 * s, "there is a way into the bathroom")
	await fresh(Friend.Mode.HUNTER, Vector3(38, 0, 21.5) * s)
	pl.toggle_prone()
	await wait(0.3)
	check(not pl.test_move(pl.global_transform, Vector3(6.0 * s, 0, 0)), "you can crawl under the closed door")
	pl.toggle_prone()
	await wait(0.3)
	check(pl.test_move(pl.global_transform, Vector3(6.0 * s, 0, 0)), "but not walk")
	await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
	fr.reset(Friend.Mode.HUNTER)
	fr._place_at(Vector3(32, 0, 22) * s, 0.0)
	fr._spot = 6
	fr._path = k.path(fr.body.ground, Kitchen.SPOTS[6].pos * s)
	var widest := 0.0
	var through := 0.0
	var t := 0.0
	while t < 25.0 and not (fr._path.is_empty() and k.door.angle == 0.0 and t > 3.0):
		await physics_frame
		t += 1.0 / 72
		widest = maxf(widest, k.door.angle)
		if absf(fr.body.ground.x - 41.0 * s) < 1.0:
			through = k.door.angle
	check(fr.body.ground.x > 45.0 * s and through > 1.2, "she walks through the open door (%.0f s, %.1f rad)" % [t, through])
	check(k.door.angle == 0.0, "and it falls shut behind her")
	await fresh(Friend.Mode.HUNTER, Vector3(41.6, 0, 18) * s)
	k.door.angle = 0.5
	k.door.goal = 0.0
	await wait(1.0)
	check(pl.prone and pl.health.hp[P.THORAX] < 85.0 and not pl.health.dead, "a door falling shut on you breaks something")

	# The cabinet.
	await fresh(Friend.Mode.HUNTER, Vector3(48, 0, -3) * s)
	pl.flat = false
	check(await _climb_front(pl, 48.0 * s, -3.9 * s + 0.1, 2.1 * s), "you climb the cloth into the cabinet (%.1f m)" % pl.global_position.y)
	check(await _climb_front(pl, 49.0 * s, -9.05 * s, Bathroom.SHELF * s), "and the pipe to the shelf (%.1f m)" % pl.global_position.y)
	var cure: Array = game._items.filter(func(i: Variant) -> bool: return is_instance_valid(i) and i.kind == "ointment" \
		and Kitchen.room_of(i.global_position) == Kitchen.KITCHEN)
	check(cure.size() == 1 and absf(cure[0].global_position.y - pl.global_position.y) < 0.6 \
		and cure[0].global_position.distance_to(pl.global_position) < 18.0, "where the ointment stands")

	# Hair.
	await fresh(Friend.Mode.HUNTER, Vector3(46, 0, -2.8) * s)
	pl.hands[0].global_position = pl.head() + Vector3(0, -0.2, -0.5)
	pl.hands[0].forced_grip = true
	var hair: Item = game._add_item("hair", pl.head() + Vector3(0, 0.2, 0))
	hair.linear_velocity = Vector3(0, 8.6, -2.4)
	await wait(1.5)
	pl.hands[0].forced_grip = false
	check(k.hung() == [6], "a hair thrown at a pin hangs from it")
	check(await _climb_front(pl, 46.0 * s, -3.8 * s + 0.14, 2.1 * s), "and can be climbed")
	await fresh(Friend.Mode.HUNTER, open)
	check(k.hung().is_empty(), "a new run starts without it")

	# Gum.
	for g: Dictionary in k.gums.duplicate():
		k.take_gum(g)
	k._lay_gum()
	pl.global_position = k.gums[0].pos + Vector3(0, 0.05, 0)
	await wait(0.3)
	check(pl.stuck > 0.9, "gum catches your foot")
	t = 0.0
	while pl.stuck > 0.0 and t < 15.0:
		pl.hands[0].position.y += 0.05 * sin(t * 12.0)
		await physics_frame
		t += 1.0 / 72
	check(pl.stuck == 0.0 and t > 3.0, "you tear loose with your arms (%.1f s)" % t)
	await wait(0.2)
	check(k.gums.size() == 2 and game._items.any(func(i: Variant) -> bool: return is_instance_valid(i) and i.kind == "gum"), "and keep a piece")
	await fresh(Friend.Mode.HUNTER, Vector3(53, 0, 12) * s)
	pl.sticky = 40.0
	check(await _climb_front(pl, 53.0 * s, 9.0 * s + 3.5, Kitchen.GAP + 0.2), "sticky hands climb a bare wall (%.1f m)" % pl.global_position.y)
	pl.flat = true

	# Nail clippings.
	await fresh(Friend.Mode.HUNTER, open)
	game._add_item("nail", open + Vector3(0, 0.1, 0))
	pl.velocity = Vector3(2, 0, 0)
	await wait(0.1)
	check(pl.health.bleed[P.L_LEG] + pl.health.bleed[P.R_LEG] > 0, "stepping on a nail clipping cuts")


func _food_count() -> int:
	return game._items.filter(func(i: Variant) -> bool: return is_instance_valid(i) and not i.is_queued_for_deletion() and i.is_food() and i.kind != "tiny").size()


## Holding on to her, sticking to her, her sneezes, laundry day and her phone.
func _mishaps() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k: Kitchen = game.kitchen
	var ac: Accidents = game.accidents
	var s := Kitchen.K
	var open := Vector3(-28, 0.05, 0)

	# A ride to the bathroom.
	await fresh(Friend.Mode.HUNTER, Kitchen.HOME)
	pl.flat = false
	fr.reset(Friend.Mode.HUNTER)
	fr.rng.seed = 5
	ac.rng.seed = 5
	fr._place_at(Vector3(28, 0, 21) * s, 0.0)
	await wait(0.1)
	pl.global_position = fr.body.feet[0] + Vector3(0, 0.05, 2.7 * s)
	await wait(0.05)
	for h in pl.hands:
		h.global_position = Vector3(pl.global_position.x - 0.15 + 0.3 * h.index, 1.6, fr.body.feet[0].z + 2.2 * s)
	await physics_frame
	for h in pl.hands:
		h.forced_grip = true
	await wait(0.05)
	check(ac.riding == 0 and pl.riding, "you can hold on to the loose threads of her trousers")
	pl.health.stamina_modifiers["test"] = 1.0
	fr._spot = 6
	fr._path = k.path(fr.body.ground, Kitchen.SPOTS[6].pos * s)
	fr._wait = 30.0
	var t := 0.0
	while t < 20.0 and ac.riding >= 0 and not fr._path.is_empty():
		await physics_frame
		fr.suspicion.calm()
		t += 1.0 / 72
	check(pl.global_position.x > 42.0 * s and not pl.health.dead, "and ride along into the bathroom (%.0f s, stamina %.0f)" % [t, pl.health.stamina])
	for h in pl.hands:
		h.forced_grip = false
	await wait(0.2)
	check(ac.riding < 0 and not pl.riding and pl.collision_mask & Layers.FOOT != 0, "letting go ends the ride")

	# Glued to her sole.
	await fresh(Friend.Mode.HUNTER, open)
	fr.reset(Friend.Mode.CLUELESS)
	fr._place_at(open + Vector3(3, 0, 5), 0.0)
	pl._set_prone(true, Vector3.FORWARD)
	ac.glue(0)
	ac._limit = 100
	pl.health.hp.fill(400.0)
	fr._path = k.path(fr.body.ground, Vector3(-8, 0, 10) * s)
	fr._spot = 3
	await wait(3.0)
	check(pl.glued and ac._steps > 0 and pl.global_position.distance_to(fr.body.feet[0]) < 6.5, "stuck to her sole you go where she goes (%d steps)" % ac._steps)
	check(pl.health.hp.min() < 400.0, "and every step hurts")
	t = 0.0
	while pl.glued and t < 15.0:
		pl.hands[0].position.y += 0.05 * sin(t * 12.0)
		await physics_frame
		t += 1.0 / 72
	check(not pl.glued and t > 2.0, "you can tear yourself off (%.1f s)" % t)
	await wait(0.1)
	check(pl.global_position.y < 6.0 and not pl.is_pinned, "and drop to the floor")

	# Sneeze and burp.
	await fresh(Friend.Mode.HUNTER, open)
	fr._place_at(open + Vector3(0, 0, 40), 0.0)
	await wait(0.2)
	ac.sneeze()
	await wait(0.1)
	check(pl.prone and pl.push.length() > 5.0, "her sneeze blows you over (%.0f m/s)" % pl.push.length())
	check(ac.wind(Kitchen.HOME) == Vector3.ZERO and ac.wind(fr.body.ground + Vector3(0, 0, 20)) == Vector3.ZERO, "but not behind a wall or behind her")
	await wait(1.0)
	check(pl.push == Vector3.ZERO, "and is over in a second")
	ac.burp()
	check(ac.smell(open) > 0.3 and ac.smell(Kitchen.HOME + Vector3(-300, 0, 0)) == 0.0, "a burp stinks (%.2f, she is %.0f m away, doing %d)" % [ac.smell(open), open.distance_to(fr.body.ground), fr.state])

	# Laundry day.
	for hiding: bool in [true, false]:
		await fresh(Friend.Mode.HUNTER, Vector3(71, 0, 23) * s)
		pl.flat = true
		if hiding:
			pl._set_prone(true, Vector3.RIGHT)
			await wait(0.1)
			check(not pl.test_move(pl.global_transform, Vector3(4.0 * s, 0, 0)), "a hole in the basket lets you crawl in")
			pl.global_position.x = 75.0 * s
			check(k.is_covered(pl.global_position), "it is a place to hide")
		else:
			pl.global_position = Kitchen.HOME
		fr.reset(Friend.Mode.HUNTER)
		fr._place_at(Vector3(63, 0, 15) * s, 0.0)
		fr.washing = true
		t = 0.0
		while t < 25.0 and k.laundry.visible:
			await physics_frame
			t += 1.0 / 72
		check(not k.laundry.visible and pl.health.dead == hiding, "on laundry day you go into the machine" if hiding else "and nothing happens to you elsewhere")

	# Her phone.
	await fresh(Friend.Mode.HUNTER, Phone.PLACE * s + Vector3(0, 1.0, 5))
	pl.flat = false
	var ph := k.phone
	ph.reset("4071")
	check("4 _ _ _" in ph._notes[0].text and "_ _ _ 1" in ph._notes[3].text, "scraps of paper hold the code")
	await wait(0.3)
	check(pl.global_position.y > 15.0 * s, "you can stand on it")
	for key: String in ["1", "1", "1", "1", "OK"]:
		await _tap(pl, ph, key)
	check(not ph.open, "a wrong code does nothing")
	for key: String in ["4", "0", "7", "1", "OK"]:
		await _tap(pl, ph, key)
	check(ph.open, "the right one opens it")
	await _tap(pl, ph, "1")
	check("eat in" in ph._screen.text and "bed in" in ph._screen.text, "it knows her plans")
	await _tap(pl, ph, "2")
	await _tap(pl, ph, "OK")
	game._lay_out_food()
	var with := _food_count()
	await wait(0.1)
	game._lay_out_food()
	check(with == _food_count() + 4, "ordered snacks come the next morning, once")
	ph.reset("4071")
	for n in 3:
		await _tap(pl, ph, "OK")
	check(ph._locked > 0.0, "three wrong tries lock it, loudly")
	pl.flat = true


func _tap(pl: Player, ph: Phone, key: String) -> void:
	for k: Dictionary in ph._keys:
		if k.key == key:
			for up: float in [0.5, 0.05, 0.05, 0.5]:
				pl.hands[1].global_position = ph.to_global(k.pos + Vector3(0, up, 0))
				await physics_frame


## Her bedroom: a night of hers, and every trap, sprung and cheated.
func _bedroom() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k: Kitchen = game.kitchen
	var room := k.bedroom
	var corners := 0
	var names := ["rabbit", "heel_red", "heel_black", "heel_beige", "slipper_left", "slipper_right",
		"clock", "plant", "brush", "cactus", "stand", "perfume_0", "perfume_1", "perfume_2", "perfume_3", "perfume_4", "perfume_5"]
	for name: String in names:
		var thing := Toon.prop(name)
		corners += int(thing.mesh != null and thing.mesh.get_faces().size() > 2900 and thing.mesh.get_aabb().position.y > -0.01)
		thing.free()
	check(corners == names.size(), "the modelled things are there and stand on the floor (%d of %d)" % [corners, names.size()])
	var bed := room.bed
	var traps := room.traps
	var s := Kitchen.K
	var floor_ := Vector3(-22, 0, 47) * s + Vector3(0, 0.05, 0)

	# Getting in, for her and for you.
	for spot in [Bedroom.AT_BED, Bedroom.AT_VANITY, Bedroom.AT_CLOSET]:
		var to: Vector3 = Kitchen.SPOTS[spot].pos * s
		var way := k.path(Kitchen.SPOTS[0].pos * s, to)
		check(not way.is_empty() and way[-1].distance_to(to) < 3.0 * s, "there is a way to her place %d in the bedroom" % spot)
	await fresh(Friend.Mode.HUNTER, Vector3(-20.5, 0, 28) * s)
	pl.toggle_prone()
	await wait(0.2)
	check(not pl.test_move(pl.global_transform, Vector3(0, 0, 6.0 * s)), "you can crawl under the bedroom door")
	check(not game.at_home(), "which isn't home")
	k.show_around(Vector3(0, 0, 0))
	check(not room.visible and k._halves[0].visible, "a room behind a closed door isn't drawn")
	k.show_around(Vector3(-20, 0, 80) * s)
	check(room.visible and not k._halves[0].visible, "nor is the kitchen from her bed")

	# Climbs.
	for climb: Array in [[-15.4, 60.0, Bed.TOP, "her bed"], [2.9, 50.4, Bedroom.VANITY, "the vanity"], [3.4, 66.4, Bedroom.CLOSET_FLOOR, "the wardrobe"]]:
		await fresh(Friend.Mode.HUNTER, Vector3(climb[0], 0, climb[1]) * s + Vector3(-1.0 if climb[0] > 0 else 1.0, 0.05, 0))
		var up := await _climb_side(pl, climb[0] * s, climb[1] * s, climb[2] * s, 1.0 if climb[0] > 0 else -1.0)
		check(up, "you can climb onto %s (%.1f of %.1f m)" % [climb[3], pl.global_position.y, climb[2] * s])

	# The fan.
	await fresh(Friend.Mode.HUNTER, floor_)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, traps.fan_yaw())
	check(room.wind((Traps.FAN + ahead * 5.0) * s).dot(ahead) > 4.0, "in front of the fan you are blown away")
	check(room.wind((Traps.FAN - ahead * 3.0) * s).dot(ahead) > 1.5, "behind it you are drawn in")
	pl.global_position = Traps.FAN * s + Vector3(0, 0.05, 0)
	await wait(0.1)
	check(pl.health.dead and pl.health.cause == "the fan", "and into the blades")
	await fresh(Friend.Mode.HUNTER, Vector3(-22, 0, 47) * s)
	pl.toggle_prone()
	await wait(0.1)
	check(not traps.in_blades(Traps.FAN + ahead * 0.2 + ahead.cross(Vector3.UP) * 0.6, 0.12) and traps.in_blades(Traps.FAN, 0.56), "flat on the floor you can pass under them")

	# Tacks.
	await fresh(Friend.Mode.HUNTER, floor_)
	pl.global_position = traps.tacks[3] + Vector3(0, 0.05, 0)
	pl.velocity = Vector3(0.8, 0, 0)
	traps._prick(pl, game.sfx)
	check(pl.health.hp[P.L_LEG] + pl.health.hp[P.R_LEG] == 130.0, "slow steps miss the tacks")
	pl.velocity = Vector3(4.0, 0, 0)
	traps._prick(pl, game.sfx)
	check(pl.health.hp[P.L_LEG] + pl.health.hp[P.R_LEG] < 120.0 and pl.health.bleed.max() == BodyHealth.Bleed.HEAVY, "running drives one through your foot")

	# Mouse traps.
	for how: String in ["standing", "lying", "thrown"]:
		await fresh(Friend.Mode.HUNTER, floor_)
		var snap: Dictionary = traps.snaps[0]
		check(snap.state == Traps.SET and is_instance_valid(snap.bait), "the mouse trap is baited")
		if how == "thrown":
			pl.global_position = snap.pos * s + Vector3(9, 0.05, 0)
			var stone: Item = game._add_item("sugar", snap.pos * s + Vector3(0.3, 2.0, 0.3))
			stone.linear_velocity = Vector3(0, -3, 0)
		else:
			if how == "lying":
				pl.toggle_prone()
			pl.global_position = snap.pos * s + Vector3(0, 0.05, 0.7)
		await wait(1.0)
		check(snap.state == Traps.SPRUNG, "%s springs it" % how)
		if how == "standing":
			check(not pl.health.dead and pl.health.locomotion() == BodyHealth.Move.CRAWL, "on your feet it takes your legs")
		elif how == "lying":
			check(pl.health.dead, "on your belly it takes everything")
		else:
			check(pl.health.hp[P.L_LEG] == 65.0 and is_instance_valid(snap.bait), "and the cheese is yours")

	# Glue.
	await fresh(Friend.Mode.HUNTER, floor_)
	var glue := Traps.GLUE.get_center() * s
	pl.global_position = Vector3(glue.x, 0.05, glue.y)
	await wait(0.3)
	check(pl.stuck > 0.5, "the glue board holds you")
	pl.stuck = 0.0
	await wait(0.3)
	check(pl.stuck == 0.0, "until you tear loose")
	pl.global_position.z += 2.5
	await wait(0.3)
	check(pl.stuck > 0.5, "for one step")

	# The cable.
	for live: bool in [false, true]:
		await fresh(Friend.Mode.HUNTER, floor_)
		traps._clock = Traps.SPARK_EVERY - 0.1 if live else 0.1
		var hand := pl.hands[0]
		pl.global_position = Vector3(Traps.CABLE.x * s + 0.6, 4.0 * s, Traps.CABLE.z * s)
		hand.climbing = traps.cable
		hand.gripping = true
		hand.forced_grip = true
		hand.anchor = hand.global_position
		await wait(0.05)
		check((pl.health.hp[P.THORAX] < 85.0) == live, "the bare wire %s" % ("throws you off while it sparks" if live else "can be passed between sparks"))
		hand.forced_grip = false
		hand.let_go()

	# The tower.
	await fresh(Friend.Mode.HUNTER, floor_)
	pl.global_position = (Traps.TOWER - Vector3(0, 0, 6)) * s + Vector3(0, 0.05, 0)
	traps.topple()
	await wait(Traps.WOBBLE - 0.2)
	check(not pl.health.dead, "the comics sway for a moment")
	await wait(1.4)
	check(pl.health.dead and "love story" in pl.health.cause, "then eight volumes come down")

	# Perfume.
	await fresh(Friend.Mode.HUNTER, Traps.MIST * s + Vector3(0, 0.05, 0))
	room.visited(Bedroom.AT_VANITY)
	var heard: Array[float] = []
	var listen := func(_p: Vector3, loud: float) -> void: heard.append(loud)
	pl.noise.connect(listen)
	await wait(4.0)
	pl.noise.disconnect(listen)
	check(not heard.is_empty() and pl.health.hp[P.THORAX] < 85.0 and not pl.health.dead, "her perfume makes you cough")
	check(k.heat_at(Traps.STRAIGHTENER[0] * s) > 0.8, "and the straighteners are hot")

	# The wardrobe slams.
	await fresh(Friend.Mode.HUNTER, floor_)
	room.visited(Bedroom.AT_CLOSET)
	await wait(3.0)
	check(room.closet.angle > 1.5, "she opens the wardrobe")
	await wait(4.0)
	check(room.closet.angle == 0.0, "and slams it")
	await wait(4.0)
	check(room.closet.angle > 0.3, "but it never stays shut")

	# A night.
	await _to_bed(Friend.Mode.HUNTER)
	check(bed.asleep() and is_equal_approx(fr.body.bed, 1.0), "she lies down and falls asleep")
	check(game._items.any(func(i: Variant) -> bool: return is_instance_valid(i) and i.kind == "chocolate"), "with chocolates on the nightstand")
	check(fr.visibility() == 0.0 and fr.body.eye().y > Bed.TOP * s and fr.body.eye().z > 80.0 * s, "her head is on the pillow, eyes shut (%s)" % (fr.body.eye() / s))
	pl.global_position = Vector3(-38, Bed.TOP + 2, 66) * s
	await wait(1.0)
	check(Bed.on_bed(pl.global_position) and pl.is_on_floor(), "you can stand on the duvet")
	var lump: Array = fr.body.lumps[0]
	var over: Vector3 = (lump[0] + Vector3(0, 9, 0)) * s
	pl.global_position = over
	await wait(1.2)
	check(pl.global_position.y > (Bed.TOP + 3.0) * s, "and on her, a hill under it (%.1f)" % (pl.global_position.y / s - Bed.TOP))

	# Turning over.
	pl.global_position = Vector3(-31, Bed.TOP + 1.4, 74) * s
	await wait(0.4)
	bed._warn("Mmh...")
	await wait(Bed.WARNING - 0.3)
	check(pl.health.hp[P.THORAX] == 85.0 and not pl.health.dead, "you get a warning before she turns")
	bed.warning = -1.0
	bed._turn_to(0)
	await wait(Bed.TURN + 0.3)
	check(pl.health.dead or pl.health.hp.min() <= 0.0, "being in her way crushes you (%s)" % pl.health.cause)

	# Out of her way.
	await _to_bed(Friend.Mode.HUNTER)
	pl.global_position = Vector3(-41, Bed.TOP + 1.2, 58) * s
	await wait(0.3)
	bed._turn_to(1)
	await wait(Bed.TURN + 0.3)
	check(not pl.health.dead and pl.health.hp.min() > 30.0, "at the edge of the bed you live")

	# The nightstand: breath, and the alarm.
	await _to_bed(Friend.Mode.HUNTER)
	var ledge := Vector3(-13.6, Bed.STAND_TOP, 80.0)
	bed._breath = 0.9
	check(bed.wind(ledge * s).x < -0.8, "breathing in, she draws you to the edge (%s)" % bed.wind(ledge * s))
	bed._breath = 3.0
	check(bed.wind(ledge * s).x > 0.8, "breathing out, she blows you across")
	pl.global_position = Bed.CLOCK * s + Vector3(0.5, 0.1, 0.9)
	bed.ringing = 0.0
	bed._slapped = false
	await wait(Bed.RINGS)
	check(not pl.health.dead, "the alarm rings first")
	pl.global_position = Bed.CLOCK * s + Vector3(0.5, 0.1, 0.9)
	await wait(1.2)
	check(pl.health.dead and pl.health.cause == "the snooze button", "then her hand lands on it (%s)" % pl.health.cause)

	# Waking her.
	await _to_bed(Friend.Mode.HUNTER)
	pl.global_position = Vector3(-22, 0.05, 45) * Vector3(s, 1, s)
	fr.hear(fr.body.eye() + Vector3(3, 0, 0), 0.5)
	await wait(0.1)
	check(bed.asleep() and bed.stir > 0.1, "one noise only disturbs her")
	for i in 6:
		fr.hear(fr.body.eye() + Vector3(3, 0, 0), 1.0)
	var t := 0.0
	while t < 12.0 and fr.state == Friend.State.BED:
		await physics_frame
		t += 1.0 / 72
	check(fr.state != Friend.State.BED and fr.body.bed == 0.0 and fr.suspicion.level >= Suspicion.Level.SEARCHING, "more wakes her, and she comes looking (%.1f s)" % t)
	check(fr.come_back_to_bed, "she will go back to bed later")

	await _to_bed(Friend.Mode.CLUELESS)
	for i in 6:
		fr.hear(fr.body.eye() + Vector3(3, 0, 0), 1.0)
	await wait(1.0)
	check(bed.asleep() and bed.warning >= 0.0, "clueless, she only turns over")
	game.to_menu()
	await wait(0.2)
	check(fr.body.bed == 0.0 and not bed.in_it(), "a new round finds her out of bed")


## A new round, late, with her asleep and you out of the way.
func _to_bed(mode: int) -> void:
	await fresh(mode, Kitchen.HOME)
	var fr: Friend = game.friend
	var bed: Bed = game.kitchen.bedroom.bed
	fr.reset(mode)
	fr._place_at(Vector3(-9, 0, 62) * Kitchen.K, 0.0)
	fr._go_to_bed()
	var t := 0.0
	while t < 20.0 and not bed.asleep():
		await physics_frame
		t += 1.0 / 72
	bed._next_turn = 1000.0
	bed._next_ring = 1000.0


## Hand over hand up a cloth that hangs on the side facing you. `into` is the way in, along x.
func _climb_side(pl: Player, x: float, z: float, top: float, into: float) -> bool:
	pl.flat = false
	pl.active = true
	pl.origin.rotation.y = -into * PI / 2.0
	pl.camera.position = Vector3(0, 1.6, 0)
	pl.global_position = Vector3(x - into * 0.45, 0.05, z)
	for i in 72 * 60:
		var h := pl.hands[(i / 24) % 2]
		var other := pl.hands[1 - h.index]
		var phase := i % 24
		if phase == 0:
			h.global_position = Vector3(x, pl.head().y + 0.35, z)
			h.forced_grip = true
		elif phase == 3:
			other.forced_grip = false
		elif phase > 3:
			h.global_position.y -= 0.05
		pl.health.stamina = 100.0
		await physics_frame
		if pl.global_position.y > top - 0.1 and pl.hands[0].climbing == null and pl.hands[1].climbing == null:
			break
	for h in pl.hands:
		h.forced_grip = false
		h.let_go()
	pl.flat = true
	return pl.global_position.y > top - 0.1


## The hallway and the living room: getting in, every danger sprung and cheated, and her.
func _rooms() -> void:
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k: Kitchen = game.kitchen
	var hall := k.hall
	var living := k.living
	var lounge := living.lounge
	var s := Kitchen.K
	var carpet := Vector3(27, 0, 62) * s + Vector3(0, 0.05, 0)
	var rug := Vector3(90, 0, 57) * s + Vector3(0, 0.05, 0)

	# Ways, for her and for you.
	for spot in [Hall.AT_MIRROR, Hall.AT_SHOES, Living.AT_RECORD, Living.AT_PLANT, Living.AT_CHAIR]:
		var to: Vector3 = Kitchen.SPOTS[spot].pos * s
		check(k.can_stand(to), "she can stand at her place %d" % spot)
		var way := k.path(Kitchen.SPOTS[0].pos * s, to)
		check(not way.is_empty() and way[-1].distance_to(to) < 3.0 * s, "and there is a way to it (%s to %s)" % [way[-1] / s if not way.is_empty() else Vector3.INF, to / s])
	for to: Vector3 in [Sofa.STAND * s, Friend.DOOR, Friend.AT_BOWL]:
		check(k.can_stand(to) and k.path(Kitchen.SPOTS[9].pos * s, to)[-1].distance_to(to) < 3.0 * s, "there is a way from the bedroom to %s" % (to / s))
	await fresh(Friend.Mode.HUNTER, Vector3(24.5, 0, 28) * s)
	pl.toggle_prone()
	await wait(0.2)
	check(not pl.test_move(pl.global_transform, Vector3(0, 0, 6.0 * s)), "you can crawl under the door to the hallway")
	pl.global_position = Vector3(38, 0.02, 62.5) * Vector3(s, 1, s)
	await wait(0.2)
	check(not pl.test_move(pl.global_transform, Vector3(5.0 * s, 0, 0)), "and under the one to the living room")
	pl.global_position = Vector3(27.5, 0.02, 90) * Vector3(s, 1, s)
	await wait(0.2)
	check(pl.test_move(pl.global_transform, Vector3(0, 0, 6.0 * s)), "but not out of the house")

	# What isn't in sight isn't drawn.
	fr._place_at(Vector3(56, 0, 58) * s, 0.0)
	fr.visible = true
	k.hall.door.angle = 0.0
	living.door.angle = 0.0
	var stray: Item = game._add_item("sugar", Vector3(70, 1, 57) * s)
	k.show_around(Vector3(0, 0, 0))
	check(k._halves[0].visible and not hall.visible and not living.visible and not k.bedroom.visible, "from the kitchen only the kitchen is drawn")
	check(not fr.body.visible and not stray.visible, "without her or things in other rooms")
	check(hall.door.is_visible_in_tree(), "but with the doors that lead there")
	k.show_around(Vector3(75, 0, 57) * s)
	check(living.visible and fr.body.visible and stray.visible and not k._halves[0].visible and not hall.visible, "in the living room only that")
	k.show_around(Vector3(24, 0, 80) * s)
	check(hall.visible and not living.visible and not k._halves[0].visible, "in the hallway only that")
	hall.door.angle = 1.0
	living.door.angle = 1.0
	k.show_around(Vector3(0, 0, 0))
	check(hall.visible and living.visible and not k.bedroom.visible, "open doors show what is behind them")

	# Climbs.
	for climb: Array in [[22.15, 75.0, Hall.CONSOLE, "the table with the keys", -1.0], [21.4, 52.6, Hall.RACK + 0.4, "the shoe rack", -1.0],
			[84.12, 65.4, Living.TABLE, "the coffee table", -1.0], [48.12, 74.4, Living.SIDEBOARD, "the sideboard", -1.0]]:
		await fresh(Friend.Mode.HUNTER, Vector3(climb[0], 0, climb[1]) * s + Vector3(1.0, 0.05, 0))
		var up := await _climb_side(pl, climb[0] * s, climb[1] * s, climb[2] * s, climb[4])
		check(up, "you can climb onto %s (%.1f of %.1f m)" % [climb[3], pl.global_position.y, climb[2] * s])

	# The post.
	for place: Array in [["on the mat", Vector3(27.5, 0, 87.4)], ["beside it", Vector3(20, 0, 80)]]:
		await fresh(Friend.Mode.HUNTER, Vector3(place[1].x, 0.05 / s, place[1].z) * s)
		hall.deliver()
		await wait(Hall.POST_WARNING)
		check(not pl.health.dead and pl.health.hp[P.HEAD] == 35.0, "the flap opens before anything falls")
		await wait(3.0)
		check(pl.health.dead == (place[0] == "on the mat"), "the post kills %s: %s" % [place[0], pl.health.dead])

	# Her keys.
	await fresh(Friend.Mode.HUNTER, (Hall.BOWL + Vector3(1.0, 0.7, 1.0)) * s)
	hall.toss_keys()
	await wait(1.0)
	check(pl.health.dead and pl.health.cause == "her keys", "her keys land on whoever is at the bowl")
	await fresh(Friend.Mode.HUNTER, (Hall.BOWL + Vector3(1.0, 0.2, 5.5)) * s)
	hall.toss_keys()
	await wait(1.0)
	check(not pl.health.dead, "and miss you at the end of the table")

	# The umbrella.
	for how: String in ["trodden", "thrown", "stolen"]:
		await fresh(Friend.Mode.HUNTER, carpet)
		check(hall.umbrella == Hall.LOADED and is_instance_valid(hall.bait), "the umbrella is loaded, with a sweet on its button")
		if how == "trodden":
			pl.global_position = (Hall.BUTTON + Vector3(0, 0.4, 0)) * s
		elif how == "stolen":
			hall.bait.holder = pl.hands[0]
		else:
			var stone: Item = game._add_item("sugar", (Hall.BUTTON + Vector3(0.2, 0.9, 0.2)) * s)
			stone.linear_velocity = Vector3(0, -3, 0)
		await wait(Hall.CLICK * 0.6)
		check(hall.umbrella == Hall.CLICKED, "%s, it clicks" % how)
		if how == "trodden":
			pl.global_position = (Hall.UMBRELLA + Vector3(-2.0, 0, -3)) * s + Vector3(0, 0.05, 0)
		await wait(1.0)
		check(hall.umbrella == Hall.OPEN and (pl.health.hp[P.THORAX] < 85.0) == (how == "trodden"), "and opens, %s" % ("into you" if how == "trodden" else "without you"))
		check(not pl.health.dead, "which you survive")
		if how == "stolen" and is_instance_valid(hall.bait):
			hall.bait.holder = null

	# The mat, the draught, the shoes.
	await fresh(Friend.Mode.HUNTER, Vector3(27, 0, 87) * s)
	pl.velocity = Vector3(1.0, 0, 0)
	hall._scratch = 0.0
	hall._tread_mat(0.01, pl)
	check(pl.health.hp.slice(5) == [65.0, 65.0], "slow steps through the bristles are safe")
	pl.velocity = Vector3(4.0, 0, 0)
	hall._tread_mat(0.01, pl)
	check(pl.health.hp[P.L_LEG] + pl.health.hp[P.R_LEG] < 130.0, "running through them isn't")
	hall.front.angle = 1.5
	check(hall.wind(carpet).z < -3.0, "an open front door blows you down the hallway")
	hall.front.angle = 0.0
	check(hall.wind(carpet) == Vector3.ZERO, "a shut one doesn't")
	check(k.smell_at(Vector3(18.7, 0.4, 53) * s).strength > 0.6 and k.smell_at(Vector3(27, 0.4, 84) * s).strength < 0.1, "it reeks under the shoe rack, and only there")

	# The heater.
	await fresh(Friend.Mode.HUNTER, rug)
	lounge._clock = 1.0
	check(k.heat_at((Lounge.HEATER + Vector3(4, 0, 0)) * s) == 0.0, "the heater is cold at first")
	lounge._clock = Lounge.HEATER_CYCLE.x + 5.0
	check(k.heat_at((Lounge.HEATER + Vector3(4, 0, 0)) * s) > 0.8 and k.heat_at((Lounge.HEATER + Vector3(14, 0, 0)) * s) == 0.0, "then it burns up close")

	# The loudspeaker.
	for on: bool in [false, true]:
		await fresh(Friend.Mode.HUNTER, (Lounge.SPEAKER + Vector3(0, 0, -4)) * s + Vector3(0, 0.05, 0))
		check(lounge.in_port(pl.global_position) and k.is_covered(pl.global_position), "you fit into the loudspeaker")
		lounge.switch_tv(on)
		await wait(Lounge.BEAT * 2.2)
		check((pl.health.hp[P.THORAX] < 60.0) == on, "which %s" % ("shakes you apart during a film" if on else "is safe while it is quiet"))
	lounge._clock = 0.1
	check(lounge.wind((Lounge.SPEAKER + Vector3(0, 0, 3)) * s).z > 5.0, "in front of it the bass throws you")

	# The record.
	await fresh(Friend.Mode.HUNTER, (Lounge.DISC + Vector3(0.8, 0.1, 0)) * s)
	await wait(1.0)
	check((pl.global_position / s - Lounge.DISC).length() < 1.5, "you can stand on a still record")
	k.visited(Living.AT_RECORD, game._add_item)
	await wait(3.0)
	check((pl.global_position / s - Lounge.DISC).length() > Lounge.DISC_RADIUS, "a turning one throws you off")

	# The rocking chair.
	for how: String in ["still", "standing", "lying"]:
		await fresh(Friend.Mode.HUNTER, rug)
		if how == "lying":
			pl.toggle_prone()
		pl.global_position = (Lounge.CHAIR + Vector3(-Lounge.RUNNERS, 0, -3.6)) * s + Vector3(0, 0.05, 0)
		await wait(0.2)
		if how != "still":
			lounge.nudge(Lounge.ROCK)
		await wait(4.0)
		if how == "still":
			check(pl.health.hp.min() == 35.0, "a still rocking chair is just a chair")
		elif how == "standing":
			check(not pl.health.dead and pl.health.locomotion() == BodyHealth.Move.CRAWL, "a rocking one takes your legs")
		else:
			check(pl.health.dead and pl.health.cause == "a rocking chair", "or all of you")

	# The flytraps.
	await fresh(Friend.Mode.HUNTER, rug)
	var plant: Dictionary = lounge.plants[0]
	pl.global_position = Lounge.hair(plant, 0) * s + Vector3(0, 0.05, 0)
	await wait(0.1)
	check(plant.touched == 0 and lounge.held < 0, "the first hair only trembles")
	pl.global_position = Lounge.hair(plant, 1) * s + Vector3(0, 0.05, 0)
	await wait(0.1)
	check(lounge.held == 0 and pl.stuck > 0.5, "the second closes the trap")
	var before: float = pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b)
	await wait(3.0)
	check(pl.stuck > 0.5 and pl.health.hp.reduce(func(a: float, b: float) -> float: return a + b) < before - 9.0, "which starts to digest you")
	pl.stuck = 0.0
	await wait(0.5)
	check(lounge.held < 0 and plant.shut > 0.0 and not pl.health.dead, "until you tear loose")

	# The candle.
	lounge.light_candle()
	check(k.heat_at((Lounge.CANDLE + Vector3(1.2, 0, 0)) * s) > 0.5 and k.heat_at((Lounge.CANDLE + Vector3(3, 0, 0)) * s) == 0.0, "the candle burns up close")

	# She watches television.
	for place: String in ["away", "seat", "under", "under flat", "table"]:
		await fresh(Friend.Mode.CLUELESS, rug)
		fr.reset(Friend.Mode.CLUELESS)
		fr._place_at(Vector3(56, 0, 62) * s, 0.0)
		fr.film = true
		if place == "under flat":
			pl.toggle_prone()
		pl.global_position = {"away": rug, "seat": Vector3(70, Living.CUSHION + 0.1, 83) * s, "under": Vector3(70, 0.02, 84) * s,
			"under flat": Vector3(70, 0.02, 84) * s, "table": (Sofa.heel(0) + Vector3(0, 0.05, 0)) * s}[place]
		var t := 0.0
		while t < 25.0 and living.sofa.phase != Sofa.Phase.WATCHING:
			await physics_frame
			t += 1.0 / 72
		await wait(0.2)
		match place:
			"away":
				check(t < 25.0 and lounge.tv and fr.body.sit == 1.0, "she sits down and turns on the television (%.0f s)" % t)
				check(lounge.drowns(fr.body.ground) > 0.5, "which drowns out what you do")
				await wait(Sofa.UP_AT + 2.0)
				check(living.sofa.feet_up == 1.0 and fr.body.feet[0].y > Living.TABLE * s, "she puts her feet up on the table")
				check(fr.foot_smell((Sofa.heel(0) + Vector3(3, 0, 0)) * s) > 0.1, "where you can smell them")
				await wait(Sofa.LASTS)
				check(fr.state != Friend.State.SOFA and not lounge.tv and fr.body.foot_lay == [null, null], "when the film is over she gets up")
				await wait(15.0)
				check(fr.state == Friend.State.MEAL or fr.body.sit == 0.0 and k.can_stand(fr.body.ground), "and goes on with her day (%.2f, %s, state %d)" % [fr.body.sit, fr.body.ground / s, fr.state])
			"seat": check(pl.health.dead and pl.health.cause == "her, sitting down", "she sits on whoever is on the sofa")
			"under": check(not pl.health.dead and pl.health.hp[P.THORAX] < 60.0, "under the sofa the springs hit you if you stand")
			"under flat": check(pl.health.hp[P.THORAX] == 85.0, "but not if you lie flat")
			"table":
				await wait(Sofa.UP_AT + 2.0)
				check(pl.health.dead and "heels" in pl.health.cause, "her heels come down on the table (%s)" % pl.health.cause)

	# Seen during a film.
	await fresh(Friend.Mode.HUNTER, rug)
	fr.reset(Friend.Mode.HUNTER)
	fr._place_at(Vector3(56, 0, 62) * s, 0.0)
	fr._set_state(Friend.State.SOFA)
	living.sofa.go(fr)
	pl.global_position = Kitchen.HOME
	var gone := 0.0
	while gone < 25.0 and living.sofa.phase != Sofa.Phase.WATCHING:
		await physics_frame
		gone += 1.0 / 72
	fr.suspicion.see(1.0, rug, 5.0)
	await wait(4.0)
	check(fr.state != Friend.State.SOFA and not lounge.tv, "if she sees you she gets up at once")

	# Out by the front door, and home again.
	await fresh(Friend.Mode.CLUELESS, Kitchen.HOME)
	fr.reset(Friend.Mode.CLUELESS)
	fr._place_at(Vector3(27, 0, 66) * s, 0.0)
	fr.errand = true
	var widest := 0.0
	gone = 0.0
	var picked := false
	while gone < 75.0 and not fr.away:
		await physics_frame
		picked = picked or fr.trick is ShoeTrick
		gone += 1.0 / 72
		widest = maxf(widest, hall.front.angle)
	check(picked, "she doesn't go out without shoes")
	check(fr.away and widest > 1.2 and hall.front.angle == 0.0, "she leaves by the front door and shuts it (%.0f s)" % gone)
	check(fr._back_in > 20.0, "and stays away for a while")
	fr._back_in = 0.1
	widest = 0.0
	gone = 0.0
	while gone < 30.0 and (fr.state != Friend.State.ROUTINE or fr.away):
		await physics_frame
		gone += 1.0 / 72
		widest = maxf(widest, hall.front.angle)
	check(not fr.away and widest > 1.2 and gone < 30.0, "she comes home through it (%.0f s)" % gone)
	check(hall._keys.position.y < (Hall.CONSOLE + 1.0) * s, "and her keys are in the bowl")

	# Caught in the living room: the doors open for her with you in her hand.
	# Now and then she swallows you on the way, which is no fault: then she tries again.
	for attempt in 4:
		await fresh(Friend.Mode.HUNTER, rug)
		fr.reset(Friend.Mode.HUNTER)
		fr._place_at(rug + Vector3(0, 0, 8) * s, 0.0)
		game._on_captured()
		gone = 0.0
		while gone < 240.0 and not pl.health.dead and (game.captivity == null or game.captivity.trip != null):
			await physics_frame
			gone += 1.0 / 72
			pl.health.hp.fill(60.0)
		if not pl.health.dead:
			break
	check(gone < 240.0 and pl.global_position.distance_to(Kitchen.DOLLHOUSE) < 4.0, "caught in here, she carries you to the dollhouse (%.0f s)" % gone)
	game.to_menu()
	await wait(0.2)
