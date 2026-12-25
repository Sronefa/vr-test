class_name Loft
extends Node3D
## What makes the attic of the dollhouse hard: a heap of her worst socks that you have to
## drag aside by hand, honey on the boards, and the hatch with a rope that you come and go by.
## A child of Dollhouse, in its metres. What lies below the heap is run by Console.

const FLOOR := Dollhouse.ATTIC
const HATCH := Rect2(1.45, -0.35, 0.9, 0.9)  # x and z
const ROPE := Vector3(1.9, 0.0, 0.1)
const ROPE_ENDS := Vector2(0.45, FLOOR + 1.95)
const ROOM := Rect2(-1.85, -1.33, 5.0, 2.66)  # where a sock can lie
const BOX := Vector3(2.3, -0.95, 0.5)  # her box up here: x, z and how wide
const BURIED := Vector3(-1.45, FLOOR + 0.24, 0.62)  # the computer
## Middle and half size of each puddle. Between them there is a way, if you look for it.
const HONEY := [[Vector2(0.45, 0.5), Vector2(0.62, 0.74)], [Vector2(-0.4, -0.72), Vector2(0.62, 0.55)]]
## Where each sock lies at first (x, z), how large it is, and whether it lies on the others.
const HEAP := [
	[Vector2(-1.45, 0.62), 0.45, false], [Vector2(-1.0, 0.96), 0.36, false], [Vector2(-0.92, 0.32), 0.42, false],
	[Vector2(-1.5, -0.15), 0.42, false], [Vector2(-1.5, -0.95), 0.4, false], [Vector2(-1.15, 0.6), 0.4, true], [Vector2(-1.3, -0.4), 0.37, true],
]
const COVER := 0.25  # this close to its edge, a sock still lies on the computer
const COLORS := [["d9cfb8", "a89a78"], ["c9b9c4", "8d6f86"], ["b9c4b0", "77845f"], ["d6bfa6", "94704e"]]
const DRAG := 0.95  # metres a second, at most
const EFFORT := 5.0  # stamina a second
const SINK := 3.2  # seconds in the honey until it holds you
const WIPED := 6.0  # seconds until the honey has worn off your feet
const FAINT := 2.0  # up here you pass out this much sooner, once your mind is gone

var socks: Array[Dictionary] = []
var bolted := false
var shut_for := 0  # of her visits, because she found you up here
var stir := 0.0  # 1 when you have just moved one of them
var _lid := Node3D.new()
var _line: MeshInstance3D
var _lid_body: StaticBody3D
var _rope_body: StaticBody3D
var _rising := true  # you came from below, so you want to get off at the top
var _sunk := 0.0
var _held := false  # by the honey
var _told := {}


func _ready() -> void:
	for i in HEAP.size():
		var node := _crumpled(HEAP[i][1], COLORS[i % COLORS.size()], i)
		add_child(node)
		socks.append({node = node, r = HEAP[i][1], pos = Vector3.ZERO, soaked = false, below = false, speed = 0.0, body = null, hand = -1, off = Vector2.ZERO})
	_build_honey()
	_build_hatch()
	settle()


## As she left it.
func settle() -> void:
	for i in socks.size():
		var s := socks[i]
		var at: Vector2 = HEAP[i][0]
		s.pos = Vector3(at.x, FLOOR + (0.4 if HEAP[i][2] else 0.0), at.y)
		s.soaked = false
		s.below = false
		s.speed = 0.0
		s.hand = -1
		_place(s)
	stir = 0.0


## A new run.
func reset() -> void:
	settle()
	shut_for = 0
	_told.clear()
	bolt(false)


func bolt(on: bool) -> void:
	bolted = on
	_lid.rotation.z = 0.0 if on else -1.9
	_line.visible = not on
	if is_instance_valid(_lid_body):
		_lid_body.collision_layer = Layers.WORLD | Layers.HOUSE if on else 0
	if is_instance_valid(_rope_body):
		_rope_body.collision_layer = 0 if on else Layers.CLIMB


## `whole`, x and z, in four pieces that leave the hatch open.
static func around_hatch(whole: Rect2) -> Array[Rect2]:
	var a := HATCH.position
	var b := HATCH.end
	return [Rect2(whole.position, Vector2(a.x - whole.position.x, whole.size.y)), Rect2(b.x, whole.position.y, whole.end.x - b.x, whole.size.y),
		Rect2(a.x, whole.position.y, HATCH.size.x, a.y - whole.position.y), Rect2(a.x, b.y, HATCH.size.x, whole.end.y - b.y)]


func wall_in(c: Captivity) -> void:
	var at := global_position
	for part in around_hatch(Rect2(-3.4, -2.4, 6.8, 4.8)):
		c._wall(at + Vector3(part.get_center().x, FLOOR - 0.15, part.get_center().y), Vector3(part.size.x, 0.3, part.size.y))
	var mid := HATCH.get_center()
	_lid_body = c._wall(at + Vector3(mid.x, FLOOR - 0.15, mid.y), Vector3(HATCH.size.x, 0.3, HATCH.size.y))
	_rope_body = c._wall(at + Vector3(ROPE.x, (ROPE_ENDS.x + ROPE_ENDS.y) / 2.0, ROPE.z), Vector3(0.1, ROPE_ENDS.y - ROPE_ENDS.x, 0.1))
	_rope_body.set_meta("hangs", true)
	for s in socks:
		s.body = c._wall(at, Vector3(s.r * 1.5, s.r * 1.2, s.r * 1.5))
		_place(s)
	bolt(bolted)


func _place(s: Dictionary) -> void:
	s.node.position = s.pos
	s.node.scale = Vector3(1.25, 0.16, 1.25) if s.soaked else Vector3.ONE
	if is_instance_valid(s.body):
		s.body.position = global_position + s.pos + Vector3(0, s.r * 0.6, 0)
		s.body.collision_layer = 0 if s.soaked or s.below else Layers.WORLD | Layers.HOUSE


# --- While you are alone --------------------------------------------------

func tick(c: Captivity, game: Node3D, dt: float) -> void:
	var p: Player = game.player
	stir = maxf(0.0, stir - dt / 3.0)
	_fall(game, dt)
	if c.act != "" or c.place not in ["dollhouse", "attic"]:
		for s in socks:
			s.hand = -1
		_clean_feet(p)
		return
	var at := p.global_position - global_position
	var up := at.y > FLOOR - 0.5
	_guide_rope(p, at)
	_wade(p, game, at, up, dt)
	if up:
		_drag(p, game, dt)
		if p.mind.broken and p.mind.smell > Mind.SAFE:
			p.mind.broken_for += FAINT * dt
	elif not bolted and not _told.has("rope"):
		_told.rope = true
		game.hint("A rope hangs from a hatch in the ceiling.\nIt stinks up there.", 5.0)


## On the way up the rope has an upper end where you step off. On the way down it has none,
## or you would be back on the boards at once.
func _guide_rope(p: Player, at: Vector3) -> void:
	if not is_instance_valid(_rope_body):
		return
	if p.is_on_floor() or at.y < FLOOR - 2.4:
		_rising = at.y < FLOOR - 0.5
	if _rising:
		_rope_body.set_meta("mantle", global_position.y + FLOOR)
		_rope_body.set_meta("inward", Vector3(-0.6, 0, -0.35))
	elif _rope_body.has_meta("mantle"):
		_rope_body.remove_meta("mantle")


## Take hold of a sock and walk: it comes along, slowly. The stench is at its worst then.
func _drag(p: Player, game: Node3D, dt: float) -> void:
	for h in p.hands:
		var mine := -1
		for i in socks.size():
			if socks[i].hand == h.index:
				mine = i
		if not h.gripping or h.item != null or h.climbing != null or p.prone or p.health.stamina <= 0.0:
			if mine >= 0:
				socks[mine].hand = -1
				_drop(socks[mine], game)
			continue
		var at := h.global_position - global_position
		if mine < 0:
			mine = _nearest(at)
			if mine < 0:
				continue
			socks[mine].hand = h.index
			socks[mine].off = Vector2(socks[mine].pos.x - at.x, socks[mine].pos.z - at.z)
			h.buzz(0.4, 0.06)
			game.sfx.play("cloth", h.global_position, 0.0, 0.8)
			if not _told.has("sock"):
				_told.sock = true
				game.hint("Stiff with old sweat.\nHold on and drag it out of the way.", 4.0)
		var s := socks[mine]
		var goal := Vector2(at.x, at.z) + (s.off as Vector2)
		var now := Vector2(s.pos.x, s.pos.z)
		var next := now.move_toward(goal, DRAG * dt)
		var moved := next.distance_to(now)
		if moved < 0.1 * dt:
			continue
		s.pos.x = next.x
		s.pos.z = next.y
		p.health.use_stamina(EFFORT * dt)
		stir = minf(1.0, stir + dt * 1.5)
		h.buzz(0.15, 0.03)
		if randf() < dt * 2.5:
			game.sfx.play("rustle", global_position + s.pos, -4.0, 0.7)
	_make_room(p)


func _nearest(at: Vector3) -> int:
	var best := -1
	var least := 0.32
	for i in socks.size():
		var s := socks[i]
		if s.soaked or s.below or s.hand >= 0:
			continue
		var gap := at.distance_to(s.pos + Vector3(0, s.r * 0.5, 0)) - float(s.r)
		if gap < least:
			least = gap
			best = i
	return best


## Socks push each other aside. They never push you, the walls or her box.
func _make_room(p: Player) -> void:
	var you := p.global_position - global_position
	for s in socks:
		if s.soaked or s.below:
			continue
		var on := false
		for other in socks:
			if other.node == s.node or other.soaked or other.below or socks.find(other) > socks.find(s):
				continue
			var apart := Vector2(s.pos.x - other.pos.x, s.pos.z - other.pos.z)
			var close: float = (s.r + other.r) * 0.72
			if apart.length() >= close:
				continue
			if s.pos.y > FLOOR + 0.2:
				on = true  # it lies on that one
				continue
			var push := (apart.normalized() if apart.length() > 0.01 else Vector2.RIGHT) * (close - apart.length())
			var share := 0.0 if s.hand >= 0 else 1.0 if other.hand >= 0 else 0.5
			s.pos += Vector3(push.x, 0, push.y) * share * 0.3
			other.pos -= Vector3(push.x, 0, push.y) * (1.0 - share) * 0.3
		s.pos.y = move_toward(s.pos.y, FLOOR + (0.4 if on else 0.0), 0.02)
	for s in socks:
		if s.soaked or s.below:
			continue
		for post: Vector3 in [Vector3(you.x, you.z, 0.22), BOX]:
			var gap := Vector2(s.pos.x - post.x, s.pos.z - post.y)
			var least: float = post.z + s.r * 0.8
			if gap.length() < least:
				gap = (gap.normalized() if gap.length() > 0.01 else Vector2.RIGHT) * least
				s.pos.x = post.x + gap.x
				s.pos.z = post.y + gap.y
		s.pos.x = clampf(s.pos.x, ROOM.position.x + s.r * 0.8, ROOM.end.x - s.r * 0.8)
		s.pos.z = clampf(s.pos.z, ROOM.position.y + s.r * 0.8, ROOM.end.y - s.r * 0.8)
		_place(s)


## You let go of it. In the honey it soaks full, and you can walk over it. Above the hatch
## it falls down, and whatever falls after it lands softly.
func _drop(s: Dictionary, game: Node3D) -> void:
	var at := Vector2(s.pos.x, s.pos.z)
	if not bolted and HATCH.grow(0.12).has_point(at):
		s.below = true
	elif _puddle(at) >= 0:
		s.soaked = true
		s.pos.y = FLOOR + 0.02
		game.sfx.play("squelch", global_position + s.pos, 0.0, 0.7)
		game.hint("It sticks fast in the honey.\nNow you can walk over it.", 4.0)
	_place(s)


func _fall(game: Node3D, dt: float) -> void:
	for s in socks:
		if not s.below or s.pos.y <= 0.06:
			continue
		s.speed += 9.8 * dt
		s.pos = Vector3(move_toward(s.pos.x, ROPE.x, dt), maxf(0.06, s.pos.y - s.speed * dt), move_toward(s.pos.z, ROPE.z, dt))
		if s.pos.y <= 0.06:
			game.sfx.play("cloth", global_position + s.pos, 4.0, 0.6)
		_place(s)


## A sock lies there to catch what falls.
func soft_at(at: Vector3) -> bool:
	return socks.any(func(s: Dictionary) -> bool: return s.below and (s.pos - at).length() < 1.0)


## Nothing lies on it any more.
func uncovered(at: Vector3) -> bool:
	return not socks.any(func(s: Dictionary) -> bool:
		return not s.below and not s.soaked and Vector2(s.pos.x - at.x, s.pos.z - at.z).length() < s.r + COVER)


# --- Honey ----------------------------------------------------------------

func _puddle(at: Vector2) -> int:
	for i in HONEY.size():
		if ((at - HONEY[i][0]) / (HONEY[i][1] as Vector2)).length() < 1.0:
			return i
	return -1


## Honey under your feet, and no sock on it.
func honey_at(at: Vector3) -> bool:
	if absf(at.y - FLOOR) > 0.35 or _puddle(Vector2(at.x, at.z)) < 0:
		return false
	return not socks.any(func(s: Dictionary) -> bool:
		return s.soaked and Vector2(s.pos.x - at.x, s.pos.z - at.z).length() < s.r * 1.25)


## Every step gets harder, and whoever stays in it is held until they tear loose.
func _wade(p: Player, game: Node3D, at: Vector3, up: bool, dt: float) -> void:
	if up and p.is_on_floor() and honey_at(at):
		if p.mire < 1.0:
			game.sfx.play("squelch", p.global_position, -2.0, 0.6)
			if not _told.has("honey"):
				_told.honey = true
				game.hint("Honey! Get out of it before it holds you.", 4.0)
		p.mire = 1.0
		if p.stuck > 0.0:
			return
		if _held:
			_held = false
			_sunk = -0.8  # loose, for a few steps
		_sunk += dt / SINK
		if _sunk >= 1.0:
			_held = true
			p.stuck = 1.0
			game.sfx.play("squelch", p.global_position, 2.0, 0.5)
			game.hint("Stuck in the honey! Yank your arms to tear loose.", 4.0)
		return
	if _held:
		_clean_feet(p)
	_sunk = maxf(0.0, _sunk - dt)
	p.mire = maxf(0.0, p.mire - dt / WIPED)


func _clean_feet(p: Player) -> void:
	p.mire = 0.0
	_sunk = 0.0
	if _held:
		_held = false
		p.stuck = 0.0


# --- Smell ----------------------------------------------------------------

## The worst place in the house. The computer lies right in the middle of it.
func smell(pos: Vector3) -> Dictionary:
	var at := pos - global_position
	var out := {strength = 0.0, from = Vector3.INF}
	for s in socks:
		if (at.y > FLOOR) == s.below:
			continue
		var strong := clampf(1.0 - (at.distance_to(s.pos) - 1.0) / 2.0, 0.0, 1.0) * (0.5 if s.below or s.soaked else 1.0)
		if strong > 0.0:
			strong = minf(1.0, strong + 0.3 * stir)
		if strong > out.strength:
			out = {strength = strong, from = global_position + s.pos}
	return out


# --- Building -------------------------------------------------------------

func _add(m: MeshInstance3D, at: Vector3, into: Node3D = null) -> MeshInstance3D:
	m.position = at
	(into if into != null else self).add_child(m)
	return m


## A worn sock, stiff and crumpled, about as large as you when you sit.
func _crumpled(r: float, colors: Array, look: int) -> Node3D:
	var node := Node3D.new()
	var cloth := Toon.mat(Color(colors[0]), 0.012)
	var worn := Toon.mat(Color(colors[1]), 0.0)
	var black := Toon.mat(Color("4a4034"), 0.0)
	var body := Toon.mesh(Dollhouse._loft([[Vector3(-0.1, 0.4, -1.0), 0.02, 0.02], [Vector3(-0.1, 0.42, -0.94), 0.36, 0.3], [Vector3(0.0, 0.46, -0.6), 0.62, 0.44],
		[Vector3(0.12, 0.36, -0.25), 0.6, 0.33], [Vector3(0.0, 0.5, 0.05), 0.7, 0.48], [Vector3(-0.14, 0.38, 0.4), 0.58, 0.35],
		[Vector3(0.0, 0.52, 0.66), 0.6, 0.46], [Vector3(0.2, 0.62, 0.9), 0.4, 0.36], [Vector3(0.24, 0.64, 0.98), 0.3, 0.28]]), cloth)
	body.scale = Vector3.ONE * r
	node.add_child(body)
	for i in 3:
		var cuff := Toon.mesh(Dollhouse._ring(0.34 - 0.015 * i, 0.06), cloth if i % 2 else worn)
		cuff.rotation = Vector3(PI / 2.0 - 0.25, 0, 0.2)
		cuff.scale = Vector3.ONE * r
		_add(cuff, Vector3(0.23 + 0.02 * i, 0.64 + 0.02 * i, 0.93 + 0.09 * i) * r, node)
	for i in 5:
		var toe := Toon.ball(0.12 * r, black if i < 3 else worn)
		_add(toe, Vector3(-0.42 + 0.17 * i, 0.72 - 0.05 * absf(i - 2), -0.83 + 0.03 * absf(i - 2)) * r, node)
	for patch: Vector3 in [Vector3(0.1, 0.9, 0.05), Vector3(-0.3, 0.8, -0.45), Vector3(0.32, 0.8, 0.55)]:
		_add(Toon.ball(0.13 * r, worn), patch * r, node)
	Toon.fuse(node)
	var out := Node3D.new()
	node.rotation.y = look * 1.7
	out.add_child(node)
	return out


func _build_honey() -> void:
	var amber := Toon.mat(Color("ffb02e"))
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = Color("dc9a3c")
	var root := Node3D.new()
	add_child(root)
	for i in HONEY.size():
		var mid: Vector2 = HONEY[i][0]
		var half: Vector2 = HONEY[i][1]
		var pool := Toon.cylinder(1.0, 0.014, amber)
		pool.scale = Vector3(half.x, 1.0, half.y)
		_add(pool, Vector3(mid.x, FLOOR + 0.008, mid.y), root)
		# A wavy rim, and light on it.
		for n in 9:
			var a := TAU * n / 9.0 + i
			_add(Toon.cylinder(0.13 + 0.04 * (n % 3), 0.014, amber), Vector3(mid.x + cos(a) * half.x * 0.8, FLOOR + 0.008, mid.y + sin(a) * half.y * 0.8), root)
		for n in 3:
			var shine := Toon.cylinder(0.05 + 0.025 * n, 0.004, bright)
			shine.scale = Vector3(1.8, 1.0, 0.5)
			_add(shine, Vector3(mid.x - 0.2 + 0.2 * n, FLOOR + 0.018, mid.y - 0.25 + 0.14 * n), root)
	# The pot it ran out of, on its side by the wall.
	var pot := Node3D.new()
	pot.position = Vector3(-0.35, FLOOR + 0.2, -1.12)
	pot.rotation = Vector3(0.0, 0.3, PI / 2.0 - 0.1)
	root.add_child(pot)
	_add(Toon.cylinder(0.19, 0.34, Toon.mat(Color("e9b04a"), 0.01)), Vector3.ZERO, pot)
	_add(Toon.cylinder(0.21, 0.05, Toon.mat(Color("fff0d0"), 0.01)), Vector3(0, 0.19, 0), pot)
	_add(Toon.cylinder(0.16, 0.02, amber), Vector3(0, 0.215, 0), pot)
	Toon.fuse(root)


func _build_hatch() -> void:
	var wood := Toon.mat(Color("8a5f45"))
	var a := HATCH.position
	var b := HATCH.end
	var frame := Node3D.new()
	add_child(frame)
	for x: float in [a.x, b.x]:
		_add(Toon.box(Vector3(0.06, 0.2, HATCH.size.y + 0.12), wood), Vector3(x, FLOOR - 0.07, HATCH.get_center().y), frame)
	for z: float in [a.y, b.y]:
		_add(Toon.box(Vector3(HATCH.size.x + 0.12, 0.2, 0.06), wood), Vector3(HATCH.get_center().x, FLOOR - 0.07, z), frame)
	Toon.fuse(frame)
	# The lid hangs on the side by the gable, and leans back when it is open.
	_lid.position = Vector3(b.x, FLOOR, HATCH.get_center().y)
	add_child(_lid)
	_add(Toon.box(Vector3(HATCH.size.x, 0.05, HATCH.size.y), Toon.mat(Color("6e4a38"))), Vector3(-HATCH.size.x / 2.0, -0.02, 0), _lid)
	for z: float in [-0.25, 0.25]:
		_add(Toon.box(Vector3(HATCH.size.x * 0.9, 0.08, 0.08), wood), Vector3(-HATCH.size.x / 2.0, -0.05, z), _lid)
	Toon.fuse(_lid)
	# Red and white baker's twine with knots to hold on to.
	var rope := Toon.cylinder(0.028, ROPE_ENDS.y - ROPE_ENDS.x, Toon.mat(Color("f3e6d8"), 0.004))
	_line = _add(rope, Vector3(ROPE.x, (ROPE_ENDS.x + ROPE_ENDS.y) / 2.0, ROPE.z))
	for i in 11:
		_add(Toon.ball(0.055, Toon.mat(Color("d8485e"), 0.004)), Vector3(0, -rope.mesh.height / 2.0 + 0.03 + 0.42 * i, 0), rope)
