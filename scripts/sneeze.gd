class_name Sneeze
extends Node3D
## What comes out of her nose: first a strand that hangs, gets longer and is sniffed back
## up, then all of it at once. Blobs, strings and a green mist fly past you and at you, and
## what misses you sticks to whatever is behind you.

const BLOBS := 110
const MIST := 14
const STRINGS := 4
const FALL := 9.0  # metres per second squared; slow, because it all is so big
const STAYS := 14.0

var hits := 0
var through: Array[RID] = []  # walls that only stop you, like the one in your window
var _game: Node3D
var _p: Player
var _f: Friend
var _mat := ShaderMaterial.new()
var _fine := ShaderMaterial.new()
var _drip: MeshInstance3D
var _drop: MeshInstance3D
var _long := 0.0  # metres of strand
var _strings: Array[MeshInstance3D] = []
var _many := MultiMesh.new()
var _at: Array[Vector3] = []
var _speed: Array[Vector3] = []
var _size := PackedFloat32Array()
var _late := PackedFloat32Array()  # seconds until it leaves her nose
var _rests := PackedByteArray()  # 0 in the air, 1 stuck, 2 gone
var _on: Array[Vector3] = []  # which way the wall or floor under it faces
var _puffs: Array[MeshInstance3D] = []
var _since := -1.0
var _out := Vector3.FORWARD


func _init(game: Node3D) -> void:
	_game = game
	_p = game.player
	_f = game.friend
	_mat.shader = preload("res://shaders/slime.gdshader")
	_fine.shader = _mat.shader
	_fine.set_shader_parameter("thin", 1.0)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 7
	_drop = Toon.mesh(ball, _mat)
	_drip = Toon.mesh(null, _fine)
	add_child(_drip)
	add_child(_drop)
	_drop.visible = false
	for i in STRINGS:
		var s := Toon.mesh(null, _fine)
		add_child(s)
		_strings.append(s)
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.mesh = ball
	_many.instance_count = BLOBS
	_many.visible_instance_count = 0
	var all := MultiMeshInstance3D.new()
	all.multimesh = _many
	all.material_override = _mat
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.extra_cull_margin = 1000.0
	add_child(all)
	for m: MeshInstance3D in [_drip, _drop] + _strings:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Under her nose, in the world.
func nose() -> Vector3:
	var lips: Transform3D = _f.body.mouth()
	var up := lips.basis.y.normalized()
	return lips.origin + up * (_f.body.eye() - lips.origin).dot(up) * 0.4 + lips.basis.z.normalized() * 0.1 * Kitchen.K


## How far the strand hangs down, in metres.
func hang(length: float) -> void:
	_long = length


## Out with it, toward `at`. `spread` is how wide it sprays.
func burst(at: Vector3, spread := 1.0) -> void:
	_since = 0.0
	_long = 0.0
	hits = 0
	var from := nose()
	_out = from.direction_to(at)
	_at.clear()
	_speed.clear()
	_on.clear()
	_size.resize(BLOBS)
	_late.resize(BLOBS)
	_rests.resize(BLOBS)
	_rests.fill(0)
	var side := _out.cross(Vector3.UP).normalized()
	var up := side.cross(_out)
	for i in BLOBS:
		# A few big ones, and a lot of spray that spreads wider.
		var big := i < 16
		var wide := randf_range(0.0, 0.2) if big else 0.55 * sqrt(randf())
		var a := randf() * TAU
		_at.append(from)
		_on.append(Vector3.UP)
		_speed.append((_out + (side * cos(a) + up * sin(a)) * wide * spread + Vector3(0, 0.08, 0)).normalized() * randf_range(13.0, 24.0) * (1.0 if big else 1.25))
		_size[i] = randf_range(0.09, 0.2) if big else randf_range(0.015, 0.06)
		_late[i] = randf_range(0.0, 0.18) if big else 0.9 * pow(randf(), 2.0)
	for i in MIST:
		var puff := MeshInstance3D.new()
		puff.mesh = QuadMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.albedo_texture = _soft()
		mat.albedo_color = Color(0.68, 0.86, 0.42, 0.0)
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.set_meta("speed", (_out + Vector3(randf() - 0.5, randf() - 0.4, randf() - 0.5) * 0.7).normalized() * randf_range(5.0, 12.0))
		puff.set_meta("late", randf() * 0.7)
		puff.position = from
		add_child(puff)
		_puffs.append(puff)


static var _round: GradientTexture2D


static func _soft() -> GradientTexture2D:
	if _round == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_round = GradientTexture2D.new()
		_round.gradient = g
		_round.width = 64
		_round.height = 64
		_round.fill = GradientTexture2D.FILL_RADIAL
		_round.fill_from = Vector2(0.5, 0.5)
		_round.fill_to = Vector2(1.0, 0.5)
	return _round


## She is done with it. What is stuck somewhere stays a while.
func leave() -> void:
	_long = 0.0
	if _since < 0.0:
		queue_free()


func _physics_process(dt: float) -> void:
	if _since > STAYS:
		queue_free()
		return
	_show_strand()
	if _since < 0.0:
		return
	_since += dt
	_fly(dt)
	_mist(dt)
	_mat.set_shader_parameter("fade", clampf(STAYS - _since, 0.0, 1.0))


func _show_strand() -> void:
	_drop.visible = _long > 0.05
	_drip.visible = _drop.visible
	if not _drop.visible:
		return
	var from := nose()
	var t := Time.get_ticks_msec() / 1000.0
	var side := _f.body.mouth().basis.x.normalized()
	var line := PackedVector3Array()
	for i in 9:
		var s := i / 8.0
		line.append(from + Vector3(0, -_long * s, 0) + side * 0.12 * _long * s * s * sin(t * 2.6 - s))
	_drip.mesh = Carry.tube(line, 0.055)
	_drop.global_transform = Transform3D(Basis.from_scale(Vector3(0.13, 0.19, 0.13)), line[8])


func _fly(dt: float) -> void:
	_many.visible_instance_count = BLOBS
	var space := _game.get_world_3d().direct_space_state
	var head := _p.head()
	for i in BLOBS:
		if _rests[i] == 2 or _since < _late[i]:
			_many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), _at[i]))
			continue
		if _rests[i] == 1:
			# Flat, and slowly running down.
			var on := _on[i]
			var steep := 1.0 - absf(on.y)
			_at[i].y -= steep * 0.05 * dt
			var turn := Basis(Quaternion(Vector3.UP, on)) if on.y > -0.99 else Basis(Vector3.RIGHT, PI)
			_many.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(1.7, 0.3, 1.7 + steep) * _size[i]), _at[i]))
			continue
		if _since - dt < _late[i]:
			_at[i] = nose()
		_speed[i] += Vector3(0, -FALL, 0) * dt
		_speed[i] *= 1.0 - 0.7 * dt
		var to := _at[i] + _speed[i] * dt
		if to.distance_to(head) < 0.32 + _size[i] or to.distance_to(head - Vector3(0, 0.7, 0)) < 0.35:
			hits += 1
			_rests[i] = 2
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_at[i], to, Layers.WORLD, through))
		if not hit.is_empty():
			_rests[i] = 1
			_on[i] = hit.normal
			to = hit.position
		elif to.y < -1.0:
			_rests[i] = 2
		_at[i] = to
		var along := _speed[i].normalized()
		var stretch := 1.0 + minf(2.2, _speed[i].length() * 0.09)
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		_many.set_instance_transform(i, Transform3D(Basis(side, along * stretch, side.cross(along)) * Basis.from_scale(Vector3.ONE * _size[i]), to))
	for i in STRINGS:
		# Between her nose and the big ones, until they snap.
		var far := _at[i].distance_to(nose()) if _since > _late[i] else 0.0
		_strings[i].visible = _rests[i] == 0 and far > 0.3 and far < 5.5
		if _strings[i].visible:
			var from := nose()
			var line := PackedVector3Array()
			for n in 9:
				var s := n / 8.0
				line.append(from.lerp(_at[i], s) - Vector3(0, sin(s * PI) * 0.1 * far, 0))
			_strings[i].mesh = Carry.tube(line, lerpf(0.05, 0.012, far / 5.5))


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
		puff.global_position += speed * exp(-1.6 * age) * dt
		puff.scale = Vector3.ONE * (0.4 + 2.2 * sqrt(age))
		# Not right in front of your eyes: there it is only on you.
		var close := smoothstep(0.5, 1.6, puff.global_position.distance_to(_p.head()))
		(puff.material_override as StandardMaterial3D).albedo_color.a = 0.34 * close * smoothstep(0.0, 0.12, age) * (1.0 - age / 2.6)
