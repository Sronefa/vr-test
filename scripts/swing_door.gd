class_name SwingDoor
extends AnimatableBody3D
## A door between two rooms: the bathroom's, unless `make` says otherwise. It opens when
## she wants through and falls shut behind her. A crawling player fits under it; one who
## stands in its way gets hit.

const WIDTH := 12.4  # layout units, like everything here
const TALL := 39.6
const GAP := 0.3
const HINGE := Vector3(41, GAP, 27.8)
const OPEN := 1.6  # radians
const NEAR := 11.0

var hinge := HINGE
var turn := 0.0  # which way the closed leaf runs from its hinge: 0 is north
var wide := WIDTH
var tall := TALL
var paint := Color("fdf3e4")
var angle := 0.0
var goal := 0.0
var _hurt := 0.0


static func make(at: Vector3, yaw: float, width: float, height: float, color: Color) -> SwingDoor:
	var d := SwingDoor.new()
	d.hinge = at
	d.turn = yaw
	d.wide = width
	d.tall = height
	d.paint = color
	return d


func _ready() -> void:
	var k := Kitchen.K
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


func swing(dt: float, player: Player, sfx: Sfx) -> void:
	_hurt -= dt
	var before := angle
	# She pushes it open; it falls shut faster and faster.
	var speed := 1.6 if goal > angle else lerpf(2.6, 0.7, angle / OPEN)
	angle = move_toward(angle, goal, speed * dt)
	if before == angle:
		return
	rotation.y = turn - angle
	if angle == 0.0:
		sfx.play("thud", to_global(Vector3(0, 10, -wide / 2.0) * Kitchen.K), 0.0, 1.5)
	elif before == 0.0:
		sfx.play("pop", to_global(Vector3(0, 19, -wide) * Kitchen.K), 2.0, 0.4)
	if _hurt <= 0.0 and touches(player.global_position) and not player.prone:
		_hurt = 1.5
		_hit(player, angle < before and angle < 0.35)


## In the way of the leaf, for someone standing.
func touches(p: Vector3) -> bool:
	var at := to_local(p) / Kitchen.K
	return absf(at.x) < 0.4 + 0.5 / Kitchen.K and at.z < 0.3 and at.z > -wide - 0.3 and at.y < tall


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
