class_name Shoe
extends Node3D
## A shoe of hers that you can climb and get into: over the laces or up the zip, in at the
## ankle, and forward to the toes. In there she can't see you. The smell gets worse toward
## the toes, and every pair has its own.
##
## The shape and its hollow inside come from tools/things.py, which also prints INSIDE.
## Everything below is in layout units, with the toes toward -Z, unless it says metres.

const INSIDE := {
	"trainer_a": {floor = 0.46, open = 0.34, z = [-2.18, -1.65, -1.11, -0.58, -0.04, 0.49, 1.03, 1.56, 1.92],
		top = [0.82, 1.06, 1.17, 1.38, 1.75, 1.16, 1.17, 1.21, 1.30], left = [0.47, 0.71, 0.76, 0.70, 0.60, 0.59, 0.60, 0.62, 0.56], right = [0.39, 0.70, 0.75, 0.70, 0.55, 0.60, 0.58, 0.58, 0.53]},
	"trainer_b": {floor = 0.50, open = 0.82, z = [-2.16, -1.63, -1.10, -0.56, -0.03, 0.50, 1.03, 1.57, 1.92],
		top = [1.01, 1.12, 1.14, 1.31, 1.65, 3.21, 2.72, 2.80, 2.86], left = [0.53, 0.75, 0.87, 0.87, 0.78, 0.67, 0.66, 0.55, 0.42], right = [0.40, 0.66, 0.81, 0.85, 0.81, 0.74, 0.84, 0.81, 0.63]},
	"boot": {floor = 0.62, open = 0.00, z = [-2.79, -2.10, -1.42, -0.73, -0.04, 0.65, 1.33, 2.02, 2.48],
		top = [1.22, 1.24, 1.50, 1.92, 2.66, 3.24, 2.88, 3.28, 3.97], left = [0.31, 0.78, 0.92, 0.95, 0.86, 0.91, 0.96, 1.03, 0.92], right = [0.55, 0.99, 1.04, 1.02, 0.85, 0.84, 0.74, 0.67, 0.53]},
}
## `rim` is how high the edge at the ankle is, `front` how high it is over the laces, `step`
## where you stand before it, `end` where an end of lace hangs inside, `stink` the smell at the toes.
const PAIRS := {
	"trainer_a": {rim = 1.75, front = 2.15, end = 0.42, step = Vector3(0, 1.72, -0.55), stink = 0.75},
	"trainer_b": {rim = 2.75, front = 3.3, end = 1.0, step = Vector3(0, 1.5, -0.6), stink = 0.9},
	"boot": {rim = 4.4, front = 4.4, step = Vector3(1.75, 2.6, 1.05), stink = 1.0},
}
const TIRING := 3.0  # times the strength it takes to climb out of a boot
const BRAKE := 7.5  # metres a second: the lining and the insole break your fall
const ENTER := ["It is dark in here, and damp.\nShe can't see you.", "Warm. She wore these yesterday.", "The insole has the shape of her foot."]

var kind := ""
var left := false
var home := Transform3D.IDENTITY  # in metres
var carried := false
var rider := false  # you are in it while she has it
var body := StaticBody3D.new()
var look: MeshInstance3D
var _inside: Dictionary
var _pair: Dictionary
var _loose := []  # items that lie in it while she has it, and where
var _in_it := false


func _init(what: String, is_left: bool) -> void:
	kind = what
	left = is_left
	_inside = INSIDE[kind]
	_pair = PAIRS[kind]
	look = Toon.thing(what + ("_left" if is_left else ""))
	look.scale *= Kitchen.K
	look.set_meta("apart", true)  # she can take it away
	add_child(look)
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var skin := ConcavePolygonShape3D.new()
	skin.backface_collision = true
	var faces := look.mesh.get_faces()
	var solid := PackedVector3Array()
	var end: float = _pair.get("end", INF)
	for i in range(0, faces.size(), 3):
		var at := faces[i]
		if absf(at.x) < 0.2 and at.y > 0.6 and absf(at.z - end) < 0.2:
			continue  # the end of lace that hangs inside gives way
		for n in 3:
			solid.append(faces[i + n] * Kitchen.K)
	skin.set_faces(solid)
	var shape := CollisionShape3D.new()
	shape.shape = skin
	body.add_child(shape)
	add_child(body)
	if kind == "boot":
		_grip([Vector3(1.0, 0.0, 1.05), Vector3(0.95, 2.4, 1.05), Vector3(1.1, 4.9, 1.05)], 0.5, 0.22).set_meta("into", self)
		var out := _grip([Vector3(0.7, 0.6, 1.05), Vector3(0.62, 2.8, 1.05), Vector3(0.8, 4.8, 1.05)], 0.5, 0.2)
		out.set_meta("out", self)
		out.set_meta("tiring", TIRING)
	else:
		var b := 0.0 if kind == "trainer_a" else 0.12
		var over := _grip([Vector3(1.05 + b, 0.0, -0.45), Vector3(1.0 + b, 0.65, -0.45), Vector3(0.7 + b, 1.25, -0.45), Vector3(0.4, 1.6, -0.45)], 0.7, 0.16)
		over.set_meta("ladder", true)
		var tongue := [Vector3(0, 1.3, -1.1), Vector3(0, 2.1, 0.28)] if kind == "trainer_a" else [Vector3(0, 1.4, -0.7), Vector3(0, 1.8, 0.02), Vector3(0, 3.45, 0.5)]
		_grip(tongue, 0.9, 0.14).set_meta("into", self)
		_grip([Vector3(0, 0.5, end), Vector3(0, float(_pair.front) - 0.1, end)], 0.3, 0.3).set_meta("out", self)


## Something to hold on to along `points`: `wide` across them and `deep` into the shoe.
func _grip(points: Array, wide: float, deep: float) -> StaticBody3D:
	var net := StaticBody3D.new()
	net.collision_layer = Layers.CLIMB
	net.collision_mask = 0
	net.set_meta("hangs", true)  # you get off it only as tick() says
	for i in points.size() - 1:
		var from := _side(points[i])
		var to := _side(points[i + 1])
		var box := BoxShape3D.new()
		# On the laces it lies across the shoe, on its sides along it.
		var across := Vector3.RIGHT if absf(from.x) < 0.1 else Vector3.BACK
		box.size = Vector3(wide, from.distance_to(to) + 0.05, deep) * Kitchen.K
		var up := (to - from).normalized()
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(Basis(across, up, across.cross(up)), (from + to) / 2.0 * Kitchen.K)
		net.add_child(shape)
	add_child(net)
	return net


func _side(p: Vector3) -> Vector3:
	return p * Vector3(-1, 1, 1) if left else p


func place(at: Transform3D) -> void:
	home = at
	transform = at


## From 0 at the heel to 1 at the toes, or -1 for outside. `p` is in the world.
func inside(p: Vector3) -> float:
	var at := _side(to_local(p) / Kitchen.K)
	var zs: Array = _inside.z
	if at.z < zs[0] or at.z > zs[-1] or at.y < _inside.floor - 0.2:
		return -1.0
	var i := 0
	while i < zs.size() - 2 and at.z > zs[i + 1]:
		i += 1
	var t := inverse_lerp(zs[i], zs[i + 1], at.z)
	var top := lerpf(_inside.top[i], _inside.top[i + 1], t)
	if at.z > _inside.open:
		top = _pair.rim
	if at.y > top + 0.05 or at.x < -lerpf(_inside.left[i], _inside.left[i + 1], t) - 0.05 or at.x > lerpf(_inside.right[i], _inside.right[i + 1], t) + 0.05:
		return -1.0
	return inverse_lerp(zs[-1], zs[0], at.z)


## A place in the middle of it, in its own space and in metres. `along` as in inside(), and
## `high` from 0 on the insole to 1 at the top.
func seat(along: float, high := 0.5) -> Vector3:
	var zs: Array = _inside.z
	var z := lerpf(zs[-1], zs[0], along)
	var i := 0
	while i < zs.size() - 2 and z > zs[i + 1]:
		i += 1
	var t := inverse_lerp(zs[i], zs[i + 1], z)
	var x := (lerpf(_inside.right[i], _inside.right[i + 1], t) - lerpf(_inside.left[i], _inside.left[i + 1], t)) / 2.0
	var top := minf(lerpf(_inside.top[i], _inside.top[i + 1], t), _inside.floor + 1.0)
	return _side(Vector3(x, lerpf(_inside.floor, top, high), z)) * Kitchen.K


## Above the ankle, where you get in and fall out.
func mouth(above := 0.3) -> Vector3:
	return Vector3(0, float(_pair.front) + above, 1.15) * Kitchen.K


## The smell at `p`, which is in it, and that it comes from the toes.
func smell(p: Vector3) -> Dictionary:
	return {strength = _pair.stink * lerpf(0.55, 1.0, inside(p)), from = to_global(seat(1.0)), inside = "shoe"}


## Getting in and out at the ankle.
func tick(p: Player, game: Node3D) -> void:
	var in_it := inside(p.global_position + Vector3(0, 0.3, 0)) >= 0.0 and not p.held
	if in_it and not _in_it:
		game.hint(ENTER[randi() % ENTER.size()], 4.0)
	_in_it = in_it
	if in_it:
		p.velocity.y = maxf(p.velocity.y, -BRAKE)
	for h in p.hands:
		if h.climbing == null or h.climbing.get_parent() != self:
			continue
		var local := to_local(p.head()) / Kitchen.K
		if h.climbing.has_meta("ladder") and local.y > 2.05:
			_get_off(p, _pair.step)
		elif h.climbing.has_meta("into") and local.y > _pair.front + 0.12:
			_get_off(p, Vector3(0, _pair.rim - 0.5, 1.15))
		elif h.climbing.has_meta("out") and local.y > _pair.front + 0.05:
			if kind == "boot":
				_over(p, h)
			else:
				_get_off(p, _pair.step)
		else:
			continue
		return


func _get_off(p: Player, to: Vector3) -> void:
	for up: float in [0.05, 0.12, 0.2]:
		if p._hop(to_global((_side(to) + Vector3(0, up, 0)) * Kitchen.K)):
			return


## Over the edge of a boot: it is too high to jump, so you hang on to the zip outside.
func _over(p: Player, h: Hand) -> void:
	var outside: Node3D = null
	for net in get_children():
		if net.has_meta("into"):
			outside = net
	if not p._hop(to_global(_side(Vector3(1.6, _pair.front - 0.75, 1.05)) * Kitchen.K)):
		return
	h.climbing = outside
	h.anchor = h.global_position


## She takes it, with everything in it.
func pick_up(with_you: bool, items: Array) -> void:
	carried = true
	rider = with_you
	_loose.clear()
	for i: Item in items:
		if is_instance_valid(i) and i.holder == null and inside(i.global_position) >= 0.0:
			i.freeze = true
			_loose.append([i, global_transform.affine_inverse() * i.global_transform])
	_solid(false)


func move_to(at: Transform3D) -> void:
	global_transform = at
	for l: Array in _loose:
		if is_instance_valid(l[0]):
			(l[0] as Item).global_transform = at * (l[1] as Transform3D)


func spill() -> void:
	for l: Array in _loose:
		if is_instance_valid(l[0]):
			(l[0] as Item).global_position = to_global(mouth(0.2))
			(l[0] as Item).freeze = false
	_loose.clear()


## Back where it belongs.
func rest() -> void:
	move_to(_world_home())
	for l: Array in _loose:
		if is_instance_valid(l[0]):
			(l[0] as Item).freeze = false
	_loose.clear()
	carried = false
	rider = false
	_solid(true)


func _world_home() -> Transform3D:
	return (get_parent() as Node3D).global_transform * home


func _solid(on: bool) -> void:
	for n in get_children():
		if n is StaticBody3D:
			n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
