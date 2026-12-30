class_name Pause
extends Node3D
## The pause menu, the free camera and the options. While it is open the whole game
## stands still, and you look through a second set of eyes. Your body stays where it is,
## and closing the menu puts your view back into it.

enum Page { CLOSED, PAUSED, HEIGHT, FLYING, OPTIONS, SHADOWS, POSES, VIBRATION, ACTIONS, WAYS, CHEATS, NUMBERS, ITEMS }

const SIZE := Vector2(0.44, 0.16)  # of a card
const GAP := 0.185  # from one card to the next
const AWAY := 0.8
const HALF := Vector2(0.4, 0.118)  # of a card on a page with two columns
const HALF_GAP := Vector2(0.42, 0.135)
const PANE := Vector2(0.14, 0.164)  # of a card with a picture
const PANES := 5  # in a row
const PANE_GAP := Vector2(0.148, 0.172)
const POSES_AT := Vector2(0.74, -0.31)  # ahead and down, below what you look at
const POSE_CARDS := [  # in the order of Rest.Kind
	["SIT", "Stretch your legs, rub your sore feet"],
	["LIE BACK", "Hands behind your head: the fastest rest"],
	["HUG KNEES", "Hold your shins: small, and safer from fear and smell"],
	["EDGE", "At an edge: swing your legs, feel her steps"],
	["MEDITATE", "Breathe with the ring: the best way to clear your mind"],
	["TIDY UP", "Comb your hair, rub off dried spit"],
	["LEAN", "By a wall: cross your arms and hum"],
	["DRAW", "Crayons and paper. She may find your drawing"],
	["STRETCH", "Follow your shadow: more stamina for a while"],
]
const PANE_PICTURE := preload("res://props/pose_card.png")
const TOUCH := 0.05
const FLY := 5.0  # layout units per second with the stick all the way
const FAST := 3.0  # times as fast with a grip held
const TUNNEL := 0.42  # how much the edges darken in flight, against motion sickness
const SHADOW_NOTES := ["Soft light only", "Her shadow is coarse\nand moves in steps", "Smooth edges", "Sharpest, and the\nmost work"]
const VIBRATION_NOTES := ["You only hear her", "Half as strong", "You feel her before\nyou see her", "Weak steps are\neasier to feel"]
const STEP := 0.1  # metres per touch of a height card
## The house in layout units, with some of the mouse hole.
const HOUSE_FROM := Vector3(-59, 0.1, -30)
const HOUSE_TO := Vector3(81, 48, 92)

var page := Page.CLOSED
var _straight := false  # the poses were opened without the pause menu
var big := BigMenu.new(self)  # the pages with categories
var _action := {}  # of ActionList
var _last := []  # the action you chose last, and its variant
var from_menu := false  # opened before a run, only for the options
var origin := XROrigin3D.new()
var camera := XRCamera3D.new()
var pointers: Array[XRController3D] = []
var cards: Array[Node3D] = []

var _game: Node3D
var _player: Player
var _fx := VisionFx.new()
var _board := Node3D.new()
var _title: Label3D
var _shade: MeshInstance3D
var _beams: Array[MeshInstance3D] = []
var _you := Label3D.new()  # above your body while you fly
var _note: Label3D  # what the pose you point at is for
var _pictures: Texture2D
var _tip: Label3D
var _tip_time := 0.0
var _click := AudioStreamPlayer.new()
var _does: Array[Callable] = []
var _lit := -1
var _clear := false  # cards react again once nothing presses
var _sure := false  # asked once already about leaving
var _snap_ready := true
var _mouse := Input.MOUSE_MODE_VISIBLE  # on a PC, before the pause
var _pitch := 0.0
var _eye := Vector3.ZERO  # where your view was
var _way := Vector3.FORWARD
var _head_parts: Array[MeshInstance3D] = []


func setup(game: Node3D, player: Player) -> void:
	_game = game
	_player = player
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(origin)
	origin.add_child(camera)
	camera.near = player.camera.near
	camera.far = player.camera.far
	camera.fov = player.camera.fov
	camera.add_child(_fx)
	# Everything behind the cards goes dark, so that nothing in between can hide them.
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.6
	_shade = Toon.mesh(ball, _paint(Color(0.05, 0.02, 0.08, 0.6), 101))
	camera.add_child(_shade)
	for i in 2:
		var p := XRController3D.new()
		p.tracker = "left_hand" if i == 0 else "right_hand"
		p.pose = "aim"
		origin.add_child(p)
		pointers.append(p)
		var beam := Toon.box(Vector3(0.004, 0.004, 1.0), _paint(Color("fff3dc"), 110))
		p.add_child(beam)
		_beams.append(beam)
	add_child(_board)
	_title = _label("", 0.0013, 112)
	_board.add_child(_title)
	_note = _label("", 0.00048, 112)
	_board.add_child(_note)
	_tip = _label("", 0.0011, 112)
	_tip.position = Vector3(0, -0.4, -1.3)
	camera.add_child(_tip)
	_you = _label("YOU", 0.001, 112)
	_you.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_you.modulate = Color("ffd23f")
	add_child(_you)
	_click.stream = game.sfx.sounds.pop
	_click.volume_db = -8.0
	add_child(_click)
	if not player.flat:
		for h in player.hands:
			h.button_pressed.connect(_on_button.bind(h.index))
	_hide_all()


func is_open() -> bool:
	return page != Page.CLOSED


## Stops the game. Before a run there is nothing to pause, only the options.
func open() -> void:
	if is_open() or not _game.can_pause():
		return
	from_menu = _game.phase == _game.Phase.MENU
	get_tree().paused = true
	_eye = _player.head()
	_way = _player.facing()
	_pitch = _player.camera.rotation.x
	_player.fx.visible = false
	_game.hide_signs(true)
	for h in _player.hands:
		h.visible = false
		h.still()
	# Her skin may be on your eyes right now.
	camera.set_perspective(_player.camera.fov, _player.camera.near, _player.camera.far)
	_sit_in_body()
	camera.set_perspective(camera.fov, _player.camera.near, camera.far)  # her skin may be right there
	origin.current = true
	camera.current = true
	if _player.flat:
		_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show(Page.OPTIONS if from_menu else Page.PAUSED)


## Back into your body, looking the way you looked before.
func close() -> void:
	if not is_open():
		return
	page = Page.CLOSED
	_hide_all()
	_fold_head(false)
	_player.fx.visible = true
	_game.hide_signs(false)
	for h in _player.hands:
		h.visible = true
	_player.origin.current = true
	_player.camera.current = true
	_player.wake_from_pause(_eye, _way)
	if _player.flat:
		Input.mouse_mode = _mouse
	_straight = false
	get_tree().paused = false


## The headset's own recentre button moved the room.
func recentre() -> void:
	if page == Page.FLYING:
		return
	_sit_in_body()
	_place_board()


func fly() -> void:
	_show(Page.FLYING)
	_fold_head(true)
	_fx.blackout = 1.0
	var text := "Left stick: fly where you look   Hold a grip: faster\nRight stick: turn, up and down\nB or Menu: back to your body"
	if _player.flat:
		text = "WASD: fly where you look   Shift: faster\nSpace: up   C: down\nEsc: back to your body"
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_tip.text = text
	_tip_time = 7.0


## Out of the free camera, or out of the menu.
func back() -> void:
	match page:
		Page.FLYING:
			_fold_head(false)
			_sit_in_body()
			_game.kitchen.show_around(_eye)
			_fx.blackout = 1.0
			if _player.flat:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_show(Page.PAUSED)
		Page.HEIGHT, Page.SHADOWS, Page.VIBRATION:
			_show(Page.OPTIONS)
		Page.WAYS:
			_show(Page.ACTIONS)
		Page.NUMBERS, Page.ITEMS:
			_show(Page.CHEATS)
		Page.ACTIONS when from_menu:
			_show(Page.OPTIONS)
		Page.OPTIONS, Page.POSES, Page.ACTIONS, Page.CHEATS when not from_menu and not _straight:
			_show(Page.PAUSED)
		_:
			close()


## Your poses, straight from the X button of the left controller.
func open_poses() -> void:
	open()
	if page == Page.PAUSED:
		_straight = true
		_show(Page.POSES)


## The pose you are in already gets you up.
func take_pose(kind: int) -> void:
	var up := _player.rest.kind() == kind
	close()
	if up:
		_player.rest.rise()
	else:
		_player.rest.begin(kind)


## One of her actions, or first the question which variant of it.
func choose(action: Dictionary) -> void:
	_action = action
	if action.has("ways"):
		_show(Page.WAYS)
	else:
		act(action.id)


## She has you, and it starts. A run that counts isn't thrown away without asking.
func act(id: String, way := "") -> void:
	if not _sure and not from_menu and not _game.testing:
		_sure = true
		_title.text = "THIS ENDS YOUR RUN. SURE?\nChoose again to go on\n" + _game.what_leaving_costs().replace("\n", " ")
		return
	_last = [id, way]
	close()
	_game.rehearse(id, way)


## From the first cheat on, a run no longer counts. True once you know that.
func may_cheat() -> bool:
	if _game.testing:
		return true
	if not _sure:
		_sure = true
		_title.text = "THIS RUN WON'T COUNT ANY MORE. SURE?\nChoose again to go on"
		return false
	_game.testing = true
	return true


func toggle_panel() -> void:
	_game.show_numbers(not _game.showing_numbers())
	_write_panel()


func toggle_map() -> void:
	_game.show_map(not _game.showing_map())
	_write_panel()


func _write_panel() -> void:
	_write(2, _numbered(2, "IN VIEW: %s" % ("ON" if _game.showing_numbers() else "OFF")), "Show the numbers\nwhile you play")
	_write(3, _numbered(3, "HER MAP: %s" % ("ON" if _game.showing_map() else "OFF")), "Colours the floor by where\nshe thinks you are")


func leave() -> void:
	if not _sure:
		_sure = true
		_write(cards.size() - 1, "SURE?", _game.what_leaving_costs())
		return
	close()
	_game.leave()


## Raises or lowers your eyes by hand, for playing seated or lying down.
func set_lift(metres: float) -> void:
	var before := _player.lift
	_player.lift = clampf(snappedf(metres, 0.01), Player.LIFTS.x, Player.LIFTS.y)
	_game.remember_lift(_player.lift)
	if not _player.is_low():
		var change := Vector3(0, _player.lift - before, 0)
		origin.position += change
		_board.position += change
	_title.text = _height_text()


## As tall as someone who stands, whatever you are lying or sitting on.
func stand_up() -> void:
	set_lift(Player.EYES - camera.position.y)


func set_shadows(level: int) -> void:
	_game.set_shadows(level)
	_show_shadows()


## You feel the new one at once.
func set_vibration(level: int) -> void:
	_game.set_vibration(level)
	_show_vibration()
	for h in _player.hands:
		h.buzz(0.6, 0.2)


func _show_vibration() -> void:
	_title.text = "VIBRATION: %s\nHer steps, and everything you touch" % Hand.LEVELS[Hand.vibration][0]
	for i in Hand.LEVELS.size():
		_write(i, _numbered(i, ("> %s <" if i == Hand.vibration else "%s") % Hand.LEVELS[i][0]), VIBRATION_NOTES[i])


## An item out of nowhere. The menu stays open, for the next one.
func give(kind: String) -> void:
	if not may_cheat():
		return
	var name_: String = ItemCatalog.find(kind).name
	_title.text = "ITEMS\n%s" % ("%s lies in front of you" % name_ if _game.conjure(kind) else "Not while she has you in her hands")


func toggle_counter() -> void:
	_game.show_frames(not _game.counting())
	_show_shadows()


func _show_shadows() -> void:
	_title.text = "SHADOWS: %s\nLower is faster" % HouseLight.LEVELS[HouseLight.shadows].name
	for i in HouseLight.LEVELS.size():
		_write(i, _numbered(i, ("> %s <" if i == HouseLight.shadows else "%s") % HouseLight.LEVELS[i].name), SHADOW_NOTES[i])
	_write(4, _numbered(4, "SHOW FPS: %s" % ("ON" if _game.counting() else "OFF")), "Shows how smoothly\nthe game runs")


func _height_text() -> String:
	var eyes := camera.position.y + _player.lift
	return "%s\nOffset: %+d cm   Eyes: %d cm above the floor\nStanding is about %d cm" % ["YOUR HEIGHT", roundi(_player.lift * 100.0),
		roundi(eyes * 100.0), roundi(Player.EYES * 100.0)]


func _show(to: Page) -> void:
	page = to
	_sure = false
	_clear = false
	_lit = -1
	for c in cards:
		c.queue_free()
	cards.clear()
	_does.clear()
	var in_menu := to != Page.FLYING
	_board.visible = in_menu
	_shade.visible = in_menu and to != Page.POSES  # there you want to see where you are
	_title.visible = to != Page.POSES
	_note.visible = to == Page.POSES
	big.clear()
	_you.visible = not in_menu
	_tip_time = 0.0
	if to == Page.PAUSED:
		_title.text = "PAUSED\nDay %d   Version %s" % [_game.day, _game.version()]
		_add("RESUME", "Back to it", Color("55c9a0"), close)
		_add("POSES", "Take a break", Color("ff9ec4"), _show.bind(Page.POSES))
		_add("FREE CAMERA", "Fly around the house", Color("6fa8ff"), fly)
		_add("OPTIONS", "Height and shadows", Color("c58bff"), _show.bind(Page.OPTIONS))
		_add("ACTIONS", "All that she can do", Color("ffb35c"), _show.bind(Page.ACTIONS))
		_add("CHEATS", "Numbers and items", Color("f2c14e"), _show.bind(Page.CHEATS))
		_add("MAIN MENU", "Leave this run", Color("ff5470"), leave)
		_two_columns()
	elif to == Page.POSES:
		var file := "res://props/poses_%s.png" % (Character.wearing().id if Character.wearing() != null else "")
		_pictures = load(file if ResourceLoader.exists(file) else "res://props/poses_everyday.png")
		for i in POSE_CARDS.size():
			var here: bool = _player.rest.kind() == i
			_add_pane("GET UP" if here else POSE_CARDS[i][0], i, Color("3fd6a0") if here else Color("a08cf0"), take_pose.bind(i))
		_add_pane("BACK", -1, Color("ff7f96"), back)
		_say_note()
	elif to == Page.OPTIONS:
		_title.text = "OPTIONS"
		_add("YOUR HEIGHT", "For playing seated\nor lying down", Color("c58bff"), _show.bind(Page.HEIGHT))
		_add("SHADOWS", "Lower them if the\ngame stutters", Color("6fa8ff"), _show.bind(Page.SHADOWS))
		_add("VIBRATION", "How strongly the\ncontrollers shake", Color("ffb35c"), _show.bind(Page.VIBRATION))
		if from_menu:
			_add("ACTIONS", "Try out anything\nshe can do", Color("ff9ec4"), _show.bind(Page.ACTIONS))
		_add("BACK", "", Color("ff5470"), back)
	elif to == Page.ACTIONS:
		_title.text = "ACTIONS\nNothing you try out here is saved"
		big.actions(_last)
	elif to == Page.WAYS:
		_title.text = "%s\nWhich one?" % _action.name
		big.ways(_action)
	elif to == Page.CHEATS:
		_title.text = "CHEATS\nChanges make this a test run"
		_add("NUMBERS", "Yours and hers,\nto read and to change", Color("55c9a0"), _show.bind(Page.NUMBERS))
		_add("ITEMS", "Any item, right\nin front of you", Color("ffb35c"), _show.bind(Page.ITEMS))
		_add("", "", Color("6fa8ff"), toggle_panel)
		_add("", "", Color("f07ad0"), toggle_map)
		_add("BACK", "", Color("ff5470"), back)
		_write_panel()
	elif to == Page.NUMBERS:
		_title.text = "NUMBERS\nMinus and plus change them"
		big.numbers(CheatList.all(_game))
	elif to == Page.ITEMS:
		_title.text = "ITEMS\nChoose one and it lies in front of you"
		big.items(give)
	elif to == Page.SHADOWS:
		for i in HouseLight.LEVELS.size():
			_add("", "", Color("6fa8ff"), set_shadows.bind(i))
		_add("", "", Color("ffb35c"), toggle_counter)
		_add("BACK", "", Color("ff5470"), back)
		_show_shadows()
	elif to == Page.VIBRATION:
		for i in Hand.LEVELS.size():
			_add("", "", Color("ffb35c"), set_vibration.bind(i))
		_add("BACK", "", Color("ff5470"), back)
		_show_vibration()
	elif to == Page.HEIGHT:
		_title.text = _height_text()
		_add("STAND ME UP", "Get comfortable first,\nthen choose this", Color("55c9a0"), stand_up)
		_add("HIGHER", "+10 cm", Color("6fa8ff"), func() -> void: set_lift(_player.lift + STEP))
		_add("LOWER", "-10 cm", Color("6fa8ff"), func() -> void: set_lift(_player.lift - STEP))
		_add("NO OFFSET", "Your real height", Color("ffb35c"), set_lift.bind(0.0))
		_add("BACK", "", Color("ff5470"), back)
	if in_menu:
		_place_board()


func _hide_all() -> void:
	for n: Node3D in [_board, _shade, _you, _tip, _fx] + _beams:
		n.visible = false
	_fx.clear()


func _add(heading: String, note: String, color: Color, does: Callable) -> void:
	var c := Node3D.new()
	c.position.y = -GAP * cards.size()
	c.add_child(Toon.box(Vector3(SIZE.x, SIZE.y, 0.01), _paint(color.darkened(0.25), 104)))
	c.add_child(_label("", 0.0011, 112))
	c.add_child(_label("", 0.0007, 112))
	c.get_child(1).position = Vector3(0, 0.043, 0.012)
	c.get_child(2).position = Vector3(0, -0.033, 0.012)
	_board.add_child(c)
	cards.append(c)
	_does.append(does)
	_write(cards.size() - 1, _numbered(cards.size() - 1, heading), note)


## Long lists: smaller cards, side by side, from left to right.
func _two_columns() -> void:
	for i in cards.size():
		var c := cards[i]
		c.set_meta("size", HALF)
		c.position = Vector3((i % 2 - 0.5) * HALF_GAP.x, -HALF_GAP.y * (i / 2), 0)
		(c.get_child(0) as Node3D).scale = Vector3(HALF.x / SIZE.x, HALF.y / SIZE.y, 1.0)
		for k: int in [1, 2]:
			var text := c.get_child(k) as Label3D
			var wide := ThemeDB.fallback_font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.font_size).x
			text.pixel_size = minf(text.pixel_size * 0.78, HALF.x * 0.94 / maxf(wide, 1.0))
			text.position.y *= 0.62
		if (c.get_child(2) as Label3D).text == "":
			(c.get_child(1) as Label3D).position.y = 0.0


## A see-through card with a picture of you.
func _add_pane(heading: String, picture: int, color: Color, does: Callable) -> void:
	var i := cards.size()
	var c := Node3D.new()
	c.set_meta("size", PANE)
	c.position = Vector3((i % PANES - (PANES - 1) / 2.0) * PANE_GAP.x, (0.5 - floorf(float(i) / PANES)) * PANE_GAP.y, 0)
	c.add_child(_picture(PANE_PICTURE, PANE, color, 104))
	var name_ := _label(_numbered(i, heading), 0.00042, 112)
	name_.position = Vector3(0, -PANE.y * 0.39 if picture >= 0 else 0.0, 0.004)
	c.add_child(name_)
	if picture >= 0:
		var m := _picture(_pictures, Vector2.ONE * 0.124, Color.WHITE, 106)
		var paint := m.material_override as StandardMaterial3D
		paint.uv1_scale = Vector3(1.0 / PANES, 0.5, 1)
		paint.uv1_offset = Vector3(float(picture % PANES) / PANES, 0.5 * (picture / PANES), 0)
		m.position = Vector3(0, 0.014, 0.002)
		c.add_child(m)
	_board.add_child(c)
	cards.append(c)
	_does.append(does)


func _picture(what: Texture2D, size: Vector2, color: Color, priority: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var paint := _paint(color, priority)
	paint.albedo_texture = what
	return Toon.mesh(quad, paint)


func _say_note() -> void:
	_note.position = Vector3(0, PANE_GAP.y + 0.025, 0.004)
	_note.text = POSE_CARDS[_lit][1] if _lit >= 0 and _lit < POSE_CARDS.size() else "Point at a pose"


## On a PC the number keys choose a card.
func _numbered(i: int, heading: String) -> String:
	return ("%d  " % (i + 1) if _player.flat and i < 9 and not big.on else "") + heading


func _write(i: int, heading: String, note: String) -> void:
	(cards[i].get_child(1) as Label3D).text = heading
	(cards[i].get_child(2) as Label3D).text = note


## In front of you and upright, whatever way your head hangs.
func _place_board() -> void:
	var f := _flat_way()
	if page == Page.POSES:
		var off := f * POSES_AT.x + Vector3(0, POSES_AT.y, 0)
		_board.global_transform = Transform3D(Basis.looking_at(off, Vector3.UP), camera.global_position + off)
		return
	if big.on:
		_board.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), camera.global_position + f * BigMenu.AWAY + Vector3(0, BigMenu.UP, 0))
		_title.position = Vector3(0, BigMenu.TITLE, 0)
		_title.pixel_size = 0.0009
		return
	var tall := cards[0].position.y - cards[-1].position.y
	_board.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), camera.global_position + f * AWAY + Vector3(0, tall / 2.0 - 0.08, 0))
	_title.position = Vector3(0, 0.21, 0)
	_title.pixel_size = 0.0013


func _flat_way() -> Vector3:
	var f := -camera.global_basis.z
	if Vector2(f.x, f.z).length() < 0.2:
		f = camera.global_basis.y * signf(-f.y)
	return Vector3(f.x, 0, f.z).normalized()


## The second pair of eyes where the first were.
func _sit_in_body() -> void:
	origin.global_transform = _player.seat()
	if _player.flat:
		camera.transform = _player.camera.transform
	else:
		var f := _flat_way()
		origin.rotate_y(f.signed_angle_to(_way, Vector3.UP))
	if not _player.is_low():
		origin.global_position.y += _player.global_position.y + _player.lift + camera.position.y - camera.global_position.y
	var off := _eye - camera.global_position
	origin.global_position += Vector3(off.x, 0, off.z)


func _process(dt: float) -> void:
	if not is_open():
		return
	# The system menu of the headset lets go of the pause when it closes.
	get_tree().paused = true
	_fx.blackout = maxf(0.0, _fx.blackout - dt * 3.0)
	_tip_time -= dt
	_tip.visible = _tip_time > 0.0
	if page == Page.FLYING:
		_fly(dt)
		for b in _beams:
			b.visible = false
	else:
		_fx.set_layer("flight", 0.0)
		_point()
		if page == Page.HEIGHT:
			_title.text = _height_text()


# --- Cards ----------------------------------------------------------------

func _point() -> void:
	var lit := -1
	var pressing := false
	for i in pointers.size():
		_beams[i].visible = not _player.flat
		if _player.flat:
			continue
		var from := pointers[i].global_position
		var hit := _card_on(from, -pointers[i].global_basis.z)
		var reach: float = hit.y if hit.x >= 0.0 else 0.5
		_beams[i].scale.z = maxf(0.01, reach)
		_beams[i].position.z = -reach / 2.0
		var hand := _player.hands[i]
		var touched := _touched(origin.global_transform * hand.transform.origin)
		if touched >= 0:
			lit = touched
			pressing = true
		elif hit.x >= 0.0:
			var pull := hand.get_float("trigger") > 0.6 or hand.is_button_pressed("ax_button")
			if pull or not pressing:
				lit = int(hit.x)
			pressing = pressing or pull
	if _player.flat:
		var mouse := get_viewport().get_mouse_position()
		var hit := _card_on(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		if hit.x >= 0.0:
			lit = int(hit.x)
			pressing = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		for i in mini(9, cards.size()):
			if Input.is_key_pressed(KEY_1 + i):
				lit = i
				pressing = true
	if lit != _lit:
		_lit = lit
		for i in cards.size():
			cards[i].scale = Vector3.ONE * (1.07 if i == lit else 1.0)
		if page == Page.POSES:
			_say_note()
		big.tell(lit)
	if not pressing:
		_clear = true
	elif _clear and lit >= 0:
		_clear = false
		_click.play()
		for h in _player.hands:
			h.buzz(0.3, 0.04)
		_does[lit].call()


## The card a ray meets and how far away it is, or -1.
func _card_on(from: Vector3, dir: Vector3) -> Vector2:
	var into := _board.global_transform.affine_inverse()
	var a := into * from
	var d := into.basis * dir
	if a.z <= 0.0 or d.z >= -0.001:
		return Vector2(-1, 0)
	var t := -a.z / d.z
	return Vector2(_card_at(a + d * t), t)


func _touched(at: Vector3) -> int:
	var p := _board.global_transform.affine_inverse() * at
	return _card_at(p) if absf(p.z) < TOUCH else -1


func _card_at(p: Vector3) -> int:
	for i in cards.size():
		var size: Vector2 = cards[i].get_meta("size", SIZE)
		if absf(p.x - cards[i].position.x) < size.x / 2.0 and absf(p.y - cards[i].position.y) < size.y / 2.0:
			return i
	return -1


# --- The free camera --------------------------------------------------------

func _fly(dt: float) -> void:
	var stick := Vector2.ZERO
	var rise := 0.0
	var fast := false
	if _player.flat:
		stick = Vector2(
			float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))).limit_length()
		rise = float(Input.is_key_pressed(KEY_SPACE)) - float(Input.is_key_pressed(KEY_C))
		fast = Input.is_key_pressed(KEY_SHIFT)
	else:
		stick = _player.hands[0].get_vector2("primary")
		var other := _player.hands[1].get_vector2("primary")
		if absf(other.x) < 0.4:
			_snap_ready = true
		elif absf(other.x) > 0.7 and absf(other.x) > absf(other.y) and _snap_ready:
			_snap_ready = false
			_turn(-signf(other.x) * deg_to_rad(30.0))
		if absf(other.y) > absf(other.x):
			rise = other.y
		fast = _player.hands.any(func(h: Hand) -> bool: return h.get_float("grip") > 0.6)
	if stick.length() < 0.15:
		stick = Vector2.ZERO
	if absf(rise) < 0.2:
		rise = 0.0
	var b := camera.global_basis.orthonormalized()
	# A light push creeps, a full one flies.
	var go := (b.x * stick.x - b.z * stick.y) * stick.length() + Vector3.UP * rise * absf(rise)
	go = go.limit_length() * FLY * Kitchen.K * (FAST if fast else 1.0)
	var eye := camera.global_position
	if go != Vector3.ZERO:
		var to := (eye + go * dt).clamp(HOUSE_FROM * Kitchen.K, HOUSE_TO * Kitchen.K)
		origin.global_position += to - eye
		eye = to
	_fx.set_layer("flight", move_toward(_fx.narrow_of("flight"), TUNNEL if go != Vector3.ZERO else 0.0, dt * 4.0))
	_game.kitchen.show_around(eye)
	var above := _player.global_position + Vector3(0, 0.7 if _player.prone else 2.0, 0)
	var gap := eye.distance_to(above)
	_you.visible = gap > 2.0
	_you.global_position = above + Vector3(0, gap * 0.03, 0)
	_you.pixel_size = clampf(gap, 2.0, 1000.0) * 0.0008


func _turn(angle: float) -> void:
	var pivot := camera.global_position
	origin.rotate_y(angle)
	origin.global_position += pivot - camera.global_position


## From inside, your head isn't drawn. From outside, it had better be.
func _fold_head(show_it: bool) -> void:
	var own := _player.own
	if own == null:
		return
	if show_it:
		for m: MeshInstance3D in own.rig.find_children("*", "MeshInstance3D", true, false):
			if m.skin != null and not m.visible:
				_head_parts.append(m)
		own.rig.skeleton.set_bone_pose_scale(own.rig.bones.head, Vector3.ONE)
	elif not _head_parts.is_empty():
		own.rig.hide_head()
	for m in _head_parts:
		m.visible = show_it
	if not show_it:
		_head_parts.clear()


# --- Buttons ----------------------------------------------------------------

func _on_button(button: String, hand: int) -> void:
	# Later, so that the same press doesn't also reach a body that just woke up.
	if button == "menu_button" or hand == 0 and button == "by_button":
		_toggle.call_deferred()
	elif hand == 0 and button == "ax_button" and not is_open() and not _player.playing:
		open_poses.call_deferred()
	elif is_open() and hand == 1 and button == "by_button":
		back.call_deferred()


func _toggle() -> void:
	if page == Page.FLYING:
		back()
	elif is_open():
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	if not _player.flat:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_P]:
		_toggle.call_deferred()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V and not is_open():
		open_poses.call_deferred()
	elif event is InputEventMouseMotion and page == Page.FLYING:
		_turn(-event.relative.x * 0.003)
		_pitch = clampf(_pitch - event.relative.y * 0.003, -1.5, 1.5)
		camera.rotation.x = _pitch


# --- Looks ------------------------------------------------------------------

func _paint(color: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if priority == 101 else BaseMaterial3D.CULL_BACK
	m.no_depth_test = true
	m.disable_fog = true
	m.albedo_color = color
	m.render_priority = priority
	return m


func _label(text: String, size: float, priority: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = size
	l.outline_size = 14
	l.outline_modulate = Color("2a1530")
	l.no_depth_test = true
	l.render_priority = priority
	l.outline_render_priority = priority - 1
	return l
