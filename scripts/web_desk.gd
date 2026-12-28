class_name WebDesk
extends Node3D
## The matchbox in front of the television with your printed keyboard and mouse on it, and
## the real browser that they open on the computer. You type with your fingertips. Hold the
## mouse with the grip and slide it: the trigger clicks, and either stick scrolls.

const AT := Vector3(-2.0, 0.0, -3.5)  # in the dollhouse, between the sofa and the television
const TOP := Vector3(1.0, 0.7, 0.32)
const TILT := 0.16  # radians, toward you
const KEYBOARD := Vector3(-0.14, 0.725, 0.0)  # on the desk, as you see it: +X to the right and +Z to you
const MOUSE := Vector3(0.33, 0.73, 0.0)
const PLAY := Vector2(0.11, 0.09)  # how far the mouse slides on the mat, each way
const SPEED := 640.0  # points of the little screen for each metre
const PLUGS := 1.0  # metres from the desk
const PAGE := Vector2i(1024, 672)
const CSS := 640  # how wide a page thinks that it is
const SHARP := Vector2i(1920, 944)  # the same two on the flat television in the mouse hole
const SHARP_CSS := 1100
const BAR := 0.125  # share of the screen that the computer draws itself
const TIP := 0.085  # from the middle of a fist to its fingertips
const SCROLL := 9.0  # clicks of the wheel a second
const SLEEPS := 20.0  # seconds that nobody looks, until the page stops

var keys: Keys
var mouse: MeshInstance3D
var slid := Vector2.ZERO  # where the mouse is on its mat
var holding: Hand
var pressed := false  # the button of the mouse
var glass := ShaderMaterial.new()
var _con: Object  # a Console, or the Den
var _was := Vector3.INF
var _dots: Array[MeshInstance3D] = []
var _awake := false
var _unseen := 0.0
var _dragging := false
var _hovered := Vector2(-1, -1)
var _wheel := 0.0


func _init(con: Object) -> void:
	_con = con
	position = AT
	rotation.y = PI  # you sit on the sofa and look along +Z
	# "Matches", it says, and for her they are.
	add_child(_box(TOP, Vector3(0, TOP.y / 2.0, 0), "e8c990"))
	add_child(_box(Vector3(TOP.x + 0.01, TOP.y * 0.7, TOP.z + 0.01), Vector3(0, TOP.y / 2.0, 0), "c8433f"))
	add_child(_box(Vector3(0.3, 0.004, 0.26), Vector3(MOUSE.x, TOP.y + 0.002, 0), "7a4f9a"))
	Toon.fuse(self)
	var board := Item.keyboard()
	board.position = KEYBOARD
	board.rotation.x = TILT
	add_child(board)
	keys = board.get_child(0)
	mouse = Gear.mouse()
	mouse.position = MOUSE
	add_child(mouse)
	var pink := StandardMaterial3D.new()
	pink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pink.albedo_color = Color("ff5c9a")
	for i in 2:
		var dot := Toon.ball(0.007, pink)
		dot.visible = false
		add_child(dot)
		_dots.append(dot)
	glass.shader = preload("res://shaders/web.gdshader")
	glass.set_shader_parameter("bulge", 0.0 if con is Den else 1.0)
	glass.set_shader_parameter("aspect", 16.0 / 9.0 if con is Den else 4.0 / 3.0)
	glass.set_shader_parameter("bar_height", BAR)
	glass.set_shader_parameter("bar", con._view.get_texture())
	keys.typed.connect(_type)
	keys.laid_out.connect(func() -> void: con._game._remember("player", "azerty", Keys.azerty))


func _box(size: Vector3, at: Vector3, color: String) -> MeshInstance3D:
	var b := Toon.box(size, Toon.mat(Color(color), 0.008))
	b.position = at
	return b


## Whatever of the two has been printed and brought here is plugged in.
func tick(dt: float) -> void:
	var house: Node3D = _con._house
	for kind: String in ["keyboard", "mouse"]:
		if house.printed[kind] == Console.PLUGGED:
			continue
		var item: Item = house.printed_item(kind)
		if item == null:
			if house.printed[kind] == Console.FOUND:
				_con._keep(null, kind)
			continue
		house.printed[kind] = Console.FOUND
		_con._keep(item, kind)
		if item.global_position.distance_to(to_global(Vector3(0, TOP.y, 0))) < PLUGS and house.computer == Console.PLUGGED:
			_con._gone(item)
			house.printed[kind] = Console.PLUGGED
			_con._game.sfx.play("joint", global_position, 0.0, 1.4)
			_con._game.hint("Type with your fingertips.\nThe Web on your computer needs a mouse too." if kind == "keyboard" and house.printed.mouse != Console.PLUGGED
				else ("Hold the mouse and slide it. The trigger clicks,\neither stick scrolls." if kind == "mouse" else "Type with your fingertips."), 6.0)
	# The smartphone goes wherever you go. If it got lost, she has put it back in here.
	if house is not Dollhouse:
		pass
	elif house.printed_item("smartphone") != null:
		house.printed.smartphone = Console.FOUND
	elif house.printed.smartphone == Console.FOUND:
		_con._keep(null, "smartphone")
		_con._game.hint("Your smartphone is back.\nShe likes to watch you tap on it.", 4.0)
	keys.get_parent().visible = house.printed.keyboard == Console.PLUGGED
	mouse.visible = house.printed.mouse == Console.PLUGGED
	visible = keys.get_parent().visible or mouse.visible
	_con.desktop.keyboard = keys.get_parent().visible
	_con.desktop.mouse = mouse.visible
	_hold_mouse()
	_poke(dt)


## True while you have the mouse, so that your left stick scrolls instead of walking.
func _hold_mouse() -> void:
	_take_mouse()
	# Up and down on the right stick is a wheel now. Without the mouse it tilts your view.
	_con._p.scrolling = holding != null


func _take_mouse() -> void:
	if holding != null and (not holding.gripping or holding.item != null or not mouse.visible):
		holding = null
		pressed = false
	if holding == null:
		if mouse.visible:
			for h: Hand in _con._p.hands:
				if h.gripping and h.item == null and h.climbing == null and h.global_position.distance_to(mouse.global_position) < 0.13:
					holding = h
					_was = to_local(h.global_position)
					h.buzz(0.3, 0.04)
		return
	var now := to_local(holding.global_position)
	var by := Vector2(now.x - _was.x, now.z - _was.z)
	_was = now
	# The hand can go on over the edge of the mat, but the arrow has the last word.
	slid = (slid + by).clamp(-PLAY, PLAY)
	mouse.position = MOUSE + Vector3(slid.x, 0, slid.y)
	var pc: Desktop = _con.desktop
	pc.arrow = (pc.arrow + by * SPEED).clamp(Vector2(1, 1), Vector2(pc.across() - 2.0, 142))
	var click := holding.trigger() > (0.35 if pressed else 0.6)
	if click and not pressed:
		_con._p.pressed = true
		holding.buzz(0.4, 0.03)
	pressed = click


func _poke(dt: float) -> void:
	for i in 2:
		var h: Hand = _con._p.hands[i]
		var tip := h.global_position + h.fingers().x * TIP
		var p := keys.to_local(tip)
		var near: bool = keys.is_visible_in_tree() and h.item == null and h != holding and not _con._p.flat \
			and absf(p.x) < keys.size().x * 0.6 and absf(p.z) < keys.size().y * 0.8 and absf(p.y) < 0.15
		_dots[i].visible = near
		if not near:
			keys._down.erase(i)
			continue
		_dots[i].global_position = tip
		if keys.poke(i, tip, dt):
			h.buzz(0.5, 0.03)
			_con._game.sfx.play("joint", tip, -10.0, 2.2)


func _type(text: String) -> void:
	if _con.on_computer():
		_con.desktop.type(text)


## The page on the television, once a frame while the computer is on.
func browse(dt: float, seen: bool, on: bool) -> void:
	var web := Browser.get_one()
	var pc: Desktop = _con.desktop
	var wanted := on and pc.page == Desktop.Page.WEB and pc.can_browse()
	if not wanted:
		_sleep()
		web.forget(self)
		_con._house.show_page(null)
		return
	if web.user is Smartphone and (web.user as Smartphone).on:
		# There is only one page at a time, and the one in your hand comes first.
		_awake = false
		pc.read_nothing("Your smartphone has the internet now.")
		glass.set_shader_parameter("pages", false)
		_con._house.show_page(glass)
		return
	if web.user != self:
		web.open(self, SHARP if _con is Den else PAGE, SHARP_CSS if _con is Den else CSS, pc.url)
		_awake = true
	pc.read(web)
	_unseen = 0.0 if seen else _unseen + dt
	if _unseen > SLEEPS:
		_sleep()
	elif not _awake:
		_awake = true
		web.rest(false)
	var there := web.show_on(glass) and web.trouble() == ""
	glass.set_shader_parameter("pages", there)
	glass.set_shader_parameter("arrow", pc.arrow / Vector2(pc.across(), 144))
	_con._house.show_page(glass)
	if not there:
		_dragging = false
		return
	var at := Vector2(pc.arrow.x / pc.across(), (pc.arrow.y / 144.0 - BAR) / (1.0 - BAR))
	var inside := at.y > 0.0
	if _dragging:
		web.touch(1 if pressed else 2, at.clamp(Vector2.ZERO, Vector2.ONE))
		_dragging = pressed
	elif inside and pc.clicked:
		web.touch(0, at)
		_dragging = true
	elif inside and at.distance_to(_hovered) > 0.004:
		web.hover(at)
		_hovered = at
	pc.clicked = false
	var stick: float = _con._p.wheel() if holding != null else 0.0
	_wheel += (stick if absf(stick) > absf(pc.scroll) else pc.scroll) * SCROLL * dt
	if absf(_wheel) >= 0.5 and inside:
		web.scroll(at, _wheel)
		_wheel = 0.0


func _sleep() -> void:
	if _awake:
		_awake = false
		if Browser.get_one().user == self:
			Browser.get_one().rest(true)


## She looks after you again, or the game stops.
func leave() -> void:
	_awake = false
	holding = null
	_con._p.scrolling = false
	_con._house.show_page(null)
	if Browser.get_one().user == self:
		Browser.get_one().close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_sleep()
