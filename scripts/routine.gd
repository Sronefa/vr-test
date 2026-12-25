class_name Routine
extends Pose
## A stretching routine. A shadow of yourself does each move in front of you, and two
## rings show where your hands should go. Do it well and you are limber for a while.

## Where the hands go, from between your eyes as you stood when the move began:
## right, up and ahead, in metres. The left hand comes first.
const MOVES := [
	["Reach for the ceiling", Vector3(-0.2, 0.4, 0.05), Vector3(0.2, 0.4, 0.05)],
	["Bend to the left", Vector3(-0.32, -0.62, 0.0), Vector3(-0.22, 0.38, 0.05)],
	["Bend to the right", Vector3(0.22, 0.38, 0.05), Vector3(0.32, -0.62, 0.0)],
	["Arms out wide", Vector3(-0.68, -0.18, 0.05), Vector3(0.68, -0.18, 0.05)],
	["Down to your toes", Vector3(-0.14, -1.12, 0.4), Vector3(0.14, -1.12, 0.4)],
	["Reach across to the left", Vector3(-0.55, -0.25, 0.25), Vector3(-0.3, -0.25, 0.45)],
	["Reach across to the right", Vector3(0.3, -0.25, 0.45), Vector3(0.55, -0.25, 0.25)],
	["And once more, up high", Vector3(-0.2, 0.42, 0.05), Vector3(0.2, 0.42, 0.05)],
]
const NEAR := 0.2  # metres from a ring
const HOLD := 2.5  # seconds
const PATIENCE := 11.0  # until the next move comes anyway
const JOY := 1.6  # points of mind for each move
const LIMBER := 0.35  # more stamina, at most
const LASTS := 180.0  # seconds
const FRAMES := 6  # in the picture, for each move: from standing to stretched
const SHADOW := preload("res://props/stretch_shadow.png")
const TALL := 2.3  # metres that a frame covers
const AWAY := 1.7

var move := 0
var kept := 0.0  # seconds you have held this one
var done := 0
var _wait := 0.0
var _eye := Vector3.ZERO  # from your feet
var _pause := 0.0
var _shadow: MeshInstance3D
var _paint := StandardMaterial3D.new()
var _rings: Array[MeshInstance3D] = []
var _bend := 0.0  # of the shadow
var _due := false  # the shadow straightens up before it starts the next one
var _over := false


func _init() -> void:
	trunk = Trunk.STAND
	low = false
	walks = true
	tip = "Follow your shadow: put your hands\nin the rings and hold them there"


func begin() -> String:
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.albedo_texture = SHADOW
	_paint.albedo_color = Color("3a2360", 0.72)
	_paint.uv1_scale = Vector3(1.0 / FRAMES, 1.0 / MOVES.size(), 1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(TALL * SHADOW.get_width() / FRAMES / (float(SHADOW.get_height()) / MOVES.size()), TALL)
	_shadow = Toon.mesh(quad, _paint)
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	show(_shadow)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.075
	torus.outer_radius = 0.09
	torus.rings = 24
	torus.ring_segments = 6
	for i in 2:
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var ring := Toon.mesh(torus, paint)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		show(ring)
		_rings.append(ring)
	_eye = p.head() - p.global_position
	_pause = 1.5
	return ""


func end() -> void:
	_shadow.queue_free()
	for ring in _rings:
		ring.queue_free()
	_reward()


func shows() -> float:
	return 1.0


## Where a hand should be now.
func goal(k: int) -> Vector3:
	var to: Vector3 = MOVES[move][1 + k]
	return p.global_position + _eye + r.side(1) * to.x + Vector3(0, to.y, 0) + r.way * to.z


func tick(dt: float, by_key: bool) -> void:
	_time += dt
	if _pause > 0.0:
		_pause -= dt
		_bend = move_toward(_bend, 0.0, dt * 1.8)
		if _due and _bend <= 0.0:
			_due = false
			move += 1
		if _pause <= 0.0:
			if _over:
				r.leave()
				return
			_begin_move()
		_draw(false)
		return
	_bend = move_toward(_bend, 1.0, dt * 1.1)
	_wait += dt
	var there := 0
	for h in p.hands:
		var on_it := by_key or h.global_position.distance_to(goal(h.index)) < NEAR
		there += int(on_it)
		(_rings[h.index].material_override as StandardMaterial3D).albedo_color = Color("ffffff", 0.75).lerp(Color("7dffb0", 0.95), 0.35 + 0.65 * kept / HOLD) if on_it else Color("ffffff", 0.6)
		if on_it and fmod(_time, 0.5) < dt:
			h.buzz(0.12, 0.05)
	if there == 2:
		kept += dt
	else:
		kept = maxf(0.0, kept - dt * 0.5)
	if kept >= HOLD:
		done += 1
		p.sfx.play("pop", p.head(), -12.0, 1.0 + 0.08 * done)
		for k in 2:
			r.stiff[k] = maxf(0.0, r.stiff[k] - 0.1)
		r.unwind(JOY)
		_next()
	elif _wait > PATIENCE:
		_next()
	_draw(true)


func _begin_move() -> void:
	# You may have shuffled about in your real room. How tall you stand doesn't change.
	var now := p.head() - p.global_position
	_eye = Vector3(now.x, maxf(_eye.y, now.y), now.z)
	kept = 0.0
	_wait = 0.0
	p.hinted.emit("%s\n%d of %d" % [MOVES[move][0], move + 1, MOVES.size()])


func _next() -> void:
	_over = move + 1 >= MOVES.size()
	_due = not _over
	_pause = 1.0


func _draw(rings: bool) -> void:
	var frame := roundi(smoothstep(0.0, 1.0, _bend) * (FRAMES - 1))
	_paint.uv1_offset = Vector3(float(frame) / FRAMES, float(move) / MOVES.size(), 0)
	_shadow.global_transform = Transform3D(Basis.looking_at(r.way), p.global_position + r.way * AWAY + Vector3(0, TALL / 2.0 - 0.02, 0))
	for k in 2:
		_rings[k].visible = rings
		_rings[k].global_transform = Transform3D(Basis(r.way.cross(Vector3.UP), PI / 2.0), goal(k))


func _reward() -> void:
	if done == 0:
		return
	var share := float(done) / MOVES.size()
	p.limber(1.0 + LIMBER * share, LASTS)
	p.hinted.emit("%d of %d moves%s\nMore stamina for %d minutes" % [done, MOVES.size(), ". Perfect!" if done == MOVES.size() else "", roundi(LASTS / 60.0)])
