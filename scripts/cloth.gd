class_name Cloth
extends Node3D
## Soft things that give way to whoever touches them. The shape is worked out for each
## point of the cloth on the graphics chip (shaders/cloth.gdshader); this only tells it
## where the bodies are, and keeps slower copies of them so that cloth sinks back behind you.

const SHADER := preload("res://shaders/cloth.gdshader")
const KNIT := preload("res://props/knit.png")
enum Mode { TUBE, SHEET, HANGING }
const MOST := 48  # balls, as in the shader
const NEAR := 5.0  # metres from the cloth at which bodies begin to count
## How much room each body part needs, in BodyHealth.Part order.
const ROOM := [0.3, 0.3, 0.3, 0.17, 0.17, 0.2, 0.2]
const FACE := 0.4  # cloth stays this far from your eyes
## In a sock it lies on your face: from your eyes to the wool, and how far it opens ahead of them.
## Only when you stand in it there is more, because its points lie wide apart up there.
const SNUG := 0.24
const ON_FACE := 0.008  # metres from your nearer eye to the wool above it
const FACE_WAY := Vector2(0.99, 0.14)  # up and a little ahead: over your face, but not through your arms
const AHEAD := [Vector2(0.2, 0.21), Vector2(0.38, 0.17)]  # metres, and the radius there
const LAG := 14  # how many slower copies there are
## Stiffness and damping of the cloth as it sinks back: a little too soft, so that it flops.
const SPRING := Vector2(26.0, 5.5)

## Each is {material, box, inside}: `box` is where it lies, and `inside` says whether you
## are under or in it rather than against it.
var pieces: Array[Dictionary] = []
var player: Player
var friend: Friend
var smells: Smells
var sfx: Sfx
var balls := PackedVector4Array()
var _slow: Array[Vector3] = []
var _speed: Array[Vector3] = []
var _hug := 0.0
var _rustle := 0.0
var _quiet := true


static func paint(mode: Mode) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("knit", KNIT)
	m.set_shader_parameter("unit", Kitchen.K)
	m.set_shader_parameter("noise", Toon.room(Toon.Kind.CLOTH, Color.WHITE).get_shader_parameter("noise"))
	m.set_shader_parameter("inside", mode == Mode.SHEET)
	return m


func add(material: ShaderMaterial, box: AABB) -> void:
	pieces.append({material = material, box = box, felt = false})


## A sock moves about, so its cloth is worked out in its own space.
func add_sock(sock: Sock) -> void:
	pieces.append({material = sock.paint, box = AABB(), felt = false, sock = sock})


## After everything else has moved, so that the cloth never trails behind what you see.
func _ready() -> void:
	process_priority = 100
	process_physics_priority = -100


func set_sun(amount: float) -> void:
	for p in pieces:
		p.material.set_shader_parameter("sun", amount)


func _physics_process(_dt: float) -> void:
	if player != null and is_instance_valid(player):
		smells.open_sock(player.global_position)


func _process(dt: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var here := player.global_position
	var near := pieces.filter(func(p: Dictionary) -> bool:
		if p.has("sock"):
			return p.sock.carried or p.sock.box().grow(NEAR).has_point(here)
		return not p.get("asleep", false) and (p.box as AABB).grow(NEAR).has_point(here))
	if near.is_empty():
		if not _quiet:
			_quiet = true
			_slow.clear()
			for p in pieces:
				p.material.set_shader_parameter("count", 0)
		return
	_quiet = false
	_feel(minf(dt, 0.05))
	_hug = move_toward(_hug, float(smells.sock_open and not smells.sock.carried), minf(dt, 0.05) * 1.2)
	for p in pieces:
		var on := p in near
		var pushing := balls_in(p.sock) if on and p.has("sock") else balls
		if on:
			p.material.set_shader_parameter("balls", pushing)
			if p.has("sock"):
				p.material.set_shader_parameter("hug", hug(p.sock))
				p.material.set_shader_parameter("face", face(p.sock))
				p.material.set_shader_parameter("face_way", face_way(p.sock))
		if on or p.felt:
			p.material.set_shader_parameter("count", pushing.size() if on else 0)
		p.felt = on
	_sound(dt)


## Where along a sock you lie in it, and how closely it has closed around you.
func hug(sock: Sock) -> Vector2:
	if smells.sock != sock:
		return Vector2.ZERO
	var tall := smoothstep(0.6, 1.3, player.head().y - player.global_position.y)
	return Vector2((sock.global_transform.affine_inverse() * player.head()).x, _hug * (1.0 - tall))


## Your eyes in there, and how far its wool stays from them.
func face(sock: Sock) -> Vector4:
	var much := hug(sock).y
	if much <= 0.0:
		return Vector4.ZERO
	player.skin_near(ON_FACE)
	var eyes := sock.global_transform.affine_inverse() * player.camera.global_position
	var tilt := absf(player.camera.global_basis.x.normalized().dot(_to_face()))
	return Vector4(eyes.x, eyes.y, eyes.z, ON_FACE + SolePress.APART * tilt)


func face_way(sock: Sock) -> Vector4:
	var to := sock.global_basis.inverse() * _to_face()
	return Vector4(to.x, to.y, to.z, hug(sock).y)


func _to_face() -> Vector3:
	return (Vector3.UP * FACE_WAY.x + player.facing() * FACE_WAY.y).normalized()


## What pushes at a sock, in its own space.
func balls_in(sock: Sock) -> PackedVector4Array:
	var out := sock.props.duplicate()
	if sock.carried and not sock.rider:
		return out
	var into := sock.global_transform.affine_inverse()
	for i in balls.size():
		if out.size() >= MOST:
			break
		var b := _snug(i)
		var p := into * Vector3(b.x, b.y, b.z)
		out.append(Vector4(p.x, p.y, p.z, b.w))
	return out


## A ball as wool feels it: around your head there is hardly any room, also where your head
## just was.
func _snug(i: int) -> Vector4:
	var b := balls[i]
	var n := i
	if not _slow.is_empty() and i >= balls.size() - LAG:
		n = _of(i - (balls.size() - LAG))
	if n > AHEAD.size():
		return b
	var tall := smoothstep(0.6, 1.3, player.head().y - player.global_position.y)
	var w := b.w
	if n == 0:
		b.w = SNUG
	else:
		b.w = AHEAD[n - 1].y
		if n == i:
			var at := player.head() - player.camera.global_basis.z * (AHEAD[n - 1].x as float)
			b = _ball(at.lerp(Vector3(balls[i].x, balls[i].y, balls[i].z), tall), b.w)
	b.w = lerpf(b.w, w, tall)
	if n != i:
		b.w *= lerpf(0.8, 1.0, tall)
	return b


## Where you are, where you just were, and her foot if it is in there with you.
func _feel(dt: float) -> void:
	balls.clear()
	var head := player.head()
	balls.append(_ball(head, FACE))
	# Room to see where you are going.
	for i in 2:
		balls.append(_ball(head - player.camera.global_basis.z * (0.6 + 0.6 * i), FACE * (0.8 - 0.1 * i)))
	for h in player.hands:
		balls.append(_ball(h.global_position, ROOM[BodyHealth.Part.L_ARM]))
	var parts := player.body_points()
	for part in range(1, parts.size()):
		for p: Vector3 in parts[part]:
			balls.append(_ball(p, ROOM[part]))
	if smells.sock_open and smells.sock.carried:
		_slow.clear()  # it goes where you go
		return
	var foot := _her_foot()
	if not foot.is_empty():
		balls.append_array(foot.slice(0, MOST - balls.size()))
		_slow.clear()
		return
	# Every other ball has a slow copy.
	if _slow.size() != LAG or _slow[0].distance_to(head) > 3.0:
		_slow.clear()
		_speed.clear()
		for i in LAG:
			_slow.append(_at(i))
			_speed.append(Vector3.ZERO)
	for i in LAG:
		_speed[i] += ((_at(i) - _slow[i]) * SPRING.x - _speed[i] * SPRING.y) * dt
		_slow[i] += _speed[i] * dt
	for i in LAG:
		balls.append(_ball(_slow[i], balls[_of(i)].w * 0.95))


static func _of(i: int) -> int:
	return 0 if i == 0 else i * 2


func _at(i: int) -> Vector3:
	var b := balls[mini(_of(i), balls.size() - 1)]
	return Vector3(b.x, b.y, b.z)


static func _ball(p: Vector3, radius: float) -> Vector4:
	return Vector4(p.x, p.y, p.z, radius)


## Balls along a foot of hers that has been put into the sock.
func _her_foot() -> PackedVector4Array:
	var out := PackedVector4Array()
	if friend == null or not friend.visible or smells.sock.pressed:
		return out
	for i in 2:
		var at: Vector3 = friend.body.feet[i]
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, friend.body.foot_yaw[i])
		if smells.sock_at(at + ahead * Footprint.HALF.y * 0.9 + Vector3(0, 0.3, 0)) == null:
			continue
		var side := ahead.cross(Vector3.UP)
		var k := Kitchen.K / 2.85
		# From the toes back to the ankle: how far along, how thick, and how wide.
		for row: Vector3 in [Vector3(0.9, 0.75, 0.75), Vector3(0.62, 0.95, 0.75), Vector3(0.3, 1.2, 0.6), Vector3(0.0, 1.45, 0.45),
				Vector3(-0.35, 1.7, 0.3), Vector3(-0.7, 1.8, 0.2)]:
			for s: float in [-1.0, 1.0]:
				var p := at + ahead * row.x * Footprint.HALF.y + side * s * row.z * (Footprint.HALF.x - 0.4 * k)
				out.append(_ball(p + Vector3(0, row.y * 0.8 * k, 0), row.y * k + 0.2))
		for up in 2:
			out.append(_ball(at - ahead * 0.7 * Footprint.HALF.y + Vector3(0, (3.2 + 1.8 * up) * k, 0), 2.1 * k))
	return out


## Cloth brushing past, as fast as you move through it.
func _sound(dt: float) -> void:
	_rustle += dt * (player.velocity.length() + player.hand_speed() * 0.4) * float(touching())
	if _rustle > 1.1 and sfx != null:
		_rustle = 0.0
		sfx.play("rustle", player.head(), -14.0 + randf() * 4.0, randf_range(0.8, 1.15))


## In the sock, or between the laundry.
func touching() -> bool:
	return smells.sock_open or player.burrow > 0.1 or Bathroom.in_basket(player.global_position) and get_parent().laundry.visible


# --- Shapes ---------------------------------------------------------------

## Points of a grid become triangles. `points[i][j]` holds {at, uv, extra, color}, and
## `flip` turns the front to the other side.
static func weave(st: SurfaceTool, points: Array, flip := false) -> void:
	var rows := points.size()
	var cols: int = points[0].size()
	var normals := []
	for i in rows:
		var row := PackedVector3Array()
		for j in cols:
			var a: Vector3 = points[mini(i + 1, rows - 1)][j].at - points[maxi(i - 1, 0)][j].at
			var b: Vector3 = points[i][mini(j + 1, cols - 1)].at - points[i][maxi(j - 1, 0)].at
			var n := a.cross(b)
			n = n.normalized() if n.length_squared() > 1e-12 else Vector3.UP
			row.append(-n if flip else n)
		normals.append(row)
	for i in rows - 1:
		for j in cols - 1:
			var order := [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]
			if flip:
				order.reverse()  # Godot's front is where they run clockwise
			for c: Array in order:
				var p: Dictionary = points[c[0]][c[1]]
				var n: Vector3 = normals[c[0]][c[1]]
				var ahead: Vector3 = points[mini(c[0] + 1, rows - 1)][c[1]].at - points[maxi(c[0] - 1, 0)][c[1]].at
				ahead = (ahead - n * ahead.dot(n)).normalized()
				st.set_normal(n)
				st.set_tangent(Plane(ahead if ahead != Vector3.ZERO else n.cross(Vector3.RIGHT).normalized(), 1.0))
				st.set_uv(p.uv)
				st.set_uv2(p.extra)
				st.set_color(p.color)
				st.add_vertex(p.at)


static func knot(at: Vector3, uv: Vector2, extra: Vector2, color: Color) -> Dictionary:
	return {at = at, uv = uv, extra = extra, color = color}


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool, material: Material) -> MeshInstance3D:
	st.index()
	var node := Toon.mesh(st.commit(), material)
	# Kitchen._merge_meshes leaves it alone: it can bulge far beyond where it lies.
	node.custom_aabb = node.mesh.get_aabb().grow(2.5)
	node.set_meta("apart", true)
	return node


## A towel, seen from +z, in metres. `top` is the middle of its upper edge.
static func towel(top: Vector3, size: Vector2, material: Material, color: Color, swing: float) -> MeshInstance3D:
	var st := begin()
	var rows := clampi(int(size.y / 0.8), 12, 60)
	var points := []
	for i in rows + 1:
		var down := size.y * i / rows
		var row := []
		for j in 25:
			var x := (j / 24.0 - 0.5) * size.x
			var loose := smoothstep(0.0, 0.25, float(i) / rows)
			var fold := sin(x * TAU / size.x * 2.5 + 0.5 + down * 0.02) * 0.09 + sin(x * 1.9 + down * 0.11) * 0.035
			var hem := 0.12 * loose * sin(x * 0.7 + 1.0)
			row.append(knot(top + Vector3(x * (1.0 - 0.03 * loose), -down + hem, fold * (0.35 + 0.65 * loose)), Vector2(down, x),
				Vector2(top.y, swing), Color(color, 0.0)))
		points.append(row)
	weave(st, points, true)
	return finish(st, material)


## A shirt or dress on a hanger, across x. `top` is the collar, `size` its width, length and depth in metres.
static func shirt(st: SurfaceTool, top: Vector3, size: Vector3, color: Color, seed_: float) -> void:
	for part: float in [0.0, -1.0, 1.0]:
		var sleeve := part != 0.0
		var long := size.y * (0.5 if sleeve else 1.0)
		var points := []
		for i in 15:
			var t := i / 14.0
			var row := []
			for j in 33:
				var a := TAU * j / 32.0
				var at: Vector3
				if sleeve:
					var r := size.z * lerpf(0.5, 0.42, t) * (1.0 + 0.12 * sin(t * 19.0 + seed_))
					at = Vector3(part * (size.x * 0.44 + long * 0.14 * t) + cos(a) * r * 1.5, -size.z * 0.55 - long * t, sin(a) * r)
				else:
					# Sloping shoulders, then folds that deepen toward the hem.
					var w := size.x * (0.13 + 0.37 * smoothstep(0.0, 0.1, t)) * (1.0 - 0.1 * sin(PI * clampf(t * 1.6, 0.0, 1.0)) + 0.12 * t)
					var fold := 1.0 + (0.12 + 0.4 * t) * sin(a * 7.0 + seed_ * 2.0 + t * 1.5)
					at = Vector3(cos(a) * w, -long * t - 0.03 * long * sin(a * 3.0 + seed_) * t, sin(a) * size.z * 0.5 * fold * (0.4 + 0.6 * smoothstep(0.0, 0.15, t)))
				row.append(knot(top + at, Vector2(long * t, a * size.x * 0.32), Vector2(top.y, 0.5), Color(color, 0.0)))
			points.append(row)
		weave(st, points)


## The laundry: one big sheet, with other clothes bunched up below it. You burrow through underneath.
static func heap(half: float, colors: Array) -> MeshInstance3D:
	var st := begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for n in colors.size():
		var top := n == 0
		var turn := 0.0 if top else rng.randf() * TAU
		var middle := Vector2.ZERO if top else Vector2.from_angle(n * 1.3) * half * (0.5 if n % 2 == 0 else 0.62)
		var reach := Vector2(half, half) if top else Vector2(half * rng.randf_range(0.42, 0.55), half * rng.randf_range(0.36, 0.5))
		var cells := 56 if top else 30
		var points := []
		for i in cells + 1:
			var row := []
			for j in cells + 1:
				var flat := Vector2(i, j) / cells * 2.0 - Vector2.ONE
				var local := flat * reach
				# Nothing dropped into a basket has straight edges.
				if not top:
					local *= 1.0 + 0.1 * sin(flat.angle() * 5.0 + n)
				var p := middle + local.rotated(turn)
				p = p.clamp(-Vector2.ONE * half, Vector2.ONE * half)
				var pile := 1.0 + 0.55 * sin(p.x * 0.42 + 1.0) * cos(p.y * 0.37) + 0.3 * sin(p.x * 0.9 - p.y * 0.7)
				# Here and there it sags to the floor.
				pile -= 0.8 * pow(maxf(0.0, sin(p.x * 0.6 + p.y * 0.25) * sin(p.y * 0.55 - 1.0)), 3.0)
				var edge := maxf(absf(flat.x), absf(flat.y))
				var y := pile + 0.3 - 0.13 * n + 0.12 * sin(local.x * 2.1 + n) + 0.09 * sin(local.y * 2.9 + local.x + n * 2.0)
				y = lerpf(y, 0.1 + 0.02 * n, smoothstep(0.86, 1.0, edge) * (1.0 if top else 0.75))
				var shade: Color = colors[n]
				row.append(knot(Vector3(p.x, maxf(0.05, y), p.y), local, Vector2(0.05 * (colors.size() - n), 0), Color(shade, 1.0)))
			points.append(row)
		weave(st, points, true)
	return finish(st, null)
