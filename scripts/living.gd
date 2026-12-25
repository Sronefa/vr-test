class_name Living
extends Node3D
## The living room, east of the hallway. In layout units: x from 41 to 109, z from 32 to 92.
## What stands still is merged with the house. Its dangers are in lounge.gd, and her evenings
## on the sofa are in sofa.gd.

const LEFT := 41.0
const RIGHT := 109.0
const TOP := 32.0
const BOTTOM := 92.0
const AREA := Rect2(LEFT, TOP, RIGHT - LEFT, BOTTOM - TOP)
const TABLE := 7.0  # height of the coffee table
const TABLE_AREA := Rect2(64, 60, 20, 9)
const SIDEBOARD := 12.0
const SOFA_AREA := Rect2(60, 79, 32, 12)
const SOFA_GAP := 1.6
const CUSHION := 9.0
const CABINET := 7.0
## Where she stops in here, in Kitchen.SPOTS.
const AT_RECORD := 13
const AT_PLANT := 14
const AT_CHAIR := 15

const WALLS := Color("f0cfa8")
const NAVY := Color("33476e")
const CREAM := Color("fff8ea")
const SOFA := Color("4f8f8b")
const SOFA_LIGHT := Color("6fb0a8")
const WALNUT := Color("9a6540")
const WALNUT_DARK := Color("633c26")
const BRASS := Color("e8b45a")

var door := SwingDoor.new(Vector3(40, 0.3, 68.7), 0.0, 12.4, 39.6, Color("fdf3e4"))
var sofa := Sofa.new()
var lounge := Lounge.new()
var floor_paint: ShaderMaterial
var _sun_glow: StandardMaterial3D
var _lamp: StandardMaterial3D
var _on_table: Node3D


func _ready() -> void:
	for part: Node in [door, sofa, lounge]:
		add_child(part)


static func holds(p: Vector3) -> bool:
	return Kitchen.room_of(p) == Kitchen.LIVING


func settle() -> void:
	door.goal = 0.0
	lounge.settle()


static func supplies() -> Array:
	var s := Kitchen.K
	var up := Vector3(0, 0.4, 0)
	return [
		["thread", Vector3(106, 0, 66) * s + up],
		["tissue", Vector3(88, 0, 85) * s + up],
		["match", Vector3(46, 0, 88) * s + up],
		["hair", Vector3(75, CUSHION, 81.5) * s + up],
		["ointment", Vector3(45, SIDEBOARD, 87.4) * s + up],
	]


## What a new day brings. The best of it stands on the table, behind the record and deep in
## the loudspeaker.
static func food() -> Array:
	var s := Kitchen.K
	var up := Vector3(0, 0.4, 0)
	return [
		["crumb", Vector3(68, 0, 81.5) * s + up],
		["stale", Vector3(83, 0, 88) * s + up],
		["biscuit", Vector3(73.5, TABLE, 62.5) * s + up],
		["chocolate", Vector3(82.4, TABLE, 61.6) * s + up],
		["cheese", Lounge.SPEAKER * s + Vector3(0, 0.4, -4.6 * s)],
		["grape", Vector3(45.4, SIDEBOARD, 85.6) * s + Vector3(0, 0.6, 0)],
		["biscuit", (Lounge.CHAIR + Vector3(0, Lounge.CHAIR_SEAT, 1.0)) * s + up],
		["water", Vector3(100.5, 0, 74.5) * s + up],
		["water", Vector3(106.5, 0, 74.0) * s + up],
	]


## She has reached one of her places in here.
func visited(spot: int, kitchen: Kitchen, add: Callable) -> void:
	match spot:
		AT_RECORD: lounge.play_record()
		AT_CHAIR: lounge.nudge(Lounge.ROCK)
		AT_PLANT:
			# More water lands beside the pot than in it.
			for i in 2:
				add.call("water", Vector3(97.6 + 2.4 * i, 5.0, 65.2) * Kitchen.K)
			kitchen.spill(Vector3(98.6, 0, 65.4) * Kitchen.K, 2.2 * Kitchen.K, 0.8, 150.0, Color("bfe9ff"))


func tick(dt: float, player: Player, friend: Friend, items: Array, sfx: Sfx) -> void:
	door.swing(dt, player, sfx)
	lounge.tick(dt, player, friend, items, sfx)


func wind(p: Vector3) -> Vector3:
	return lounge.wind(p) if holds(p) else Vector3.ZERO


func set_sun(amount: float) -> void:
	floor_paint.set_shader_parameter("sun", amount)
	_sun_glow.albedo_color = Color("232a5c").lerp(Color.WHITE, amount)
	if not HouseLight.on:
		_lamp.albedo_color = Color("ffe2a6").lerp(Color("efe2cb"), amount)


# --- Building -------------------------------------------------------------

static func _paint(color: Color) -> ShaderMaterial:
	return Toon.room(Toon.Kind.PAINT, color)


static func _cloth(color: Color, second := Color.WHITE, size := 0.0) -> ShaderMaterial:
	return Toon.room(Toon.Kind.CLOTH, color, second, size)


static func _wood() -> ShaderMaterial:
	return Toon.room(Toon.Kind.WOOD, WALNUT, WALNUT_DARK)


static func _metal(color: Color) -> ShaderMaterial:
	return Toon.room(Toon.Kind.METAL, color)


## Of the lamp over the sofa.
static func shade() -> ShaderMaterial:
	return _cloth(Color("ffcf8a"))


func build(k: Kitchen) -> void:
	_lamp = k.light.bulb if HouseLight.on else Bedroom._glow(Color("ffe2a6"))
	_shell(k)
	_window(k)
	_television(k)
	_table(k)
	_couch(k)
	_sideboard(k)
	_bookcase(k)
	_corners(k)
	_floor_things(k)
	_on_the_walls(k)


func _shell(k: Kitchen) -> void:
	floor_paint = Toon.room(Toon.Kind.WOOD, Color("c98b58"), Color("99623a"), 1.0).duplicate()
	floor_paint.set_shader_parameter("grounded", 1.0)
	floor_paint.set_shader_parameter("half_room", AREA.size / 2.0)
	floor_paint.set_shader_parameter("room_middle", AREA.get_center())
	k.big(Vector3(75, -2, 62), Vector3(70, 2, 62), floor_paint)
	var wall := _paint(WALLS)
	k.big(Vector3(RIGHT + 1, 0, 62), Vector3(2, 50, 64), wall)
	k.big(Vector3(75, 0, BOTTOM + 1), Vector3(70, 50, 2), wall)
	k.big(Vector3(98, 0, 31), Vector3(26, 50, 2), wall)
	k.big(Vector3(75, 50, 62), Vector3(70, 1, 62), _paint(Color("fff4e2")))
	# Its own paper on the walls that it shares, because the rooms behind them are not always drawn.
	k.deco(Toon.box(Vector3(68, 50, 0.1), wall), Vector3(75, 25, 32.05))
	k.deco(Toon.box(Vector3(0.1, 50, 24), wall), Vector3(41.05, 25, 44))
	k.deco(Toon.box(Vector3(0.1, 50, 23), wall), Vector3(41.05, 25, 80.5))
	k.deco(Toon.box(Vector3(0.1, 10, 13), wall), Vector3(41.05, 45, 62.5))
	var trim := _paint(CREAM)
	for z: float in [55.4, 69.6]:
		k.deco(Toon.bevel(Vector3(0.5, 41, 1.4), trim), Vector3(41.3, 20.5, z))
	k.deco(Toon.bevel(Vector3(0.5, 1.6, 15.6), trim), Vector3(41.3, 41.2, 62.5))
	# A dark band behind the television, stripes of wood on it, and a moulding under the ceiling.
	k.deco(Toon.box(Vector3(44, 50, 0.1), _paint(NAVY)), Vector3(77, 25, 32.15))
	for i in 11:
		k.deco(Toon.bevel(Vector3(0.7, 49.6, 0.5), _wood()), Vector3(57 + 4.0 * i, 25, 32.4))
	for run: Array in [[Vector3(75, 49.4, 32.5), Vector3(68, 1, 1)], [Vector3(75, 49.4, 91.5), Vector3(68, 1, 1)],
			[Vector3(41.5, 49.4, 62), Vector3(1, 1, 60)], [Vector3(108.5, 49.4, 62), Vector3(1, 1, 60)]]:
		k.deco(Toon.bevel(run[1], trim, 0.3), run[0])
	# Loose skirting boards.
	var g := Kitchen.GAP / Kitchen.K
	for run: Array in [[Vector3(41.7, g, 36.7), Vector3(1.4, 4.0, 9), Vector3(1, 0, 0)], [Vector3(50.5, g, 32.7), Vector3(17, 4.0, 1.4), Vector3(0, 0, 1)],
			[Vector3(108.3, g, 60), Vector3(1.4, 4.0, 48), Vector3(-1, 0, 0)], [Vector3(54, g, 91.3), Vector3(11, 4.0, 1.4), Vector3(0, 0, -1)]]:
		Hall._ledge(k, run[0], run[1], run[2], trim)
	k._keep_off(108.5, 28, 3, 66)
	k._keep_off(85, -30, 30, 62.5)


func _window(k: Kitchen) -> void:
	var white := _paint(Color("fffaf2"))
	_sun_glow = (k._window as StandardMaterial3D).duplicate()
	k.deco(Toon.box(Vector3(0.3, 32, 26), k.pane(Kitchen.LIVING) if HouseLight.on else _sun_glow), Vector3(108.9, 22, 60))
	for z: float in [46.6, 60, 73.4]:
		k.deco(Toon.bevel(Vector3(0.8, 34, 0.9), white), Vector3(108.6, 22, z))
	for y: float in [5.6, 30, 38.6]:
		k.deco(Toon.bevel(Vector3(0.8, 0.9, 27), white), Vector3(108.6, y, 60))
	var drape := _cloth(NAVY, Color("5a78a8"), 1.8)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			k.deco(Toon.cylinder(0.9, 38.5, drape, 0.7), Vector3(107.6 - 0.35 * (i % 2), 22.4, 60 + side * (14.4 + 1.4 * i)))
	k.deco(Toon.bevel(Vector3(0.5, 0.5, 44), _metal(BRASS)), Vector3(107.6, 42.2, 60))
	for z: float in [38.0, 82.0]:
		k.deco(Toon.ball(0.9, _metal(BRASS)), Vector3(107.6, 42.2, z))


## The cabinet; the screen and the loudspeaker beside it are in Lounge.
func _television(k: Kitchen) -> void:
	var s := Kitchen.K
	var wood := _wood()
	k.big(Vector3(76, 1.2, 36.4), Vector3(32, CABINET - 1.2, 7), wood)
	for x: float in [61, 91]:
		for z: float in [33.6, 39.2]:
			k.big(Vector3(x, 0, z), Vector3(0.7, 1.2, 0.7), _metal(Color("3a3d4e")))
	k._cover(Rect2(60 * s, 32.9 * s, 32 * s, 7 * s), 1.2 * s, Vector3(0, 0, 1))
	k._keep_off(60, 32, 42, 9.5)
	for i in 3:
		k.deco(Toon.bevel(Vector3(9.8, 4.6, 0.2), _paint([CREAM, SOFA_LIGHT, CREAM][i])), Vector3(65.6 + 10.4 * i, 4.1, 39.95))
		k.deco(Toon.ball(0.35, _metal(BRASS)), Vector3(65.6 + 10.4 * i, 5.6, 40.2))
	k.big(Vector3(75, CABINET, 36), Vector3(10, 0.5, 4), _metal(Color("3a3d4e")))
	k.big(Vector3(75, CABINET + 0.5, 35.6), Vector3(2, 1.4, 1), _metal(Color("3a3d4e")))
	k.big(Vector3(75, CABINET + 1.8, 35.6), Vector3(27, 15.6, 0.9), _paint(Color("20222e")))
	# A console, two game boxes, a plant and a cat that waves.
	k.big(Vector3(64.6, CABINET, 37), Vector3(5, 0.9, 3.6), _paint(Color("f2f4fa")))
	k.deco(Toon.bevel(Vector3(5.04, 0.14, 3.64), _paint(Color("5a78c8"))), Vector3(64.6, CABINET + 0.45, 37))
	for i in 3:
		k.big(Vector3(88.0 - 0.1 * i, CABINET + 0.35 * i, 37.4), Vector3(2.8, 0.34, 3.8), _paint([Color("c84b5f"), Color("7cc6b8"), Color("ffd36a")][i]))
	k.deco(Toon.cylinder(0.8, 1.2, _paint(CREAM)), Vector3(90.4, CABINET + 0.6, 34.4))
	k.deco(Toon.ball(0.95, _paint(CREAM)), Vector3(90.4, CABINET + 2.0, 34.4))
	for side: float in [-1.0, 1.0]:
		k.deco(Toon.cylinder(0.3, 0.6, _paint(Color("ffb3a0")), 0.0), Vector3(90.4 + side * 0.55, CABINET + 2.95, 34.4))
	k.deco(Toon.bevel(Vector3(0.4, 1.4, 0.4), _paint(CREAM), 0.1), Vector3(91.3, CABINET + 2.2, 34.8))


func _table(k: Kitchen) -> void:
	var s := Kitchen.K
	var wood := _wood()
	var mid := TABLE_AREA.get_center()
	k.big(Vector3(mid.x, TABLE - 0.8, mid.y), Vector3(TABLE_AREA.size.x, 0.8, TABLE_AREA.size.y), wood)
	for x: float in [65.2, 82.8]:
		for z: float in [61.2, 67.8]:
			k.big(Vector3(x, 0, z), Vector3(0.9, TABLE - 0.8, 0.9), wood)
	k.big(Vector3(mid.x, 1.8, mid.y), Vector3(16.6, 0.4, 5.8), wood)
	k._cover(Rect2(TABLE_AREA.position * s, TABLE_AREA.size * s), 1.8 * s, Vector3(0, 0, -1))
	k._keep_off(TABLE_AREA.position.x, TABLE_AREA.position.y, TABLE_AREA.size.x, TABLE_AREA.size.y)
	# Magazines on the shelf below. A runner hangs over the end of the table: the way up.
	for i in 3:
		k.big(Vector3(70 + 3.6 * i, 2.2, 64.4 - 0.4 * i), Vector3(3.2, 0.3 + 0.2 * i, 4.4), Toon.room(Toon.Kind.PAPER, [Color("ff9eb5"), Color("9fd0e8"), Color("ffe08a")][i], CREAM, 1.4))
	var runner := _cloth(Color("d86a5a"), Color("ffe0b8"), 1.0)
	k.climb(Vector3(84.12, 0.4, 65.4) * s, Vector3(0.24 * s, (TABLE - 0.4) * s, 2.6 * s), runner, TABLE * s, Vector3(-1.6, 0, 0))
	k.deco(Toon.bevel(Vector3(7, 0.04, 2.6), runner, 0.01), Vector3(80.7, TABLE + 0.03, 65.4))
	for i in 5:
		k.deco(Toon.bevel(Vector3(0.16, 0.5, 0.12), _paint(CREAM), 0.02), Vector3(84.15, 0.35, 64.4 + 0.5 * i))
	# Popcorn, a mug and the remote. She clears them away when the dollhouse comes.
	_on_table = Node3D.new()
	k.add_child(_on_table)
	var bowl := _paint(Color("ffd36a"))
	_lay(k.big(Vector3(76.8, TABLE, 63.6), Vector3(2.8, 0.6, 2.8), null))
	_lay(_deco(k, Toon.cylinder(1.3, 1.5, bowl, 2.2), Vector3(76.8, TABLE + 0.75, 63.6)))
	for i in 22:
		var a := i * 2.4
		var corn := Toon.ball(0.42, _paint(Color("fff3cf") if i % 3 else Color("ffdc8a")))
		_lay(_deco(k, corn, Vector3(76.8 + cos(a) * 0.36 * sqrt(i), TABLE + 1.55 + 0.04 * (22 - i), 63.6 + sin(a) * 0.36 * sqrt(i))))
	_lay(k.big(Vector3(66.6, TABLE, 62.2), Vector3(1.7, 1.9, 1.7), _paint(Color("7cc6b8"))))
	_lay(_deco(k, Toon.cylinder(0.66, 0.05, _paint(Color("5a2f22"))), Vector3(66.6, TABLE + 1.92, 62.2)))
	_lay(k.big(Vector3(74.6, TABLE, 66.4), Vector3(1.0, 0.35, 3.4), _paint(Color("2b2d3c"))))
	for i in 6:
		_lay(_deco(k, Toon.bevel(Vector3(0.2, 0.06, 0.2), _paint(Color("e0405a") if i == 0 else CREAM), 0.02), Vector3(74.4 + 0.4 * (i % 2), TABLE + 0.37, 65.2 + 0.5 * floorf(i / 2.0))))
	Toon.fuse(_on_table)
	for m: MeshInstance3D in _on_table.find_children("*", "MeshInstance3D", true, false):
		if m.is_queued_for_deletion():
			m.free()
			continue
		m.set_meta("apart", true)  # not merged with the room


static func _deco(k: Kitchen, m: MeshInstance3D, at: Vector3) -> MeshInstance3D:
	k.deco(m, at)
	return m


func _lay(thing: Node3D) -> void:
	thing.reparent(_on_table, false)


func clear_table(empty: bool) -> void:
	_on_table.visible = not empty
	for body: StaticBody3D in _on_table.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 0 if empty else Layers.WORLD


## Deep, soft and low. She sits in the left half.
func _couch(k: Kitchen) -> void:
	var s := Kitchen.K
	var cloth := _cloth(SOFA)
	var light := _cloth(SOFA_LIGHT, SOFA, 0.0)
	var a := SOFA_AREA
	k.big(Vector3(76, SOFA_GAP, 85), Vector3(32, 4.6, 12), cloth)
	for i in 2:
		k.big(Vector3(69.9 + 12.4 * i, SOFA_GAP + 4.6, 84.0), Vector3(12.2, CUSHION - SOFA_GAP - 4.6, 9.4), light)
		k.big(Vector3(69.9 + 12.4 * i, CUSHION, 88.4), Vector3(12.0, 8.6, 2.2), light)
	k.big(Vector3(76, CUSHION - 2.8, 90.4), Vector3(32, 13, 1.8), cloth)
	for x: float in [61.8, 90.4]:
		k.big(Vector3(x, SOFA_GAP + 4.6, 85), Vector3(3.6 if x < 70 else 3.2, 6.6, 12), cloth)
		var roll := Toon.cylinder(1.9, 12, cloth)
		roll.rotation.x = PI / 2.0
		k.deco(roll, Vector3(x, 13.0, 85))
		for z: float in [80.2, 89.8]:
			k.big(Vector3(x, 0, z), Vector3(0.9, SOFA_GAP, 0.9), _wood())
	k._cover(Rect2(a.position * s, a.size * s), SOFA_GAP * s, Vector3(0, 0, -1))
	k._keep_off(a.position.x, a.position.y, a.size.x, a.size.y + 1.5)
	# Springs under it, a lost sock's worth of fluff, and a throw that hangs to the floor.
	for i in 12:
		k.deco(Toon.cylinder(0.5, 0.5, _metal(Color("6a6f86")), 0.35), Vector3(63.5 + 5.0 * (i % 6), SOFA_GAP - 0.2, 82.5 + 4.5 * floorf(i / 6.0)))
	for i in 10:
		var fluff := Toon.ball(1.0, _cloth(Color("a49bab")))
		fluff.scale = Vector3(0.5 + 0.1 * (i % 4), 0.2, 0.45)
		k.deco(fluff, Vector3(62.5 + 27.0 * fposmod(i * 0.618, 1.0), 0.16, 82.0 + 8.0 * fposmod(i * 0.382, 1.0)))
	var throw_ := _cloth(Color("f2b880"), Color("fff0d8"), 1.1)
	k.climb(Vector3(82.8, 0.4, 78.86) * s, Vector3(5.6 * s, (CUSHION - 0.4) * s, 0.24 * s), throw_, CUSHION * s, Vector3(0, 0, 1.7))
	k.deco(Toon.bevel(Vector3(5.6, 0.08, 8), throw_, 0.02), Vector3(82.8, CUSHION + 0.05, 83))
	k.deco(Toon.bevel(Vector3(5.6, 8.8, 0.1), throw_, 0.02), Vector3(82.8, CUSHION + 4.4, 87.2))
	for p: Array in [[Vector3(64.4, 12.2, 85.8), 0.35, Color("ffd36a")], [Vector3(87.2, 12.2, 85.8), -0.3, Color("d86a5a")]]:
		var cushion := Toon.bevel(Vector3(5.4, 5.4, 1.8), _cloth(p[2], CREAM, 0.7), 0.6)
		cushion.rotation = Vector3(-0.3, p[1], 0)
		k.deco(cushion, p[0])


## Records, and the thing that plays them, see Lounge.
func _sideboard(k: Kitchen) -> void:
	var s := Kitchen.K
	var wood := _wood()
	k.big(Vector3(44.8, 1.2, 81), Vector3(6.4, SIDEBOARD - 1.2, 18), wood)
	for x: float in [42.4, 47.4]:
		for z: float in [72.8, 89.2]:
			k.big(Vector3(x, 0, z), Vector3(0.7, 1.2, 0.7), _metal(BRASS))
	k._cover(Rect2(41.6 * s, 72.0 * s, 6.4 * s, 18.0 * s), 1.2 * s, Vector3(1, 0, 0))
	k._keep_off(41, 72, 7, 20)
	for i in 3:
		k.deco(Toon.bevel(Vector3(0.2, 8.6, 5.4), _paint([NAVY, CREAM, NAVY][i])), Vector3(48.05, 6.6, 75.2 + 5.8 * i))
		k.deco(Toon.ball(0.35, _metal(BRASS)), Vector3(48.3, 8.4, 77.0 + 5.8 * i))
	# The cord of her headphones hangs down in front.
	k.climb(Vector3(48.12, 0, 74.4) * s + Vector3(0, 0.3, 0), Vector3(0.24, SIDEBOARD * s - 0.3, 0.5 * s), _cloth(Color("2f2a3c"), Color("e0705a"), 0.3), SIDEBOARD * s, Vector3(-1.5, 0, 0))
	for side: float in [-1.0, 1.0]:
		var cup := Toon.cylinder(1.3, 0.9, _paint(Color("2f2a3c")))
		cup.rotation.z = 0.2 * side
		k.deco(cup, Vector3(44.6 + 1.6 * side, SIDEBOARD + 0.5, 74.4))
	# Sleeves in a crate, and a lava lamp that isn't on.
	for i in 9:
		k.deco(Toon.bevel(Vector3(5.2, 5.4, 0.2), _paint([Color("c84b5f"), Color("ffd36a"), Color("7cc6b8"), Color("8f6fd0"), CREAM][i % 5])), Vector3(44.4, 20.5 + 0.15 * (i % 2), 86.6 + 0.4 * i))
	k.deco(Toon.bevel(Vector3(5.6, 0.4, 5), wood), Vector3(44.2, 17.6, 88.2))
	k.deco(Toon.bevel(Vector3(0.4, 1.4, 5), wood), Vector3(46.9, 18.2, 88.2))


func _bookcase(k: Kitchen) -> void:
	var s := Kitchen.K
	var wood := _wood()
	k.big(Vector3(102, 1.4, 91.4), Vector3(13, 36, 0.6), wood)
	for x: float in [95.8, 102, 108.2]:
		k.big(Vector3(x, 1.4, 89), Vector3(0.6, 36, 5.4), wood)
		for z: float in [86.8, 91.2]:
			k.big(Vector3(x, 0, z), Vector3(0.6, 1.4, 0.6), wood)
	k._cover(Rect2(95.5 * s, 86.3 * s, 13.0 * s, 5.4 * s), 1.4 * s, Vector3(0, 0, -1))
	k._keep_off(95.5, 86, 13.5, 6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var spines := [Color("c84b5f"), Color("33476e"), Color("ffd36a"), Color("6fb98f"), CREAM, Color("8f6fd0"), Color("ff9a6b")]
	for level in 5:
		var y := 1.4 + 8.7 * level
		k.big(Vector3(102, y, 89), Vector3(12.8, 0.6, 5.4), wood)
		if level == 4:
			break
		for half in 2:
			var x := 96.4 + 6.2 * half
			var end := x + (5.4 if (level + half) % 3 else 2.8)
			while x < end:
				var thick := rng.randf_range(0.6, 1.3)
				var tall := rng.randf_range(4.8, 7.0)
				k.deco(Toon.bevel(Vector3(thick - 0.06, tall, 3.8), _paint(spines[rng.randi() % 7])), Vector3(x + thick / 2.0, y + 0.6 + tall / 2.0, 89.2 + rng.randf_range(-0.3, 0.3)))
				x += thick
			if (level + half) % 3 == 0:
				k.deco(Toon.cylinder(0.9, 2.2, _paint([Color("7cc6b8"), Color("ff8a5c")][half]), 0.6), Vector3(x + 1.6, y + 1.7, 89))
				k.deco(Toon.ball(0.9, _paint(CREAM)), Vector3(x + 1.6, y + 3.2, 89))


func _corners(k: Kitchen) -> void:
	var brass := _metal(BRASS)
	# A lamp that leans over the sofa.
	k.big(Vector3(56.6, 0, 88), Vector3(4, 0.4, 4), _metal(Color("3a3d4e")))
	k.deco(Toon.cylinder(0.25, 34, brass), Vector3(56.6, 17, 88))
	var arm := Toon.cylinder(0.25, 9, brass)
	arm.rotation.z = -1.1
	k.deco(arm, Vector3(60.4, 35.6, 88))
	k.deco(Toon.cylinder(3.6, 3.4, shade(), 1.6), Vector3(64.2, 36.2, 88))
	k.deco(Toon.ball(1.4, _lamp), Vector3(64.2, 34.6, 88))
	k._keep_off(54.6, 86, 4, 6)
	# A basket of wool by the rocking chair.
	k.big(Vector3(105.4, 0, 64.4), Vector3(4, 2.4, 4), _cloth(Color("d9a066"), Color("b97a45"), 0.6))
	for i in 4:
		var a := i * TAU / 4.0
		k.deco(Toon.ball(1.2, _cloth([Color("ff8fab"), Color("5fa6b8"), Color("ffd36a"), Color("b59cff")][i], CREAM, 0.12)), Vector3(105.4 + cos(a), 2.9, 64.4 + sin(a)))
	for side: float in [-1.0, 1.0]:
		var needle := Toon.cylinder(0.12, 7, brass, 0.03)
		needle.rotation = Vector3(0.3 * side, 0, 0.35)
		k.deco(needle, Vector3(105, 5, 64.4 + side * 0.6))
	k._keep_off(103, 62, 6, 5)
	# A ceiling fan that has been off since summer.
	k.deco(Toon.cylinder(0.3, 5, brass), Vector3(75, 47.5, 58))
	k.deco(Toon.cylinder(1.8, 1.6, brass, 1.4), Vector3(75, 44.6, 58))
	for i in 4:
		var blade := Toon.bevel(Vector3(11, 0.2, 2.4), _wood())
		blade.rotation.y = i * PI / 2.0 + 0.4
		k.deco(blade, Vector3(75, 45, 58) + Vector3(7, 0, 0).rotated(Vector3.UP, i * PI / 2.0 + 0.4))
	k.deco(Toon.ball(1.7, _lamp), Vector3(75, 43, 58))


func _floor_things(k: Kitchen) -> void:
	# A shaggy rug, in rings.
	for r: Array in [[Vector3(40, 0.05, 22), NAVY, Color("4a6290"), 0.04], [Vector3(36.5, 0.05, 18.8), Color("f4e6d0"), Color("e6cfae"), 0.06], [Vector3(33, 0.05, 15.6), Color("d86a5a"), Color("e88a72"), 0.08]]:
		k.deco(Toon.bevel(r[0], _cloth(r[1], r[2], 1.5), 0.02), Vector3(74, r[3], 65))
	for i in 28:
		for side: float in [-1.0, 1.0]:
			k.deco(Toon.bevel(Vector3(0.9, 0.05, 0.16), _paint(CREAM), 0.02), Vector3(74 + side * 20.4, 0.04, 54.6 + 0.77 * i))
	# Things to run to.
	k._tunnel(Vector3(56, 0, 47), Vector2(9, 12), Color("ff9a6b"), false, "magazine")  # a magazine on its face
	k._tunnel(Vector3(71, 0, 48), Vector2(12, 8), Color("9fd0e8"), true)  # the case of a game
	k._tunnel(Vector3(87, 0, 49.5), Vector2(9, 9), Color("ffe08a"), true, "crisps")  # a bag of crisps
	k._tunnel(Vector3(56.5, 0, 82.5), Vector2(8, 11), Color("b7e08a"), false)  # a record sleeve
	k._tunnel(Vector3(92.5, 0, 74), Vector2(10, 8), Color("ffb3c4"), true)  # a pizza flyer
	# A controller with its cable across the floor: two hills and a rope.
	var pad := _paint(Color("f2f4fa"))
	k.big(Vector3(79.6, 0, 46), Vector3(3.6, 0.7, 2.2), pad)
	for side: float in [-1.0, 1.0]:
		k.deco(Toon.ball(1.0, pad), Vector3(79.6 + side * 1.9, 0.55, 46.6))
		k.deco(Toon.cylinder(0.34, 0.4, _paint(Color("3a3d4e"))), Vector3(79.6 + side * 0.8, 0.85, 46.4))
	for i in 4:
		k.deco(Toon.ball(0.17, _paint([Color("e0405a"), Color("ffd36a"), Color("4fcf7a"), Color("4d8dff")][i])), Vector3(81.4 + 0.35 * cos(i * PI / 2.0), 1.45, 46.3 + 0.35 * sin(i * PI / 2.0)))
	for i in 6:
		var bit := Toon.cylinder(0.09, 1.3, _paint(Color("3a3d4e")))
		bit.rotation = Vector3(PI / 2.0, 0.5 * sin(i * 1.4), 0)
		k.deco(bit, Vector3(79.6 + 0.5 * sin(i * 1.2), 0.1, 44.3 - 1.1 * i))
	k._keep_off(77, 44, 5.4, 4)
	# Popcorn that never reached her mouth.
	for i in 12:
		k.deco(Toon.ball(0.34, _paint(Color("fff3cf"))), Vector3(66 + 13.0 * fposmod(i * 0.618, 1.0), 0.28, 70.5 + 7.0 * fposmod(i * 0.755, 1.0)))


func _on_the_walls(k: Kitchen) -> void:
	# Pictures over the sofa.
	for p: Array in [[Vector3(66, 31, 91.8), Vector3(9, 11, 0.4), Color("9fd0e8"), Color("ffd36a")], [Vector3(77, 32, 91.8), Vector3(10, 7, 0.4), Color("ffb3a0"), Color("8f4f7a")],
			[Vector3(87.5, 30.5, 91.8), Vector3(8, 10, 0.4), Color("b7dcae"), Color("e0705a")]]:
		var at: Vector3 = p[0]
		var size: Vector3 = p[1]
		k.deco(Toon.bevel(size, _wood()), at)
		k.deco(Toon.box(Vector3(size.x - 1.2, size.y - 1.2, 0.1), Toon.room(Toon.Kind.PAPER, p[2], (p[2] as Color).lightened(0.35), 2.4)), at - Vector3(0, 0, 0.22))
		var sun := Toon.cylinder(size.y * 0.22, 0.06, _paint(p[3]))
		sun.rotation.x = PI / 2.0
		k.deco(sun, at + Vector3(size.x * 0.14, size.y * 0.1, -0.3))
	# Shelves with trailing plants above the sideboard.
	for i in 2:
		var at := Vector3(43, 27 + 7 * i, 77 + 6 * i)
		k.deco(Toon.bevel(Vector3(3.6, 0.5, 9), _wood()), at)
		k.deco(Toon.cylinder(1.1, 1.8, _paint([Color("ff8a5c"), Color("5fa6b8")][i]), 1.4), at + Vector3(0, 1.2, -2))
		for n in 9:
			var leaf := Toon.ball(0.6, _paint([Color("5fae6f"), Color("7cc07a")][n % 2]))
			leaf.scale.y = 0.5
			k.deco(leaf, at + Vector3(0.9 + 0.7 * sin(n * 1.7), 2.4 - 0.75 * n, -2.0 + 1.1 * cos(n * 2.1)))
		k.deco(Toon.bevel(Vector3(1.6, 3.6, 2.8), _paint([NAVY, Color("d86a5a")][i])), at + Vector3(0, 2.1, 2.4))
	# A clock like a sun, above the heater.
	for i in 12:
		var ray := Toon.cylinder(0.22, 3.4, _metal(BRASS), 0.05)
		ray.rotation.x = -i * TAU / 12.0
		k.deco(ray, Vector3(41.6, 31, 47) + Vector3(0, 4.4, 0).rotated(Vector3.RIGHT, -i * TAU / 12.0))
	var dial := Toon.cylinder(2.9, 0.5, _paint(CREAM))
	dial.rotation.z = PI / 2.0
	k.deco(dial, Vector3(41.5, 31, 47))
	k.deco(Toon.bevel(Vector3(0.1, 2.2, 0.25), _paint(Color("2f2a3c"))), Vector3(41.85, 32, 47))
	k.deco(Toon.bevel(Vector3(0.1, 0.25, 1.5), _paint(Color("2f2a3c"))), Vector3(41.85, 31, 46.4))
