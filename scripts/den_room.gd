class_name DenRoom
extends RefCounted
## The mouse hole you live in: a room between two walls, much longer than it was, and still
## a mess. In metres from Kitchen.HOME, which is where you wake up. It only grew to the west,
## so whatever an older save left in here still lies on the floor.

const WEST := -8.0  # the inner face of the back wall
const SIDE := 2.6  # and of the ones to the left and right
const TALL := 3.0
const BED := Vector3(-6.75, 0, -1.7)
const LAMP := Vector3(-4.0, 2.5, 0.0)
const EAST := 3.5  # the wall to the kitchen, with the hole in it
const HOLE := Vector2(2.35, 2.7)  # half its width, and its height
const BARE := Vector2(-9.0, 4.3)  # from here to there the skirting board has come off, in layout units from the hole
const STUDS := [-7.3, -5.2, -3.1, -1.0]  # they stand out from the walls by STUD
const STUD := 0.11
## Grey with years of dust. Clean, they are far lighter.
const BOARDS := Color("9a7556")
const WALLS := Color("a98468")
const CEILING := Color("a98469")


static func build(k: Kitchen) -> OmniLight3D:
	var u := 1.0 / Kitchen.K
	var boards := Toon.room(Toon.Kind.WOOD, BOARDS, Color("6e4d38"), 0.55 * u)
	var plaster := Toon.room(Toon.Kind.PAINT, WALLS)
	var above := Toon.room(Toon.Kind.PAINT, CEILING)
	k.home_paint = [boards, plaster, above]
	var beam := Toon.room(Toon.Kind.WOOD, Color("7a5740"), Color("543728"), 0.3 * u)
	var h := Kitchen.HOME
	var west := h.x + WEST - 0.6
	# Up to the kitchen floor, not under it: two floors at one height flicker.
	var edge := -Kitchen.HALF_X - Kitchen.K
	k.block(Vector3((west + edge) / 2.0, -1, h.z), Vector3(edge - west, 1, 6), boards)
	var east := h.x + 3.5
	var middle := (west + east) / 2.0
	k.block(Vector3(middle, TALL, h.z), Vector3(east - west, 0.4, 6), above)
	k.block(Vector3(h.x + WEST - 0.3, 0, h.z), Vector3(0.6, TALL, 6), plaster)
	k.block(Vector3(middle, 0, h.z + SIDE + 0.2), Vector3(east - west, TALL, 0.4), plaster)
	GarageRoom.side_wall(k, west, east, plaster)
	# The studs of the wall, and what holds the ceiling up.
	for i in 4:
		var x: float = h.x + STUDS[i]
		for s: float in [-1.0, 1.0]:
			_put(k, Toon.bevel(Vector3(0.16, TALL, 0.12), beam, 0.02), Vector3(x, TALL / 2.0, h.z + s * (SIDE - 0.05)))
		_put(k, Toon.bevel(Vector3(0.18, 0.16, SIDE * 2.0), beam, 0.02), Vector3(x, TALL - 0.07, h.z))
	for s: float in [-1.0, 1.0]:
		_put(k, Toon.bevel(Vector3(9.6, 0.14, 0.06), beam, 0.02), Vector3(h.x - 3.2, 0.07, h.z + s * (SIDE - 0.02)))
	_mess(k)
	# A folded tissue to sleep on, and a cotton pad that has seen better days.
	k.home_bed = k.block(h + BED, Vector3(2.2, 0.12, 1.3), Toon.mat(Color("cdd0dc"), 0.012))
	for m: Node in k.home_bed.find_children("*", "MeshInstance3D", true, false):
		m.set_meta("apart", true)  # it goes once you have a better one
	Toon.by_lamp(k.home_bed)
	var lamp := OmniLight3D.new()
	lamp.position = h + LAMP
	lamp.light_color = Color("ffd59a")
	lamp.omni_range = 9.0
	lamp.light_energy = 0.35
	# The house is a few huge meshes, so without this every one of them would work out
	# the light of this lamp for each pixel, in rooms it never reaches.
	lamp.light_cull_mask = Layers.LAMP
	k.add_child(lamp)
	HouseLight.set_bulb(lamp)
	return lamp


static func _put(k: Kitchen, m: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> void:
	m.position = at
	m.rotation = turn
	k.add_child(m)


## What a survivor drags in and never clears away. Only for show, along the walls. What you
## can clean off is in den_dirt.gd, and what you can move is an Item.
static func _mess(k: Kitchen) -> void:
	var root := Node3D.new()
	root.position = Kitchen.HOME
	k.add_child(root)
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	var add := func(m: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> void:
		m.position = at
		m.rotation = turn
		root.add_child(m)
	# An old pipe with a drip of rust, and a cable that leads nowhere.
	add.call(Toon.cylinder(0.11, 9.0, Toon.mat(Color("8b8f9c"), 0.008)), Vector3(-3.4, 2.74, -2.4), Vector3(0, 0, PI / 2.0))
	for x: float in [-7.0, -4.6, -1.9]:
		add.call(Toon.cylinder(0.145, 0.14, Toon.mat(Color("6a6e7c"), 0.006)), Vector3(x, 2.74, -2.4), Vector3(0, 0, PI / 2.0))
		add.call(Toon.box(Vector3(0.05, 0.5, 0.012), Toon.mat(Color("a5643c"))), Vector3(x + 0.05, 2.42, -2.575))
	add.call(Toon.cord(PackedVector3Array([Vector3(-7.9, 2.2, 2.5), Vector3(-6.2, 1.85, 2.5), Vector3(-4.4, 2.3, 2.5), Vector3(-2.6, 1.95, 2.5), Vector3(-1.8, 2.3, 2.5)]), 0.03, Toon.mat(Color("3a3244"))), Vector3.ZERO)
	# A shelf from an ice cream stick with what counts as treasure so far.
	add.call(Toon.box(Vector3(1.5, 0.05, 0.3), Toon.mat(Color("e3bd84"), 0.008)), Vector3(-6.7, 1.35, -2.42), Vector3(0, 0, 0.03))
	for x: float in [-7.2, -6.2]:
		add.call(Toon.box(Vector3(0.05, 0.22, 0.05), Toon.mat(Color("8b8f9c"))), Vector3(x, 1.24, -2.52))
	add.call(Toon.cylinder(0.16, 0.05, Toon.mat(Color("ffd36a"), 0.006)), Vector3(-7.05, 1.54, -2.42), Vector3(PI / 2.0, 0, 0))
	add.call(Toon.box(Vector3(0.16, 0.24, 0.1), Toon.mat(Color("5fb3a1"), 0.006)), Vector3(-6.7, 1.5, -2.42), Vector3(0, 0.3, 0))
	add.call(Toon.cylinder(0.09, 0.2, Toon.mat(Color("e0405a"), 0.006), 0.06), Vector3(-6.35, 1.48, -2.42))
	# Days, counted in scratches.
	for i in 13:
		var at := Vector3(-5.6 + 0.09 * i + 0.12 * floorf(i / 5.0), 1.2, -2.592)
		if i % 5 == 4:
			add.call(Toon.box(Vector3(0.42, 0.014, 0.006), Toon.mat(Color("e9d2b8"))), at - Vector3(0.22, 0, 0), Vector3(0, 0, 0.5))
		else:
			add.call(Toon.box(Vector3(0.016, luck.randf_range(0.2, 0.26), 0.006), Toon.mat(Color("e9d2b8"))), at, Vector3(0, 0, luck.randf_range(-0.1, 0.1)))
	# A bucket that was a bottle cap, under the pipe, and a needle that nobody will miss.
	add.call(Toon.lathe(PackedVector2Array([Vector2(0.002, 0.02), Vector2(0.28, 0.02), Vector2(0.33, 0.24), Vector2(0.3, 0.24), Vector2(0.26, 0.05), Vector2(0.002, 0.05)]), Toon.mat(Color("4f8bd0"), 0.008), 20), Vector3(-4.6, 0, -2.2))
	add.call(Toon.cylinder(0.016, 1.7, Toon.mat(Color("dfe6f2"), 0.004), 0.004), Vector3(-2.05, 0.85, -2.45), Vector3(0.12, 0, 0.1))
	Toon.paint(root)
	Toon.fuse(root)
	Toon.clear_fused(root)
