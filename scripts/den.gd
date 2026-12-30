class_name Den
extends Node3D
## What you make of the mouse hole: a battery between two bits of foil, and four things that
## she believes to be decoration. They work wherever in here you put them down. Its origin is
## Kitchen.HOME, in metres. What they do on the screen is in den_games.gd and den_shows.gd,
## and how you get hold of them in heists.gd.

const CRADLE := Vector3(-5.2, 0, 1.85)  # where the battery lies, along the wall
const CORD := Vector3(-3.3, 1.45, 1.9)  # what you pull for the light
const SNAPS := 0.75  # metres from the cradle
const FULL := 37000.0  # what a new battery holds: seven days as you usually spend them
const DRAIN := {"lamp": 1.0, "den_tv": 3.0, "den_console": 2.0, "den_computer": 4.0}  # a second
const PRINTS := 10.0
const WEAK := 0.06  # below that, everything flickers
const LIGHT := Vector2(0.35, 1.15)  # of the lamp, without and with power
const CALM := {"show": 1.0, "camera": 0.2, "game": 1.3, "computer": 0.4, "photos": 0.8}  # points of mind a second
const CONTENT := 0.9 * Mind.FULL
const SIZE := Vector2i(960, 540)
const LIVE := 0.4  # seconds between two pictures of a hidden camera
const CAMERAS := [
	["KITCHEN", Kitchen.KITCHEN, Vector3(6, 45, 26), Vector3(-26, 10, -10)],
	["HALLWAY", Kitchen.HALL, Vector3(37.5, 42, 34), Vector3(23, 4, 80)],
	["LIVING ROOM", Kitchen.LIVING, Vector3(104, 42, 40), Vector3(70, 6, 80)],
	["BEDROOM", Kitchen.BEDROOM, Vector3(8, 43, 40), Vector3(-34, 8, 80)],
]
const BESIDE := {"den_pad": Vector3(0, 0.3, -0.7)}
const NIGHT_WASTE := 0.35  # how much of the night counts for what you left on

var game: Node3D
var cell: Item  # the battery that is connected
var on := {"lamp": true, "den_tv": true, "den_console": true, "den_computer": true, "den_printer": true}
var channel := 0
var records := [0, 0, 0]
var printer: DenPrinter
var games := DenGames.new()
var shows := DenShows.new()
var album := DenAlbum.new()
var _album := 0  # how many pictures there are in it
var desktop := Desktop.new()
var desk: WebDesk
var printed := {"keyboard": Console.HIDDEN, "mouse": Console.HIDDEN, "smartphone": Console.HIDDEN}
var computer := Console.HIDDEN  # as the desk wants to know it
var playing := false
var lamp: OmniLight3D
var _p: Player
var _house: Node3D = self  # these three are for WebDesk
var _game: Node3D
var _fun: Den = self
var _view := SubViewport.new()
var _film := SubViewport.new()
var _eye := Camera3D.new()
var _screen := ShaderMaterial.new()
var _here := {}  # what stands in here, by its kind
var _rests := {}  # seconds that each has been lying still
var _look := 0.0
var _spent := 0.0
var _open := 0.0  # how far the picture has opened
var _voice := AudioStreamPlayer3D.new()
var _fan := AudioStreamPlayer3D.new()
var _wires := Node3D.new()
var _wired := 0
var _bulb: MeshInstance3D
var _shines: OmniLight3D  # the lamp of the room you are in
var _pull: MeshInstance3D
var _touching := {}
var _shoot := 0
var _next_live := 0.0
var _odd := false
var _last_press := false
var _refused := 0.0
var _told := {}
var _weak := 0.0
var _heard := 0.0
var decor := DenDecor.new()  # how the place looks, and what you put in it


func setup(g: Node3D) -> void:
	game = g
	_game = g
	_p = g.player
	lamp = g.kitchen.home_lamp
	position = Kitchen.HOME
	_build()
	printer = DenPrinter.new()
	printer.den = self
	add_child(printer)
	printer.fuse_parts()
	add_child(decor)
	decor.setup(self)
	desktop.market = DenMarket.new(printer, self)
	desktop.icons = Desktop.ICONS + ["photos", "sign"]
	desktop.apps = DenApps.new(decor)
	desktop.greeting = "Home, sweet hole"
	desktop.answers = _answers()
	desk = WebDesk.new(self)
	add_child(desk)
	desk.visible = false
	Toon.by_lamp(desk)
	reset()


## A new run.
func reset() -> void:
	leave()
	cell = null
	for what: String in on:
		on[what] = true
	channel = 0
	records = [0, 0, 0]
	_spent = 0.0
	_told.clear()
	_here.clear()
	_rests.clear()
	for kind: String in printed:
		printed[kind] = Console.HIDDEN
	printer.reset()
	decor.reset()
	_light()


func to_dict() -> Dictionary:
	return {"power": is_instance_valid(cell), "on": on, "channel": channel, "records": records, "printed": printed,
		"beads": printer.beads, "plastic": printer.plastic, "made": printer.made, "job": printer.job, "told": _told, "decor": decor.to_dict()}


func from_dict(d: Dictionary) -> void:
	on.merge(d.get("on", {}), true)
	channel = d.get("channel", 0)
	records.assign(d.get("records", records))
	printed.merge(d.get("printed", {}), true)
	_told = d.get("told", {})
	printer.beads = d.get("beads", 0)
	printer.plastic = d.get("plastic", 0)
	printer.made.assign(d.get("made", []))
	printer.go_on(d.get("job", {}))
	decor.from_dict(d.get("decor", {}))
	if d.get("power", false):
		for i: Item in get_tree().get_nodes_in_group("items"):
			if i.kind == "battery" and not i.is_queued_for_deletion() and to_local(i.global_position).distance_to(_cradled().origin) < 0.6:
				_connect(i, false)
				break
	_light()


# --- Power ----------------------------------------------------------------

func charge() -> float:
	return 1.0 if mains() else (cell.uses / 1000.0 if is_instance_valid(cell) else 0.0)


## The garage has a wall outlet, and you have connected it.
func mains() -> bool:
	return game.cars.garage.mains


func powered() -> bool:
	return mains() or is_instance_valid(cell) and cell.uses > 0


## Whether this one stands in here, is switched on and has current.
func runs(kind: String) -> bool:
	return powered() and on[kind] and _here.has(kind)


## What is spent in a second at the moment.
func draws() -> float:
	var out := 0.0
	for what: String in DRAIN:
		if what == "lamp" and on.lamp or what != "lamp" and runs(what):
			out += DRAIN[what]
	return out + (PRINTS if printer.printing() else 0.0) + decor.draws()


func _cradled() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0), CRADLE + Vector3(0, 0.36, 0))


func _connect(battery: Item, right := true) -> void:
	cell = battery
	_spent = 0.0
	battery.freeze = true
	battery.linear_velocity = Vector3.ZERO
	battery.global_transform = global_transform * _cradled()
	DenGear.show_charge(battery, charge())
	_light()
	if not right:
		return
	game.sfx.play("plug", battery.global_position, 0.0)
	if battery.uses <= 0:
		game.hint("Nothing. This one is dead.\nThere must be more in the house.", 5.0)
	else:
		game.hint("There is light!\nA full battery lasts about a week.\nSwitch off what you don't need.", 6.0)


## Two contacts, and it matters which end goes where.
func _tend_cell() -> void:
	if is_instance_valid(cell) and not cell.is_queued_for_deletion():
		if cell.holder != null:
			game.sfx.play("plug", cell.global_position, -4.0, 0.8)
			cell = null
			_light()
		return
	cell = null
	for i: Item in _here.get("cells", []):
		if i.holder != null or i.freeze or i.global_position.distance_to(to_global(_cradled().origin)) > SNAPS:
			continue
		if (-i.global_basis.z).dot(to_global(_cradled() * Vector3(0, 0, -1)) - to_global(_cradled().origin)) > 0.0:
			_connect(i)
		elif i.uses > 0:
			_spark(i)
		return


func _spark(i: Item) -> void:
	var at := i.global_position
	i.linear_velocity = Vector3(0, 1.5, -3.0)
	game.sfx.play("spark", at, 4.0)
	_p.sound("shock", at, 0.7)
	game.hint("ZAPP! The wrong way round.\nPlus goes to the red sign.", 4.0)
	for h in _p.hands:
		if h.global_position.distance_to(at) < 1.6:
			h.buzz(1.0, 0.4)
	if _p.global_position.distance_to(at) < 2.2:
		_p.health.damage(BodyHealth.ARMS[randi() % 2], 6.0, "a battery")
	var flash := Toon.ball(0.22, DenGear.glow(Color("dff4ff")))
	add_child(flash)
	flash.global_position = at
	flash.create_tween().tween_property(flash, "scale", Vector3.ONE * 0.05, 0.25)
	get_tree().create_timer(0.26).timeout.connect(flash.queue_free)


func _spend(dt: float) -> void:
	if not powered() or mains():
		_weak = 0.0
		return
	_spent += draws() * dt
	var step := FULL / 1000.0
	while _spent >= step and cell.uses > 0:
		_spent -= step
		cell.uses -= 1
		if cell.uses % 20 == 0:
			DenGear.show_charge(cell, charge())
		if cell.uses == 60:
			game.hint("The light flickers.\nThe battery is almost empty.", 5.0)
		if cell.uses == 0:
			game.sfx.play("plug", cell.global_position, 0.0, 0.6)
			game.hint("Dark. The battery is empty.\nWhatever was printing waits for the next one.", 6.0)
			_light()
	_weak = 1.0 - clampf(charge() / WEAK, 0.0, 1.0)


## You slept, and what was still on stayed on. `left` is what remained of the day, in seconds.
func slept(left: float) -> void:
	if powered() and not mains():
		var gone := int(draws() * maxf(left, 0.0) * NIGHT_WASTE / FULL * 1000.0)
		cell.uses = maxi(mini(cell.uses, 1), cell.uses - gone)
		DenGear.show_charge(cell, charge())


func _light() -> void:
	var lit: bool = powered() and on.lamp
	var strong: float = LIGHT.y if lit else LIGHT.x
	if lit and _weak > 0.0:
		strong *= lerpf(1.0, 0.55 + 0.45 * float(sin(game.survived * 23.0) * sin(game.survived * 7.0) > -0.3), _weak)
	var by: OmniLight3D = game.cars.garage.lamp if game.cars.garage._inside else lamp
	if absf(lamp.light_energy - strong) > 0.004 or by != _shines:
		lamp.light_energy = strong
		_shines = by
	HouseLight.set_bulb(by)  # the walls know only one of them
	(_bulb.material_override as StandardMaterial3D).albedo_color = Color("fff3d0") if lit else Color("6e6258")


# --- Every moment ---------------------------------------------------------

func tick(dt: float) -> void:
	_forget()
	_look -= dt
	var near := _p.global_position.distance_to(to_global(Vector3(-3, 0, 0))) < 12.0
	if _look <= 0.0:
		_look = 0.2 if near else 1.0
		_look_around(0.2)
	_tend_cell()
	_spend(dt)
	if _weak > 0.0:
		_light()
	_refused = maxf(0.0, _refused - dt)
	printer.work(dt)
	if near and game.at_home():
		_switches()
		_feed()
		_desk_work(dt)
	elif playing:
		_stop()
	decor.tick(dt, near)
	_show(dt, near)
	_noises(dt, near)


## Things that no longer exist, before anybody asks for them.
func _forget() -> void:
	for kind: String in _here.keys():
		if kind == "cells":
			_here.cells = _here.cells.filter(func(i: Variant) -> bool: return is_instance_valid(i))
		elif not is_instance_valid(_here[kind]):
			_here.erase(kind)


## Which of the things are in here, and whether they have come to rest.
func _look_around(dt: float) -> void:
	_here.clear()
	var cells: Array[Item] = []
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.is_queued_for_deletion() or not (i.kind in Item.DEN or i.kind in ["battery", "den_pad"]):
			continue
		if not Kitchen.in_hole(i.global_position, -1.0):
			continue
		if i.kind == "battery":
			cells.append(i)
			continue
		if i.holder != null:
			_rests.erase(i.kind)
			continue
		_here[i.kind] = i
		if i.freeze or i.kind == "den_pad":
			continue
		_rests[i.kind] = _rests.get(i.kind, 0.0) + dt if i.linear_velocity.length() < 0.3 else 0.0
		if _rests[i.kind] > 0.5:
			_settle(i)
	_here.cells = cells
	computer = Console.PLUGGED if _here.has("den_computer") else Console.HIDDEN
	printer.stand(_here.get("den_printer"))
	if Photos.count() != _album:
		_album = Photos.count()
	_lend_pad()
	_wire()
	_paint_switches()


## It stays exactly where you put it down, upright.
func _settle(i: Item) -> void:
	i.freeze = true
	i.global_basis = Basis(Vector3.UP, i.global_basis.get_euler().y)
	if _told.has(i.kind):
		return
	_told[i.kind] = true
	game.sfx.play("plug", i.global_position, -3.0, 1.2)
	game.hint({
		"den_tv": "Your own television!\nThe buttons on top switch it on and change the channel.",
		"den_console": "The controller came off it.\nHold it in front of the television.",
		"den_computer": "It hums. Its screen is a channel on the television.\nMarket, Web, and all of her mail.",
		"den_printer": "A whole printer. Order on the computer,\nand feed it bits of plastic.\nIt is loud: print while she is out.",
	}[i.kind] + ("" if powered() else "\nNow it needs a battery."), 6.0)


## The controller belongs to the console, but the computer understands it too.
func _lend_pad() -> void:
	if not (_here.has("den_console") or _here.has("den_computer")) or _here.has("den_pad"):
		return
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.kind == "den_pad" and not i.is_queued_for_deletion():
			if i.holder != null or i.stowed:
				return
			i.queue_free()
	var by: Item = _here.get("den_console", _here.get("den_computer"))
	game._add_item("den_pad", by.to_global(BESIDE.den_pad))


func _wire() -> void:
	var key := 0
	for kind: String in Item.DEN:
		if _here.has(kind):
			key = hash([key, kind, (_here[kind].global_position * 20.0).round()])
	if key == _wired:
		return
	_wired = key
	for w in _wires.get_children():
		w.queue_free()
	var from := CRADLE + Vector3(0.2, 0.02, -0.46)
	for n in Item.DEN.size():
		var kind: String = Item.DEN[n]
		if not _here.has(kind):
			continue
		var i: Item = _here[kind]
		var to := to_local(i.to_global(Vector3(0.05, -i._size.y * 0.35, i._size.z * 0.45)))
		var out := to_local(i.to_global(Vector3(0.2, -i._size.y / 2.0, i._size.z * 0.5 + 0.18)))
		var line := PackedVector3Array()
		var start := from + Vector3(0.08 * n, 0, 0)
		var side := (out - start).cross(Vector3.UP).normalized()
		for s in 14:
			var t := s / 13.0
			var p := start.lerp(out, t) + side * sin(t * PI * 2.0 + n) * 0.16 * sin(t * PI)
			p.y = lerpf(0.02, maxf(0.02, out.y), t * t * t) if out.y > 0.1 else 0.02
			line.append(p)
		line.append(to)
		var wire := Toon.mesh(Carry.tube(line, 0.016), Toon.mat(Color(["ff5c9a", "4fd8c0", "ffd166", "8f7bea"][n])))
		_wires.add_child(wire)
	Toon.paint(_wires)
	Toon.by_lamp(_wires)


# --- Switches -------------------------------------------------------------

func _touched(at: Vector3, key: String, wide := 0.13) -> Hand:
	var by: Hand = null
	for h in _p.hands:
		if h.item == null and h.climbing == null and h.global_position.distance_to(at) < (0.5 if _p.flat else wide) and (h.gripping or not _p.flat):
			by = h
	var was: bool = _touching.get(key, false)
	_touching[key] = by != null
	return by if not was else null


func _switches() -> void:
	for kind: String in Item.DEN:
		if not _here.has(kind):
			continue
		var i: Item = _here[kind]
		if not i.freeze:
			continue
		var h := _touched(i.to_global(DenGear.SWITCH[kind]), kind)
		if h != null:
			_click(h)
			on[kind] = not on[kind]
			if not powered():
				_say_once("No current. It needs a battery." if not is_instance_valid(cell) else "The battery is empty.")
			if kind == "den_tv":
				_open = 0.0
			_paint_switches()
		if kind == "den_tv":
			h = _touched(i.to_global(DenGear.NEXT), "next")
			if h != null and runs("den_tv"):
				_click(h)
				change(1)
			h = _touched(i.to_global(DenGear.SHOOT), "shoot")
			if h != null and runs("den_tv"):
				_click(h)
				decor.photo.capture()
	var at := to_global(CORD)
	for h in _p.hands:
		var pulls: bool = h.gripping and h.item == null and h.global_position.distance_to(at) < (0.8 if _p.flat else 0.22)
		if pulls and not _touching.get("cord%d" % h.index, false):
			on.lamp = not on.lamp
			_click(h)
			_light()
			_pull.position.y = CORD.y - 0.12
		_touching["cord%d" % h.index] = pulls
	_pull.position.y = lerpf(_pull.position.y, CORD.y, 0.1)


func _click(h: Hand) -> void:
	h.buzz(0.5, 0.04)
	game.sfx.play("joint", h.global_position, -4.0, 1.8)


func _say_once(text: String) -> void:
	if _refused <= 0.0:
		_refused = 3.0
		game.hint(text, 2.5)


func _paint_switches() -> void:
	for kind: String in Item.DEN:
		if not _here.has(kind):
			continue
		var model: Node = _here[kind]._visual.get_child(0)
		var color := Color("5cff8a") if runs(kind) else (Color("ff3a4a") if powered() else Color("4a4458"))
		(model.get_node("Lamp") as MeshInstance3D).material_override.albedo_color = color
		if kind == "den_computer":
			for n in 2:
				(model.get_node("LampStrip%d" % n) as MeshInstance3D).material_override.albedo_color = [Color("ff4fd8"), Color("4fd8ff")][n] if runs(kind) else Color("2a2438")


# --- The television -------------------------------------------------------

## What it can show now: ["show", n], ["camera", n], ["game"] or ["computer"].
func channels() -> Array:
	var out := []
	if runs("den_console"):
		out.append(["game", 0])
	if runs("den_computer"):
		out.append(["computer", 0])
	for i in DenShows.NAMES.size():
		out.append(["show", i])
	if _album > 0:
		out.append(["photos", 0])
	for i in CAMERAS.size():
		out.append(["camera", i])
	return out


func now() -> Array:
	var all := channels()
	return all[posmod(channel, all.size())]


## The television shows what the keyboard types on.
func on_computer() -> bool:
	return runs("den_tv") and now()[0] == "computer"


func change(by: int) -> void:
	channel = posmod(channel + by, channels().size())
	_open = 0.35
	var it := now()
	if it[0] == "game":
		games.open(DenGames.MENU)
	elif it[0] == "computer":
		desktop.start()
	elif it[0] == "show":
		shows.open(it[1])
	elif it[0] == "photos":
		album.open()
	_next_live = 0.0


## You are in front of it and look at it.
func watching() -> bool:
	if not runs("den_tv"):
		return false
	var tv: Item = _here.den_tv
	var to := tv.to_global(Vector3(0, DenGear.PANEL_Y, 0)) - _p.head()
	return to.length() < 6.5 and to.dot(tv.global_basis.z) > 0.0 and (-_p.camera.global_basis.z).angle_to(to) < 0.6


func _show(dt: float, near: bool) -> void:
	var live := runs("den_tv") and near and Kitchen.in_hole(_p.head(), 6.0)
	if _here.has("den_tv"):
		var glass: MeshInstance3D = _here.den_tv._visual.get_child(0).get_node("Glass")
		if glass.material_override != _screen and not glass.has_meta("page"):
			glass.material_override = _screen
	if not live:
		_open = 0.0
		_screen.set_shader_parameter("power", 0.0)
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		HouseLight._tell("den_tv", Vector3.ZERO)
		_stop()
		return
	_open = minf(1.0, _open + dt / 0.45)
	var it := now()
	_screen.set_shader_parameter("power", _open)
	_screen.set_shader_parameter("weak", _weak)
	_screen.set_shader_parameter("snow", 0.10 if it[0] == "camera" else 0.0)
	_screen.set_shader_parameter("picture", _film.get_texture() if it[0] == "camera" else _view.get_texture())
	games.visible = it[0] == "game"
	shows.visible = it[0] == "show"
	album.visible = it[0] == "photos"
	desktop.get_parent().visible = it[0] == "computer"
	var sharp := Vector2i(1920, 1080) if it[0] == "computer" else SIZE
	if _view.size != sharp:
		_view.size = sharp
	desktop.position.x = 128.0 - desktop.across() / 2.0
	_view.size_2d_override = Vector2i(256, 144) if it[0] == "computer" else Vector2i(640, 360)
	# What moves slowly is drawn half as often.
	_odd = not _odd
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if it[0] == "camera" or it[0] != "game" and _odd else SubViewport.UPDATE_ONCE
	var tv: Item = _here.den_tv
	HouseLight._tell("den_tv_at", tv.to_global(Vector3(0, 0.15, -0.25)) / Kitchen.K)
	var tint: Color = {"game": games.tint(), "show": shows.tint(), "computer": Color("d9b8e8"), "camera": Color("6f8f86"), "photos": Color("c8b8a8")}[it[0]]
	var strong := 0.75 * _open * (1.0 - 0.6 * _weak * float(_odd))
	HouseLight._tell("den_tv", Vector3(tint.r, tint.g, tint.b) * strong)
	if it[0] == "camera":
		_film_room(dt, it[1])
	elif it[0] == "show":
		shows.step(dt)
	elif it[0] == "photos":
		album.step(dt)
	_play(dt, it)
	if watching():
		calm(CALM[it[0]] * dt)


## One of hers would see you. These nobody knows of.
func _film_room(dt: float, which: int) -> void:
	_next_live -= dt
	if _next_live > 0.0 or _shoot != 0:
		return
	_next_live = LIVE
	var c: Array = CAMERAS[which]
	_eye.look_at_from_position(c[2] * Kitchen.K, c[3] * Kitchen.K)
	game.kitchen.filming = c[1]
	_shoot = 1


## The room it looks into is only drawn while it takes the picture. Runs after the kitchen has
## decided which rooms are drawn in this frame.
func _process(_dt: float) -> void:
	if _shoot == 1:
		_film.render_target_update_mode = SubViewport.UPDATE_ONCE
		_shoot = 2
	elif _shoot == 2:
		game.kitchen.filming = -1
		_shoot = 0


## Instead of the picture, for the Web. Null gives it back.
func show_page(material: Material) -> void:
	if not _here.has("den_tv"):
		return
	var glass: MeshInstance3D = _here.den_tv._visual.get_child(0).get_node("Glass")
	glass.material_override = material if material != null else _screen
	if material != null:
		glass.set_meta("page", true)
	elif glass.has_meta("page"):
		glass.remove_meta("page")


func _play(dt: float, it: Array) -> void:
	var pad: Item = null
	for h in _p.hands:
		if h.item != null and h.item.kind == "den_pad" and not h.item.stowed:
			pad = h.item
	var able: bool = it[0] in ["game", "computer"] and (pad != null or it[0] == "computer" and desk.holding != null)
	if able != playing:
		playing = able
		_p.playing = able
		_p.pressed = false
	if it[0] == "computer":
		desktop.back_in = 0.0
	if not playing:
		if it[0] == "game":
			games.idle(dt)
		return
	var press := _p.pressed
	_p.pressed = false
	if _p.flat:
		var down := Input.is_key_pressed(KEY_SPACE)
		press = press or down and not _last_press
		_last_press = down
	if it[0] == "game":
		games.step(dt, _p.raw_stick(), press)
		return
	desktop.letters_in = _mail()
	var out: PackedStringArray = Array(game._plans().split("\n")).filter(func(l: String) -> bool: return l.begins_with("go out"))
	desktop.outing = "Not today any more." if out.is_empty() else "She wants to %s.\nSource: her calendar." % out[0]
	desktop.step(dt, _p.raw_stick(), press)
	if desktop.page in [Desktop.Page.VIDEOS, Desktop.Page.VIDEO]:
		_film_room(dt, 0)
		desktop.live = _film.get_texture()


func _stop() -> void:
	if playing:
		playing = false
		_p.playing = false


func leave() -> void:
	if game == null:
		return
	_forget()
	_stop()
	_voice.stop()
	_fan.stop()
	HouseLight._tell("den_tv", Vector3.ZERO)
	_screen.set_shader_parameter("power", 0.0)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	game.kitchen.filming = -1
	_shoot = 0
	if desk != null:
		desk.leave()
	if printer != null:
		printer._quiet()
	decor.leave()


func calm(points: float) -> void:
	var mind := _p.mind
	if not mind.broken and mind.level < minf(CONTENT, mind.most):
		mind.level = minf(minf(CONTENT, mind.most), mind.level + points)


func _on_ended(won: bool, share: float) -> void:
	var which: int = games.now - 1
	var record: bool = games.score > records[which]
	records[which] = maxi(records[which], games.score)
	games.best = records
	for h in _p.hands:
		h.buzz(0.7, 0.25)
	# Nothing bad comes of losing here.
	calm(4.0 + 10.0 * share + (6.0 if won else 0.0) + (4.0 if record else 0.0))
	if won:
		printer.beads += 1
	games.over(won, record)


# --- The computer ---------------------------------------------------------

## Beads go in at the computer, plastic into the funnel.
func _feed() -> void:
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.holder != null or i.is_queued_for_deletion():
			continue
		if Workshop.WORTH.has(i.kind) and runs("den_computer") and i.global_position.distance_to(_here.den_computer.global_position) < 0.75:
			printer.beads += Workshop.WORTH[i.kind]
			game.sfx.play("plug", i.global_position, -6.0, 1.7)
			printer._take(i)
			game.hint("Clink. You have %d bead%s." % [printer.beads, "" if printer.beads == 1 else "s"], 2.5)
		elif (i.kind == "shard" or i.kind.begins_with("toy_")) and _here.has("den_printer") and printer.at_funnel(i.global_position):
			if printer.plastic >= Workshop.ROOM:
				_say_once("It is full.")
				continue
			printer.plastic += 1
			printer._take(i)
			printer._show_heap()
			game.sfx.play("crack", i.global_position, -10.0, 1.9)
			game.hint("Crunch. Plastic: %d" % printer.plastic, 2.0)


## What she writes, and what she gets. She has no idea that anyone reads along.
func _mail() -> Array:
	var out := [["Your plans", "\n".join(game._plans().split("\n").slice(1, 6)), "Evelyn's calendar"]]
	if Heists.missing(game) > 0:
		out.append(["My little things", "Did you move my decorations?\nThe tiny ones. I can't find\n%s of them anywhere." % ["one", "two", "three", "all four"][Heists.missing(game) - 1], "To: Mum"])
	out.append(["Re: batteries", "Again? You bought a pack\nlast week. What do you DO\nwith them, dear?", "Mum"])
	out.append_array([
		["Pest control", "You wrote: 'something small,\nbut it wears shoes'. Please\nsend us a picture.", "Pest control"],
		["Order confirmed", "1x magnifying glass\n1x tweezers, extra long\nThank you, Evelyn!", "BigShop"],
	].slice(0, mini(2, game.day - 1)))
	return out


func _answers() -> Array:
	return [
		["when does she go out", "", 0.0],
		["how long does a battery last", "About a week, if you sleep\nwith the television off.\nA print costs the most.", 0.0],
		["where to find batteries", "Remotes, toothbrushes, clocks.\nAnd that one drawer.\nSome are dead. They look the same.", 0.0],
		["how to move something heavy", "Tie a thread to it.\nThen walk.", 0.0],
		["how to be quiet", "Socks on wood. Never on tiles.\nDon't drop anything.", 0.0],
		["what is that smell", "Is there a boot under the bed?\nThere is always a boot.", 0.0],
		["does she know I live here", "0 results. Keep it that way.", 0.0],
		["how to grow bigger", "Drink your milk and wait.\nAverage time: 18 years.", 0.0],
	]


func owns(kind: String) -> bool:
	return printed.get(kind, 0) != 0 or printed_item(kind) != null


func printed_item(kind: String) -> Item:
	for i: Item in get_tree().get_nodes_in_group("items"):
		if i.kind == kind and not i.is_queued_for_deletion():
			return i
	return null


func _gone(item: Item) -> void:
	printer._take(item)


func _keep(item: Item, kind: String) -> Item:
	if not is_instance_valid(item):
		return game._add_item(kind, to_global(Vector3(-3.6, 0.6, 0.4)))
	return item


## The matchbox with keyboard and mouse, in front of the television.
func _desk_work(dt: float) -> void:
	var there := _here.has("den_tv") and _here.has("den_computer")
	if there and _here.den_tv.freeze:
		var tv: Item = _here.den_tv
		var spot := tv.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, -DenGear.TV.y / 2.0, -1.35))
		spot.origin.y = global_position.y
		desk.global_transform = spot
	if not there:
		desk.visible = false
		return
	var channel_ := now() if runs("den_tv") else ["", 0]
	desk.tick(dt)
	desk.browse(dt, watching(), channel_[0] == "computer")


# --- What you hear --------------------------------------------------------

func _noises(dt: float, near: bool) -> void:
	var tv := runs("den_tv") and near
	var sound := ""
	if tv:
		var it := now()
		sound = {"show": "tv_talk", "camera": "tv_hiss", "game": "", "computer": "", "photos": ""}[it[0]]
	if sound == "":
		_voice.stop()
	else:
		_voice.global_position = _here.den_tv.global_position
		var stream: AudioStream = game.sfx.sounds[sound]
		if _voice.stream != stream or not _voice.playing:
			_voice.stream = stream
			_voice.play()
	if runs("den_computer") and near:
		_fan.global_position = _here.den_computer.global_position
		if not _fan.playing:
			_fan.stream = game.sfx.sounds.fan
			_fan.play()
	else:
		_fan.stop()
	# She has good ears, but there is a wall in between.
	_heard += dt
	if _heard > 1.5:
		_heard = 0.0
		if printer.printing():
			_p.sound("printer", printer.global_position, 0.22)
		elif sound == "tv_talk":
			_p.sound("show", _voice.global_position, 0.07)
		if decor.loudness() > 0.0:
			_p.sound("music", decor._beat.global_position, decor.loudness())


# --- Building -------------------------------------------------------------

func _build() -> void:
	var cradle := DenGear.cradle()
	cradle.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), CRADLE)
	add_child(cradle)
	add_child(_wires)
	# A bulb off a chain of fairy lights, on its own wire.
	var top := Vector3(DenRoom.LAMP.x, DenRoom.TALL, DenRoom.LAMP.z)
	var wire := Toon.cylinder(0.014, 0.34, Toon.mat(Color("2f5a3c")))
	wire.position = top - Vector3(0, 0.17, 0)
	add_child(wire)
	var cap := Toon.cylinder(0.075, 0.12, Toon.mat(Color("2f5a3c"), 0.006))
	cap.position = top - Vector3(0, 0.38, 0)
	add_child(cap)
	_bulb = Toon.lathe(PackedVector2Array([Vector2(0.002, -0.3), Vector2(0.05, -0.22), Vector2(0.1, -0.08), Vector2(0.07, 0.0), Vector2(0.002, 0.0)]), DenGear.glow(Color("6e6258")), 14)
	_bulb.position = top - Vector3(0, 0.43, 0)
	add_child(_bulb)
	var string := Toon.cylinder(0.006, DenRoom.TALL - CORD.y, Toon.mat(Color("f4f0e6")))
	string.position = Vector3(CORD.x, (DenRoom.TALL + CORD.y) / 2.0, CORD.z)
	add_child(string)
	_pull = Toon.ball(0.05, Toon.mat(Color("e0405a"), 0.006))
	_pull.position = CORD
	add_child(_pull)
	Toon.by_lamp(self)
	for v: SubViewport in [_view, _film]:
		v.size = SIZE
		v.positional_shadow_atlas_size = 0
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(v)
	_view.disable_3d = true
	_view.size_2d_override = Vector2i(640, 360)
	_view.size_2d_override_stretch = true
	_film.size = Vector2i(800, 450)
	_film.msaa_3d = Viewport.MSAA_2X
	_eye.fov = 52.0
	_eye.far = 160.0 * Kitchen.K
	_film.add_child(_eye)
	_eye.current = true
	_view.add_child(shows)
	_view.add_child(games)
	_view.add_child(album)
	var frame := DeskFrame.new()
	_view.add_child(frame)
	frame.add_child(desktop)
	desktop.wide = 256.0
	games.ended.connect(_on_ended)
	for one: Node in [games, desktop]:
		one.sound.connect(func(what: String, pitch: float) -> void:
			if _here.has("den_tv"):
				game.sfx.play(what, _here.den_tv.global_position, -8.0, pitch))
	_screen.shader = preload("res://shaders/den_tv.gdshader")
	for v: AudioStreamPlayer3D in [_voice, _fan]:
		v.bus = Sfx.WALLS[0]
		v.unit_size = 1.3
		v.max_distance = 14.0
		add_child(v)
	_voice.volume_db = -11.0
	_fan.volume_db = -14.0


## The little desktop is four by three. Beside it there is wallpaper.
class DeskFrame extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 256, 144), Color("241c3a"))
		for i in 9:
			var x := 16.0 if i % 2 == 0 else 240.0
			draw_circle(Vector2(x, 8.0 + 16.0 * i), 5.0, Color("3a2c5e"))
			draw_circle(Vector2(x, 8.0 + 16.0 * i), 2.0, Color("ff7fae") if i % 3 == 0 else Color("4fd8c0"))
