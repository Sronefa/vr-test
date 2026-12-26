class_name Smartphone
extends Node3D
## A smartphone your size, with the real browser on it. Hold it in one hand and point with
## the other: a dot shows where. Touch the glass or pull the trigger, and drag to scroll.
## It works wherever you are, and goes dark when nobody holds it.

const BODY := Vector2(0.17, 0.33)
const THICK := 0.014
const SCREEN := Vector2(0.156, 0.312)
const PIXELS := Vector2i(640, 1200)
const CSS := 384
const BAR := 0.0195  # metres of the screen, above the page
const NEAR := 0.22  # metres before the glass, where your finger counts
const TOUCH := 0.006
const LOOKS := 3.0  # seconds that it stays on when you look away
const DOTS := Vector2i(400, 800)  # of a picture
const SIGHT := 62.0  # degrees, from top to bottom
const STILL := 0.012  # share of the page that a finger may tremble without scrolling

var url := Browser.HOME
var on := false
var writing := false  # in the address
var typed := ""
var keys: Keys
var finger := Vector2(-1, -1)  # on the screen, from 0 to 1, or outside of it
var _item: Item
var _page: MeshInstance3D
var _dark: Material
var _glass := ShaderMaterial.new()
var _bar := Label3D.new()
var _note := Label3D.new()
var _dot: MeshInstance3D
var _down := false  # the finger
var _on_page := false
var _began := Vector2.ZERO
var _drags := false
var _last := Vector2.ZERO
var _left := 0.0
var _p: Player
var camera := false  # instead of the browser
var selfie := false
var _finder := StandardMaterial3D.new()
var _snapper := Snapper.new()
var _switcher := Label3D.new()  # at the right of the bar
var _blink := 0.0


## What the printer makes: a body, a dark glass named Screen, and a camera on the back.
static func model() -> MeshInstance3D:
	var body := MeshInstance3D.new()
	var back := Node3D.new()
	body.add_child(back)
	var pink := Toon.mat(Color("ff7fae"), 0.003)
	var ink := Toon.mat(Color("2b2d3c"))
	Gear._add(back, Gear.shell(Vector3(BODY.x, THICK, BODY.y), 0.02, 0.004, pink), Vector3.ZERO, Gear.FLAT)
	Gear._add(back, Gear.shell(Vector3(0.052, 0.006, 0.072), 0.014, 0.002, Toon.mat(Color("ff5c9a"), 0.002)), Vector3(0.048, 0.118, -THICK / 2.0 - 0.002), Gear.FLAT)
	for i in 2:
		Gear._add(back, Toon.cylinder(0.013, 0.006, ink), Vector3(0.048, 0.135 - 0.032 * i, -THICK / 2.0 - 0.005), Gear.FLAT)
		Gear._add(back, Toon.cylinder(0.005, 0.0065, Toon.mat(Color("8fb4ff"))), Vector3(0.051, 0.138 - 0.032 * i, -THICK / 2.0 - 0.005), Gear.FLAT)
	for i in 3:
		Gear._add(back, Toon.box(Vector3(0.004, 0.03 if i else 0.02, 0.006), pink), Vector3(BODY.x / 2.0, 0.09 - 0.045 * i, 0))
	# A cat's face made of three stickers, and a loop to carry it by.
	for p: Vector3 in [Vector3(0, 0.02, 0), Vector3(-0.018, 0.04, 0), Vector3(0.018, 0.04, 0)]:
		Gear._add(back, Toon.cylinder(0.024 if p.x == 0.0 else 0.01, 0.002, Toon.mat(Color("fff3dc"))), Vector3(p.x, p.y - 0.06, -THICK / 2.0 - 0.0005), Gear.FLAT)
	for x: float in [-0.009, 0.009]:
		Gear._add(back, Toon.cylinder(0.003, 0.003, ink), Vector3(x, -0.037, -THICK / 2.0 - 0.0006), Gear.FLAT)
	Gear._add(back, Toon.cord(PackedVector3Array([Vector3(-0.07, -0.155, 0), Vector3(-0.08, -0.185, 0), Vector3(-0.07, -0.22, 0), Vector3(-0.055, -0.19, 0), Vector3(-0.065, -0.155, 0)]), 0.0025, Toon.mat(Color("ffd166"))), Vector3.ZERO)
	Toon.fuse(back)
	var glass := QuadMesh.new()
	glass.size = SCREEN
	var screen := Toon.mesh(glass, _plain(Color("120d1a")))
	screen.name = "Screen"
	screen.position.z = THICK / 2.0 + 0.001
	body.add_child(screen)
	return body


static func _plain(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


## In your palm, its top the way of your thumb.
static func held_by(hand: Hand) -> Transform3D:
	var f := hand.fingers()
	if hand.tracker == "":
		return hand.global_transform.orthonormalized().translated_local(Vector3(0.0, 0.05, -0.02))
	var palm := -f.z * (1.0 if hand.index == 1 else -1.0)
	var b := Basis(f.y.cross(palm), f.y, palm)
	return Transform3D(b, hand.global_position + palm * 0.045 + f.y * 0.07)


func _init(item: Item, visual: MeshInstance3D) -> void:
	_item = item
	_page = visual.get_node("Screen")
	_dark = _page.material_override
	_glass.shader = preload("res://shaders/web.gdshader")
	_glass.set_shader_parameter("bar_height", BAR / SCREEN.y)
	_glass.set_shader_parameter("arrow", Vector2(-9, -9))
	var white := Image.create(1, 1, false, Image.FORMAT_RGB8)
	white.fill(Color("ffe3ee"))
	_glass.set_shader_parameter("bar", ImageTexture.create_from_image(white))
	position.z = THICK / 2.0 + 0.002
	_finder.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(_snapper)
	for l: Label3D in [_bar, _note, _switcher]:
		l.font_size = 40
		l.outline_size = 0
		l.pixel_size = 0.00028
		l.modulate = Color("201828")
		l.width = SCREEN.x / l.pixel_size * 0.92
		add_child(l)
	_bar.position = Vector3(-SCREEN.x * 0.46, SCREEN.y / 2.0 - BAR / 2.0, 0)
	_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_switcher.position = Vector3(SCREEN.x * 0.46, _bar.position.y, 0)
	_switcher.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys = Keys.create(SCREEN.x / Keys.COLUMNS, 0.0012)
	keys.rotation.x = PI / 2.0
	keys.position.y = -SCREEN.y / 2.0 + keys.size().y / 2.0
	add_child(keys)
	keys.typed.connect(_type)
	keys.laid_out.connect(func() -> void: _p.get_parent()._remember("player", "azerty", Keys.azerty))
	_dot = Toon.ball(0.0032, _plain(Color("ff3a7a")))
	add_child(_dot)
	visible = false


func _process(dt: float) -> void:
	var h := _item.holder as Hand
	if h == null or _item.stowed:
		_switch(false)
		return
	var up: Node = h
	while not up is Player:
		up = up.get_parent()
	_p = up
	_left = LOOKS if _looked_at() else _left - dt
	_switch(_left > 0.0)
	if not on:
		return
	if camera:
		_find(dt)
		_point(_p.hands[1 - h.index])
		return
	var web := Browser.get_one()
	if web.user != self:
		web.open(self, PIXELS, CSS, url)
	if Browser.site(web.address()) != "":
		url = web.address()
	var trouble := web.trouble()
	var there := web.show_on(_glass) and trouble == ""
	_glass.set_shader_parameter("pages", there)
	_note.text = "" if there else (trouble if trouble != "" else "Loading...")
	_bar.text = "<   " + (typed.right(22) + "|" if writing else (Browser.site(web.address()) if web.address() != "" else "Where to?").left(20))
	_switcher.text = "Camera"
	keys.visible = writing or web.writable()
	_point(_p.hands[1 - h.index])


## The browser gives way to a finder, and back.
func _to_camera(to: bool) -> void:
	camera = to
	selfie = false
	writing = false
	_finder.albedo_texture = _snapper.texture()
	_snapper.belongs_to(_p.own if camera else null)
	_page.material_override = _finder if camera else _glass
	for l: Label3D in [_bar, _switcher]:
		l.modulate = Color.WHITE if camera else Color("201828")
		l.outline_size = 14 if camera else 0
	keys.visible = false
	_note.text = ""
	var web := Browser.get_one()
	if camera and web.user == self:
		web.rest(true)
		web.forget(self)
	elif web.user == self:
		web.rest(false)


func _find(dt: float) -> void:
	_blink = maxf(0.0, _blink - dt)
	_finder.albedo_color = Color.WHITE * (1.0 - _blink * 4.0)
	_bar.text = "<   Web"
	_switcher.text = "Flip"
	_snapper.preview(_lens(), SIGHT, DOTS, dt)


func _lens() -> Transform3D:
	var at := Transform3D(Basis.IDENTITY, Vector3(0.048, 0.12, -THICK * 2.0))
	if selfie:
		at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, SCREEN.y / 2.0, 0.01))
	return global_transform.orthonormalized() * at


func _shoot() -> void:
	var game: Node = _p.get_parent()
	_blink = 0.25
	game.sfx.play("shutter", global_position, -8.0, 1.35)
	var image: Image = await _snapper.shoot(_lens(), SIGHT, DOTS)
	if image == null or not is_inside_tree():
		return
	Photos.add(image, game.den.decor.photo.kept())
	if not game.den._told.has("phone photo"):
		game.den._told["phone photo"] = true
		game.hint("Kept.\nA photo printer in the mouse hole can put it on paper.", 4.0)


func _looked_at() -> bool:
	var to := global_position - _p.head()
	return to.length() < 1.3 and (-_p.camera.global_basis.z).angle_to(to) < 0.75 and global_basis.z.dot(to) < 0.0


func _switch(to: bool) -> void:
	if to == on:
		return
	on = to
	visible = on
	_page.material_override = (_finder if camera else _glass) if on else _dark
	writing = false
	_down = false
	if Browser.get_one().user == self:
		Browser.get_one().rest(not on)
	if camera and _p != null:
		_snapper.belongs_to(_p.own if on else null)
	if not on:
		Browser.get_one().forget(self)


func _point(h: Hand) -> void:
	var tip := to_local(h.global_position + h.fingers().x * WebDesk.TIP)
	var at := Vector2(tip.x / SCREEN.x + 0.5, 0.5 - tip.y / SCREEN.y)
	var here: bool = h.item == null and tip.z < NEAR and tip.z > -0.06 and Rect2(0, 0, 1, 1).grow(0.04).has_point(at)
	_dot.visible = here
	finger = at.clamp(Vector2.ZERO, Vector2.ONE) if here else Vector2(-1, -1)
	if here:
		_dot.position = Vector3(tip.x, tip.y, 0.002).clamp(Vector3(-SCREEN.x, -SCREEN.y, 0) / 2.0, Vector3(SCREEN.x, SCREEN.y, 1) / 2.0)
	var touching := here and (tip.z < (TOUCH * 3.0 if _down else TOUCH) or h.trigger() > (0.35 if _down else 0.6))
	if touching and not _down:
		_press(h)
	elif _down:
		_drag(touching)
	_down = touching


## Where on the page a place on the screen is.
func _page_at(at: Vector2) -> Vector2:
	var bar := BAR / SCREEN.y
	return Vector2(at.x, (at.y - bar) / (1.0 - bar)).clamp(Vector2.ZERO, Vector2.ONE)


func _press(h: Hand) -> void:
	h.buzz(0.4, 0.03)
	var web := Browser.get_one()
	_on_page = false
	if finger.y * SCREEN.y < BAR and finger.x > 0.72 and not camera:
		_to_camera(true)
		return
	if camera:
		if finger.y * SCREEN.y >= BAR * 1.3:
			_shoot()
		elif finger.x > 0.6:
			selfie = not selfie
		else:
			_to_camera(false)
		return
	var p := (finger - Vector2(0.5, 0.5)) * SCREEN
	var key := keys.at(Vector2(p.x, p.y + keys.position.y)) if keys.visible else -1
	if key >= 0:
		keys.strike(key)
	elif finger.y * SCREEN.y < BAR:
		if finger.x < 0.13:
			web.back()
		else:
			writing = true
			typed = ""
	else:
		writing = false
		_on_page = true
		_drags = false
		_began = _page_at(finger)
		web.touch(0, _began)


func _drag(still: bool) -> void:
	if not _on_page:
		return
	var at := _page_at(finger) if finger.x >= 0.0 else _began
	_drags = _drags or at.distance_to(_began) > STILL
	if not _drags:
		at = _began  # hands tremble, and that would make it a swipe
	elif finger.x < 0.0:
		at = _last
	_last = at
	Browser.get_one().touch(1 if still else 2, at)
	_on_page = still


func _type(text: String) -> void:
	if not writing:
		Browser.get_one().type(text)
		return
	match text:
		"\b": typed = typed.left(-1)
		"\n":
			writing = false
			url = Browser.meant(typed)
			Browser.get_one().go(typed)
		_: typed += text


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		_switch(false)
	if what == NOTIFICATION_EXIT_TREE and Browser.get_one().user == self:
		Browser.get_one().close()
