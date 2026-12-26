class_name FriendBody
extends Node3D
## The friend's body, posed by code. With a model file (see Rig) she uses that;
## without one she is built from simple shapes. Friend only sets the pose
## variables below, in metres.
## The model itself is laid out at 20 times life size and scaled up by K.

static var K: float:
	get: return Kitchen.K
const HIP := 16.6
const TORSO := 8.6
const THIGH := 8.4
const SHIN := 8.2
const ANKLE := 1.4
const ARM := 6.2
const BOW := 1.35  # radians at a full bend
const THICK := 0.24  # metres between her fingertips and her thumb while she holds you

const SKIN := Color("ffdcc5")
const DIRT := Color("5a4338")
const SWEATER := Color("ff8fab")
const JEANS := Color("4a5a94")
const HAIR := Color("6b3fa0")

var ground := Vector3.ZERO
var yaw := 0.0
var crouch := 0.0  # 0 standing, 1 down on the floor looking under things
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var foot_yaw: Array[float] = [0.0, 0.0]
var look_at_point := Vector3.ZERO
var reach_point = null  # Vector3 while her right hand is reaching
## Between her thumb and two fingers: where you are, or null while that hand is free.
var grasp = null
var grasp_close := 0.0  # 0 fingers open, 1 on you
var grasp_thumb := 1.0  # 0 keeps her thumb off you: only her fingertips press you against something
var grasp_above := false  # her hand comes from above, however high up: she has a roof between her fingers
var sit := 0.0  # 1 when she is on the chair
var angry := 0.0
var stare := 0.0  # wide eyes on a blank face
## What only her eyes follow, or null when they go along with `look_at_point`. Set it only
## while she knows where you are: anything else would give away what she hasn't seen.
var watching = null
var hostile := false
var sullen := false  # nothing to smile about, whatever she sees
var living := Face.new()
var neck_speed := 5.0
## Bowed forward from her hips, 0 to 1, and how far her hips are lowered for it, in layout
## units. Her feet stay where they are. This is how she reaches for what lies on a table.
var bend := 0.0
var squat := 0.0
## Where her left hand rests while she bows, or null: a point on the table top.
var lean_on: Variant = null
var _lean := 0.0
var _lean_at := Vector3.ZERO
var lunge := 0.0  # 0 to 1, leaning in as far as a model with shorter arms needs
var chewing := false
var gape := 0.0  # how far her mouth is open, whatever she says
var drowsy := 0.0
var smug := 0.0  # enjoying the hunt
var bow := 0.0  # 1 when she leans forward over her legs as she sits on the floor
var lounge := 0.0  # 1 when she sits on the floor with her legs out
var foot_lay: Array = [null, null]  # a Basis for a foot that isn't flat on the floor
var toe_grip: Array[float] = [0.0, 0.0]  # 1 while toes press down on something

## Lying in bed: 1 all the way down, how far across it, and which way her front points
## (0 is up, positive is toward the nightstand). Places in here are in layout units.
var bed := 0.0
var bed_x := -23.5
var bed_turn := PI / 2.0
var slap = null  # Vector3 while her left hand goes for the alarm
var edge_feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # in metres, on the floor beside it
var lumps: Array[Array] = []  # her body as capsules: from, to, radius. Torso, head, legs.

var step: Array[float] = [-1.0, -1.0]  # 0 to 1 while a foot swings forward in a walk
var stride := 0.0  # how far the last step went
var who: Character
var rig: Rig
var foot_skin: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]  # triangles, around the middle of each sole
var _hand_skin: Array[Array] = []  # bone of her right hand, point on its skin
var model_error := ""
var _g := Vector3.ZERO
var _f: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _look := Vector3.ZERO
var _thighs: Array[MeshInstance3D] = []
var _shins: Array[MeshInstance3D] = []
var _uppers: Array[MeshInstance3D] = []
var _lowers: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []
var _feet: Array[Node3D] = []
var _soles: Array[MeshInstance3D] = []
var _toes: Array[MeshInstance3D] = []
var _heels: Array[MeshInstance3D] = []
var _torso: MeshInstance3D
var _hips: MeshInstance3D
var _head := Node3D.new()
var _brows: Array[MeshInstance3D] = []
var _pupils: Array[MeshInstance3D] = []
var _swing := 0.0
var _far := Vector3.ZERO  # her hips on their way to a foot that is far from her
var _arms_out: Array[float] = [1.0, 1.0]
var _roll: Array[float] = [0.0, 0.0]  # above 0 the heel is up, below 0 the toes are
var _weight := 0.0  # -1 all on her left foot, 1 on her right
var _sway := 0.0  # sideways from the middle, from walking and from standing about
var _dip := 0.0
var _palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hand_turn := Quaternion.IDENTITY  # of the hand that holds you
var _held_at := Vector3.ZERO
var _holds := 0.0  # how far that hand is from hanging to holding
var _elbows: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
var _twist := 0.0  # turning a shoulder toward what she reaches for
var _head_turn := 0.0
var _hang: Array[Vector3] = [Vector3(0, -11, 0), Vector3(0, -11, 0)]  # hands, from the shoulders
var _shake := 0.0  # a step running up through her body, on a spring
var _shake_speed := 0.0
var _press: Array[float] = [0.5, 0.5]  # weight on each sole, which flattens and widens it
var _toe_lift: Array[float] = [0.0, 0.0]
var _ball := -1.2  # where a foot rolls over its toes, ahead of its middle
var _mood := {}
var _clock := 0.0
var _step_dt := 1.0  # how much of the way to a new hand pose this tick goes


func _ready() -> void:
	scale = Vector3.ONE * K
	for i in 2:
		_thighs.append(_limb(1.75, THIGH, JEANS))
		_shins.append(_limb(1.3, SHIN, JEANS))
		_uppers.append(_limb(0.95, ARM, SWEATER))
		_lowers.append(_limb(0.8, ARM, SWEATER))
		var hand := Toon.ball(1.05, Toon.mat(SKIN, 0.1))
		add_child(hand)
		_hands.append(hand)
		var foot := Node3D.new()
		var sole := Toon.box(Vector3(2.0, 0.5, 5.0), Toon.mat(SKIN, 0.06))
		sole.position.y = 0.25
		foot.add_child(sole)
		var upper := Toon.ball(1.0, Toon.mat(SKIN, 0.06))
		upper.scale = Vector3(1.0, 1.0, 1.55)
		upper.position = Vector3(0, 0.6, -0.95)
		foot.add_child(upper)
		var heel := Toon.ball(0.95, Toon.mat(SKIN, 0.06))
		heel.position = Vector3(0, 0.95, 1.1)
		foot.add_child(heel)
		_soles.append(sole)
		_toes.append(upper)
		_heels.append(heel)
		add_child(foot)
		_feet.append(foot)
	_torso = _limb(2.5, TORSO, SWEATER)
	_hips = Toon.ball(3.1, Toon.mat(JEANS, 0.1))
	add_child(_hips)
	_build_head()
	who = Character.current()
	rig = Rig.load_character(who)
	if who != null:
		_arms_out = who.arms_out
	model_error = Rig.last_error
	if rig != null:
		for part in get_children():
			(part as Node3D).visible = false
		add_child(rig)
		rig.learn_back()
		rig.add_floor.call_deferred()
		rig.fit(HIP)
		if rig.bones.has("rightToes"):
			_ball = 1.1 + rig._rest.rightToes.origin.z - rig._rest.rightFoot.origin.z
		rig.barefoot(true)  # she leaves her boots at the front door
		rig.learn_grip(THICK / K)
	_measure_skin()


func arm_length() -> float:
	return (rig.arm_length() if rig != null else ARM * 2.0) * K


## Where her skin really is, so that only what touches you hurts you.
func _measure_skin() -> void:
	Footprint.soles.fill(null)
	foot_skin = [PackedVector3Array(), PackedVector3Array()]
	_hand_skin.clear()
	if rig == null:
		return
	for i in 2:
		var bone: String = ["leftFoot", "rightFoot"][i]
		var to := Vector3(0, rig.ankle_height, 1.1) - (rig._rest[bone].origin as Vector3)
		var skin := rig.skin_of(bone)
		for n in skin.size():
			skin[n] += to
		foot_skin[i] = skin
		Footprint.soles[i] = Footprint.Sole.from(skin)
	# Her right hand does the grabbing. One point for every bit of skin is enough.
	var taken := {}
	var owners := PackedInt32Array()
	var hand := rig.skin_of("rightHand", owners)
	for n in hand.size():
		taken[Vector3i((hand[n] / 0.12).floor())] = n
	for n: int in taken.values():
		_hand_skin.append([owners[n], (rig._to_rig * rig.skeleton.get_bone_global_rest(owners[n])).affine_inverse() * hand[n]])


## Between her thumb and her fingertips, wherever that hand is now, in the world.
func grip_point() -> Vector3:
	if rig == null or not rig.grip.ready:
		return _hands[1].global_position
	var turn := (rig._to_rig * rig.skeleton.get_bone_global_pose(rig.bones.rightHand)).basis.orthonormalized() \
		* (rig._rest.rightHand.basis as Basis).orthonormalized().inverse()
	return (rig.joint("rightHand") + turn * rig.grip.at) * K


## Where her fingertips and her thumb are, in the world.
func fingertips() -> PackedVector3Array:
	var out := PackedVector3Array()
	if rig != null:
		for pad: Array in rig.grip.pads:
			out.append(rig._skin_at(pad) * K)
	return out


## How high the middle of a foot is when it lies on the floor turned by `lay`.
func lying_height(i: int, lay: Basis) -> float:
	if foot_skin[i].is_empty():
		return clampf(1.0 - lay.y.normalized().y, 0.0, 1.0) * K
	var low := 0.0
	for p in foot_skin[i]:
		low = minf(low, (lay * p).y)
	return -low * K


## Points on the skin of her right hand, in the world.
func hand_skin() -> PackedVector3Array:
	var out := PackedVector3Array()
	if rig == null:
		for i in 60:
			var y := 1.0 - 2.0 * (i + 0.5) / 60.0
			var a := i * 2.4
			out.append(_hands[1].global_position + Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * 1.05 * K)
		return out
	var into := global_transform * rig.transform * rig._to_rig
	for h: Array in _hand_skin:
		out.append(into * rig.skeleton.get_bone_global_pose(h[0]) * (h[1] as Vector3))
	return out


## From her wrist to the hollow of her fingers, in the world.
func palm() -> Vector3:
	if rig == null or not rig._curls.has("rightHand"):
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for c: Array in rig._curls.rightHand:
		sum += rig._to_rig * rig.skeleton.get_bone_global_pose(c[0]).origin
	return (sum / rig._curls.rightHand.size() - rig.joint("rightHand")) * K


## From the world to a foot of hers: its middle on the floor, its toes along -Z.
func sole_frame(i: int) -> Transform3D:
	var frame := foot_frame(i)
	return Transform3D(frame.basis.orthonormalized(), frame.origin * K).affine_inverse()


func show_blood(soles: Array) -> void:
	if rig == null or soles[0].is_empty() and soles[1].is_empty() and not _bloody:
		return
	_bloody = not (soles[0].is_empty() and soles[1].is_empty())
	rig._look.bleed_on(soles, [sole_frame(0), sole_frame(1)], K)


var _bloody := false


## Dirt on her bare soles, from 0 to 1.
func soil(amount: float) -> void:
	if rig != null:
		rig.soil(amount)
	for sole in _soles:
		sole.material_override = Toon.mat(SKIN.lerp(DIRT, amount * 0.6), 0.06)


func eye() -> Vector3:
	return _head.global_position


## Between her lips, looking out of her mouth along its z axis, in metres.
func mouth() -> Transform3D:
	var at := Transform3D(Basis(_head.quaternion), _head.position + _head.quaternion * Vector3(0, -1.6, -0.9))
	if rig != null and rig.has_face("open"):
		at = rig.mouth()
	return global_transform * Transform3D(at.basis * Basis(Vector3.UP, PI), at.origin)


func gaze() -> Vector3:
	return -_head.global_basis.z.normalized()


func right_shoulder() -> Vector3:
	return _shoulder(1) * K


func hand_rest() -> Vector3:
	return (_shoulder(1) + Vector3(0, -11, 0) + _side() * 1.5) * K


func pose(dt: float, moving: bool) -> void:
	if rig != null:
		rig.lie_down(bed > 0.2)
	if bed > 0.0:
		_pose_in_bed(dt)
		return
	_step_dt = minf(1.0, dt * 6.0)
	_g = ground / K
	_look = look_at_point / K
	for i in 2:
		_f[i] = feet[i] / K
	_swing = lerpf(_swing, 1.0 if moving else 0.0, minf(1.0, dt * 3.0))
	_move_weight(dt)
	var hip := _hip()
	var neck := _neck()
	var lunge_to := _step_far(dt)
	hip += lunge_to
	neck += lunge_to * Vector3(0.7, 1.0, 0.7)
	_hips.position = hip
	var hands := []
	var ankles := []
	_place(_torso, hip + (neck - hip) * 0.08, neck, TORSO)
	var fwd := _forward()
	for i in 2:
		var side := _side() * (1.7 if i == 1 else -1.7)
		_feet[i].transform = foot_frame(i)
		var ankle: Vector3 = _feet[i].transform * Vector3(0, ANKLE, 1.1)
		var knee := Rig.bend(hip + side, ankle, THIGH, SHIN, fwd)
		_place(_thighs[i], hip + side, knee, THIGH)
		_place(_shins[i], knee, ankle, SHIN)
		var shoulder := _shoulder(i)
		# Arms swing against the opposite foot.
		var phase := (_f[1 - i] - _g).dot(fwd)
		# The elbow bends more on the way forward, and the hand trails a little.
		var hang := Vector3(0, -11.0 + 0.05 * maxf(0.0, phase) * phase * _swing, 0) + side * 0.6 + fwd * (phase * 0.5 * _swing + 0.4)
		if rig != null:
			# Never quite straight, and clear of her hips.
			hang.y = -0.965 * rig.arm_length() + 0.05 * maxf(0.0, phase) * phase * _swing
			hang += side.normalized() * (_arms_out[i] - 1.02) + fwd * 0.5
		_hang[i] = _hang[i].lerp(hang, minf(1.0, dt * 9.0))
		var target := shoulder + _hang[i]
		# On the way down her hands pass her knees before they take her weight.
		target = target.lerp(shoulder + Vector3(0, -9.8, 0) + fwd * 2.2, smoothstep(0.05, 0.35, crouch))
		target = target.lerp(Vector3(shoulder.x, 0.82 + 0.6 * (1.0 - smoothstep(0.75, 0.97, crouch)), shoulder.z) + fwd * 1.5, smoothstep(0.4, 0.75, crouch))
		target = target.lerp(shoulder + Vector3(0, -7.5, 0) + fwd * 6.5, sit)
		if i == 1 and reach_point != null:
			target = reach_point / K
		if i == 0:
			_lean = move_toward(_lean, _over() if lean_on != null else 0.0, dt * 2.0)
			if lean_on != null:
				_lean_at = lean_on / K
			target = target.lerp(_lean_at, smoothstep(0.0, 1.0, _lean))
		_elbows[i] = _elbows[i].lerp(_elbow_way(i, shoulder, target, fwd), _step_dt)
		if i == 1:
			target = _hold_you(dt, shoulder, target)
		var elbow := Rig.bend(shoulder, target, ARM, ARM, _elbows[i])
		_place(_uppers[i], shoulder, elbow, ARM)
		_place(_lowers[i], elbow, target, ARM)
		_hands[i].position = target
		hands.append(target)
		ankles.append(ankle)
	_pose_head(dt, neck, fwd)
	if rig == null:
		_show_face(dt)
	else:
		_pose_rig(hip, neck, fwd, hands, ankles)
		_show_face(dt)
		_move_digits(dt)
		# Her eyes are where the model has them.
		_head.position = rig.joint("head") + _head.quaternion * Vector3(0, 1.3, -1.6)


# --- In bed ---------------------------------------------------------------

const BED_HIP := 71.4  # along the bed; her head is at the far end


func lying_front() -> Vector3:
	return Vector3(sin(bed_turn), cos(bed_turn), 0)


func lying_up() -> Vector3:
	return Vector3(0, 0.07, 1).normalized()


## 0 on her back, 1 on her side.
func _on_side() -> float:
	return absf(sin(bed_turn))


func _bed_hip() -> Vector3:
	return Vector3(bed_x, Bed.TOP + lerpf(2.1, 3.3, _on_side()), BED_HIP)


## How far a part on her left (0) or right (1) lies on top, from -1 to 1.
func _uppermost(i: int) -> float:
	return (lying_front().cross(lying_up()) * (1.0 if i == 1 else -1.0)).y


func _bed_ankle(i: int) -> Vector3:
	var front := lying_front()
	var side := front.cross(lying_up()) * (1.0 if i == 1 else -1.0)
	var s := _on_side()
	var over := maxf(0.0, _uppermost(i)) * s
	var flat := _bed_hip() + side * 2.2 - Vector3(0, 0, 15.2)
	flat.y = Bed.TOP + 1.4
	var curled := _bed_hip() + side * 1.4 - Vector3(0, 0, 15.0 - 1.6 * over) + front * (0.2 + 1.8 * over)
	curled.y = Bed.TOP + 1.3 + 1.7 * over
	return flat.lerp(curled, s)


## Where her hand lies when it isn't doing anything.
func sleeping_hand(i: int) -> Vector3:
	var front := lying_front()
	var up := lying_up()
	var side := front.cross(up) * (1.0 if i == 1 else -1.0)
	var neck := _bed_hip() + up * (TORSO + 0.8)
	var flat := _bed_hip() + up * 4.5 + front * 2.4 - side * 0.6 if i == 0 else neck + side * 6.0 + up * 2.6
	if i == 1:
		flat.y = Bed.TOP + 1.6
	var curled := neck - up * (0.6 + 2.0 * maxf(0.0, _uppermost(i))) + front * 5.4
	curled.y = Bed.TOP + 1.3 + 1.2 * maxf(0.0, _uppermost(i))
	return flat.lerp(curled, _on_side())


## The middle of a sole, in metres: on the floor at first, then under the duvet.
func bed_foot(i: int) -> Vector3:
	return edge_feet[i].lerp(_bed_ankle(i) * K, bed)


## From sitting on the edge to lying down, and everything while she sleeps.
func _pose_in_bed(dt: float) -> void:
	_g = ground / K
	var t := bed
	var front := lying_front()
	var up := lying_up()
	var seat := _g + Vector3(0, 10.8, 0)
	var hip := seat.lerp(_bed_hip(), t)
	var spine := Vector3.UP.slerp(up, t).normalized()
	var chest := _forward().slerp(front, t) if _forward().angle_to(front) < 3.0 else front
	chest = (chest - spine * chest.dot(spine)).normalized()
	var neck := hip + spine * (TORSO + 0.8)
	var across := chest.cross(spine)
	var hands := []
	var ankles := []
	var toes := []
	var knees := []
	_hips.position = hip
	_place(_torso, hip + (neck - hip) * 0.08, neck, TORSO)
	var lying := Basis(front.cross(up), up, -front)
	for i in 2:
		var side := across * (1.7 if i == 1 else -1.7)
		var floor_foot := Transform3D(Basis(Vector3.UP, foot_yaw[i]), edge_feet[i] / K)
		var ankle := (floor_foot * Vector3(0, ANKLE, 1.1)).lerp(_bed_ankle(i) + Vector3(0, 4.0 * sin(PI * t), 0), t)
		var sole := Basis(floor_foot.basis.get_rotation_quaternion().slerp((lying * Basis(Vector3.RIGHT, -0.7)).get_rotation_quaternion(), t))
		var bend := chest.lerp(front + Vector3(0, 0.3, 0), t).normalized()
		var knee := Rig.bend(hip + side, ankle, THIGH, SHIN, bend)
		_place(_thighs[i], hip + side, knee, THIGH)
		_place(_shins[i], knee, ankle, SHIN)
		_feet[i].transform = Transform3D(sole, ankle - sole * Vector3(0, ANKLE, 1.1))
		var shoulder := neck - spine * 1.2 + across * (3.0 if i == 1 else -3.0)
		var target: Vector3 = (shoulder + Vector3(0, -7.5, 0) + chest * 5.0).lerp(sleeping_hand(i), t)
		if i == 0 and slap != null:
			target = slap
		var elbow := Rig.bend(shoulder, target, ARM, ARM, -chest)
		_place(_uppers[i], shoulder, elbow, ARM)
		_place(_lowers[i], elbow, target, ARM)
		_hands[i].position = target
		hands.append(target)
		ankles.append(ankle)
		toes.append(sole)
		knees.append(knee)
	# Her cheek sinks into the pillow.
	var nod := Basis(across, spine, -chest) * Basis(Vector3.RIGHT, -0.18 * t)
	_head.quaternion = _head.quaternion.slerp(nod.get_rotation_quaternion(), minf(1.0, dt * 6.0))
	_head.position = neck + spine * 3.0 + chest * 0.5
	if rig != null:
		rig.neck = 0.4
		rig.pelvis = Quaternion.IDENTITY
		rig.chest = Quaternion.from_euler(Vector3(0.02 * sin(_clock * 1.366), 0, 0))
		rig.shrug = 0.0
		for i in 2:
			rig.press(i, 0.0)
			rig.curl(["leftFoot", "rightFoot"][i], 0.1)
		rig.curl("leftHand", 0.05 if slap != null else 0.35)
		rig.curl("rightHand", 0.35)
		rig.pose(hip, spine, chest, Basis(_head.quaternion), hands, ankles, toes, toes, chest.lerp(front, t).normalized(), [-chest, -chest] as Array[Vector3])
		_head.position = rig.joint("head") + _head.quaternion * Vector3(0, 1.3, -1.6)
		drowsy = t
		_show_face(dt)
		rig.face("blink", smoothstep(0.7, 1.0, t))
	var full := chest * 0.9  # she is thicker in front
	lumps = [[hip + full * 0.3, neck - spine * 1.5 + full, 3.3], [neck + spine * 2.6, neck + spine * 3.6, 2.5],
		[hip + across * 1.7, knees[1], 1.8], [hip - across * 1.7, knees[0], 1.8],
		[knees[1], ankles[1], 1.4], [knees[0], ankles[0], 1.4]]


## Where a foot is and how it is tilted, before scaling. It rolls over the ball or the heel.
func foot_frame(i: int) -> Transform3D:
	if foot_lay[i] != null:
		return Transform3D(foot_lay[i], _f[i])
	var over := Vector3(0, 0, _ball if _roll[i] > 0.0 else 2.2)
	return Transform3D(Basis(Vector3.UP, foot_yaw[i]), _f[i]) * Transform3D(Basis(Vector3.RIGHT, -_roll[i]), over) * Transform3D(Basis.IDENTITY, -over)


## Her weight has come down on a foot.
func jolt(i: int, force: float) -> void:
	_shake_speed += 9.0 * force
	_press[i] = maxf(_press[i], 0.7 + 0.6 * force)


## Everything that makes a body look heavy: feet that roll, hips that carry the weight
## from one leg to the other, a back that turns against them, and breath.
func _move_weight(dt: float) -> void:
	var fwd := _forward()
	var upright := (1.0 - smoothstep(0.0, 0.5, crouch)) * (1.0 - sit) * (1.0 - lounge)
	var up: Array[float] = [0.0, 0.0]
	var raised := 0.0  # a foot held up to come down on you
	for i in 2:
		var far := clampf(stride / 5.0, 0.2, 1.0)
		var want := 0.0
		if step[i] >= 0.0:
			var t := step[i]
			want = lerpf(lerpf(0.95, -0.3, smoothstep(0.0, 0.66, t)), 0.0, smoothstep(0.86, 1.0, t)) * far
			up[i] = sin(PI * minf(t / 0.9, 1.0))
		else:
			# The heel leaves the floor when the body has moved on past the foot.
			if _f[i].y < 0.1:
				var behind := (_g - _f[i]).dot(fwd) / maxf(stride, 5.0)
				want = _swing * (0.2 * smoothstep(0.1, 0.28, behind) + 0.75 * smoothstep(0.17, 0.39, behind))
			elif foot_lay[i] == null:
				# The toes come up first, so you see all of her sole. It is flat when it lands.
				want = -0.3 * smoothstep(1.5, 5.0, _f[i].y)
				raised = maxf(raised, smoothstep(0.0, 6.0, _f[i].y))
			up[i] = clampf(_f[i].y / 2.0, 0.0, 1.0)
		_roll[i] = lerpf(_roll[i], want * upright, minf(1.0, dt * (20.0 if _f[i].y > 1.0 or step[i] >= 0.0 or _roll[i] < 0.0 else 45.0)))
		# Toes pull up in the air and press down as the weight comes onto them.
		var lift := 0.0 if _f[i].y < 0.1 else (0.32 * clampf(_f[i].y / 2.0, 0.0, 1.0))
		_toe_lift[i] = lerpf(_toe_lift[i], lift, minf(1.0, dt * 14.0))
	for i in 2:
		var on := 0.0 if _f[i].y > 0.1 or lounge > 0.5 else clampf(0.5 + (0.5 if i == 1 else -0.5) * (up[0] - up[1]) + 0.6 * _sway * (1.0 if i == 1 else -1.0), 0.15, 1.0)
		_press[i] = lerpf(_press[i], on, minf(1.0, dt * (30.0 if on < _press[i] and on == 0.0 else 7.0)))
	_shake_speed += (-170.0 * _shake - 13.0 * _shake_speed) * minf(dt, 0.02)
	_shake += _shake_speed * minf(dt, 0.02)
	if dt >= 1.0:
		_shake = 0.0
		_shake_speed = 0.0
	_weight = lerpf(_weight, (up[0] - up[1]) * upright, minf(1.0, dt * 16.0))
	# Standing about, she rests on one leg and then on the other. Not while she stares at you.
	var idle := (1.0 - _swing) * upright * (1.0 - stare) * (1.0 - maxf(up[0], up[1]))
	var rest := tanh(2.2 * sin(_clock * 0.55)) * idle if rig != null else 0.0
	# Measured on walking people: the hips go 2 cm to either side, drop 2 degrees on the side
	# of the swinging leg and turn 5 degrees with the leg in front. More looks like a catwalk.
	_sway = lerpf(_sway, 0.42 * _weight + 0.5 * rest, minf(1.0, dt * 16.0))
	# Hips ride on the legs: lowest with the feet far apart, highest over one foot.
	var leg := HIP - ANKLE
	var apart := clampf(absf((_f[0] - _f[1]).dot(fwd)) / 2.0, 0.0, 7.0)
	var soft := 0.12 if rig != null else 0.0
	_dip = lerpf(_dip, (soft + 0.6 * (leg - sqrt(leg * leg - apart * apart))) * upright + 0.35 * raised * upright, minf(1.0, dt * 24.0))
	if rig == null:
		return
	var turn := clampf(0.011 * (_f[1] - _f[0]).dot(fwd), -0.12, 0.12) * _swing * upright
	var tip := 0.026 * _weight + 0.05 * _sway * idle
	var breath := sin(_clock * lerpf(1.6, 2.6, maxf(_swing, angry))) * (1.0 - 0.9 * stare)
	var want_twist := 0.0
	if reach_point != null or grasp != null:
		var goal: Vector3 = grasp if grasp != null else reach_point
		var far: float = (goal / K).distance_to(_shoulder(1)) / rig.arm_length()
		want_twist = clampf((far - 0.55) * 0.9, 0.0, 0.4)
	_twist = lerpf(_twist, want_twist, minf(1.0, dt * 4.0))
	var curve := 0.2 * bend + 0.16 * smoothstep(0.1, 0.5, crouch) * (1.0 - smoothstep(0.55, 0.95, crouch)) + 0.06 * sit
	rig.pelvis = Quaternion.from_euler(Vector3(curve, turn, tip))
	rig.chest = Quaternion.from_euler(Vector3(0.014 * breath - curve + (0.09 * raised - 0.04 * _swing) * upright - 0.16 * _shake, _twist + 0.18 * _head_turn - 0.8 * turn, -0.6 * tip))
	rig.shrug = 0.022 * (1.0 + breath) - 0.08 * _shake
	for i in 2:
		rig.press(i, _press[i])


## Call after moving her somewhere else at once.
func settle() -> void:
	if rig != null:
		pose(1.0, false)
		rig.settle(yaw)


func _show_face(dt: float) -> void:
	_clock += dt
	var asleep := bed > 0.0
	var target := _look if watching == null else (watching as Vector3) / K
	var aims: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	if not asleep:
		for i in 2:
			aims[i] = _aim(i, target)
	var pleased := 0.0 if sullen else maxf(smug, 0.6 if watching != null and hostile else 0.0)
	living.tick(dt, aims, watching != null, stare > 0.3, pleased)
	if rig == null:
		for i in 2:
			_pupils[i].position = Vector3((-1.12 if i == 0 else 1.12) + 0.5 * living.eyes[i].x, 0.6 * living.eyes[i].y, -2.86)
		return
	if rig.has_eyes():
		for i in 2:
			rig.turn_eye(i, living.eyes[i])
	var want := {
		"wide": stare,
		"angry": angry * (1.0 - stare),
		"tired": drowsy,
	}
	for role: String in want:
		_mood[role] = lerpf(_mood.get(role, 0.0), want[role], minf(1.0, dt * 2.5))
		rig.face(role, _mood[role])
	rig.face("blink", living.lids * (1.0 - _mood.wide))
	_shape_mouth()


## The angle from where her head points to a place, as one of her eyes sees it.
func _aim(i: int, target: Vector3) -> Vector2:
	var turn := Basis(_head.quaternion)
	var from := _head.position
	if rig != null and rig.has_eyes():
		turn = rig.head_turn()
		from = rig.eye(i)
	var to := turn.inverse() * (target - from)
	return Vector2(atan2(to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))


## Words, food and a gaping mouth all move the same lips, and a smile gives way to them.
func _shape_mouth() -> void:
	var open: float = living.shapes.open
	if chewing and not living.talking():
		open = maxf(open, 0.18 * maxf(0.0, sin(_clock * 7.0)))
	var free := 1.0 - gape
	for role: String in Face.SHAPES:
		if role == "open":
			continue
		if rig.has_face(role):
			rig.face(role, living.shapes[role] * free)
		else:
			open += living.shapes[role] * Face.SHAPES[role]
	# Her jaw drops a little for the sounds that are made with the lips apart.
	open = minf(open + 0.25 * maxf(living.shapes.ih, living.shapes.ee), 1.0)
	if rig.has_face("gape"):
		rig.face("open", open * free)
		rig.face("gape", gape)
	else:
		rig.face("open", maxf(open * free, gape))
	var grin := living.smile * (1.0 - 0.5 * maxf(living.openness(), gape))
	rig.face("smile", minf(1.0, grin * 1.5))
	rig.face("grin", smoothstep(0.4, 1.0, grin))


## Relaxed fingers that close around what she reaches for, and toes that are never quite still.
func _move_digits(dt: float) -> void:
	for i in 2:
		var side: String = ["left", "right"][i]
		var grip := 0.55 if i == 1 and reach_point != null else 0.28
		if i == 1 and _holds > 0.0 and rig.grip.ready:
			rig.pinch(grasp_close, grasp_thumb)
		else:
			if i == 1 and is_inf(rig.curled("rightHand")):
				rig.relax_thumb()
				rig.curl("rightHand", 0.3)
			rig.curl(side + "Hand", lerpf(rig.curled(side + "Hand"), grip * (1.0 - crouch * 0.8), minf(1.0, dt * 4.0)))
		var idle := 0.07 * sin(_clock * 1.7 + i * 2.0) * maxf(0.0, sin(_clock * 0.43 + i * 1.3))
		rig.curl(side + "Foot", lerpf(rig.curled(side + "Foot"), idle + toe_grip[i] * 0.22 + 0.1 * maxf(0.0, _roll[i]) - _toe_lift[i], minf(1.0, dt * 14.0)))


## How much she works from above: her hands come down onto the table, never up through it.
func _over() -> float:
	return smoothstep(0.05, 0.4, bend)


## Elbows point back while her arms hang, and down and out once a hand comes up in front of
## her. Behind her, the arm would have to go through her chest to get there.
func _elbow_way(i: int, shoulder: Vector3, target: Vector3, fwd: Vector3) -> Vector3:
	var out := _side() * (1.0 if i == 1 else -1.0)
	var busy := i == 1 and (grasp != null or reach_point != null)
	if not busy:
		return (-fwd).lerp(out + Vector3.UP * 0.4 - fwd * 0.3, _lean if i == 0 else 0.0).normalized()
	var to: Vector3 = target if grasp == null else grasp / K
	var high := smoothstep(-7.0, -2.0, to.y - shoulder.y) * float(not grasp_above)
	return (out * 0.8 - fwd * 0.45).lerp(Vector3.DOWN + out * 0.8 - fwd * 0.15, high).lerp(out + Vector3.UP * 0.5 - fwd * 0.2, _over()).normalized()


## Where her wrist goes so that her fingertips and her thumb are on you, not near you.
func _hold_you(dt: float, shoulder: Vector3, free: Vector3) -> Vector3:
	_holds = 1.0 if dt >= 1.0 and grasp != null else move_toward(_holds, 1.0 if grasp != null else 0.0, dt * 1.8)
	if rig == null:
		return grasp / K if grasp != null else free
	if _holds <= 0.0 or not rig.grip.ready:
		rig.hands[1] = null
		return grasp / K - palm() / K if grasp != null else free
	if grasp != null:
		_held_at = grasp / K
	var at := _held_at
	# From the floor she picks you up like a crumb, from above. Up at her face she holds you
	# like a flower: her hand below you on her right, her fingers behind you and only the tip
	# of her thumb in front, so that you see her. In between her hand goes round your side.
	var high := smoothstep(-6.5, -1.5, at.y - shoulder.y) * smoothstep(4.0, 12.0, at.y) * float(not grasp_above) * (1.0 - _over())
	var pitch := -1.35 if grasp_above else lerpf(lerpf(-1.0, -1.2, _over()), 1.05, high)
	var fingers := _forward() * lerpf(0.35, 0.1, high) - _side() * cos(pitch) + Vector3.UP * sin(pitch)
	var want := Quaternion(_side(), -0.45 * high) * rig.hand_turn(-_forward(), fingers).get_rotation_quaternion()
	if _holds < 0.05 or dt >= 1.0:
		_hand_turn = want
	_hand_turn = _hand_turn.slerp(want, minf(1.0, dt * 7.0)).normalized()
	rig.hands[1] = Basis(_hand_turn)
	return free.lerp(at - _hand_turn * rig.grip.at, smoothstep(0.0, 1.0, _holds))


## Flat on the floor when she leans or grabs there, and toward her face when she eats.
func _turn_palms(hands: Array, kneel: float) -> void:
	for i in 2:
		var want := Vector3.DOWN * kneel
		if kneel == 0.0 and not (i == 1 and reach_point != null) and hands[i].y < _neck().y - 6.0:
			# Hanging hands turn their palms to her thighs, a little to the back.
			want = (_side() * (-1.0 if i == 1 else 1.0) - _forward() * 0.35).normalized() * 0.85 * (1.0 - sit) * (1.0 - lounge)
		if i == 1 and reach_point != null:
			var to_face: Vector3 = _head.position - Vector3(0, 1.6, 0) - hands[1]
			if to_face.length() < 6.0 and kneel < 0.1:
				want = to_face.normalized() * smoothstep(6.0, 3.5, to_face.length())
			elif hands[1].y < 9.0:
				want = Vector3.DOWN * smoothstep(9.0, 5.0, hands[1].y)
		_palms[i] = _palms[i].lerp(want, _step_dt)
		rig.palms[i] = _palms[i]


## A model kneels properly: knees under her hips, shins flat, face near the floor.
func _pose_rig(hip: Vector3, neck: Vector3, fwd: Vector3, hands: Array, ankles: Array) -> void:
	var kneel := smoothstep(0.55, 1.0, crouch)
	_turn_palms(hands, kneel)
	rig.neck = 0.4 * (1.0 - kneel)  # or it would lift her face off the floor
	var toes := []
	var balls := []
	hip = hip.lerp(_g - fwd * 3.5 + Vector3(0, rig.leg[0] + 0.7, 0), kneel)
	var lean := fwd * maxf(0.0, ARM * 2.0 - rig.arm_length()) * smoothstep(0.0, 1.0, lunge)
	hip += lean * lerpf(0.4, 1.0, kneel)
	neck += lean
	for i in 2:
		var side := _side() * (1.7 if i == 1 else -1.7)
		var frame := foot_frame(i)
		var foot := frame.basis.get_rotation_quaternion()
		toes.append(Basis(foot.slerp(Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, -2.6), kneel)))
		# Toes stay on the floor while the heel comes up, and hang loose in the air.
		var loose := clampf(_f[i].y / 0.8, 0.0, 1.0) * 0.6
		balls.append(toes[i] * Basis(Vector3.RIGHT, maxf(0.0, _roll[i]) * (1.0 - loose) * (1.0 - kneel)))
		ankles[i] = frame * Vector3(0, rig.ankle_height * rig.squash(_press[i]).y, 1.1)
		if foot_lay[i] != null:
			toes[i] = foot_lay[i]
			balls[i] = foot_lay[i]
			continue
		ankles[i] = ankles[i].lerp(Vector3(hip.x, 0.68 + 1.4 * sin(PI * kneel), hip.z) + side - fwd * rig.leg[1], kneel)
		# On the way the toes swing round under her, so the foot has to leave the floor.
		ankles[i].y += 1.5 * sin(PI * pow(kneel, 0.7))
	var up := (neck - hip).normalized()
	var drop := clampf((2.0 - hip.y) / rig.torso, -0.9, 0.9)
	up = up.slerp(fwd * sqrt(1.0 - drop * drop) + Vector3.UP * drop, kneel)
	rig.pose(hip, up, _flat_forward(up), Basis(_head.quaternion), hands, ankles, toes, balls,
		fwd.lerp(Vector3.DOWN + fwd * 0.3, kneel), _elbows)


func _pose_head(dt: float, neck: Vector3, fwd: Vector3) -> void:
	var to := _look - _head.position
	# Looking down pushes her head forward, so the face shows from below.
	var stoop := clampf(-to.normalized().y, 0.0, 1.0) * 2.2
	var up_pos := neck + Vector3(0, 3.0 - stoop * 0.3, 0) + fwd * (0.5 + stoop)
	up_pos = up_pos.lerp(neck + fwd * 3.0 + Vector3(0, 1.0 - stoop * 0.3, 0), bend)
	# On hands and knees her cheek is almost on the floor.
	var low_pos := Vector3(neck.x, 3.3, neck.z) + fwd * 3.2
	_head.position = up_pos.lerp(low_pos, smoothstep(0.55, 1.0, crouch))
	# Keep the head within what a neck can do.
	var local := to.rotated(Vector3.UP, -yaw)
	var turn := clampf(atan2(-local.x, -local.z), -1.2, 1.2)
	_head_turn = lerpf(_head_turn, turn, minf(1.0, dt * 3.0))
	var tilt := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.15, 0.5)
	var want := Quaternion.from_euler(Vector3(tilt, yaw + turn, 0))
	_head.quaternion = _head.quaternion.slerp(want, minf(1.0, dt * neck_speed))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_brows[i].rotation.z = s * lerpf(-0.12, 0.5, angry)
		_brows[i].position.y = lerpf(1.45, 1.1, angry)
		_pupils[i].scale = Vector3(1, 1, 0.3)


func _forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, yaw)


## Forward for a torso that leans along `up`.
func _flat_forward(up: Vector3) -> Vector3:
	return _side().cross(-up).normalized()


func _side() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, yaw)


## A foot far away from her takes her hips along, and down, or her leg would be too short for
## it. That is how far they go.
func _step_far(dt: float) -> Vector3:
	const EASY := 5.0
	var upright := (1.0 - smoothstep(0.0, 0.5, crouch)) * (1.0 - sit) * (1.0 - lounge)
	var want := Vector3.ZERO
	for i in 2:
		var to := (_f[i] - _g) * Vector3(1, 0, 1)
		var over := maxf(0.0, to.length() - EASY) * upright * float(foot_lay[i] == null or (foot_lay[i] as Basis).y.y > 0.9)
		want += to.normalized() * over * 0.65
	_far = want if dt >= 1.0 else _far.lerp(want, minf(1.0, dt * 9.0))
	if _far.length() < 0.05 or bed > 0.0:
		return Vector3.ZERO
	var leg: float = (rig.leg[0] + rig.leg[1] if rig != null else THIGH + SHIN) * 0.985
	var hip := _hip() + _far
	var low := 0.0
	for i in 2:
		var from := hip + _side() * (1.7 if i == 1 else -1.7)
		var ankle := foot_frame(i) * Vector3(0, ANKLE, 1.1)
		var wide := ((ankle - from) * Vector3(1, 0, 1)).length()
		low = maxf(low, from.y - ankle.y - sqrt(maxf(1.0, leg * leg - wide * wide)))
	return _far + Vector3.DOWN * low * smoothstep(0.0, 1.0, _far.length())


func _hip() -> Vector3:
	return _g + Vector3(0, lerpf(lerpf(lerpf(HIP, 6.0, crouch), 10.8, sit), 2.6, lounge) - _dip - 0.55 * _shake * (1.0 - sit) * (1.0 - lounge), 0) - _forward() * (crouch * 6.0 + bend * 1.6 + squat * 0.35) + _side() * _sway + Vector3.DOWN * squat


func _neck() -> Vector3:
	var lean := crouch * 1.75 + 0.05 + bow * lounge * 1.1 + bend * BOW
	return _hip() + (Vector3.UP * cos(lean) + _forward() * sin(lean)) * (TORSO + 0.8) - _side() * _sway * 0.6  # the head stays closer to the middle


func _shoulder(i: int) -> Vector3:
	if rig != null:
		return rig.joint("rightUpperArm" if i == 1 else "leftUpperArm")
	return _neck() + (_hip() - _neck()).normalized() * 1.2 + _side() * (3.0 if i == 1 else -3.0)


func _limb(radius: float, length: float, color: Color) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = length + radius * 2.0
	c.radial_segments = 20
	c.rings = 4
	var m := Toon.mesh(c, Toon.mat(color, 0.1))
	add_child(m)
	return m


func _place(m: MeshInstance3D, a: Vector3, b: Vector3, length: float) -> void:
	var d := b - a
	var up := d.normalized() if d.length() > 0.01 else Vector3.UP
	var ref := _forward() if absf(up.dot(_forward())) < 0.95 else Vector3.UP
	var x := up.cross(ref).normalized()
	m.transform = Transform3D(Basis(x, up * (d.length() / length), x.cross(up)), (a + b) / 2.0)


func _build_head() -> void:
	add_child(_head)
	var skin := Toon.mat(SKIN, 0.1)
	var hair := Toon.mat(HAIR, 0.1)
	var face := Toon.ball(3.0, skin)
	face.scale = Vector3(0.95, 1.05, 0.95)
	_head.add_child(face)
	var neck := Toon.cylinder(1.1, 3.0, skin)
	neck.position.y = -3.2
	_head.add_child(neck)
	var cap := Toon.ball(3.3, hair)
	cap.position = Vector3(0, 0.75, 0.7)
	_head.add_child(cap)
	for i in 5:
		var bang := Toon.ball(0.95, hair)
		bang.scale = Vector3(0.8, 1.5, 0.55)
		bang.position = Vector3(-2.0 + i, 2.0 - 0.18 * absf(i - 2.0), -2.35 + 0.22 * absf(i - 2.0))
		_head.add_child(bang)
	for s: float in [-1.0, 1.0]:
		var lock := Toon.ball(1.0, hair)
		lock.scale = Vector3(0.8, 3.4, 0.9)
		lock.position = Vector3(s * 2.9, -1.4, -0.2)
		_head.add_child(lock)
		var white := Toon.ball(0.85, Toon.mat(Color.WHITE))
		white.scale = Vector3(0.85, 1.15, 0.3)
		white.position = Vector3(s * 1.15, 0.05, -2.62)
		_head.add_child(white)
		var pupil := Toon.ball(0.55, Toon.mat(Color("3bb2a0")))
		pupil.position = Vector3(s * 1.12, 0.0, -2.86)
		_head.add_child(pupil)
		_pupils.append(pupil)
		var dot := Toon.ball(0.27, Toon.mat(Color("141020")))
		dot.position.z = -0.42
		pupil.add_child(dot)
		var brow := Toon.box(Vector3(1.2, 0.16, 0.2), hair)
		brow.position = Vector3(s * 1.15, 1.45, -2.75)
		_head.add_child(brow)
		_brows.append(brow)
	var tail := Toon.ball(1.5, hair)
	tail.scale = Vector3(1, 3.4, 1)
	tail.position = Vector3(0, -2.4, 3.1)
	_head.add_child(tail)
	var mouth := Toon.box(Vector3(0.9, 0.14, 0.2), Toon.mat(Color("b8405a")))
	mouth.position = Vector3(0, -1.5, -2.5)
	_head.add_child(mouth)
