class_name Captivity
extends Node3D
## Being kept. She leaves you alone, comes back, and does something with you. What she
## does depends on two things she never tells you: how bored she is and how angry.
## Always obeying bores her. Resisting makes her angry. Everywhere but in the jar there is a
## loose spot, which is the way out if you work on it while she is gone.

enum Mood { FINE, BORED, ANGRY, OBSESSED }
const KIND := ["gift", "nurse", "music", "move"]  # what she doesn't do any more once it is hopeless
const LAST_ONE := 0.12
const ACTS := {
	Mood.FINE: ["order", "gift", "scrub", "order", "bell", "dress", "nurse", "music", "redlight", "simon", "fists", "tease", "spit", "move", "workout", "ear"],
	Mood.BORED: ["squeeze", "taste", "tease", "tease", "slop", "smear", "snot", "dress", "leash", "music", "redlight", "simon", "stare", "fists", "spit", "move", "book", "toes", "cramp", "workout", "demo", "needle", "bud", "spun", "stuck", "tooth", "ear", "hotcold"],
	Mood.ANGRY: ["tease", "slop", "crush", "jar", "lick", "shoe", "wipe", "snot", "collar", "leash", "ice", "shaker", "flypaper", "attic", "attic", "ceiling", "toes", "nail", "demo", "alone", "needle", "bud", "tape", "burnt", "blind", "savour", "five"],
	Mood.OBSESSED: ["stare", "stare", "squeeze", "taste", "collar", "leash", "shoe", "book", "toes", "ceiling", "nail", "bell", "tease", "smear", "alone", "tape", "mask", "blind", "ear", "stuck", "tooth", "savour", "burnt", "hotcold"],
}
## These stay special: so often does one of them even come to her mind when it could.
const RARE := {"hotcold": 0.12, "savour": 0.2, "five": 0.15, "burnt": 0.3, "tooth": 0.3, "ear": 0.3, "blind": 0.35, "mask": 0.35, "stuck": 0.35, "spun": 0.35, "needle": 0.5, "bud": 0.5, "tape": 0.5, "alone": 0.5}
## What she has more of a mind to, by what she takes you for. She only knows what she has seen.
const FITS := {
	"brave": ["crush", "fists", "ceiling", "nail", "ice", "shaker", "flypaper", "squeeze", "demo", "needle", "blind", "spun"],
	"scared": ["alone", "tape", "ear", "tease", "stare", "taste", "smear", "toes", "book", "lick"],
	"obedient": ["scrub", "redlight", "simon", "music", "workout", "order", "lick", "slop"],
}
## You obeyed yesterday. Then today it is the next thing, and that is harder.
const HARDER := {"order": "redlight", "redlight": "simon", "simon": "workout", "music": "redlight", "scrub": "lick", "lick": "toes", "gift": "slop", "stare": "tease",
	"bell": "collar", "collar": "leash", "dress": "music", "workout": "book", "slop": "lick"}
const TIES := ["bell", "collar", "leash", "nail", "attic"]  # for someone who works on the bars
const REVENGE := ["crush", "nail", "ice", "shaker", "ceiling", "flypaper", "needle", "burnt", "savour", "five"]
const BARS := [0.84, -0.84, 0.28, -0.28]  # where the loose one is. She mends the one you got out by
const TEASE_EVERY := 4  # visits at most between two times she shows you her feet
const FEED_EVERY := 3  # visits at most without food, once you need it
const STEP_BACK := 9.0  # layout units
## When it starts, in her words. Each act has its own warning.
const WARNING := {
	"order": ["Let's see what you've learned.", "Show me a trick~"],
	"ask": ["Something has been on my mind.", "Let's talk. Well. I talk, you point."],
	"gift": ["Look what I brought you.", "You were good. Open up~"],
	"scrub": ["I've been barefoot for days. Guess who cleans them?", "Time to earn your crumbs."],
	"lick": ["No sponge this time. Use your tongue.", "You were slow. So now you lick it off."],
	"squeeze": ["I'm bored. Come here.", "How much can you take, I wonder?"],
	"taste": ["You know what? You look a little like candy.", "I wonder what you taste like..."],
	"tease": ["Look at them. I know you want to.", "You always stare at my feet."],
	"jar": ["Into the jar. With my dirtiest sock.", "You'll miss the dollhouse in there."],
	"shoe": ["You like small spaces, don't you?", "You sleep in my boot from now on."],
	"bedtime": ["Bedtime. In you go.", "My sock is still warm. Sleep tight~"],
}
const ALONE := Vector2(35.0, 70.0)  # seconds between visits
const FOUND_ACTS := ["squeeze", "taste", "smear", "snot", "wipe", "crush"]
const QUIET := ["It got so quiet up there. Did my socks knock you out?", "Passed out in my dirty laundry. Pathetic. And adorable."]
const UP_THERE := ["The roof comes off, silly. Did you forget? No more hatch for you.", "Digging in my socks? Out you come. The hatch stays shut now."]
const FEAR := 0.4  # while she is busy with you
const EXPLORE := 2.0  # the dollhouse is worth a look around, so there she stays away this much longer
const ANSWER := Vector2(15.0, 22.0)  # seconds until she is there when you ring for her
const CALLED := ["You rang? How sweet~", "Did my little one call me?", "At your service~ No. You're at mine."]
const EVENING := 0.8  # share of the day after which you sleep in her sock
const PRY := 14.0  # metres of pulling to break the loose spot
const EXIT := Vector3(24.5, 0, 39.0)  # in the hallway, layout units: where she goes when she leaves you
const PACE := 8.0
const SPOTS := 8  # patches of dirt within reach on her sole
## How she holds her feet while you clean them: one on its side, that one or the other, both
## upright on their heels, both fallen open, or one with its toes up like a roof over you.
const POSTURES := ["side", "other", "heels", "open", "over"]
const ROOF := 1.88  # metres of room under the ball of her foot, when it is over you
## Her foot, in layout units, on the clear floor beside wherever the dollhouse stands.
static var LAY: Vector3:
	get: return Kitchen.HOUSE_SPOTS[Kitchen.house_at].lay

static var hurry := false  # for tests: she is everywhere at once

var owning: Owning
var games: Games
var punishments: Punishments
var tasting: Tasting
var teasing: Teasing
var trample: Trample
var housing: Housing
var filth: Filth
var ruining: Ruining
var savour: Savour
var foot_senses: FootSenses
var under_sole: UnderSole
var foot_play: FootPlay
var pastimes: Pastimes
var heavy: Heavy
var trip: Trip  # while she carries you here, before any of the rest
var visit: Visit  # while she takes you out of your place and back
var finish: Finish  # when there is nothing left of you to keep
var pinching := 1.0  # how tight her fingers are
var next := ""  # what a lost game has earned you
var queue: Array = []  # and these, one after the other
var evening := false  # when she takes all five of them
var forfeit := ""  # the same, but she doesn't wait: it comes before you are put back
var peace := 1.0  # how much longer than usual she stays away
var boredom: float:  # the same feelings that she hunts you with
	get: return _f.moods.boredom
	set(v): _f.moods.boredom = v
var anger: float:
	get: return _f.moods.anger
	set(v): _f.moods.anger = v
var breaking: Breaking
var toy: Toy  # what is left of you, once she has had all four
var why := ""  # she chose this, in a few words, for the cheat menu
var let_slip := false  # she has loosened it herself, and will come after you
var _broke := false  # one of your limbs, since she caught you
var _judged := 0.0
var _seen := {}  # what you did in the last moments
var _was_far := 0.0
var learned := false  # she has seen what the smell does to you
var place := "dollhouse"
var act := ""  # empty while she is away
var last_act := ""
var time := 0.0  # in this act, or alone
var rung := false  # you have called her with the bell
var alone_for := 50.0
var loose := 0.0  # 0 to 1, how far the way out has come
var free := false  # out of there: the round goes on
var quiet := false  # you passed out in the attic, and she noticed
var _rubs := 0.0  # seconds until you hear yourself scrub again
var washed: Array[Vector4] = []  # clean patches on her sole: world position and size
var spots: Array[Dictionary] = []

var _asked := ""
var _game: Node3D
var _p: Player
var _f: Friend
var _loft: Loft
var _other_loose := 0.0  # of the floor you are not on
var _walls: Array[StaticBody3D] = []
var _jar: Jar
var _weak: MeshInstance3D
var _order := ""
var _done := 0.0  # seconds of obeying
var _struggle := 0.0
var _hand := Vector3.ZERO
var _fate := ""
var _marks: Array[Node3D] = []
var _coming := false  # her steps are coming back
var _gone := false
var _on_you := false  # her foot has come over from where it stood
var _tip := 0.0  # how far the foot has rolled over onto its side
var _upright := false
var posture := ""  # one of POSTURES while you clean, or "" for how she sits otherwise
var _last_posture := ""
var _foot := 1  # the one you clean, if it is only one
var _stepped := 0.0  # how far she has backed away from the counter with you
var _stare := 0.0  # how long her feet have held your eyes
var _last_tease := ""
var _since := {tease = 2, food = 0}  # visits since the last one
var _reek := 0.6  # how bad it is in there this time


func _init(game: Node3D) -> void:
	_game = game
	_p = game.player
	_f = game.friend
	_loft = game.kitchen.dollhouse.loft
	owning = Owning.new(self, game)
	games = Games.new(self, game)
	punishments = Punishments.new(self, game)
	tasting = Tasting.new(self, game)
	teasing = Teasing.new(self, game)
	trample = Trample.new(self, game)
	_f.body.spares = _p.camera
	housing = Housing.new(self, game)
	filth = Filth.new(self, game)
	under_sole = UnderSole.new(self, game)
	foot_play = FootPlay.new(self, game)
	pastimes = Pastimes.new(self, game)
	ruining = Ruining.new(self, game)
	savour = Savour.new(self, game)
	foot_senses = FootSenses.new(self, game)
	breaking = Breaking.new(self, game)
	toy = Toy.new(self, game)
	heavy = Heavy.new(self, game)
	if _p.health.limbs() == 0:
		toy.begin()


## She has you. `woke`: you passed out, and come to in her hand.
func begin(woke := false) -> void:
	_f.knows = true
	place = "hand"
	act = "trip"
	trip = Trip.new(self, _game)
	trip.begin(woke)


## You couldn't get up again, and she is not going to nurse you.
func finish_off(how: String, held := false) -> void:
	_f.knows = true
	place = "hand"
	act = "finish"
	finish = Executions.new(self, _game) if how in Executions.HARD else Finish.new(self, _game)
	finish.begin(how, held)


## You fell out of your van. `how` is "toilet", or what her mouth does with you: "swallowed",
## "finished" or "spat". Only the last of them leaves her something to keep.
func poured_out(how: String) -> void:
	_f.knows = true
	place = "hand"
	if how == "spat":
		act = "trip"
		trip = Trip.new(self, _game)
		trip.begin(false)
		trip.stop_for("taste")
	else:
		act = "finish"
		finish = Finish.new(self, _game)
		finish.go_on("drop" if how == "toilet" else "taste", how)
	if how != "toilet":
		tasting.go_on(how)


## Chosen from the ActionList: at once, with whatever it needs made true first. `way` is one
## of its variants.
func rehearse(what: String, way := "") -> void:
	const LYING := 11.0  # layout units from you to her when you start on the floor
	_f.knows = true
	_f.dirt = 0.7
	_asked = way
	last_act = what
	var on_floor := LAY * Kitchen.K + Vector3(0, 0.05, 0)
	match what:
		"picked up", "end crush":
			_p.put(on_floor, -PI / 2.0)
			_f.stage(LAY * Kitchen.K - Vector3(LYING, 0, 0) * Kitchen.K, on_floor, 0.0)
			if what == "picked up":
				begin()
			else:
				finish_off("crush")
		"carried", "underfoot":
			_p.put(on_floor, -PI / 2.0)
			begin(true)
			if what == "underfoot":
				trip.stop_for("underfoot")
		"end eat", "end toilet", "end grinder", "end wrung", "end bites", "end toes", "end heel", "end throat", "end tongue", "end spat", "end bucket":
			var pose: Dictionary = _game.window_pose()
			_f.stage(pose.at, _game.kitchen.dollhouse.position, 0.0)
			finish_off(what.trim_prefix("end "), true)
		"fetch":
			go_to("dollhouse")
			_let_go()
			var how := asked_for()
			# Only the kitchen and the bathroom come out like a drawer.
			_p.put(_game.kitchen.dollhouse.way_back("kitchen" if how == "drawer" else "living")[0], PI)
			_at_the_window()
			if how != "":
				housing.above = float(how == "above")
				housing.drawer = float(how == "drawer")
			start("order")
		"end toy":
			for limb in range(BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG + 1):
				_p.health.lose(limb, "her teeth")
				_p.health.bandage(limb)
			toy.begin()
			if asked_for() == "mute":
				toy.days = Toy.TONGUE_AFTER
				toy.warned = Toy.HUSH.size()
				_p.voice.mute = true
			_rehearse_visit("squeeze")
		_:
			_rehearse_visit(what)


func _rehearse_visit(what: String) -> void:
	var part := _part(what)
	if part != null:
		part.prepare(what)
	_f.say(lines_for(what).pick_random(), 4.0)
	act = "visit"
	visit = Visit.new(self, _game)
	visit.begin_held(what)


## The variant that was chosen for the act that begins now, once. "" is up to her.
func asked_for() -> String:
	var way := _asked
	_asked = ""
	return way


## She found you in one of her socks and tied it shut. There you stay for now.
func tied() -> void:
	_f.knows = true
	_f.enabled = false
	_f.pin = null
	_f._path.clear()
	_f._set_state(Friend.State.IDLE)
	_p.prone_dir = -_game.kitchen.smells.sock.way()
	settle("sock")
	_leave()


## In the place she keeps you, awake and free to move.
func settle_in() -> void:
	settle("dollhouse")
	act = "trip"
	_at_the_window()


## You are there already: the walls close around you.
func settle(where: String) -> void:
	build(where)
	place = where
	loose = 0.0
	_reek = randf_range(0.35, 0.75)
	_wall_in(where)
	_slip()
	_let_go()
	if where in ["dollhouse", "jar", "attic"]:
		_p._recentre()
	else:
		_p._set_prone(true, _p.prone_dir)


func trip_over() -> void:
	trip = null
	act = ""
	_leave()
	_game.hint("She leaves you alone for now.\nOne of the bars is loose.", 6.0)


## Which of these runs this act, or null if it is one of the old ones.
func _part(what: String) -> Owning:
	for p: Owning in [tasting, teasing, trample, owning, games, punishments, housing, filth, under_sole, foot_play, foot_senses, ruining, savour, breaking, toy, heavy]:
		if what in p.acts():
			return p
	return null


func _exit_tree() -> void:
	_game.kitchen.smells.sock.knot = 0.0
	_p.fx.set_layer("tease", 0.0)
	if trip != null:
		trip.clear()
	if finish != null:
		finish.clear()
	if visit != null:
		visit.clear()
	for p: Owning in [tasting, teasing, trample, owning, games, punishments, under_sole, foot_play, foot_senses, ruining, savour, breaking, toy, heavy]:
		p.clear()
	housing.leave()
	filth.leave()
	pastimes.leave()
	_f.body.foot_lay = [null, null]
	if _f.body.rig != null:
		_f.body.rig.wash([])


# --- Places ---------------------------------------------------------------

func go_to(where: String) -> void:
	build(where)
	place = where
	loose = 0.0
	_reek = randf_range(0.35, 0.75)
	match where:
		"dollhouse":
			_p.put(Kitchen.DOLLHOUSE + Vector3(0, 0.05, -0.8), PI)
		"jar":
			_p.put(Kitchen.DOLLHOUSE + Vector3(0, 0.05, 0), PI)
		"attic":
			_p.put(Kitchen.DOLLHOUSE + Visit.LANDING + Vector3(0, Dollhouse.ATTIC + 0.05, 0), PI)
		_:
			# The sock and the boot lie where they are, with the opening tied shut.
			var line: PackedVector3Array = _game.kitchen.smells.line(where)
			var way := ((line[1] - line[0]) * Vector3(1, 0, 1)).normalized()
			_p.put(_game.kitchen.smells.bed(where), atan2(way.x, way.z))
			_p._set_prone(true, -way)
	_wall_in(where)
	_slip()


## What stands on the counter: the dollhouse, or the jar in its place with the house behind it.
func build(where: String) -> void:
	_clear_walls()
	_game.kitchen.push_aside(where == "jar")
	_game.kitchen.spare_jar.away(where == "jar")
	if _jar != null:
		_jar.queue_free()
		_jar = null
	if where == "jar":
		_build_jar()


func _wall_in(where: String) -> void:
	_clear_walls()
	if where == "jar":
		_game.hint("The glass is as thick as your arm.\nYou get out when she wants you out.", 6.0)
	elif where != "dollhouse":
		_game.hint({"sock": "She tied the sock shut with a thread.",
			"boot": "The boot is laced shut.", "attic": "A board under the roof is loose.\nThere is some air at the knot hole."}[where] + "\nGrab it and pull while she is gone.", 6.0)
	match where:
		"dollhouse":
			_both_floors()
			_loft.bolt(_loft.shut_for > 0)
		"attic":
			_both_floors()
			_loft.bolt(true)
		"jar":
			for t in Jar.walls():
				var wall := _wall(Kitchen.DOLLHOUSE + t.origin, Vector3(1.2, Jar.TALL, 0.4))
				wall.basis = t.basis
			_wall(Kitchen.DOLLHOUSE + Vector3(0, Jar.TALL + 0.15, 0), Vector3(3.6, 0.3, 3.6))  # the lid
			if _jar != null:
				_jar.lid.visible = true
		_:
			var line: PackedVector3Array = _game.kitchen.smells.line(where)
			var way := ((line[1] - line[0]) * Vector3(1, 0, 1)).normalized()
			_wall(line[0] + Vector3(0, 1.0, 0) + way * 0.6, Vector3(0.3, 8.0 * Kitchen.K, 4.0 * Kitchen.K)).rotation.y = atan2(-way.z, way.x)
			if where == "sock":
				_game.kitchen.smells.sock.knot = 1.0
			_weak_spot(line[0] * Vector3(1, 0, 1) + Vector3(0, 0.7, 0) + way * 0.9, Vector3(0.1, 0.4, 0.12), Color("e0405a"))


## The hatch may be open, so you can bump into both of them.
func _both_floors() -> void:
	_game.kitchen.dollhouse.wall_in(self)
	_game.kitchen.dollhouse.wall_in_attic(self)
	_game.kitchen.dollhouse.workshop.wall_in(self)
	_loose_part()


func _loose_part() -> void:
	if place == "attic":
		_weak_spot(Kitchen.DOLLHOUSE + Vector3(0.25, Dollhouse.ATTIC + 1.0, 1.28), Vector3(0.7, 0.16, 0.06), Color("6a5342"))
	else:
		_weak_spot(Kitchen.DOLLHOUSE + Vector3(BARS[int(_f.moods.ways.get("dollhouse", 0)) % BARS.size()], 1.35, 2.15), Vector3(0.09, 0.5, 0.09), Color("8a93a6"))


## She wants to know where you live, and she could simply follow you there.
func _slip() -> void:
	let_slip = place == "dollhouse" and not toy.on and _f.clever() and _f.moods.escapes >= 2 and not _game.nest.found and randf() < 0.35
	if let_slip:
		loose = 0.55


## Up or down the rope by yourself.
func _change_floor() -> void:
	if act != "" or place not in ["dollhouse", "attic"] or _loft.bolted:
		return
	var up: bool = _game.kitchen.dollhouse.room_at(_p.global_position) == "attic"
	if up == (place == "attic"):
		return
	place = "attic" if up else "dollhouse"
	var before := loose
	loose = _other_loose
	_other_loose = before
	_weak.queue_free()
	_loose_part()


## You lie up there and don't move. She lifts the roof off, and you come to in her hand.
func found_out() -> void:
	if not hurry:
		_f.away = false
		_f.visible = true
		_game.stage_at_window()
	quiet = true
	_p.active = true
	start(FOUND_ACTS.filter(func(a: String) -> bool: return _possible(a)).pick_random())


## You went up by yourself, and she sees it.
func _caught_up_there() -> void:
	if place != "attic":
		_loft.shut_for = maxi(0, _loft.shut_for - 1)
		return
	if _loft.bolted:
		return
	_loft.settle()
	pastimes.console.bury()
	_game.kitchen.dollhouse.workshop.bury(_game.kitchen.dollhouse)
	_loft.shut_for = 1
	anger = minf(1.0, anger + 0.2)


func _room(centre: Vector3, half: Vector2, height: float) -> void:
	for s: float in [-1.0, 1.0]:
		_wall(centre + Vector3(s * (half.x + 0.15), height / 2.0, 0), Vector3(0.3, height, half.y * 2.0 + 0.6))
		_wall(centre + Vector3(0, height / 2.0, s * (half.y + 0.15)), Vector3(half.x * 2.0 + 0.6, height, 0.3))


func _wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD | Layers.HOUSE
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	add_child(body)
	_walls.append(body)
	return body


func _clear_walls() -> void:
	_game.kitchen.smells.sock.knot = 0.0
	for w in _walls:
		w.free()
	_walls.clear()
	if _weak != null:
		_weak.queue_free()
		_weak = null


func _weak_spot(pos: Vector3, size: Vector3, color: Color) -> void:
	_weak = Toon.box(size, Toon.mat(color, 0.012))
	_weak.position = pos
	add_child(_weak)


func _build_jar() -> void:
	_jar = Jar.new(_game)
	_jar.position = Kitchen.DOLLHOUSE
	add_child(_jar)


## How strongly it smells where she keeps you. The rest of the room is far away.
func smell(pos: Vector3) -> Dictionary:
	if act in ["tease", "hover"] and not _p.mind.broken:
		# It is your eyes she is after: while you look away, the smell alone doesn't wear you down.
		return {strength = minf(_f.foot_smell(pos), Mind.SAFE), from = _f.nearest_foot(pos)}
	if act in UnderSole.LIST + FootPlay.PLAY + FootSenses.THESE + ["break", "tape"]:
		return {strength = minf(_f.foot_smell(pos), lerpf(0.42, 0.95, _f.sniffed)), from = Vector3.INF}
	if act in ["scrub", "lick"]:
		# A long job right in front of it, so it takes its time. And even a broken mind may walk from her heel to her toes.
		return {strength = minf(_f.foot_smell(pos), 0.6), from = Vector3.INF}
	if act in ["tease", "wipe", "hover", "nudge", "rag", "savour"] or act == "leash" and owning.tied_to == "toe":
		return {strength = _f.foot_smell(pos), from = _f.nearest_foot(pos)}
	if place == "jar":
		return {strength = _reek, from = Kitchen.DOLLHOUSE}
	if place == "attic":
		# Her insoles lie at one end. At the other there is a hole to breathe through.
		var far := clampf((pos.x - Kitchen.DOLLHOUSE.x + 1.5) / 4.2, 0.0, 1.0)
		var insole := {strength = lerpf(minf(1.0, _reek + 0.3), 0.1, far), from = Kitchen.DOLLHOUSE + Vector3(-2.3, Dollhouse.ATTIC, 0)}
		var heap := _loft.smell(pos)
		return heap if heap.strength > insole.strength else insole
	if trip != null and trip.at_her_feet():
		return {strength = _f.foot_smell(pos), from = _f.nearest_foot(pos)}
	if place == "dollhouse" and _game.kitchen.dollhouse.no_bed:
		var sock := Kitchen.DOLLHOUSE + Vector3(-2.45, 0.4, 0.8)
		var strong := lerpf(0.75, 0.0, clampf((pos.distance_to(sock) - 0.9) / 2.6, 0.0, 1.0))
		var other := filth.smell(pos)
		return other if other.strength > strong else {strength = strong, from = sock}
	if place == "dollhouse":
		var here := filth.smell(pos)
		for other: Dictionary in [_loft.smell(pos), _game.kitchen.dollhouse.workshop.smell(pos)]:
			if other.strength > here.strength:
				here = other
		return here
	if place in ["dollhouse", "hand"]:
		return {strength = 0.0, from = Vector3.INF}
	var here: Dictionary = _game.kitchen.smells.at(pos)
	here.strength *= _reek
	return here


# --- Time -----------------------------------------------------------------

func tick(dt: float) -> void:
	time += dt
	housing.tick(dt)
	filth.tick(dt)
	pastimes.tick(dt)
	_change_floor()
	_loft.tick(self, _game, dt)
	if _jar != null:
		_jar.tick(_p, dt)
	_game.kitchen.dollhouse.workshop.tick(self, _game, dt)
	toy.live(dt)
	if act == "":
		_alone(dt)
		return
	_judge_you(dt)
	var struggle := clampf(_p.hand_speed() / 2.5, 0.0, 1.0)
	_struggle = lerpf(_struggle, struggle, minf(1.0, dt * 2.0))
	if finish == null:
		(_part(act) if _part(act) != null else owning).mock(dt)
	if finish != null:
		finish.run(dt)
	elif trip != null:
		trip.run(dt)
	elif visit != null:
		var now := visit  # it can end while it runs
		now.run(dt)
	elif housing.fence != null:
		time -= dt  # what she was doing waits
		housing.fence.run(dt)
	else:
		perform(act, dt)
	if _p.held or visit != null or housing.fence != null:
		_p.skin_near(maxf(0.0, _f.body.eye_room(_p.eyes())))


func perform(what: String, dt: float) -> void:
	match what:
		"order": _run_order(dt)
		"ask": _run_ask(dt)
		"gift": _run_gift()
		"scrub", "lick": _run_cleaning(dt)
		"squeeze": _run_squeeze(dt)
		"tease": _run_tease(dt)
		"jar", "shoe": _run_move()
		_: _part(what).run(what, dt)


## How much she frightens you now, 0 to 1. While she is gone you can calm down.
func dread() -> float:
	if act != "":
		return FEAR
	return FEAR * 0.7 if _coming else 0.0


func _alone(dt: float) -> void:
	if not _gone:
		if hurry and time > 4.0 or _walk_off(dt):
			_vanish()
		return
	if not toy.on:
		_pry(dt)
	if free:
		return
	if hurry:
		if time >= alone_for:
			start(choose())
		return
	if time >= alone_for - 11.0:
		if _come_back(dt) and time >= alone_for:
			start(choose())


## Out of the room on her own feet. True once the hallway door has hidden her.
func _walk_off(dt: float) -> bool:
	InHand.swing_doors(_game, dt)
	if time < 2.0:
		return false
	if time - dt < 2.0:
		_f.rise()
		_f._path = _way_to(EXIT * Kitchen.K)
	_f.body.look_at_point = _f.body.ground + _f._forward() * 30.0 * Kitchen.K + Vector3(0, 24.0 * Kitchen.K, 0)
	_f._walk(dt, PACE * Kitchen.K)
	return _f._path.is_empty() and time > 3.0 or time > 25.0


func _way_to(to: Vector3) -> PackedVector3Array:
	var out: PackedVector3Array = _game.kitchen.path(_f.body.ground, to)
	out.append(to * Vector3(1, 0, 1))
	return out


## Her steps come back, and then she does. True once she stands where she wants to be.
func _come_back(dt: float) -> bool:
	InHand.swing_doors(_game, dt)
	var pose: Dictionary = _game.window_pose()
	if not _coming:
		_coming = true
		_f.stage(EXIT * Kitchen.K, pose.at, 0.0)
		if place in ["dollhouse", "jar", "attic"]:
			_f._path = _way_to(pose.at)
		else:
			_f._path = _way_to(_near_place())
	_f._grace = 1.0
	_f._walk(dt, PACE * Kitchen.K)
	if not _f._path.is_empty():
		_f.body.look_at_point = _f.body.ground + _f._forward() * 30.0 * Kitchen.K + Vector3(0, 20.0 * Kitchen.K, 0)
		return time > alone_for + 20.0
	if place not in ["dollhouse", "jar", "attic"]:
		var to := _p.global_position
		_f._face(to, dt)
		_f.body.look_at_point = to
		return _f._facing(to)
	_f.body.yaw = rotate_toward(_f.body.yaw, 0.0, dt * 2.0)
	_f.body.ground = _f.body.ground.lerp(pose.at, minf(1.0, dt * 3.0))
	_f._crouch_goal = pose.crouch
	_f.body.look_at_point = pose.look
	return absf(_f.body.crouch - pose.crouch) < 0.02 and absf(angle_difference(_f.body.yaw, 0.0)) < 0.05


## Where she can reach the opening of the sock or the boot from.
func _near_place() -> Vector3:
	var line: PackedVector3Array = _game.kitchen.smells.line(place)
	var way := ((line[1] - line[0]) * Vector3(1, 0, 1)).normalized()
	return Visit.new(self, _game)._beside(line[0] * Vector3(1, 0, 1) - way * 1.3)


## Work on the loose spot: hold on to it and pull. She hears it if you are wild.
func _pry(dt: float) -> void:
	if _weak == null:
		return
	for h in _p.hands:
		if not h.gripping or h.item != null or h.global_position.distance_to(_weak.global_position) > 0.45:
			continue
		var pull := h.velocity.length()
		if pull < 0.15:
			continue
		loose = minf(1.0, loose + minf(pull, 2.0) * dt / (PRY * (1.0 + 0.4 * mini(_f.moods.ways.get(place, 0), 4))))
		_p.health.use_stamina(3.0 * dt)
		_weak.rotation = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.1 * loose
		h.buzz(0.3, 0.03)
		if pull > 1.6:
			alone_for -= dt * 2.0  # that rattles
	if loose >= 1.0:
		_break_out()


func _break_out() -> void:
	free = true
	_game.sfx.play("crack", _weak.global_position, -4.0, 1.4)


## The bell in the dollhouse. `nagging` is once too often.
func call_her(nagging: bool) -> void:
	if act != "":
		return
	if not rung:
		rung = true
		alone_for = minf(alone_for, time + randf_range(ANSWER.x, ANSWER.y))
		_f.say("Coming~", 3.0)
	elif nagging:
		anger = minf(1.0, anger + 0.05)
		_f.say(["I heard you!", "Once is enough!", "Ring that again. I dare you."].pick_random(), 3.0)


## What she sees of you while she is busy with you: you look back at her, you fight, you hide
## your eyes, you go to the back of the room.
func _judge_you(dt: float) -> void:
	if visit != null and act == "visit" or trip != null or finish != null or toy.on:
		return
	var to_her := (_f.body.eye() - _p.head()).normalized()
	var stares := -_p.camera.global_basis.z.dot(to_her) > 0.96 and not eyes_covered()
	var far := (_p.global_position - _f.body.ground).length()
	for one: Array in [["stares", stares], ["fights", _struggle > 0.5], ["hides", eyes_covered()], ["backs off", _p.active and far - _was_far > 0.6 * dt], ["comes", _p.active and _was_far - far > 0.9 * dt]]:
		_seen[one[0]] = _seen.get(one[0], 0.0) + (dt if one[1] else 0.0)
	_was_far = far
	_judged += dt
	if _judged < 3.0:
		return
	_judged = 0.0
	if maxf(_seen.stares, _seen.fights) > 1.8 or _seen.comes > 1.2:
		_f.moods.saw("brave", 0.08)
	elif _seen.hides > 1.0 or _seen["backs off"] > 0.8:
		_f.moods.saw("scared", 0.1)
	_seen.clear()


func choose() -> String:
	why = "FEELS LIKE IT"
	if toy.on:
		return toy.choose()
	if not _broke and _f.clever() and _f.moods.due() and breaking.possible("eat limb"):
		why = "YOU GOT AWAY TOO OFTEN"
		return breaking.decide()
	if hopeless() and randf() < LAST_ONE:
		why = "EVERY VISIT CAN BE THE LAST"
		return "last visit"
	if heavy.due():
		var worst := heavy.pick()
		if worst != "":
			why = "ONCE IN A RUN"
			return worst
	if next != "":
		var due := next
		next = ""
		return due
	var level: Dictionary = _p.needs.level
	var wants := minf(level.food, level.water) < 35.0
	if rung and wants:
		return _feed()  # you called her for that
	if games.insists():
		return Games.GAMES[randi() % Games.GAMES.size()]
	if _since.tease >= TEASE_EVERY:
		return _tease()
	if filth.possible("housewarming") and randf() < 0.4:
		return "housewarming"
	if _since.food >= FEED_EVERY and wants:
		return _feed()
	var mood := _f.moods.now()
	if hopeless() and mood == Mood.FINE:
		mood = Mood.ANGRY
	_f.body.sullen = mood in [Mood.BORED, Mood.ANGRY]
	var pool: Array = ACTS[mood].duplicate()
	if _f.clever():
		pool.append_array(_purpose())
	pool = pool.filter(func(a: String) -> bool: return a != last_act and randf() < RARE.get(a, 1.0) and _possible(a) and not (hopeless() and a in KIND))
	var what: String = _weigh(pool)
	return _tease() if what == "tease" else what


## What else comes to her mind, because of how things stand.
func _purpose() -> Array:
	var out := []
	var last: Array = _f.moods.last_time
	if last[1] == "obeyed" and HARDER.has(last[0]):
		out.append(HARDER[last[0]])
	elif last[1] == "pried":
		out.append_array(TIES)
	if _f.dirt > 0.45:
		out.append("scrub")
	if _f.moods.is_now(Moods.ANGRY):
		out.append_array(REVENGE)
	if not _game.nest.found and not _f.theories.proven():
		out.append("ask")
	return out


## One of them, and mostly one that she has a reason for. The best reason goes into `why`.
func _weigh(pool: Array) -> String:
	if not _f.clever():
		return pool.pick_random()
	var last: Array = _f.moods.last_time
	var you := _f.moods.you()
	var weights := []
	var reasons := []
	var all := 0.0
	for a: String in pool:
		var w := 1.0
		var r := "FEELS LIKE IT"
		if you != "" and a in FITS[you]:
			w *= 2.2
			r = "YOU ARE " + you.to_upper()
		if a in ["scrub", "lick"] and _f.dirt > 0.45:
			w *= 1.0 + 2.0 * _f.dirt
			r = "HER FEET ARE DIRTY"
		if a in REVENGE and _f.moods.is_now(Moods.ANGRY):
			w *= 1.6
			r = "REVENGE"
		if a == "ask":
			w *= 2.0
			r = "WHERE DO YOU LIVE?"
		if last[1] == "obeyed" and HARDER.get(last[0], "") == a:
			w *= 4.0
			r = "YOU OBEYED THE LAST TIME"
		elif last[1] == "pried" and a in TIES:
			w *= 3.0
			r = "YOU WORKED ON THE BARS"
		weights.append(w)
		reasons.append(r)
		all += w
	var luck := randf() * all
	for i in pool.size():
		luck -= weights[i]
		if luck <= 0.0:
			why = reasons[i]
			return pool[i]
	return pool.back()


## Never the same one twice in a row.
func _tease() -> String:
	return (["tease"] + Teasing.WAYS).filter(func(a: String) -> bool: return a != _last_tease and _possible(a)).pick_random()


func _feed() -> String:
	return "gift" if not hopeless() and maxf(anger, boredom) <= 0.55 else "slop"


## Since the end that wasn't one. There is nothing nice left in this run.
func hopeless() -> bool:
	return _f.past.times("hopeless") > 0


func _possible(what: String) -> bool:
	match what:
		"scrub", "lick": return _f.dirt > 0.15
		"jar", "shoe": return place != ("jar" if what == "jar" else "boot")
	var part := _part(what)
	return part == null or part.possible(what)


func start(what: String) -> void:
	var up_there: bool = trip == null and place == "attic" and not _loft.bolted
	if trip == null:
		_caught_up_there()
	if up_there:
		housing.check_tape()
		filth.inspect()
		pastimes.caught()
	if trip == null and place == "dollhouse":
		housing.check_tape()
		filth.inspect()
		pastimes.caught()
		if not hurry and what not in ["spit", "move"] and housing.out_of_reach():
			# She calls you to the window first.
			housing.pending = what
			_coming = false
			_f.say(housing.lines("fetch").pick_random(), 4.0)
			begin_act("fetch")
			return
	_f.past.note("visits")
	if loose > 0.25 and not let_slip and not free and place != "jar" and not toy.on and _f.clever():
		_f.moods.last_time = ["", "pried"]
	_f.past.note("did_" + what.replace(" ", "_"))
	var called := rung and place == "dollhouse"
	rung = false
	if called:
		boredom = maxf(0.0, boredom - 0.1)
	last_act = what
	if what == "tease" or what in Teasing.WAYS:
		_since.tease = 0
		_last_tease = what
	else:
		_since.tease += 1
	_since.food = 0 if what in ["gift", "slop"] else _since.food + 1
	_coming = false
	var greeting: String = Talk.instead(CALLED.pick_random()) + "\n" if called else ""
	_f.say(greeting + Talk.instead((QUIET if quiet else UP_THERE if up_there else lines_for(what)).pick_random()), 5.0 if called else 4.0)
	if trip != null:
		begin_act(what)  # she has you in her hand already
	elif hurry:
		_at_once(what)
	elif Visit.needed(what, place):
		act = "visit"
		visit = Visit.new(self, _game)
		visit.begin(what)
		place = "hand"
	else:
		begin_act(what)


func lines_for(what: String) -> Array:
	var part := _part(what)
	return WARNING[what] if part == null else part.lines(what)


## She doesn't wait for you at the window: she comes in through the roof.
func from_above(what: String, room: String) -> void:
	if what == "":
		what = "order"
	act = "visit"
	visit = Visit.new(self, _game)
	visit.begin_above(what, room)
	place = "hand"


## You are where she wants you, and it begins.
func begin_act(what: String) -> void:
	act = what
	_stare = 0.0
	time = 0.0
	_done = 0.0
	_struggle = 0.0
	_fate = ""
	_order = ""
	_on_you = hurry
	_tip = 0.0
	pinching = 1.0
	if toy.on and trip == null and what not in Toy.SAYS:
		var more := toy.remark()
		if more != "":
			_f.speaks_up(more)
	if visit != null and visit.dest != "" and place == "dollhouse":
		visit = null  # it was only about getting you back there
	if what in Visit.SITTING:
		_upright = what == "tease"
		_foot_wall()
	var part := _part(what)
	if part != null:
		part.start(what)
	match what:
		"order":
			_order = asked_for()
			if _order == "":
				_order = ["come", "down", "still", "dance"].pick_random()
		"scrub", "lick":
			_dirty_spots()


## Straight to where it happens, without her carrying you there.
func _at_once(what: String) -> void:
	if place in ["sock", "boot", "attic"] or place == "jar" and what not in Visit.IN_HAND:
		go_to("dollhouse")
	choose_posture(what)
	if what in Visit.SITTING + Visit.WITH_FEET + ["crush", "wipe", "hover", "nudge", "ceiling", "toes", "nail", "cramp", "workout", "demo", "break", "tape", "ear", "blind", "stuck"]:
		_to_the_floor(what)
	else:
		_at_the_window()
	if what in Visit.IN_HAND + Visit.WITH_FEET:
		_f.body.crouch = 0.0
		_f.rise()
		visit = Visit.new(self, _game)
		visit.what = what
		visit.steps = [["act"]]
		visit.at_once()
	begin_act(what)


## Her visit is over.
func _finish(more_bored: float, more_angry: float) -> void:
	boredom = clampf(boredom + more_bored, 0.0, 1.0)
	anger = clampf(anger + more_angry, 0.0, 1.0)
	var was := act
	if more_bored > 0.0 and more_angry <= 0.0:
		_f.moods.last_time = [was, "obeyed"]
		_f.moods.saw("obedient", 0.15)
	elif more_angry > 0.15:
		_f.moods.last_time = [was, "refused"]
		_f.moods.saw("brave", 0.15)
	elif _f.moods.last_time[1] == "pried":
		_f.moods.last_time = [was, ""]
	if was in ["break", "eat limb"]:
		_broke = true
		if _p.health.limbs() == 0:
			toy.begin()
	act = ""
	if not learned and _p.mind.share() < 0.6:
		learned = true
		_f.say("Oh? Your eyes went all funny. Is it the smell?", 5.0)
	if _part(was) != null:
		_part(was).clear()
	_p.fx.set_layer("tease", 0.0)
	_f.body.reach_point = null
	if _f.body.rig != null:
		_f.body.rig.wash([])
	for m in _marks:
		m.queue_free()
	_marks.clear()
	washed.clear()
	if trip != null:
		act = "trip"
		trip.act_over()
		return
	if forfeit == "" and not queue.is_empty():
		forfeit = queue.pop_front()
	elif was in FootSenses.EVENING:
		evening = false
	if forfeit != "" and visit != null:
		act = "visit"
		last_act = forfeit
		visit.go_on(forfeit)
		forfeit = ""
		place = "hand"
		return
	forfeit = ""
	var where := "dollhouse"
	if was == "jar":
		where = "jar"
	elif was == "attic":
		where = "attic"
	elif was == "shoe":
		where = "boot"
	elif _game.clock > EVENING * Needs.DAY:
		where = "sock"  # you sleep where she wants you to
	if not hurry and (visit != null or where != "dollhouse"):
		act = "visit"
		if visit == null:
			visit = Visit.new(self, _game)
			visit._out_of(place)
			visit._put_away(where)
			visit._next()
		else:
			visit.act_over(where)
		place = "hand"
		return
	if visit != null:
		visit.clear()
		visit = null
	_f.body.foot_lay = [null, null]
	if where != place or was not in ["order", "ask", "gift", "slop", "simon", "fists", "spit", "move", "housewarming", "alone"]:
		go_to(where)
	_let_go()
	if place in ["dollhouse", "jar", "attic"]:
		_at_the_window()
	_leave()


## You are back where you belong.
func visit_over() -> void:
	visit = null
	act = ""
	_leave()


## She says what she has to say, and goes.
func _leave() -> void:
	time = 0.0
	_coming = false
	Talk.keep()
	alone_for = randf_range(ALONE.x, ALONE.y) * peace * (EXPLORE if place == "dollhouse" else 1.0)
	rung = false
	peace = 1.0
	_gone = false
	quiet = false
	if place in ["dollhouse", "attic"]:
		_loft.bolt(place == "attic" or _loft.shut_for > 0)
	housing.close_doors()
	filth.left()
	pastimes.left()


func _vanish() -> void:
	_gone = true
	_f.stage(Friend.DOOR, Friend.DOOR + Vector3(0, 10, 30) * Kitchen.K, 0.0)
	_f.away = true
	for i in 2:
		_f.body.feet[i] = Vector3(0, 0, 200.0 * Kitchen.K)
	_f.visible = false


## The morning after, still hers.
func wake() -> void:
	if visit != null:
		visit.clear()
		visit = null
	act = ""
	filth.slept()
	toy.slept()
	if place in ["sock", "hand"]:
		go_to("dollhouse")
	_let_go()
	_leave()


func _hold() -> void:
	_p.active = false
	_p.collapse()
	_p.is_pinned = true


## Whatever has you between its fingers now, or null.
func fingers() -> InHand:
	return finish if finish != null else trip if trip != null else visit


func _let_go() -> void:
	_p.free_from_pin()
	_p.limp = false
	_p.active = true


func _at_the_window() -> void:
	var pose: Dictionary = _game.window_pose()
	if hurry or _f.away or _f.body.ground.distance_to(pose.at) > Kitchen.K:
		_game.stage_at_window()
	else:
		_f._crouch_goal = pose.crouch
		_f.body.look_at_point = pose.look


# --- What she does --------------------------------------------------------

func _run_order(dt: float) -> void:
	const TEXT := {"come": "Come to the window. Now.", "down": "Down on your belly.", "still": "Don't move. Don't you dare.",
		"dance": "Wave at me. Bigger!"}
	if time - dt < 3.0 and time >= 3.0:
		_f.say(TEXT[_order], 4.0)
	if time < 4.5:
		return
	var obeyed := false
	match _order:
		"come": obeyed = not housing.out_of_reach() and _p.global_position.z > Kitchen.DOLLHOUSE.z + 0.9
		"down": obeyed = _p.prone
		"still": obeyed = _p.motion() < 0.12
		"dance": obeyed = _p.hand_speed() > 0.8
	if obeyed:
		_done += dt
	if _done > 3.0:
		_f.past.note("obeyed")
		_f.say(["Good little thing.", "You learn fast. Pity.", "See? Easy."][randi() % 3], 3.0)
		_finish(0.22, -0.2)
	elif time > 13.0:
		_f.past.note("refused")
		_f.say(["No? We'll see about that.", "Cute. You think you have a choice."][randi() % 2], 3.0)
		_finish(-0.15, 0.3)


## Where do you live? You can point somewhere else.
func _run_ask(dt: float) -> void:
	const HOLDS := 1.5
	if _at_time(3.0, dt):
		_f.say("Where do you live, when you're not with me? Point.", 5.0)
		_game.hint("Point with one hand and close it.\nShe believes what she sees.", 7.0)
	if time < 4.5:
		return
	var points := false
	for h in _p.hands:
		var way := (h.global_position - _p.head()) * Vector3(1, 0, 1) if not _p.flat else -_p.camera.global_basis.z
		if h.gripping and h.climbing == null and h.item == null and way.length() > 0.3 and _p.health.can_grip(h.index):
			points = true
			_hand = way.normalized()
	_done = _done + dt if points else 0.0
	if _done > HOLDS:
		var there := _pointed_at(_hand)
		_f.theories.add(there, Theories.CLUES.told, "told")
		_f.past.note("told")
		_f.say(["There? I'll go and have a look.", "Oh. So THAT's where. If you're lying, I'll know.", "Mhm. We'll see."].pick_random(), 4.0)
		_finish(0.05, -0.15)
	elif time > 18.0:
		_f.past.note("refused")
		_f.say(["No? Then I'll find it myself.", "Fine. Keep it. I have time."].pick_random(), 4.0)
		_finish(-0.2, 0.25)


func _at_time(t: float, dt: float) -> bool:
	return time >= t and time - dt < t


## The first place to live in that way, as far as she can tell.
func _pointed_at(way: Vector3) -> Vector3:
	way = (way * Vector3(1, 0, 1)).normalized()
	for n in 30:
		var at := Kitchen.DOLLHOUSE * Vector3(1, 0, 1) + way * (6.0 + 3.0 * n) * Kitchen.K
		var lair := Theories.lair(_game.kitchen, at)
		if lair != Vector3.INF and ((lair - Kitchen.DOLLHOUSE) * Vector3(1, 0, 1)).angle_to(way) < 0.5:
			return lair
	return Vector3.INF


func _run_gift() -> void:
	if time < 3.0:
		return
	for kind: String in ["crumb", "water"]:
		_game._add_item(kind, Kitchen.DOLLHOUSE + Vector3(-0.4 if kind == "crumb" else 0.4, 0.8, 1.2))
	_finish(0.12, -0.1)


## She closes her fingers. It hurts, and it clears your head.
func _run_squeeze(dt: float) -> void:
	fingers().bring(_before_her(3.1, -InHand.CHIN), dt)
	_f.body.look_at_point = _p.head()
	if time < 3.0:
		return
	pinching = 1.12 + 0.05 * sin(time * 5.0)
	_f.body.smug = 1.0
	_p.fx.set_layer("grip", 0.55 + 0.1 * sin(time * 5.0), Color(0.3, 0.02, 0.05))
	if time - dt < 3.0 or int((time - 3.0) / 2.2) != int((time - dt - 3.0) / 2.2):
		_game.sfx.play("fist", _p.head(), lerpf(-5.0, 0.0, _struggle), Sfx.vary(0.9, 1.05))
	if int(time - dt) != int(time):
		# Going limp bores her. Fighting is what she wants to feel.
		var limb: int = BodyHealth.Part.L_ARM + randi() % 4
		_p.health.damage(limb, lerpf(3.0, 8.0, _struggle), "her fingers")
		_game.sfx.play("bone", _p.head(), -10.0, 1.3)
		for h in _p.hands:
			h.buzz(0.9, 0.3)
	if time > lerpf(7.5, 11.5, _struggle):
		pinching = 1.0
		_p.fx.set_layer("grip", 0.0)
		_f.say("Hmm. You squeak." if _struggle > 0.4 else "Boring. Not even a wriggle.", 3.0)
		_finish(-0.45 if _struggle > 0.4 else -0.1, 0.0)


## Looking is what does it. Look away, or put your hands over your eyes.
func _run_tease(dt: float) -> void:
	if time < 3.0:
		return
	for i in 2:
		_f.body.toe_grip[i] = 0.5 + 0.5 * sin(time * 2.0 + i * 1.3)
	if time - dt < 3.0 and _order != "walk":
		_game.hint("Her feet pull at your eyes.\nLook away, or cover your eyes.", 5.0)
	_be_drawn_in(dt)
	if _p.mind.broken:
		# You walk, whether you want to or not. Slowly, and only forward.
		if _order != "walk":
			_order = "walk"
			_f.say("That's it. Between my toes. Go on.", 5.0)
			time = 3.0
			_clear_walls()
		if _tip < 1.0:
			# The foot rolls over onto its side for you.
			_tip = minf(1.0, _tip + dt / 2.0)
			_roll_over(smoothstep(0.0, 1.0, _tip))
			return
		var goal := _sole_centre() + _toes_way() * 2.1 * Kitchen.K + Vector3(0.6, 0, 0)
		var way := (goal - _p.global_position) * Vector3(1, 0, 1)
		_p.push = way.normalized() * 0.8 if way.length() > 0.3 else Vector3.ZERO
		if time > 20.0:
			_p.push = Vector3.ZERO
			_f.say("Good. You don't even fight it.", 4.0)
			_finish(-0.3, -0.3)
	elif _strayed():
		_f.say("And where do you think you're going?", 4.0)
		_finish(-0.3, 0.3)
	elif time > 15.0:
		_f.say("Hmph. Stubborn." if _p.mind.share() > 0.3 else "You looked. I saw you looking.", 3.0)
		_finish(-0.1 if _p.mind.share() > 0.3 else -0.4, 0.1)


func _roll_over(t: float) -> void:
	for i in 2:
		var from := shown_foot(i, false)
		var to := shown_foot(i, true)
		var lay := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), t))
		_f.body.foot_lay[i] = lay
		_f.body.feet[i] = from.origin.lerp(to.origin, t)
		_f.body.feet[i].y = _f.body.lying_height(i, lay) + 0.02


## Every moment you look costs you more of your mind. It stops when you look away.
func _be_drawn_in(dt: float) -> void:
	var before := _stare
	if looking_at_sole():
		_stare += dt
		_p.mind.hurt(lerpf(5.0, 12.0, minf(1.0, _stare / 4.0)) * dt)
		if int(_stare / 0.6) != int(before / 0.6):
			_game.sfx.play("heart", _p.head(), -2.0, 1.0 + 0.1 * minf(_stare, 4.0))
			for h in _p.hands:
				h.buzz(0.5, 0.1)
		if before < 1.5 and _stare >= 1.5 and not _p.mind.broken:
			_f.say("Caught you looking.", 2.5)
	else:
		_stare = maxf(0.0, _stare - dt * 4.0)
	_p.fx.set_layer("tease", 0.8 * minf(1.0, _stare / 4.0), Color(0.3, 0.06, 0.28))


## Where your head points: at the sole in front of you, or past it.
func looking_at_sole() -> bool:
	if act in Teasing.WAYS:
		return teasing.watched()
	if eyes_covered():
		return false
	var from := _p.head()
	var way := -_p.camera.global_basis.z
	var centre := _sole_centre()
	if way.x > -0.05:
		return false
	var at := from + way * maxf(0.0, (centre.x - from.x) / way.x) - centre
	if _upright and _tip < 0.5:
		return absf(at.y) < 2.7 * Kitchen.K and absf(at.z) < 2.7 * Kitchen.K  # both of them
	return absf(at.y) < 1.1 * Kitchen.K and absf(at.z) < 2.6 * Kitchen.K


## A spot in front of her face, in layout units from her eyes.
func _before_her(ahead: float, up: float) -> Vector3:
	return _f.body.eye() + ((_f.body.gaze() * Vector3(1, 0, 1)).normalized() * ahead + Vector3(0, up, 0)) * Kitchen.K


func eyes_covered() -> bool:
	if _p.flat:
		return Input.is_key_pressed(KEY_Q)
	var eyes := _p.head() - _p.camera.global_basis.z * 0.1
	return _p.hands.all(func(h: Hand) -> bool: return h.global_position.distance_to(eyes) < 0.2)


## Under her foot, slowly. Lying still ends it sooner. Usually.
func _run_move() -> void:
	if time > 5.0:
		_finish(0.0, -0.45)


# --- Her foot on the floor ------------------------------------------------

## She sits with her legs out and one sole is a wall in front of you, here at once.
func _to_the_floor(what: String) -> void:
	_clear_walls()
	var at := LAY * Kitchen.K
	_f.stage(at - Vector3(Visit.LEGS, 0, 0) * Kitchen.K, at + Vector3(4, 2, 0) * Kitchen.K, 0.0)
	_f.body.lounge = 1.0
	_f.body.sit = 0.0
	for i in 2:
		var foot := shown_foot(i, what != "tease")
		_f.body.foot_lay[i] = foot.basis
		_f.body.feet[i] = foot.origin
	_p.put(Visit.by_foot(), PI / 2.0)


## Where a foot of hers rests while she shows it to you: on its outer edge, toes to your
## left, or upright on its heel with the toes high above you. It lies on the floor, never in it.
func shown_foot(i: int, on_side: bool) -> Transform3D:
	if posture != "":
		return _postured(i)
	if visit != null and visit.what in ["book", "spun"]:
		return under_sole.shown(i)
	if visit != null and visit.what in Visit.WITH_FEET:
		return teasing.leg(i, float(i == 1))
	var at := LAY * Kitchen.K
	var upright := Basis(Vector3.BACK, -0.16) * Basis(Vector3.RIGHT, 0.1 if i == 1 else -0.1) * Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN)
	var lay := Basis(Vector3.DOWN, Vector3.LEFT, Vector3.FORWARD) if on_side and i == 1 else upright
	if not on_side:
		at.z += (1.4 if i == 1 else -1.4) * Kitchen.K
	elif i == 0:
		at += Vector3(-0.6, 0, -4.4) * Kitchen.K
	at.y = _f.body.lying_height(i, lay) + 0.02
	return Transform3D(lay, at)


## Never the same one twice in a row.
func choose_posture(what: String) -> void:
	posture = ""
	_foot = 1
	if what not in ["scrub", "lick"]:
		return
	posture = asked_for()
	if posture == "":
		posture = POSTURES.filter(func(p: String) -> bool: return p != _last_posture).pick_random()
	_last_posture = posture
	_foot = 0 if posture == "other" else randi() % 2 if posture == "over" else 1


func _postured(i: int) -> Transform3D:
	var side := 1.0 if i == 1 else -1.0  # her right foot is on your left
	var at := LAY * Kitchen.K
	var fall := 0.1
	if posture == "open":
		fall = 0.72
		at.z += side * 1.5 * Kitchen.K
	elif posture == "heels":
		at.z += side * 1.25 * Kitchen.K
	elif i != _foot:
		at += Vector3(-0.6, 0, side * 4.4) * Kitchen.K
	var lay := Basis(Vector3.BACK, -0.16) * Basis(Vector3.RIGHT, fall * side) * Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN)
	if i == _foot and posture in ["side", "other"]:
		lay = Basis(Vector3.DOWN, Vector3.LEFT, Vector3.FORWARD) if i == 1 else Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK)
	elif i == _foot and posture == "over":
		at.x -= 2.6 * Kitchen.K
		lay = Basis(Vector3.UP, Visit.FACING) * Basis(Vector3.RIGHT, asin(minf(0.5, ROOF / (3.4 * Kitchen.K))))
	at.y = _f.body.lying_height(i, lay) + 0.02
	return Transform3D(lay, at)


## The feet that are there to be cleaned.
func _dirty_feet() -> Array:
	return [0, 1] if posture in ["heels", "open"] else [_foot]


## A point on her sole: `x` across and `z` along, in layout units from its middle, `below` metres under it.
func on_sole(i: int, x: float, z: float, below := 0.0) -> Vector3:
	var sole: Footprint.Sole = Footprint.soles[i]
	var y := sole.under(x, z) if sole != null else 0.0
	return _f.body.feet[i] + (_f.body.foot_lay[i] as Basis) * Vector3(x * Kitchen.K, (y if y < INF else 0.0) * Kitchen.K - below, z * Kitchen.K)


func _strayed() -> bool:
	return (_p.global_position - _sole_centre()).length() > 6.0 * Kitchen.K


func _foot_wall() -> void:
	_clear_walls()
	if posture != "":
		for i in 2:
			var lay: Basis = _f.body.foot_lay[i]
			_wall(_f.body.feet[i] + lay * Vector3(0, 0.35, 0) * Kitchen.K, Vector3(1.9, 0.7, 4.9) * Kitchen.K).basis = lay
		return
	var at := LAY * Kitchen.K
	var high := 5.0 if _upright else 2.0
	_wall(at + Vector3(-0.35, high / 2.0, 0) * Kitchen.K, Vector3(0.7, high, 5.6 if _upright else 5.0) * Kitchen.K)


## The middle of what you are not supposed to look at.
func _sole_centre() -> Vector3:
	if _upright and _tip < 0.5:
		return (_f.body.feet[0] + _f.body.feet[1]) / 2.0
	return _f.body.feet[_foot]


func _toes_way() -> Vector3:
	return -(_f.body.foot_lay[_foot] as Basis).z


## The dirt you can reach, spread out over what is near enough, between her toes too.
func _dirty_spots() -> void:
	spots.clear()
	var reach := Vector2(ROOF - 0.15, ROOF + 0.3) if posture == "over" else (Vector2(0.9, 1.8) if act == "lick" else Vector2(0.5, 2.05))  # metres over the floor
	var deep := 0.2 if posture == "over" else 0.07  # layout units
	var toes: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	for i: int in _dirty_feet():
		var lay: Basis = _f.body.foot_lay[i]
		for n in 900:
			var x := -0.95 + 0.16 * (n % 13)
			var z := -2.4 + 0.07 * (n / 13)
			var sole: Footprint.Sole = Footprint.soles[i]
			if absf(z) > 2.3 or sole != null and [x - 0.14, x, x + 0.14].any(func(at: float) -> bool: return sole.under(at, z) > deep):
				continue  # beside her foot, or where you can only get with your fingertips
			var pos := on_sole(i, x, z, 0.02)
			if pos.y > reach.x and pos.y < reach.y:
				(toes if z < -1.5 else rest).append({pos = pos, left = 1.0, toes = z < -1.5, foot = i, lay = lay})
	while spots.size() < SPOTS and not (toes.is_empty() and rest.is_empty()):
		var from := toes if spots.size() < 2 and not toes.is_empty() or rest.is_empty() else rest
		var best := {}
		var most := -1.0
		for n in 50:
			var one: Dictionary = from.pick_random()
			var room := 99.0
			for s in spots:
				room = minf(room, (s.pos as Vector3).distance_to(one.pos))
			if room > most:
				most = room
				best = one
		from.erase(best)
		spots.append(best)
	for s in spots:
		var lay: Basis = s.lay
		var mark := Node3D.new()
		# Caked on: flat crusts in the middle, and crumbs of it around them.
		for n in 16:
			var big := n < 5
			var bit := Toon.ball(randf_range(0.08, 0.13) if big else randf_range(0.015, 0.045), Toon.mat(FriendBody.DIRT.lightened(randf() * 0.12), 0.0))
			var out := randf_range(0.0, 0.13) if big else randf_range(0.1, 0.32)
			var way := randf() * TAU
			bit.position = Vector3(0, cos(way) * out, sin(way) * out)
			bit.scale = Vector3(0.16 if big else 0.5, randf_range(0.6, 1.2), randf_range(0.6, 1.2))
			bit.rotation.x = way
			mark.add_child(bit)
		mark.transform = Transform3D(Basis(-lay.y, lay.z, (-lay.y).cross(lay.z)), s.pos)
		mark.scale = Vector3.ONE * randf_range(0.8, 1.35)
		s.size = mark.scale.x
		add_child(mark)
		_marks.append(mark)


## Rub with your hands, or bring your face to it when she wants your tongue.
func _run_cleaning(dt: float) -> void:
	var tongue := act == "lick"
	if time - dt < 4.0 and time >= 4.0:
		_f.say("Every spot. Between the toes too.", 4.0)
	if time - dt < 1.0 and time >= 1.0:
		_game.hint("Put your face to the dirty spots.\nMiss one, and she uses you as the rag." if tongue \
			else "Rub the dirty spots with your hands.\nMiss one, and she uses you as the rag.", 6.0)
	var left := 0
	_rubs -= dt
	for i in spots.size():
		var s := spots[i]
		if s.left <= 0.0:
			continue
		var work := 0.0
		if tongue:
			if _p.head().distance_to(s.pos) < 0.55:
				work = 0.45 * dt
				_p.mind.hurt(3.0 * dt)
		else:
			for h in _p.hands:
				if h.global_position.distance_to(s.pos) < 0.42:
					work += minf(h.velocity.length(), 2.5) * 0.3 * dt
		if work > 0.0:
			s.left -= work
			if _rubs <= 0.0 and work > 0.15 * dt:
				_rubs = 1.5 if tongue else 0.8
				_game.sfx.play("lick" if tongue else "scrub", s.pos, -8.0 if tongue else -3.0, Sfx.vary(1.2, 1.4) if tongue else Sfx.vary(0.92, 1.1))
			_marks[i].scale = Vector3.ONE * maxf(0.05, s.left) * s.size
			for h in _p.hands:
				h.buzz(0.15, 0.03)
			if s.left <= 0.0:
				_marks[i].visible = false
				washed.append(Vector4(s.pos.x, s.pos.y, s.pos.z, 0.95))
				if _f.body.rig != null:
					_f.body.rig.wash(washed)
				_game.sfx.play("pop", s.pos, -6.0, 0.8)
				if tongue and randf() < 0.08:
					_p.needs.sick = 75.0
					_game.hint("Your stomach turns.", 3.0)
				if s.toes and randf() < 0.35:
					# She closes them on you, because she can.
					_f.body.toe_grip[s.foot] = 1.0
					_p.health.damage(BodyHealth.Part.L_ARM + randi() % 2, 7.0, "her toes")
					_f.say("Oops~", 2.0)
		if s.left > 0.0:
			left += 1
	for i in 2:
		_f.body.toe_grip[i] = move_toward(_f.body.toe_grip[i], 0.0, dt * 0.5)
	if _strayed():
		_f.say("And where do you think you're going?", 4.0)
		_punish()
		_finish(-0.3, 0.45)
		return
	var limit := 120.0 if tongue else 100.0  # it is a long walk from her heel to her toes
	if left > 0 and time < limit:
		return
	var share := 1.0 - left / float(SPOTS)
	_f.dirt *= 1.0 - 0.6 * share
	if left == 0:
		_f.say("Spotless. How dull." if boredom > 0.4 else "Mmh. Much better.", 4.0)
		_finish(0.3, -0.4)
	else:
		_f.say("You missed %d. I counted." % left, 4.0)
		_punish()
		_finish(0.0, 0.1 + 0.4 * (1.0 - share))


## Not clean enough. Then she does it herself, with you.
func _punish() -> void:
	if visit != null:
		forfeit = "rag"
		teasing.harsh = true


func _stand_over() -> void:
	var at := _p.global_position * Vector3(1, 0, 1)
	_f.body.foot_lay = [null, null]
	_f.stage(at + Vector3(0, 0, 1.7) * Kitchen.K, at, 0.0)
	_f.body.yaw = -PI / 2.0
	for i in 2:
		_f.body.foot_yaw[i] = -PI / 2.0
	_f.body.ground = at + Vector3(-1.0, 0, -1.7) * Kitchen.K
	_f.body.feet[0] = at + Vector3(0, 0, -3.4) * Kitchen.K
	_foot_down(6.0)


## On your back under it, so that you see it lie on you: with `height` 0 it does.
func _foot_down(height: float) -> void:
	var yaw: float = _f.body.foot_yaw[1]
	var from := _f.body.feet[1]
	if _p.is_pinned and not _p.trampled:
		_p.lie_back(Footprint.heel_way(yaw))
	trample.press_on(trample.on_chest(yaw) if _p.trampled else Footprint.landing(_p.global_position * Vector3(1, 0, 1), yaw), yaw, height,
		0.12, 1.0 if _on_you else smoothstep(0.3, 1.5, from.y / Kitchen.K))
	var want := _f.body.feet[1]
	_f.body.feet[1] = from
	step_to(want)


## Her right foot goes there. The first time it has to come over from where it stood.
func step_to(want: Vector3) -> void:
	if not _on_you:
		var at := _f.body.feet[1]
		var speed := 7.0 * Kitchen.K * get_physics_process_delta_time()
		want.y = maxf(want.y, minf(2.0 * Kitchen.K, at.distance_to(want)))
		_f.body.feet[1] = at.move_toward(want, speed)
		_on_you = _f.body.feet[1].distance_to(want) < 0.1
		return
	_f.body.feet[1] = want
