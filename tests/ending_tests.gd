extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/ending_tests.gd [-- PART ...]
## The rare scenes, the hard endings, the end that isn't one, and the insole, all of them
## played to the end. PART is "heavy", "hard 1/3", "insole 1/3", "insole needle", "late 1/2", "mind" or "false", and without
## any it plays everything.
## Nothing of her may ever be where your eyes are, and everything is put away afterwards.

const LONGEST := 170.0  # seconds for one of them

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend
var _room := INF
var _where := ""


func _initialize() -> void:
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
	var own := "".join(asked).replace("/", "_").replace(" ", "")
	load("res://scripts/game.gd").SETTINGS = "user://test_ending_settings_%s.cfg" % own
	Character.chosen = "kafka" if "kafka" in asked else "evelyn"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://ending_run_%s.cfg" % own
	Enthralled.SAVE = "user://ending_kept_%s.cfg" % own
	FalseEnd.fate = "no"
	await wait(0.3)
	pl = game.player
	fr = game.friend
	var all := asked.is_empty() or asked[0] == "kafka"
	if all or asked[0] == "heavy":
		await _check_heavy()
	if all or asked[0] == "hard":
		for how: String in _share(Executions.HARD, asked):
			await _check_hard(how)
	if all or asked[0] == "insole":
		for way: Array in _share(ActionList.find("insole").ways, asked):
			if asked.size() < 2 or "/" in asked[1] or way[0] in asked:
				await _check_insole(way[0])
	if all or asked[0] == "late":
		for day: int in _share([17, 21, 26, 54], asked):
			await _check_late(day)
	if all or asked[0] == "mind":
		await _check_mind()
	if all or asked[0] == "false":
		await _check_false()
	game._erase_run()
	Enthralled.erase()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _share(from: Array, asked: PackedStringArray) -> Array:
	if asked.size() < 2 or "/" not in asked[1]:
		return from
	var part := int(asked[1].get_slice("/", 0)) - 1
	var parts := int(asked[1].get_slice("/", 1))
	return range(from.size()).filter(func(i: int) -> bool: return i % parts == part).map(func(i: int) -> Variant: return from[i])


## Plays on until `done`, and keeps an eye on yours.
func _until(done: Callable, longest := LONGEST) -> float:
	_room = INF
	var t := 0.0
	var n := 0
	while t < longest and not done.call():
		await physics_frame
		t += 1.0 / 72
		n += 1
		if n % 9 == 0 and pl.fx.blackout < 0.9 and fr.visible:
			var room: float = fr.body.eye_room(pl.eyes())
			if room < _room:
				_room = room
				_where = "%.1f s" % t
				if game._enthralled != null:
					_where += ", %s at %.1f" % [game._enthralled._now, game._enthralled._t]
	return t


func _tidy(what: String) -> void:
	check(fr.visible and not pl.health.endless and pl.spin == Basis.IDENTITY and pl.one_leg == -1 and not game.kitchen.put_aside, "%s: and everything is where it was" % what)


func _check_heavy() -> void:
	game.start(Friend.Mode.HUNTER)
	game._on_captured()
	var h: Heavy = game.captivity.heavy
	game.day = Heavy.FIRST_DAY - 1
	var early := range(300).any(func(_i: int) -> bool: return h.due())
	game.day = Heavy.FIRST_DAY
	var due := range(300).any(func(_i: int) -> bool: return h.due())
	fr.past.note("heavy")
	var again := range(300).any(func(_i: int) -> bool: return h.due())
	check(not early and due and not again, "a heavy scene comes at most once, and not in the first days")
	check(not h.possible("dinner") and not h.possible("sewn back"), "she only cooks for you, or sews, once you have lost something")
	game.leave()
	for a: Array in [["awake", "scissors"], ["awake", "fingers"], ["awake", "feet"], ["dried on", ""], ["sewn back", ""], ["dinner", ""], ["good day", "heel"], ["last visit", ""]]:
		var name_ := ActionList.title(a[0], a[1])
		game.rehearse(a[0], a[1])
		var c: Captivity = game.captivity
		var food: float = pl.needs.level.food
		var ends: bool = a[0] in ["good day", "last visit"]
		await _until(func() -> bool: return c.act == a[0], 20.0)
		var limbs := pl.health.limbs()
		var t := await _until(func() -> bool: return c.act != a[0] or pl.health.dead)
		check(t < LONGEST and not pl.health.dead, "%s: it is over after %.0f s, and you are alive" % [name_, t])
		check(_room >= 0.0, "%s: nothing of her is ever in your eyes (%.3f m, %s)" % [name_, _room, _where])
		match a[0]:
			"awake":
				check(pl.health.hp.min() < 50.0, "%s: it hurt" % name_)
				if a[1] == "fingers":
					check(pl.health.limbs() < limbs and pl.health.limbs() >= 1, "%s: something is gone, and something is left" % name_)
			"sewn back": check(pl.health.limbs() == limbs + 1 and pl.health.crooked[BodyHealth.Part.L_LEG], "%s: it is on again, and crooked" % name_)
			"dinner": check(pl.needs.level.food > food and pl.mind.share() < 0.9, "%s: you ate it, and then you knew" % name_)
			"dried on": check(pl.health.wounded[BodyHealth.Part.THORAX], "%s: not all of you came along" % name_)
		if ends:
			check(c.finish is Executions and (a[1] == "" or c.finish.how == a[1]), "%s: and it ends the hard way" % name_)
		else:
			await wait(1.0)
			check(pl.held and c.heavy.kit == null and pl.fx.blackout < 0.1, "%s: you are back in her hand" % name_)
		game.leave()
		_tidy(name_)


func _check_hard(how: String) -> void:
	var name_ := ActionList.title("end " + how)
	game.rehearse("end " + how)
	var t := await _until(func() -> bool: return pl.health.dead)
	check(pl.health.dead, "%s: it ends (%.0f s, %s)" % [name_, t, pl.health.cause])
	check(t > 20.0, "%s: and not quickly" % name_)
	check(_room >= 0.0, "%s: nothing of her is ever in your eyes (%.3f m, %s)" % [name_, _room, _where])
	check(Recap.KINDS.any(func(k: Array) -> bool: return k[0] in pl.health.cause), "%s: she has something to say about it" % name_)
	await wait(2.0)
	check(game.phase == game.Phase.ENDING, "%s: no cut, you see the end of it" % name_)
	game.leave()
	_tidy(name_)


func _check_insole(way: String) -> void:
	var name_ := ActionList.title("insole", way)
	game.rehearse("insole", way)
	var e: Enthralled = game._enthralled
	var first: String = e._steps[0]
	var seen := {}
	# Until the night after it.
	var nights := 2 if way == "day" else 1
	var t := await _until(func() -> bool:
		if e._now == "dark" and seen.get("last") != "dark":
			seen["nights"] = int(seen.get("nights", 0)) + 1
		seen["last"] = e._now
		seen[e._now] = true
		return int(seen.get("nights", 0)) >= nights, 400.0)
	check(seen.has(first) and t < 400.0, "%s: it runs into the night (%.0f s, %s)" % [name_, t, ", ".join(seen.keys().filter(func(k: String) -> bool: return k not in ["last", "nights"]))])
	check(_room >= 0.0, "%s: nothing of her is ever in your eyes (%.3f m, %s)" % [name_, _room, _where])
	if way in Enthralled.RIPS:
		check(seen.has(way) and e.sewn, "%s: she did it, and sewed you in again" % name_)
	check(not pl.health.dead and pl.health.endless, "%s: you are not allowed to die" % name_)
	var at := pl.fx.narrow_of("letting go")
	var held := 0.0
	while held < Enthralled.HOLD + 0.1 and not e.run(1.0 / 72, true):
		held += 1.0 / 72
	check(at <= 0.01 and held <= Enthralled.HOLD + 0.05, "%s: but you can let go at any time" % name_)
	game.leave()
	_tidy(name_)


## Weeks later. Three nights from there, one of them after she tore you out.
func _check_late(day: int) -> void:
	game.rehearse("insole", "day")
	var e: Enthralled = game._enthralled
	await wait(0.5)
	e.day = day
	e._steps = ["dark"]
	var seen := {}
	var ripped := false
	var t := await _until(func() -> bool:
		if e._now == "dark" and seen.get("last") != "dark":
			seen["nights"] = int(seen.get("nights", 0)) + 1
			if seen.nights == 3 and not ripped:
				ripped = true
				e._steps = ["in", "out of it"] + e._rip_out("clippers")
		seen["last"] = e._now
		seen[e._now] = true
		return int(seen.get("nights", 0)) >= 4, 500.0)
	check(t < 500.0 and e.day > day, "from day %d: she wears you until day %d (%.0f s)" % [day, e.day, t])
	check(seen.has("press in") and not seen.has("sew again"), "from day %d: and needs no thread any more" % day)
	check(_room >= 0.0, "from day %d: nothing of her is ever in your eyes (%.3f m, %s)" % [day, _room, _where])
	game.leave()
	_tidy("from day %d" % day)


## Six times, and what you see while you are gone. Then the insole, saved, left and gone on with.
func _check_mind() -> void:
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	for n in Mind.LAST_BLACKOUT - 1:
		pl.mind.blackouts = n
		var home := pl.global_position
		game._begin_ending("mind gave out")
		var far := false
		var t := 0.0
		while game._ending_kind == "mind gave out" and game.phase == game.Phase.ENDING and t < 20.0:
			await physics_frame
			t += 1.0 / 72
			far = far or pl.global_position.y > 100.0
		check(far and game._glimpse == null and pl.global_position.y < 100.0, "blackout %d: you see something, and you are back (%.0f s)" % [n + 1, t])
		check(pl.mind.blackouts == n + 1 and home.is_finite(), "blackout %d: it counts" % [n + 1])
		fr.enabled = false
		game._end_captivity()
		game.phase = game.Phase.PLAYING
	check(pl.mind.scars.size() == Mind.LAST_BLACKOUT - 1, "each of them left a scar")
	Enthralled.fate = "insole"
	game._begin_ending("mind gave out")
	await wait(6.0)
	check(game._enthralled != null and game._ending_kind == "enthralled", "after the sixth you stay")
	game._enthralled.stop()
	game._enthralled = Enthralled.new(game, "", "day")
	game.testing = false
	await wait(0.5)
	var e: Enthralled = game._enthralled
	e.day = 9
	e.taken["cut"] = 1.0
	e._dawn()
	e._dawn()
	check(Enthralled.saved() and not FileAccess.file_exists(game.SAVE), "the days in there are saved")
	var day := e.day
	game.leave()
	_tidy("leaving")
	check(game._buttons[3].visible, "CONTINUE is there")
	game.resume()
	await wait(1.0)
	check(game._enthralled != null and game._enthralled.day >= day and game._enthralled.taken.get("cut", 0.0) == 1.0, "and it goes on, with everything that is gone")
	game.leave()
	game.start(Friend.Mode.HUNTER)
	game._save_run()
	check(not Enthralled.saved(), "a new run takes its place")
	Enthralled.fate = "execution"
	pl.mind.blackouts = Mind.LAST_BLACKOUT - 1
	game._begin_ending("mind gave out")
	await wait(6.0)
	check(game.captivity != null and game.captivity.finish is Executions, "or she ends it, the hard way")
	Enthralled.fate = ""
	game.leave()


func _check_false() -> void:
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	game.day = 6
	game._save_run()
	var saved := FileAccess.get_file_as_string(game.SAVE)
	var best: int = game.best
	pl.health.lose(BodyHealth.Part.L_ARM, "her teeth")
	FalseEnd.fate = "yes"
	pl.health.damage(BodyHealth.Part.THORAX, 999.0, "her bare foot")
	FalseEnd.fate = "no"
	var t := await _until(func() -> bool: return game.phase == game.Phase.CARD, 30.0)
	check(game.phase == game.Phase.CARD and game.recap.days == 5, "you die, and the card comes (%.0f s, phase %d, %s days)" % [t, game.phase, game.recap.get("days")])
	check(game.best == best and FileAccess.get_file_as_string(game.SAVE) == saved, "but no record, and your saved morning isn't touched")
	game.start_false_end()
	check(not pl.health.dead and game.day == 6 and pl.health.gone[BodyHealth.Part.L_ARM] and not pl.active, "at the menu you are alive, and what is gone stays gone")
	check(game.can_pause(), "the pause is the real one")
	game.pause.open()
	check(not game._false_end._cards.visible, "and it takes the cards away")
	game.pause.close()
	await wait(0.2)
	check(game._false_end._cards.visible, "until you close it")
	t = await _until(func() -> bool: return game._false_end == null or game._false_end._broken >= 0.0, 60.0)
	check(game._false_end != null and pl.active, "her hand comes through the cards (%.0f s)" % t)
	t = await _until(func() -> bool: return game.captivity != null, 60.0)
	check(game.captivity != null and game._false_end == null, "and has you (%.0f s)" % t)
	var c: Captivity = game.captivity
	check(c.hopeless(), "nothing is nice from then on")
	var kind := 0
	var last := 0
	for i in 400:
		var what := c.choose()
		kind += int(what in Captivity.KIND)
		last += int(what == "last visit")
	check(kind == 0 and last > 20 and last < 90, "no gifts, and every visit can be the last (%d of 400)" % last)
	var never := 0
	game.day = 20
	FalseEnd.fate = ""
	for i in 300:
		never += int(FalseEnd.happens(game))
	check(never == 0, "it happens once")
	FalseEnd.fate = "no"
	game.leave()
	_tidy("afterwards")
