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


static func build(k: Kitchen) -> OmniLight3D:
	var u := 1.0 / Kitchen.K
	var boards := Toon.room(Toon.Kind.WOOD, Color("9a7556"), Color("6e4d38"), 0.55 * u)
	var plaster := Toon.room(Toon.Kind.PAINT, Color("a98468"))
	var beam := Toon.room(Toon.Kind.WOOD, Color("7a5740"), Color("543728"), 0.3 * u)
	var h := Kitchen.HOME
	var west := h.x + WEST - 0.6
	# Up to the kitchen floor, not under it: two floors at one height flicker.
	var edge := -Kitchen.HALF_X - Kitchen.K
	k.block(Vector3((west + edge) / 2.0, -1, h.z), Vector3(edge - west, 1, 6), boards)
	var east := h.x + 3.5
	var middle := (west + east) / 2.0
	k.block(Vector3(middle, TALL, h.z), Vector3(east - west, 0.4, 6), plaster)
	k.block(Vector3(h.x + WEST - 0.3, 0, h.z), Vector3(0.6, TALL, 6), plaster)
	for s: float in [-1.0, 1.0]:
		k.block(Vector3(middle, 0, h.z + s * (SIDE + 0.2)), Vector3(east - west, TALL, 0.4), plaster)
	# The studs of the wall, and what holds the ceiling up.
	for i in 4:
		var x := h.x - 7.3 + 2.1 * i
		for s: float in [-1.0, 1.0]:
			_put(k, Toon.bevel(Vector3(0.16, TALL, 0.12), beam, 0.02), Vector3(x, TALL / 2.0, h.z + s * (SIDE - 0.05)))
		_put(k, Toon.bevel(Vector3(0.18, 0.16, SIDE * 2.0), beam, 0.02), Vector3(x, TALL - 0.07, h.z))
	for s: float in [-1.0, 1.0]:
		_put(k, Toon.bevel(Vector3(9.6, 0.14, 0.06), beam, 0.02), Vector3(h.x - 3.2, 0.07, h.z + s * (SIDE - 0.02)))
	_mess(k)
	# A folded tissue to sleep on, and a cotton pad that has seen better days.
	k.block(h + BED, Vector3(2.2, 0.12, 1.3), Toon.mat(Color("cdd0dc"), 0.012))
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


## Everything a survivor drags in and never clears away. Only for show, along the walls.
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
	# A rug of felt, worn thin, off the middle.
	add.call(Toon.cylinder(1.25, 0.03, Toon.mat(Color("b8566e"))), Vector3(-3.6, 0.016, 0.1))
	add.call(Toon.cylinder(1.05, 0.034, Toon.mat(Color("d98a98"))), Vector3(-3.6, 0.018, 0.1))
	add.call(Toon.cylinder(0.5, 0.038, Toon.mat(Color("b8566e"))), Vector3(-3.6, 0.02, 0.1))
	# Newspaper against the draught, in a language of tiny black lines.
	for i in 5:
		var at := Vector3(-7.985, 0.7 + 0.5 * (i % 3), -1.4 + 0.8 * i)
		add.call(Toon.box(Vector3(0.012, luck.randf_range(0.7, 1.0), luck.randf_range(0.6, 0.9)), Toon.mat(Color(["e8dfc8", "d9cdb0", "efe8d6"][i % 3]))), at + Vector3(0.004 * i, 0, 0), Vector3(luck.randf_range(-0.12, 0.12), 0, 0))
		for n in 6:
			add.call(Toon.box(Vector3(0.004, 0.018, luck.randf_range(0.25, 0.5)), Toon.mat(Color("5a5260"))), at + Vector3(0.012 + 0.004 * i, 0.28 - 0.09 * n, 0))
		add.call(Toon.box(Vector3(0.004, 0.06, 0.4), Toon.mat(Color("3a3244"))), at + Vector3(0.012 + 0.004 * i, 0.37, 0))
	# An old pipe with a drip of rust, and a cable that leads nowhere.
	add.call(Toon.cylinder(0.11, 9.0, Toon.mat(Color("8b8f9c"), 0.008)), Vector3(-3.4, 2.74, -2.4), Vector3(0, 0, PI / 2.0))
	for x: float in [-7.0, -4.6, -1.9]:
		add.call(Toon.cylinder(0.145, 0.14, Toon.mat(Color("6a6e7c"), 0.006)), Vector3(x, 2.74, -2.4), Vector3(0, 0, PI / 2.0))
		add.call(Toon.box(Vector3(0.05, 0.5, 0.012), Toon.mat(Color("a5643c"))), Vector3(x + 0.05, 2.42, -2.575))
	add.call(Toon.cord(PackedVector3Array([Vector3(-7.9, 2.2, 2.5), Vector3(-6.2, 1.85, 2.5), Vector3(-4.4, 2.3, 2.5), Vector3(-2.6, 1.95, 2.5), Vector3(-1.8, 2.3, 2.5)]), 0.03, Toon.mat(Color("3a3244"))), Vector3.ZERO)
	# Crumpled paper, splinters, dust in every corner.
	for i in 9:
		var ball := Toon.ball(luck.randf_range(0.12, 0.24), Toon.mat(Color(["e8dfc8", "ffd36a", "9fd0e8"][i % 3]), 0.006))
		ball.scale = Vector3(1.0, luck.randf_range(0.6, 0.9), luck.randf_range(0.8, 1.2))
		add.call(ball, Vector3(luck.randf_range(-7.6, -1.9), 0.1, luck.randf_range(2.1, 2.45) * (1.0 if i % 2 == 0 else -1.0)), Vector3(luck.randf() * 3.0, luck.randf() * 3.0, 0))
	for i in 16:
		add.call(Toon.box(Vector3(luck.randf_range(0.2, 0.6), 0.025, 0.035), Toon.mat(Color("c99a66"))), Vector3(luck.randf_range(-7.7, -1.8), 0.015, luck.randf_range(1.2, 2.5) * (1.0 if i % 2 == 0 else -1.0)), Vector3(0, luck.randf() * PI, 0))
	for i in 12:
		var fluff := Toon.ball(1.0, Toon.mat(Color("8d8496") if i % 2 == 0 else Color("a399aa")))
		fluff.scale = Vector3(luck.randf_range(0.18, 0.4), luck.randf_range(0.06, 0.16), luck.randf_range(0.14, 0.3))
		add.call(fluff, Vector3(-7.8 if i % 3 == 0 else luck.randf_range(-7.8, -1.9), 0.06, (2.45 if i % 2 == 0 else -2.45) + luck.randf_range(-0.1, 0.1)))
	# Cobwebs in the upper corners.
	var silk := Toon.mat(Color("d9d3e6"))
	for s: float in [-1.0, 1.0]:
		var corner := Vector3(-7.95, 2.95, s * 2.55)
		for i in 5:
			var t := i / 4.0
			add.call(Toon.cord(PackedVector3Array([corner, corner + Vector3(1.1 * t, -0.1 - 0.25 * sin(t * PI), -s * 1.1 * (1.0 - t))]), 0.005, silk, 3), Vector3.ZERO)
			if i < 4:
				for r: float in [0.4, 0.7, 0.95]:
					var n := (i + 1) / 4.0
					var a := corner + Vector3(1.1 * t, -0.1 - 0.25 * sin(t * PI), -s * 1.1 * (1.0 - t)) * r
					var b := corner + Vector3(1.1 * n, -0.1 - 0.25 * sin(n * PI), -s * 1.1 * (1.0 - n)) * r
					add.call(Toon.cord(PackedVector3Array([a, (a + b) / 2.0 - Vector3(0, 0.05, 0), b]), 0.004, silk, 3), Vector3.ZERO)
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
