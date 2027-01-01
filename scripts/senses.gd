class_name Senses
extends RefCounted
## What she has ruined of your senses. Some of it is for good, the rest wears off over days.
## The scenes that do it are in ruining.gd, savour.gd and foot_senses.gd; what you see of it is
## drawn by eye_harm.gd.

const PRINT := 3.0  # days until the print of her toe is gone
const NOSE := 2.0  # days without a warning
const WEARS := 1.0  # a day with her sock over your nose
const WRONG := 3.0  # and days after it in which clean air does you less good
const RAW := 3.0
const DIZZY := 1.0
const HALF := 0.5  # what food still gives you, and how well your mind mends after the sock
const RINSED := 180.0  # seconds that water takes the taste away
const SOCK := 0.25  # how strongly it smells in there
const CUT := 2.6  # metres of pulling to get your lips apart
const NEAR := 0.15  # metres from your hand to what is raw

var eye := -1  # the one she put the needle in: 0 left, 1 right. For good
var ear := -1  # the one that is dull for good
var steps := -1  # and the one in which she always walks
var taste := false  # of her feet, for good
var rinsed := 0.0  # seconds
var nose := 0.0  # days that are left, here and below
var print_ := 0.0
var mask := 0.0
var wrong_air := 0.0
var cheek := 0  # -1 the left one is raw, 1 the right one
var raw := 0.0
var dizzy := 0.0
var lips := 0.0  # 1 glued, 0 free

var _tread := 0.0
var _trod := 0
var _stings := 0.0
var _way := 0.0  # seconds, for how your steps drift


## `part` of a day has gone by.
func pass_time(part: float) -> void:
	nose = maxf(0.0, nose - part)
	print_ = maxf(0.0, print_ - part)
	raw = maxf(0.0, raw - part)
	dizzy = maxf(0.0, dizzy - part)
	if mask > 0.0:
		mask = maxf(0.0, mask - part)
		if mask <= 0.0:
			wrong_air = WRONG
	else:
		wrong_air = maxf(0.0, wrong_air - part)


func tick(you: Player, dt: float) -> void:
	pass_time(dt / Needs.DAY)
	rinsed = maxf(0.0, rinsed - dt)
	_way += dt
	if steps >= 0:
		_walk_in_there(you, dt)
	if raw > 0.0:
		_feel_cheek(you, dt)
	if lips > 0.0:
		_pull_lips(you, dt)


## Her feet, far off, in the ear that she pressed against her sole. You never know.
func _walk_in_there(you: Player, dt: float) -> void:
	_tread -= dt
	if _tread > 0.0:
		return
	_trod += 1
	_tread = Sfx.vary(0.62, 0.72)
	if _trod > 9:
		_trod = 0
		_tread = Sfx.vary(3.0, 9.0)  # she has stopped. Or has she?
	you.sfx.ghost_step(steps, -21.0 + 3.0 * sin(_trod * 0.35 * PI))


## Where your cheek is, or any other spot on the side of your head.
static func side_of(you: Player, side: float) -> Vector3:
	return you.head() + you.camera.global_basis.orthonormalized() * Vector3(0.085 * side, -0.06, -0.01)


func _feel_cheek(you: Player, dt: float) -> void:
	_stings -= dt
	var at := side_of(you, cheek)
	for h in you.hands:
		if _stings <= 0.0 and h.global_position.distance_to(at) < NEAR:
			_stings = 0.45
			h.buzz(1.0, 0.12)
			you.voice.cry("ouch", 0.0, 3.0)


## Both of them stuck together. They only come apart by force, with your own hand.
func _pull_lips(you: Player, dt: float) -> void:
	var at := you.head() - you.camera.global_basis.orthonormalized() * Vector3(0, 0.08, 0.03)
	for h in you.hands:
		var on := Input.is_key_pressed(KEY_E) if you.flat else h.gripping and h.climbing == null and h.global_position.distance_to(at) < 0.3
		if not on or h.item != null and h.item.kind not in Item.SHARP:
			continue
		var pull := 1.2 if you.flat else h.velocity.length()
		if pull < 0.25:
			continue
		var was := lips
		lips = maxf(0.0, lips - minf(pull, 2.5) * (2.0 if h.item != null else 1.0) * dt / CUT)
		h.buzz(0.5, 0.04)
		if int(was * 6.0) != int(lips * 6.0):
			# A little skin comes along each time.
			you.sfx.play("tape", at, -6.0, Sfx.vary(1.3, 1.6))
			you.health.damage(BodyHealth.Part.HEAD, minf(2.5, you.health.hp[BodyHealth.Part.HEAD] - 6.0), "her glue")
			you.voice.cry("gag_shut", -4.0, 1.5)
		if lips <= 0.0:
			you.sfx.play("squelch", at, 0.0, 1.4)
			you.voice.cry("gasp")
			you.hinted.emit("Your lips come apart. It tastes of blood and glue.")
			return


## How far your steps go to the side of where you want to go, in radians.
func sway() -> float:
	return 0.0 if dizzy <= 0.0 else (0.34 * sin(_way * 0.55) + 0.2 * sin(_way * 1.31 + 1.0)) * minf(1.0, 0.45 + dizzy)


## What food is still worth to you.
func portion() -> float:
	return HALF if taste and rinsed <= 0.0 else 1.0


## And how well clean air mends your mind.
func mending() -> float:
	return 0.0 if mask > 0.0 else HALF if wrong_air > 0.0 else 1.0


func any() -> bool:
	return eye >= 0 or ear >= 0 or steps >= 0 or taste or maxf(maxf(nose, print_), maxf(mask, wrong_air)) > 0.0 or maxf(maxf(raw, dizzy), lips) > 0.0


func to_dict() -> Dictionary:
	return {eye = eye, ear = ear, steps = steps, taste = taste, nose = nose, print_ = print_, mask = mask, wrong_air = wrong_air,
		cheek = cheek, raw = raw, dizzy = dizzy, lips = lips}


func from_dict(d: Dictionary) -> void:
	for key: String in to_dict():
		set(key, d.get(key, get(key)))
