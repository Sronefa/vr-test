class_name NestHunt
extends Node3D
## How she finds the mouse hole, and what she knows from then on. It takes several mistakes of
## different kinds, and she stops by your wall twice before she gets down on the floor. Once
## she has found you there she remembers it for the rest of the run. What she does at the hole
## is in at_nest.gd, what she leaves in it in nest_plug.gd, and what helps in den_guard.gd.

const CLUES := ["light", "noise", "trail", "seen"]
const MOST := 1.1  # of one kind: that alone never gives you away
const COUNTS := 0.5  # from here on a clue is one of those that she puts together
const FADES := 1.1  # days until she has forgotten a whole one
const WARNS := [1.1, 1.8]  # clues that bring her to your wall, the first time and the second
const FINDS := 2.4  # clues that bring her down to the floor
const KINDS := 3
const PAUSE := 150.0  # seconds between two visits to the wall
const EVERY := Vector2(0.6, 1.6)  # days between two visits once she knows
const NEAR := 26.0  # layout units from which she could notice something at the wall
const STINK := 0.42  # how strong a smell stays behind
const SOCK := 0.95  # and how strong it is while it is in there
const FILLS := 210.0  # seconds until it has filled the room
const AIRS := 4.0  # days until it is gone by itself
const AT_NIGHT := 0.3  # chance that she comes while you sleep
const TELLS := {
	"light": "Your light falls out onto her floor.\nFrom up there it shows at night.",
	"noise": "All that noise goes right through the wall.",
	"trail": "Crumbs and rubbish lead straight to your door.",
	"seen": "She saw where you ran to.",
}

var game: Node3D
var found := false
var clues := {"light": 0.0, "noise": 0.0, "trail": 0.0, "seen": 0.0}
var warned := 0
var stink := 0.0  # what the sock left behind, from 0 to 1
var next := 0.0  # the day she comes again
var last := ""  # what she did the last time
var times := 0
var plug := NestPlug.new()
var guard := DenGuard.new()
var scene: AtNest
var lurk: Lurk
var _p: Player
var _her: Friend
var _since := 0.0
var _look := 0.0
var _litter := 0
var _hunted := 0.0
var _air := 0.0  # how much of the smell of the sock is in here
var _told := {}
var _stain := MeshInstance3D.new()


func setup(g: Node3D) -> void:
	game = g
	_p = g.player
	_her = g.friend
	add_child(plug)
	plug.setup(g)
	add_child(guard)
	guard.setup(g)
	scene = AtNest.new(self)
	lurk = Lurk.new(self)
	plug.tugged.connect(scene.heard)
	plug.opened.connect(_way_out)
	var blots := MeshInstance3D.new()
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	for i in 14:
		var blot := Toon.cylinder(luck.randf_range(0.14, 0.4), 0.004 + 0.001 * (i % 4), Toon.mat([Color("7d7a3c"), Color("6a6230"), Color("8f8a4a")][i % 3]))
		blot.position = Vector3(DenRoom.EAST - 0.3 - 1.5 * luck.randf(), 0.006 + 0.001 * i, luck.randf_range(-1.2, 1.2))
		blots.add_child(blot)
	Toon.paint(blots)
	_stain.add_child(blots)
	_stain.position = Kitchen.HOME
	Toon.by_lamp(_stain)
	add_child(_stain)
	reset()


func reset() -> void:
	leave()
	found = false
	lurk.saw = null
	lurk.gave_up = false
	for c: String in clues:
		clues[c] = 0.0
	warned = 0
	stink = 0.0
	next = 0.0
	last = ""
	times = 0
	_since = 0.0
	_air = 0.0
	_told.clear()
	plug.clear()
	guard.clear()
	_show()


func to_dict() -> Dictionary:
	return {"found": found, "clues": clues, "warned": warned, "stink": stink, "next": next, "last": last, "times": times, "told": _told, "air": _air,
		"plug": plug.to_dict(), "guard": guard.to_dict()}


func from_dict(d: Dictionary) -> void:
	reset()
	found = d.get("found", false)
	clues.merge(d.get("clues", {}), true)
	warned = d.get("warned", 0)
	stink = d.get("stink", 0.0)
	next = d.get("next", 0.0)
	last = d.get("last", "")
	times = d.get("times", 0)
	_told = d.get("told", {})
	_air = d.get("air", 0.0)
	plug.from_dict(d.get("plug", {}))
	guard.from_dict(d.get("guard", {}))
	_show()


## Whatever was going on at the hole is over: something else has you now.
func leave() -> void:
	if scene != null and scene.on:
		_her._end_trick()
		_her.state = Friend.State.ROUTINE
	plug.cork = false


## She has you, so nothing has to keep you in there any more. The smell stays.
func taken() -> void:
	leave()
	plug.clear()


## How fast the day goes by.
func pace() -> float:
	var waits: bool = scene.on and not scene.steps.is_empty() and scene.steps[0] == "siege"
	return AtNest.PASSES if waits and game.clock < Needs.DAY * 0.98 else 1.0


## Days since the run began.
func now() -> float:
	return game.day + game.clock / Needs.DAY


func at_home() -> bool:
	return Kitchen.in_hole(_p.global_position, -0.6) and not game.cars.garage.holds(_p.global_position)


## She is at the hole or has shut it, so nobody sleeps, and nobody gets out.
func blocked() -> bool:
	return plug.shut()


func under_siege() -> bool:
	return scene.on and scene.close() or plug.has_sock()


func tick(dt: float) -> void:
	plug.tick(dt)
	guard.tick(dt)
	_since += dt
	var fill := dt / FILLS if plug.has_sock() and plug.full > 0.5 else -dt / 60.0
	_air = clampf(_air + fill, 0.0, 1.0)
	if plug.has_sock():
		stink = maxf(stink, _air)
	else:
		stink = maxf(0.0, stink - dt / (AIRS * Needs.DAY))
	_show()
	if _her.mode == Friend.Mode.CLUELESS or not _her.hostile:
		return
	if not found:
		_notice(dt)
	if scene.on or not _free():
		return
	if lurk.saw != null:
		var car := lurk.saw
		lurk.saw = null
		var chase: VanTrick = game.van_trick
		chase.sure = true
		chase.come(car, ["chase"])
		return
	if found:
		if now() >= next:
			if game.cars.garage.holds(_p.global_position):
				# In there you are safe from her. She doesn't tell you that she is here.
				if lurk.gave_up:
					lurk.gave_up = false
					next = now() + 0.15
				else:
					_her.perform(lurk)
				return
			come(scene.choose(at_home()))
	elif warned < WARNS.size():
		if sum() >= WARNS[warned] and _since > PAUSE:
			_since = 0.0
			if come("warn"):
				warned += 1
	elif sum() >= FINDS and kinds() >= KINDS and _since > PAUSE and at_home():
		_since = 0.0
		come(scene.choose(true))


## From the ActionList: you are at home, and she is on her way.
func rehearse(plan: String) -> void:
	_her.knows = true
	_p.reset(Kitchen.HOME, 0.0)
	_her.stage(Vector3(-18, 0, 4) * Kitchen.K, Kitchen.HOME, 0.0)
	_her.enabled = true
	_her.state = Friend.State.ROUTINE
	found = plan == "talk"
	come(plan)


## Up, about and with nothing better to do.
func _free() -> bool:
	return _her.enabled and not _her.away and _her.state == Friend.State.ROUTINE and _her.trick == null and _her.suspicion.value < Suspicion.SEARCH_AT and _her.body.sit < 0.1


func come(plan: String) -> bool:
	scene.plan = plan
	return _her.perform(scene)


func sum() -> float:
	var out := 0.0
	for c: String in clues:
		out += clues[c]
	return out


func kinds() -> int:
	return clues.values().filter(func(c: float) -> bool: return c >= COUNTS).size()


## She has you. From now on it is her mouse hole too.
func discover() -> void:
	if not found:
		found = true
		game.hint("She knows where you live now.\nShe won't forget it.", 6.0)
	_her.wits.note(Kitchen.HOME, 1.0)


func done(what: String) -> void:
	last = what
	times += 1
	var wait := _her.rng.randf_range(EVERY.x, EVERY.y)
	next = now() + (wait + 2.0 if what == "eye" else wait)


# --- What gives you away --------------------------------------------------

func add(what: String, much: float) -> void:
	var before: float = clues[what]
	clues[what] = clampf(before + much, 0.0, MOST)
	if before < COUNTS and clues[what] >= COUNTS and not _told.has(what):
		_told[what] = true
		game.hint(TELLS[what], 5.0)


func _notice(dt: float) -> void:
	for c: String in clues:
		clues[c] = maxf(0.0, clues[c] - dt / (FADES * Needs.DAY))
	# Running home before her eyes.
	var home := at_home()
	if _her.suspicion.level == Suspicion.Level.HUNTING and _her.sees_player > 0.05 and not home:
		_hunted = 2.5
	elif _hunted > 0.0:
		_hunted -= dt
		if home:
			_hunted = 0.0
			add("seen", 0.7)
	if _her.away or _her.in_bed() or Kitchen.room_of(_her.body.ground) != Kitchen.KITCHEN:
		return
	var far := Wits.door_of(null, Kitchen.HOME).distance_to(_her.body.ground) / Kitchen.K
	if far > NEAR:
		return
	var near := 1.0 - 0.5 * far / NEAR
	var open := 0.1 if guard.shut() else 1.0
	var den: Den = game.den
	var late := clampf((game.clock / Needs.DAY - 0.6) / 0.25, 0.0, 1.0)
	if late > 0.0 and den.powered() and (den.on.lamp or den.decor.shines()):
		add("light", dt / 55.0 * late * near * open * (1.0 if den.decor.shines() and den.decor.draws() > 0.0 else 0.5))
	if den.decor.loudness() > 0.0:
		add("noise", dt / 40.0 * near * open)
	_look -= dt
	if _look <= 0.0:
		_look = 1.0
		_litter = _lying_about()
	if _litter > 2:
		add("trail", dt / 60.0 * near * minf(1.0, _litter / 6.0))


## Things you had in your hands and left in front of the hole. What was there before says nothing.
func _lying_about() -> int:
	var door := Wits.door_of(null, Kitchen.HOME)
	var count := 0
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.touched and i.holder == null and not i.stowed and not i.is_queued_for_deletion() and not Kitchen.in_hole(i.global_position, 0.0) and i.global_position.y < 1.5 \
				and i.global_position.distance_to(door) < 8.0 * Kitchen.K:
			count += 1
	return count


# --- The smell ------------------------------------------------------------

## As Smells.at gives it.
func smell(p: Vector3) -> Dictionary:
	if stink <= 0.0 and not plug.has_sock() or not Kitchen.in_hole(p, 0.0):
		return {strength = 0.0, from = Vector3.INF, inside = ""}
	var strong := stink * STINK
	if plug.has_sock():
		strong = maxf(strong, lerpf(0.25, SOCK, _air) * lerpf(0.75, 1.0, plug.threads / float(NestPlug.THREADS)))
	return {strength = strong * guard.fresh(), from = Kitchen.HOME + Vector3(DenRoom.EAST - 0.4, 0.5, 0), inside = "nest"}


## Whether there is any of it to wipe off at this place, in metres of the mouse hole.
func stains(at: Vector3) -> bool:
	return stink > 0.0 and not plug.has_sock() and at.x > DenRoom.EAST - 2.4 and at.y < 0.7


func scrubbed(much: float) -> void:
	if stink <= 0.0 or plug.has_sock() or much <= 0.0:
		return
	stink = maxf(0.0, stink - much)
	if stink <= 0.0:
		game.hint("Gone. It smells of soap and of you.", 4.0)


func _show() -> void:
	_stain.visible = stink > 0.02 and not plug.has_sock()
	_stain.scale = Vector3(1.0, 1.0, 1.0)
	if _stain.visible:
		var by := lerpf(0.35, 1.0, minf(1.0, stink * 1.3))
		_stain.scale = Vector3(1.0, 1.0, by)


# --- Nights ---------------------------------------------------------------

## You slept at home. If she knows it, she may have been here.
func slept() -> void:
	guard.slept()
	if not found or plug.shut() or _her.mode == Friend.Mode.CLUELESS or _her.rng.randf() > AT_NIGHT:
		return
	if guard.beads:
		game.hint("The beads woke you in the night.\nShe listened for a while and went back to bed.", 6.0)
		return
	guard.fall()
	if _her.rng.randf() < 0.5:
		plug.stick()
		done("tape")
		game.hint("You wake up, and the way out is taped shut.", 6.0)
	else:
		plug.stuff(1.0)
		_air = 0.35
		stink = 0.35
		done("sock")
		game.hint("You wake up from the smell.\nThere is a sock in the way out.", 6.0)


func _way_out() -> void:
	game.hint("There is a gap. You could squeeze through.", 4.0)
