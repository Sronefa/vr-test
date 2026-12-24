class_name PinState
extends RefCounted
## What happens while the player is alive under her foot.
## Struggle to slip out, lie still to play dead, or stab the foot.

enum Outcome { NONE, ESCAPED, RELEASED, CAPTURED, KILLED }

const STRUGGLE_NEEDED := 6.0  # metres of hard pulling
const STILL_SPEED := 0.15
const PLAY_DEAD_TIME := 4.0
const HOSTILE_TIME := 9.0

var hostile: bool
var elapsed := 0.0
var struggle := 0.0
var still := 0.0
var duration: float
## Chance that a hostile giantess keeps the player instead of finishing them.
var keep_chance := 0.7
var _rng: RandomNumberGenerator


func _init(is_hostile: bool, rng: RandomNumberGenerator) -> void:
	hostile = is_hostile
	_rng = rng
	duration = HOSTILE_TIME if hostile else rng.randf_range(2.0, 4.0)


## hand_speed: how fast the player is moving their hands, in m/s.
func tick(dt: float, hand_speed: float, stabbed := false) -> Outcome:
	elapsed += dt
	if stabbed:
		return Outcome.ESCAPED
	if hand_speed < STILL_SPEED:
		still += dt
	else:
		still = 0.0
		if hand_speed > 0.8:
			struggle += minf(hand_speed, 3.0) * dt
	if struggle >= STRUGGLE_NEEDED:
		return Outcome.ESCAPED
	if not hostile:
		return Outcome.RELEASED if elapsed >= duration else Outcome.NONE
	# She only falls for it if the player went limp early enough.
	if still >= PLAY_DEAD_TIME and elapsed < duration:
		return Outcome.RELEASED
	if elapsed >= duration:
		return Outcome.CAPTURED if _rng.randf() < keep_chance else Outcome.KILLED
	return Outcome.NONE
