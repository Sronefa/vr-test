class_name Maw
extends Node3D
## Her mouth from close up: a tongue that can lick, press and curl, and everything behind
## her lips for when you are in there. It hangs on her lips, in layout units, with z pointing
## out toward you. From outside you see her own face with this tongue. Once your eyes are
## past her lips, her face makes way for the inside.

const DEEP := 2.3  # from her lips to where her throat goes down
const GULLET := 5.2  # and how far that goes
const TIGHT := 0.115  # half as wide as it is where you are
const BEND := 0.7
const MOLAR := Vector3(0.43, -0.2, -0.66)  # the rotten one, lower right as you look in
const CAVITY := 0.1  # half the width of the hole in it

var gape := 0.0  # how far her mouth opens
var swallow := 0.0
var threads := true  # of spit, from her palate to her tongue. You tear them when you move about.
var bite := 0.0  # 1 with her back teeth together
var tip := Vector3(0, -0.2, -0.25)  # where the tip of her tongue is, and
var way := Vector3(0, 0, 1)  # which way it points
var ripple := 0.0
var push := Vector4.ZERO  # where you push her cheek out: the spot, and how far
var steady := false  # her lower teeth stay where they are, and only the upper ones come
var rotten := false  # she has that molar
var along := -1.0  # how far down her throat you are, or -1 if you are not in it
var pulse := 0.0  # 1 with each beat of her heart
var flood := -1.0  # what she drinks stands this high in there, in mouth space, or below -0.5 for none
var inside := false
var _f: Friend
var _camera: Camera3D
var _goal := tip
var _goal_way := way
var _haste := 3.0
var _speed := Vector3.ZERO
var _cave := Node3D.new()
var _tongue: MeshInstance3D
var _throat: MeshInstance3D
var _molar: MeshInstance3D
var _pool: MeshInstance3D
var _strands: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _time := 0.0

static var _speckle: ImageTexture


func _init(friend: Friend, camera: Camera3D) -> void:
	_f = friend
	_camera = camera
	add_child(_cave)
	_cave.visible = false
	_part(_walls(), 0, _cave)
	_part(_teeth(), 1, _cave)
	# The little one that hangs over her throat.
	var bell := SphereMesh.new()
	bell.radius = 0.055
	bell.height = 0.3
	bell.radial_segments = 14
	bell.rings = 8
	var st := SurfaceTool.new()
	st.append_from(bell, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.16, -1.62)))
	_part(st.commit(), 0, _cave)
	_molar = _part(_hole(), 3, _cave)
	_throat = _part(_tube(), 4, _cave)
	_pool = Toon.mesh(null, _drink(Color(0.34, 0.16, 0.05, 0.72)))
	var top := PlaneMesh.new()
	top.size = Vector2(1.5, 2.4)
	_pool.mesh = top
	_pool.position.z = -1.15
	_cave.add_child(_pool)
	_tongue = _part(_sheet(), 2, self)
	_tongue.visible = false
	_tell("within", 0.0)
	var spit := StandardMaterial3D.new()
	spit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spit.albedo_color = Color(0.95, 0.86, 0.88, 0.5)
	for i in 3:
		var strand := Toon.cylinder(0.0025, 1.0, spit, 0.006)
		_cave.add_child(strand)
		_strands.append(strand)


static func speckle() -> ImageTexture:
	if _speckle == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.05
		noise.fractal_octaves = 2
		var picture := noise.get_seamless_image(128, 128)
		picture.generate_mipmaps()
		_speckle = ImageTexture.create_from_image(picture)
	return _speckle


func _part(mesh: Mesh, kind: int, to: Node3D) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/maw.gdshader")
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("speckle", speckle())
	_mats.append(mat)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 10.0
	to.add_child(m)
	return m


static func _drink(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


func _exit_tree() -> void:
	close()


## Everything back to how it was.
func close() -> void:
	_f.body.gape = 0.0
	gape = 0.0
	along = -1.0
	_hide_her(false)
	_show_inside(false)
	_tongue.visible = false


## A place in front of her lips, or behind them with a negative z, in the world.
func at(spot: Vector3) -> Vector3:
	return global_transform * spot


## Sends her tongue somewhere: the spot and which way its tip points, in mouth space.
func lick(spot: Vector3, point := Vector3.BACK, haste := 3.0) -> void:
	_goal = spot
	_goal_way = point.normalized()
	_haste = haste


## The same with a place and a direction in the world.
func lick_at(spot: Vector3, point: Vector3, haste := 3.0) -> void:
	var turn := global_basis.orthonormalized().inverse()
	lick(global_transform.affine_inverse() * spot, turn * point, haste)


## Back behind her teeth.
func rest(haste := 3.0) -> void:
	lick(Vector3(0, -0.2, -0.25), Vector3.BACK, haste)


func tick(dt: float) -> void:
	_time += dt
	global_transform = _f.body.mouth()
	_f.body.gape = gape
	# A heavy muscle: it takes a moment to get going and glides to a stop.
	var pull := (_goal - tip) * _haste * _haste - _speed * _haste * 1.7
	_speed += pull * dt
	tip += _speed * dt
	way = way.lerp(_goal_way, minf(1.0, dt * _haste)).normalized()
	var eye := to_local(_camera.global_position)
	var past := absf(eye.x) < 1.1 and absf(eye.y) < 0.7 and eye.z > -DEEP - 1.0 or along >= 0.0
	_show_inside(past and eye.z < (0.0 if inside else -0.03))
	_tongue.visible = inside or tip.z > -0.1
	# From outside it must not stick out under her chin.
	var root := Vector3(0, -0.34, -1.35) if inside else Vector3(0, -0.06, -0.45)
	var far := root.distance_to(tip)
	_tell("root", root)
	_tell("lead", root + Vector3(0, 0.22 if inside else 0.0, 0.4 * far))
	_tell("hook", tip - way * 0.36 * far)
	_tell("tip", tip)
	_tell("ripple", ripple)
	_tell("swallow", swallow)
	_tell("bite", bite)
	_tell("open", clampf(gape, 0.0, 1.0))
	_tell("push", push)
	_tell("steady", float(steady))
	_tell("you_at", along)
	_tell("pulse", pulse)
	_molar.visible = rotten
	_throat.visible = along >= 0.0
	_hide_her(along >= 0.0)
	_pool.visible = flood > -0.5
	_pool.position.y = flood + 0.012 * sin(_time * 5.0)
	# It gets narrower the further it stretches, and has to fit between her lips.
	_tell("wide", lerpf(0.36, 0.23, smoothstep(-0.3, 0.1, tip.z)))
	if inside:
		_stretch_spit()


## Down there you are inside of everything that she wears, and it would cut through her throat.
func _hide_her(on: bool) -> void:
	_f.visible = not on


func _tell(what: String, value: Variant) -> void:
	for m in _mats:
		m.set_shader_parameter(what, value)


func _show_inside(on: bool) -> void:
	if on == inside:
		return
	inside = on
	_tell("within", 1.0 if on else 0.0)
	_cave.visible = on
	if _f.body.rig != null:
		_f.body.rig.show_face(not on)


## Threads of spit between her palate and her tongue.
func _stretch_spit() -> void:
	for i in _strands.size():
		_strands[i].visible = threads
		var x: float = [-0.27, 0.06, 0.21][i]
		var z: float = [-0.6, -1.0, -0.72][i]
		var a := Vector3(x, 0.38 - 0.4 * x * x, z)
		var b := Vector3(x * 0.8 + 0.03 * sin(_time * 1.3 + i), lerpf(-0.24, tip.y * 0.4, 0.4), z + 0.06 * sin(_time * 1.7 + i * 2.0))
		var y := (b - a).normalized()
		var side := y.cross(Vector3.BACK).normalized()
		_strands[i].transform = Transform3D(Basis(side, y * a.distance_to(b), side.cross(y)), (a + b) / 2.0)


## Where a spot of her jaws is by now, just as the shader moves it.
func jaw(spot: Vector3) -> Vector3:
	var shut := 1.0 - clampf(gape, 0.0, 1.0)
	var near := smoothstep(-0.9, 0.0, spot.z)
	var y := spot.y
	var much := 0.0 if steady and y < 0.0 else 1.0
	y -= signf(y) * minf(absf(y), 0.23) * bite * much * smoothstep(-1.7, -1.1, spot.z) * smoothstep(0.05, -0.15, spot.z)
	y = y * (1.0 - 0.75 * shut * near) + 0.1 * shut * near if y < 0.0 else y * (1.0 - 0.45 * shut * near)
	return Vector3(spot.x, y, spot.z)


## The underside of the upper molars on that side (-1 or 1), in mouth space.
func grinder(side: float) -> Vector3:
	return jaw(Vector3(0.45 * side, 0.21, -0.62))


## The middle of her throat `far` down it: back first, then over the edge and straight down.
static func down_there(far: float) -> Vector3:
	var from := Vector3(0, -0.8, -DEEP + 0.12)
	var quarter := BEND * PI / 2.0
	if far < quarter:
		var a := maxf(far, 0.0) / BEND
		return from + Vector3(0, -BEND * (1.0 - cos(a)), -BEND * sin(a))
	return from + Vector3(0, -BEND - (far - quarter), -BEND)


# --- Shapes ---------------------------------------------------------------

## Half width, half height and middle of the cave at a depth.
static func _ring(z: float) -> Vector3:
	var s := clampf(-z / DEEP, 0.0, 1.0)
	var wide := lerpf(0.27, 0.62, smoothstep(0.02, 0.17, s))
	var high := lerpf(0.17, 0.46, smoothstep(0.02, 0.22, s))
	var back := smoothstep(0.5, 0.85, s)
	return Vector3(lerpf(wide, 0.24, back), lerpf(high, 0.24, back), lerpf(0.0, -0.12, back) - 0.7 * smoothstep(0.85, 1.0, s))


static func _walls() -> ArrayMesh:
	const RINGS := 30
	const SIDES := 32
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		# Close together at her lips, which are rounded, wider apart behind them.
		var s := float(r) / RINGS
		var z := 0.05 * cos(s * PI / 0.24) if s < 0.12 else -DEEP * pow((s - 0.12) / 0.88, 1.3)
		var size := _ring(minf(0.0, z))
		if s < 0.12:
			var lip := 0.07 * (1.0 - sin(s / 0.12 * PI / 2.0))
			size += Vector3(lip, lip, 0)
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var out := Vector2(cos(a), sin(a))
			# Flatter below, where her tongue lies.
			var y := out.y * size.y * (0.88 if out.y < 0.0 else 1.0)
			st.set_uv(Vector2(float(i) / SIDES, s))
			st.set_normal(Vector3(-out.x / size.x, -out.y / size.y, 0).normalized())
			st.add_vertex(Vector3(out.x * size.x, y + size.z, z))
	for r in RINGS:
		for i in SIDES:
			var a := r * (SIDES + 1) + i
			var b := a + SIDES + 1
			for n: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(n)
	return st.commit()


## Two rows of sixteen, in an arch just behind her lips.
static func _teeth() -> ArrayMesh:
	const EACH := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tooth := SphereMesh.new()
	tooth.radius = 0.5
	tooth.height = 1.0
	tooth.radial_segments = 24
	tooth.rings = 14
	var shape := tooth.get_mesh_arrays()
	var count := 0
	for row in 2:
		for i in EACH:
			var a := lerpf(-1.42, 1.42, float(i) / (EACH - 1))
			var back := absf(a) / 1.42
			var spot := Vector3(sin(a) * 0.5, 0, -0.16 - 0.62 * pow(1.0 - cos(a), 0.9))
			var size := Vector3(lerpf(0.105, 0.13, back), lerpf(0.2, 0.14, back), lerpf(0.06, 0.14, back))
			var wall := _ring(spot.z)
			spot.y = (wall.y * lerpf(0.92, 0.8, back) - size.y * 0.42) * (1.0 if row == 0 else -0.94)
			var turn := Basis(Vector3.UP, -a * 0.9)
			for v in shape[Mesh.ARRAY_VERTEX].size():
				var p: Vector3 = shape[Mesh.ARRAY_VERTEX][v] * 2.0
				# A ball pushed out to a block with soft corners.
				var q := Vector3(signf(p.x) * pow(absf(p.x), 0.72), signf(p.y) * pow(absf(p.y), 0.72), signf(p.z) * pow(absf(p.z), 0.72)) * 0.5
				st.set_normal((turn * (shape[Mesh.ARRAY_NORMAL][v] / size)).normalized())
				st.set_uv(Vector2(0, 0.5 + q.y * (1.0 if row == 0 else -1.0)))
				st.add_vertex(spot + turn * (q * size))
			for n: int in shape[Mesh.ARRAY_INDEX]:
				st.add_index(count + n)
			count += shape[Mesh.ARRAY_VERTEX].size()
	return st.commit()


## A grid that the shader rolls up into a tongue: round it, then along it.
static func _sheet() -> ArrayMesh:
	const ALONG := 26
	const ROUND := 22
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ALONG + 1:
		for i in ROUND + 1:
			st.set_uv(Vector2(float(i) / ROUND, 1.0 - pow(1.0 - float(r) / ALONG, 1.4)))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(i * 0.01, 0, -r * 0.01))
	for r in ALONG:
		for i in ROUND:
			var a := r * (ROUND + 1) + i
			var b := a + ROUND + 1
			for n: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(n)
	return st.commit()


## A molar that has gone bad: swollen, with a crater in it as wide as you are, and black down there.
static func _hole() -> ArrayMesh:
	const SIDES := 30
	# How far from the middle, how high, and how rotten it is there.
	const SHAPE := [Vector3(0.175, -0.3, 0.1), Vector3(0.2, -0.12, 0.0), Vector3(0.198, 0.0, 0.05), Vector3(0.18, 0.05, 0.2), Vector3(0.152, 0.068, 0.45),
		Vector3(0.125, 0.045, 0.75), Vector3(CAVITY + 0.005, 0.0, 0.9), Vector3(CAVITY - 0.01, -0.07, 1.0), Vector3(CAVITY, -0.2, 1.0), Vector3(0.0, -0.3, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in SHAPE.size():
		var s: Vector3 = SHAPE[r]
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			# Four corners, like any molar, and an edge that has crumbled away.
			var wide := s.x * (1.0 + 0.07 * cos(a * 4.0 + 0.6) * (1.0 - s.z)) + 0.011 * sin(a * 7.0 + r) * smoothstep(0.2, 0.7, s.z) * float(s.x > 0.0)
			var high := s.y + 0.022 * sin(a * 3.0 + 0.5) * smoothstep(-0.05, 0.05, s.y) + 0.012 * sin(a * 9.0 + r * 2.0) * smoothstep(0.1, 0.6, s.z)
			st.set_uv(Vector2(float(i) / SIDES * 3.0, s.z))
			st.add_vertex(MOLAR + Vector3(cos(a) * wide, high, sin(a) * wide))
	for r in SHAPE.size() - 1:
		for i in SIDES:
			var a := r * (SIDES + 1) + i
			var b := a + SIDES + 1
			for n: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(n)
	st.generate_normals()
	return st.commit()


## Her throat, all of it. The shader closes it above you and below you.
static func _tube() -> ArrayMesh:
	const RINGS := 110
	const SIDES := 22
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		var far := GULLET * r / RINGS
		var at := down_there(far)
		var way := (down_there(far + 0.01) - at).normalized()
		var up := Vector3.RIGHT.cross(way)
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var out := Vector3.RIGHT * cos(a) + up * sin(a)
			st.set_uv(Vector2(float(i) / SIDES, far))
			st.set_normal(-out)
			st.add_vertex(at + out * 0.24)
	for r in RINGS:
		for i in SIDES:
			var a := r * (SIDES + 1) + i
			var b := a + SIDES + 1
			for n: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(n)
	return st.commit()
