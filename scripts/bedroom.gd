class_name Bedroom
extends Node3D
## Her bedroom, behind the kitchen's south wall, in the same layout units:
## x from -58 to 14, z from 32 to 92. What stands still is merged with the house; what
## moves lives in this node. Her bed is in bed.gd and the traps are in traps.gd.

const LEFT := -58.0
const RIGHT := 14.0
const TOP := 32.0
const BOTTOM := 92.0
const AREA := Rect2(LEFT, TOP, RIGHT - LEFT, BOTTOM - TOP)
const HINGE := Vector3(-26.7, 0.3, 31)
const VANITY := 15.0  # height of its top
const CLOSET_HINGE := Vector3(3.6, 1.7, 60.6)
const CLOSET_FLOOR := 1.7
const AJAR := 0.5
## Where she stops in here, in Kitchen.SPOTS.
const AT_BED := 8
const AT_VANITY := 9
const AT_CLOSET := 10

const WALLS := Color("cdbde8")
const PLUM := Color("7a4f9a")
const ROSE := Color("ff9ec4")
const MILK := Color("fff6ee")
const BIRCH := Color("e6c79c")
const BIRCH_DARK := Color("bd9466")

var door := SwingDoor.make(HINGE, -PI / 2.0, 12.4, 39.6, Color("f3e6f5"))
var closet := SwingDoor.make(CLOSET_HINGE, PI, 9.4, 36.0, Color("f2e4ef"))
var bed := Bed.new()
var traps := Traps.new()
var floor_paint: ShaderMaterial
var _sun_glow: StandardMaterial3D
var _bulbs: StandardMaterial3D
var _stars: StandardMaterial3D
var _closet_for := -1.0  # seconds since she opened the wardrobe


func _ready() -> void:
	for part: Node in [door, closet, bed, traps]:
		add_child(part)
	closet.angle = AJAR
	closet.goal = AJAR
	closet.rotation.y = closet.turn - AJAR


static func holds(p: Vector3) -> bool:
	return p.z > TOP * Kitchen.K


## Everything back in its place, for a new morning.
func settle() -> void:
	traps.settle()
	_closet_for = -1.0
	closet.goal = AJAR


## First aid and such, there from the start.
static func supplies() -> Array:
	var s := Kitchen.K
	var up := Vector3(0, 0.4, 0)
	return [
		["thread", Vector3(5.2, 0, 57.6) * s + up],
		["thread", Vector3(9, CLOSET_FLOOR, 64) * s + up],
		["tissue", Vector3(7.5, CLOSET_FLOOR, 75) * s + up],
		["hair", Vector3(6.4, VANITY, 41) * s + up],
		["nail", Vector3(6.0, VANITY, 48.4) * s + up],
		["match", Vector3(-55, 0, 82) * s + up],
	]


## Crumbs and drips of a new day.
static func food() -> Array:
	var s := Kitchen.K
	var up := Vector3(0, 0.4, 0)
	return [
		["crumb", Vector3(-39, 0, 60) * s + up],
		["crumb", Vector3(-11.6, 0, 41.5) * s + up],
		["sugar", Vector3(-50.6, 0, 71) * s + up],
		["water", Vector3(-56, 0, 64) * s + up],
	]


## What she takes to bed. She eats what is left of it when she gets up.
static func night_food() -> Array:
	var out := []
	for at: Vector3 in [Vector3(-9.6, Bed.STAND_TOP, 80.6), Vector3(-10.8, Bed.STAND_TOP, 79.8), Vector3(-9.0, Bed.STAND_TOP, 82.2)]:
		out.append(["chocolate", at * Kitchen.K + Vector3(0, 0.4, 0)])
	for at: Vector3 in [Vector3(-8.2, Bed.STAND_TOP, 84.2), Vector3(-10.2, Bed.STAND_TOP, 84.6)]:
		out.append(["water", at * Kitchen.K + Vector3(0, 0.4, 0)])
	return out


## She has reached one of her places in here.
func visited(spot: int) -> void:
	if spot == AT_VANITY:
		traps.spray()
	elif spot == AT_CLOSET:
		_closet_for = 0.0


func tick(dt: float, player: Player, friend: Friend, items: Array, sfx: Sfx) -> void:
	if _closet_for >= 0.0:
		_closet_for += dt
		if _closet_for < 4.5:
			closet.goal = SwingDoor.OPEN
		elif _closet_for < 8.0:
			closet.goal = 0.0  # she slams it, and it creeps open again
		else:
			closet.goal = AJAR
			_closet_for = -1.0
	door.swing(dt, player, sfx)
	closet.swing(dt, player, sfx)
	if holds(player.global_position):
		traps.tick(dt, player, friend, items, sfx)
	else:
		traps.idle(dt)


## Air that drags at someone standing at `p`, in metres a second.
func wind(p: Vector3) -> Vector3:
	return traps.wind(p) + bed.wind(p) if holds(p) else Vector3.ZERO


func set_sun(amount: float) -> void:
	floor_paint.set_shader_parameter("sun", amount)
	_sun_glow.albedo_color = Color("232a5c").lerp(Color.WHITE, amount)
	_bulbs.albedo_color = Color("ffe9b8").lerp(Color("e8d9c0"), amount)
	_stars.albedo_color = Color("d9ffb0").lerp(WALLS.lightened(0.4), amount)


# --- Building -------------------------------------------------------------

static func _glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


static func _paint(color: Color) -> ShaderMaterial:
	return Toon.room(Toon.Kind.PAINT, color)


static func _cloth(color: Color, second := Color.WHITE, size := 0.0) -> ShaderMaterial:
	return Toon.room(Toon.Kind.CLOTH, color, second, size)


static func _wood() -> ShaderMaterial:
	return Toon.room(Toon.Kind.WOOD, BIRCH, BIRCH_DARK)


static func _metal(color: Color) -> ShaderMaterial:
	return Toon.room(Toon.Kind.METAL, color)


func build(k: Kitchen) -> void:
	_bulbs = _glow(Color("ffe9b8"))
	_stars = _glow(Color("d9ffb0"))
	_shell(k)
	_window(k)
	_bed_frame(k)
	_nightstand(k)
	_vanity(k)
	_closet(k)
	_shelves(k)
	_floor_things(k)
	_on_the_walls(k)


func _shell(k: Kitchen) -> void:
	floor_paint = Toon.room(Toon.Kind.WOOD, Color("dba878"), Color("b07a52"), 1.0).duplicate()
	floor_paint.set_shader_parameter("grounded", 1.0)
	floor_paint.set_shader_parameter("half_room", AREA.size / 2.0)
	floor_paint.set_shader_parameter("room_middle", AREA.get_center())
	k.big(Vector3(-22, -2, 61.5), Vector3(74, 2, 61), floor_paint)
	var wall := _paint(WALLS)
	k.big(Vector3(LEFT - 1, 0, 61.5), Vector3(2, 50, 63), wall)
	k.big(Vector3(RIGHT + 1, 0, 62.5), Vector3(2, 50, 61), wall)
	k.big(Vector3(-22, 0, BOTTOM + 1), Vector3(76, 50, 2), wall)
	k.big(Vector3(-49.5, 0, 31), Vector3(17, 50, 2), wall)
	k.big(Vector3(-22, 50, 62), Vector3(74, 1, 62), _paint(Color("efe7fb")))
	# This side of the kitchen wall has its own paper, because the kitchen is not always drawn.
	k.deco(Toon.box(Vector3(31, 50, 0.1), wall), Vector3(-42.5, 25, 32.05))
	k.deco(Toon.box(Vector3(28, 50, 0.1), wall), Vector3(0, 25, 32.05))
	k.deco(Toon.box(Vector3(13, 10, 0.1), wall), Vector3(-20.5, 45, 32.05))
	# Door frame on both sides.
	var frame := _paint(Color("fffaf2"))
	for z: float in [29.8, 32.3]:
		for x: float in [-27.6, -13.4]:
			k.deco(Toon.bevel(Vector3(1.4, 41, 0.5), frame), Vector3(x, 20.5, z))
		k.deco(Toon.bevel(Vector3(15.6, 1.6, 0.5), frame), Vector3(-20.5, 41.2, z))
	# A dado rail with darker paper below it, and stripes of paint that make the wall less flat.
	var low := _paint(Color("b39ad6"))
	var rail := _paint(MILK)
	for run: Array in [[Vector3(-57.95, 7, 62), Vector3(0.1, 14, 60)], [Vector3(13.95, 7, 62), Vector3(0.1, 14, 60)],
			[Vector3(-22, 7, 91.95), Vector3(72, 14, 0.1)], [Vector3(-42.5, 7, 32.15), Vector3(31, 14, 0.1)], [Vector3(0, 7, 32.15), Vector3(28, 14, 0.1)]]:
		var at: Vector3 = run[0]
		var size: Vector3 = run[1]
		k.deco(Toon.box(size, low), at)
		k.deco(Toon.bevel(Vector3(maxf(size.x, 0.5), 0.7, maxf(size.z, 0.5)), rail), Vector3(at.x, 14.2, at.z))
	# Loose skirting boards, with room for you behind them.
	var g := Kitchen.GAP / Kitchen.K
	for run: Array in [[Vector3(-57.3, g, 62), Vector3(1.4, 4.6, 58), Vector3(1, 0, 0)], [Vector3(-49.5, g, 91.3), Vector3(11, 4.6, 1.4), Vector3(0, 0, -1)],
			[Vector3(3.5, g, 91.3), Vector3(21, 4.6, 1.4), Vector3(0, 0, -1)], [Vector3(-43, g, 32.7), Vector3(29, 4.6, 1.4), Vector3(0, 0, 1)],
			[Vector3(0, g, 32.7), Vector3(26, 4.6, 1.4), Vector3(0, 0, 1)]]:
		var at: Vector3 = run[0]
		var size: Vector3 = run[1]
		k.big(at, size, rail)
		k._cover(Rect2(Vector2(at.x - size.x / 2.0, at.z - size.z / 2.0) * Kitchen.K, Vector2(size.x, size.z) * Kitchen.K), Kitchen.GAP, run[2])
	k._keep_off(LEFT - 2, TOP, 2.5, 60)
	k._keep_off(LEFT, BOTTOM - 0.5, 72, 2.5)
	k._shades.append([Rect2(LEFT, TOP, 1.5, 60), 0.0])


func _window(k: Kitchen) -> void:
	var white := _paint(Color("fffaf2"))
	_sun_glow = (k._window as StandardMaterial3D).duplicate()
	k.deco(Toon.box(Vector3(0.3, 17, 20), _sun_glow), Vector3(-57.9, 31, 62))
	for z: float in [51.8, 62, 72.2]:
		k.deco(Toon.bevel(Vector3(0.7, 18, 0.8), white), Vector3(-57.6, 31, z))
	for y: float in [22.2, 31, 39.8]:
		k.deco(Toon.bevel(Vector3(0.7, 0.8, 21), white), Vector3(-57.6, y, 62))
	k.deco(Toon.bevel(Vector3(2.6, 0.7, 23), white), Vector3(-56.8, 21.6, 62))
	var drape := _cloth(PLUM, Color("a678c4"), 1.6)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			k.deco(Toon.cylinder(0.85, 39.5, drape, 0.7), Vector3(-56.3 + 0.35 * (i % 2), 22.6, 62 + side * (10.4 + 1.35 * i)))
	k.deco(Toon.bevel(Vector3(0.5, 0.5, 36), _metal(Color("e8b45a"))), Vector3(-56.2, 42.8, 62))
	for z: float in [44.0, 80.0]:
		k.deco(Toon.ball(0.9, _metal(Color("e8b45a"))), Vector3(-56.2, 42.8, z))
	# Cactuses and a snow globe on the sill.
	for i in 3:
		k.deco(Toon.cylinder(0.8, 1.4, _paint([Color("ff8a5c"), Color("8fd3ff"), ROSE][i]), 1.0), Vector3(-56.6, 22.7, 57 + 2.6 * i))
		k.deco(Toon.cylinder(0.55, 1.8 + 0.5 * i, _paint(Color("5fae6f")), 0.4), Vector3(-56.6, 24.2 + 0.2 * i, 57 + 2.6 * i))
	k.deco(Toon.ball(1.3, _metal(Color("bfe4f5"))), Vector3(-56.6, 23.6, 68))
	k.deco(Toon.cylinder(1.2, 0.8, _wood(), 1.0), Vector3(-56.6, 22.3, 68))


## Bedstead, mattress and pillows. The duvet moves, so it belongs to Bed.
func _bed_frame(k: Kitchen) -> void:
	var wood := _wood()
	var s := Kitchen.K
	k.big(Vector3(-30, 3, 71.5), Vector3(28.8, 3, 39.4), wood)
	k.big(Vector3(-30, 6, 71.3), Vector3(28, 4, 38.6), _cloth(MILK, Color("e9dcf5"), 1.2))
	k.big(Vector3(-30, 3, 91.2), Vector3(30, 18, 1.4), wood)
	for x: float in [-43.6, -16.4]:
		for z: float in [52.6, 90.6]:
			k.big(Vector3(x, 0, z), Vector3(1.4, 3, 1.4), wood)
		k.deco(Toon.ball(1.1, wood), Vector3(x - signf(x + 30) * 0.2, 21.6, 91.2))
	for i in 6:
		k.deco(Toon.bevel(Vector3(3.6, 8, 0.3), _paint(Color("f3dcc0"))), Vector3(-41 + 4.4 * i, 15, 90.4))
	# Slats and a cross beam, seen from below.
	for i in 9:
		k.deco(Toon.bevel(Vector3(27, 0.3, 1.8), _paint(BIRCH_DARK)), Vector3(-30, 2.9, 55 + 4.1 * i))
	k._cover(Rect2(-44.4 * s, 51.8 * s, 28.8 * s, 39.6 * s), 3.0 * s, Vector3(1, 0, 0))
	k._keep_off(-44.4, 51.8, 28.8, 40)
	# Two dented pillows, one with a hollow where her head goes.
	for x: float in [-37.0, -23.0]:
		var soft := _cloth(Color("ffe3ef") if x < -30 else Color("e3ecff"), Color.WHITE, 1.0)
		k.big(Vector3(x, 10, 84.4), Vector3(12, 0.5, 7.4), soft)
		for side: float in [-1.0, 1.0]:
			var roll := Toon.cylinder(0.8, 10.4, soft)
			roll.rotation.z = PI / 2.0
			k.deco(roll, Vector3(x, 10.6, 84.4 + side * 3.0))
	# Ways up: the duvet hangs down on both sides and at the foot.
	var hang := _cloth(Bed.DUVET, Bed.DUVET_SECOND, Bed.CHECK)
	var top := Bed.TOP * s
	for x: float in [-15.4, -44.6]:
		var inward := Vector3(-1.7 if x > -30 else 1.7, 0, 0)
		var low := 0.5 if x > -30 else 1.6
		k.climb(Vector3(x, low, 60) * s, Vector3(0.24 * s, (Bed.TOP - 0.2 - low) * s, 11 * s), hang, top + 0.45 * s, inward)
		k.deco(Toon.bevel(Vector3(0.5, 6, 13), hang), Vector3(x, 7.2, 71.6))
	k.climb(Vector3(-30, 2.0, 51.3) * s, Vector3(20 * s, (Bed.TOP - 2.2) * s, 0.24 * s), hang, top + 0.45 * s, Vector3(0, 0, 1.7))
	# An old plush rabbit has been kicked into the corner of the bed.
	var fur := _cloth(Color("f7e3d0"))
	k.deco(Toon.ball(1.5, fur), Vector3(-42.4, 11.3, 88.6))
	k.deco(Toon.ball(1.1, fur), Vector3(-42.4, 13.4, 88.4))
	for side: float in [-0.5, 0.5]:
		var ear := Toon.ball(1.0, fur)
		ear.scale = Vector3(0.32, 1.5, 0.25)
		k.deco(ear, Vector3(-42.4 + side, 15.2, 88.5))
		k.deco(Toon.ball(0.16, _paint(Color("2b1a30"))), Vector3(-42.4 + side * 0.8, 13.6, 87.4))
	k.deco(Toon.ball(0.18, _paint(Color("e0405a"))), Vector3(-42.4, 13.2, 87.3))


## The best larder in the house, an arm's length from her face.
func _nightstand(k: Kitchen) -> void:
	var s := Kitchen.K
	var wood := _wood()
	var white := _paint(MILK)
	k.big(Vector3(-11, 1.6, 83), Vector3(7, 7.6, 9.4), white)
	k.big(Vector3(-11, 9.2, 83), Vector3(8, 0.8, 10), wood)
	for x: float in [-14, -8]:
		for z: float in [79, 87]:
			k.big(Vector3(x, 0, z), Vector3(0.8, 1.6, 0.8), wood)
	for y: float in [3.6, 7.0]:
		k.deco(Toon.bevel(Vector3(6, 2.9, 0.2), _paint(Color("f1e2f2"))), Vector3(-11, y, 78.25))
		k.deco(Toon.ball(0.4, _metal(Color("e8b45a"))), Vector3(-11, y, 77.9))
	k._cover(Rect2(-14.5 * s, 78.3 * s, 7.0 * s, 9.4 * s), 1.6 * s, Vector3(0, 0, -1))
	k._keep_off(-15, 78, 8, 14)
	# A bookmark bridges the gap to the mattress.
	k.block(Vector3(-15.5, 10.0, 86.2) * s, Vector3(2.6 * s, 0.05, 1.1 * s), Toon.room(Toon.Kind.PAPER, Color("ffd36a"), ROSE, 0.5))
	# A moon lamp, a glass of water with a ring under it, tissues, a paperback.
	k.deco(Toon.cylinder(1.3, 0.4, wood), Vector3(-9.6, 10.2, 86.4))
	k.deco(Toon.ball(1.5, _bulbs), Vector3(-9.6, 11.8, 86.4))
	k.big(Vector3(-9, 10, 83.4), Vector3(1.5, 2.6, 1.5), _metal(Color("cfeefa")))
	k.big(Vector3(-13.0, 10, 80.0), Vector3(2.6, 0.7, 2.0), Toon.room(Toon.Kind.PAPER, Color("8f6fd0"), Color("c9b2f2"), 0.8))
	k.deco(Toon.bevel(Vector3(2.4, 0.5, 1.8), Toon.room(Toon.Kind.PAPER, Color("fffdf5"))), Vector3(-13.0, 10.36, 80.05))
	# The open box of chocolates.
	k.deco(Toon.bevel(Vector3(3.4, 0.12, 3.2), _paint(Color("b83a5e"))), Vector3(-9.8, 10.06, 81.0))


func _vanity(k: Kitchen) -> void:
	var s := Kitchen.K
	var white := _paint(MILK)
	var pink := _paint(Color("ffd3e2"))
	var brass := _metal(Color("e8b45a"))
	k.big(Vector3(8.5, VANITY - 1.0, 45), Vector3(11, 1, 18), white)
	k.big(Vector3(9.5, 4, 38.6), Vector3(8, 10, 5), pink)
	k.big(Vector3(9.5, 4, 51.4), Vector3(8, 10, 5), pink)
	for x: float in [6, 13]:
		for z: float in [36.8, 40.4, 49.6, 53.2]:
			k.big(Vector3(x, 0, z), Vector3(0.7, 4, 0.7), brass)
	for z: float in [38.6, 51.4]:
		for y: float in [6.4, 11.4]:
			k.deco(Toon.bevel(Vector3(0.2, 4.2, 4.2), _paint(Color("ffe7ef"))), Vector3(5.4, y, z))
			k.deco(Toon.ball(0.4, brass), Vector3(5.0, y, z))
	k._cover(Rect2(3.0 * s, 36.0 * s, 11.0 * s, 18.0 * s), 4.0 * s, Vector3(-1, 0, 0))
	k._keep_off(3, 36, 11, 18)
	# A stool is pushed in under it.
	k.big(Vector3(6.4, 7.6, 45), Vector3(5.4, 1.4, 5.4), _cloth(ROSE, Color("ffd3e2"), 0.7))
	k.big(Vector3(6.4, 0, 45), Vector3(1.2, 7.6, 1.2), brass)
	k.deco(Toon.cylinder(2.2, 0.4, brass), Vector3(6.4, 0.2, 45))
	# A silk scarf hangs from the drawer to the floor.
	k.climb(Vector3(2.9, 0, 50.4) * s + Vector3(0, 0.4, 0), Vector3(0.24, VANITY * s - 0.4, 2.0 * s), _cloth(Color("66c2c9"), Color("eafcff"), 0.8), VANITY * s, Vector3(1.5, 0, 0))
	# Mirror with light bulbs around it.
	k.deco(Toon.bevel(Vector3(0.6, 15, 15), pink), Vector3(13.4, 24, 45))
	k.deco(Toon.box(Vector3(0.3, 13, 13), _metal(Color("cfe6f5"))), Vector3(13.0, 24, 45))
	for i in 5:
		for side: float in [-1.0, 1.0]:
			k.deco(Toon.ball(0.5, _bulbs), Vector3(12.8, 18.4 + 2.8 * i, 45 + side * 7.0))
	# Bottles, lipsticks, a brush, a jewellery stand with necklaces, a jar of cotton buds.
	var tints := [Color("ff7fa8"), Color("9fd8ff"), Color("ffd36a"), Color("b59cff"), Color("9fe0b0"), Color("ff9a6b")]
	for i in 6:
		var at := Vector3(11.6 - 0.5 * (i % 2), VANITY, 38 + 1.7 * i)
		var tall := 1.6 + 0.7 * (i * 7 % 4)
		k.big(at, Vector3(1.0, tall, 1.0), _metal(tints[i]))
		k.deco(Toon.cylinder(0.25, 0.7, brass), at + Vector3(0, tall + 0.35, 0))
	for i in 4:
		var at := Vector3(8.4 + 0.7 * (i % 2), VANITY + 0.7, 50 + 0.8 * i)
		k.deco(Toon.cylinder(0.24, 1.4, _metal(Color("2f2a3c"))), at)
		k.deco(Toon.cylinder(0.18, 0.6, _paint([Color("c81e4a"), Color("ff6f91"), Color("9c2a5a"), Color("ff8a5c")][i]), 0.05), at + Vector3(0, 1.0, 0))
	k.deco(Toon.cylinder(0.2, 6, brass), Vector3(11.4, VANITY + 3, 49))
	k.deco(Toon.bevel(Vector3(0.3, 0.3, 4), brass), Vector3(11.4, VANITY + 6, 49))
	for i in 3:
		var chain := TorusMesh.new()
		chain.inner_radius = 0.75 - 0.1 * i
		chain.outer_radius = 0.85 - 0.1 * i
		chain.rings = 14
		chain.ring_segments = 5
		var necklace := Toon.mesh(chain, [brass, _metal(Color("dfe6f2")), _metal(ROSE)][i])
		necklace.rotation.z = PI / 2.0
		necklace.scale = Vector3(1, 1, 0.7)
		k.deco(necklace, Vector3(11.3, VANITY + 5.1, 47.7 + 1.3 * i))
	k.big(Vector3(6.6, VANITY, 40.6), Vector3(1.5, 0.35, 3.2), _paint(PLUM))
	k.deco(Toon.bevel(Vector3(0.5, 0.35, 3), _paint(PLUM)), Vector3(6.6, VANITY + 0.17, 43.4))
	for i in 24:
		k.deco(Toon.cylinder(0.05, 0.5, _paint(Color("2f2a3c"))), Vector3(6.1 + 0.33 * (i % 4), VANITY + 0.55, 39.3 + 0.5 * floorf(i / 4.0)))


func _closet(k: Kitchen) -> void:
	var s := Kitchen.K
	var paint := _paint(Color("e4d3ea"))
	k.big(Vector3(8.8, 0.8, 70), Vector3(10.4, CLOSET_FLOOR - 0.8, 20), _wood())
	k.big(Vector3(13.6, CLOSET_FLOOR, 70), Vector3(0.6, 37, 20), paint)
	for z: float in [60.3, 79.7]:
		k.big(Vector3(8.8, CLOSET_FLOOR, z), Vector3(10.4, 37, 0.6), paint)
	k.big(Vector3(8.8, 38.6, 70), Vector3(11, 1.4, 20.6), paint)
	for x: float in [4.4, 13.2]:
		for z: float in [60.6, 79.4]:
			k.big(Vector3(x, 0, z), Vector3(0.8, 0.8, 0.8), _wood())
	# One leaf is shut for good; the other never quite closes.
	k.big(Vector3(3.6, CLOSET_FLOOR, 74.8), Vector3(0.7, 36.4, 9.4), _paint(Color("f2e4ef")))
	for y: float in [11.0, 28.0]:
		k.deco(Toon.bevel(Vector3(0.2, 13, 6.4), _paint(Color("e2cfe2"))), Vector3(3.2, y, 74.8))
	k.deco(Toon.ball(0.7, _metal(Color("e8b45a"))), Vector3(2.9, 20, 71.2))
	k._cover(Rect2(4.0 * s, 60.0 * s, 10.0 * s, 20.0 * s), 38.0 * s, Vector3(-1, 0, 0))
	k._keep_off(3.4, 60, 10.6, 20)
	# A belt hangs over the edge: the way in.
	k.climb(Vector3(3.4, 0, 66.4) * s + Vector3(0, 0.2, 0), Vector3(0.2, CLOSET_FLOOR * s - 0.2, 1.3 * s), _paint(Color("5b3a2c")), CLOSET_FLOOR * s, Vector3(1.4, 0, 0))
	# Clothes on a rail, and boxes on the shelf.
	var rail := Toon.cylinder(0.3, 19, _metal(Kitchen.STEEL))
	rail.rotation.x = PI / 2.0
	k.deco(rail, Vector3(9, 30, 70))
	var colors := [Color("ff8fab"), Color("3f4a86"), Color("f4f0e6"), Color("7cc6b8"), Color("2f2a3c"), Color("ffb35c"), Color("a678c4"), Color("c84b5f")]
	for i in 8:
		var z := 62.2 + 2.2 * i
		var long := 15.0 + 4.0 * (i * 5 % 3)
		var cloth := _cloth(colors[i], colors[i].lightened(0.35), 0.9 if i % 3 == 0 else 0.0)
		k.deco(Toon.bevel(Vector3(7.2, long, 1.1), cloth, 0.4), Vector3(9, 28.4 - long / 2.0, z))
		for side: float in [-1.0, 1.0]:
			var sleeve := Toon.bevel(Vector3(1.8, long * 0.6, 0.9), cloth, 0.3)
			sleeve.rotation.z = side * 0.16
			k.deco(sleeve, Vector3(9 + side * 4.0, 27.4 - long * 0.3, z))
		k.deco(Toon.cylinder(0.12, 1.8, _metal(Kitchen.STEEL)), Vector3(9, 29.4, z))
	k.big(Vector3(9, 33, 70), Vector3(9, 0.6, 18.8), paint)
	for i in 3:
		k.deco(Toon.bevel(Vector3(6.4, 3.4, 5), Toon.room(Toon.Kind.PAPER, [Color("ffd98a"), ROSE, Color("9fe0cf")][i], Color.WHITE, 1.4)), Vector3(9, 35.4, 64 + 6.0 * i))
	# Heels on the wardrobe floor, tall as sheds.
	for i in 3:
		var at := Vector3(10.6, CLOSET_FLOOR, 63 + 5.2 * i)
		var leather := _paint([Color("c81e4a"), Color("2f2a3c"), Color("e8d3ae")][i])
		k.big(at, Vector3(3.6, 0.9, 1.5), leather)
		k.deco(Toon.cylinder(0.18, 2.6, leather, 0.4), at + Vector3(2.0, 1.3, 0))
		k.deco(Toon.bevel(Vector3(2.0, 0.5, 1.5), leather), at + Vector3(1.6, 2.5, 0))


func _shelves(k: Kitchen) -> void:
	var s := Kitchen.K
	var wood := _wood()
	k.big(Vector3(-54, 1.2, 33.8), Vector3(7, 33, 0.6), wood)
	k.big(Vector3(-54, 1.2, 50.2), Vector3(7, 33, 0.6), wood)
	k.big(Vector3(-57.2, 1.2, 42), Vector3(0.6, 33, 16), wood)
	for x: float in [-56.8, -51]:
		for z: float in [34, 50]:
			k.big(Vector3(x, 0, z), Vector3(0.7, 1.2, 0.7), wood)
	k._cover(Rect2(-57.5 * s, 33.5 * s, 7.0 * s, 17.0 * s), 1.2 * s, Vector3(1, 0, 0))
	k._keep_off(-57.5, 33.5, 7, 17)
	var spines := [Color("ff8f8f"), Color("5a78c8"), Color("ffd36a"), Color("6fb98f"), Color("f4f0e6"), Color("a678c4"), Color("ff9a6b"), Color("3f4a66")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for level in 5:
		var y := 1.2 + 8.0 * level
		k.big(Vector3(-54, y, 42), Vector3(7, 0.6, 16), wood)
		if level == 4:
			break
		var z := 34.6
		while z < (49.0 if level != 2 else 42.0):
			var thick := rng.randf_range(0.7, 1.5)
			var tall := rng.randf_range(4.6, 6.6)
			k.deco(Toon.bevel(Vector3(4.6, tall, thick - 0.06), _paint(spines[rng.randi() % 8])), Vector3(-54 + rng.randf_range(-0.3, 0.3), y + 0.6 + tall / 2.0, z + thick / 2.0))
			z += thick
	# Little figures and a camera where the books stop, a globe and a plant on top.
	for i in 3:
		var at := Vector3(-53.4, 17.8, 43.6 + 2.2 * i)
		var tint: Color = [ROSE, Color("8fb7ff"), Color("ffd36a")][i]
		k.deco(Toon.cylinder(0.8, 0.3, _paint(Color("2f2a3c"))), at + Vector3(0, 0.15, 0))
		k.deco(Toon.cylinder(0.7, 1.8, _paint(tint), 0.25), at + Vector3(0, 1.2, 0))
		k.deco(Toon.ball(0.55, _paint(FriendBody.SKIN)), at + Vector3(0, 2.5, 0))
		k.deco(Toon.ball(0.62, _paint(tint.darkened(0.25))), at + Vector3(-0.15, 2.65, 0))
	k.deco(Toon.ball(2.2, _paint(Color("6fa8dc"))), Vector3(-54, 36.8, 38))
	k.deco(Toon.cylinder(1.4, 0.6, wood), Vector3(-54, 34.2, 38))
	k.deco(Toon.cylinder(1.4, 2.4, _paint(Color("ff8a5c")), 1.8), Vector3(-54, 35.2, 46))
	for i in 9:
		var leaf := Toon.ball(1.0, _paint(Color("5fae6f")))
		leaf.scale = Vector3(0.5, 2.0, 0.16)
		leaf.rotation = Vector3(0.7, i * TAU / 9.0, 0)
		k.deco(leaf, Vector3(-54 + sin(i * TAU / 9.0) * 1.2, 37.6, 46 + cos(i * TAU / 9.0) * 1.2))


func _floor_things(k: Kitchen) -> void:
	# The rug: flat enough to walk over, with a fringe.
	var rug := _cloth(Color("f4e6ff"), Color("c9a8ea"), 2.2)
	k.deco(Toon.bevel(Vector3(22, 0.06, 9), rug, 0.03), Vector3(-31, 0.04, 43))
	k.deco(Toon.bevel(Vector3(19, 0.06, 6.4), _cloth(ROSE, Color("ffd3e2"), 1.1), 0.03), Vector3(-31, 0.07, 43))
	for i in 18:
		for side: float in [-1.0, 1.0]:
			k.deco(Toon.bevel(Vector3(0.9, 0.05, 0.14), _paint(MILK), 0.02), Vector3(-31 + side * 11.4, 0.04, 38.9 + 0.48 * i))
	# Things to run to.
	k._tunnel(Vector3(-33, 0, 43), Vector2(9, 12), Color("ff8f8f"), false)  # magazine, open on its face
	k._tunnel(Vector3(-11, 0, 38.5), Vector2(12, 8), Color("ffd23f"), true)  # bag of crisps
	k._tunnel(Vector3(-46.5, 0, 44), Vector2(8, 10), Color("8fd3ff"), false)  # paperback
	k._tunnel(Vector3(-4.5, 0, 56.5), Vector2(9, 9), Color("b59cff"), true)  # lid of the sewing box
	k._tunnel(Vector3(-2.5, 0, 75.5), Vector2(8, 10), Color("9fe0cf"), false)  # phone case
	# Slippers she never wears, in the aisle she never uses.
	for i in 2:
		var at := Vector3(-52.8 + 3.0 * i, 0, 86.6 - 0.8 * i)
		var plush := _cloth(ROSE)
		k.big(at, Vector3(2.4, 0.4, 5.4), _paint(MILK))
		var cap := Toon.ball(1.0, plush)
		cap.scale = Vector3(1.3, 1.2, 1.7)
		k.deco(cap, at + Vector3(0, 0.7, -1.2))
		k.deco(Toon.ball(0.6, _paint(Color.WHITE)), at + Vector3(0, 1.9, -1.8))
	# The sewing box that has tipped over. What was in it is in traps.gd.
	var box := Toon.bevel(Vector3(4.2, 2.6, 3.2), Toon.room(Toon.Kind.PAPER, Color("b59cff"), Color("e3d6ff"), 1.0))
	box.rotation.z = 0.35
	k.deco(box, Vector3(6.4, 1.8, 57.4))
	for i in 3:
		var spool := Toon.cylinder(0.6, 1.2, _cloth([Color("e0405a"), Color("4d8dff"), Color("4fcf7a")][i], Color.WHITE, 0.15))
		spool.rotation = Vector3(PI / 2.0, i * 1.1, 0)
		k.deco(spool, Vector3(3.6 + 1.1 * i, 0.6, 58.8 + 0.4 * (i % 2)))
	# Fluff under the bed.
	for i in 14:
		var fluff := Toon.ball(1.0, _cloth(Color("a49bab")))
		fluff.scale = Vector3(0.5 + 0.12 * (i % 4), 0.2 + 0.06 * (i % 3), 0.45)
		k.deco(fluff, Vector3(-41.5 + 25.0 * fposmod(i * 0.618, 1.0), 0.16, 55.0 + 33.0 * fposmod(i * 0.382, 1.0)))


func _on_the_walls(k: Kitchen) -> void:
	# Fairy lights sag along the wall behind the bed.
	var wire := _paint(Color("4a3a5c"))
	for i in 25:
		var t := i / 24.0
		var y := 38.0 - 3.4 * absf(sin(t * PI * 4.0))
		k.deco(Toon.bevel(Vector3(2.9, 0.12, 0.12), wire), Vector3(-56 + 68.0 * t, y, 91.6))
		k.deco(Toon.ball(0.42, _bulbs), Vector3(-56 + 68.0 * t, y - 0.5, 91.4))
	# Posters. Nobody you know.
	for p: Array in [[Vector3(-30, 29, 91.8), Vector3(12, 8, 0.1), Color("ff9ec4"), Color("7a4f9a")], [Vector3(-49, 27, 91.8), Vector3(8, 11, 0.1), Color("8fd3ff"), Color("ffd36a")],
			[Vector3(-3, 28, 91.8), Vector3(9, 12, 0.1), Color("ffd36a"), Color("e0405a")], [Vector3(-38, 27, 32.3), Vector3(10, 13, 0.1), Color("9fe0cf"), Color("5a78c8")]]:
		var at: Vector3 = p[0]
		var size: Vector3 = p[1]
		var out := Vector3(0, 0, -0.08 if at.z > 60 else 0.08)
		k.deco(Toon.box(size, Toon.room(Toon.Kind.PAPER, p[2], (p[2] as Color).lightened(0.4), 3.0)), at)
		var sun := Toon.cylinder(size.y * 0.3, 0.06, _paint(p[3]))
		sun.rotation.x = PI / 2.0
		k.deco(sun, at + out)
		k.deco(Toon.box(Vector3(size.x * 0.9, 0.8, 0.06), _paint(MILK)), at + out - Vector3(0, size.y * 0.38, 0))
	# Stars on the ceiling that glow once it is dark.
	for i in 40:
		var star := Toon.bevel(Vector3(0.9, 0.08, 0.9), _stars, 0.02)
		star.rotation.y = i * 0.7
		k.deco(star, Vector3(LEFT + 3 + 66.0 * fposmod(i * 0.618, 1.0), 49.9, TOP + 3 + 54.0 * fposmod(i * 0.755, 1.0)))
	# A paper lantern, and a clock without a second hand.
	k.deco(Toon.cylinder(0.08, 6, wire), Vector3(-20, 47, 60))
	var lantern := Toon.ball(4.4, Toon.room(Toon.Kind.PAPER, Color("fff3dc"), Color("ffe3c0"), 0.9))
	lantern.scale.y = 0.85
	k.deco(lantern, Vector3(-20, 41, 60))
	for part: Array in [[3.4, 0.5, _paint(PLUM), 13.8], [3.0, 0.6, _paint(MILK), 13.7]]:
		var dial := Toon.cylinder(part[0], part[1], part[2])
		dial.rotation.z = PI / 2.0
		k.deco(dial, Vector3(part[3], 34, 57))
	k.deco(Toon.bevel(Vector3(0.1, 2.0, 0.25), wire), Vector3(13.3, 34.9, 57))
	k.deco(Toon.bevel(Vector3(0.1, 0.25, 1.5), wire), Vector3(13.3, 34, 57.7))
