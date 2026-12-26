class_name Heists
extends Node3D
## Four things around the house that she keeps for their looks: a console on her keychain, a
## television on the shelf above the sofa, a computer on her nightstand and a printer in the
## toe of an old boot. You take them home. The batteries that run them are in here too, and
## Tow, the thread you pull things with. Places are in layout units, sizes in metres.

const SHELF := 22.2  # height of the one above the sofa
const TV_AT := Vector3(78.0, SHELF, 90.0)
const TOWER_AT := Vector3(-12.6, Bed.STAND_TOP, 87.0)
## The old boot, under her bed: from the mouth of its shaft round the heel to the toes.
const BOOT := [Vector3(-38.0, 0, 74.6), Vector3(-38.0, 0, 76.4), Vector3(-38.0, 0, 78.2), Vector3(-37.7, 0, 79.7),
	Vector3(-36.9, 0, 80.6), Vector3(-35.7, 0, 80.9), Vector3(-34.5, 0, 80.9), Vector3(-33.4, 0, 80.9), Vector3(-32.7, 0, 80.9)]
const LID_AT := Vector3(-26.5, 0, 20.5)
const ORIGINS := {"den_console": "her keys", "den_tv": "the shelf", "den_computer": "her nightstand", "den_printer": "the boot"}
const JINGLE := 1.0  # how much noise the keys make until she hears it
const CALM := 0.32  # metres a second that the keys don't mind
const UNHOOK := 0.75  # metres to lift it, in all
const UNPLUG := 1.7
const TOE := 0.86  # how far along the boot the printer starts
const SLIDES := 0.62  # metres a second, inside the boot
const TIDY := 6.0  # seconds from finding something until she has put it back
const CRASH := 5.5  # metres a second that she hears
## Where a battery sits in something: a place to pull at, where it drops, how full it may be
## and what you are told. `junk` are lying about from the start, and one of them is dead.
const CELLS := {
	"remote": {at = Vector3(74.6, 7.3, 68.0), drop = Vector3(76.0, 7.0, 67.4), full = Vector2(0.45, 0.8), text = "Out of her remote control.\nShe will wonder why it stopped working."},
	"clock": {at = Vector3(20.6, 15.6, 5.6), drop = Vector3(19.2, 15.0, 6.6), full = Vector2(0.5, 1.0), text = "The clock stops.\nShe will see that, sooner or later."},
	"brush": {at = Vector3(54.0, 9.6, -11.6), drop = Vector3(53.0, 9.4, -10.6), full = Vector2(0.85, 1.0), text = "Out of her electric toothbrush.\nIt still smells of mint."},
}
const JUNK := [Vector3(9.4, Bedroom.VANITY, 46.4), Vector3(10.6, Bedroom.VANITY, 47.6), Vector3(9.6, Bedroom.VANITY, 48.6)]
const TUG := 2.4  # metres
const REFILL := 2  # days until she has bought a new one

var loose := {}  # which of the four have left their place
var empty := {}  # day on which you emptied each of CELLS
var tow := Tow.new()
var _g: Node3D
var _p: Player
var _items := {}
var _line := PackedVector3Array()  # of the boot, on its floor
var _deep := TOE  # how far in the printer is, 0 at the mouth
var _lift := 0.0
var _noise := 0.0
var _plug := 0.0
var _pulled := {}
var _falling := {}
var _found := {}
var _told := {}
var _charm: MeshInstance3D
var _chain: MeshInstance3D
var _cable: MeshInstance3D
var _clock: Node3D
var _hands: Node3D
var _brush := Node3D.new()
var _tray: MeshInstance3D
var _buzz := 0.0
var _sore := 0.0
var _scrape := AudioStreamPlayer3D.new()
var _roll := AudioStreamPlayer3D.new()
var _seen_empty := {}
var _slow := 0


func setup(g: Node3D) -> void:
	_g = g
	_p = g.player
	g.friend.tricks.append(OldBoot.new(self))
	add_child(tow)
	tow.setup(self, g)
	var old: Smells = g.kitchen.old_boot
	var line: PackedVector3Array = old.places[0].line
	for at in line:
		_line.append(Vector3(at.x, 0.05, at.z))
	_build()
	for v: AudioStreamPlayer3D in [_scrape, _roll]:
		v.bus = Sfx.WALLS[0]
		v.unit_size = 2.0
		add_child(v)


# --- The runs -------------------------------------------------------------

func reset() -> void:
	loose.clear()
	empty.clear()
	_items.clear()
	_told.clear()
	_seen_empty.clear()
	_falling.clear()
	_found.clear()
	_deep = TOE
	_lift = 0.0
	_noise = 0.0
	_plug = 0.0
	tow.clear()
	for kind: String in ORIGINS:
		loose[kind] = false
		if kind != "den_console":
			_items[kind] = _g._add_item(kind, _origin(kind).origin)
			_put_back(kind)
	var fill := [randf_range(0.8, 1.0), randf_range(0.2, 0.45), 0.0]
	fill.shuffle()
	for i in JUNK.size():
		_cell(JUNK[i] * Kitchen.K + Vector3(0, 0.3, 0), fill[i], randf() * TAU)
	_g._add_item("lid", LID_AT * Kitchen.K + Vector3(0, 0.1, 0))


func to_dict() -> Dictionary:
	return {"loose": loose, "empty": empty, "deep": _deep, "told": _told, "sled": sledded(item("den_printer"))}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		reset()  # saved before there was any of this
		return
	loose.merge(d.get("loose", {}), true)
	empty = d.get("empty", {})
	_deep = d.get("deep", TOE)
	_told = d.get("told", {})
	_items.clear()
	for kind: String in ORIGINS:
		if kind != "den_console" and not loose[kind]:
			var deep := _deep
			_put_back(kind)
			if kind == "den_printer":
				_deep = deep
				item(kind).global_transform = _in_boot(deep)
	if d.get("sled", false) and item("den_printer") != null:
		_sled(item("den_printer"), true)
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.kind == "battery" and not i.is_queued_for_deletion():
			DenGear.show_charge(i, i.uses / 1000.0)


## A new day. She buys new batteries, never asking herself why.
func morning() -> void:
	tow.clear()
	for what: String in empty.keys():
		if _g.day - int(empty[what]) >= REFILL:
			empty.erase(what)
			_pulled.erase(what)
	_seen_empty.clear()
	# For the market: she loses beads and breaks plastic things.
	var spots: Array = _g.kitchen.food_spots().slice(0, -2)
	spots.shuffle()
	var have := {"bead": 0, "shard": 0}
	for i: Item in get_tree().get_nodes_in_group("items"):
		if have.has(i.kind) and not Kitchen.in_hole(i.global_position, 0.0):
			have[i.kind] += 1
	for n in 2:
		if have.shard + n < 5:
			_g._add_item("shard", spots[n] + Vector3(0.6, 0, 0.3))
		if have.bead + n < 6:
			_g._add_item("bead", spots[n + 2] + Vector3(-0.4, 0, 0.6))


static func missing(g: Node3D) -> int:
	return (g.heists as Heists).loose.values().count(true)


func _cell(at: Vector3, share: float, turn := 0.0) -> Item:
	var cell: Item = _g._add_item("battery", at)
	cell.uses = roundi(share * 1000.0)
	cell.rotation.y = turn
	DenGear.show_charge(cell, share)
	return cell


func item(kind: String) -> Item:
	var known: Variant = _items.get(kind)
	if is_instance_valid(known) and not known.is_queued_for_deletion():
		return known
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.kind == kind and not i.is_queued_for_deletion():
			_items[kind] = i
			return i
	return null


## Where it belongs, as far as she is concerned.
func _origin(kind: String) -> Transform3D:
	var k := Kitchen.K
	match kind:
		"den_tv": return Transform3D(Basis.IDENTITY, TV_AT * k + Vector3(0, DenGear.TV.y / 2.0, 0))
		"den_computer": return Transform3D(Basis(Vector3.UP, 0.35), TOWER_AT * k + Vector3(0, DenGear.TOWER.y / 2.0, 0))
		"den_printer": return _in_boot(_deep)
	return Transform3D(Basis(Vector3.UP, PI / 2.0), _hook())


func _put_back(kind: String) -> void:
	loose[kind] = false
	_lift = 0.0
	_noise = 0.0
	_plug = 0.0
	var i := item(kind)
	if kind == "den_console":
		if i != null:
			i.queue_free()
		_items.erase(kind)
		return
	if i == null:
		i = _g._add_item(kind, _origin(kind).origin)
		_items[kind] = i
	if kind == "den_printer":
		_deep = TOE
		_sled(i, false)
	i.freeze = true
	i.touched = false
	i.found = false
	i.linear_velocity = Vector3.ZERO
	i.global_transform = _origin(kind)
	i.collision_layer = Layers.ITEM if kind == "den_tv" else 0
	_past_doors(i)


## The gap under a door is too low for a television. It goes through on its side, let's say.
func _past_doors(i: Item) -> void:
	if not i.has_meta("past_doors"):
		i.set_meta("past_doors", true)
		for d: Array in _g.kitchen._doors():
			i.add_collision_exception_with(d[2])


# --- Every moment ---------------------------------------------------------

func tick(dt: float) -> void:
	_sore -= dt
	_steal_console(dt)
	_steal_tv()
	_steal_computer(dt)
	_steal_printer(dt)
	_empty_things(dt)
	tow.tick(dt)
	_slow = (_slow + 1) % 6
	_heavy_noises(dt)
	if _slow == 0:
		_watch_falls_and_her(dt * 6.0)


func _grips(at: Vector3, wide: float) -> Hand:
	for h in _p.hands:
		if h.gripping and h.item == null and h.global_position.distance_to(at) < (1.1 if _p.flat else wide):
			return h
	return null


func _tell(what: String, text: String, time := 5.0) -> void:
	if not _told.has(what):
		_told[what] = true
		_g.hint(text, time)


# --- The console on her keys ----------------------------------------------

func _hook() -> Vector3:
	return Hall.BOWL * Kitchen.K + Vector3(2.0 * Kitchen.K + 0.2, minf(0.42 * Kitchen.K, 1.15), 0)


func _ring() -> Vector3:
	return Hall.BOWL * Kitchen.K + Vector3(1.85 * Kitchen.K, minf(0.5 * Kitchen.K + 0.12, 1.5), 0)


## Her keys are only in the bowl while she is at home.
func keys_there() -> bool:
	return not _g.friend.away and _g.friend.state != Friend.State.HOME and _g.kitchen.hall.keys_time < 0.0


## One hand on the ring, the other lifts the console off it. Slowly.
func _steal_console(dt: float) -> void:
	var there := keys_there()
	_g.kitchen.hall._keys.visible = not _g.friend.away
	_charm.visible = there and not loose.den_console and _p.global_position.distance_to(_hook()) < 45.0 and _g.kitchen.shows(_hook())
	_chain.visible = _charm.visible
	if not _charm.visible:
		_lift = 0.0
		return
	var at := _hook()
	if _p.global_position.distance_to(at) > 3.0:
		return
	_tell("console", "A tiny console on her keychain. Is that real?\nHold the ring still with one hand and lift it off with the other.\nSlowly: the keys must not jingle.", 8.0)
	var ring := _grips(_ring(), 0.28)
	var hand: Hand = null
	for h in _p.hands:
		if h != ring and h.gripping and h.item == null and h.global_position.distance_to(at + Vector3(0, 0.35 * _lift, 0)) < (1.1 if _p.flat else 0.34):
			hand = h
	_noise = maxf(0.0, _noise - 0.3 * dt)
	for h: Hand in [ring, hand]:
		if h == null:
			continue
		var speed := h.velocity.length() if not _p.flat else 0.25
		if speed > CALM:
			_noise += (speed - CALM) * dt * (1.6 if ring != null else 4.5)
			h.buzz(minf(1.0, 0.2 + _noise), 0.03)
	if hand != null:
		var speed := minf(hand.velocity.length(), 0.6) if not _p.flat else 0.25
		if ring == null:
			_noise += speed * dt * 2.2  # everything on it swings
		_lift = minf(1.0, _lift + speed * dt / UNHOOK)
		if Engine.get_physics_frames() % 20 == 0 and speed > 0.05:
			hand.buzz(0.12, 0.02)
	_charm.position = at + Vector3(0, 0.3 * _lift, 0.02 * sin(Engine.get_physics_frames() * 0.7) * minf(1.0, _noise))
	_charm.rotation = Vector3(0.25 * _noise * sin(Engine.get_physics_frames() * 0.5), PI / 2.0, 0.4 * _lift)
	if _noise >= JINGLE:
		_noise = 0.0
		_lift *= 0.4
		_g.sfx.play("jingle", at, 5.0)
		_g.hint("JINGLE. She heard that!", 3.0)
		_g.friend.hear_fall(at)
		return
	if _lift < 1.0:
		return
	loose.den_console = true
	var got: Item = _g._add_item("den_console", hand.global_position)
	_items.den_console = got
	got.grab(hand)
	hand.item = got
	hand.buzz(0.6, 0.12)
	_g.sfx.play("plug", at, -12.0, 1.8)
	_g.hint("Off the ring, and not a sound.\nTake it home. It fits in a bag.", 5.0)


# --- The television -------------------------------------------------------

func _steal_tv() -> void:
	var tv := item("den_tv")
	if tv == null or loose.den_tv:
		return
	if tv.holder != null:
		loose.den_tv = true
		_tell("tv", "It is lighter than it looks, but it has to get down.\nHold a thread against it and pull the trigger to tie it.\nPast the end of the shelf it is a straight drop to the floor.", 9.0)


# --- The computer beside her face -----------------------------------------

func _steal_computer(dt: float) -> void:
	var pc := item("den_computer")
	_cable.visible = pc != null and not loose.den_computer and pc.visible
	if not _cable.visible:
		return
	if _p.global_position.distance_to(pc.global_position) > 3.2:
		return
	_tell("computer", "It is charging, right next to her face.\nPull the plug at the back. The slower, the quieter.", 6.0)
	var back := pc.to_global(Vector3(0, -0.12, 0.36))
	var h := _grips(back, 0.38)
	if h == null:
		_plug = maxf(0.0, _plug - 0.1 * dt)
		return
	var speed := minf(h.velocity.length(), 3.0) if not _p.flat else 0.4
	_plug += speed * dt / UNPLUG
	if speed > 0.1:
		h.buzz(0.15 + 0.3 * speed, 0.03)
	_buzz += maxf(0.0, speed - 0.45) * dt
	if _buzz > 0.35:
		_buzz = 0.0
		_g.sfx.play("spark", back, -6.0, 1.4)
		_p.noise.emit(back, 0.5)
	if _plug < 1.0:
		return
	loose.den_computer = true
	pc.freeze = false
	pc.touched = true
	pc.collision_layer = Layers.ITEM
	var loud := clampf(speed * 0.45, 0.12, 0.9)
	_g.sfx.play("spark", back, -10.0 + 12.0 * loud)
	_p.noise.emit(back, loud)
	_g.hint("It is loose. Now get it down from here.\nHold a thread against it and pull the trigger to tie it.", 6.0)


# --- The printer in the boot ----------------------------------------------

func _in_boot(share: float) -> Transform3D:
	var whole := 0.0
	for i in _line.size() - 1:
		whole += _line[i].distance_to(_line[i + 1])
	var left := whole * share
	for i in _line.size() - 1:
		var part := _line[i].distance_to(_line[i + 1])
		if left <= part or i == _line.size() - 2:
			var way := (_line[i] - _line[i + 1]).normalized()
			return Transform3D(Basis.looking_at(way), _line[i].move_toward(_line[i + 1], left) + Vector3(0, DenGear.PRINTER.y / 2.0, 0))
		left -= part
	return Transform3D.IDENTITY


func boot_length() -> float:
	var whole := 0.0
	for i in _line.size() - 1:
		whole += _line[i].distance_to(_line[i + 1])
	return whole


func in_boot(p: Vector3) -> bool:
	return _g.kitchen.old_boot.at(p).inside != ""


## In there it can only go one way: out. By hand or by the thread, and slowly.
func _steal_printer(dt: float) -> void:
	var it := item("den_printer")
	if it == null or loose.den_printer:
		return
	if in_boot(_p.global_position):
		_tell("boot", "Her old boot. The smell has had years to ripen.\nThere is something in the toe.", 5.0)
	var by: Vector3 = Vector3.INF
	var h := _grips(it.global_position, 0.75)
	if h != null:
		by = h.global_position
		_tell("printer", "A whole 3D printer! It hardly moves.\nTie a thread to it (hold it there, pull the trigger)\nand drag it out in several goes.", 7.0)
	elif tow.to == it and tow.held():
		by = tow.end()
		if by.distance_to(it.global_position) < tow.long:
			by = Vector3.INF
	if by == Vector3.INF:
		return
	var out := _in_boot(maxf(0.0, _deep - 0.03)).origin - it.global_position
	if h != null and h.velocity.length() < 0.15 and not _p.flat and (by - it.global_position).dot(out) <= 0.0:
		return
	_deep -= SLIDES * dt / boot_length()
	it.global_transform = _in_boot(maxf(0.0, _deep))
	if _deep > 0.0:
		return
	_deep = 0.0
	var land := it.global_position + (_line[0] - _line[1]).normalized() * 0.6 + Vector3(0, 0.05, 0)
	if ((_p.global_position - land) * Vector3(1, 0, 1)).length() < 0.95:
		_tell("step back", "One more step back, and it is out.", 3.0)
		return
	loose.den_printer = true
	it.touched = true
	it.collision_layer = Layers.ITEM
	it.global_position = land
	it.freeze = false
	_g.hint("Out! Breathe.\nIt drags like an anchor. Put it on something that slides,\nlike the lid of a jar in the kitchen.", 7.0)


func _sled(it: Item, on: bool) -> void:
	var under := it.get_node_or_null("Sled") as Node3D
	if on and under == null:
		under = DenGear.lid()
		under.name = "Sled"
		under.position.y = -DenGear.PRINTER.y / 2.0 + 0.03
		it.add_child(under)
		Toon.by_lamp(it)
	elif not on and under != null:
		it.remove_child(under)
		under.queue_free()
	it.drag = 1.4 if on else 0.4


func sledded(it: Item) -> bool:
	return it != null and it.has_node("Sled")


## Push the lid against the printer, or the printer onto the lid.
func _join() -> void:
	var it := item("den_printer")
	if it == null or not loose.den_printer:
		return
	var home := Kitchen.in_hole(it.global_position, -1.0)
	if sledded(it):
		if home and it.freeze:
			_sled(it, false)
			_g._add_item("lid", it.global_position + it.global_basis.z * 1.2)
		return
	if home:
		return
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.kind == "lid" and not i.is_queued_for_deletion() and i.global_position.distance_to(it.global_position) < 1.35:
			if tow.to == i:
				tow.clear()
			for hand: Node3D in [i.holder, i.helper]:
				if hand != null:
					hand.call("lose_item")
			i.queue_free()
			_sled(it, true)
			_g.sfx.play("plug", it.global_position, 0.0, 0.8)
			_g.hint("It sits on the lid. Now it slides.\nOn tiles she can hear it, on carpet she can't.", 5.0)
			return


# --- Batteries ------------------------------------------------------------

func _empty_things(dt: float) -> void:
	var k: Kitchen = _g.kitchen
	_clock.visible = k.shows(_clock.global_position)
	_brush.visible = _clock.visible and _p.global_position.distance_to(_brush.global_position) < 60.0
	_tray.visible = k.shows(_tray.global_position)
	_hands.rotation.x = -fmod(Time.get_ticks_msec() * 0.001, 60.0) / 60.0 * TAU if not empty.has("clock") else _hands.rotation.x
	for what: String in CELLS:
		if empty.has(what) or what == "remote" and not _g.kitchen.living._on_table.visible:
			continue
		var c: Dictionary = CELLS[what]
		var at: Vector3 = c.at * Kitchen.K
		if _p.global_position.distance_to(at) > 3.4:
			continue
		_tell("cell " + what, {"remote": "There is a flap at the end of her remote control.\nHold on to it and pull.", "clock": "The clock ticks. So there is a battery in it.\nPull at the flap in its back.",
			"brush": "An electric toothbrush. Pull off its end\nand you have a battery."}[what], 5.0)
		var h := _grips(at, 0.6)
		if h == null:
			continue
		var pull := 1.0 if _p.flat else minf(h.velocity.length(), 2.0)
		if pull < 0.15:
			continue
		h.buzz(0.3, 0.03)
		_p.health.use_stamina(3.0 * dt)
		_pulled[what] = _pulled.get(what, 0.0) + pull * dt / TUG
		if Engine.get_physics_frames() % 40 == 0:
			_g.sfx.play("joint", at, -8.0, randf_range(0.6, 0.9))
		if what == "brush" and Engine.get_physics_frames() % 90 == 0:
			_g.sfx.play("buzz", at, -8.0, 0.8)  # it doesn't go without a fight
			_p.noise.emit(at, 0.25)
		if _pulled[what] < 1.0:
			continue
		empty[what] = _g.day
		var full: Vector2 = c.full
		_cell(c.drop * Kitchen.K + Vector3(0, 0.35, 0), randf_range(full.x, full.y), PI / 2.0)
		_g.sfx.play("plug", at, 0.0, 0.8)
		_g.hint(c.text + "\nRoll it home. It is as heavy as you are.", 6.0)


## What rolls and scrapes over the floor, and your foot under it.
func _heavy_noises(dt: float) -> void:
	var rolls: Item = null
	var scrapes: Item = null
	for i: Item in _moving():
		var flat := Vector2(i.linear_velocity.x, i.linear_velocity.z).length()
		if flat < 0.35 or absf(i.linear_velocity.y) > 1.0:
			continue
		if i.kind == "battery":
			rolls = i
			_over_foot(i, flat)
		elif i.kind != "den_console":
			scrapes = i
	_hum(_roll, "roll", rolls)
	_hum(_scrape, "scrape", scrapes)
	_buzz = maxf(0.0, _buzz - 0.05 * dt)
	if Engine.get_physics_frames() % 40 != 0:
		return
	for i: Item in [rolls, scrapes]:
		if i != null:
			_p.noise.emit(i.global_position, _loud(i.global_position) * (1.0 if i.kind in ["battery", "den_printer"] else 0.5))


## Tiles ring with it, wood grumbles, and carpet swallows it.
static func _loud(at: Vector3) -> float:
	return {Kitchen.KITCHEN: 0.32, Kitchen.HALL: 0.2, Kitchen.BEDROOM: 0.06, Kitchen.LIVING: 0.08}[Kitchen.room_of(at)] if not Kitchen.in_hole(at) else 0.05


func _hum(voice: AudioStreamPlayer3D, sound: String, by: Item) -> void:
	if by == null:
		if voice.playing:
			voice.stop()
		return
	voice.global_position = by.global_position
	voice.volume_db = lerpf(-22.0, -4.0, _loud(by.global_position) / 0.32)
	voice.pitch_scale = clampf(0.7 + 0.2 * by.linear_velocity.length(), 0.7, 1.3)
	if not voice.playing:
		voice.stream = _g.sfx.sounds[sound]
		voice.play()


var _known: Array[Item] = []


func _moving() -> Array[Item]:
	if _slow == 1 or _known.is_empty():
		_known.clear()
		for i: Item in get_tree().get_nodes_in_group("items"):
			if (i.kind == "battery" or i.kind == "lid" or i.kind in Item.DEN) and not i.is_queued_for_deletion() and not i.freeze:
				_known.append(i)
				_past_doors(i)
	return _known.filter(func(i: Variant) -> bool: return is_instance_valid(i) and not i.is_queued_for_deletion() and not i.freeze)


func _over_foot(i: Item, speed: float) -> void:
	if _sore > 0.0 or speed < 1.3 or i.holder != null or _p.rest.on or not _p.is_on_floor():
		return
	var gap := i.global_position - _p.global_position
	var along := i.global_basis.z.normalized()
	var side := gap - along * clampf(gap.dot(along), -0.6, 0.6)
	if absf(gap.y) < 0.6 and Vector2(side.x, side.z).length() < 0.42:
		_sore = 3.0
		_p.health.damage(BodyHealth.LEGS[randi() % 2], 9.0, "a battery")
		_g.sfx.play("thud", i.global_position, 0.0, 1.5)
		_g.hint("Ow! It rolled over your foot.", 2.5)


# --- Falls, and what she makes of it --------------------------------------

func _watch_falls_and_her(dt: float) -> void:
	for i in _moving():
		var down := -i.linear_velocity.y
		var before: float = _falling.get(i, 0.0)
		_falling[i] = down
		if before > CRASH and down < before * 0.5 and not tow.hangs(i):
			_g.sfx.play("crack", i.global_position, 4.0, 0.7)
			_g.sfx.play("thud", i.global_position, 4.0, 1.2)
			_g.hint("CRASH.", 2.0)
			_g.friend.hear_fall(i.global_position)
		if i.global_position.y < -6.0 and ORIGINS.has(i.kind):
			_put_back(i.kind)
	for i: Variant in _falling.keys():
		if not is_instance_valid(i):
			_falling.erase(i)
	_join()
	# She has found it lying about. To her it only fell down, or she put it there herself.
	for kind: String in ORIGINS:
		if not loose[kind]:
			continue
		var it := item(kind)
		if it == null:
			_put_back(kind)
		elif it.found and it.holder == null and not (tow.to == it and tow.held()) and not Kitchen.in_hole(it.global_position):
			_found[kind] = _found.get(kind, 0.0) + dt
			if _found[kind] > TIDY and _g.friend.trick == null:
				_found.erase(kind)
				if tow.to == it:
					tow.clear()
				_put_back(kind)
				_g.friend.say("Back where you belong, little %s." % {"den_tv": "picture frame", "den_console": "charm", "den_computer": "box", "den_printer": "whatever you are"}[kind], 4.0)
				_g.hint("She has put it back.\nYou can try again.", 4.0)
		else:
			_found.erase(kind)
	_notice()


## A dead remote and a clock that stands still.
func _notice() -> void:
	var her: Friend = _g.friend
	if her.away or not her.enabled or not her.quiet():
		return
	if empty.has("remote") and not _seen_empty.has("remote") and her.state == Friend.State.SOFA and her.kitchen.living.sofa.phase == Sofa.Phase.WATCHING:
		_seen_empty.remote = true
		her.say(["Dead AGAIN? I just changed those.", "Why does this thing eat batteries?"][randi() % 2], 4.0)
	elif empty.has("clock") and not _seen_empty.has("clock") and her.state == Friend.State.ROUTINE and Kitchen.room_of(her.body.ground) == Kitchen.KITCHEN \
			and her.body.ground.distance_to(CELLS.clock.at * Kitchen.K * Vector3(1, 0, 1)) < 24.0 * Kitchen.K:
		_seen_empty.clock = true
		her.say("Huh. The clock stopped. Batteries, batteries...", 4.0)


func shake_boot() -> void:
	var at := _line[0]
	_g.sfx.play("cloth", at, 6.0, 0.5)
	_g.sfx.play("thud", at, 4.0, 0.7)
	if not in_boot(_p.global_position) or _p.health.dead:
		return
	for h in _p.hands:
		h.let_go()
		h.buzz(1.0, 0.6)
	_p.health.damage(BodyHealth.LEGS[randi() % 2], 26.0, "her old boot")
	_p.health.damage(BodyHealth.Part.THORAX, 12.0, "her old boot")
	if not _p.health.dead:
		_p.knock_down()


# --- Building -------------------------------------------------------------

func _build() -> void:
	var k := Kitchen.K
	_charm = DenGear.console()
	add_child(_charm)
	_charm.position = _hook()
	_charm.rotation.y = PI / 2.0
	_chain = Toon.cord(PackedVector3Array([_hook() + Vector3(0, 0.12, 0.27), _hook() + Vector3(0, 0.3, 0.12), _ring() + Vector3(0.05, 0.0, 0.0), _ring() - Vector3(0.3, 0.02, 0)]), 0.02, Toon.mat(Color("c9d3e0"), 0.004))
	var loop := Toon.mesh(Item._ring(0.13, 0.018), Toon.mat(Color("ffd36a"), 0.006))
	loop.position = _ring()
	_chain.add_child(loop)
	add_child(_chain)
	# The lead she charges it with, down behind the nightstand.
	var back := _origin("den_computer") * Vector3(0.05, -0.12, 0.33)
	_cable = Toon.cord(PackedVector3Array([back, back + Vector3(0.1, -0.02, 0.4), Vector3(TOWER_AT.x * k + 0.3, TOWER_AT.y * k + 0.06, 87.9 * k), Vector3(TOWER_AT.x * k + 0.3, TOWER_AT.y * k - 1.6, 88.3 * k), Vector3(TOWER_AT.x * k + 0.6, 1.0, 88.6 * k)]), 0.03, Toon.mat(Color("ff7fae"), 0.004))
	add_child(_cable)
	# A clock that somebody put on the table and never hung up.
	_clock = Node3D.new()
	_clock.position = (CELLS.clock.at + Vector3(0.75, 0, 0)) * k
	_clock.position.y = 15.0 * k
	_clock.scale = Vector3.ONE * k
	add_child(_clock)
	var part := func(m: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> void:
		m.position = at
		m.rotation = turn
		_clock.add_child(m)
	part.call(Toon.cylinder(1.5, 0.7, Toon.mat(Color("ff7f6e"), 0.05)), Vector3(0, 1.75, 0), Vector3(0, 0, PI / 2.0))
	part.call(Toon.cylinder(1.3, 0.72, Toon.mat(Color("fffaf0"))), Vector3(0.02, 1.75, 0), Vector3(0, 0, PI / 2.0))
	for s: float in [-1.0, 1.0]:
		part.call(Toon.cylinder(0.14, 0.7, Toon.mat(Color("5a4a58"))), Vector3(0, 0.3, s * 0.9), Vector3(s * 0.4, 0, 0))
	for i in 12:
		var a := TAU * i / 12.0
		part.call(Toon.box(Vector3(0.03, 0.22 if i % 3 == 0 else 0.12, 0.06), Toon.mat(Color("5a4a58"))), Vector3(0.38, 1.75 + cos(a) * 1.08, sin(a) * 1.08), Vector3(a, 0, 0))
	part.call(Toon.box(Vector3(0.03, 0.62, 0.1), Toon.mat(Color("3a2c44"))), Vector3(0.4, 1.95, 0.22), Vector3(0.85, 0, 0))
	part.call(Toon.box(Vector3(0.03, 0.9, 0.07), Toon.mat(Color("3a2c44"))), Vector3(0.41, 2.1, -0.24), Vector3(-0.6, 0, 0))
	part.call(Toon.box(Vector3(0.12, 0.4, 0.62), Toon.mat(Color("d8594a"), 0.02)), Vector3(-0.4, 0.75, 0))
	Toon.paint(_clock)
	_hands = Node3D.new()
	_hands.position = Vector3(0.43, 1.75, 0)
	var second := Toon.box(Vector3(0.02, 1.0, 0.035), Toon.mat(Color("e0405a")))
	second.position.y = 0.4
	_hands.add_child(second)
	_clock.add_child(_hands)
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.WORLD
	solid.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 3.3, 3.0) * k
	shape.shape = box
	solid.add_child(shape)
	solid.position = _clock.position + Vector3(0, 1.65 * k, 0)
	add_child(solid)
	# Her electric toothbrush, on the shelf in the cabinet.
	var brush := _brush
	brush.position = Vector3(50.2, Bathroom.SHELF + 0.45, -11.9) * k
	brush.scale = Vector3.ONE * k
	add_child(brush)
	for b: Array in [[Toon.cylinder(0.42, 4.2, Toon.mat(Color("f7f4ff"), 0.03)), 1.2], [Toon.cylinder(0.44, 0.7, Toon.mat(Color("4fd8c0"), 0.03)), 3.3], [Toon.cylinder(0.2, 2.6, Toon.mat(Color("f7f4ff"), 0.02), 0.13), -2.0]]:
		var m: MeshInstance3D = b[0]
		m.rotation.z = PI / 2.0
		m.position.x = b[1]
		brush.add_child(m)
	var bristles := Toon.box(Vector3(0.8, 0.4, 0.34), Toon.mat(Color("8fd3ff"), 0.02))
	bristles.position = Vector3(-3.0, 0.25, 0)
	brush.add_child(bristles)
	Toon.paint(brush)
	# The drawer liner she tips her odds and ends onto.
	_tray = Toon.bevel(Vector3(3.4, 0.06, 4.2) * k, Toon.mat(Color("cbb4e8")), 0.02)
	_tray.position = Vector3(10.0, Bedroom.VANITY + 0.03, 47.5) * k
	add_child(_tray)
	DenGear.seen_from(_charm, 40.0)


## A shelf over the sofa, and a way up to it. Before the furniture of each room is merged.
static func build_room(k: Kitchen) -> void:
	var s := Kitchen.K
	var wood := Toon.room(Toon.Kind.WOOD, Living.WALNUT, Living.WALNUT_DARK)
	var leaf := Toon.room(Toon.Kind.CLOTH, Color("4f9a5a"), Color("7cc46a"), 0.5)
	k.big(Vector3(80, SHELF - 0.6, 90.0), Vector3(28, 0.6, 3.4), wood)
	for x: float in [68.0, 80.0, 92.0]:
		k.deco(Toon.bevel(Vector3(0.5, 1.8, 2.4), wood), Vector3(x, SHELF - 1.5, 90.6))
	# Up the throw to the top of the cushions, and from there up an ivy that nobody waters.
	k.climb(Vector3(82.8, Living.CUSHION + 0.1, 87.06) * s, Vector3(5.2 * s, 8.5 * s, 0.2 * s), Toon.room(Toon.Kind.CLOTH, Color("f2b880"), Color("fff0d8"), 1.1), (Living.CUSHION + 8.6) * s, Vector3(0, 0, 1.3))
	k.climb(Vector3(86.0, 17.8, 88.14) * s, Vector3(1.4 * s, (SHELF - 17.8) * s, 0.22 * s), leaf, SHELF * s, Vector3(0, 0, 1.4))
	k.deco(Toon.cylinder(1.0, 1.6, Toon.room(Toon.Kind.PAINT, Color("d86a5a")), 1.25), Vector3(89.0, SHELF + 0.8, 90.4))
	for i in 11:
		var a := i * 2.4
		var one := Toon.ball(1.0, leaf)
		one.scale = Vector3(0.55, 0.3, 0.45)
		k.deco(one, Vector3(89.0 + cos(a) * 1.1, SHELF + 1.8 + 0.12 * (i % 5), 90.4 + sin(a) * 0.9))
	for i in 9:
		var one := Toon.ball(1.0, leaf)
		one.scale = Vector3(0.34, 0.22, 0.12)
		k.deco(one, Vector3(86.0 + 0.55 * sin(i * 2.1), 18.2 + 0.5 * i, 88.0))
	# What else she finds pretty: two books, a shell and a candle.
	for i in 2:
		k.big(Vector3(68.4 + 1.1 * i, SHELF, 90.4), Vector3(0.9, 3.4 - 0.4 * i, 2.2), Toon.room(Toon.Kind.PAINT, [Color("c84b5f"), Color("33476e")][i]))
	k.deco(Toon.cylinder(0.55, 1.5, Toon.room(Toon.Kind.PAINT, Color("ffd3e2"))), Vector3(72.2, SHELF + 0.75, 90.8))


## The oldest of her boots, kicked under the bed years ago.
static func build_boot(k: Kitchen) -> Smells:
	var old := Smells.new()
	k.add_child(old)
	var leather := Toon.room(Toon.Kind.PAINT, Color("9c8a5e"))
	var lining := Toon.room(Toon.Kind.CLOTH, Color("cdb47c"), Color("a08c5c"), 0.6)
	old._hideout("old boot", BOOT, [1.2, 1.12, 1.06, 1.1, 1.1, 1.05, 0.92, 0.72, 0.36], [1.65, 1.5, 1.42, 1.45, 1.4, 1.25, 1.2, 1.0, 0.5], leather, lining, 1.0, k)
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	old._part(Toon.bevel(Vector3(5.6, 2.2, 0.45), leather), Vector3(-34.6, 1.1, 82.2))
	old._part(Toon.bevel(Vector3(1.7, 1.7, 1.0), leather), Vector3(-37.4, 0.95, 82.4))
	# Mould on the outside, and laces that have come undone.
	for i in 14:
		var spot := Toon.ball(1.0, Toon.room(Toon.Kind.CLOTH, Color(["8fa05a", "b8c08a", "6f7f4a"][i % 3])))
		spot.scale = Vector3(luck.randf_range(0.12, 0.3), 0.05, luck.randf_range(0.12, 0.3))
		old._part(spot, Vector3(-38.0 + luck.randf_range(-0.7, 0.7), 2.05, 75.4 + 0.3 * i) if i < 9 else Vector3(-36.6 + 0.5 * (i - 9), 1.95, 80.9 + luck.randf_range(-0.4, 0.4)))
	for m: Array in [[Vector3(-36.2, 0.12, 74.0), 0.5], [Vector3(-39.9, 0.12, 73.6), -0.7]]:
		var lace := Toon.bevel(Vector3(0.2, 0.16, 3.4), Toon.room(Toon.Kind.CLOTH, Color("c9bfa4"), Color("8f8568"), 0.2))
		lace.rotation.y = m[1]
		old._part(lace, m[0])
	return old


## "I haven't worn these in years." She fishes it out, shakes it and changes her mind.
class OldBoot extends Trick:
	var _h: Heists
	var _t := -1.0
	var _done := false

	func _init(h: Heists) -> void:
		id = "old boot"
		_h = h

	func appeal(her: Friend) -> float:
		return 0.0 if _done or her.kitchen == null or _h.loose.get("den_printer", true) else 0.35

	func begin(her: Friend) -> void:
		_t = -1.0
		_done = true
		var at := _h._line[0]
		her._path = her.kitchen.path(her.body.ground, her.kitchen.lookout(at))

	func tick(her: Friend, dt: float) -> bool:
		var at := _h._line[0]
		if _t < 0.0:
			her._walk(dt, 7.5 * Kitchen.K)
			if not her._path.is_empty():
				return false
			her._face(at, dt)
			if not her._facing(at) or her._swing_foot >= 0:
				return false
			_t = 0.0
			her._crouch_goal = 1.0
			her.say("Didn't I have an old pair under here...?", 4.0)
			return false
		var before := _t
		_t += dt
		her._walk(dt, 0.0)
		her.body.look_at_point = at + Vector3(0, 0.5, 0)
		if before < 4.5 and _t >= 4.5:
			var caught := _h.in_boot(her.player.global_position)
			_h.shake_boot()
			her.say("Something rattles in it. Ew. No." if not caught else ("Oh? OH. Look who's in my boot." if her.hostile else "Eek! There's something ALIVE in it!"), 4.0)
			if caught and her.hostile:
				her.suspicion.last_known = her.player.global_position
				her.suspicion.value = maxf(her.suspicion.value, Suspicion.SEARCH_AT + 15.0)
		return _t > 7.5

	func stop(her: Friend) -> void:
		her._crouch_goal = 0.0
