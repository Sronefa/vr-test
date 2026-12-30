class_name OutThere
extends RefCounted
## What she does while you are free, started from the ActionList: the ids that begin with
## "free ". Each has a line in SCENES with where you stand and where she comes from, in
## layout units, and a function _<what>() that begins it. Chores are `calm`: she means no
## harm then, so that you can watch all of it.

const UNDER := Vector3.INF  # under a table, where she can't see you yet
const SCENES := {
	"stomp": {you = Vector3(-4, 0, 8), her = Vector3(-14, 0, -2)},
	"grab": {you = Vector3(74, 7, 65), her = Vector3(74, 0, 48)},
	"stare": {you = Vector3(-4, 0, 8), her = Vector3(-22, 0, -8)},
	"search": {you = UNDER, her = Vector3(-14, 0, -8)},
	"sweep": {you = UNDER, her = Vector3(-24, 0, 24)},
	"startle": {you = Vector3(-4, 0, 6), her = Vector3(-22, 0, -8)},
	"feet": {you = Vector3(-4, 0, 6), her = Vector3(28, 0, 22), calm = true},
	"ambush": {you = UNDER, her = Vector3(20, 0, 22)},
	"double": {you = UNDER, her = Vector3(-20, 0, 2)},
	"bait": {you = UNDER, her = Vector3(20, 0, 22)},
	"listen": {you = Vector3(-4, 0, 8), her = Vector3(-18, 0, -2)},
	"sock": {you = Vector3.ZERO, her = Vector3(-18, 0, 8)},
	"shoes": {you = Vector3.ZERO, her = Vector3(6, 0, 8)},
	"boot": {you = Vector3(-34, 0, 60), her = Vector3(-10, 0, 60), calm = true},
	"console": {you = Vector3(74, 0, 48), her = Vector3(80, 0, 74), calm = true},
	"meal": {you = Vector3(6, 0, 3), her = Vector3(20, 0, 22), calm = true},
	"vacuum": {you = Vector3(-4, 0, 14), her = Vector3(-22, 0, 4), calm = true},
	"laundry": {you = Vector3(60, 0, 8), her = Vector3(54, 0, 14), calm = true},
	"film": {you = Vector3(74, 0, 48), her = Vector3(60, 0, 60), calm = true},
	"bed": {you = Vector3(-12, 0, 60), her = Vector3(-6, 0, 50), calm = true},
	"phone": {you = Vector3(-12, 0, -3), her = Vector3(2, 0, -14), calm = true},
	"scale": {you = Vector3(66.6, 0, 24.5), her = Vector3(54, 0, 10), calm = true},
	"arch": {you = Vector3(-12, 0, -3), her = Vector3(2, 0, -14), calm = true},
	"asleep": {you = Vector3(70.4, 0, 76.3), her = Vector3(64, 0, 52), calm = true},
	"ticklish": {you = Vector3(71.2, 0, 76.0), her = Vector3(64, 0, 52), calm = true},
	"wetfloor": {you = Vector3(63, 0, 13), her = Vector3(54, 0, 10), calm = true},
	"flipflop": {you = Vector3(27, 0, 53), her = Vector3(27, 0, 70), calm = true},
	"pebble": {you = Vector3(-4, 0, 6), her = Vector3(-22, 0, -8), calm = true},
	"file": {you = Vector3(-17, 0, -8.5), her = Vector3(-4, 0, 8), calm = true},
	"splinter": {you = Vector3(-4, 0, 6), her = Vector3(-22, 0, -8), calm = true},
	"plaster": {you = Vector3(-4, 0, 6), her = Vector3(-22, 0, -8), calm = true},
	"cream": {you = Vector3(-2, 0, 52), her = Vector3(0, 0, 38), calm = true},
	"dance": {you = Vector3(50, 0, 61), her = Vector3(58, 0, 70), calm = true},
	"roller": {you = Vector3(70.4, 0, 75.8), her = Vector3(64, 0, 52), calm = true},
	"drain": {you = Vector3(76.6, 0.4, -3.4), her = Vector3(54, 0, 10), calm = true},
	"footbath": {you = Vector3(70.6, 0, 75.8), her = Vector3(64, 0, 52), calm = true},
	"radiator": {you = Vector3(45.6, 0, 50.4), her = Vector3(62, 0, 57), calm = true},
	"bedend": {you = Vector3(-24, 10.5, 54.4), her = Vector3(0, 0, 44), calm = true},
	"carchase": {you = Vector3(-33, 0, 0), her = Vector3(4, 0, 8)},
	"carpick": {you = Vector3(-10.5, 0, -1.4), her = Vector3(-8, 0, 9)},
	"cartipped": {you = Vector3(-10.5, 0, -1.4), her = Vector3(-8, 0, 9)},
	"carplay": {you = Vector3(-10.5, 0, -1.4), her = Vector3(-8, 0, 9)},
	"cartread": {you = Vector3(-10.5, 0, -1.4), her = Vector3(-8, 0, 9)},
	"carkick": {you = Vector3(-10.5, 0, -1.4), her = Vector3(-8, 0, 9)},
	"van": {you = Vector3(-10.5, 0, -1.4), her = Vector3(-8, 0, 9)},
	"lurk": {you = Vector3(-4, 0, 8), her = Vector3(-14, 0, 4)},
	"kick": {you = Vector3(-4, 0, 8), her = Vector3(-8, 0, 1)},
	"toes": {you = Vector3(-4, 0, 8), her = Vector3(-8, 0, 1)},
	"feint": {you = Vector3(-4, 0, 8), her = Vector3(-8, 0, 1)},
	"hum": {you = Vector3(12, 0, 10), her = Vector3(2, 0, -14)},
	"dumb": {you = Vector3(12, 0, 10), her = Vector3(20, 0, 22)},
	"let go": {you = Vector3(-4, 0, 8), her = Vector3(-34, 0, -14)},
	"follow": {you = Vector3(-4, 0, 8), her = Vector3(-34, 0, -14)},
	"leave": {you = Vector3(12, 0, 10), her = Vector3(20, 0, 22)},
	"flour": {you = Vector3(12, 0, 10), her = Vector3(20, 0, 22)},
	"hour": {you = Vector3(12, 0, 10), her = Vector3(20, 0, 22)},
	"back": {you = Vector3(74, 0, 64.5), her = Vector3(74, 0, 50)},
	"wait": {you = Vector3(12, 0, 10), her = Vector3(-8, 0, 2)},
	"weak": {you = Vector3(-4, 0, 8), her = Vector3(20, 0, 22)},
	"ponder": {you = Vector3(74, 0, 64.5), her = Vector3(74, 0, 46)},
	"snack": {you = Vector3(20, 0, -8), her = Vector3(10, 0, 4), calm = true},
}


## The run has just started. False if there is nothing by that name.
static func rehearse(game: Node3D, what: String, way := "") -> bool:
	if not SCENES.has(what):
		return false
	var scene: Dictionary = SCENES[what]
	var her: Friend = game.friend
	var you: Player = game.player
	her._appear(her.body.ground)
	if scene.get("calm", false):
		her.mode = Friend.Mode.CLUELESS
		her.hostile = false
	else:
		her.knows = true
	her._wait = 5.0
	var at: Vector3
	if scene.you == UNDER:
		var table: Rect2 = game.kitchen.covers[-1].rect
		at = Vector3(table.get_center().x, 0, table.get_center().y)
	else:
		at = _ground(game, scene.you * Kitchen.K)
	_come(her, scene.her * Kitchen.K, at)
	_put(you, at, her.body.ground)
	if what in UNDERFOOT:
		OutThere.new()._tread_on(her, what, way)
	else:
		OutThere.new().call("_" + what.replace(" ", "_"), game, her, you, way)
	return true


static func _come(her: Friend, from: Vector3, look: Vector3) -> void:
	var cell := her.kitchen._nearest_free(from)
	var at := Vector3(cell.x, 0, cell.y) * Kitchen.CELL
	var d := look - at
	her._place_at(at, atan2(-d.x, -d.z))
	her._set_state(Friend.State.ROUTINE)
	her.enabled = true


## Looking at `at`.
static func _put(you: Player, pos: Vector3, at: Vector3) -> void:
	var d := at - pos
	you.put(pos + Vector3(0, 0.05, 0), atan2(-d.x, -d.z))


## The top of whatever is there.
static func _ground(game: Node3D, p: Vector3) -> Vector3:
	var from := p + Vector3(0, 6.0 * Kitchen.K if p.y > 0.0 else 1.0, 0)
	var ray := PhysicsRayQueryParameters3D.create(from, p - Vector3(0, 6.0 * Kitchen.K, 0), Layers.WORLD)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if not hit.is_empty() else p


static func _sure(her: Friend, at: Vector3) -> void:
	her.suspicion.value = Suspicion.HUNT_AT
	her.suspicion.level = Suspicion.Level.HUNTING
	her.suspicion.last_known = at
	her.suspicion.unseen = 0.0


func _trick(her: Friend, id: String) -> Trick:
	for t in her.tricks:
		if t.id == id:
			return t
	return null


# --- After you -------------------------------------------------------------

func _stomp(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_sure(her, you.global_position)
	her._set_state(Friend.State.HUNT)


func _grab(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_stomp(_game, her, you, _way)


func _stare(_game: Node3D, her: Friend, you: Player, way: String) -> void:
	if way != "":
		her.pretend_chance = float(way == "pretend")
	her.only_stares = true
	_sure(her, you.global_position)
	her._set_state(Friend.State.NOTICED)


func _search(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var look := Tricks.Check.new()
	look.at = you.global_position
	her.perform(look)


## You were heard at the other end of the kitchen, so there is time before she gets to you.
func _sweep(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.sweep.at = Vector3(-36, 0.5, -24) * Kitchen.K
	her.perform(her.sweep)


## You sit there breathing. She has seen you.
func _startle(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	you.rest.soon = Rest.Kind.CALM
	her.startle.dare(her)


## Next to nothing is left of your mind, and you close your eyes.
func _feet(_game: Node3D, _her: Friend, you: Player, _way: String) -> void:
	you.mind.level = MindFeet.LOW * Mind.FULL * 0.2
	you.rest.soon = Rest.Kind.CALM
	MindFeet.at_once = true


func _ambush(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	her.wits.note(you.global_position, 4.0)
	her.perform(_trick(her, "ambush"))


func _double(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	her.wits.note(you.global_position, 4.0)
	her.perform(_trick(her, "double back"))


func _bait(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	her.wits.note(you.global_position, 4.0)
	her.perform(_trick(her, "bait"))


func _listen(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.perform(_trick(her, "listen"))


func _sock(_game: Node3D, her: Friend, you: Player, way: String) -> void:
	var trick: SockTrick = _trick(her, "sock")
	var sock: Sock = her.kitchen.smells.socks[0]
	you.put(sock.home * Vector3(1.0 * Kitchen.K, 0.05, 0), 0.0)
	you._set_prone(true, -sock.way())
	trick.sock = sock
	trick._called = true
	her.perform(trick)
	if way != "":
		trick.steps = SockTrick.PLANS[way].steps.duplicate()
	trick.steps.erase("watch")  # she might lose interest there if you lie still


func _shoes(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var trick: ShoeTrick = _trick(her, "shoes")
	var shoe: Shoe = her.kitchen.shoes[0]
	you.put(shoe.to_global(shoe.seat(0.75, 0.05)), 0.0)
	trick.shoe = shoe
	trick._found = true
	her.perform(trick)


## Her foot comes down in front of you, and then she makes something of it.
func _beside(her: Friend, you: Player, short: float) -> void:
	_sure(her, you.global_position)
	her.misses = short * Kitchen.K
	her._start_stomp()


func _kick(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_beside(her, you, 5.0)


func _toes(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_beside(her, you, 2.6)


## You have jumped to her right three times.
func _feint(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	her.lessons.dodges[1] = Lessons.ONE_SIDE
	_sure(her, you.global_position)
	her._start_stomp()
	her._feint = true


## She is sure that you live under there.
func _home(her: Friend, you: Player) -> void:
	her.theories.add(you.global_position, 0.6, "food")
	her.wits.note(you.global_position, 4.0)


func _hum(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_home(her, you)
	her.perform(her.trick_of("hum phone"))


func _dumb(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var trick: Schemes.PlayDumb = her.trick_of("play dumb")
	trick.real = you.global_position
	her.hunch.measure(her, true)
	her.perform(trick)


func _let_go(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	her.suspicion.last_known = you.global_position
	her.perform(her.trick_of("let go"))


func _follow(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	her.suspicion.last_known = you.global_position
	her.perform(her.trick_of("follow"))


func _leave(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_home(her, you)
	her.perform(her.trick_of("false leave"))


func _flour(_game: Node3D, her: Friend, you: Player, way: String) -> void:
	_home(her, you)
	if way != "read":
		her.perform(her.trick_of("flour"))
		return
	var home: Vector3 = her.theories.top().pos * Kitchen.K
	her.flour.lay(home, Wits.door_of(her.kitchen, home), her.kitchen)
	her.flour.prints = Flour.ENOUGH
	her.perform(her.trick_of("read flour"))


func _hour(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_home(her, you)
	her.perform(her.trick_of("worst hour"))


func _back(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var trick: Schemes.OtherSide = her.trick_of("other side")
	trick.at = you.global_position
	her.perform(trick)


func _wait(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var trick: Schemes.WaitOut = her.trick_of("wait out")
	trick.at = you.global_position
	her.perform(trick)


func _weak(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	you.health._set_bleed(BodyHealth.Part.L_LEG, BodyHealth.Bleed.LIGHT, true)
	her.weak_for = 240.0
	her.weak_at = you.global_position
	her.perform(her.trick_of("weak"))


func _ponder(_game: Node3D, her: Friend, you: Player, _way: String) -> void:
	her.hunch.at(her, you.global_position)
	_sure(her, you.global_position)
	her.suspicion.persistent = true
	her.suspicion.value = Suspicion.SEARCH_AT + 10.0
	her.suspicion.level = Suspicion.Level.SEARCHING
	her._patience = 60.0
	her.perform(her.trick_of("ponder"))


# --- Her chores ------------------------------------------------------------

func _boot(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.perform(_trick(her, "old boot"))


func _console(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var living: Living = game.kitchen.living
	living.pad._press(you, living.sofa, living.lounge, game.sfx)
	her.perform(_trick(her, "console"))


func _meal(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.hungry = true


func _vacuum(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.dusty = true


func _laundry(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.washing = true


func _film(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.film = true


func _bed(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.sleepy = true


func _snack(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	her.start_snack()


# --- Under her sole, and she doesn't know ----------------------------------

func _tread_on(her: Friend, id: String, way := "") -> void:
	var trick: SoleTricks.OnYou = _trick(her, id)
	trick.asked = true
	trick.way = way
	her.perform(trick)


func _phone(_game: Node3D, her: Friend, _you: Player, way: String) -> void:
	_tread_on(her, "phone", way)


func _scale(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	_tread_on(her, "scale")


func _arch(_game: Node3D, her: Friend, _you: Player, way: String) -> void:
	_tread_on(her, "arch", way)


func _asleep(_game: Node3D, her: Friend, _you: Player, _way: String) -> void:
	_tread_on(her, "asleep")


func _ticklish(_game: Node3D, her: Friend, _you: Player, way: String) -> void:
	_tread_on(her, "ticklish", way)


## Every other one of those begins the same way.
const UNDERFOOT := ["wetfloor", "flipflop", "pebble", "file", "splinter", "plaster", "cream",
	"dance", "roller", "drain", "footbath", "radiator", "bedend"]


# --- Toy cars --------------------------------------------------------------

## You sit in a car that works, and she has seen it.
func _car(game: Node3D, her: Friend, you: Player, kind: String, plan: String, place := "front", yaw := 0.6) -> Car:
	var c: Car = game.cars.one(kind)
	c.whole()
	c.freeze = true
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw), you.global_position * Vector3(1, 0, 1) + Vector3(0, 0.03, 0))
	c.enter(place)
	var t: VanTrick = game.van_trick
	t.asked = plan
	t.sure = true
	t.come(c, ["chase"] if plan == "" else ["go"])
	return c


func _carchase(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var c := _car(game, her, you, "race", "", "front", -PI / 2.0)
	c.turn_key()


func _carpick(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_car(game, her, you, "city", "pick")


func _cartipped(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	var c := _car(game, her, you, "city", "wait")
	c.global_transform = Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, 2.9), c.global_position + Vector3(0, 1.5, 0))


func _carplay(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_car(game, her, you, "race", "play")


func _cartread(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_car(game, her, you, "city", "trample")


func _carkick(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	_car(game, her, you, "race", "kick")


## You were asleep in the back.
func _van(game: Node3D, her: Friend, you: Player, way: String) -> void:
	if way == "away":
		var c := _car(game, her, you, "van", "", "bed")
		her._end_trick()
		her._set_state(Friend.State.ROUTINE)
		game.van_trick.tidy(c)
		game.hint("She has tidied the van away, with you in it.", 5.0)
		return
	var plan := {"": "", "finger": "fingers", "toilet": "toilet"}.get(way, "mouth") as String
	_car(game, her, you, "van", plan if plan != "" else ["fingers", "mouth", "toilet"].pick_random(), "bed")
	game.van_trick.doom = way if plan == "mouth" else ""


## You are in the garage, and she wants something at the mouse hole.
func _lurk(game: Node3D, her: Friend, you: Player, _way: String) -> void:
	game.cars.garage.drilled = 1.0
	game.cars.garage._open_up(true)
	game.cars.garage.door_want = 1.0
	game.nest.found = true
	game.nest.next = 0.0
	_put(you, Kitchen.HOME + Vector3(1.6, 0, -5.0), Kitchen.HOME)
