class_name SwingDoor
extends AnimatableBody3D
## The bathroom door. It opens when she wants through and falls shut behind her.
## A crawling player fits under it; one who stands in its way gets hit.

const WIDTH := 12.4  # layout units, like everything here
const TALL := 39.6
const GAP := 0.3
const HINGE := Vector3(41, GAP, 27.8)
const OPEN := 1.6  # radians
const NEAR := 11.0

var angle := 0.0
var goal := 0.0
var _hurt := 0.0


func _init() -> void:
	var k := Kitchen.K
	position = HINGE * k
	collision_layer = Layers.WORLD
	collision_mask = 0
	sync_to_physics = false
	var size := Vector3(0.8, TALL, WIDTH) * k
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, TALL / 2.0, -WIDTH / 2.0) * k
	add_child(shape)
	var leaf := Toon.bevel(size, Toon.room(Toon.Kind.PAINT, Color("fdf3e4")), 0.1 * k)
	leaf.position = shape.position
	add_child(leaf)
	var panel := Toon.room(Toon.Kind.PAINT, Color("f0dcc4"))
	var brass := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	for side: float in [-1.0, 1.0]:
		for y: float in [10.0, 28.0]:
			var m := Toon.bevel(Vector3(0.15, 13, 8) * k, panel, 0.05 * k)
			m.position = Vector3(side * 0.42, y, -WIDTH / 2.0) * k
			add_child(m)
		var knob := Toon.ball(0.7 * k, brass)
		knob.position = Vector3(side * 1.1, 19.5, -WIDTH + 1.2) * k
		add_child(knob)


## Opens while she is close and on her way through.
func watch(friend: Friend) -> void:
	var at := friend.body.ground / Kitchen.K
	var middle := HINGE - Vector3(0, 0, WIDTH / 2.0)
	var gap := Vector2(at.x - middle.x, at.z - middle.z).length()
	var crossing := false
	for p in friend._path:
		crossing = crossing or (p.x / Kitchen.K > 41.0) != (at.x > 41.0)
	goal = OPEN if not friend.away and gap < NEAR + 4.0 and (crossing or gap < 7.0) else 0.0


func swing(dt: float, player: Player, sfx: Sfx) -> void:
	_hurt -= dt
	var before := angle
	# She pushes it open; it falls shut faster and faster.
	var speed := 1.6 if goal > angle else lerpf(2.6, 0.7, angle / OPEN)
	angle = move_toward(angle, goal, speed * dt)
	if before == angle:
		return
	rotation.y = -angle
	if angle == 0.0:
		sfx.play("thud", to_global(Vector3(0, 10, -WIDTH / 2.0) * Kitchen.K), 0.0, 1.5)
	elif before == 0.0:
		sfx.play("pop", to_global(Vector3(0, 19, -WIDTH) * Kitchen.K), 2.0, 0.4)
	if _hurt <= 0.0 and touches(player.global_position) and not player.prone:
		_hurt = 1.5
		_hit(player, angle < before and angle < 0.35)


## In the way of the leaf, for someone standing.
func touches(p: Vector3) -> bool:
	var at := to_local(p) / Kitchen.K
	return absf(at.x) < 0.4 + 0.5 / Kitchen.K and at.z < 0.3 and at.z > -WIDTH - 0.3 and at.y < TALL


func _hit(player: Player, closing: bool) -> void:
	player.sfx.play("crack" if closing else "slap", player.global_position, 0.0, 0.8)
	player.noise.emit(player.global_position, 0.4)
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
