class_name Garage
extends Node3D
## What moves in the garage: the wall you drill through, the big door to the kitchen, the
## small one to the nest, the lid that turns a car round, and the two wires of a wall outlet.
## She never gets in here. If she has something in mind at the mouse hole, she waits for you
## to walk through the small door, and says nothing. The room itself is in garage_room.gd.
## Its origin is Kitchen.HOME.

const DRILLS := TAU * 48.0  # radians of cranking until you are through
const TIRES := 1.1  # stamina for each radian
const SPOT := Vector3(1.6, 1.2, -2.6)
const CHARGES := 90.0  # seconds for an empty battery
const NEARS := 9.0  # metres from the door: a car you drive opens it
const HANDLE := Vector3(0, 0.55, 0)
const BUTTON := Vector3(-7.94, 1.25, -8.8)
const TURNS := 3.4  # seconds for half a turn
const SLATS := 9

var cars: Cars
var game: Node3D
var drilled := 0.0  # 0 to 1
var ready_ := false
var mains := false  # the wires are connected
var gate := 0.0  # how far the big door is up
var want := 0.0
var door := 0.0  # and the small one aside
var door_want := 0.0
var locked := false
var lamp := OmniLight3D.new()
var wires := Wires.new()
var _p: Player
var _den: Den
var _slats: Array[MeshInstance3D] = []
var _gate_body := StaticBody3D.new()
var _door_body := StaticBody3D.new()
var _drum: MeshInstance3D
var _plate := Node3D.new()
var _spin := -1.0
var _on_plate: Car
var _from := Transform3D()
var _bulb: MeshInstance3D
var _button: MeshInstance3D
var _bolt: MeshInstance3D
var _bar := Node3D.new()
var _fill: MeshInstance3D
var _pct := Label3D.new()
var _outline := Node3D.new()
var _crank := INF
var _was := [false, false]
var _idle := 0.0
var _dust := 0.0
var _said := 0.0
var _cables := {}  # one for each car that is being charged
var _inside := false


func setup(c: Cars) -> void:
	cars = c
	game = c.game
	_p = game.player
	_den = game.den
	position = Kitchen.HOME
	_build()


func reset() -> void:
	drilled = 0.0
	mains = false
	gate = 0.0
	want = 0.0
	door = 0.0
	door_want = 0.0
	locked = false
	_spin = -1.0
	_open_up(false)
	_wire(0)


func to_dict() -> Dictionary:
	return {"drilled": drilled, "ready": ready_, "mains": mains, "wires": wires.count()}


func from_dict(d: Dictionary) -> void:
	drilled = d.get("drilled", 0.0)
	mains = d.get("mains", false)
	_open_up(d.get("ready", false))
	_wire(2 if mains else d.get("wires", 0))


## For the cheats.
func give() -> void:
	drilled = 1.0
	mains = true
	_open_up(true)
	_wire(2)
	_den._light()


## Whether this place is in here. She can't reach it.
func holds(p: Vector3) -> bool:
	if not ready_:
		return false
	var q := to_local(p)
	return q.z < GarageRoom.SOUTH + 0.2 and q.z > GarageRoom.NORTH - 0.5 and q.x < GarageRoom.EAST + 0.9 and q.x > GarageRoom.WEST - 0.5


func _open_up(yes: bool) -> void:
	ready_ = yes
	for plug: Node3D in game.kitchen.garage_plugs:
		plug.visible = not yes
		(plug as StaticBody3D).collision_layer = 0 if yes else Layers.WORLD
		for m: Node in plug.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).visible = not yes
	visible = true
	for n: Node3D in [_plate, _drum, _button, _bulb, wires, _door_body, _gate_body] + _slats:
		n.visible = yes
	_gate_body.collision_layer = Layers.WORLD if yes else 0
	_door_body.collision_layer = Layers.WORLD if yes else 0
	lamp.visible = yes
	_outline.visible = false
	_bar.visible = false
	_move_gate()
	_move_door()


func _wire(already: int) -> void:
	var b := GarageRoom.BOX
	wires.setup([b + Vector3(-0.55, 0.72, -0.5), b + Vector3(-0.3, 0.72, -0.5)], [b + Vector3(-0.72, -0.15, -0.62), b + Vector3(-0.42, -0.3, -0.62)],
		[b + Vector3(0.38, -0.12, -0.5), b + Vector3(-0.02, -0.12, -0.5)], already)
	wires.live = true


# --- Building -------------------------------------------------------------

func _build() -> void:
	# The big door: ice cream sticks that roll up over your head.
	var wide := GarageRoom.GATE.y - GarageRoom.GATE.x
	var mid := (GarageRoom.GATE.x + GarageRoom.GATE.y) / 2.0
	var x := GarageRoom.EAST + 0.62
	for i in SLATS:
		var slat := Toon.bevel(Vector3(0.1, GarageRoom.HIGH / SLATS + 0.01, wide - 0.06), Toon.mat([Color("d8a86a"), Color("e3bd84"), Color("cf9a5c")][i % 3], 0.006), 0.03)
		slat.position = Vector3(x, 0, mid)
		add_child(slat)
		_slats.append(slat)
		if i == 0:
			var grip := Toon.box(Vector3(0.3, 0.09, 0.7), Toon.mat(Color("d8342c"), 0.006))
			grip.position.y = HANDLE.y - 0.15
			slat.add_child(grip)
	_drum = Toon.cylinder(0.2, wide, Toon.mat(Color("6a6e7c"), 0.006))
	_drum.rotation.x = PI / 2.0
	_drum.position = Vector3(GarageRoom.EAST - 0.25, GarageRoom.HIGH - 0.02, mid)
	add_child(_drum)
	_gate_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, GarageRoom.HIGH, wide)
	shape.shape = box
	_gate_body.add_child(shape)
	add_child(_gate_body)
	# The small one is a matchbox lid that slides aside.
	_door_body.collision_mask = 0
	var s2 := CollisionShape3D.new()
	var b2 := BoxShape3D.new()
	b2.size = Vector3(GarageRoom.DOOR.y - GarageRoom.DOOR.x + 0.16, GarageRoom.DOOR_TALL + 0.06, 0.1)
	s2.shape = b2
	_door_body.add_child(s2)
	var leaf := Toon.bevel(b2.size, Toon.mat(Color("c9563c"), 0.007), 0.02)
	_door_body.add_child(leaf)
	for y: float in [-0.7, 0.72]:
		for z: float in [-0.055, 0.055]:
			var band := Toon.box(Vector3(b2.size.x - 0.1, 0.14, 0.012), Toon.mat(Color("f0d9a0")))
			band.position = Vector3(0, y, z)
			_door_body.add_child(band)
	for z: float in [-0.1, 0.1]:
		var knob := Toon.cylinder(0.035, 0.34, Toon.mat(Color("aab4c4"), 0.005))
		knob.position = Vector3(-0.42, 0.0, z)
		_door_body.add_child(knob)
	_bolt = Toon.ball(0.045, DenGear.glow(Color("5cff8a")))
	_bolt.position = Vector3(0.0, 0.88, 0.07)
	_door_body.add_child(_bolt)
	add_child(_door_body)
	# The lid.
	_plate.position = GarageRoom.PLATE
	add_child(_plate)
	var disc := Toon.lathe(PackedVector2Array([Vector2(GarageRoom.PLATE_WIDE, 0.0), Vector2(GarageRoom.PLATE_WIDE - 0.12, 0.035), Vector2(0.01, 0.035)]), Toon.mat(Color("b9b4c6"), 0.004), 48)
	_plate.add_child(disc)
	for i in 24:
		var rib := Toon.box(Vector3(0.05, 0.012, 0.3), Toon.mat(Color("8b8f9c")))
		rib.rotation.y = TAU * i / 24.0
		rib.position = Vector3(0, 0.036, GarageRoom.PLATE_WIDE - 0.36).rotated(Vector3.UP, TAU * i / 24.0)
		_plate.add_child(rib)
	for i in 2:
		var arc := PackedVector3Array()
		for n in 12:
			arc.append(Vector3(0, 0.05, 1.5).rotated(Vector3.UP, PI * i + 0.2 + 2.2 * n / 11.0))
		_plate.add_child(Toon.cord(arc, 0.05, Toon.mat(Color("d8342c"))))
		var head := Toon.box(Vector3(0.32, 0.02, 0.32), Toon.mat(Color("d8342c")))
		head.position = arc[11]
		head.rotation.y = PI * i + 0.2 + 2.2 + PI / 4.0
		_plate.add_child(head)
	Toon.paint(_plate)
	_button = Toon.cylinder(0.16, 0.12, DenGear.glow(Color("e0405a")))
	_button.rotation.z = PI / 2.0
	_button.position = BUTTON
	add_child(_button)
	# A fairy light, as in the nest.
	_bulb = Toon.ball(0.13, DenGear.glow(Color("6e6258")))
	_bulb.position = GarageRoom.LAMP
	add_child(_bulb)
	lamp.position = GarageRoom.LAMP - Vector3(0, 0.1, 0)
	lamp.light_color = Color("ffe2b8")
	lamp.omni_range = 11.0
	lamp.light_energy = 0.3
	lamp.light_cull_mask = Layers.LAMP
	add_child(lamp)
	add_child(wires)
	wires.joined.connect(_on_joined)
	wires.bitten.connect(_on_bitten)
	_build_drilling()
	Toon.by_lamp(self)


## Where to drill, in chalk, and a bar that says how far you are.
func _build_drilling() -> void:
	add_child(_outline)
	var chalk := Toon.mat(Color("f6f2e8"))
	var a := GarageRoom.DOOR.x
	var b := GarageRoom.DOOR.y
	var z := -DenRoom.SIDE + 0.012
	for part: Array in [[Vector3(0.03, 1.9, 0.01), Vector3(a, 0.98, z)], [Vector3(0.03, 1.94, 0.01), Vector3(b, 1.0, z)], [Vector3(b - a, 0.03, 0.01), Vector3((a + b) / 2.0, 1.95, z)],
			[Vector3(0.34, 0.03, 0.01), Vector3(SPOT.x, SPOT.y, z)], [Vector3(0.03, 0.34, 0.01), Vector3(SPOT.x, SPOT.y, z)]]:
		var line := Toon.box(part[0], chalk)
		line.position = part[1]
		_outline.add_child(line)
	add_child(_bar)
	_bar.position = Vector3(SPOT.x, 2.2, z + 0.03)
	_bar.add_child(Toon.box(Vector3(1.04, 0.16, 0.02), Toon.mat(Color("201828"))))
	_fill = Toon.box(Vector3(1.0, 0.12, 0.02), DenGear.glow(Color("ffb347")))
	_fill.position.z = 0.012
	_bar.add_child(_fill)
	_pct.font_size = 48
	_pct.pixel_size = 0.0025
	_pct.position = Vector3(0, 0.17, 0.02)
	_bar.add_child(_pct)


# --- Every moment ---------------------------------------------------------

func tick(dt: float) -> void:
	_said = maxf(0.0, _said - dt)
	_drill(dt)
	if not ready_:
		return
	var head := _p.head()
	var here := holds(head)
	if here != _inside:
		_inside = here
		_den._light()
	_hands()
	_turn(dt)
	_shut_her_out()
	_gate_by_itself(dt)
	if absf(gate - want) > 0.0001:
		var before := gate
		gate = move_toward(gate, want, dt / 1.3)
		_move_gate()
		if int(before * SLATS) != int(gate * SLATS):
			game.sfx.play("joint", to_global(Vector3(GarageRoom.EAST, 1.4, GarageRoom.BAYS[1])), -4.0, 0.55 + 0.1 * gate)
	if absf(door - door_want) > 0.0001:
		door = move_toward(door, door_want, dt / 0.5)
		_move_door()
	if here and not _p.held and _p.driving == null:
		wires.tick(dt, _p.hands, _p.flat)
	_charge(dt)
	_shine()


func _move_gate() -> void:
	var tall := GarageRoom.HIGH / SLATS
	var mid := (GarageRoom.GATE.x + GarageRoom.GATE.y) / 2.0
	for i in SLATS:
		var y := tall * (i + 0.5) + gate * GarageRoom.HIGH
		_slats[i].position.y = y
		_slats[i].visible = ready_ and y < GarageRoom.HIGH - tall * 0.1
	_gate_body.position = Vector3(GarageRoom.EAST + 0.62, GarageRoom.HIGH * (0.5 + gate), mid)
	_drum.scale = Vector3(lerpf(0.7, 1.15, gate), 1.0, lerpf(0.7, 1.15, gate))


func _move_door() -> void:
	_door_body.position = Vector3((GarageRoom.DOOR.x + GarageRoom.DOOR.y) / 2.0 + door * 1.12, GarageRoom.DOOR_TALL / 2.0 + 0.02, GarageRoom.SOUTH - 0.07)


## Whether the player may be brought down on by the big door.
func _in_the_way() -> bool:
	var x := GarageRoom.EAST + 0.6
	var at := to_local(_p.global_position)
	if absf(at.x - x) < 0.7 and at.z > GarageRoom.GATE.x and at.z < GarageRoom.GATE.y:
		return true
	for c in cars.all:
		var q := to_local(c.global_position)
		if not c.gone and q.z > GarageRoom.GATE.x - 1.0 and q.z < GarageRoom.GATE.y + 1.0 and absf(q.x - x) < 3.2:
			return true
	return false


func _gate_by_itself(dt: float) -> void:
	var mine := _p.driving
	var at := to_local(_p.global_position)
	var near := mine != null and absf(at.x - GarageRoom.EAST) < NEARS and at.z > GarageRoom.GATE.x - 4.0 and at.z < GarageRoom.GATE.y + 4.0
	if near and (mine.on or mine.speed() > 1.0):
		want = 1.0
	if want > 0.0:
		_idle = 0.0 if near or _in_the_way() or at.distance_to(Vector3(GarageRoom.EAST, 0, GarageRoom.BAYS[1])) < 7.0 else _idle + dt
		if _idle > 2.5:
			want = 0.0
	if want < gate and _in_the_way():
		want = 1.0


func _hands() -> void:
	for h in _p.hands:
		var now: bool = h.gripping and not _was[h.index]
		_was[h.index] = h.gripping
		if not now or h.item != null or h.climbing != null or _p.driving != null or _p.held:
			continue
		var at := to_local(h.global_position)
		var wide := 0.75 if _p.flat else 0.35
		if absf(at.x - GarageRoom.EAST - 0.62) < wide + 0.1 and at.z > GarageRoom.GATE.x and at.z < GarageRoom.GATE.y and gate < 0.05 and at.y < 1.5:
			want = 1.0
			_idle = 0.0
			h.buzz(0.6, 0.2)
		elif absf(at.x - GarageRoom.EAST - 0.62) < 1.2 and at.z > GarageRoom.GATE.x and at.z < GarageRoom.GATE.y and gate > 0.95 and at.y > 1.9:
			want = 0.0
			h.buzz(0.6, 0.2)
		elif absf(at.z - _door_body.position.z) < wide + 0.1 and absf(at.x - _door_body.position.x) < 0.6 and at.y < 2.0:
			h.buzz(0.5, 0.06)
			if locked:
				game.sfx.play("plug", h.global_position, 0.0, 0.6)
				if _said <= 0.0:
					_said = 4.0
					game.hint("It is locked.", 2.0)
			else:
				door_want = 0.0 if door_want > 0.5 else 1.0
				game.sfx.play("cloth", h.global_position, 0.0, 0.7)
		elif at.distance_to(BUTTON) < wide and _spin < 0.0:
			_start_turn(h)


func _start_turn(h: Hand) -> void:
	h.buzz(0.6, 0.08)
	game.sfx.play("plug", to_global(BUTTON), -2.0)
	if not _den.powered():
		game.hint("No current.", 2.0)
		return
	_on_plate = null
	for c in cars.all:
		if not c.gone and not c.driven() and to_local(c.global_position).distance_to(GarageRoom.PLATE) < 1.6:
			_on_plate = c
			c.freeze = true
			_from = c.global_transform
	_spin = 0.0


func _turn(dt: float) -> void:
	if _spin < 0.0:
		return
	var before := _spin
	_spin = minf(1.0, _spin + dt / TURNS)
	var by := smoothstep(0.0, 1.0, _spin) * PI
	_plate.rotation.y = by
	if int(before * 16.0) != int(_spin * 16.0):
		game.sfx.play("joint", to_global(GarageRoom.PLATE), -6.0, 0.7)
	if is_instance_valid(_on_plate):
		var mid := to_global(GarageRoom.PLATE)
		var turned := Basis(Vector3.UP, by)
		_on_plate.freeze = true
		_on_plate.global_transform = Transform3D(turned * _from.basis, mid + turned * (_from.origin - mid))
	if _spin >= 1.0:
		_spin = -1.0
		_plate.rotation.y = 0.0
		if is_instance_valid(_on_plate):
			_on_plate.wake()
		_on_plate = null


## While she is at the hole there is no way from one to the other.
func _shut_her_out() -> void:
	var nest: NestHunt = game.nest
	var shut: bool = nest.scene.on and nest.scene.plan != "warn" and not nest.scene.steps.is_empty() or nest.plug.has_sock()
	if shut == locked:
		return
	locked = shut
	(_bolt.material_override as StandardMaterial3D).albedo_color = Color("ff3a4a") if locked else Color("5cff8a")
	if locked:
		if door > 0.0:
			game.sfx.play("plug", to_global(_door_body.position), 2.0, 0.5)
		door_want = 0.0


func _shine() -> void:
	var lit := _den.powered()
	var strong := 1.1 if lit else 0.3
	if absf(lamp.light_energy - strong) > 0.004:
		lamp.light_energy = strong
		(_bulb.material_override as StandardMaterial3D).albedo_color = Color("fff3d0") if lit else Color("6e6258")
		if _inside:
			_den._light()


# --- Current --------------------------------------------------------------

func _on_joined(_i: int) -> void:
	game.sfx.play("spark", wires.to_global(wires.sockets[_i]), -8.0)
	if not wires.all_done():
		game.hint("One. Now the other.", 2.0)
		return
	mains = true
	_den._light()
	_den._paint_switches()
	game.hint("Her power is yours now.\nNo more batteries: the nest has light, and the cars charge in here.", 7.0)


func _on_bitten(h: Hand) -> void:
	game.sfx.play("spark", h.global_position, 5.0)
	h.buzz(1.0, 0.6)
	_p.health.damage(BodyHealth.Part.L_ARM + h.index, 22.0, "a wall outlet")
	_p.health.damage(BodyHealth.Part.THORAX, 9.0, "a wall outlet")
	_p.sound("shock", h.global_position, 0.5)
	if not _p.health.dead:
		game.hint("The whole house goes through your arm.\nThe other one!", 3.5)


func _charge(dt: float) -> void:
	for c in cars.all:
		var here := mains and not c.gone and c.freeze and holds(c.global_position)
		if here and c.charge < 1.0:
			c.charge = minf(1.0, c.charge + dt / CHARGES)
			if c.charge >= 1.0 and _inside:
				game.hint("The %s is full." % c.title(), 2.5)
		if here != _cables.has(c):
			if here:
				var tail := to_local(c.to_global(Vector3(0.0, 0.5, c.model.size().end.z if to_local(c.global_position + c.global_basis.z).z > to_local(c.global_position).z else c.model.size().position.z)))
				var from := GarageRoom.BOX + Vector3(0.7, -0.75, -0.4)
				var line := PackedVector3Array([from, from + Vector3(0.05, -0.36, -0.1)])
				for i in 7:
					var t := (i + 1) / 8.0
					line.append(Vector3(lerpf(from.x, tail.x, t) + 0.2 * sin(t * TAU), 0.04, lerpf(from.z, tail.z, t)))
				line.append(tail + Vector3(0, -0.2, 0))
				line.append(tail)
				var cable := Toon.cord(line, 0.035, Toon.mat(Color("ff8a3c"), 0.004), 6)
				add_child(cable)
				Toon.by_lamp(cable)
				cable.layers = Layers.BY_LAMP
				_cables[c] = cable
			else:
				(_cables[c] as Node).queue_free()
				_cables.erase(c)


# --- The hand drill -------------------------------------------------------

func _drill(dt: float) -> void:
	if ready_:
		return
	var by: Hand = null
	for h in _p.hands:
		if h.item != null and h.item.kind == "hand_drill":
			by = h
	var here := by != null and game.nest != null and Kitchen.in_hole(_p.global_position, -1.0)
	_outline.visible = here
	_bar.visible = here or drilled > 0.0 and Kitchen.in_hole(_p.global_position, -1.0)
	if _bar.visible:
		_fill.scale.x = maxf(0.002, drilled)
		_fill.position.x = -0.5 + drilled * 0.5
		_pct.text = "%d %%" % int(drilled * 100.0)
	if not here:
		_crank = INF
		return
	var tip := to_local(by.item.to_global(Vector3(0, 0, -0.42)))
	var on_it := absf(tip.z + DenRoom.SIDE) < 0.35 and absf(tip.x - SPOT.x) < 0.45 and absf(tip.y - SPOT.y) < 0.6
	if _p.flat:
		on_it = to_local(_p.global_position).distance_to(Vector3(SPOT.x, 0, SPOT.z)) < 1.6
	if not on_it:
		_crank = INF
		if _said <= 0.0:
			_said = 9.0
			game.hint("There is a hollow behind this wall.\nHold the drill to the cross and turn its crank.", 5.0)
		return
	var other: Hand = _p.hands[1 - by.index]
	var turned := 0.0
	if _p.flat:
		turned = dt * 7.0 if Input.is_key_pressed(KEY_T) or other.gripping else 0.0
	elif other.item == null and other.gripping:
		var q: Vector3 = by.item.to_local(other.global_position) - Vector3(0.1, 0.0, 0.05)
		if q.length() < 0.55:
			var angle := atan2(q.y, q.z)
			if _crank != INF:
				turned = minf(absf(angle_difference(_crank, angle)), 0.7)
			_crank = angle
		else:
			_crank = INF
	else:
		_crank = INF
	if turned <= 0.0:
		return
	if _p.health.stamina < 4.0:
		if _said <= 0.0:
			_said = 3.0
			game.hint("Your arms give up. Catch your breath.\nThe hole stays as deep as it is.", 3.0)
		return
	_p.health.use_stamina(turned * TIRES + 15.0 * dt)  # nobody recovers while drilling
	drill(turned, by)


## `turned` radians of the crank further.
func drill(turned: float, by: Hand = null) -> void:
	var before := drilled
	drilled = minf(1.0, drilled + turned / DRILLS)
	if by != null:
		var crank: Node3D = by.item._visual.get_node_or_null("Crank")
		if crank != null:
			crank.rotation.x -= turned
		by.buzz(0.35, 0.03)
		_dust += turned
		if _dust > 1.6:
			_dust = 0.0
			game.sfx.play("grind", by.global_position, -9.0, randf_range(0.9, 1.1))
	if int(before * 40.0) != int(drilled * 40.0):
		_crumble(3)
	if drilled >= 1.0:
		_through(by)


func _through(by: Hand) -> void:
	if by != null and by.item != null:
		var i := by.item
		by.lose_item()
		i.holder = null
		i.queue_free()
	_crumble(26)
	game.sfx.play("car_crush", to_global(SPOT), -4.0, 0.7)
	_open_up(true)
	door = 0.0
	door_want = 1.0
	Toon.by_lamp(self)
	for p: Dictionary in _den.decor.dirt.pieces if _den.decor.get("dirt") != null else []:
		var at: Vector3 = p.at
		if at.z < -2.4 and at.x > 0.9 and at.x < 2.4 and at.y < 2.2:
			p.left = 0.0
	for i: Item in get_tree().get_nodes_in_group("items"):
		var at := to_local(i.global_position)
		if i.freeze and i.holder == null and at.z < -2.2 and at.z > -2.8 and at.x > 0.8 and at.x < 2.4 and at.y < 2.2:
			i.freeze = false
	game.hint("You are through! The drill is finished, and so is your garage.\nThere is a wall outlet in it, with two loose wires.", 8.0)


func _crumble(many: int) -> void:
	for i in many:
		var bit := Toon.ball(randf_range(0.02, 0.07 if many > 5 else 0.035), Toon.mat(DenRoom.WALLS.lightened(randf() * 0.2)))
		add_child(bit)
		bit.layers = Layers.BY_LAMP
		var spread := 0.6 if many > 5 else 0.12
		bit.position = SPOT + Vector3(randf_range(-spread, spread), randf_range(-spread, spread) * 1.4, 0.05)
		var to := Vector3(bit.position.x + randf_range(-0.3, 0.3), 0.02, bit.position.z + randf_range(0.2, 0.9))
		var t := bit.create_tween()
		t.tween_property(bit, "position", to, randf_range(0.3, 0.6)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(bit, "scale", Vector3.ONE * 0.01, 1.5)
		t.tween_callback(bit.queue_free)
