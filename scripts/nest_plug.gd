class_name NestPlug
extends Node3D
## What she puts in the way out of your mouse hole: a worn sock, rammed in, or tape across it.
## Her own face, lips and finger block it just as well, see `cork`. In metres from
## Kitchen.HOME, like Den.

const THREADS := 14  # loops that stick out of the knitting
const LOOSE := 4  # with this few left it sags, and you can squeeze past
const PULL := 0.5  # metres until a thread comes out
const CUT := 2.4  # metres of cutting until the tape hangs open
const EDGES := {"match": 1.0, "shard": 1.4, "nest_ruler": 1.0, "nest_figure": 0.6}  # how well these cut
const FINGERS := 0.22
const FACE := DenRoom.EAST + 0.1  # where the outside begins to fill the hole
const TAPE := DenRoom.EAST + 1.04  # it sticks to the other side of the wall
const ACROSS := 18
const UP := 14

signal tugged(hard: float)  # somebody could have heard that
signal opened

var game: Node3D
var threads := 0  # left in the sock, 0 for no sock
var tape := 0.0  # 1 when it is fresh, 0 for none
var laid := 3.0  # how many of its strips are there, while she puts them on
var cork := false  # she herself is in the way
var full := 0.0  # how far the sock is in already
var _p: Player
var _sock := MeshInstance3D.new()
var _shown := -1.0
var _loops := []  # node, root and whether it is still there
var _pulls := [null, null]  # which loop each hand has
var _strings := [MeshInstance3D.new(), MeshInstance3D.new()]
var _tape := MeshInstance3D.new()
var _wall := StaticBody3D.new()
var _wide := CollisionShape3D.new()
var _narrow := CollisionShape3D.new()
var _tips := {}
var _snip := 0.0
var _spare := 3  # threads you can keep


func setup(g: Node3D) -> void:
	game = g
	_p = g.player
	position = Kitchen.HOME
	_sock.material_override = Toon.painted(0.0)
	add_child(_sock)
	for i in 2:
		add_child(_strings[i])
	var film := StandardMaterial3D.new()
	film.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.cull_mode = BaseMaterial3D.CULL_DISABLED
	film.vertex_color_use_as_albedo = true
	_tape.material_override = film
	_tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tape)
	_wall.collision_layer = Layers.WORLD
	_wall.collision_mask = 0
	const HIGH := DenRoom.HOLE.y + 0.2
	const HALF := DenRoom.HOLE.x + 0.1
	for s: Array in [[_wide, Vector3(0.7, HIGH, HALF * 2.0), Vector3(FACE + 0.4, HIGH / 2.0, 0)], [_narrow, Vector3(0.7, HIGH, HALF * 1.3), Vector3(FACE + 0.4, HIGH / 2.0, HALF * 0.35)]]:
		var box := BoxShape3D.new()
		box.size = s[1]
		s[0].shape = box
		s[0].position = s[2]
		s[0].disabled = true
		_wall.add_child(s[0])
	add_child(_wall)
	var luck := RandomNumberGenerator.new()
	luck.seed = 8
	for i in THREADS:
		var z := -1.85 + 3.7 * ((i * 5) % THREADS) / (THREADS - 1.0)
		var y := 0.35 + 1.5 * ((i * 3) % THREADS) / (THREADS - 1.0)
		var loop := PackedVector3Array()
		var way := luck.randf_range(-0.8, 0.8)
		for n in 9:
			var t := n / 8.0
			loop.append(Vector3(0.04 - 0.26 * sin(t * PI), 0.05 * way * sin(t * PI) - 0.06 * t, -0.13 * sin(t * TAU) + 0.05 * (t - 0.5)))
		var node := Toon.cord(loop, 0.02, Toon.mat([Smells.KNIT, Smells.KNIT_STRIPE][i % 2]), 4)
		add_child(node)
		_loops.append({node = node, y = y, z = z, there = false})
	Toon.by_lamp(self)
	clear()


func clear() -> void:
	threads = 0
	tape = 0.0
	cork = false
	full = 0.0
	_spare = 3
	_pulls = [null, null]
	for l: Dictionary in _loops:
		l.there = false
	_show_all()


func to_dict() -> Dictionary:
	return {"threads": threads, "tape": tape}


func from_dict(d: Dictionary) -> void:
	clear()
	if d.get("threads", 0) > 0:
		stuff(1.0)
		while threads > d.threads:
			_lose(_loops.find_custom(func(l: Dictionary) -> bool: return l.there))
	tape = d.get("tape", 0.0)
	laid = 3.0
	_show_all()


## Something you can't get past.
func shut() -> bool:
	return cork or threads > LOOSE and full > 0.4 or tape > 0.0


func has_sock() -> bool:
	return threads > 0


## She pushes it in, from 0 to 1.
func stuff(share: float) -> void:
	if threads == 0:
		threads = THREADS
		for l: Dictionary in _loops:
			l.there = true
	full = share
	_show_all()


## She notices, and pushes some of it back in.
func mend(count: int) -> void:
	for l: Dictionary in _loops:
		if count > 0 and not l.there and threads > 0:
			l.there = true
			threads += 1
			count -= 1
	_show_all()


func lay(strips: float) -> void:
	laid = strips
	_draw_tape()


func stick() -> void:
	tape = 1.0
	_show_all()


func take_out() -> void:
	threads = 0
	full = 0.0
	for l: Dictionary in _loops:
		l.there = false
	_pulls = [null, null]
	_show_all()


func _show_all() -> void:
	_shown = -1.0
	_shape()
	_draw_tape()
	_wide.disabled = not shut()
	_narrow.disabled = shut() or not has_sock()


# --- Your hands -----------------------------------------------------------

func tick(dt: float) -> void:
	_wide.position.x = (TAPE if tape > 0.0 and not cork and not has_sock() else FACE) + 0.4
	_wide.disabled = not shut()
	_narrow.disabled = shut() or not has_sock()
	for h in _p.hands:
		_pull(h)
		_cut(h, dt)


func _pull(h: Hand) -> void:
	var string: MeshInstance3D = _strings[h.index]
	var at := to_local(h.global_position)
	var held: Variant = _pulls[h.index]
	if held == null:
		string.mesh = null
		if threads <= 0 or not h.gripping or h.item != null or h.climbing != null:
			return
		var best := 0.42
		for i in _loops.size():
			var l: Dictionary = _loops[i]
			var d := at.distance_to(_root(l) + Vector3(-0.15, 0, 0))
			if l.there and d < best and i not in _pulls:
				best = d
				held = i
		if held == null:
			return
		_pulls[h.index] = held
		h.buzz(0.4, 0.04)
		return
	var l: Dictionary = _loops[held]
	if not h.gripping or not l.there or h.item != null:
		_pulls[h.index] = null
		return
	var root := _root(l)
	var far := at.distance_to(root)
	if far > PULL + 0.2:
		_pulls[h.index] = null
		string.mesh = null
		h.buzz(0.8, 0.08)
		game.sfx.play("yarn", h.global_position, -2.0, randf_range(0.85, 1.2))
		# A slow pull hardly makes a sound.
		tugged.emit(clampf(h.velocity.length() / 1.6, 0.25, 1.0))
		_lose(held)
		if _spare > 0:
			_spare -= 1
			game._add_item("thread", h.global_position)
		return
	var line := PackedVector3Array()
	for n in 7:
		var t := n / 6.0
		line.append(root.lerp(at, t) - Vector3(0, 0.12 * sin(t * PI) * maxf(0.0, 1.0 - far / PULL), 0))
	string.mesh = Toon.cord(line, 0.016, null, 4).mesh
	string.material_override = Toon.mat([Smells.KNIT, Smells.KNIT_STRIPE][held % 2])


func _lose(i: int) -> void:
	if not _loops[i].there:
		return
	_loops[i].there = false
	threads -= 1
	var was := shut()
	_show_all()
	if threads == LOOSE or threads <= 0 and was:
		opened.emit()


func _root(l: Dictionary) -> Vector3:
	return Vector3(FACE - _bulge(l.z / DenRoom.HOLE.x, l.y / DenRoom.HOLE.y) + 0.02, l.y, l.z)


func _cut(h: Hand, dt: float) -> void:
	if tape <= 0.0:
		return
	var kind := h.item.kind if h.item != null else ""
	var ahead := -h.global_basis.z if h.tracker == "" else h.fingers().x
	var tip := to_local(h.global_position + ahead * (0.35 if kind != "" else 0.08))
	var last: Vector3 = _tips.get(h.index, tip)
	_tips[h.index] = tip
	if absf(tip.x - TAPE) > 0.45 or absf(tip.z) > DenRoom.HOLE.x + 0.2 or tip.y > DenRoom.HOLE.y + 0.1 or kind == "" and not h.gripping:
		return
	var moved := minf(tip.distance_to(last), 4.0 * dt)
	if _p.flat and Input.is_key_pressed(KEY_E):
		moved = 1.4 * dt
	if moved < 0.002:
		return
	moved *= EDGES.get(kind, FINGERS)
	tape = maxf(0.0, tape - moved / CUT)
	_snip += moved
	if _snip > 0.16:
		_snip = 0.0
		h.buzz(0.35, 0.05)
		game.sfx.play("tape", h.global_position, -6.0, randf_range(0.7, 0.9))
		tugged.emit(0.3)
		_draw_tape()
	if tape <= 0.0:
		_show_all()
		opened.emit()


# --- What it looks like ---------------------------------------------------

## How far the wool comes into the room there: `u` from -1 to 1 across, `v` from 0 to 1 up.
func _bulge(u: float, v: float) -> float:
	var edge := (1.0 - pow(absf(u), 5.0)) * (1.0 - pow(absf(v * 2.0 - 1.0), 5.0))
	var folds := 0.07 * sin(u * 9.0 + v * 4.0) + 0.05 * sin(v * 15.0 - u * 5.0) + 0.03 * sin(u * 23.0 + v * 17.0)
	return (0.12 + 0.55 * edge + folds * edge) * full - 0.8 * (1.0 - full)


func _shape() -> void:
	var left := threads / float(THREADS)
	if _shown == left + full:
		return
	_shown = left + full
	_sock.visible = threads > 0
	for l: Dictionary in _loops:
		l.node.visible = l.there and full > 0.9 and threads > LOOSE
	if threads <= 0:
		return
	# Once it sags it lies in the corner on the right, and leaves a way past it.
	var sags := threads <= LOOSE
	var spots := PackedVector3Array()
	var tints := PackedColorArray()
	var order := PackedInt32Array()
	for j in UP + 1:
		for i in ACROSS + 1:
			var u := i / float(ACROSS) * 2.0 - 1.0
			var v := j / float(UP)
			var p := Vector3(FACE - _bulge(u, v), v * (DenRoom.HOLE.y + 0.02), u * (DenRoom.HOLE.x + 0.02))
			if sags:
				p.z = lerpf(-0.65, DenRoom.HOLE.x + 0.02, (u + 1.0) / 2.0)
				# A heap: lower at its ends, and falling back toward the top.
				p.y *= 0.6 * (1.0 - 0.5 * u * u) + 0.03 * sin(u * 7.0)
				p.x = FACE - (0.2 + 0.5 * sqrt(maxf(0.0, 1.0 - u * u)) * sqrt(maxf(0.0, 1.0 - v * v)) + 0.05 * sin(u * 9.0 + v * 8.0) * (1.0 - v)) + 0.55 * v * v
			spots.append(p)
			# Ribs of the knitting, a pink stripe, and years of being worn.
			var band := fposmod(v * 7.0 + 0.35 * sin(u * 3.0), 3.0)
			var c := Smells.KNIT_STRIPE if band < 0.9 else Smells.KNIT
			var worn := 0.5 + 0.5 * sin(u * 5.0 + 1.0) * sin(v * 6.0 + 2.0)
			c = c.lerp(Color("8f8455"), 0.18 + 0.4 * worn)
			c = c.darkened((0.14 if i % 2 == 0 else 0.0) + 0.25 * pow(absf(u), 4.0) + 0.12 * (0.5 - 0.5 * sin(u * 9.0 + v * 4.0)))
			tints.append(c)
			if i > 0 and j > 0:
				var a := (j - 1) * (ACROSS + 1) + i - 1
				var b := a + ACROSS + 1
				order.append_array([a, b, a + 1, a + 1, b, b + 1])
	var ways := PackedVector3Array()
	ways.resize(spots.size())
	for t in range(0, order.size(), 3):
		var n := (spots[order[t + 2]] - spots[order[t]]).cross(spots[order[t + 1]] - spots[order[t]])
		for c in 3:
			ways[order[t + c]] += n
	for i in ways.size():
		ways[i] = ways[i].normalized()
	_sock.mesh = Toon.coloured([spots, ways, tints, order])
	for l: Dictionary in _loops:
		l.node.position = _root(l)


## Three strips across, over each other. They part along a slit, from the floor up.
func _draw_tape() -> void:
	const ROWS := 12
	const HALF := DenRoom.HOLE.x + 0.55
	const HIGH := DenRoom.HOLE.y + 0.4
	_tape.visible = tape > 0.0
	if tape <= 0.0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gone := 1.0 - tape
	for s: float in [-1.0, 1.0]:
		for n in ROWS:
			var low := n / float(ROWS)
			# She lays them from the south end, the lowest one first.
			var end := lerpf(-HALF, HALF, clampf(laid - int(low * 3.0), 0.0, 1.0))
			if end <= -HALF:
				continue
			var row := []
			for v: float in [low, (n + 1) / float(ROWS)]:
				var part := 0.45 * maxf(0.0, gone * 1.1 - v)
				row.append(Vector3(TAPE + part * 0.6, v * HIGH, minf(s * part, end)))
				row.append(Vector3(TAPE + 0.02 * sin(v * 9.0), v * HIGH, minf(s * HALF, end)))
			for k: int in [0, 1, 2, 2, 1, 3]:
				# Light on their creases.
				var strip := fposmod(low * 3.0, 1.0)
				st.set_color(Color(0.93, 0.88, 0.72, 0.62 if strip < 0.12 else 0.34 + 0.12 * absf(sin(n * 2.3))))
				st.add_vertex(row[k])
	_tape.mesh = st.commit()
