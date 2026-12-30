class_name Ears
extends RefCounted
## What she hears of you, and how much it tells her. Everything that makes a noise calls
## Player.sound() with one of KINDS, so how loud something is to her is decided here and
## nowhere else. A new noise is one new line.
##
## Distances are in the player's own metres. In bed other rules count, see Bed.hear().

enum { SILENT, STEP, QUIET, MEDIUM, ROOM, LOUD }  # how loud
enum { NOTHING, WAY, SPOT }  # what it tells her

## ROOM is heard in the whole room, LOUD in the whole house.
const REACH := {SILENT: 0.0, STEP: 5.0, QUIET: 15.0, MEDIUM: 55.0, ROOM: 0.0, LOUD: INF}
const CAREFUL := 2.0  # times as far while she rests, or has become careful
const SAME := 2.0  # seconds of silence after which it is another noise
const GOES_ON := 5.0  # a noise that lasts this long gives you away
const AGAIN := 60.0  # and so does a second one within this time
const OVER_IT := 110.0  # how far something as loud as a room carries against her television

const KINDS := {
	# How you move
	"crawl": SILENT, "sneak": SILENT, "walk": STEP, "hop": STEP, "run": MEDIUM, "run laden": ROOM, "bell": ROOM,
	"slip": MEDIUM, "fall": MEDIUM, "long fall": LOUD, "hook": QUIET, "paper": QUIET, "paper, slowly": STEP,
	"splash": MEDIUM, "door hits you": MEDIUM,
	# You yourself
	"breath": QUIET, "gasp": MEDIUM, "groan": QUIET, "groan, covered": STEP, "retch": MEDIUM, "retch, covered": QUIET,
	"cough": MEDIUM, "hum": QUIET,
	# What you step on, touch and handle
	"cereal": ROOM, "cereal, crawling": QUIET, "gum": QUIET, "pin": QUIET, "doormat": QUIET, "costume": QUIET, "match": QUIET,
	"trap": ROOM, "shock": ROOM, "wrong code": MEDIUM, "jingle": MEDIUM, "television": MEDIUM, "broken figure": QUIET, "toothbrush": QUIET,
	"roll": QUIET, "roll, softly": STEP, "drag": QUIET, "drag, fast": MEDIUM, "unplug": QUIET, "unplug, fast": MEDIUM,
	# What comes down
	"drop": LOUD, "letter": QUIET, "catalogue": MEDIUM, "umbrella": LOUD, "tower": LOUD,
	# The nest
	"printer": QUIET, "show": STEP, "music": QUIET,
	# The cars
	"car": QUIET, "car, fast": MEDIUM, "engine": QUIET, "horn": ROOM, "boost": MEDIUM, "car bump": QUIET, "car hit": MEDIUM,
	"car crash": LOUD, "door": QUIET, "repair": QUIET,
}

## Things that make a noise by themselves, where you don't have to be. The second time she comes
## to one and finds nobody, she looks for the place it was sent from.
const THINGS := ["drop", "trap", "umbrella", "car", "car, fast", "car bump", "car hit", "car crash"]

var last := ""  # what she heard last
var told := NOTHING
var ago := INF  # seconds
var _since := INF  # seconds since one of the MEDIUM ones
var _lasts := 0.0  # how long that has been going on
var _first := false  # and whether it is the first she heard


func tick(dt: float) -> void:
	ago += dt
	_since += dt


## `far` is how far she is, `room` whether you are in the same one, `next` whether in the one
## beside it. `careful` doubles what she hears, `drowned` is the share that her television takes.
func hear(what: String, far: float, room: bool, next: bool, careful: bool, drowned := 0.0) -> int:
	var level: int = KINDS.get(what, MEDIUM)
	var more := (CAREFUL if careful else 1.0) * (1.0 - drowned)
	var heard: bool
	match level:
		LOUD: heard = true
		ROOM: heard = (room or careful and next) and (drowned == 0.0 or far < OVER_IT * more)
		_: heard = far < REACH[level] * more
	if not heard:
		return NOTHING
	ago = 0.0
	last = what
	told = SPOT
	if level == MEDIUM:
		if _since < SAME:
			_lasts += _since
		else:
			_first = _since > AGAIN
			_lasts = 0.0
		_since = 0.0
		# The first one only makes her turn her head, until it has gone on for too long.
		if _first and _lasts < GOES_ON:
			told = WAY
	return told


## A new noise, and not one that has been going on.
func starts() -> bool:
	return _lasts == 0.0


## Something she heard that doesn't come through hear().
func note(what: String) -> void:
	last = what
	told = SPOT
	ago = 0.0


## What it says about a noise on the cheat page.
func words() -> String:
	return "nothing" if last == "" or ago > AGAIN else "%s: %s" % [last, "where from" if told == WAY else "the spot"]
