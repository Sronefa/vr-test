class_name BigPad
extends Node3D
## The controller she left on the living room floor. Jump on the big button and her console
## starts, with the television. She comes to switch it off, and as long as it is on she can
## hardly hear you. After a few times she wonders who presses it. See ConsoleTrick.

const AT := Vector3(79.6, 0, 46)  # layout units
const CONSOLE := Vector3(64.6, 7.45, 37)
const BUTTON := Vector3(-2.45, 1.6, -0.25)  # from AT
const WIDE := 0.5  # of the button, its radius
const TALL := 0.2
const FORCE := 1.6  # metres a second: you have to jump
const RUNS := 75.0  # seconds, if nobody comes

var on := 0.0  # seconds it still runs
var since := 0.0
var presses := 0  # in this run, those that did something
var _down := 0.0
var _speed := 0.0
var _told := 0.0
var _cap: MeshInstance3D
var _lamp := StandardMaterial3D.new()
var _light: MeshInstance3D


static func build(k: Kitchen) -> void:
	var pad := Toon.thing("controller")
	k.deco(pad, AT)
	k.shell(pad)
	k._keep_off(AT.x - 3.4, AT.z - 1.7, 6.8, 3.4)
	# The cable comes out in an arch, then runs to the console. The arch is the way up.
	var dark := Living._paint(Color("33284a"))
	var line: Array[Vector3] = [Vector3(0, 1.0, -0.55), Vector3(0, 1.5, -0.95), Vector3(0, 1.45, -1.35), Vector3(0.05, 0.8, -1.6), Vector3(0.1, 0.14, -1.9)]
	for i in 9:
		line.append(Vector3(-0.2 - 1.75 * i, 0.12, -2.6 - 0.45 * i + 0.8 * sin(i * 1.3)))
	line.append(Vector3(-15.0, 0.12, -6.0))
	for i in line.size() - 1:
		var bit := Toon.cylinder(0.12, line[i].distance_to(line[i + 1]) + 0.08, dark)
		bit.basis = Basis(Quaternion(Vector3.UP, (line[i + 1] - line[i]).normalized()))
		k.deco(bit, AT + (line[i] + line[i + 1]) / 2.0)
	k.climb((AT + Vector3(0, 0, -1.3)) * Kitchen.K, Vector3(0.9, 1.5, 0.9) * Kitchen.K, null, 1.45 * Kitchen.K, Vector3(0, 0, 1.6))


func _ready() -> void:
	_cap = Toon.cylinder(WIDE, TALL, Living._paint(Color("ff9a3c")), WIDE * 0.86)
	_cap.scale *= Kitchen.K
	add_child(_cap)
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.WORLD
	solid.collision_mask = 0
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = WIDE * 0.9 * Kitchen.K
	round_.height = TALL * Kitchen.K
	shape.shape = round_
	solid.position = (AT + BUTTON + Vector3(0, TALL / 2.0, 0)) * Kitchen.K
	solid.add_child(shape)
	add_child(solid)
	_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light = Toon.box(Vector3(0.9, 0.12, 0.08), _lamp)
	_light.scale *= Kitchen.K
	_light.position = (CONSOLE + Vector3(1.6, 0.0, 1.82)) * Kitchen.K
	add_child(_light)
	settle()


func settle() -> void:
	on = 0.0
	since = 0.0
	presses = 0
	_down = 0.0
	_show()


func button() -> Vector3:
	return (AT + BUTTON + Vector3(0, TALL, 0)) * Kitchen.K


func tick(dt: float, player: Player, sofa: Sofa, lounge: Lounge, sfx: Sfx) -> void:
	_told -= dt
	var gap := player.global_position - button()
	var there := Vector2(gap.x, gap.z).length() < (WIDE + 0.1) * Kitchen.K and absf(gap.y) < 0.2 \
			and player.is_on_floor() and not player.held
	if there and _speed > FORCE and _down < 0.2:
		_press(player, sofa, lounge, sfx)
	elif there and _told <= 0.0 and on <= 0.0:
		_told = 12.0
		player.hinted.emit("You are too light for the button. Jump!")
	_speed = -player.velocity.y if not player.is_on_floor() else 0.0
	_down = move_toward(_down, 0.0, dt * 1.4)
	if on > 0.0:
		since += dt
		on -= dt
		if on <= 0.0:
			off(lounge, sfx)
	_show()


func _press(player: Player, sofa: Sofa, lounge: Lounge, sfx: Sfx) -> void:
	_down = 1.0
	sfx.play("crack", button(), -6.0, 0.55)
	for h in player.hands:
		h.buzz(0.8, 0.35)
	if on > 0.0 or sofa.phase == Sofa.Phase.WATCHING or lounge.tv:
		return
	on = RUNS
	since = 0.0
	presses += 1
	lounge.switch_tv(true)
	sfx.play("zap", CONSOLE * Kitchen.K, -2.0, 0.45)
	sfx.play("buzz", CONSOLE * Kitchen.K, 0.0, 0.6)
	player.noise.emit(CONSOLE * Kitchen.K, 0.7)
	player.hinted.emit("Her console starts.\nShe will come, and she can hardly hear you now.")


func off(lounge: Lounge, sfx: Sfx) -> void:
	on = 0.0
	lounge.switch_tv(false)
	sfx.play("crack", CONSOLE * Kitchen.K, -6.0, 0.8)
	_show()


func _show() -> void:
	_cap.position = (AT + BUTTON + Vector3(0, TALL * (0.5 - 0.7 * _down), 0)) * Kitchen.K
	_lamp.albedo_color = Color("59ff9c") if on > 0.0 else Color("ff5a3c")
