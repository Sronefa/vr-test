class_name Plan
extends RefCounted
## What she is up to: two to four of her tricks with one goal, to catch you or to find out where
## you live. Between her chores she does the next step instead of whatever comes to mind. When
## something happens that she didn't count on, she thinks again. `friend.plan`

const PULLS_BACK := 7.0  # seconds after a hunt until she gets to work
const EVENING := 0.62  # share of the day from which she would rather do it while you sleep
const NAMES := {"flour": "lay flour", "read flour": "read the flour", "hum phone": "humming phone", "worst hour": "wait at your hour",
	"ambush": "ambush", "double back": "double back", "false leave": "pretend to go out", "bait": "bait", "let go": "let you go home", "check": "look there"}

var goal := ""  # "find your nest", "catch you", or "" while she has none
var steps: Array = []  # ids of tricks
var changed := ""  # why the last one came to nothing
var made := 0
var _busy := ""


func make(her: Friend) -> void:
	steps.clear()
	goal = ""
	if not her.knows or not her.clever():
		return
	var luck := her.rng
	var likes := func(ids: Array) -> String: return _liked(her, ids)
	if not her.nest_known and not her.theories.proven():
		goal = "find your nest"
		if her.flour.on:
			steps = ["read flour", likes.call(["hum phone", "worst hour", "ambush"])]
		elif not her.theories.untested().is_empty():
			steps = ["flour", "read flour", likes.call(["hum phone", "worst hour", "ambush"])]
		elif her.wits.total() > 1.0:
			steps = [likes.call(["bait", "double back"]), likes.call(["ambush", "worst hour"])]
		else:
			goal = ""
			return
	else:
		goal = "catch you"
		var first: String = likes.call(["hum phone", "double back", "bait"])
		steps = [first, likes.call(["worst hour", "ambush"])]
		if luck.randf() < 0.4:
			steps.append(likes.call(["bait", "hum phone", "double back"]))
	steps = steps.filter(func(s: String) -> bool: return s != "")
	made += 1


## Of these the one she likes best in her mood, that hasn't just failed.
func _liked(her: Friend, ids: Array) -> String:
	var best := ""
	var most := 0.0
	for id: String in ids:
		var w := her.lessons.weight(id, her.past.day) * Moods.suits(her.moods.now(), id) * her.rng.randf_range(0.7, 1.3)
		w *= 0.4 if id == her.wits.last else 1.0 if her.wits.used.has(id) else 1.5
		if w > most:
			most = w
			best = id
	return best


## The next step as a trick, or null if it isn't time for it.
func next(her: Friend) -> Trick:
	if steps.is_empty():
		make(her)
	while not steps.is_empty():
		var id: String = steps[0]
		if id == "flour" and her.flour.on:
			steps.pop_front()
			continue
		if id == "read flour" and not her.flour.on:
			steps.pop_front()
			continue
		if id == "read flour" and her.flour.age < Flour.WAITS:
			return null
		if id == "flour" and her.wits.hour > EVENING and her.rng.randf() < 0.8:
			return null  # tonight
		var t := her.trick_of(id)
		steps.pop_front()
		if id == her.wits.last:
			return null  # the same twice running, and you would know what comes
		if t != null and t.appeal(her) > 0.0:
			_busy = id
			return t
	return null


## Something she didn't count on.
func upset(why: String) -> void:
	if goal == "":
		return
	changed = why
	goal = ""
	steps.clear()


## While you sleep she gets on with it.
func night(her: Friend) -> void:
	if steps.is_empty():
		make(her)
	if not steps.is_empty() and steps[0] == "flour":
		var t := her.theories.untested()
		steps.pop_front()
		if not t.is_empty() and not her.flour.on:
			her.flour.lay(t.pos * Kitchen.K, Wits.door_of(her.kitchen, t.pos * Kitchen.K), her.kitchen)
	her.flour.age += Flour.WAITS


func words() -> String:
	if goal == "":
		return "none" if changed == "" else "none (%s)" % changed
	return "%s: %s" % [goal, " > ".join(steps.map(func(s: String) -> String: return NAMES.get(s, s)))] if not steps.is_empty() else goal


func to_dict() -> Dictionary:
	return {goal = goal, steps = steps.duplicate(), changed = changed, made = made}


func from_dict(d: Dictionary) -> void:
	for what: String in d:
		set(what, d[what])
