extends "res://tools/shots.gd"
## Pictures of the mouse hole with everything in it, and of where you get it:
## tools/den_shots.gd -- FOLDER [den | screen | heists | room | photos]


## Nothing is drawn while it waits, which takes a fraction of the time. Needs --fixed-fps.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	await wait(0.3)
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	pl.health.died.disconnect(game._on_died)
	var parts := OS.get_cmdline_user_args().slice(1)
	pl.global_position = Kitchen.HOME + Vector3(-3.4, 0.05, 0.3)
	await wait(0.3)
	if parts.is_empty() or "den" in parts:
		await _den()
	if parts.is_empty() or "screen" in parts:
		await _screen()
	if parts.is_empty() or "heists" in parts:
		await _heists()
	if parts.is_empty() or "room" in parts:
		await _room()
	if parts.is_empty() or "photos" in parts:
		await _photos()
	quit()


func _inside(file: String, from: Vector3, at: Vector3) -> void:
	await shot(file, Kitchen.HOME + from, Kitchen.HOME + at)


func furnish() -> void:
	for i: Item in get_nodes_in_group("items"):
		if i.kind in Item.DEN:
			i.queue_free()
	for f: Array in [["battery", Den.CRADLE + Vector3(0, 0.45, 0), PI / 2.0], ["den_tv", Vector3(-4.0, 0.7, -2.1), PI], ["den_console", Vector3(-2.5, 0.2, -2.0), PI - 0.3],
			["den_computer", Vector3(-1.9, 0.4, -2.1), PI + 0.2], ["den_printer", Vector3(-6.9, 0.6, 0.4), -PI / 2.0]]:
		var i: Item = game._add_item(f[0], Kitchen.HOME + f[1])
		i.rotation.y = f[2]
		i.uses = 1000
		if game.heists.loose.has(f[0]):
			game.heists.loose[f[0]] = true
			game.heists._items[f[0]] = i
	await wait(2.0)


func _den() -> void:
	await _inside("den_empty", Vector3(-1.0, 1.5, 1.6), Vector3(-6.5, 0.8, -1.0))
	await furnish()
	game._hint_time = 0.0
	await _inside("den_from_door", Vector3(-1.0, 1.6, 1.4), Vector3(-6.0, 0.7, -1.0))
	await _inside("den_from_bed", Vector3(-7.0, 1.7, -0.9), Vector3(-2.0, 0.6, 0.6))
	await _inside("den_battery", Vector3(-4.2, 1.1, 0.7), Vector3(-5.3, 0.3, 1.9))
	await _inside("den_printer", Vector3(-5.4, 1.1, 0.3), Vector3(-7.0, 0.5, 0.4))
	await _inside("den_machines", Vector3(-3.4, 1.1, -0.5), Vector3(-3.2, 0.3, -2.1))
	print("draws %d, triangles %d k" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _screen() -> void:
	await furnish()
	var den: Den = game.den
	game.player.global_position = Kitchen.HOME + Vector3(-4.0, 0.05, 0.6)
	var from := Vector3(-4.0, 1.0, -0.35)
	var at := Vector3(-4.0, 0.8, -2.1)
	for n in den.channels().size():
		if "games" in OS.get_cmdline_user_args():
			break
		den.channel = n
		den.change(0)
		game.friend._place_at(Den.CAMERAS[clampi(n - 5, 0, 3)][3] * Kitchen.K * Vector3(1, 0, 1), 0.6)
		await wait(6.0)
		for i in 30:
			await process_frame  # the hidden cameras need a few
		await _inside("tv_%d_%s" % [n, den.now()[0]], from, at)
	den.channel = 0
	den.change(0)
	for which in [1, 2, 3]:
		den.games.open(which)
		for i in 72 * 24:
			den.games.step(1.0 / 72.0, Vector2(sin(i * 0.02) * 0.6, 0.8 if which == 2 else 0.0), i % 45 == 0)
			if den.games.done > 0.0:
				break
		await wait(0.6)
		await _inside("game_%d" % which, from, at)


func _heists() -> void:
	var parts := OS.get_cmdline_user_args().slice(1)
	var k := Kitchen.K
	var pl: Player = game.player
	game.den.leave()
	for s: Array in [["heist_keys", Vector3(24, 0, 70), Hall.BOWL + Vector3(3.2, 0.7, 0.9), Hall.BOWL + Vector3(1.9, 0.35, 0)],
			["heist_shelf", Vector3(80, 0, 60), Vector3(84, 23, 62), Vector3(80, 18, 90)],
			["heist_tv", Vector3(80, 0, 60), Vector3(80.0, 22.9, 88.7), Vector3(77.9, 22.3, 90)],
			["heist_computer", Vector3(-20, 0, 60), Vector3(-13.3, 10.5, 86.0), Vector3(-12.5, 10.1, 87.2)],
			["heist_boot", Vector3(-20, 0, 60), Vector3(-34.5, 1.9, 70.5), Vector3(-37, 0.9, 78)],
			["heist_boot_inside", Vector3(-38, 0, 78), Vector3(-37.2, 0.7, 79.9), Vector3(-32.6, 0.3, 80.9)],
			["heist_junk", Vector3(-10, 0, 50), Vector3(8.2, 16.0, 47.2), Vector3(10.4, 15.1, 47.6)],
			["heist_remote", Vector3(80, 0, 60), Vector3(75.6, 7.7, 69.2), Vector3(74.6, 7.2, 67.6)]]:
		pl.global_position = s[1] * k + Vector3(0, 0.05, 0)
		pl.velocity = Vector3.ZERO
		await wait(0.3)
		if parts.size() < 2 or s[0] in parts:
			await shot(s[0], s[2] * k, s[3] * k)


func add(kind: String, at: Vector3, yaw := 0.0, look := -1) -> Item:
	var i: Item = game._add_item(kind, Kitchen.HOME + at, look)
	i.rotation.y = yaw
	return i


func hang(kind: String, at: Vector3, look := -1) -> Item:
	var i := add(kind, at, 0.0, look)
	var n: Vector3 = game.den.decor.contact(at, 0.8, true).get("n", Vector3.BACK)
	if n.y == 0.0:
		i.global_basis = Basis.looking_at(n)
	game.den.decor._hang(i)
	return i


## From a mess to a room to be proud of.
func _room() -> void:
	game.player.global_position = Kitchen.HOME + Vector3(3.0, 0.05, 2.2)
	var d: DenDecor = game.den.decor
	var from := [["door", Vector3(0.6, 1.75, 1.5), Vector3(-6.0, 0.8, -0.8)], ["bed", Vector3(-7.2, 1.8, 0.4), Vector3(-1.0, 0.7, -0.4)], ["tv", Vector3(-3.6, 1.5, 1.4), Vector3(-4.4, 1.1, -2.3)], ["other", Vector3(-3.6, 1.6, -1.2), Vector3(-4.2, 1.0, 2.3)]]
	game._hint_time = 0.0
	for f: Array in from:
		await _inside("room_1mess_" + f[0], f[1], f[2])
	for p: Dictionary in d.dirt.pieces:
		p.left = 0.0
	d.dirt._refresh()
	d._paint_room()
	for i: Item in get_nodes_in_group("items"):
		if i.kind in ["nest_rug", "nest_broom"]:
			i.queue_free()
	await wait(0.4)
	for f: Array in from:
		await _inside("room_2clean_" + f[0], f[1], f[2])
	add("battery", Den.CRADLE + Vector3(0, 0.45, 0), PI / 2.0).uses = 1000
	add("nest_desk", Vector3(-4.2, 0.5, -2.1), PI)
	add("nest_spool", Vector3(-1.7, 0.5, -2.0))
	add("nest_bed", Vector3(-6.5, 0.4, 1.75), PI)
	add("nest_button", Vector3(-4.2, 0.1, 0.2))
	add("nest_cap", Vector3(-2.6, 0.4, 0.9))
	add("nest_speaker", Vector3(-6.0, 0.6, -2.2), PI)
	add("nest_figure", Vector3(-1.7, 1.2, -1.8), PI, 2)
	add("den_printer", Vector3(-7.2, 0.6, -0.4), -PI / 2.0)
	add("nest_photo_printer", Vector3(0.2, 0.4, -2.1), PI)
	await wait(1.2)
	add("den_tv", Vector3(-4.4, 1.4, -2.2), PI)
	add("den_computer", Vector3(-3.2, 1.2, -2.2), PI)
	add("den_console", Vector3(-5.2, 0.9, -2.0), PI)
	add("nest_chair", Vector3(-4.3, 0.5, -1.1), 0.0)
	hang("nest_sign", Vector3(-4.2, 2.35, -2.3), 1)
	hang("nest_fairy", Vector3(-6.4, 2.1, 2.3))
	hang("nest_curtain", Vector3(-7.7, 1.4, 0.9), 2)
	var shelf := hang("nest_shelf", Vector3(-2.05, 1.5, 2.4))
	d.words = "GAMER"
	d.paint = {"walls": {"tint": "3a3560", "next": "", "part": 0.0}, "ceiling": {"tint": "2b2838", "next": "", "part": 0.0}}
	var z := DenRoom.SIDE - 0.02
	d.strips = [PackedVector3Array([Vector3(-7.95, 2.85, -z), Vector3(3.3, 2.85, -z)]), PackedVector3Array([Vector3(-7.95, 2.85, z), Vector3(-1.5, 2.85, z)])]
	d.lines = []
	for n in 3:
		var star := PackedVector3Array()
		for i in 6:
			star.append(Vector3(-6.6 + n * 0.55, 1.75 + 0.25 * (n % 2), -z + 0.02) + Vector3(sin(i * TAU * 2.0 / 5.0), cos(i * TAU * 2.0 / 5.0), 0) * 0.2)
		d.lines.append({"color": DenThings.COLORS[[1, 4, 0][n]], "n": Vector3.BACK, "points": star})
	for n in 4:
		var image := Image.create(320, 240 if n % 2 == 0 else 420, false, Image.FORMAT_RGB8)
		for y in image.get_height():
			for x in image.get_width():
				image.set_pixel(x, y, Color.from_hsv(fmod(n * 0.27 + y * 0.0008, 1.0), 0.55, 0.45 + 0.5 * y / image.get_height()) if Vector2(x - 160, y - 110).length() > 60 else Color("ffe8b0"))
		var id := Photos.add(image)
		hang(["nest_photo", "nest_poster", "nest_instant", "nest_photo"][n], Vector3(-5.0 + n * 0.8, 1.5 + 0.12 * (n % 2), 2.3), id)
	await wait(1.0)
	for n in 3:
		add("nest_figure", shelf.global_position - Kitchen.HOME + Vector3(-0.45 + 0.45 * n, 0.32, -0.05), PI, n)
	var hung := d.pictures()
	if hung.size() > 2:
		d.links = [[d._pin_of(hung[0]), d._pin_of(hung[1])], [d._pin_of(hung[1]), d._pin_of(hung[2])]]
	d._redraw()
	await wait(2.0)
	game._hint_time = 0.0
	game._hint.text = ""
	for t: int in [0, 5, 1]:
		d.tint = t
		game.den.on.lamp = t == 5  # one with the bulb, too
		game.den._light()
		await wait(0.3)
		for f: Array in from:
			await _inside("room_3neon%d_%s" % [t, f[0]], f[1], f[2])
	print("draws %d, triangles %d k, cosy %.2f" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, d.cosy()])


## A polaroid of what is in front of you, and the pages on the computer.
func _photos() -> void:
	await furnish()
	var d: DenDecor = game.den.decor
	var pl: Player = game.player
	pl.global_position = Kitchen.HOME + Vector3(1.6, 0.05, 1.8)
	await wait(0.3)
	var cam := add("nest_polaroid", Vector3(-1.4, 1.4, 1.2))
	cam.freeze = true
	cam.global_basis = Basis.looking_at(Vector3(-1, -0.15, -0.5))
	cam.holder = null
	var h := pl.hands[1]
	h.item = cam
	d.photo._snap(h)
	h.item = null
	for i in 20:
		await process_frame
	var image := Photos.texture(Photos.all()[-1]).get_image()
	image.save_png(out.path_join("photo_polaroid.png"))
	var print_: Item = d.photo._out.get("item")
	for share: float in [0.15, 0.5, 1.0]:
		await wait(28.0 * 0.33 if share > 0.15 else 1.2)
		await shot("photo_develops_%d" % roundi(share * 100), cam.global_position + Vector3(-0.55, 0.5, -0.45), print_.global_position)
	d.photo.capture()
	await process_frame
	var pc: Desktop = game.den.desktop
	for page: int in [Desktop.Page.HOME, Desktop.Page.PHOTOS, Desktop.Page.PHOTO, Desktop.Page.SIGN, Desktop.Page.MARKET]:
		pc.page = page
		if page == Desktop.Page.PHOTOS or page == Desktop.Page.SIGN:
			pc.apps.open(page)
		if page == Desktop.Page.PHOTO:
			pc.apps._open = Photos.all()[0]
		if page == Desktop.Page.MARKET:
			pc.market.turn()
			pc.market.turn()
			pc.market.turn()
		pc.queue_redraw()
		game.den.channel = game.den.channels().find(["computer", 0])
		game.den.change(0)
		pc.page = page
		await wait(1.0)
		await _inside("photo_page_%d" % page, Vector3(-4.0, 1.0, -0.6), Vector3(-4.0, 0.8, -2.1))
