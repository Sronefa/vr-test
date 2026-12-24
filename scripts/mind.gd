class_name Mind
extends RefCounted
## Smell and what it does to the player's head. The smell blurs vision and saps
## stamina at once; staying in it wears the mind down. A broken mind can't walk out
## of the smell, and has no strength left if it is taken away.

const SAFE := 0.2  # smell the mind can stand for good
const WEAR := 4.0  # points a second in the worst smell, at most
const HEAL := 0.3  # points a second in clean air
const WHOLE_AGAIN := 15.0  # points that end the broken state
const BLACKOUT := 45.0  # seconds broken in the smell before passing out
const SCAR := 25.0  # taken off the maximum by every blackout, for good
const LAST_BLACKOUT := 3

var level := 100.0
var most := 100.0
var blackouts := 0
var smell := 0.0  # 0 clean air, 1 the worst there is
var broken := false
var broken_for := 0.0


func tick(dt: float, strength: float) -> void:
	smell = move_toward(smell, strength, dt * 0.6)
	if smell > SAFE:
		level = maxf(0.0, level - (smell - SAFE) / (1.0 - SAFE) * WEAR * dt)
	else:
		level = minf(most, level + HEAL * dt)
	if level <= 0.0:
		broken = true
	elif level >= WHOLE_AGAIN:
		broken = false
	broken_for = broken_for + dt if broken and smell > SAFE else 0.0


func passing_out() -> bool:
	return broken_for >= BLACKOUT


## True when this blackout was the last one.
func black_out() -> bool:
	blackouts += 1
	most = 100.0 - SCAR * mini(blackouts, LAST_BLACKOUT)
	level = most
	broken = false
	broken_for = 0.0
	smell = 0.0
	return blackouts >= LAST_BLACKOUT


func sleep() -> void:
	level = minf(most, level + 40.0)
	smell = 0.0


## What is left of the player's stamina.
func strength() -> float:
	if broken and smell <= SAFE:
		return 0.0
	return lerpf(1.0, 0.4, smell)


## How strongly something smells from `distance`, where it can be smelled up to `reach`.
static func fade(source: float, distance: float, reach: float) -> float:
	return source * clampf(1.0 - distance / reach, 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"level": level, "most": most, "blackouts": blackouts}


func from_dict(d: Dictionary) -> void:
	level = d.get("level", level)
	most = d.get("most", most)
	blackouts = d.get("blackouts", blackouts)
