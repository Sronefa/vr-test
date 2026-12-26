class_name Needs
extends RefCounted
## Hunger, thirst and tiredness, 100 is fine and 0 is desperate.

const DAY := 1800.0  # seconds
const PER_DAY := {"food": 70.0, "water": 100.0, "energy": 80.0}
const DESPERATE := 120.0  # seconds at zero food or water before it kills
const GIVES := {
	"crumb": {"food": 25.0},
	"tiny": {"food": 3.0},
	"stale": {"food": 18.0},
	"sugar": {"food": 25.0, "energy": 10.0},
	"cheese": {"food": 60.0},
	"chocolate": {"food": 45.0, "energy": 20.0},
	"water": {"water": 40.0},
	"grape": {"food": 12.0, "water": 15.0},
	"popcorn": {"food": 9.0, "water": -3.0},
	"biscuit": {"food": 25.0, "water": -5.0},
	"sweat": {"water": 25.0},
	"grime": {"food": 15.0},
	"leftover": {"food": 20.0},
	"solecrumb": {"food": 18.0},
	"saliva": {"water": 30.0},
	"real_apple": {"food": 28.0, "water": 8.0},
	"foul_apple": {"food": 20.0, "water": 8.0},
	"real_cheese": {"food": 40.0},
	"foul_cheese": {"food": 32.0},
	"real_cake": {"food": 35.0},
	"foul_cake": {"food": 27.0},
	"real_egg": {"food": 30.0},
	"foul_egg": {"food": 22.0},
}
const RISK := {"stale": 0.5, "solecrumb": 0.3, "foul_apple": 0.3, "foul_cheese": 0.3, "foul_cake": 0.3, "foul_egg": 0.3}  # chance of food poisoning

var level := {"food": 80.0, "water": 70.0, "energy": 100.0}
var sick := 0.0  # seconds of food poisoning left
var failing := 0.0  # seconds spent with nothing left
var failing_from := ""


func tick(dt: float) -> void:
	for k: String in level:
		level[k] = maxf(0.0, level[k] - PER_DAY[k] / DAY * dt)
	if sick > 0.0:
		sick -= dt
		level.water = maxf(0.0, level.water - 0.35 * dt)
	failing_from = "thirst" if level.water <= 0.0 else ("hunger" if level.food <= 0.0 else "")
	failing = failing + dt if failing_from != "" else 0.0


func dying() -> bool:
	return failing >= DESPERATE


## `share` is how much of it was left.
func consume(kind: String, share := 1.0) -> void:
	for k: String in GIVES[kind]:
		level[k] = clampf(level[k] + GIVES[kind][k] * share, 0.0, 100.0)


## Old or dirty food fills you a little, and sometimes poisons you.
func risk(kind: String, luck: float) -> bool:
	if luck < RISK.get(kind, 0.0):
		sick = 75.0
		return true
	return false


func sleep() -> void:
	sick = 0.0
	level.food = maxf(5.0, level.food - 20.0)
	level.water = maxf(5.0, level.water - 25.0)
	level.energy = 100.0


## What is left of the player's stamina.
func strength() -> float:
	return (0.5 if sick > 0.0 else 1.0) * lerpf(0.4, 1.0, clampf(level.food / 40.0, 0.0, 1.0)) * lerpf(0.5, 1.0, clampf(level.energy / 30.0, 0.0, 1.0))
