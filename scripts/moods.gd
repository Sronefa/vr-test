class_name Moods
extends RefCounted
## How she feels about you today, and what that does to the hunt. The same mood goes into the
## dollhouse with you and comes out again. It never makes her cleverer or more stupid, only
## faster, crueler, more patient or more quiet. You can tell it from her steps, her humming,
## her doors and her face, and from nothing else.
##
## `friend.moods`, new in every run. Within a run, escapes are never forgotten.

enum { FINE, BORED, ANGRY, OBSESSED }
const NAMES := ["fine", "bored", "angry", "obsessed"]
const LIMIT := 0.55  # from here on a feeling is her mood
const DULL := 0.4  # days without anything happening until she is bored
const COOLS := 1.1  # days until the worst anger is gone
const OVER := 20.0  # seconds without a trace of you after which a chase is over
const LEAST := 1.5  # seconds she must have had you before her eyes for it to be one
const ALWAYS := 4  # escapes after which she can't think of anything else
const LOSSES := [5, 5, 2, 1]  # chases she lets you win before it costs you a limb, by mood
const TALES := 12
## Which tricks go with which mood, for fine, bored, angry and obsessed. All others count 1.
const SUITS := {
	"flour": [2.2, 0.8, 0.3, 1.2], "read flour": [1.0, 1.0, 1.0, 1.0], "ambush": [1.8, 0.6, 0.3, 1.6], "worst hour": [1.8, 0.7, 0.4, 2.0], "hum phone": [1.0, 1.5, 0.4, 1.8],
	"bait": [0.7, 3.0, 0.3, 0.6], "play dumb": [0.6, 3.0, 0.1, 1.0], "let go": [0.5, 3.0, 0.05, 0.8], "double back": [0.8, 1.6, 0.6, 1.0],
	"check": [1.0, 0.7, 3.5, 1.4], "listen": [1.0, 0.8, 0.3, 2.0], "weak": [1.0, 1.0, 1.6, 1.6],
}
## How much each thing you do annoys her.
const ANNOYS := {"food": 0.2, "bait": 0.25, "figure": 0.6, "moved": 0.05, "blood": 0.0, "hair": 0.05}

var boredom := 0.2
var anger := 0.0
var obsession := 0.0
var escapes := 0  # out of the places she keeps you in
var losses := 0  # chases she has lost since she last took it out on you
var tales: Array = []  # [how, room, day] of all of those, for when she counts them out
var ways := {}  # where you got out: how often
var brave := 0.0  # what she takes you for, from what she saw you do
var scared := 0.0
var obedient := 0.0
var last_time := ["", ""]  # what she did with you, and how you took it: obeyed, refused, pried or ""
var _chase := 0.0  # seconds she has seen you in this one
var _since := 0.0  # seconds that it has been over
var _climbed := 0.0
var _hums := 20.0


func now() -> int:
	if escapes >= ALWAYS:
		return OBSESSED
	if anger > LIMIT and anger >= obsession:
		return ANGRY
	if obsession > LIMIT:
		return OBSESSED
	return BORED if boredom > LIMIT else FINE


static func suits(mood: int, id: String) -> float:
	return SUITS[id][mood] if SUITS.has(id) else 1.0


func is_now(what: int) -> bool:
	return now() == what


func words() -> String:
	return NAMES[now()]


# --- What it does -------------------------------------------------------------

## Times as fast as usual when she is after you.
func haste() -> float:
	return [1.0, 0.95, 1.22, 1.06][now()]


## Times as long as usual that she searches. Every escape adds to it.
func patience() -> float:
	return [1.0, 0.8, 1.5, 6.0][now()] * (1.0 + 0.3 * mini(escapes, ALWAYS))


## An angry woman listens less.
func ears() -> float:
	return 0.7 if now() == ANGRY else 1.0


## Seconds between two of her tricks, as a share of the usual ones.
func rest() -> float:
	return [1.0, 0.7, 0.8, 0.45][now()]


## Not a sound, and none of her chores.
func silent() -> bool:
	return now() == OBSESSED


## How far she goes when she has you, 0 to 1.
func cruel() -> float:
	return clampf(0.16 * escapes + [0.0, 0.15, 0.5, 0.35][now()], 0.0, 1.0)


## How many chases she has let you win and won't any more.
func due() -> bool:
	return losses >= LOSSES[now()]


# --- What makes it ------------------------------------------------------------

func annoy(much: float) -> void:
	# After two escapes there isn't much left to try.
	anger = minf(1.0, anger + much * (1.5 if escapes >= 2 else 1.0))
	boredom = maxf(0.0, boredom - much)


func found(kind: String) -> void:
	annoy(ANNOYS.get(kind, 0.05))


## She had you, nearly.
func nearly(much := 0.35) -> void:
	obsession = minf(1.0, obsession + much)
	boredom = 0.0


## You got out of `place`. The first time she is almost amused.
func escaped(place: String) -> void:
	escapes += 1
	ways[place] = int(ways.get(place, 0)) + 1
	boredom = 0.0
	annoy(0.15 if escapes == 1 else 0.45)
	if escapes >= ALWAYS:
		obsession = 1.0


func caught() -> void:
	_chase = 0.0
	_climbed = 0.0
	obsession = maxf(0.0, obsession - 0.3)
	boredom = maxf(0.0, boredom - 0.4)


## She has taken a limb for them, so she counts again from the start.
func settled() -> void:
	losses = 0
	tales.clear()
	anger = maxf(0.0, anger - 0.5)


func slept() -> void:
	obsession = 0.0
	anger *= 0.6
	boredom *= 0.7


## While you are free and she is about.
func tick(her: Friend, dt: float) -> void:
	if not her.hostile:
		return
	anger = maxf(0.0, anger - dt / (COOLS * Needs.DAY))
	var level := her.suspicion.level
	if level >= Suspicion.Level.SEARCHING:
		boredom = maxf(0.0, boredom - dt / 60.0)
	elif not her.away and not her.in_bed():
		boredom = minf(1.0, boredom + dt / (DULL * Needs.DAY) * (LIMIT + 0.05))
	_follow_chase(her, dt)
	_be_heard(her, dt)


func _follow_chase(her: Friend, dt: float) -> void:
	if level_of(her) == Suspicion.Level.HUNTING and her.knows:
		_since = 0.0
		if her.sees_player > 0.0:
			_chase += dt
			var to_her := (her.body.ground - her.player.global_position).normalized()
			if her.player.velocity.dot(to_her) > 1.5:
				saw("brave", 0.12 * dt)  # you walk up to her
			_climbed += dt if her.player.global_position.y > 1.5 else 0.0
			return
	if _chase <= 0.0:
		return
	_since += dt
	if _since < OVER:
		return
	if _chase >= LEAST:
		losses += 1
		tales.append(["climbed" if _climbed > _chase * 0.4 else "ran", Kitchen._between_walls(her.suspicion.last_known), her.past.day])
		if tales.size() > TALES:
			tales.pop_front()
		her.past.note("got_away")
		annoy(0.12)
		nearly(0.15)
	_chase = 0.0
	_climbed = 0.0


static func level_of(her: Friend) -> int:
	return her.suspicion.level


## Her mood, for whoever listens. When all is well she hums at her chores (see Soundscape),
## when it is dull she yawns and sighs, and when she is cross she growls. When there is nothing
## to hear at all, be careful.
func _be_heard(her: Friend, dt: float) -> void:
	if her.state != Friend.State.ROUTINE or her.trick != null or her.away:
		return
	_hums -= dt
	if _hums > 0.0 or not her.quiet(3.0):
		return
	_hums = her.rng.randf_range(22.0, 60.0)
	match now():
		BORED: her.voice.utter(["tired", "yawn"][her.rng.randi() % 2])
		ANGRY: her.voice.utter(["annoyed", "growl"][her.rng.randi() % 2], 3.0)


# --- What she takes you for -----------------------------------------------------

## Something she saw you do: "brave", "scared" or "obedient". The others fade a little.
func saw(what: String, much := 0.2) -> void:
	for one: String in ["brave", "scared", "obedient"]:
		var v: float = get(one)
		set(one, minf(1.0, v + much) if one == what else maxf(0.0, v - much * 0.4))


## What she takes you for, or "" while she hasn't made up her mind.
func you() -> String:
	var best := ""
	var most := 0.35
	for one: String in ["brave", "scared", "obedient"]:
		if get(one) > most:
			most = get(one)
			best = one
	return best


## The limb that helped you most: "leg" if you ran, "arm" if you climbed.
func to_blame() -> String:
	var climbs := tales.filter(func(t: Array) -> bool: return t[0] == "climbed").size()
	return "arm" if climbs * 2 > tales.size() else "leg"


func to_dict() -> Dictionary:
	return {boredom = boredom, anger = anger, obsession = obsession, escapes = escapes, losses = losses, tales = tales.duplicate(true),
		ways = ways.duplicate(), brave = brave, scared = scared, obedient = obedient, last_time = last_time.duplicate()}


func from_dict(d: Dictionary) -> void:
	for what: String in d:
		set(what, d[what])
