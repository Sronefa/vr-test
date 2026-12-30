class_name Phone
extends StaticBody3D
## Her phone, as big as a car park. It lies on the table until she wants it back.
## The four digits of its code are on scraps of paper around the house.

signal ordered

const SIZE := Vector3(3.4, 0.2, 7.0)  # layout units
const PLACE := Vector3(4.5, 15, 8)
const LOCKED_OUT := 45.0
## Where the scraps lie, and in which direction you read them.
const SCRAPS := [Vector3(30, 0, -26), Vector3(16.5, 18, -28), Vector3(51.5, 9.42, -12), Vector3(47, 0, -12)]

var code := "0000"
var open := false
var here := true
var typed := ""
var page := ""
var _tries := 0
var _locked := 0.0
var _left := 120.0
var _down := {}  # keys that are being touched
var _keys: Array[Dictionary] = []
var _screen := Label3D.new()
var _notes: Array[Label3D] = []
var _glow: StandardMaterial3D


func _init() -> void:
	var k := Kitchen.K
	position = PLACE * k
	collision_layer = Layers.WORLD
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE * k
	shape.shape = box
	shape.position.y = SIZE.y * k / 2.0
	add_child(shape)
	var case := Toon.bevel(SIZE * k, Toon.room(Toon.Kind.PAINT, Color("ff9eb5")), 0.08 * k)
	case.position = shape.position
	add_child(case)
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color("232a5c")
	var glass := Toon.box(Vector3(SIZE.x - 0.3, 0.01, SIZE.z - 0.5) * k, _glow)
	glass.position.y = SIZE.y * k + 0.01
	add_child(glass)
	var order := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "<", "0", "OK"]
	for i in order.size():
		@warning_ignore("integer_division")
		var at := Vector3((i % 3 - 1) * 1.0, SIZE.y, -0.4 + (i / 3) * 1.0) * k + Vector3(0, 0.03, 0)
		var pad := StandardMaterial3D.new()
		pad.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pad.albedo_color = Color("46508f")
		var tile := Toon.box(Vector3(0.86 * k, 0.02, 0.86 * k), pad)
		tile.position = at
		add_child(tile)
		var name_ := _text(order[i], 0.012)
		name_.position = at + Vector3(0, 0.03, 0)
		add_child(name_)
		_keys.append({key = order[i], pos = at, mat = pad})
	_screen = _text("", 0.0125)
	_screen.position = Vector3(0, SIZE.y * k + 0.05, -2.0 * k)
	add_child(_screen)


func _text(what: String, size: float) -> Label3D:
	var l := Label3D.new()
	l.text = what
	l.font_size = 64
	l.pixel_size = size * Kitchen.K / 2.85
	l.outline_size = 8
	l.rotation.x = -PI / 2.0
	return l


## Scraps of paper with a digit each.
func lay_scraps(kitchen: Node3D) -> void:
	for i in 4:
		var paper := Toon.box(Vector3(1.1, 0.01, 0.8) * Kitchen.K, Toon.room(Toon.Kind.PAPER, Color("fff07a")))
		paper.position = SCRAPS[i] * Kitchen.K + Vector3(0, 0.03, 0)
		kitchen.add_child(paper)
		var note := _text("", 0.0095)
		note.modulate = Color("3a2540")
		note.outline_size = 0
		note.position = paper.position + Vector3(0, 0.03, 0)
		kitchen.add_child(note)
		_notes.append(note)


func reset(new_code: String) -> void:
	code = new_code
	open = false
	typed = ""
	page = ""
	_tries = 0
	_locked = 0.0
	_left = 120.0
	show_up(true)
	for i in 4:
		var row := ["_", "_", "_", "_"]
		row[i] = code[i]
		_notes[i].text = "phone\n" + " ".join(row)


func show_up(on: bool) -> void:
	here = on
	visible = on
	collision_layer = Layers.WORLD if on else 0


func tick(dt: float, player: Player, friend: Friend, schedule: Callable) -> void:
	_left -= dt
	# She takes it along, and brings it back, only when she passes the table.
	var near := not friend.away and friend.body.ground.distance_to(position * Vector3(1, 0, 1)) < 18.0 * Kitchen.K
	if _left <= 0.0 and near and friend.enabled and friend.state == Friend.State.ROUTINE:
		_left = randf_range(60.0, 140.0) if here else randf_range(100.0, 200.0)
		if here:
			friend.say("There it is.")
			open = false
			page = ""
			typed = ""
		show_up(not here)
	if not here:
		return
	_locked = maxf(0.0, _locked - dt)
	for key: Dictionary in _keys:
		var touched := _touched(key.pos, player)
		if touched and not _down.has(key.key):
			_press(key.key, player)
		if touched == _down.has(key.key):
			continue
		if touched:
			_down[key.key] = true
		else:
			_down.erase(key.key)
		key.mat.albedo_color = Color("8f9cff") if touched else Color("46508f")
	_screen.text = _show(schedule)
	_glow.albedo_color = Color("7a2038") if _locked > 0.0 else (Color("2f6f6a") if open else Color("232a5c"))


func _touched(at: Vector3, player: Player) -> bool:
	for h in player.hands:
		var p := to_local(h.global_position) - at
		if player.flat:
			# On a computer: look at a key and click.
			if not h.gripping:
				continue
			var eye := to_local(player.head())
			var dir := -player.camera.global_basis.z
			if dir.y > -0.05:
				continue
			p = eye + dir * ((at.y - eye.y) / dir.y) - at
		if absf(p.x) < 0.43 * Kitchen.K and absf(p.z) < 0.43 * Kitchen.K and p.y > -0.2 and p.y < 0.16:
			return true
	return false


func _press(key: String, player: Player) -> void:
	player.sfx.play("pop", player.head(), -10.0, 1.3)
	for h in player.hands:
		h.buzz(0.4, 0.04)
	if _locked > 0.0:
		return
	if open:
		page = {"1": "today", "2": "order", "<": ""}.get(key, page)
		if page == "order" and key == "OK":
			page = "ordered"
			ordered.emit()
		return
	if key == "<":
		typed = typed.left(-1)
	elif key != "OK":
		typed = (typed + key).left(4)
	elif typed == code:
		open = true
	else:
		typed = ""
		_tries += 1
		if _tries % 3 == 0:
			_locked = LOCKED_OUT
			player.sound("wrong code", global_position, 0.8)
			player.sfx.play("buzz", global_position, 6.0)


func _show(schedule: Callable) -> String:
	if _locked > 0.0:
		return "WRONG CODE\nwait %d s" % ceili(_locked)
	if not open:
		return "LOCKED\n" + " ".join((typed + "____").left(4).split(""))
	match page:
		"today": return schedule.call()
		"order": return "ORDER SNACKS?\nOK = yes\nthey come tomorrow"
		"ordered": return "ORDERED\nthanks for shopping!"
	return "HELLO CUTIE\n1  her plans\n2  order snacks"
