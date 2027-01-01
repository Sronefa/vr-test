class_name OwnBody
extends Node3D
## Your own body, seen from inside: a character model that follows your head and
## hands. The headset only knows where those three are, so the rest is worked out:
## the spine bends under the head, arms reach for the controllers, and the feet
## stay planted on the floor until you have moved far enough to take a step.
## What can be hit follows the same joints: see parts().

const SET_BACK := 0.1  # the body sits a little behind your eyes, as part of the torso's length
const LEAN_BACK := 0.26  # and further back when you look down, or your chest would hide your legs
const STRETCH := 1.04
const SLACK := 0.985  # legs of someone standing at ease
const STEP_AT := 0.16  # how far a foot may trail before it steps
const TURN_AT := 0.6  # radians the head turns before the body follows
const STEP_TIME := 0.26
const STROLL := 0.3  # m/s from which your legs swing in a rhythm
const STRIDE := {0.0: 0.7, 2.2: 1.5, 5.5: 2.7}  # metres from one landing of a foot to its next, by speed
const PLANTED := Vector2(0.6, 0.36)  # how much of that a foot is on the floor, walking and running
const HEEL_UP := Vector2(0.85, 1.0)  # radians just before the toes push off, walking and running
const TOES_UP := Vector2(0.38, 0.12)  # and as the heel lands
const KICK := Vector2(0.11, 0.3)  # metres the ankle comes up behind you
const LIMBS := [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]
const BARS_AT := 0.13  # from the wrist up the arm, for someone 1.6 m tall
const SIDES := ["left", "right"]
const HEAD_PARTS := ["head", "face", "eyes", "hair", "collar"]
## What the shader paints on clothes alone, and on skin alone.
const ONLY_ON := [["wear"], ["pale", "bruise", "sick", "scars"]]
const MESS := preload("res://shaders/mess.gdshader")

var rig: Rig
var heading := Vector3.FORWARD  # where the chest faces; it lags behind the head
var tall := 1.45  # your own eye height, learned while you stand
var _leans := Transform3D.IDENTITY  # around your eyes, as Player.leaning
var _eye := Vector3.ZERO  # from the head joint to between the eyes, at rest
var _spine: Array[String] = []  # roles from the lowest back bone up to the neck
var _wrists: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]  # hand frames at rest
var _over: Array[float] = [0.055, 0.055]  # from the bone to the outside of the sleeve, where the bars sit
var _palm: Array[float] = [0.09, 0.09]  # from wrist to the middle of the palm
var _feet: Array[Foot] = [Foot.new(), Foot.new()]
var _aside := 0.0  # radians your trunk bends to the right
var _air := 0.0  # where you are in a breath, in radians
var _chest := 0.0  # radians your ribs are lifted
var _leaning := Vector3.ZERO  # how far looking down pushes the trunk back
var _crawl := 0.0
var _gait := 0.0  # where you are between two landings of your left foot, 0 to 1
var _pace := 0.0  # 0 standing, 1 walking
var _rush := 0.0  # 0 walking, 1 running
var _hips := Vector3.ZERO  # how walking moves your pelvis: roll, turn and drop
var _low_time := 0.0
var _crushed: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _shapes := {}  # limb index: [[mesh, shape index]]
var wear := 0.0  # 0 to 1, how many days the clothes have been through
var pale := 0.0
var _coats: Array[ShaderMaterial] = []  # the second coat of paint: for clothes and for skin
var _dressed := {}  # mesh: its coat
var _painted := {}  # what was last sent to the shader
var _splints: Array[Node3D] = []
var _bell: Node3D
var _collar: Node3D
var _frills: Node3D
var _started := false
var _shoes: Array[Array] = [[], []]  # meshes that are a shoe, left and right
var _bare: Array[Array] = [[], []]  # what is under it, if the model keeps that apart
var _loose: Array[Node3D] = []  # the same shoes off your feet
var _was_prone := false
var _hang_lean := 0.12
var _kick := 0.0  # 1 with your legs stretched out in front of you
var _was_at := Vector3.ZERO
var _folded: Array[MeshInstance3D] = []  # what hangs on your head and is never drawn
var _face: Skeleton3D  # the same once more, for pictures
var _parts := []  # see parts(), until the body moves again


class Foot:
	var at := Vector3.ZERO  # ankle
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var yaw := 0.0
	var yaw_from := 0.0
	var yaw_to := 0.0
	var time := 1.0  # 0 to 1 through a step
	var pitch := 0.0  # radians: the heel comes up below zero, the toes above
	var lift := 0.0
	var drag := false


## Null if there is no model for the player.
static func create() -> OwnBody:
	Rig.last_error = ""
	var who := Character.wearing()
	var found := Rig.load_character(who) if who != null else null
	if found == null:
		return null
	var body := OwnBody.new()
	body.top_level = true
	body.rig = found
	body.add_child(found)
	body._learn()
	return body


func _learn() -> void:
	var sk := rig.skeleton
	rig.learn_back()
	_spine = rig.spine
	var eyes := Vector3.ZERO
	var count := 0
	for i in sk.get_bone_count():
		var low := sk.get_bone_name(i).to_lower()
		var up := sk.get_bone_parent(i)
		if up == rig.bones.head and "eye" in low and "brow" not in low and "lid" not in low:
			rig.bones["eye%d" % count] = i
			count += 1
		for k in 2:
			if up == rig.bones[SIDES[k] + "LowerArm"] and ("roll" in low or "twist" in low):
				rig.bones[SIDES[k] + "Roll"] = i
	rig._measure()
	for i in count:
		eyes += rig._rest["eye%d" % i].origin / count
	_eye = eyes - rig._rest.head.origin if count > 0 else Vector3(0, 0.17, -0.17) * rig.torso
	_eye.x = 0.0
	_eye.z -= SET_BACK * rig.torso
	for k in 2:
		_learn_hand(k)
	_fold_head()
	_find_shapes()
	_find_clothes()
	_find_shoes()
	_fit()
	rig.wear()
	for k in 2:
		_over[k] = _sleeve(k)


## Which way the fingers, the thumb and the palm point at rest.
func _learn_hand(k: int) -> void:
	var sk := rig.skeleton
	var hand: Vector3 = rig._rest[SIDES[k] + "Hand"].origin
	var tips := {}
	for i in sk.get_bone_count():
		if not rig._is_under(i, rig.bones[SIDES[k] + "Hand"]) or i == rig.bones[SIDES[k] + "Hand"]:
			continue
		var low := sk.get_bone_name(i).to_lower()
		for f: String in ["index", "middle", "pinky", "little", "thumb"]:
			# The first joint found is the knuckle, because parents come first.
			if f in low and "palm" not in low and not tips.has(f):
				tips[f] = (rig._to_rig * sk.get_bone_global_rest(i)).origin
	var fingers: Vector3 = hand - rig._rest[SIDES[k] + "LowerArm"].origin
	if tips.has("middle"):
		fingers = tips.middle - hand
		_palm[k] = fingers.length() * 0.85
	var thumb := Vector3.FORWARD
	var little: Vector3 = tips.get("pinky", tips.get("little", Vector3.INF))
	if tips.has("index") and little != Vector3.INF:
		thumb = tips.index - little
	elif tips.has("thumb"):
		thumb = tips.thumb - hand
	_wrists[k] = Transform3D(_hand_frame(fingers, thumb), Vector3.ZERO)


static func _hand_frame(fingers: Vector3, thumb: Vector3) -> Basis:
	var f := fingers.normalized()
	var t := (thumb - f * thumb.dot(f)).normalized()
	return Basis(f, t, f.cross(t))


## How far the back of the forearm stands out from the bone where the bars sit, clothes and all.
func _sleeve(k: int) -> float:
	var hand: Vector3 = rig._rest[SIDES[k] + "Hand"].origin
	var up_arm: Vector3 = (rig._rest[SIDES[k] + "LowerArm"].origin - hand).normalized()
	var back := _wrists[k].basis.z * (-1.0 if k == 0 else 1.0)
	back = (back - up_arm * back.dot(up_arm)).normalized()
	var across := back.cross(up_arm)
	var size := tall / 1.6
	var most := 0.02 * size
	for point in rig.skin_of(SIDES[k] + "LowerArm"):
		var p := point - hand
		if absf(p.dot(up_arm) - BARS_AT * size) < 0.033 * size and absf(p.dot(across)) < 0.035 * size:
			most = maxf(most, p.dot(back))
	return most


## You look out of the head, so nothing that hangs on it is drawn, nor a collar
## that would sit right under your eyes.
func _fold_head() -> void:
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null:
			continue
		if String(m.name).to_lower() in HEAD_PARTS:
			m.visible = false
			_folded.append(m)
			continue
		var on_head := {}
		for i in m.skin.get_bind_count():
			var bone := m.skin.get_bind_bone(i)
			if bone < 0:
				bone = rig.skeleton.find_bone(m.skin.get_bind_name(i))
			on_head[i] = rig._is_under(bone, rig.bones.head)
		var other := 0.0
		var all := 0.0
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_BONES] == null:
				continue
			var bones_: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			for i in range(0, bones_.size(), 7):
				all += weights[i]
				if not on_head.get(bones_[i], false):
					other += weights[i]
		if all > 0.0 and other / all < 0.02:
			m.visible = false
			_folded.append(m)


## A camera that you hold sees your head, and you still don't: this is a second one, as you
## stand now, on a layer that only such cameras look at.
func show_face(on: bool) -> void:
	if on and _face == null:
		_face = Skeleton3D.new()
		for i in rig.skeleton.get_bone_count():
			_face.add_bone(rig.skeleton.get_bone_name(i))
			_face.set_bone_rest(i, rig.skeleton.get_bone_rest(i))
		for i in rig.skeleton.get_bone_count():
			_face.set_bone_parent(i, rig.skeleton.get_bone_parent(i))
		add_child(_face)
		for m in _folded:
			var twin := MeshInstance3D.new()
			twin.mesh = m.mesh
			twin.skin = m.skin
			twin.material_override = m.material_override
			twin.material_overlay = m.material_overlay
			for s in m.get_surface_override_material_count():
				twin.set_surface_override_material(s, m.get_surface_override_material(s))
			twin.layers = Layers.PICTURE
			twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_face.add_child(twin)
			twin.skeleton = NodePath("..")
	if _face == null:
		return
	_face.visible = on
	if not on:
		return
	_face.global_transform = rig.skeleton.global_transform
	for i in rig.skeleton.get_bone_count():
		_face.set_bone_pose(i, rig.skeleton.get_bone_pose(i))
	_face.set_bone_pose_scale(rig.bones.head, Vector3.ONE)


## Models made for this game carry a flattened shape for every limb.
func _find_shapes() -> void:
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		for i in m.get_blend_shape_count():
			var shape := String((m.mesh as ArrayMesh).get_blend_shape_name(i)).to_lower()
			for k in 4:
				if shape == ["crushed_l_arm", "crushed_r_arm", "crushed_l_leg", "crushed_r_leg"][k]:
					if not _shapes.has(k):
						_shapes[k] = []
					_shapes[k].append([m, i])


## Blood and other filth is painted over skin and clothes, but only on models that
## say where each point sits on the body (a second and third UV map).
func _find_clothes() -> void:
	for on_skin: float in [0.0, 1.0]:
		var coat := ShaderMaterial.new()
		coat.shader = MESS
		coat.set_shader_parameter("on_skin", on_skin)
		_coats.append(coat)
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if m.visible and m.mesh.get_surface_count() > 0:
			var a := m.mesh.surface_get_arrays(0)
			if a[Mesh.ARRAY_TEX_UV2] != null and a[Mesh.ARRAY_CUSTOM0] != null:
				var kind := AnimeLook.kind_of(m.mesh.surface_get_material(0).resource_name)
				_dressed[m] = _coats[1 if kind == AnimeLook.Kind.SKIN else 0]
	for k in 4:
		var splint := Node3D.new()
		var wide := 0.047 if k < 2 else 0.058
		for x: float in [-1.0, 1.0]:
			var stick := Toon.box(Vector3(0.012, 0.21, 0.018), Toon.mat(Color("d9b27c"), 0.002))
			stick.position.x = x * wide
			splint.add_child(stick)
		for y: float in [-0.085, -0.073, 0.0, 0.012, 0.073, 0.085]:
			var ring := PackedVector3Array()
			for n in 21:
				var a := TAU * n / 20.0
				ring.append(Vector3(cos(a) * (wide + 0.009), y + 0.004 * sin(a), sin(a) * (wide + 0.002)))
			splint.add_child(Toon.mesh(Carry.tube(ring, 0.0045), Toon.mat(Color("e0405a"), 0.0015)))
		splint.visible = false
		add_child(splint)
		_splints.append(splint)


func _fit() -> void:
	# Eye height of the model as it stands now, against yours.
	var now: float = rig._rest.head.origin.y + _eye.y
	var by := tall * SLACK / now
	if absf(by - 1.0) < 0.004:
		return
	rig.fit(rig._hip_height() * by)
	_eye *= by
	for k in 2:
		_palm[k] *= by
		_over[k] *= by


## Learns how tall you stand, so that the legs are neither bent nor too short.
func _measure(eye_height: float, dt: float) -> void:
	if eye_height > tall:
		tall = minf(tall + dt * 0.25, minf(eye_height, 2.1))
		_low_time = 0.0
	elif eye_height < tall - 0.12 and eye_height > 1.0:
		# Someone who plays sitting down stays low for good.
		_low_time += dt
		if _low_time > 45.0:
			tall = eye_height
			_low_time = 0.0
	else:
		_low_time = 0.0
	_fit()


## At once, with no steps: after being put somewhere else.
func settle(facing: Vector3) -> void:
	heading = facing
	_started = false


func follow(player: Player, dt: float) -> void:
	_parts = []
	_breathe(player, dt)
	var eye := player.camera.global_transform
	# Stuck to something that tilts, all of you is built level and then leaned over as one.
	var level := player.leaning.inverse()
	var head_turn := (level * eye.basis).orthonormalized()
	var head := eye.origin - head_turn * _eye
	var down := 0.0 if player.prone or player.rest.on and player.rest.trunk() in [Pose.Trunk.LIE, Pose.Trunk.BACK] else smoothstep(0.4, 0.95, head_turn.z.y)
	_leaning = -heading * down * LEAN_BACK * rig.torso
	head += _leaning
	if player.prone and not player.trampled:
		# Looking back over a shoulder, it gets out of the way.
		var look := player.facing()
		var back := smoothstep(0.1, -0.7, look.dot(heading))
		var side := heading.cross(Vector3.UP)
		head += (Vector3.DOWN * 0.1 - side * signf(look.dot(side)) * 0.16) * back
	var under := _floor_under(player.global_position, 0.3)
	var floor_y := under if under != INF else player.global_position.y
	var thick := lerpf(1.0, 0.35, player.flattened)
	transform = Transform3D(Basis.from_scale(Vector3(1.0, thick, 1.0)), Vector3(0, floor_y * (1.0 - thick), 0))
	_leans = Transform3D(player.leaning, eye.origin - player.leaning * eye.origin)
	if player.leaning != Basis.IDENTITY:
		transform = _leans * transform
	_turn_body(player, dt)
	var grounded := (player.is_on_floor() or under != INF) and not player.held
	var sits := player.rest.low() and player.driving == null
	var pose := player.rest.now
	_stride(player, grounded and not player.prone and not sits, dt)
	head.y -= _hips.z
	# Picked up from the floor, your legs swing down under you.
	_hang_lean = move_toward(_hang_lean, lerpf(0.12, 1.5, player.dive) - 0.75 * player.legs_up, dt * 2.6) if player.held else (1.35 if player.prone else 0.12)
	_kick = move_toward(_kick, player.legs_up if player.held else 0.0, dt * 1.6)
	if grounded and not player.prone and not player.crouched and not player.is_pinned and not sits:
		_measure(eye.origin.y - floor_y, dt)
	if player.driving != null:
		_sit_in(player.driving, player, head, head_turn)
	elif player.trampled:
		_lie_back(head, head_turn, floor_y)
	elif sits and player.rest.trunk() == Pose.Trunk.LIE:
		_lie(player, head, head_turn, floor_y)
	elif sits and player.rest.trunk() == Pose.Trunk.BACK:
		_lie_back(head, head_turn, floor_y)
	elif sits:
		_sit(player, head, head_turn, floor_y)
	elif player.prone:
		_lie(player, head, head_turn, floor_y)
	else:
		_stand(player, head, head_turn, floor_y, grounded)
	for k in 2:
		_arm(player, k, dt)
	if player.driving != null:
		_drive(player.driving, player)
	elif player.trampled:
		_stretch_legs(player, floor_y)
	elif pose != null and not pose.walks:
		_pose_legs(player)
	elif sits:
		_fold_legs(player)
	elif player.prone:
		_trail_legs(player, floor_y, dt)
	elif grounded:
		_walk_legs(player, floor_y, dt)
	else:
		_dangle_legs(player, dt)
	_show_shoes(player.rest)
	_leave_out(player.health)
	_shorten()
	rig.hide_head()
	rig._follow()
	rig._center.position = rig.joint("hips")
	rig._center.rotation.y = lerp_angle(rig._center.rotation.y, atan2(-heading.x, -heading.z), minf(1.0, dt * 12.0))
	rig.blow(floor_y, player.velocity * Vector3(1, 0, 1))
	if not _started:
		rig.settle(atan2(-heading.x, -heading.z))
	_parts = []
	_started = true
	_was_prone = player.prone
	_was_at = player.global_position
	_show_wounds(player.health, dt, player.cold)
	_show_marks(player.marks)


## Slow and shallow when you are calm, fast and deep when you are exhausted or afraid.
## A hand over your mouth holds it.
func _breathe(player: Player, dt: float) -> void:
	var hard := clampf(maxf(player.out_of_breath, player.dread * 0.6), 0.0, 1.0)
	if not player.mouth_covered:
		_air = fmod(_air + dt * lerpf(1.5, 6.5, hard), TAU)
	var deep := 0.0 if player.health.dead else lerpf(0.022, 0.06, hard)
	# In is quicker than out.
	var ribs := (0.5 + 0.5 * sin(_air + 0.35 * sin(_air))) * deep
	_chest = lerpf(_chest, _chest if player.mouth_covered else ribs, minf(1.0, dt * 12.0))


# --- Trunk ----------------------------------------------------------------

func _turn_body(player: Player, dt: float) -> void:
	if player.prone:
		heading = -player.prone_dir if player.trampled else player.prone_dir
		return
	if player.driving != null:
		heading = -Basis(Vector3.UP, player.driving.yaw() + player.driving.seat_yaw()).z
		return
	if player.rest.on:
		heading = player.rest.way
		return
	var want := player.facing()
	var off := heading.signed_angle_to(want, Vector3.UP)
	var going := Vector2(player.velocity.x, player.velocity.z).length()
	if not _started:
		heading = want
	elif absf(off) > TURN_AT or going > 0.4:
		# Walking lines the body up; standing, it only follows far enough to be comfortable.
		var goal := off if going > 0.4 else off - signf(off) * TURN_AT * 0.6
		heading = heading.rotated(Vector3.UP, goal * minf(1.0, dt * 7.0)).normalized()


func _stand(player: Player, head: Vector3, head_turn: Basis, floor_y: float, grounded: bool) -> void:
	var rest_head: float = rig._rest.head.origin.y
	var rest_hip := rig._hip_height()
	var y := head.y - floor_y
	var drop := maxf(0.0, rest_head - y)
	# Going down, the knees do most of the work and the back leans the rest.
	var hip_y := rest_hip - drop * 0.78 if grounded else y - rig.torso
	hip_y = maxf(hip_y, rest_hip * 0.2)
	var lean := acos(clampf((y - hip_y) / rig.torso, 0.2, 1.0))
	if not grounded:
		lean = _hang_lean
	lean += 0.1 * _rush * _pace
	_aside = 0.0
	if player.rest.on:
		# Reaching over to one side, your feet stay where they are.
		var off := (head - player.global_position).dot(heading.cross(Vector3.UP).normalized())
		_aside = asin(clampf(off / rig.torso, -0.6, 0.6))
	var twist := clampf(heading.signed_angle_to(player.facing(), Vector3.UP), -0.8, 0.8) * 0.5
	_bend_back(head, head_turn, lean, twist)
	_aside = 0.0


## From your hip joints to your eyes with a straight back.
func sitting_height() -> float:
	return rig.torso + _eye.y


## On the floor, bending from the hips when you lean toward your feet.
func _sit(player: Player, head: Vector3, head_turn: Basis, floor_y: float) -> void:
	var hip_y := floor_y + player.rest.seat() * tall / 1.6
	var lean := acos(clampf((head.y - hip_y) / rig.torso, 0.25, 1.0))
	var twist := clampf(heading.signed_angle_to(player.facing(), Vector3.UP), -0.8, 0.8) * 0.5
	_bend_back(head, head_turn, lean, twist)


## In the seat of a toy car, or stretched out on the bed of the van.
func _sit_in(car: Car, player: Player, head: Vector3, head_turn: Basis) -> void:
	if car.place in ["bed", "wreck"]:
		_lie_back(head, head_turn, car.bed_top())
		return
	var hip := car.global_transform * car.hip()
	var to := head - hip
	var ahead := to.dot(heading)
	var lean := clampf(atan2(ahead, maxf(0.05, to.y)), -1.5, 0.9)
	var twist := clampf(heading.signed_angle_to(player.facing(), Vector3.UP), -0.8, 0.8) * 0.4
	_bend_back(head, head_turn, lean, twist)


func _drive(car: Car, player: Player) -> void:
	if car.place in ["bed", "wreck"]:
		_stretch_legs(player, car.bed_top())
		return
	var side := heading.cross(Vector3.UP)
	var length: float = rig.leg[0] + rig.leg[1]
	for k in 2:
		var foot := _feet[k]
		var out := side * (1.0 if k == 1 else -1.0)
		var hip := _hip(k)
		var to := hip + heading * length * 0.94 + out * 0.03
		var toes := Basis.looking_at(heading)
		if car.place == "front":
			to = car.global_transform * ((car.cockpit.spots.pedal as Vector3) + Vector3(0.0 if k == 1 else -0.14, 0.0, 0.10))
			toes = toes * Basis(Vector3.RIGHT, 0.55 - 0.3 * (car.throttle if k == 1 else car.braking))
		elif car.place == "bench":
			to = hip + heading * length * 0.42 + Vector3.DOWN * length * 0.46
		# A longer leg than the car was made for bends more.
		if to.distance_to(hip) > length * 0.97:
			to = hip + (to - hip).normalized() * length * 0.97
		foot.at = to
		foot.time = 1.0
		foot.drag = true
		foot.yaw = atan2(-heading.x, -heading.z)
		_leg(k, to, toes, Vector3.UP + out * 0.15 + heading * 0.2)


## Leans the trunk forward, rounded like a real back, and hangs it under the head.
func _bend_back(head: Vector3, head_turn: Basis, lean: float, twist: float) -> void:
	var side := heading.cross(Vector3.UP).normalized()
	rig._turn("hips", Basis(Vector3.UP, _hips.y) * Basis(heading, _hips.x + _aside * 0.3) * _trunk(side, lean * 0.7, 0.0))
	var n := _spine.size()
	for i in n:
		var share := float(i + 1) / n
		# Your chest turns against your hips. The belly gives while the ribs come up.
		var swing := Basis(Vector3.UP, _hips.y * (1.0 - 1.6 * share)) * Basis(heading, _hips.x * (1.0 - 1.3 * share) + _aside * lerpf(0.4, 1.5, share))
		rig._turn(_spine[i], swing * _trunk(side, lean * lerpf(0.75, 1.3, share) + _chest * (1.0 - 2.6 * share), twist * share))
	if n > 1:
		# The neck bridges chest and head.
		var chest := _trunk(side, lean * 1.2, twist)
		rig._turn(_spine[n - 1], chest.slerp(head_turn, 0.4))
	rig._turn("head", head_turn)
	_hang(head)


func _trunk(side: Vector3, lean: float, twist: float) -> Basis:
	return Basis(side, -lean) * Basis(Vector3.UP, twist) * Basis.looking_at(heading)


## Moves the hips so that the head joint ends up exactly at `head`.
func _hang(head: Vector3) -> void:
	var sk := rig.skeleton
	var by := rig._to_rig.basis.inverse() * (head - rig.joint("head"))
	var at := sk.get_bone_global_pose(rig.bones.hips).origin + by
	var parent := sk.get_bone_parent(rig.bones.hips)
	if parent >= 0:
		at = sk.get_bone_global_pose(parent).affine_inverse() * at
	sk.set_bone_pose_position(rig.bones.hips, at)


func _lie(player: Player, head: Vector3, head_turn: Basis, floor_y: float) -> void:
	# Belly down, hips on the floor, chest a little raised to look ahead.
	var hip_y := floor_y + rig.torso * 0.24
	var rise := asin(clampf((head.y - hip_y) / rig.torso, -0.2, 0.7))
	var side := heading.cross(Vector3.UP).normalized()
	rig._turn("hips", _trunk(side, PI / 2.0 - rise * 0.2, 0.0))
	var n := _spine.size()
	for i in n:
		rig._turn(_spine[i], _trunk(side, PI / 2.0 - rise * lerpf(0.5, 1.7, float(i + 1) / n), 0.0))
	if n > 1:
		rig._turn(_spine[n - 1], _trunk(side, PI / 2.0 - rise * 1.6, 0.0).slerp(head_turn, 0.4))
	rig._turn("head", head_turn)
	_hang(head)


## On your back, propped up on your shoulders: all of you lies in front of your eyes.
func _lie_back(head: Vector3, head_turn: Basis, floor_y: float) -> void:
	var hip_y := floor_y + rig.torso * 0.2
	var rise := asin(clampf((head.y - hip_y) / rig.torso, 0.05, 0.75))
	var side := heading.cross(Vector3.UP).normalized()
	rig._turn("hips", _trunk(side, rise * 0.3 - PI / 2.0, 0.0))
	var n := _spine.size()
	for i in n:
		rig._turn(_spine[i], _trunk(side, rise * lerpf(0.5, 1.6, float(i + 1) / n) + _chest * 0.5 - PI / 2.0, 0.0))
	if n > 1:
		rig._turn(_spine[n - 1], _trunk(side, rise * 1.6 - PI / 2.0, 0.0).slerp(head_turn, 0.4))
	rig._turn("head", head_turn)
	_hang(head)


# --- Arms -----------------------------------------------------------------

## Shoulders rise a little with every breath.
func _lift_shoulder(k: int) -> void:
	var side: String = SIDES[k]
	var now := (rig._to_rig * rig.skeleton.get_bone_global_pose(rig.bones[side + "Shoulder"])).basis.orthonormalized()
	var up := Basis(heading, _chest * 1.6 * (1.0 if k == 0 else -1.0))
	rig._turn(side + "Shoulder", up * now * (rig._rest[side + "Shoulder"].basis as Basis).orthonormalized().inverse())


func _arm(player: Player, k: int, dt: float) -> void:
	var side: String = SIDES[k]
	var hand := player.hands[k]
	var usable := player.health.can_grip(k)
	var broken := player.health.fractured[BodyHealth.Part.L_ARM + k]
	var grip := hand.fingers()  # columns: along the fingers, to the thumb, their cross product
	var palm := grip.z * (1.0 if k == 0 else -1.0)
	var at: Vector3 = hand.global_position + hand.pushed if hand.trapped == null else hand.trapped
	if player.leaning != Basis.IDENTITY:
		at = _leans.affine_inverse() * at
		grip = player.leaning.inverse() * grip
		palm = player.leaning.inverse() * palm
	var wrist := at - grip.x * _palm[k] - palm * _palm[k] * 0.22
	if player.tremor > 0.0:
		var t := Time.get_ticks_msec() * 0.001 + k * 7.0
		wrist += Vector3(sin(t * 61.0), sin(t * 53.0 + 1.0), sin(t * 47.0 + 2.0)) * 0.006 * player.tremor
	if player.weak > 0.0 or not usable:
		# No strength left to hold the hand up: it hangs toward the palm.
		grip = Basis(grip.y, 0.9 * (player.weak if usable else 1.0) * (-1.0 if k == 0 else 1.0)) * grip
	var sk := rig.skeleton
	var reach: float = rig.arm[0] + rig.arm[1]
	var outward := heading.cross(Vector3.UP) * (1.0 if k == 1 else -1.0)
	if rig.bones.has(side + "Shoulder"):
		# The shoulder goes along when the arm is stretched out or up.
		var chest := sk.get_bone_parent(rig.bones[side + "Shoulder"])
		sk.set_bone_pose_rotation(rig.bones[side + "Shoulder"], sk.get_bone_rest(rig.bones[side + "Shoulder"]).basis.get_rotation_quaternion())
		_lift_shoulder(k)
		var root := rig.joint(side + "Shoulder")
		var from := rig.joint(side + "UpperArm")
		var need := clampf((from.distance_to(wrist) / reach - 0.75) * 1.6, 0.0, 0.45)
		if need > 0.0 and chest >= 0:
			var swing := Quaternion((from - root).normalized(), (wrist - root).normalized())
			var part := Basis(Quaternion.IDENTITY.slerp(swing, need))
			var turned := part * (rig._to_rig.basis.orthonormalized() * sk.get_bone_global_pose(rig.bones[side + "Shoulder"]).basis.orthonormalized())
			var rest_turn: Basis = (rig._rest[side + "Shoulder"].basis as Basis).orthonormalized()
			rig._turn(side + "Shoulder", turned * rest_turn.inverse())
	var start := rig.joint(side + "UpperArm")
	# Your real arms may be longer than the model's.
	var stretch := clampf(start.distance_to(wrist) / (reach * 0.985), 1.0, 1.3)
	for bone: String in [side + "LowerArm", side + "Hand"]:
		sk.set_bone_pose_position(rig.bones[bone], sk.get_bone_rest(rig.bones[bone]).origin * stretch)
	var lengths := [rig.arm[0] * stretch, rig.arm[1] * stretch]
	# The elbow hangs down and out, and swings with the way the hand is held.
	var elbow: Vector3 = wrist - grip.x * lengths[1]
	var pole := Vector3.DOWN + outward * 0.45 - heading * 0.35 + (elbow - (start + wrist) / 2.0) / reach * 1.6
	if player.rest.low() and player.rest.trunk() == Pose.Trunk.BACK:
		pole = outward + Vector3.UP * 0.4
	elif (player.prone or player.rest.low() and player.rest.trunk() == Pose.Trunk.LIE) and not player.trampled:
		pole = outward - heading * 0.3 + Vector3.UP * 0.1
	rig._reach(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, lengths, pole, Vector3.BACK)
	var turn := grip * _wrists[k].basis.inverse()
	rig._turn(side + "Hand", turn)
	if rig.bones.has(side + "Roll"):
		_roll_forearm(side, turn)
		if broken:
			# Between elbow and wrist, where nothing should bend.
			rig.skeleton.set_bone_pose_rotation(rig.bones[side + "Roll"], rig.skeleton.get_bone_pose_rotation(rig.bones[side + "Roll"]) * Quaternion(Vector3.RIGHT, 0.5))
	var closed := hand.closed()
	if not usable:
		closed = 0.12
	closed *= 1.0 - 0.8 * player.weak
	closed = lerpf(closed, 0.45, player.cold * 0.8)  # stiff
	rig.curl(side + "Hand", lerpf(rig.curled(side + "Hand"), lerpf(0.18, 1.15, closed), minf(1.0, dt * 18.0)))


## Spreads the twist of the wrist along the forearm, as the two bones in it do.
func _roll_forearm(side: String, hand_turn: Basis) -> void:
	var rest_axis: Vector3 = (rig._rest[side + "Hand"].origin - rig._rest[side + "LowerArm"].origin).normalized()
	var arm: Basis = (rig._to_rig.basis * rig.skeleton.get_bone_global_pose(rig.bones[side + "LowerArm"]).basis).orthonormalized() \
		* (rig._rest[side + "LowerArm"].basis as Basis).orthonormalized().inverse()
	var q := (arm.inverse() * hand_turn).orthonormalized().get_rotation_quaternion()
	var angle := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(rest_axis), q.w)
	rig._turn(side + "Roll", arm * Basis(rest_axis, wrapf(angle, -PI, PI) * 0.6))


## Where to hang things on the forearm: on the back of the sleeve, just above the wrist. Its
## z points away from the arm and its y towards the hand.
func forearm(k: int) -> Transform3D:
	var wrist := rig.joint(SIDES[k] + "Hand")
	var along := (wrist - rig.joint(SIDES[k] + "LowerArm")).normalized()
	var turned: Basis = (rig._to_rig.basis * rig.skeleton.get_bone_global_pose(rig.bones[SIDES[k] + "Hand"]).basis).orthonormalized() \
		* (rig._rest[SIDES[k] + "Hand"].basis as Basis).orthonormalized().inverse() * _wrists[k].basis
	var back := turned.z * (-1.0 if k == 0 else 1.0)
	back = (back - along * back.dot(along)).normalized()
	return _leans * Transform3D(Basis(along.cross(back), along, back), wrist - along * BARS_AT * tall / 1.6 + back * (_over[k] + 0.006))


## The waist, scaled so that the game's belt fits around it. It is where
## you are now, also if someone who carries you moved you since the last picture.
func waist(player: Player) -> Transform3D:
	var turn: Basis = (rig._to_rig.basis * rig.skeleton.get_bone_global_pose(rig.bones.hips).basis).orthonormalized() \
		* (rig._rest.hips.basis as Basis).orthonormalized().inverse()
	var by := tall / 1.6
	return _leans * Transform3D(turn.scaled_local(Vector3(0.8, 1.0, 0.56) * by), rig.joint("hips") + turn.z * 0.012 + player.global_position - _was_at)


## False until the model has caught up with a jump or with lying down.
func fresh(player: Player) -> bool:
	return _started and _was_prone == player.prone and _was_at.distance_to(player.global_position) < 0.5


## Points along each body part, in BodyHealth.Part order, on the joints of the model.
func parts() -> Array:
	if not _parts.is_empty():
		return _parts
	var chest := rig.joint("neck") if rig.bones.has("neck") else rig.joint("head") - (rig.joint("head") - rig.joint("hips")).normalized() * 0.1
	var hips := (_hip(0) + _hip(1)) / 2.0
	var head := rig.joint("head")
	var crown := head + (head - chest).normalized() * 0.2 * tall / 1.45
	var out := [PackedVector3Array([head.lerp(crown, 0.5), crown, head]),
		PackedVector3Array([chest, chest.lerp(hips, 0.25), chest.lerp(hips, 0.5)]),
		PackedVector3Array([chest.lerp(hips, 0.6), chest.lerp(hips, 0.8), hips])]
	for side: String in SIDES:
		var wrist := rig.joint(side + "Hand")
		var elbow := rig.joint(side + "LowerArm")
		out.append(PackedVector3Array([rig.joint(side + "UpperArm"), elbow, wrist, wrist + (wrist - elbow).normalized() * 0.11 * tall / 1.45]))
	for k in 2:
		var ankle := rig.joint(SIDES[k] + "Foot")
		var toe: Vector3 = (_global_turn(SIDES[k] + "Foot") * Vector3.FORWARD) * 0.13 + Vector3(0, -0.02, 0)
		out.append(PackedVector3Array([_hip(k), rig.joint(SIDES[k] + "LowerLeg"), ankle, ankle + toe * tall / 1.45]))
	_parts = out
	return out


## How far a bone has turned from its rest pose.
func _global_turn(bone: String) -> Basis:
	return (rig._to_rig.basis * rig.skeleton.get_bone_global_pose(rig.bones[bone]).basis).orthonormalized() \
		* (rig._rest[bone].basis as Basis).orthonormalized().inverse()


# --- Legs -----------------------------------------------------------------

## Height of the floor under a point, or INF if it is further down than `reach`.
func _floor_under(at: Vector3, reach: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.35, 0), at - Vector3(0, reach, 0), Layers.WORLD | Layers.LEDGE)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() else INF


func _hip(k: int) -> Vector3:
	return rig.joint(SIDES[k] + "UpperLeg")


## Keeps the rhythm of your steps and moves your pelvis with it.
func _stride(player: Player, on_feet: bool, dt: float) -> void:
	var speed := Vector2(player.velocity.x, player.velocity.z).length() if on_feet else 0.0
	var walking := speed > STROLL
	if walking and _pace <= 0.0:
		_gait = _planted()  # the left foot goes first
	_pace = move_toward(_pace, smoothstep(0.0, Player.WALK, speed), dt * 5.0)
	_rush = move_toward(_rush, smoothstep(Player.WALK * 1.2, Player.SPRINT, speed), dt * 4.0)
	if walking:
		_gait = fposmod(_gait + speed / _stride_length(speed) * dt, 1.0)
	var a := _gait * TAU
	# Walking, you are lowest with both feet down. Running, you sink into every landing.
	var dip := lerpf(cos(a * 2.0), cos(a * 2.0 - _planted() * TAU), _rush)
	var want := Vector3(0.05 * sin(a), -0.11 * cos(a), 0.035 + 0.014 * dip + 0.02 * _rush) * _pace
	_hips = _hips.lerp(want, minf(1.0, dt * 20.0)) if _started else want


func _planted() -> float:
	return lerpf(PLANTED.x, PLANTED.y, _rush)


func _stride_length(speed: float) -> float:
	var last := 0.0
	for at: float in STRIDE:
		if speed <= at:
			return lerpf(STRIDE[last], STRIDE[at], inverse_lerp(last, at, speed) if at > last else 1.0) * tall / 1.6
		last = at
	return STRIDE[last] * tall / 1.6


func _walk_legs(player: Player, floor_y: float, dt: float) -> void:
	var yaw := atan2(-heading.x, -heading.z)
	var side := heading.cross(Vector3.UP)
	var going := Vector3(player.velocity.x, 0, player.velocity.z)
	var speed := going.length()
	var middle := (_hip(0) + _hip(1)) / 2.0
	# Leaning forward puts the hips behind the feet, not the feet under the hips.
	middle += -_leaning + heading * clampf((rig._hip_height() - (middle.y - floor_y)) * 0.35, 0.0, 0.3)
	var length: float = rig.leg[0] + rig.leg[1]
	var width: float = absf(rig._rest.rightUpperLeg.origin.x - rig._rest.leftUpperLeg.origin.x) * 0.55 + 0.02
	for k in 2:
		var foot := _feet[k]
		var part: int = BodyHealth.Part.L_LEG + k
		var hurt := player.health.fractured[part] or player.health.is_crushed(part)
		var out := side * (1.0 if k == 1 else -1.0)
		# Feet come closer together the faster you go.
		var home := middle + out * width * (1.0 - 0.45 * _pace)
		home.y = floor_y
		if not _started or foot.drag or foot.at.distance_to(home) > length * 1.3:
			foot.at = home
			foot.yaw = yaw
			foot.time = 1.0
			foot.pitch = 0.0
			foot.lift = 0.0
			foot.drag = false
		var roll := Vector2.ZERO  # pitch and lift
		if speed > STROLL:
			roll = _swing_foot(k, home, going, yaw, floor_y)
		else:
			roll = _shuffle_foot(k, home, going, yaw, floor_y, length, dt)
		if hurt:
			roll = Vector2(roll.x * 0.2, minf(roll.y, 0.03))
		foot.pitch = lerpf(foot.pitch, roll.x, minf(1.0, dt * 28.0))
		foot.lift = lerpf(foot.lift, roll.y, minf(1.0, dt * 28.0))
		var turn := Basis(Vector3.UP, foot.yaw)
		var ankle := foot.at + _roll_foot(k, turn, foot.pitch) + Vector3(0, foot.lift, 0)
		turn = turn * Basis(Vector3.RIGHT, foot.pitch)
		# When the leg can't reach, the heel comes off the floor.
		var hip := _hip(k)
		var far := hip.distance_to(ankle) - length * STRETCH * 0.998
		if far > 0.0:
			ankle = ankle.move_toward(hip, far)
			turn = turn * Basis(Vector3.RIGHT, -minf(far * 4.0, 0.7))
		var knees := Vector3.FORWARD.rotated(Vector3.UP, foot.yaw) + out * 0.15 * (1.0 + 2.0 * (1.0 - _pace) * clampf(1.0 - hip.distance_to(ankle) / length, 0.0, 1.0))
		if player.health.fractured[part] or player.health.crooked[part]:
			# The shin gave way: the knee falls in and the foot points out.
			knees -= out * 0.7
			turn = Basis(Vector3.UP, -0.4 if k == 1 else 0.4) * turn
		_leg(k, ankle, turn, knees)
		if rig.bones.has(SIDES[k] + "Toes"):
			# The toes stay on the floor while the heel leaves it.
			var flat := Basis(Vector3.RIGHT, clampf(-foot.pitch, 0.0, 0.6) * (1.0 if foot.time >= 1.0 else 0.4))
			rig._turn(SIDES[k] + "Toes", turn * flat)


## From the point under the ankle to the ankle: the foot rolls over its heel and off its ball.
func _roll_foot(k: int, turn: Basis, pitch: float) -> Vector3:
	var up := Vector3(0, rig.ankle_height, 0)
	var on := Vector3(0, -rig.ankle_height, 0.03 * tall)
	if pitch < 0.0:
		on = rig._rest[SIDES[k] + "Toes"].origin - rig._rest[SIDES[k] + "Foot"].origin if rig.bones.has(SIDES[k] + "Toes") \
			else Vector3(0, -rig.ankle_height, -0.08 * tall)
		on.x = 0.0
	return up + turn * (on - Basis(Vector3.RIGHT, pitch) * on)


## One foot while you walk or run. On the floor it stays where it landed. In the air it bends
## up behind you and reaches for the place you will be over halfway through its next stand.
func _swing_foot(k: int, home: Vector3, going: Vector3, yaw: float, floor_y: float) -> Vector2:
	var foot := _feet[k]
	var p := fposmod(_gait + 0.5 * k, 1.0)
	var planted := _planted()
	var ahead := clampf(going.normalized().dot(heading), -0.4, 1.0) * _pace  # backwards you hardly roll
	var heel_up := lerpf(HEEL_UP.x, HEEL_UP.y, _rush)
	var toes_up := lerpf(TOES_UP.x, TOES_UP.y, _rush)
	if p < planted:
		foot.time = 1.0
		var u := p / planted
		return Vector2((toes_up * (1.0 - smoothstep(0.0, 0.22, u)) - heel_up * smoothstep(0.5, 1.0, u)) * ahead, 0.0)
	var t := (p - planted) / (1.0 - planted)
	if foot.time >= 1.0:
		foot.from = foot.at
		foot.yaw_from = foot.yaw
	foot.time = minf(t, 0.99)
	foot.yaw_to = yaw + (0.08 if k == 0 else -0.08)
	var stride := _stride_length(going.length())
	foot.to = home + going.normalized() * stride * (1.0 - p + planted * 0.46)
	var ground := _floor_under(foot.to, 0.3)
	foot.to.y = ground if ground != INF else floor_y
	var by := smoothstep(0.0, 1.0, t)
	foot.at = foot.from.lerp(foot.to, by)
	foot.yaw = lerp_angle(foot.yaw_from, foot.yaw_to, by)
	# Highest early on, then a low glide until the heel lands.
	var up := sin(PI * pow(t, 0.65)) * lerpf(KICK.x, KICK.y, _rush) * maxf(_pace, 0.5) * (1.0 if ahead > 0.0 else 0.6)
	var pitch := lerpf(-heel_up, toes_up, smoothstep(0.1, 0.85, t))
	return Vector2(pitch * ahead, up)


## Standing, a foot only moves once you have shifted or turned far enough.
func _shuffle_foot(k: int, home: Vector3, going: Vector3, yaw: float, floor_y: float, length: float, dt: float) -> Vector2:
	var foot := _feet[k]
	var other := _feet[1 - k]
	var gap := Vector2(foot.at.x - home.x, foot.at.z - home.z).length()
	if foot.time >= 1.0:
		var turned := absf(angle_difference(foot.yaw, yaw))
		if (gap > STEP_AT * 0.5 or turned > 0.7) and (other.time >= 0.75 or gap > length * 0.55):
			foot.from = foot.at
			foot.yaw_from = foot.yaw
			foot.time = 0.0
	if foot.time >= 1.0:
		return Vector2.ZERO
	foot.time = minf(1.0, foot.time + dt / STEP_TIME)
	foot.yaw_to = yaw + (0.12 if k == 0 else -0.12)
	foot.to = home + going * STEP_TIME * 0.5
	var ground := _floor_under(foot.to, 0.3)
	foot.to.y = ground if ground != INF else floor_y
	var t := smoothstep(0.0, 1.0, foot.time)
	foot.at = foot.from.lerp(foot.to, t)
	foot.yaw = lerp_angle(foot.yaw_from, foot.yaw_to, t)
	return Vector2(sin(foot.time * TAU) * -0.35, sin(foot.time * PI) * 0.06)


func _dangle_legs(player: Player, dt: float) -> void:
	var length: float = rig.leg[0] + rig.leg[1]
	var side := heading.cross(Vector3.UP)
	var yaw := Basis.looking_at(heading)
	for k in 2:
		var foot := _feet[k]
		var limp := player.health.is_crushed(BodyHealth.Part.L_LEG + k)
		var hip := _hip(k)
		var bent := 0.99 if limp else (0.93 if k == 0 else 0.86)
		var up := _kick if player.one_leg in [-1, k] else 0.0
		var down := (Vector3.DOWN.slerp(heading, 0.93 * up) if up > 0.0 else Vector3.DOWN) if _hang_lean < 0.3 else Vector3.DOWN.slerp(-heading, _hang_lean / PI * 2.0)
		if player.held:
			bent += 0.04 * sin(Time.get_ticks_msec() * 0.007 + k * PI)
		var want := hip + down * length * bent + side * (0.02 if k == 1 else -0.02) + heading * (0.0 if limp else 0.05)
		# They swing after the body a little.
		foot.at = foot.at.lerp(want, minf(1.0, dt * 9.0)) if _started and foot.at.distance_to(want) < length else want
		foot.yaw = yaw.get_euler().y
		foot.time = 1.0
		foot.drag = true
		_leg(k, foot.at, yaw * Basis(Vector3.RIGHT, -0.75 + 1.3 * up), heading.lerp(Vector3.UP, up) + side * (0.1 if k == 1 else -0.1))


func _trail_legs(player: Player, floor_y: float, dt: float) -> void:
	var length: float = rig.leg[0] + rig.leg[1]
	var side := heading.cross(Vector3.UP)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_crawl = fmod(_crawl + speed * dt * 5.5, TAU)
	for k in 2:
		var foot := _feet[k]
		var out := side * (1.0 if k == 1 else -1.0)
		var limp := player.limp or player.health.is_crushed(BodyHealth.Part.L_LEG + k)
		var hip := _hip(k)
		var straight := hip - heading * length * 0.985 + out * 0.05
		straight.y = floor_y + 0.07
		var pole := Vector3.DOWN + out * 0.4
		if limp:
			# Dead weight: it stays where it is until the hip pulls it along.
			if not _started or not foot.drag or foot.at.distance_to(hip) > length * 1.6:
				foot.at = straight
			var to := foot.at - hip
			to.y = 0.0
			var reach := sqrt(maxf(0.01, pow(length * 0.985, 2.0) - pow(hip.y - floor_y - 0.07, 2.0)))
			if to.length() > reach:
				to = to.normalized() * reach
			# A leg doesn't fold up past the body.
			if to.dot(heading) > -length * 0.6:
				to = to.lerp(straight - hip, minf(1.0, dt * 4.0))
			foot.at = Vector3(hip.x + to.x, floor_y + 0.07, hip.z + to.z)
			foot.drag = true
		else:
			var pull := maxf(0.0, sin(_crawl + PI * k)) if speed > 0.05 else 0.0
			var want := straight + heading * length * 0.42 * pull + out * 0.16 * pull
			foot.at = foot.at.lerp(want, minf(1.0, dt * 10.0)) if _started and foot.at.distance_to(want) < length else want
			pole = Vector3.DOWN + out * (0.4 + 3.0 * pull)
			foot.drag = true
		foot.time = 1.0
		foot.yaw = atan2(-heading.x, -heading.z)
		# Soles up, toes stretched back.
		_leg(k, foot.at, Basis.looking_at(heading) * Basis(Vector3.RIGHT, -PI / 2.0 - 1.0), pole)


## Sitting: soles together and knees out, or a leg stretched along the floor, toes up.
func _fold_legs(player: Player) -> void:
	var rest := player.rest
	for k in 2:
		var foot := _feet[k]
		var out := rest.side(k)
		var straight := rest.stretch(k)
		foot.at = player.global_position + rest.ankles[k]
		foot.time = 1.0
		foot.drag = true
		foot.yaw = atan2(-heading.x, -heading.z)
		var folded := Basis.looking_at(heading, out)
		var along := (rest.hip(k) - rest.ankles[k]).normalized()
		var upright := Basis.looking_at(Vector3.UP, along)
		var toes := Basis(folded.get_rotation_quaternion().slerp(upright.get_rotation_quaternion(), straight))
		if rest.bare[k]:
			toes = toes * Basis(Vector3.RIGHT, _tiptoe(k))
		_leg(k, foot.at, toes, out * (1.0 - 0.7 * straight) + Vector3.UP * (0.25 + straight))


## Any other pose says for itself where an ankle goes, how the foot is turned and which way the
## knee points.
func _pose_legs(player: Player) -> void:
	for k in 2:
		var foot := _feet[k]
		var l := player.rest.now.leg(self, k)
		foot.at = l[0]
		foot.time = 1.0
		foot.drag = true
		foot.yaw = atan2(-heading.x, -heading.z)
		_leg(k, l[0], l[1], l[2])


## Straight out in front of you, toes up.
func _stretch_legs(player: Player, floor_y: float) -> void:
	var length: float = rig.leg[0] + rig.leg[1]
	var side := heading.cross(Vector3.UP)
	for k in 2:
		var foot := _feet[k]
		var out := side * (1.0 if k == 1 else -1.0)
		var broken := player.health.fractured[BodyHealth.Part.L_LEG + k] or player.health.is_crushed(BodyHealth.Part.L_LEG + k)
		var hip := _hip(k)
		foot.at = hip + heading * length * (0.93 if broken else 0.97) + out * (0.2 if broken else 0.06)
		foot.at.y = floor_y + 0.07
		foot.time = 1.0
		foot.drag = true
		foot.yaw = atan2(-heading.x, -heading.z)
		# A broken leg falls over to the side.
		var toes := Basis(heading, (0.9 if broken else 0.25) * (1.0 if k == 1 else -1.0)) * Basis.looking_at(heading) * Basis(Vector3.RIGHT, 1.2)
		_leg(k, foot.at, toes, Vector3.UP + out * (1.2 if broken else 0.2))


func _leg(k: int, ankle: Vector3, toes: Basis, knees: Vector3) -> void:
	var side: String = SIDES[k]
	# Standing on tiptoe or a little taller than learned: stretch before the heel lifts.
	var length: float = rig.leg[0] + rig.leg[1]
	var stretch := clampf(_hip(k).distance_to(ankle) / (length * 0.998), 1.0, STRETCH)
	for bone: String in [side + "LowerLeg", side + "Foot"]:
		rig.skeleton.set_bone_pose_position(rig.bones[bone], rig.skeleton.get_bone_rest(rig.bones[bone]).origin * stretch)
	rig._reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", ankle, [rig.leg[0] * stretch, rig.leg[1] * stretch],
		knees, Vector3.FORWARD)
	rig._turn(side + "Foot", toes)
	if rig.bones.has(side + "Toes"):
		rig._turn(side + "Toes", toes)


# --- What she has eaten ----------------------------------------------------

const STUMP := 0.42  # of the thigh or the upper arm is left
var _stumps: Array[MeshInstance3D] = [null, null, null, null]
var cut := 0.0  # how much of your feet she has clipped off: 1 is up to the ankle
var _raw: Array[MeshInstance3D] = [null, null]


## Feet that were too long for her boot.
func _shorten() -> void:
	if cut <= 0.0 and _raw[0] == null:
		return
	for k in 2:
		var foot: int = rig.bones[SIDES[k] + "Foot"]
		rig.skeleton.set_bone_pose_scale(foot, rig.skeleton.get_bone_rest(foot).basis.get_scale() * lerpf(1.0, 0.3, cut))
		if _raw[k] == null:
			_raw[k] = Toon.ball(0.036, Toon.mat(Color("6e1018"), 0.0))
			_raw[k].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_raw[k])
		_raw[k].visible = cut > 0.0
		_raw[k].position = rig.joint(SIDES[k] + ("Toes" if rig.bones.has(SIDES[k] + "Toes") else "Foot"))
	if cut <= 0.0:
		for k in 2:
			_raw[k].queue_free()
			_raw[k] = null


## The arms and legs that are gone: a stump with a raw end, and nothing after it.
func _leave_out(health: BodyHealth) -> void:
	for k in 4:
		var part: int = LIMBS[k]
		var bones: Array = ["UpperArm", "LowerArm"] if k < 2 else ["UpperLeg", "LowerLeg"]
		var upper: int = rig.bones[SIDES[k % 2] + bones[0]]
		var lower: int = rig.bones[SIDES[k % 2] + bones[1]]
		var sk := rig.skeleton
		if not health.gone[part]:
			if _stumps[k] != null:
				sk.set_bone_pose_scale(upper, sk.get_bone_rest(upper).basis.get_scale())
				sk.set_bone_pose_scale(lower, sk.get_bone_rest(lower).basis.get_scale())
				_stumps[k].queue_free()
				_stumps[k] = null
			continue
		var along := sk.get_bone_rest(lower).origin.abs()
		var by := Vector3.ONE
		by[along.max_axis_index()] = STUMP
		sk.set_bone_pose_scale(upper, by)
		sk.set_bone_pose_scale(lower, Vector3.ONE * 0.01)
		if _stumps[k] == null:
			_stumps[k] = Toon.ball(0.045 if k < 2 else 0.07, Toon.mat(Color("6e1018"), 0.0))
			_stumps[k].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_stumps[k])
		_stumps[k].position = rig.joint(SIDES[k % 2] + bones[1])
		_stumps[k].visible = true


# --- Shoes ----------------------------------------------------------------

## Models that can take their shoes off keep each in a mesh of its own.
func _find_shoes() -> void:
	for k in 2:
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			var named := String(m.name).to_lower()
			if named.begins_with("shoe" + SIDES[k]):
				_shoes[k].append(m)
			elif named.begins_with("bare" + SIDES[k]):
				_bare[k].append(m)
				m.visible = false


func has_shoes() -> bool:
	return not _shoes[0].is_empty() and not _shoes[1].is_empty()


## How far a foot tips up from lying flat, in shoes with a heel. Between ankle and ball, a
## flat foot slopes down by about a third of a radian.
func _tiptoe(k: int) -> float:
	if not rig.bones.has(SIDES[k] + "Toes"):
		return 0.0
	var ball: Vector3 = rig._rest[SIDES[k] + "Toes"].origin - rig._rest[SIDES[k] + "Foot"].origin
	return maxf(0.0, atan2(-ball.y, -ball.z) - 0.333)


func _show_shoes(rest: Rest) -> void:
	if not has_shoes() or not rest.on and _loose.is_empty():
		return
	for k in 2:
		var off := rest.on and rest.bare[k]
		for m: MeshInstance3D in _shoes[k]:
			m.visible = not off
		for m: MeshInstance3D in _bare[k]:
			m.visible = off
		if off and _loose.is_empty():
			for i in 2:
				_loose.append(_empty_shoe(i))
		if not _loose.is_empty():
			_loose[k].visible = off
			if off:
				_loose[k].global_transform = rest.shoe_at(k)


## A stiff copy of a shoe as it stands on the floor, with the middle of its sole at zero.
func _empty_shoe(k: int) -> Node3D:
	var out := Node3D.new()
	var foot: Vector3 = rig._rest[SIDES[k] + "Foot"].origin
	var model := Transform3D(rig._to_rig.basis, rig._to_rig.origin - Vector3(foot.x, 0, foot.z - 0.03 * tall))
	for m: MeshInstance3D in _shoes[k]:
		var copy := MeshInstance3D.new()
		# Only its skin and shapes are left out, which nothing moves any more.
		var plain := ArrayMesh.new()
		for i in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(i)
			a[Mesh.ARRAY_BONES] = null
			a[Mesh.ARRAY_WEIGHTS] = null
			plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if a[Mesh.ARRAY_CUSTOM0] != null else 0)
			plain.surface_set_material(i, m.get_active_material(i))
		copy.mesh = plain
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.transform = model
		out.add_child(copy)
	add_child(out)
	return out


# --- Wounds and filth -----------------------------------------------------

func _show_wounds(health: BodyHealth, dt: float, cold := 0.0) -> void:
	for k in 4:
		var part: int = LIMBS[k]
		var want := 1.0 if health.is_crushed(part) else 0.0
		if _crushed[k] != want:
			_crushed[k] = move_toward(_crushed[k], want, dt * 6.0)
			for shape: Array in _shapes.get(k, []):
				shape[0].set_blend_shape_value(shape[1], _crushed[k])
		_show_splint(k, health.splinted[part] and _crushed[k] < 0.5)
	# In the order of BodyHealth.Part.
	var blood := PackedFloat32Array()
	var sick := PackedFloat32Array()
	var cloth := PackedFloat32Array()
	for part in BodyHealth.Part.size():
		blood.append(_bloodied(health, part))
		sick.append(clampf(health.infection[part] * 2.0, 0.0, 1.0) if health.infection[part] > 0.05 else 0.0)
		cloth.append((1.0 if health.covered[part] else 0.0) + (2.0 if health.tied[part] else 0.0))
	stain("blood", blood)
	stain("sick", sick)
	stain("wrapped", cloth)
	stain("bruise", PackedFloat32Array(health.bruised))
	stain("scars", PackedFloat32Array(health.scarred))
	stain("old_blood", PackedFloat32Array(health.stained))
	stain("wear", wear)
	pale = move_toward(pale, maxf(clampf((4.2 - health.blood) / 1.6, 0.0, 1.0), cold), dt * 0.3)
	stain("pale", pale)


## What she put on you.
func _show_marks(marks: Marks) -> void:
	for what: String in ["saliva", "snot", "dirt"]:
		stain(what, marks.get(what))
	if marks.bell and _bell == null:
		_bell = _make_bell()
	if marks.collar and _collar == null:
		_collar = _make_collar()
	if marks.costume and _frills == null:
		_frills = _make_frills()
	var size := tall / 1.6
	if _bell != null:
		_bell.visible = marks.bell
		var ankle := rig.joint("rightFoot")
		_bell.transform = Transform3D(Rig._frame(rig.joint("rightLowerLeg") - ankle, heading).scaled(Vector3.ONE * size), ankle.lerp(rig.joint("rightLowerLeg"), 0.3))
	if _collar != null:
		_collar.visible = marks.collar
		var neck := rig.joint("head") - Vector3(0, 0.1, 0) if _spine.is_empty() else rig.joint(_spine.back())
		_collar.transform = Transform3D(Rig._frame(rig.joint("head") - neck, heading).scaled(Vector3.ONE * size), neck.lerp(rig.joint("head"), 0.45))
	if _frills != null:
		_frills.visible = marks.costume
		var hips := rig.joint("hips")
		var belly := hips.lerp(rig.joint("head"), 0.3) if _spine.size() < 2 else rig.joint(_spine[1])
		# The skirt hangs down unless you lie on it.
		var up := (belly - hips).normalized()
		_frills.transform = Transform3D(Rig._frame(up, heading).scaled(Vector3.ONE * size), belly)
		for k in 2:
			var cuff := _frills.get_child(k) as Node3D
			var wrist := rig.joint(SIDES[k] + "Hand")
			var elbow := rig.joint(SIDES[k] + "LowerArm")
			cuff.global_transform = Transform3D(Rig._frame(elbow - wrist, heading).scaled(Vector3.ONE * size), wrist.lerp(elbow, 0.12))


## Sewing thread twice around the ankle, and a bell as big as your fist.
func _make_bell() -> Node3D:
	var out := Node3D.new()
	var red := Toon.mat(Color("e0405a"), 0.0015)
	for y: float in [-0.006, 0.006]:
		out.add_child(Toon.mesh(Carry.tube(_ring(0.072, y), 0.007), red))
	var gold := Toon.mat(Color("f2c14e"), 0.003)
	var ball := Toon.ball(0.036, gold)
	ball.position = Vector3(0.02, -0.03, -0.108)
	out.add_child(ball)
	var slit := Toon.box(Vector3(0.008, 0.03, 0.05), Toon.mat(Color("3a2b12")))
	slit.position = ball.position + Vector3(0, -0.02, -0.014)
	out.add_child(slit)
	add_child(out)
	return out


## The band itself is out of sight under your chin; what you see is the tag that hangs from it.
func _make_collar() -> Node3D:
	var out := Node3D.new()
	var red := Toon.mat(Color("b3203c"), 0.002)
	var cord := PackedVector3Array([Vector3(0, -0.02, -0.07), Vector3(0, -0.07, -0.105), Vector3(0, -0.125, -0.125)])
	out.add_child(Toon.mesh(Carry.tube(cord, 0.005), red))
	var tag := Toon.cylinder(0.024, 0.008, Toon.mat(Color("f2c14e"), 0.002))
	tag.rotation.x = PI / 2.0
	tag.position = Vector3(0, -0.148, -0.13)
	out.add_child(tag)
	add_child(out)
	return out


## Worn over everything else: two tiers of skirt, an apron bow and frilled cuffs.
func _make_frills() -> Node3D:
	var out := Node3D.new()
	var pink := _cloth(Color("ff7fb2"))
	var white := _cloth(Color("fff4f8"))
	for k in 2:
		var cuff := Node3D.new()
		cuff.add_child(Toon.mesh(_ruffle(0.055, 0.095, 0.05, 11, 0.012), white))
		cuff.add_child(Toon.mesh(Carry.tube(_ring(0.056, 0.0), 0.008), pink))
		out.add_child(cuff)
	for tier: Array in [[0.14, 0.33, 0.37, 0.0, white, 17], [0.165, 0.4, 0.29, 0.0, pink, 14], [0.185, 0.36, 0.11, 0.02, white, 12]]:
		var skirt := Toon.mesh(_ruffle(tier[0], tier[1], tier[2], tier[5], 0.028), tier[4])
		skirt.position.y = tier[3]
		out.add_child(skirt)
	out.add_child(Toon.mesh(Carry.tube(_ring(0.165, 0.01), 0.02), pink))
	for side: float in [-1.0, 1.0]:
		var loop := Toon.ball(0.055, pink)
		loop.scale = Vector3(1.3, 0.8, 0.5)
		loop.rotation.z = side * 0.35
		loop.position = Vector3(side * 0.07, 0.02, -0.175)
		out.add_child(loop)
	var knot := Toon.ball(0.026, white)
	knot.position = Vector3(0, 0.01, -0.2)
	out.add_child(knot)
	add_child(out)
	return out


static func _cloth(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


static func _ring(radius: float, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for n in 25:
		out.append(Vector3(cos(TAU * n / 24.0) * radius, y, sin(TAU * n / 24.0) * radius))
	return out


## A band of cloth that starts smooth and gets wavier toward its hem.
static func _ruffle(top: float, hem: float, length: float, waves: int, deep: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	const DOWN := 5
	var around := waves * 6
	var spot := func(i: int, n: int) -> Vector3:
		var t := float(i) / DOWN
		var a := TAU * (n % around) / around
		var wide := lerpf(top, hem, sqrt(t)) + deep * t * sin(a * waves)
		return Vector3(cos(a) * wide, -length * t + 0.3 * deep * t * cos(a * waves), sin(a) * wide)
	for i in DOWN:
		for n in around:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				st.add_vertex(spot.call(i + c.x, n + c.y))
	st.index()
	st.generate_normals()
	return st.commit()


## Can this model show how you are? Then nothing else needs to.
func shows_wounds() -> bool:
	return not _dressed.is_empty()


func _show_splint(k: int, on: bool) -> void:
	_splints[k].visible = on
	if not on:
		return
	var bones := ["LowerArm", "Hand"] if k < 2 else ["LowerLeg", "Foot"]
	var from := rig.joint(SIDES[k % 2] + bones[0])
	var to := rig.joint(SIDES[k % 2] + bones[1])
	var by := tall / 1.6 * (1.0 if k < 2 else 1.2)
	_splints[k].transform = Transform3D(Rig._frame(to - from, heading).scaled(Vector3.ONE * by), from.lerp(to, 0.45))


func _bloodied(health: BodyHealth, part: int) -> float:
	if health.is_crushed(part):
		return 1.0
	var out: float = [0.0, 0.4, 0.75][health.bleed[part]]
	if out == 0.0 and health.wounded[part]:
		out = 0.12 if health.covered[part] else 0.25
	return out


## One of the uniforms of shaders/mess.gdshader, or a list with a value per body part. The coat is only worn when there is
## something on it.
func stain(what: String, amount: Variant) -> void:
	if _painted.get(what) == amount:
		return
	_painted[what] = amount
	for coat in _coats:
		var here: Variant = amount
		if amount is PackedFloat32Array:
			# The shader's lists leave the head out, because you never see your own.
			here = (amount as PackedFloat32Array).slice(1)
		coat.set_shader_parameter(what, here)
	var needed := [false, false]
	for key: String in _painted:
		var a: Variant = _painted[key]
		if a > 0.01 if a is float else Array((a as PackedFloat32Array).slice(1)).max() > 0.01:
			for i in 2:
				needed[i] = needed[i] or key not in ONLY_ON[1 - i]
	for m: MeshInstance3D in _dressed:
		m.material_overlay = _dressed[m] if needed[_coats.find(_dressed[m])] else null
