class_name Kitchen
extends Node3D
## The kitchen, built around a player who is 3 cm tall unless the size changes.
## North is -Z. Furniture is laid out in units of 5 cm of real kitchen, and K
## turns those into player metres. Things sized for the player use metres.

## The one number behind every size in the game: how tall the player is, in cm.
## The player's body, reach and speed stay human, and the world grows around them.
static var size_cm := 3.0
static var K: float:
	get: return 8.55 / size_cm
static var HALF_X: float:
	get: return 40.0 * K
static var HALF_Z: float:
	get: return 30.0 * K
static var COUNTER_TOP: float:
	get: return 18.0 * K
const COUNTER_FRONT := -18.0  # layout units
static var CELL: float:
	get: return 2.0 * K
static var HOME: Vector3:
	get: return Vector3(-HALF_X - 4.5, 0.0, 15.0 * K)
static var DOLLHOUSE: Vector3:
	get: return Vector3(-30.0 * K, COUNTER_TOP, -23.0 * K)
## Clearance under skirting boards and litter: 4 cm in the real kitchen.
static var GAP: float:
	get: return 0.807 * K

const WOOD := Color("d9a066")
const CREAM := Color("fff3dc")
const TEAL := Color("5fb8a8")
const STEEL := Color("c9d3e0")
const PINK := Color("ff9eb5")

## Where she likes to stand, and what she faces there, in layout units.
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


## Fixed supplies in metres. Food and water are laid out anew each day.
func supply_spawns() -> Array:
	var h := HOME
	return [
		["tissue", h + Vector3(-1.2, 0.4, -1.8)],
		["thread", h + Vector3(-1.2, 0.4, 1.8)],
		["match", Vector3(-12, 0, -20) * K + Vector3(0, 0.4, 0)],
		["match", Vector3(-39.5, 0, 24) * K + Vector3(0, 0.4, 0)],
		["thread", Vector3(-22, 0, -3) * K + Vector3(0, 0.4, 0)],
		["tissue", Vector3(6, 0, 6) * K + Vector3(0, 0.4, 0)],
	]


## Places where old crumbs turn up. The last two are fresh food, high up.
func food_spots() -> Array:
	var out := []
	for p: Vector3 in [Vector3(-39.4, 0, 6), Vector3(-34, 0, 16), Vector3(-28, 0, 14), Vector3(-22, 0, -3),
			Vector3(-30, 0, -20), Vector3(-15, 0, 12), Vector3(-10, 0, -20), Vector3(-14, 0, 3), Vector3(4, 0, 8),
			Vector3(12, 0, 12), Vector3(31, 0, -22), Vector3(2, 0, -8)]:
		out.append(p * K + Vector3(0, 0.4, 0))
	for p: Vector3 in [Vector3(14, 15, 8), Vector3(-4, 18, -21)]:
		out.append(p * K + Vector3(0, 0.4, 0))
	return out


## Beads of water: the leak below the sink, and the drip by the fridge.
func water_spots() -> Array:
	var out := []
	for p: Vector3 in [Vector3(-24, 0, -20), Vector3(-25, 0, -20.5), Vector3(-23.4, 0, -21), Vector3(27, 0, -19),
			Vector3(-39.4, 0, -4)]:
		out.append(p * K + Vector3(0, 0.4, 0))
	return out


## True when furniture protects this spot from her feet.
func is_covered(p: Vector3) -> bool:
	return cover_at(p) >= 0 or p.x < -HALF_X + 0.2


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
		out.x = (r.end.x if front.x > 0.0 else r.position.x) + front.x * 13.0 * K
	else:
		out.z = (r.end.y if front.z > 0.0 else r.position.y) + front.z * 13.0 * K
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
				if r.grow(2.6 * K).has_point(p):
					_grid.set_point_solid(Vector2i(x, y))
					break


## A solid box standing on `base` (centre of its underside), in metres.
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


## The same in layout units, for furniture.
func big(base: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	return block(base * K, size * K, mat)


## A shape without collision, in layout units.
func deco(node: MeshInstance3D, pos: Vector3) -> void:
	node.position = pos * K
	node.scale *= K
	add_child(node)


## Something to climb, in metres. `mantle` is the height to hop onto at the top.
func climb(base: Vector3, size: Vector3, mat: Material, mantle := -1.0, inward := Vector3.ZERO) -> void:
	var body := block(base, size, mat, Layers.CLIMB)
	if mantle >= 0.0:
		body.set_meta("mantle", mantle)
		body.set_meta("inward", inward)


## Floor area in layout units that she walks around.
func _keep_off(x: float, z: float, w: float, d: float) -> void:
	_blocked.append(Rect2(x * K, z * K, w * K, d * K))


func _cover(rect: Rect2, height: float, front: Vector3) -> void:
	covers.append({rect = rect, height = height, front = front})


func _build_room() -> void:
	const WALL := 50.0
	big(Vector3(0, -2, 0), Vector3(82, 2, 62), Toon.mat(Color("f7e3c8"), 0.0, Color("e8bfa0"), 8.0 * K))
	var wall := Toon.mat(Color("ffe9d2"))
	big(Vector3(0, 0, -31), Vector3(82, WALL, 2), wall)
	big(Vector3(0, 0, 31), Vector3(82, WALL, 2), wall)
	big(Vector3(41, 0, 0), Vector3(2, WALL, 60), wall)
	# The west wall is thin, with the mouse hole in it.
	var x := -HALF_X - 0.5
	var north := HOME.z - 1.3 + HALF_Z
	var south := HALF_Z - HOME.z - 1.3
	block(Vector3(x, 0, -HALF_Z + north / 2.0), Vector3(1, WALL * K, north), wall)
	block(Vector3(x, 0, HALF_Z - south / 2.0), Vector3(1, WALL * K, south), wall)
	block(Vector3(x, 2.4, HOME.z), Vector3(1, WALL * K - 2.4, 2.6), wall)
	big(Vector3(0, WALL, 0), Vector3(82, 1, 62), Toon.mat(Color("fffaf0")))
	big(Vector3(24, 1.2, 29.8), Vector3(18, 41, 0.6), Toon.mat(WOOD))
	deco(Toon.box(Vector3(24, 15, 0.3), Toon.mat(Color("a8e0ff"))), Vector3(-20, 33, -29.9))
	for bar: float in [-32.0, -20.0, -8.0]:
		deco(Toon.box(Vector3(0.8, 16, 0.6), Toon.mat(Color.WHITE)), Vector3(bar, 33, -29.7))
	_build_skirting()


## Loose skirting boards leave a gap along the walls: feet can't follow you in,
## but her fingers can.
func _build_skirting() -> void:
	var depth := 1.4 * K
	var tall := 4.6 * K
	var board := Toon.mat(Color("fff8ee"))
	block(Vector3(-HALF_X + depth / 2.0, GAP, 6.0 * K), Vector3(depth, tall, 48.0 * K), board)
	_cover(Rect2(-HALF_X, -18.0 * K, depth, 48.0 * K), GAP, Vector3(1, 0, 0))
	block(Vector3(-10.0 * K, GAP, HALF_Z - depth / 2.0), Vector3(48.0 * K, tall, depth), board)
	_cover(Rect2(-34.0 * K, HALF_Z - depth, 48.0 * K, depth), GAP, Vector3(0, 0, -1))
	block(Vector3(HALF_X - depth / 2.0, GAP, 6.0 * K), Vector3(depth, tall, 46.0 * K), board)
	_cover(Rect2(HALF_X - depth, -17.0 * K, depth, 46.0 * K), GAP, Vector3(-1, 0, 0))


func _build_counter() -> void:
	# Cabinets stand on legs, so there is a dark space beneath, too deep to reach.
	var front := Toon.mat(TEAL)
	big(Vector3(-20, 2.2, -24), Vector3(40, 14.8, 12), front)
	big(Vector3(14, 2.2, -24), Vector3(12, 14.8, 12), front)
	big(Vector3(4, 2.2, -24), Vector3(8, 14.8, 12), Toon.mat(Color("4b4f63")))
	big(Vector3(-10, 17, -24), Vector3(60, 1, 12), Toon.mat(CREAM))
	for x: float in [-39.0, -26.0, -13.0, 0.5, 7.5, 19.0]:
		big(Vector3(x, 0, -28), Vector3(1, 2.2, 1), Toon.mat(Color("7b5b45")))
		big(Vector3(x, 0, -19.5), Vector3(1, 2.2, 1), Toon.mat(Color("7b5b45")))
	_cover(Rect2(-40.0 * K, -30.0 * K, 60.0 * K, 12.0 * K), 2.2 * K, Vector3(0, 0, 1))
	_keep_off(-40, -30, 60, 12)
	for x: float in [-33.0, -20.0, -7.0, 14.0]:
		deco(Toon.box(Vector3(11, 14, 0.15), Toon.mat(Color("6fcab9"))), Vector3(x, 9.6, COUNTER_FRONT + 0.05))
		deco(Toon.box(Vector3(4, 0.35, 0.35), Toon.mat(STEEL)), Vector3(x, 13.6, COUNTER_FRONT + 0.4))
	# A towel over the oven door handle: the way up.
	var face := COUNTER_FRONT * K
	deco(Toon.box(Vector3(7, 0.4, 0.4), Toon.mat(STEEL)), Vector3(4, 14.8, COUNTER_FRONT + 0.3))
	climb(Vector3(4.0 * K, 0.8, face + 0.5), Vector3(3.4 * K, 17.1 * K - 0.8, 0.25),
		Toon.mat(PINK, 0.0, Color("fff0f3"), 0.85 * K))
	# The edge of the worktop, all the way along.
	climb(Vector3(-10.0 * K, 17.1 * K, face + 0.25), Vector3(60.0 * K, 0.9 * K, 0.5), Toon.mat(Color("e8d3ae")),
		COUNTER_TOP, Vector3(0, 0, -1.2))
	# On the worktop.
	big(Vector3(-20, 18, -28), Vector3(7, 2.4, 1), Toon.mat(STEEL))
	big(Vector3(12, 18, -26), Vector3(8, 6, 5), Toon.mat(Color("ff7f6e")))
	big(Vector3(-10, 18, -27), Vector3(3, 6, 3), Toon.mat(Color("ffd166")))
	for x: float in [2.0, 6.0]:
		deco(Toon.cylinder(1.6, 0.15, Toon.mat(Color("2f3140"))), Vector3(x, 18.05, -24))
	# The puddle under the sink.
	var water := Toon.cylinder(9.0, 0.03, Toon.mat(Color("9fdcff")))
	water.position = Vector3(-24.2, 0, -20.4) * K + Vector3(0, 0.015, 0)
	add_child(water)


func _build_fridge() -> void:
	big(Vector3(31, 1.0, -23.5), Vector3(14, 36, 13), Toon.mat(Color("eef4ff")))
	deco(Toon.box(Vector3(14.1, 0.3, 0.2), Toon.mat(Color("9fb0c8"))), Vector3(31, 24, -17))
	for y: float in [16.0, 30.0]:
		deco(Toon.box(Vector3(0.5, 8, 0.5), Toon.mat(STEEL)), Vector3(25.5, y, -16.6))
	for x: float in [25.0, 37.0]:
		for z: float in [-29.0, -18.0]:
			big(Vector3(x, 0, z), Vector3(1, 1, 1), Toon.mat(Color("5a6272")))
	_cover(Rect2(24.0 * K, -30.0 * K, 14.0 * K, 13.0 * K), K, Vector3(0, 0, 1))
	_keep_off(20, -30, 20, 13)


func _build_table() -> void:
	var wood := Toon.mat(WOOD)
	big(Vector3(12, 14, 10), Vector3(28, 1, 16), wood)
	for x: float in [0.0, 24.0]:
		for z: float in [4.0, 16.0]:
			big(Vector3(x, 0, z), Vector3(1.4, 14, 1.4), wood)
	_cover(Rect2(-2.0 * K, 2.0 * K, 28.0 * K, 16.0 * K), 14.0 * K, Vector3(0, 0, 1))
	_keep_off(-2, 2, 28, 16)
	# Tablecloth corner you can climb, then hop onto the table.
	var cloth := Toon.mat(Color("ff6f91"), 0.0, Color("fff5f7"), 1.6 * K)
	var side := 18.0 * K
	climb(Vector3(4.0 * K, 0.9, side + 0.2), Vector3(5.0 * K, 14.2 * K - 0.9, 0.25), cloth)
	climb(Vector3(4.0 * K, 14.2 * K, side + 0.25), Vector3(5.0 * K, 0.8 * K, 0.5), cloth, 15.0 * K, Vector3(0, 0, -1.4))
	deco(Toon.cylinder(3.0, 0.3, Toon.mat(Color.WHITE), 3.6), Vector3(18, 15.15, 10))
	# A chair pushed in on the south side.
	var chair := Toon.mat(Color("b5713c"))
	big(Vector3(18, 8.4, 20), Vector3(9, 0.8, 9), chair)
	big(Vector3(18, 9.2, 24.1), Vector3(9, 11, 0.8), chair)
	for x: float in [14.2, 21.8]:
		for z: float in [16.4, 23.8]:
			big(Vector3(x, 0, z), Vector3(0.9, 8.4, 0.9), chair)
	_cover(Rect2(13.5 * K, 15.5 * K, 9.0 * K, 9.0 * K), 8.4 * K, Vector3(-1, 0, 0))
	_keep_off(13.5, 15.5, 9, 9)


func _build_clutter() -> void:
	big(Vector3(-31, 0, 24), Vector3(7, 13, 7), Toon.mat(Color("8d9bb5")))
	_keep_off(-34.5, 20.5, 7, 7)
	# Litter to run to. Each piece is a low tunnel: safe from feet, not from fingers.
	_tunnel(Vector3(-22, 0, -3), Vector2(22, 12), Color("ffb347"), true)   # cereal box
	_tunnel(Vector3(-28, 0, 14), Vector2(8, 12), Color("8fd3ff"), false)   # folded card
	_tunnel(Vector3(-14, 0, 3), Vector2(10, 7), Color("ff8f8f"), true)     # sweet wrapper
	_tunnel(Vector3(-15, 0, 15), Vector2(8, 11), Color("b7e08a"), false)   # tea packet
	_tunnel(Vector3(2, 0, -6), Vector2(12, 7), Color("d9b8ff"), true)      # chocolate box
	_tunnel(Vector3(20, 0, -6), Vector2(9, 9), Color("ffd98a"), true)      # receipt
	_tunnel(Vector3(36, 0, 8), Vector2(8, 10), Color("9fe0cf"), false)     # bottle label


## An open-ended box. `at` is in layout units, `size` in metres for a 3 cm player.
func _tunnel(at: Vector3, size: Vector2, color: Color, along_x: bool) -> void:
	var c := at * K
	size *= K / 2.85
	var mat := Toon.mat(color, 0.03)
	block(c + Vector3(0, GAP, 0), Vector3(size.x, 0.2, size.y), mat)
	for s: float in [-1.0, 1.0]:
		if along_x:
			block(c + Vector3(0, 0, s * (size.y / 2.0 - 0.1)), Vector3(size.x, GAP, 0.2), mat)
		else:
			block(c + Vector3(s * (size.x / 2.0 - 0.1), 0, 0), Vector3(0.2, GAP, size.y), mat)
	var rect := Rect2(Vector2(c.x, c.z) - size / 2.0, size)
	_cover(rect, GAP, Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1))
	_blocked.append(rect)


func _build_home() -> void:
	var dark := Toon.mat(Color("8a6a55"))
	var h := HOME + Vector3(-0.5, 0, 0)
	block(h + Vector3(0, -1, 0), Vector3(8, 1, 6), dark)
	block(h + Vector3(0, 2.6, 0), Vector3(8, 0.4, 6), dark)
	block(h + Vector3(-3.7, 0, 0), Vector3(0.6, 2.6, 6), dark)
	for s: float in [-1.0, 1.0]:
		block(h + Vector3(0, 0, s * 2.8), Vector3(8, 2.6, 0.4), dark)
	var rug := Toon.cylinder(1.3, 0.04, Toon.mat(PINK))
	rug.position = HOME + Vector3(0, 0.02, 0)
	add_child(rug)
	# A folded tissue to sleep on.
	block(h + Vector3(-2.3, 0, 0), Vector3(1.3, 0.12, 2.2), Toon.mat(Color("f4f6ff"), 0.012))
	var lamp := OmniLight3D.new()
	lamp.position = HOME + Vector3(-2, 2.1, 0)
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
