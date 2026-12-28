class_name Hand
extends XRController3D
## One hand: gripping, and the little glove you see.

const LEVELS := [["OFF", 0.0], ["SOFT", 0.5], ["NORMAL", 1.0], ["STRONG", 1.6]]  # of vibration

static var vibration := 2  # one of LEVELS

var index := 0  # 0 left, 1 right
var gripping := false  # what the player is asking for
var forced_grip := false  # set by tests, which have no controller
var forced_trigger := 0.0  # the same
var climbing: Node3D
var trapped: Variant = null  # Vector3 while something holds the hand you see down there, wherever yours goes
var pushed := Vector3.ZERO  # how far the hand you see is pushed aside by something that lies on you
var anchor := Vector3.ZERO
var item: Item
var kept := false  # still holding on after a pause, until you squeeze again
var around := 0.0  # how far the fingers close around a part of your own body, 0 for not at all
var slack := Vector3.ZERO  # how far the real hand moved from its hold during a pause
var velocity := Vector3.ZERO  # in tracking space, so moving the body adds nothing
const SMOOTH := 0.03  # seconds
const LOST := 15.0  # m/s: faster than that, the headset lost the controller and found it again
var _last := Vector3.ZERO
var _shaking := 0.0  # how strongly the controller vibrates now
var _shakes_until := 0  # physics frame
var _recent: Array[Vector3] = []
var model := Node3D.new()  # -Z along the fingers and +Y out of the back of the hand, in and out of the headset
var _glove: MeshInstance3D
var _thumb: MeshInstance3D
var _sleeve: MeshInstance3D


func setup(i: int, flat: bool) -> void:
	index = i
	name = "LeftHand" if i == 0 else "RightHand"
	if not flat:
		tracker = "left_hand" if i == 0 else "right_hand"
		pose = "grip"
	var skin := Toon.mat(Color("ffd9c0"), 0.006)
	_glove = Toon.box(Vector3(0.07, 0.035, 0.1), skin)
	add_child(model)
	if not flat:
		# A grip pose has the fingers at -Y and the thumb at -Z.
		model.basis = Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP) if i == 0 \
			else Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
	model.add_child(_glove)
	_thumb = Toon.box(Vector3(0.025, 0.025, 0.06), skin)
	_thumb.position = Vector3(0.045 if i == 0 else -0.045, 0.01, -0.01)
	model.add_child(_thumb)
	_sleeve = Toon.cylinder(0.04, 0.14, Toon.mat(Color("4d7cff"), 0.006), 0.045)
	_sleeve.rotation.x = PI / 2.0
	_sleeve.position.z = 0.12
	model.add_child(_sleeve)


## Hidden when a character model brings its own hands.
func show_glove(on: bool) -> void:
	for part in [_glove, _thumb, _sleeve]:
		part.visible = on


## How the hand is held, in the world: x along the fingers, y to the thumb and z their
## cross product. A controller's grip has the thumb at -Z and the knuckles at -Y.
func fingers() -> Basis:
	var b := global_basis.orthonormalized()
	if tracker == "":
		# Without a headset: palms down, fingers forward.
		var inward := b.x * (1.0 if index == 0 else -1.0)
		return Basis(-b.z, inward, -b.z.cross(inward))
	return Basis(-b.y, -b.z, b.y.cross(b.z))


## How far the fingers are bent, from 0 to 1.
func closed() -> float:
	if around > 0.0:
		return around
	if gripping or item != null:
		return 0.75 if item != null else 1.0
	return get_float("grip") * 0.9 if tracker != "" else 0.0


func trigger() -> float:
	return maxf(forced_trigger, get_float("trigger") if tracker != "" else 0.0)


func track(dt: float) -> void:
	velocity = smooth(velocity, (position - _last) / dt, dt)
	_last = position
	_recent.append(velocity)
	while _recent.size() > maxi(1, int(0.1 / dt)):
		_recent.pop_front()


## Fingers open a moment after the swing, so a throw takes the fastest of the last tenth of a second.
func throw_velocity() -> Vector3:
	var best := velocity
	for v in _recent:
		if v.length() > best.length():
			best = v
	return best


## A frame can hold two physics steps or none, and controllers tremble by a millimetre
## or so. Taken raw, a throw could end at no speed at all and lying still would never count.
static func smooth(before: Vector3, now: Vector3, dt: float) -> Vector3:
	return before.lerp(now if now.length() < LOST else Vector3.ZERO, 1.0 - exp(-dt / SMOOTH))


## After a pause: whatever this hand held, it still holds, and no movement counts.
func wake_from_pause() -> void:
	_last = position
	velocity = Vector3.ZERO
	_recent.clear()
	kept = gripping and (item != null or climbing != null)
	slack = anchor - global_position if climbing != null else Vector3.ZERO


func show_state(usable: bool) -> void:
	if not _glove.visible:
		return
	_glove.scale = Vector3(0.85, 1.3, 0.7) if gripping else Vector3.ONE
	_glove.material_override = Toon.mat(Color("ffd9c0") if usable else Color("8e2435"), 0.006)


func tremble(on: bool) -> void:
	var off := Vector3(randf() - 0.5, randf() - 0.5, 0.0) * 0.006 if on else Vector3.ZERO
	_glove.position = off
	_thumb.position = Vector3(0.045 if index == 0 else -0.045, 0.01, -0.01) + off


## A new pulse ends the one before it, so a weaker one has to wait its turn.
func buzz(strength: float, time: float) -> void:
	var level := clampf(strength * LEVELS[vibration][1], 0.0, 1.0)
	if level <= 0.02 or level < shaking():
		return
	_shaking = level
	_shakes_until = Engine.get_physics_frames() + ceili(time * Engine.physics_ticks_per_second)
	if tracker != "":
		trigger_haptic_pulse("haptic", 0.0, level, time, 0.0)


## Stops whatever the controller is doing.
func still() -> void:
	_shakes_until = 0
	if tracker != "":
		trigger_haptic_pulse("haptic", 0.0, 0.0, 0.0, 0.0)


func shaking() -> float:
	return _shaking if Engine.get_physics_frames() < _shakes_until else 0.0


func lose_item() -> void:
	item = null


func drop(throw_velocity: Vector3) -> Item:
	var dropped := item
	if item != null:
		item.release(throw_velocity)
		item = null
	return dropped


func let_go() -> void:
	climbing = null
	slack = Vector3.ZERO
