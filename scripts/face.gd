class_name Face
extends RefCounted
## What her face does by itself: eyes that go to what she looks at before her head does,
## a mouth that shapes the words she says, blinking, and a smile that grows while she enjoys
## herself. It works with roles (Rig.FACE) and angles only, so any model can wear it.

## Mouth shapes. A model without one of them opens its mouth this far instead.
const SHAPES := {"open": 1.0, "oh": 0.7, "ee": 0.45, "ih": 0.3, "ou": 0.35}
const VOWELS := {
	"a": ["open", 0.75], "e": ["ee", 0.8], "i": ["ih", 0.9], "o": ["oh", 0.8], "u": ["ou", 0.9], "y": ["ih", 0.6],
	"oo": ["ou", 1.0], "ee": ["ih", 1.0], "ea": ["ih", 1.0], "ai": ["ee", 0.9], "ay": ["ee", 0.9], "ou": ["oh", 0.85], "ow": ["oh", 0.85],
}
const VOWEL := 0.13  # seconds
const CONSONANT := 0.06
const QUICKEST := 0.5  # of those times, for a long line in a short moment

const TURN := Vector2(0.55, 0.45)  # radians her eyes turn to the side, and up or down
const CROSS := 0.12  # radians one eye may turn in more than the two do together

const GROWS := 25.0  # seconds from the first hint of a smile to all of it
const FADES := 6.0

var eyes: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]  # radians to her right and up
var smile := 0.0
var lids := 0.0  # 1 closed
var shapes := {}  # role in SHAPES: how much of it now

var _line: Array[Array] = []  # role or "", how much, until when
var _spoken := 0.0
var _blink := 3.0
var _again := false
var _stray := Vector2.ZERO  # where her eyes wander to, around what she looks at
var _next_stray := 1.0


## Starts moving her lips to a line, to be done within `time`.
## With `out_loud` they take all of it, because you can hear her.
func say(text: String, time: float, out_loud := false) -> void:
	_line = spell(text)
	_spoken = 0.0
	if _line.is_empty():
		return
	var all: float = _line.back()[2]
	var by := clampf(0.95 * time / all, QUICKEST, 2.0 if out_loud else 1.0)
	for part in _line:
		part[2] *= by


func hush() -> void:
	_line.clear()


func talking() -> bool:
	return not _line.is_empty()


## The mouth shapes of a line, letter by letter: lips meet for m, b and p, every vowel has a
## shape of its own, and she stops for breath where the text does. A line in *stars* is
## something she does, not something she says.
static func spell(text: String) -> Array[Array]:
	var out: Array[Array] = []
	var at := 0.0
	var acting := false
	for raw in text.replace("\n", " ").split(" ", false):
		var word := raw.to_lower()
		var loud := 1.25 if raw.length() > 2 and raw == raw.to_upper() and raw != word else 1.0
		var stress := 1.0
		var i := 0
		while i < word.length():
			var c := word[i]
			var two := word.substr(i, 2)
			var shape := ["", 0.0, 0.0]
			i += 1
			if c == "*":
				acting = not acting
				if acting and "yawn" in word:
					shape = ["open", 1.0, 1.6]
			elif acting:
				continue
			elif VOWELS.has(c):
				# The last e of "come" is silent, but not the one of "me".
				if c == "e" and i > 2 and (i == word.length() or not _letter(word[i])) and _has_vowel(word.left(i - 1)):
					continue
				var v: Array = VOWELS[c]
				if VOWELS.has(two):
					v = VOWELS[two]
					i += 1
				shape = [v[0], minf(1.0, v[1] * stress * loud), VOWEL * (1.3 if stress == 1.0 else 1.0) * loud]
				stress = 0.75
			elif c in "mbp":
				shape = ["", 0.0, CONSONANT * 1.3]
			elif c in "fv":
				shape = ["ih", 0.15, CONSONANT]
			elif c in "wq" or two in ["sh", "ch"]:
				shape = ["ou", 0.6, CONSONANT * 1.3]
				if two in ["sh", "ch"]:
					i += 1
			elif c == "h":
				continue
			elif c == "~" and not out.is_empty():
				# She draws the last sound out.
				var role: String = out.back()[0]
				shape = [role if role != "" else "ih", 0.5, 0.35]
			elif c in ".!?":
				shape = ["", 0.0, 0.3]
			elif c in ",;:":
				shape = ["", 0.0, 0.2]
			elif _letter(c):
				shape = ["ih", 0.2, CONSONANT]
			else:
				continue
			at += shape[2]
			out.append([shape[0], shape[1], at])
	# Dots alone are a silence.
	if not out.any(func(s: Array) -> bool: return s[1] > 0.0):
		out.clear()
	return out


static func _letter(c: String) -> bool:
	return c >= "a" and c <= "z"


static func _has_vowel(part: String) -> bool:
	for c in part:
		if c in "aeiouy":
			return true
	return false


## `aims`: for each eye the angle to what she looks at, from where her head points.
## `sure` when it is you she watches: then her eyes stay on you.
func tick(dt: float, aims: Array[Vector2], sure: bool, staring: bool, pleased: float) -> void:
	_move_eyes(dt, aims, sure)
	_move_lids(dt, sure and staring)
	_move_mouth(dt)
	smile = move_toward(smile, maxf(pleased, 0.0), dt / (GROWS if pleased > smile else FADES))


func _move_eyes(dt: float, aims: Array[Vector2], sure: bool) -> void:
	_next_stray -= dt
	if _next_stray <= 0.0:
		_next_stray = randf_range(0.4, 1.3) if sure else randf_range(0.7, 2.8)
		var far := 0.015 if sure else (0.4 if randf() < 0.2 else 0.12)
		_stray = Vector2(randf_range(-far, far), randf_range(-far, far) * 0.5)
	elif sure:
		_stray = _stray.limit_length(0.02)
	var both := (aims[0] + aims[1]) / 2.0
	var quick := 1.0 - exp(-22.0 * dt)  # there in about a tenth of a second
	for i in 2:
		var to := both + (aims[i] - both).limit_length(CROSS) + _stray
		eyes[i] = eyes[i].lerp((to / TURN).limit_length(1.0) * TURN, quick)


func _move_lids(dt: float, staring: bool) -> void:
	_blink -= dt
	if _blink < -0.24:
		# Now and then twice in a row.
		_again = not _again and randf() < 0.15
		_blink = 0.08 if _again else randf_range(2.0, 6.0)
	# Down fast, up slower.
	var shut := 0.0
	if _blink < 0.0:
		shut = smoothstep(0.0, 0.07, -_blink) * (1.0 - smoothstep(0.1, 0.24, -_blink))
	lids = 0.0 if staring else shut


func _move_mouth(dt: float) -> void:
	var now := ["", 0.0]
	if not _line.is_empty():
		_spoken += dt
		while not _line.is_empty() and _line[0][2] <= _spoken:
			_line.pop_front()
		if not _line.is_empty():
			now = _line[0]
	# Lips never quite get to one shape before they are on the way to the next.
	var quick := 1.0 - exp(-24.0 * dt)
	for role: String in SHAPES:
		shapes[role] = lerpf(shapes.get(role, 0.0), now[1] if now[0] == role else 0.0, quick)


## How open her mouth is, 0 to 1.
func openness() -> float:
	var all := 0.0
	for role: String in shapes:
		all += shapes[role] * SHAPES[role]
	return minf(1.0, all)
