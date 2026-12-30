class_name Car
extends RigidBody3D
## A toy car you can drive. It stands on four springs, its tyres hold only so much, and what
## it hits leaves a mark on it and on you. How it looks is in car_model.gd, what your hands
## find inside in cockpit.gd, and what you do to it from outside in cars.gd.

signal crashed(at: Vector3, hard: float)

## `fast` in metres a second, `pull` how quickly it gets there, `loud` what she hears at full
## speed, `eats` battery in a second at full throttle.
const KINDS := {
	"race": {name = "race car", fast = 46.0, back = 0.0, pull = 16.0, grip = 2.1, loud = 1.0, eats = 0.0030, mass = 700.0, room = 0},
	"van": {name = "van", fast = 32.0, back = 9.0, pull = 9.0, grip = 1.35, loud = 0.9, eats = 0.0026, mass = 1100.0, room = 14},
	"city": {name = "city car", fast = 14.0, back = 6.0, pull = 5.5, grip = 1.4, loud = 0.09, eats = 0.0011, mass = 800.0, room = 3},
}
const TRAVEL := 0.20  # metres a wheel goes up and down
const WEIGHT := 1.6  # a toy falls like a toy
const LOCK := 0.60  # radians the front wheels turn
const HURTS := 9.0  # metres a second lost at once: from here on your chest hits the wheel
const THROWS := 23.0  # and from here on you go through the windscreen
const BENDS := 3.0  # leaves a dent
const HARD := 11.0  # a crash that is heard all over the house
const FAST := 0.42  # noisier than this and she hears it from far away
const LIVES := 3  # times she can tread on it
const BENDS_IN := 9.0  # seconds of work until you are out of a wreck
const TIPPED := 0.45  # how upright it still is, 1 is standing

var kind := ""
var model := CarModel.new()
var cockpit: Cockpit
var game: Node3D
var _p: Player
var shifted: Variant = null  # your eyes, in the car, when something moves you about in it
var place := "front"  # where you sit: "front", "bed" or "bench", or "wreck" when she has flattened it on you
var bent := 0.0  # how far you have worked yourself free of that
var on := false
var charge := 1.0
var lights := false
var wiping := false
var cosy := true  # the lamps in the van
var bolted: Array[float] = [1.0, 1.0, 1.0, 1.0]  # each wheel: 0 is missing, 1 is tight
var motor := true
var wires := 3  # of the motor that are connected
var crushed := 0  # how often she has trodden on it
var gone := false
var held := false  # in her hand, or under her foot: it doesn't move by itself
var jammed: Item  # what lies on the pedal
var cargo: Array = []  # [item, where in the car]
var extras := {}  # boost, quiet, glow
var throttle := 0.0
var braking := 0.0
var home_free := 0.0  # seconds without a scratch, after she let go of it
var last_hit := 0.0
var propped := false  # its tail on a splinter, so that you can crawl under it
var parked_at := Vector3.INF  # where she last saw it
var _steer := 0.0
var _down := [false, false, false, false]
var _sunk := [0.0, 0.0, 0.0, 0.0]
var _spin := [0.0, 0.0, 0.0, 0.0]
var _still := 0.0
var _hit := {}
var _knock := Vector3.ZERO
var _knock_time := 0
var _last_v := Vector3.ZERO
var _yaw := 0.0
var _voice := AudioStreamPlayer3D.new()
var _skid := AudioStreamPlayer3D.new()
var _rug := AudioStreamPlayer3D.new()  # the motor again, as it sounds on a carpet
var _on_rug := 0.0
var _slip := 0.0
var _said := 0.0
var _boost := 0.0
var _boost_rest := 0.0
var _pool: MeshInstance3D
var _under: MeshInstance3D
var _wobble := 0.0
var _swept := 0.0
var _said_noise := 0.0
var _rests_at: Array[Vector3] = []


static func create(which: String, g: Node3D) -> Car:
	var car := Car.new()
	car.kind = which
	car.game = g
	car._p = g.player
	car.name = which.capitalize() + "Car"
	return car


func _ready() -> void:
	var k: Dictionary = KINDS[kind]
	add_child(model)
	model.setup(kind)
	mass = k.mass
	gravity_scale = WEIGHT
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.22 if kind != "van" else 0.42, 0.05)
	collision_layer = Layers.WORLD
	collision_mask = Layers.WORLD | Layers.FOOT
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp = 0.05
	angular_damp = 0.6
	can_sleep = false
	var rubber := PhysicsMaterial.new()
	rubber.friction = 0.35
	rubber.bounce = 0.12
	physics_material_override = rubber
	var box := model.size()
	var low := 0.26 if kind != "van" else 0.36
	var belt: float = {"race": 0.78, "van": 1.35, "city": 0.95}[kind]
	_solid(Vector3(1.86, belt - low, box.size.z - 0.12), Vector3(0, (belt + low) / 2.0, 0))
	var tall := box.end.y - belt
	match kind:
		"race": _solid(Vector3(1.05, tall - 0.12, 1.5), Vector3(0, belt + tall / 2.0 - 0.06, 0.1))
		"van": _solid(Vector3(1.62, tall - 0.04, 3.7), Vector3(0, belt + tall / 2.0 - 0.02, 0.65))
		"city": _solid(Vector3(1.2, tall - 0.04, 1.9), Vector3(0, belt + tall / 2.0 - 0.02, 0.45))
	cockpit = Cockpit.new()
	add_child(cockpit)
	cockpit.setup(self)
	cockpit.visible = false
	for s: Array in [[_voice, "engine" if game.sfx.sounds.has("engine") else "engine_" + kind], [_skid, "skid"], [_rug, "engine_rug"]]:
		s[0].stream = game.sfx.sounds.get(s[1])
		s[0].unit_size = (4.0 if kind == "city" else 9.0) * Kitchen.K / 2.85
		s[0].max_distance = 158.0 * Kitchen.K
		s[0].bus = Sfx.WALLS[0]
		add_child(s[0])
	for i in 4:
		_rests_at.append(CarModel.v(CarModel.facts[kind].wheels[i]))
	_make_glow()
	Layers.in_blur(self, 0.6)
	Toon.by_lamp(self)
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	show_state()


func _solid(size: Vector3, at: Vector3) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	add_child(c)


## Light on the floor in front of it, and under it if you want that.
func _make_glow() -> void:
	for i in 2:
		var pool := QuadMesh.new()
		pool.size = Vector2(9.0, 15.0) if i == 0 else Vector2(4.2, 7.4)
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/glow_pool.gdshader")
		look.set_shader_parameter("light", Vector3(0.62, 0.68, 0.78) if i == 0 else Vector3(0.55, 0.05, 0.62))
		var m := Toon.mesh(pool, look)
		m.rotation.x = -PI / 2.0
		m.position = Vector3(0, 0.05, -8.6 if i == 0 else 0.0)
		m.visible = false
		add_child(m)
		if i == 0:
			_pool = m
		else:
			_under = m


# --- What it is worth -----------------------------------------------------

func title() -> String:
	return KINDS[kind].name


func speed() -> float:
	return linear_velocity.length()


## Along its nose.
func going() -> float:
	return -linear_velocity.dot(global_basis.z)


func missing() -> int:
	return bolted.filter(func(b: float) -> bool: return b <= 0.0).size()


## As good as new: for the cheats and the action list.
func whole() -> void:
	gone = false
	visible = true
	collision_layer = Layers.WORLD
	crushed = 0
	bolted.assign([1.0, 1.0, 1.0, 1.0])
	motor = true
	wires = 3
	charge = 1.0
	model.crush = 0.0
	model.dents.clear()
	for part: String in model.hangs:
		model.hang(part, 0)
	model.show_all()
	fixed_glass()
	show_state()


func runs() -> bool:
	return not gone and motor and wires >= 3 and charge > 0.0 and missing() == 0 and model.crush < 0.3


func upright() -> float:
	return global_basis.y.y


func tipped() -> bool:
	return upright() < TIPPED and speed() < 1.5


func driven() -> bool:
	return _p.driving == self


func eye() -> Vector3:
	match place:
		"bed": return Cockpit.BED + Vector3(0, 0.36, 0.45)
		"bench": return Cockpit.BENCH + Vector3(-0.06, 0.74, 0.0)
		"wreck": return Vector3(-0.10, 0.12 + (model.size().size.y - 0.12) * low() - 0.16, 0.45)
	return cockpit.p.eye


func hip() -> Vector3:
	match place:
		"bed": return Cockpit.BED + Vector3(0, 0.18, -0.15)
		"bench": return Cockpit.BENCH + Vector3(-0.10, 0.05, 0.0)
		"wreck": return Vector3(-0.10, 0.14, -0.25)
	return cockpit.p.hip


## What her foot has left of its height, as a share.
func low() -> float:
	return 1.0 - 0.74 * model.crush


## How high the mattress in the van is.
func bed_top() -> float:
	if place == "wreck":
		return to_global(Vector3(0, 0.05, 0)).y
	return (global_transform * Vector3(Cockpit.BED.x, cockpit.p.floor + 0.36, Cockpit.BED.z)).y


## The way you face: ahead, or across the van from its bench.
func seat_yaw() -> float:
	return {"front": 0.0, "bench": -PI / 2.0, "bed": 0.0, "wreck": 0.0}[place]


func click(at: Vector3, pitch: float) -> void:
	game.sfx.play("joint", at, -8.0, pitch)


func say_sound(what: String, at: Vector3, loud := 0.0, pitch := 1.0) -> void:
	game.sfx.play(what, at, loud, pitch)


func told_curtains() -> void:
	game.hint("Closed. Nobody sees in now." if cockpit.curtains > 0.5 else "Open. You can see out, and she can see in.", 2.5)


# --- In and out -----------------------------------------------------------

func enter(where := "front") -> void:
	place = where
	shifted = null
	if frozen_still():
		wake()
	_p.sit_in(self)
	_yaw = yaw()
	model.watch(global_position)
	cockpit.visible = true
	say_sound("car_door", global_position, -4.0, 1.0)
	_p.sound("door", global_position, 0.08 if kind == "city" else 0.2)
	if where != "front":
		game.hint("Curtains: squeeze one. Lie on the bed and hold still to sleep.\nSqueeze the handle of the door to get out." if where == "bed" else "Eat, drink, look after your wounds.\nThe handle of the door gets you out.", 5.0)
	elif not motor or missing() > 0:
		game.hint("It won't go anywhere like this.", 3.0)
	elif not on:
		game.hint("Turn the key next to the wheel." if not _p.flat else "Right click the key next to the wheel, or press E.\nW and S drive, A and D steer, Space is the handbrake.", 5.0)


func leave_by_hand() -> void:
	if held:
		game.hint("She holds it shut.", 1.5)
		return
	if speed() > 6.0:
		game.hint("Not at this speed!", 1.5)
		return
	leave()


## Out through the door, onto the floor beside it.
func leave(throw := Vector3.ZERO) -> void:
	if not driven():
		return
	var spot := way_out()
	_p.get_out(spot, yaw())
	_p.velocity = throw
	cockpit.held = ["", ""]
	throttle = 0.0
	braking = 0.0  # nobody's foot is on the pedal now
	if jammed == null:
		cockpit.brake = 1.0 if speed() < 3.0 else 0.0
	say_sound("car_door", global_position, -4.0, 0.9)


# --- Stuck in the wreck ---------------------------------------------------

## Flat on your back under what is left of the roof.
func pin_you() -> void:
	place = "wreck"
	bent = 0.0
	_seat_low()
	game.hint("The roof has come down on you.\nSqueeze, and push the metal away.", 5.0)


func _seat_low() -> void:
	_p.sit_in(self)
	cockpit.visible = true


## With your hands, bit by bit. It creaks, and she hears that.
func _bend_free(dt: float) -> void:
	_p.skin_near(0.05)
	var works := _p.flat and Input.is_key_pressed(KEY_E)
	for h in _p.hands:
		if h.gripping and h.velocity.length() > 0.4:
			works = true
	if not works:
		return
	var before := bent
	bent += dt / BENDS_IN
	_p.health.use_stamina(5.0 * dt)
	for h in _p.hands:
		h.buzz(0.4, 0.03)
	if int(before * 6.0) != int(bent * 6.0):
		say_sound("car_bump", global_position, -4.0, randf_range(0.5, 0.75))
		_p.sound("repair", global_position, 0.3)
	if bent >= 1.0 and not held:
		leave()
		_p._set_prone(true, _p.facing())
		game.hint("You are out.", 2.0)


## She has you, or you have died: nothing moves you any more but that.
func vacate() -> void:
	if _p.driving == self:
		_p.driving = null
	shifted = null
	cockpit.held = ["", ""]
	throttle = 0.0
	braking = 0.0


func way_out() -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.3
	q.shape = ball
	q.collision_mask = Layers.WORLD | Layers.FOOT
	q.exclude = [get_rid()]
	for off: Vector3 in [Vector3(-1.55, 0.5, -0.1), Vector3(1.55, 0.5, -0.1), Vector3(0, 0.5, 3.2), Vector3(0, 0.5, -3.2), Vector3(-1.55, 1.2, 0.8), Vector3(1.55, 1.2, 0.8)]:
		var flat_ := Basis(Vector3.UP, yaw())
		var at := global_position + flat_ * off
		q.transform.origin = at
		if space.intersect_shape(q, 1).is_empty():
			return at - Vector3(0, 0.45, 0)
	return global_position + Vector3(0, model.size().size.y + 0.3, 0)


func yaw() -> float:
	var f := -global_basis.z
	if Vector2(f.x, f.z).length() < 0.1:
		return _yaw
	return atan2(-f.x, -f.z)


## Takes you along. Called by the player in place of walking.
func ride(dt: float) -> void:
	var now := yaw()
	_p.turn_with(angle_difference(_yaw, now))
	_yaw = now
	# It moves on before this is drawn, and you with it.
	var next := global_transform
	if not freeze and not held:
		var turn := angular_velocity * dt
		if turn.length() > 0.0001:
			var middle := next * center_of_mass
			next = Transform3D(Basis(turn.normalized(), turn.length()) * next.basis, middle + (next.origin - middle).rotated(turn.normalized(), turn.length()))
		next.origin += linear_velocity * dt
	var at := next * eye()
	if upright() < TIPPED:
		at = next * Vector3(0, model.size().size.y * 0.5, eye().z)  # you fall into the middle
	if shifted != null:
		at = next * (shifted as Vector3)
	_p.sit_at(at)
	_p.velocity = linear_velocity
	if place == "bed" and _p.motion() < 0.05:
		_p.still_time += dt
	if place == "wreck":
		_bend_free(dt)
		return
	cockpit.tick(dt, _p.hands)
	if place != "front":
		return
	if _p.flat:
		_keys(dt)
	else:
		throttle = _p.hands[1].trigger()
		braking = _p.hands[0].trigger()
	if tipped():
		throttle = 0.0


func _keys(dt: float) -> void:
	var ahead := float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))
	var aside := float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q) and Keys.azerty) - float(Input.is_key_pressed(KEY_D))
	cockpit.turned = move_toward(cockpit.turned, aside * Cockpit.TURNS, dt * 5.0)
	cockpit.brake = 1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0
	if absf(ahead) > 0.1:
		if ahead > 0.0 and going() > -0.5:
			cockpit.shift(2)
		elif ahead < 0.0 and going() < 0.5 and kind != "race":
			cockpit.shift(0)
	throttle = absf(ahead) if ahead > 0.0 and cockpit.gear == 2 or ahead < 0.0 and cockpit.gear == 0 else 0.0
	braking = 1.0 if ahead < 0.0 and going() > 0.5 or ahead > 0.0 and going() < -0.5 else 0.0


# --- What you do in it ----------------------------------------------------

func turn_key() -> void:
	if on:
		on = false
		say_sound("plug", to_global(cockpit.spots.key), -6.0, 0.8)
		return
	if not motor or wires < 3:
		game.hint("Click. Nothing. It has no motor." if not motor else "Click. The motor isn't connected.", 3.0)
		click(to_global(cockpit.spots.key), 0.7)
		return
	if charge <= 0.0:
		game.hint("The needle doesn't move. The battery is empty.\nPush it home, or tow it.", 4.0)
		click(to_global(cockpit.spots.key), 0.7)
		return
	on = true
	say_sound("engine_start", global_position, 0.0 if kind != "city" else -10.0, {"race": 1.15, "van": 0.85, "city": 1.3}[kind])
	_p.sound("engine", global_position, float(KINDS[kind].loud) * _quiet() * 0.6)
	for h in _p.hands:
		h.buzz(0.6, 0.25)


func horn() -> void:
	if charge <= 0.0:
		return
	if Time.get_ticks_msec() * 0.001 - _said < 0.5:
		return
	_said = Time.get_ticks_msec() * 0.001
	say_sound("horn", global_position, 3.0, {"race": 1.15, "van": 0.8, "city": 1.0}[kind])
	_p.sound("horn", global_position, 1.2)


func boost() -> void:
	if not extras.get("boost", false) or _boost_rest > 0.0 or not on:
		return
	_boost = 1.6
	_boost_rest = 12.0
	charge = maxf(0.0, charge - 0.06)
	say_sound("boost", global_position, 2.0)
	_p.sound("boost", global_position, 1.0)


func _quiet() -> float:
	return 0.45 if extras.get("quiet", false) else 1.0


func show_lamps() -> void:
	var lit := lights and charge > 0.0
	model.show_lights(lit, (braking > 0.1 or cockpit.brake > 0.5) and on)
	_pool.visible = lit and upright() > 0.6
	_under.visible = extras.get("glow", false) and charge > 0.0 and on


func show_state() -> void:
	for i in 4:
		model.spins[i].visible = bolted[i] > 0.0
	model.show_all()
	show_lamps()
	cockpit.show_things()


# --- Springs and tyres ----------------------------------------------------

func frozen_still() -> bool:
	return freeze


func wake() -> void:
	if propped:
		return
	_still = 0.0
	if freeze and not held:
		freeze = false
		sleeping = false


func _physics_process(dt: float) -> void:
	last_hit += dt
	_boost = maxf(0.0, _boost - dt)
	_boost_rest = maxf(0.0, _boost_rest - dt)
	if gone:
		return
	if freeze or held:
		_sound(dt)
		_carry_cargo()
		if held:
			_last_v = Vector3.ZERO
		return
	_run(dt)
	_carry_cargo()
	_sound(dt)
	_look_after(dt)
	if driven() or on or jammed != null or speed() > 0.25 or angular_velocity.length() > 0.2:
		_still = 0.0
	else:
		_still += dt
		if _still > 1.5:
			freeze = true  # it stands there and costs nothing


func _run(dt: float) -> void:
	var k: Dictionary = KINDS[kind]
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	var pushes := 0.0
	var power := runs() and on
	var gas := throttle
	if jammed != null:
		gas = 0.75
	if not driven() and jammed == null:
		gas = 0.0
	if power and gas > 0.0:
		charge = maxf(0.0, charge - float(k.eats) * gas * dt)
		if charge <= 0.0:
			on = false
			if driven():
				game.hint("The battery is empty.\nGet out and push, or tow it.", 4.0)
	if lights:
		charge = maxf(0.0, charge - 0.0002 * dt)
	var v := going()
	var top: float = k.fast * (1.3 if _boost > 0.0 else 1.0)
	if power and cockpit.gear == 2:
		pushes = float(k.pull) * (2.0 if _boost > 0.0 else 1.0) * gas * clampf(1.0 - pow(maxf(v, 0.0) / top, 4.0), -0.3, 1.0)
	elif power and cockpit.gear == 0 and k.back > 0.0:
		pushes = -float(k.pull) * 0.6 * gas * clampf(1.0 - pow(maxf(-v, 0.0) / float(k.back), 2.0), -0.3, 1.0)
	# At speed the wheels turn less, or you would tip over at every corner.
	var want := cockpit.turned / Cockpit.TURNS * LOCK * lerpf(1.0, 0.28, clampf(absf(v) / 38.0, 0.0, 1.0))
	_steer = move_toward(_steer, want, dt * 3.5)
	var loose := 0.0
	for i in 4:
		if bolted[i] > 0.0 and bolted[i] < 0.95:
			loose = maxf(loose, 1.0 - bolted[i])
	if loose > 0.0 and absf(v) > 2.0:
		_wobble += dt * absf(v) * 2.2
		_steer += sin(_wobble) * 0.10 * loose
		if absf(v) > 11.0 and randf() < dt * loose * 1.2:
			lose_wheel()
	var hold := cockpit.brake
	_slip = 0.0
	var share := mass / 4.0
	var weigh := share * 9.8 * WEIGHT
	var slippery: float = game.kitchen.slick_at(global_position)
	var soft := on_carpet()
	var here := 0
	for i in 4:
		var spot := _rests_at[i]  # its spring moves the wheel itself up and down
		var from := to_global(spot + Vector3(0, 0.30, 0))
		var radius: float = model.radius(i) if bolted[i] > 0.0 else 0.12
		var ray := PhysicsRayQueryParameters3D.create(from, from - up * (0.30 + radius + TRAVEL * 0.5), Layers.WORLD | Layers.FOOT, [get_rid()])
		var hit := space.intersect_ray(ray)
		_down[i] = not hit.is_empty() and up.dot(hit.normal) > 0.35
		if not _down[i]:
			_sunk[i] = move_toward(_sunk[i], -TRAVEL * 0.5, dt * 1.5)
			_spin[i] = lerpf(_spin[i], (v + pushes * gas) / radius, minf(1.0, dt * 2.0))
			continue
		here += 1
		var far := from.distance_to(hit.position)
		var press_ := (0.30 + radius) - far  # above zero it is pushed in
		_sunk[i] = clampf(press_, -TRAVEL * 0.5, TRAVEL)
		var arm := from - up * far - global_position
		var point := linear_velocity + angular_velocity.cross(arm - global_basis * center_of_mass)
		var spring := weigh * (1.0 + press_ * 14.0) - point.dot(up) * share * 9.0
		spring = clampf(spring, 0.0, weigh * 5.0)
		apply_force(up * spring, arm)
		var ahead := -global_basis.z
		if i < 2:
			ahead = ahead.rotated(up, _steer)
		ahead = (ahead - hit.normal * ahead.dot(hit.normal)).normalized()
		var side: Vector3 = ahead.cross(hit.normal).normalized()
		var hold_most: float = k.grip * minf(spring, weigh * 2.0) * lerpf(1.0, 0.22, slippery) * (0.85 if soft else 1.0)
		if bolted[i] <= 0.0:
			hold_most *= 0.5
		var along := point.dot(ahead)
		var across := point.dot(side)
		var fx := 0.0
		var locked := i >= 2 and hold > 0.3
		if i >= 2:
			fx += pushes * mass / 2.0  # the rear ones drive
		if bolted[i] <= 0.0:
			fx = -clampf(along, -1.0, 1.0) * weigh * 0.5  # it scrapes along the floor
		var stops := braking * 0.9 * hold_most
		if locked:
			stops = maxf(stops, hold * hold_most * 0.9)
		stops += weigh * (0.012 + (0.09 if soft else 0.0)) + (weigh * 0.05 if not power else 0.0)
		fx -= clampf(along * share / dt * 0.6, -stops, stops)
		var fy := -across * share / dt * 0.5
		if locked:
			hold_most *= 0.62  # the tail comes round
			fy *= 0.8
		var all := Vector2(fx, fy)
		if all.length() > hold_most:
			_slip = maxf(_slip, clampf((all.length() / hold_most - 1.0) * 0.6, 0.0, 1.0) * clampf(speed() / 6.0, 0.0, 1.0))
			all = all.normalized() * hold_most
		apply_force(ahead * all.x + side * all.y, arm + up * 0.12)
		_spin[i] = 0.0 if locked else (along + (pushes * 0.4 if slippery > 0.3 or _slip > 0.5 and i >= 2 else 0.0)) / radius
	if here == 0:
		# In the air it stays level, more or less: every flight that ends on the roof is one too many.
		var lean := up.cross(Vector3.UP)
		apply_torque(lean * mass * 3.0)
	for i in 4:
		var w := model.wheels[i]
		w.position.y = _rests_at[i].y + clampf(_sunk[i], -0.08, 0.10)
		if i < 2:
			w.rotation.y = _steer
		if bolted[i] < 0.95:
			w.rotation.z = 0.12 * (1.0 - bolted[i]) * sin(_wobble)
		model.spins[i].rotation.x -= _spin[i] * dt
	show_lamps()


func grounded() -> bool:
	return _down.count(true) >= 2


func on_carpet() -> bool:
	return Cars.soft_at(global_position)


func _look_after(dt: float) -> void:
	if wiping and charge > 0.0:
		_swept += dt * 2.6
		var t := 0.5 - 0.5 * cos(_swept)
		model.turn_wipers(t)
		if model.goo > 0.0:
			model.smeared = move_toward(model.smeared, 1.0, dt * 0.5)
			model.goo = maxf(0.0, model.goo - dt * lerpf(0.030, 0.006, model.snot))
			model.show_goo()
	elif _swept != 0.0:
		_swept = 0.0
		model.turn_wipers(0.0)


func soil(how: float, thick: float) -> void:
	model.goo = clampf(model.goo + how, 0.0, 1.0)
	model.snot = maxf(model.snot, thick)
	model.smeared = 0.0
	model.show_goo()


func _sound(dt: float) -> void:
	var v := speed()
	var loud: float = KINDS[kind].loud
	if on and _voice.stream != null and not freeze:
		if not _voice.playing:
			_voice.play()
		_voice.pitch_scale = clampf(0.62 + 0.95 * v / float(KINDS[kind].fast) + 0.18 * throttle, 0.4, 2.2)
		if game.sfx.sounds.has("engine"):
			_voice.pitch_scale *= {"race": 1.12, "van": 0.82, "city": 1.25}[kind]  # one recording for all three
		_voice.volume_db = linear_to_db(clampf((0.35 + 0.65 * throttle) * lerpf(0.4, 1.0, _quiet()), 0.05, 1.0)) + {"race": 2.0, "van": 0.0, "city": -9.0}[kind]
		if _rug.stream != null:
			_on_rug = move_toward(_on_rug, float(on_carpet()), dt * 4.0)
			_rug.pitch_scale = _voice.pitch_scale
			_rug.volume_db = _voice.volume_db + linear_to_db(maxf(_on_rug, 0.001))
			_voice.volume_db += linear_to_db(maxf(1.0 - _on_rug, 0.001))
			if (_on_rug > 0.0) != _rug.playing:
				_rug.playing = _on_rug > 0.0
	elif _voice.playing:
		_voice.stop()
		_rug.stop()
	if _slip > 0.25 and v > 3.0 and _skid.stream != null:
		if not _skid.playing:
			_skid.play()
		_skid.volume_db = linear_to_db(_slip) - 4.0
		_skid.pitch_scale = 0.8 + 0.01 * v
	elif _skid.playing:
		_skid.stop()
	_last_v = linear_velocity
	_said_noise -= dt
	if _said_noise <= 0.0 and on:
		_said_noise = 0.5
		var heard := loud * _quiet() * clampf(0.35 + 0.65 * v / float(KINDS[kind].fast) + 0.2 * throttle, 0.0, 1.2) + 0.5 * _slip
		if heard > 0.02:
			_p.sound("car, fast" if heard > FAST else "car", global_position, heard)


# --- Hits -----------------------------------------------------------------

## A hit takes the solver a few ticks, so it counts together what they took from your speed.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var all := Vector3.ZERO
	var worst := 0.0
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		var by := state.get_contact_impulse(i) / mass
		if absf(n.y) > 0.75 and upright() > 0.6:
			by *= 0.25  # coming down is what springs are for
		all += by
		if by.length() > worst:
			worst = by.length()
			var other := state.get_contact_collider_object(i)
			_hit = {at = to_local(state.get_contact_local_position(i)), way = global_basis.inverse() * n, hard = 0.0, foot = other is CollisionObject3D and (other as CollisionObject3D).collision_layer & Layers.FOOT != 0}
	if all.length() > 0.8:
		_knock += all
		_knock_time += 1
		if _knock_time < 4:
			return
	if _knock_time > 0:
		_knock_time = 0
		if _knock.length() > 1.2:
			_hit.hard = _knock.length()
			_struck.call_deferred(_hit.duplicate())
		_knock = Vector3.ZERO


func _struck(hit: Dictionary) -> void:
	if held or gone:
		return
	var hard: float = hit.hard
	if hard < BENDS or last_hit < 0.12:
		if hard > 1.6 and last_hit > 0.3:
			last_hit = 0.0
			say_sound("car_bump", to_global(hit.at), -10.0 + hard * 2.0, randf_range(0.9, 1.1))
			_p.sound("car bump", global_position, 0.25)
		return
	last_hit = 0.0
	hurt_car(hit.at, hit.way, hard)
	var heard := clampf(hard / 12.0, 0.3, 1.6)
	_p.sound("car crash" if hard > HARD else "car hit", global_position, heard)
	if driven():
		_hurt_you(hard, hit)
	if jammed != null:
		drop_jam()
	crashed.emit(to_global(hit.at), hard)


## Metal gives way at `at`, seen from the car.
func hurt_car(at: Vector3, way: Vector3, hard: float) -> void:
	model.dent(at, way, clampf(0.035 + hard * 0.011, 0.04, 0.32), clampf(0.42 + hard * 0.02, 0.45, 1.0))
	say_sound("car_crash" if hard > 7.0 else "car_bump", to_global(at), clampf(-6.0 + hard * 0.6, -6.0, 5.0), randf_range(0.92, 1.08))
	var front := at.z < -1.3
	if hard > 8.0 and front:
		model.hang("bumper", mini(2, model.hangs.get("bumper", 0) + 1))
	if hard > 7.0 and absf(at.x) > 0.8 and at.z < 0.0:
		var side := "mirror_l" if at.x < 0.0 else "mirror_r"
		model.hang(side, mini(2, model.hangs.get(side, 0) + 1))
	if hard > 10.0 and at.z > 1.3:
		for what: String in ["wing", "rack"]:
			if model.hangs.has(what):
				model.hang(what, mini(2, model.hangs[what] + 1))
	if hard > 10.0:
		model.crack("g_wind", Vector2(randf_range(-0.4, 0.4), randf_range(-0.15, 0.15)), randf_range(0.35, 0.8))
		say_sound("glass_crack", to_global(at), -2.0, randf_range(0.9, 1.1))
	if hard > 16.0 and randf() < 0.5:
		lose_wheel(0 if at.x < 0.0 else 1)


func _hurt_you(hard: float, hit: Dictionary) -> void:
	for h in _p.hands:
		h.buzz(1.0, 0.25)
	if hard < HURTS:
		return
	var front: bool = (hit.way as Vector3).z > 0.5
	if hard > THROWS and front and place == "front":
		_through_glass(hard)
		return
	var hp := (hard - HURTS) * 2.6 + 5.0
	if front:
		_p.health.damage(BodyHealth.Part.THORAX, hp, "the steering wheel")
		_p.health.damage(BodyHealth.Part.HEAD, hp * 0.25, "the steering wheel")
		if hard > 15.0 and randf() < 0.5:
			_p.health.damage(BodyHealth.ARMS[randi() % 2], 14.0, "a car crash")
		game.hint("Your chest hits the wheel.", 2.0)
	else:
		_p.health.damage(BodyHealth.Part.HEAD, hp * 0.4, "a car crash")
		_p.health.damage(BodyHealth.LEGS[randi() % 2], hp * 0.6, "a car crash")
	game.sfx.play("press", _p.head(), 0.0, 1.0)


## No seat belt.
func _through_glass(hard: float) -> void:
	var out := -global_basis.z
	var from := to_global(Vector3(cockpit.p.eye.x, model.size().size.y + 0.25, -0.6))
	var way := out * 2.4
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way + out * 0.5, Layers.WORLD, [get_rid()]))
	var at := from + (way if wall.is_empty() else out * maxf(0.0, from.distance_to(wall.position) - 0.5))
	model.crack("g_wind", Vector2(-0.3, 0.0), 1.4)
	model._glasses.g_wind.set_shader_parameter("gone", 1.0)
	say_sound("glass_break", at, 4.0)
	_p.get_out(at, yaw())
	cockpit.held = ["", ""]
	throttle = 0.0
	_p.velocity = out * minf(13.0, _last_v.length() * 0.4 + 5.0) + Vector3(0, 3.5, 0) if wall.is_empty() else global_basis.x * 2.5 - out * 1.5
	_p.health.damage(BodyHealth.Part.HEAD, 10.0 + hard * 0.65, "the windscreen")
	_p.health.damage(BodyHealth.Part.THORAX, 8.0 + hard * 0.7, "the windscreen")
	for part: int in [BodyHealth.ARMS[randi() % 2], BodyHealth.LEGS[randi() % 2]]:
		_p.health._set_bleed(part, maxi(_p.health.bleed[part], BodyHealth.Bleed.LIGHT), false)
		_p.health.damage(part, 14.0, "the windscreen")
	if not _p.health.dead:
		_p.knock_down()
	game.hint("Through the windscreen. No seat belt.", 3.0)


## One flies off, and rolls away as something you can pick up.
func lose_wheel(which := -1) -> void:
	var have: Array[int] = []
	for i in 4:
		if bolted[i] > 0.0:
			have.append(i)
	if have.is_empty():
		return
	if which < 0 or which not in have:
		have.sort_custom(func(a: int, b: int) -> bool: return bolted[a] < bolted[b])
		which = have[0]
	bolted[which] = 0.0
	model.spins[which].visible = false
	var at := to_global(model.wheels[which].position + Vector3(signf(model.wheels[which].position.x) * 0.5, 0.2, 0))
	var w: Item = game._add_item("car_wheel", at)
	w.linear_velocity = linear_velocity * 0.8 + global_basis.x * signf(model.wheels[which].position.x) * 4.0 + Vector3(0, 2.5, 0)
	w.angular_velocity = global_basis.x * -12.0
	say_sound("car_bump", at, 2.0, 0.8)
	if driven():
		game.hint("A wheel has come off!", 3.0)


## She treads on it, or her fist comes down. True when that was the last time.
func tread(at := Vector2.ZERO, how := 0.85) -> bool:
	crushed += 1
	on = false
	lights = false
	drop_jam()
	model.flatten(maxf(model.crush, how), at)
	for pane: String in model.panes:
		model.crack(pane, Vector2(randf_range(-0.2, 0.2), 0.0), 1.2)
		model._glasses[pane].set_shader_parameter("gone", 0.6 + 0.4 * randf())
	for i in 4:
		if bolted[i] > 0.0 and randf() < 0.45:
			lose_wheel(i)
	motor = motor and randf() < 0.4
	wires = 3 if motor else 0
	model.hang("bumper", 2 if randf() < 0.5 else 1)
	show_state()
	say_sound("car_crush", global_position, 5.0, randf_range(0.92, 1.05))
	return crushed >= LIVES


func fixed_glass() -> void:
	model.cracks.clear()
	for pane: String in model._glasses:
		model._glasses[pane].set_shader_parameter("gone", 0.0)
	model.show_cracks()


func drop_jam() -> void:
	if jammed == null:
		return
	if is_instance_valid(jammed):
		jammed.freeze = false
	jammed = null
	throttle = 0.0


# --- What you put in it ---------------------------------------------------

## Whether `at` is inside, where things may lie.
func inside(at: Vector3) -> bool:
	var q := to_local(at)
	match kind:
		"van": return absf(q.x) < 0.78 and q.y > 0.3 and q.y < 1.95 and q.z > 0.0 and q.z < 2.4
		"city": return absf(q.x) < 0.7 and q.y > 0.2 and q.y < 1.2 and q.z > -0.4 and q.z < 1.5
	return absf(q.x) < 0.6 and q.y > 0.15 and q.y < 0.95 and q.z > -0.7 and q.z < 0.5


## Loaded things come along, exactly where you put them.
func _carry_cargo() -> void:
	for c: Array in cargo.duplicate():
		var i: Variant = c[0]
		if not is_instance_valid(i) or (i as Item).is_queued_for_deletion() or (i as Item).holder != null or (i as Item).stowed:
			if is_instance_valid(i):
				(i as Item).freeze = false
			cargo.erase(c)
			continue
		(i as Item).global_transform = global_transform * (c[1] as Transform3D)
	if jammed != null:
		if not is_instance_valid(jammed) or jammed.holder != null:
			jammed = null
			throttle = 0.0
		else:
			jammed.global_position = to_global(cockpit.spots.pedal)


func load_up(i: Item) -> void:
	i.freeze = true
	i.linear_velocity = Vector3.ZERO
	cargo.append([i, global_transform.affine_inverse() * i.global_transform])


func empty_out() -> void:
	for c: Array in cargo:
		if is_instance_valid(c[0]):
			(c[0] as Item).freeze = false
	cargo.clear()


# --- Later ----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"at": global_transform, "charge": charge, "bolted": bolted, "motor": motor, "wires": wires, "crushed": crushed, "gone": gone,
		"dents": model.dents, "cracks": model.cracks, "crush": model.crush, "crush_at": model.crush_at, "hangs": model.hangs, "paint": model.paint,
		"extras": extras, "goo": [model.goo, model.snot, model.smeared], "propped": propped, "curtains": cockpit.curtains, "seen": parked_at}


func from_dict(d: Dictionary) -> void:
	freeze = true
	global_transform = d.get("at", global_transform)
	charge = d.get("charge", charge)
	bolted.assign(d.get("bolted", bolted))
	motor = d.get("motor", motor)
	wires = d.get("wires", wires)
	crushed = d.get("crushed", 0)
	gone = d.get("gone", false)
	model.dents = d.get("dents", [])
	model.cracks = d.get("cracks", {})
	model.hangs.merge(d.get("hangs", {}), true)
	model.paint = d.get("paint", model.paint)
	extras = d.get("extras", {})
	propped = d.get("propped", false)
	parked_at = d.get("seen", Vector3.INF)
	var goo_: Array = d.get("goo", [0.0, 0.0, 0.0])
	model.goo = goo_[0]
	model.snot = goo_[1]
	model.smeared = goo_[2]
	cockpit.curtains = d.get("curtains", 0.0)
	model.flatten(d.get("crush", 0.0), d.get("crush_at", Vector2.ZERO))
	visible = not gone
	if gone:
		collision_layer = 0
		collision_mask = 0
	show_state()
