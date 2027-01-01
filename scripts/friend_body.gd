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
const CLEAR := 0.035  # metres of air between the nearest of your eyes and her fingers
const TIGHT := 0.02  # with less than this her hand tries another way
const ASIDE := 0.7  # how far her hand gives way for that
const THICK := 0.24  # metres between her fingertips and her thumb while she holds you

const SKIN := Color("ffdcc5")
const DIRT := Color("5a4338")
const SWEATER := Color("ff8fab")
const JEANS := Color("4a5a94")
const HAIR := Color("6b3fa0")

var ground := Vector3.ZERO
var yaw := 0.0
var crouch := 0.0  # 0 standing, 1 down on the floor looking under things
## True on the way between standing and all fours, where she goes down one knee at a time.
## False when `crouch` only says how far she bends, with both feet on the floor.
var by_knees := false
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var foot_yaw: Array[float] = [0.0, 0.0]
var look_at_point := Vector3.ZERO
var reach_point = null  # Vector3 while her right hand is reaching
## Between her thumb and two fingers: where you are, or null while that hand is free.
var grasp = null
var grasp_close := 0.0  # 0 fingers open, 1 on you
var grasp_thumb := 1.0  # 0 keeps her thumb off you: only her fingertips press you against something
var grasp_low := false  # she keeps holding you from the side, also up at her face
var grasp_yaw := 0.0  # radians her hand is turned round you, off from facing her
var grasp_turn := Vector3.ZERO  # how that hand is turned to fit in somewhere, from above, as Euler angles
var grasp_above := false  # her hand comes from above, however high up: she has a roof between her fingers
var lid = null  # Vector3 in metres: the ridge of a roof between the fingers of her left hand, from above
var lid_along := Vector3.RIGHT  # which way that ridge runs
var lid_close := 0.0
var _lids := 0.0  # how far that hand has gone there
var _lid_at := Vector3.ZERO
var _lid_turn := Quaternion.IDENTITY
var sit := 0.0  # 1 when she is on the chair
var angry := 0.0
var stare := 0.0  # wide eyes on a blank face
## What only her eyes follow, or null when they go along with `look_at_point`. Set it only
## while she knows where you are: anything else would give away what she hasn't seen.
var watching = null
var glance: Variant = null  # where only her eyes go for a moment, in metres. Her head stays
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
var fist_at: Array = [null, null]  # where the middle of her closed left and right hand is, in metres
var fist_open := [0.0, 0.0]  # 0 closed with her palm down, 1 open with her palm up
var _steadied := [0.0, 0.0]
var _fists := [0.0, 0.0]
var _opens := [0.0, 0.0]
var _fist_to := [Vector3.ZERO, Vector3.ZERO]
var rest_on: Array = [null, null]  # where her left and right hand lie on a table, in metres
var _rests: Array[float] = [0.0, 0.0]
var _rest_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
const PALM_UP := 0.42  # from the table to her wrist, in her units
var _lean_at := Vector3.ZERO
var lunge := 0.0  # 0 to 1, leaning in as far as a model with shorter arms needs
var chewing := false
var gape := 0.0  # how far her mouth is open, whatever she says
var drowsy := 0.0
var smug := 0.0  # enjoying the hunt
var bow := 0.0  # 1 when she leans forward over her legs as she sits on the floor
var _strain := 0.0  # and how much further than that, sliding forward, for an arm that is too short
var lounge := 0.0  # 1 when she sits on the floor with her legs out
var crossed: Array[float] = [0.0, 0.0]  # 1 for a foot that lies across her other leg as she sits there, its knee out to the side
var knees_out := 0.0  # 1 when they fall open to both sides as she sits on the floor
var foot_lay: Array = [null, null]  # a Basis for a foot that isn't flat on the floor
var toe_grip: Array[float] = [0.0, 0.0]  # 1 while toes press down on something
var toes_still: Array[bool] = [false, false]  # somebody's eyes are at that foot, so its toes stay where its skin is known

## Lying in bed: 1 all the way down, how far across it, and which way her front points
## (0 is up, positive is toward the nightstand). Places in here are in layout units.
var bed := 0.0
var bed_x := -23.5
var bed_turn := PI / 2.0
var slap = null  # Vector3 while her left hand goes for the alarm
## Or on the sofa, on her back with her head at the east end. Her left foot lies on the arm of
## it, and the right one hangs over the edge, wherever `feet` and `foot_lay` say.
var couch := false
## From all fours (`crouch` 1, `by_knees`) further down, until her face is on the floor: 1 is all
## the way. Her knees stay where they are, and her hips follow wherever her head goes.
const SWEPT := 3.2  # metres
var lie := 0.0
var gap := Vector3.ZERO  # in metres: what `gap_part` of her face comes up to
var gap_part := "eye"  # her lower one; or "mouth", "chin", or "away" to look past her own arm
var gap_way := Vector3.LEFT  # where her face points down there
var cheek := 1.0  # 1 with her left cheek on the floor, 0 with her head upright
var brush_hair := false  # out of that eye, for something small right in front of it
var gap_haste := 1.0  # how fast her face gets there
var clear_of = null  # your eyes, when her hair and coat mustn't swing through them
var gap_wall := NAN  # how far her hair may come through the wall, along x
var gap_hole := Vector3.ZERO  # where a hand comes through it: along the wall, half its width, its height
var plant: Array = [null, null]  # where each palm lies flat on the floor, in metres, or null
var probe = null  # Vector3 in metres: the tips of her right fingers, flat, on their way through a hole
var probe_one := false  # only her first finger, the others folded
var probe_way := Vector3.LEFT  # which way they point
var probe_palm := Vector3.DOWN  # and which way her palm faces
var probe_pads := false  # the pads of her fingers are exactly there, however far they bend
var probe_hook := 0.0  # how far they are bent
var restless := 1.0  # how much she shifts about down there
var _gap_by := Vector3.ZERO  # what brings that part of this model exactly there
var _head_low := Quaternion.IDENTITY
var _neck_low := Vector3.ZERO  # her neck gathers speed and slows down on its way
var _neck_speed := Vector3.ZERO
var _probe_at := Vector3.ZERO
var _probes := 0.0  # how far that hand has gone from the floor to the hole
var _probe_by := Vector3.ZERO
var _lay: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # each hand on the floor
var _lay_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _lay_to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _lay_t: Array[float] = [1.0, 1.0]
var edge_feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # in metres, on the floor beside it
var lumps: Array[Array] = []  # her body as capsules: from, to, radius. Torso, head, legs.

var loose_feet := false  # in bed, a scene moves her feet itself
var perch := 0.0  # layout units; how high what she stands on is
var step: Array[float] = [-1.0, -1.0]  # 0 to 1 while a foot swings forward in a walk
var stride := 0.0  # how far the last step went
var who: Character
var rig: Rig
const SHIN_UP := 5.0  # as much of her shins as you can get near, in layout units
var _sole_skin: Array = [null, null]
var _foot_zone: Array = [null, null, null, null, null, null]  # her shins, and her ankles in between
var _skin_near: Array = [null, null]
var _shin_skin: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var foot_skin: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]  # triangles, around the middle of each sole
var _hand_skin: Array[Array] = []  # bone of her right hand, point on its skin
var spares: Node3D  # your eyes, while she handles you
var _sent_to := Vector3.ZERO  # her wrist, the last time
var _turned := Quaternion.IDENTITY  # and which way it was turned
var _room := 0.0  # between your eyes and her fingers
var _aside := Vector3.ZERO  # how far her hand gives way for them, in metres
var _fingers: Array[Array] = []  # [bone, middle, how far its skin reaches from there, points on it, which way they face]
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
var _roll_speed: Array[float] = [0.0, 0.0]
var _weight := 0.0  # -1 all on her left foot, 1 on her right
var _sway := 0.0  # sideways from the middle, from walking and from standing about
var _dip := 0.0
var _palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _probe_turn := Quaternion.IDENTITY
var _probe_tip := Vector3.ZERO  # from her wrist to the end of her finger
var _hand_turn := Quaternion.IDENTITY  # of the hand that holds you
var _held_at := Vector3.ZERO
var _holds := 0.0  # how far that hand is from hanging to holding
var _elbows: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
var _arm_to: Array = [null, null]  # where each hand really was last, after all that moves it
var _elbow_goals: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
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
var _by_knees := 0.0  # how far `by_knees` has taken over
var _stepped := Vector3.ZERO  # what a far foot adds to her hips
var _reached := Vector3.ZERO  # where her right hand last reached
var _reaching := 0.0  # how far that hand is from hanging to reaching
var _busy := 0.0  # how far her right elbow is out for something that hand does
var _was_in_bed := false
var _sent: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # where her hips and hands were last
var _skew: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # what is left of the way from there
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
		_be_blurred(who)
		add_child(rig)
		rig.firm.fill(0.0)
		rig.learn_back()
		rig.add_floor.call_deferred()
		rig.fit(HIP)
		if rig.bones.has("rightToes"):
			_ball = 1.1 + rig._rest.rightToes.origin.z - rig._rest.rightFoot.origin.z
		rig.barefoot(true)  # she leaves her boots at the front door
		rig.firm_heels()
		rig.learn_prints()
		rig.learn_grip(THICK / K)
	_measure_skin()


## Under a real model the plain body is only seen out of focus, through the spit on your face.
## It costs next to nothing there, and she would cost as much as all the rest of the picture.
func _be_blurred(who_: Character) -> void:
	const COLOURS := {SKIN: "skin", HAIR: "hair", JEANS: "legs", SWEATER: "top"}
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var size := m.get_aabb().size * m.scale
		m.visible = maxf(size.x, size.y) > 1.7
		m.layers = Layers.BLURRED
		var color: Color = (m.material_override as ShaderMaterial).get_shader_parameter("color")
		var part: String = COLOURS.get(color, "")
		if m in _uppers or m in _lowers:
			part = "arms"
		m.material_override = Toon.mat(who_.colours.get(part, color) if who_ != null else color, 0.0)


func arm_length() -> float:
	return (rig.arm_length() if rig != null else ARM * 2.0) * K


## Where her skin really is, so that only what touches you hurts you.
func _measure_skin() -> void:
	Footprint.soles.fill(null)
	foot_skin = [PackedVector3Array(), PackedVector3Array()]
	_sole_skin = [null, null]
	_foot_zone.fill(null)
	_skin_near = [null, null]
	_shin_skin = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	_hand_skin.clear()
	if rig == null:
		return
	for i in 2:
		var bone: String = ["leftFoot", "rightFoot"][i]
		var to := Vector3(0, rig.ankle_height, 1.1) - (rig._rest[bone].origin as Vector3)
		var shares := PackedFloat32Array()
		var skin := rig.skin_of(bone, PackedInt32Array(), shares)
		for n in skin.size():
			skin[n] += to
		foot_skin[i] = skin
		var leg := rig.skin_of(["leftLowerLeg", "rightLowerLeg"][i])
		for n in range(0, leg.size(), 3):
			var low := minf(leg[n].y, minf(leg[n + 1].y, leg[n + 2].y))
			if low > rig.ankle_height * 0.62 and low < SHIN_UP:
				_shin_skin[i].append_array([leg[n], leg[n + 1], leg[n + 2]])
			if low > rig.ankle_height * 0.4 and low < rig.ankle_height * 1.4:
				_shin_skin[i + 2].append_array([leg[n], leg[n + 1], leg[n + 2]])
		Footprint.soles[i] = Footprint.Sole.from(skin, shares, Vector3(0, rig.ankle_height, 1.1))
	# Her right hand does the grabbing. One point for every bit of skin is enough.
	var taken := {}
	var owners := PackedInt32Array()
	var hand := rig.skin_of("rightHand", owners)
	for n in hand.size():
		taken[Vector3i((hand[n] / 0.12).floor())] = n
	for n: int in taken.values():
		_hand_skin.append([owners[n], (rig._to_rig * rig.skeleton.get_bone_global_rest(owners[n])).affine_inverse() * hand[n]])
	_measure_fingers(hand, owners)


## The skin of her fingers, bone by bone, to keep it out of your eyes. `skin` holds three
## corners for every triangle.
func _measure_fingers(skin: PackedVector3Array, owners: PackedInt32Array) -> void:
	const FINE := 0.035
	_fingers.clear()
	var points := {}
	for t in range(0, skin.size(), 3):
		var bone := owners[t]
		if bone == rig.bones.rightHand:
			continue  # her palm never gets that near
		if not points.has(bone):
			points[bone] = {}
		var u := skin[t + 1] - skin[t]
		var v := skin[t + 2] - skin[t]
		var steps := maxi(1, ceili(maxf(maxf(u.length(), v.length()), (u - v).length()) / FINE))
		for i in steps + 1:
			for j in steps + 1 - i:
				var p := skin[t] + u * (float(i) / steps) + v * (float(j) / steps)
				points[bone][Vector3i((p / FINE).floor())] = [p, v.cross(u)]
	for bone: int in points:
		var middle := Vector3.ZERO
		for p: Array in points[bone].values():
			middle += p[0] / points[bone].size()
		var into := (rig._to_rig * rig.skeleton.get_bone_global_rest(bone)).affine_inverse()
		var far := 0.0
		var there := PackedVector3Array()
		var out := PackedVector3Array()
		for p: Array in points[bone].values():
			far = maxf(far, p[0].distance_to(middle))
			there.append(into * p[0])
			out.append((into.basis * p[1]).normalized())
		_fingers.append([bone, into * middle, far, there, out])


## From a place in the world to the nearest skin of her right fingers, as a direction and how
## many metres. Below 0 it is inside, and the direction leads out the shortest way, reversed.
func to_fingers(at: Vector3, most := 0.6) -> Array:
	var room := most
	var way := Vector3.UP
	if rig == null:
		return [way, room]
	var into := global_transform * rig.transform * rig._to_rig
	for f: Array in _fingers:
		var pose := into * rig.skeleton.get_bone_global_pose(f[0])
		if at.distance_to(pose * (f[1] as Vector3)) - f[2] * K > absf(room):
			continue
		var here := pose.affine_inverse() * at
		var skin: PackedVector3Array = f[3]
		var near := INF
		var n := 0
		for i in skin.size():
			var far := here.distance_squared_to(skin[i])
			if far < near:
				near = far
				n = i
		var to: Vector3 = pose * skin[n] - at
		if to.length() < absf(room):
			room = to.length()
			way = to / maxf(room, 0.001)
			var inside := (skin[n] - here).dot(f[4][n]) > 0.0
			if inside:
				room = -room
				way = -way
			# Close by, the skin between those points counts, not the points.
			var flat: Vector3 = pose.basis.orthonormalized() * (f[4][n] as Vector3).normalized()
			var plane := -to.dot(flat)
			if sqrt(maxf(0.0, to.length_squared() - plane * plane)) < 0.1:
				room = plane
				way = -flat
	return [way, room]


## The room between her fingers and the nearest of your eyes, in metres.
func eye_room(eyes: Array[Vector3]) -> float:
	return minf(to_fingers(eyes[0])[1], to_fingers(eyes[1])[1])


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


## The skin of a foot, ready to be asked where a line meets it. Null for the simple body.
func sole_skin(i: int) -> SoleSkin:
	if _sole_skin[i] == null and not foot_skin[i].is_empty():
		_sole_skin[i] = SoleSkin.new(foot_skin[i])
	return _sole_skin[i]


## Her feet as something solid for a head to run into, and from 2 on her shins, and from 4 on
## her ankles. Null for the simple body.
func foot_zone(i: int) -> FootZone:
	var skin := foot_skin[i] if i < 2 else _shin_skin[i - 2]
	if _foot_zone[i] == null and not skin.is_empty():
		_foot_zone[i] = FootZone.new(skin)
	return _foot_zone[i]


## The skin of a foot and its shin around a place, as it is drawn. Null for the simple body.
func skin_near(i: int) -> SkinNear:
	if _skin_near[i] == null and rig != null:
		_skin_near[i] = SkinNear.new(rig, ["left", "right"][i])
	return _skin_near[i]


## Where that is once she has moved in this tick, in metres.
func zone_frame(i: int) -> Transform3D:
	var foot := i % 2
	var frame := sole_frame(foot).affine_inverse()
	if i >= 2:
		var side: String = ["leftLowerLeg", "rightLowerLeg"][foot]
		var way := rig.moved(side)
		if i >= 4:  # where her skin goes half with her foot and half with her shin
			way = way.interpolate_with(rig.moved(["leftFoot", "rightFoot"][foot]), 0.5)
		frame = (rig.global_transform * way).scaled_local(Vector3.ONE / K)
	frame.origin += feet[foot] - _f[foot] * K
	return frame


## How high the middle of a foot is when it lies on the floor turned by `lay`.
func lying_height(i: int, lay: Basis) -> float:
	if foot_skin[i].is_empty():
		return (absf(lay.x.y) + absf(lay.z.y) * 2.5) * K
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
		rig.droop(smoothstep(0.45, 0.9, crouch) if by_knees else 0.0)
		# Only her face stops at the wall. A hand that comes in is let through.
		rig.at_gap(gap_wall if lie > 0.0 or by_knees and _probes > 0.0 else NAN, gap_hole if _probes > 0.0 else Vector3.ZERO, lie > 0.0)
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
	_stepped = lunge_to
	neck += lunge_to * Vector3(0.7, 1.0, 0.7)
	_by_knees = move_toward(_by_knees, float(by_knees), dt * 1.5)
	if reach_point != null:
		_reached = reach_point / K
	_reaching = move_toward(_reaching, float(reach_point != null), dt * 2.2)
	_busy = move_toward(_busy, float(reach_point != null or grasp != null), dt * 2.5)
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
		if rig != null and _by_knees > 0.0:
			target = target.lerp(_hand_down(i, shoulder, shoulder + _hang[i], fwd), smoothstep(0.0, 1.0, _by_knees))
			target = _laid(i, target, dt)
			# Her palm is turned to the floor before it gets there, with her fingers ahead.
			rig.flat[i] = smoothstep(0.55, 0.68, crouch) * smoothstep(0.0, 1.0, _by_knees)
			var spread := 0.35 if i == 0 else -0.35
			rig.floor_turns[i] = rig.flat_hand(fwd.rotated(Vector3.UP, spread), Vector3.DOWN, i)
		elif rig != null:
			rig.flat[i] = 0.0
		target = target.lerp(shoulder + Vector3(0, -7.5, 0) + fwd * 6.5, sit)
		if i == 1:
			target = target.lerp(_reached, smoothstep(0.0, 1.0, _reaching))
		target = _hold_out(i, _rest(i, target, dt), dt)
		if i == 0:
			_lean = move_toward(_lean, maxf(_over(), lounge) if lean_on != null else 0.0, dt * 2.0)
			if lean_on != null:
				_lean_at = lean_on / K
			target = target.lerp(_lean_at, smoothstep(0.0, 1.0, _lean))
			target = _hold_lid(target, dt)
			if lie > 0.0 and rig != null:
				target = _beside_shoulder(shoulder, target, side.normalized())
		_elbow_goals[i] = _elbow_goals[i].lerp(_elbow_way(i, shoulder, target, fwd), _step_dt)
		if lie > 0.0 or _over() >= 0.1:
			_steadied[i] = 1.0
		elif _steadied[i] > 0.0:
			_steadied[i] = maxf(0.0, _steadied[i] - dt * 0.8)
		var steady := _steady_elbow(i, (target if _arm_to[i] == null or dt >= 1.0 else _arm_to[i]) - shoulder, dt) if _steadied[i] > 0.0 else _elbow_goals[i]
		_elbows[i] = _elbow_goals[i].lerp(steady, smoothstep(0.0, 0.6, _steadied[i]))
		if i == 1:
			target = _hold_you(dt, shoulder, target)
			target = _reach_in(target, dt)
		if lie > 0.0 and rig != null and i == 1:
			_elbows[i] = _off_floor(shoulder, target, _elbows[i], dt)
		_arm_to[i] = target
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
		_pose_rig(hip, neck, fwd, hands, ankles, dt)
		if lie > 0.0:
			_settle_low(dt)
		else:
			_gap_by = Vector3.ZERO
		_parting = move_toward(_parting, float(brush_hair or lie > 0.5 / gap_haste and gap_part in ["eye", "mouth"]), dt * 0.8 * gap_haste * gap_haste)
		rig.part_hair(smoothstep(0.0, 1.0, _parting), Basis(_head.quaternion), K)
		rig.clear_view(clear_of if clear_of != null else Vector3.ZERO, SWEPT if clear_of != null else 0.0, K)
		_show_face(dt)
		_move_digits(dt)
		# Her eyes are where the model has them.
		_head.position = rig.joint("head") + _head.quaternion * Vector3(0, 1.3, -1.6)


# --- In bed ---------------------------------------------------------------

const OVER_EDGE := Vector3(-0.35, 1.0, -0.7)  # where the knee goes of a leg that hangs off the sofa
const BED_HIP := 71.4  # along the bed; her head is at the far end


func lying_front() -> Vector3:
	if couch:
		return Vector3(-0.2, 1, 0).normalized()
	return Vector3(sin(bed_turn), cos(bed_turn), 0)


func lying_up() -> Vector3:
	if couch:
		return Vector3(1, 0.2, 0).normalized()
	return Vector3(0, 0.07, 1).normalized()


## 0 on her back, 1 on her side.
func _on_side() -> float:
	return 0.0 if couch else absf(sin(bed_turn))


func _bed_top() -> float:
	return Living.CUSHION if couch else Bed.TOP


func _bed_hip() -> Vector3:
	if couch:
		return Vector3(73.8, Living.CUSHION + 2.1, 83.6)
	return Vector3(bed_x, Bed.TOP + lerpf(2.1, 3.3, _on_side()), BED_HIP)


## How far a part on her left (0) or right (1) lies on top, from -1 to 1.
func _uppermost(i: int) -> float:
	return (lying_front().cross(lying_up()) * (1.0 if i == 1 else -1.0)).y


func _bed_ankle(i: int) -> Vector3:
	if couch:
		if i == 1 and foot_lay[1] != null:
			return Transform3D(foot_lay[1], feet[1] / K) * Vector3(0, rig.ankle_height if rig != null else ANKLE, 1.1)
		return Vector3(61.6, 14.4, 84.8)
	if loose_feet and foot_lay[i] != null:
		return Transform3D(foot_lay[i], feet[i] / K) * Vector3(0, rig.ankle_height if rig != null else ANKLE, 1.1)
	return bed_ankle(i)


## Where an ankle lies while she sleeps, in layout units.
func bed_ankle(i: int) -> Vector3:
	var front := lying_front()
	var side := front.cross(lying_up()) * (1.0 if i == 1 else -1.0)
	var s := _on_side()
	var over := maxf(0.0, _uppermost(i)) * s
	var flat := _bed_hip() + side * 2.2 - Vector3(0, 0, 15.2)
	flat.y = _bed_top() + 1.4
	var curled := _bed_hip() + side * 1.4 - Vector3(0, 0, 15.0 - 1.6 * over) + front * (0.2 + 1.8 * over)
	curled.y = _bed_top() + 1.3 + 1.7 * over
	return flat.lerp(curled, s)


## Where her hand lies when it isn't doing anything.
func sleeping_hand(i: int) -> Vector3:
	var front := lying_front()
	var up := lying_up()
	var side := front.cross(up) * (1.0 if i == 1 else -1.0)
	var neck := _bed_hip() + up * (TORSO + 0.8)
	var flat := _bed_hip() + up * 4.5 + front * 2.4 - side * 0.6 if i == 0 else neck + side * 6.0 + up * 2.6
	if i == 1:
		flat.y = _bed_top() + 1.6
	var curled := neck - up * (0.6 + 2.0 * maxf(0.0, _uppermost(i))) + front * 5.4
	curled.y = _bed_top() + 1.3 + 1.2 * maxf(0.0, _uppermost(i))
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
		if couch:
			_f[i] = feet[i] / K
			if i == 1 and foot_lay[1] != null:
				sole = Basis(floor_foot.basis.get_rotation_quaternion().slerp((foot_lay[1] as Basis).get_rotation_quaternion(), t))
				bend = chest.lerp(OVER_EDGE, t).normalized()
		elif loose_feet and foot_lay[i] != null:
			_f[i] = feet[i] / K
			sole = Basis(floor_foot.basis.get_rotation_quaternion().slerp((foot_lay[i] as Basis).get_rotation_quaternion(), t))
		var knee := Rig.bend(hip + side, ankle, THIGH, SHIN, bend)
		_place(_thighs[i], hip + side, knee, THIGH)
		_place(_shins[i], knee, ankle, SHIN)
		_feet[i].transform = Transform3D(sole, ankle - sole * Vector3(0, ANKLE, 1.1))
		if loose_feet and not couch:
			# On the way there it is somewhere else than where the scene wants it in the end.
			_f[i] = ankle - sole * Vector3(0, rig.ankle_height if rig != null else ANKLE, 1.1)
			foot_lay[i] = sole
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
			rig.curl(["leftFoot", "rightFoot"][i], 0.0 if toes_still[i] else 0.1)
		rig.curl("leftHand", 0.05 if slap != null else 0.35)
		rig.curl("rightHand", 0.35)
		rig.palms = [Vector3.ZERO, Vector3.ZERO]
		rig.hands = [null, null]
		hip = _bridge(hip, hands, dt)
		rig.knee_ways = [null, null]  # or they still bend the way they did on her last long step
		if couch:
			rig.knee_ways[1] = chest.lerp(OVER_EDGE, t).normalized()
		rig.pose(hip, spine, chest, Basis(_head.quaternion), hands, ankles, toes, toes, chest.lerp(front, t).normalized(), [-chest, -chest] as Array[Vector3])
		_head.position = rig.joint("head") + _head.quaternion * Vector3(0, 1.3, -1.6)
		drowsy = t
		_show_face(dt)
		rig.face("blink", smoothstep(0.7, 1.0, t))
	var full := chest * 0.9  # she is thicker in front
	lumps = [[hip + full * 0.3, neck - spine * 1.5 + full, 3.3], [neck + spine * 2.6, neck + spine * 3.6, 2.5],
		[hip + across * 1.7, knees[1], 1.8], [hip - across * 1.7, knees[0], 1.8],
		[knees[1], ankles[1], 1.4], [knees[0], ankles[0], 1.4]]
	if rig != null:
		_lump_the_rest(across)


## What else of her lifts the duvet: where her knees really are, her feet to the tips of her
## toes, her arms as far as they lie under it, and the bag on her hip.
func _lump_the_rest(across: Vector3) -> void:
	for i in 2:
		var side: String = ["left", "right"][i]
		var n := 1 - i  # the right leg comes first
		var knee := rig.joint(side + "LowerLeg")
		var heel := rig.joint(side + "Foot")
		lumps[2 + n] = [rig.joint(side + "UpperLeg"), knee, 2.4]
		lumps[4 + n] = [knee, heel, 1.9]
		lumps.append([heel, heel + (_feet[i].transform.basis * Vector3(0, -0.6, -1.0)).normalized() * 3.4, 1.8])
		if i == 0 and slap != null:
			continue
		var elbow := rig.joint(side + "LowerArm")
		var hand := rig.joint(side + "Hand")
		if minf(elbow.z, hand.z) < Bed.CORNER.z + Bed.SPREAD.y + 1.0:
			lumps.append([elbow, hand + (hand - elbow).normalized() * 1.6, 1.7])


## Where a foot is and how it is tilted, before scaling. It rolls over the ball or the heel.
func foot_frame(i: int) -> Transform3D:
	if foot_lay[i] != null:
		return Transform3D(foot_lay[i], _f[i])
	var over := Vector3(0, 0, _ball if _roll[i] > 0.0 else 2.2)
	return Transform3D(Basis(Vector3.UP, foot_yaw[i]), _f[i]) * Transform3D(Basis(Vector3.RIGHT, -_roll[i]), over) * Transform3D(Basis.IDENTITY, -over)


## The same in metres, and from where that foot is told to be right now.
func foot_there(i: int) -> Transform3D:
	var lay := Basis(Vector3.UP, foot_yaw[i])
	var at := lay * Basis(Vector3.RIGHT, -_roll[i])
	var over := Vector3(0, 0, _ball if _roll[i] > 0.0 else 2.2) * K
	return Transform3D(at, feet[i] + lay * over - at * over)


## Her weight has come down on a foot.
func jolt(i: int, force: float) -> void:
	_shake_speed += 9.0 * force
	if not toes_still[i]:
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
			if (_f[i].y - perch) < 0.1:
				var behind := (_g - _f[i]).dot(fwd) / maxf(stride, 5.0)
				want = _swing * (0.2 * smoothstep(0.1, 0.28, behind) + 0.75 * smoothstep(0.17, 0.39, behind))
			elif foot_lay[i] == null:
				# The toes come up first, so you see all of her sole. It is flat when it lands.
				want = -0.3 * smoothstep(1.5, 5.0, (_f[i].y - perch))
				raised = maxf(raised, smoothstep(0.0, 6.0, (_f[i].y - perch)))
			up[i] = clampf((_f[i].y - perch) / 2.0, 0.0, 1.0)
		# On a spring, so that a foot gathers speed instead of snapping onto its toes.
		var haste := 36.0 if (_f[i].y - perch) > 1.0 or step[i] >= 0.0 or _roll[i] < 0.0 else 44.0
		var was := _roll[i]
		_roll[i] = _spring(was, _roll_speed[i], want * upright, haste, dt)
		_roll_speed[i] = (_roll[i] - was) / dt if dt < 1.0 else 0.0
		# Toes pull up in the air and press down as the weight comes onto them.
		var lift := 0.0 if (_f[i].y - perch) < 0.1 else (0.32 * clampf((_f[i].y - perch) / 2.0, 0.0, 1.0))
		_toe_lift[i] = lerpf(_toe_lift[i], lift, minf(1.0, dt * 14.0))
	for i in 2:
		# Nor does a foot flatten into the eyes that are right under it.
		var on := 0.0 if (_f[i].y - perch) > 0.1 or lounge > 0.5 or toes_still[i] else clampf(0.5 + (0.5 if i == 1 else -0.5) * (up[0] - up[1]) + 0.6 * _sway * (1.0 if i == 1 else -1.0), 0.15, 1.0)
		_press[i] = lerpf(_press[i], on, minf(1.0, dt * (30.0 if on < _press[i] and on == 0.0 else 7.0)))
		if on == 0.0 and _press[i] < 0.02:
			_press[i] = 0.0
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


## Where something at `from`, moving at `speed`, is `dt` later on its way to `goal`. It never overshoots from rest.
static func _spring(from: float, speed: float, goal: float, haste: float, dt: float) -> float:
	var off := from - goal
	return goal + (off + (speed + haste * off) * dt) * exp(-haste * dt)


## Call after moving her somewhere else at once.
func settle() -> void:
	if rig != null:
		pose(1.0, false)
		rig.settle(yaw)


func _show_face(dt: float) -> void:
	_clock += dt
	var asleep := bed > 0.0
	var target: Vector3 = (watching as Vector3) / K if watching != null else (glance as Vector3) / K if glance != null else _look
	glance = null  # asked for again every tick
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


const SHIFTS := 0.45  # seconds
var _digits: Array[Dictionary] = [{doing = "", since = 9.0, from = {}, goal = {}, last = {}}, {doing = "", since = 9.0, from = {}, goal = {}, last = {}}]


## Relaxed fingers that close around what she reaches for, and toes that are never quite still.
func _move_digits(dt: float) -> void:
	for i in 2:
		var side: String = ["left", "right"][i]
		var grip := 0.55 if i == 1 and reach_point != null else 0.28
		# From one thing to the next her fingers take a moment, they don't jump.
		var doing := "loose"
		if i == 0 and _lids > 0.0:
			doing = "lid"
		elif i == 1 and _holds > 0.0 and rig.grip.ready:
			doing = "pinch"
		elif i == 1 and _probes > 0.0:
			doing = "one" if probe_one else "flat"
		elif _fists[i] > 0.0:
			doing = "fist"
		if doing != _digits[i].doing:
			_digits[i] = {doing = doing, since = 0.0, from = _digits[i].last, goal = {}, last = _digits[i].last}
		_digits[i].since += dt
		if _digits[i].since < SHIFTS + dt:
			rig.set_fingers(_digits[i].goal)
		if i == 0 and _lids > 0.0:
			rig.pinch_left(lid_close)
		elif i == 1 and _holds > 0.0 and rig.grip.ready:
			rig.pinch(grasp_close, grasp_thumb)
		elif i == 1 and _probes > 0.0:
			if probe_one:
				rig.point(probe_hook)
			else:
				if is_inf(rig.curled("rightHand")):
					rig.relax_thumb()
					rig.curl("rightHand", 0.3)
				rig.curl("rightHand", lerpf(rig.curled("rightHand"), 0.06 + probe_hook + 0.05 * sin(_clock * 2.3) * restless, minf(1.0, dt * 5.0)))
				rig.close_fingers(smoothstep(0.0, 0.8, _probes))
		elif _fists[i] > 0.0:
			rig.fist(i, 1.0 - smoothstep(0.35, 1.0, _opens[i]))
		else:
			if i == 0 and is_inf(rig.curled("leftHand")):
				rig.relax_thumb(rig.left_grip)
				rig.curl("leftHand", 0.3)
			if i == 1 and is_inf(rig.curled("rightHand")):
				rig.relax_thumb()
				rig.curl("rightHand", 0.3)
			rig.curl(side + "Hand", lerpf(rig.curled(side + "Hand"), grip * (1.0 - crouch * 0.8), minf(1.0, dt * 4.0)))
		if _digits[i].since < SHIFTS and _holds < 1.0:
			_digits[i].goal = rig.fingers_now(i)
			rig.set_fingers(_digits[i].goal, _digits[i].from, smoothstep(0.0, SHIFTS, _digits[i].since))
		_digits[i].last = rig.fingers_now(i)
		var idle := 0.07 * sin(_clock * 1.7 + i * 2.0) * maxf(0.0, sin(_clock * 0.43 + i * 1.3)) \
			* float(foot_lay[i] == null)  # not with somebody under them
		# On the floor there is little room to curl them, least of all with you in between.
		var bend_by := 0.066 if foot_lay[i] != null and (foot_lay[i] as Basis).y.y > 0.97 else 0.22
		if toes_still[i]:
			rig.curl(side + "Foot", move_toward(rig.curled(side + "Foot"), 0.0, dt * 4.0))
			_toe_lift[i] = 0.0
			continue
		rig.curl(side + "Foot", lerpf(rig.curled(side + "Foot"), idle + toe_grip[i] * bend_by + 0.1 * maxf(0.0, _roll[i]) - _toe_lift[i], minf(1.0, dt * 14.0)))


## How much she works from above: her hands come down onto the table, never up through it.
func _over() -> float:
	return smoothstep(0.05, 0.4, bend)


## Elbows point back while her arms hang, and down and out once a hand comes up in front of
## her. Behind her, the arm would have to go through her chest to get there.
func _elbow_way(i: int, shoulder: Vector3, target: Vector3, fwd: Vector3) -> Vector3:
	var out := _side() * (1.0 if i == 1 else -1.0)
	if lie > 0.0:
		var bent := out * 0.7 + Vector3.UP * (1.3 if i == 1 else 1.5) - fwd * 0.5
		if i == 1 and _probes > 0.0:
			bent = bent.lerp(Vector3.UP * 1.3 - probe_way.normalized() * 0.7, _probes)
		return (-fwd).lerp(bent, smoothstep(0.0, 1.0, lie)).normalized()
	if i == 0 and _lids > 0.0:
		return (-fwd).lerp(out + Vector3.UP * 0.35 - fwd * 0.4, smoothstep(0.0, 1.0, _lids)).normalized()
	if _fists[i] > 0.0:
		return (-fwd).lerp(out + Vector3.UP * 0.45 - fwd * 0.2, smoothstep(0.0, 1.0, _fists[i])).normalized()
	if i == 0:
		return (-fwd).lerp(out + Vector3.UP * 0.4 - fwd * 0.3, _lean).normalized()
	if _probes > 0.0:
		return (-fwd).lerp(out + Vector3.UP * 0.5 - fwd * 0.3, _probes).normalized()
	if _busy <= 0.0:
		return -fwd
	var to: Vector3 = target if grasp == null else grasp / K
	var high := smoothstep(-7.0, -2.0, to.y - shoulder.y) * float(not grasp_above)
	var way := (out * 0.8 - fwd * 0.45).lerp(Vector3.DOWN + out * 0.8 - fwd * 0.15, high).lerp(out + Vector3.UP * 0.5 - fwd * 0.2, _over()).normalized()
	return (-fwd).lerp(way, smoothstep(0.0, 1.0, _busy)).normalized()


## Which way an elbow points while she lies on the floor or bows over a table. Her arm may come
## to lie along the way the elbow should go, and then every breath would throw it to the other
## side. So it swings round her arm at its own pace, and slower the less that way says.
func _steady_elbow(i: int, arm: Vector3, dt: float) -> Vector3:
	const PACE := 3.0  # radians per second
	var along := arm.normalized()
	var goal := _elbow_goals[i].slide(along)
	var now := _elbows[i].slide(along)
	if dt >= 1.0 or now.length() < 0.01 or goal.length() < 0.01:
		return _elbow_goals[i] if goal.length() >= 0.01 else _elbows[i]
	var off := now.signed_angle_to(goal, along)
	if lie > 0.0:
		# Over her arm, never through the floor under it.
		var under := now.signed_angle_to(Vector3.DOWN.slide(along), along)
		if under * off > 0.0 and absf(under) < absf(off):
			off -= TAU * signf(off)
	var pace := PACE * dt * smoothstep(0.05, 0.4, goal.length())
	return now.normalized().rotated(along, clampf(off * minf(1.0, dt * 12.0), -pace, pace))


## Her shoulder passes over the hand she leans on. Right above it her arm would be folded to
## nothing and whip round, so that hand lies further out, `out` to her side.
func _beside_shoulder(shoulder: Vector3, hand: Vector3, out: Vector3) -> Vector3:
	const ROOM := 2.8
	var to := hand - shoulder
	var now := to.dot(out)
	var rest := (to - out * now).length_squared() / (ROOM * ROOM)
	var need := ROOM * (1.0 - smoothstep(0.0, 1.0, rest))
	var further := 0.5 * (need - now + sqrt((need - now) * (need - now) + 0.2)) * (1.0 - smoothstep(0.6, 1.3, rest))
	return hand + out * further * smoothstep(0.0, 0.25, lie)


## An arm that is stretched out low over the floor keeps its elbow up.
func _off_floor(shoulder: Vector3, hand: Vector3, way: Vector3, dt: float) -> Vector3:
	const THICK := 1.0
	const PACE := 0.6  # radians per second
	var along := (hand - shoulder).normalized()
	var up := Vector3.UP.slide(along)
	var now := way.slide(along).normalized()
	if up.length() < 0.2 or now == Vector3.ZERO:
		return way
	var straight := Rig.bend(shoulder, hand, rig.arm[0], rig.arm[1], up)
	var middle := shoulder + along * (straight - shoulder).dot(along)
	var out := middle.distance_to(straight)
	if out < 0.05 or middle.y + now.y * out >= THICK:
		return way
	var side := up.normalized().cross(along)
	var rise := clampf((THICK - middle.y) / (out * up.length()), -1.0, 1.0)
	var goal := up.normalized() * rise + side * sqrt(1.0 - rise * rise) * (1.0 if now.dot(side) >= 0.0 else -1.0)
	# An arm that is nearly straight has no say in it, and none of it goes at once.
	var off := now.signed_angle_to(goal, along) * smoothstep(0.1, 0.8, out) * smoothstep(0.2, 0.4, up.length())
	return now.rotated(along, off if dt >= 1.0 else clampf(off, -PACE * dt, PACE * dt))


## Where her wrist goes so that her fingertips and her thumb are on you, not near you.
func _hold_you(dt: float, shoulder: Vector3, free: Vector3) -> Vector3:
	_holds = 1.0 if dt >= 1.0 and grasp != null else move_toward(_holds, 1.0 if grasp != null else 0.0, dt * (1.1 if grasp_above else 1.8))
	if rig == null:
		return grasp / K if grasp != null else free
	rig.firm[1] = smoothstep(0.0, 1.0, _holds)
	rig.beak(1.0 if grasp_above and _over() > 0.5 and _holds < 0.1 else move_toward(rig.beaked, float(grasp_above and _over() > 0.5), dt * 0.6))
	if _holds <= 0.0 or not rig.grip.ready:
		rig.hands[1] = null
		return grasp / K - palm() / K if grasp != null else free
	if grasp != null:
		_held_at = grasp / K
		if grasp_above and _probes > 0.0:
			_holds = 1.0  # it was up there already, see _reach_in
	var at := _held_at
	# From the floor she picks you up like a crumb, from above. Up at her face she holds you
	# like a flower: her hand below you on her right, her fingers behind you and only the tip
	# of her thumb in front, so that you see her. In between her hand goes round your side.
	var high := smoothstep(-6.5, -1.5, at.y - shoulder.y) * smoothstep(4.0, 12.0, at.y) * float(not grasp_above and not grasp_low) * (1.0 - _over())
	var pitch := -1.35 if grasp_above else lerpf(lerpf(-1.0, -1.2, _over()), 1.05, high)
	var fingers := _forward() * lerpf(0.35, 0.1, high) - _side() * cos(pitch) + Vector3.UP * sin(pitch)
	var want := Quaternion(_side(), -0.45 * high) * rig.hand_turn(-_forward(), fingers).get_rotation_quaternion()
	want = Quaternion(Vector3.UP, grasp_yaw) * want
	if grasp_above:
		want = Quaternion.from_euler(grasp_turn) * want
	if _holds < 0.05 or dt >= 1.0:
		_hand_turn = want
	_hand_turn = _hand_turn.slerp(want, minf(1.0, dt * 7.0)).normalized()
	rig.hands[1] = Basis(_hand_turn)
	if grasp != null and lounge > 0.5:
		var missing := shoulder.distance_to(at - _hand_turn * rig.grip.at + _aside / K) - rig.arm_length() * 0.94
		_strain = clampf(_strain + clampf(missing * 1.5, -0.4, 2.0) * dt, 0.0, 1.0)
	else:
		_strain = move_toward(_strain, 0.0, dt * 0.4)
	var wrist: Vector3 = at - _hand_turn * rig.grip.at
	var t := smoothstep(0.0, 1.0, _holds)
	return _spare_eyes(dt, _over_edge(free, wrist, t) if grasp_above else free.lerp(wrist, t))


## Bowed over a table, a hand that has nothing to do lies flat on it.
func _rest(i: int, target: Vector3, dt: float) -> Vector3:
	# Not before she is up there: an arm doesn't fold that small.
	var ready: bool = rest_on[i] != null and (_rests[i] > 0.0 or _shoulder(i).y > rest_on[i].y / K + 2.5)
	_rests[i] = move_toward(_rests[i], float(ready), dt * 0.9)
	if rig == null or _rests[i] <= 0.0:
		return target
	if rest_on[i] != null:
		_rest_at[i] = rest_on[i] / K
	var t := smoothstep(0.0, 1.0, _rests[i])
	rig.flat[i] = maxf(rig.flat[i], smoothstep(0.3, 0.9, t))
	rig.floor_turns[i] = rig.flat_hand(_forward().rotated(Vector3.UP, 0.25 if i == 0 else -0.25), Vector3.DOWN, i)
	return _over_edge(target, _rest_at[i] + Vector3(0, PALM_UP, 0), t, 0.5)


## A closed hand held out to you, that turns over and opens.
func _hold_out(i: int, target: Vector3, dt: float) -> Vector3:
	if fist_at[i] != null:
		_opens[i] = move_toward(_opens[i], fist_open[i], dt * 1.4)
	elif _fists[i] <= 0.0:
		_opens[i] = 0.0  # it goes away the way it is
	_fists[i] = move_toward(_fists[i], float(fist_at[i] != null), dt * 0.7)
	if rig == null or _fists[i] <= 0.0:
		return target
	if fist_at[i] != null:
		_fist_to[i] = fist_at[i] / K
	var t := smoothstep(0.0, 1.0, _fists[i])
	var out := _side() * (1.0 if i == 1 else -1.0)
	var way := (_forward() - out * 0.25).normalized()
	# Over her thumb: palm down, then in, then up.
	var palm_way := Vector3.DOWN.slerp(-out, minf(1.0, _opens[i] * 2.0)) if _opens[i] < 0.5 else (-out).slerp(Vector3.UP, _opens[i] * 2.0 - 1.0)
	rig.flat[i] = maxf(rig.flat[i], smoothstep(0.3, 0.9, t))
	rig.floor_turns[i] = rig.flat_hand(way, palm_way, i)
	# How far from her wrist that is, as a share of her hand. An open one is longer, and needs the room.
	var middle := lerpf(0.3, 0.72, smoothstep(0.1, 0.8, _opens[i]))
	return _over_edge(target, _fist_to[i] - way * middle * rig.hand_length(), t, 0.5)


## From beside her to a table: her hand goes up in front of its edge and only then over it, so
## that it doesn't come through the wood.
func _over_edge(from: Vector3, to: Vector3, t: float, high := 1.6) -> Vector3:
	var straight := from.lerp(to, t)
	var at := from.lerp(to, smoothstep(0.45, 1.0, t))
	at.y = lerpf(from.y, to.y, smoothstep(0.0, 0.6, t)) + high * sin(PI * t)
	# Back a little on the way up, clear of the edge.
	at -= _forward() * 0.6 * sin(PI * minf(1.0, t * 2.0))
	return straight.lerp(at, smoothstep(1.5, 5.0, to.y - from.y))


## Her fingers are as thick as you are. Where one of them would go through your eyes, her hand
## gives way, and it comes back once there is room. `wrist` is where it wants to be.
func _spare_eyes(dt: float, wrist: Vector3) -> Vector3:
	if spares == null:
		_aside = Vector3.ZERO
		return wrist
	_aside = _aside.move_toward(Vector3.ZERO, dt * lerpf(0.15, 0.5, smoothstep(CLEAR, CLEAR + 0.12, _room)))
	# Her fingers are still where they were a tick ago, so this looks from where your eyes would
	# have been then. And her arm may not have got as far as it should.
	var hand := rig.joint("rightHand")
	var short := (hand - _sent_to).limit_length(1.2) if _holds >= 1.0 else Vector3.ZERO
	var back := _turned * _hand_turn.inverse()
	rig.pinch(grasp_close, grasp_thumb)  # closed as far as they are about to be
	var eyes := hand * K + back * (spares.global_position - (wrist + short) * K)
	var best := _way_out(eyes, back, _aside)
	if best[1] < TIGHT:
		# Stuck between two fingers: another way round one of them may have more room.
		for from: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var other := _way_out(eyes, back, from * ASIDE * 0.3)
			if minf(other[1], CLEAR) - other[0].length() * 0.1 > minf(best[1], CLEAR) - best[0].length() * 0.1 + 0.02:
				best = other
	_aside = best[0]
	_room = best[1]
	_turned = _hand_turn
	_sent_to = wrist + _aside / K
	return _sent_to


## The nearest of both eyes to her fingers, see `to_fingers`.
func _to_eyes(middle: Vector3) -> Array:
	var half: Vector3 = _turned * _hand_turn.inverse() * spares.global_basis.x.normalized() * Player.EYE
	var one := to_fingers(middle - half)
	var other := to_fingers(middle + half)
	return one if one[1] < other[1] else other


## From `aside` to where your eyes are clear of her fingers: [how far her hand moves, the room there].
func _way_out(eyes: Vector3, back: Quaternion, aside: Vector3) -> Array:
	var to := _to_eyes(eyes - back * aside)
	for i in 5:
		if to[1] >= CLEAR:
			break
		aside = (aside + back.inverse() * (to[0] as Vector3) * (CLEAR - to[1]) * 0.7).limit_length(ASIDE)
		to = _to_eyes(eyes - back * aside)
	return [aside, to[1]]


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


# --- Down on all fours ----------------------------------------------------
# She steps back with her right foot, goes down on that knee with a hand on the other one,
# draws her left leg back beside it, and then leans forward onto her hands. Getting up is
# the same the other way round. Each table says where a part of her is at which `crouch`.

const DOWN_HIP: Array[Vector2] = [Vector2(0, 0), Vector2(0.1, 0.07), Vector2(0.26, 0.42), Vector2(0.44, 0.98), Vector2(0.58, 0.9), Vector2(0.72, 1), Vector2(1, 1)]
const DOWN_BACK: Array[Vector2] = [Vector2(0, 0), Vector2(0.12, 0.8), Vector2(0.28, 2.6), Vector2(0.44, 3.6), Vector2(0.6, 3.2), Vector2(1, 3.5)]
const DOWN_LEAN: Array[Vector2] = [Vector2(0, 0), Vector2(0.18, 0.14), Vector2(0.42, 0.13), Vector2(0.58, 0.22), Vector2(0.8, 0.72), Vector2(1, 1)]
const DOWN_SIDE: Array[Vector2] = [Vector2(0, 0), Vector2(0.12, -0.7), Vector2(0.3, -0.4), Vector2(0.52, 0.8), Vector2(0.72, 0.2), Vector2(1, 0)]
const DOWN_TURN: Array[Vector2] = [Vector2(0, 0), Vector2(0.25, -0.2), Vector2(0.45, -0.16), Vector2(0.68, 0), Vector2(1, 0)]
const KNEE_DOWN := 0.44  # her right knee touches the floor
const FOOT_LIES := 2.6  # how far a foot tips over to lie on its instep


## Reads a table with no corners in the movement, and without going past any of its values.
static func _along(table: Array[Vector2], at: float) -> float:
	var last := table.size() - 1
	if at <= table[0].x:
		return table[0].y
	for n in last:
		var a := table[n]
		var b := table[n + 1]
		if at > b.x:
			continue
		var wide := b.x - a.x
		var slope := (b.y - a.y) / wide
		var from := 0.0 if n == 0 else _slope((a.y - table[n - 1].y) / (a.x - table[n - 1].x), slope)
		var to := 0.0 if n + 1 == last else _slope(slope, (table[n + 2].y - b.y) / (table[n + 2].x - b.x))
		var t := (at - a.x) / wide
		return lerpf(a.y, b.y, t * t * (3.0 - 2.0 * t)) + wide * t * (1.0 - t) * (from * (1.0 - t) - to * t)
	return table[last].y


static func _slope(before: float, after: float) -> float:
	return 2.0 * before * after / (before + after) if before * after > 0.0 else 0.0


## How far `up` leans forward on all fours: her shoulders lower than her hips.
func _lean_down() -> float:
	return PI / 2.0 + asin(clampf((rig.leg[0] + 0.7 - 2.0) / rig.torso, -0.9, 0.9))


## A hand on the way down: her left one takes hold of her knee, and then both stay on the
## floor where they land.
func _hand_down(i: int, shoulder: Vector3, hang: Vector3, fwd: Vector3) -> Vector3:
	var side := _side() * (1.0 if i == 1 else -1.0)
	var target := hang + fwd * 1.6 * smoothstep(0.1, 0.4, crouch)
	if i == 0:
		var knee := rig.joint("leftLowerLeg") - fwd * 1.3 + side * 0.5 + Vector3(0, 1.45, 0)
		target = target.lerp(knee, smoothstep(0.14, 0.34, crouch) * (1.0 - smoothstep(0.47, 0.62, crouch)))
	var lean := _lean_down()
	var floor_at := _g + side * 3.3 + fwd * (sin(lean) * (rig.torso - 1.2) - 2.0) + Vector3(0, 0.82, 0)
	var late := 0.03 * i
	var t := smoothstep(0.52 + late, 0.77 + late, crouch)
	return target.lerp(floor_at, t) + fwd * 1.2 * sin(PI * t)


## The ankle of a foot that stands on its ball, tipped forward by `tip`.
func _on_ball(ball: Vector3, tip: float, fwd: Vector3) -> Vector3:
	var back := 1.1 - _ball
	return ball + Vector3(0, rig.ankle_height * cos(tip) + back * sin(tip), 0) - fwd * (back * cos(tip) - rig.ankle_height * sin(tip))


## One leg on the way down. Gives its ankle, how its foot is turned, and how far its toes stay behind.
func _leg_down(i: int, stand: Transform3D, low: Vector3, fwd: Vector3) -> Array:
	var side := _side() * (1.7 if i == 1 else -1.7)
	var lying: Vector3 = low + side - fwd * rig.leg[1]
	lying.y = 0.68
	var ball := stand * Vector3(0, 0, _ball)
	# The foot turns to where she is facing as it leaves the floor.
	var turn := lerp_angle(foot_yaw[i], yaw, smoothstep(0.05, 0.3, crouch) if i == 1 else smoothstep(0.46, 0.7, crouch))
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var tip := 0.0
	var toes := 1.0
	var over := 0.0  # from standing on its ball to lying down
	if i == 1:
		# Back by a long step onto her toes, right where that knee needs them.
		const TIP := 1.15
		var tucked: Vector3 = _on_ball(Vector3.ZERO, TIP, fwd)
		var behind: float = sqrt(maxf(1.0, rig.leg[1] * rig.leg[1] - (tucked.y - 0.7) * (tucked.y - 0.7)))
		var t := smoothstep(0.03, 0.29, crouch)
		var land: Vector3 = low + side - fwd * behind - tucked
		ball = ball.lerp(Vector3(land.x, 0, land.z), t) + Vector3(0, 0.9 * sin(PI * t), 0)
		tip = lerpf(0.7 * smoothstep(0.0, 0.12, crouch), TIP, smoothstep(0.12, 0.4, crouch))
		over = smoothstep(0.52, 0.76, crouch)
	else:
		tip = 0.5 * smoothstep(0.24, 0.46, crouch)
		over = smoothstep(0.46, 0.74, crouch)
	var ankle := _on_ball(ball, tip, ahead).lerp(lying, over)
	ankle.y += (1.3 if i == 1 else 1.9) * sin(PI * over)
	toes = 1.0 - smoothstep(0.0, 0.4, over)
	return [ankle, Quaternion(Vector3.UP, turn) * Quaternion(Vector3.RIGHT, -lerpf(tip, FOOT_LIES, over)), tip * toes]


## Sitting on the edge of the bed and lying in it are worked out in different ways, which
## don't quite meet. This leads her hips and hands from the one to the other.
func _bridge(hip: Vector3, hands: Array, dt: float) -> Vector3:
	var now: Array[Vector3] = [hip, hands[0], hands[1]]
	var in_bed := bed > 0.0
	for n in 3:
		if dt >= 1.0:
			_skew[n] = Vector3.ZERO
		elif in_bed != _was_in_bed:
			_skew[n] = _sent[n] - now[n]
		else:
			_skew[n] *= exp(-4.0 * dt)
		now[n] += _skew[n]
		_sent[n] = now[n]
	_was_in_bed = in_bed
	hands[0] = now[1]
	hands[1] = now[2]
	return now[0]


## How much lower her hips have to be so that neither leg is pulled straight, which makes a
## knee snap when the foot lets go.
func _leg_room(hip: Vector3, ankles: Array) -> float:
	const SOFT := 0.12
	var leg: float = (rig.leg[0] + rig.leg[1]) * 0.985
	var over := -INF
	for i in 2:
		var line: Vector3 = hip + _side() * (1.7 if i == 1 else -1.7) - ankles[i]
		var wide := line.x * line.x + line.z * line.z
		over = maxf(over, line.y - sqrt(maxf(1.0, leg * leg - wide)))
	return SOFT * log(1.0 + exp(clampf(over / SOFT, -20.0, 20.0))) if over < 2.0 else over


## A model kneels properly: knees under her hips, shins flat, face near the floor.
func _pose_rig(hip: Vector3, neck: Vector3, fwd: Vector3, hands: Array, ankles: Array, dt: float) -> void:
	var kneel := smoothstep(0.55, 1.0, crouch)
	var knees := smoothstep(0.0, 1.0, _by_knees) * smoothstep(0.0, 0.05, crouch)
	_turn_palms(hands, lerpf(kneel, maxf(smoothstep(0.55, 0.75, crouch), 0.7 * smoothstep(0.2, 0.34, crouch)), knees))
	rig.neck = 0.4 * (1.0 - kneel)  # or it would lift her face off the floor
	var toes := []
	var balls := []
	var low := _g - fwd * 3.5 + Vector3(0, rig.leg[0] + 0.7, 0)
	var way_down := _hip(0.0)
	var up_down := (_neck(0.0) - way_down - _stepped * Vector3(0.3, 0, 0.3)).normalized()
	way_down += _stepped * (1.0 - smoothstep(0.0, 0.4, crouch))
	hip = hip.lerp(low, kneel)
	var lean := fwd * maxf(0.0, ARM * 2.0 - rig.arm_length()) * smoothstep(0.0, 1.0, lunge)
	neck += lean
	var stands: Array[Transform3D] = [foot_frame(0), foot_frame(1)]
	for i in 2:
		var side := _side() * (1.7 if i == 1 else -1.7)
		var frame := stands[i]
		var foot := frame.basis.get_rotation_quaternion()
		toes.append(Basis(foot.slerp(Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, -2.6), kneel)))
		# Toes stay on the floor while the heel comes up, and hang loose in the air,
		# but not where they could hang into your eyes.
		var loose := clampf(_f[i].y / 0.3, 0.0, 1.0) if toes_still[i] else clampf(_f[i].y / 0.8, 0.0, 1.0) * 0.6
		balls.append(toes[i] * Basis(Vector3.RIGHT, maxf(0.0, _roll[i]) * (1.0 - loose) * (1.0 - kneel)))
		ankles[i] = frame * Vector3(0, rig.ankle_height * rig.squash(_press[i]).y, 1.1)
		if foot_lay[i] != null:
			toes[i] = foot_lay[i]
			balls[i] = foot_lay[i]
			continue
		if crouch == 0.0:
			continue
		var stand: Vector3 = ankles[i]
		ankles[i] = ankles[i].lerp(Vector3(hip.x, 0.68 + 1.4 * sin(PI * kneel), hip.z) + side - fwd * rig.leg[1], kneel)
		# On the way the toes swing round under her, so the foot has to leave the floor.
		ankles[i].y += 1.5 * sin(PI * pow(kneel, 0.7))
		if knees > 0.0:
			var leg := _leg_down(i, frame, low, fwd)
			var from := frame * Vector3(0, rig.ankle_height, 1.1)
			ankles[i] = ankles[i].lerp((leg[0] as Vector3) + (stand - from) * (1.0 - smoothstep(0.0, 0.2, crouch)), knees)
			var turned: Quaternion = leg[1]
			toes[i] = Basis((toes[i] as Basis).get_rotation_quaternion().slerp(turned, knees))
			balls[i] = Basis((balls[i] as Basis).get_rotation_quaternion().slerp(turned * Quaternion(Vector3.RIGHT, leg[2]), knees))
	var up := (neck - hip).normalized()
	var drop := clampf((2.0 - hip.y) / rig.torso, -0.9, 0.9)
	up = up.slerp(fwd * sqrt(1.0 - drop * drop) + Vector3.UP * drop, kneel)
	if knees > 0.0:
		var from := atan2(up_down.dot(fwd), up_down.y)
		var tilt := lerpf(from, _lean_down(), _along(DOWN_LEAN, crouch))
		up_down = (fwd * sin(tilt) + Vector3.UP * cos(tilt) + _side() * up_down.dot(_side()) * (1.0 - crouch)).normalized()
		way_down += (_side() * _along(DOWN_SIDE, crouch) - fwd * _along(DOWN_BACK, crouch))
		way_down.y = lerpf(way_down.y, low.y, _along(DOWN_HIP, crouch))
		hip = hip.lerp(way_down, knees)
		up = up.slerp(up_down, knees)
		var swing := Quaternion(Vector3.UP, _along(DOWN_TURN, crouch) * knees)
		rig.pelvis = swing * rig.pelvis
	hip += lean * lerpf(0.4, 1.0, kneel)
	hip.y -= _leg_room(hip, ankles) * (1.0 - smoothstep(0.0, 0.5, crouch)) * (1.0 - sit) * (1.0 - lounge)
	if lie > 0.0 and knees > 0.0:
		var down := _go_down(dt, hip, up, low_knees(), fwd)
		hip = down[0]
		up = down[1]
	for i in 2:
		# Each knee bends forward from the line between her hip and her ankle.
		var line: Vector3 = ankles[i] - hip - _side() * (1.7 if i == 1 else -1.7)
		rig.knee_ways[i] = _side().cross(line.normalized())
		if knees_out > 0.0:
			var out := _side() * (1.0 if i == 1 else -1.0) + Vector3.UP * 0.25
			rig.knee_ways[i] = (rig.knee_ways[i] as Vector3).lerp(out, knees_out * lounge).normalized()
		if crossed[i] > 0.0:
			var aside := _side() * (1.0 if i == 1 else -1.0)
			rig.knee_ways[i] = (rig.knee_ways[i] as Vector3).lerp(aside, crossed[i] * lounge).normalized()
	hip = _bridge(hip, hands, dt)
	rig.pose(hip, up, _flat_forward(up), Basis(_head.quaternion), hands, ankles, toes, balls,
		fwd.lerp(Vector3.DOWN + fwd * 0.3, kneel), _elbows)


# --- With her face on the floor -------------------------------------------

## Between her knees when she is on all fours, in layout units.
func low_knees() -> Vector3:
	return ground / K - _forward() * 3.5 + Vector3(0, 0.7, 0)


## From her neck to a part of her face, as her head is turned at rest.
func _of_face(part: String) -> Vector3:
	var back := Basis(_head.quaternion).inverse()
	match part:
		"eye":
			return back * (rig.eye(1) - rig.joint("head")) if rig.has_eyes() else Vector3(-0.7, 1.5, -1.3)
		"mouth", "chin":
			return back * (rig.mouth().origin - rig.joint("head"))
	return Vector3(0, 1.0, -1.0)


## Hips and back for wherever her head has to be: [hips, up]. Her thighs and her back are two
## bones between her knees and her neck. Nothing here is ever quite still: she breathes, puts
## her weight on the other knee and settles her head.
func _go_down(dt: float, hip: Vector3, up: Vector3, knees: Vector3, fwd: Vector3) -> Array:
	var t := smoothstep(0.0, 1.0, lie)
	var rel: Vector3 = rig._rest.head.origin - (rig._rest.leftUpperLeg.origin + rig._rest.rightUpperLeg.origin) / 2.0
	var long := rel.length()
	var high := hip + up * rel.y - _flat_forward(up) * rel.z
	var stir := restless * t
	var breath := sin(_clock * 1.5)
	var way := gap_way.normalized()
	# Left cheek down: the top of her head goes to her left.
	var roll := -cheek * (1.42 + 0.03 * stir * sin(_clock * 0.61))
	var pitch := 0.03 * stir * sin(_clock * 0.83 + 1.0)
	var face := Basis(way, roll) * Basis.looking_at(way) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, 0.04 * stir * sin(_clock * 0.47))
	_face_low = face.get_rotation_quaternion()
	_head_low = face.get_rotation_quaternion() if dt >= 1.0 or lie < 0.02 else _head_low.slerp(face.get_rotation_quaternion(), 1.0 - exp(-dt * 4.0 * gap_haste))
	var seen := _head.quaternion
	_head.quaternion = _head.quaternion.slerp(_head_low, t)
	var goal := gap / K
	var neck_at := goal - Basis(_head_low) * _of_face_at(gap_part, seen) + _gap_by
	neck_at += Vector3(0, 0.05 * breath * (1.0 - cheek * 0.7), 0) * stir
	if dt >= 1.0 or lie < 0.02:
		_neck_low = neck_at
		_neck_speed = Vector3.ZERO
	for n in 3:
		var was := _neck_low[n]
		_neck_low[n] = _spring(was, _neck_speed[n], neck_at[n], 4.2 * gap_haste, dt)
		_neck_speed[n] = (_neck_low[n] - was) / dt if dt < 1.0 else 0.0
	var at := high.lerp(_neck_low, t)
	at.y += 0.35 * sin(PI * t) * float(lie < 1.0)
	var side := _side() * (0.35 * sin(_clock * 0.37) + 0.15 * sin(_clock * 0.91)) * stir
	hip = Rig.bend(knees + side * 0.4, at, rig.leg[0], long, Vector3.UP - fwd * 0.6) + side
	var line := (at - hip).normalized()
	up = (line * rel.y + _flat_forward(line) * rel.z).normalized()
	# Her shoulders turn a part of the way her face has to, so that it isn't all in her neck.
	var turn := fwd.signed_angle_to(way * Vector3(1, 0, 1), Vector3.UP)
	rig.chest = rig.chest * Quaternion(Vector3.UP, clampf(turn * 0.28, -0.45, 0.45) * t) * Quaternion(Vector3.RIGHT, 0.02 * breath * stir)
	rig.neck = lerpf(rig.neck, 0.45, t)
	return [hip, up]


func _of_face_at(part: String, _turn: Quaternion) -> Vector3:
	if not _face_parts.has(part):
		_face_parts[part] = _of_face(part)
	return _face_parts[part]


var _face_parts := {}
var _face_low := Quaternion.IDENTITY
var _probe_dir := Vector3.LEFT
var _parting := 0.0  # her hair, brushed away from that eye


## Once she is there: what is left between that part of her face and where it should be.
func _settle_low(dt: float) -> void:
	if lie < 0.6:
		_gap_by = _gap_by.lerp(Vector3.ZERO, minf(1.0, dt * 2.0))
		return
	var is_at := rig.joint("head") + Basis(_head.quaternion) * _of_face_at(gap_part, _head.quaternion)
	# Only what is left once she has arrived. Added up on the way it would send her through the floor.
	if _neck_speed.length() > 1.0 or _head.quaternion.angle_to(_head_low) > 0.1 or _head_low.angle_to(_face_low) > 0.1:
		return
	_gap_by = (_gap_by + (gap / K - is_at).limit_length(1.0) * minf(1.0, dt * 1.1) * smoothstep(0.6, 1.0, lie)).limit_length(0.9)


## A palm on the floor. It only moves by being lifted and put down somewhere else.
func _laid(i: int, target: Vector3, dt: float) -> Vector3:
	if lie <= 0.0 and plant[i] == null and _lay_t[i] >= 1.0 or crouch < 0.9:
		_lay[i] = target
		_lay_to[i] = target
		_lay_t[i] = 1.0
		return target
	var goal: Vector3 = target if plant[i] == null else (plant[i] as Vector3) / K + Vector3(0, 0.82, 0)
	if goal.distance_to(_lay_to[i]) > 0.25 and _lay_t[i] >= 1.0:
		_lay_from[i] = _lay[i]
		_lay_to[i] = goal
		_lay_t[i] = 0.0
	if _lay_t[i] < 1.0:
		_lay_t[i] = minf(1.0, _lay_t[i] + dt / clampf(_lay_from[i].distance_to(_lay_to[i]) * 0.16 + 0.35, 0.4, 1.3))
		var t := smoothstep(0.0, 1.0, _lay_t[i])
		_lay[i] = _lay_from[i].lerp(_lay_to[i], t) + Vector3(0, 0.9 * sin(PI * t), 0)
	return _lay[i]


## Her left hand on the ridge of a roof, from above.
func _hold_lid(target: Vector3, dt: float) -> Vector3:
	_lids = 1.0 if dt >= 1.0 and lid != null else move_toward(_lids, float(lid != null), dt * 1.0)
	if rig == null or _lids <= 0.0 or not rig.left_grip.ready:
		if rig != null and rig.hands[0] != null:
			rig.hands[0] = null
			rig.firm[0] = 0.0
		return target
	if lid != null:
		_lid_at = lid / K
	var t := smoothstep(0.0, 1.0, _lids)
	# Her thumb on the side that is nearer to her.
	var thumb := lid_along.cross(Vector3.UP).normalized()
	if thumb.dot(-_forward() + _side() * 0.8) < 0.0:
		thumb = -thumb
	var turn := rig.hand_turn(thumb, Vector3.DOWN + _forward() * 0.35 + _side() * 0.25, rig.left_grip).get_rotation_quaternion()
	_lid_turn = turn if _lids < 0.05 or dt >= 1.0 else _lid_turn.slerp(turn, minf(1.0, dt * 6.0))
	rig.hands[0] = Basis(Quaternion.IDENTITY.slerp(_lid_turn, t))
	rig.firm[0] = t
	return _over_edge(target, _lid_at - _lid_turn * rig.left_grip.at, t)


## Where the fingers of her left hand meet, in the world.
func lid_point() -> Vector3:
	if rig == null or not rig.left_grip.ready:
		return _hands[0].global_position
	var turn := (rig._to_rig * rig.skeleton.get_bone_global_pose(rig.bones.leftHand)).basis.orthonormalized() \
		* (rig._rest.leftHand.basis as Basis).orthonormalized().inverse()
	return (rig.joint("leftHand") + turn * rig.left_grip.at) * K


## What lies on her open hand, 0 left or 1 right, lies here, in metres.
func open_palm(i: int) -> Vector3:
	var side: String = ["left", "right"][i]
	if rig == null:
		return fist_at[i] if fist_at[i] != null else _hands[i].global_position
	return (rig.joint(side + "Hand") + rig.floor_turns[i] * rig.flat_hand(Vector3.FORWARD, Vector3.UP, i).inverse() * Vector3(0, 0.52, -0.55 * rig.hand_length())) * K


## Her right hand from the floor to the hole and flat through it, fingers first.
func _reach_in(target: Vector3, dt: float) -> Vector3:
	_probes = move_toward(_probes, float(probe != null), dt * 0.9)
	if rig == null or _probes <= 0.0:
		_probe_by = Vector3.ZERO
		_probe_dir = probe_way.normalized()
		return target
	if probe != null:
		_probe_at = probe / K
		_probe_dir = _probe_dir.slerp(probe_way.normalized(), minf(1.0, dt * 5.0)).normalized()
	var way := _probe_dir
	var t := smoothstep(0.0, 1.0, _probes)
	var turn := rig.flat_hand(way, probe_palm)
	var long := rig.hand_length()
	var tip := way * long
	if probe_one:
		# Its tip isn't quite straight ahead of her wrist.
		var hand := (rig._to_rig * rig.skeleton.get_bone_global_pose(rig.bones.rightHand)).basis.orthonormalized() * (rig._rest.rightHand.basis as Basis).orthonormalized().inverse()
		if probe != null:
			_probe_tip = hand.inverse() * (rig.fingertip() - rig.joint("rightHand"))
		tip = turn * _probe_tip
	elif probe_pads:
		# Bent at rest, her fingers end well in front of her palm.
		var hand := (rig._to_rig * rig.skeleton.get_bone_global_pose(rig.bones.rightHand)).basis.orthonormalized() * (rig._rest.rightHand.basis as Basis).orthonormalized().inverse()
		if probe != null:
			_probe_tip = _probe_tip.lerp(hand.inverse() * (rig.finger_pads() - rig.joint("rightHand")), minf(1.0, dt * 6.0) if _probe_tip != Vector3.ZERO else 1.0)
		var face := probe_palm.normalized()
		tip += face * (turn * _probe_tip).dot(face)
	var wrist := _probe_at + _probe_by - tip
	if _probes >= 1.0 and probe != null:
		var miss: Vector3 = _probe_at - (rig.joint("rightHand") + tip)
		_probe_by = (_probe_by + miss * minf(1.0, dt * 4.0)).limit_length(1.5)
	_probe_turn = turn.get_rotation_quaternion() if _probes < 0.05 else _probe_turn.slerp(turn.get_rotation_quaternion(), minf(1.0, dt * 8.0))
	# Straight on to holding you, or back to where it lay.
	var other: Basis = rig.hands[1] if _holds > 0.0 and rig.hands[1] != null else rig.floor_turns[1]
	rig.hands[1] = Basis(other.get_rotation_quaternion().slerp(_probe_turn, t))
	rig.firm[1] = maxf(t, rig.firm[1] if _holds > 0.0 else 0.0)
	if lie <= 0.0:
		return _over_edge(target, wrist, t)
	return target.lerp(wrist, t) + Vector3(0, 1.0 * sin(PI * t) * (1.0 - _holds), 0)


## The end of her right hand with its fingers straight, in the world.
func fingertips_flat() -> Vector3:
	if rig == null:
		return _hands[1].global_position
	return (rig.joint("rightHand") + Basis(_probe_turn) * rig.flat_hand(Vector3.LEFT).inverse() * Vector3.LEFT * rig.hand_length()) * K


## How far you have to come nearer for her fingers to meet at `at`. Her back is up before
## her knees are, and then her arm doesn't reach the floor any more.
func out_of_reach(at: Vector3, gently := true) -> Vector3:
	if rig == null or grasp == null:
		return Vector3.ZERO
	var wrist: Vector3 = at / K + _sent[2] - (grasp as Vector3) / K
	var way: Vector3 = rig.joint("rightUpperArm") - wrist
	# It starts gently, or her fingers would lag behind you in that moment and touch your eyes.
	var soft := rig.arm_length() * (0.06 if gently else 0.0001)
	var over := way.length() - rig.arm_length() * 0.97
	return way.normalized() * (0.0 if over < -soft else (over + soft) * (over + soft) / (4.0 * soft) if over < soft else over) * K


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
	const ON_YOU := 2.6  # with her weight on that foot
	var upright := (1.0 - smoothstep(0.0, 0.5, crouch)) * (1.0 - sit) * (1.0 - lounge)
	var want := Vector3.ZERO
	for i in 2:
		var to := (_f[i] - _g) * Vector3(1, 0, 1)
		var over := maxf(0.0, to.length() - (EASY if foot_lay[i] == null else ON_YOU)) * upright * float(foot_lay[i] == null or (foot_lay[i] as Basis).y.y > 0.7)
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


func _hip(low := crouch) -> Vector3:
	return _g + Vector3(0, lerpf(lerpf(lerpf(HIP, 6.0, low), 10.8, sit), 2.6, lounge) - _dip - 0.55 * _shake * (1.0 - sit) * (1.0 - lounge), 0) \
		- _forward() * (low * 6.0 + bend * 1.6 + squat * 0.35 - bow * lounge * _strain * 2.6) + _side() * _sway + Vector3.DOWN * squat


func _neck(low := crouch) -> Vector3:
	# Nobody sits down or gets up with a straight back: her weight has to stay over her feet.
	var over := 0.5 * pow(sin(PI * sit), 2.0) + 0.6 * pow(sin(PI * lounge), 2.0)
	var lean := low * 1.75 + 0.05 + bow * lounge * (1.1 + _strain * 0.3) + over + bend * BOW
	return _hip(low) + (Vector3.UP * cos(lean) + _forward() * sin(lean)) * (TORSO + 0.8) - _side() * _sway * 0.6  # the head stays closer to the middle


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
