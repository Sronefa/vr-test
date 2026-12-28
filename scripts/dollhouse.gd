class_name Dollhouse
extends Node3D
## Where she keeps you. A front bedroom that is always yours, a toy kitchen, a bathroom
## without water but with pictures you shouldn't look at, a living room with a television, and a dark attic.
## The middle of the bedroom floor is the origin, and everything is in metres. The house can
## stand in several places, see Kitchen.HOUSE_SPOTS. What she does with it is in housing.gd.

const ROOMS := {  # x and z
	"bedroom": Rect2(-3.2, -2.2, 6.4, 4.4),
	"kitchen": Rect2(-6.7, -2.2, 3.4, 4.4),
	"bathroom": Rect2(3.3, -2.2, 2.8, 4.4),
	"living": Rect2(-3.2, -4.9, 6.4, 2.6),
}
const HIGH := 3.2
const ATTIC := 3.34  # height of its floor
const RIDGE := 6.0
const EAVES := 4.3
const DOOR := Vector2(1.1, 2.15)
## Middle of each doorway, and which way it leads out of the bedroom.
const DOORS := {
	"kitchen": [Vector3(-3.25, 0, -1.35), Vector3.LEFT],
	"bathroom": [Vector3(3.25, 0, -0.9), Vector3.RIGHT],
	"living": [Vector3(0.4, 0, -2.25), Vector3.FORWARD],
}
const BATH_WINDOW := 4.7  # x of its middle
const TUB := Vector3(4.75, 0, 1.35)
const SNACK := Vector3(0.0, 0.75, -4.25)  # on the little table in the living room
const SCENES := preload("res://props/house_pictures.png")
const FILTH := preload("res://props/filth_pictures.png")
const FILTHY := 5  # the pictures from here on are in that one
const THIRD := 1.0 / 3.0
const CHANGING := 4  # this one is not the same when you look at it again
const CHANGES := [Rect2(0.5, THIRD, 0.5, THIRD), Rect2(0, 2.0 * THIRD, 0.5, THIRD), Rect2(0.5, 2.0 * THIRD, 0.5, THIRD)]
## The pictures that eat your mind: middle, the way they face, size, and which part of the image.
## They crowd the bathroom, because the living room is for the television.
const PICTURES := [
	[Vector3(5.0, 2.36, -2.11), Vector3.BACK, Vector2(1.9, 1.27), Rect2(0, 0, 0.5, THIRD)],
	[Vector3(6.03, 1.3, 1.6), Vector3.LEFT, Vector2(0.84, 1.12), Rect2(0.5, 0, 0.25, THIRD)],
	[Vector3(6.03, 2.54, 1.6), Vector3.LEFT, Vector2(0.84, 1.12), Rect2(0.75, 0, 0.25, THIRD)],
	[Vector3(6.03, 2.54, 0.32), Vector3.LEFT, Vector2(1.5, 1.0), Rect2(0, THIRD, 0.5, THIRD)],
	[Vector3(6.03, 1.36, 0.32), Vector3.LEFT, Vector2(1.5, 1.0), Rect2(0.5, THIRD, 0.5, THIRD)],
	[Vector3(3.42, 2.52, 0.3), Vector3.RIGHT, Vector2(1.65, 1.1), Rect2(0, 0, 0.5, 0.5)],
	[Vector3(3.42, 1.6, 1.68), Vector3.RIGHT, Vector2(0.84, 1.12), Rect2(0.5, 0, 0.25, 0.5)],
]
## Pale paper in the living room where they hung first: middle and size.
const HUNG := [
	[Vector3(0.0, 1.75, -4.88), Vector3(2.0, 1.37, 0.012)], [Vector3(-2.05, 1.6, -4.88), Vector3(0.94, 1.22, 0.012)], [Vector3(2.05, 1.6, -4.88), Vector3(0.94, 1.22, 0.012)],
	[Vector3(-3.18, 1.65, -3.6), Vector3(0.012, 1.1, 1.6)], [Vector3(3.18, 1.65, -3.6), Vector3(0.012, 1.1, 1.6)],
]
const COLLECTION := Vector3(-2.3, 1.6, -2.41)  # her nail clippings, on the same wall
const MOULD := Vector3(3.37, 1.35, 0.3)  # on the paper of the bathroom, next to the door
const TV := Vector3(-2.0, 0.0, -2.72)  # it faces the sofa
const SCREEN := Vector2(0.76, 0.57)
const BELL := Vector3(1.76, 0.71, 1.22)  # on the tea table, the button on top of it
const KNOB := Vector3(-2.53, 0.62, -3.0)
const CONSOLE := Vector3(-1.08, 0.1, -2.72)  # on the floor beside it
const COMPUTER := Vector3(-2.93, 0.26, -2.68)  # on its other side
const CONSOLE_HIDDEN := Vector3(2.9, ATTIC + 0.12, 0.85)  # past the hatch, where you can breathe
const PAD_STUCK := Vector3(0.05, 0.02, 0.0)  # from the middle of the mould
const PANS := 4
const BALL := Vector3(-2.75, 0.3, -0.45)
const PILLOW := Vector3(-2.45, 0.64, 1.72)
## What she sneezes on in your bedroom: where, which way that faces, and how large the blob is.
const COATED := [
	[Vector3(-2.4, 0.61, 0.5), Vector3.UP, 0.42], [Vector3(-2.45, 1.0, 2.03), Vector3.FORWARD, 0.24], [Vector3(1.55, 0.655, 1.4), Vector3.UP, 0.27],
	[Vector3(0.2, 0.065, 0.2), Vector3.UP, 0.5], [Vector3(-1.3, 0.05, -1.3), Vector3.UP, 0.36], [Vector3(1.7, 0.05, -0.5), Vector3.UP, 0.4],
	[Vector3(-1.6, 1.5, -2.16), Vector3.BACK, 0.38], [Vector3(1.75, 1.35, -2.16), Vector3.BACK, 0.34], [Vector3(2.6, 0.62, -1.78), Vector3.BACK, 0.2],
	[Vector3(-3.16, 1.4, 0.3), Vector3.RIGHT, 0.34],
]
const COAT_WIDE := 1.7  # the picture of a splat is this much wider than what sticks
const SHELVES := [Vector3(-6.4, 1.05, -1.5), Vector3(-6.4, 1.05, -0.75), Vector3(-6.4, 1.05, 0.0), Vector3(-6.4, 1.05, 0.75), Vector3(-4.7, 0.95, 1.1)]
const TOYS := ["apple", "cheese", "cake", "egg", "apple"]
const CLOSE := 7.0  # metres from its walls, and you see the real house instead of `far`
const PEEL := 5.0  # metres of pulling to get the tape off one door

var taped := {"kitchen": false, "bathroom": false, "living": false}
var peeled: Array[String] = []  # doors you opened yourself since she last looked
var far := DollhouseFar.new()  # what you see of it from across the room
var out_there := StaticBody3D.new()  # what stops you outside while she doesn't keep you
var bars := Node3D.new()  # in the window of the bedroom
## What she can take off, by room, with "roof" on top of the attic. The one over your bedroom
## is the whole attic with all that is in it. Each has a ridge for her fingers.
var lids := {"roof": Node3D.new(), "bedroom": Node3D.new(), "kitchen": Node3D.new(), "bathroom": Node3D.new(), "living": Node3D.new()}
var lifted := {}  # by how much each of these is out of its place
var loft := Loft.new()  # the heap, the honey and the hatch up there
var workshop := Workshop.new()  # the printer and what it is made of
var puddle := Node3D.new()  # what she left in the tub
var bed := Node3D.new()
var sock := Node3D.new()  # what you get instead of it when she is in a mood
var _into: Node3D  # what is being built goes in there
var wings := {"kitchen": Node3D.new(), "bathroom": Node3D.new()}  # the two rooms she can pull out like a drawer
var pulled := ""  # the one that is out now
var pulled_by := Vector3.ZERO
var finger := Node3D.new()  # in through the window, with its tip against a door
var no_bed := false
var pans: Array[Node3D] = []
var screen := ShaderMaterial.new()  # of the television
var knob := Node3D.new()
var bell := Node3D.new()  # rings for her
var console := 0  # one of Console.HIDDEN, FOUND and PLUGGED
var gamepad := 0
var computer := 0
var computer_box: MeshInstance3D
var printed := {"keyboard": 0, "mouse": 0, "smartphone": 0}  # the same three
var console_box: MeshInstance3D
var stuck_pad: MeshInstance3D
var caption := Label3D.new()
var coat: Array[Node3D] = []  # one for each of COATED
var changed := 0  # how often the changing picture has changed
var _glass: MeshInstance3D
var _pointing := ""
var _changing: Array[Node3D] = []
var _part := ""  # what the thing being built belongs to
var _bodies := {}
var _leaves := {}
var _tapes := {}
var _peel := {"kitchen": 0.0, "bathroom": 0.0, "living": 0.0}
var _solid: Array[Array] = []  # middle, size and part of everything you can bump into
var _attic_solid: Array[Array] = []
var _door_bodies := {}


func _ready() -> void:
	for part: Node3D in [bed, sock, finger] + wings.values() + [lids.bedroom, lids.living]:
		add_child(part)
	lids.bedroom.add_child(lids.roof)
	for r: String in wings:
		wings[r].add_child(lids[r])
	_build_shell()
	_build_bedroom()
	_build_sock()
	_build_finger()
	_part = "kitchen"
	_build_kitchen()
	_part = "bathroom"
	_build_bathroom()
	_build_pictures()
	_part = ""
	_build_living()
	_build_mould()
	_build_coat()
	_build_lamps()
	_build_attic()
	_build_doors()
	add_child(bars)
	add_child(puddle)
	puddle.visible = false
	var apart: Array[Node] = []
	apart.append_array(_changing)
	apart.append_array(coat)
	apart.append_array([knob, bell, _glass, console_box, stuck_pad, computer_box])
	apart.append_array([bars, puddle, bed, sock, finger, wings.kitchen, wings.bathroom] + lids.values())
	for d: String in DOORS:
		apart.append_array([_leaves[d], _tapes[d]])
	var unseen: Array[Node] = [knob, bell, console_box, stuck_pad, computer_box, puddle, sock, finger]
	unseen.append_array(coat)
	unseen.append_array(_leaves.values() + _tapes.values())
	far.take(self, unseen)
	far.done()
	Toon.fuse(self, apart)
	Toon.fuse(knob)
	Toon.fuse(bell)
	Toon.fuse(console_box)
	Toon.fuse(computer_box)
	apart.assign(pans + _changing + [stuck_pad])
	apart.append(workshop.lid)
	Toon.fuse(workshop.lid)
	apart.append_array(lids.values())
	for part: Node3D in [bars, puddle, bed, finger, wings.kitchen, wings.bathroom]:
		Toon.fuse(part, apart)
	for part: String in lids:
		var on_top: Array[Node] = []
		if part == "bedroom":
			on_top.append(lids.roof)
		Toon.fuse(lids[part], on_top)
	for pan in pans:
		Toon.fuse(pan)
	for d: String in DOORS:
		Toon.fuse(_tapes[d])
		Toon.fuse(_leaves[d])
	lids.bedroom.add_child(loft)
	add_child(workshop)
	Toon.in_doll(self)
	_build_outside()
	settle()
	process_priority = 100  # after everything that moves the house


## Tells the shaders where the house is: they light its rooms themselves, see k_doll in
## house_light.gdshaderinc.
func _process(_dt: float) -> void:
	var here := is_visible_in_tree() or far.is_visible_in_tree()
	# The tube in the bathroom is about to give up.
	var t := Time.get_ticks_msec() / 1000.0
	var tube := 1.0 - 0.45 * smoothstep(0.93, 1.0, sin(t * 0.9) * sin(t * 0.37 + 1.0)) - 0.05 * sin(t * 5.0)
	HouseLight._tell("doll", Vector4(position.x, position.y, position.z, tube if here else 0.0))
	HouseLight._tell("doll_pull", Vector4(pulled_by.x, pulled_by.y, pulled_by.z, 0.0 if pulled == "" else (1.0 if pulled == "kitchen" else 2.0)))


## The real house when `eye` is close, or when some of it is open, and else the simple one.
func seen_from(eye: Vector3, shown: bool) -> void:
	var off := eye - position
	var beside := Vector3(maxf(maxf(-6.9 - off.x, off.x - 6.3), 0.0), maxf(off.y - RIDGE, 0.0), maxf(maxf(-5.0 - off.z, off.z - 2.5), 0.0))
	var close := beside.length() < (CLOSE + 1.0 if visible else CLOSE) or not lifted.is_empty() or pulled != ""
	visible = shown and close
	far.visible = shown and not close
	far.position = position


## Solid from outside, or not, because the rooms have walls of their own while you live there.
func shut_out(on: bool) -> void:
	out_there.collision_layer = Layers.WORLD if on else 0
	loft.visible = not on  # nobody sees into the attic from there


func _build_outside() -> void:
	out_there.collision_mask = 0
	add_child(out_there)
	for part: Array in [[Vector3(-0.3, 1.7, 0), Vector3(13.1, 3.4, 4.8)], [Vector3(0, 1.75, -3.65), Vector3(6.8, 3.5, 2.8)], [Vector3(0, 3.85, 0), Vector3(6.8, 0.9, 4.8)]]:
		var box := BoxShape3D.new()
		box.size = part[1]
		_add_outside(box, part[0])
	# The roofs, by their edges and the ridge. That of a wing runs up from its sides.
	for wing: Array in [[-5.05, 1.85], [4.75, 1.55]]:
		_roof_outside([Vector3(wing[0] - wing[1], 3.3, 0), Vector3(wing[0] + wing[1], 3.3, 0), Vector3(wing[0], 4.4, 0)], Vector3(0, 0, 2.45))
	_roof_outside([Vector3(0, EAVES - 0.1, -2.5), Vector3(0, EAVES - 0.1, 2.5), Vector3(0, RIDGE + 0.1, 0)], Vector3(3.5, 0, 0))
	shut_out(true)


func _roof_outside(end: Array, along: Vector3) -> void:
	var points := PackedVector3Array()
	for p: Vector3 in end:
		points.append_array([p - along, p + along])
	var prism := ConvexPolygonShape3D.new()
	prism.points = points
	_add_outside(prism, Vector3.ZERO)


func _add_outside(what: Shape3D, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = what
	shape.position = at
	out_there.add_child(shape)


func _exit_tree() -> void:
	HouseLight._tell("doll", Vector4.ZERO)


## Every door open and nothing left behind.
func settle() -> void:
	peeled.clear()
	change_picture(0)
	puddle.visible = false
	for part: String in lids:
		lift(part, Vector3.ZERO)
	pull("", Vector3.ZERO)
	point_at("")
	take_bed(false)
	for blob in coat:
		blob.visible = false
	for d: String in DOORS:
		tape(d, false)


## Of a pan in the toy kitchen, from the middle of the bedroom floor.
static func pan_hook(i: int) -> Vector3:
	return Vector3(-5.5 + 0.4 * i, 2.2, -2.16)


## Which room `p` is in, "attic", or "" outside.
func room_at(p: Vector3) -> String:
	var at := p - position
	if pulled != "":
		var there := at - pulled_by
		if absf(there.y) < ATTIC - 0.5 and (ROOMS[pulled] as Rect2).grow(0.05).has_point(Vector2(there.x, there.z)):
			return pulled
	if at.y > ATTIC - 0.5:
		return "attic" if absf(at.x) < 3.3 and absf(at.z) < 2.3 else ""
	if at.y < -0.5:
		return ""
	for r: String in ROOMS:
		if (ROOMS[r] as Rect2).grow(0.05).has_point(Vector2(at.x, at.z)):
			return r if r != pulled else ""
	return ""


## Shuts a door and tapes it, or opens it again.
func tape(door: String, on: bool) -> void:
	taped[door] = on
	_peel[door] = 0.0
	_tapes[door].visible = on
	_tapes[door].scale = Vector3.ONE
	_leaves[door].rotation.y = _turned(door) + (0.0 if on else 1.75)
	_shut(door, on)


func _shut(door: String, on: bool) -> void:
	if is_instance_valid(_door_bodies.get(door)):
		_door_bodies[door].collision_layer = Layers.WORLD | Layers.HOUSE if on else 0


## Your bed is gone, and her sock lies there. Or you get it back.
func take_bed(gone: bool) -> void:
	no_bed = gone
	bed.visible = not gone
	sock.visible = gone
	for part: String in ["bed", "sock"]:
		for b in _bodies.get(part, []):
			if is_instance_valid(b):
				b.collision_layer = Layers.WORLD | Layers.HOUSE if (part == "sock") == gone else 0


## Her fingertip against a door, or "" to take it away. `t` is how far in it is.
func point_at(door: String, t := 1.0) -> void:
	if _pointing != door and _pointing != "":
		_shut(_pointing, taped[_pointing])
	_pointing = door
	finger.visible = door != ""
	if door == "":
		return
	_shut(door, taped[door] or t > 0.7)
	var from := Vector3(0, 1.75, 3.4)
	var at: Vector3 = DOORS[door][0] - (DOORS[door][1] as Vector3) * 0.12 + Vector3(0, 1.1, 0)
	finger.basis = Basis.looking_at(at - from)
	finger.position = from.lerp(at, t)


## The ridge she takes a lid by: its middle, from the middle of the bedroom floor.
static func ridge(part: String) -> Vector3:
	match part:
		"kitchen": return Vector3(-5.05, 4.52, 0)
		"bathroom": return Vector3(4.75, 4.52, 0)
		"living": return Vector3(0, 3.7, -3.65)
	return Vector3(0, RIDGE + 0.2, 0)


## And which way that ridge runs.
static func along(part: String) -> Vector3:
	return Vector3.BACK if part in ["kitchen", "bathroom"] else Vector3.RIGHT


## A lid is off, by that much, or back in its place.
func lift(part: String, by: Vector3) -> void:
	(lids[part] as Node3D).position = by
	if by == Vector3.ZERO:
		lifted.erase(part)
	else:
		lifted[part] = by


## Somebody looks in from above: nothing is over that room.
func is_open(room: String) -> bool:
	return lifted.has(room if room != "attic" else "roof")


## A room comes out of the house, with its door shut and everything in it. Returns how far
## it moved since the last call.
func pull(room: String, by: Vector3) -> Vector3:
	var step := by - pulled_by
	var which := room if room != "" else pulled
	pulled = room
	pulled_by = by
	if which == "":
		return Vector3.ZERO
	wings[which].position = by
	_leaves[which].position += step
	_leaves[which].rotation.y = _turned(which) + (0.0 if room != "" or taped[which] else 1.75)
	for b in _bodies.get(which, []) + [_door_bodies.get(which)]:
		if is_instance_valid(b):
			b.position += step
	_shut(which, room != "" or taped[which])
	return step


## The way out of a room on foot, ending in the bedroom.
func way_back(room: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	if DOORS.has(room):
		var at: Vector3 = DOORS[room][0]
		var way: Vector3 = DOORS[room][1]
		for step: float in [0.7, -0.7]:
			out.append(position + at + way * step + Vector3(0, 0.05, 0))
	out.append(position + Vector3(0, 0.05, -0.2))
	return out


## Walls, floor and furniture you can bump into. They belong to Captivity, which takes them
## away when you are somewhere else.
func wall_in(c: Captivity) -> void:
	_bodies.clear()
	for s in _solid:
		if not _bodies.has(s[2]):
			_bodies[s[2]] = []
		_bodies[s[2]].append(c._wall(position + s[0], s[1]))
	take_bed(no_bed)
	for d: String in DOORS:
		var at: Vector3 = DOORS[d][0]
		var thin := 0.16
		var size := Vector3(thin, DOOR.y, DOOR.x) if (DOORS[d][1] as Vector3).x != 0.0 else Vector3(DOOR.x, DOOR.y, thin)
		_door_bodies[d] = c._wall(position + at + Vector3(0, DOOR.y / 2.0, 0), size)
		_door_bodies[d].collision_layer = Layers.WORLD | Layers.HOUSE if taped[d] else 0


func wall_in_attic(c: Captivity) -> void:
	for s in _attic_solid:
		c._wall(position + s[0], s[1])
	loft.wall_in(c)


## Hold on to the tape and pull. True on the tick it comes off.
func pull_tape(p: Player, dt: float) -> bool:
	for d: String in DOORS:
		if not taped[d]:
			continue
		var middle: Vector3 = position + DOORS[d][0] + Vector3(0, 1.15, 0)
		for h in p.hands:
			var off := h.global_position - middle
			if not h.gripping or h.item != null or absf(off.y) > 0.7 or (off * Vector3(1, 0, 1)).length() > 0.85:
				continue
			var pull := minf(h.velocity.length(), 2.0)
			if pull < 0.15:
				continue
			_peel[d] += pull * dt / PEEL
			p.health.use_stamina(2.0 * dt)
			h.buzz(0.25, 0.03)
			_tapes[d].scale = Vector3.ONE * (1.0 - 0.4 * _peel[d])
			if _peel[d] >= 1.0:
				tape(d, false)
				peeled.append(d)
				return true
	return false


## The picture you are looking at, or -1. Walls hide them, so you have to be in there.
func looked_at(eye: Vector3, way: Vector3) -> int:
	if room_at(Vector3(eye.x, position.y + 1.0 + (pulled_by.y if pulled == "bathroom" else 0.0), eye.z)) != "bathroom":
		return -1
	eye -= position + (pulled_by if pulled == "bathroom" else Vector3.ZERO)
	for i in PICTURES.size():
		var at: Vector3 = PICTURES[i][0]
		var facing: Vector3 = PICTURES[i][1]
		var closing := -way.dot(facing)
		if closing < 0.05:
			continue
		var off := eye + way * ((eye - at).dot(facing) / closing) - at
		var size: Vector2 = PICTURES[i][2]
		var across := off.dot(Vector3.UP.cross(facing))
		if absf(across) < size.x / 2.0 + 0.2 and absf(off.y) < size.y / 2.0 + 0.2:
			return i
	return -1


func change_picture(to: int) -> void:
	changed = clampi(to, 0, CHANGES.size() - 1)
	for i in _changing.size():
		_changing[i].visible = i == changed


# --- Building -------------------------------------------------------------

static func _paint(color: String, outline := 0.0) -> ShaderMaterial:
	return Toon.mat(Color(color), outline)


## You have one of what the printer makes for the computer, wherever it is now.
func owns(kind: String) -> bool:
	return printed.get(kind, 0) != 0 or printed_item(kind) != null


func printed_item(kind: String) -> Item:
	for i: Node in get_tree().get_nodes_in_group("items"):
		if i is Item and i.kind == kind and not i.is_queued_for_deletion():
			return i
	return null


## Something else than its own channels on the television, or null for those.
func show_page(material: Material) -> void:
	_glass.material_override = material if material != null else screen


func _home() -> Node3D:
	if _into != null:
		return _into
	return bed if _part == "bed" else wings.get(_part, self)


## A box by its middle. Solid ones also stop you.
func _box(at: Vector3, size: Vector3, mat: Material, solid := false, into: Node3D = null) -> MeshInstance3D:
	var m := Toon.box(size, mat)
	m.position = at
	(into if into != null else _home()).add_child(m)
	if solid:
		_solid.append([at, size, _part])
	return m


func _put(m: MeshInstance3D, at: Vector3, into: Node3D = null) -> MeshInstance3D:
	m.position = at
	(into if into != null else _home()).add_child(m)
	return m


## A wall from `a` to `b` on the floor plan. `hole` is a doorway or window: how far along its
## middle is, its width, its bottom and its top. A window stays solid, a doorway doesn't.
func _wall(a: Vector2, b: Vector2, mat: Material, hole := Vector4.ZERO) -> void:
	var long := a.distance_to(b)
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var piece := func(from: float, to: float, low: float, high: float, solid: bool, seen: bool) -> void:
		if to - from < 0.01 or high - low < 0.01:
			return
		var mid := a.lerp(b, (from + to) / 2.0 / long)
		var at := Vector3(mid.x, (low + high) / 2.0, mid.y)
		var size := Vector3(to - from, high - low, 0.1) if along_x else Vector3(0.1, high - low, to - from)
		if seen:
			_box(at, size, mat)
		if solid:
			_solid.append([at, size + (Vector3(0, 0, 0.06) if along_x else Vector3(0.06, 0, 0)), _part])
	if hole == Vector4.ZERO:
		piece.call(0.0, long, 0.0, HIGH, true, true)
		return
	var from := hole.x - hole.y / 2.0
	var to := hole.x + hole.y / 2.0
	piece.call(0.0, from, 0.0, HIGH, true, true)
	piece.call(to, long, 0.0, HIGH, true, true)
	piece.call(from, to, hole.w, HIGH, true, true)
	if hole.z > 0.0:
		piece.call(from, to, 0.0, hole.z, true, true)
		piece.call(from, to, hole.z, hole.w, true, false)


func _build_shell() -> void:
	var trim := _paint("fff6ee")
	# Floors, one slab each, with a base below them that shows from outside.
	for slab: Array in [["", 0.0, 6.55], ["kitchen", -5.05, 3.5], ["bathroom", 4.72, 2.9]]:
		_part = slab[0]
		_box(Vector3(slab[1], 0.0, 0), Vector3(slab[2], 0.04, 4.6), _paint("8a5a44"))
		_solid.append([Vector3(slab[1], -0.06, 0), Vector3(slab[2] + 0.1, 0.2, 4.8), _part])
	_part = ""
	_box(Vector3(0, 0.0, -3.6), Vector3(6.6, 0.04, 2.75), _paint("8a5a44"))
	_solid.append([Vector3(0, -0.06, -3.6), Vector3(6.8, 0.2, 2.9), ""])
	var pink := _paint("ffc2d1")
	var mint := _paint("bfe6d4")
	var blue := _paint("b9dcf2")
	var wine := _paint("9c5468")
	var door := func(d: String, start: float) -> Vector4:
		var at: Vector3 = DOORS[d][0]
		return Vector4((at.z if (DOORS[d][1] as Vector3).x != 0.0 else at.x) - start, DOOR.x, 0.0, DOOR.y)
	# The bedroom shows its own colour, so shared walls are two boards back to back.
	_wall(Vector2(-3.25, 2.25), Vector2(3.25, 2.25), pink, Vector4(3.25, 2.8, 0.75, 2.45))
	_wall(Vector2(-3.22, -2.25), Vector2(-3.22, 2.25), pink, door.call("kitchen", -2.25))
	_wall(Vector2(3.22, -2.25), Vector2(3.22, 2.25), pink, door.call("bathroom", -2.25))
	_wall(Vector2(-3.25, -2.22), Vector2(3.25, -2.22), pink, door.call("living", -3.25))
	_part = "kitchen"
	_wall(Vector2(-3.3, -2.25), Vector2(-3.3, 2.25), mint, door.call("kitchen", -2.25))
	_wall(Vector2(-6.75, -2.25), Vector2(-6.75, 2.25), mint)
	_wall(Vector2(-6.75, -2.25), Vector2(-3.3, -2.25), mint)
	_wall(Vector2(-6.75, 2.25), Vector2(-3.3, 2.25), mint, Vector4(1.75, 1.6, 0.95, 2.3))
	_part = "bathroom"
	_wall(Vector2(3.3, -2.25), Vector2(3.3, 2.25), blue, door.call("bathroom", -2.25))
	_wall(Vector2(6.15, -2.25), Vector2(6.15, 2.25), blue)
	_wall(Vector2(3.3, -2.25), Vector2(6.15, -2.25), blue)
	_wall(Vector2(3.3, 2.25), Vector2(6.15, 2.25), blue, Vector4(BATH_WINDOW - 3.3, 1.7, 0.95, 2.45))
	_part = ""
	_wall(Vector2(-3.25, -2.3), Vector2(3.25, -2.3), wine, door.call("living", -3.25))
	_wall(Vector2(-3.25, -4.95), Vector2(3.25, -4.95), wine)
	_wall(Vector2(-3.25, -4.95), Vector2(-3.25, -2.3), wine)
	_wall(Vector2(3.25, -4.95), Vector2(3.25, -2.3), wine)
	# Ceilings, skirting and corner posts.
	for r: String in ROOMS:
		var area: Rect2 = ROOMS[r]
		var mid := area.get_center()
		_part = r if wings.has(r) else ""
		_into = lids[r]
		var whole := area.grow(0.1)
		var boards: Array[Rect2] = [whole]
		if whole.encloses(Loft.HATCH):
			boards = Loft.around_hatch(whole)
		for b in boards:
			_box(Vector3(b.get_center().x, 3.25, b.get_center().y), Vector3(b.size.x, 0.1, b.size.y), trim)
			if r != "bedroom":
				# With the right gloves you get up here, and over the wall you'd be out.
				_solid.append([Vector3(b.get_center().x, 3.3, b.get_center().y), Vector3(b.size.x, 0.2, b.size.y), _part])
	_into = null
	_part = ""
	for z: float in [-2.15, 2.15]:
		for x: float in [-3.15, 3.15]:
			_box(Vector3(x, 1.6, z), Vector3(0.09, 3.2, 0.09), trim)
	for x: float in [-6.8, -3.27, 3.27, 6.2]:
		_part = "kitchen" if x < -6.0 else ("bathroom" if x > 6.0 else "")
		_box(Vector3(x, 1.6, 2.31), Vector3(0.16, 3.25, 0.06), trim)
	# Frames of the three windows, and shutters and flower boxes outside.
	for w: Array in [[0.0, 2.8, 0.75, 2.45], [-5.0, 1.6, 0.95, 2.3], [BATH_WINDOW, 1.7, 0.95, 2.45]]:
		var x: float = w[0]
		var half: float = w[1] / 2.0
		_part = "" if x == 0.0 else ("kitchen" if x < 0.0 else "bathroom")
		for s: float in [-1.0, 1.0]:
			_box(Vector3(x + s * half, (w[2] + w[3]) / 2.0, 2.2), Vector3(0.1, w[3] - w[2] + 0.1, 0.22), trim)
			_box(Vector3(x + s * (half + 0.24), (w[2] + w[3]) / 2.0, 2.33), Vector3(0.36, w[3] - w[2], 0.05), _paint("7a4f9a"))
		for y: float in [w[2], w[3]]:
			_box(Vector3(x, y, 2.2), Vector3(half * 2.0 + 0.1, 0.1, 0.22), trim)
		if x != 0.0:
			for i in 3:
				_box(Vector3(x - half * 0.5 + half * 0.5 * i, (w[2] + w[3]) / 2.0, 2.22), Vector3(0.05, w[3] - w[2], 0.05), _paint("5a6272"))
	for x: float in [-5.0, 0.0]:
		_part = "" if x == 0.0 else "kitchen"
		_box(Vector3(x, 0.62 if x == 0.0 else 0.82, 2.42), Vector3(1.6, 0.2, 0.22), _paint("8c5a3c"))
		for i in 6:
			_put(Toon.ball(0.09, _paint(["ff6f91", "ffd166", "fff6ee"][i % 3])), Vector3(x - 0.65 + 0.26 * i, 0.78 if x == 0.0 else 0.98, 2.42))
	_part = ""
	for i in 4:
		_box(Vector3(-0.84 + 0.56 * i, 1.6, 2.22), Vector3(0.05, 1.7, 0.05), _paint("5a6272"), false, bars)
	# Low roofs on both wings and over the living room.
	var tiles := _paint("b8506a")
	var comb := _paint("9a3f58")
	for wing: Array in [[-5.05, 3.7], [4.75, 3.1]]:
		_into = lids["kitchen" if wing[0] < 0.0 else "bathroom"]
		var prism := PrismMesh.new()
		prism.size = Vector3(wing[1], 1.1, 4.9)
		_put(Toon.mesh(prism, tiles), Vector3(wing[0], 3.85, 0))
		_box(Vector3(wing[0], 4.5, 0), Vector3(0.24, 0.34, 4.9), comb)
	_into = lids.living
	_box(Vector3(0, 3.42, -3.65), Vector3(6.9, 0.16, 2.9), tiles).rotation.x = -0.06
	_box(Vector3(0, 3.66, -3.65), Vector3(2.6, 0.4, 0.24), comb)
	_into = null


func _build_bedroom() -> void:
	var wood := _paint("d9a066")
	var trim := _paint("fff6ee")
	var rose := _paint("ff9eb5")
	_box(Vector3(0, 0.02, 0), Vector3(6.4, 0.05, 4.4), _paint("e9b98a"))
	for i in 10:
		_box(Vector3(-2.88 + 0.64 * i, 0.047, 0), Vector3(0.02, 0.004, 4.4), _paint("c99768"))
	# The painted door, to the left of the window as you face it.
	_box(Vector3(2.35, 1.05, 2.195), Vector3(1.0, 2.1, 0.01), _paint("8c5a3c"))
	for y: float in [0.6, 1.5]:
		_box(Vector3(2.35, y, 2.187), Vector3(0.7, 0.65, 0.01), wood)
	_box(Vector3(2.75, 1.05, 2.18), Vector3(0.08, 0.08, 0.01), _paint("ffd166"))
	# Doll bed with a headboard.
	_part = "bed"
	_box(Vector3(-2.45, 0.25, 0.95), Vector3(1.2, 0.3, 2.2), wood, true)
	_box(Vector3(-2.45, 0.47, 0.95), Vector3(1.1, 0.16, 2.1), rose, true)
	_box(Vector3(-2.45, 0.65, 2.08), Vector3(1.3, 1.1, 0.08), wood)
	_box(Vector3(-2.45, 0.57, 0.35), Vector3(1.16, 0.05, 0.7), _paint("fff0b8"))
	_part = ""
	# Tea table with a cup, a round rug, a doll that watches the bed.
	_box(Vector3(1.5, 0.62, 1.35), Vector3(0.9, 0.06, 0.7), trim, true)
	_box(Vector3(1.5, 0.3, 1.35), Vector3(0.12, 0.6, 0.12), trim)
	_put(Toon.cylinder(0.05, 0.08, rose, 0.07), Vector3(1.4, 0.69, 1.3))
	# A little brass bell. She put it there.
	var brass := _paint("ffc94d", 0.006)
	bell.position = BELL
	add_child(bell)
	_put(Toon.cylinder(0.125, 0.02, _paint("7a4a5a", 0.006), 0.115), Vector3(0, -0.05, 0), bell)
	var dome := _loft([[Vector3(0, 0, -0.1), 0.02, 0.02], [Vector3(0, 0, -0.095), 0.1, 0.1], [Vector3(0, 0, -0.06), 0.092, 0.092], [Vector3(0, 0, -0.03), 0.06, 0.06], [Vector3(0, 0, -0.018), 0.012, 0.012]])
	var cup := _put(Toon.mesh(dome, brass), Vector3(0, 0.06, 0), bell)
	cup.rotation.x = -PI / 2.0
	_put(Toon.cylinder(0.022, 0.03, _paint("e0405a", 0.004)), Vector3(0, 0.055, 0), bell)
	_put(Toon.cylinder(1.05, 0.012, _paint("ffe3ec")), Vector3(0.1, 0.05, 0.1))
	_put(Toon.cylinder(0.8, 0.012, _paint("ffb3c7")), Vector3(0.1, 0.056, 0.1))
	_box(Vector3(2.6, 0.45, -2.0), Vector3(0.9, 0.9, 0.36), trim, true)
	# The upper drawer is painted on. The lower one is a hole, and Workshop has what goes in it.
	_box(Vector3(2.6, 0.62, -1.81), Vector3(0.78, 0.28, 0.02), rose)
	_put(Toon.ball(0.03, _paint("ffd166")), Vector3(2.6, 0.62, -1.79))
	_box(Vector3(2.6, 0.28, -1.818), Vector3(0.75, 0.25, 0.01), _paint("2a1d28"))
	_doll(Vector3(2.6, 0.9, -1.98), 0.0, "a9d6f5")
	# Paper with little diamonds, a border, curtains, and a heart she hung over the bed.
	var spot := _paint("ff9eb8")
	for wall in 4:
		var side := Basis(Vector3.UP, wall * PI / 2.0)
		var half := Vector2(3.2, 2.17) if wall % 2 == 0 else Vector2(2.2, 3.17)
		_box(side * Vector3(0, 2.86, -half.y), (side * Vector3(half.x * 2.0, 0.14, 0.012)).abs(), rose)
		for x in roundi(half.x / 0.4) - 1:
			for y in 4:
				var at := Vector3((x + 1) * 0.8 - half.x + 0.4 * (y % 2) - 0.2, 0.55 + 0.6 * y, -half.y)
				if _near_hole(side * at):
					continue
				var mark := _box(side * at, Vector3(0.1, 0.1, 0.008), spot)
				mark.basis = side * Basis(Vector3.BACK, PI / 4.0)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			_put(Toon.cylinder(0.075, 1.95, _paint("ff6f91" if i % 2 else "ff86a4")), Vector3(s * (1.5 + 0.13 * i), 1.62, 2.1 - 0.03 * (i % 2)))
	_box(Vector3(0, 2.64, 2.1), Vector3(4.1, 0.05, 0.05), _paint("f0c25a"))
	for part: Array in [[Vector3(-0.09, 0.08, 0), 0.13], [Vector3(0.09, 0.08, 0), 0.13]]:
		var lobe := Toon.cylinder(part[1], 0.04, _paint("e0405a"))
		lobe.rotation.z = PI / 2.0
		_put(lobe, Vector3(-3.13, 1.7, 1.2) + Vector3(0, part[0].y, part[0].x))
	_box(Vector3(-3.13, 1.7, 1.2), Vector3(0.04, 0.24, 0.24), _paint("e0405a")).rotation.x = PI / 4.0
	# Blocks you could never lift.
	for b: Array in [[Vector3(2.85, 0.22, 0.4), "ffd166"], [Vector3(2.8, 0.22, 0.85), "7cc6b8"], [Vector3(2.83, 0.58, 0.6), "a9d6f5"]]:
		_box(b[0], Vector3(0.36, 0.36, 0.36), _paint(b[1]), true).rotation.y = 0.2


## One of her worn socks where your bed was. At your size a sock is longer than the house, so
## it is a wad of cloth that fills the corner, with her toes on top.
func _build_sock() -> void:
	var area := Rect2(-3.17, -0.75, 1.75, 2.9)
	var st := Cloth.begin()
	var points := []
	for i in 37:
		var row := []
		for j in 49:
			var u := i / 36.0
			var v := j / 48.0
			var edge := 0.1 * sin(v * 9.0) + 0.06 * sin(v * 21.0 + 1.0)
			var at := Vector2(area.position.x + (area.size.x + edge) * u, area.position.y + area.size.y * v + 0.12 * sin(u * 7.0) * (1.0 - v))
			var fold := pow(0.5 + 0.5 * sin(at.x * 3.4 + 0.9 * sin(at.y * 1.7)), 1.6)
			var small := 0.5 + 0.5 * sin(at.y * 4.4 + 1.6 * sin(at.x * 2.3))
			var high := 0.3 + 0.2 * fold + 0.08 * small + 0.25 * smoothstep(0.55, 0.0, u) * (0.6 + 0.4 * sin(at.y * 1.9))
			high *= sqrt(clampf(minf((1.0 - u) * area.size.x, v * area.size.y) / 0.3, 0.0, 1.0))
			var color := Smells.KNIT.lerp(Smells.KNIT_STRIPE, smoothstep(0.95, 0.85, v)).lerp(Smells.GRIME, 0.25 + 0.12 * sin(at.x * 3.0 + at.y * 2.0))
			for toe in 3:
				var off := (at - Vector2(-2.9 + 0.62 * toe, 0.1 + 0.06 * toe)) / Vector2(0.3, 0.36 - 0.03 * toe)
				color = color.lerp(Color("57493f"), 0.75 * smoothstep(1.15, 0.75, off.length()))
			row.append(Cloth.knot(Vector3(at.x, 0.06 + high, at.y), Vector2(at.y * 1.4, at.x), Vector2.ZERO, Color(color, 0.0)))
		points.append(row)
	Cloth.weave(st, points, true)
	sock.add_child(Cloth.finish(st, Cloth.paint(Cloth.Mode.SHEET)))
	_solid.append([Vector3(-2.35, 0.2, 0.7), Vector3(1.45, 0.42, 2.7), "sock"])


## A smooth tube through rings along Z: middle, half width and half height of each.
static func _loft(rings: Array) -> Mesh:
	const ROUND := 20
	const STEPS := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := (rings.size() - 1) * STEPS
	for n in last + 1:
		var i := mini(n / STEPS, rings.size() - 2)
		var t := float(n - i * STEPS) / STEPS
		var four := [rings[maxi(i - 1, 0)], rings[i], rings[i + 1], rings[mini(i + 2, rings.size() - 1)]]
		var middle: Vector3 = (four[1][0] as Vector3).cubic_interpolate(four[2][0], four[0][0], four[3][0], t)
		var wide := maxf(0.01, cubic_interpolate(four[1][1], four[2][1], four[0][1], four[3][1], t))
		var high := maxf(0.01, cubic_interpolate(four[1][2], four[2][2], four[0][2], four[3][2], t))
		for k in ROUND:
			var a := TAU * k / ROUND
			st.add_vertex(middle + Vector3(cos(a) * wide, sin(a) * high, 0))
	for n in last:
		for k in ROUND:
			var a := n * ROUND + k
			var b := n * ROUND + (k + 1) % ROUND
			for v: int in [a, a + ROUND, b, b, a + ROUND, b + ROUND]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()


## A flat round patch that is lit like what it lies on.
static func _blot(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var patch := SphereMesh.new()
	patch.radius = radius
	patch.height = height
	patch.radial_segments = 12 if radius < 0.05 else 28
	patch.rings = 4
	return Toon.mesh(patch, mat)


static func _ring(radius: float, thick: float) -> Mesh:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - thick
	ring.outer_radius = radius + thick
	ring.rings = 20
	ring.ring_segments = 8
	return ring


## Her index finger in its glove, tip at the origin, coming from +Z.
func _build_finger() -> void:
	var glove := Toon.mat(Color("2b2f42"), 0.02)
	_put(Toon.mesh(_loft([[Vector3.ZERO, 0.02, 0.02], [Vector3(0, 0, 0.06), 0.2, 0.18], [Vector3(0, 0, 0.25), 0.34, 0.31], [Vector3(0, 0, 0.7), 0.42, 0.38],
		[Vector3(0, 0, 1.4), 0.38, 0.35], [Vector3(0, 0.03, 1.95), 0.47, 0.45], [Vector3(0, 0, 2.6), 0.42, 0.4], [Vector3(0, 0, 3.3), 0.44, 0.42],
		[Vector3(0, 0.05, 3.95), 0.57, 0.55], [Vector3(0, 0, 4.6), 0.52, 0.5], [Vector3(0, 0, 8.0), 0.6, 0.6]]), glove), Vector3.ZERO, finger)
	# Creases on the back of the joints, and the plate she wears on the first one.
	for i in 6:
		var crease := Toon.ball(1.0, _paint("141622"))
		crease.scale = Vector3(0.24, 0.02, 0.025)
		_put(crease, Vector3(0, 0.46 if i < 3 else 0.555, (1.95 if i < 3 else 3.95) + 0.13 * (i % 3 - 1)), finger)
	var plate := Toon.ball(1.0, _paint("c9b28e", 0.012))
	plate.scale = Vector3(0.3, 0.12, 0.5)
	_put(plate, Vector3(0, 0.4, 2.95), finger)


## Too close to a doorway or a window of the bedroom for wallpaper.
static func _near_hole(p: Vector3) -> bool:
	if p.z > 2.0:
		return absf(p.x) < 2.3 or p.x > 1.7
	for d: String in DOORS:
		var off: Vector3 = p - DOORS[d][0]
		if p.y < DOOR.y + 0.25 and Vector2(off.x, off.z).length() < DOOR.x / 2.0 + 0.2:
			return true
	return false


## A button-eyed doll, sitting. `turn` 0 faces the window.
func _doll(at: Vector3, turn: float, dress: String) -> void:
	var d := Node3D.new()
	d.position = at
	d.rotation.y = turn
	_home().add_child(d)
	var skin := _paint("f3d9bd")
	_put(Toon.cylinder(0.17, 0.32, _paint(dress), 0.07), Vector3(0, 0.16, 0), d)
	_put(Toon.ball(0.13, skin), Vector3(0, 0.44, 0), d)
	_put(Toon.ball(0.14, _paint("7b4a2c")), Vector3(0, 0.48, -0.035), d)
	for s: float in [-1.0, 1.0]:
		_put(Toon.ball(0.026, _paint("20222e")), Vector3(s * 0.05, 0.45, 0.115), d)
		var leg := Toon.cylinder(0.035, 0.26, skin)
		leg.rotation.x = PI / 2.0
		_put(leg, Vector3(s * 0.08, 0.05, 0.2), d)


func _checks(area: Rect2, step: float, colors: Array) -> void:
	var nx := roundi(area.size.x / step)
	var nz := roundi(area.size.y / step)
	var size := area.size / Vector2(nx, nz)
	for x in nx:
		for z in nz:
			_box(Vector3(area.position.x + (x + 0.5) * size.x, 0.02, area.position.y + (z + 0.5) * size.y), Vector3(size.x - 0.015, 0.05, size.y - 0.015), _paint(colors[(x + z) % 2]))


## Everything in here is plastic. Nearly everything.
func _build_kitchen() -> void:
	var white := _paint("fffaf2")
	var red := _paint("ff6f6f")
	var steel := _paint("c9d3e0")
	_checks(ROOMS.kitchen, 0.56, ["fff3dc", "ffb3a0"])
	# A counter along the outer wall, shelf included, and what is painted on it.
	_box(Vector3(-6.35, 0.45, -0.4), Vector3(0.7, 0.9, 3.4), red, true)
	_box(Vector3(-6.35, 0.92, -0.4), Vector3(0.76, 0.05, 3.5), white, true)
	for i in 4:
		_box(Vector3(-5.99, 0.45, -1.68 + 0.85 * i), Vector3(0.02, 0.7, 0.74), _paint("ff9a8a"))
		_put(Toon.ball(0.035, _paint("ffd166")), Vector3(-5.96, 0.65, -1.45 + 0.85 * i))
	_box(Vector3(-6.55, 1.95, -0.4), Vector3(0.34, 0.05, 3.3), white)
	for i in 6:
		_put(Toon.cylinder(0.09, 0.2, _paint(["7cc6b8", "ffd166", "ff9eb5"][i % 3])), Vector3(-6.55, 2.08, -1.8 + 0.55 * i))
	# Tiles behind the counter, and pans on a rail.
	for i in 11:
		for y in 3:
			_box(Vector3(-6.69, 1.1 + 0.27 * y, -1.95 + 0.31 * i), Vector3(0.012, 0.25, 0.29), _paint(["fffaf2", "a5ddc8"][(i + y) % 2]))
	_box(Vector3(-4.9, 2.2, -2.17), Vector3(1.6, 0.03, 0.03), steel)
	for i in PANS:
		# Each on its own hook, so that it swings when something hits it.
		var hook := Node3D.new()
		hook.position = pan_hook(i)
		wings.kitchen.add_child(hook)
		var pan := Toon.cylinder(0.13 + 0.02 * (i % 2), 0.04, _paint(["ff8a7a", "ffd166", "7cc6b8", "ff9eb5"][i]))
		pan.rotation.x = PI / 2.0
		_put(pan, Vector3(0, -0.42, 0.04), hook)
		_box(Vector3(0, -0.17, 0.04), Vector3(0.03, 0.26, 0.02), _paint("3a3d4e"), false, hook)
		pans.append(hook)
	# The stove: rings that are stickers, knobs that only click.
	_box(Vector3(-5.0, 0.45, -1.88), Vector3(1.0, 0.9, 0.62), white, true)
	for x: float in [-5.24, -4.76]:
		_put(Toon.cylinder(0.17, 0.012, _paint("3a3d4e")), Vector3(x, 0.908, -1.88))
		_put(Toon.cylinder(0.1, 0.014, _paint("ff6b4a")), Vector3(x, 0.91, -1.88))
	_box(Vector3(-5.0, 0.4, -1.56), Vector3(0.7, 0.45, 0.02), _paint("3a3d4e"))
	for i in 4:
		_put(Toon.ball(0.04, red), Vector3(-5.3 + 0.2 * i, 0.77, -1.56))
	_put(Toon.cylinder(0.15, 0.17, steel), Vector3(-5.24, 1.0, -1.88))
	_box(Vector3(-5.0, 1.0, -1.88), Vector3(0.22, 0.03, 0.04), _paint("3a3d4e"))
	# A fridge with a door that is glued shut.
	_box(Vector3(-3.85, 0.95, -0.2 + 2.0), Vector3(0.8, 1.9, 0.7), _paint("cfeaf5"), true)
	_box(Vector3(-4.26, 0.95, 1.55), Vector3(0.04, 0.6, 0.05), steel)
	_box(Vector3(-4.255, 1.35, 1.8), Vector3(0.02, 0.02, 0.68), _paint("9fc6d8"))
	# A round table laid for one.
	_put(Toon.cylinder(0.42, 0.05, white), Vector3(-4.7, 0.82, 1.1))
	_put(Toon.cylinder(0.05, 0.8, steel), Vector3(-4.7, 0.4, 1.1))
	_put(Toon.cylinder(0.2, 0.015, _paint("ff9eb5"), 0.24), Vector3(-4.7, 0.852, 1.1))
	_solid.append([Vector3(-4.7, 0.42, 1.1), Vector3(0.7, 0.85, 0.7), _part])


func _build_bathroom() -> void:
	var white := _paint("fffaf2")
	var gold := _paint("f0c25a")
	var water := _paint("7cc8ee")
	_checks(ROOMS.bathroom, 0.47, ["f4fbff", "9fcfe8"])
	# Tiles half way up are only paper.
	for i in 6:
		_box(Vector3(6.09, 0.6, -1.85 + 0.74 * i), Vector3(0.015, 1.1, 0.7), _paint("e3f3fb"))
	# The tub, right below her window. The blue in it is paint.
	for s: float in [-1.0, 1.0]:
		_box(TUB + Vector3(0, 0.3, s * 0.55), Vector3(2.1, 0.56, 0.1), white, true)
		_box(TUB + Vector3(s * 1.0, 0.3, 0), Vector3(0.1, 0.56, 1.0), white, true)
	_box(TUB + Vector3(0, 0.1, 0), Vector3(1.92, 0.08, 1.02), white, true)
	_box(TUB + Vector3(0, 0.145, 0), Vector3(1.9, 0.01, 1.0), water)
	for i in 3:
		_box(TUB + Vector3(-0.5 + 0.5 * i, 0.152, 0.2 * (i - 1)), Vector3(0.42, 0.006, 0.05), _paint("d5f0ff"))
	_put(Toon.cylinder(0.045, 0.4, gold), TUB + Vector3(-0.88, 0.75, 0))
	_box(TUB + Vector3(-0.76, 0.93, 0), Vector3(0.28, 0.06, 0.07), gold)
	# A drop that never falls.
	_put(Toon.ball(0.035, water), TUB + Vector3(-0.64, 0.87, 0))
	# A sink, a mirror that is only silver paper, a toilet with a glued lid.
	_box(Vector3(5.85, 0.8, -1.0), Vector3(0.5, 0.16, 0.7), white, true)
	_box(Vector3(5.92, 0.4, -1.0), Vector3(0.18, 0.75, 0.2), white, true)
	_box(Vector3(5.83, 0.885, -1.0), Vector3(0.34, 0.012, 0.5), water)
	_box(Vector3(6.07, 1.65, -1.0), Vector3(0.03, 0.95, 0.75), gold)
	_box(Vector3(6.05, 1.65, -1.0), Vector3(0.03, 0.83, 0.63), _paint("d6e2ec"))
	_box(Vector3(5.0, 0.22, -1.75), Vector3(0.42, 0.42, 0.55), white, true)
	workshop.lid.position = Workshop.LID
	wings.bathroom.add_child(workshop.lid)
	_box(Vector3(0, 0, 0.28), Vector3(0.5, 0.06, 0.62), _paint("ff9eb5"), false, workshop.lid)
	# What nobody was meant to see. She doesn't flush what can't be flushed.
	_put(Toon.cylinder(0.17, 0.01, _paint("6d6a3a")), Vector3(5.0, 0.431, -1.68))
	for i in 6:
		_put(_blot(0.045 + 0.012 * (i % 3), 0.02, _paint(["dfe8e6", "a9b98c", "8a765c"][i % 3])), Vector3(5.0 + cos(i * 2.4) * 0.1, 0.437, -1.68 + sin(i * 2.4) * 0.1))
	_box(Vector3(5.0, 0.65, -2.08), Vector3(0.55, 0.6, 0.2), white, true)
	# A rubber duck, a bath mat, a towel that is one piece with its rail.
	_put(Toon.ball(0.13, _paint("ffd23f")), TUB + Vector3(0.78, 0.68, -0.55)).scale = Vector3(1.2, 0.85, 1.0)
	_put(Toon.ball(0.085, _paint("ffd23f")), TUB + Vector3(0.68, 0.83, -0.55))
	_box(TUB + Vector3(0.58, 0.82, -0.55), Vector3(0.07, 0.025, 0.06), _paint("ff8a3c"))
	_box(Vector3(4.7, 0.05, 0.35), Vector3(1.2, 0.02, 0.6), _paint("ff9eb5"))
	_box(Vector3(4.2, 1.6, -2.18), Vector3(0.7, 0.03, 0.03), gold)
	_box(Vector3(4.2, 1.3, -2.18), Vector3(0.5, 0.62, 0.02), _paint("ff9eb5"))
	_box(Vector3(4.2, 1.08, -2.168), Vector3(0.5, 0.06, 0.01), white)
	# What she leaves you to wash with.
	var spit := _paint("dfe8e6")
	for i in 7:
		var a := i * 0.9
		var blob := Toon.cylinder(0.34 if i == 0 else 0.17 + 0.03 * (i % 3), 0.02 + 0.004 * i, spit)
		_put(blob, TUB + Vector3(cos(a) * 0.38 * minf(i, 1.0), 0.165, sin(a) * 0.26 * minf(i, 1.0)), puddle)
	for i in 9:
		_put(Toon.ball(0.025 + 0.012 * (i % 3), _paint("ffffff")), TUB + Vector3(cos(i * 2.4) * 0.07 * i * 0.6, 0.185, sin(i * 2.4) * 0.05 * i * 0.6), puddle)


static func _picture_paint(image: Texture2D) -> ShaderMaterial:
	var m := Toon.room(Toon.Kind.PICTURE, Color.WHITE).duplicate() as ShaderMaterial
	m.set_shader_parameter("picture", image)
	return m


## There is no place in the bathroom from which you see none of them.
func _build_pictures() -> void:
	var gold := _paint("d9ae54")
	var picture := _picture_paint(SCENES)
	var filthy := _picture_paint(FILTH)
	for p: Array in PICTURES:
		var node := Node3D.new()
		node.position = p[0]
		node.basis = Basis.looking_at(-p[1])
		_home().add_child(node)
		var size: Vector2 = p[2]
		_box(Vector3(0, 0, -0.02), Vector3(size.x + 0.16, size.y + 0.16, 0.06), gold, false, node)
		if p == PICTURES[CHANGING]:
			for part: Rect2 in CHANGES:
				_changing.append(_put(Toon.mesh(_canvas(size, part), picture), Vector3(0, 0, 0.016), node))
			continue
		_put(Toon.mesh(_canvas(size, p[3]), picture if PICTURES.find(p) < FILTHY else filthy), Vector3(0, 0, 0.016), node)


## A pretty room, with the television.
func _build_living() -> void:
	var gold := _paint("d9ae54")
	_box(Vector3(0, 0.02, -3.6), Vector3(6.4, 0.05, 2.6), _paint("6d3f3a"))
	_box(Vector3(0, 0.048, -3.6), Vector3(4.2, 0.012, 1.7), _paint("d98a94"))
	_box(Vector3(0, 0.052, -3.6), Vector3(3.8, 0.012, 1.35), _paint("f1c6b8"))
	# Thin stripes on the paper, and a rail around the room.
	for i in 21:
		_box(Vector3(-3.0 + 0.3 * i, 1.6, -4.89), Vector3(0.025, 3.2, 0.008), _paint("b36a7c"))
	for i in 8:
		for s: float in [-1.0, 1.0]:
			_box(Vector3(s * 3.19, 1.6, -4.7 + 0.31 * i), Vector3(0.008, 3.2, 0.025), _paint("b36a7c"))
	_box(Vector3(0, 0.5, -4.885), Vector3(6.4, 0.06, 0.02), gold)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 3.185, 0.5, -3.6), Vector3(0.02, 0.06, 2.6), gold)
	for patch: Array in HUNG:
		_box(patch[0], patch[1], _paint("c08294"))
	_build_collection(_picture_paint(FILTH))
	_build_tv()
	# The table with the snack.
	_box(Vector3(0, 0.6, -4.3), Vector3(1.0, 0.06, 0.6), _paint("fff6ee"), true)
	for x: float in [-0.42, 0.42]:
		_box(Vector3(x, 0.3, -4.3), Vector3(0.07, 0.6, 0.5), _paint("fff6ee"))
	# A sofa too small to sit on, a lamp, and a doll who can't look away either.
	_box(Vector3(-2.0, 0.24, -4.4), Vector3(1.5, 0.42, 0.7), _paint("7a4f9a"), true)
	_box(Vector3(-2.0, 0.6, -4.72), Vector3(1.5, 0.5, 0.14), _paint("7a4f9a"))
	for x: float in [-2.72, -1.28]:
		_box(Vector3(x, 0.45, -4.4), Vector3(0.14, 0.35, 0.7), _paint("5f3b7c"))
	_put(Toon.cylinder(0.03, 1.2, gold), Vector3(2.75, 0.62, -4.55))
	_put(Toon.cylinder(0.24, 0.3, _paint("ffe9b8"), 0.14), Vector3(2.75, 1.3, -4.55))
	_doll(Vector3(1.2, 0.05, -2.7), PI, "ffd166")


## As fat as it is wide, on four thin legs, right in front of the sofa. She found it in a
## cereal box, and it works.
func _build_tv() -> void:
	var shell := _paint("ff9f6b")
	var dark := _paint("3a2d38")
	_box(TV + Vector3(0, 0.62, 0), Vector3(1.24, 0.76, 0.46), shell, true)
	_box(TV + Vector3(0, 0.62, -0.235), Vector3(1.16, 0.68, 0.02), dark)
	_box(TV + Vector3(0, 0.62, 0.28), Vector3(0.8, 0.5, 0.14), shell)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.16, 0.16]:
			_put(Toon.cylinder(0.03, 0.26, dark), TV + Vector3(x, 0.13, z))
	for s: float in [-1.0, 1.0]:
		var ear := Toon.cylinder(0.01, 0.3, _paint("c9d3e0"))
		ear.rotation.z = -s * 0.5
		_put(ear, TV + Vector3(s * 0.09, 1.12, 0.05))
		_put(Toon.ball(0.025, _paint("c9d3e0")), TV + Vector3(s * 0.165, 1.25, 0.05))
	_put(_blot(0.12, 0.1, dark), TV + Vector3(0, 1.0, 0.05))
	for i in 5:
		_box(TV + Vector3(-0.49, 0.36 + 0.045 * i, -0.25), Vector3(0.12, 0.015, 0.02), shell)
	screen.shader = preload("res://shaders/doll_tv.gdshader")
	screen.set_shader_parameter("shows", preload("res://props/tv_shows.png"))
	_glass = Toon.mesh(_canvas(SCREEN, Rect2(0, 0, 1, 1)), screen)
	_glass.position = TV + Vector3(0.12, 0.62, -0.25)
	_glass.rotation.y = PI
	_glass.set_meta("apart", true)
	add_child(_glass)
	caption.font_size = 40
	caption.outline_size = 14
	caption.pixel_size = 0.0011
	caption.width = 660.0
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	caption.position = Vector3(0, -0.26, 0.006)
	caption.modulate = Color("fff6c8")
	_glass.add_child(caption)
	# Your console, once you have one.
	console_box = Gear.console()
	console_box.position = CONSOLE
	add_child(console_box)
	var plug := PackedVector3Array()
	for i in 7:
		var t := i / 6.0
		plug.append(Vector3(-0.15 - 0.3 * t, -0.02 + 0.28 * t * t, 0.12 + 0.1 * sin(t * PI)))
	console_box.add_child(Toon.mesh(Carry.tube(plug, 0.013), dark))
	console_box.visible = false
	computer_box = Gear.tower()
	computer_box.position = COMPUTER
	add_child(computer_box)
	computer_box.visible = false
	# The knob, with a notch that shows where it stands.
	knob.position = KNOB
	add_child(knob)
	var grip := Toon.cylinder(0.075, 0.07, _paint("f0c25a", 0.006))
	grip.rotation.x = PI / 2.0
	_put(grip, Vector3.ZERO, knob)
	_box(Vector3(0, 0.035, -0.036), Vector3(0.018, 0.06, 0.01), dark, false, knob)


## The lamps that the shader pretends to: a paper ball, a bare bulb over the table and a tube.
func _build_lamps() -> void:
	var shine := func(color: String) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(color)
		return m
	var cord := _paint("5a4a50")
	_into = lids.bedroom
	_put(Toon.ball(0.2, shine.call("ffd9d2")), Vector3(0, 2.85, 0))
	_put(Toon.cylinder(0.008, 0.2, cord), Vector3(0, 3.12, 0))
	for y: float in [-0.12, 0.0, 0.12]:
		_put(Toon.mesh(_ring(sqrt(0.043 - y * y), 0.004), _paint("e58aa6")), Vector3(0, 2.85 + y, 0))
	_into = lids.kitchen
	_put(Toon.cylinder(0.26, 0.18, _paint("e0584a"), 0.07), Vector3(-4.7, 2.5, 0.9))
	_put(Toon.ball(0.075, shine.call("fff0c0")), Vector3(-4.7, 2.4, 0.9))
	_put(Toon.cylinder(0.008, 0.65, cord), Vector3(-4.7, 2.9, 0.9))
	_into = null
	_part = "bathroom"
	_box(Vector3(6.06, 2.35, -1.0), Vector3(0.05, 0.12, 0.95), _paint("c9d3e0"))
	var tube := Toon.cylinder(0.03, 0.85, shine.call("dcfffb"))
	tube.rotation.x = PI / 2.0
	_put(tube, Vector3(6.01, 2.35, -1.0))
	_part = ""
	_put(Toon.ball(0.075, shine.call("ffe2a0")), Vector3(2.75, 1.2, -4.55))


## Her toenails, pinned like butterflies in a box without a glass. The last place is free.
func _build_collection(paper: Material) -> void:
	var frame := Node3D.new()
	frame.position = COLLECTION
	frame.basis = Basis.looking_at(Vector3.BACK)
	add_child(frame)
	var size := Vector2(1.5, 1.0)
	var wood := _paint("4a2f28")
	_put(Toon.mesh(_canvas(size, Rect2(0, 0.5, 0.5, 0.5)), paper), Vector3(0, 0, 0.012), frame)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * (size.x / 2.0 + 0.03), 0, 0.04), Vector3(0.07, size.y + 0.13, 0.14), wood, false, frame)
		_box(Vector3(0, s * (size.y / 2.0 + 0.03), 0.04), Vector3(size.x, 0.07, 0.14), wood, false, frame)
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for i in 11:
		var at := Vector3((i % 4 + 0.5) / 4.0 - 0.5, 0.5 - (i / 4 + 0.5) / 3.0 - 0.01, 0) * Vector3(size.x, size.y, 0)
		var big := i in [0, 6]  # from her big toes
		var nail := Toon.mesh(_crescent(), _paint(["e2cf9a", "d3b877", "c9b48c", "b9a05e"][luck.randi() % 4], 0.006))
		nail.rotation = Vector3(PI / 2.0, 0, luck.randf_range(-0.5, 0.5))
		nail.scale = Vector3.ONE * (0.38 if big else luck.randf_range(0.26, 0.36))
		_put(nail, at + Vector3(0, 0, 0.045), frame)
		var pin := Toon.cylinder(0.005, 0.07, _paint("c9d3e0"))
		pin.rotation.x = PI / 2.0
		var on := nail.basis * Vector3(0, 0, -0.2)
		_put(pin, nail.position + on + Vector3(0, 0, 0.03), frame)
		_put(Toon.ball(0.014, _paint(["e0405a", "3f7fc4", "ffd166"][i % 3])), nail.position + on + Vector3(0, 0, 0.065), frame)
		# There is still something under them.
		for n in 3:
			_put(_blot(luck.randf_range(0.007, 0.014), 0.014, _paint("4b382c")), nail.position + nail.basis * Vector3(luck.randf_range(-0.2, 0.2), 0.02, luck.randf_range(-0.16, -0.08)), frame)


## A curved clipping, thin and pointed at both ends.
static func _crescent() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	const N := 10
	for i in N:
		var ring := []
		for j in 2:
			var a := lerpf(0.35, PI - 0.35, float(i + j) / N)
			var wide := 0.09 * sin(PI * float(i + j) / N) + 0.004
			var out := Vector3(cos(a) * 0.34, 0, 0.14 - sin(a) * 0.34)
			var dir := Vector3(cos(a), 0, -sin(a))
			ring.append([out + dir * wide, out - dir * wide * 0.6 + Vector3(0, 0.02, 0), out - dir * wide * 0.6 - Vector3(0, 0.02, 0)])
		for side in 3:
			var n := (side + 1) % 3
			for v: Vector3 in [ring[0][side], ring[1][n], ring[1][side], ring[0][side], ring[0][n], ring[1][n]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## The print of a wet foot, as tall as you are, long ago. It has grown a fur since then.
func _build_mould() -> void:
	var wall := Node3D.new()
	wall.position = MOULD
	wall.rotation.y = PI / 2.0
	wings.bathroom.add_child(wall)
	var damp := _paint("93b3bb")
	var rot := _paint("5d7355")
	var black := _paint("2f3d33")
	var fur := _paint("a9b98c")
	var luck := RandomNumberGenerator.new()
	luck.seed = 9
	var patch := func(at: Vector2, half: Vector2, mat: Material, out: float) -> void:
		var flat := _blot(half.x, 0.012, mat)
		flat.rotation.x = PI / 2.0
		flat.scale.z = half.y / half.x
		_put(flat, Vector3(at.x, at.y, out), wall)
	# Its sole, its heel and the five toes, in the order of growing.
	var shape := [[Vector2(0.02, 0.38), Vector2(0.29, 0.22)], [Vector2(0.1, 0.0), Vector2(0.13, 0.42)], [Vector2(0.0, -0.52), Vector2(0.19, 0.21)],
		[Vector2(-0.2, 0.74), Vector2(0.105, 0.125)], [Vector2(-0.02, 0.76), Vector2(0.066, 0.09)], [Vector2(0.11, 0.71), Vector2(0.058, 0.078)],
		[Vector2(0.21, 0.63), Vector2(0.052, 0.068)], [Vector2(0.29, 0.53), Vector2(0.046, 0.058)]]
	for s: Array in shape:
		patch.call(s[0], s[1] + Vector2(0.09, 0.09), damp, 0.0)
	for s: Array in shape:
		patch.call(s[0], s[1], rot, 0.006)
	for i in 70:
		var s: Array = shape[mini(luck.randi() % 12, 7) if i % 2 else luck.randi() % 3]
		var a := luck.randf() * TAU
		var at: Vector2 = s[0] + Vector2(cos(a), sin(a)) * s[1] * sqrt(luck.randf())
		var r := luck.randf_range(0.012, 0.045)
		patch.call(at, Vector2(r, r * luck.randf_range(0.7, 1.2)), black if i % 3 else fur, 0.012)
		if i % 3 == 0:
			_put(Toon.ball(r * 0.45, fur), Vector3(at.x, at.y, 0.02), wall)
	stuck_pad = Gear.game_pad()
	stuck_pad.position = MOULD + PAD_STUCK
	stuck_pad.rotation = Vector3(0.5, 0.0, 0.35 - PI / 2.0)
	wings.bathroom.add_child(stuck_pad)
	# It has wept down the paper.
	for i in 6:
		var x := -0.16 + 0.07 * i
		var long := luck.randf_range(0.15, 0.4)
		_box(Vector3(x, -0.62 - long / 2.0, 0.002), Vector3(0.018, long, 0.006), damp, false, wall)


## Hidden until she has a cold.
func _build_coat() -> void:
	for i in COATED.size():
		var spot: Array = COATED[i]
		var steep := absf((spot[1] as Vector3).y) < 0.5
		var down := Vector3.DOWN if steep else Vector3.BACK.rotated(Vector3.UP, i * 2.1)
		var blob := Sneeze.splat(spot[1], down, spot[2] * COAT_WIDE, i)
		add_child(blob)
		blob.position = spot[0] + (down * spot[2] * COAT_WIDE * 0.44 if steep else Vector3.ZERO) + spot[1] * 0.012
		coat.append(blob)


## What blob `i` looks like with `left` of it still there.
func coat_looks(i: int, left: float) -> Vector4:
	var steep := absf((COATED[i][1] as Vector3).y) < 0.5
	return Vector4(i % 2 + (2 if steep else 0), 0.0, COATED[i][2] * COAT_WIDE * 0.1, lerpf(0.35, 1.0, left))


## A flat picture facing +Z, showing `part` of the image.
static func _canvas(size: Vector2, part: Rect2) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_normal(Vector3.BACK)
		st.set_uv(part.position + corner * part.size)
		st.add_vertex(Vector3((corner.x - 0.5) * size.x, (0.5 - corner.y) * size.y, 0))
	st.index()
	return st.commit()


## Low, dark, and it smells: she throws her worn insoles up here.
func _build_attic() -> void:
	var board := _paint("2e2426")
	var beam := _paint("3d2f2e")
	var tiles := _paint("b8506a")
	var pink := _paint("ffc2d1")
	var roof: Node3D = lids.roof
	_into = lids.bedroom
	_box(Vector3(0, RIDGE + 0.17, 0), Vector3(7.0, 0.34, 0.24), _paint("9a3f58"), false, roof)
	for part in Loft.around_hatch(Rect2(-3.2, -2.25, 6.4, 4.5)):
		_box(Vector3(part.get_center().x, ATTIC - 0.04, part.get_center().y), Vector3(part.size.x, 0.07, part.size.y), board)
		for i in 7:
			var x := -2.7 + 0.9 * i
			if x > part.position.x and x < part.end.x:
				_box(Vector3(x, ATTIC, part.get_center().y), Vector3(0.025, 0.006, part.size.y), _paint("120d10"))
	var knee := EAVES - 3.3
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0, 3.3 + knee / 2.0, s * 2.27), Vector3(6.6, knee, 0.05), pink)
		_box(Vector3(0, 3.36 + knee / 2.0, s * 2.21), Vector3(6.5, knee + 0.12, 0.06), board)
		# Tiles outside, bare boards inside.
		var rise := RIDGE - EAVES
		var long := Vector2(2.3, rise).length()
		for layer in 2:
			var slope := _box(Vector3(0, EAVES + rise / 2.0 + (0.06 if layer == 0 else 0.0), s * 1.15), Vector3(7.0 if layer == 0 else 6.5, 0.05, long + (0.35 if layer == 0 else 0.0)),
				tiles if layer == 0 else board, false, roof)
			slope.rotation.x = s * atan2(rise, 2.3)
		# Gable ends.
		for layer in 2:
			var end := PrismMesh.new()
			end.size = Vector3(4.6, rise, 0.04)
			var x := s * (3.27 - 0.04 * layer)
			_put(Toon.mesh(end, pink if layer == 0 else board), Vector3(x, EAVES + rise / 2.0, 0)).rotation.y = PI / 2.0
			_box(Vector3(x, 3.3 + knee / 2.0, 0), Vector3(0.04, knee, 4.6), pink if layer == 0 else board)
	for x: float in [-1.6, 0.0, 1.6]:
		for s: float in [-1.0, 1.0]:
			var rafter := _box(Vector3(x, (EAVES + RIDGE) / 2.0 - 0.07, s * 1.13), Vector3(0.09, 0.1, 2.8), beam, false, roof)
			rafter.rotation.x = s * atan2(RIDGE - EAVES, 2.3)
	# A knot hole at the far end: the only light, and the only air.
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("cfd8ea")
	var hole := Toon.cylinder(0.09, 0.02, glow)
	hole.rotation.z = PI / 2.0
	_put(hole, Vector3(3.2, 4.75, 0.1))
	# An insole, rolled up because it is longer than the house is wide.
	for roll: Array in [[Vector3(-2.35, ATTIC + 0.52, 0.1), 0.5]]:
		var node := Node3D.new()
		node.position = roll[0]
		_home().add_child(node)
		var wide := 2.5 if roll[1] > 0.4 else 1.6
		for ring in 4:
			var r: float = roll[1] * (1.0 - 0.22 * ring)
			var turn := Toon.cylinder(r, wide + 0.02 * ring, _paint(["8a765c", "4a3b30", "a08a6a", "3a2d27"][ring]))
			turn.rotation.x = PI / 2.0
			node.add_child(turn)
		# Worn black where her toes were.
		for i in 5:
			var stain := Toon.ball(0.13 + 0.03 * (4 - i), _paint("3a2d27"))
			stain.scale = Vector3(1.0, 1.0, 1.2)
			stain.position = Vector3(roll[1] * 0.78, roll[1] * 0.42 - 0.02 * i, -wide * 0.38 + wide * 0.19 * i)
			node.add_child(stain)
	# Boxes, a broken doll, cobwebs.
	_box(Vector3(2.75, ATTIC + 0.25, -1.0), Vector3(0.8, 0.5, 0.6), _paint("4d3b30"), false)
	_box(Vector3(2.75, ATTIC + 0.51, -1.0), Vector3(0.84, 0.04, 0.12), _paint("6a5342"), false)
	_doll(Vector3(2.8, ATTIC + 0.53, -1.05), 0.0, "4a4458")
	_into = null
	_attic_solid = [
		[Vector3(0, ATTIC + 2.75, 0), Vector3(6.8, 0.2, 3.1)],
		[Vector3(0, ATTIC + 1.3, 1.45), Vector3(6.8, 2.6, 0.2)], [Vector3(0, ATTIC + 1.3, -1.45), Vector3(6.8, 2.6, 0.2)],
		[Vector3(3.3, ATTIC + 1.3, 0), Vector3(0.2, 2.6, 3.2)], [Vector3(-3.3, ATTIC + 1.3, 0), Vector3(0.2, 2.6, 3.2)],
		[Vector3(-2.35, ATTIC + 0.5, 0.1), Vector3(0.9, 1.0, 2.5)], [Vector3(2.75, ATTIC + 0.25, -1.0), Vector3(0.8, 0.5, 0.6)],
	]


## How a leaf hangs when it is shut: 0 closes a wall that runs along X.
func _turned(door: String) -> float:
	var way: Vector3 = DOORS[door][1]
	return 0.0 if way.x == 0.0 else (PI / 2.0 if way.x < 0.0 else -PI / 2.0)


func _build_doors() -> void:
	var trim := _paint("fff6ee")
	var names := {"kitchen": "ff8a7a", "bathroom": "7cc8ee", "living": "b8506a"}
	for d: String in DOORS:
		var at: Vector3 = DOORS[d][0]
		var way: Vector3 = DOORS[d][1]
		var side := Vector3.UP.cross(way).abs()
		for s: float in [-1.0, 1.0]:
			_box(at + side * s * (DOOR.x / 2.0 + 0.04) + Vector3(0, DOOR.y / 2.0, 0), side * 0.1 + way.abs() * 0.26 + Vector3(0, DOOR.y, 0), trim)
		_box(at + Vector3(0, DOOR.y + 0.05, 0), side * (DOOR.x + 0.2) + way.abs() * 0.26 + Vector3(0, 0.12, 0), trim)
		# Hinged on one side, it swings away from the bedroom.
		var leaf := Node3D.new()
		var turn := _turned(d)
		leaf.position = at - Basis(Vector3.UP, turn).x * DOOR.x / 2.0 + way * 0.06
		leaf.rotation.y = turn
		add_child(leaf)
		_box(Vector3(DOOR.x / 2.0, DOOR.y / 2.0, 0), Vector3(DOOR.x - 0.04, DOOR.y - 0.04, 0.06), _paint(names[d]), false, leaf)
		for y: float in [0.6, 1.5]:
			_box(Vector3(DOOR.x / 2.0, y, 0.0), Vector3(0.7, 0.62, 0.075), _paint("fff0e2"), false, leaf)
		_put(Toon.ball(0.045, _paint("ffd166")), Vector3(DOOR.x - 0.12, 1.05, 0.05), leaf)
		_put(Toon.ball(0.045, _paint("ffd166")), Vector3(DOOR.x - 0.12, 1.05, -0.05), leaf)
		_leaves[d] = leaf
		# Packing tape, as wide as your forearm is long, on the bedroom side.
		var strips := Node3D.new()
		strips.position = at - way * 0.13 + Vector3(0, 1.15, 0)
		strips.rotation.y = turn
		add_child(strips)
		for i in 3:
			var strip := _box(Vector3(0, 0.0 if i == 2 else 0.02, 0.004 * i), Vector3(1.75, 0.26, 0.012), _paint(["d8b06a", "e3bf7c", "cda258"][i]), false, strips)
			strip.rotation.z = [0.62, -0.62, 0.05][i]
		_tapes[d] = strips
