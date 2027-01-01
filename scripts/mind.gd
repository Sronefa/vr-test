class_name Mind
extends RefCounted
## Smell and what it does to the player's head. The smell blurs vision and saps
## stamina at once; staying in it wears the mind down. A broken mind can't walk out
## of the smell, and has no strength left if it is taken away.

const FULL := 200.0  # points in a whole mind
const SAFE := 0.2  # smell the mind can stand for good
const WEAR := 4.0  # points a second in the worst smell, at most
const HEAL := 0.3  # points a second in clean air
const WHOLE_AGAIN := 15.0  # points that end the broken state
const BLACKOUT := 45.0  # seconds broken in the smell before passing out
const SCAR := 25.0  # taken off the maximum by every blackout, for good
const LAST_BLACKOUT := 6
const CRAVED := 60.0  # where clean air leaves a mind that misses the smell
const PAIN := 0.9  # points given back for each point of health lost
const CLEAN := 0.03  # less smell than this is clean air to someone who craves it
const VILE := {"sweat": 22.0, "grime": 16.0, "leftover": 14.0, "solecrumb": 18.0, "saliva": 14.0,
	"foul_apple": 10.0, "foul_cheese": 10.0, "foul_cake": 10.0, "foul_egg": 10.0}  # food that costs you some of your mind

## What a blackout leaves behind for good, one each time.
enum Scar { STEPS, SHAKING, CRAVING, VOICE, DRAWN }
const SCAR_TEXT := {
	Scar.STEPS: "You hear her walking. Even when she isn't.",
	Scar.SHAKING: "Your hands won't stop shaking.",
	Scar.CRAVING: "The clean air feels wrong. You miss the smell.",
	Scar.VOICE: "Her voice sounds kind now. Your heart no longer warns you.",
	Scar.DRAWN: "When you stand still, your feet know a way to her.",
}

var level := FULL
var most := FULL
var blackouts := 0
var smell := 0.0  # 0 clean air, 1 the worst there is
var broken := false
var broken_for := 0.0
var scars: Array[int] = []
var numb := 0.0  # pain helps less each time, until you sleep


## `grief` is what wears you down wherever you are, in points a second. `share` is how much
## of it all gets to you, and `mends` how much good clean air does you.
func tick(dt: float, strength: float, grief := 0.0, share := 1.0, mends := 1.0) -> void:
	smell = move_toward(smell, strength, dt * 0.6)
	if smell > SAFE:
		level = maxf(0.0, level - (smell - SAFE) / (1.0 - SAFE) * WEAR * share * dt)
	elif Scar.CRAVING in scars and smell < CLEAN:
		level = move_toward(level, minf(most, CRAVED), 0.12 * dt)
	elif grief <= 0.0:
		level = minf(most, level + HEAL * mends * dt)
	level = maxf(0.0, level - grief * share * dt)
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
	var left := Scar.values().filter(func(s: int) -> bool: return s not in scars)
	if left.size() > 1:
		left.erase(Scar.DRAWN)  # always the last of them
	if blackouts < LAST_BLACKOUT and not left.is_empty():
		scars.append(left[randi() % left.size()])
	most = FULL - SCAR * mini(blackouts, LAST_BLACKOUT)
	level = most
	broken = false
	broken_for = 0.0
	smell = 0.0
	return blackouts >= LAST_BLACKOUT


## Sharp pain clears the head, but never past what the scars have left of it.
func pain(lost: float) -> void:
	if blackouts >= LAST_BLACKOUT or lost <= 0.0:
		return
	var back := lost * PAIN / (1.0 + numb / 30.0)
	numb += back
	level = minf(most, level + back)
	if level >= WHOLE_AGAIN:
		broken = false
		broken_for = 0.0


## Something that does you good. It can also mend a broken mind.
func soothe(points: float) -> void:
	if blackouts >= LAST_BLACKOUT:
		return
	level = minf(most, level + points)
	if level >= WHOLE_AGAIN:
		broken = false
		broken_for = 0.0


func hurt(points: float) -> void:
	level = maxf(0.0, level - points)
	if level <= 0.0:
		broken = true  # even in clean air


func sleep() -> void:
	numb = 0.0
	level = minf(most, level + 80.0)
	smell = 0.0


## From 0 to 1, of a mind without scars.
func share() -> float:
	return level / FULL


## What is left of the player's stamina.
func strength() -> float:
	if broken and smell <= SAFE:
		return 0.0
	return lerpf(1.0, 0.4, smell)


## How strongly something smells from `distance`, where it can be smelled up to `reach`.
static func fade(source: float, distance: float, reach: float) -> float:
	return source * clampf(1.0 - distance / reach, 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"full": FULL, "level": level, "most": most, "blackouts": blackouts, "scars": scars}


func from_dict(d: Dictionary) -> void:
	# Runs saved before the bar was twice as long say nothing about its length.
	var longer: float = FULL / d.get("full", 100.0)
	level = d.level * longer if d.has("level") else level
	most = d.most * longer if d.has("most") else most
	blackouts = d.get("blackouts", blackouts)
	scars.assign(d.get("scars", []))
