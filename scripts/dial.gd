class_name Dial
extends Node3D
## The face of a clock, with hands that tell the time in the house. It looks to its own +Z,
## and one metre of it is its radius: scale it to size. All of them read `now`.

const WAKE := 7.0  # o'clock, when a day begins
const HOURS := 20.0  # hours that a day of yours lasts, until you should have been asleep long ago
const PICTURE := preload("res://props/clock_dial.png")

static var now := 0.0  # how much of the day is over, from 0 to 1
static var _papers := {}  # by the size of the house
var stopped := -1.0  # what it was when its battery went, or -1
var _hands: Array[Node3D] = []


static func hour(part: float) -> float:
	return fmod(WAKE + HOURS * part, 24.0)


## As you would read it off, like "7:05".
static func read(part: float) -> String:
	var minutes := int(hour(part) * 60.0 + 0.01)
	return "%d:%02d" % [minutes / 60, minutes % 60]


## `rim` is its colour, or transparent for a clock that has its own.
func _init(rim := Color.TRANSPARENT, tint := Color("3a2c44"), seconds := true) -> void:
	if not _papers.has(Kitchen.K):
		_papers[Kitchen.K] = Toon.room(Toon.Kind.PICTURE, Color.WHITE).duplicate()
		_papers[Kitchen.K].set_shader_parameter("picture", PICTURE)
	add_child(Toon.mesh(_disc(), _papers[Kitchen.K]))
	if rim.a > 0.0:
		# Round on the outside, with a step down to the glass.
		var ring := Toon.lathe(PackedVector2Array([Vector2(1.0, -0.02), Vector2(1.0, 0.1), Vector2(1.03, 0.14), Vector2(1.08, 0.16),
			Vector2(1.14, 0.14), Vector2(1.18, 0.08), Vector2(1.18, -0.16), Vector2(1.12, -0.2), Vector2(0.0, -0.2)]), Toon.room(Toon.Kind.PAINT, rim), 40)
		ring.rotation.x = PI / 2.0
		add_child(ring)
	_hands.append(_hand(0.5, 0.055, 0.03, tint))
	_hands.append(_hand(0.78, 0.038, 0.05, tint))
	if seconds:
		_hands.append(_hand(0.82, 0.014, 0.07, Color("e0405a")))
	for m in find_children("*", "MeshInstance3D", true, false):
		m.set_meta("apart", true)  # or its hands would be merged into the wall
	_show()


## A long hand with a point, a tail and a hub, all in one.
func _hand(long: float, wide: float, out: float, color: Color) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var line: Array[Vector2] = [Vector2(-wide * 0.7, -0.17), Vector2(wide * 0.7, -0.17), Vector2(wide, long * 0.72), Vector2(0, long), Vector2(-wide, long * 0.72)]
	var hub: Array[Vector2] = []
	for i in 14:
		hub.append(Vector2.from_angle(TAU * i / 14.0) * (0.05 + wide * 0.5))
	for shape: Array[Vector2] in [line, hub]:
		for i in range(1, shape.size() - 1):
			for p: Vector2 in [shape[0], shape[i + 1], shape[i]]:
				st.add_vertex(Vector3(p.x, p.y, 0))
	var node := Toon.mesh(st.commit(), Toon.mat(color))
	node.position.z = out
	add_child(node)
	return node


static func _disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	const SIDES := 40
	for i in SIDES:
		for a: Vector2 in [Vector2.ZERO, Vector2.from_angle(-TAU * i / SIDES), Vector2.from_angle(-TAU * (i + 1) / SIDES)]:
			st.set_uv(Vector2(0.5 + a.x * 0.5, 0.5 - a.y * 0.5))
			st.add_vertex(Vector3(a.x, a.y, 0))
	return st.commit()


func _process(_dt: float) -> void:
	if is_visible_in_tree() and Engine.get_process_frames() % 6 == 0:
		_show()


func _show() -> void:
	var at := hour(now if stopped < 0.0 else stopped)
	_hands[0].rotation.z = -TAU * at / 12.0
	_hands[1].rotation.z = -TAU * fmod(at, 1.0)
	if _hands.size() > 2 and stopped < 0.0:
		# It ticks: once a second, whatever the others do.
		_hands[2].rotation.z = -TAU * floorf(fmod(Time.get_ticks_msec() * 0.001, 60.0)) / 60.0
