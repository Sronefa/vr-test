class_name PaperSlide
extends Node3D
## A kitchen roll beside the dollhouse has rolled open over the edge of the worktop. The way
## down from up there: step onto it and you slide to the floor, next to the gap behind the
## skirting board. Close your hands and you slide slowly, and quietly. Nobody climbs it.

## Layout units, like everything here. The bigger you are, the bigger the dollhouse is next to it.
static var X: float:
	get: return minf(-35.6, (Kitchen.house_stands("kitchen").x - 3.1) / Kitchen.K - HALF - 0.4)
const HALF := 1.3
const TOP := 18.0
const EDGE := -18.0
const TRIM := 0.52  # metres: the wooden edge of the worktop, which the paper lies over
const END := -6.8  # where it ends on the floor
static var ROLL: Vector3:
	get: return Vector3(X, TOP, -26.6)
const THICK := 0.05
const SECONDS := 6.0  # from top to bottom at full speed
const FASTEST := 11.0  # metres a second
const HELD := 0.35  # of that with closed hands
const PUSH := 4.0  # metres a second, every second
const RUSTLE := 0.8  # seconds between two sounds

var sliding := false
var _along := 0.0  # metres down the paper
var _speed := 0.0
var _aside := 0.0
var _late := 0.0
var _to_hear := 0.0
var _path := PackedVector3Array()  # y and z of its surface, in metres
var _far := PackedFloat32Array()  # how far down the paper each of those is


func build(k: Kitchen) -> void:
	k.add_child(self)
	var line := _curve()
	for p in line:
		_far.append(0.0 if _path.is_empty() else _far[-1] + _path[-1].distance_to(p * Kitchen.K))
		_path.append(p * Kitchen.K)
	var paper := Toon.room(Toon.Kind.PAPER, Color("fff6e4"), Color("e6dccb"), 1.6)
	var card := Toon.room(Toon.Kind.PAPER, Color("c79a6c"), Color("a97c50"))
	var print_ := Toon.room(Toon.Kind.PAPER, Color("8fc7e8"), Color("6fb0d8"))
	# From under the roll along the worktop, over the edge and down.
	var strip := PackedVector3Array([Vector3(0, TOP + 0.01, ROLL.z), Vector3(0, TOP + 0.01, _edge() - 0.4)])
	strip.append_array(line)
	var sheet := _sheet(strip, HALF, THICK, paper)
	k.deco(sheet, Vector3(X, 0, 0))
	# Only the slope is solid, a little below its top: your toes would catch on it there.
	var slope := _sheet(line.slice(3), HALF, THICK, null)
	slope.position = Vector3(X, 0, 0) * Kitchen.K
	slope.scale *= Kitchen.K
	k.shell(slope)
	slope.free()
	# Two printed lines along it, and where it tears.
	for side: float in [-1.0, 1.0]:
		k.deco(_sheet(_lifted(strip, 0.006), 0.05, THICK, print_), Vector3(X + side * (HALF - 0.28), 0, 0))
	for i in range(3, _path.size() - 1, 5):
		var tear := Toon.box(Vector3(HALF * 2.0, 0.012, 0.03), print_)
		tear.rotation.x = -atan2(line[i + 1].y - line[i - 1].y, line[i + 1].z - line[i - 1].z)
		k.deco(tear, Vector3(X, line[i].y + 0.004, line[i].z))
	# The roll itself, on its side.
	for part: Array in [[1.15, HALF * 2.0, paper], [0.42, HALF * 2.0 + 0.04, card], [0.33, HALF * 2.0 + 0.06, Toon.room(Toon.Kind.PAPER, Color("4a3524"))]]:
		var drum := Toon.cylinder(part[0], part[1], part[2])
		drum.rotation.z = PI / 2.0
		k.deco(drum, ROLL + Vector3(0, 1.15, 0))
	k.block(ROLL * Kitchen.K, Vector3(HALF * 2.0, 2.2, 2.0) * Kitchen.K, null)
	k._keep_off(X - HALF - 0.3, EDGE, HALF * 2.0 + 0.6, END - EDGE + 0.4)


static func _edge() -> float:
	return EDGE + TRIM / Kitchen.K


## Its middle from the edge of the worktop to the floor: steep, then flatter and flatter.
static func _curve() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 29:
		var t := i / 28.0
		out.append(Vector3(0, TOP + 0.01, _edge()).bezier_interpolate(Vector3(0, TOP - 1.5, _edge() + 1.4), Vector3(0, 0.03, EDGE + 5.0), Vector3(0, 0.03, END), t))
	return out


static func _lifted(line: PackedVector3Array, by: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in line.size():
		out.append(line[i] + _up(line, i) * by)
	return out


static func _up(line: PackedVector3Array, i: int) -> Vector3:
	var way := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
	return Vector3(0, way.z, -way.y).normalized()


## A strip whose upper side runs along `line`.
static func _sheet(line: PackedVector3Array, half: float, thick: float, paint: Material) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for i in line.size():
		var low := line[i] - _up(line, i) * thick
		var side := Vector3(half, 0, 0)
		rings.append(PackedVector3Array([line[i] + side, line[i] - side, low - side, low + side]))
	return Toon.loft(rings, paint)


func length() -> float:
	return _far[-1]


## The spot that far down the paper, and the way down there.
func at(far: float) -> Array:
	var i := clampi(_far.bsearch(far) - 1, 0, _far.size() - 2)
	var part := clampf((far - _far[i]) / (_far[i + 1] - _far[i]), 0.0, 1.0)
	return [_path[i].lerp(_path[i + 1], part), (_path[i + 1] - _path[i]).normalized()]


## Over the edge and above the paper.
func _on_it(p: Vector3) -> bool:
	var u := p / Kitchen.K
	# Also between the cupboard and the paper, once you have dropped off the worktop.
	var out := _edge() + 0.02 if u.y > TOP - 0.03 else EDGE
	return absf(u.x - X) < HALF and u.z > out and u.z < _edge() + 3.0 and u.y > TOP - 5.0 and u.y < TOP + 1.0


func let_go(player: Player = null) -> void:
	sliding = false
	if player != null:
		player.sliding = false
		player.fx.set_layer("slide", 0.0)


func tick(dt: float, player: Player, sfx: Sfx) -> void:
	if not player.active or player.held or player.is_pinned or player.riding or player.glued or player.limp:
		if sliding:
			let_go(player)
		return
	if not player.sliding:
		sliding = false  # put somewhere else on the way
	var p := player.global_position
	if not sliding:
		if player.climbing() or not _on_it(p):
			return
		_start(p, player)
	var brake := 0
	for h in player.hands:
		brake += int(h.gripping and h.item == null and player.health.can_grip(h.index))
	var most := minf(length() / SECONDS, FASTEST) * (HELD if brake > 0 else 1.0)
	_speed = move_toward(_speed, most, dt * PUSH * (3.0 if _speed > most else 1.0))
	_along += _speed * dt
	_late = move_toward(_late, 0.0, dt * 3.0)
	var here := at(minf(_along, length()))
	var spot: Vector3 = here[0] + Vector3(_aside, _late, 0)
	player.velocity = here[1] * _speed
	player.global_position = spot + Vector3(0, 0.02, 0)
	player.fx.set_layer("slide", 0.4 * clampf(_speed / 5.0, 0.0, 1.0))
	_to_hear -= dt
	if _to_hear <= 0.0:
		_to_hear = RUSTLE
		sfx.play("cloth", spot, -12.0 if brake > 0 else -4.0, 1.5)
		player.sound("paper, slowly" if brake > 0 else "paper", spot, 0.06 if brake > 0 else 0.3)
		for h in player.hands:
			h.buzz(0.15 if brake > 0 else 0.3, 0.15)
	if _along >= length():
		_land(player)


func _start(p: Vector3, player: Player) -> void:
	sliding = true
	player.sliding = true
	player.rest.leave()
	_aside = clampf(p.x, (X - HALF) * Kitchen.K + 0.4, (X + HALF) * Kitchen.K - 0.4) if HALF * Kitchen.K > 0.4 else X * Kitchen.K
	# Where on the paper that is, going by how far out you are.
	_along = 0.0
	for i in _path.size():
		if _path[i].z <= p.z:
			_along = _far[i]
	_late = clampf(p.y - (at(_along)[0] as Vector3).y, 0.0, 1.0)
	_speed = 1.5
	_to_hear = 0.0


func _land(player: Player) -> void:
	let_go(player)
	player.velocity = Vector3(0, 0, minf(_speed, 2.0))
