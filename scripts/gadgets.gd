class_name Gadgets
extends Node3D
## What the printer makes for getting about: the hook that pulls you up on a thread, the
## parachute on your back and the gloves with suction cups. A child of Player.

const TILT := 0.35  # radians the barrel points above your fingers, as a fist holds it
const NEAR := 1.3  # metres from the hook at which you have arrived
const STUCK := 0.8  # seconds without getting closer until it lets go
const FRAYS := 3  # shots left when the thread starts to look bad
const OPENS := 6.5  # metres a second of falling
const SINKS := 2.4
const STEER := 3.2
const CLEAR := 4.0  # metres of air it needs below you
const CHUTES := 8  # landings until it is in shreds
const HOLDS := 9.0  # seconds that the cups of one glove hold on
const PUT_ON := 0.5  # seconds at your back
## How far the thread goes, and how high above the hook an edge may be to get you over it.
static var REACH: float:
	get: return 21.0 * Kitchen.K
static var OVER: float:
	get: return 1.2 * Kitchen.K
static var PULL: float:  # metres a second
	get: return clampf(3.2 * Kitchen.K, 6.0, 12.0)

var gloves := false
var chute := 0  # landings it still has in it
var open := 0.0  # of the parachute
var pulled := [false, false]  # triggers, for tests, which have no controller
var hook := {}  # while it holds: at, normal, hand, best, since, snaps
var _p: Player
var _down := [false, false]
var _cups := [0.0, 0.0]  # how long each has held
var _spent := [false, false]  # let the trigger go before it sucks again
var _wearing := 0.0
var _thread: MeshInstance3D
var _dot: MeshInstance3D
var _claw: Node3D
var _pack: Node3D
var _canopy := Node3D.new()
var _pads: Array[Node3D] = []
var _good := _light("6dff9a")
var _far := _light("ffd166")
var _none := _light("ff5470")


func setup(p: Player) -> void:
	_p = p
	top_level = true
	_thread = Toon.cylinder(0.012, 1.0, Toon.mat(Color("e0405a"), 0.004))
	_dot = Toon.ball(1.0, _good)
	_claw = claw()
	_pack = pack()
	_build_canopy()
	for n: Node3D in [_thread, _dot, _claw, _pack, _canopy]:
		add_child(n)
		n.visible = false
	for h in p.hands:
		var pad := cups()
		pad.position = Vector3(0, -0.03, -0.02)
		pad.visible = false
		h.model.add_child(pad)
		_pads.append(pad)


func reset() -> void:
	gloves = false
	chute = 0
	loose()


## Whatever held you holds you no more.
func loose() -> void:
	hook = {}
	open = 0.0
	_cups = [0.0, 0.0]
	_wearing = 0.0


func to_dict() -> Dictionary:
	return {"gloves": gloves, "chute": chute}


func from_dict(d: Dictionary) -> void:
	gloves = d.get("gloves", false)
	chute = d.get("chute", 0)


## How much easier she sees you: a sheet of bright plastic over your head.
func bright() -> float:
	return 1.0 + open


func _trigger(h: Hand) -> bool:
	if pulled[h.index]:
		return true
	if _p.flat:
		return Input.is_key_pressed(KEY_F)
	return h.get_float("trigger") > 0.55


# --- Every tick -----------------------------------------------------------

func tick(dt: float) -> void:
	_put_on(dt)
	for h in _p.hands:
		var on := _trigger(h)
		var gun := h.item if h.item != null and h.item.kind == "grapple" else null
		if gun != null and on and not _down[h.index] and hook.is_empty():
			_fire(h, gun)
		elif not hook.is_empty() and hook.hand == h.index and (gun == null or not on):
			hook = {}
		if not on:
			_spent[h.index] = false
			_cups[h.index] = 0.0
		_down[h.index] = on
	_wear_out(dt)


## Gloves go from one hand to the other, the parachute goes on your back.
func _put_on(dt: float) -> void:
	var back := false
	for h in _p.hands:
		if h.item == null:
			continue
		var key := _p.flat and Input.is_key_pressed(KEY_E)
		var other := _p.hands[1 - h.index]
		match h.item.kind:
			"gloves":
				if other.item == null and (key or not _p.flat and h.item.global_position.distance_to(other.global_position) < 0.16):
					h.drop(Vector3.ZERO).queue_free()
					gloves = true
					_p.sfx.play("squelch", h.global_position, -8.0, 1.5)
					_p.hinted.emit("Suction gloves! Touch a wall and hold %s.\nEach hand holds for a few seconds." % ("F and a mouse button" if _p.flat else "the trigger"))
			"parachute":
				if key or not _p.flat and h.item.global_position.distance_to(_shoulders()) < 0.36:
					back = true
					_wearing += dt
					if _wearing > PUT_ON:
						_wearing = 0.0
						h.drop(Vector3.ZERO).queue_free()
						chute = CHUTES
						_p.sfx.play("cloth", _p.head(), -6.0, 1.3)
						_p.hinted.emit("It sits on your back,\nand opens by itself when you fall.")
						return
			"grapple":
				if h.item.uses < Item.KINDS.grapple.uses and other.item != null and other.item.kind == "thread" \
						and (key or not _p.flat and h.item.global_position.distance_to(other.item.global_position) < 0.25):
					other.drop(Vector3.ZERO).queue_free()
					h.item.uses = Item.KINDS.grapple.uses
					_p.sfx.play("joint", h.global_position, -4.0, 1.3)
					_p.hinted.emit("Fresh thread on the hook.")
	if not back:
		_wearing = 0.0


func _shoulders() -> Vector3:
	return _p.head() - Vector3(0, 0.3, 0) - _p.front() * 0.2


# --- The hook -------------------------------------------------------------

## Where the barrel points: -Z along it, +Y up.
static func aim(h: Hand) -> Basis:
	var way := -h.global_basis.z
	var up := h.global_basis.y
	if h.tracker != "":
		var f := h.fingers()
		way = f.x.rotated(f.x.cross(f.y).normalized(), TILT)
		up = f.y
	return Basis.looking_at(way, up)


func _look_along(h: Hand) -> Dictionary:
	var from := h.global_position
	var way := -aim(h).z
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * REACH, _p.ground_layer | Layers.CLIMB | Layers.FOOT)
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _fire(h: Hand, gun: Item) -> void:
	h.buzz(0.7, 0.08)
	_p.sfx.play("pop", h.global_position, 0.0, 0.7)
	if gun.uses <= 0:
		_p.hinted.emit("No thread left on it.\nHold a thread against it.")
		return
	_p.noise.emit(_p.global_position, 0.2)
	var hit := _look_along(h)
	if hit.is_empty():
		_p.hinted.emit("Too far.")
		return
	if (hit.collider as CollisionObject3D).collision_layer & Layers.FOOT:
		_p.noise.emit(_p.global_position, 0.7)
		_p.hinted.emit("It pricked HER. Run!")
		return
	gun.uses -= 1
	_p.sfx.play("joint", hit.position, -4.0, 1.2)
	for other in _p.hands:
		other.let_go()
	if _p.rest.on:
		_p.rest.leave()
	var far := h.global_position.distance_to(hit.position)
	hook = {at = hit.position, normal = hit.normal, hand = h.index, best = far, since = 0.0,
		snaps = far * 0.5 if gun.uses == 0 else -1.0, shown = 0.0}
	if gun.uses == 0:
		_p.hinted.emit("The thread is about to snap!")
	elif gun.uses <= FRAYS:
		_p.hinted.emit("The thread is fraying. %d more." % gun.uses)


## Pulls you along. True while it does.
func reel(dt: float) -> bool:
	if hook.is_empty():
		return false
	hook.shown = minf(1.0, hook.shown + dt * 6.0)
	if hook.shown < 1.0:
		return false  # still on its way
	if _p.hands.any(func(h: Hand) -> bool: return h.climbing != null):
		hook = {}  # you took hold of something on the way
		return false
	var h := _p.hands[hook.hand]
	var to: Vector3 = hook.at - h.global_position
	var far := to.length()
	if hook.snaps > 0.0 and far < hook.snaps:
		hook = {}
		_p.sfx.play("slap", h.global_position, 2.0, 1.8)
		h.buzz(1.0, 0.3)
		_p.hinted.emit("SNAP.")
		return false
	if far < hook.best - 0.15:
		hook.best = far
		hook.since = 0.0
	hook.since += dt
	if far < NEAR or hook.since > STUCK and far < OVER:
		if _onto():
			hook = {}
			return true
	if far > NEAR and hook.since > STUCK:
		hook = {}
		_p.sfx.play("joint", h.global_position, 0.0, 0.8)
		_p.hinted.emit("The hook came loose.")
		return false
	_p.collision_mask &= ~Layers.LEDGE
	# Slower at the end, and then you hang there.
	_p.velocity = to.normalized() * minf(PULL, maxf(0.0, far - 0.35) * 5.0)
	if far < NEAR:
		_p.health.use_stamina(1.6 * dt)
		if _p.health.stamina <= 0.0:
			hook = {}
	else:
		h.buzz(0.15, 0.03)
	_p.move_and_slide()
	_p._fall_speed = 0.0
	return true


## The top of what the hook sits in, if it is close enough above it, or INF.
func edge(at: Vector3, normal: Vector3) -> Vector3:
	var into := -(normal * Vector3(1, 0, 1)).normalized()
	var space := get_world_3d().direct_space_state
	if normal.y > 0.7:
		return at
	if normal.y < -0.5:
		return Vector3.INF
	# As high as you can go in front of it before something is in the way.
	var before := at + normal * 0.25
	var ceiling := space.intersect_ray(PhysicsRayQueryParameters3D.create(before, before + Vector3(0, OVER + 0.9, 0), _p.ground_layer))
	var high := OVER if ceiling.is_empty() else minf(OVER, ceiling.position.y - at.y - 0.9)
	if high < 0.0:
		return Vector3.INF
	for deep: float in [0.45, 0.8, 1.3, 2.0]:
		var from := at + into * deep + Vector3(0, OVER, 0)
		var ray := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, OVER + 0.2, 0), _p.ground_layer)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y <= 0.7 or hit.position.y > at.y + high:
			continue
		# Nothing between you and it, such as a wall you'd go through.
		var over := Vector3(before.x, hit.position.y + 0.3, before.z)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(over, hit.position + Vector3(0, 0.3, 0), _p.ground_layer)).is_empty():
			return hit.position
	return Vector3.INF


func _onto() -> bool:
	var top := edge(hook.at, hook.normal)
	if top == Vector3.INF:
		return false
	var was_low := _p.prone
	if not _p._hop(top + Vector3(0, 0.05, 0)):
		return false
	if was_low and _p.health.locomotion() != BodyHealth.Move.CRAWL:
		_p._set_prone(false, _p.prone_dir)
	return true


# --- The parachute --------------------------------------------------------

## Your speed up or down, once the parachute has had its say.
func brake(down: float, dt: float) -> float:
	if _p.is_on_floor():
		_fold()
		return down
	if open <= 0.0:
		if chute <= 0 or down > -OPENS or _p.held or not _clear():
			return down
		_p.sfx.play("cloth", _p.head(), 4.0, 0.8)
		for h in _p.hands:
			h.buzz(0.8, 0.2)
	open = minf(1.0, open + dt * 5.0)
	var stick := _p._stick()
	var f := _p.facing()
	var way := (f * stick.y + f.cross(Vector3.UP) * stick.x) * STEER + _p.push
	_p.velocity.x = move_toward(_p.velocity.x, way.x, 9.0 * dt)
	_p.velocity.z = move_toward(_p.velocity.z, way.z, 9.0 * dt)
	return minf(down + 45.0 * dt, -SINKS) if down < -SINKS else down


func _fold() -> void:
	if open <= 0.0:
		return
	open = 0.0
	chute -= 1
	_p.sfx.play("rustle", _p.global_position, -6.0, 0.8)
	if chute == 0:
		_p.hinted.emit("Your parachute is in shreds.")
	elif chute <= 2:
		_p.hinted.emit("It has holes. %d more landing%s." % [chute, "" if chute == 1 else "s"])


func _clear() -> bool:
	var from := _p.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, CLEAR, 0), _p.ground_layer)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# --- The gloves -----------------------------------------------------------

## This hand sucks itself to whatever it touches.
func sucks(h: Hand) -> bool:
	if not gloves or h.item != null or _spent[h.index] or not _trigger(h) or not _p.health.can_grip(h.index):
		return false
	if h.climbing != null:
		return true
	# The left trigger makes you run, too.
	if h.index == 0 and not _p.flat and _p.is_on_floor() and _p._stick() != Vector2.ZERO:
		return false
	return not _p._touching(h.global_position, 0.2, _p.ground_layer, 1).is_empty()


func _wear_out(dt: float) -> void:
	for h in _p.hands:
		if h.climbing == null or not sucks(h) or h.climbing.collision_layer & Layers.CLIMB:
			continue
		_cups[h.index] += dt
		if _cups[h.index] > HOLDS - 2.0:
			h.buzz(0.5, 0.03)
		if _cups[h.index] > HOLDS:
			_spent[h.index] = true
			_cups[h.index] = 0.0
			_p.sfx.play("pop", h.global_position, 0.0, 0.6)


# --- Looks ----------------------------------------------------------------

func _process(_dt: float) -> void:
	if _p == null:
		return
	var gun: Hand = null
	for h in _p.hands:
		var pad := _pads[h.index]
		pad.visible = gloves
		if gloves and _p.own != null:
			# On the palm of the hand you see.
			var b := h.model.global_basis.orthonormalized()
			pad.global_transform = Transform3D(b, _p.own.rig.joint(OwnBody.SIDES[h.index] + "Hand") - b.z * 0.085 - b.y * 0.028)
		if h.item != null and h.item.kind == "grapple" and not h.item.stowed:
			gun = h
	var out := not hook.is_empty()
	_thread.visible = out
	_claw.visible = out
	if out:
		var from := _p.hands[hook.hand].global_position
		var to: Vector3 = from.lerp(hook.at, hook.shown)
		var along := to - from
		if along.length() > 0.05:
			var up := along.normalized()
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
			_thread.global_transform = Transform3D(Basis(side, up * along.length(), side.cross(up)), (from + to) / 2.0)
			_claw.global_transform = Transform3D(Basis.looking_at(along, side), to)
	_dot.visible = gun != null and not out and _p.active and gun.item.uses > 0
	if _dot.visible:
		var hit := _look_along(gun)
		var at: Vector3 = hit.position if not hit.is_empty() else gun.global_position - aim(gun).z * 12.0
		var foot: bool = not hit.is_empty() and (hit.collider as CollisionObject3D).collision_layer & Layers.FOOT
		_dot.material_override = _none if hit.is_empty() or foot else (_good if edge(hit.position, hit.normal) != Vector3.INF else _far)
		_dot.global_position = at
		_dot.scale = Vector3.ONE * clampf(at.distance_to(_p.head()) * 0.008, 0.012, 0.6)
	_pack.visible = chute > 0 and open <= 0.0 and not _p.prone
	if _pack.visible:
		_pack.global_transform = Transform3D(Basis.looking_at(_p.front()), _shoulders() - _p.front() * 0.06 - Vector3(0, 0.36 if _p.carry.has_bag else 0.06, 0))
	_canopy.visible = open > 0.0
	if _canopy.visible:
		_canopy.global_transform = Transform3D(Basis.looking_at(_p.front()).scaled(Vector3(open, 0.4 + 0.6 * open, open)), _shoulders())


static func _light(color: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color)
	return m


## Three barbs that spread from the tip, which is at -Z.
static func claw() -> Node3D:
	var out := Node3D.new()
	var steel := Toon.mat(Color("c9d3e0"), 0.005)
	var shaft := Toon.cylinder(0.014, 0.14, steel)
	shaft.rotation.x = PI / 2.0
	out.add_child(shaft)
	for i in 3:
		var turn := Basis(Vector3.BACK, TAU * i / 3.0)
		var barb := PackedVector3Array()
		for p: Vector3 in [Vector3(0, 0, -0.07), Vector3(0, 0.04, -0.075), Vector3(0, 0.07, -0.045), Vector3(0, 0.08, 0.0)]:
			barb.append(turn * p)
		out.add_child(Toon.mesh(Carry.tube(barb, 0.011), steel))
	return out


## A spool of thread with a handle and a barrel, as the printer makes it: one piece, one colour.
static func gun() -> MeshInstance3D:
	var mint := Toon.mat(Color("6fd0c0"), 0.007)
	var out := Toon.box(Vector3(0.05, 0.07, 0.2), mint)
	var add := func(part: Node3D, at: Vector3, turn := Vector3.ZERO) -> void:
		part.position = at
		part.rotation = turn
		out.add_child(part)
	add.call(Toon.box(Vector3(0.04, 0.14, 0.05), mint), Vector3(0, -0.08, 0.05), Vector3(0.25, 0, 0))
	add.call(Toon.cylinder(0.024, 0.14, mint), Vector3(0, 0.01, -0.15), Vector3(PI / 2.0, 0, 0))
	for x: float in [-0.045, 0.045]:
		add.call(Toon.cylinder(0.07, 0.014, mint), Vector3(x, 0.05, 0.03), Vector3(0, 0, PI / 2.0))
	add.call(Toon.cylinder(0.052, 0.08, Toon.mat(Color("e0405a"))), Vector3(0, 0.05, 0.03), Vector3(0, 0, PI / 2.0))
	add.call(claw(), Vector3(0, 0.01, -0.24))
	return out


static func cups() -> Node3D:
	var out := Node3D.new()
	var rubber := Toon.mat(Color("ff8a5c"), 0.004)
	for p: Vector3 in [Vector3(0, 0, 0.025), Vector3(-0.025, 0, -0.02), Vector3(0.025, 0, -0.02), Vector3(0, 0, -0.06)]:
		var cup := Toon.cylinder(0.022, 0.016, rubber, 0.01)
		cup.position = p
		out.add_child(cup)
	return out


static func pack() -> MeshInstance3D:
	var out := Toon.box(Vector3(0.25, 0.3, 0.1), Toon.mat(Color("ff8a5c"), 0.01))
	for x: float in [-0.08, 0.08]:
		var strap := Toon.box(Vector3(0.03, 0.32, 0.11), Toon.mat(Color("3a2d38")))
		strap.position.x = x
		out.add_child(strap)
	return out


## Eight panels of a shopping bag, and a line from every second seam.
func _build_canopy() -> void:
	const AROUND := 16
	const RINGS := 5
	const WIDE := 1.5
	const HIGH := 2.3  # of its rim above your shoulders
	var tools := [SurfaceTool.new(), SurfaceTool.new()]
	for st: SurfaceTool in tools:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(ring: int, n: int) -> Vector3:
		var up := PI / 2.0 * ring / RINGS
		var out := WIDE * cos(up) * (1.0 - 0.05 * (n % 2) * (1.0 - ring / float(RINGS)))
		return Vector3(cos(TAU * n / AROUND) * out, HIGH + 0.75 * sin(up), sin(TAU * n / AROUND) * out)
	for ring in RINGS:
		for n in AROUND:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				tools[n / 2 % 2].add_vertex(point.call(ring + c.x, n + c.y))
	for i in 2:
		tools[i].generate_normals()
		var paper := StandardMaterial3D.new()
		paper.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		paper.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		paper.cull_mode = BaseMaterial3D.CULL_DISABLED
		paper.albedo_color = [Color("ff8a5c"), Color("fff3dc")][i]
		_canopy.add_child(Toon.mesh(tools[i].commit(), paper))
	var thread := Toon.mat(Color("e0405a"))
	for n in range(0, AROUND, 2):
		_canopy.add_child(Toon.mesh(Carry.tube(PackedVector3Array([point.call(0, n), Vector3(0.12 * signf(cos(TAU * n / AROUND) + 0.01), 0.05, 0)]), 0.006), thread))
