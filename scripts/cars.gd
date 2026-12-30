class_name Cars
extends Node3D
## The three toy cars in her house, and all that you do to them from outside: get in, push,
## put them back on their wheels, repair them by hand, tow one with another, load them, or
## send one off without you. Driving itself is in car.gd.

const HOMES := {  # layout units, and the way they face
	"city": [Vector3(18.8, 0, 51.5), PI], "race": [Vector3(-26.0, 0, 66.0), -PI / 2.0], "van": [Vector3(77.0, 0, 85.0), 0.0]}
const RUGS := [Rect2(-42, 38.5, 22, 9), Rect2(54, 54, 40, 22)]
const REACH := 0.45  # metres from a handle
const PUSH := 1.5
const ROPE := 2.4
const SCREW := TAU * 3.0  # radians of turning until a wheel is tight
const PROPPED := 0.30  # radians its tail is up
const MOTOR := Vector3(0.0, 0.16, 0.95)
const PAINTS := [Color("d8342c"), Color("1f9e6a"), Color("f2b632"), Color("7a4fd0"), Color("ececf0"), Color("24262e"), Color("f07ab0")]
const LEFT_BEHIND := ["car_wheel", "car_wheel", "car_panel", "car_glass", "shard", "shard"]  # by a car that is gone for good

var game: Node3D
var all: Array[Car] = []
var garage := Garage.new()
var link := {}  # {car, to}
var pushing: Car
var wires := Wires.new()  # of the motor you are lying under
var _p: Player
var _h: Heists
var _line: MeshInstance3D
var _look := 0.0
var _was := [false, false]
var _tied_from: Car
var _trigger := false
var _near_told := ""
var _turn_at := [0.0, 0.0]
var _wired: Car
var _heave := 0.0
var _heaved: Car
var _lift := [0.0, 0.0]
var _wait := 0.0


func setup(g: Node3D) -> void:
	game = g
	_p = g.player
	_h = g.heists
	for kind: String in Car.KINDS:
		var car := Car.create(kind, g)
		all.append(car)
		add_child(car)
	_line = Toon.mesh(null, Toon.mat(Color("e0405a"), 0.004))
	_line.top_level = true
	add_child(_line)
	add_child(wires)
	wires.top_level = true
	wires.visible = false
	wires.joined.connect(_on_wire)
	wires.bitten.connect(_on_bite)
	add_child(garage)
	garage.setup(self)
	_roads(g.kitchen)
	reset()


func one(kind: String) -> Car:
	for c in all:
		if c.kind == kind:
			return c
	return null


func reset() -> void:
	drop_link()
	pushing = null
	_wired = null
	_heaved = null
	wires.visible = false
	for c in all:
		c.empty_out()
		c.drop_jam()
		if c.driven():
			c.vacate()
		c.held = false
		c.freeze = true
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.collision_layer = Layers.WORLD
		c.collision_mask = Layers.WORLD | Layers.FOOT
		c.on = false
		c.lights = false
		c.wiping = false
		c.braking = 0.0
		c.cockpit.brake = 1.0
		c.cockpit.gear = 1
		c.cockpit.turned = 0.0
		c.fixed_glass()
		var home: Array = HOMES[c.kind]
		c.from_dict({"at": Transform3D(Basis(Vector3.UP, home[1]), home[0] * Kitchen.K + Vector3(0, 0.02, 0)), "hangs": _fast(c), "paint": Color(1, 1, 1, 0),
			"seen": home[0] * Kitchen.K, "charge": 1.0, "motor": true, "wires": 3, "bolted": [1.0, 1.0, 1.0, 1.0]})
		c.model.turn_wipers(0.0)
	_wreck(one("race"), [0.0, 1.0, 0.0, 0.4])
	_wreck(one("van"), [1.0, 0.0, 1.0, 1.0])
	garage.reset()


func _fast(c: Car) -> Dictionary:
	var out := {}
	for part: String in c.model.hangs:
		out[part] = 0
	return out


## What the years behind the furniture have done to it.
func _wreck(c: Car, bolted: Array) -> void:
	c.bolted.assign(bolted)
	c.motor = false
	c.wires = 0
	c.charge = 0.25
	c.model.dent(Vector3(0.7, 0.5, -2.1), Vector3(-0.2, 0.1, 1), 0.2, 0.7)
	c.model.dent(Vector3(-0.97, 0.7, 0.3), Vector3(1, 0, 0), 0.14, 0.6)
	c.model.dent(Vector3(0.2, c.model.size().size.y, 0.6), Vector3(0, -1, 0), 0.12, 0.7)
	c.model.hang("bumper", 1)
	c.model.crack("g_wind", Vector2(0.25, 0.02), 0.55)
	c.model.dirty(1.0)
	c.show_state()


func to_dict() -> Dictionary:
	var out := {"garage": garage.to_dict()}
	for c in all:
		out[c.kind] = c.to_dict()
	return out


func from_dict(d: Dictionary) -> void:
	reset()
	for c in all:
		if d.has(c.kind):
			c.from_dict(d[c.kind])
	garage.from_dict(d.get("garage", {}))


## A ruler that leans on a book, and the cables on her floors: they shake you.
func _roads(k: Kitchen) -> void:
	var wood := Toon.room(Toon.Kind.WOOD, Color("f0cf7a"), Color("d8b05a"))
	var ink := Toon.room(Toon.Kind.PAINT, Color("5a4632"))
	# The ramp: up a little, and nothing after it.
	for at: Array in [[Vector3(58.5, 0, 66.0), 5.4, 0.62, 2.0], [Vector3(24.5, 0, 46.0), 4.6, 0.42, 2.1]]:
		var long: float = at[1]
		var high: float = at[2]
		var wide: float = at[3]
		var line: Array[PackedVector3Array] = []
		for x: float in [-wide / 2.0, wide / 2.0]:
			line.append(PackedVector3Array([Vector3(x, 0.02, long / 2.0), Vector3(x, high, -long / 2.0), Vector3(x, high - 0.08, -long / 2.0), Vector3(x, 0.0, long / 2.0 - 0.02)]))
		var ruler := Toon.loft(line, wood)
		k.deco(ruler, at[0])
		var solid := Toon.loft(line, null)
		solid.position = at[0] * Kitchen.K
		solid.scale *= Kitchen.K
		k.shell(solid)
		solid.free()
		for i in 11:
			var t := i / 10.0
			var mark := Toon.box(Vector3(0.5 if i % 5 == 0 else 0.28, 0.012, 0.03), ink)
			mark.rotation.x = atan2(high, long)
			k.deco(mark, at[0] + Vector3(wide / 2.0 - 0.3, lerpf(0.03, high + 0.008, t), long / 2.0 - long * t))
		k.big(at[0] + Vector3(0, 0, -long / 2.0 + 0.25), Vector3(wide + 0.9, high - 0.1, 1.1), Toon.room(Toon.Kind.PAPER, Color("7a4f9e"), Color("8f64b2")))
	# Cables: the lamp's and the television's.
	for c: Array in [[Vector3(44.0, 0, 57.0), Vector3(58.0, 0, 57.6)], [Vector3(-18.0, 0, 54.0), Vector3(-6.0, 0, 56.0)], [Vector3(21.5, 0, 38.5), Vector3(37.0, 0, 39.2)]]:
		var line := PackedVector3Array()
		for i in 9:
			var t := i / 8.0
			line.append(((c[0] as Vector3).lerp(c[1], t) + Vector3(0, 0.04, 0.5 * sin(t * TAU))))
		k.deco(Toon.cord(line, 0.055, Toon.room(Toon.Kind.PAINT, Color("3a3548")), 8), Vector3.ZERO)
		var hard := Toon.cord(line, 0.055, null, 6)
		hard.scale *= Kitchen.K
		k.shell(hard)
		hard.free()


static func soft_at(p: Vector3) -> bool:
	if absf(p.y) > 1.5:
		return false
	var q := Vector2(p.x, p.z) / Kitchen.K
	return RUGS.any(func(r: Rect2) -> bool: return r.has_point(q))


# --- Every moment ---------------------------------------------------------

func tick(dt: float) -> void:
	_wait = maxf(0.0, _wait - dt)
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		for c in all:
			c.model.watch(_p.head())
			c.cockpit.visible = c.model.seen_near
			c.visible = not c.gone and (c.driven() or game.kitchen.shows(c.global_position) or Kitchen.in_hole(c.global_position, 4.0))
			if not c.gone and c.global_position.y < -20.0:
				c.linear_velocity = Vector3.ZERO  # out of the world
				c.global_position = HOMES[c.kind][0] * Kitchen.K + Vector3(0, 0.3, 0)
		_load_up()
	var mine := _p.driving
	for c in all:
		if c == mine and c.place == "front":
			c.cockpit.look_back(true)
		elif c.cockpit.mirror.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			c.cockpit.look_back(false)
		if c.speed() > 0.4 or c == mine and c.throttle > 0.0:
			_doors(c)
	_pull(dt)
	garage.tick(dt)
	if mine != null or not _p.active or _p.held or _p.is_pinned:
		_let_all_go()
		return
	var car := _nearest()
	if car == null:
		_let_all_go()
		return
	_repair(car, dt)
	_grips(car, dt)
	_tie(car)
	_wipe(car, dt)


func _let_all_go() -> void:
	pushing = null
	_heave = 0.0
	if wires.visible and (_wired == null or not _wired.propped or _p.driving != null):
		wires.visible = false
		_wired = null
	_was = [_p.hands[0].gripping, _p.hands[1].gripping]
	_trigger = true


func _nearest() -> Car:
	var best: Car = null
	var far := 7.0
	for c in all:
		if c.gone or c.held:
			continue
		var d := c.global_position.distance_to(_p.global_position)
		if d < far:
			far = d
			best = c
	return best


## Doors between the rooms give way to a car that leans on them.
func _doors(c: Car) -> void:
	var k: Kitchen = game.kitchen
	for door: SwingDoor in [k.door, k.bedroom.door, k.hall.door, k.living.door]:
		var far := door.before(c.global_position)
		if far * Kitchen.K < 5.2 and door.angle < SwingDoor.SHOVED:
			if door.angle == 0.0 and door.nudged <= 0.0:
				_p.sound("door", c.global_position, 0.35)
			door.shove(c.global_position)
		elif far * Kitchen.K < 12.0 and door.angle > 0.0:
			door.nudged = maxf(door.nudged, 1.0)


# --- With your hands ------------------------------------------------------

## What you could squeeze at this car, seen from the car: its handles.
func handles(c: Car) -> Dictionary:
	var y: float = {"race": 0.72, "van": 1.12, "city": 0.84}[c.kind]
	var door: AABB = AABB(CarModel.v(CarModel.facts[c.kind].door_l.lo), Vector3.ZERO).expand(CarModel.v(CarModel.facts[c.kind].door_l.hi))
	var out := {"front": [Vector3(-1.0, y, door.end.z - 0.15), Vector3(1.0, y, door.end.z - 0.15)]}
	if c.kind == "van":
		out.bench = [Vector3(-1.0, y, 0.18)]
		out.bed = [Vector3(1.0, y, 0.18)]
	return out


func _at_handle(c: Car, h: Hand) -> String:
	var here := c.to_local(h.global_position)
	var most := 1.0 if _p.flat else REACH
	var best := ""
	var all_ := handles(c)
	for where: String in all_:
		for at: Vector3 in all_[where]:
			if here.distance_to(at) < most:
				most = here.distance_to(at)
				best = where
	return best


## How far a point is from the body, in metres.
func gap(c: Car, at: Vector3) -> float:
	var q := c.to_local(at)
	var box := c.model.size()
	var out := (q - q.clamp(box.position, box.end)).length()
	return out


func _grips(c: Car, dt: float) -> void:
	var on_it := 0
	var up := 0
	for h in _p.hands:
		var free := h.item == null and h.climbing == null and not wires.holds(h)
		var squeezes := h.gripping and free
		var now: bool = squeezes and not _was[h.index]
		_was[h.index] = h.gripping
		if not free or gap(c, h.global_position) > (0.8 if _p.flat else 0.32):
			_lift[h.index] = h.global_position.y
			continue
		var where := _at_handle(c, h)
		if where != "" and not c.tipped() and not c.propped:
			if _near_told != c.kind + where:
				_near_told = c.kind + where
				h.buzz(0.3, 0.04)
				game.hint({"front": "Squeeze the handle: get in", "bench": "Squeeze the handle: sit in the back", "bed": "Squeeze the handle: lie down in the back"}[where], 2.0)
			if now and c.speed() < 2.0:
				if c.model.crush > 0.3:
					game.hint("There is no room left in there.", 2.0)
					continue
				if _p.prone:
					continue
				c.enter(where)
				return
		if now:
			_lift[h.index] = h.global_position.y
		if squeezes:
			on_it += 1
			if h.global_position.y - _lift[h.index] > 0.22 or _p.flat and Input.is_key_pressed(KEY_E):
				up += 1
	# Lying on its side or its roof: heave, and it comes over. It is only plastic.
	if c.tipped():
		if on_it > 0:
			_heave += dt * (0.5 if on_it == 1 else 1.0)
			if _heave > 0.9:
				_heave = 0.0
				_put_upright(c)
		else:
			_heave = 0.0
		return
	_prop(c, on_it, up)
	pushing = null
	if on_it > 0 and not c.propped:
		var walk := Vector3(_p.velocity.x, 0, _p.velocity.z)
		var ahead := -c.global_basis.z
		var by := walk.dot(ahead)
		if absf(by) > 0.2:
			pushing = c
			c.wake()
			c.cockpit.brake = 0.0
			var most := PUSH * (1.0 if c.missing() == 0 else 0.5) * (0.7 if on_it == 1 else 1.0)
			var want := clampf(by * 1.2, -most, most)
			var v := c.linear_velocity
			c.linear_velocity = v + ahead * clampf(want - v.dot(ahead), -9.0 * dt, 9.0 * dt) * 2.0
			_p.health.use_stamina(4.0 * dt)


func _put_upright(c: Car) -> void:
	c.wake()
	var at := c.global_position
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.global_transform = Transform3D(Basis(Vector3.UP, c.yaw()), Vector3(at.x, at.y + 0.35, at.z))
	c.say_sound("car_bump", at, 0.0, 0.9)
	_p.sound("car bump", at, 0.35)
	_p.health.use_stamina(18.0)


## Both hands under its tail: it goes up, and a splinter holds it there. Again, and it comes down.
func _prop(c: Car, on_it: int, up: int) -> void:
	if c.kind == "city" and c.motor and c.wires >= 3 and not c.propped or _wait > 0.0 or c.speed() > 0.3:
		return
	if c.motor and c.wires >= 3 and not c.propped:
		return
	var at_tail := func(h: Hand) -> bool: return h.gripping and h.item == null and c.to_local(h.global_position).z > c.model.size().end.z - 0.6
	if c.propped:
		if on_it >= 2 and _p.hands.all(at_tail) and not _p.prone:
			_wait = 2.0
			prop(c, false)
		return
	if on_it < 2 or not _p.hands.all(at_tail):
		return
	if up < 2:
		if _near_told != "lift":
			_near_told = "lift"
			game.hint("Both hands under its tail, and lift.", 3.0)
		return
	_wait = 2.0
	prop(c, true)


func prop(c: Car, yes: bool) -> void:
	c.propped = yes
	c.freeze = true
	var way := Basis(Vector3.UP, c.yaw())
	var front := CarModel.v(CarModel.facts[c.kind].wheels[0]) * Vector3(0, 0, 1)
	var foot := c.global_transform * front
	foot.y = c.global_position.y if yes else foot.y
	var turned := way * Basis(Vector3.RIGHT, -PROPPED) if yes else way
	c.global_transform = Transform3D(turned, foot - turned * front + (Vector3.ZERO if yes else Vector3(0, 0.05, 0)))
	c.say_sound("plug", foot, 0.0, 0.7)
	_show_prop(c)
	if yes:
		game.hint("It stays up. Lie down and crawl under it.\nB lies down.", 5.0)
	else:
		c.wake()


func _show_prop(c: Car) -> void:
	var stick: Node3D = c.get_node_or_null("Prop")
	if stick == null:
		stick = Node3D.new()
		stick.name = "Prop"
		var m := Toon.cylinder(0.035, 1.0, Toon.mat(Color("e2c48e"), 0.006), 0.03)
		stick.add_child(m)
		c.add_child(stick)
		stick.top_level = true
	stick.visible = c.propped
	if c.propped:
		var top := c.to_global(Vector3(0.72, 0.18, 2.0))
		stick.global_transform = Transform3D(Basis.from_scale(Vector3(1, maxf(0.2, top.y), 1)), Vector3(top.x, top.y / 2.0, top.z))


# --- Repair ---------------------------------------------------------------

func hub(c: Car, i: int) -> Vector3:
	var p := c.model.wheels[i].position
	return c.to_global(p + Vector3(signf(p.x) * 0.12, 0, 0))


func _repair(c: Car, dt: float) -> void:
	for h in _p.hands:
		if h.item == null:
			_screw(c, h, dt)
			continue
		var at := h.global_position
		match h.item.kind:
			"car_wheel":
				for i in 4:
					if c.bolted[i] <= 0.0 and hub(c, i).distance_to(at) < 0.55:
						_use_up(h)
						c.bolted[i] = 0.12
						c.show_state()
						c.say_sound("plug", at, 0.0, 0.8)
						game.hint("It is on, but loose.\nSqueeze it and turn, like a big screw.", 4.0)
						return
			"car_motor":
				if c.motor:
					continue
				if c.to_global(MOTOR).distance_to(at) < 0.6 and c.propped:
					_use_up(h)
					c.motor = true
					c.wires = 0
					c.say_sound("plug", at, 0.0, 0.6)
					game.hint("It sits. Now its three wires:\neach end to its own colour.", 5.0)
				elif not c.propped and gap(c, at) < 0.4:
					_say("motor", "The motor goes underneath.\nPut it down and lift the car's tail with both hands.")
			"car_panel":
				if gap(c, at) < 0.22:
					_beat_out(c, h)
			"car_glass":
				var f: Dictionary = CarModel.facts[c.kind].g_wind
				if c.to_global(CarModel.v(f.mid)).distance_to(at) < 0.75 and c.model.crush < 0.3:
					_use_up(h)
					c.fixed_glass()
					c.say_sound("glass_tap", at, 0.0)
					game.hint("Clear again.", 2.0)
			"car_paint":
				if gap(c, at) < 0.6 and (h.trigger() > 0.6 or _p.flat and Input.is_key_pressed(KEY_T)) and _wait <= 0.0:
					_wait = 1.2
					var next: Color = PAINTS[(h.item.look + h.item.uses) % PAINTS.size()]
					c.model.paint = Color(next, 0.86)
					c.model.dirty(0.0)
					c.model.show_all()
					c.say_sound("spray", at, 0.0)
					h.item.uses -= 1
					if h.item.uses <= 0:
						_use_up(h)
			"car_boost", "car_quiet", "car_glow":
				if gap(c, at) < 0.3 and not c.extras.get(h.item.kind.trim_prefix("car_"), false):
					c.extras[h.item.kind.trim_prefix("car_")] = true
					_use_up(h)
					c.show_state()
					c.say_sound("plug", at, 0.0, 1.0)
					game.hint({"boost": "There is a red button on the dashboard now.", "quiet": "Felt on its tyres. She hears much less of it.", "glow": "It glows underneath as soon as the key is turned."}[c.extras.keys()[-1]], 4.0)
	_lay_wires(c, dt)


func _use_up(h: Hand) -> void:
	var i := h.item
	h.buzz(0.7, 0.12)
	h.lose_item()
	_was[h.index] = true  # and that hand has to open before it takes hold of the car
	i.holder = null
	i.queue_free()


func _say(key: String, text: String) -> void:
	if _near_told != key:
		_near_told = key
		game.hint(text, 4.0)


## A fresh panel: first what is flat comes up, then the dents go, and what hung is fast again.
func _beat_out(c: Car, h: Hand) -> void:
	if c.model.crush <= 0.0 and c.model.dents.is_empty() and not c.model.hangs.values().any(func(n: int) -> bool: return n > 0):
		_say("panel", "There is nothing to mend on it.")
		return
	var at := h.global_position
	_use_up(h)
	if c.model.crush > 0.0:
		c.model.flatten(0.0)
	else:
		c.model.dents.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
		c.model.dents.resize(maxi(0, c.model.dents.size() - 4))
	for part: String in c.model.hangs:
		c.model.hang(part, 0)
	for part: String in c.model.parts:
		c.model.parts[part].position = c.model.parts[part].get_meta("home")
	for i in 4:
		c.model.wheels[i].rotation.z = 0.0
		c.model.wheels[i].scale = Vector3.ONE
	for w in c.model._wipers:
		w.visible = true
	c.model.dirty(0.0)
	c.show_state()
	c.say_sound("car_bump", at, 0.0, 1.2)
	_p.sound("repair", at, 0.3)
	game.hint("Bang, bang. " + ("Good as new." if c.model.dents.is_empty() else "Better. One more panel, and nobody sees it."), 3.0)


## Round and round, with your hand on the wheel.
func _screw(c: Car, h: Hand, dt: float) -> void:
	if not h.gripping:
		_turn_at[h.index] = INF
		return
	for i in 4:
		if c.bolted[i] <= 0.0 or c.bolted[i] >= 1.0:
			continue
		var at := h.global_position
		if hub(c, i).distance_to(at) > (0.9 if _p.flat else 0.5):
			continue
		var q := c.to_local(at) - c.model.wheels[i].position
		var angle := atan2(q.y, q.z)
		var by := 0.0 if _turn_at[h.index] == INF else absf(angle_difference(_turn_at[h.index], angle))
		if _p.flat:
			by = 5.0 * dt
		_turn_at[h.index] = angle
		var before := c.bolted[i]
		c.bolted[i] = minf(1.0, c.bolted[i] + minf(by, 0.6) / SCREW * 0.88)
		c.model.spins[i].rotation.x -= by
		if int(before * 16.0) != int(c.bolted[i] * 16.0):
			c.click(at, 0.6)
			h.buzz(0.35, 0.04)
		if c.bolted[i] >= 1.0:
			h.buzz(0.9, 0.2)
			c.say_sound("plug", at, 0.0, 0.9)
			game.hint("Tight." + ("" if c.missing() == 0 else " %d to go." % c.missing()), 2.5)
			c.show_state()
		return


func _lay_wires(c: Car, dt: float) -> void:
	var wanted := c.motor and c.wires < 3 and c.propped
	if not wanted:
		if wires.visible:
			wires.visible = false
			_wired = null
		return
	if _wired != c:
		_wired = c
		wires.visible = true
		wires.global_transform = c.global_transform * Transform3D(Basis(Vector3.RIGHT, PROPPED), MOTOR)
		var from := []
		var hangs := []
		var to := []
		for i in 3:
			var x := -0.16 + 0.16 * i
			from.append(Vector3(x, 0.02, 0.08))
			hangs.append(Vector3(x * 1.2, -0.18, 0.16))
			# Not in the same order, or it would be no work at all.
			to.append(Vector3([0.16, -0.16, 0.0][i], -0.02, -0.34))
		wires.setup(from, hangs, to, c.wires)
	wires.tick(dt, _p.hands, _p.flat)


func _on_wire(_i: int) -> void:
	if _wired == null:
		return
	_wired.wires = wires.count()
	game.sfx.play("plug", wires.global_position, -2.0, 1.3)
	if _wired.wires >= 3:
		game.hint("Connected! Get out from under it,\nthen let its tail down with both hands.", 5.0)


func _on_bite(h: Hand) -> void:
	game.sfx.play("spark", h.global_position, -2.0)
	h.buzz(1.0, 0.3)
	_p.health.damage(BodyHealth.Part.L_ARM + h.index, 6.0, "a wire")
	_p.sound("shock", h.global_position, 0.3)
	game.hint("ZAPP! The wrong one.", 2.0)


## Your sleeve on the windscreen. Spit goes easily, the other thing doesn't.
func _wipe(c: Car, _dt: float) -> void:
	if c.model.goo <= 0.0:
		return
	var at := c.to_global(CarModel.v(CarModel.facts[c.kind].g_wind.mid))
	for h in _p.hands:
		if h.global_position.distance_to(at) < 0.8 and h.velocity.length() > 0.5:
			c.model.goo = maxf(0.0, c.model.goo - minf(h.velocity.length(), 2.0) * lerpf(0.006, 0.0012, c.model.snot))
			c.model.show_goo()


# --- Loading --------------------------------------------------------------

func _load_up() -> void:
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.holder != null or i.stowed or i.freeze or i.is_queued_for_deletion() or i.kind == "tiny":
			continue
		for c in all:
			if c.gone or c.held or c.global_position.distance_squared_to(i.global_position) > 16.0:
				continue
			if c.on and c.cockpit.gear == 2 and c.jammed == null and not c.driven() and c.to_local(i.global_position).distance_to(c.cockpit.spots.pedal) < 0.45:
				_jam(c, i)
				break
			if c.cargo.size() < int(Car.KINDS[c.kind].room) and c.inside(i.global_position) and (i.linear_velocity - c.linear_velocity).length() < 1.5 and maxf(i._size.x, i._size.z) < 1.5:
				c.load_up(i)
				break


## It drives off with nobody in it.
func _jam(c: Car, i: Item) -> void:
	c.jammed = i
	i.freeze = true
	c.cockpit.brake = 0.0
	c.wake()
	c.say_sound("engine_start", c.global_position, 0.0, 1.0)
	game.hint("Off it goes. She will look there first.", 3.0)


# --- Towing ---------------------------------------------------------------

func hook(c: Car, tail: bool) -> Vector3:
	var b := c.model.size()
	return c.to_global(Vector3(0, 0.38, b.end.z - 0.02 if tail else b.position.z + 0.12))


func drop_link() -> void:
	if not link.is_empty() and link.to is Item and is_instance_valid(link.to):
		(link.to as Item).sleeping = false
	link = {}
	_tied_from = null
	if _line != null:
		_line.visible = false


func _tie(c: Car) -> void:
	var by: Hand = null
	for h in _p.hands:
		if h.item != null and h.item.kind == "thread":
			by = h
	var down := by != null and (by.trigger() > 0.6 or _p.flat and Input.is_key_pressed(KEY_T))
	var now := down and not _trigger
	_trigger = down
	if by == null:
		if _tied_from != null and link.is_empty():
			_tied_from = null
			_line.visible = false
		return
	var at := by.global_position
	var most := 1.0 if _p.flat else 0.5
	var tail := hook(c, true).distance_to(at) < most
	var nose := hook(c, false).distance_to(at) < most
	if _tied_from == null:
		if tail and link.is_empty():
			_say("tow", "Trigger: tie the thread to its tail,\nthen to whatever it should pull.")
			if now:
				_tied_from = c
				_tied(by)
		elif now and not link.is_empty() and (tail or nose):
			_tied(by)
			game.hint("Untied.", 1.5)
			drop_link()
		return
	if hook(_tied_from, true).distance_to(at) > 9.0:
		_tied_from = null
		_line.visible = false
		return
	_draw_line(hook(_tied_from, true), at)
	if not now:
		return
	for other in all:
		if other != _tied_from and not other.gone and minf(hook(other, true).distance_to(at), hook(other, false).distance_to(at)) < most:
			link = {"car": _tied_from, "to": other}
	if link.is_empty():
		for i: Item in get_tree().get_nodes_in_group("items"):
			if Tow.SPEED.has(i.kind) and i.gap_to(at) < most and not i.is_queued_for_deletion() and i.holder == null:
				link = {"car": _tied_from, "to": i}
				if _h.loose.has(i.kind):
					_h.loose[i.kind] = true
				i.freeze = false
				i.touched = true
	if not link.is_empty():
		_tied(by)
		_tied_from = null
		game.hint("Tied. Drive off slowly.\nThe trigger at a hook unties it.", 4.0)


func _tied(h: Hand) -> void:
	h.buzz(0.7, 0.1)
	game.sfx.play("cloth", h.global_position, -6.0, 1.3)


func _draw_line(a: Vector3, b: Vector3) -> void:
	_line.visible = true
	var slack := maxf(0.0, ROPE - a.distance_to(b))
	var points := PackedVector3Array()
	for i in 7:
		var t := i / 6.0
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * slack * 0.4, 0)
		p.y = maxf(p.y, 0.03)
		points.append(p)
	_line.mesh = Carry.tube(points, 0.018)


func _pull(_dt: float) -> void:
	if link.is_empty():
		return
	var to: Variant = link.to
	var car: Car = link.car
	if not is_instance_valid(to) or car.gone or car.held or to is Car and (to.gone or to.held) or to is Item and to.is_queued_for_deletion():
		drop_link()
		return
	var body: RigidBody3D = to
	var a := hook(car, true)
	var b := hook(to, hook(to, true).distance_to(a) < hook(to, false).distance_to(a)) if to is Car else body.global_position
	_draw_line(a, b)
	var way := a - b
	var far := way.length()
	if far > ROPE * 3.5:
		game.hint("The thread has slipped off.", 2.5)
		drop_link()
		return
	if far < ROPE:
		return
	way /= far
	car.wake()
	if to is Car:
		(to as Car).wake()
		(to as Car).cockpit.brake = 0.0
	body.sleeping = false
	var closing := (car.linear_velocity - body.linear_velocity).dot(way)
	var pull := clampf((far - ROPE) * 45.0 + closing * 9.0, 0.0, 30.0) * body.mass
	body.apply_force(way * pull, (b - body.global_position) if to is Car else Vector3.ZERO)
	car.apply_force(-way * minf(pull, body.mass * 7.0), a - car.global_position)
	if to is Item:
		body.linear_velocity = body.linear_velocity.limit_length(9.0)


# --- Gone -----------------------------------------------------------------

## Her foot has been on it once too often. What is left of it helps the others.
func scrap(c: Car) -> void:
	c.gone = true
	c.empty_out()
	if c.driven():
		c.vacate()
	if not link.is_empty() and (link.car == c or link.to is Car and link.to == c):
		drop_link()
	c.visible = false
	c.freeze = true
	c.collision_layer = 0
	c.collision_mask = 0
	var luck := RandomNumberGenerator.new()
	luck.randomize()
	for kind: String in LEFT_BEHIND + (["car_motor"] if c.motor else []):
		var i: Item = game._add_item(kind, c.global_position + Vector3(luck.randf_range(-1.4, 1.4), 0.6, luck.randf_range(-1.8, 1.8)))
		i.rotation = Vector3(0, luck.randf() * TAU, 0)
	game.hint("That was the %s.\nNobody puts this together again." % c.title(), 6.0)
