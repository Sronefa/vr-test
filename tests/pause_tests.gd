extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/pause_tests.gd
## The pause menu, the free camera and the height option in the real game, moved by
## made-up controllers and a made-up head. A folder after "--" saves pictures there.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var menu: Pause
var hands: Array[XRControllerTracker] = []
var head := Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
var at: Array[Vector3] = [Vector3(-0.25, 1.1, -0.35), Vector3(0.25, 1.1, -0.35)]
var aim: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var out := ""


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
		RenderingServer.render_loop_enabled = false  # drawing every frame would take ages
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


## Physics stands still during a pause, so this counts frames.
func step(n := 1) -> void:
	for i in n:
		for k in 2:
			hands[k].set_pose("grip", Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), at[k]), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
			hands[k].set_pose("aim", Transform3D(aim[k], at[k]), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
		pl.camera.transform = head
		menu.camera.transform = head
		await process_frame


func press(k: int, button: String) -> void:
	hands[k].set_input(button, true)
	await step(3)
	hands[k].set_input(button, false)
	await step(3)


func pull(k: int, card: int) -> void:
	var target := menu.cards[card].global_position
	var from := menu.origin.global_transform * at[k]
	aim[k] = menu.origin.global_basis.inverse() * Basis.looking_at(target - from)
	await step(2)
	hands[k].set_input("trigger", 1.0)
	await step(2)
	hands[k].set_input("trigger", 0.0)
	await step(3)


func shot(file: String) -> void:
	if out == "":
		return
	RenderingServer.render_loop_enabled = true
	await step(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(file + ".jpg"), 0.9)
	RenderingServer.render_loop_enabled = false


func fresh(pos: Vector3) -> void:
	game.to_menu()
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	pl.put(pos, 0.0)
	await step(60)


func _run() -> void:
	for k in 2:
		var t := XRControllerTracker.new()
		t.name = ["left_hand", "right_hand"][k]
		t.type = XRServer.TRACKER_CONTROLLER
		t.hand = XRPositionalTracker.TRACKER_HAND_LEFT if k == 0 else XRPositionalTracker.TRACKER_HAND_RIGHT
		XRServer.add_tracker(t)
		hands.append(t)
	var scene := load("res://scenes/main.tscn") as PackedScene
	game = scene.instantiate()
	game.made_up_headset = true
	game.SAVE = "user://test_pause.cfg"
	game.SETTINGS = "user://test_pause_settings.cfg"
	root.add_child(game)
	pl = game.player
	menu = game.pause
	pl.lift = 0.0
	await step(60)
	await shot("main_menu")
	head = Transform3D(Basis.looking_at(Vector3(0.75, -0.65, -0.7)), Vector3(0, 1.6, 0))
	await shot("main_menu_options")
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	await _check_pause()
	await _check_tilted()
	await _check_flight()
	await _check_holds()
	await _check_poses()
	await _check_actions()
	await _check_cheats()
	await _check_height()
	await _check_leaving()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SETTINGS))
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _check_pause() -> void:
	await fresh(Vector3(-10, 0.05, 20))
	var clock: float = game.clock
	var where := pl.global_position
	var eye := pl.head()
	await press(0, "menu_button")
	check(menu.page == Pause.Page.PAUSED and paused, "the menu button pauses")
	check(menu.camera.current and menu.origin.current, "the view moves to the second pair of eyes")
	check(menu.camera.global_position.distance_to(eye) < 0.01, "which are where yours were")
	clock = game.clock
	await shot("pause")
	await step(100)
	check(game.clock == clock, "time stands still")
	await press(1, "ax_button")
	check(pl.velocity.y <= 0.0 and pl.global_position == where, "A doesn't make the body jump")
	# The player turns and walks around the room before going on.
	var facing := pl.facing()
	if not menu.is_open():
		await press(0, "by_button")
	check(menu.is_open(), "Y pauses too")
	facing = pl.facing()
	eye = pl.head()
	var moved := Transform3D(Basis(Vector3.UP, 1.1), Vector3(0.8, 0, 0.5))
	head = moved * head
	for k in 2:
		at[k] = moved * at[k]
	await step(5)
	menu.recentre()
	await step(2)
	check(menu.camera.global_position.distance_to(eye) < 0.01, "recentring puts the menu back in front")
	await shot("pause_turned")
	await pull(1, 0)
	check(not menu.is_open() and not paused, "pointing at RESUME and pulling the trigger goes on")
	check(pl.camera.current and pl.origin.current, "back in your own eyes")
	await step(30)
	check(pl.global_position.distance_to(where) < 0.02 and pl.facing().dot(facing) > 0.999,
		"in the same place, looking the same way (%.3f m)" % pl.global_position.distance_to(where))


## Looking down with the stick, then a pause: standing, and lying on your back.
func _check_tilted() -> void:
	for lying: bool in [false, true]:
		var how := "on your back" if lying else "standing"
		pl.look_level()
		head = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) if lying else Basis.IDENTITY, Vector3(0, 0.4 if lying else 1.6, 0))
		at = [Vector3(-0.25, 1.1, -0.35), Vector3(0.25, 1.1, -0.35)]
		await fresh(Vector3(-10, 0.05, 20))
		hands[1].set_input("primary", Vector2(0, -1))
		await step(105 if lying else 40)
		hands[1].set_input("primary", Vector2.ZERO)
		await step(5)
		await shot("look_down_" + ("lying" if lying else "standing"))
		var eye := pl.camera.global_transform
		var where := pl.global_position
		await press(0, "menu_button")
		check(menu.is_open() and menu.camera.global_position.distance_to(eye.origin) < 0.02, "a tilted view and a pause, %s" % how)
		var to_cards := (menu.cards[1].global_position - menu.camera.global_position).normalized()
		check((-menu.camera.global_basis.z).angle_to(to_cards) < deg_to_rad(25), "the cards are in front of you")
		await press(0, "menu_button")
		await step(20)
		check(pl.camera.global_position.distance_to(eye.origin) < 0.02
			and pl.camera.global_basis.z.angle_to(eye.basis.z) < 0.02, "and the same view afterwards")
		check(pl.global_position.distance_to(where) < 0.02, "from the same place")
	pl.look_level()
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))


func _check_flight() -> void:
	await fresh(Vector3(-10, 0.05, 20))
	var where := pl.global_position
	var eye := pl.head()
	var hp := pl.health.hp.duplicate()
	await press(0, "menu_button")
	await pull(1, 2)
	check(menu.page == Pause.Page.FLYING, "FREE CAMERA starts the flight")
	hands[0].set_input("primary", Vector2(0, 1))
	await step(72)
	var gone := menu.camera.global_position.distance_to(eye)
	check(absf(gone - Pause.FLY * Kitchen.K) < 1.0, "a second of flight (%.1f m)" % gone)
	check(menu._fx.narrowness() > 0.3, "the edges are dark while moving")
	hands[0].set_input("primary", Vector2.ZERO)
	hands[1].set_input("primary", Vector2(0, 1))
	await step(20)
	check(menu.camera.global_position.y > eye.y + 1.0, "the right stick goes up")
	hands[1].set_input("primary", Vector2(1, 0))
	var spot := menu.camera.global_position
	await step(20)
	check(absf((-menu.camera.global_basis.z).signed_angle_to(pl.facing(), Vector3.UP) - deg_to_rad(30)) < 0.02, "and turns by one step")
	check(menu.camera.global_position.distance_to(spot) < 0.01, "on the spot")
	hands[1].set_input("primary", Vector2.ZERO)
	await step(40)
	check(menu._fx.narrowness() < 0.01, "standing still clears the view")
	if out != "":
		var target := pl.global_position + Vector3(0, 1.0, 0)
		for view: Array in [["body", Vector3(1.2, 0.6, -2.4)], ["room", Vector3(40, 60, 40)]]:
			var from: Vector3 = target + view[1]
			menu.origin.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
			head = Transform3D(Basis.looking_at(target - from), Vector3(0, 1.6, 0))
			await step(1)
			menu.origin.global_position += from - menu.camera.global_position
			await shot("fly_" + view[0])
		head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	hands[0].set_input("primary", Vector2(0, 1))
	hands[1].set_input("grip", 1.0)
	await step(72 * 20)
	var far := menu.camera.global_position
	check(far == far.clamp(Pause.HOUSE_FROM * Kitchen.K, Pause.HOUSE_TO * Kitchen.K), "the flight ends at the edge of the house")
	hands[0].set_input("primary", Vector2.ZERO)
	hands[1].set_input("grip", 0.0)
	await press(1, "by_button")
	check(menu.page == Pause.Page.PAUSED and menu.camera.global_position.distance_to(eye) < 0.01, "B returns to the body")
	check(not pl.prone, "without making it lie down")
	await press(1, "by_button")
	check(not menu.is_open() and not pl.prone, "B again goes on")
	check(pl.own == null or pl.own.rig.skeleton.get_bone_pose_scale(pl.own.rig.bones.head).x < 0.01, "your own head is out of sight again")
	await step(20)
	check(pl.global_position.distance_to(where) < 0.02 and pl.health.hp == hp, "unmoved and unharmed")


func _check_holds() -> void:
	var k := Kitchen.K
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	at = [Vector3(-0.2, 1.75, -0.45), Vector3(0.2, 1.75, -0.45)]
	await fresh(Vector3(4.0 * k, 0.05, Kitchen.COUNTER_FRONT * k + 1.15))
	hands[0].set_input("grip", 1.0)
	await step(10)
	for i in 40:
		at[0].y -= 0.02
		await step()
	var height := pl.global_position.y
	check(pl.hands[0].climbing != null and height > 0.5, "hanging from the towel (%.2f m up)" % height)
	await press(0, "menu_button")
	# Arms down and hands open, as anyone would.
	hands[0].set_input("grip", 0.0)
	at[0] = Vector3(-0.3, 0.8, 0.1)
	await step(30)
	await press(0, "menu_button")
	await step(72)
	check(pl.hands[0].climbing != null and absf(pl.global_position.y - height) < 0.05, "still hanging there afterwards (%.2f m up)" % pl.global_position.y)
	hands[0].set_input("grip", 1.0)
	await step(5)
	for i in 10:
		at[0].y -= 0.02
		await step()
	check(pl.global_position.y > height + 0.1, "after a squeeze you climb on")
	hands[0].set_input("grip", 0.0)
	await step(5)
	check(pl.hands[0].climbing == null, "and letting go lets go")


func _check_poses() -> void:
	at = [Vector3(-0.25, 1.1, -0.35), Vector3(0.25, 1.1, -0.35)]
	await fresh(Vector3(-10, 0.05, 20))
	await press(0, "ax_button")
	check(menu.page == Pause.Page.POSES and paused, "X opens the poses")
	await shot("poses")
	check(not menu._shade.visible, "and the room behind them stays bright")
	var low := 0
	for c in menu.cards:
		var off := c.global_position - menu.camera.global_position
		low += int(atan2(off.y, Vector2(off.x, off.z).length()) < deg_to_rad(-14.0))
	check(menu.cards.size() == Pause.POSE_CARDS.size() + 1 and low == menu.cards.size(), "all of them below what you look at")
	aim[1] = menu.origin.global_basis.inverse() * Basis.looking_at(menu.cards[7].global_position - menu.origin.global_transform * at[1])
	await step(3)
	check("rayon" in menu._note.text, "pointing at one says what it is for")
	await shot("poses_pointing")
	await press(1, "by_button")
	check(not menu.is_open() and not pl.prone, "B closes them again, and nothing else")
	await press(0, "menu_button")
	await pull(1, 1)
	check(menu.page == Pause.Page.POSES, "they are in the pause menu too")
	await pull(1, 0)
	await step(60)
	check(not paused and pl.rest.on, "the first card sits you down")
	var eye := pl.head()
	await press(0, "menu_button")
	check(menu.camera.global_position.distance_to(eye) < 0.03, "a pause while sitting keeps the view low")
	await press(0, "menu_button")
	await step(20)
	check(pl.rest.on and pl.head().distance_to(eye) < 0.03, "and you still sit afterwards")
	await press(0, "ax_button")
	await pull(1, 0)
	await step(60)
	check(not pl.rest.on and absf(pl.head().y - pl.global_position.y - Player.EYES) < 0.05, "GET UP gets you up")


func card(heading: String) -> int:
	for i in menu.cards.size():
		if heading in (menu.cards[i].get_child(1) as Label3D).text:
			return i
	check(false, "there is a card %s" % heading)
	return 0


## The big pages, pointed at from where you stand.
func _check_actions() -> void:
	await fresh(Vector3(-10, 0.05, 20))
	await press(0, "menu_button")
	await shot("paused")
	await pull(1, card("ACTIONS"))
	check(menu.page == Pause.Page.ACTIONS, "ACTIONS is in the pause menu")
	await shot("actions")
	await pull(1, card("IN HER HAND"))
	check(card("SQUEEZE") > 0, "a category on the left opens its cards")
	await shot("actions_hand")
	await pull(1, card("HER FEET"))
	aim[1] = menu.origin.global_basis.inverse() * Basis.looking_at(menu.cards[card("HOVERING FOOT")].global_position - menu.origin.global_transform * at[1])
	await step(3)
	check(menu.big._name.text == "HOVERING FOOT" and "Last changed in" in menu.big._words.text and menu.big._large.visible, "pointing at one shows it large, with a few words")
	await shot("actions_feet")
	await pull(1, card("STEPPED ON"))
	check(menu.page == Pause.Page.WAYS, "one with variants asks which")
	await shot("actions_ways")
	await pull(0, card("BACK"))
	check(menu.page == Pause.Page.ACTIONS and card("STEPPED ON") > 0, "BACK, with the other hand, to the same category")
	await pull(1, card("STEPPED ON"))
	await pull(1, card("HER HEEL"))
	await pull(1, card("HER HEEL"))
	check(not paused and pl.held and game.captivity.visit.what == "crush", "pointing at a variant puts you in her hand")
	await step(40)
	await shot("actions_started")
	game.leave()
	await step(30)


func _check_cheats() -> void:
	await fresh(Vector3(-10, 0.05, 20))
	await press(0, "menu_button")
	await pull(1, card("CHEATS"))
	await shot("cheats")
	await pull(1, card("NUMBERS"))
	await shot("numbers")
	await pull(1, card("-"))
	await pull(1, card("-"))
	check(pl.health.hp[0] == BodyHealth.MAX_HP[0] - 5.0, "minus takes something off, once you have said yes")
	await pull(1, card("EVELYN"))
	await shot("numbers_evelyn")
	await press(1, "by_button")
	check(menu.page == Pause.Page.CHEATS, "B goes back to the cheats")
	await pull(1, card("ITEMS"))
	await shot("items")
	await pull(1, card("NEST FURNITURE"))
	await shot("items_nest")
	await pull(1, card("TOOLS"))
	var before: int = game._items.size()
	await pull(1, card("GRAPPLING HOOK"))
	await pull(1, card("PARACHUTE"))
	check(game._items.size() == before + 2 and menu.page == Pause.Page.ITEMS, "items come one after the other, without leaving the menu")
	await press(1, "by_button")
	await pull(1, card("IN VIEW"))
	check(game.showing_numbers(), "the numbers stay in view")
	await press(0, "menu_button")
	await step(60)
	await shot("panel")
	game.show_numbers(false)
	game.leave()
	await step(30)


func _check_height() -> void:
	# Lying on a bed in the real world.
	head = Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0))
	at = [Vector3(-0.25, 0.3, -0.35), Vector3(0.25, 0.3, -0.35)]
	game.leave()
	await step(30)
	check(pl.head().y - pl.global_position.y < 0.6, "someone lying down starts out low")
	await press(0, "menu_button")
	check(menu.page == Pause.Page.OPTIONS, "before a run the menu button opens the options")
	await pull(1, 0)
	check(menu.page == Pause.Page.HEIGHT, "with your height in them")
	await pull(1, 0)
	await shot("options")
	check(absf(menu.camera.global_position.y - pl.global_position.y - Player.EYES) < 0.03, "STAND ME UP shows at once")
	await press(1, "by_button")
	check(menu.page == Pause.Page.OPTIONS, "B goes back one page")
	await press(1, "by_button")
	await step(30)
	check(game.phase == game.Phase.MENU and not paused, "and back to the main menu")
	await fresh(Vector3(-10, 0.05, 20))
	check(absf(pl.head().y - pl.global_position.y - Player.EYES) < 0.03, "eyes at standing height (%.2f)" % (pl.head().y - pl.global_position.y))
	pl.toggle_prone()
	await step(60)
	check(absf(pl.head().y - pl.global_position.y - Player.EYE_PRONE) < 0.03, "lying down in the game still works (%.2f)" % (pl.head().y - pl.global_position.y))
	await press(0, "menu_button")
	check(absf(menu.camera.global_position.y - pl.head().y) < 0.02, "a pause while lying down keeps the view low")
	await press(0, "menu_button")
	pl.toggle_prone()
	await step(60)
	check(absf(pl.head().y - pl.global_position.y - Player.EYES) < 0.03, "and up again")
	await press(0, "menu_button")
	await pull(1, 3)
	await pull(1, 0)
	check(menu.page == Pause.Page.HEIGHT, "the height is in the pause menu too")
	var lift := pl.lift
	await pull(1, 1)
	check(is_equal_approx(pl.lift, lift + Pause.STEP), "HIGHER")
	await pull(1, 2)
	await pull(1, 2)
	check(is_equal_approx(pl.lift, lift - Pause.STEP), "LOWER")
	var saved := ConfigFile.new()
	saved.load(game.SETTINGS)
	check(is_equal_approx(saved.get_value("player", "lift", 0.0), pl.lift), "the height is remembered")
	await pull(1, 3)
	check(pl.lift == 0.0, "NO OFFSET")
	await pull(1, 4)
	check(menu.page == Pause.Page.OPTIONS, "BACK")
	await _check_shadows()
	await _check_vibration()
	await pull(1, 3)
	check(menu.page == Pause.Page.PAUSED, "BACK again")
	await press(0, "menu_button")


func _check_shadows() -> void:
	await pull(1, 1)
	check(menu.page == Pause.Page.SHADOWS, "the options have shadows")
	var light: HouseLight = game.kitchen.light
	for level in [0, 1, 3, 2]:
		await pull(1, level)
		var said := (menu.cards[level].get_child(1) as Label3D).text
		check(HouseLight.shadows == level and "> " in said, "shadows %s" % HouseLight.LEVELS[level].name)
		if level == 0:
			check(light._shade.render_target_update_mode == SubViewport.UPDATE_DISABLED, "OFF doesn't draw her twice")
		else:
			check(light._shade.size.x == HouseLight.LEVELS[level].pixels, "at once, behind the menu")
	await shot("shadows")
	await pull(1, 1)
	await pull(1, 4)
	check(game.counting(), "the frame counter")
	var saved := ConfigFile.new()
	saved.load(game.SETTINGS)
	check(saved.get_value("graphics", "shadows", -1) == 1 and saved.get_value("graphics", "frame_counter", false), "both are remembered")
	await pull(1, 4)
	await pull(1, 2)
	await pull(1, 5)
	check(menu.page == Pause.Page.OPTIONS and not game.counting(), "and back")


func _check_vibration() -> void:
	await pull(1, 2)
	check(menu.page == Pause.Page.VIBRATION, "the options have vibration")
	await shot("vibration")
	await pull(1, 0)
	pl.hands[0].still()
	pl.hands[0].buzz(1.0, 0.5)
	check(Hand.vibration == 0 and pl.hands[0].shaking() == 0.0, "OFF is off")
	await pull(1, 1)
	var saved := ConfigFile.new()
	saved.load(game.SETTINGS)
	check(saved.get_value("player", "vibration", -1) == 1, "it is remembered")
	pl.hands[0].still()
	pl.hands[0].buzz(1.0, 0.5)
	check(is_equal_approx(pl.hands[0].shaking(), 0.5), "SOFT is half")
	await pull(1, 2)
	await pull(1, 4)
	check(menu.page == Pause.Page.OPTIONS and Hand.vibration == 2, "back with NORMAL")


func _check_leaving() -> void:
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	at = [Vector3(-0.25, 1.1, -0.35), Vector3(0.25, 1.1, -0.35)]
	for way: String in ["playing", "pinned", "dying", "caught", "kept", "enthralled"]:
		await fresh(Vector3(-10, 0.05, 20))
		match way:
			"pinned":
				pl.toggle_prone()
				await step(20)
				pl.take_foot(pl.global_position + Vector3(0, 0, 3.0), 0.0, Friend.STOMP_FORCE, "test")
			"dying":
				pl.health.die_of("a test")
			"caught":
				game._on_captured()
				await step(72 * 5)
			"kept":
				game._on_captured()
				game.captivity.trip.arrive()
				await step(72 * 14)
			"enthralled":
				game._enthralled = Enthralled.new(game, "")
				game._begin_ending("enthralled")
				await step(72 * 12)
		await press(0, "menu_button")
		check(menu.is_open(), "a pause while %s" % way)
		await pull(1, 6)
		check(menu.is_open(), "MAIN MENU asks first")
		await pull(1, 6)
		await step(10)
		check(game.phase == game.Phase.MENU and not paused and game._menu.visible and game.captivity == null
			and not pl.limp and not pl.is_pinned and pl.global_position.distance_to(Kitchen.HOME) < 0.3, "then leaves")
	await fresh(Vector3(-10, 0.05, 20))
	await step(200)
	check(game.phase == game.Phase.PLAYING and not pl.health.dead and game._hint != null, "and a new run starts clean")
