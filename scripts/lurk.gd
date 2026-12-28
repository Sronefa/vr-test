class_name Lurk
extends Trick
## She has something in mind at your mouse hole, but you are in the garage, where she can't
## get at you. So she comes on tiptoe, stands there and waits, without a word or a breath.
## Walk through the small door and it begins. Drive out of the big one and she is right there.

const WAITS := 260.0  # seconds, and then she has better things to do
const PACE := 4.5

var saw: Car = null  # you came out in this
var gave_up := false
var _n: NestHunt
var _time := 0.0


func _init(n: NestHunt) -> void:
	_n = n
	id = "lurk"


func deaf() -> bool:
	return true


func blind() -> bool:
	return true


## Not even her breath. Nothing else goes quiet either: that would be a warning.
func mute() -> bool:
	return true


func begin(her: Friend) -> void:
	_time = 0.0
	saw = null
	gave_up = false
	her.quiet_feet = true
	her._path = her.kitchen.path(her.body.ground, AtNest.SPOT * Kitchen.K)
	her._path.append(AtNest.SPOT * Kitchen.K)


func tick(her: Friend, dt: float) -> bool:
	var p: Player = _n.game.player
	var garage: Garage = _n.game.cars.garage
	_time += dt
	her._walk(dt, PACE * Kitchen.K)
	her.body.look_at_point = Kitchen.HOME + Vector3(GarageRoom.EAST, 1.0, GarageRoom.BAYS[1] if garage.gate > 0.1 else 0.0)
	if her._path.is_empty():
		her._face(her.body.look_at_point, dt)
	if p.health.dead:
		return true
	if garage.holds(p.global_position):
		gave_up = _time > WAITS
		return gave_up
	if Kitchen.in_hole(p.global_position, 0.2):
		return true  # the rest is up to NestHunt
	her.suspicion.last_known = p.global_position
	her.suspicion.unseen = 0.0
	if p.driving != null:
		saw = p.driving
	else:
		her.suspicion.value = Suspicion.HUNT_AT
	return true


func stop(her: Friend) -> void:
	her.quiet_feet = false
