extends "res://tools/shots.gd"
## Pictures of the printer, its parts and what it makes: tools/printer_shots.gd -- FOLDER [house|outside]


## Frames that nobody sees are not drawn. Needs --fixed-fps.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	await wait(0.5)
	if "outside" not in OS.get_cmdline_user_args():
		await _house(pl)
	if "house" not in OS.get_cmdline_user_args():
		await _outside(pl)
	quit()


func _house(pl: Player) -> void:
	game.start(Friend.Mode.HUNTER)
	Captivity.hurry = true
	game._be_taken(false)
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	game.captivity.alone_for = 9999.0
	await wait(0.3)
	var h: Dollhouse = game.kitchen.dollhouse
	var w := h.workshop
	var d := h.position
	pl.global_position = d + Vector3(1.0, 0.05, 1.3)
	w.scatter(game)
	await wait(4.5)
	# Where things are hidden.
	w._drawer.position.z += 0.2
	await shot("drawer", d + Vector3(1.9, 1.2, -0.6), d + Workshop.DRAWER)
	await shot("cake", d + Vector3(-4.9, 1.9, 0.6), d + Workshop.CAKE)
	await shot("rail", d + Vector3(1.7, 1.5, -3.2), d + Workshop._rail() + Vector3(0, 0.3, 0))
	w.lid.rotation.x = -1.45
	await shot("toilet", d + Vector3(4.6, 1.4, -0.7), d + Workshop.BOWL)
	# Half built, and at work.
	for p: String in ["frame", "arm"]:
		w.parts[p] = Workshop.FIXED
	w.parts.plate = Workshop.FITTED
	w.show_parts()
	w.parts.motor = Workshop.FOUND
	await wait(0.1)
	var arm := pl.hands[0]
	(w._items.motor as Item).grab(arm)
	arm.item = w._items.motor
	arm.forced_grip = true
	arm.gripping = true
	await wait(0.1)
	var from := d + Vector3(-1.2, 1.15, -0.75)
	await shot("half", from, d + Workshop.SPOT + Vector3(0, 0.45, 0))
	arm.forced_grip = false
	await wait(0.1)
	for p: String in Workshop.PARTS:
		w.parts[p] = Workshop.FIXED
	w.plastic = 9
	w.beads = 9
	w.show_parts()
	pl.global_position = d + Vector3(1.8, 0.05, -1.0)
	for k: String in ["grapple", "parachute"]:
		w.order(k, 10.0, 0, 0)
		w.job.jam = -1.0
		w.job.left = 4.0
		await wait(0.5)
		await shot("prints_" + k, from, d + Workshop.SPOT + Vector3(0, 0.45, 0))
		w._stop()
	await shot("bedroom", d + Vector3(1.2, 1.7, 1.6), d + Vector3(-1.4, 0.7, -2.0))
	# Everything it makes, on the rug.
	var row := 0
	for k: String in Prints.SIZES:
		var item: Item = game._add_item(k, d + Vector3(-0.75 + 0.42 * (row % 5), 0.3, 0.7 - 0.55 * (row / 5)))
		item.collision_layer = 0
		item.collision_mask = 0
		item.freeze = true
		row += 1
	await wait(0.2)
	await shot("things", d + Vector3(0.1, 1.45, 1.5), d + Vector3(0.1, 0.25, 0.1))
	# The shop.
	var pc: Desktop = game.captivity.pastimes.console.desktop
	h.computer = Console.PLUGGED
	h.gamepad = Console.PLUGGED
	game.captivity.pastimes.console._show()
	game.captivity.pastimes.switch_to(Pastimes.Channel.COMPUTER)
	pl.global_position = d + Vector3(-1.9, 0.05, -4.0)
	for n in 3:
		pc.page = [Desktop.Page.HOME, Desktop.Page.MARKET, Desktop.Page.MARKET][n]
		pc.arrow = Vector2(60, 75)
		if n == 2:
			w.parts.motor = Workshop.HIDDEN
			w.parts.frame = Workshop.HIDDEN
			w.parts.nozzle = Workshop.HIDDEN
		pc.queue_redraw()
		await wait(0.2)
		await shot("screen%d" % n, d + Dollhouse.TV + Vector3(0.12, 0.62, -0.95), d + Dollhouse.TV + Vector3(0.12, 0.62, 0))


func _outside(pl: Player) -> void:
	var k := Kitchen.K
	game.to_menu()
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	pl.put(Vector3(-20, 0.05, -10) * Vector3(k, 1, k), 0.0)
	pl.flat = false
	pl.gadgets.gloves = true
	pl.gadgets.chute = 5
	var hand := pl.hands[1]
	hand.global_position = pl.head() + Vector3(0.25, -0.15, -0.45)
	pl.hands[0].global_position = pl.head() + Vector3(-0.3, -0.3, -0.4)
	var gun: Item = game._add_item("grapple", pl.head())
	gun.grab(hand)
	hand.item = gun
	hand.gripping = true
	hand.forced_grip = true
	hand.look_at(Vector3(-20, 17.6, -18) * k)
	await wait(0.3)
	pl.camera.look_at(Vector3(-20, 9, -18) * k)
	await shot("aim")
	var p := pl.global_position
	await shot("aim_behind", p + Vector3(1.6, 1.9, 2.0), p + Vector3(0, 1.3, -1.0))
	pl.gadgets.pulled[1] = true
	await wait(2.2)
	p = pl.global_position
	await shot("reel", p + Vector3(2.4, 0.4, 2.6), p + Vector3(0, 1.6, 0))
	pl.gadgets.pulled[1] = false
	pl.put(Vector3(-10, 16, 0) * k, 0.0)
	await wait(1.6)
	p = pl.global_position
	await shot("chute", p + Vector3(3.2, 1.2, 4.2), p + Vector3(0, 2.0, 0))
	pl.camera.rotation = Vector3(-0.7, 0, 0)
	await shot("chute_eyes")
