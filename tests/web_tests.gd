extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/web_tests.gd
## The printed keyboard and mouse, the Web on the computer, and the smartphone. The page
## itself is a stand-in here; the real one is tested by tests/browser_device on Android.

var game: Node3D
var _count := 0
var _failed := 0


class Page extends RefCounted:
	var opened := []
	var said := []
	var url := ""
	var up := false
	var wants_text := false
	var wrong := ""

	func engine() -> String: return "stand-in"
	func open(_id: int, w: int, h: int, dpi: int, to: String) -> void:
		opened.append([w, h, dpi])
		url = to
		up = true
	func close() -> void: up = false
	func update() -> PackedFloat32Array: return PackedFloat32Array([1, -1, 0, 1])
	func is_open() -> bool: return up
	func address() -> String: return url
	func title() -> String: return "A page"
	func trouble() -> String: return wrong
	func progress() -> int: return 100
	func writable() -> bool: return wants_text
	func can_back() -> bool: return true
	func go(to: String) -> void: url = to
	func back() -> void: said.append("back")
	func rest(on: bool) -> void: said.append("rest" if on else "wake")
	func touch(what: int, x: float, y: float) -> void: said.append([what, x, y])
	func hover(_x: float, _y: float) -> void: pass
	func scroll(_x: float, _y: float, clicks: float) -> void: said.append(["scroll", clicks])
	func type(text: String) -> void: said.append(text)
	func key(code: int) -> void: said.append(code)


func _initialize() -> void:
	Rig.use_packed = false
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


## A fingertip of hand `i` goes to `at`.
func point(i: int, at: Vector3) -> void:
	var h: Hand = game.player.hands[i]
	h.global_position = at - h.fingers().x * WebDesk.TIP


func press(keys: Keys, key: String) -> void:
	var up := keys.global_basis.y.normalized()
	point(0, keys.to_global(keys.where(key)) + up * 0.05)
	await wait(0.05)
	point(0, keys.to_global(keys.where(key)) - up * 0.004)
	await wait(0.05)
	point(0, keys.to_global(keys.where(key)) + up * 0.05)
	await wait(0.05)


func _run() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://test_web_settings.cfg"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	Captivity.hurry = true
	Keys.azerty = false
	_words()
	var page := Page.new()
	var web := Browser.get_one()
	check(web.missing() != "", "without Android it says why there is no browser: " + web.missing())
	web._android = page
	game.start(Friend.Mode.HUNTER)
	game.player.health = BodyHealth.new()
	game._be_taken(false)
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	game.captivity.alone_for = 9999.0
	await wait(0.3)
	await _computer(page)
	await _phone(page)
	game.to_menu()
	await wait(0.3)
	check(not page.up, "in the menu no page is open")
	await _nest(page)
	print("%d checks, %d failed" % [_count, _failed])
	quit(int(_failed > 0))


func _words() -> void:
	for c: Array in [["wikipedia.org", "https://wikipedia.org"], ["http://a.fr/b?c=1", "https://a.fr/b?c=1"], ["how tall is a mouse", Browser.SEARCH + "how%20tall%20is%20a%20mouse"],
			["", Browser.HOME], ["3.5 cm", Browser.SEARCH + "3.5%20cm"], ["file:///etc/hosts", Browser.SEARCH + "file%3A%2F%2F%2Fetc%2Fhosts"]]:
		check(Browser.meant(c[0]) == c[1], "'%s' leads to %s" % [c[0], Browser.meant(c[0])])
	check(Browser.site("https://www.example.com/a?b") == "example.com", "and that is example.com")
	var keys := Keys.create(0.045)
	for layout in 2:
		Keys.azerty = layout == 1
		var there := ""
		for state in 3:
			keys.shift = state == 1
			keys.accents = state == 2
			keys.write()
			for k in keys._keys:
				there += keys.meaning(k[0])
				var cell := keys._cell(k[0])
				if cell < 0 or cell > 109:
					check(false, "'%s' has a picture" % k[0])
			if keys._keys.size() != 4 * Keys.COLUMNS + 8:
				check(false, "no key is missing (%d)" % keys._keys.size())
		var missing := ""
		for c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:?!@#$%&*()-+=_/\\'\"<>~éèàçùêâîôû":
			if c not in there:
				missing += c
		check(missing == "", "layout %d can write everything you need (%s)" % [layout, missing])
	Keys.azerty = false
	keys.free()


func _computer(page: Page) -> void:
	var c: Captivity = game.captivity
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var con := c.pastimes.console
	var pc := con.desktop
	pl.flat = false
	h.computer = Console.PLUGGED
	h.gamepad = Console.HIDDEN
	con._show()
	pl.global_position = h.position + Vector3(-2.0, 0.05, -4.0)
	check(not h.owns("keyboard") and not con.desk.visible and con.channels().is_empty(), "nothing printed, no desk")
	pc.page = Desktop.Page.WEB
	pc._click()
	check(not pc.can_browse(), "and no Web")
	h.gamepad = Console.PLUGGED
	c.pastimes.switch_to(Pastimes.Channel.COMPUTER)
	pc.page = Desktop.Page.WEB
	await wait(0.2)
	check(not page.up and h._glass.material_override == h.screen, "with the controller alone you get as far as the missing keyboard")
	c.pastimes.switch_to(Pastimes.Channel.OFF)
	h.gamepad = Console.HIDDEN
	for kind: String in ["keyboard", "mouse"]:
		var item: Item = game._add_item(kind, h.position + Vector3(2.0, 0.4, 0.4))
		await wait(0.3)
		check(h.owns(kind) and h.printed[kind] == Console.FOUND, "you own a " + kind)
		item.global_position = h.position + WebDesk.AT + Vector3(0.2, 1.0, 0)
		await wait(0.2)
		check(h.printed[kind] == Console.PLUGGED and h.owns(kind) and h.printed_item(kind) == null, "on the desk it is plugged in")
	check(con.desk.visible and con.channels() == [Pastimes.Channel.COMPUTER], "the mouse is enough to use the computer")
	c.pastimes.switch_to(Pastimes.Channel.COMPUTER)
	pc.start()
	# The mouse.
	var hand: Hand = pl.hands[1]
	hand.global_position = con.desk.mouse.global_position
	hand.forced_grip = true
	await wait(0.2)
	check(con.desk.holding == hand and con.playing and pl.playing, "you hold the mouse")
	pc.arrow = Vector2(96, 80)
	var right := con.desk.global_basis.x
	for i in 10:
		hand.global_position += right * 0.005
		await physics_frame
	check(pc.arrow.x > 120.0 and absf(pc.arrow.y - 80.0) < 1.0, "sliding it to your right moves the arrow there (%s)" % pc.arrow)
	check((-pl.camera.global_basis.z).x == (-pl.camera.global_basis.z).x and right.x < -0.9, "as seen from the sofa")
	for spot: Array in pc.spots():
		if spot[1] == "web":
			pc.arrow = (spot[0] as Rect2).get_center()
	hand.forced_trigger = 1.0
	await wait(0.1)
	hand.forced_trigger = 0.0
	await wait(0.2)
	check(pc.page == Desktop.Page.WEB and page.up and page.opened == [[1024, 672, 256]], "the trigger opens the Web %s" % [page.opened])
	check(h._glass.material_override == con.desk.glass and con.desk.glass.get_shader_parameter("pages"), "the page is on the television")
	pc.arrow = Vector2(96, 18 + 63)
	page.said.clear()
	hand.forced_trigger = 1.0
	await wait(0.1)
	hand.forced_trigger = 0.0
	await wait(0.1)
	var touches := page.said.filter(func(s: Variant) -> bool: return s is Array and s[0] is int)
	check(touches.size() >= 2 and touches[0][0] == 0 and touches[-1][0] == 2 and Vector2(touches[0][1], touches[0][2]).distance_to(Vector2(512, 336)) < 3.0, "a click lands in the middle of the page %s" % [touches.slice(0, 1)])
	# The keyboard, with the other hand.
	var keys: Keys = con.desk.keys
	page.said.clear()
	for key: String in ["h", "i", " ", "shift", "a", "b", "\b", "\n"]:
		await press(keys, key)
	check(page.said.filter(func(s: Variant) -> bool: return s is String or s is int) == ["h", "i", " ", "A", "b", 67, 66], "fingertips type %s" % [page.said])
	pc.arrow = Vector2(96, 9)
	hand.forced_trigger = 1.0
	await wait(0.1)
	hand.forced_trigger = 0.0
	for key: String in ["a", ".", "f", "r", "\n"]:
		await press(keys, key)
	check(page.url == "https://a.fr" and not pc.writing, "and an address (%s)" % page.url)
	await wait(0.1)
	page.said.clear()
	# Resting a finger on a key, and sweeping over the board.
	var up := keys.global_basis.y.normalized()
	point(0, keys.to_global(keys.where("q")) + up * 0.05)
	await wait(0.05)
	for i in 30:
		point(0, keys.to_global(keys.where("q").lerp(keys.where("p"), i / 30.0)) - up * 0.005)
		await physics_frame
	check(page.said.filter(func(s: Variant) -> bool: return s is String) == ["q"], "sliding along the keys types only the first %s" % [page.said])
	point(0, keys.global_position + Vector3(0, 0.6, 0))
	# She comes.
	c.pastimes.caught()
	await wait(0.1)
	check(h._glass.material_override == h.screen and "rest" in page.said, "switched off, the page is silent")
	con.read_history()
	check("a.fr" in pc._box()[0][1], "she has seen where you were: %s" % pc._box()[0][1].replace("\n", " "))
	check(Browser.get_one().visited.is_empty(), "and then it is forgotten")
	hand.forced_grip = false
	await wait(0.2)
	check(not pl.playing, "you can walk again")


## The same two on the matchbox in the mouse hole, in front of a flat television.
func _nest(page: Page) -> void:
	game.start(Friend.Mode.CLUELESS)
	var pl: Player = game.player
	var den: Den = game.den
	pl.flat = false
	pl.put(Kitchen.HOME + Vector3(-4.2, 0.05, 0.4), 0.0)
	for t: Array in [["battery", Den.CRADLE + Vector3(0, 0.5, 0), PI / 2.0], ["den_tv", Vector3(-4.0, 0.7, -2.0), PI], ["den_computer", Vector3(-2.2, 0.6, -1.9), PI]]:
		for old: Item in get_nodes_in_group("items"):
			if old.kind == t[0]:
				old.queue_free()
		var i: Item = game._add_item(t[0], den.to_global(t[1]))
		i.rotation.y = t[2]
	await wait(1.6)
	den.printed.keyboard = Console.PLUGGED
	den.printed.mouse = Console.PLUGGED
	for i in den.channels().size():
		if den.channels()[i][0] == "computer":
			den.channel = i
	den.change(0)
	await wait(0.3)
	check(den.powered() and den.on_computer() and den.desk.visible, "nest: the computer is on the television, and the matchbox stands before it")
	var pc := den.desktop
	var hand: Hand = pl.hands[1]
	hand.global_position = den.desk.mouse.global_position
	hand.forced_grip = true
	await wait(0.2)
	page.opened.clear()
	for spot: Array in pc.spots():
		if spot[1] == "web":
			pc.arrow = (spot[0] as Rect2).get_center()
	hand.forced_trigger = 1.0
	await wait(0.1)
	hand.forced_trigger = 0.0
	await wait(0.2)
	check(page.up and page.opened.size() == 1 and page.opened[0][0] == 1920, "nest: the page is drawn sharp %s" % [page.opened])
	check(den.desk.glass.get_shader_parameter("bulge") == 0.0 and pc.across() == 256.0, "nest: flat, and as wide as the television")
	pc.arrow = Vector2(128, 9)
	hand.forced_trigger = 1.0
	await wait(0.1)
	hand.forced_trigger = 0.0
	await wait(0.1)
	check(pc.writing, "nest: a click in the address")
	for key: String in ["b", ".", "f", "r", "\n"]:
		await press(den.desk.keys, key)
	check(page.url == "https://b.fr", "nest: the keyboard writes (%s)" % page.url)
	page.said.clear()
	await press(den.desk.keys, "x")
	check("x" in page.said, "nest: and on the page")
	pc.arrow = Vector2(128, 80)
	var look: float = pl._look
	pl.forced_wheel = -1.0
	await wait(0.6)
	pl.forced_wheel = 0.0
	var turned := page.said.filter(func(s: Variant) -> bool: return s is Array and s[0] is String and s[0] == "scroll" and s[1] < 0.0)
	check(turned.size() >= 4 and pl.scrolling and pl._look == look, "nest: the right stick scrolls down and leaves your view alone (%d)" % turned.size())
	hand.forced_grip = false
	await wait(0.2)
	check(not pl.scrolling and not pl.playing, "nest: without the mouse it is your view again")
	page.said.clear()
	await press(den.desk.keys, "z")
	check("z" in page.said, "nest: you can type without the mouse in your hand")
	game.to_menu()
	await wait(0.2)


func _phone(page: Page) -> void:
	var pl: Player = game.player
	var h: Dollhouse = game.kitchen.dollhouse
	var phone: Item = game._add_item("smartphone", pl.global_position + Vector3(0, 1.2, 0.5))
	var s: Smartphone = phone.find_children("*", "Smartphone", true, false)[0] if not phone.find_children("*", "Smartphone", true, false).is_empty() else phone.get_child(-1)
	check(not s.on, "lying about it is dark")
	page.opened.clear()
	var hand: Hand = pl.hands[0]
	hand.global_position = phone.global_position
	hand.forced_grip = true
	await wait(0.05)
	hand.item = phone
	phone.grab(hand)
	# Hold it up in front of your eyes.
	hand.global_position = pl.head() + pl.facing() * 0.4 + Vector3(0, -0.1, 0)
	pl.camera.look_at(hand.global_position)
	hand.global_basis = pl.camera.global_basis
	await wait(0.4)
	# It crashes: look away and back again, and it starts anew.
	page.up = false
	page.opened.clear()
	s._switch(false)
	await wait(0.1)
	check(s.on and page.opened == [[640, 1200, 267]], "in front of your eyes it shows the page %s" % [page.opened])
	check(h.owns("smartphone"), "it is yours")
	# The same page is still open on the television.
	game.captivity.pastimes.switch_to(Pastimes.Channel.COMPUTER)
	await wait(0.3)
	check(Browser.get_one().user == s and page.opened.size() == 1, "the television leaves the page to the phone in your hand (%d)" % page.opened.size())
	game.captivity.pastimes.switch_to(Pastimes.Channel.OFF)
	var on_glass := func(at: Vector2, off: float) -> Vector3:
		return s.to_global(Vector3((at.x - 0.5) * Smartphone.SCREEN.x, (0.5 - at.y) * Smartphone.SCREEN.y, off))
	page.said.clear()
	for off: float in [0.1, 0.0, 0.0, 0.05]:
		point(1, on_glass.call(Vector2(0.5, 0.53125), off))
		await wait(0.05)
	var touches := page.said.filter(func(t: Variant) -> bool: return t is Array)
	check(touches.size() >= 2 and touches[0][0] == 0 and touches[-1][0] == 2 and absf(touches[0][1] - 320) < 4 and absf(touches[0][2] - 600) < 8, "touching the glass touches the page %s" % [touches.slice(0, 1)])
	check(touches[-1][2] == touches[0][2], "a tap stays a tap")
	page.said.clear()
	var other: Hand = pl.hands[1]
	point(1, on_glass.call(Vector2(0.5, 0.8), 0.1))
	other.forced_trigger = 1.0
	await wait(0.05)
	point(1, on_glass.call(Vector2(0.5, 0.3), 0.1))
	await wait(0.05)
	other.forced_trigger = 0.0
	await wait(0.05)
	touches = page.said.filter(func(t: Variant) -> bool: return t is Array)
	check(touches[-1][0] == 2 and touches[-1][2] < touches[0][2] - 400, "from a distance the trigger does it, and drags")
	page.wants_text = true
	await wait(0.1)
	check(s.keys.visible, "a field on the page brings up the keys")
	page.said.clear()
	for key: String in ["o", "k"]:
		var at: Vector3 = s.to_local(s.keys.to_global(s.keys.where(key)))
		for off: float in [0.05, 0.0, 0.05]:
			at.z = off
			point(1, s.to_global(at))
			await wait(0.05)
	check(page.said == ["o", "k"], "you type on the glass %s" % [page.said])
	pl.camera.rotate_object_local(Vector3.UP, 2.5)
	hand.global_position = pl.head() - pl.facing() * 0.2
	await wait(0.2)
	pl.camera.look_at(s.global_position + (pl.head() - s.global_position) * 2.0 + Vector3(0, 0.01, 0))
	await wait(Smartphone.LOOKS + 0.4)
	check(not s.on and page.said[-1] == "rest", "it goes dark when you look away")
	hand.forced_grip = false
	# The game takes it in the hand of a headset too: glass to you, top along the thumb.
	for i in 2:
		var held := Smartphone.held_by(pl.hands[i])
		check(is_equal_approx(held.basis.determinant(), 1.0), "it isn't mirrored in hand %d" % i)
	phone.queue_free()
	await wait(0.3)
	check(h.printed_item("smartphone") != null, "lost, it comes back")
