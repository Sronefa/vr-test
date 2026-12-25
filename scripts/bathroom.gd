class_name Bathroom
extends RefCounted
## The bathroom behind the kitchen's east wall, in the same layout units:
## x from 42 to 84, z from -14 to 30.

const LEFT := 42.0
const RIGHT := 84.0
const TOP := -14.0
const BOTTOM := 30.0
const DRAIN := Vector3(76, 0.36, -4)
const SHELF := 9.4  # where the ointment stands
const BOWL := Vector3(63.5, 6.9, -7.0)  # the middle of the water in the toilet
const WATER := Color(0.42, 0.68, 0.78, 0.5)
const BUTTON := Vector3(63.5, 16.4, -12.0)
const BASKET := Vector3(78, 0, 23)
const AT_BASKET := Vector3(68, 0, 15.5)


static func build(k: Kitchen) -> ShaderMaterial:
	var tiles := Toon.room(Toon.Kind.TILES, Color("f2f7f6"), Color("a9d3d8"), 4.0)
	tiles.set_shader_parameter("grounded", 1.0)
	tiles.set_shader_parameter("half_room", Vector2(RIGHT - LEFT + 1.0, BOTTOM - TOP) / 2.0)
	tiles.set_shader_parameter("room_middle", Vector2(RIGHT + LEFT - 1.0, BOTTOM + TOP) / 2.0)
	k.big(Vector3(62.5, -2, 8), Vector3(43, 2, 44), tiles)
	var wall := Toon.room(Toon.Kind.TILES, Color("d8ecec"), Color("cfe6e8"), 6.0)
	k.big(Vector3(63.5, 0, TOP - 1.0), Vector3(43, 50, 2), wall)
	k.big(Vector3(63.5, 0, BOTTOM + 1.0), Vector3(43, 50, 2), wall)
	k.big(Vector3(RIGHT + 1.0, 0, 8), Vector3(2, 50, 48), wall)
	k.big(Vector3(63.5, 50, 8), Vector3(45, 1, 48), Toon.room(Toon.Kind.PAINT, Color("f7fbff")))
	# Door frame, on both sides.
	var frame := Toon.room(Toon.Kind.PAINT, Color("fff8ee"))
	for x: float in [39.8, 42.2]:
		for z: float in [14.2, 28.8]:
			k.deco(Toon.bevel(Vector3(0.5, 41, 1.6), frame), Vector3(x, 20.5, z))
		k.deco(Toon.bevel(Vector3(0.5, 1.6, 16.2), frame), Vector3(x, 41.4, 21.5))
	# A small window, high up, and a strip light over the mirror.
	k.deco(Toon.box(Vector3(9.2, 9.2, 0.1), k.pane(HouseLight.BATH)), Vector3(63.5, 38, -13.95))
	for side: float in [-1.0, 1.0]:
		k.deco(Toon.bevel(Vector3(0.7, 10.2, 0.6), frame), Vector3(63.5 + side * 4.8, 38, -13.8))
		k.deco(Toon.bevel(Vector3(10.3, 0.7, 0.6), frame), Vector3(63.5, 38 + side * 4.8, -13.8))
	k.deco(Toon.bevel(Vector3(0.6, 9.2, 0.4), frame), Vector3(63.5, 38, -13.8))
	k.deco(Toon.bevel(Vector3(11, 1.8, 0.6), Toon.room(Toon.Kind.METAL, Kitchen.STEEL)), Vector3(51, 41, -13.7))
	k.deco(Toon.bevel(Vector3(9.6, 0.9, 0.9), k.light.bulb), Vector3(51, 41, -13.0))
	_vanity(k)
	_toilet(k)
	_shower(k)
	_rest(k)
	return tiles


## The cabinet under the basin. One door stands open; a cloth hangs out of it.
static func _vanity(k: Kitchen) -> void:
	var paint := Toon.room(Toon.Kind.PAINT, Color("f7b7a3"))
	var inside := Toon.room(Toon.Kind.WOOD, Color("e7c9a0"), Color("c79a68"))
	k.big(Vector3(51, 1.6, -9), Vector3(14, 0.5, 10), inside)
	k.big(Vector3(51, 2.1, -13.7), Vector3(14, 13.9, 0.6), inside)
	for x: float in [44.3, 57.7]:
		k.big(Vector3(x, 1.6, -9), Vector3(0.6, 14.4, 10), paint)
		for z: float in [-13.4, -4.6]:
			k.big(Vector3(x, 0, z), Vector3(0.7, 1.6, 0.7), paint)
	k.big(Vector3(51, 16, -8.8), Vector3(14.8, 1, 10.8), Toon.room(Toon.Kind.PAINT, Color.WHITE))
	k.big(Vector3(51, SHELF - 0.4, -11.6), Vector3(12.8, 0.4, 3.8), inside)
	k.big(Vector3(54.4, 1.6, -3.8), Vector3(6.8, 14.4, 0.4), paint)
	k.big(Vector3(44.4, 1.6, -0.4), Vector3(0.4, 14.4, 6.8), paint)
	k.deco(Toon.ball(0.45, Toon.room(Toon.Kind.METAL, Kitchen.STEEL)), Vector3(52, 9, -3.4))
	k._cover(Rect2(44.0 * Kitchen.K, -14.0 * Kitchen.K, 14.0 * Kitchen.K, 10.0 * Kitchen.K), 1.6 * Kitchen.K, Vector3(0, 0, 1))
	k._keep_off(43, -14, 15.5, 10)
	# The way up: a cloth to the cabinet floor, and the pipe to the shelf.
	var cloth := Toon.room(Toon.Kind.CLOTH, Color("7cc6b8"), Color("e9fbf6"), 0.8)
	var s := Kitchen.K
	k.climb(Vector3(48, 0, -3.9) * s + Vector3(0, 0.3, 0), Vector3(2.0 * s, 2.1 * s - 0.3, 0.2), cloth, 2.1 * s, Vector3(0, 0, -1.4))
	var pipe := Toon.room(Toon.Kind.METAL, Kitchen.STEEL)
	k.climb(Vector3(49, 2.1, -9.4) * s, Vector3(0.7 * s, (SHELF - 2.1) * s, 0.7 * s), pipe, SHELF * s, Vector3(0, 0, -2.4))
	k.deco(Toon.cylinder(0.5, 5.6, pipe), Vector3(49, 13.2, -9.4))
	# Bottles and boxes in the cabinet.
	for b: Array in [[53.5, 0, 1.1, 5.0, Color("ffd36a")], [56, 0, 0.9, 4.0, Color("8fb7ff")], [47, 1, 0.9, 3.4, Color("ff9eb5")]]:
		var y := 2.1 if b[1] == 0 else SHELF
		k.big(Vector3(b[0], y, -12.2), Vector3(b[2] * 1.6, b[3], b[2] * 1.6), Toon.room(Toon.Kind.PAINT, b[4]))
		k.deco(Toon.cylinder(0.4, 0.8, Toon.room(Toon.Kind.PAINT, Color.WHITE)), Vector3(b[0], y + b[3] + 0.4, -12.2))
	# Basin, tap and mirror.
	k.deco(Toon.cylinder(4.0, 1.4, Toon.room(Toon.Kind.PAINT, Color.WHITE), 4.8), Vector3(51, 17.7, -8.6))
	k.deco(Toon.cylinder(0.4, 3.4, pipe), Vector3(51, 18.7, -13))
	k.deco(Toon.bevel(Vector3(0.6, 0.6, 3), pipe), Vector3(51, 20.4, -11.8))
	k.deco(Toon.bevel(Vector3(12, 15, 0.4), Toon.room(Toon.Kind.WOOD, Kitchen.WOOD, Color("a9683a"))), Vector3(51, 31, -13.8))
	k.deco(Toon.box(Vector3(11, 14, 0.3), Toon.room(Toon.Kind.METAL, Color("cfeaf5"))), Vector3(51, 31, -13.6))


static func _toilet(k: Kitchen) -> void:
	var white := Toon.room(Toon.Kind.PAINT, Color("fbfdff"))
	var pink := Toon.room(Toon.Kind.PAINT, Color("f7b7a3"))
	k.big(Vector3(63.5, 0, -8.4), Vector3(4, 4.6, 7), white)
	k.big(Vector3(63.5, 4.0, -11.2), Vector3(5.4, 3.6, 1.6), white)
	# She never closes the lid. Outside up to the rim, over it, and down to the drain.
	var around := BOWL * Vector3(1, 0, 1)
	var basin := _turned([[2.3, 4.0], [2.9, 5.2], [3.7, 6.9], [3.9, 7.9], [3.7, 8.1], [3.2, 7.9], [3.05, 7.0], [2.5, 5.7], [1.3, 4.9], [0.0, 4.7]], white)
	k.deco(basin, around)
	basin.create_trimesh_collision()
	for body: StaticBody3D in basin.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = Layers.WORLD
	k.deco(_turned([[4.05, 8.1], [4.05, 8.4], [3.9, 8.55], [3.0, 8.5], [2.9, 8.3], [3.0, 8.1]], pink), around)
	var lid := Toon.cylinder(4.0, 0.5, pink)
	lid.rotation.x = PI / 2.0 - 0.12
	k.deco(lid, Vector3(63.5, 12.3, -10.7))
	var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.albedo_color = WATER
	k.toilet_water = Toon.cylinder(3.02, 0.02, wet)
	k.toilet_water.set_meta("apart", true)  # it goes down when she flushes
	k.deco(k.toilet_water, BOWL)
	k.big(Vector3(63.5, 7, -12.6), Vector3(8, 9, 2.8), white)
	k.deco(Toon.cylinder(0.6, 0.3, Toon.room(Toon.Kind.METAL, Kitchen.STEEL)), Vector3(63.5, 16.1, -12.4))
	k._keep_off(59.5, -14, 8, 10.5)


## A ring for every [radius, height], joined into one surface and a little longer than wide.
static func _turned(outline: Array, material: Material) -> MeshInstance3D:
	const AROUND := 32
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spot := func(i: int, n: int) -> Vector3:
		var a := TAU * (n % AROUND) / AROUND
		return Vector3(cos(a) * outline[i][0], outline[i][1], sin(a) * outline[i][0] * 1.12)
	for i in outline.size() - 1:
		for n in AROUND:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				st.add_vertex(spot.call(i + c.x, n + c.y))
	st.index()
	st.generate_normals()
	return Toon.mesh(st.commit(), material)


## A flat shower tray. The best hair in the house gathers at the drain.
static func _shower(k: Kitchen) -> void:
	var s := Kitchen.K
	var tray := Toon.room(Toon.Kind.PAINT, Color("e3eef2"))
	k.big(Vector3(76, 0, -4), Vector3(16, 0.35, 20), tray)
	k.climb(Vector3(67.9, 0, 0) * s, Vector3(0.2, 0.35 * s, 5.0 * s), Toon.room(Toon.Kind.CLOTH, Color("ffd36a"), Color.WHITE, 0.6),
		0.35 * s, Vector3(1.2, 0, 0))
	k.climb(Vector3(72, 0, 6.1) * s, Vector3(5.0 * s, 0.35 * s, 0.2), Toon.room(Toon.Kind.CLOTH, Color("ffd36a"), Color.WHITE, 0.6),
		0.35 * s, Vector3(0, 0, -1.2))
	var steel := Toon.room(Toon.Kind.METAL, Kitchen.STEEL)
	k.deco(Toon.cylinder(1.5, 0.06, steel), DRAIN)
	var hole := Toon.mat(Color("20222e"))
	for i in 6:
		var a := i * TAU / 6.0
		k.deco(Toon.cylinder(0.24, 0.05, hole), DRAIN + Vector3(cos(a), 0.03, sin(a)) * Vector3(0.9, 1, 0.9))
	k.deco(Toon.cylinder(0.35, 34, steel), Vector3(82.6, 22, -4))
	k.deco(Toon.cylinder(2.4, 0.6, steel), Vector3(79.6, 38.6, -4))
	k.deco(Toon.bevel(Vector3(3.4, 0.5, 0.5), steel), Vector3(81, 39.2, -4))
	k.deco(Toon.bevel(Vector3(0.4, 0.4, 20), steel), Vector3(68.2, 42, -4))
	var curtain := Toon.room(Toon.Kind.CLOTH, Color("ffc7d6"), Color("fff5f7"), 2.0)
	for i in 6:
		k.deco(Toon.cylinder(0.8, 37, curtain), Vector3(68.2 + 0.3 * (i % 2), 23.2, -13.0 + 1.3 * i))
	k._slicks.append({pos = DRAIN * s, radius = 7.0 * s, slip = 0.6, left = INF, node = null})
	k._keep_off(68, -14, 16, 20)


## Laundry basket, scales, a soap box and a toilet roll.
static func _rest(k: Kitchen) -> void:
	var s := Kitchen.K
	var cane := Toon.room(Toon.Kind.CLOTH, Color("d9a066"), Color("b97a45"), 0.7)
	# Hollow, with a broken spot in the front that you can crawl through.
	for z: float in [-4.75, 4.75]:
		k.big(BASKET + Vector3(0, 0, z), Vector3(10, 13, 0.5), cane)
		k.big(BASKET + Vector3(-4.75, 0, z / 2.0 + signf(z) * 0.12), Vector3(0.5, 13, 4.5), cane)
	k.big(BASKET + Vector3(4.75, 0, 0), Vector3(0.5, 13, 9), cane)
	k.big(BASKET + Vector3(-4.75, 0.35, 0), Vector3(0.5, 12.65, 0.5), cane)
	k._cover(Rect2(73.0 * s, 18.0 * s, 10.0 * s, 10.0 * s), 13.0 * s, Vector3(-1, 0, 0))
	k.deco(Toon.bevel(Vector3(10.8, 1, 10.8), Toon.room(Toon.Kind.WOOD, Kitchen.WOOD, Color("a9683a"))), Vector3(78, 13.4, 23))
	k._keep_off(73, 18, 10, 10)
	var plate := Toon.room(Toon.Kind.PAINT, Color("b9c7f0"))
	k.big(Vector3(66, 0.807, 24), Vector3(6, 0.5, 6), plate)
	for x: float in [63.5, 68.5]:
		for z: float in [21.5, 26.5]:
			k.big(Vector3(x, 0, z), Vector3(0.6, 0.807, 0.6), Toon.room(Toon.Kind.METAL, Color("3a3d4e")))
	k.deco(Toon.bevel(Vector3(2.4, 0.12, 1.2), Toon.room(Toon.Kind.METAL, Color("2b3a34"))), Vector3(66, 1.36, 22.2))
	k._cover(Rect2(63.0 * s, 21.0 * s, 6.0 * s, 6.0 * s), Kitchen.GAP, Vector3(-1, 0, 0))
	k._blocked.append(Rect2(63.0 * s, 21.0 * s, 6.0 * s, 6.0 * s))
	k._tunnel(Vector3(53, 0, 9), Vector2(11, 7), Color("a7e3c4"), true, "soap")
	var paper := Toon.room(Toon.Kind.PAPER, Color("ffffff"))
	var roll := Toon.cylinder(1.1, 2.0, paper)
	roll.rotation.z = PI / 2.0
	k.deco(roll, Vector3(60, 1.1, 27.6))
	k.deco(Toon.bevel(Vector3(1.9, 0.05, 5), paper), Vector3(60, 0.04, 25))
	# A bath mat, flat enough to walk over.
	k.deco(Toon.bevel(Vector3(9, 0.08, 6), Toon.room(Toon.Kind.CLOTH, Color("7cc6b8"), Color("e9fbf6"), 0.9), 0.04), Vector3(63, 0.04, 9))
	var towel := Toon.room(Toon.Kind.CLOTH, Color("ff9eb5"), Color("fff5f7"), 1.6)
	k.deco(Toon.bevel(Vector3(0.5, 14, 9), towel), Vector3(83.4, 27, 14))
	k.deco(Toon.bevel(Vector3(0.6, 0.6, 11), Toon.room(Toon.Kind.METAL, Kitchen.STEEL)), Vector3(83.3, 34, 14))


static func holds(p: Vector3) -> bool:
	return p.x > 41.0 * Kitchen.K and p.z < 31.0 * Kitchen.K


static func supplies() -> Array:
	var s := Kitchen.K
	var up := Vector3(0, 0.4, 0)
	return [
		["ointment", Vector3(54, SHELF, -11.2) * s + up],
		["tissue", Vector3(60, 0, 24) * s + up],
		["hair", DRAIN * s + Vector3(-1.2, 0.4, 0.6)],
		["hair", DRAIN * s + Vector3(1.4, 0.4, -0.9)],
		["nail", Vector3(62, 0, 19) * s + up],
		["nail", Vector3(70, 0, 16) * s + up],
	]


## Soft heaps of clothes. Hiding between them is warm, dark and a bad idea on laundry day.
static func fill_basket(pile: Node3D, cloth: Cloth) -> void:
	var k := Kitchen.K
	pile.position = BASKET * k
	var weave := Cloth.paint(Cloth.Mode.SHEET)
	weave.set_shader_parameter("stitch", 0.1)
	var node := Cloth.heap(4.35 * k, [Color("f4f6ff"), Color("ff9eb5"), Color("7cc6b8"), Color("8fb7ff"), Color("ffd36a"), Color("b59cff"), Color("ff9eb5")])
	node.material_override = weave
	pile.add_child(node)
	var box := node.mesh.get_aabb()
	box.position += pile.position
	cloth.add(weave, box)


static func in_basket(p: Vector3) -> bool:
	var d := (p / Kitchen.K - BASKET).abs()
	return d.x < 4.9 and d.z < 4.9 and p.y < 13.0 * Kitchen.K
