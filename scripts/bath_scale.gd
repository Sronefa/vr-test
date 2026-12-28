class_name BathScale
extends Node3D
## The scale in the bathroom: a plate of glass on four old springs. When she stands on it, it
## comes down on whatever hides underneath, and you see her soles flat on the glass. Who
## moves it is SoleTricks.Weighing.

const AT := Vector3(66, 0, 24)  # layout units
const SIDE := 6.0
const REST := 0.807  # how high the underside is
const GLASS := 0.09

var under := REST:  # the underside of the glass now, in layout units
	set(to):
		under = to
		_show()
var _plate := StaticBody3D.new()
var _springs: Array[MeshInstance3D] = []
var lit := 0.0:  # the display comes on when she stands on it
	set(to):
		lit = to
		_glass.albedo_color = Color(0.62, 0.8, 0.95, 0.16).lerp(Color(1.0, 0.9, 0.85, 0.12), to)
var _glass := StandardMaterial3D.new()
var _needle := Node3D.new()


func _init() -> void:
	var k := Kitchen.K
	position = AT * k
	_plate.collision_layer = Layers.WORLD
	_plate.collision_mask = 0
	add_child(_plate)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIDE, GLASS, SIDE) * k
	shape.shape = box
	_plate.add_child(shape)
	var glass := _glass
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.62, 0.8, 0.95, 0.16)
	_plate.add_child(Toon.box(Vector3(SIDE - 0.3, GLASS * 0.8, SIDE - 0.3) * k, glass))
	var steel := Toon.room(Toon.Kind.METAL, Color("aab4cc"))
	for s: float in [-1.0, 1.0]:
		var long := Toon.bevel(Vector3(SIDE, GLASS * 1.5, 0.3) * k, steel, 0.02 * k)
		long.position.z = s * (SIDE - 0.3) / 2.0 * k
		_plate.add_child(long)
		var short := Toon.bevel(Vector3(0.3, GLASS * 1.5, SIDE) * k, steel, 0.02 * k)
		short.position.x = s * (SIDE - 0.3) / 2.0 * k
		_plate.add_child(short)
	# The dial, behind the glass at the far edge. Its needle is all she cares about.
	var face := Toon.cylinder(0.75 * k, 0.05 * k, Toon.mat(Color("fdf8ee"), 0.0))
	face.position = Vector3(2.0, 0.02, 0) * k
	_plate.add_child(face)
	_needle.position = Vector3(2.0, 0.055, 0) * k
	var hand := Toon.box(Vector3(0.6, 0.015, 0.05) * k, Toon.mat(Color("e0405a"), 0.0))
	hand.position.x = 0.28 * k
	_needle.add_child(hand)
	_plate.add_child(_needle)
	var dark := Toon.room(Toon.Kind.METAL, Color("3a3d4e"))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := Toon.cylinder(0.32 * k, 0.1 * k, dark)
			foot.position = Vector3(x * 2.6, 0.05, z * 2.6) * k
			add_child(foot)
			var points := PackedVector3Array()
			for i in 41:
				var a := i / 40.0 * TAU * 5.0
				points.append(Vector3(cos(a) * 0.2, i / 40.0, sin(a) * 0.2) * k)
			var spring := Toon.cord(points, 0.035 * k, steel, 5)
			spring.position = Vector3(x * 2.6, 0.08, z * 2.6) * k
			add_child(spring)
			_springs.append(spring)
	_show()


## The top of the glass, in metres.
func top() -> float:
	return (under + GLASS) * Kitchen.K


func _show() -> void:
	_plate.position.y = (under + GLASS / 2.0) * Kitchen.K
	for s in _springs:
		s.scale.y = maxf(0.05, under - 0.1)
	_needle.rotation.y = -4.6 * clampf(1.0 - under / REST, 0.0, 1.0)


## Under the plate, or half under it.
func covers(p: Vector3) -> bool:
	var d := p / Kitchen.K - AT
	return maxf(absf(d.x), absf(d.z)) < SIDE / 2.0 - 0.05 and d.y < REST
