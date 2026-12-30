class_name Suspicion
extends RefCounted
## How sure she is that something small is in her kitchen.

enum Level { CALM, CURIOUS, SEARCHING, HUNTING }

const CURIOUS_AT := 25.0
const SEARCH_AT := 60.0
const HUNT_AT := 100.0
const LOSE_TIME := 5.0

var value := 0.0
var level := Level.CALM
var last_known := Vector3.ZERO
var unseen := 0.0
var hold := 0.0  # seconds for which she stands still and listens, so doubt does not fade
var persistent := false  # she is searching on purpose, so doubt does not fade


## visibility: 0 (hidden) to 1 (in plain view).
func see(visibility: float, pos: Vector3, dt: float) -> void:
	if visibility <= 0.0:
		return
	value = minf(HUNT_AT, value + visibility * 70.0 * dt)
	last_known = pos
	unseen = 0.0


func hear(loudness: float, pos: Vector3) -> void:
	if level == Level.HUNTING:
		if unseen > 0.5:
			last_known = pos
		return
	# Noise alone makes her search, but she needs to see the player to hunt.
	value = clampf(value + loudness * 45.0, value, maxf(value, HUNT_AT - 10.0))
	last_known = pos


## She knows of something, without having seen you.
func know(pos: Vector3, at_least: float) -> void:
	if level == Level.HUNTING and unseen < 0.5:
		return
	if level != Level.HUNTING:
		value = maxf(value, minf(at_least, HUNT_AT - 10.0))
	last_known = pos


func tick(dt: float) -> Level:
	unseen += dt
	hold = maxf(0.0, hold - dt)
	if level == Level.HUNTING:
		if unseen > LOSE_TIME:
			value = HUNT_AT - 15.0
			level = Level.SEARCHING
		return level
	if unseen > 1.0 and not persistent and hold <= 0.0:
		value = maxf(0.0, value - 5.0 * dt)
	if value >= HUNT_AT:
		level = Level.HUNTING
	elif value >= SEARCH_AT:
		level = Level.SEARCHING
	elif value >= CURIOUS_AT:
		level = Level.CURIOUS
	else:
		level = Level.CALM
	return level


func calm() -> void:
	value = 0.0
	hold = 0.0
	persistent = false
	level = Level.CALM
