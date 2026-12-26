class_name DenGuard
extends Node3D
## What you can put up against her once she knows where you live: a bottle cap for a door, mint
## against the smell, and beads on a thread that rattle when she comes. In metres from
## Kitchen.HOME.

const HINGE := Vector3(DenRoom.EAST - 0.16, 0, 1.42)
const WIDE := 1.34  # half the door
const AJAR := 1.75  # you are this near and it opens
const WARNS := 17.0  # layout units between her feet and your hole
const QUIET := 25.0  # seconds until the beads say it again
const MINT := 0.45  # what is left of a smell

var game: Node3D
var door := false
var beads := false
var _p: Player
var _leaf := Node3D.new()
var _open := 0.0
var _shake := 0.0
var _string := Node3D.new()
var _swing := 0.0
var _next := 0.0
var _rest := 0.0
var _told := false


func setup(g: Node3D) -> void:
	game = g
	_p = g.player
	position = Kitchen.HOME
	var cap := Node3D.new()
	DenThings.lid(cap)
	Toon.paint(cap)
	cap.scale = Vector3(WIDE, 1.0, WIDE - 0.1)
	cap.basis = Basis(Vector3.BACK, PI / 2.0) * cap.basis
	cap.position = Vector3(0, WIDE - 0.1, -WIDE - 0.04)
	_leaf.add_child(cap)
	for y: float in [0.8, 1.7]:
		_leaf.add_child(Toon.cord(PackedVector3Array([Vector3(0.1, y, 0.12), Vector3(-0.08, y, -0.1), Vector3(0.0, y - 0.04, -0.3)]), 0.03, Toon.mat(Color("f1e6dc"), 0.006), 5))
	_leaf.position = HINGE
	add_child(_leaf)
	_string.position = Vector3(DenRoom.EAST + 1.9, 0.62, 0)
	var line := PackedVector3Array()
	for n in 13:
		var z := (n / 12.0 - 0.5) * 3.6
		line.append(Vector3(0, -0.14 * (1.0 - pow(z / 1.8, 2.0)), z))
	_string.add_child(Toon.cord(line, 0.014, Toon.mat(Color("f1e6dc"), 0.004), 4))
	for n in 5:
		var at := line[2 + 2 * n]
		_string.add_child(Toon.ball(0.13, Toon.mat([Color("4fd8ff"), Color("ff7fb8"), Color("ffd23f")][n % 3], 0.008)))
		(_string.get_child(-1) as Node3D).position = at - Vector3(0, 0.12, 0)
	Toon.paint(_string)
	add_child(_string)
	Toon.by_lamp(self)
	clear()


func clear() -> void:
	door = false
	beads = false
	_open = 0.0
	_told = false
	_show()


func to_dict() -> Dictionary:
	return {"door": door, "beads": beads}


func from_dict(d: Dictionary) -> void:
	clear()
	door = d.get("door", false)
	beads = d.get("beads", false)
	_show()


func _show() -> void:
	_leaf.visible = door
	_string.visible = beads


## Neither light nor noise gets out.
func shut() -> bool:
	return door and _open < 0.3


func tick(dt: float) -> void:
	_string.visible = beads and not game.nest.plug.cork
	_shake = move_toward(_shake, 0.0, dt * 2.5)
	if door:
		var far := Vector2(to_local(_p.global_position).x - DenRoom.EAST, to_local(_p.global_position).z).length()
		var goal := 1.0 if far < AJAR and not game.nest.blocked() else 0.0
		if goal > 0.0 and _open == 0.0:
			game.sfx.play("scrape", _leaf.global_position, -12.0, 1.4)
		_open = move_toward(_open, goal, dt * 1.4)
		_leaf.rotation.y = -1.75 * smoothstep(0.0, 1.0, _open) + 0.09 * sin(_shake * 38.0) * _shake
	else:
		_hang_door(dt)
	if beads:
		_listen(dt)
	else:
		_tie_beads()


## A cap that you let go of near the hole goes up in it.
func _hang_door(dt: float) -> void:
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.kind != "nest_lid" or i.holder != null or i.is_queued_for_deletion():
			continue
		var at := to_local(i.global_position)
		if absf(at.x - DenRoom.EAST) > 1.7 or absf(at.z) > 1.6 or i.linear_velocity.length() > 0.6 and not i.freeze:
			continue
		_rest += dt
		if _rest < 0.4:
			return
		_rest = 0.0
		i.queue_free()
		door = true
		_open = 1.0
		_show()
		game.sfx.play("plug", _leaf.global_position, 2.0, 0.6)
		game.hint("A door! It opens for you and nobody else.\nNo light gets out, and she has to knock first.", 6.0)
		return
	_rest = 0.0


## A bead in one hand, thread in the other, by the way out, and the trigger.
func _tie_beads() -> void:
	var has := {}
	var pulls := false
	for h in _p.hands:
		if h.item == null:
			return
		has[h.item.kind] = h
		pulls = pulls or game.den.decor.pulls(h)
	if not (has.has("bead") and has.has("thread")):
		return
	var at := to_local(_p.global_position)
	if Vector2(at.x - DenRoom.EAST - 1.0, at.z).length() > 3.0:
		return
	if not _told:
		_told = true
		game.hint("Thread and a bead: pull the trigger to hang them\nacross your doorstep. They rattle when she comes.", 5.0)
	if not pulls:
		return
	for h: Hand in has.values():
		var i: Item = h.drop(Vector3.ZERO)
		i.queue_free()
		h.buzz(0.6, 0.1)
	beads = true
	_show()
	game.sfx.play("beads", _string.global_position, 0.0)
	game.hint("An alarm. It hears her before you do.", 4.0)


func _listen(dt: float) -> void:
	_swing = move_toward(_swing, 0.0, dt * 0.7)
	_string.rotation.x = 0.06 * sin(_swing * 40.0) * _swing
	_string.position.y = 0.62 + 0.04 * sin(_swing * 61.0) * _swing
	_next -= dt
	var her: Friend = game.friend
	if _next > 0.0 or her.away or her.in_bed() or her._speed < 0.5:
		return
	var far := Wits.door_of(null, Kitchen.HOME).distance_to(her.body.ground) / Kitchen.K
	if far > WARNS:
		return
	_next = QUIET
	_swing = 1.0
	game.sfx.play("beads", _string.global_position, 2.0)
	if Kitchen.in_hole(_p.global_position, 0.0):
		for h in _p.hands:
			h.buzz(0.3, 0.15)


## She taps against it. In the end it falls in.
func knock() -> void:
	_shake = 1.0
	game.sfx.play("thud", _leaf.global_position, 0.0, 1.5)


func fall() -> void:
	if not door:
		return
	door = false
	_show()
	game.sfx.play("thud", _leaf.global_position, 0.0, 0.6)
	var i: Item = game._add_item("nest_lid", to_global(Vector3(DenRoom.EAST - 2.4, 0.5, 0.9)))
	i.rotation.y = 0.4


## How much of a smell gets through, with mint on the wall.
func fresh() -> float:
	return MINT if not mints().is_empty() else 1.0


func mints() -> Array:
	return get_tree().get_nodes_in_group("items").filter(func(i: Item) -> bool:
		return i.kind == "nest_mint" and i.uses > 0 and DenDecor.hung(i) and Kitchen.in_hole(i.global_position, 0.0))


## Leaves wilt.
func slept() -> void:
	for i: Item in mints():
		i.uses -= 1
		if i.uses <= 0:
			i.queue_free()
			game.hint("Your mint leaf has withered.", 4.0)
