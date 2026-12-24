class_name Kitchen
extends Node3D
## The kitchen at 20 times life size, which makes the player about 8.5 cm tall.
## North is -Z. Sizes are in player metres.

const HALF_X := 40.0
const HALF_Z := 30.0
const WALL_H := 50.0
const COUNTER_TOP := 18.0
const COUNTER_FRONT := -18.0
const CELL := 2.0
const HOME := Vector3(-43.5, 0.0, 15.0)
const HOME_EXIT := Vector3(-37.0, 0.0, 15.0)
const DOLLHOUSE := Vector3(-30.0, COUNTER_TOP, -23.0)

const WOOD := Color("d9a066")
const CREAM := Color("fff3dc")
const TEAL := Color("5fb8a8")
const STEEL := Color("c9d3e0")
const PINK := Color("ff9eb5")

## Where she likes to stand, and what she faces there.
const SPOTS := [
	{pos = Vector3(28, 0, -9), look = Vector3(30, 0, -30), text = "Hmm, what do I feel like..."},
	{pos = Vector3(2, 0, -13), look = Vector3(2, 0, -30), text = "Is this burning?"},
	{pos = Vector3(-20, 0, -13), look = Vector3(-20, 0, -30), text = "Ugh, dishes."},
	{pos = Vector3(-8, 0, 10), look = Vector3(12, 0, 10), text = "Where did I leave my phone?"},
	{pos = Vector3(-26, 0, 4), look = Vector3(-40, 0, 10), text = "Did something just move?"},
	{pos = Vector3(32, 0, 22), look = Vector3(0, 0, 10), text = "La la la~"},
]

## Things to hide under: floor rectangle, clearance, and how she reaches in.
var covers: Array[Dictionary] = []
var dollhouse: Node3D
var _grid := AStarGrid2D.new()
var _blocked: Array[Rect2] = []


func _ready() -> void:
	_build_room()
	_build_counter()
	_build_fridge()
	_build_table()
	_build_clutter()
	_build_home()
	_build_dollhouse()
	_build_grid()


func item_spawns() -> Array:
	return [
		["cookie", Vector3(10, 0.4, 12)],
		["berry", Vector3(-24, 0.4, -20)],
		["sugar", Vector3(14, 15.6, 8)],
		["cheese", Vector3(-4, COUNTER_TOP + 0.5, -21)],
		["cookie", Vector3(31, 0.4, -22)],
		["tissue", Vector3(-43.8, 0.4, 13.8)],
		["thread", Vector3(-43.8, 0.4, 16.2)],
		["thread", Vector3(-28, 0.4, 27.5)],
		["tissue", Vector3(6, 0.4, 6)],
		["match", Vector3(-12, 0.4, -20)],
		["match", Vector3(18, 0.4, 14)],
		["toothpick", Vector3(-34, 0.4, 9)],
		["toothpick", Vector3(-1, 0.4, -19)],
	]


## True when furniture protects this spot from her feet.
func is_covered(p: Vector3) -> bool:
	return cover_at(p) >= 0 or p.x < -HALF_X


func cover_at(p: Vector3) -> int:
	for i in covers.size():
		var c := covers[i]
		if p.y < c.height and (c.rect as Rect2).has_point(Vector2(p.x, p.z)):
			return i
	return -1


## Where she kneels to look at `p`: far enough back to see under the edge.
func lookout(p: Vector3) -> Vector3:
	var i := cover_at(p)
	if i < 0:
		return p
	var front: Vector3 = covers[i].front
	var r: Rect2 = covers[i].rect
	var out := p
	if front.x != 0.0:
		out.x = (r.end.x if front.x > 0.0 else r.position.x) + front.x * 13.0
	else:
		out.z = (r.end.y if front.z > 0.0 else r.position.y) + front.z * 13.0
	return out


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _nearest_free(from)
	var b := _nearest_free(to)
	var out := PackedVector3Array()
	for p in _grid.get_point_path(a, b, true):
		out.append(Vector3(p.x, 0, p.y))
	if out.size() > 1:
		out.remove_at(0)
	return out


func can_stand(p: Vector3) -> bool:
	var c := _cell(p)
	return _grid.is_in_boundsv(c) and not _grid.is_point_solid(c)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))


func _nearest_free(p: Vector3) -> Vector2i:
	var c := _cell(p)
	var r := _grid.region
	c = c.clamp(r.position, r.end - Vector2i.ONE)
	if not _grid.is_point_solid(c):
		return c
	for radius in range(1, 24):
		var best := c
		var best_d := INF
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var n := c + Vector2i(x, y)
				if _grid.is_in_boundsv(n) and not _grid.is_point_solid(n):
					var d := Vector2(x, y).length()
					if d < best_d:
						best_d = d
						best = n
		if best_d < INF:
			return best
	return c


func _build_grid() -> void:
	_grid.region = Rect2i(-18, -13, 37, 27)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in range(-18, 19):
		for y in range(-13, 14):
			var p := Vector2(x, y) * CELL
			for r in _blocked:
				if r.grow(2.6).has_point(p):
					_grid.set_point_solid(Vector2i(x, y))
					break


## A solid box standing on `base` (centre of its underside).
func block(base: Vector3, size: Vector3, mat: Material, layer := Layers.WORLD) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = base + Vector3(0, size.y / 2.0, 0)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	body.add_child(Toon.box(size, mat))
	add_child(body)
	return body


## Something to climb. `mantle` is the surface height to hop onto at the top.
func climb(base: Vector3, size: Vector3, mat: Material, mantle := -1.0, inward := Vector3.ZERO) -> void:
	var body := block(base, size, mat, Layers.CLIMB)
	if mantle >= 0.0:
		body.set_meta("mantle", mantle)
		body.set_meta("inward", inward)


func _footprint(centre: Vector3, size: Vector2) -> Rect2:
	return Rect2(Vector2(centre.x, centre.z) - size / 2.0, size)


func _build_room() -> void:
	block(Vector3(0, -2, 0), Vector3(82, 2, 62), Toon.mat(Color("f7e3c8"), 0.0, Color("e8bfa0"), 8.0))
	var wall := Toon.mat(Color("ffe9d2"))
	block(Vector3(0, 0, -HALF_Z - 1), Vector3(82, WALL_H, 2), wall)
	block(Vector3(0, 0, HALF_Z + 1), Vector3(82, WALL_H, 2), wall)
	block(Vector3(HALF_X + 1, 0, 0), Vector3(2, WALL_H, 60), wall)
	# The west wall has the mouse hole in it, at z 13.7 to 16.3.
	block(Vector3(-HALF_X - 1, 0, -8.15), Vector3(2, WALL_H, 43.7), wall)
	block(Vector3(-HALF_X - 1, 0, 23.15), Vector3(2, WALL_H, 13.7), wall)
	block(Vector3(-HALF_X - 1, 2.4, 15), Vector3(2, WALL_H - 2.4, 2.6), wall)
	block(Vector3(0, WALL_H, 0), Vector3(82, 1, 62), Toon.mat(Color("fffaf0")))
	block(Vector3(24, 0, HALF_Z - 0.2), Vector3(18, 41, 0.6), Toon.mat(WOOD))
	var glass := Toon.box(Vector3(24, 15, 0.3), Toon.mat(Color("a8e0ff")))
	glass.position = Vector3(-20, 33, -HALF_Z + 0.1)
	add_child(glass)
	for x: float in [-32.0, -20.0, -8.0]:
		var bar := Toon.box(Vector3(0.8, 16, 0.6), Toon.mat(Color.WHITE))
		bar.position = Vector3(x, 33, -HALF_Z + 0.3)
		add_child(bar)


func _build_counter() -> void:
	# Cabinets stand on legs, so there is a 2.2 m crawl space beneath.
	var front := Toon.mat(TEAL)
	block(Vector3(-20, 2.2, -24), Vector3(40, 14.8, 12), front)
	block(Vector3(14, 2.2, -24), Vector3(12, 14.8, 12), front)
	block(Vector3(4, 2.2, -24), Vector3(8, 14.8, 12), Toon.mat(Color("4b4f63")))
	block(Vector3(-10, 17, -24), Vector3(60, 1, 12), Toon.mat(CREAM))
	for x: float in [-39.0, -26.0, -13.0, 0.5, 7.5, 19.0]:
		block(Vector3(x, 0, -28), Vector3(1, 2.2, 1), Toon.mat(Color("7b5b45")))
		block(Vector3(x, 0, -19.5), Vector3(1, 2.2, 1), Toon.mat(Color("7b5b45")))
	covers.append({rect = Rect2(-40, -30, 60, 12), height = 2.2, front = Vector3(0, 0, 1)})
	_blocked.append(Rect2(-40, -30, 60, 12))
	var pull := Toon.mat(STEEL)
	for x: float in [-33.0, -20.0, -7.0, 14.0]:
		var trim := Toon.box(Vector3(11, 14, 0.15), Toon.mat(Color("6fcab9")))
		trim.position = Vector3(x, 9.6, COUNTER_FRONT + 0.05)
		add_child(trim)
		climb(Vector3(x, 13.4, COUNTER_FRONT + 0.4), Vector3(4, 0.35, 0.35), pull)
	# Oven door handle with a towel over it: the way up.
	climb(Vector3(4, 14.6, COUNTER_FRONT + 0.6), Vector3(7, 0.4, 0.4), pull)
	climb(Vector3(4, 0.8, COUNTER_FRONT + 0.5), Vector3(3.4, 16.3, 0.25),
		Toon.mat(PINK, 0.0, Color("fff0f3"), 0.85))
	# The edge of the worktop, all the way along.
	climb(Vector3(-10, 17.1, COUNTER_FRONT + 0.25), Vector3(60, 0.9, 0.5), Toon.mat(Color("e8d3ae")),
		COUNTER_TOP, Vector3(0, 0, -1.2))
	# On the worktop.
	block(Vector3(-20, 18, -28), Vector3(7, 2.4, 1), Toon.mat(STEEL))
	block(Vector3(12, 18, -26), Vector3(8, 6, 5), Toon.mat(Color("ff7f6e")))
	block(Vector3(-10, 18, -27), Vector3(3, 6, 3), Toon.mat(Color("ffd166")))
	for x: float in [2.0, 6.0]:
		var ring := Toon.cylinder(1.6, 0.15, Toon.mat(Color("2f3140")))
		ring.position = Vector3(x, 18.05, -24)
		add_child(ring)


func _build_fridge() -> void:
	block(Vector3(31, 1.0, -23.5), Vector3(14, 36, 13), Toon.mat(Color("eef4ff")))
	var line := Toon.box(Vector3(14.1, 0.3, 0.2), Toon.mat(Color("9fb0c8")))
	line.position = Vector3(31, 24, -17)
	add_child(line)
	for y: float in [12.0, 26.0]:
		climb(Vector3(25.5, y, -16.6), Vector3(0.5, 8, 0.5), Toon.mat(STEEL))
	for x: float in [25.0, 37.0]:
		for z: float in [-29.0, -18.0]:
			block(Vector3(x, 0, z), Vector3(1, 1, 1), Toon.mat(Color("5a6272")))
	covers.append({rect = Rect2(24, -30, 14, 13), height = 1.0, front = Vector3(0, 0, 1)})
	_blocked.append(Rect2(20, -30, 20, 13))


func _build_table() -> void:
	var wood := Toon.mat(WOOD)
	block(Vector3(12, 14, 10), Vector3(28, 1, 16), wood)
	for x: float in [0.0, 24.0]:
		for z: float in [4.0, 16.0]:
			block(Vector3(x, 0, z), Vector3(1.4, 14, 1.4), wood)
	covers.append({rect = Rect2(-2, 2, 28, 16), height = 14.0, front = Vector3(0, 0, 1)})
	_blocked.append(Rect2(-2, 2, 28, 16))
	# Tablecloth corner you can climb, then hop onto the table.
	var cloth := Toon.mat(Color("ff6f91"), 0.0, Color("fff5f7"), 1.6)
	climb(Vector3(4, 0.9, 18.2), Vector3(5, 13.3, 0.25), cloth)
	climb(Vector3(4, 14.2, 18.2), Vector3(5, 0.85, 0.3), cloth, 15.0, Vector3(0, 0, -1.4))
	var plate := Toon.cylinder(3.0, 0.3, Toon.mat(Color.WHITE), 3.6)
	plate.position = Vector3(18, 15.15, 10)
	add_child(plate)
	# A chair pushed in on the south side.
	var chair := Toon.mat(Color("b5713c"))
	block(Vector3(18, 8.4, 20), Vector3(9, 0.8, 9), chair)
	block(Vector3(18, 9.2, 24.1), Vector3(9, 11, 0.8), chair)
	for x: float in [14.2, 21.8]:
		for z: float in [16.4, 23.8]:
			block(Vector3(x, 0, z), Vector3(0.9, 8.4, 0.9), chair)
	covers.append({rect = Rect2(13.5, 15.5, 9, 9), height = 8.4, front = Vector3(-1, 0, 0)})
	_blocked.append(Rect2(13.5, 15.5, 9, 9))


func _build_clutter() -> void:
	block(Vector3(-32, 0, 25), Vector3(8, 13, 7), Toon.mat(Color("8d9bb5")))
	_blocked.append(Rect2(-36, 21.5, 8, 7))
	# A dropped cereal box: a tunnel in the open.
	var card := Toon.mat(Color("ffb347"))
	block(Vector3(-22, 2.4, -3), Vector3(9, 0.2, 5), card)
	block(Vector3(-22, 0, -5.4), Vector3(9, 2.4, 0.2), card)
	block(Vector3(-22, 0, -0.6), Vector3(9, 2.4, 0.2), card)
	_blocked.append(Rect2(-26.5, -5.5, 9, 5))
	covers.append({rect = Rect2(-26.5, -5.5, 9, 5), height = 2.4, front = Vector3(1, 0, 0)})


func _build_home() -> void:
	var dark := Toon.mat(Color("8a6a55"))
	block(Vector3(-45, -1, 15), Vector3(6, 1, 6), dark)
	block(Vector3(-45, 2.6, 15), Vector3(6, 0.4, 6), dark)
	block(Vector3(-47.7, 0, 15), Vector3(0.6, 2.6, 6), dark)
	block(Vector3(-45, 0, 12.2), Vector3(6, 2.6, 0.4), dark)
	block(Vector3(-45, 0, 17.8), Vector3(6, 2.6, 0.4), dark)
	var rug := Toon.cylinder(1.3, 0.04, Toon.mat(PINK))
	rug.position = HOME + Vector3(0, 0.02, 0)
	add_child(rug)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-45.5, 2.1, 15)
	lamp.light_color = Color("ffd59a")
	lamp.omni_range = 6.0
	lamp.light_energy = 0.35
	add_child(lamp)


## Where she keeps you: one pretty room, a barred window and a door that is
## only paint. Set dressing for the capture ending, so it has no collision.
func _build_dollhouse() -> void:
	dollhouse = Node3D.new()
	dollhouse.position = DOLLHOUSE
	add_child(dollhouse)
	var paper := Toon.mat(Color("ffc2d1"))
	var trim := Toon.mat(Color("fff6ee"))
	var wood := Toon.mat(WOOD)
	_prop(Vector3(0, 0.02, 0), Vector3(6.4, 0.04, 4.4), Toon.mat(Color("e9b98a")))
	_prop(Vector3(0, 3.25, 0), Vector3(6.6, 0.1, 4.6), trim)
	_prop(Vector3(0, 1.6, -2.25), Vector3(6.6, 3.2, 0.1), paper)
	_prop(Vector3(-3.25, 1.6, 0), Vector3(0.1, 3.2, 4.4), paper)
	_prop(Vector3(3.25, 1.6, 0), Vector3(0.1, 3.2, 4.4), paper)
	# Window wall: a 2.8 by 1.7 opening from 0.75 up.
	_prop(Vector3(0, 0.375, 2.25), Vector3(2.8, 0.75, 0.1), paper)
	_prop(Vector3(0, 2.825, 2.25), Vector3(2.8, 0.75, 0.1), paper)
	for s: float in [-1.0, 1.0]:
		_prop(Vector3(s * 2.35, 1.6, 2.25), Vector3(1.9, 3.2, 0.1), paper)
		_prop(Vector3(s * 1.4, 1.6, 2.18), Vector3(0.1, 1.8, 0.1), trim)
		_prop(Vector3(0, 1.6 + s * 0.85, 2.18), Vector3(2.9, 0.1, 0.1), trim)
	for i in 4:
		_prop(Vector3(-0.84 + 0.56 * i, 1.6, 2.22), Vector3(0.05, 1.7, 0.05), Toon.mat(Color("5a6272")))
	# The painted door, to the left of the window as you face it.
	_prop(Vector3(2.35, 1.05, 2.195), Vector3(1.0, 2.1, 0.01), Toon.mat(Color("8c5a3c")))
	for y: float in [0.6, 1.5]:
		_prop(Vector3(2.35, y, 2.187), Vector3(0.7, 0.65, 0.01), wood)
	_prop(Vector3(2.75, 1.05, 2.18), Vector3(0.08, 0.08, 0.01), Toon.mat(Color("ffd166")))
	# Doll bed and tea table.
	_prop(Vector3(-2.35, 0.25, 0.6), Vector3(1.2, 0.3, 2.2), wood)
	_prop(Vector3(-2.35, 0.47, 0.6), Vector3(1.1, 0.16, 2.1), Toon.mat(PINK))
	_prop(Vector3(-2.35, 0.6, 1.4), Vector3(0.8, 0.14, 0.4), trim)
	_prop(Vector3(1.3, 0.62, 1.2), Vector3(0.9, 0.06, 0.7), trim)
	_prop(Vector3(1.3, 0.3, 1.2), Vector3(0.12, 0.6, 0.12), trim)
	var cup := Toon.cylinder(0.05, 0.08, Toon.mat(PINK), 0.07)
	cup.position = Vector3(1.2, 0.69, 1.15)
	dollhouse.add_child(cup)
	dollhouse.visible = false


func _prop(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := Toon.box(size, mat)
	m.position = pos
	dollhouse.add_child(m)
