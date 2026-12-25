class_name Sneeze
extends Node3D
## What comes out of her nose: first strands that hang, get longer and are sniffed back up,
## then all of it at once. Lumps with tails, strands between them that stretch, sag and
## snap, and a fine mist. What misses you bursts on whatever is behind you, runs down it and
## stays a while. Come too close to any of it with your face, and it is on your face.

const BIG := 22
const SPRAY := 110
const BLOBS := BIG + SPRAY
const NOSE := 3  # strands that hang from her nose
const STRANDS := 22  # with those
const MIST := 14
const FALL := 9.0  # metres per second squared; slow, because it all is so big
const DRAG := 0.7
const STAYS := 14.0
const NOWHERE := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
const SHAPES := preload("res://props/snot.png")

var hits := 0
var face := true  # what hits you in the air shows on your view; off when the scene does that itself
var stays := STAYS
var through: Array[RID] = []  # walls that only stop you, like the one in your window
var _game: Node3D
var _p: Player
var _f: Friend
var _wet := ShaderMaterial.new()
var _stringy := ShaderMaterial.new()
var _landed := ShaderMaterial.new()
var _lumps := MultiMesh.new()
var _tubes := MultiMesh.new()
var _splats := MultiMesh.new()
var _spots := MultiMesh.new()
var _at: Array[Vector3] = []
var _speed: Array[Vector3] = []
var _size := PackedFloat32Array()
var _late := PackedFloat32Array()  # seconds until it leaves her nose
var _rests := PackedByteArray()  # 0 in the air, 1 stuck, 2 gone
var _on: Array[Vector3] = []  # which way the wall or floor under it faces
var _wide := PackedFloat32Array()  # how far the landed ones reach
var _strands: Array[Strand] = []
var _puffs: Array[MeshInstance3D] = []
var _long := 0.0  # metres of strand
var _scale := 1.0
var _since := -1.0
var _out := Vector3.FORWARD


class Strand:
	var a := -1  # the lump it begins at, or -1 for her nose
	var b := -1  # and the one it ends at, or -1 for a loose end
	var on := false
	var tip := Vector3.ZERO
	var tip_speed := Vector3.ZERO
	var mid := Vector3.ZERO
	var mid_speed := Vector3.ZERO
	var long := 0.0
	var snaps := 6.0
	var thick := 0.05
	var side := 0.0  # which nostril
	var still := 0.0


func _init(game: Node3D) -> void:
	_game = game
	_p = game.player
	_f = game.friend
	_wet.shader = preload("res://shaders/slime.gdshader")
	_stringy.shader = _wet.shader
	_stringy.set_shader_parameter("strand", true)
	_landed.shader = preload("res://shaders/splat.gdshader")
	for mat: ShaderMaterial in [_wet, _stringy, _landed]:
		mat.set_shader_parameter("shapes", SHAPES)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 18
	ball.rings = 11
	_add(_lumps, ball, _wet, BLOBS + NOSE)
	_add(_tubes, _tube(), _stringy, STRANDS)
	_add(_splats, sheet(22), _landed, BIG)
	_add(_spots, sheet(3), _landed, SPRAY)
	for i in BLOBS + NOSE:
		_lumps.set_instance_custom_data(i, Color(randf() * TAU, 0.0, 0.0))
	for i in STRANDS:
		_tubes.set_instance_custom_data(i, Color(randf() * TAU, 0.0, 0.0))
		var s := Strand.new()
		s.side = [-1.0, 1.0, -0.8][i] if i < NOSE else 0.0
		_strands.append(s)


func _add(many: MultiMesh, mesh: Mesh, mat: Material, count: int) -> void:
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	for i in count:
		many.set_instance_transform(i, NOWHERE)
	var all := MultiMeshInstance3D.new()
	all.multimesh = many
	all.material_override = mat
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.extra_cull_margin = 1000.0
	add_child(all)


## A flat square with room to rise, 2 by 2 around the middle, +Z down in the picture.
static func sheet(cuts: int) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0
	plane.subdivide_width = cuts
	plane.subdivide_depth = cuts
	return plane


## One splat by itself, for a scene that puts them where it wants. `down` is which way it runs.
static func splat(on: Vector3, down: Vector3, wide: float, seed_: int) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/splat.gdshader")
	mat.set_shader_parameter("shapes", SHAPES)
	mat.set_shader_parameter("many", false)
	mat.set_shader_parameter("now", 100.0)
	var steep := absf(on.y) < 0.6
	mat.set_shader_parameter("alone", Vector4(float(seed_ % 2 + (2 if steep else 0)), 0.0, wide * 0.1, 1.0))
	var out := MeshInstance3D.new()
	out.mesh = sheet(18)
	out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.basis = Basis(down.cross(on) * -wide, on, down * wide)
	return out


static func _tube() -> ArrayMesh:
	const SIDES := 7
	const RINGS := 18
	var spots := PackedVector3Array()
	var index := PackedInt32Array()
	for i in RINGS + 1:
		for n in SIDES:
			var a := TAU * n / SIDES
			spots.append(Vector3(cos(a), sin(a), float(i) / RINGS))
			if i > 0:
				var b := i * SIDES + n
				var c := i * SIDES + (n + 1) % SIDES
				index.append_array([b - SIDES, b, c, b - SIDES, c, c - SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Under her nose, in the world. `side` -1 or 1 for one of her nostrils.
func nose(side := 0.0) -> Vector3:
	var lips: Transform3D = _f.body.mouth()
	var up := lips.basis.y.normalized()
	return lips.origin + up * (_f.body.eye() - lips.origin).dot(up) * 0.4 + lips.basis.z.normalized() * 0.1 * Kitchen.K \
		+ lips.basis.x.normalized() * side * 0.055 * Kitchen.K


## How far the strand hangs down, in metres.
func hang(length: float) -> void:
	_long = length
	for i in 2:
		var s := _strands[i]
		s.long = length * (1.0 if i == 0 else 0.42)
		s.thick = 0.055 * _scale
		if s.long > 0.05 and not s.on:
			s.on = true
			s.tip = nose(s.side)
			s.mid = s.tip
			s.tip_speed = Vector3.ZERO
			s.mid_speed = Vector3.ZERO
		elif s.long <= 0.05:
			s.on = false


func flew() -> bool:
	return _since >= 0.0


## Everything is this much larger: across a room it has to be seen from below.
func grow(by: float) -> void:
	_scale = by


## Out with it, toward `at`. `spread` is how wide it sprays. With `flight` it gets to `at` in
## that many seconds, however far that is.
func burst(at: Vector3, spread := 1.0, flight := 0.0) -> void:
	hang(0.0)
	_since = 0.0
	hits = 0
	var from := nose()
	_out = from.direction_to(at)
	var fast := 0.0
	if flight > 0.0:
		var glide := (1.0 - exp(-DRAG * flight)) / DRAG
		var aim := (at - from + Vector3(0, FALL / DRAG * (flight - glide), 0)) / glide
		fast = aim.length()
		_out = aim / fast
	_at.clear()
	_speed.clear()
	_on.clear()
	_size.resize(BLOBS)
	_late.resize(BLOBS)
	_rests.resize(BLOBS)
	_rests.fill(0)
	_wide.resize(BLOBS)
	_wide.fill(0.0)
	var side := _out.cross(Vector3.UP).normalized()
	var up := side.cross(_out)
	for i in BLOBS:
		# A few big ones, and a lot of spray that spreads wider.
		var big := i < BIG
		var wide := randf_range(0.0, 0.24) if big else 0.55 * sqrt(randf())
		var a := randf() * TAU
		_at.append(from)
		_on.append(Vector3.UP)
		var way := (_out + (side * cos(a) + up * sin(a)) * wide * spread + (Vector3.ZERO if fast > 0.0 else Vector3(0, 0.08, 0))).normalized()
		_speed.append(way * (fast * randf_range(0.86, 1.1) if fast > 0.0 else randf_range(13.0, 24.0) * (1.0 if big else 1.25)))
		_size[i] = (randf_range(0.075, 0.19) if big else 0.012 + 0.04 * pow(randf(), 2.0)) * _scale
		_late[i] = randf_range(0.0, 0.18) if big else 0.9 * pow(randf(), 2.0)
	# Strands from her nose, from lump to lump, and to some of the spray.
	for i in STRANDS:
		var s := _strands[i]
		s.on = false
		s.still = 0.0
		if i < NOSE:
			s.a = -1
			s.b = i
		else:
			s.a = randi() % BIG
			s.b = (s.a + 1 + randi() % (BIG - 1)) % BIG if i < STRANDS - 6 else BIG + randi() % SPRAY
		s.thick = randf_range(0.02, 0.05) * _scale
		s.snaps = randf_range(2.0, 6.5) * _scale
		s.long = 0.0
		s.mid = from
		s.mid_speed = Vector3.ZERO
	for i in MIST:
		var puff := MeshInstance3D.new()
		puff.mesh = QuadMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.albedo_texture = _spatter()
		for axis in 2:  # no two the same way around
			if randf() < 0.5:
				mat.uv1_scale[axis] = -1.0
				mat.uv1_offset[axis] = 1.0
		mat.albedo_color = Color(0.74, 0.84, 0.5, 0.0)
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var speed := (_out + Vector3(randf() - 0.5, randf() - 0.4, randf() - 0.5) * 0.7).normalized() * randf_range(5.0, 12.0)
		puff.set_meta("speed", speed * maxf(1.0, fast / 14.0))
		puff.set_meta("late", randf() * 0.7)
		puff.position = from
		add_child(puff)
		_puffs.append(puff)


static var _cloud: ImageTexture


## A torn wisp full of fine drops.
static func _spatter() -> ImageTexture:
	if _cloud == null:
		const S := 128
		var luck := RandomNumberGenerator.new()
		luck.seed = 7
		var wisps := FastNoiseLite.new()
		wisps.frequency = 0.028
		wisps.fractal_octaves = 4
		var thick := PackedFloat32Array()
		thick.resize(S * S)
		for y in S:
			for x in S:
				var far := Vector2(x - S / 2.0, y - S / 2.0).length() / (S / 2.0)
				thick[y * S + x] = 0.42 * smoothstep(1.0, 0.15, far) * smoothstep(-0.15, 0.5, wisps.get_noise_2d(x, y))
		for i in 260:
			var a := luck.randf() * TAU
			var far := 0.9 * sqrt(luck.randf()) * S / 2.0
			var r := luck.randf_range(0.5, 1.7)
			var at := Vector2(S / 2.0 + cos(a) * far, S / 2.0 + sin(a) * far)
			for y in range(int(at.y - r), int(at.y + r) + 2):
				for x in range(int(at.x - r), int(at.x + r) + 2):
					if x >= 0 and y >= 0 and x < S and y < S:
						thick[y * S + x] = maxf(thick[y * S + x], smoothstep(r + 0.5, r - 0.5, Vector2(x, y).distance_to(at)))
		var data := PackedByteArray()
		data.resize(S * S * 2)
		for i in S * S:
			data[i * 2] = 255
			data[i * 2 + 1] = int(thick[i] * 255.0)
		var picture := Image.create_from_data(S, S, false, Image.FORMAT_LA8, data)
		picture.generate_mipmaps()
		_cloud = ImageTexture.create_from_image(picture)
	return _cloud


## She is done with it. What is stuck somewhere stays a while.
func leave() -> void:
	hang(0.0)
	if _since < 0.0:
		queue_free()


func _physics_process(dt: float) -> void:
	if _since > stays:
		queue_free()
		return
	if _since >= 0.0:
		_since += dt
		_fly(dt)
		_mist(dt)
		_touch()
		var fade := clampf(stays - _since, 0.0, 1.0)
		for mat: ShaderMaterial in [_wet, _stringy, _landed]:
			mat.set_shader_parameter("fade", fade)
		_landed.set_shader_parameter("now", _since)
	_pull(dt)


func _fly(dt: float) -> void:
	var space := _game.get_world_3d().direct_space_state
	var head := _p.head()
	for i in BLOBS:
		if _rests[i] != 0 or _since < _late[i]:
			continue
		if _since - dt < _late[i]:
			_at[i] = nose(-1.0 if i % 2 else 1.0)
		_speed[i] += Vector3(0, -FALL, 0) * dt
		_speed[i] *= 1.0 - DRAG * dt
		var to := _at[i] + _speed[i] * dt
		var by := Geometry3D.get_closest_point_to_segment(head, _at[i], to)
		if by.distance_to(head) < 0.32 + _size[i] or by.distance_to(head - Vector3(0, 0.7, 0)) < 0.35:
			hits += 1
			_rests[i] = 2
			_lumps.set_instance_transform(i, NOWHERE)
			if face:
				_p.goo.land(head - _speed[i], clampf(_size[i] * 14.0, 1.0, 5.5))
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_at[i], to, Layers.WORLD, through))
		if not hit.is_empty():
			_at[i] = hit.position
			_land(i, hit.normal, space)
			continue
		_at[i] = to
		if to.y < -1.0:
			_rests[i] = 2
			_lumps.set_instance_transform(i, NOWHERE)
			continue
		var along := _speed[i].normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		_lumps.set_instance_transform(i, Transform3D(Basis(side, along, side.cross(along)) * Basis.from_scale(Vector3.ONE * _size[i]), to))
		_lumps.set_instance_custom_data(i, Color(i * 2.4, minf(1.3 if i < BIG else 2.2, _speed[i].length() * 0.06), 0.0))


## Flat on it, thrown the way it was going, or running down.
func _land(i: int, on: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	_rests[i] = 1
	_on[i] = on
	_lumps.set_instance_transform(i, NOWHERE)
	var steep := absf(on.y) < 0.6
	var way := Vector3.DOWN if steep else _speed[i]
	way -= on * way.dot(on)
	if way.length() < 0.05:
		way = Vector3.RIGHT.cross(on)
	way = way.normalized()
	var side := on.cross(way).normalized()
	var wide := _size[i] * (3.6 if i < BIG else 4.5)
	if i < BIG:
		# Not out over the edge of a table.
		for n in 4:
			var held := true
			for out: Vector3 in [way * (1.2 if steep else 0.6), side * 0.45, -side * 0.45, -way * (0.2 if steep else 0.6)]:
				var from := _at[i] + out * wide + on * 0.15
				held = held and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - on * 0.3, Layers.WORLD, through)).is_empty()
			if held:
				break
			wide *= 0.65
	_wide[i] = wide * 0.5
	var long := wide * (1.0 if steep else randf_range(1.0, 1.35))
	var lift := on * (0.012 + 0.0015 * (i % 12))
	var shift := way * long * 0.44 if steep else Vector3.ZERO  # the picture runs down from its top
	var many := _splats if i < BIG else _spots
	var n := i if i < BIG else i - BIG
	many.set_instance_transform(n, Transform3D(Basis(side * wide, on, way * long), _at[i] + lift + shift))
	many.set_instance_custom_data(n, Color(float(i % 2 + (2 if steep else 0)), _since, wide * 0.1, 1.0))


## Too close to what has landed, or to what hangs in the air.
func _touch() -> void:
	for i in BLOBS:
		if _rests[i] == 1 and _size[i] > 0.03:
			_p.goo.near(_at[i], _on[i], _wide[i])
	for s in _strands:
		if s.on and s.mid.distance_to(_p.head()) < 0.35:
			_p.goo.near(s.mid, _p.head().direction_to(s.mid) * -1.0, 0.1)


## The strands: pulled along by what they hang on, sagging, swinging, and thinner the
## further they are stretched, until they snap.
func _pull(dt: float) -> void:
	for i in STRANDS:
		var s := _strands[i]
		if _since >= 0.0:
			_attach(s, i)
		if i < NOSE:
			_drop(i, s)
		if not s.on:
			_tubes.set_instance_transform(i, NOWHERE)
			continue
		if s.still > 1.5:
			continue
		var from := nose(s.side) if s.a < 0 else _at[s.a]
		var to := s.tip
		if s.b >= 0:
			to = _at[s.b]
		else:
			s.tip_speed += Vector3(0, -FALL * 1.4, 0) * dt
			s.tip_speed *= 1.0 - 1.2 * dt
			to = s.tip + s.tip_speed * dt
			var off := (to - from).limit_length(s.long)
			s.tip_speed = (from + off - s.tip) / dt
			to = from + off
			s.tip = to
		var gap := from.distance_to(to)
		var middle := (from + to) / 2.0
		var sag := 0.45 * sqrt(maxf(0.0, s.long * s.long - gap * gap))
		var rest := middle + Vector3(0, -sag, 0)
		if s.a >= 0 and _rests[s.a] == 1:
			rest.y = maxf(rest.y, minf(from.y, to.y) + 0.02)
		s.mid_speed += (rest - s.mid) * 90.0 * dt
		s.mid_speed *= maxf(0.0, 1.0 - 7.0 * dt)
		s.mid += s.mid_speed * dt
		s.mid = middle + (s.mid - middle).limit_length(maxf(0.15, gap * 0.5 + sag))
		var settled := (s.a >= 0 and _rests[s.a] == 1) and (s.b >= 0 and _rests[s.b] == 1)
		s.still = s.still + dt if settled else 0.0
		var thin := s.thick * clampf(0.8 * _scale / maxf(0.01, gap), 0.16, 1.0)
		var ends := s.thick * (0.6 if settled else 1.5)
		_tubes.set_instance_transform(i, Transform3D(s.mid * 2.0 - middle, to, Vector3(ends, thin, ends if s.b >= 0 else s.thick), from))


## Which strands there are, after the burst.
func _attach(s: Strand, i: int) -> void:
	if s.b < 0:  # already torn off, and swinging from what is left
		if s.a >= 0 and _rests[s.a] != 0 or s.a < 0 and _since > 4.5:
			s.long = maxf(0.0, s.long - get_physics_process_delta_time() * 1.5)
			s.on = s.long > 0.06
		return
	if _rests[s.b] == 2 or s.a >= 0 and _rests[s.a] == 2:
		s.on = false
		return
	if _since < _late[s.b] or s.a >= 0 and _since < _late[s.a]:
		return
	var from := nose(s.side) if s.a < 0 else _at[s.a]
	var gap := from.distance_to(_at[s.b])
	if not s.on:
		if s.long > 0.0:
			return
		s.on = true
		s.mid = (from + _at[s.b]) / 2.0
	s.long = maxf(s.long, gap * 1.06)
	if gap > s.snaps:
		s.tip = from.lerp(_at[s.b], 0.5)
		s.tip_speed = Vector3.ZERO
		s.b = -1
		s.long = (randf_range(0.5, 1.3) if i < NOSE else randf_range(0.2, 0.6)) * _scale


## The heavy drop at the end of what hangs from her nose.
func _drop(i: int, s: Strand) -> void:
	var shows := s.on and s.b < 0
	if not shows:
		_lumps.set_instance_transform(BLOBS + i, NOWHERE)
		return
	var r := (0.12 if i == 0 else 0.085) * _scale * clampf(s.long * 2.0 / _scale, 0.4, 1.0)
	_lumps.set_instance_transform(BLOBS + i, Transform3D(Basis.from_scale(Vector3(r, -r * 1.25, -r)), s.tip))
	_lumps.set_instance_custom_data(BLOBS + i, Color(i * 2.0, 0.7, 0.0))


func _mist(dt: float) -> void:
	for puff in _puffs:
		var age: float = _since - puff.get_meta("late")
		if age < 0.0 or age > 2.6:
			puff.visible = false
			continue
		if age < dt * 1.5:
			puff.global_position = nose()
		puff.visible = true
		var speed: Vector3 = puff.get_meta("speed")
		puff.global_position += (speed * exp(-1.6 * age) + Vector3(0, -0.6 * age, 0)) * dt
		puff.scale = Vector3.ONE * (0.4 + 2.2 * sqrt(age)) * _scale
		# Not right in front of your eyes: there it is only on you.
		var close := smoothstep(0.5, 1.6, puff.global_position.distance_to(_p.head()))
		(puff.material_override as StandardMaterial3D).albedo_color.a = 0.6 * close * smoothstep(0.0, 0.12, age) * (1.0 - age / 2.6)
