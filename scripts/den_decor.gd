class_name DenDecor
extends Node3D
## Making a home of the mouse hole: cleaning it, putting furniture wherever you like, hanging
## things on the walls, painting, drawing with glow sticks, strips of light, and one switch
## for all of it. Its origin is that of Den, and everything here is in metres from there.

const SWITCH := Vector3(2.35, 1.3, 2.52)  # by the way out, on your left as you leave
const KNOB := Vector3(2.35, 1.02, 2.52)
const NEAR := 0.6  # metres from a wall at which something you let go of hangs there
const UPRIGHT := deg_to_rad(9.0)
const WET := 101  # uses of a cotton pad full of water. 1 is dry
const DRIES := 7.0  # uses for each metre of wiping
const PAINT := 3.2  # metres of brushing until a surface has its new colour
const STEP := 0.035  # metres between two points of a line
const INK := 5000  # points that all your drawings can have
const STRIP := 14.0  # metres of light strip that shine at once: the battery has its limits
const HALO := [0.0, 0.12, 0.3, 0.62]  # metres from a strip, darker at each
const DRAIN := {"strip": 0.4, "nest_sign": 0.2, "nest_fairy": 0.1, "nest_speaker": 0.3, "photo": 3.0}  # a second
const MOST := 24  # pictures on the walls
## What the strips can shine in. Two colours share the room between them.
const LIGHTS := [["ff3fa4", "4fd8ff"], ["ff3fa4"], ["8f5bff"], ["4fd8ff"], ["5cff8a"], ["ffd23f"], ["ff4a3c"], ["ffe2c0"], ["rainbow"]]
const CALM := 0.9  # points of mind a second in the cosiest of all nests, while you rest
const NIGHT := [0.0, 24.0, 40.0]  # points of mind that a night on tissue, near a bed and in a cosy nest is worth more
const STAGES := [[0.3, "It is starting to look like a home."], [0.6, "You could have friends over.\nIf they were small enough."], [0.92, "Look at this place.\nThe best room in the house, and she doesn't know."]]
## What lies about in the house and makes good furniture. Layout units.
const FOUND := [["nest_matchbox", Vector3(4.6, 0, 7.0), 0.5], ["nest_cap", Vector3(-27.0, 0, 12.6), 0.0], ["nest_cap", Vector3(-21.0, 0, -4.4), 0.0],
	["nest_spool", Vector3(-37.4, 0, 61.4), 0.0], ["nest_lid", Vector3(-17.0, 0, 21.4), 0.0], ["nest_mint", Vector3(-14.6, 0, -16.6), 0.4], ["nest_button", Vector3(22.4, 0, 84.4), 0.0], ["nest_ruler", Vector3(-10.4, 0, 43.4), 0.9],
	["nest_earbud", Vector3(81.4, 0, 86.4), 0.4], ["nest_cloth", Vector3(66.4, 0, 82.6), 0.0], ["nest_cotton", Vector3(-24.6, 0, -18.2), 0.0], ["nest_cotton", Vector3(-39.8, 0, 58.8), 0.0]]
const AT_HOME := [["nest_rug", Vector3(-3.6, 0.03, 0.1), 0.0], ["nest_broom", Vector3(0.9, 0.2, -2.1), 0.4]]

var den: Den
var game: Node3D
var dirt := DenDirt.new()
var neon := true  # the big switch
var tint := 0  # one of LIGHTS
var words := "HOME"  # on every sign
var loud := true  # the speaker
var paint := {}  # by surface: tint, next and how much of that is on
var lines := []  # drawn with glow sticks: color, way out of the wall and the points
var strips := []  # of light: PackedVector3Array
var links := []  # red string from one picture to another
var photo := DenPhoto.new()
var _p: Player
var _look := 0.0
var _rests := {}
var _held := {}  # what your hands had a moment ago
var _tips := {}  # where the end of each tool was
var _drawing := [null, null]  # the line of each hand
var _pulling := [null, null]  # the strip of each hand
var _down := [false, false]  # triggers
var _from: Item  # the picture a string starts at
var _cosy := 0.0
var _stage := 0
var _told := {}
var _worn := 0.0
var _swept := 0.0
var _show_lines := MeshInstance3D.new()
var _show_fresh := MeshInstance3D.new()
var _show_strips := MeshInstance3D.new()
var _show_halo := MeshInstance3D.new()  # around the strips, on the wall
var _show_links := MeshInstance3D.new()
var _lever: MeshInstance3D
var _dial: MeshInstance3D
var _puff := CPUParticles3D.new()
var _before := {}  # what the switch turned off
var _beat := AudioStreamPlayer3D.new()
var _was_down := [false, false]
var _lamps := []  # signs, fairy lights and speakers, wherever they are
var _uses := 0.0  # of current, in a second


func setup(d: Den) -> void:
	den = d
	game = d.game
	_p = game.player
	add_child(dirt)
	_build()
	photo.decor = self
	add_child(photo)
	photo.setup(d)
	Toon.by_lamp(self)


func reset() -> void:
	dirt.reset()
	neon = true
	tint = 0
	words = "HOME"
	loud = true
	paint = {}
	lines.clear()
	strips.clear()
	links.clear()
	_rests.clear()
	_held.clear()
	_told.clear()
	_before.clear()
	_drawing = [null, null]
	_pulling = [null, null]
	_from = null
	_cosy = 0.0
	_stage = 0
	photo.reset()
	_lay_out()
	_redraw()


## Whatever there is to find, once for each run.
func _lay_out() -> void:
	for f: Array in FOUND:
		var i: Item = game._add_item(f[0], f[1] * Kitchen.K + Vector3(0, 0.4, 0))
		i.rotation.y = f[2]
	for f: Array in AT_HOME:
		var i: Item = game._add_item(f[0], to_global(f[1]))
		i.rotation.y = f[2]


func to_dict() -> Dictionary:
	return {"dirt": dirt.to_list(), "neon": neon, "tint": tint, "words": words, "loud": loud, "paint": paint, "lines": lines, "strips": strips,
		"links": links, "told": _told, "stage": _stage, "before": _before}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		_lay_out()  # saved before there was any of this
		return
	dirt.from_list(d.get("dirt", []))
	neon = d.get("neon", true)
	tint = d.get("tint", 0)
	words = d.get("words", "HOME")
	loud = d.get("loud", true)
	paint = d.get("paint", {})
	lines = d.get("lines", [])
	strips = d.get("strips", [])
	links = d.get("links", [])
	_told = d.get("told", {})
	_stage = d.get("stage", 0)
	_before = d.get("before", {})
	for i: Item in _all():
		if i.kind in DenThings.HANGS and Kitchen.in_hole(i.global_position, 0.0):
			_hang(i, true)
	_redraw()
	_look_around(0.0)


## A thing from your save is back: show what its number of uses says.
func restored(i: Item) -> void:
	match i.kind:
		"nest_cotton": _show_wet(i)
		"cam_body", "pho_body": DenPhoto.show_parts(i)


func _redraw() -> void:
	_show_lines.mesh = _ribbons(lines)
	_show_fresh.mesh = null
	_draw_strips()
	_draw_links()
	_paint_room()
	_lights()


# --- What is where --------------------------------------------------------

func _all() -> Array:
	return get_tree().get_nodes_in_group("items").filter(func(i: Item) -> bool:
		return DenThings.has(i.kind) and not i.is_queued_for_deletion())


## In here, set down and at rest.
func standing(kind: String) -> Array:
	return _all().filter(func(i: Item) -> bool: return i.kind == kind and i.freeze and i.holder == null and Kitchen.in_hole(i.global_position, 0.0))


static func hung(i: Item) -> bool:
	return i.has_meta("hung")


## The surface nearest to a place: where on it, which way it faces, and its name. It may be a
## little behind the wall, because nothing stops your real hand.
func contact(p: Vector3, reach: float, walls_only := false) -> Dictionary:
	if p.x < DenRoom.WEST - 0.5 or p.x > DenRoom.EAST + 0.5 or absf(p.z) > DenRoom.SIDE + 0.5 or p.y < -0.5 or p.y > DenRoom.TALL + 0.5:
		return {}
	var best := {}
	var near := INF
	for s: Array in [[Vector3.BACK, DenRoom.SIDE, "walls"], [Vector3.FORWARD, DenRoom.SIDE, "walls"], [Vector3.RIGHT, -DenRoom.WEST, "walls"], [Vector3.LEFT, DenRoom.EAST, "walls"],
			[Vector3.UP, 0.0, "floor"], [Vector3.DOWN, DenRoom.TALL, "ceiling"]]:
		if walls_only and s[2] == "floor":
			continue
		var n: Vector3 = s[0]
		var gap: float = p.dot(n) + s[1]
		if gap > reach or gap < -0.45 or absf(gap) >= near:
			continue
		var on := p - n * gap
		on = on.clamp(Vector3(DenRoom.WEST, 0, -DenRoom.SIDE), Vector3(DenRoom.EAST, DenRoom.TALL, DenRoom.SIDE))
		if n == Vector3.LEFT and absf(on.z) < DenRoom.HOLE.x and on.y < DenRoom.HOLE.y:
			continue
		near = absf(gap)
		best = {at = on, n = n, name = s[2]}
	return best


## How far something `wide` metres broad has to stay off a wall, to clear the beams.
static func _clears(at: Vector3, n: Vector3, wide: float) -> float:
	if absf(n.z) < 0.5 and n.y > -0.5:
		return 0.0
	for x: float in DenRoom.STUDS:
		if absf(at.x - x) < wide / 2.0 + 0.09:
			return DenRoom.STUD if absf(n.z) > 0.5 else 0.16
	return 0.0


## How much of a home it is, from 0 to 1.
func cosy() -> float:
	return _cosy


func _look_around(dt: float) -> void:
	var points := 0.0
	var count := {}
	var pictures := 0
	var bed := false
	var things := _all()
	_lamps = things.filter(func(i: Item) -> bool: return i.kind in ["nest_sign", "nest_fairy", "nest_speaker"])
	for i: Item in things:
		if i.holder != null or i.stowed or not Kitchen.in_hole(i.global_position, 0.0):
			_rests.erase(i)
			i.collision_layer = Layers.ITEM
			continue
		if not i.freeze:
			# By where it is, because a heavy thing on an edge claims a speed that it hasn't.
			var last: Array = _rests.get(i, [Vector3.INF, 0.0])
			_rests[i] = [i.global_position, last[1] + dt if i.global_position.distance_to(last[0]) < 0.03 else 0.0]
			if _rests[i][1] > 0.4 and not i.kind in DenThings.HANGS and not i.kind in DenThings.TOOLS:
				_settle(i)
			continue
		if i.kind in DenThings.SOLID and i.collision_layer == Layers.ITEM and _clear_of_you(i):
			i.collision_layer = Layers.ITEM | Layers.WORLD
		bed = bed or i.kind == "nest_bed"
		if i.kind in DenThings.PICTURES:
			pictures += 1
		_count(i.kind, count)
	for kind: String in Item.DEN:
		if den._here.has(kind):
			_count(kind, count)
	for kind: String in count:
		points += DenThings.COSY.get(kind, 0.0) * (1.0 if count[kind] == 1 else 1.5)
	points += minf(pictures, 8) * 0.35 + minf(_strip_length() / 6.0, 1.0) * 3.0 + minf(lines.size() / 6.0, 1.0) + paint.size() * 0.7
	_cosy = clampf(0.35 * dirt.clean() + 0.65 * minf(1.0, points / 24.0), 0.0, 1.0)
	_add_up()
	_make_bed(bed)
	_prune_links()
	if _stage < STAGES.size() and _cosy >= STAGES[_stage][0] and game.at_home():
		game.hint(STAGES[_stage][1], 6.0)
		_stage += 1


static func _count(kind: String, into: Dictionary) -> void:
	into[kind] = into.get(kind, 0) + 1


## Something solid must not come to life around your legs.
func _clear_of_you(i: Item) -> bool:
	var at := i.to_local(_p.global_position)
	return absf(at.x) > i._size.x / 2.0 + 0.3 or absf(at.z) > i._size.z / 2.0 + 0.3


## The tissue on the floor is for as long as you have nothing better.
func _make_bed(better: bool) -> void:
	var old: StaticBody3D = game.kitchen.home_bed
	if old.visible == not better:
		return
	old.visible = not better
	old.collision_layer = 0 if better else Layers.WORLD
	if better:
		# What stood on it stands on the floor now.
		for i: Item in get_tree().get_nodes_in_group("items"):
			var at := to_local(i.global_position) - DenRoom.BED
			if i.freeze and i.holder == null and not hung(i) and i != den.cell and absf(at.x) < 1.1 + i._size.x / 2.0 and absf(at.z) < 0.65 + i._size.z / 2.0 and absf(at.y - i._size.y / 2.0) < 0.2:
				i.freeze = false


## It stays where you put it down, upright. Some things unfold first.
func _settle(i: Item) -> void:
	_rests.erase(i)
	if DenThings.BECOMES.has(i.kind):
		_unfold(i)
		return
	i.freeze = true
	i.global_basis = Basis(Vector3.UP, i.global_basis.get_euler().y)
	if i.kind in DenThings.SOLID or i.kind in DenThings.FLAT:
		game.sfx.play("thud", i.global_position, -16.0, 1.6)
	_tell(i.kind)


func _unfold(i: Item) -> void:
	var into: String = DenThings.BECOMES[i.kind]
	var size := DenThings.size(into, i.look)
	var at := i.global_position
	at.y += (size.y - i._size.y) / 2.0 + 0.02
	var way := i.global_basis.get_euler().y
	i.queue_free()
	var out: Item = game._add_item(into, at, i.look)
	out.rotation.y = way
	game.sfx.play("plug", at, 0.0, 0.9)
	_dust(to_local(at), 6)
	_tell(into)


func _tell(kind: String) -> void:
	if DenThings.TOLD.has(kind) and not _told.has(kind):
		_told[kind] = true
		game.hint(DenThings.TOLD[kind], 5.0)


func _tell_once(what: String, text: String) -> void:
	if not _told.has(what):
		_told[what] = true
		game.hint(text, 5.0)


## Flat against the wall next to it, straight if you held it nearly straight.
func _hang(i: Item, as_it_is := false) -> bool:
	var s := i._size
	var hit := contact(to_local(i.global_position), NEAR + s.z / 2.0, true)
	if hit.is_empty() or hit.name == "ceiling" and i.kind in ["nest_shelf", "nest_curtain"]:
		return false
	var n: Vector3 = hit.n
	var up := i.global_basis.y - n * i.global_basis.y.dot(n)
	var straight := Vector3.UP if n.y == 0.0 else Vector3.RIGHT
	if up.length() < 0.2:
		up = straight
	up = up.normalized()
	var side := straight.cross(n)
	for way: Vector3 in [straight, side, -straight, -side]:
		if up.angle_to(way) < UPRIGHT or i.kind == "nest_shelf":
			up = way
			break
	var wide := absf(up.dot(straight)) * s.x + absf(up.dot(side)) * s.y
	var off := _clears(hit.at, n, wide) + s.z / 2.0 + 0.004
	if i.kind in DenThings.PICTURES:
		off = _clears(hit.at, n, wide) + 0.008 + 0.004 * _under(i, hit.at, n)
	if not as_it_is:
		i.global_transform = Transform3D(Basis(up.cross(-n), up, -n), to_global(hit.at + n * off))
	i.freeze = true
	i.linear_velocity = Vector3.ZERO
	i.set_meta("hung", n)
	photo.pin(i, true)
	return true


## Pictures that this one lies over.
func _under(i: Item, at: Vector3, n: Vector3) -> int:
	var count := 0
	for other: Item in _all():
		if other != i and hung(other) and other.kind in DenThings.PICTURES and other.get_meta("hung") == n and to_local(other.global_position).distance_to(at) < (i._size + other._size).length() / 2.0:
			count += 1
	return mini(count, 6)


func pictures() -> Array:
	return _all().filter(func(i: Item) -> bool: return hung(i) and i.kind in DenThings.PICTURES)


# --- Your hands -----------------------------------------------------------

func tick(dt: float, near: bool) -> void:
	_watch_hands(dt)
	photo.tick(dt, near)
	if not near:
		_beat.stop()
		return
	_look -= dt
	if _look <= 0.0:
		_look = 0.2
		_look_around(0.2)
	_switches()
	_music(dt)
	_lights()
	if game.at_home() and (_p.rest.on or _p.still_time > 1.0):
		den.calm(CALM * _cosy * _cosy * dt)


## Pulls the trigger, for the first time since it was let go.
func pulls(h: Hand) -> bool:
	return _down[h.index] and not _was_down[h.index]


func _watch_hands(dt: float) -> void:
	var now := {}
	for h in _p.hands:
		_was_down[h.index] = _down[h.index]
		_down[h.index] = h.trigger() > 0.55 or _p.flat and Input.is_key_pressed(KEY_F)
		if h.item != null and is_instance_valid(h.item) and not h.item.stowed:
			now[h.item] = true
	for i: Variant in _held.keys():
		if is_instance_valid(i) and not now.has(i) and not i.is_queued_for_deletion() and i.holder == null and not i.stowed:
			_put_down(i)
	for i: Item in now:
		if not _held.has(i):
			_picked_up(i)
	_held = now
	for h in _p.hands:
		_use(h, dt)


func _put_down(i: Item) -> void:
	if i.kind not in DenThings.HANGS or not Kitchen.in_hole(i.global_position, 1.0):
		return
	if i.kind in DenThings.PICTURES and pictures().size() >= MOST:
		game.hint("The walls are full.\nTake another one down first.", 4.0)
		return
	if _hang(i):
		game.sfx.play("tape" if i.kind in DenThings.PICTURES else "plug", i.global_position, -4.0)
		if i.kind in DenThings.PICTURES:
			_tell_once("hung", "It stays wherever you hold it to a wall.\nWith thread in your hand, pull the trigger at two pictures\nto connect them.")


func _picked_up(i: Item) -> void:
	i.collision_layer = Layers.ITEM
	if hung(i):
		i.remove_meta("hung")
		photo.pin(i, false)
	_loosen(i)
	match i.kind:
		"nest_broom": _tell_once("broom", "A broom: a match and an old toothbrush.\nSweep with it, and pull down the cobwebs.")
		"nest_cotton": _tell_once("cotton", "A clean cotton pad. Hold it to a bead of water,\nthen wipe the stains at home with it.")
		"nest_glow": _tell_once("glow", "Draw on a wall with it.\nThe trigger changes the colour, wet cotton wipes it off.")
		"nest_polish": _tell_once("polish", "Brush a wall, the floor or the ceiling with it.\nThe trigger changes the colour.")
		"nest_leds": _tell_once("leds", "Hold it to a wall, squeeze the trigger,\npull a strip as long as you like and let go.")


## What stood on this falls down to whatever is below it now.
func _loosen(from: Item) -> void:
	var top := from._size.y / 2.0
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i == from or not i.freeze or i.holder != null or hung(i) or i.is_queued_for_deletion() or i == den.cell:
			continue
		var at := from.to_local(i.global_position - Vector3(0, i._size.y / 2.0, 0))
		if absf(at.y - top) < 0.12 and absf(at.x) < (from._size.x + i._size.x) / 2.0 and absf(at.z) < (from._size.z + i._size.z) / 2.0:
			i.freeze = false
			den._rests.erase(i.kind)


## How far the end of a tool has moved since the last moment.
func _moved(h: Hand, tip: Vector3, dt: float) -> float:
	var last: Vector3 = _tips.get(h.index, tip)
	_tips[h.index] = tip
	if _p.flat and Input.is_key_pressed(KEY_E):
		return 1.6 * dt
	return minf(tip.distance_to(last), 4.0 * dt)


func _use(h: Hand, dt: float) -> void:
	var kind := h.item.kind if h.item != null else ""
	var home := Kitchen.in_hole(h.global_position, 1.0)
	if kind != "nest_glow" or not home:
		_end_line(h)
	if kind != "nest_leds" or not home:
		_pulling[h.index] = null
	if kind == "thread" and home and pulls(h):
		_tie(h)
	if kind == "nest_cotton":
		_soak(h)
	if not home:
		_tips.erase(h.index)
		return
	if kind == "":
		if h.gripping and h.climbing == null:
			_tear(h, _moved(h, to_local(h.global_position), dt))
		else:
			_tips.erase(h.index)
		return
	if kind not in DenThings.TOOLS or not DenThings.TIP.has(kind):
		_tips.erase(h.index)
		return
	var tip := to_local(DenThings.tip(kind, h))
	var moved := _moved(h, tip, dt)
	match kind:
		"nest_broom": _sweep(h, tip, moved)
		"nest_cotton": _wipe(h, tip, moved)
		"nest_glow":
			_change_colour(h, "LampStick")
			_draw_line(h, tip)
		"nest_polish":
			_change_colour(h, "LampBrush")
			_brush(h, tip, moved)
		"nest_leds": _pull_strip(h, tip)


# --- Cleaning -------------------------------------------------------------

func _tear(h: Hand, moved: float) -> void:
	if moved <= 0.0:
		return
	var at := to_local(h.global_position)
	var gone := dirt.work(DenDirt.TEAR, at, 0.12, moved) + dirt.work(DenDirt.WEB, at, 0.0, moved)
	_cleaned(gone, h, "rustle")


func _sweep(h: Hand, tip: Vector3, moved: float) -> void:
	var gone := dirt.work(DenDirt.WEB, tip, 0.1, moved)
	if tip.y < 0.4:
		gone += dirt.work(DenDirt.SWEEP, Vector3(tip.x, 0.05, tip.z), 0.2, moved)
		_swept += moved
		if _swept > 0.45:
			_swept = 0.0
			game.sfx.play("sweep", to_global(tip), -6.0, randf_range(0.9, 1.15))
			h.buzz(0.2, 0.05)
	_cleaned(gone, h, "")


func _wipe(h: Hand, tip: Vector3, moved: float) -> void:
	var stain := dirt.nearest(DenDirt.WIPE, tip, 0.12)
	var ink := _line_at(tip, 0.14)
	var foul: bool = game.nest.stains(tip)
	if stain.is_empty() and ink < 0 and not foul:
		return
	if h.item.uses <= 1:
		if moved > 0.004:
			_tell_dry()
		return
	if moved <= 0.0:
		return
	_worn += moved * DRIES
	h.item.uses = maxi(1, h.item.uses - int(_worn))
	_worn = fmod(_worn, 1.0)
	_swept += moved
	if _swept > 0.4:
		_swept = 0.0
		game.sfx.play("wipe", to_global(tip), -10.0, randf_range(0.9, 1.2))
		h.buzz(0.15, 0.05)
	if foul:
		game.nest.scrubbed(moved / 9.0)
	if ink >= 0:
		_rub_out(tip, 0.14)
	_cleaned(dirt.work(DenDirt.WIPE, tip, 0.12, moved), h, "")
	if h.item.uses <= 1:
		_show_wet(h.item)
		game.hint("It is dry again.", 2.0)


func _tell_dry() -> void:
	den._say_once("Dry cotton only smears it.\nHold it to a bead of water.")


## At any water there is: a bead that lies there or that the other hand holds, or a puddle.
func _soak(h: Hand) -> void:
	if h.item.uses >= WET:
		return
	var at := h.item.global_position
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.kind == "water" and not i.stowed and not i.is_queued_for_deletion() and i.global_position.distance_to(at) < 0.42:
			if i.holder != null:
				i.release(Vector3.ZERO)
			i.queue_free()
			_wetted(h)
			return
	if _p.in_water and at.y - _p.global_position.y < 0.45:
		_wetted(h)


func _wetted(h: Hand) -> void:
	h.item.uses = WET
	_show_wet(h.item)
	h.buzz(0.4, 0.1)
	game.sfx.play("drip", h.global_position, 0.0)
	game.hint("Soaked. Now wipe with it.", 2.5)


static func _show_wet(i: Item) -> void:
	(i._visual.get_child(0).get_node("PartWet") as Node3D).visible = i.uses > 1


func _cleaned(gone: Array, h: Hand, sound: String) -> void:
	for piece: Dictionary in gone:
		_dust(piece.at, 8)
		h.buzz(0.5, 0.06)
		game.sfx.play(sound if sound != "" else "sweep", to_global(piece.at), -4.0, 1.3)
		_paint_room()
	if gone.is_empty():
		return
	game.nest.scrubbed(gone.size() * 0.02)
	var share := dirt.clean()
	if share >= 1.0:
		_tell_once("clean", "Spotless. You can see the floor.\nNow make something of it.")
	elif share >= 0.5:
		_tell_once("half clean", "Half of it is clean.\nIt already smells better in here.")


func _dust(at: Vector3, _many: int) -> void:
	_puff.position = at + Vector3(0, 0.05, 0)
	_puff.restart()


# --- Colour ---------------------------------------------------------------

func _change_colour(h: Hand, part: String) -> void:
	if not pulls(h):
		return
	_end_line(h)
	h.item.look = posmod(h.item.look, DenThings.COLORS.size()) + 1
	show_colour(h.item, part)
	h.buzz(0.4, 0.03)
	game.sfx.play("joint", h.global_position, -6.0, 1.8)


static func show_colour(i: Item, part: String) -> void:
	((i._visual.get_child(0).get_node(part) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = DenThings.color(i.look)


func _brush(h: Hand, tip: Vector3, moved: float) -> void:
	var hit := contact(tip, 0.14)
	if hit.is_empty() or moved <= 0.0:
		return
	var is_: Dictionary = paint.get(hit.name, {"tint": "", "next": "", "part": 0.0})
	var to := DenThings.color(h.item.look).to_html(false)
	if is_.tint == to and is_.next == "":
		return
	if is_.next != to:
		if is_.next != "" and is_.part > 0.0:
			is_.tint = _colour_of(hit.name).to_html(false)
		is_.next = to
		is_.part = 0.0
	is_.part += moved / PAINT
	if is_.part >= 1.0:
		is_ = {"tint": to, "next": "", "part": 0.0}
		game.sfx.play("sweep", to_global(tip), 0.0, 0.7)
		_tell_once("painted", "One stroke, and the whole thing is done.\nNail polish covers everything.")
	paint[hit.name] = is_
	_swept += moved
	if _swept > 0.3:
		_swept = 0.0
		h.buzz(0.15, 0.05)
		game.sfx.play("sweep", to_global(tip), -12.0, 0.8)
	_paint_room()


## The colour of a surface as it is now: grime, what is under it, and your paint.
func _colour_of(name_: String) -> Color:
	var n: int = {"floor": 0, "walls": 1, "ceiling": 2}[name_]
	var old: Color = [DenRoom.BOARDS, DenRoom.WALLS, DenRoom.CEILING][n]
	var bare := old.lerp([Color("d8a878"), Color("e2c4a4"), Color("e8d2b8")][n], dirt.clean())
	var is_: Dictionary = paint.get(name_, {})
	if is_.is_empty():
		return bare
	var under := bare if is_.tint == "" else _dulled(Color(is_.tint))
	return under if is_.next == "" else under.lerp(_dulled(Color(is_.next)), is_.part)


## Paint on old plaster is not as loud as in the bottle.
static func _dulled(c: Color) -> Color:
	return c.lerp(Color("8a7a80"), 0.25)


func _paint_room() -> void:
	var names := ["floor", "walls", "ceiling"]
	for n in 3:
		var c := _colour_of(names[n])
		Toon.tell(game.kitchen.home_paint[n], "color", c)
		if n == 0:
			Toon.tell(game.kitchen.home_paint[n], "second", c.darkened(0.28))


# --- Glow sticks ----------------------------------------------------------

func _draw_line(h: Hand, tip: Vector3) -> void:
	var hit := contact(tip, 0.07)
	var line: Variant = _drawing[h.index]
	if hit.is_empty():
		_end_line(h)
		return
	var at: Vector3 = hit.at + hit.n * (_clears(hit.at, hit.n, 0.0) + 0.009)
	if line != null and (line.n != hit.n or (line.points[-1] as Vector3).distance_to(at) > 0.5):
		_end_line(h)
		line = null
	if line == null:
		_drawing[h.index] = {"color": DenThings.color(h.item.look).to_html(false), "n": hit.n, "points": PackedVector3Array([at])}
		return
	if (line.points[-1] as Vector3).distance_to(at) < STEP:
		return
	line.points.append(at)
	h.buzz(0.1, 0.03)
	if line.points.size() % 6 == 0:
		game.sfx.play("sweep", to_global(at), -20.0, 1.7)
	_show_fresh.mesh = _ribbons(_drawing.filter(func(l: Variant) -> bool: return l != null))


func _end_line(h: Hand) -> void:
	var line: Variant = _drawing[h.index]
	if line == null:
		return
	_drawing[h.index] = null
	if line.points.size() > 1:
		lines.append(line)
		var points := 0
		for l: Dictionary in lines:
			points += l.points.size()
		while points > INK:
			points -= lines.pop_front().points.size()
		_show_lines.mesh = _ribbons(lines)
	_show_fresh.mesh = _ribbons(_drawing.filter(func(l: Variant) -> bool: return l != null))


## Which line passes here, or -1.
func _line_at(at: Vector3, reach: float) -> int:
	for i in lines.size():
		for p: Vector3 in lines[i].points:
			if p.distance_squared_to(at) < reach * reach:
				return i
	return -1


## What is left of a line on both sides of the cotton stays.
func _rub_out(at: Vector3, reach: float) -> void:
	var out := []
	for l: Dictionary in lines:
		var piece := PackedVector3Array()
		for p: Vector3 in l.points:
			if p.distance_squared_to(at) >= reach * reach:
				piece.append(p)
				continue
			if piece.size() > 1:
				out.append({"color": l.color, "n": l.n, "points": piece})
			piece = PackedVector3Array()
		if piece.size() > 1:
			out.append({"color": l.color, "n": l.n, "points": piece})
	lines = out
	_show_lines.mesh = _ribbons(lines)


## Flat bands along some points, with a paler core, all in one mesh.
static func _ribbons(from: Array, wide := 0.024) -> ArrayMesh:
	if from.is_empty():
		return null
	var spots := PackedVector3Array()
	var tints := PackedColorArray()
	var order := PackedInt32Array()
	for l: Dictionary in from:
		var points: PackedVector3Array = l.points
		if points.size() < 2:
			continue
		var c := Color(l.color)
		for core in 2:
			var first := spots.size()
			var half := wide if core == 0 else wide * 0.38
			var tone := c if core == 0 else c.lerp(Color.WHITE, 0.72)
			for i in points.size():
				var ahead := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
				var side := ahead.cross(l.n).normalized() * half * (0.5 if i == 0 or i == points.size() - 1 else 1.0)
				spots.append(points[i] + side + l.n * 0.002 * core)
				spots.append(points[i] - side + l.n * 0.002 * core)
				tints.append(tone)
				tints.append(tone)
				if i > 0:
					var a := first + 2 * i
					order.append_array([a - 2, a - 1, a, a, a - 1, a + 1])
	if spots.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_INDEX] = order
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


# --- Strips of light ------------------------------------------------------

func _strip_length() -> float:
	var out := 0.0
	for s: PackedVector3Array in strips:
		out += _length(s)
	return out


static func _length(s: PackedVector3Array) -> float:
	var out := 0.0
	for i in s.size() - 1:
		out += s[i].distance_to(s[i + 1])
	return out


func _pull_strip(h: Hand, tip: Vector3) -> void:
	var hit := contact(tip, 0.2)
	var start: Variant = _pulling[h.index]
	if start == null:
		if hit.is_empty() or not pulls(h):
			return
		var there := _strip_at(tip)
		if there >= 0:
			strips.remove_at(there)
			game.sfx.play("tape", to_global(tip), -2.0, 0.8)
			_draw_strips()
			return
		if _strip_length() >= STRIP - 0.3:
			game.hint("The battery can't feed more than this.\nPull the trigger at a strip to take it off.", 4.0)
			return
		_pulling[h.index] = hit
		h.buzz(0.4, 0.05)
		game.sfx.play("plug", to_global(tip), -6.0, 1.4)
		return
	var way := PackedVector3Array()
	if not hit.is_empty():
		way = _along(start, hit)
		way = _cut(way, STRIP - _strip_length())
	if _down[h.index]:
		_draw_strips(way)
		return
	_pulling[h.index] = null
	if way.size() > 1 and _length(way) > 0.15:
		strips.append(way)
		h.buzz(0.6, 0.08)
		game.sfx.play("tape", to_global(tip), 0.0)
		if not den.powered():
			den._say_once("It will shine once there is current.")
		else:
			_tell_once("strip", "The switch by the way out turns all lights off.\nThe knob below it changes the colour.")
	_draw_strips()


## From one place on the walls to another, around the corner if it has to.
static func _along(a: Dictionary, b: Dictionary) -> PackedVector3Array:
	var from: Vector3 = a.at + a.n * (0.014 + _clears(a.at, a.n, 0.0))
	var to: Vector3 = b.at + b.n * (0.014 + _clears(b.at, b.n, 0.0))
	if a.n == b.n:
		return PackedVector3Array([from, to])
	if absf(a.n.dot(b.n)) > 0.5:
		return PackedVector3Array()
	var corner := (from + to) / 2.0
	for n: Array in [[a.n, from], [b.n, to]]:
		var axis: int = (n[0] as Vector3).abs().max_axis_index()
		corner[axis] = n[1][axis]
	return PackedVector3Array([from, corner, to])


static func _cut(way: PackedVector3Array, most: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in way.size():
		if i > 0:
			var step := way[i].distance_to(way[i - 1])
			if step >= most:
				out.append(way[i - 1].lerp(way[i], maxf(most, 0.0) / maxf(step, 0.001)))
				return out
			most -= step
		out.append(way[i])
	return out


func _strip_at(at: Vector3) -> int:
	for i in strips.size():
		for n in strips[i].size() - 1:
			if Geometry3D.get_closest_point_to_segment(at, strips[i][n], strips[i][n + 1]).distance_to(at) < 0.12:
				return i
	return -1


func _draw_strips(fresh := PackedVector3Array()) -> void:
	var all := strips.duplicate()
	if fresh.size() > 1:
		all.append(fresh)
	if all.is_empty():
		_show_strips.mesh = null
		_show_halo.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in all.size():
		var s: PackedVector3Array = all[i]
		for n in s.size() - 1:
			var ahead := s[n + 1] - s[n]
			if ahead.length() < 0.001:
				continue
			var up := Vector3.UP if absf(ahead.normalized().y) < 0.9 else Vector3.RIGHT
			var frame := Basis.looking_at(ahead, up)
			var pieces := maxi(1, roundi(ahead.length() / 0.5))
			for k in pieces:
				var box := BoxMesh.new()
				box.size = Vector3(0.034, 0.034, ahead.length() / pieces)
				var middle := s[n] + ahead * (k + 0.5) / pieces
				var part := box.get_mesh_arrays()
				var first := 0
				for v in (part[Mesh.ARRAY_INDEX] as PackedInt32Array):
					first += 1
					st.set_color(Color.WHITE if middle.x < _middle() else Color.BLACK)
					st.add_vertex(middle + frame * (part[Mesh.ARRAY_VERTEX][v] as Vector3))
	_show_strips.mesh = st.commit()
	_show_halo.mesh = _halo(all)


## Bright next to the strip and gone half a metre away from it.
func _halo(from: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for s: PackedVector3Array in from:
		for i in s.size() - 1:
			var hit := contact((s[i] + s[i + 1]) / 2.0, 0.4)
			var ahead := s[i + 1] - s[i]
			if hit.is_empty() or ahead.length() < 0.05:
				continue
			any = true
			var n: Vector3 = hit.n
			var side := ahead.cross(n).normalized()
			var foot: Vector3 = hit.at + n * 0.007
			var pieces := maxi(1, roundi(ahead.length() / 0.5))
			for k in pieces:
				var a := s[i] + ahead * k / pieces
				var b := s[i] + ahead * (k + 1.0) / pieces
				var first := Color.WHITE if (a.x + b.x) / 2.0 < _middle() else Color.BLACK
				var ends := [0.0 if i == 0 and k == 0 else 1.0, 0.0 if i == s.size() - 2 and k == pieces - 1 else 1.0]
				for way: float in [-1.0, 1.0]:
					for step in HALO.size() - 1:
						var quad := []
						for c: Array in [[a, step, 0], [b, step, 1], [b, step + 1, 1], [a, step + 1, 0]]:
							var p: Vector3 = c[0] + side * way * HALO[c[1]]
							p += n * (foot - p).dot(n)
							p = p.clamp(Vector3(DenRoom.WEST, 0, -DenRoom.SIDE), Vector3(DenRoom.EAST, DenRoom.TALL, DenRoom.SIDE))
							quad.append([p, (1.0 - float(c[1]) / (HALO.size() - 1)) * ends[c[2]]])
						for v: int in [0, 1, 2, 0, 2, 3]:
							st.set_color(Color(first.r, first.g, first.b, quad[v][1]))
							st.add_vertex(quad[v][0])
	return st.commit() if any else null


## Two colours meet here.
static func _middle() -> float:
	return -3.2


# --- Light ----------------------------------------------------------------

func strip_colours() -> Array:
	var c: Array = LIGHTS[posmod(tint, LIGHTS.size())]
	if c[0] == "rainbow":
		var t := fposmod(game.survived * 0.05, 1.0)
		return [Color.from_hsv(t, 0.75, 1.0), Color.from_hsv(fposmod(t + 0.3, 1.0), 0.75, 1.0)]
	return [Color(c[0]), Color(c[-1])]


func shines() -> bool:
	return neon and den.powered()


## What it all uses in a second.
func draws() -> float:
	return (_uses if neon else 0.0) + photo.draws()


func _add_up() -> void:
	_uses = minf(_strip_length() / 8.0, 1.0) * DRAIN.strip
	for i: Item in _lamps:
		if _stands(i) and (i.kind != "nest_speaker" or loud):
			_uses += DRAIN[i.kind]


## At its place in here, whether on the floor or on a wall.
static func _stands(i: Variant) -> bool:
	return is_instance_valid(i) and not i.is_queued_for_deletion() and i.freeze and i.holder == null and Kitchen.in_hole(i.global_position, 0.0)


## Every lamp gets its colour, and the room gets the light of all of them, gathered into two.
func _lights() -> void:
	var on := shines()
	var weak: float = den._weak
	var flicker := 1.0 if weak <= 0.0 else lerpf(1.0, 0.4 + 0.6 * float(sin(game.survived * 23.0) * sin(game.survived * 7.0) > -0.3), weak)
	var colours := strip_colours()
	var paint_ := _show_strips.material_override as ShaderMaterial
	var glows := []  # place, colour and strength
	for n in 2:
		var c: Color = (colours[n] as Color).lerp(Color.WHITE, 0.3) * flicker if on else Color("4a4656")
		paint_.set_shader_parameter("one" if n == 0 else "two", c)
		var glow := (colours[n] as Color).srgb_to_linear() * 0.55 * flicker if on else Color.BLACK
		(_show_halo.material_override as ShaderMaterial).set_shader_parameter("one" if n == 0 else "two", Vector3(glow.r, glow.g, glow.b))
	for s: PackedVector3Array in strips:
		for i in s.size() - 1:
			var middle := (s[i] + s[i + 1]) / 2.0
			glows.append([middle, colours[0] if middle.x < _middle() else colours[1], s[i].distance_to(s[i + 1]) * 0.16])
	for i: Variant in _lamps:
		if not is_instance_valid(i) or i.is_queued_for_deletion():
			continue
		var model: Node3D = i._visual.get_child(0)
		var home: bool = on and Kitchen.in_hole(i.global_position, 0.0) and i.holder == null
		match i.kind:
			"nest_sign":
				var c: Color = DenThings.color(i.look)
				var face := model.get_node("LampWords") as MeshInstance3D
				(face.material_override as StandardMaterial3D).albedo_color = c.lerp(Color.WHITE, 0.55) * flicker if home else Color("5a5468")
				((model.get_node("LampHalo") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = c * 0.75 * flicker if home else Color.BLACK
				(model.get_node("LampHalo") as MeshInstance3D).visible = home
				if face.get_meta("words", "") != words:
					_write(face)
				if home:
					glows.append([to_local(i.global_position - i.global_basis.z * 0.5), c, 0.5])
			"nest_fairy":
				for n in 2:
					var bright := 0.65 + 0.35 * sin(game.survived * 1.7 + PI * n)
					((model.get_node("LampFairy%d" % n) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color("ffdf9a") * bright * flicker if home else Color("6e6258")
				if home:
					glows.append([to_local(i.global_position - i.global_basis.z * 0.4), Color("ffb860"), 0.35])
			"nest_speaker":
				((model.get_node("Lamp") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = (colours[1] as Color) if home and loud else Color("2a2438")
	_gather(glows if on else [], flicker)
	_lever.rotation.x = -0.5 if neon else 0.5
	(_dial.material_override as StandardMaterial3D).albedo_color = colours[0] if on else Color("4a4458")


## One for the back of the room and one for the front, each where most of its light comes from.
func _gather(glows: Array, flicker: float) -> void:
	for n in 2:
		var at := Vector3.ZERO
		var light := Vector3.ZERO
		var whole := 0.0
		for g: Array in glows:
			if (g[0].x < _middle()) != (n == 0):
				continue
			var c: Color = g[1].srgb_to_linear()
			at += g[0] * g[2]
			light += Vector3(c.r, c.g, c.b) * g[2]
			whole += g[2]
		if whole > 0.0:
			at /= whole
			light *= 2.7 * (1.0 - exp(-whole * 1.1)) / whole * flicker
		HouseLight._tell("glow_a" if n == 0 else "glow_b", light)
		HouseLight._tell("glow_a_at" if n == 0 else "glow_b_at", to_global(at) / Kitchen.K)


func leave() -> void:
	_beat.stop()
	photo.leave()


func _write(face: MeshInstance3D) -> void:
	face.set_meta("words", words)
	var text := TextMesh.new()
	text.text = words if words != "" else " "
	text.font_size = 32
	text.pixel_size = 0.01
	text.depth = 0.02
	text.curve_step = 4.0
	var wide := ThemeDB.fallback_font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x * 0.01
	face.mesh = text
	face.scale = Vector3.ONE * minf(1.45 / maxf(wide, 0.1), 1.05)


func _switches() -> void:
	var h := den._touched(to_global(SWITCH), "all", 0.16)
	if h != null:
		den._click(h)
		_flip()
	h = den._touched(to_global(KNOB), "knob", 0.13)
	if h != null:
		den._click(h)
		tint = posmod(tint + 1, LIGHTS.size())
	for i: Variant in _lamps:
		if not _stands(i) or i.kind != "nest_speaker":
			continue
		h = den._touched(i.to_global(Vector3(0, 0.22, -0.2)), "speaker", 0.2)
		if h != null:
			den._click(h)
			loud = not loud
	for i: Variant in _lamps:
		if not _stands(i) or i.kind != "nest_sign":
			continue
		h = den._touched(i.global_position, "sign%d" % i.get_instance_id(), 0.2)
		if h != null and h.item == null:
			den._click(h)
			i.look = posmod(i.look, DenThings.COLORS.size()) + 1


## All the lights at once, and back to how it was.
func _flip() -> void:
	neon = not neon
	if not neon:
		_before = {"lamp": den.on.lamp, "den_tv": den.on.den_tv}
		den.on.lamp = false
		den.on.den_tv = false
	else:
		den.on.lamp = _before.get("lamp", true)
		den.on.den_tv = _before.get("den_tv", true)
	den._light()
	den._paint_switches()
	if not den.powered():
		den._say_once("No current. It needs a battery." if not is_instance_valid(den.cell) else "The battery is empty.")


func _music(_dt: float) -> void:
	var there := _lamps.filter(func(i: Variant) -> bool: return _stands(i) and i.kind == "nest_speaker")
	if there.is_empty() or not loud or not shines():
		_beat.stop()
		return
	_beat.global_position = there[0].global_position
	if not _beat.playing:
		_beat.stream = game.sfx.sounds.beat
		_beat.play()
	den.calm(0.25 * _dt)


## Heard through the wall, see Den.
func loudness() -> float:
	return 0.12 if _beat.playing else 0.0


# --- Nights ---------------------------------------------------------------

## What the place you sleep in does for you, after an ordinary night.
func slept() -> void:
	var near_bed := standing("nest_bed").any(func(i: Item) -> bool: return i.gap_to(_p.global_position) < 0.7)
	var mind := _p.mind
	mind.level = minf(mind.most, mind.level + (NIGHT[1] if near_bed else NIGHT[0]) + NIGHT[2] * _cosy)
	if near_bed:
		for i in _p.health.hp.size():
			if _p.health.hp[i] > 0.0:
				_p.health.hp[i] = minf(BodyHealth.MAX_HP[i], _p.health.hp[i] + BodyHealth.MAX_HP[i] * 0.15)


# --- Red string -----------------------------------------------------------

func _tie(h: Hand) -> void:
	var best: Item = null
	for i: Item in pictures():
		if i.gap_to(h.global_position) < 0.4 and (best == null or i.gap_to(h.global_position) < best.gap_to(h.global_position)):
			best = i
	if best == null:
		return
	h.buzz(0.5, 0.05)
	game.sfx.play("plug", h.global_position, -8.0, 1.8)
	if not is_instance_valid(_from) or _from == best or not hung(_from):
		_from = best
		game.hint("And where does it lead?", 2.5)
		return
	var link := [_pin_of(_from), _pin_of(best)]
	_from = null
	for l: Array in links:
		if l[0].distance_to(link[0]) < 0.05 and l[1].distance_to(link[1]) < 0.05 or l[0].distance_to(link[1]) < 0.05 and l[1].distance_to(link[0]) < 0.05:
			links.erase(l)
			_draw_links()
			return
	links.append(link)
	_draw_links()


func _pin_of(i: Item) -> Vector3:
	return to_local(i.to_global(Vector3(0, i._size.y / 2.0 - 0.03, -0.02)))


func _prune_links() -> void:
	if links.is_empty():
		return
	var pins := pictures().map(_pin_of)
	var left := links.filter(func(l: Array) -> bool:
		return l.all(func(end: Vector3) -> bool: return pins.any(func(p: Vector3) -> bool: return p.distance_to(end) < 0.08)))
	if left.size() != links.size():
		links = left
		_draw_links()


func _draw_links() -> void:
	if links.is_empty():
		_show_links.mesh = null
		return
	var root := Node3D.new()
	var red := Toon.mat(Color("e0283c"))
	for l: Array in links:
		var line := PackedVector3Array()
		for n in 9:
			var t := n / 8.0
			line.append(l[0].lerp(l[1], t) - Vector3(0, 0.05 * sin(t * PI), 0))
		root.add_child(Toon.cord(line, 0.008, red, 4))
		for end: Vector3 in l:
			var pin := Toon.ball(0.02, red)
			pin.position = end
			root.add_child(pin)
	_show_links.mesh = Toon.coloured(Toon.collect(root).values()[0])
	root.free()


# --- Building -------------------------------------------------------------

func _build() -> void:
	for m: MeshInstance3D in [_show_lines, _show_fresh, _show_halo, _show_strips, _show_links]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 60.0
		add_child(m)
	var ink := DenGear.glow(Color.WHITE)
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_show_lines.material_override = ink
	_show_fresh.material_override = ink
	var strip := ShaderMaterial.new()
	strip.shader = preload("res://shaders/strip.gdshader")
	_show_strips.material_override = strip
	var halo := ShaderMaterial.new()
	halo.shader = preload("res://shaders/strip_halo.gdshader")
	_show_halo.material_override = halo
	_show_links.material_override = Toon.painted(0.0)
	# A light switch made of a tile, a lever and a knob.
	var panel := Node3D.new()
	add_child(panel)
	var plate := Gear.shell(Vector3(0.34, 0.04, 0.62), 0.05, 0.012, Toon.mat(Color("fbf7ff"), 0.008))
	plate.position = Vector3(SWITCH.x, 1.16, 2.58)
	plate.rotation = Gear.FLAT
	panel.add_child(plate)
	var slot := Toon.box(Vector3(0.1, 0.2, 0.02), Toon.mat(Color("2b2838")))
	slot.position = Vector3(SWITCH.x, SWITCH.y, 2.555)
	panel.add_child(slot)
	Toon.paint(panel)
	_lever = Toon.box(Vector3(0.07, 0.07, 0.12), Toon.mat(Color("ff4f86"), 0.006))
	_lever.position = SWITCH
	add_child(_lever)
	_dial = Toon.cylinder(0.06, 0.05, DenGear.glow(Color("4a4458")))
	_dial.position = KNOB
	_dial.rotation = Gear.FLAT
	add_child(_dial)
	_puff.emitting = false
	_puff.one_shot = true
	_puff.explosiveness = 0.9
	_puff.amount = 7
	_puff.lifetime = 0.7
	_puff.direction = Vector3.UP
	_puff.spread = 70.0
	_puff.initial_velocity_min = 0.3
	_puff.initial_velocity_max = 0.8
	_puff.gravity = Vector3(0, -0.6, 0)
	var speck := SphereMesh.new()
	speck.radius = 0.045
	speck.height = 0.08
	speck.radial_segments = 8
	speck.rings = 4
	_puff.mesh = speck
	_puff.material_override = DenGear.glow(Color("a89cae"))
	var smaller := Curve.new()
	smaller.add_point(Vector2(0, 1))
	smaller.add_point(Vector2(1, 0))
	_puff.scale_amount_curve = smaller
	add_child(_puff)
	_beat.bus = Sfx.WALLS[0]
	_beat.unit_size = 1.6
	_beat.max_distance = 16.0
	_beat.volume_db = -9.0
	add_child(_beat)
