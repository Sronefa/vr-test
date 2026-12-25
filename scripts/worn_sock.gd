class_name WornSock
extends Node3D
## One of her worn socks, folded and stuffed into something smaller than it: at your size a
## sock is about 27 metres long, so what you see is the wad on top. It is a sheet of cloth
## that gives way around your body and never leaves its container sideways.
##
## Add it as a child wherever it should lie, on its floor, then call soften() so that the
## cloth knows it. The node may move and turn around its Y axis. It stops nobody: ask
## height_at() how deep somebody stands in it. Nothing has to be freed by hand.

const ROOM_ABOVE := 2.5  # metres over it in which it still feels you

## False: you stand in it, and it is pressed down where you are. True: it lies over you, and
## you are below it.
var over_you := false:
	set(on):
		over_you = on
		paint.set_shader_parameter("inside", on)
var paint := Cloth.paint(Cloth.Mode.SHEET)
var _half: Vector2
var _round: bool
var _high: float
var _dirt: float
var _seed: float
var _cloth: Cloth
var _piece := {}


## Fills a round container, such as a jar. `high` is how high the folds reach, in metres.
## `dirt` goes from 0, worn once, to 1, never washed.
static func in_round(radius: float, high: float, dirt := 0.6, seed_ := 0.0) -> WornSock:
	return WornSock.new(Vector2(radius, radius), true, high, dirt, seed_)


## Lies on a rectangle, x and z, and runs out flat at its edges.
static func in_box(size: Vector2, high: float, dirt := 0.6, seed_ := 0.0) -> WornSock:
	return WornSock.new(size / 2.0, false, high, dirt, seed_)


func _init(half: Vector2, is_round: bool, high: float, dirt: float, seed_: float) -> void:
	_half = half
	_round = is_round
	_high = high
	_dirt = clampf(dirt, 0.0, 1.0)
	_seed = seed_
	paint.set_shader_parameter("steep", true)
	over_you = false
	_weave()


func _exit_tree() -> void:
	if is_instance_valid(_cloth):
		_cloth.pieces.erase(_piece)


## From now on the cloth gives way to the player.
func soften(cloth: Cloth) -> void:
	_cloth = cloth
	cloth.add(paint, AABB())
	_piece = cloth.pieces.back()
	_process(0.0)


func _process(_dt: float) -> void:
	paint.set_shader_parameter("level", global_position.y)
	if not _piece.is_empty():
		var reach := maxf(_half.x, _half.y) if _round else _half.length()
		_piece.box = AABB(global_position - Vector3(reach, 0, reach), Vector3(reach * 2.0, _high + ROOM_ABOVE, reach * 2.0))


## Metres of cloth at a place in the world, while nobody pushes at it. 0 beside it.
func height_at(at: Vector3) -> float:
	var p := to_local(at)
	return _rise(Vector2(p.x, p.z))


func _rise(at: Vector2) -> float:
	var part := at / _half
	var edge := 1.0 - part.length() if _round else 1.0 - maxf(absf(part.x), absf(part.y))
	if edge < -0.001:
		return 0.0
	var turn := at.x * 3.4 + 0.9 * sin(at.y * 1.7 + _seed) + _seed * 2.0
	var fold := pow(0.5 + 0.5 * sin(turn), 1.6)
	var small := 0.5 + 0.5 * sin(at.y * 4.4 + 1.6 * sin(at.x * 2.3 + _seed))
	var high := _high * (0.55 + 0.33 * fold + 0.12 * small)
	# Glass holds it up. On a floor it turns over and runs out.
	return high * (0.92 + 0.08 * smoothstep(0.0, 0.2, edge)) if _round else high * sqrt(clampf(edge * minf(_half.x, _half.y) / 0.3, 0.0, 1.0))


func _dye(at: Vector2) -> Color:
	var part := at / _half
	var c := Smells.KNIT.lerp(Smells.KNIT_STRIPE, smoothstep(0.3, 0.45, part.y))
	c = c.lerp(Smells.GRIME, clampf(0.75 * _dirt + 0.12 * sin(at.x * 3.0 + at.y * 2.0 + _seed), 0.0, 1.0))
	# Where her toes were.
	for i in 3:
		var toe := Vector2((-0.55 + 0.5 * i) * _half.x, (-0.12 - 0.06 * i) * _half.y)
		var size := Vector2(0.36, 0.4 - 0.03 * i)
		c = c.lerp(Color("57493f"), minf(1.0, 1.1 * _dirt) * smoothstep(1.15, 0.7, ((at - toe) / size).length()))
	return c


func _weave() -> void:
	# A stitch and a fold keep their size, however large it is.
	var rows := clampi(ceili(_half.x * 2.0 / 0.06), 20, 56)
	var cols := clampi(ceili(_half.y * 2.0 / 0.06), 20, 56)
	var points := []
	for i in rows + 1:
		var row := []
		for j in cols + 1:
			var part := Vector2(i * 2.0 / rows - 1.0, j * 2.0 / cols - 1.0)
			if _round:
				# A square pressed into a circle.
				part = Vector2(part.x * sqrt(1.0 - part.y * part.y / 2.0), part.y * sqrt(1.0 - part.x * part.x / 2.0))
			var at := part * _half
			row.append(Cloth.knot(Vector3(at.x, _rise(at) + 0.01, at.y), Vector2(at.y * 1.4, at.x), Vector2(0.02, 0), Color(_dye(at), 0.0)))
		points.append(row)
	var st := Cloth.begin()
	Cloth.weave(st, points, true)
	add_child(Cloth.finish(st, paint))
