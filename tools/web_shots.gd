extends "res://tools/shots.gd"
## Pictures of the printed keyboard and mouse, the Web and the smartphone:
## tools/web_shots.gd --fixed-fps 72 -- FOLDER. FOLDER holds page_pc.png and page_phone.png to show as pages.


class Page extends "res://tests/web_tests.gd".Page:
	pass


func _run() -> void:
	RenderingServer.render_loop_enabled = false  # only what is saved gets drawn; needs --fixed-fps
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var page := Page.new()
	Browser.get_one()._android = page
	await wait(0.3)
	Captivity.hurry = true
	game.start(Friend.Mode.HUNTER)
	game._be_taken(false)
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	game.captivity.alone_for = 9999.0
	await wait(0.3)
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var con: Console = game.captivity.pastimes.console
	h.computer = Console.PLUGGED
	h.gamepad = Console.PLUGGED
	h.printed.keyboard = Console.PLUGGED
	con._show()
	game.captivity.pastimes.switch_to(Pastimes.Channel.COMPUTER)
	pl.flat = false
	pl.global_position = h.position + Vector3(-2.0, 0.05, -4.05)
	pl.active = false
	var eye := h.position + Vector3(-1.98, 1.45, -3.85)
	var tv := h.position + Dollhouse.TV + Vector3(0.1, 0.62, -0.25)
	con.desk.holding = null
	con.desktop.keyboard = true
	con.desktop.queue_redraw()
	await wait(1.0)
	con._view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await process_frame
	await still("1_home", eye, tv)
	con.desktop.page = Desktop.Page.WEB
	con.desktop.queue_redraw()
	await still("2_no_mouse", eye, tv)
	h.printed.mouse = Console.PLUGGED
	con.desktop.mouse = true
	con.desktop.arrow = Vector2(120, 90)
	await wait(0.2)
	con.desktop.read(Browser.get_one())
	con.desktop.queue_redraw()
	con.desk.glass.set_shader_parameter("page", _load("page_pc"))
	await still("3_web", eye, tv)
	await still("4_web_close", h.position + Vector3(-1.95, 1.15, -3.75), tv)
	await still("5_desk", h.position + Vector3(-1.4, 1.25, -4.1), h.position + WebDesk.AT + Vector3(0, 0.7, 0))
	await still("6_side", h.position + Vector3(-0.6, 1.3, -4.3), h.position + WebDesk.AT + Vector3(0, 0.6, 0.3))
	# The smartphone.
	pl.global_position = h.position + Vector3(0.6, 0.05, -3.6)
	var phone: Item = game._add_item("smartphone", pl.head())
	var hand: Hand = pl.hands[0]
	pl.camera.global_position = pl.global_position + Vector3(0, 1.5, 0)
	pl.camera.rotation = Vector3(-0.3, 0, 0)
	hand.global_position = pl.camera.global_transform * Vector3(-0.05, -0.12, -0.42)
	# As in the headset: palm to your face, thumb up.
	for h2 in pl.hands:
		h2.tracker = "left_hand" if h2.index == 0 else "right_hand"
	var eyes := pl.camera.global_basis
	hand.global_basis = Basis(eyes.z, -eyes.x, -eyes.y)
	hand.item = phone
	hand.gripping = true
	phone.grab(hand)
	page.wants_text = true
	await wait(0.2)
	var s: Smartphone = phone.get_child(phone.get_child_count() - 1)
	s._glass.set_shader_parameter("page", _load("page_phone"))
	# The other one points at it, palm down.
	pl.hands[1].global_basis = Basis(-eyes.y, eyes.z, -eyes.x)
	pl.hands[1].global_position = s.to_global(Vector3(0.03, 0.02, 0.03)) - pl.hands[1].fingers().x * WebDesk.TIP
	await still("7_phone", pl.camera.global_position, s.global_position)
	page.wants_text = false
	pl.hands[1].global_position = pl.head() + Vector3(1, 0, 0)
	await still("8_phone_close", s.to_global(Vector3(0.05, 0.02, 0.3)), s.global_position)
	page.wants_text = true
	pl.hands[1].global_position = s.to_global(Vector3(0.03, -0.1, 0.02)) - pl.hands[1].fingers().x * WebDesk.TIP
	await still("9_phone_keys", pl.head(), s.global_position)
	quit()


func _load(what: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(out.path_join(what + ".png")))


func still(file: String, from: Vector3, at: Vector3) -> void:
	await wait(0.05)
	RenderingServer.render_loop_enabled = true
	await shot(file, from, at)
	RenderingServer.render_loop_enabled = false
