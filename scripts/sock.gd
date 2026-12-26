class_name Sock
extends Node3D
## A worn sock of hers, big enough to crawl into. It lies on the floor until she picks it up.
## Its cloth is worked out in its own space, so it can be lifted, turned and pulled over her
## foot with you in it. X runs from the opening to the toes.

## As it lies there, from its opening to its toes: how far along in layout units, then in
## metres for a 3 cm player its height, half its width, how deep its folds are, and how far
## it bends to the side.
const SHAPE := [[-7.4, 1.75, 2.3, 0.03, 0.75], [-7.0, 1.7, 2.35, 0.06, 0.7], [-6.4, 1.05, 2.45, 0.2, 0.55], [-5.6, 0.62, 2.35, 0.3, 0.25],
	[-4.4, 0.55, 2.1, 0.3, -0.1], [-3.2, 0.72, 3.0, 0.24, 0.1], [-2.2, 0.55, 2.7, 0.17, 0.05], [-0.8, 0.46, 2.3, 0.13, -0.1],
	[0.4, 0.44, 2.4, 0.1, -0.15], [1.2, 0.4, 2.3, 0.08, -0.1], [1.75, 0.3, 1.75, 0.04, 0.0], [2.05, 0.2, 1.05, 0.0, 0.0], [2.2, 0.08, 0.3, 0.0, 0.0]]
## The middle of it along the floor, and the room there is once it stretches: x and z, then
## half the height and half the width, in layout units.
const REACH := [[-7.4, -0.4, 0.62, 1.3], [-6.6, -0.3, 0.7, 1.35], [-5.4, -0.1, 0.55, 1.2], [-4.0, 0.0, 0.62, 1.3], [-2.6, 0.0, 0.72, 1.35],
	[-1.2, 0.0, 0.6, 1.3], [0.0, 0.0, 0.55, 1.3], [1.0, 0.0, 0.5, 1.25], [1.7, 0.0, 0.36, 0.95], [2.1, 0.0, 0.14, 0.4]]
const MIDDLE := -2.6  # the origin, on that scale
const YARN := 0.06  # how thick it is, in metres
const RINGS := 88
const AROUND := 56  # points, of which 40 are on the upper side
const KNOT_AT := 0.75  # metres from the opening
const OPENING_Z := -0.14  # its opening has slumped sideways, in layout units
const FAR_DOWN := -40.0  # no floor under it

var home := Transform3D.IDENTITY  # where it lies when nobody has it
var room := 0
var open := false  # you are in it
var carried := false  # she has it: it stops nobody any more
var rider := false  # and you are in it then
## What holds it open from the inside besides you: balls in its own space, radius in w.
var props := PackedVector4Array()
## 0 open, 1 tied shut with a thread.
var knot := 0.0:
	set(value):
		knot = value
		paint.set_shader_parameter("knot", value)
		_thread.visible = value > 0.6
## Her foot stands on it, see press().
var pressed := false:
	set(value):
		pressed = value
		if not value:
			paint.set_shader_parameter("press", Vector4.ZERO)
## 1 when its leg goes up around hers instead of lying flat.
var ankle := 0.0:
	set(value):
		ankle = value
		paint.set_shader_parameter("ankle", value)
var paint := Cloth.paint(Cloth.Mode.TUBE)
var mesh: MeshInstance3D
var walls: Array[CollisionShape3D] = []  # as it lies there, and stretched as far as it goes
var _smells: Smells
var _thread := Node3D.new()


func _init(smells: Smells) -> void:
	_smells = smells
	_weave()
	var line := []
	var high := []
	var across := []
	for r: Array in REACH:
		line.append(Vector3(r[0] - MIDDLE, r[2] * 0.8, r[1]))
		high.append(r[2])
		across.append(r[3])
	walls.append(_wall(_smells._tube(line, high, across, Vector3.UP, null, null), false))
	walls[1].disabled = true
	_tie()


# --- Where it is ----------------------------------------------------------

## Back on the floor, empty-handed. Stays knotted if it was.
func rest() -> void:
	transform = home
	carried = false
	rider = false
	open = false
	pressed = false
	props.clear()
	ankle = 0.0
	on_floor(true)
	paint.set_shader_parameter("inside", false)
	walls[0].disabled = false
	walls[1].disabled = true


## She has it now, with or without you.
func pick_up(with_you: bool) -> void:
	carried = true
	rider = with_you
	open = with_you
	on_floor(false)
	paint.set_shader_parameter("inside", true)
	for w in walls:
		w.disabled = true


## Whether its underside lies flat on something, or can bulge like the rest.
func on_floor(yes: bool) -> void:
	paint.set_shader_parameter("level", 0.0 if yes else FAR_DOWN)


## Her foot over it: the cloth stays below her sole. `at` is the middle of her foot.
func press(at: Vector3, yaw: float, eyes := Vector3.INF) -> void:
	pressed = true
	var here := to_local(at)
	var ahead := global_basis.inverse() * Vector3.FORWARD.rotated(Vector3.UP, yaw)
	paint.set_shader_parameter("press", Vector4(here.x, here.y, here.z, 1.0))
	var e := to_local(eyes) if eyes != Vector3.INF else Vector3.ZERO
	paint.set_shader_parameter("press_eye", Vector4(e.x, e.y, e.z, 0.0 if eyes == Vector3.INF else 1.0))
	paint.set_shader_parameter("press_way", Vector4(ahead.x, ahead.z, Footprint.HALF.x, Footprint.HALF.y))


## You are at `p`. `reached`: the cloth can stretch that far.
func feel(p: Vector3, reached: bool) -> void:
	if carried:
		open = rider
		return
	var now := reached
	if now and not open:
		var at := home.affine_inverse() * p
		var here := slice_at(at.x / Kitchen.K + MIDDLE)
		var k := Kitchen.K / 2.85
		now = absf(at.z - here.z) < here.half - 0.15 and p.y < maxf(0.3, here.high * k * 0.8)
	open = now
	if walls[0].disabled != open or walls[1].disabled == open:
		walls[0].disabled = open
		walls[1].disabled = not open
		paint.set_shader_parameter("inside", open)


## The middle of the opening, in the world.
func mouth() -> Vector3:
	return global_transform * mouth_at()


static func mouth_at() -> Vector3:
	return Vector3((REACH[0][0] - MIDDLE) * Kitchen.K, 0.3 * Kitchen.K / 2.85, OPENING_Z * Kitchen.K)


static func toes_at() -> float:
	return (SHAPE[SHAPE.size() - 1][0] - MIDDLE) * Kitchen.K


## A place for it: the opening at `at`, and from there toward `to_toes`. `long` below 1 means
## that its leg is gathered up.
static func held(at: Vector3, to_toes: Vector3, up: Vector3, long := 1.0) -> Transform3D:
	var x := to_toes.normalized()
	var z := x.cross(up).normalized()
	var turn := Basis(x * long, z.cross(x), z)
	return Transform3D(turn, at - turn * mouth_at())


## From the opening to the toes, along the floor.
func way() -> Vector3:
	return home.basis.x


## From the opening to the deepest point, as it lies there.
func line() -> PackedVector3Array:
	var out := PackedVector3Array()
	for r: Array in REACH:
		out.append(home * (Vector3(r[0] - MIDDLE, r[2] * 0.8, r[1]) * Kitchen.K))
	return out


func wide() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for r: Array in REACH:
		out.append(r[3] * Kitchen.K)
	return out


## The floor under it, in metres.
func area() -> Rect2:
	var box := home * AABB(Vector3(-4.8, 0, -1.4) * Kitchen.K, Vector3(9.5, 1.5, 2.8) * Kitchen.K)
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


## What the cloth can cover, in the world.
func box() -> AABB:
	return global_transform * mesh.mesh.get_aabb()


## Balls that keep the whole of it round and open, as when hands hold it up.
static func opened(at_mouth: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	var k := Kitchen.K / 2.85
	for i in 18:
		var t := i / 17.0
		var x := lerpf(REACH[0][0], 1.2, t) - MIDDLE
		var side := lerpf(REACH[0][1], 0.0, minf(1.0, t * 3.0))
		out.append(Vector4(x * Kitchen.K, 0.3 * k, side * Kitchen.K, lerpf(at_mouth, 1.45, minf(1.0, t * 4.0)) * k))
	return out


# --- Shape ----------------------------------------------------------------

## The sock at `x` in layout units: its middle in metres, height, half width and folds.
static func slice_at(x: float) -> Dictionary:
	var i := 0
	while i < SHAPE.size() - 2 and SHAPE[i + 1][0] < x:
		i += 1
	var a: Array = SHAPE[i]
	var b: Array = SHAPE[i + 1]
	var before: Array = SHAPE[maxi(i - 1, 0)]
	var after: Array = SHAPE[mini(i + 2, SHAPE.size() - 1)]
	var t := clampf((x - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var out := {}
	for n: Array in [["high", 1], ["half", 2], ["folds", 3], ["bend", 4]]:
		out[n[0]] = cubic_interpolate(a[n[1]], b[n[1]], before[n[1]], after[n[1]], t)
	var j := 0
	while j < REACH.size() - 2 and REACH[j + 1][0] < x:
		j += 1
	out.z = lerpf(REACH[j][1], REACH[j + 1][1], clampf((x - REACH[j][0]) / (REACH[j + 1][0] - REACH[j][0]), 0.0, 1.0)) * Kitchen.K + out.bend * Kitchen.K / 2.85
	out.half *= Kitchen.K / 2.85
	return out


## Knitted cloth that keeps a little of the shape of her foot: slouching folds at the leg,
## a bulge for the heel, and flat where her toes were.
func _weave() -> void:
	var k := Kitchen.K / 2.85
	var st := Cloth.begin()
	var solid := Cloth.begin()
	var from: float = SHAPE[0][0]
	var to: float = SHAPE[SHAPE.size() - 1][0]
	var layers := []
	for layer in 3:  # the outside, the lining, and what you bump into
		var points := []
		for i in RINGS + 1:
			var x := lerpf(from, to, float(i) / RINGS)
			var m := (x - from) * Kitchen.K  # metres from the mouth
			var form := slice_at(x)
			var thin := YARN * float(layer == 1)
			var row := []
			for j in AROUND + 1:
				var above := j <= 40
				# From one edge over the top to the other, and back along the floor.
				var a := PI * j / 40.0 if above else PI * (1.0 + (j - 40) / 16.0)
				var half: float = form.half - thin * k
				var z := cos(a) * half
				var y := 0.004 + 0.026 * float(layer == 1)
				var crease := 1.0
				if above:
					var fold := 0.6 * sin(m * 1.7 + 0.8 * sin(z * 0.9 + m * 0.3)) + 0.4 * sin(m * 3.1 - z * 1.1 + 1.0)
					fold += 0.5 * sin(z * 2.3 + sin(m * 0.8) * 1.5)
					# Folds are sharp on top and wide in between.
					fold = 1.5 * pow(clampf(fold * 0.4 + 0.5, 0.0, 1.0), 1.6) - 0.5
					crease = lerpf(1.0, 0.8 + 0.2 * smoothstep(-0.5, 0.6, fold), minf(1.0, form.folds * 8.0))
					# The opening has slumped to one side.
					var slump := smoothstep(4.0, 0.0, m) * (0.22 * sin(a * 2.0) - 0.12 * sin(a * 3.0 + 0.6))
					var high: float = form.high * (1.0 + slump) + form.folds * fold
					y += maxf(0.02, high * pow(sin(a), 0.55) - thin) * k * float(j > 0 and j < 40)
				if i == RINGS:
					z *= 0.02
					y = 0.03
				if layer == 2:
					row.append(Cloth.knot(Vector3((x - MIDDLE) * Kitchen.K, y * 0.9, form.z + z * 0.94), Vector2.ZERO, Vector2.ZERO, Color.WHITE))
					continue
				var middle := minf(0.25, form.high * 0.4) * k
				row.append(Cloth.knot(Vector3((x - MIDDLE) * Kitchen.K, y, form.z + z), Vector2(m, a * form.half), Vector2(form.z, middle),
					Color(_dye(x, z / maxf(0.1, form.half), above, layer == 1) * crease, float(layer))))
			points.append(row)
		if layer == 2:
			Cloth.weave(solid, points)
		else:
			layers.append(points)
			Cloth.weave(st, points, layer == 1)
	# The edge of the opening.
	Cloth.weave(st, [layers[1][0], layers[0][0]])
	mesh = Cloth.finish(st, paint)
	paint.set_shader_parameter("thick", YARN)
	paint.set_shader_parameter("bands", Vector4(0.7, 1.5, 2.1, 2.9) * k)
	paint.set_shader_parameter("band_color", Smells.KNIT_STRIPE)
	add_child(mesh)
	walls.append(_wall(solid.commit().get_faces(), true))


func _wall(faces: PackedVector3Array, both_sides: bool) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var form_ := ConcavePolygonShape3D.new()
	form_.backface_collision = both_sides
	form_.set_faces(faces)
	shape.shape = form_
	body.add_child(shape)
	add_child(body)
	return shape


## The thread around the knot, hidden until there is one.
func _tie() -> void:
	var k := Kitchen.K / 2.85
	var red := Toon.mat(Color("e0405a"), 0.01)
	var at := mouth_at() + Vector3(KNOT_AT, 0, 0)
	for turn in 4:
		var ring := PackedVector3Array()
		for n in 25:
			var a := TAU * n / 24.0
			ring.append(at + Vector3(0.05 * (turn - 1.5), sin(a) * 0.3, cos(a) * 0.3) * k)
		_thread.add_child(Toon.mesh(Carry.tube(ring, 0.035 * k), red))
	for side: float in [-1.0, 1.0]:
		_thread.add_child(Toon.mesh(Carry.tube(PackedVector3Array([at + Vector3(0, 0.3, 0) * k, at + Vector3(-0.2, 0.5, 0.25 * side) * k,
			at + Vector3(-0.35, 0.35, 0.6 * side) * k, at + Vector3(-0.4, 0.05, 0.8 * side) * k]), 0.035 * k), red))
	for part: MeshInstance3D in _thread.get_children():
		part.set_meta("apart", true)
	_thread.visible = false
	add_child(_thread)


## Pink at the heel and the toes, and grey where she walked on it.
func _dye(x: float, across: float, above: bool, lining: bool) -> Color:
	var heel := smoothstep(1.0, 0.8, Vector2((x + 3.2) / 1.25, (across - 1.0) / 0.95).length())
	var toes := smoothstep(0.62, 0.72, x)
	var c := Smells.KNIT.lerp(Smells.KNIT_STRIPE, maxf(heel, toes))
	var worn := smoothstep(-3.8, -2.6, x) * (0.22 if above else 0.6) * (0.6 + 0.4 * sin(x * 5.0 + across * 4.0))
	if lining:
		worn = 0.25 + 0.35 * smoothstep(-2.0, 1.5, x)
	return c.lerp(Smells.GRIME, worn)
