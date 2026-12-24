class_name Marks
extends RefCounted
## What she has put on you: filth on your outfit, and things that say you are hers.
## All of it wears your mind down until it is gone. Your own clothes stay on underneath.

const HALF_DAY := Needs.DAY / 2.0
## Points of mind a second at full strength. A day has 1800 seconds.
const GRIEF := {"saliva": 0.05, "snot": 0.07, "dirt": 0.05, "costume": 0.05, "collar": 0.03, "bell": 0.01}
const DIRT_GROWS := 0.13  # added to that after a day in it
const REEK := Vector2(0.14, 0.4)  # how her dirt smells on you, at first and after a day
const MOCKERY := 4.0  # points each time she laughs at you
const CUT := 3.0  # metres of sawing through a thread
const PULL := 5.0  # metres of pulling to get out of the costume

var saliva := 0.0  # dries over half a day
var snot := 0.0  # only water takes it off
var dirt := 0.0  # wiped off her feet; only water, and it gets worse
var dirt_age := 0.0  # days
var bell := false  # on your right ankle
var collar := false
var costume := false
var bell_cut := 0.0
var collar_cut := 0.0
var undone := 0.0


func tick(dt: float) -> void:
	saliva = maxf(0.0, saliva - dt / HALF_DAY)
	if dirt > 0.0:
		dirt_age += dt / Needs.DAY


func messy() -> bool:
	return maxf(saliva, maxf(snot, dirt)) > 0.02


func smear(what: String, amount := 1.0) -> void:
	if what == "dirt" and dirt <= 0.0:
		dirt_age = 0.0
	set(what, maxf(get(what), clampf(amount, 0.0, 1.0)))


## Points of mind lost every second.
func grief() -> float:
	var out: float = GRIEF.saliva * ceilf(saliva) * maxf(saliva, 0.4) + GRIEF.snot * snot
	if dirt > 0.0:
		out += dirt * (GRIEF.dirt + DIRT_GROWS * minf(dirt_age, 1.5))
	for what: String in ["costume", "collar", "bell"]:
		if get(what):
			out += GRIEF[what]
	return out


## You can't walk away from this one.
func reek() -> float:
	return lerpf(REEK.x, REEK.y, clampf(dirt_age, 0.0, 1.0)) * dirt


## Water: about one drop for spit or snot, two for the dirt of her feet.
func rinse(amount: float) -> void:
	saliva = maxf(0.0, saliva - amount)
	snot = maxf(0.0, snot - amount)
	dirt = maxf(0.0, dirt - amount * 0.5)
	if dirt < 0.03:
		dirt = 0.0


func sleep() -> void:
	saliva = 0.0
	if dirt > 0.0:
		dirt_age += 0.3


## How much easier you are to see.
func bright() -> float:
	return 1.6 if costume else 1.0


## The bell rings when you hurry, the costume rustles all the time.
func noise(running: bool) -> float:
	return (0.45 if running else 0.06) * float(bell) + 0.1 * float(costume)


func to_dict() -> Dictionary:
	return {"saliva": saliva, "snot": snot, "dirt": dirt, "dirt_age": dirt_age, "bell": bell, "collar": collar, "costume": costume}


func from_dict(d: Dictionary) -> void:
	for key: String in to_dict():
		set(key, d.get(key, get(key)))
