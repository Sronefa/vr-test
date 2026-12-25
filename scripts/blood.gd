class_name Blood
extends MultiMeshInstance3D
## What you leave behind on the floor when you bleed: drops while you walk, streaks while you
## crawl, and a pool that spreads where you lie. It dries brown within minutes and stays.

enum Kind { POOL, DROPS, STREAK }

const MOST := 48  # the oldest one makes room for a new one
const DRIES := 150.0  # seconds
const EVERY := [0.75, 0.5]  # metres between two marks, on your feet and on your belly
const SUNK := 0.021  # how far your feet stand in the floor
const WIDEST := 0.62  # metres from the middle of a pool to its rim

var count := 0
var _next := 0
var _wet := PackedFloat32Array()
var _data: Array[Color] = []
var _way := 0.0
var _was := Vector3.INF
var _pool := -1  # the one you lie in now
var _size := 0.0
var _slow := 0.0


func _init() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/blood.gdshader")
	paint.render_priority = 1
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wet.resize(MOST)
	_data.resize(MOST)
	custom_aabb = AABB(Vector3(-200, -5, -200) * Kitchen.K, Vector3(400, 60, 400) * Kitchen.K)


func clear() -> void:
	count = 0
	_next = 0
	_pool = -1
	_was = Vector3.INF
	multimesh.visible_instance_count = 0


## `size` is how far it reaches, in metres. `along` turns a streak.
func add(kind: Kind, at: Vector3, size: float, along := Vector3.ZERO) -> int:
	var i := _next
	_next = (_next + 1) % MOST
	if i == _pool:
		_pool = -1
	count = mini(count + 1, MOST)
	multimesh.visible_instance_count = count
	_wet[i] = 1.0
	_data[i] = Color(randf() * 20.0, float(kind), 1.0, 1.0)
	_place(i, at + Vector3(0, SUNK + 0.012 + 0.0004 * i, 0), size, along if along != Vector3.ZERO else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), kind == Kind.STREAK)
	multimesh.set_instance_custom_data(i, _data[i])
	return i


func _place(i: int, at: Vector3, size: float, along: Vector3, long: bool) -> void:
	along = (along * Vector3(1, 0, 1)).normalized()
	var turn := Basis(along.cross(Vector3.UP), Vector3.UP, -along)
	multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(size * (0.9 if long else 2.0), 1.0, size * (2.9 if long else 2.0))), at))


## Something came down on you hard enough to splash.
func burst(at: Vector3, strength: float) -> void:
	add(Kind.DROPS, at, lerpf(0.45, 1.1, strength))


func tick(dt: float, player: Player) -> void:
	_dry(dt)
	var health := player.health
	var losing := 0.0
	for i in health.bleed.size():
		if not health.compressed[i]:
			losing = maxf(losing, [0.0, 0.35, 1.0][health.bleed[i]])
	if losing <= 0.0 or player.held or player.riding or player.in_water or not (player.is_on_floor() or player.is_pinned):
		_pool = -1
		_was = Vector3.INF
		return
	var points := player.body_points()
	var from: Vector3 = player.global_position
	if player.prone:
		# Out of the worst of it.
		var worst := health.bleed.find(health.bleed.max())
		from = points[worst][points[worst].size() / 2]
	from.y = player.global_position.y
	if _was == Vector3.INF:
		_was = from
	var moved := from - _was
	if moved.length() > EVERY[int(player.prone)]:
		if player.prone:
			add(Kind.STREAK, from - moved * 0.5, lerpf(0.34, 0.5, losing), moved)
		else:
			add(Kind.DROPS if losing > 0.5 else Kind.POOL, from + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12)), lerpf(0.05, 0.2, losing) * randf_range(0.7, 1.2))
		_was = from
		_pool = -1
		return
	if player.velocity.length() > 0.1:
		return
	if _pool < 0:
		_size = 0.08
		_pool = add(Kind.POOL, from, _size)
	_size = move_toward(_size, WIDEST * lerpf(0.4, 1.0, losing), dt * 0.05 * losing)
	_wet[_pool] = 1.0
	var t := multimesh.get_instance_transform(_pool)
	multimesh.set_instance_transform(_pool, Transform3D(t.basis.orthonormalized() * Basis.from_scale(Vector3(_size * 2.0, 1.0, _size * 2.0)), t.origin))


func _dry(dt: float) -> void:
	_slow += dt
	if _slow < 1.0:
		return
	for i in count:
		if _wet[i] > 0.0:
			_wet[i] = maxf(0.0, _wet[i] - _slow / DRIES)
			_data[i].b = _wet[i]
			multimesh.set_instance_custom_data(i, _data[i])
	_slow = 0.0
