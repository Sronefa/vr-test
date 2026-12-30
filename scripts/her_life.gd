class_name HerLife
extends RefCounted
## When she does what on a day. The habits are the same every day and different in every run, so
## you can learn them, and she can use them against you. What she needs moves them: when she is
## bored she eats earlier, and when she is obsessed with you she forgets half of it.
##
## Game asks for the times. A new habit is one line in USUAL. `friend.life`

## Shares of the day, and by how much of it a run can differ.
const USUAL := {
	"breakfast": [0.04, 0.02], "lunch": [0.3, 0.05], "dinner": [0.6, 0.05],
	"morning show": [0.13, 0.03], "evening show": [0.67, 0.035],
	"wash": [0.2, 0.02], "post": [0.25, 0.02], "errand": [0.51, 0.05], "vacuum": [0.45, 0.03],
	"bed": [0.8, 0.03], "snack": [0.9, 0.03],
}
const EARLY := 0.03  # of the day, when she is bored
const LATE := 0.06
const APART := 0.03  # at least, between two of them

var times := {}
var outs := 0  # how often she has gone out at that time and really was out
var _done: Array = []
var skipped: Array = []  # what she has let go of today because of you


func _init() -> void:
	for what: String in USUAL:
		times[what] = USUAL[what][0]


## Her habits in this run.
func roll(rng: RandomNumberGenerator) -> void:
	for what: String in USUAL:
		times[what] = USUAL[what][0] + rng.randf_range(-1.0, 1.0) * USUAL[what][1]
	var order := times.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return times[a] < times[b])
	for i in range(1, order.size()):
		times[order[i]] = maxf(times[order[i]], times[order[i - 1]] + APART * 0.5)


func at(what: String) -> float:
	return times[what]


## Whether it is time for it now. `clock` and `step` are shares of the day. What she needs
## brings it forward: bored, she eats and sits down earlier. Obsessed, she can't sleep.
func due(what: String, clock: float, step: float, her: Friend) -> bool:
	if what in _done:
		return false
	var t: float = times[what]
	if what == "bed" and her.hostile and her.moods.is_now(Moods.OBSESSED):
		t += LATE
	var early := her.hostile and her.moods.is_now(Moods.BORED) and what in ["lunch", "dinner", "evening show"] and clock >= t - EARLY and clock < t
	if not early and not (clock < t and clock + step >= t):
		return false
	_done.append(what)
	return true


func meals() -> Array:
	return [times.breakfast, times.lunch, times.dinner]


func shows() -> Array:
	return [times["morning show"], times["evening show"]]


## Whether she drops this chore because she has you on her mind.
func drops(her: Friend, what: String) -> bool:
	if not her.hostile or not her.moods.silent() or what in ["dinner", "bed"]:
		return false
	skipped.append(what)
	return true


func new_day() -> void:
	skipped.clear()
	_done.clear()


func to_dict() -> Dictionary:
	return {times = times.duplicate(), outs = outs}


func from_dict(d: Dictionary) -> void:
	times.merge(d.get("times", {}), true)
	outs = d.get("outs", 0)
