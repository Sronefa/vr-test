class_name SwingDoor
extends AnimatableBody3D
## A door between two rooms: the bathroom's, unless told otherwise. It opens when
## she wants through and falls shut behind her. A crawling player fits under it; one who
## stands in its way gets hit.

const WIDTH := 12.4  # layout units, like everything here
const TALL := 39.6
const GAP := 0.3
const CRAWL := 0.6  # metres under it at least, so that taller players fit too
const HINGE := Vector3(41, GAP, 27.8)
const OPEN := 1.6  # radians
const NEAR := 11.0
const SHOVED := 0.62  # radians, by a toy car that leans on it

var hinge: Vector3
var turn: float  # which way the closed leaf runs from its hinge: 0 is north
var wide: float
var tall: float
var paint: Color
var angle := 0.0
var goal := 0.0
var nudged := 0.0  # seconds that a toy car keeps it open
var way := 1.0  # -1 while that pushes it the other way
var held := false  # open, while she carries something big past it
var _hurt := 0.0


func _init(at := HINGE, yaw := 0.0, width := WIDTH, height := TALL, color := Color("fdf3e4")) -> void:
	var k := Kitchen.K
	hinge = Vector3(at.x, maxf(at.y, CRAWL / k), at.z)
	turn = yaw
	wide = width
	tall = height - (hinge.y - at.y)
	paint = color
	position = hinge * k
	rotation.y = turn
	collision_layer = Layers.WORLD
	collision_mask = 0
	sync_to_physics = false
	var size := Vector3(0.8, tall, wide) * k
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, tall / 2.0, -wide / 2.0) * k
	add_child(shape)
	var leaf := Toon.bevel(size, Toon.room(Toon.Kind.PAINT, paint), 0.1 * k)
	leaf.position = shape.position
	add_child(leaf)
	var panel := Toon.room(Toon.Kind.PAINT, paint.darkened(0.08))
	var brass := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	for side: float in [-1.0, 1.0]:
		for y: float in [10.0, 28.0]:
			var m := Toon.bevel(Vector3(0.15, 13, wide - 4.4) * k, panel, 0.05 * k)
			m.position = Vector3(side * 0.42, y, -wide / 2.0) * k
			add_child(m)
		var knob := Toon.ball(0.7 * k, brass)
		knob.position = Vector3(side * 1.1, 19.5, -wide + 1.2) * k
		add_child(knob)
	Toon.fuse(self)


## Opens while she is close and on her way through.
func watch(friend: Friend) -> void:
	var at := friend.body.ground / Kitchen.K
	var middle := hinge - Vector3(0, 0, wide / 2.0).rotated(Vector3.UP, turn)
	var through := Vector3.RIGHT.rotated(Vector3.UP, turn)
	var gap := Vector2(at.x - middle.x, at.z - middle.z).length()
	var crossing := false
	for p in friend._path:
		crossing = crossing or ((p / Kitchen.K - hinge).dot(through) > 0.0) != ((at - hinge).dot(through) > 0.0)
	goal = OPEN if not friend.away and gap < NEAR + 4.0 and (crossing or gap < 7.0) else 0.0
	if held:
		goal = OPEN + 0.12
	elif nudged > 0.0 and goal == 0.0:
		goal = SHOVED


## A toy car has its nose against it. It gives, slowly, and not silently. False if she holds it.
func shove(from: Vector3) -> bool:
	if angle == 0.0:
		way = 1.0 if ((from / Kitchen.K - hinge).dot(Vector3.RIGHT.rotated(Vector3.UP, turn))) < 0.0 else -1.0
	nudged = 2.6
	goal = maxf(goal, SHOVED)
	return true


## How far `p` is from the closed leaf, in layout units, and whether it is between the posts.
func before(p: Vector3) -> float:
	var at := (p / Kitchen.K - hinge).rotated(Vector3.UP, -turn)
	return absf(at.x) if at.z < 0.0 and at.z > -wide and at.y < tall and at.y > -1.0 else INF


func swing(dt: float, player: Player, sfx: Sfx) -> void:
	_hurt -= dt
	nudged = maxf(0.0, nudged - dt)
	if nudged == 0.0 and goal == SHOVED:
		goal = 0.0
	if goal > SHOVED and way < 0.0 and angle < 0.02:
		way = 1.0  # it only ever opens one way for her
	var before := angle
	# She pushes it open; it falls shut faster and faster.
	var speed := 1.6 if goal > angle else lerpf(2.6, 0.7, angle / OPEN)
	angle = move_toward(angle, goal, speed * dt)
	if before == angle:
		return
	rotation.y = turn - angle * way
	if angle == 0.0:
		way = 1.0
		sfx.play("door_shut", to_global(Vector3(0, 10, -wide / 2.0) * Kitchen.K))
	elif before == 0.0:
		sfx.play("door_open", to_global(Vector3(0, 19, -wide / 2.0) * Kitchen.K), 0.0, randf_range(0.9, 1.05))
	if _hurt <= 0.0 and touches(player.global_position) and not player.prone:
		_hurt = 1.5
		_hit(player, angle < before and angle < 0.35)


## In the way of the leaf, for someone standing.
func touches(p: Vector3) -> bool:
	var at := to_local(p) / Kitchen.K
	return absf(at.x) < 0.4 + 0.5 / Kitchen.K and at.z < 0.3 and at.z > -wide - 0.3 and at.y < tall


func _hit(player: Player, closing: bool) -> void:
	player.sfx.play("crush" if closing else "slap", player.global_position, 0.0, 0.8)
	player.sound("door hits you", player.global_position, 0.4)
	if closing:
		# Caught between the door and its frame.
		player.health.damage(BodyHealth.Part.THORAX, 35.0, "a door")
		for leg: int in BodyHealth.LEGS:
			player.health.damage(leg, 45.0, "a door")
	else:
		player.health.damage(BodyHealth.Part.THORAX, 14.0, "a door")
		player.health.damage(BodyHealth.Part.HEAD, 6.0, "a door")
	if not player.health.dead:
		player.knock_down()
