class_name Punishments
extends Owning
## What losing costs, and what being annoying costs: a night in the ice tray, a ride in
## the shaker, an afternoon on the flypaper, or a guess between two closed fists.

const LIST := ["ice", "shaker", "flypaper"]
const ALL := ["ice", "shaker", "flypaper", "fists"]
const THREATS := {
	"ice": ["You need to cool off. The freezer has room.", "One small ice cube, coming up."],
	"shaker": ["Do you know what a maraca is? You will.", "In the box. Let's hear how you rattle."],
	"flypaper": ["Flies get flypaper. So do you.", "Stay. No, really. Stay."],
	"fists": ["Pick a hand. One has a treat. One doesn't.", "Left or right? Think hard. It won't help."],
}
const BOX := {"ice": Vector2(1.3, 1.3), "shaker": Vector2(1.05, 1.05)}  # half the size of the room
const NIGHT := 70.0  # seconds in the freezer
const FREEZES := 45.0  # seconds until someone who lies still starts to die of it
const SHAKES := 6
const BRACE := 1.3  # seconds between the tilt and the blow
const TEAR := 9.0  # metres of pulling to get off the flypaper
const AFTERNOON := 45.0

var braced := 0
var torn := 0.0
var contents: Array[String] = ["", ""]  # left and right fist
var _box: Node3D
var _tilt := Vector3.ZERO
var _choice := 0.0
var _side := 0
var _opened := -1.0


func acts() -> Array:
	return ALL


func lines(what: String) -> Array:
	return THREATS[what]


func possible(_what: String) -> bool:
	return true


func start(what: String) -> void:
	_step = 0
	braced = 0
	torn = 0.0
	_choice = 0.0
	_side = 0
	_opened = -1.0
	match what:
		"ice", "shaker":
			if Captivity.hurry:
				_c._clear_walls()
				_p.put(Kitchen.DOLLHOUSE + Vector3(0, 0.05, 0), PI)
			if _box == null:
				build_box(what)
			_box.get_node("Lid").visible = true
			_c._let_go()
			_c._room(Kitchen.DOLLHOUSE, BOX[what], 3.0)
		"flypaper":
			_stick_down()
		"fists":
			_offer()


func clear() -> void:
	super()
	if _box != null:
		_box.queue_free()
		_box = null
	_p.glued = false
	_game.sfx.muffle(0.0)
	_p.fx.set_layer("cold", 0.0)


func run(what: String, dt: float) -> void:
	match what:
		"ice": _run_ice(dt)
		"shaker": _run_shaker(dt)
		"flypaper": _run_flypaper(dt)
		"fists": _run_fists(dt)


func mock(_dt: float) -> void:
	pass


## A small closed room of one material, where the dollhouse was.
func build_box(what: String) -> void:
	_c._clear_walls()
	_game.kitchen.dollhouse.visible = false
	var half: Vector2 = BOX[what]
	_box = Node3D.new()
	_box.position = Kitchen.DOLLHOUSE
	_c.add_child(_box)
	var ice := what == "ice"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("bfe3f5") if ice else Color("c79a63")
	var dark := mat.duplicate() as StandardMaterial3D
	dark.albedo_color = Color("93c4e2") if ice else Color("a87b48")
	for s: float in [-1.0, 1.0]:
		for turn in 2:
			var wall := Toon.box(Vector3(half.x * 2.0 + 0.4, 3.0, 0.1), mat if turn == 0 else dark)
			wall.position = Vector3(0, 1.5, s * (half.y + 0.05)) if turn == 0 else Vector3(s * (half.x + 0.05), 1.5, 0)
			wall.rotation.y = 0.0 if turn == 0 else PI / 2.0
			_box.add_child(wall)
	for y: float in [0.03, 3.0]:
		var lid := Toon.box(Vector3(half.x * 2.0 + 0.4, 0.05, half.y * 2.0 + 0.4), dark if y < 1.0 else mat)
		lid.position.y = y
		if y > 1.0:
			lid.name = "Lid"
			lid.visible = false  # until you are in
		_box.add_child(lid)
	var white := Toon.mat(Color("f4fbff") if ice else Color("e9cfa4"))
	if ice:
		_frost(half, white)
	for i in 14:
		# Frost and icicles, or the ribs of the cardboard.
		var a := randf() * 4.0
		var along := randf_range(-0.9, 0.9)
		var on := Vector3(along * half.x, 0, half.y - 0.02).rotated(Vector3.UP, floorf(a) * PI / 2.0)
		if ice:
			var spike := Toon.cylinder(0.05, randf_range(0.2, 0.8), white, 0.0)
			spike.rotation.x = PI
			spike.position = on + Vector3(0, 2.9 - (spike.mesh as CylinderMesh).height / 2.0, 0)
			_box.add_child(spike)
		else:
			var rib := Toon.box(Vector3(0.03, 2.9, 0.03), white)
			rib.position = on + Vector3(0, 1.5, 0)
			_box.add_child(rib)
	Layers.in_blur(_box, 2.0)


## Snow in the corners, frost creeping up the walls and the ridges of the tray.
func _frost(half: Vector2, white: Material) -> void:
	var rime := Toon.room(Toon.Kind.PAPER, Color("dff2fb"), Color("b4daee"))
	for turn in 4:
		var side := Basis(Vector3.UP, turn * PI / 2.0)
		for i in 9:
			var high := randf_range(0.1, 0.5) + 0.5 * absf(i - 4.0) / 4.0
			var patch := Toon.ball(1.0, white if i % 3 == 0 else rime)
			patch.scale = Vector3(randf_range(0.16, 0.34), high, 0.05)
			patch.position = side * Vector3((i - 4.0) / 4.0 * half.x, high * 0.4, half.y)
			patch.basis = side * patch.basis
			_box.add_child(patch)
		var corner := Toon.ball(1.0, white)
		corner.scale = Vector3(0.4, 0.28, 0.4)
		corner.position = side * Vector3(half.x, 0.05, half.y)
		_box.add_child(corner)
		var edge := Toon.box(Vector3(0.07, 3.0, 0.07), rime)
		edge.position = side * Vector3(half.x, 1.5, half.y)
		_box.add_child(edge)
		var rail := Toon.box(Vector3(half.x * 2.0, 0.09, 0.1), rime)
		rail.position = side * Vector3(0, 1.75, half.y)
		rail.basis = side
		_box.add_child(rail)


## Keep moving. Warm hands go first.
func _run_ice(dt: float) -> void:
	_game.sfx.muffle(0.5)
	var warm := clampf(_p.motion() * 2.0 + _p.hand_speed() * 0.35, 0.0, 1.0)
	_p.cold = clampf(_p.cold + (1.0 - warm * 1.7) * dt / FREEZES + dt / Player.WARMS_UP, 0.0, 1.0)
	_p.health.use_stamina(1.5 * warm * dt)
	_p.fx.set_layer("cold", 0.15 + 0.45 * _p.cold, Color(0.55, 0.75, 0.95))
	if _c.time - dt < 5.0 and _c.time >= 5.0:
		_game.hint("Your hands are going numb.\nKeep moving, or you won't wake up.", 6.0)
	if _p.cold >= 1.0 and int(_c.time - dt) != int(_c.time):
		_p.health.damage(BodyHealth.Part.THORAX, 5.0, "frozen in an ice tray")
	if _c.time > NIGHT and not _p.health.dead:
		_f.say("Rise and shine! Oh, look, it still moves.", 4.0)
		_c._finish(-0.1, -0.5)


## The room tilts one way, then slams the other. Your view never moves, only the walls.
func _run_shaker(dt: float) -> void:
	if _c.time < 4.0:
		return
	var beat := fmod(_c.time - 4.0, BRACE + 0.9)
	var number := int((_c.time - 4.0) / (BRACE + 0.9))
	if number >= SHAKES:
		_f.say("Hm. It stopped rattling.", 3.5)
		_c._finish(-0.35, -0.5)
		return
	if number != _step or _tilt == Vector3.ZERO:
		_step = number
		_tilt = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 0.16
		_game.sfx.play("slap", _p.head(), -8.0, 0.4)
		if number == 0:
			_game.hint("Brace: press both hands against the walls.", 4.0)
	var lean := smoothstep(0.0, BRACE, beat)
	var after := maxf(0.0, beat - BRACE)
	var slam := -1.6 * exp(-5.0 * after) * cos(after * 30.0) if after > 0.0 else lean
	_box.rotation = Vector3(_tilt.z, 0, -_tilt.x) * slam
	_box.position = Kitchen.DOLLHOUSE + _tilt * slam * 1.5
	if beat >= BRACE and beat - dt < BRACE:
		_game.sfx.play("thud", _p.head(), 8.0, 1.5)
		var held := bracing()
		for h in _p.hands:
			h.buzz(1.0, 0.5)
		if held:
			braced += 1
			_p.health.damage(BodyHealth.Part.L_ARM + randi() % 2, 5.0, "the shaker")
		else:
			# Not a limb that is crushed already, or the blow would cost you nothing.
			var limbs := range(BodyHealth.Part.L_ARM, BodyHealth.Part.L_ARM + 4).filter(func(l: int) -> bool: return _p.health.hp[l] > 0.0)
			var limb: int = BodyHealth.Part.L_ARM + randi() % 4 if limbs.is_empty() else limbs.pick_random()
			_p.health.damage(limb, 22.0, "the shaker")
			_p.knock_down()
			if randf() < 0.45 and not _p.health.fractured[limb]:
				_p.health.break_bone(limb)
				_game.sfx.play("crack", _p.head(), 2.0)


## Arms spread, both hands on the cardboard.
func bracing() -> bool:
	if _p.flat:
		return Input.is_key_pressed(KEY_E)
	var apart := _p.hands[0].global_position.distance_to(_p.hands[1].global_position)
	return apart > 0.95 and _p.hands.all(func(h: Hand) -> bool:
		return absf(h.global_position.y - _p.head().y) < 0.7)


func _stick_down() -> void:
	_c._clear_walls()
	var at := Captivity.LAY * Kitchen.K
	if Captivity.hurry:
		_p.put(at + Vector3(0, 0.1, 0), PI / 2.0)
	else:
		_c._let_go()
	_box = Node3D.new()
	_box.position = at
	_c.add_child(_box)
	var strip := Toon.box(Vector3(5.0, 0.05, 22.0), Toon.mat(Color("e2a63b"), 0.02))
	strip.position.y = 0.03
	_box.add_child(strip)
	for i in 9:
		var gloss := Toon.cylinder(randf_range(0.2, 0.7), 0.01, Toon.mat(Color("f7d27a")))
		gloss.position = Vector3(randf_range(-2.0, 2.0), 0.065, randf_range(-9.0, 9.0))
		gloss.scale.z = randf_range(1.0, 2.5)
		_box.add_child(gloss)
	# You are not the first.
	for z: float in [-5.0, 3.5]:
		var fly := Node3D.new()
		fly.position = Vector3(randf_range(-1.2, 1.2), 0.45, z)
		fly.rotation = Vector3(0.2, randf() * TAU, 2.4)
		for part: Array in [[Vector3.ZERO, 0.5, Color("2c2f3a")], [Vector3(0, 0.05, -0.65), 0.34, Color("7a2330")]]:
			var lump := Toon.ball(part[1], Toon.mat(part[2], 0.02))
			lump.position = part[0]
			fly.add_child(lump)
		_box.add_child(fly)
	_p.glued = true
	_p._set_prone(true, Vector3.FORWARD)
	if Captivity.hurry:
		_f.stage(at + Vector3(-9.0 * Kitchen.K, 0, -2.0 * Kitchen.K), at, 0.3)


## Tearing loose takes skin with it. Waiting takes the day.
func _run_flypaper(dt: float) -> void:
	if _c.time < 3.0:
		return
	if _c.time - dt < 3.0:
		_game.hint("Pull your sleeves free, and leave some skin,\nor wait until she comes back.", 6.0)
	_game.clock += dt * 7.0  # the hours crawl by
	if int((_c.time - dt) / 9.0) != int(_c.time / 9.0):
		_game.sfx.play("buzz", _box.global_position + Vector3(0, 0.4, 3.5), -10.0)
	var pull := _p.hand_speed() if not _p.flat else (1.5 if Input.is_key_pressed(KEY_E) else 0.0)
	if pull > 0.6:
		var before := torn
		torn = minf(1.0, torn + minf(pull, 2.5) * dt / TEAR)
		for h in _p.hands:
			h.buzz(0.4, 0.04)
		if int(before * 5.0) != int(torn * 5.0):
			var limb: int = [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG, BodyHealth.Part.STOMACH][randi() % 5]
			_p.health.damage(limb, 8.0, "flypaper")
			_game.sfx.play("slap", _p.head(), -2.0, 1.5)
	if torn >= 1.0:
		_f.say("Eww, you left some of you behind.", 4.0)
		_c._finish(-0.3, -0.3)
	elif _c.time > AFTERNOON:
		_p.health.damage(BodyHealth.Part.STOMACH, 6.0, "being peeled off")
		_f.say("Still here? Good. Hold on, this will sting.", 4.0)
		_c._finish(0.1, -0.5)


# --- Which finger ---------------------------------------------------------

## Two fists outside the window. Both can be bad. Both are never good.
func _offer() -> void:
	contents = ["treat", "punishment"]
	if randf() < 0.5:
		contents.reverse()
	var way := _c.asked_for()
	if way == "both" or way == "" and randf() < 0.2 + 0.3 * _c.anger:
		contents = ["punishment", "punishment"]
	_box = Node3D.new()
	_box.position = Kitchen.DOLLHOUSE + Vector3(0, 0, 3.6)
	_c.add_child(_box)
	for side: float in [-1.0, 1.0]:
		_box.add_child(_fist(side))


func _fist(side: float) -> Node3D:
	var out := Node3D.new()
	var skin := Toon.mat(Color("f7cdb4"), 0.02)
	var lump := func(at: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
		var m := Toon.ball(1.0, skin)
		m.scale = size
		m.position = at
		m.rotation = turn
		out.add_child(m)
	lump.call(Vector3(0, 0, 0.25), Vector3(1.0, 0.8, 0.95))
	for i in 4:
		# Folded fingers: the knuckle, then the part that tucks in below it.
		var x := side * (0.7 - 0.45 * i)
		var small := 0.88 if i == 3 else 1.0
		lump.call(Vector3(x, 0.3, -0.5), Vector3(0.27, 0.4, 0.5) * small, Vector3(-0.35, 0, 0))
		lump.call(Vector3(x, -0.12, -0.78), Vector3(0.25, 0.42, 0.27) * small)
	lump.call(Vector3(side * 0.4, -0.45, -0.9), Vector3(0.72, 0.25, 0.27), Vector3(0, side * 0.25, side * -0.3))
	var wrist := Toon.cylinder(0.62, 2.4, skin, 0.7)
	wrist.rotation.x = PI / 2.0
	wrist.position.z = 1.9
	out.add_child(wrist)
	out.position = Vector3(side * 1.6, 1.3, 0)
	return out


## Go and stand in front of one. She waits.
func _run_fists(dt: float) -> void:
	_f.body.look_at_point = _p.head()
	if _opened >= 0.0:
		_opened += dt
		var fist := _box.get_child(_side) as Node3D
		fist.rotation.x = lerpf(0.0, -1.2, smoothstep(0.0, 0.8, _opened))
		if _opened > 1.5:
			var bad := contents[_side] == "punishment"
			_f.say(("Aww. It's the bad one. What a shame~" if contents[1 - _side] == "treat" else "Wrong! They were both wrong.") if bad else "Lucky. Eat up.", 4.0)
			_c._finish(-0.3, 0.0)
			if bad:
				_c.next = (LIST + ["snot", "squeeze"])[randi() % 5]
				_c.alone_for = 8.0
			elif _c.place == "dollhouse":
				_game._add_item("cheese", Kitchen.DOLLHOUSE + Vector3(0, 0.8, 1.2))
		return
	if _c.time < 4.5:
		return
	if _c.time - dt < 4.5:
		_game.hint("Go to the hand you pick, left or right.", 5.0)
	var off := _p.global_position.x - Kitchen.DOLLHOUSE.x
	var side := 0 if off < -0.7 else (1 if off > 0.7 else -1)
	_choice = _choice + dt if side == _side and side >= 0 else 0.0
	_side = maxi(side, 0) if side >= 0 else _side
	if _c.time > 25.0:
		_side = randi() % 2
		_f.say("Too slow. I'll pick for you.", 2.0)
		_opened = 0.0
	elif _choice > 2.0:
		_opened = 0.0
