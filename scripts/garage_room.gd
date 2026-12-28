class_name GarageRoom
extends RefCounted
## The hollow in the wall next to the mouse hole that becomes your garage. It is always there;
## you only need to drill into it. All of it stands still and is part of the kitchen's
## meshes. What moves in it is in garage.gd. In metres from Kitchen.HOME, north is -Z.

const NORTH := -14.4
const SOUTH := -3.0
const WEST := -8.0
const EAST := 3.5
const TALL := 3.0
const GATE := Vector2(-13.7, -3.9)  # from here to there the way out to the kitchen is open
const HIGH := 2.8
const DOOR := Vector2(1.1, 2.1)  # and the one to the nest
const DOOR_TALL := 2.0
const BAYS := [-5.0, -8.8, -12.6]
const PLATE := Vector3(-4.2, 0.0, -8.8)  # the lid of a jar that turns a car round
const PLATE_WIDE := 2.75
const LAMP := Vector3(-2.6, 2.55, -8.8)
const BOX := Vector3(-2.6, 1.15, -3.0)  # the back of a wall outlet


static func west_wall(k: Kitchen, from: float, to: float, tall: float, paint: Material) -> void:
	var x := -Kitchen.HALF_X - 0.5
	var a := Kitchen.HOME.z + GATE.x
	var b := Kitchen.HOME.z + GATE.y
	k.block(Vector3(x, 0, (from + a) / 2.0), Vector3(1, tall, a - from), paint)
	k.block(Vector3(x, 0, (b + to) / 2.0), Vector3(1, tall, to - b), paint)
	k.block(Vector3(x, HIGH, (a + b) / 2.0), Vector3(1, tall - HIGH, b - a), paint)
	# As it looks before: plaster and wall, where the way out is going to be.
	var plaster := Toon.mat(Color("cdb393"), 0.0)
	_plug(k, k.block(Vector3(x, 0, (a + b) / 2.0), Vector3(1.0, HIGH, b - a), plaster))


static func side_wall(k: Kitchen, west: float, east: float, plaster: Material) -> void:
	var h := Kitchen.HOME
	var z := h.z - DenRoom.SIDE - 0.2
	var a := h.x + DOOR.x
	var b := h.x + DOOR.y
	k.block(Vector3((west + a) / 2.0, 0, z), Vector3(a - west, DenRoom.TALL, 0.4), plaster)
	k.block(Vector3((b + east) / 2.0, 0, z), Vector3(east - b, DenRoom.TALL, 0.4), plaster)
	k.block(Vector3((a + b) / 2.0, DOOR_TALL, z), Vector3(b - a, DenRoom.TALL - DOOR_TALL, 0.4), plaster)
	_plug(k, k.block(Vector3((a + b) / 2.0, 0, z), Vector3(b - a, DOOR_TALL, 0.4), plaster))


static func _plug(k: Kitchen, body: StaticBody3D) -> void:
	for m: Node in body.find_children("*", "MeshInstance3D", true, false):
		m.set_meta("apart", true)
		Toon.by_lamp(m)
	k.garage_plugs.append(body)


static func build(k: Kitchen) -> void:
	var u := 1.0 / Kitchen.K
	var h := Kitchen.HOME
	var floor_ := Toon.room(Toon.Kind.WOOD, Color("8d7c70"), Color("5d5048"), 0.8 * u)
	var brick := Toon.room(Toon.Kind.PAINT, Color("97837a"))
	var beam := Toon.room(Toon.Kind.WOOD, Color("7a5740"), Color("543728"), 0.3 * u)
	var edge := -Kitchen.HALF_X - Kitchen.K
	var west := h.x + WEST - 0.6
	var east := h.x + EAST
	var mid := (NORTH + SOUTH) / 2.0
	var deep := SOUTH - NORTH
	k.block(Vector3((west + edge) / 2.0, -1, h.z + mid), Vector3(edge - west, 1, deep), floor_)
	k.block(Vector3((west + east) / 2.0, TALL, h.z + mid - 0.2), Vector3(east - west, 0.4, deep + 0.4), brick)
	k.block(Vector3(h.x + WEST - 0.3, 0, h.z + mid), Vector3(0.6, TALL, deep), brick)
	k.block(Vector3((west + east) / 2.0, 0, h.z + NORTH - 0.2), Vector3(east - west, TALL, 0.4), brick)
	for x: float in [-7.2, -4.2, -1.2, 2.2]:
		DenRoom._put(k, Toon.bevel(Vector3(0.2, 0.18, deep), beam, 0.02), Vector3(h.x + x, TALL - 0.08, h.z + mid))
	for z: float in [-3.06, -14.34]:
		for x: float in [-7.2, -4.2]:
			DenRoom._put(k, Toon.bevel(Vector3(0.16, TALL, 0.12), beam, 0.02), Vector3(h.x + x, TALL / 2.0, h.z + z))
	_furnish(k)


static func _furnish(k: Kitchen) -> void:
	var root := Node3D.new()
	root.position = Kitchen.HOME
	k.add_child(root)
	var add := func(m: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> void:
		m.position = at
		m.rotation = turn
		root.add_child(m)
	var white := Toon.mat(Color("f0ead8"))
	var wood := Toon.mat(Color("e3bd84"), 0.006)
	var dark := Toon.mat(Color("3a3548"), 0.004)
	var steel := Toon.mat(Color("aab4c4"), 0.005)
	# The bays, with paint that ran a little.
	for z: float in [-3.45, -6.75, -10.85, -14.0]:
		add.call(Toon.box(Vector3(5.6, 0.008, 0.09), white), Vector3(-4.6, 0.005, z))
	for i in 3:
		for n in i + 1:
			add.call(Toon.box(Vector3(0.7, 0.008, 0.1), white), Vector3(-0.9, 0.005, BAYS[i] - 0.12 * i + 0.24 * n))
	for spill: Array in [[-3.1, -5.2, 0.5], [-5.3, -12.4, 0.65], [-5.0, -12.9, 0.3], [-0.4, -9.4, 0.4]]:
		var pool := Toon.cylinder(spill[2], 0.006, Toon.mat(Color("463c40")))
		pool.scale.z = 0.7
		add.call(pool, Vector3(spill[0], 0.005, spill[1]))
	# Against the back wall you hit rubber first.
	for z: float in BAYS:
		if z == PLATE.z:
			continue
		var stop := Toon.cylinder(0.14, 1.9, Toon.mat(Color("2b2a33"), 0.005))
		add.call(stop, Vector3(-7.35, 0.14, z), Vector3(PI / 2.0, 0, 0))
		add.call(Toon.cylinder(0.143, 0.25, Toon.mat(Color("f2c230"))), Vector3(-7.35, 0.14, z), Vector3(PI / 2.0, 0, 0))
	# A workbench: an ice cream stick on two cotton reels.
	k.block(Kitchen.HOME + Vector3(0.6, 0, -13.95), Vector3(3.6, 0.92, 0.8), null)
	add.call(Toon.bevel(Vector3(3.7, 0.09, 0.8), wood, 0.03), Vector3(0.6, 0.88, -13.95))
	for x: float in [-0.7, 1.9]:
		add.call(Toon.lathe(PackedVector2Array([Vector2(0.002, 0), Vector2(0.34, 0), Vector2(0.34, 0.1), Vector2(0.22, 0.18), Vector2(0.22, 0.66), Vector2(0.34, 0.74), Vector2(0.34, 0.84), Vector2(0.002, 0.84)]), Toon.mat(Color("c98a55"), 0.006), 18), Vector3(x, 0, -13.95))
		add.call(Toon.cylinder(0.25, 0.46, Toon.mat(Color("d8455a") if x < 0.0 else Color("3f8fd0"), 0.004)), Vector3(x, 0.42, -13.95))
	add.call(Toon.box(Vector3(0.4, 0.2, 0.26), Toon.mat(Color("d8342c"), 0.006)), Vector3(-0.6, 1.03, -14.05), Vector3(0, 0.3, 0))
	add.call(Toon.cylinder(0.02, 0.22, steel), Vector3(-0.6, 1.17, -14.05), Vector3(PI / 2.0, 0.3, 0))
	add.call(Toon.cylinder(0.1, 0.26, Toon.mat(Color("5fb3a1"), 0.005)), Vector3(1.0, 1.05, -14.1))
	add.call(Toon.cylinder(0.08, 0.2, Toon.mat(Color("f2b632"), 0.005)), Vector3(1.3, 1.02, -14.0))
	add.call(Toon.cylinder(0.018, 0.55, steel), Vector3(0.3, 0.95, -13.8), Vector3(0, 0.4, PI / 2.0))
	# Tools on the wall above it, on pins.
	add.call(Toon.box(Vector3(3.2, 1.1, 0.04), Toon.mat(Color("b98a5a"), 0.005)), Vector3(0.6, 1.95, -14.37))
	for i in 5:
		var x := -0.6 + 0.6 * i
		add.call(Toon.cylinder(0.03, 0.6 - 0.06 * i, [steel, dark, steel, wood, steel][i]), Vector3(x, 1.95, -14.3))
		if i % 2 == 0:
			add.call(Toon.mesh(Item._ring(0.08, 0.025), steel), Vector3(x, 2.28 - 0.03 * i, -14.3), Vector3(PI / 2.0, 0, 0))
		else:
			add.call(Toon.box(Vector3(0.2, 0.1, 0.1), Toon.mat(Color("d8342c") if i == 1 else Color("6a6e7c"), 0.004)), Vector3(x, 2.2, -14.3))
	# Old tyres, a canister that was a lighter, and a calendar that nobody turned.
	for i in 3:
		add.call(Toon.mesh(Item._ring(0.3, 0.11), Toon.mat(Color("2b2a33"), 0.005)), Vector3(2.75 + 0.03 * i, 0.11 + 0.2 * i, -13.85))
	add.call(Toon.box(Vector3(0.5, 1.15, 0.28), Toon.mat(Color("ff8a3c"), 0.008)), Vector3(-7.6, 0.58, -3.4), Vector3(0, 0.2, 0))
	add.call(Toon.box(Vector3(0.52, 0.22, 0.3), steel), Vector3(-7.6, 1.24, -3.4), Vector3(0, 0.2, 0))
	add.call(Toon.box(Vector3(0.03, 1.0, 0.7), Toon.mat(Color("f4f0e6"), 0.004)), Vector3(-7.97, 1.6, -7.0))
	add.call(Toon.box(Vector3(0.035, 0.42, 0.62), Toon.mat(Color("3f8fd0"))), Vector3(-7.965, 1.82, -7.0))
	add.call(Toon.box(Vector3(0.04, 0.16, 0.3), Toon.mat(Color("d8342c"))), Vector3(-7.96, 1.76, -7.0))
	for r in 3:
		for c in 6:
			add.call(Toon.box(Vector3(0.035, 0.05, 0.05), dark), Vector3(-7.965, 1.5 - 0.12 * r, -7.25 + 0.1 * c))
	# The back of a wall outlet, as big as you are, and the thick cable that feeds it.
	add.call(Toon.bevel(Vector3(1.9, 1.7, 0.5), Toon.mat(Color("5c6070"), 0.01), 0.08), BOX + Vector3(0, 0, -0.2))
	add.call(Toon.box(Vector3(1.5, 1.3, 0.03), Toon.mat(Color("d9d3c4"), 0.004)), BOX + Vector3(0, 0, -0.46))
	for x: float in [-0.82, 0.82]:
		for y: float in [-0.72, 0.72]:
			add.call(Toon.cylinder(0.05, 0.03, steel), BOX + Vector3(x, y, -0.46), Vector3(PI / 2.0, 0, 0))
	add.call(Toon.cord(PackedVector3Array([BOX + Vector3(0.5, 0.8, -0.2), BOX + Vector3(0.6, 1.2, -0.2), BOX + Vector3(0.9, 1.5, -0.16), BOX + Vector3(2.4, 1.66, -0.14), BOX + Vector3(3.3, 1.7, -0.14)]), 0.12, Toon.mat(Color("e8e4da"), 0.006)), Vector3.ZERO)
	var bolt := PackedVector3Array([Vector3(0.05, 0.22, 0), Vector3(-0.09, -0.02, 0), Vector3(0.02, -0.02, 0), Vector3(-0.05, -0.24, 0), Vector3(0.1, 0.04, 0), Vector3(-0.01, 0.04, 0)])
	add.call(Toon.box(Vector3(0.36, 0.36, 0.01), Toon.mat(Color("f2c230"))), BOX + Vector3(0.5, 0.38, -0.482), Vector3(0, 0, PI / 4.0))
	add.call(Toon.cord(bolt, 0.02, dark), BOX + Vector3(0.5, 0.38, -0.49))
	Toon.paint(root)
	Toon.fuse(root)
	Toon.clear_fused(root)
