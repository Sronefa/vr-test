extends SceneTree
## Takes the picture of every action for the ACTIONS page, into props/actions/, in the game:
##   xvfb-run -a godot --path . --fixed-fps 72 -s tools/action_pictures.gd [-- IDS]
## Without ids it takes those that are missing, and "2/4" the second quarter of them.
## With "try FOLDER IDS" it saves many moments from both cameras there instead, to pick
## from for SHOTS. Afterwards run godot --headless --import.

const SIZE := Vector2i(256, 192)
const PATIENCE := 110.0
const TRY_AT := [0.4, 1.5, 3.0, 5.0, 8.0, 12.0]
## For each action, or "id way", the seconds after it has begun and the camera: "you" is what
## you see, "mind" the same with your eyes closed, "out" stands beside you both, "low" does so near the floor. Then, for the last
## two, which way around her (degrees) and how close, if the usual won't do.
const SHOTS := {
	"free stare": [1.5, "her"], "free stare hunt": [4.0, "you"], "free stare pretend": [6.0, "her"], "free stomp": [0.8, "low"],
	"free grab": [1.5, "out"], "free search": [3.0, "out"], "free sweep": [0.7, "her"], "free startle": [0.7, "out"], "free feet": [5.6, "mind"], "free ambush": [1.5, "out"], "free double": [4.0, "her"],
	"free bait": [1.5, "out"], "free listen": [1.5, "her"], "free sock": [2.0, "out"], "free sock look": [3.0, "you"],
	"free sock trample": [5.0, "low"], "free sock knot": [1.5, "out"], "free sock wear": [3.0, "out"], "free shoes": [1.5, "out"],
	"free meal": [5.0, "her"], "free vacuum": [1.5, "her"], "free laundry": [3.0, "her"], "free film": [12.0, "her"],
	"free bed": [3.0, "her"], "free snack": [5.0, "her"], "free console": [1.5, "out"], "free boot": [3.0, "out"],
	"squeeze": [5.0, "hand"], "taste": [3.0, "you"], "taste head": [1.5, "you"], "taste legs": [3.0, "hand"],
	"taste swallowed": [12.0, "you"], "taste finished": [8.0, "you"], "smear": [5.0, "you"], "snot": [12.0, "you"],
	"stare": [5.0, "you"], "nurse": [9.0, "hand", 35.0, 0.45], "bell": [9.0, "hand", 35.0, 0.45], "collar": [9.0, "hand", 35.0, 0.45],
	"dress": [20.0, "hand", 35.0, 0.45],
	"crush": [8.0, "low"], "crush flat": [5.0, "low"], "crush spit": [8.0, "you"], "crush heel": [12.0, "low"],
	"hover": [3.0, "you"], "nudge": [5.0, "you"], "tease": [1.5, "you"], "rag": [3.0, "out"],
	"rag calm": [3.0, "you"], "rag harsh": [1.5, "you"], "wipe": [12.0, "you"], "scrub": [1.5, "out"],
	"scrub side": [1.5, "you"], "scrub other": [1.5, "you"], "scrub heels": [1.5, "you"], "scrub open": [1.5, "you"],
	"scrub over": [1.5, "you"], "lick": [1.5, "low"], "lick side": [1.5, "you"], "lick other": [1.5, "you"],
	"lick heels": [1.5, "you"], "lick open": [1.5, "you"], "lick over": [1.5, "you"], "leash": [5.0, "low"],
	"leash ankle": [1.5, "you"], "leash toe": [3.0, "you"],
	"music": [3.0, "low"], "redlight": [3.0, "you"], "ice": [5.0, "out", -35.0], "shaker": [5.0, "out", -35.0],
	"flypaper": [5.0, "low"], "jar": [1.5, "you"], "attic": [0.4, "out", -35.0], "shoe": [0.4, "you"],
	"bedtime": [0.4, "out"], "gift": [3.0, "you"], "spit": [1.5, "low"], "fetch": [2.0, "out"], "fetch shake": [0.5, "you"], "fetch drawer": [5.5, "you"], "fetch above": [11.0, "mind"],
	"housewarming": [5.0, "you"], "move": [5.0, "out"], "move bedroom": [12.0, "out"], "move living": [8.0, "out"],
	"nest warn": [3.0, "out"], "nest eye": [3.0, "nest"], "nest sock": [1.5, "nest"], "nest finger": [2.0, "nest"],
	"nest breath": [3.0, "nest"], "nest siege": [3.0, "nest"], "nest tape": [5.0, "nest"], "nest talk": [3.0, "out"],
	"picked up": [1.5, "you"], "carried": [5.0, "out"], "underfoot": [12.0, "you"], "end crush": [12.0, "you"],
	"end eat": [3.0, "you"], "end toilet": [12.0, "out"],
	"ceiling": [5.0, "you"], "book": [1.5, "out"], "toes": [12.0, "you"], "nail": [5.0, "low"], "nail hand": [8.0, "you"],
	"nail leg": [8.0, "you"], "nail neck": [5.0, "low"], "free phone": [8.0, "her"], "free phone roll": [5.0, "you"], "ceiling roll": [14.0, "you"], "free ticklish roll": [5.0, "low"], "free scale": [3.0, "low"],
	# The cars: the ones in the menu are frames of tools/her_shots.gd, which looks out of the window.
	"free carchase": [0.9, "you"], "free carpick": [2.4, "you"], "free cartipped": [2.0, "out"], "free carplay": [2.0, "low"], "free cartread": [0.3, "low"], "free carkick": [0.5, "low"],
	"free van": [3.6, "you"], "free van finger": [6.0, "low"], "free van swallowed": [2.0, "you"], "free van finished": [1.0, "her"], "free van spat": [3.8, "her"], "free van toilet": [2.8, "you"], "free van away": [0.5, "you"], "free lurk": [6.0, "her"],
	"free wetfloor": [5.0, "low"], "free flipflop": [6.0, "you"], "free pebble": [6.0, "you"], "free file": [6.0, "you"], "free splinter": [4.0, "out"], "free plaster": [6.0, "you"], "free cream": [1.0, "low"],
	"free dance": [8.0, "low"], "free roller": [4.0, "you"], "free drain": [1.0, "out"], "free footbath": [21.0, "you"], "free radiator": [3.0, "out"], "free bedend": [3.0, "you"],
	"free feint": [0.1, "low"], "free kick": [0.3, "low"], "free toes": [1.0, "low"], "free back": [4.0, "out"], "free wait": [1.5, "her"], "free ponder": [1.5, "low"],
	"free hum": [1.0, "her"], "free dumb": [0.2, "her"], "free let go": [1.0, "you"], "free follow": [0.5, "you"], "free leave": [1.0, "her"], "free flour": [1.0, "out"], "free flour read": [1.0, "out"], "free hour": [1.5, "out"], "free weak": [1.5, "her"],
	"break": [1.0, "low"], "break arm": [0.6, "you"], "break leg": [0.6, "you"], "eat limb": [0.4, "you"], "eat limb arm": [1.0, "hand", 35.0, 0.45], "eat limb leg": [1.0, "hand", 35.0, 0.45], "stuffed": [4.0, "you"], "tongue": [7.0, "you"],
	"ask": [4.0, "you"], "end toy": [5.0, "hand"], "end toy voice": [8.0, "you"], "end toy mute": [5.0, "hand"],
	"tooth": [12.0, "you"], "hotcold": [4.0, "you"], "needle": [30.0, "you"], "needle miss": [20.0, "you"], "needle touch": [63.0, "you"], "bud": [5.0, "you"], "glue": [7.0, "you"], "mask": [4.0, "you"], "five": [8.0, "you"],
	"savour": [17.0, "you"], "ear": [7.5, "you"], "blind": [13.0, "you"], "stuck": [33.0, "you"], "spun": [2.0, "you"], "tape": [25.0, "you"], "burnt": [2.5, "you"], "alone": [12.0, "you"],
	"cramp": [15.0, "you"], "workout": [4.0, "low"], "demo": [8.0, "low"],
	"awake": [29.0, "you"], "awake feet": [21.0, "you"], "dried on": [38.0, "you"], "sewn back": [14.0, "you"], "dinner": [8.0, "you"], "good day": [29.0, "you"],
	"last visit": [14.0, "you"], "false end": [8.0, "you"], "insole": [21.0, "you"], "insole teeth": [38.0, "you"], "insole arms": [3.0, "you"], "insole needle": [29.0, "you"],
	"insole try": [8.0, "you"], "insole day": [21.0, "you"], "insole rag": [14.0, "you"], "insole chew": [3.0, "you"], "insole stuffing": [27.0, "you"], "insole wash": [15.0, "you"],
	"insole clippers": [10.0, "you"], "insole polish": [15.0, "you"], "insole tongue": [3.0, "you"], "insole ribs": [10.0, "you"],
	"end grinder": [21.0, "you"], "end wrung": [29.0, "you"], "end bites": [8.0, "you"], "end toes": [38.0, "you"], "end heel": [14.0, "you"], "end throat": [37.0, "you"],
	"end tongue": [48.0, "you"], "end spat": [8.0, "you"], "end bucket": [29.0, "you"],
	"free arch": [5.0, "you"], "free asleep": [5.0, "her"], "free ticklish": [5.0, "her"],
}
const USUAL := [1.5, "you"]

var game: Node3D
var pl: Player
var fr: Friend
var cam := Camera3D.new()


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false  # drawing every frame would take ages
	_run()


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := ProjectSettings.globalize_path(ActionList.PICTURES)
	var trying := not args.is_empty() and args[0] == "try"
	if trying:
		folder = args[1] + "/"
		args = args.slice(2)
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = SIZE * 2
	var own := "".join(args).replace("/", "_").replace(" ", "")
	load("res://scripts/game.gd").SETTINGS = "user://pictures_settings_%s.cfg" % own
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://pictures_run_%s.cfg" % own
	await wait(0.3)
	pl = game.player
	fr = game.friend
	cam.fov = 50.0
	cam.far = 160.0 * Kitchen.K
	game.add_child(cam)
	var all := []
	for s: Dictionary in ActionList.SECTIONS:
		for a: Dictionary in s.actions:
			for w: Array in [[""]] + a.get("ways", []):
				all.append([a.id, w[0]])
	if not args.is_empty() and "/" in args[0]:
		var part := int(args[0].get_slice("/", 0)) - 1
		var parts := int(args[0].get_slice("/", 1))
		all = range(all.size()).filter(func(i: int) -> bool: return i % parts == part).map(func(i: int) -> Array: return all[i])
		args = []
	if not args.is_empty():
		all = all.filter(func(a: Array) -> bool: return a[0] in args)
	elif not trying:
		all = all.filter(func(a: Array) -> bool: return not FileAccess.file_exists(folder + _file(a[0], a[1])))
	for a: Array in all:
		await _picture(folder, a[0], a[1], trying)
	print("%d pictures" % all.size())
	quit()


static func _file(id: String, way: String) -> String:
	return (id if way == "" else id + "_" + way).replace(" ", "_") + ".jpg"


func _picture(folder: String, id: String, way: String, trying: bool) -> void:
	game.rehearse(id, way)
	pl.health.hp.fill(1000.0)
	var t := 0.0
	while t < PATIENCE and not _begun(id, way):
		await physics_frame
		t += 1.0 / 72
	if t >= PATIENCE:
		push_error("%s %s never began" % [id, way])
	var shot: Array = SHOTS.get(id + " " + way, SHOTS.get(id, USUAL))
	if not trying:
		await wait(shot[0])
		await _take(folder + _file(id, way), shot)
		return
	var last := 0.0
	for at: float in TRY_AT:
		await wait(at - last)
		last = at
		for camera: String in ["you", "out", "low", "her"]:
			await _take("%s%s.%04.1f.%s.jpg" % [folder, _file(id, way).get_basename(), at, camera], [at, camera])


func _take(file: String, shot: Array) -> void:
	paused = true
	game._hint.visible = false
	fr._bubble.visible = false
	var you: bool = shot[1] in ["you", "mind"]
	# What sits in front of your eyes is a dark ball from outside.
	var veils := [pl.fx, game.pause._fx] if you else [pl.fx, pl.goo, game.pause._fx]
	if shot[1] == "mind":
		veils = [game.pause._fx]  # with what is behind your eyelids
	var were := veils.map(func(v: Node3D) -> Vector3: return v.scale)
	for v: Node3D in veils:
		v.scale = Vector3.ONE * 0.0001
	if not you:
		game.pause._fold_head(true)
		_place(shot)
		cam.current = true
		game.kitchen.show_around(cam.global_position)
		pl.own.visible = shot[1] != "nest"  # you would stand in the way
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	image.save_jpg(file, 0.88)
	if not you:
		game.pause._fold_head(false)
		pl.own.visible = true
		pl.camera.current = true
	for i in veils.size():
		veils[i].scale = were[i]
	paused = false


## Beside the two of you, where no wall is in between.
func _place(shot: Array) -> void:
	var k := Kitchen.K
	if shot[1] == "nest":
		cam.look_at_from_position(Kitchen.HOME + Vector3(-1.9, 1.3, 0.4), Kitchen.HOME + Vector3(1.0, 0.75, 0))
		return
	var eye := fr.body.eye()
	var you := pl.middle()
	var ahead := fr._forward()
	var look: Vector3
	var far: float
	var up: float
	if shot[1] == "out":
		look = eye.lerp(you, 0.5 if eye.distance_to(you) < 25.0 * k else 0.4)
		far = maxf(13.0 * k, eye.distance_to(you) * 1.25)
		up = 0.15
	elif shot[1] == "hand":
		look = you + Vector3(0, 0.3, 0)
		far = 4.2 * k
		up = 0.25
	elif shot[1] == "her":
		look = eye - Vector3(0, 7.0 * k, 0)
		far = 24.0 * k
		up = 0.1
	else:
		look = you + Vector3(0, 2.2 * k, 0)
		far = 13.0 * k
		up = 0.22
	if shot.size() > 3:
		far *= shot[3]
	var space := game.get_world_3d().direct_space_state
	var best := 0.0
	for angle: float in ([shot[2]] if shot.size() > 2 else [35.0, -35.0, 65.0, -65.0, 95.0, -95.0, 0.0, 130.0, -130.0]):
		var way := (ahead.rotated(Vector3.UP, deg_to_rad(angle)) + Vector3(0, up, 0)).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(look, look + way * far, Layers.WORLD))
		var free: float = far if hit.is_empty() else look.distance_to(hit.position) - 0.6
		if free > best * 1.15:
			best = free
			cam.look_at_from_position(look + way * free, look)


## Whether what the picture should show is going on.
func _begun(id: String, way: String) -> bool:
	var trick := fr.trick
	match id:
		"free stare": return fr.state == Friend.State.NOTICED
		"free stomp": return fr.state == Friend.State.STOMP
		"free grab": return fr.state in [Friend.State.REACH, Friend.State.GRAB]
		"free search": return trick is Tricks.Check and trick._down > 0.0
		"free sweep": return trick is Sweep and trick._down > 0.8
		"free startle": return fr.body.lie > 0.9
		"free feet": return pl.rest.now is Pose.Calm and pl.rest.now.haunted()
		"free ambush": return trick is Tricks.Ambush and trick.waiting()
		"free double": return trick is Tricks.DoubleBack and trick._step == 2
		"free bait": return trick is Tricks.Bait and trick._down > 0.8
		"free listen": return trick is Tricks.Listen
		"free sock": return trick is SockTrick and not trick.steps.is_empty() and trick.steps[0] in ["look", "trample", "knot", "tied", "wear"]
		"free shoes": return trick is ShoeTrick and not trick.steps.is_empty() and trick.steps[0] in ["look", "turn"]
		"free meal": return fr.state == Friend.State.MEAL and fr._meal > 1.0
		"free vacuum": return fr.state == Friend.State.VACUUM and fr._lane > 1
		"free laundry": return fr.state == Friend.State.LAUNDRY and fr._path.is_empty()
		"free film": return fr.state == Friend.State.SOFA and fr.body.sit > 0.9
		"free bed": return fr.in_bed()
		"free snack": return fr.state == Friend.State.SNACK and fr._meal > 0.0
		"free console": return trick is ConsoleTrick and trick._time > 0.0
		"free phone", "free arch": return trick is SoleTricks.OnYou and trick.phase in ["stands", "rocks"]
		"free wetfloor", "free flipflop", "free pebble", "free file", "free plaster": return trick is SoleTricks.OnYou and trick._holds
		"free splinter": return trick is SoleTricks.OnYou and trick.phase == "needles"
		"free cream": return trick is SoleTricks.OnYou and trick.phase == "walks"
		"free dance": return trick is SoleTricks.OnYou and trick.phase == "dances"
		"free roller": return trick is SoleTricks.OnYou and trick.phase == "rolls"
		"free drain": return trick is SoleTricks.OnYou and trick.phase == "washes"
		"free footbath": return trick is SoleTricks.OnYou and trick.phase == "bathes"
		"free radiator": return trick is SoleTricks.OnYou and trick.phase == "sits"
		"free bedend": return trick is SoleTricks.OnYou and trick.phase == "night"
		"free scale": return trick is SoleTricks.OnYou and trick.phase == "reads"
		"free asleep": return trick is SoleTricks.OnYou and trick.phase == "sleeps"
		"free ticklish": return trick is SoleTricks.OnYou and trick.phase == "tickles"
		"free carchase": return trick is CarTrick and trick.steps[0] == "chase"
		"free carpick": return trick is CarTrick and trick.steps[0] == "look"
		"free cartipped": return trick is CarTrick and trick.steps[0] == "wait"
		"free carplay": return trick is CarTrick and trick.steps[0] == "roll"
		"free cartread": return game.cars.one("city").crushed > 0
		"free carkick": return trick is CarTrick and trick.steps[0] == "kick" and trick._foot >= 0
		"free lurk": return trick is Lurk
		"free feint": return fr._re_aim > 0.0
		"free kick": return fr.state == Friend.State.KICK
		"free toes": return fr.state == Friend.State.PINNING
		"free hum", "free leave", "free hour", "free wait", "free weak": return trick is Tricks.Ambush and trick.waiting()
		"free back": return trick is Schemes.OtherSide and trick._step == 2
		"free dumb": return trick is Schemes.PlayDumb and trick._step == 2
		"free let go", "free follow": return trick is Schemes.Stalk
		"free flour": return trick is Schemes.ReadFlour and fr._crouch_goal > 0.5 if way == "read" else fr.flour.on and fr.flour.cover > 0.4
		"free ponder": return trick is Schemes.Ponder
		"end toy": return game.captivity.act == "squeeze"
		"free van":
			if way == "away":
				return pl.driving != null
			return trick is CarTrick and trick.steps[0] == {"": "peek", "finger": "poke", "toilet": "bowl", "swallowed": "pour"}.get(way, "lips")
		"free boot": return trick is Heists.OldBoot and trick._t > 0.0
	if id == "insole":
		return game._enthralled != null and (way in ["", "day"] or game._enthralled._now == ("into it" if way == "try" else way))
	if id == "false end":
		if game.phase == game.Phase.CARD:
			game.start_false_end()
		return game.nest.scene.on and game.nest.scene.steps[0] == "poke"
	if id.begins_with("nest "):
		var step: String = {"warn": "wonder", "sock": "guard", "finger": "feel", "breath": "breathe", "tape": "shut"}.get(id.trim_prefix("nest "), id.trim_prefix("nest "))
		return game.nest.scene.on and game.nest.scene.steps[0] == step
	var c: Captivity = game.captivity
	if c == null:
		return false
	if id.begins_with("end ") and id.trim_prefix("end ") in Executions.HARD:
		return c.finish != null
	match id:
		"picked up", "carried": return pl.held and c.trip != null and c.trip.step == Trip.Step.WALK
		"break": return c.breaking._now_in == ("weighs" if way == "" else "grinds")
		"eat limb": return c.breaking._now_in == ("lays" if way == "" else "weighs")
		"underfoot": return c.trip.at_her_feet() and not pl.held
		"end crush": return c.finish.steps[0] == "foot"
		"end eat": return c.act == "taste"
		"end toilet": return c.finish.steps[0] == "squish"
		"jar", "attic": return c.place == id
		"fetch": return c.housing._pull >= 0.0 or not c.housing._slide.is_empty() or c.act == "visit"
		"shoe": return c.place == "boot"
		"bedtime": return c.place == "sock"
	return c.act == id
