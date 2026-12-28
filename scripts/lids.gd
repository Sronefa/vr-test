class_name Lids
extends RefCounted
## The dollhouse is a toy, and every roof of it comes off. She takes one by its ridge with her
## left hand, lifts it straight up and keeps it beside her. That leaves her right hand free for
## you. What lies about in the attic goes along with it.

const REACHES := 1.05  # seconds until her fingers are on it
const CLOSES := 0.2
const RISES := 1.5
const CLEAR := 3.4  # metres straight up, before it goes aside
const ASIDE := Vector3(-9.5, 9.5, 7.5)  # from the middle of the bedroom floor to a ridge she holds

var part := ""  # the one she has, or is about to take
var out := 0.0  # 0 in its place, 1 beside her
var haste := 1.0
var _time := 0.0
var _back := false
var _house: Dollhouse
var _game: Node3D
var _f: Friend
var _along: Array[Item] = []  # what lies in it
var _froze: Array[bool] = []


func _init(game: Node3D) -> void:
	_game = game
	_f = game.friend
	_house = game.kitchen.dollhouse


## Off with it. Call it every tick; true once she has it beside her.
func take(which: String, dt: float) -> bool:
	if part != which:
		put_down()
		part = which
		_time = 0.0
		out = 0.0
		if which in ["bedroom", "roof"]:
			_gather(which)
	_back = false
	_time += dt * haste
	if _time < REACHES + CLOSES:
		_f.body.lid_close = smoothstep(REACHES, REACHES + CLOSES, _time)
	elif out == 0.0:
		_game.sfx.play("creak", _house.position + Dollhouse.ridge(part), 4.0, 0.8)
		_game.sfx.play("scrape", _house.position + Dollhouse.ridge(part), -2.0, 1.2)
	if _time >= REACHES + CLOSES:
		out = minf(1.0, out + dt * haste / RISES)
	_place()
	return out >= 1.0


## Back on. True once it sits where it belongs and her hand is empty.
func back(dt: float) -> bool:
	if part == "":
		return true
	if not _back:
		_back = true
	if out > 0.0:
		out = maxf(0.0, out - dt * haste / RISES)
		_place()
		if out == 0.0:
			_game.sfx.play("thud", _house.position + Dollhouse.ridge(part), 0.0, 1.4)
		return false
	put_down()
	return true


## Enough room under it for her other hand.
func clear() -> bool:
	return part != "" and out > 0.45


## At once, wherever it was.
func put_down() -> void:
	if part != "":
		_shift(Vector3.ZERO)
		for i in _along.size():
			if is_instance_valid(_along[i]):
				_along[i].freeze = _froze[i]
	_along.clear()
	_froze.clear()
	part = ""
	out = 0.0
	_time = 0.0
	haste = 1.0
	_f.body.lid = null
	_f.body.lid_close = 0.0


## Straight up first, then over to her side.
func _place() -> void:
	var home := Dollhouse.ridge(part)
	var t := smoothstep(0.0, 1.0, out)
	var by := (ASIDE - home) * smoothstep(0.35, 1.0, t)
	by.y = lerpf(0.0, CLEAR, smoothstep(0.0, 0.5, t)) + (ASIDE.y - home.y - CLEAR) * smoothstep(0.4, 1.0, t)
	_shift(by)
	_f.body.lid_along = Dollhouse.along(part)
	_f.body.lid = _house.position + home + by


func _shift(by: Vector3) -> void:
	var step: Vector3 = by - _house.lifted.get(part, Vector3.ZERO)
	_house.lift(part, by)
	if step != Vector3.ZERO:
		for i in _along:
			if is_instance_valid(i) and i.holder == null:
				i.global_position += step


## Only the attic has things lying in it that would fall. Under the roof alone they stay.
func _gather(which: String) -> void:
	if which == "roof":
		return
	for i: Variant in _game._items:
		if is_instance_valid(i) and i.holder == null and _house.room_at(i.global_position) == "attic":
			_along.append(i)
			_froze.append(i.freeze)
			i.freeze = true
