class_name Jar
extends Node3D
## The punishment: a jar with walls as thick as your arm is long, one of her dirtiest socks,
## and a lid. Nothing in here is loose. You are out when she takes you out.

const INNER := 1.9
const OUTER := 2.3
const TALL := 4.2
const FROM := 1.4  # metres up, where the pictures of the room are taken
const SIZE := Vector2i(576, 998)
const STEEP := 120.0  # degrees, up and down; from side to side it is 90
const HERS := 1.0 / 36.0  # seconds between two pictures of the side she is on
const OTHERS := 0.25  # and of the next of the other sides
const SHORT := 9.0  # metres you see past the glass itself, which has all of the rest in it
const DEEP := 0.6  # metres of sock that slow you as much as it can

static var _waves: ImageTexture

var sock: WornSock
var lid := Node3D.new()
var _game: Node3D
var _views: Array[SubViewport] = []
var _glass := ShaderMaterial.new()
var _hers_in := 0.0
var _others_in := 0.0
var _next := 0
var _far := 0.0
var _fog := 0.0
var _you := {}  # you are not in the pictures of the room


func _init(game: Node3D) -> void:
	_game = game
	_glass.shader = preload("res://shaders/jar_glass.gdshader")
	_glass.set_shader_parameter("waves", _wavy())
	for key: Array in [["inner", INNER], ["outer", OUTER], ["tall", TALL], ["middle", FROM], ["steep", tan(deg_to_rad(STEEP / 2.0))]]:
		_glass.set_shader_parameter(key[0], key[1])
	_see(_round(INNER, true), _glass)
	var clear := ShaderMaterial.new()
	clear.shader = preload("res://shaders/jar_outside.gdshader")
	_see(_round(OUTER, false), clear)
	# The rim between the two, and the lid on top of it.
	var rim := TorusMesh.new()
	rim.inner_radius = INNER
	rim.outer_radius = OUTER
	var edge := _see(rim, Toon.mat(Color("a9cfc4"), 0.0))
	edge.position.y = TALL
	add_child(lid)
	lid.name = "Lid"
	lid.visible = false  # until you are in
	var metal := Toon.mat(Color("b8934f"), 0.02)
	var top := Toon.cylinder(OUTER + 0.08, 0.3, metal)
	top.position.y = TALL + 0.3
	lid.add_child(top)
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = Color("e6dcff")
	for i in 5:
		# Punched in with a knife, for air.
		var hole := Toon.cylinder(0.11, 0.02, bright)
		hole.scale.z = 0.45
		hole.rotation.y = i * 1.3
		hole.position = Vector3(cos(i * TAU / 5.0) * 0.85, TALL + 0.145, sin(i * TAU / 5.0) * 0.85)
		lid.add_child(hole)
	for m: MeshInstance3D in lid.find_children("*", "MeshInstance3D", true, false):
		m.layers = FaceGoo.HIDDEN
	sock = WornSock.in_round(INNER - 0.05, 0.95, 0.95, 2.0)
	add_child(sock)
	for m: MeshInstance3D in sock.find_children("*", "MeshInstance3D", true, false):
		m.layers = FaceGoo.HIDDEN
	for i in 4:
		var view := SubViewport.new()
		view.size = SIZE
		view.positional_shadow_atlas_size = 0
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var eye := Camera3D.new()
		eye.fov = STEEP
		eye.near = 1.0
		eye.cull_mask = 0xFFFFF & ~FaceGoo.HIDDEN
		view.add_child(eye)
		add_child(view)
		_views.append(view)
		_glass.set_shader_parameter("view_%d" % i, view.get_texture())


func _ready() -> void:
	sock.soften(_game.kitchen.cloth)
	for i in 4:
		var eye: Camera3D = _views[i].get_child(0)
		eye.far = _game.player.camera.far
		# Cameras look along -Z, and the first picture is of +Z, where she stands.
		eye.global_transform = Transform3D(global_basis * Basis(Vector3.UP, PI + i * PI / 2.0), global_position + Vector3(0, FROM, 0))
		eye.current = true
	_far = _game.player.camera.far
	for m: VisualInstance3D in _game.player.find_children("*", "VisualInstance3D", true, false):
		_you[m] = m.layers
		m.layers = FaceGoo.HIDDEN


func _exit_tree() -> void:
	if _far > 0.0:
		_game.player.camera.far = _far
	_game.player.burrow = 0.0
	for m: Variant in _you:
		if is_instance_valid(m):
			m.layers = _you[m]


func _see(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var out := Toon.mesh(mesh, mat)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = FaceGoo.HIDDEN
	add_child(out)
	return out


## An open tube, seen from inside or from outside.
static func _round(radius: float, inside: bool) -> ArrayMesh:
	const SIDES := 48
	const RINGS := 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		for j in RINGS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := (i + (1 - corner.x if inside else corner.x)) * TAU / SIDES
				var out := Vector3(cos(a), 0, sin(a))
				st.set_normal(-out if inside else out)
				st.add_vertex(out * radius + Vector3(0, (j + corner.y) * TALL / RINGS, 0))
	st.index()
	return st.commit()


static func _wavy() -> ImageTexture:
	if _waves == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.016
		noise.fractal_octaves = 2
		var picture := noise.get_seamless_image(192, 192)
		picture.generate_mipmaps()
		_waves = ImageTexture.create_from_image(picture)
	return _waves


## The walls you bump into, round: where they are and how they are turned.
static func walls() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in 12:
		var turn := Basis(Vector3.UP, i * TAU / 12.0)
		out.append(Transform3D(turn, turn * Vector3(0, TALL / 2.0, INNER - 0.05 + 0.2)))
	return out


## You are in and the lid is down, or she is about to lift it. After the tick of the loft.
func tick(p: Player, dt: float) -> void:
	var shut := lid.visible
	p.camera.far = SHORT if shut else _far
	p.burrow = clampf(sock.height_at(p.global_position) / DEEP, 0.0, 1.0) if shut else 0.0
	# Your breath on the glass, when your face is close to it.
	var off := to_local(p.head()) * Vector3(1, 0, 1)
	_fog = move_toward(_fog, smoothstep(0.9, 1.5, off.length()), dt * 0.25)
	_glass.set_shader_parameter("breath", 0.08 + 0.92 * _fog)


## One picture at a time. She moves, so her side is taken more often than the others.
func _process(dt: float) -> void:
	_hers_in -= dt
	_others_in -= dt
	var her: Friend = _game.friend
	var off := to_local(her.body.eye()) * Vector3(1, 0, 1)
	var side := posmod(roundi(atan2(off.x, off.z) / (PI / 2.0)), 4)
	if _hers_in <= 0.0 and not her.away and off.length() < 60.0 * Kitchen.K:
		_hers_in = HERS
		_views[side].render_target_update_mode = SubViewport.UPDATE_ONCE
	elif _others_in <= 0.0:
		_others_in = OTHERS
		_next = (_next + 1) % 4
		_views[_next].render_target_update_mode = SubViewport.UPDATE_ONCE
