class_name SpareJar
extends StaticBody3D
## The punishment jar while you are not in it. It always stands on the kitchen counter, with
## her sock inside and the lid on, so that you know what is waiting. Jar is the one you are
## in: that takes pictures of the room for its glass, and this one takes none.

const AT := Vector3(-5.6, 18, -25.2)  # in layout units, beside the tin and out of the way of every climb


var is_away := false


func _init() -> void:
	position = AT * Kitchen.K
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = Jar.OUTER + 0.08
	tube.height = Jar.TALL + 0.45
	shape.shape = tube
	shape.position.y = tube.height / 2.0
	add_child(shape)
	var clear := ShaderMaterial.new()
	clear.shader = preload("res://shaders/jar_outside.gdshader")
	add_child(Toon.mesh(Jar._round(Jar.OUTER, false), clear))
	var metal := Toon.mat(Color("b8934f"), 0.02)
	var lid := Node3D.new()
	add_child(lid)
	for part: Array in [[Jar.OUTER + 0.08, 0.3, 0.3], [Jar.OUTER + 0.14, 0.08, 0.14]]:
		var ring := Toon.cylinder(part[0], part[1], metal)
		ring.position.y = Jar.TALL + part[2]
		lid.add_child(ring)
	Toon.fuse(lid)
	var foot := Toon.cylinder(Jar.OUTER - 0.05, 0.05, Toon.mat(Color("a9cfc4")))
	foot.position.y = 0.03
	add_child(foot)
	var sock := WornSock.in_round(Jar.INNER - 0.05, 0.95, 0.95, 2.0)
	sock.position.y = 0.05
	add_child(sock)
	add_child(_pressed(sock))


func _ready() -> void:
	away(false)


## While you are in the real one there is no other.
func away(on: bool) -> void:
	is_away = on
	collision_layer = 0 if on else Layers.WORLD


## The side of the wad, bulging against the glass. In the real jar you never see it.
static func _pressed(sock: WornSock) -> MeshInstance3D:
	const SIDES := 48
	const ROWS := 5
	var radius := Jar.INNER - 0.05
	var points := []
	for i in SIDES + 1:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / SIDES)
		var rim := Vector2(out.x, out.z) * radius * 0.999
		var high := sock._rise(rim)
		var row := []
		for j in ROWS + 1:
			var t := j / float(ROWS)
			var at := out * (radius + 0.09 * sin(t * PI) + 0.04 * sin(t * PI) * sin(i * 1.7)) + Vector3(0, 0.05 + t * high, 0)
			row.append(Cloth.knot(at, Vector2(i * TAU / SIDES * radius * 1.4, at.y), Vector2(0.02, 0), Color(sock._dye(rim), 0.0)))
		points.append(row)
	var st := Cloth.begin()
	Cloth.weave(st, points, false)
	return Cloth.finish(st, sock.paint)
