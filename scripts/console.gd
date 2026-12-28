class_name Console
extends RefCounted
## The game console you can find while she keeps you, and what happens when you lose. The
## box lies in the attic, and the controller is stuck in the mould. The computer is the hard
## one: it is up there too, deep in the heap of her socks. You crawl in and drag it out.

enum { HIDDEN, FOUND, PLUGGED }
const PULL := 2.6  # metres of pulling to get the controller out of the mould
const CABLE := 3.2  # metres
const WON := 14.0  # points of mind
const RECORD := 6.0
const EYES := 5.0  # points of mind a second, while you look into the spiral
const SPIRAL := Vector2(12.0, 5.0)  # seconds it lasts, when you did badly and when you nearly won
const CRASH := 25.0  # seconds sooner that she is back, when it falls on bare boards
const AWAY := 1.6  # seconds of looking elsewhere until it lets go of you

var arcade := Arcade.new()
var box: Item
var pad: Item
var tower: Item
var _seen_tower := false  # you know what it is
var _fell := 0.0  # it is on its way down
var desktop := Desktop.new()
var lost := 0  # in a row
var spiral := 0.0  # seconds it still turns
var playing := false
var _out := 0.0  # how far the controller has come out
var _away := 0.0
var _records := [0, 0, 0, 0]
var _fun: Pastimes
var _c: Captivity
var _game: Node3D
var _p: Player
var _house: Dollhouse
var _view := SubViewport.new()
var _wire: MeshInstance3D
var _since_wire := 0.0
var _last_press := false
var desk: WebDesk  # with what you printed for the computer


func _init(fun: Pastimes, c: Captivity, game: Node3D) -> void:
	_fun = fun
	_c = c
	_game = game
	_p = game.player
	_house = game.kitchen.dollhouse
	_view.size = Vector2i(Arcade.SIZE)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(arcade)
	_view.add_child(desktop)
	c.add_child(_view)
	desktop.market = Market.new(_house.workshop, _house)
	_house.screen.set_shader_parameter("game", _view.get_texture())
	arcade.ended.connect(_on_ended)
	for one: Node2D in [arcade, desktop]:
		one.sound.connect(func(what: String, pitch: float) -> void: game.sfx.play(what, _spot(Dollhouse.TV), -8.0, pitch))
	desktop.scared.connect(func(points: float) -> void:
		_p.mind.hurt(points)
		game.sfx.play("heart", _p.head(), 2.0, 0.9))
	_wire = Toon.mesh(null, Toon.mat(Color("2b2d3c")))
	c.add_child(_wire)
	desk = WebDesk.new(self)
	_house.add_child(desk)
	_show()


func leave() -> void:
	_stop()
	_gone(box)
	_gone(pad)
	_gone(tower)
	desk.leave()
	desk.queue_free()
	_p.fx.set_layer("spiral", 0.0)


## Out of your hand too, and no fist that is still closing can take it again.
func _gone(item: Variant) -> void:
	if not is_instance_valid(item):
		return
	if item.holder != null:
		item.release(Vector3.ZERO)
	item.collision_layer = 0
	item.remove_from_group("items")
	item.queue_free()


func _spot(at: Vector3) -> Vector3:
	return _house.position + at


## The channels that the knob has besides the usual ones.
func channels() -> Array[int]:
	var out: Array[int] = []
	if _house.gamepad == PLUGGED and _house.console == PLUGGED:
		out.append(Pastimes.Channel.GAME)
	if _house.computer == PLUGGED and PLUGGED in [_house.gamepad, _house.printed.mouse]:
		out.append(Pastimes.Channel.COMPUTER)
	return out


## What the cable of the controller runs to.
func _socket() -> Vector3:
	return _spot(Dollhouse.CONSOLE if _house.console == PLUGGED else Dollhouse.COMPUTER)


func _show() -> void:
	_house.console_box.visible = _house.console == PLUGGED
	_house.stuck_pad.visible = _house.gamepad == HIDDEN
	_house.computer_box.visible = _house.computer == PLUGGED


func tick(dt: float) -> void:
	if _c.place == "attic":
		_search()
		_dig()
	if _c.place != "dollhouse":
		_stop()
		desk.browse(dt, false, false)
		return
	_find_box()
	_dig()
	_find_pad(dt)
	_wear(dt)
	desk.tick(dt)
	_play(dt)
	desk.browse(dt, _fun.watching(), _fun.channel == Pastimes.Channel.COMPUTER)


# --- Finding it -----------------------------------------------------------

## The console, in the corner of the attic where the air is.
func _search() -> void:
	if _house.console != HIDDEN:
		return
	if not is_instance_valid(box):
		box = _game._add_item("console", _spot(Dollhouse.CONSOLE_HIDDEN))
	elif box.holder != null:
		_gone(box)
		box = null
		_house.console = FOUND
		_game.sfx.play("cloth", _p.head(), 0.0, 1.5)
		_game.hint("A game console! It reeks of her.\nYou hide it under your clothes.", 5.0)


## Something that should be in the house, and is put back if it isn't.
func _keep(item: Item, kind: String) -> Item:
	if not is_instance_valid(item):
		return _game._add_item(kind, _p.global_position + _p.facing() * 0.7 + Vector3(0, 0.6, 0))
	if item.holder == null and _house.room_at(item.global_position) == "":
		item.linear_velocity = Vector3.ZERO
		item.global_position = _spot(Vector3(0.0, 0.5, -3.4))
	return item


## True once `item` is close enough to the television, or to where it belongs next to it.
func _plugs_in(item: Item, at: Vector3) -> bool:
	if item.global_position.distance_to(_spot(at)) > 1.0:
		return false
	_gone(item)
	_game.sfx.play("joint", _spot(at), 0.0, 1.2)
	_game.hint("Plugged in." if _house.gamepad != HIDDEN else "Plugged in. But where is the controller?\nSomewhere damp, by the smell of it.", 5.0)
	return true


func _find_box() -> void:
	if _house.console == FOUND:
		if not is_instance_valid(box):
			_fun.tell("You still have the console.\nPut it next to the television.")
		box = _keep(box, "console")
		if _plugs_in(box, Dollhouse.CONSOLE):
			box = null
			_house.console = PLUGGED
			_show()


## The computer hums deep in the heap. The cloth gives way around you, so you go in, take hold of
## it and come out again: it comes along. It is yours once you have it down in your rooms.
func _dig() -> void:
	if _house.computer == PLUGGED:
		return
	if _house.computer == HIDDEN:
		if not is_instance_valid(tower):
			tower = _game._add_item("computer", _spot(Loft.COMPUTER))
			tower.rotation.y = -PI / 2.0  # its lamp towards the hatch
			tower.freeze = true
			_hum(tower)
			_house.loft.prizes.computer = tower
			_fell = 0.0
		elif tower.freeze and tower.holder == null:
			tower.global_position = _spot(Loft.COMPUTER)
			if _c.place == "attic" and not _seen_tower:
				_seen_tower = true
				_game.hint("Something hums deep in her sock. A computer!\nGo in, grab it and hold on: it comes with you.", 6.0)
		elif _house.room_at(tower.global_position) not in ["attic", ""]:
			_house.computer = FOUND
			_fell = 1.0 if tower.holder == null else 0.0
	else:
		tower = _keep(tower, "computer")
		_land()
		if _plugs_in(tower, Dollhouse.COMPUTER):
			tower = null
			_house.computer = PLUGGED
			_show()


## You hear where it stands before you see it.
func _hum(item: Item) -> void:
	var fan := AudioStreamPlayer3D.new()
	fan.bus = Sfx.WALLS[0]
	fan.stream = _game.sfx.sounds["fan"]
	fan.unit_size = 1.0
	fan.max_distance = 6.0
	item.add_child(fan)
	fan.play()


## It came down the hatch. On bare boards she hears it, on a sock she doesn't.
func _land() -> void:
	if _fell <= 0.0 or tower.global_position.y - _house.position.y > 0.6:
		return
	_fell = 0.0
	if _house.loft.soft_at(tower.global_position - _house.position):
		_game.sfx.play("cloth", tower.global_position, 2.0, 0.6)
		_game.hint("The sock caught it. She heard nothing.\nNow bring it to the television.", 5.0)
		return
	_game.sfx.play("thud", tower.global_position, 6.0, 1.2)
	_c.alone_for = minf(_c.alone_for, maxf(_c.time + 12.0, _c.alone_for - CRASH))
	_game.hint("CRASH. She heard that.\nQuick, bring it to the television!", 5.0)


## She has you again: whatever you pulled out goes back into the heap.
func bury() -> void:
	if _house.computer == HIDDEN:
		_gone(tower)
		tower = null


## Hold on to it and pull. The mould is right in your face meanwhile.
func _find_pad(dt: float) -> void:
	if _house.gamepad == HIDDEN:
		var at := _c.filth._mould() + Dollhouse.PAD_STUCK
		for h in _p.hands:
			if not h.gripping or h.item != null or h.global_position.distance_to(at) > (1.0 if _p.flat else 0.35):
				continue
			_out += (1.2 if _p.flat else minf(h.velocity.length(), 2.0)) * dt / PULL
			_house.stuck_pad.position = Dollhouse.MOULD + Dollhouse.PAD_STUCK + Vector3(0.1 * _out, 0, 0)
			_house.stuck_pad.rotation.x = 0.5 + 0.12 * sin(_out * 40.0)
			h.buzz(0.3, 0.03)
			if _out < 1.0:
				continue
			_out = 0.0
			_house.gamepad = FOUND
			_show()
			pad = _game._add_item("gamepad", h.global_position)
			_game.sfx.play("squelch", at, 2.0, 0.8)
			_game.hint("A controller, furry all over.", 4.0)
			return
		return
	pad = _keep(pad, "gamepad")
	var far := pad.global_position.distance_to(_socket())
	if _house.gamepad == FOUND and PLUGGED in [_house.console, _house.computer] and far < 1.8:
		_house.gamepad = PLUGGED
		_game.sfx.play("joint", pad.global_position, 0.0, 1.6)
		_game.hint("Hold the controller and look at the television.\nLeft stick and the jump button.", 6.0)
		if not _fun.no_knob:
			_fun.switch_to(channels()[0])
	elif _house.gamepad == PLUGGED and far > CABLE:
		_house.gamepad = FOUND
		_game.hint("The cable came out.", 2.0)


## The cable, hanging from the box to your hands.
func _wear(dt: float) -> void:
	_wire.visible = _house.gamepad == PLUGGED and is_instance_valid(pad)
	_since_wire += dt
	if not _wire.visible or _since_wire < 0.05:
		return
	_since_wire = 0.0
	var from := _socket() + Vector3(0, 0.0, -0.17)
	var to := pad.global_position
	var line := PackedVector3Array()
	for i in 9:
		var t := i / 8.0
		var p := from.lerp(to, t) - Vector3(0, sin(t * PI) * 0.8, 0)
		p.y = maxf(p.y, _house.position.y + 0.07)
		line.append(p)
	_wire.mesh = Carry.tube(line, 0.012)


## She found out, and puts the controller back where you got it.
func take_away() -> bool:
	if _house.gamepad == HIDDEN:
		return false
	_stop()
	_gone(pad)
	pad = null
	_house.gamepad = HIDDEN
	_house.stuck_pad.position = Dollhouse.MOULD + Dollhouse.PAD_STUCK
	_show()
	return true


## Which of the two is on the screen.
func show_channel(channel: int) -> void:
	arcade.visible = channel != Pastimes.Channel.COMPUTER
	desktop.visible = not arcade.visible
	arcade.queue_redraw()
	desktop.start()


## She goes through what you looked for. Some of it she doesn't like, and you get mail.
func read_history() -> void:
	desktop.write()
	_read_orders()
	var sites := Browser.get_one().visited
	if not sites.is_empty():
		desktop.surfed = sites[-1]
		sites.clear()
		desktop.write()
	if desktop.history.is_empty():
		return
	desktop.searched = desktop.history[-1]
	for what in desktop.history:
		if "escape" in what or "window" in what or "police" in what:
			desktop.searched = what
			_c.anger = minf(1.0, _c.anger + 0.06)
	desktop.history.clear()
	desktop.write()


## And what you bought. Things for climbing give her ideas.
func _read_orders() -> void:
	const SAYS := {"grapple": "A hook on a string?\nPlanning a trip? Without me?", "gloves": "Suction cups. Will you stick\nto my window? Please do.", "parachute": "A parachute! So I can\ndrop you now? Yay!",
		"bandage": "Bandages. Did I hurt you?\nI could do that better."}
	var shop := _house.workshop
	for kind in shop.orders:
		if SAYS.has(kind):
			desktop.receipts = [["Your order", SAYS[kind] + "  E."]]
			desktop.unread += 1
		if kind in ["grapple", "gloves"]:
			_c.anger = minf(1.0, _c.anger + 0.05)
	shop.orders.clear()


# --- Playing --------------------------------------------------------------

func _stop() -> void:
	playing = false
	_p.playing = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if spiral > 0.0:
		_let_go()


## The television shows what the keyboard types on.
func on_computer() -> bool:
	return _fun.channel == Pastimes.Channel.COMPUTER


func _play(dt: float) -> void:
	if spiral > 0.0:
		_turn(dt)
		return
	var ours: bool = _fun.channel in channels()
	var pad_on: bool = is_instance_valid(pad) and pad.holder is Hand and not pad.stowed
	var on: bool = ours and (pad_on or desk.holding != null and _fun.channel == Pastimes.Channel.COMPUTER)
	if on != playing:
		playing = on
		_p.playing = on
		_p.pressed = false
		if on and arcade.now == Arcade.Game.MENU:
			arcade.open(Arcade.Game.MENU)
	# While you don't hold it, the game waits.
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if ours else SubViewport.UPDATE_DISABLED
	if not playing:
		return
	var press := _p.pressed
	_p.pressed = false
	if _p.flat:
		var down := Input.is_key_pressed(KEY_SPACE)
		press = down and not _last_press
		_last_press = down
	if arcade.visible:
		arcade.step(dt, _p.raw_stick(), press)
		return
	desktop.back_in = _c.alone_for - _c.time
	var filming := desktop.page in [Desktop.Page.VIDEOS, Desktop.Page.VIDEO]
	if filming:
		_fun.film(dt)
		desktop.live = _fun._view.get_texture()
	desktop.step(dt, _p.raw_stick(), press)
	_fun._calm(0.25 * dt)


func _on_ended(won: bool, share: float) -> void:
	var game: int = arcade.now
	var record: bool = arcade.score > _records[game]
	_records[game] = maxi(_records[game], arcade.score)
	for h in _p.hands:
		h.buzz(0.8, 0.3)
	if won:
		lost = 0
		_fun._calm(WON + (RECORD if record else 0.0))
		_house.workshop.beads += 1
		_game.sfx.play("bell", _spot(Dollhouse.TV), 0.0, 1.0)
		arcade.open(Arcade.Game.MENU)
		arcade.say("YOU WIN! +1 BEAD", 3.0)
		return
	_game.sfx.play("slap", _spot(Dollhouse.TV), 0.0, 0.8)
	lost += 1
	if lost < 2:
		arcade.open(game)
		arcade.say("ONE MORE CHANCE", 2.5)
		return
	lost = 0
	arcade.open(Arcade.Game.MENU)
	spiral = lerpf(SPIRAL.x, SPIRAL.y, share)
	_away = 0.0
	playing = false
	_p.playing = false
	_house.screen.set_shader_parameter("mode", 5)
	_house.caption.text = ""
	_game.sfx.play("hypno", _spot(Dollhouse.TV), 2.0)
	_game.hint("LOOK AWAY!", 2.5)


## It turns slowly, and only on the screen. The edges of what you see close in around it.
func _turn(dt: float) -> void:
	spiral -= dt
	HouseLight._tell("doll_tv", Vector3(1.0, 0.25, 1.3) * (0.8 + 0.2 * sin(spiral * 2.0)))
	var looks := _fun.watching()
	_p.fx.set_layer("spiral", 0.62 if looks else 0.0, Color(0.2, 0.02, 0.28))
	if looks:
		_away = 0.0
		_p.mind.hurt(EYES * dt)
		for h in _p.hands:
			h.buzz(0.2 + 0.2 * sin(spiral * 3.0), 0.03)
	else:
		_away += dt
	if spiral <= 0.0 or _away > AWAY:
		_let_go()


func _let_go() -> void:
	spiral = 0.0
	_p.fx.set_layer("spiral", 0.0)
	if _fun.channel == Pastimes.Channel.GAME:
		_fun.switch_to(Pastimes.Channel.GAME)
