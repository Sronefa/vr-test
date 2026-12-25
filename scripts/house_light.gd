class_name HouseLight
extends Node3D
## The kitchen's light. Where light can reach never changes, so tools/bake_light.gd works it
## out once and stores it in props/light. While playing only the colours move, and her
## shadow, which is drawn from wherever the light on her comes from.
## Places and directions are in layout units. shaders/house_light.gdshaderinc uses the same.

## The opening of the window, and which way sunlight and the sign across the street fall in.
const PANE := Rect2(-32, 25, 24, 16)
const PANE_Z := -29.4
const BEAM := Vector3(0.22, -0.8, 1.0)
const LAMP := Vector3(12, 32.4, 10)
## The box with stored light, one cell every CELL units.
const CORNER := Vector3(-40, 0, -30)
const CELLS := Vector3i(40, 25, 30)
const CELL := 2.0
const FOLDER := "res://props/light/"
const HER_SHADE := 4  # render layer
const SHADE_PIXELS := 512

## Colours by time of day: strength comes after each colour.
## sun: what falls through the window in sharp beams. sky: soft light from the window.
## shade and deep: light in open and in closed-off places. bounce: thrown back by the
## sunny patch. lamp: over the table. neon: up through the window onto the ceiling.
## screen: the display on the fridge. fringe: the edge of a sunbeam.
const LOOKS := {
	cosy = {
		day = {sun = ["ffe6bc", 0.9], sky = ["fff2e2", 1.15], shade = ["f0dcee", 1.0], deep = ["a888cc", 0.6], bounce = ["ffb27a", 1.1], lamp = ["ffc37a", 0.0], neon = ["ffb0a0", 0.0], screen = ["7fe6ff", 0.1], fringe = ["ff9a5c", 0.3], fog = "ffe3c4"},
		dusk = {sun = ["ffa65c", 1.15], sky = ["ffc09c", 0.5], shade = ["c49cdc", 0.62], deep = ["7a58b4", 0.38], bounce = ["ff8a5a", 1.2], lamp = ["ffc88c", 0.3], neon = ["ff8fa8", 0.1], screen = ["7fe6ff", 0.2], fringe = ["ff4f5a", 0.6], fog = "e8a08c"},
		night = {sun = ["9fb0ff", 0.4], sky = ["8f98ff", 0.22], shade = ["9a84d8", 0.42], deep = ["7a62c0", 0.75], bounce = ["7f8cff", 0.3], lamp = ["ffcf98", 1.3], neon = ["8f8cff", 0.1], screen = ["7fe6ff", 0.35], fringe = ["6a5cff", 0.2], fog = "4a3a66"},
	},
	neon = {
		day = {sun = ["fff2c8", 1.1], sky = ["eef6ff", 1.2], shade = ["d4ccfa", 0.95], deep = ["8470e4", 0.6], bounce = ["ffa070", 1.0], lamp = ["ffc37a", 0.0], neon = ["70e0ff", 0.0], screen = ["4ff0ff", 0.25], fringe = ["ff6a3c", 0.45], fog = "e6e4ff"},
		dusk = {sun = ["ff8a5c", 1.4], sky = ["ffa4c0", 0.55], shade = ["a888ee", 0.6], deep = ["5c44c8", 0.38], bounce = ["ff6a8a", 1.2], lamp = ["ffc080", 0.25], neon = ["ff6ad0", 0.25], screen = ["4ff0ff", 0.5], fringe = ["ff2f8f", 0.9], fog = "c084c8"},
		night = {sun = ["ff4fb0", 1.1], sky = ["b070ff", 0.3], shade = ["7072f0", 0.4], deep = ["6a58d8", 0.8], bounce = ["ff4fb0", 0.7], lamp = ["ffc080", 1.15], neon = ["2fd8ff", 0.7], screen = ["37f0ff", 1.3], fringe = ["8a3cff", 0.8], fog = "2c2466"},
	},
	horror = {
		day = {sun = ["fff4cc", 0.9], sky = ["e0ead4", 0.9], shade = ["b4bcc8", 0.8], deep = ["58608c", 0.4], bounce = ["e8d0a0", 0.6], lamp = ["ffc37a", 0.0], neon = ["ffb0a0", 0.0], screen = ["9affd0", 0.1], fringe = ["c88a5c", 0.2], fog = "b8bfae"},
		dusk = {sun = ["ff5a2f", 1.2], sky = ["d87860", 0.32], shade = ["8c78b0", 0.42], deep = ["443878", 0.26], bounce = ["ff5a3a", 0.9], lamp = ["ffc890", 0.2], neon = ["ff4040", 0.05], screen = ["9affd0", 0.3], fringe = ["b0142f", 0.7], fog = "8a4f58"},
		night = {sun = ["7fb0d8", 0.55], sky = ["6f8fc0", 0.14], shade = ["5a6ca8", 0.26], deep = ["465090", 0.7], bounce = ["6f9fd0", 0.25], lamp = ["ffe0a0", 0.95], neon = ["ff2a3a", 0.12], screen = ["8affc8", 0.6], fringe = ["2f4a8a", 0.2], fog = "181a34"},
	},
}
const COLOURS := ["sun", "sky", "shade", "deep", "bounce", "lamp", "neon", "screen", "fringe"]

static var look := "neon"
static var on := true  # false shows the kitchen as it was before

var lamp_on := 0.0  # from 0 to 1
var her: Friend
var fog := Color.WHITE
var _late := -1.0
var _shade := SubViewport.new()
var _eye := Camera3D.new()
var _halo_lamp: MeshInstance3D
var _halo_screen: MeshInstance3D
var _shafts: Array[MeshInstance3D] = []
var _window := ShaderMaterial.new()
var bulb := StandardMaterial3D.new()
var screen := StandardMaterial3D.new()


func _ready() -> void:
	_tell("on", 1.0 if on else 0.0)
	_tell("unit", Kitchen.K)
	if not on:
		return
	_tell("beam_map", ImageTexture.create_from_image(load(FOLDER + "beam.res")))
	_tell("lamp_map", ImageTexture.create_from_image(load(FOLDER + "lamp.res")))
	_tell("probe", _volume(load(FOLDER + "probe.res")))
	_shade.size = Vector2i.ONE * SHADE_PIXELS
	_shade.transparent_bg = true
	_shade.msaa_3d = Viewport.MSAA_4X  # a smooth outline from few pixels
	_shade.positional_shadow_atlas_size = 0
	_shade.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_shade)
	_eye.cull_mask = HER_SHADE
	var plain := Environment.new()
	plain.background_mode = Environment.BG_COLOR
	plain.background_color = Color(0, 0, 0, 0)
	_eye.environment = plain
	_shade.add_child(_eye)
	_eye.current = true
	_tell("her_map", _shade.get_texture())
	_tell("her_on", Vector2.ZERO)
	_build_glows()


static func _tell(what: String, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set("kitchen_" + what, value)


static func _volume(strip: Image) -> ImageTexture3D:
	var slices: Array[Image] = []
	for z in CELLS.z:
		slices.append(strip.get_region(Rect2i(0, z * CELLS.y, CELLS.x, CELLS.y)))
	var out := ImageTexture3D.new()
	out.create(Image.FORMAT_RGBA8, CELLS.x, CELLS.y, CELLS.z, false, slices)
	return out


## 0 while the sun is up, 1 at night, with sunset in between.
func set_evening(late: float) -> void:
	if on and late != _late:
		_late = late
		_colour()


func _colour() -> void:
	var from: Dictionary = LOOKS[look].day if _late < 0.5 else LOOKS[look].dusk
	var to: Dictionary = LOOKS[look].dusk if _late < 0.5 else LOOKS[look].night
	var t := fposmod(_late * 2.0, 1.0) if _late < 1.0 else 1.0
	for c: String in COLOURS:
		var v := _strong(from[c]).lerp(_strong(to[c]), t)
		if c == "lamp":
			v *= lamp_on
			_tell("lamp_level", lamp_on)
		_tell(c, v)
	fog = Color(from.fog).lerp(Color(to.fog), t)
	_window.set_shader_parameter("night", smoothstep(0.45, 0.9, _late))
	_window.set_shader_parameter("dusk", 1.0 - absf(_late * 2.0 - 1.0))
	bulb.albedo_color = Color("d8c8b4").lerp(Color("fff1c4"), lamp_on)
	var glow := _strong(to.screen)
	screen.albedo_color = Color(to.screen[0])
	_tint(_halo_lamp, _strong(to.lamp) * 0.5 * lamp_on)
	_tint(_halo_screen, glow * 0.4)
	for shaft in _shafts:
		_tint(shaft, _strong(from.sun).lerp(_strong(to.sun), t) * lerpf(0.13, 0.17, smoothstep(0.3, 0.9, _late)))


static func _strong(c: Array) -> Vector3:
	var linear := Color(c[0]).srgb_to_linear()
	return Vector3(linear.r, linear.g, linear.b) * float(c[1])


static func _tint(node: MeshInstance3D, v: Vector3) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter("light", v)
	node.visible = v.length() > 0.01


func _process(dt: float) -> void:
	if not on or her == null:
		return
	# She switches the lamp off when she goes to bed.
	var goal := 1.0 if _late > 0.45 and not her.kitchen.bedroom.bed.asleep() else 0.0
	if goal != lamp_on:
		lamp_on = move_toward(lamp_on, goal, dt * 6.0)
		_colour()
	var here := Kitchen.room_of(her.body.ground) == Kitchen.KITCHEN and her.body.ground.x < Kitchen.HALF_X and is_visible_in_tree()
	_tell("feet", Projection(_foot(0, here), _foot(1, here), Vector4.ZERO, Vector4.ZERO))
	if here:
		# Drawing her a second time is the dearest part, so her shadow moves every other frame.
		if Engine.get_process_frames() % 2 == 0:
			_cast()
			_shade.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_tell("her_on", Vector2.ZERO)
	var view := get_viewport().get_camera_3d()
	if view != null:
		var inside := _in_beam(view.global_position / Kitchen.K)
		for shaft in _shafts:
			(shaft.material_override as ShaderMaterial).shader = preload("res://shaders/shaft_inside.gdshader") if inside else preload("res://shaders/shaft.gdshader")


func _foot(i: int, here: bool) -> Vector4:
	if not here:
		return Vector4.ZERO
	var at: Vector3 = her.body.feet[i] / Kitchen.K
	return Vector4(at.x, at.y, at.z, 1.0)


static func _in_beam(p: Vector3) -> bool:
	var far := p.z - PANE_Z
	return far > -1.0 and PANE.grow(1.5).has_point(Vector2(p.x, p.y) - Vector2(BEAM.x, BEAM.y) * far)


## Draws her outline as the light sees it: from the lamp when that is what lights her, and
## otherwise along the light that falls through the window.
func _cast() -> void:
	for m: MeshInstance3D in her.body.find_children("*", "MeshInstance3D", true, false):
		m.layers |= HER_SHADE
	var k := Kitchen.K
	var middle := her.body.ground / k + Vector3(0, 16, 0)
	var off := middle - LAMP
	var flat := Vector2(off.x, off.z).length()
	var toward := Vector3(off.x, 0, off.z).normalized()
	if lamp_on > 0.0:
		_eye.projection = Camera3D.PROJECTION_PERSPECTIVE
		var angle := clampf(rad_to_deg(2.0 * atan(18.0 / maxf(flat - 3.0, 1.0))), 30.0, 130.0)
		_eye.fov = angle
		_eye.near = 0.5 * k
		_eye.far = 140.0 * k
		_eye.look_at_from_position(LAMP * k, middle * k)
	else:
		toward = BEAM.normalized()
		_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
		_eye.size = 36.0 * k
		_eye.near = 0.1
		_eye.far = 200.0 * k
		_eye.look_at_from_position((middle - toward * 60.0) * k, middle * k)
		toward = Vector3(toward.x, 0, toward.z).normalized()
	_tell("her_view", _eye.get_camera_projection() * Projection(_eye.global_transform.affine_inverse()))
	# Only what lies behind her can be in her shadow.
	_tell("her_side", Vector4(toward.x, 0, toward.z, toward.dot(middle) - 2.5))
	_tell("her_on", Vector2(0, 1) if lamp_on > 0.0 else Vector2(1, 0))


## Panes, halos and beams of light in the air. Nothing here reads the screen.
func _build_glows() -> void:
	_window.shader = preload("res://shaders/window.gdshader")
	_window.set_shader_parameter("by_day", preload("res://props/light/street_day.png"))
	_window.set_shader_parameter("by_night", preload("res://props/light/street_night.png"))
	bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_lamp = _halo(LAMP, 9.0)
	_halo_screen = _halo(Vector3(35, 27, -16.6), 7.0)
	for column: Rect2 in [Rect2(-29.2, 25.9, 8.8, 14.6), Rect2(-19.6, 25.9, 8.8, 14.6)]:
		_shafts.append(_shaft(column))


func _halo(at: Vector3, size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 2.0 * Kitchen.K
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/halo.gdshader")
	var node := Toon.mesh(quad, m)
	node.position = at * Kitchen.K
	node.set_meta("apart", true)  # or it would be merged with the furniture
	add_child(node)
	return node


## A slanted box from the window to the floor. UV and UV2.x say where a point lies in it.
func _shaft(column: Rect2) -> MeshInstance3D:
	var k := Kitchen.K
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = []
	for i in 8:
		var w := column.position + column.size * Vector2(i & 1, (i >> 1) & 1)
		var far := (w.y - 0.05) / -BEAM.y if i & 4 else 0.4
		points.append(Vector3(w.x, w.y, PANE_Z) + BEAM * far)
	for f: Array in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]:
		for i: int in [f[0], f[1], f[2], f[0], f[2], f[3]]:
			st.add_vertex(points[i] * k)
	st.index()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/shaft.gdshader")
	m.set_shader_parameter("low", column.position)
	m.set_shader_parameter("high", column.end)
	var node := Toon.mesh(st.commit(), m)
	node.set_meta("apart", true)
	add_child(node)
	return node


func window_paint() -> Material:
	return _window
