class_name LuckyCat
extends Node3D
## The lucky cat beside her television, as tall as the cabinet. Its arm has been waving since
## she bought it: it hangs down for a moment, goes up slowly and comes down at once. Hold on
## to the paw while it hangs and it throws you onto the cabinet. Stand under it and it hits you.

const AT := Vector3(56.3, 0, 35.4)  # layout units, like everything here that isn't in metres
const SHOULDER := Vector3(-2.01, 3.476, 0.0)
const PAW := Vector3(-0.95, 3.0, -1.75)  # from the shoulder, with the arm as it was made
const LOW := -2.12  # radians
const HIGH := 0.45
const HANGS := 1.6  # seconds, and the next three as well
const RISES := 4.2
const STAYS := 1.5
const DROPS := 0.45
const GOAL := Vector3(61.4, 7.0, 35.6)  # where you land
const OVER := 2.2  # metres above it on the way
const HITS := 0.62  # layout units around the paw
const HURT := 22.0

var time := 0.0
var rides := false
var _arm := AnimatableBody3D.new()
var _hit := 0.0
var _told := 0.0


static func build(k: Kitchen) -> void:
	var cat := Toon.thing("cat")
	cat.rotation.y = PI
	k.deco(cat, AT)
	k.shell(cat)
	k._keep_off(AT.x - 3.2, 32, 6.6, 7)


func _ready() -> void:
	transform = Transform3D(Basis(Vector3.UP, PI), AT * Kitchen.K)
	_arm.sync_to_physics = false
	_arm.collision_layer = Layers.CLIMB
	_arm.collision_mask = 0
	_arm.set_meta("hangs", true)
	add_child(_arm)
	var look := Toon.thing("cat_arm")
	look.scale *= Kitchen.K
	_arm.add_child(look)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.9, 1.9) * Kitchen.K
	shape.shape = box
	shape.transform = Transform3D(Basis.looking_at(PAW * Vector3(0, 1, 1)), PAW * Vector3(1, 0.8, 0.8) * Kitchen.K)
	_arm.add_child(shape)
	_pose(HIGH)


func settle() -> void:
	time = 0.0
	rides = false
	_pose(_angle())


## Where its paw is, in metres.
func paw() -> Vector3:
	return _arm.to_global(PAW * Kitchen.K)


func hangs() -> bool:
	return time < HANGS


func _angle() -> float:
	if time < HANGS:
		return LOW + 0.05 * sin(time * 9.0) * (1.0 - time / HANGS)
	if time < HANGS + RISES:
		return lerpf(LOW, HIGH, smoothstep(0.0, 1.0, (time - HANGS) / RISES))
	if time < HANGS + RISES + STAYS:
		return HIGH
	return lerpf(HIGH, LOW, pow((time - HANGS - RISES - STAYS) / DROPS, 2.0))


func _pose(angle: float) -> void:
	_arm.transform = Transform3D(Basis(Vector3.RIGHT, angle), SHOULDER * Kitchen.K)


func tick(dt: float, player: Player, sfx: Sfx) -> void:
	_hit -= dt
	_told -= dt
	var near := player.global_position.distance_to(global_position) < 30.0 * Kitchen.K
	var before := time
	time = fmod(time + dt, HANGS + RISES + STAYS + DROPS)
	var was := _arm.global_transform
	_pose(_angle())
	var carried := _carry(was, player)
	if carried and not rides:
		player.hinted.emit("Hold on!")
	rides = carried
	if near:
		if before < HANGS and time >= HANGS:
			sfx.play("creak", _arm.global_position, -10.0, 1.5)
		elif time < before:
			sfx.play("thud", paw(), -14.0, 1.6)
	if rides and time >= HANGS + RISES:
		_throw(player, sfx)
	elif not rides and time > HANGS + RISES + STAYS and _hit <= 0.0 and not player.health.dead and not player.held:
		_swat(player, sfx)


## Whoever holds on goes where the paw goes, faster than you could ever climb.
func _carry(was: Transform3D, player: Player) -> bool:
	var move := Vector3.ZERO
	var count := 0
	for h in player.hands:
		if h.climbing != _arm:
			continue
		var to := _arm.global_transform * (was.affine_inverse() * h.anchor)
		move += to - h.anchor
		h.anchor = to
		count += 1
		if time > HANGS and fmod(time, 0.3) < 0.02:
			h.buzz(0.25, 0.05)
	if count == 0:
		return false
	player.move_and_collide(move / count)
	player.health.rest(0.02)
	return true


## At the top it stops, and you don't.
func _throw(player: Player, sfx: Sfx) -> void:
	for h in player.hands:
		h.let_go()
		h.buzz(0.7, 0.2)
	rides = false
	var to := GOAL * Kitchen.K - player.global_position
	var up := maxf(to.y, 0.0) + OVER
	var fall := sqrt(2.0 * Player.GRAVITY * up)
	var takes := fall / Player.GRAVITY + sqrt(2.0 * (up - to.y) / Player.GRAVITY)
	var flat := to * Vector3(1, 0, 1)
	# The air takes a little of it, see Player._walk().
	player.velocity = flat / takes + flat.normalized() * 2.0 * takes + Vector3(0, fall, 0)
	sfx.play("slap", player.global_position, -6.0, 0.8)


func _swat(player: Player, sfx: Sfx) -> void:
	var gap := player.head() - Vector3(0, 0.5, 0) - paw()
	if gap.length() > HITS * Kitchen.K:
		return
	_hit = 2.0
	for h in player.hands:
		h.let_go()
		h.buzz(1.0, 0.4)
	sfx.play("slap", player.head(), 3.0, 0.7)
	sfx.play("crush", player.head(), -4.0)
	player.health.damage(BodyHealth.Part.THORAX, HURT, "a lucky cat")
	if player.health.dead:
		return
	player.knock_down()
	player.velocity = (gap * Vector3(1, 0, 1)).normalized() * 6.0 + Vector3(0, 3.0, 0)
	if _told <= 0.0:
		_told = 20.0
		player.hinted.emit("Wait until it hangs still. Then grab it.")
