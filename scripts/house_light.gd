class_name HouseLight
extends Node3D
## The light of the house. Where light can reach never changes, so tools/bake_light.gd works it
## out once and stores it in props/light. While playing only the colours move, and her
## shadow, which is drawn from wherever the light on her comes from.
## Places and directions are in layout units. shaders/house_light.gdshaderinc uses the same.

## Kitchen.KITCHEN, BEDROOM, HALL and LIVING, and the bathroom, which is drawn with the kitchen.
const BATH := 4
## Of each room's window: which way it runs, which way it faces and how far off it lies, its
## middle, half its size, where its upright bar is, and how light falls in, sideways and down.
## Then the lamp, and how high its shade lets light out: far below zero for a bare one.
const ROOMS := [
	{along = Vector3(1, 0, 0), inward = Vector3(0, 0, 1), off = 29.4, middle = Vector2(-20, 33.2), half = Vector2(9.4, 7.3), bar = -20.0, fall = Vector2(0.22, -0.8), lamp = Vector3(12, 32.4, 10), shade = 0.09},
	{along = Vector3(0, 0, 1), inward = Vector3(1, 0, 0), off = 57.3, middle = Vector2(62, 31), half = Vector2(9.9, 8.4), bar = 62.0, fall = Vector2(0.12, -0.62), lamp = Vector3(-9.6, 11.8, 86.4), shade = -9.0},
	{along = Vector3(1, 0, 0), inward = Vector3(0, 0, -1), off = 91.6, middle = Vector2(27.5, 45.6), half = Vector2(5.8, 2.0), bar = 27.5, fall = Vector2(0.1, -0.95), lamp = Vector3(27.5, 48.2, 74), shade = -9.0},
	{along = Vector3(0, 0, 1), inward = Vector3(-1, 0, 0), off = 108.2, middle = Vector2(60, 22.2), half = Vector2(12.9, 15.9), bar = 60.0, fall = Vector2(-0.12, -0.75), lamp = Vector3(64.2, 34.6, 88), shade = 0.03},
	{along = Vector3(1, 0, 0), inward = Vector3(0, 0, 1), off = 13.6, middle = Vector2(63.5, 38), half = Vector2(4.4, 4.4), bar = 63.5, fall = Vector2(0.15, -1.3), lamp = Vector3(51, 41, -12), shade = -9.0},
]
const TELEVISION := Vector3(75, 17.6, 37.0)
## The box with stored light, one cell every CELL units.
const CORNER := Vector3(-58, 0, -30)
const CELLS := Vector3i(84, 25, 61)
const CELL := 2.0
const FOLDER := "res://props/light/"
const HER_SHADE := 4  # render layer
## What the shadow setting does: how finely her shadow is drawn, in how many frames once, and
## how smooth its outline is. Without shadows there are no beams in the air either.
const LEVELS := [
	{name = "OFF", pixels = 0, every = 0, msaa = Viewport.MSAA_DISABLED},
	{name = "LOW", pixels = 256, every = 4, msaa = Viewport.MSAA_DISABLED},
	{name = "MEDIUM", pixels = 512, every = 3, msaa = Viewport.MSAA_4X},
	{name = "HIGH", pixels = 1024, every = 1, msaa = Viewport.MSAA_4X},
]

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
static var on := true  # false shows the house as it was before
static var shadows := 2  # one of LEVELS

static var _told := {}
var lamp_on := 0.0  # from 0 to 1
var _casts := 0
var her: Friend
var fog := Color.WHITE
var _late := -1.0
var _shade := SubViewport.new()
var _eye := Camera3D.new()
var _glows: Array[Dictionary] = []  # node, room, kind and tint
var _windows: Array[ShaderMaterial] = []
var _screens := Vector4.ZERO  # how bright what glows is in the first four rooms
var bulb := StandardMaterial3D.new()
var screen := StandardMaterial3D.new()


func _ready() -> void:
	_tell("on", 1.0 if on else 0.0)
	_tell("unit", Kitchen.K)
	if not on:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS  # a new shadow setting shows behind the menu
	_tell("beam_map", _stack("beam"))
	_tell("lamp_map", _stack("lamp"))
	_tell("probe", _volume(load(FOLDER + "probe.res")))
	_shade.transparent_bg = true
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
	_build_glows()
	set_shadows(shadows)


## Takes effect at once. `level` is one of LEVELS.
func set_shadows(level: int) -> void:
	shadows = clampi(level, 0, LEVELS.size() - 1)
	_tell("shadows", float(shadows))
	_tell("her_on", Vector2.ZERO)
	if shadows == 0:
		_shade.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else:
		_shade.size = Vector2i.ONE * int(LEVELS[shadows].pixels)
		_shade.msaa_3d = LEVELS[shadows].msaa


## The light of the engine only counts where the house has none of its own: in the mouse
## hole. The shaders work it out themselves, from this, and the haze too.
static func set_old(sun: DirectionalLight3D, env: Environment) -> void:
	_tell("old_soft", _strong([env.ambient_light_color, env.ambient_light_energy]))
	_tell("old_sun", _strong([sun.light_color, sun.light_energy]))
	_tell("old_way", sun.basis.z.normalized())
	var haze := env.fog_light_color
	_tell("haze", Vector4(haze.r, haze.g, haze.b, env.fog_density))


static func set_bulb(lamp: OmniLight3D) -> void:
	_tell("bulb", _strong([lamp.light_color, lamp.light_energy]))
	_tell("bulb_at", lamp.position / Kitchen.K)


## Every change is sent to the graphics chip again, so only real changes go through.
static func _tell(what: String, value: Variant) -> void:
	if what in _told and typeof(_told[what]) == typeof(value) and _told[what] == value:
		return
	if value is not Object:
		_told[what] = value
	RenderingServer.global_shader_parameter_set("house_" + what, value)


static func _stack(file: String) -> Texture2DArray:
	var layers: Array[Image] = []
	for i in ROOMS.size():
		layers.append(load(FOLDER + "%s_%d.res" % [file, i]))
	var out := Texture2DArray.new()
	out.create_from_images(layers)
	return out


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
	for w in _windows:
		w.set_shader_parameter("night", smoothstep(0.45, 0.9, _late))
		w.set_shader_parameter("dusk", 1.0 - absf(_late * 2.0 - 1.0))
	bulb.albedo_color = Color("d8c8b4").lerp(Color("4a4470"), _late).lerp(Color("fff1c4"), lamp_on)
	screen.albedo_color = Color(to.screen[0])
	var sun := _strong(from.sun).lerp(_strong(to.sun), t) * lerpf(0.13, 0.17, smoothstep(0.3, 0.9, _late))
	var lamp := _strong(to.lamp) * 0.5 * lamp_on
	for g in _glows:
		var v: Vector3 = {"shaft": sun, "lamp": lamp, "screen": _strong(to.screen) * 0.4}[g.kind] * g.tint
		g.light = v
		(g.node.material_override as ShaderMaterial).set_shader_parameter("light", v)


static func _strong(c: Array) -> Vector3:
	var linear := Color(c[0]).srgb_to_linear()
	return Vector3(linear.r, linear.g, linear.b) * float(c[1])


## Where one of ROOMS ends and the next begins.
const BORDERS: Array[Plane] = [Plane(Vector3.BACK, 31.0), Plane(Vector3.RIGHT, -40.2), Plane(Vector3.RIGHT, 41.0), Plane(Vector3.RIGHT, 15.0), Plane(Vector3.RIGHT, 40.0)]


## Which of ROOMS a place in layout units is in, or -1. The shaders ask the same.
static func room_at(p: Vector3) -> int:
	if p.z < 31.0:
		return -1 if p.x < -40.2 else (Kitchen.KITCHEN if p.x < 41.0 else BATH)
	return Kitchen.BEDROOM if p.x < 15.0 else (Kitchen.HALL if p.x < 40.0 else Kitchen.LIVING)


func _process(dt: float) -> void:
	if not on or her == null:
		return
	# She switches the lamps off when she goes to bed.
	var goal := 1.0 if _late > 0.45 and not her.kitchen.bedroom.bed.asleep() else 0.0
	if goal != lamp_on:
		lamp_on = move_toward(lamp_on, goal, dt * 6.0)
		_colour()
	_flicker()
	var room := room_at(her.body.ground / Kitchen.K)
	var here := room >= 0 and is_visible_in_tree() and her.kitchen.shows(her.body.ground)
	_tell("feet", Projection(_foot(0, here), _foot(1, here), Vector4.ZERO, Vector4.ZERO))
	if here and shadows > 0:
		# Drawing her a second time is the dearest part, so her shadow need not move in every frame.
		if Engine.get_process_frames() % int(LEVELS[shadows].every) == 0:
			_cast(room)
			_shade.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_tell("her_on", Vector2.ZERO)
	var view := get_viewport().get_camera_3d()
	var eye := view.global_position / Kitchen.K if view != null else Vector3.ZERO
	for g in _glows:
		g.node.visible = g.light.length() > 0.01 and her.kitchen.shows_room(Kitchen.KITCHEN if g.room == BATH else g.room) and (shadows > 0 or g.kind != "shaft")
		if g.kind == "shaft" and g.node.visible:
			(g.node.material_override as ShaderMaterial).shader = preload("res://shaders/shaft_inside.gdshader") if _in_beam(g.room, eye) else preload("res://shaders/shaft.gdshader")


## The television lights its room, and a little of that comes under the door into the hallway.
func _flicker() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var dark := smoothstep(0.3, 0.8, _late)
	var lounge := her.kitchen.living.lounge
	# Switched off, it shows a slow pattern in the evening for as long as she is up.
	var shine := (0.35 + 0.1 * sin(t * 0.7)) * dark * lamp_on
	if lounge.tv:
		shine = 0.75 + 0.2 * sin(t * 7.0) * sin(t * 2.3) + 0.15 * sin(floorf(t * 1.7) * 12.9)
	lounge.idle(shine if not lounge.tv else 0.0)
	var now := Vector4(1.0, dark, dark * 0.5 + shine * 0.6, shine)
	if now != _screens:
		_screens = now
		_tell("screens", now)


func _foot(i: int, here: bool) -> Vector4:
	if not here:
		return Vector4.ZERO
	var at: Vector3 = her.body.feet[i] / Kitchen.K
	return Vector4(at.x, at.y, at.z, 1.0)


static func _in_beam(room: int, p: Vector3) -> bool:
	var r: Dictionary = ROOMS[room]
	var far: float = p.dot(r.inward) + r.off
	var w: Vector2 = Vector2(p.dot(r.along), p.y) - r.fall * far
	return far > -1.0 and Rect2(r.middle - r.half, r.half * 2.0).grow(1.5).has_point(w)


## Draws her outline as the light sees it: from the lamp when that is what lights her, and
## otherwise along the light that falls through the window.
func _cast(room: int) -> void:
	if _casts % 20 == 0:  # she may have put something on
		for m: MeshInstance3D in her.body.find_children("*", "MeshInstance3D", true, false):
			if m.layers != Layers.BLURRED:
				m.layers |= HER_SHADE
	_casts += 1
	var k := Kitchen.K
	var r: Dictionary = ROOMS[room]
	var lamp: Vector3 = r.lamp
	var middle := her.body.ground / k + Vector3(0, 16, 0)
	var off := middle - lamp
	var flat := Vector2(off.x, off.z).length()
	var toward := Vector3(off.x, 0, off.z).normalized()
	var front := 2.5
	if lamp_on > 0.0:
		_eye.projection = Camera3D.PROJECTION_PERSPECTIVE
		# Under a lamp on the ceiling she is seen from above.
		var above := maxf(0.0, lamp.y - 34.0)
		var near := maxf(maxf(flat - 3.0, above), 1.0)
		_eye.fov = clampf(rad_to_deg(2.0 * atan(18.0 / near)), 30.0, 130.0)
		_eye.near = 0.5 * k
		_eye.far = 140.0 * k
		_eye.look_at_from_position(lamp * k, middle * k, Vector3.UP if flat > 6.0 else Vector3.BACK)
		if above > 0.0:
			toward = off.normalized()
			front = 13.0
	else:
		toward = (r.along * r.fall.x + Vector3.UP * r.fall.y + r.inward).normalized()
		_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
		_eye.size = 36.0 * k
		_eye.near = 0.1
		_eye.far = 200.0 * k
		_eye.look_at_from_position((middle - toward * 60.0) * k, middle * k)
		toward = Vector3(toward.x, 0, toward.z).normalized()
	_tell("her_view", _eye.get_camera_projection() * Projection(_eye.global_transform.affine_inverse()))
	# Only what lies behind her can be in her shadow.
	_tell("her_side", Vector4(toward.x, toward.y, toward.z, toward.dot(middle) - front))
	_tell("her_room", float(room))
	_tell("her_on", Vector2(0, 1) if lamp_on > 0.0 else Vector2(1, 0))


## Panes, halos and beams of light in the air. Nothing here reads the screen.
func _build_glows() -> void:
	bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in ROOMS.size():
		var r: Dictionary = ROOMS[i]
		var w := ShaderMaterial.new()
		w.shader = preload("res://shaders/window.gdshader")
		w.set_shader_parameter("by_day", preload("res://props/light/street_day.png"))
		w.set_shader_parameter("by_night", preload("res://props/light/street_night.png"))
		w.set_shader_parameter("along", r.along)
		w.set_shader_parameter("inward", r.inward)
		w.set_shader_parameter("middle", r.middle)
		_windows.append(w)
		var from: Vector2 = r.middle - r.half + Vector2.ONE * 0.2
		var to: Vector2 = r.middle + r.half - Vector2(0.2, 0.0)
		_shaft(i, Rect2(from, Vector2(r.bar - 0.4 - from.x, to.y - from.y)))
		_shaft(i, Rect2(Vector2(r.bar + 0.4, from.y), Vector2(to.x - r.bar - 0.4, to.y - from.y)))
	_halo(Kitchen.KITCHEN, ROOMS[Kitchen.KITCHEN].lamp, 9.0, "lamp", Vector3.ONE)
	_halo(Kitchen.KITCHEN, Vector3(35, 27, -16.6), 7.0, "screen", Vector3.ONE)
	_halo(Kitchen.BEDROOM, ROOMS[Kitchen.BEDROOM].lamp, 9.0, "lamp", Vector3(1.0, 0.6, 0.95))
	_halo(Kitchen.BEDROOM, Bed.CLOCK + Vector3(0, 1.6, 0), 4.0, "screen", Vector3(7.0, 0.2, 0.5))
	for z: float in [46.0, 74.0]:
		_halo(Kitchen.HALL, Vector3(27.5, 48.2, z), 10.0, "lamp", Vector3.ONE * 0.6)
	_halo(Kitchen.LIVING, ROOMS[Kitchen.LIVING].lamp, 10.0, "lamp", Vector3.ONE)
	_halo(BATH, ROOMS[BATH].lamp, 11.0, "lamp", Vector3(0.5, 0.9, 1.2))


func _glow(node: MeshInstance3D, room: int, kind: String, tint: Vector3) -> void:
	node.set_meta("apart", true)  # or it would be merged with the furniture
	add_child(node)
	_glows.append({node = node, room = room, kind = kind, tint = tint, light = Vector3.ZERO})


func _halo(room: int, at: Vector3, size: float, kind: String, tint: Vector3) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 2.0 * Kitchen.K
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/halo.gdshader")
	var node := Toon.mesh(quad, m)
	node.position = at * Kitchen.K
	_glow(node, room, kind, tint)


## A slanted box from the window to the floor.
func _shaft(room: int, column: Rect2) -> void:
	var r: Dictionary = ROOMS[room]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = []
	for i in 8:
		var w := column.position + column.size * Vector2(i & 1, (i >> 1) & 1)
		var far := (w.y - 0.05) / -float(r.fall.y) if i & 4 else 0.4
		w += r.fall * far
		points.append((r.along * w.x + Vector3.UP * w.y + r.inward * (far - r.off)) * Kitchen.K)
	var mirrored: bool = r.along.cross(Vector3.UP).dot(r.inward) < 0.0
	for f: Array in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]:
		var turns := [f[0], f[1], f[2], f[0], f[2], f[3]]
		if mirrored:
			turns.reverse()
		for i: int in turns:
			st.add_vertex(points[i])
	st.index()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/shaft.gdshader")
	m.set_shader_parameter("low", column.position)
	m.set_shader_parameter("high", column.end)
	m.set_shader_parameter("along", r.along)
	m.set_shader_parameter("inward", Vector4(r.inward.x, r.inward.y, r.inward.z, r.off))
	m.set_shader_parameter("fall", r.fall)
	m.set_shader_parameter("reach", column.end.y / -float(r.fall.y) + 1.4)
	_glow(Toon.mesh(st.commit(), m), room, "shaft", Vector3.ONE)


func window_paint(room: int) -> Material:
	return _windows[room]
