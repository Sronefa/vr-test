class_name Rig
extends Node3D
## Moves any rigged humanoid (.vrm or .glb) the way the game's code poses its
## placeholder. Bones are found through the VRM humanoid table when the file has
## one, otherwise by their usual names (Mixamo, VRoid, Blender and similar).

const REQUIRED := ["hips", "head", "leftUpperLeg", "leftLowerLeg", "leftFoot", "rightUpperLeg", "rightLowerLeg",
	"rightFoot", "leftUpperArm", "leftLowerArm", "leftHand", "rightUpperArm", "rightLowerArm", "rightHand"]
## Endings left after removing the side, digits and punctuation from a bone name.
const NAMES := {
	"hips": ["hips", "hip", "pelvis"],
	"neck": ["neck"],
	"head": ["head"],
	"UpperLeg": ["upperleg", "upleg", "thigh"],
	"LowerLeg": ["lowerleg", "leg", "shin", "calf", "knee"],
	"Foot": ["foot", "ankle"],
	"UpperArm": ["upperarm", "uparm", "arm"],
	"LowerArm": ["lowerarm", "forearm", "elbow"],
	"Hand": ["hand", "wrist"],
}
const MAX_TEXTURE := 1024
const CLOTH_THICK := 0.04  # how far a skirt stays off your legs, as part of the torso's length
const TRAIL := 0.22  # pull on your clothes for every metre a second
const IRIS := ["iris", "pupil", "瞳"]  # words in the names of the materials her eyes turn
const EYE_TURN := 0.55  # radians to the side at which an eye is as far as it goes
const EYE_TILT := 0.45
const EYE_SLIDE := Vector2(0.4, 0.2)  # how far that is, as parts of the width of the iris
const HEAD_SIZE := 0.17  # radius of the head, as part of the torso's length
## Words in the names of bones that hang loose, for files without VRM information.
## A tie lies on her chest and moves with it. Swinging, it went through her.
const TIES := ["necktie", "neck_tie", "领带"]
const LOOSE := ["hair", "bang", "ponytail", "coat", "cape", "ctsleeve", "cttie", "skirt", "ribbon", "necktie", "earring", "j_sec",
	"发", "刘海", "外套", "领带", "耳坠"]
## Names that face shapes go by, in lower case. A role can use several at once.
const FACE := {
	"blink": ["blink 1", "blink", "fcl_eye_close", "eyes closed", "まばたき"],
	"wide": ["eyes wide l", "eyes wide r", "fcl_eye_surprised", "eyes wide", "びっくり"],
	"tired": ["eyes tired", "fcl_eye_sorrow", "じと目"],
	"angry": ["eyes angry", "fcl_brw_angry", "angry", "怒り"],
	"smile": ["mouth smile", "fcl_mth_fun", "smile", "にやり"],
	"grin": ["mouth smile 2", "mouth wider", "eyes amused"],  # on top of the smile, once it has grown
	"open": ["a", "aa", "fcl_mth_a", "あ"],
	"ih": ["i", "ih", "fcl_mth_i", "い"],
	"ou": ["u", "ou", "fcl_mth_u", "う"],
	"ee": ["e", "ee", "fcl_mth_e", "え"],
	"oh": ["o", "oh", "fcl_mth_o", "お"],
	"gape": [],  # as wide as it goes, if "open" is only for talking
}

static var last_error := ""

var skeleton: Skeleton3D
var bones := {}
var leg := [0.0, 0.0]  # thigh and shin length
var arm := [0.0, 0.0]
var torso := 0.0  # hip joints to head joint
var ankle_height := 0.0
var has_bare := false  # a second file shows her without shoes
var _bare := false
var _bare_drop := 0.0  # height of the heels, in this node's space at scale 1
var _height := 0.0
var _shod_meshes: Array[MeshInstance3D] = []
var _bare_meshes: Array[MeshInstance3D] = []
var _curls := {}  # bones that curl, by the hand or foot they belong to
var _curled := {}
var _pressed: Array[float] = [0.0, 0.0]
var _faces := {}  # role: [[mesh, shape index]]
var _mouth := Vector3.ZERO
var _eyes: Array[Dictionary] = []  # bone, middle of the iris from the head joint at rest, width, slope. As big as the file has it
var _sway: SpringBoneSimulator3D
var _long: Array[bool] = []  # for each swinging chain, whether it is a ribbon or a tie
var _lying := false
var _droop := 0.0
var _low_floor: SpringBoneCollisionPlane3D
var _inside := false  # you look out of this body, see `wear`
var _ground: SpringBoneCollisionPlane3D
var _center := Node3D.new()  # follows her hips and turns with her, but stays upright
var _look := AnimeLook.new()
var _who: Character
var _model: Node3D
var _to_rig := Transform3D.IDENTITY  # from skeleton space to this node
var _helpers: Array[Dictionary] = []  # VRM bones that follow another bone, such as sleeves
## Extra turns on top of the lean, in her own frame: x to her right, y up, z behind her.
## The bones in between bend from one to the other.
var pelvis := Quaternion.IDENTITY
var chest := Quaternion.IDENTITY
var neck := 0.4  # how much the neck goes along with the head
## Where each palm should face, in this node's space. Shorter than 1 turns the wrist only part of the way.
var palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How each hand is turned, in this node's space, or null to let it follow the arm. See `hand_turn`.
var hands: Array = [null, null]
var beaked := 0.0  # how far her grip is the narrow one, see `beak`
var flat: Array[float] = [0.0, 0.0]  # how far each hand lies flat, turned as in `floor_turns`
var floor_turns: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var firm: Array[float] = [1.0, 1.0]  # 1 for a hand that has to be exactly where it is sent
var knee_ways: Array = [null, null]  # a Vector3 for a knee that bends its own way
var grip := Grip.new()  # how her right hand holds something tiny
var _round := Grip.new()
var _beak := Grip.new()
var left_grip := Grip.new()  # and her left one
var _hand_long := 0.0
var _finger := -2  # the first joint of her right first finger, once it was looked for
var shrug := 0.0  # radians both shoulders are lifted, for breathing
var spine: Array[String] = []  # roles from the lowest back bone up to the neck
var _rest := {}  # rest transform of each mapped bone, in this node's space


## Thumb on one side and two fingertips on the other. All as the hand is at rest, where
## its fingers point right, its palm faces the floor and its thumb is in front.
class Grip:
	var at := Vector3.ZERO  # from the wrist to what is held
	var across := Vector3.FORWARD  # from the fingertips to the thumb
	var ahead := Vector3.RIGHT  # from the wrist to the knuckles
	var turns := {}  # bone: [open, closed], as rotations
	var thumb := []  # its bones
	var pads: Array[Array] = []  # thumb, index and middle finger, see _pad
	var ready := false


## How far each joint of each finger bends when she holds you, and when she has little room.
const BENDS := {"index": [0.62, 0.62, 0.3], "middle": [0.72, 0.62, 0.3], "ring": [0.95, 0.8, 0.5], "little": [1.1, 0.9, 0.5]}
const NARROW := {"index": [0.95, 0.2, 0.1], "middle": [1.0, 0.2, 0.1], "ring": [1.35, 1.35, 1.0], "little": [1.35, 1.35, 1.0]}

## The models that come with the app, laid out like a models folder.
const PACKED := "res://characters"
static var use_packed := true  # the tests run without them


## Where model files are looked for. On the headset the first is a folder you can reach
## over USB, so a file there replaces the one that came with the app.
static func folders() -> PackedStringArray:
	var out := PackedStringArray(["user://models", "res://models"])
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var context = Engine.get_singleton("AndroidRuntime").getApplicationContext()
		var dir = context.getExternalFilesDir("models")
		if dir != null:
			out.insert(0, dir.getAbsolutePath())
	if use_packed:
		out.append(PACKED)
	return out


static func load_character(c: Character) -> Rig:
	last_error = ""
	if c.model == "":
		return null
	var rig := open(c.model, c)
	if rig != null and c.barefoot != "":
		rig._add_barefoot(c.barefoot)
	return rig


static func open(path: String, who := Character.new()) -> Rig:
	var file := path.get_file()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var pictures := QuickImages.new()
	pictures.limit = MAX_TEXTURE
	pictures.keep_detail = who.ridges > 0.0
	GLTFDocument.register_gltf_document_extension(pictures, true)
	var result := doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state)
	GLTFDocument.unregister_gltf_document_extension(pictures)
	if result != OK:
		last_error = "%s could not be read. Use a .vrm or .glb file." % file
		return null
	var scene := doc.generate_scene(state)
	if scene == null:
		last_error = "%s has nothing to show in it." % file
		return null
	var found := scene.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		last_error = "%s has no skeleton. It needs to be rigged." % file
		scene.free()
		return null
	var rig := Rig.new()
	rig._model = scene
	rig._who = who
	rig._look.suit(who)
	rig.skeleton = found[0]
	rig._map_bones(state)
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		if is_instance_valid(m) and String(m.name).to_lower() in who.hidden:
			m.free()
	var missing := REQUIRED.filter(func(b: String) -> bool: return not rig.bones.has(b))
	if not missing.is_empty():
		last_error = "%s: could not find these bones: %s" % [file, ", ".join(missing)]
		rig._model = null
		rig.free()
		scene.free()
		return null
	for p in scene.find_children("*", "AnimationPlayer", true, false):
		p.free()
	rig.add_child(scene)
	rig._stand_straight()
	rig._dress(scene)
	rig._find_curls()
	rig._find_faces()
	rig._find_eyes()
	rig._add_sway()
	return rig


## A copy of the same model without shoes. Only what differs is kept, on the same bones.
func _add_barefoot(path: String) -> void:
	var other := open(path, _who)
	if other == null:
		return
	for i in other.skeleton.get_bone_count():
		if skeleton.find_bone(other.skeleton.get_bone_name(i)) < 0:
			last_error = "%s has other bones than the version with shoes." % path.get_file()
			other.free()
			return
	var mine := {}
	var materials := {}
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mine[m.name] = m
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i)
			if mat != null and mat.resource_name != "":
				materials[mat.resource_name] = mat
	for m: MeshInstance3D in other._model.find_children("*", "MeshInstance3D", true, false):
		var twin: MeshInstance3D = mine.get(m.name)
		if twin != null and _same_shape(twin.mesh, m.mesh):
			continue
		if twin != null:
			_shod_meshes.append(twin)
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i)
			if mat != null and materials.has(mat.resource_name):
				m.mesh.surface_set_material(i, materials[mat.resource_name])
		m.get_parent().remove_child(m)
		m.owner = null
		m.visible = false
		skeleton.add_child(m)
		m.skeleton = m.get_path_to(skeleton)
		_bare_meshes.append(m)
	_look.absorb(other._look)
	_bare_drop = _hip_height() - other._hip_height()
	has_bare = not _bare_meshes.is_empty()
	other.free()


static func _same_shape(a: Mesh, b: Mesh) -> bool:
	if a.get_surface_count() != b.get_surface_count():
		return false
	for i in a.get_surface_count():
		if a.surface_get_array_len(i) != b.surface_get_array_len(i):
			return false
	return true


## Dirt on her soles, from 0 to 1.
func soil(amount: float) -> void:
	_look.soil(amount)


func at_gap(wall: float, hole := Vector3.ZERO, low := false) -> void:
	_look.at_gap(wall, hole, low)


## Her hair out of the way of her lower eye, from 0 to 1.
func part_hair(amount: float, turn: Basis, unit: float) -> void:
	if has_eyes():
		_look.part_hair(eye(1) * unit, amount, turn, eye(1) - eye(0), unit)


## Nothing loose of hers between your eyes and hers, `room` metres around that line.
func clear_view(yours: Vector3, room: float, unit: float) -> void:
	_look.clear_view(yours, eye(1) * unit if has_eyes() else yours + Vector3.UP, room)


## Clean patches on her sole: position in the world and radius.
func wash(patches: Array) -> void:
	_look.wash(patches)


func barefoot(on: bool) -> void:
	if not has_bare or on == _bare:
		return
	_bare = on
	for m in _shod_meshes:
		m.visible = not on
	for m in _bare_meshes:
		m.visible = on
	_model.position.y += (-_bare_drop if on else _bare_drop) * _model.transform.basis.get_scale().y
	_measure()
	fit(_height)


const FEET := 3.0  # layout units; what is lower than that belongs to her feet
const HEEL := Vector2(0.4, 1.1)  # up to where a heel is all foot, and from where it follows her shin as it was made


## The models let some of each heel follow the shin, which drags its skin about as her knee
## bends. A heel is bone: here it stays with the foot. Comes after `fit`.
func firm_heels() -> void:
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or m.mesh == null or m.mesh.get_blend_shape_count() > 0:
			continue
		var foot := {}  # bind on a leg: the bind of that foot
		var turn: Array[Transform3D] = []
		for i in m.skin.get_bind_count():
			var b := _bound(m.skin, i)
			turn.append(_to_rig * skeleton.get_bone_global_rest(b) * m.skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
			for side: String in ["left", "right"]:
				if b >= 0 and _is_under(b, bones[side + "UpperLeg"]) and not _is_under(b, bones[side + "Foot"]):
					for n in m.skin.get_bind_count():
						if _bound(m.skin, n) == bones[side + "Foot"]:
							foot[i] = n
		if foot.is_empty():
			continue
		var made := ArrayMesh.new()
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var format := 0
			if a[Mesh.ARRAY_BONES] != null:
				if a[Mesh.ARRAY_BONES].size() == a[Mesh.ARRAY_VERTEX].size() * 8:
					format = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
				_to_foot(a, foot, turn)
			made.add_surface_from_arrays(m.mesh.surface_get_primitive_type(s), a, [], {}, format)
			made.surface_set_material(s, m.mesh.surface_get_material(s))
			made.surface_set_name(s, m.mesh.surface_get_name(s))
		made.custom_aabb = m.mesh.custom_aabb
		m.mesh = made


func _bound(skin: Skin, i: int) -> int:
	var b := skin.get_bind_bone(i)
	return b if b >= 0 else skeleton.find_bone(skin.get_bind_name(i))


## A mesh keeps what each bone has of a point in steps, and rounds down. The little that gets
## lost pulls the skin toward the middle of the house, by a centimetre when she is in a far
## room. So the steps are dealt out here, and none is lost.
static func _share_out(weights: PackedFloat32Array, from: int, each: int) -> void:
	const STEPS := 65535
	var left := STEPS
	var most := from
	var all := 0.0
	for n in range(from, from + each):
		all += weights[n]
		if weights[n] > weights[most]:
			most = n
	if all <= 0.0:
		return
	for n in range(from, from + each):
		if n != most and weights[n] > 0.0:
			var steps := roundi(weights[n] / all * STEPS)
			left -= steps
			weights[n] = (steps + 0.3) / STEPS if steps > 0 else 0.0
	weights[most] = minf(1.0, (left + 0.3) / STEPS)


static func _to_foot(a: Array, foot: Dictionary, turn: Array[Transform3D]) -> void:
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var each := on.size() / points.size()
	for i in points.size():
		var from := i * each
		var high := 0.0
		var legs := 0.0
		for n in range(from, from + each):
			if weights[n] > 0.0:
				high += (turn[on[n]] * points[i]).y * weights[n]
				legs += weights[n] if foot.has(on[n]) else 0.0
		if legs == 0.0 or high >= HEEL.y:
			if high < FEET:
				_share_out(weights, from, each)
			continue
		var stays := smoothstep(HEEL.x, HEEL.y, high)
		var to := -1
		var given := 0.0
		for n in range(from, from + each):
			if weights[n] > 0.0 and foot.has(on[n]):
				to = foot[on[n]]
				given += weights[n] * (1.0 - stays)
				weights[n] *= stays
		# Onto what it has of the foot already, or in place of what it has least of.
		var least := from
		for n in range(from, from + each):
			if on[n] == to and weights[n] > 0.0:
				least = n
				break
			if weights[n] < weights[least]:
				least = n
		if on[least] != to:
			given += weights[least]
			weights[least] = 0.0
			on[least] = to
		weights[least] += given
		_share_out(weights, from, each)
	a[Mesh.ARRAY_BONES] = on
	a[Mesh.ARRAY_WEIGHTS] = weights


## Tells every point of her feet where it lies over the floor as she stands, so that the maps of
## her soles stay on her skin however her toes bend. Comes after `fit`.
func learn_prints() -> void:
	if _who.prints.size() < 2:
		return
	for m in _bare_meshes:
		if m.skin == null:
			continue
		var side := {}  # bind: -1 left foot, 1 right foot
		var turn: Array[Transform3D] = []
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			if b < 0:
				b = skeleton.find_bone(m.skin.get_bind_name(i))
			turn.append(_to_rig * skeleton.get_bone_global_rest(b) * m.skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
			if b >= 0 and _is_under(b, bones.leftFoot):
				side[i] = -1.0
			elif b >= 0 and _is_under(b, bones.rightFoot):
				side[i] = 1.0
		var skin_on := range(m.mesh.get_surface_count()).filter(func(s: int) -> bool:
			var mat := m.get_active_material(s) as ShaderMaterial
			return mat != null and mat.get_shader_parameter("ridges") != null)
		if skin_on.is_empty() or m.mesh.get_blend_shape_count() > 0:
			continue
		var made := ArrayMesh.new()
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var mat := m.get_active_material(s)
			var format := 0
			if a[Mesh.ARRAY_BONES] != null and a[Mesh.ARRAY_BONES].size() == a[Mesh.ARRAY_VERTEX].size() * 8:
				format = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			if s in skin_on:
				a[Mesh.ARRAY_CUSTOM0] = _over_floor(a, side, turn)
				format |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
				mat.set_shader_parameter("printed", true)
			made.add_surface_from_arrays(m.mesh.surface_get_primitive_type(s), a, [], {}, format)
			made.surface_set_material(s, mat)
			made.surface_set_name(s, m.mesh.surface_get_name(s))
		made.custom_aabb = m.mesh.custom_aabb
		m.mesh = made


## For each point: where on the maps of her soles, and 1 if it belongs to a foot. The left foot
## is the right one in a mirror.
func _over_floor(a: Array, side: Dictionary, turn: Array[Transform3D]) -> PackedFloat32Array:
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var each := on.size() / points.size()
	var area := _who.print_area
	var out := PackedFloat32Array()
	out.resize(points.size() * 3)
	for i in points.size():
		var which := 0.0
		for n in range(i * each, (i + 1) * each):
			which += weights[n] * side.get(on[n], 0.0)
		if which == 0.0:
			continue
		_share_out(weights, i * each, each)
		var p := Vector3.ZERO
		for n in range(i * each, (i + 1) * each):
			if weights[n] > 0.0:
				p += turn[on[n]] * points[i] * weights[n]
		out[i * 3] = (p.x * signf(which) - area.position.x) / area.size.x
		out[i * 3 + 1] = (p.z - area.position.y) / area.size.y
		out[i * 3 + 2] = 1.0
	a[Mesh.ARRAY_WEIGHTS] = weights
	return out


## The visible skin that hangs on a bone or on any bone below it, three points for every
## triangle, as the model stands at rest, in this node's space.
## `owners` is filled with the bone that each point follows most, `shares` with how much it
## follows this limb. The rest of it follows the bones above. `posed` is as she is right now.
func skin_of(bone: String, owners := PackedInt32Array(), shares := PackedFloat32Array(), posed := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var under := {}
	for i in skeleton.get_bone_count():
		under[i] = _is_under(i, bones[bone])
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if not m.visible or m.skin == null:
			continue
		var mine := {}
		var turn: Array[Transform3D] = []
		var names := PackedInt32Array()
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			if b < 0:
				b = skeleton.find_bone(m.skin.get_bind_name(i))
			names.append(b)
			if under.get(b, false):
				mine[i] = true
			turn.append(_to_rig * (skeleton.get_bone_global_pose(b) if posed else skeleton.get_bone_global_rest(b)) * m.skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
		if mine.is_empty():
			continue
		for s in m.mesh.get_surface_count():
			_skin_of_surface(m.mesh.surface_get_arrays(s), mine, turn, names, out, owners, shares)
	return out


static func _skin_of_surface(a: Array, mine: Dictionary, turn: Array[Transform3D],
		names: PackedInt32Array, out: PackedVector3Array, owners: PackedInt32Array, shares: PackedFloat32Array) -> void:
	if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_INDEX] == null:
		return
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var order: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var each := on.size() / points.size()
	var held := PackedByteArray()  # points that follow this bone more than any other
	held.resize(points.size())
	var most := PackedInt32Array()
	most.resize(points.size())
	var placed := PackedVector3Array()
	placed.resize(points.size())
	var held_by := PackedFloat32Array()
	held_by.resize(points.size())
	for i in points.size():
		var share := 0.0
		var top := 0.0
		for n in range(i * each, (i + 1) * each):
			if weights[n] > 0.0 and mine.has(on[n]):
				share += weights[n]
				if weights[n] > top:
					top = weights[n]
					most[i] = names[on[n]]
		if share < 0.5:
			continue
		held[i] = 1
		held_by[i] = share
		var p := Vector3.ZERO
		for n in range(i * each, (i + 1) * each):
			if weights[n] > 0.0:
				p += turn[on[n]] * points[i] * weights[n]
		placed[i] = p
	for t in range(0, order.size(), 3):
		if held[order[t]] and held[order[t + 1]] and held[order[t + 2]]:
			for n in 3:
				out.append(placed[order[t + n]])
				owners.append(most[order[t + n]])
				shares.append(held_by[order[t + n]])


## Resizes the model so that its hip joints are `height` above its soles.
## Finds the bones between hips and head, the shoulders and the balls of the feet.
func learn_back() -> void:
	var chain: Array[int] = []
	var b := skeleton.get_bone_parent(bones.head)
	while b >= 0 and b != bones.hips:
		chain.push_front(b)
		b = skeleton.get_bone_parent(b)
	for i in chain.size():
		var role := "spine%d" % i
		bones[role] = chain[i]
		spine.append(role)
	for side: String in ["left", "right"]:
		var shoulder := skeleton.get_bone_parent(bones[side + "UpperArm"])
		if shoulder >= 0 and shoulder not in chain and shoulder != bones.hips:
			bones[side + "Shoulder"] = shoulder
		for child in skeleton.get_bone_children(bones[side + "Foot"]):
			var name_of := skeleton.get_bone_name(child).to_lower()
			if "toe" in name_of or "ball" in name_of:
				bones[side + "Toes"] = child
				break
	_measure()


func fit(height: float) -> void:
	_height = height
	_model.transform = Transform3D(Basis.from_scale(Vector3.ONE * height / _hip_height())) * _model.transform
	_measure()


func _hip_height() -> float:
	return (_rest.leftUpperLeg.origin.y + _rest.rightUpperLeg.origin.y) / 2.0


func arm_length() -> float:
	return arm[0] + arm[1]


## All in this node's space. `up` runs from the hips to the neck. Arrays are left, right.
## `balls` is how the toes lie, which stay down while the heel comes up.
func pose(hips: Vector3, up: Vector3, forward: Vector3, head: Basis, hand_at: Array, ankles: Array, toes: Array,
		balls: Array, knees: Vector3, elbows: Array[Vector3]) -> void:
	var lean := _frame(up, forward) * _frame(Vector3.UP, Vector3.FORWARD).inverse()
	var mid: Vector3 = (_rest.leftUpperLeg.origin + _rest.rightUpperLeg.origin) / 2.0
	var low := lean * Basis(pelvis)
	_turn("hips", low)
	var origin: Vector3 = hips + low * (_rest.hips.origin - mid)
	_center.position = origin
	_center.rotation.y = lerp_angle(_center.rotation.y, atan2(-forward.x, -forward.z), 0.25)
	var parent := skeleton.get_bone_parent(bones.hips)
	var at := _to_rig.affine_inverse() * origin
	if parent >= 0:
		at = skeleton.get_bone_global_pose(parent).affine_inverse() * at
	skeleton.set_bone_pose_position(bones.hips, at)
	var below := "hips"
	var below_turn := low
	for i in spine.size():
		var turn := lean * Basis(pelvis.slerp(chest, float(i + 1) / maxf(1.0, spine.size() - 1)) if i < spine.size() - 1 else chest)
		if i > 0 and i == spine.size() - 1:
			turn = turn.slerp(head, neck)  # the neck bridges chest and head
		_turn_on(below, below_turn, spine[i], turn)
		below = spine[i]
		below_turn = turn
	for i in 2:
		var side: String = ["left", "right"][i]
		_reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", ankles[i], leg, knees if knee_ways[i] == null else knee_ways[i], Vector3.FORWARD)
		_turn(side + "Foot", toes[i])
		if bones.has(side + "Toes"):
			_turn_on(side + "Foot", toes[i], side + "Toes", balls[i])
		if bones.has(side + "Shoulder"):
			_turn(side + "Shoulder", lean * Basis(chest) * Basis(Vector3.BACK, shrug * (-1.0 if i == 0 else 1.0)))
		_reach(side + "UpperArm", side + "LowerArm", side + "Hand", _soften(joint(side + "UpperArm"), hand_at[i]).lerp(hand_at[i], firm[i]),
			arm, elbows[i], Vector3.BACK)
		if hands[i] != null:
			_hold_wrist(side, hands[i])
		else:
			if not palms[i].is_zero_approx():
				_bend_wrist(side, palms[i])
			if flat[i] > 0.0:
				_lay_hand(side, floor_turns[i], flat[i])
	_turn("head", head)
	_follow()
	var size := torso * HEAD_SIZE
	_look.follow(global_transform * (joint("head") + head * Vector3(0, size, 0)), global_basis * head, size)


## Where a bone has taken whatever is on it, from how it is at rest, in this node's space.
func moved(bone: String) -> Transform3D:
	var b: int = bones[bone]
	return _to_rig * skeleton.get_bone_global_pose(b) * skeleton.get_bone_global_rest(b).affine_inverse() * _to_rig.affine_inverse()


func joint(bone: String) -> Vector3:
	return _to_rig * skeleton.get_bone_global_pose(bones[bone]).origin


## For your own body: your eyes are inside the head, so it is folded away.
func hide_head() -> void:
	skeleton.set_bone_pose_scale(bones.head, Vector3.ONE * 0.001)


## An elbow that is almost straight snaps open and shut on the smallest movement of the hand.
## So an arm slows down before it is straight, and the hand ends a little short.
func _soften(shoulder: Vector3, hand: Vector3) -> Vector3:
	const EASY := 0.94  # of its length
	const REST := 0.055
	var way := hand - shoulder
	var far := way.length() / arm_length()
	if far <= EASY:
		return hand
	return shoulder + way * ((EASY + REST * (1.0 - exp((EASY - far) / REST))) / far)


## Two-bone reach. `rest_pole` is where the joint points in the rest pose.
func _reach(upper: String, lower: String, end: String, target: Vector3, length: Array, pole: Vector3,
		rest_pole: Vector3) -> void:
	var a := joint(upper)
	var middle := bend(a, target, length[0], length[1], pole)
	var reached := a + (target - a).limit_length((length[0] + length[1]) * 0.999)
	_aim(upper, lower, middle - a, pole, rest_pole)
	_aim(lower, end, reached - middle, pole, rest_pole)


## Turns a palm to face `way`. The forearm takes part of the twist, as real ones do, and
## the hand flattens against what it faces, no further than a wrist can go.
func _bend_wrist(side: String, way: Vector3) -> void:
	const BEND := 1.0
	const TWIST := 1.7
	var lower := side + "LowerArm"
	var hand := side + "Hand"
	var rest_dir: Vector3 = (_rest[hand].origin - _rest[lower].origin).normalized()
	var rest_palm := (Vector3.DOWN - rest_dir * Vector3.DOWN.dot(rest_dir)).normalized()
	var now := (_to_rig * skeleton.get_bone_global_pose(bones[lower])).basis.orthonormalized() \
		* (_rest[lower].basis as Basis).orthonormalized().inverse()
	var fingers := (now * rest_dir).normalized()
	var palm := (now * rest_palm).normalized()
	var share := minf(1.0, way.length())
	var goal := way.normalized()
	var flat := goal - fingers * goal.dot(fingers)
	if flat.length() < 0.05:
		return
	var twist := clampf(palm.signed_angle_to(flat, fingers), -TWIST, TWIST) * share
	now = Basis(fingers, twist * 0.45) * now
	_turn(lower, now)
	var turned := Basis(fingers, twist * 0.55) * now
	var hinge := fingers.cross(flat).normalized()
	# Fingers lie along the surface the palm faces.
	var bend := clampf(asin(clampf(goal.dot(fingers), -1.0, 1.0)), -BEND, BEND) * share
	_turn_on(lower, now, hand, Basis(hinge, -bend) * turned)


var _rolled := {}  # how far each forearm rolled last time
var _rolled_at := {}  # in which frame that was
const ROLLS := 8.0  # radians per second


## Turns a hand all the way to where it has to be. The forearm rolls along with it, or the
## skin of her wrist would be wrung like a towel.
func _hold_wrist(side: String, turn: Basis) -> void:
	var lower := side + "LowerArm"
	var now := (_to_rig * skeleton.get_bone_global_pose(bones[lower])).basis.orthonormalized() \
		* (_rest[lower].basis as Basis).orthonormalized().inverse()
	var along: Vector3 = (now * (_rest[side + "Hand"].origin - _rest[lower].origin)).normalized()
	# Only the part of the turn that goes round the forearm.
	var by := (turn * now.inverse()).get_rotation_quaternion()
	var roll := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(along), by.w), -PI, PI)
	# Almost half a turn is the same either way round, so it stays with the way it went.
	var last: float = _rolled.get(side, 0.0)
	if absf(roll - last) > PI and absf(roll) > PI * 0.75:
		roll += TAU * signf(last)
	# When it has to go the other way round after all, it takes its time.
	var frame := Engine.get_physics_frames()
	if frame - int(_rolled_at.get(side, -9)) <= 1:
		roll = move_toward(last, roll, ROLLS * get_physics_process_delta_time())
	_rolled_at[side] = frame
	_rolled[side] = roll
	now = Basis(along, roll * 0.8) * now
	_turn(lower, now)
	_turn_on(lower, now, side + "Hand", turn)


## From how the hand hangs now to that turn, `share` of the way.
func _lay_hand(side: String, turn: Basis, share: float) -> void:
	var lower: int = bones[side + "LowerArm"]
	var hand: int = bones[side + "Hand"]
	var was := [skeleton.get_bone_pose_rotation(lower), skeleton.get_bone_pose_rotation(hand)]
	_hold_wrist(side, turn)
	if share < 1.0:
		skeleton.set_bone_pose_rotation(lower, (was[0] as Quaternion).slerp(skeleton.get_bone_pose_rotation(lower), share))
		skeleton.set_bone_pose_rotation(hand, (was[1] as Quaternion).slerp(skeleton.get_bone_pose_rotation(hand), share))


## The turn that brings a right hand to what it holds along `fingers`, with its thumb on the
## `thumb` side of it as far as possible.
func hand_turn(thumb: Vector3, fingers: Vector3, how := grip) -> Basis:
	return _pair(fingers, thumb) * _pair(how.at, how.across).inverse()


static func _pair(first: Vector3, second: Vector3) -> Basis:
	var x := first.normalized()
	var y := second - x * second.dot(x)
	if y.length() < 0.05:
		y = x.cross(Vector3.UP) if absf(x.y) < 0.9 else x.cross(Vector3.RIGHT)
	y = y.normalized()
	return Basis(x, y, x.cross(y))


## From the grip she has on you anywhere else to a narrow one, straight fingers that fit between
## the walls of a room in the dollhouse, and back.
func beak(amount: float) -> void:
	if amount == beaked or not _beak.ready:
		return
	beaked = amount
	if amount <= 0.0 or amount >= 1.0:
		grip = _round if amount <= 0.0 else _beak
		return
	grip = Grip.new()
	grip.at = _round.at.lerp(_beak.at, amount)
	grip.across = _round.across.slerp(_beak.across, amount)
	grip.ahead = _round.ahead
	grip.thumb = _round.thumb
	grip.pads = _round.pads
	grip.ready = true
	for b: int in _round.turns:
		grip.turns[b] = [(_round.turns[b][0] as Quaternion).slerp(_beak.turns[b][0], amount), (_round.turns[b][1] as Quaternion).slerp(_beak.turns[b][1], amount)]


## 0 is an open hand, 1 is closed on something as thick as you are.
func pinch(amount: float, thumb := 1.0) -> void:
	for b: int in grip.turns:
		var by := amount * thumb if b in grip.thumb else amount
		skeleton.set_bone_pose_rotation(b, (grip.turns[b][0] as Quaternion).slerp(grip.turns[b][1], by))
	_curled["rightHand"] = INF  # so that curling starts afresh


## The same with her left hand.
func pinch_left(amount: float) -> void:
	for b: int in left_grip.turns:
		skeleton.set_bone_pose_rotation(b, (left_grip.turns[b][0] as Quaternion).slerp(left_grip.turns[b][1], amount))
	_curled["leftHand"] = INF


## Her right hand with only its first finger out, bent by `hook` radians per joint.
func point(hook: float) -> void:
	for c: Array in _curls.get("rightHand", []):
		var first: bool = "index" in skeleton.get_bone_name(c[0]).to_lower()
		skeleton.set_bone_pose_rotation(c[0], _bent(c, hook if first else 1.35))
	# Her thumb lies over the others.
	for b: int in _beak.thumb:
		skeleton.set_bone_pose_rotation(b, _beak.turns[b][1])
	_curled["rightHand"] = INF


## A closed hand, 0 left or 1 right, that opens from 1 to 0.
func fist(i: int, amount: float) -> void:
	var side: String = ["leftHand", "rightHand"][i]
	for c: Array in _curls.get(side, []):
		skeleton.set_bone_pose_rotation(c[0], _bent(c, lerpf(0.12, 1.35, amount)))
	# Her thumb lies over her fingers, and is the first to let go.
	var how := left_grip if i == 0 else _beak
	for b: int in how.thumb:
		skeleton.set_bone_pose_rotation(b, skeleton.get_bone_rest(b).basis.get_rotation_quaternion().slerp(how.turns[b][1], smoothstep(0.35, 1.0, amount)))
	_curled[side] = INF


## Every bone in the fingers of a hand, 0 left or 1 right, and how it is turned.
func fingers_now(i: int) -> Dictionary:
	var how := left_grip if i == 0 else grip
	var now := {}
	for b: int in how.turns:
		now[b] = skeleton.get_bone_pose_rotation(b)
	for c: Array in _curls.get(["leftHand", "rightHand"][i], []):
		now[c[0]] = skeleton.get_bone_pose_rotation(c[0])
	return now


func set_fingers(now: Dictionary, from := {}, share := 1.0) -> void:
	for b: int in now:
		skeleton.set_bone_pose_rotation(b, (from.get(b, now[b]) as Quaternion).slerp(now[b], share))


## The first joint of that finger.
func _finger_root() -> int:
	if _finger == -2:
		_finger = -1
		for c: Array in _curls.get("rightHand", []):
			var b: int = c[0]
			var above := skeleton.get_bone_name(skeleton.get_bone_parent(b)).to_lower()
			if "index" in skeleton.get_bone_name(b).to_lower() and ("index" not in above or "palm" in above):
				_finger = b
	return _finger


## The end of that finger, in this node's space.
func fingertip() -> Vector3:
	return _skin_at(grip.pads[1]) if grip.pads.size() > 1 else joint("rightHand")


## The middle between the pads of her fingers, without the thumb.
func finger_pads() -> Vector3:
	var sum := Vector3.ZERO
	for i in range(1, grip.pads.size()):
		sum += _skin_at(grip.pads[i])
	return sum / (grip.pads.size() - 1) if grip.pads.size() > 1 else joint("rightHand")


func finger_joint() -> Vector3:
	return (_to_rig * skeleton.get_bone_global_pose(_finger_root())).origin if _finger_root() >= 0 else joint("rightHand")


## From her wrist to the end of it.
func reach_of_finger() -> float:
	return fingertip().distance_to(joint("rightHand"))


## The turn of a hand, her right one unless told otherwise, with its fingers along `way` and
## its palm facing `palm`.
func flat_hand(way: Vector3, palm := Vector3.DOWN, i := 1) -> Basis:
	if i == 1:
		return _pair(way, way.cross(palm)) * _pair(grip.ahead, Vector3.FORWARD).inverse()
	return _pair(way, way.cross(palm)) * _pair((grip.ahead as Vector3) * Vector3(-1, 1, 1), Vector3.BACK).inverse()


## From her wrist to the tip of her middle finger, held straight.
func hand_length() -> float:
	if _hand_long <= 0.0:
		var hand: Vector3 = _rest.rightHand.origin
		for p in skin_of("rightHand"):
			_hand_long = maxf(_hand_long, (p - hand).dot(grip.ahead))
	return _hand_long


## The turn of her right hand that points that finger along `way`, with her thumb toward `thumb`.
func point_turn(way: Vector3, thumb: Vector3) -> Basis:
	return _pair(way, thumb) * _pair(grip.ahead, Vector3.FORWARD).inverse()


## The fingers of her right hand side by side and her thumb against them, from 0 to 1.
## Spread as the model has them they don't fit through a hole. Comes after `curl`.
func close_fingers(amount: float) -> void:
	if _closing.is_empty():
		_find_closing()
	for c: Array in _closing:
		var now: Quaternion = c[3] if (c[2] as Array).is_empty() else _bent(c[2], curled("rightHand"))
		skeleton.set_bone_pose_rotation(c[0], Quaternion(c[1], c[4] * amount) * now)


## Bone, axis, its curl, how it rests and how far it turns.
var _closing := []


func _find_closing() -> void:
	var roots := {}
	for b in skeleton.get_bone_count():
		var name_of := skeleton.get_bone_name(b).to_lower()
		if not _is_under(b, bones.rightHand) or "palm" in name_of or skeleton.get_bone_children(b).is_empty():
			continue
		for f: String in ["thumb", "index", "middle", "ring", "little", "pinky"]:
			if f in name_of and not roots.has(f):
				roots[f] = b
	if not roots.has("middle"):
		return
	var way := func(b: int) -> Vector3:
		var to := (_to_rig * skeleton.get_bone_global_rest(skeleton.get_bone_children(b)[0])).origin - (_to_rig * skeleton.get_bone_global_rest(b)).origin
		return (to * Vector3(1, 0, 1)).normalized()
	var ahead: Vector3 = way.call(roots.middle)
	for f: String in roots:
		if f == "middle":
			continue
		var b: int = roots[f]
		var above := (_to_rig * skeleton.get_bone_global_rest(skeleton.get_bone_parent(b))).basis.orthonormalized()
		var by := (way.call(b) as Vector3).signed_angle_to(ahead, Vector3.UP)
		by = clampf(by * (0.75 if f == "thumb" else 1.0), -0.7, 0.7)
		var bends := (_curls.get("rightHand", []) as Array).filter(func(c: Array) -> bool: return c[0] == b)
		_closing.append([b, (above.inverse() * Vector3.UP).normalized(), bends[0] if not bends.is_empty() else [],
			skeleton.get_bone_rest(b).basis.get_rotation_quaternion(), by])


## Lets the thumb go back after holding something.
func relax_thumb(how := grip) -> void:
	for b: int in how.turns:
		skeleton.set_bone_pose_rotation(b, skeleton.get_bone_rest(b).basis.get_rotation_quaternion())


## Works out once how her thumb and fingertips meet. Every model has other hands, so the
## thumb feels its way to the fingertips. `gap` is the room left between them.
func learn_grip(gap: float) -> void:
	grip = _learn_grip("rightHand", gap)
	_round = grip
	_beak = _learn_grip("rightHand", gap, NARROW, 0.8)
	left_grip = _learn_grip("leftHand", gap)


func _learn_grip(hand: String, gap: float, bends := BENDS, opens := 0.35) -> Grip:
	var how := Grip.new()
	var chains := {}
	for i in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(i).to_lower()
		if not _is_under(i, bones[hand]) or "palm" in bone_name:
			continue
		for f: String in ["thumb", "index", "middle", "ring", "little", "pinky"]:
			if f in bone_name:
				var key := "little" if f == "pinky" else f
				if not chains.has(key):
					chains[key] = []
				chains[key].append(i)
	for f: String in ["thumb", "index", "middle"]:
		if chains.get(f, []).size() < 2:
			return how
	for b: int in chains.values().reduce(func(a: Array, x: Array) -> Array: return a + x, []):
		var rest := skeleton.get_bone_rest(b).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(b, rest)
		how.turns[b] = [rest, rest]
	# Skin near the end of every finger, on the inside.
	var owners := PackedInt32Array()
	var skin := skin_of(hand, owners)
	var pads := {}
	for f: String in ["thumb", "index", "middle"]:
		pads[f] = _pad(chains[f].back(), skin, owners)
	for c: Array in _curls.get(hand, []):
		for f: String in bends:
			var n: int = chains.get(f, []).find(c[0])
			if n >= 0 and n < 3:
				how.turns[c[0]] = [Quaternion(c[1], bends[f][n] * opens) * (c[2] as Quaternion), Quaternion(c[1], bends[f][n]) * (c[2] as Quaternion)]
	for b: int in how.turns:
		skeleton.set_bone_pose_rotation(b, how.turns[b][1])
	_curled[hand] = INF
	var tips := (_skin_at(pads.index) + _skin_at(pads.middle)) / 2.0
	# The fingertips face back along the palm, and the thumb comes from there.
	var out := _facing_of(pads.index).slerp(_facing_of(pads.middle), 0.5).normalized()
	var goal := tips + out * gap
	var thumb: Array = chains.thumb
	for turn in 30:
		for n in range(thumb.size() - 1, -1, -1):
			var b: int = thumb[n]
			var pose_ := _to_rig * skeleton.get_bone_global_pose(b)
			var a := _skin_at(pads.thumb) - pose_.origin
			var to := goal - pose_.origin
			if a.length() < 0.01 or to.length() < 0.01:
				continue
			var by := Quaternion(a.normalized(), to.normalized())
			by = Quaternion.IDENTITY.slerp(by, 0.35)
			var parent := (_to_rig * skeleton.get_bone_global_pose(skeleton.get_bone_parent(b))).basis.get_rotation_quaternion()
			var want := (parent.inverse() * by * parent) * skeleton.get_bone_pose_rotation(b)
			var rest: Quaternion = how.turns[b][0]
			var bent := rest.angle_to(want)
			skeleton.set_bone_pose_rotation(b, rest.slerp(want, minf(1.0, 0.95 / maxf(bent, 0.001))).normalized())
	for b: int in thumb:
		how.turns[b][1] = skeleton.get_bone_pose_rotation(b)
		if opens > 0.5:
			how.turns[b][0] = (how.turns[b][0] as Quaternion).slerp(how.turns[b][1], 0.5)
	how.thumb = thumb
	var met := _skin_at(pads.thumb)
	how.across = (met - tips).normalized()
	how.at = (met + tips) / 2.0 - joint(hand)
	how.ahead = ((_to_rig * skeleton.get_bone_global_rest(chains.middle[0])).origin - joint(hand)).normalized()
	how.pads.assign(pads.values())
	how.ready = true
	relax_thumb(how)
	return how


## The pad of a fingertip: [bone, place in its space, way it faces in its space].
func _pad(bone: int, skin: PackedVector3Array, owners: PackedInt32Array) -> Array:
	var rest := _to_rig * skeleton.get_bone_global_rest(bone)
	var parent := (_to_rig * skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone))).origin
	var along := (rest.origin - parent).normalized()
	var under := (Vector3.DOWN - along * Vector3.DOWN.dot(along)).normalized()
	if "thumb" in skeleton.get_bone_name(bone).to_lower():
		# A thumb's inside faces the fingers.
		under = along.cross(Vector3.DOWN.cross(along)).normalized()
	var far := 0.0
	for i in skin.size():
		if owners[i] == bone:
			far = maxf(far, (skin[i] - rest.origin).dot(along))
	var best := rest.origin + along * far * 0.6
	var low := -INF
	for i in skin.size():
		if owners[i] != bone:
			continue
		var d := (skin[i] - rest.origin).dot(along)
		if d < far * 0.45 or d > far * 0.8:
			continue
		var deep := (skin[i] - rest.origin).dot(under)
		if deep > low:
			low = deep
			best = rest.origin + along * far * 0.62 + under * deep
	return [bone, rest.affine_inverse() * best, (rest.basis.orthonormalized().inverse() * under).normalized()]


func _skin_at(pad: Array) -> Vector3:
	return _to_rig * skeleton.get_bone_global_pose(pad[0]) * (pad[1] as Vector3)


func _facing_of(pad: Array) -> Vector3:
	return ((_to_rig * skeleton.get_bone_global_pose(pad[0])).basis.orthonormalized() * (pad[2] as Vector3)).normalized()


## Bends the fingers or toes of "leftHand", "rightHand", "leftFoot" or "rightFoot", in radians per joint.
func curl(group: String, amount: float) -> void:
	if not _curls.has(group) or absf(_curled.get(group, 0.0) - amount) < 0.004 and (amount != 0.0 or _curled.get(group, 0.0) == 0.0):
		return
	_curled[group] = amount
	for c: Array in _curls[group]:
		skeleton.set_bone_pose_rotation(c[0], _bent(c, amount))


## Toes pull up from where they start. The joints further out only bend down, and hang a
## little while the first one is up.
func _bent(c: Array, amount: float) -> Quaternion:
	if amount < 0.0 and bones.has("leftToes") and skeleton.get_bone_parent(c[0]) not in [bones.leftToes, bones.get("rightToes", -1)]:
		amount *= -0.3
	return Quaternion(c[1], amount) * (c[2] as Quaternion)


## How a bare foot gives under weight: a little lower and a little wider. People's feet get about
## 2.5% wider and 1.5% longer from sitting to standing, and more in a step (PMC9974320).
static func squash(weight: float) -> Vector3:
	return Vector3(1.0 + 0.04 * weight, 1.0 - 0.06 * weight, 1.0 + 0.015 * weight)


## Weight on a foot, 0 left or 1 right: the sole flattens and the toes spread.
func press(i: int, weight: float) -> void:
	if absf(_pressed[i] - weight) < 0.01 and (weight != 0.0 or _pressed[i] == 0.0):
		return
	_pressed[i] = weight
	var side: String = ["left", "right"][i]
	var give := squash(weight)
	var foot: Basis = (_rest[side + "Foot"].basis as Basis).orthonormalized()
	var along := Vector3.ZERO
	for axis in 3:
		var d := foot[axis]
		along[axis] = give.x * d.x * d.x + give.y * d.y * d.y + give.z * d.z * d.z
	skeleton.set_bone_pose_scale(bones[side + "Foot"], along)
	if not bones.has(side + "Toes"):
		return
	var ball: Transform3D = _rest[side + "Toes"]
	for toe in skeleton.get_bone_children(bones[side + "Toes"]):
		var rest := skeleton.get_bone_rest(toe)
		var aside: float = (_to_rig * skeleton.get_bone_global_rest(toe)).origin.x - ball.origin.x
		# Outward from the middle of the foot, by where each toe starts.
		var fan := Quaternion((ball.basis.orthonormalized().inverse() * Vector3.UP).normalized(), clampf(-aside * 0.13, -0.12, 0.12) * weight)
		for c: Array in _curls.get(side + "Foot", []):
			if c[0] == toe:
				c[2] = fan * rest.basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(toe, _bent(c, _curled.get(side + "Foot", 0.0)))


func curled(group: String) -> float:
	return _curled.get(group, 0.0)


func face(role: String, amount: float) -> void:
	for shape: Array in _faces.get(role, []):
		shape[0].set_blend_shape_value(shape[1], amount)


func has_face(role: String) -> bool:
	return _faces.has(role)


static func bend(a: Vector3, b: Vector3, la: float, lb: float, hint: Vector3) -> Vector3:
	var d := b - a
	var dist := clampf(d.length(), absf(la - lb) + 0.001, (la + lb) * 0.999)
	var dir := d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var along := (la * la - lb * lb + dist * dist) / (2.0 * dist)
	var out := sqrt(maxf(0.0, la * la - along * along))
	var side := hint - dir * hint.dot(dir)
	side = side.normalized() if side.length() > 0.01 else dir.cross(Vector3.RIGHT).normalized()
	return a + dir * along + side * out


func _aim(bone: String, child: String, dir: Vector3, pole: Vector3, rest_pole: Vector3) -> void:
	var rest_dir: Vector3 = _rest[child].origin - _rest[bone].origin
	_turn(bone, _frame(dir, pole) * _frame(rest_dir, rest_pole).inverse())


## Rotates a bone away from its rest pose by `turn`, given in this node's space.
func _turn(bone: String, turn: Basis) -> void:
	var b: int = bones[bone]
	var into := _to_rig.basis.orthonormalized().inverse()
	var want: Basis = into * turn * (_rest[bone].basis as Basis).orthonormalized()
	var parent := skeleton.get_bone_parent(b)
	if parent >= 0:
		want = skeleton.get_bone_global_pose(parent).basis.orthonormalized().inverse() * want
	skeleton.set_bone_pose_rotation(b, want.orthonormalized().get_rotation_quaternion())


## The same for a bone right above one that was just turned. It asks the skeleton nothing,
## which would make it work out every bone again.
func _turn_on(parent: String, parent_turn: Basis, bone: String, turn: Basis) -> void:
	var from := parent_turn * (_rest[parent].basis as Basis).orthonormalized()
	var want := from.inverse() * turn * (_rest[bone].basis as Basis).orthonormalized()
	skeleton.set_bone_pose_rotation(bones[bone], want.orthonormalized().get_rotation_quaternion())


static func _frame(dir: Vector3, pole: Vector3) -> Basis:
	var y := dir.normalized()
	var x := pole.cross(y)
	if x.length() < 0.01:
		x = Vector3.RIGHT.cross(y) if absf(y.x) < 0.9 else Vector3.UP.cross(y)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


func _map_bones(state: GLTFState) -> void:
	var extensions: Dictionary = state.json.get("extensions", {})
	var table := {}
	if extensions.has("VRMC_vrm"):
		var human: Dictionary = extensions.VRMC_vrm.humanoid.humanBones
		for b: String in human:
			table[b] = human[b].node
	elif extensions.has("VRM"):
		for b: Dictionary in extensions.VRM.humanoid.humanBones:
			table[b.bone] = b.node
	var nodes := state.get_nodes()
	for b: String in table:
		var i := skeleton.find_bone(nodes[int(table[b])].resource_name)
		if i >= 0:
			bones[b] = i
	_find_helpers(state.json.get("nodes", []), nodes)
	for i in skeleton.get_bone_count():
		var role := guess(skeleton.get_bone_name(i))
		if role != "" and not bones.has(role):
			bones[role] = i
	for role: String in _who.bones:
		var named := skeleton.find_bone(_who.bones[role])
		if named >= 0:
			bones[role] = named


## VRM 1.0 files can have bones that copy or aim at another bone.
func _find_helpers(json_nodes: Array, nodes: Array[GLTFNode]) -> void:
	for n in json_nodes.size():
		var constraint: Dictionary = json_nodes[n].get("extensions", {}).get("VRMC_node_constraint", {}).get("constraint", {})
		for kind: String in constraint:
			if kind not in ["roll", "aim", "rotation"]:
				continue
			var rule: Dictionary = constraint[kind]
			var bone := skeleton.find_bone(nodes[n].resource_name)
			var source := skeleton.find_bone(nodes[int(rule.source)].resource_name)
			if bone < 0 or source < 0:
				continue
			var axis: String = rule.get("rollAxis", rule.get("aimAxis", "PositiveX"))
			_helpers.append({
				"kind": kind, "bone": bone, "source": source, "weight": rule.get("weight", 1.0),
				"axis": Vector3("X" in axis, "Y" in axis, "Z" in axis) * (-1.0 if axis.begins_with("Negative") else 1.0),
			})
	_helpers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.bone < b.bone)


## The formulas are the ones in the VRMC_node_constraint specification.
func _follow() -> void:
	for h in _helpers:
		var rest := skeleton.get_bone_rest(h.bone).basis.get_rotation_quaternion()
		var want := rest
		if h.kind == "aim":
			var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(h.bone))
			var around := parent.basis.get_rotation_quaternion()
			var here := parent * skeleton.get_bone_pose_position(h.bone)
			var to := here.direction_to(skeleton.get_bone_global_pose(h.source).origin)
			want = around.inverse() * Quaternion(around * rest * (h.axis as Vector3), to) * around * rest
		else:
			var source_rest := skeleton.get_bone_rest(h.source).basis.get_rotation_quaternion()
			var turned := source_rest.inverse() * skeleton.get_bone_pose_rotation(h.source)
			if h.kind == "roll":
				turned = rest.inverse() * source_rest * turned * source_rest.inverse() * rest
				turned = Quaternion(h.axis, turned * (h.axis as Vector3)).inverse() * turned
			want = rest * turned
		skeleton.set_bone_pose_rotation(h.bone, rest.slerp(want.normalized(), h.weight))


## The humanoid role behind a bone name such as "mixamorig_LeftUpLeg" or "thigh.L".
static func guess(bone_name: String) -> String:
	var cleaner := RegEx.create_from_string("[^a-z]+")
	var words := cleaner.sub(bone_name.to_snake_case().to_lower(), " ", true).strip_edges().split(" ", false)
	var side := ""
	var core := ""
	for w in words:
		if w in ["left", "l"]:
			side = "left"
		elif w in ["right", "r"]:
			side = "right"
		elif w not in ["mixamorig", "j", "bip", "c", "def", "bone", "character", "armature"]:
			core += w
	for role: String in NAMES:
		if core in NAMES[role]:
			var middle := role == role.to_lower()
			if middle and side == "":
				return role
			if not middle and side != "":
				return side + role
	return ""


## Turns the model to face -Z with its soles at zero, whatever way it was made.
func _stand_straight() -> void:
	_measure()
	var right: Vector3 = _rest.rightUpperLeg.origin - _rest.leftUpperLeg.origin
	right.y = 0.0
	var spin := Basis(Vector3.UP, right.signed_angle_to(Vector3.RIGHT, Vector3.UP))
	_model.transform = Transform3D(spin) * _model.transform
	_measure()
	var middle: Vector3 = _rest.hips.origin
	_model.position -= Vector3(middle.x, 0, middle.z)
	_measure()


func _measure() -> void:
	_to_rig = Transform3D.IDENTITY
	var node: Node = skeleton
	while node != self and node is Node3D:
		_to_rig = (node as Node3D).transform * _to_rig
		node = node.get_parent()
	for b: String in bones:
		_rest[b] = _to_rig * skeleton.get_bone_global_rest(bones[b])
	leg = [_apart("leftUpperLeg", "leftLowerLeg"), _apart("leftLowerLeg", "leftFoot")]
	arm = [_apart("leftUpperArm", "leftLowerArm"), _apart("leftLowerArm", "leftHand")]
	torso = _rest.head.origin.y - _hip_height()
	ankle_height = _rest.leftFoot.origin.y
	# The springs count in the units of this node. Without its scale she was a hundred metres
	# tall to them, and everything trailed far behind her when she bent down.
	_center.scale = Vector3.ONE * _to_rig.basis.get_scale().y


func _apart(a: String, b: String) -> float:
	return (_rest[a].origin as Vector3).distance_to(_rest[b].origin)


## Which way a toe points, along the floor. Feet stand turned out a little, and a toe that
## bends across its own length twists to the side.
func _toe_way(bone: int) -> Vector3:
	var at := (_to_rig * skeleton.get_bone_global_rest(bone)).origin
	var kids := skeleton.get_bone_children(bone)
	var to := Vector3.ZERO
	if not kids.is_empty():
		to = (_to_rig * skeleton.get_bone_global_rest(kids[0])).origin - at
	else:
		to = at - (_to_rig * skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone))).origin
	to.y = 0.0
	return to.normalized() if to.length() > 0.01 else Vector3.FORWARD


## Every joint below a hand, or below the toes, closes toward the palm or the sole.
func _find_curls() -> void:
	for i in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(i).to_lower()
		if "thumb" in bone_name or "palm" in bone_name or skeleton.get_bone_children(i).is_empty() and "end" in bone_name:
			continue
		for group: String in ["leftHand", "rightHand", "leftFoot", "rightFoot"]:
			var up := skeleton.get_bone_parent(i)
			var depth := 1
			while up >= 0 and up != bones[group]:
				up = skeleton.get_bone_parent(up)
				depth += 1
			# The first joint of a foot is the ball of the foot, which stays flat.
			if up < 0 or (depth < 2 and "Foot" in group):
				continue
			var ahead := _toe_way(i) if "Foot" in group else (Vector3.LEFT if group == "leftHand" else Vector3.RIGHT)
			var above := _to_rig * skeleton.get_bone_global_rest(skeleton.get_bone_parent(i))
			var axis := (above.basis.orthonormalized().inverse() * ahead.cross(Vector3.DOWN)).normalized()
			if not _curls.has(group):
				_curls[group] = []
			_curls[group].append([i, axis, skeleton.get_bone_rest(i).basis.get_rotation_quaternion()])


func _find_faces() -> void:
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for i in m.get_blend_shape_count():
			var shape := String((m.mesh as ArrayMesh).get_blend_shape_name(i)).to_lower()
			for role: String in FACE:
				if shape in _who.faces.get(role, FACE[role]):
					if not _faces.has(role):
						_faces[role] = []
					_faces[role].append([m, i])


## The bones that turn her eyes: the ones named by a VRM file or by character.cfg, or else
## those that carry an iris. Without any, only her head turns.
func _find_eyes() -> void:
	var on := {}  # bone: points of the eye at rest, in this node's space
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			var low := mat.resource_name.to_lower() if mat != null else ""
			if not IRIS.any(func(w: String) -> bool: return w in low):
				continue
			var arrays := m.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := joints.size() / maxi(1, points.size())
			for i in points.size():
				var most := i * per
				for j in range(i * per, (i + 1) * per):
					if weights[j] > weights[most]:
						most = j
				var bind := joints[most]
				var b := m.skin.get_bind_bone(bind)
				if b < 0:
					b = skeleton.find_bone(m.skin.get_bind_name(bind))
				if not on.has(b):
					on[b] = PackedVector3Array()
				on[b].append(_to_rig * skeleton.get_bone_global_rest(b) * m.skin.get_bind_pose(bind) * points[i])
	var named := [bones.get("leftEye", -1), bones.get("rightEye", -1)]
	for b: int in on:
		if b == bones.head or not _is_under(b, bones.head) or (named.max() >= 0 and b not in named):
			continue
		var box := AABB(on[b][0], Vector3.ZERO)
		for p: Vector3 in on[b]:
			box = box.expand(p)
		var middle := box.get_center()
		var big := _to_rig.basis.get_scale().y
		_eyes.append({"bone": b, "at": (middle - (_rest.head as Transform3D).origin) / big, "width": box.size.x / big, "slope": _slope(on[b], middle)})
	if _eyes.size() != 2:
		_eyes.clear()  # one bone for both eyes, or something else that isn't a pair


## How much further back an iris lies for every metre to the side and up: a face curves away
## toward the ears, and an iris that kept its depth would come out through the lids.
static func _slope(points: PackedVector3Array, middle: Vector3) -> Vector2:
	var xx := 0.0
	var yy := 0.0
	var xz := 0.0
	var yz := 0.0
	for p in points:
		var d := p - middle
		xx += d.x * d.x
		yy += d.y * d.y
		xz += d.x * d.z
		yz += d.y * d.z
	return Vector2(xz / maxf(xx, 1e-12), yz / maxf(yy, 1e-12))


func has_eyes() -> bool:
	return not _eyes.is_empty()


## Middle of the iris `i` as it is now, in this node's space.
func eye(i: int) -> Vector3:
	return joint("head") + head_turn() * (_eyes[i].at as Vector3) * _to_rig.basis.get_scale().y


## How her head is turned from the way it is at rest.
func head_turn() -> Basis:
	return (_to_rig * skeleton.get_bone_global_pose(bones.head)).basis.orthonormalized() * (_rest.head.basis as Basis).orthonormalized().inverse()


## Turns an eye by radians to her right and up, from straight ahead. Eyes of this style are
## nearly flat, so an iris slides over the white instead of turning around a ball.
func turn_eye(i: int, turn: Vector2) -> void:
	var e := _eyes[i]
	var far: float = e.width * _to_rig.basis.get_scale().y
	var by := Vector3(clampf(turn.x / EYE_TURN, -1.0, 1.0) * EYE_SLIDE.x, clampf(turn.y / EYE_TILT, -1.0, 1.0) * EYE_SLIDE.y, 0.0) * far
	by.z = (by.x * e.slope.x + by.y * e.slope.y) * 1.4
	var up := skeleton.get_bone_parent(e.bone)
	var above := (_to_rig * skeleton.get_bone_global_rest(up)).affine_inverse()
	skeleton.set_bone_pose_position(e.bone, above * ((_to_rig * skeleton.get_bone_global_rest(e.bone)).origin + by))


## The middle of her open mouth at rest, from the head joint: wherever opening it moves her
## face. Zero for a face that can't.
func mouth_from_head() -> Vector3:
	if _mouth != Vector3.ZERO or not _faces.has("open"):
		return _mouth
	var widest: Array = _faces.get("gape", _faces.open)[0]
	var m: MeshInstance3D = widest[0]
	var shape: int = widest[1]
	if m.skin == null:
		return _mouth
	var turn := Transform3D.IDENTITY
	for i in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(i)
		if b < 0:
			b = skeleton.find_bone(m.skin.get_bind_name(i))
		if b == bones.head:
			turn = _to_rig * skeleton.get_bone_global_rest(b) * m.skin.get_bind_pose(i)
	var moved := Vector3.ZERO
	var all := 0.0
	var front := -INF
	var relative := (m.mesh as ArrayMesh).blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	for s in m.mesh.get_surface_count():
		var here: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var to: PackedVector3Array = m.mesh.surface_get_blend_shape_arrays(s)[shape][Mesh.ARRAY_VERTEX]
		for i in here.size():
			var by := to[i] if relative else to[i] - here[i]
			var share := by.length_squared()
			if share < 1e-9:
				continue
			var at := turn * (here[i] + by * 0.5)
			moved += at * share
			all += share
			front = maxf(front, -at.z)
	if all > 0.0:
		_mouth = moved / all
		_mouth.z = lerpf(_mouth.z, -front, 0.7)
		_mouth -= (_rest.head as Transform3D).origin
	return _mouth


## Where her lips are now and how her head is turned, in this node's space.
func mouth() -> Transform3D:
	var now := (_to_rig * skeleton.get_bone_global_pose(bones.head)).basis.orthonormalized() * (_rest.head.basis as Basis).orthonormalized().inverse()
	return Transform3D(now, joint("head") + now * mouth_from_head())


## The parts of her face around the mouth, which are in the way of someone inside it.
func show_face(on: bool) -> void:
	for shape: Array in _faces.get("open", []):
		(shape[0] as MeshInstance3D).visible = on
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var n := String(m.name).to_lower()
		if "teeth" in n or "tongue" in n or "mouth" in n:
			m.visible = on


## Hair and loose clothes swing on springs that the engine runs.
func _add_sway() -> void:
	var chains := []
	for i in skeleton.get_bone_count():
		if not _is_loose(i) or _is_loose(skeleton.get_bone_parent(i)) or _inside and _is_under(i, bones.head):
			continue
		_collect_chains(i, i, chains)
	if chains.is_empty():
		return
	_sway = SpringBoneSimulator3D.new()
	# Your own body is posed with every picture. Springs that ran with the physics were
	# overwritten right after, so that nothing you wore ever moved.
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE if _inside \
		else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	skeleton.add_child(_sway)
	if _center.get_parent() == null:
		add_child(_center)
	_sway.setting_count = chains.size()
	for c in chains.size():
		_sway.set_root_bone(c, chains[c][0])
		_sway.set_end_bone(c, chains[c][1])
		# Measured from her hips, or every step would whip it around.
		_sway.set_center_from(c, SpringBoneSimulator3D.CENTER_FROM_NODE)
		_sway.set_center_node(c, _sway.get_path_to(_center))
		var on_head := _is_under(chains[c][0], bones.head)
		_sway.set_drag(c, 0.5)
		_long.append(_is_long(chains[c][0], chains[c][1]))
		_set_swing(c, on_head)
		_sway.set_radius(c, 0.0)
	_add_bumpers.call_deferred()


## This body is yours: its clothes keep off its legs and the floor, and hair that you never
## see doesn't swing.
func wear() -> void:
	_inside = true
	if _sway != null:
		_sway.free()
		_sway = null
	_long.clear()
	_add_sway()
	if _sway == null:
		return
	for c in _sway.setting_count:
		if _is_skirt(c):
			_sway.set_radius(c, CLOTH_THICK * torso / _to_rig.basis.get_scale().y)
			_sway.set_drag(c, 0.35)
	for side: String in ["left", "right"]:
		var hip: Vector3 = _rest[side + "UpperLeg"].origin
		var knee: Vector3 = _rest[side + "LowerLeg"].origin
		var ankle: Vector3 = _rest[side + "Foot"].origin
		_bump(side + "UpperLeg", hip.lerp(knee, 0.12), knee, 0.15 * torso)
		_bump(side + "LowerLeg", knee, ankle, 0.12 * torso)
	_ground = SpringBoneCollisionPlane3D.new()
	_sway.add_child(_ground)


## `floor_y` is the height of the floor in the world. Clothes trail behind when you move.
func blow(floor_y: float, going: Vector3) -> void:
	if _ground == null:
		return
	_ground.global_transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, floor_y, global_position.z))
	_sway.external_force = -going.limit_length(6.0) * TRAIL


func _is_skirt(c: int) -> bool:
	return "skirt" in skeleton.get_bone_name(_sway.get_root_bone(c)).to_lower()


## A capsule on a bone that swinging parts can't enter, given as the model stands at rest.
func _bump(bone_role: String, from: Vector3, to: Vector3, radius: float) -> void:
	var bone: int = bones[bone_role]
	var bumper := SpringBoneCollisionCapsule3D.new()
	_sway.add_child(bumper)
	bumper.bone = bone
	var scale_ := _to_rig.basis.get_scale().y
	bumper.radius = radius / scale_
	bumper.height = (from.distance_to(to) + radius * 2.0) / scale_
	var middle := _to_rig.affine_inverse() * ((from + to) / 2.0)
	var y := (to - from).normalized()
	var x := y.cross(Vector3.BACK).normalized()
	var along := _to_rig.basis.orthonormalized().inverse() * Basis(x, y, x.cross(y))
	var frame := skeleton.get_bone_global_rest(bone).affine_inverse() * Transform3D(along, middle)
	bumper.position_offset = frame.origin
	bumper.rotation_offset = frame.basis.get_rotation_quaternion()


## For someone who always stands on the same floor: ribbons end up lying on it.
func add_floor() -> void:
	if _sway == null:
		return
	var plane := SpringBoneCollisionPlane3D.new()
	_sway.add_child(plane)
	plane.global_transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.1, 0))


## Two simple shapes inside her chest and hips, so that ribbons lie on her body
## and don't swing through it. They are never bigger than what the loose parts leave free.
func _add_bumpers() -> void:
	if spine.size() < 3 or _sway == null:
		return
	var chest_at: Vector3 = _rest[spine[-3]].origin
	for part: Array in [[spine[-3], -0.34, -0.08, 0.23], ["hips", -0.16, 0.24, 0.25]]:
		var from: Vector3 = Vector3(0, part[1] * torso, 0) + _rest[part[0]].origin
		var to: Vector3 = Vector3(0, part[2] * torso, 0) + _rest[part[0]].origin
		from.z = chest_at.z * 0.5
		to.z = from.z
		var radius: float = part[3] * torso
		for c in _sway.setting_count:
			for j in _sway.get_joint_count(c):
				var p := (_to_rig * skeleton.get_bone_global_rest(_sway.get_joint_bone(c, j))).origin
				radius = minf(radius, p.distance_to(Geometry3D.get_closest_point_to_segment(p, from, to)) * 0.95)
		if radius < 0.1 * torso:
			continue
		_bump(part[0], from, to, radius)


## Long ribbons hang down a little. Hair and everything short keeps its shape.
func _set_swing(c: int, on_head: bool) -> void:
	if _inside and _is_skirt(c):
		_sway.set_stiffness(c, 2.2)
		_sway.set_gravity(c, 1.5)
		return
	_sway.set_stiffness(c, 1.5 if _long[c] else 5.0)
	_sway.set_gravity(c, 2.0 if _long[c] else 0.4)


func _is_long(from: int, to: int) -> bool:
	var name_of := skeleton.get_bone_name(from).to_lower()
	var length := (_to_rig * skeleton.get_bone_global_rest(from)).origin.distance_to((_to_rig * skeleton.get_bone_global_rest(to)).origin)
	if not ["ribbon", "发带", "发髻亲", "strap"].any(func(w: String) -> bool: return w in name_of):
		return false
	return length > 0.2 * torso


## In bed, coats and hair fall straight down into the mattress instead of keeping the
## shape they have on someone who stands.
func lie_down(on: bool) -> void:
	if _sway == null or on == _lying:
		return
	_lying = on
	for c in _sway.setting_count:
		var on_head := _is_under(_sway.get_root_bone(c), bones.head)
		if on:
			_sway.set_stiffness(c, 1.0 if on_head else 0.2)
			_sway.set_gravity(c, 2.0 if on_head else 4.0)
		else:
			_set_swing(c, on_head)


## Bent over on her hands and knees, from 0 to 1: a coat that hangs right on someone who stands
## would stick up in the air like a sail.
func droop(amount: float) -> void:
	if _sway == null or _lying or absf(amount - _droop) < 0.04 and not (amount in [0.0, 1.0] and amount != _droop):
		return
	_droop = amount
	if _low_floor == null:
		_low_floor = SpringBoneCollisionPlane3D.new()
		_sway.add_child(_low_floor)
	_low_floor.global_transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, 0.2 if amount > 0.0 else -500.0, global_position.z))
	for c in _sway.setting_count:
		var on_head := _is_under(_sway.get_root_bone(c), bones.head)
		_set_swing(c, on_head)
		if not on_head:
			_sway.set_stiffness(c, lerpf(_sway.get_stiffness(c), 0.35, amount))
			_sway.set_gravity(c, lerpf(_sway.get_gravity(c), 4.0, amount))


## After a jump to another place, so that hair and clothes do not whip after her.
func settle(yaw: float) -> void:
	_center.rotation.y = yaw
	if _sway != null:
		_sway.reset()


func _is_loose(bone: int) -> bool:
	if bone < 0 or bone in bones.values():
		return false
	var bone_name := skeleton.get_bone_name(bone).to_lower()
	if TIES.any(func(w: String) -> bool: return w in bone_name):
		return false
	return (LOOSE + _who.loose).any(func(w: String) -> bool: return w in bone_name)


func _is_under(bone: int, ancestor: int) -> bool:
	while bone >= 0 and bone != ancestor:
		bone = skeleton.get_bone_parent(bone)
	return bone == ancestor


## Follows the first child down; every other branch becomes a chain of its own.
func _collect_chains(from: int, bone: int, chains: Array) -> void:
	var at := bone
	while true:
		var next := Array(skeleton.get_bone_children(at)).filter(_is_loose)
		if next.is_empty():
			break
		for i in range(1, next.size()):
			_collect_chains(next[i], next[i], chains)
		at = next[0]
	if at != from:
		chains.append([from, at])


## Anime materials and smaller textures, to suit a standalone headset.
func _dress(model: Node3D) -> void:
	var done := {}
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 4.0
		for i in node.mesh.get_surface_count():
			var mat := node.get_active_material(i) as BaseMaterial3D
			if mat == null:
				continue
			if done.has(mat):
				node.mesh.surface_set_material(i, done[mat])
				continue
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			mat.metallic = 0.0
			mat.roughness = 1.0
			mat.normal_enabled = false
			mat.ao_enabled = false
			mat.metallic_texture = null
			mat.roughness_texture = null
			mat.albedo_texture = _shrink(mat.albedo_texture)
			mat.emission_texture = _shrink(mat.emission_texture)
			done[mat] = _look.convert(mat)
			node.mesh.surface_set_material(i, done[mat])
		for i in node.mesh.get_surface_count():
			if _on_right_hand(node, i):
				_look.reaches_in(node.get_active_material(i))


## True when some of this surface moves with her right hand.
func _on_right_hand(m: MeshInstance3D, surface: int) -> bool:
	if m.skin == null:
		return false
	var mine := {}
	for i in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(i)
		if _is_under(b if b >= 0 else skeleton.find_bone(m.skin.get_bind_name(i)), bones.rightHand):
			mine[i] = true
	var a := m.mesh.surface_get_arrays(surface)
	if a[Mesh.ARRAY_BONES] == null:
		return false
	var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	for i in on.size():
		if weights[i] > 0.5 and mine.has(on[i]):
			return true
	return false


static func _shrink(texture: Texture2D) -> Texture2D:
	if texture == null or maxi(texture.get_width(), texture.get_height()) <= MAX_TEXTURE:
		return texture
	var image := texture.get_image()
	if image.is_compressed() and image.decompress() != OK:
		return texture
	var by := float(MAX_TEXTURE) / maxi(image.get_width(), image.get_height())
	image.resize(maxi(1, int(image.get_width() * by)), maxi(1, int(image.get_height() * by)), Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
