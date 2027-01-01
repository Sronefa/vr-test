extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/action_tests.gd
## The ACTIONS page of the pause menu: every action of ActionList, and every variant, starts
## with you in her hand and gets to where it is going. Ids of actions after -- play only
## those, "2/4" plays the second quarter of all of them, and "menu" checks only the pages.

const PATIENCE := 45.0  # seconds from her hand to the start of it
const RUNS := 14.0  # and how long it is watched after that
const WINDOW := ["order", "ask", "gift", "slop", "spit", "simon", "fists", "housewarming", "move"]
const JUMP := 0.95  # metres in one frame
const DARK := ["awake", "sewn back", "dinner", "good day", "last visit"]  # and every hard ending: she takes you somewhere else while you see nothing
const KICKED := 1.25  # at her ankle, where one of her feet can hit you while the other one pulls, as in walkies_tests.gd

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend
var menu: Pause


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
	load("res://scripts/game.gd").SETTINGS = "user://test_action_settings_%s.cfg" % own
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://action_run_%s.cfg" % own
	await wait(0.3)
	pl = game.player
	fr = game.friend
	menu = game.pause
	var all := []
	for s: Dictionary in ActionList.SECTIONS:
		for a: Dictionary in s.actions:
			for w: Array in a.get("ways", [[""]]):
				all.append([a.id, w[0]])
	if asked.is_empty() or asked[0] == "menu":
		_check_list()
		await _check_menu()
	if not asked.is_empty() and "/" in asked[0]:
		var part := int(asked[0].get_slice("/", 0)) - 1
		var parts := int(asked[0].get_slice("/", 1))
		all = range(all.size()).filter(func(i: int) -> bool: return i % parts == part).map(func(i: int) -> Array: return all[i])
	elif not asked.is_empty():
		all = all.filter(func(a: Array) -> bool: return a[0] in asked)
	for a: Array in all:
		await _check_action(a[0], a[1])
	game._erase_run()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


## Whoever adds an act has to put it on the list.
func _check_list() -> void:
	game.start(Friend.Mode.HUNTER)
	game._on_captured()
	var c: Captivity = game.captivity
	var acts := Captivity.WARNING.keys()
	for mood: Array in Captivity.ACTS.values():
		acts.append_array(mood)
	for p: Owning in [c.tasting, c.teasing, c.trample, c.owning, c.games, c.punishments, c.housing, c.filth, c.under_sole, c.foot_play, c.foot_senses, c.ruining, c.savour, c.breaking, c.toy, c.heavy]:
		acts.append_array(p.acts())
	acts.append_array((Finish.ENDS + Executions.HARD).map(func(e: String) -> String: return "end " + e))
	var missing := {}
	for a: String in acts:
		if ActionList.find(a).is_empty():
			missing[a] = true
	check(missing.is_empty(), "everything she can do is in scripts/action_list.gd (missing: %s)" % ", ".join(missing.keys()))
	var ids := {}
	for s: Dictionary in ActionList.SECTIONS:
		for a: Dictionary in s.actions:
			check(not ids.has(a.id), "%s is there once" % a.id)
			ids[a.id] = true
	game.leave()


func _press(heading: String) -> void:
	for i in menu.cards.size():
		if heading in (menu.cards[i].get_child(1) as Label3D).text:
			menu._does[i].call()
			await process_frame
			return
	check(false, "there is a card %s" % heading)


## Through the pages, and nothing that counts is lost by trying something out.
func _check_menu() -> void:
	game.start(Friend.Mode.HUNTER)
	game.day = 3
	game._save_run()
	var best: int = game.best
	await wait(0.5)
	menu.open()
	await _press("ACTIONS")
	check(menu.page == Pause.Page.ACTIONS, "the pause menu has the actions")
	await _press("HER FEET")
	await _press("STEPPED ON")
	check(menu.page == Pause.Page.WAYS, "one with variants asks which")
	menu.back()
	check(menu.page == Pause.Page.ACTIONS, "back to the category")
	await _press("STEPPED ON")
	await _press("HER HEEL")
	check(menu.is_open() and game.phase == game.Phase.PLAYING, "a run that counts isn't ended without asking")
	await _press("HER HEEL")
	check(not menu.is_open() and not paused and game.phase == game.Phase.KEPT and pl.held, "then you are in her hand")
	check(FileAccess.file_exists(game.SAVE), "your saved morning is still there")
	await wait(1.0)
	menu.open()
	await _press("ACTIONS")
	await _press("AGAIN")
	check(not menu.is_open() and pl.held and game.captivity.visit.what == "crush", "AGAIN starts it over, without asking")
	await wait(0.5)
	game.day = 40
	game._keep_record()
	check(game.best == best, "no record from this")
	pl.health.die_of("a test")
	await wait(0.2)
	check(FileAccess.file_exists(game.SAVE), "dying in a test keeps your saved morning too")
	game.leave()
	await wait(0.3)
	menu.open()
	await _press("ACTIONS")
	menu.back()
	check(menu.page == Pause.Page.OPTIONS, "before a run they are in the options")
	await _press("ACTIONS")
	await _press("AGAIN")
	check(game.phase == game.Phase.KEPT and pl.held, "and work from there")
	game.leave()
	game.resume()
	check(game.day == 3 and not game.testing, "CONTINUE goes on from the saved morning")
	game._erase_run()
	check(not FileAccess.file_exists(game.SAVE), "and that run counts again")


## These begin with you at home and her on her way. tests/nest_tests.gd plays them to the end.
func _check_at_home(id: String) -> void:
	var step: String = {"warn": "wonder", "sock": "guard", "finger": "feel", "breath": "breathe", "tape": "shut"}.get(id.trim_prefix("nest "), id.trim_prefix("nest "))
	game.rehearse(id)
	var scene: AtNest = game.nest.scene
	check(scene.on and game.at_home() and game.phase == game.Phase.PLAYING and game.testing, "%s: she is on her way" % ActionList.title(id))
	var t := 0.0
	while t < PATIENCE * 1.5 and scene.on and scene.steps[0] != step:
		await physics_frame
		t += 1.0 / 72
	check(scene.on and scene.steps[0] == step, "%s: it begins (%.0f s)" % [ActionList.title(id), t])
	game.leave()


## She means it, or goes about her day, and you are free. Until her state or her trick says so.
func _check_free(id: String, way: String) -> void:
	const STATES := {"stomp": [Friend.State.STOMP], "grab": [Friend.State.GRAB], "stare": [Friend.State.HUNT, Friend.State.PRETEND], "meal": [Friend.State.MEAL], "vacuum": [Friend.State.VACUUM],
		"laundry": [Friend.State.LAUNDRY], "film": [Friend.State.SOFA], "bed": [Friend.State.BED], "snack": [Friend.State.SNACK], "kick": [Friend.State.KICK], "toes": [Friend.State.TOES, Friend.State.PINNING]}
	const TRICKS := {"search": "check", "sweep": "sweep", "startle": "startle", "ambush": "ambush", "double": "double back", "bait": "bait", "listen": "listen", "sock": "sock", "shoes": "shoes", "boot": "old boot", "console": "console",
		"phone": "phone", "scale": "scale", "arch": "arch", "asleep": "asleep", "ticklish": "ticklish",
		"wetfloor": "wetfloor", "flipflop": "flipflop", "pebble": "pebble", "file": "file", "splinter": "splinter", "plaster": "plaster", "cream": "cream", "dance": "dance", "roller": "roller", "drain": "drain", "footbath": "footbath", "radiator": "radiator", "bedend": "bedend",
		"carchase": "car", "carpick": "car", "cartipped": "car", "carplay": "car", "cartread": "car", "carkick": "car", "van": "car", "lurk": "lurk",
		"hum": "hum phone", "dumb": "play dumb", "let go": "let go", "follow": "follow", "leave": "false leave", "flour": "flour", "hour": "worst hour", "back": "other side", "wait": "wait out", "weak": "weak", "ponder": "ponder"}
	const STEPS := {"look": "look", "trample": "trample", "knot": "tied", "wear": "walk"}
	var what := id.trim_prefix("free ")
	game.rehearse(id, way)
	check(game.phase == game.Phase.PLAYING and game.testing and not pl.held and game.captivity == null, "%s: you are free" % ActionList.title(id, way))
	var t := 0.0
	var ok := false
	var seen := {}
	while t < PATIENCE and not ok and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
		if way == "away":
			ok = pl.driving != null and pl.driving.kind == "van"
		elif STATES.has(what):
			ok = fr.state in STATES[what] and (way == "" or what != "stare" or (fr.state == Friend.State.PRETEND) == (way == "pretend"))
		elif what == "feint":
			ok = fr._re_aim > 0.0
		elif way == "read":
			ok = fr.trick is Schemes.ReadFlour and fr._crouch_goal > 0.5
		elif what == "feet":
			ok = pl.rest.now is Pose.Calm and pl.rest.now.haunted()
		elif fr.trick != null and fr.trick.id == TRICKS[what]:
			seen[fr.trick.steps[0] if what in ["sock", "shoes"] and not fr.trick.steps.is_empty() else ""] = true
			match what:
				"sock": ok = seen.has(STEPS[way]) if way != "" else seen.has("look") or seen.has("trample") or seen.has("knot") or seen.has("wear")
				"shoes": ok = seen.has("look")
				"carchase", "carpick", "cartipped", "carplay", "cartread", "carkick", "van":
					ok = not fr.trick.steps.is_empty() and fr.trick.steps[0] == {"carchase": "chase", "carpick": "lift", "cartipped": "wait", "carplay": "roll", "cartread": "trample", "carkick": "kick", "van": "tilt"}[what]
				"lurk": ok = fr._path.is_empty() and fr._speed < 0.5
				"ambush", "hum", "leave", "hour", "wait", "weak": ok = fr.trick.waiting()
				"dumb", "back": ok = fr.trick._step == 2
				"flour": ok = fr.flour.on and fr.flour.cover >= 0.5
				"let go", "follow": ok = fr.trick.looked > 0.3
				"ponder": ok = fr.trick._left < 2.0
				"bait": ok = fr.trick._laid
				"double": ok = fr.trick._step == 2
				"startle": ok = fr.trick._step == "boo"
				"search", "sweep": ok = fr.trick._down > 0.0
				"phone", "scale", "arch", "asleep", "ticklish": ok = fr.trick._holds or what == "scale" and fr.trick.phase == "reads"
				"wetfloor", "flipflop", "pebble", "file", "splinter", "plaster", "cream", "roller", "drain", "footbath", "radiator", "bedend": ok = fr.trick._holds
				"dance": ok = fr.trick.phase == "dances"
				_: ok = fr.trick.get("_time") != null and fr.trick._time > 0.0 or fr.trick.get("_t") != null and fr.trick._t > 0.0 or what == "listen"
	check(ok, "%s: she does it (%.0f s, %s)" % [ActionList.title(id, way), t, CheatList.doing(game)])
	game.leave()


func _check_action(id: String, way: String) -> void:
	if id.begins_with("free "):
		await _check_free(id, way)
		return
	if id in ["insole", "false end"]:
		await _check_last(id, way)
		return
	if id.begins_with("nest "):
		await _check_at_home(id)
		return
	var name_ := ActionList.title(id, way)
	game.rehearse(id, way)
	var c: Captivity = game.captivity
	var in_hand := pl.held
	if id not in ["picked up", "end crush", "fetch"]:
		check(in_hand and pl.head().distance_to(fr.body.eye()) < 9.0 * Kitchen.K, "%s: you are in her hand" % name_)
		check(pl.facing().dot(((fr.body.ground - pl.head()) * Vector3(1, 0, 1)).normalized()) > 0.9, "%s: facing her" % name_)
	var was := pl.head()
	var worst := 0.0
	var where := ""
	var t := 0.0
	var began := -1.0
	var seen := {}
	while t < PATIENCE and (began < 0.0 or t < began + (30.0 if id == "fetch" else RUNS)) and not pl.health.dead and is_instance_valid(c):
		await physics_frame
		t += 1.0 / 72
		seen[c.act] = true
		seen[c.place] = true
		if c.housing.lids.part != "":
			seen["lid"] = true
		if c.housing._pull >= 0.0:
			seen["drawer"] = true
		if c._fate != "":
			seen["fate " + c._fate] = true
		var unseen: bool = (id in DARK or _hard(id)) and pl.fx.blackout > 0.95
		if pl.head().distance_to(was) > worst and not unseen:
			worst = pl.head().distance_to(was)
			where = "%s at %.1f s" % [c.act, t]
		was = pl.head()
		if began < 0.0 and _begun(c, id):
			began = t
	check(began >= 0.0, "%s: it begins (%.0f s)" % [name_, began])
	check(worst < (KICKED if id == "leash" and way == "ankle" else JUMP), "%s: you never jump (%.2f m, %s)" % [name_, worst, where])
	check(not is_instance_valid(c) or c._asked == "", "%s: she knows which variant" % name_)
	if way != "":
		check(_right_way(c, id, way, seen), "%s: and it is the one you chose" % name_)
	if id in WINDOW:
		check(seen.has("dollhouse"), "%s: in the dollhouse" % name_)


func _hard(id: String) -> bool:
	return id.begins_with("end ") and id.trim_prefix("end ") in Executions.HARD


## What comes after you lost: tests/ending_tests.gd plays these to the end.
func _check_last(id: String, way: String) -> void:
	var name_ := ActionList.title(id, way)
	game.rehearse(id, way)
	await wait(3.0)
	if id == "insole":
		check(game._enthralled != null and game._enthralled._only in [way, "on"] and game.phase == game.Phase.ENDING, "%s: it has you" % name_)
	else:
		check(game._false_end != null and pl.health.dead, "%s: you are dead, or so it seems" % name_)
	game.leave()
	check(game.phase == game.Phase.MENU and game._enthralled == null and game._false_end == null, "%s: and you can leave" % name_)


func _begun(c: Captivity, id: String) -> bool:
	if _hard(id):
		return c.finish != null and c.finish.steps[0] in ["taste", "dip"]
	if id == "last visit":
		return c.finish != null
	match id:
		"picked up", "carried": return pl.held and c.trip != null and c.trip.step == Trip.Step.WALK
		"underfoot": return c.trip.at_her_feet() and not pl.held
		"end crush": return c.finish.steps[0] == "foot"
		"end eat": return c.act == "taste"
		"end toy": return c.toy.on and c.act == "squeeze"
		"end toilet": return c.finish.steps[0] == "squish"
		"jar", "attic": return c.place == id
		"shoe": return c.place == "boot"
		"bedtime": return c.place == "sock"
	return c.act == id


func _right_way(c: Captivity, id: String, way: String, seen: Dictionary) -> bool:
	match id:
		"scrub", "lick": return c.posture == way or c.act == "visit" and c._last_posture == way
		"break", "eat limb": return (c.breaking.limb < BodyHealth.Part.L_LEG) == (way == "arm")
		"end toy": return pl.voice.mute == (way == "mute")
		"rag": return c.teasing.harsh == (way == "harsh")
		"crush": return c.trample.way == way
		"demo": return c.foot_play.way == way
		"needle": return c.ruining.way == way
		"nail", "ceiling": return c.under_sole.way == way
		"taste": return c.tasting.legs == (way == "legs") and seen.has("fate " + (way if way in ["swallowed", "finished"] else "spat"))
		"awake": return c.heavy._way == way
		"leash": return c.owning.tied_to == way
		"slop": return c.owning._meal == way
		"order": return true if c.act != "order" else c._order == way
		"fists": return ("treat" in c.punishments.contents) == (way == "treat")
		"fetch": return c.housing.drawer == float(way == "drawer") and seen.has("drawer") == (way == "drawer") and seen.has("lid") == (way == "above")
		"move": return c.housing._to == way
	return false
