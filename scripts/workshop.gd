class_name Workshop
extends Node3D
## The 3D printer in the dollhouse. Its five parts are hidden, each in its own way, and you
## put it together by hand in your bedroom. Then it prints what you buy with beads on the
## computer (see Market), out of the plastic food from the toy kitchen. It is slow and she
## can hear it. A child of Dollhouse, in its metres.

signal printed(kind: String)

enum { HIDDEN, FOUND, FITTED, FIXED }
const PARTS := ["frame", "plate", "motor", "arm", "nozzle"]
const RIDDLES := {
	"frame": "Deep below socks she can't smell",
	"plate": "One drawer here isn't painted on",
	"motor": "A cake that is too loud to eat",
	"arm": "Held by a picture that changes",
	"nozzle": "Even a glued lid gives way",
}
const SPOT := Vector3(-1.75, 0.045, -1.85)  # where it stands, by the back wall of the bedroom
const PLACES := {  # of the other parts, from there
	"plate": Vector3(0, 0.2, 0.0),
	"motor": Vector3(0.24, 0.17, 0.12),
	"arm": Vector3(0, 0.62, 0.0),
	"nozzle": Vector3(-0.12, 0.6, 0.1),
}
const HOPPER := Vector3(0.27, 1.0, -0.1)
const BUTTON := Vector3(-0.27, 0.13, 0.24)
const BURIED := Vector3(-1.5, Dollhouse.ATTIC + 0.12, -0.65)  # the frame
const LOST := Vector3(-0.75, Dollhouse.ATTIC + 0.08, 1.1)  # her earring
const DRAWER := Vector3(2.6, 0.28, -1.8)
const CAKE := Vector3(-3.85, 2.05, 1.8)  # on the fridge that doesn't open
const LID := Vector3(5.0, 0.46, -2.0)  # its hinge
const BOWL := Vector3(5.0, 0.52, -1.68)
const SLOT := Dollhouse.COMPUTER + Vector3(0, 0.1, -0.1)  # the computer takes beads here
const OUT := 0.32  # metres the drawer comes out
const TUG := {"plate": 1.8, "arm": 2.4, "nozzle": 3.2}  # metres of pulling
const TWIST := 4.2  # radians of turning until a part is tight
const CRACKS := 4.0  # metres a second that break the cake
const ROOM := 12  # pieces of plastic it holds
const HAND := 4  # pieces in the hand of a robot
const LOUD := 0.3  # seconds sooner that she comes, for each second it runs
const JAMS := 0.55  # how often a print gets stuck once
const STINK := 70.0  # seconds after you opened the lid
const WORTH := {"bead": 1, "earring": 6}
## Where beads turn up. She sweeps them in with everything else.
const BEADS := [
	Vector3(-3.05, 0.12, 2.05), Vector3(3.05, 0.12, 1.9), Vector3(3.0, 0.12, -1.4), Vector3(-6.4, 1.05, 1.15), Vector3(-3.5, 0.12, -2.0),
	Vector3(-4.7, 0.95, 1.35), Vector3(5.6, 0.12, 0.4), Vector3(4.2, 0.25, 1.5), Vector3(3.6, 0.12, -2.0), Vector3(-0.9, 0.12, -4.7),
	Vector3(3.0, 0.12, -4.3), Vector3(-3.05, 0.12, -4.0), Vector3(1.0, Dollhouse.ATTIC + 0.1, 1.15), Vector3(-0.4, Dollhouse.ATTIC + 0.1, -1.1),
	Vector3(3.0, Dollhouse.ATTIC + 0.1, 0.4),
]
const LYING := 3  # beads there are at most

var whir := "printer"  # the sound it works with
var parts := {}
var plastic := 0
var beads := 0  # paid in
var made: Array[String] = []  # everything it has printed in this run
var orders: Array[String] = []  # what she hasn't read yet
var job := {}  # what it prints: kind, left, whole, jam
var earring_found := false
var lid := Node3D.new()  # of the toilet, moves with its room
var _items := {}  # of the parts that lie about
var _pull := {"plate": 0.0, "arm": 0.0, "nozzle": 0.0}
var _tight := {}
var _drawer := Node3D.new()
var _peek := Node3D.new()  # the end of the rail that sticks out
var _nodes := {}  # the parts in place
var _screws := {}
var _ghost: MeshInstance3D
var _ghost_of := ""
var _heap := Node3D.new()  # plastic in the hopper
var _growing: MeshInstance3D
var _done: Item
var _body: StaticBody3D
var _voice := AudioStreamPlayer3D.new()
var _lamp: MeshInstance3D
var _speed := 0.0  # of the cake
var _last := [Basis.IDENTITY, Basis.IDENTITY]
var _turning := ["", ""]
var _stink := 0.0
var _told := {}
var _refused := 0.0
var _sheen := StandardMaterial3D.new()
var _lamp_paint := StandardMaterial3D.new()


func _ready() -> void:
	_build()
	reset()


## A new run.
func reset() -> void:
	for p: String in PARTS:
		parts[p] = HIDDEN
		_tight[p] = 0.0
	for p: String in _pull:
		_pull[p] = 0.0
	plastic = 0
	beads = 0
	made.clear()
	orders.clear()
	_told.clear()
	earring_found = false
	_stink = 0.0
	_stop()
	show_parts()


func to_dict() -> Dictionary:
	var at := {}
	for p: String in PARTS:
		at[p] = parts[p]
	return {"parts": at, "plastic": plastic, "beads": beads, "made": made, "orders": orders, "earring": earring_found}


func from_dict(d: Dictionary) -> void:
	parts.merge(d.get("parts", {}), true)
	plastic = d.get("plastic", 0)
	beads = d.get("beads", 0)
	made.assign(d.get("made", []))
	orders.assign(d.get("orders", []))
	earring_found = d.get("earring", false)
	show_parts()


func works() -> bool:
	return PARTS.all(func(p: String) -> bool: return parts[p] == FIXED)


func stands() -> bool:
	return parts.frame >= FITTED


func found() -> int:
	return PARTS.filter(func(p: String) -> bool: return parts[p] != HIDDEN).size()


## Whether something lies on the plate or grows there.
func busy() -> bool:
	return not job.is_empty() or is_instance_valid(_done) and _done.holder == null and _done.freeze


## Something you can bump into, once it stands.
func wall_in(c: Captivity) -> void:
	_body = c._wall(to_global(SPOT + Vector3(0, 0.38, 0)), Vector3(0.74, 0.76, 0.5))
	_block()


func _block() -> void:
	if is_instance_valid(_body):
		_body.collision_layer = Layers.WORLD | Layers.HOUSE if stands() else 0


# --- While you are alone --------------------------------------------------

func tick(c: Captivity, game: Node3D, dt: float) -> void:
	_stink = maxf(0.0, _stink - dt)
	_refused = maxf(0.0, _refused - dt)
	if c.place not in ["dollhouse", "attic"]:
		_quiet()
		return
	if c.act != "":
		_quiet()
		return
	_search(game, dt)
	_keep(game)
	_assemble(game, dt)
	_feed(game)
	_print(c, game, dt)


func _near(p: Player, h: Hand, at: Vector3, close: float) -> bool:
	return h.global_position.distance_to(to_global(at)) < (0.95 if p.flat else close)


## Metres that an empty fist at `at` pulls in this tick.
func _tug(p: Player, at: Vector3, close: float, dt: float) -> float:
	for h in p.hands:
		if h.gripping and h.item == null and _near(p, h, at, close):
			var pull := 1.2 if p.flat else minf(h.velocity.length(), 2.0)
			if pull > 0.15:
				h.buzz(0.3, 0.03)
				p.health.use_stamina(2.0 * dt)
				return pull * dt
	return 0.0


func _search(game: Node3D, dt: float) -> void:
	var p: Player = game.player
	var house: Dollhouse = game.kitchen.dollhouse
	if parts.frame == HIDDEN:
		_lay_frame(game, house)
	if parts.plate == HIDDEN:
		var step := _tug(p, DRAWER + Vector3(0, 0, 0.05 + _drawer.position.z - DRAWER.z), 0.3, dt)
		if step > 0.0:
			_pull.plate = minf(1.0, _pull.plate + step / TUG.plate)
			_drawer.position.z = DRAWER.z + OUT * _pull.plate
			_creak(game, DRAWER)
			if _pull.plate >= 1.0:
				_find("plate", DRAWER + Vector3(0, 0.28, 0.2), game, "This drawer is real.\nThere is a glass plate in it.")
	if parts.motor == HIDDEN:
		_shake_cake(game)
	if parts.arm == HIDDEN:
		var at := _rail()
		var step := _tug(p, at, 0.35, dt)
		if step > 0.0:
			_pull.arm = minf(1.0, _pull.arm + step / TUG.arm)
			_peek.position = at - Vector3(0, 0.12 * _pull.arm, 0)
			_peek.rotation.x = 0.06 * sin(_pull.arm * 50.0)
			_creak(game, at)
			if _pull.arm >= 1.0:
				_find("arm", at + (Dollhouse.PICTURES[Dollhouse.CHANGING][1] as Vector3) * 0.25 - Vector3(0, 0.2, 0), game, "A rail with two belts.\nThe picture didn't want to let it go.")
	if parts.nozzle == HIDDEN and house.pulled == "":
		var step := _tug(p, LID + Vector3(0, 0.03, 0.55), 0.4, dt)
		if step > 0.0:
			_pull.nozzle = minf(1.0, _pull.nozzle + step / TUG.nozzle)
			lid.rotation.x = -0.12 * _pull.nozzle - 0.02 * sin(_pull.nozzle * 60.0)
			_creak(game, LID)
			if _pull.nozzle >= 1.0:
				_stink = STINK
				lid.rotation.x = -1.45
				game.sfx.play("squelch", to_global(BOWL), 2.0, 0.7)
				_find("nozzle", BOWL, game, "She has used this one. Spat in it, at least.\nSomething of brass sticks out.")
	if not earring_found and not is_instance_valid(_items.get("earring")):
		_items.earring = game._add_item("earring", to_global(LOST))


## It lies there from the start, deep in the socks. Crawl in, take hold of it, and it is yours.
func _lay_frame(game: Node3D, house: Dollhouse) -> void:
	var it: Variant = _items.get("frame")
	if not is_instance_valid(it) or it.is_queued_for_deletion():
		it = game._add_item("printer_frame", to_global(BURIED))
		it.freeze = true
		_items.frame = it
		house.loft.prizes.frame = it
	elif it.holder != null:
		_got("frame", game, "The frame of some machine!\nParts are missing. Five in all, by the holes.")
	else:
		it.freeze = true
		it.global_position = to_global(BURIED)


## Below the frame of the picture that changes.
static func _rail() -> Vector3:
	var picture: Array = Dollhouse.PICTURES[Dollhouse.CHANGING]
	return picture[0] + picture[1] * 0.07 - Vector3(0, (picture[2] as Vector2).y / 2.0 + 0.12, 0)


func _creak(game: Node3D, at: Vector3) -> void:
	if Engine.get_physics_frames() % 40 == 0:
		game.sfx.play("joint", to_global(at), -8.0, randf_range(0.6, 0.9))


func _find(part: String, at: Vector3, game: Node3D, text: String) -> void:
	_items[part] = game._add_item("printer_" + part, to_global(at))
	_got(part, game, text)


func _got(part: String, game: Node3D, text: String) -> void:
	parts[part] = FOUND
	game.sfx.play("pop", (_items[part] as Item).global_position, 0.0, 0.7)
	var left := PARTS.size() - found()
	game.hint(text + ("" if left == 0 or part == "frame" else "\n%d more to find." % left), 5.0)
	show_parts()


## It looks like the other cakes, but it doesn't sound like them. Smash it.
func _shake_cake(game: Node3D) -> void:
	var cake: Variant = _items.get("cake")
	if not is_instance_valid(cake):
		_items.cake = game._add_item("rattler", to_global(CAKE))
		_speed = 0.0
		return
	if cake.holder != null:
		var h := cake.holder as Hand
		if h != null and h.velocity.length() > 1.2 and Engine.get_physics_frames() % 18 == 0:
			game.sfx.play("joint", cake.global_position, -4.0, 1.7)
			h.buzz(0.4, 0.04)
			if not _told.has("cake"):
				_told.cake = true
				game.hint("Something rattles in it.\nIf only it would break.", 4.0)
		_speed = 0.0
		return
	var now: float = cake.linear_velocity.length()
	if _speed > CRACKS and now < _speed * 0.7:
		var at: Vector3 = cake.global_position - global_position
		cake.queue_free()
		_items.erase("cake")
		game.sfx.play("crack", to_global(at), 2.0, 1.5)
		_find("motor", at + Vector3(0, 0.15, 0), game, "Crack! There was a motor in it.")
		game._add_item("shard", to_global(at + Vector3(0.15, 0.2, 0)))
		return
	_speed = now
	if game.kitchen.dollhouse.room_at(cake.global_position) == "":
		cake.queue_free()


## Nothing of it stays lost. It turns up where the printer is to stand.
func _keep(game: Node3D) -> void:
	for p: String in PARTS:
		if parts[p] != FOUND:
			continue
		var item: Variant = _items.get(p)
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			_items[p] = game._add_item("printer_" + p, to_global(SPOT + Vector3(0.3 * (PARTS.find(p) - 2), 0.4, 1.0)))
		elif item.holder == null and game.kitchen.dollhouse.room_at(item.global_position) == "":
			item.linear_velocity = Vector3.ZERO
			item.global_position = to_global(SPOT + Vector3(0, 0.4, 0.75))
	if stands() or parts.frame != FOUND or _told.has("place"):
		return
	if (_items.frame as Item).holder != null and game.kitchen.dollhouse.room_at(_items.frame.global_position) == "bedroom":
		_told.place = true
		game.hint("There is room for it by the back wall,\nbetween the two doors.", 5.0)


# --- Putting it together --------------------------------------------------

func _place(part: String) -> Vector3:
	return SPOT + (Vector3(0, 0.05, 0) if part == "frame" else PLACES[part])


func _assemble(game: Node3D, dt: float) -> void:
	var p: Player = game.player
	var wanted := ""
	for part: String in PARTS:
		var item: Variant = _items.get(part)
		if parts[part] != FOUND or not is_instance_valid(item) or item.holder == null or not (item.holder is Hand):
			continue
		if part != "frame" and not stands():
			if not _told.has("first"):
				_told.first = true
				game.hint("It needs a frame first.", 3.0)
			continue
		if part == "nozzle" and parts.arm < FITTED:
			if not _told.has("rail") and item.global_position.distance_to(to_global(SPOT)) < 1.2:
				_told.rail = true
				game.hint("That goes on the rail.", 3.0)
			continue
		wanted = part
		if item.global_position.distance_to(to_global(_place(part))) > (1.2 if p.flat else 0.42 if part == "frame" else 0.2):
			continue
		item.holder.buzz(0.7, 0.1)
		_take(item)
		_items.erase(part)
		parts[part] = FITTED
		_tight[part] = 0.0
		game.sfx.play("joint", to_global(_place(part)), 0.0, 1.2)
		if not _told.has("screw"):
			_told.screw = true
			game.hint("It is still loose.\nTake hold of the screw and turn your hand.", 5.0)
		show_parts()
		wanted = ""
	_show_ghost(wanted)
	# With a hand on a loose screw you don't pick up what lies next to it.
	var busy_ := false
	for h in p.hands:
		_screw(p, h, game, dt)
		busy_ = busy_ or _loose_at(p, h) != ""
	for part: String in PARTS:
		if parts[part] == FOUND and is_instance_valid(_items.get(part)):
			_items[part].collision_layer = 0 if busy_ and _items[part].holder == null else Layers.ITEM


## The part whose loose screw this empty hand is at, or "".
func _loose_at(p: Player, h: Hand) -> String:
	var on := ""
	var near := INF
	if h.item != null:
		return on
	for part: String in PARTS:
		var at := _place(part) + _screw_at(part)
		var far := h.global_position.distance_to(to_global(at))
		if parts[part] == FITTED and _near(p, h, at, 0.22) and far < near:
			near = far
			on = part
	return on


## Any turn of your fist counts, so turn it, let go, and turn it again.
func _screw(p: Player, h: Hand, game: Node3D, dt: float) -> void:
	var before: Basis = _last[h.index]
	_last[h.index] = h.global_basis.orthonormalized()
	var on := _loose_at(p, h) if h.gripping else ""
	if on == "" or on != _turning[h.index]:
		_turning[h.index] = on
		return
	var turned: float = 2.2 * dt if p.flat else (before.inverse() * _last[h.index]).get_rotation_quaternion().get_angle()
	if turned < 0.3 * dt:
		return
	var was: float = _tight[on]
	_tight[on] = was + minf(turned, 9.0 * dt)
	_screws[on].rotation.z = -_tight[on] * 2.0
	if int(was * 3.0) != int(_tight[on] * 3.0):
		h.buzz(0.35, 0.03)
		game.sfx.play("joint", h.global_position, -14.0, 1.8)
	if _tight[on] < TWIST:
		return
	parts[on] = FIXED
	h.buzz(0.8, 0.12)
	game.sfx.play("clang", h.global_position, -10.0, 1.8)
	show_parts()
	if works():
		game.sfx.play("bell", h.global_position, -4.0, 1.6)
		game.hint("It hums. It works!\nFeed it plastic from the toy kitchen,\nand order on the computer.", 7.0)
	else:
		game.hint("Tight.", 1.5)


static func _screw_at(part: String) -> Vector3:
	return {"frame": Vector3(-0.19, 0.02, 0.25), "plate": Vector3(0, 0.0, 0.24), "motor": Vector3(0, 0.0, 0.13), "arm": Vector3(0.33, 0.0, 0.09), "nozzle": Vector3(0, 0.06, 0.08)}[part]


## Out of whatever holds it, and gone.
func _take(item: Item) -> void:
	if item.holder != null:
		item.release(Vector3.ZERO)
	item.collision_layer = 0
	item.remove_from_group("items")
	item.queue_free()


# --- Beads and plastic ----------------------------------------------------

## Let go of a bead at the computer, or of something plastic above the hopper.
func _feed(game: Node3D) -> void:
	var house: Dollhouse = game.kitchen.dollhouse
	for i: Variant in game._items:
		if not is_instance_valid(i) or i.is_queued_for_deletion() or i.holder != null:
			continue
		if WORTH.has(i.kind) and house.computer == Console.PLUGGED \
				and i.global_position.distance_to(to_global(SLOT)) < 0.42:
			beads += WORTH[i.kind]
			earring_found = earring_found or i.kind == "earring"
			_take(i)
			game.sfx.play("bell", to_global(SLOT), -8.0, 2.0)
			game.hint("%s\nYou have %d bead%s." % ["Her lost earring! That is worth %d." % WORTH.earring if i.kind == "earring" else "Clink.", beads, "" if beads == 1 else "s"], 2.5)
		elif stands() and i.global_position.distance_to(to_global(SPOT + HOPPER)) < 0.34:
			if i.kind.begins_with("toy_") or i.kind in ["shard", "robot_arm"]:
				if plastic >= ROOM:
					_say_once(game, "It is full.")
					continue
				plastic = mini(ROOM, plastic + (HAND if i.kind == "robot_arm" else 1))
				_take(i)
				_show_heap()
				game.sfx.play("crack", to_global(SPOT + HOPPER), -10.0, 1.9)
				game.hint("Crunch. Plastic: %d" % plastic, 2.0)
			elif i.is_food():
				_say_once(game, "It only eats plastic. That is food.")


func _say_once(game: Node3D, text: String) -> void:
	if _refused <= 0.0:
		_refused = 3.0
		game.hint(text, 2.5)


## She drops them wherever she is, so there are always a few.
func scatter(game: Node3D) -> void:
	var lying: Array[Vector3] = []
	for i: Variant in game._items:
		if is_instance_valid(i) and not i.is_queued_for_deletion() and i.kind == "bead" and i.holder == null \
				and game.kitchen.dollhouse.room_at(i.global_position) != "":
			lying.append(i.global_position)
	var spots := BEADS.duplicate()
	spots.shuffle()
	for at: Vector3 in spots:
		if lying.size() >= LYING:
			return
		var there: Vector3 = to_global(at)
		if lying.any(func(other: Vector3) -> bool: return other.distance_to(there) < 1.0) or there.distance_to(game.player.global_position) < 1.2:
			continue
		lying.append(there)
		game._add_item("bead", there)


# --- Printing -------------------------------------------------------------

## Called by Market, which has checked that you can pay.
func order(kind: String, seconds: float, uses_plastic: int, costs: int) -> void:
	beads -= costs
	plastic -= uses_plastic
	orders.append(kind)
	job = {"kind": kind, "left": seconds, "whole": seconds, "jam": randf_range(0.25, 0.75) if randf() < JAMS else -1.0, "stuck": false}
	var model := Item.create(kind)
	_growing = model._visual
	model.remove_child(_growing)
	model.free()
	# It stands on the plate, whatever its shape.
	var low := INF
	for m: MeshInstance3D in _growing.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		var at := Transform3D.IDENTITY
		var n: Node = m
		while n != _growing:
			at = (n as Node3D).transform * at
			n = n.get_parent()
		low = minf(low, (at * m.mesh.get_aabb()).position.y)
	_growing.set_meta("low", low)
	add_child(_growing)
	_show_heap()
	_grow()


func progress() -> float:
	return 0.0 if job.is_empty() else 1.0 - job.left / job.whole


func _grow() -> void:
	var t := maxf(0.03, progress())
	_growing.scale = Vector3(1, t, 1)
	_growing.position = SPOT + PLACES.plate + Vector3(0, 0.03 - _growing.get_meta("low") * t, 0)


func _print(c: Captivity, game: Node3D, dt: float) -> void:
	if job.is_empty():
		_quiet()
		return
	var p: Player = game.player
	if job.stuck:
		_quiet()
		var middle := SPOT + Vector3(0, 0.5, 0)
		for h in p.hands:
			var hit := h.global_position.distance_to(to_global(middle)) < 0.55 and h.velocity.length() > 1.3
			if p.flat:
				hit = _near(p, h, middle, 0.5) and h.gripping and h.item == null
			if hit:
				job.stuck = false
				job.jam = -1.0
				h.buzz(0.9, 0.1)
				game.sfx.play("clang", to_global(middle), 0.0, 0.7)
				_disturb(c, 3.0)
				game.hint("That did it.", 1.5)
				return
		return
	if not _voice.playing:
		_voice.stream = game.sfx.sounds[whir]
		_voice.play()
	_disturb(c, LOUD * dt)
	job.left -= dt
	var t := progress()
	_grow()
	var top: float = 0.03 + (_growing.get_meta("low") * -2.0) * t
	var beat: float = job.left * 2.6
	_nodes.arm.position = SPOT + PLACES.arm + Vector3(0, clampf(top - 0.22, -0.28, 0.2), 0)
	_nodes.nozzle.position = _nodes.arm.position + PLACES.nozzle - PLACES.arm + Vector3(0.12 + 0.14 * sin(beat), 0, -0.03)
	_nodes.plate.position = SPOT + PLACES.plate + Vector3(0, 0, 0.05 * sin(beat * 0.37))
	_growing.position.z = _nodes.plate.position.z
	if job.jam > 0.0 and t > job.jam:
		job.stuck = true
		game.sfx.play("crack", to_global(SPOT), -4.0, 0.8)
		game.hint("The printer is jammed.\nGive it a slap!", 4.0)
	if job.left > 0.0:
		return
	var kind: String = job.kind
	_stop()
	made.append(kind)
	_done = game._add_item(kind, to_global(SPOT + PLACES.plate + Vector3(0, 0.05 + _done_height(kind), 0)))
	_done.freeze = true
	game.sfx.play("bell", to_global(SPOT), 0.0, 1.7)
	game.hint("Done! It is still warm.", 4.0)
	printed.emit(kind)


static func _done_height(kind: String) -> float:
	return Prints.SIZES[kind].y / 2.0 if Prints.SIZES.has(kind) else 0.12


func _stop() -> void:
	job = {}
	if is_instance_valid(_growing):
		_growing.queue_free()
	_growing = null
	_quiet()
	for p: String in PLACES:
		if _nodes.has(p):
			_nodes[p].position = SPOT + PLACES[p]


## How much sooner she comes for it, in seconds.
func _disturb(c: Captivity, seconds: float) -> void:
	c.pastimes._heard(seconds)


func _quiet() -> void:
	if _voice.playing:
		_voice.stop()


# --- What she makes of it -------------------------------------------------

## She is back while it runs. Returns what you are told once she has gone, or "".
func caught(c: Captivity) -> String:
	if job.is_empty():
		return ""
	if c.anger <= 0.45:
		c.boredom = maxf(0.0, c.boredom - 0.1)
		return "She watched your little machine\nand forgot why she came."
	_stop()
	return "She tore the print off half done.\nThe plastic is gone, and so are the beads."


## She found you in the attic, and what you haven't brought down goes back below the heap.
func bury(house: Dollhouse) -> void:
	for part: String in ["frame"]:
		var item: Variant = _items.get(part)
		if parts[part] == FOUND and is_instance_valid(item) and house.room_at(item.global_position) == "attic":
			_take(item)
			_items.erase(part)
			parts[part] = HIDDEN


## How bad the open toilet smells at `pos`.
func smell(pos: Vector3) -> Dictionary:
	var at := to_global(BOWL)
	var near := 1.0 - clampf((pos.distance_to(at) - 0.9) / 1.8, 0.0, 1.0)
	return {strength = 0.7 * near * minf(1.0, _stink / 15.0), from = at}


## You are gone from here. What isn't finished stays behind.
func leave() -> void:
	_quiet()
	for what: String in _items:
		if is_instance_valid(_items[what]) and what != "earring":
			_take(_items[what])
	if is_instance_valid(_items.get("earring")) and _items.earring.holder == null:
		_take(_items.earring)
	elif is_instance_valid(_items.get("earring")):
		earring_found = true  # it came with you
	_items.clear()
	_show_ghost("")


# --- Building -------------------------------------------------------------

func _build() -> void:
	var trim := Toon.mat(Color("fff6ee"))
	var rose := Toon.mat(Color("ff9eb5"), 0.006)
	# The one drawer that opens.
	_drawer.position = DRAWER
	add_child(_drawer)
	for b: Array in [[Vector3(0, 0, 0), Vector3(0.79, 0.29, 0.03), rose], [Vector3(0, -0.12, -0.17), Vector3(0.72, 0.02, 0.32), trim],
			[Vector3(-0.36, -0.04, -0.17), Vector3(0.02, 0.18, 0.32), trim], [Vector3(0.36, -0.04, -0.17), Vector3(0.02, 0.18, 0.32), trim]]:
		var side := Toon.box(b[1], b[2])
		side.position = b[0]
		_drawer.add_child(side)
	var grip := Toon.ball(0.035, Toon.mat(Color("ffd166"), 0.004))
	grip.position.z = 0.035
	_drawer.add_child(grip)
	_peek = Prints.create("printer_arm")
	_peek.basis = Basis.looking_at(-(Dollhouse.PICTURES[Dollhouse.CHANGING][1] as Vector3))
	add_child(_peek)
	# The parts where they belong. The frame stands up here, with two posts and a bridge.
	var frame := Node3D.new()
	var shell := Toon.mat(Color(Prints.SHELL), 0.008)
	var steel := Toon.mat(Color(Prints.STEEL), 0.006)
	var dark := Toon.mat(Color(Prints.DARK), 0.006)
	for b: Array in [[Vector3(0, 0.0, 0), Vector3(0.74, 0.1, 0.5), shell], [Vector3(-0.32, 0.45, -0.05), Vector3(0.05, 0.85, 0.06), steel],
			[Vector3(0.32, 0.45, -0.05), Vector3(0.05, 0.85, 0.06), steel], [Vector3(0, 0.88, -0.05), Vector3(0.74, 0.07, 0.1), shell],
			[Vector3(0, 0.11, 0), Vector3(0.12, 0.1, 0.42), dark]]:
		var piece := Toon.box(b[1], b[2])
		piece.position = b[0]
		frame.add_child(piece)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.albedo_color = Color(0.8, 0.95, 1.0, 0.25)
	var funnel := Toon.cylinder(0.05, 0.16, glass, 0.15)
	funnel.position = Vector3(HOPPER.x, HOPPER.y - 0.05, -0.05)
	frame.add_child(funnel)
	_heap.position = Vector3(HOPPER.x, HOPPER.y - 0.1, -0.05)
	frame.add_child(_heap)
	for i in ROOM:
		var bit := Toon.box(Vector3(0.05, 0.03, 0.04), Toon.mat(Color(["ff5a50", "ffd23f", "ff8fb0", "b98cff"][i % 4])))
		bit.position = Vector3(cos(i * 2.4) * 0.035, 0.009 * i, sin(i * 2.4) * 0.035)
		bit.rotation = Vector3(i * 0.7, i * 1.3, 0)
		_heap.add_child(bit)
	_lamp_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp = Toon.ball(0.022, _lamp_paint)
	_lamp.position = BUTTON - Vector3(0, 0.1, -0.012)
	frame.add_child(_lamp)
	_nodes.frame = frame
	for p: String in PLACES:
		_nodes[p] = Prints.create("printer_" + p)
	for p: String in PARTS:
		_nodes[p].position = SPOT + (Vector3(0, 0.05, 0) if p == "frame" else PLACES[p])
		add_child(_nodes[p])
		var screw := Node3D.new()
		screw.position = _screw_at(p)
		screw.add_child(Toon.cylinder(0.034, 0.03, Toon.mat(Color("ffc94d"), 0.005)))
		(screw.get_child(0) as Node3D).rotation.x = PI / 2.0
		var notch := Toon.box(Vector3(0.05, 0.01, 0.006), dark)
		notch.position.z = 0.016
		screw.add_child(notch)
		_nodes[p].add_child(screw)
		_screws[p] = screw
	_voice.unit_size = 1.4
	_voice.position = SPOT + Vector3(0, 0.5, 0)
	_voice.volume_db = -6.0
	add_child(_voice)
	_sheen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sheen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func show_parts() -> void:
	_drawer.position.z = DRAWER.z + (OUT if parts.plate != HIDDEN else OUT * _pull.plate)
	_peek.visible = parts.arm == HIDDEN
	_peek.position = _rail()
	lid.rotation.x = -1.45 if parts.nozzle != HIDDEN else 0.0
	for p: String in PARTS:
		_nodes[p].visible = parts[p] >= FITTED
		_screws[p].visible = parts[p] == FITTED or p == "frame"
	_lamp_paint.albedo_color = Color("5cff8a") if works() else Color("ff3a4a")
	_block()
	_show_heap()


func _show_heap() -> void:
	for i in _heap.get_child_count():
		_heap.get_child(i).visible = i < plastic


## Where the part in your hand goes.
func _show_ghost(part: String) -> void:
	if part != _ghost_of:
		_ghost_of = part
		if is_instance_valid(_ghost):
			_ghost.queue_free()
		_ghost = null
		if part != "":
			_ghost = Prints.create("printer_" + part)
			for m: MeshInstance3D in _ghost.find_children("*", "MeshInstance3D", true, false):
				m.material_override = _sheen
			_ghost.position = _place(part)
			add_child(_ghost)
	if part != "":
		_sheen.albedo_color = Color(0.4, 1.0, 0.8, 0.28 + 0.16 * sin(Time.get_ticks_msec() * 0.006))
