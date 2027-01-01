extends Node3D
## Starts the headset, builds the world and runs one round after another.

enum Phase { MENU, PLAYING, KEPT, ENDING, CARD }

static var SETTINGS := "user://settings.cfg"  # tests keep their own
const TINY_MOST := 48  # tiny crumbs lying around in the whole house
const TINY_FROM := {  # which of the tiny ones come off what
	"crumb": [0, 1, 2, 3, 4, 5, 6, 7, 14, 15, 16, 19, 20, 21, 22],
	"stale": [1, 2, 4, 23, 23, 23],
	"cheese": [17, 18, 17, 18, 4],
	"chocolate": [12, 13],
	"biscuit": [8, 9, 10, 11, 12, 13],
}
const BEADS := 5  # that she has lost around the kitchen
const RECORD := "user://record.cfg"
static var made_up_headset := false  # tests move controllers of their own
static var SAVE := "user://run.cfg"  # tests that run side by side each use their own
# Her day is in HerLife.
var _cut_wait := 0.0
var _drop_in := 0.0
const LAUNDRY_DAYS := 3
var accidents := Accidents.new()
var handling := Handling.new()
var blood := Blood.new()
var gallery := Gallery.new()
var _groceries := false
const SPILL := 0.36
const START_YAW := -PI / 2.0  # facing out of the mouse hole
const MODES := [
	{mode = Friend.Mode.HUNTER, name = "MEAN", note = "If she sees you,\nrun", color = Color("ff5470")},
	{mode = Friend.Mode.UNPREDICTABLE, name = "MOODY", note = "Listen for\nher humming", color = Color("a77bff")},
	{mode = Friend.Mode.CLUELESS, name = "CLUELESS", note = "She has no idea\nyou exist", color = Color("55c9a0")},
	{mode = -1, name = "CONTINUE", note = "From your last\nmorning", color = Color("ffb347")},
]

var phase := Phase.MENU
var sfx := Sfx.new()
var soundscape := Soundscape.new()
var kitchen := Kitchen.new()
var player := Player.new()
var pause := Pause.new()
var tremor := Tremor.new()
var friend := Friend.new()
var testing := false  # an action was chosen from the pause menu: nothing here is saved
var _found_you := false  # she had, a moment ago
var _was_home := true
var survived := 0.0
var day := 1
var clock := 0.0  # seconds since waking up
var best := 0

var _items: Array[Item] = []
var _friend_button: Node3D
var _outfit_button: Node3D
var _options_button: Node3D
var _enthralled: Enthralled
var _false_end: FalseEnd  # you aren't dead at all
var _glimpse: Glimpse
var captivity: Captivity:  # while she keeps you
	set(to):
		captivity = to
		kitchen.dollhouse.shut_out(to == null)
var _lost_in := ""  # which of her things you blacked out in
var _health_before := -1.0
var _phantom := 0.0  # seconds until you hear steps that aren't there
var _phantom_steps := 0
var _stood := 0.0  # seconds that you stand still near her smell, and your feet begin to think
var _hands_clear := false  # cards react again once no hand touches one
var _menu := Node3D.new()
var _buttons: Array[Node3D] = []
var recap := Recap.new()
var den := Den.new()  # the mouse hole, with power in it
var heists := Heists.new()  # what you can carry home from all over the house
var cars := Cars.new()  # three toy cars, and the garage
var nest := NestHunt.new()  # whether she knows about the mouse hole, and what she does there
var _hint := Label3D.new()
var _frames := FrameCounter.new()
var van_trick: VanTrick
var _numbers := LiveNumbers.new(self)
var _map: MapView
var _conjured := 0
var _hint_time := 0.0
var _ending := 0.0
var _ending_kind := ""
var _window := {}
var _light := DirectionalLight3D.new()
var _env := Environment.new()
var _card_read := false
var _left := false  # in the middle of a run, with the headset off
var _left_eye := Vector3.ZERO
var _left_way := Vector3.FORWARD
var _unheard := 0.0  # seconds since the sounds of the house were last looked after
var _evening := -1.0  # how dark it was when the light last changed


func _ready() -> void:
	_map = MapView.new(friend)
	var settings := ConfigFile.new()
	if settings.load(SETTINGS) == OK:
		Character.chosen = settings.get_value("friend", "character", "")
		Character.outfit = settings.get_value("player", "outfit", "")
		HouseLight.shadows = clampi(settings.get_value("graphics", "shadows", HouseLight.shadows), 0, HouseLight.LEVELS.size() - 1)
		Keys.azerty = settings.get_value("player", "azerty", false)
		_frames.visible = settings.get_value("graphics", "frame_counter", false)
		_numbers.visible = settings.get_value("cheats", "numbers", false)
		_map.visible = settings.get_value("cheats", "map", false)
		Hand.vibration = clampi(settings.get_value("player", "vibration", Hand.vibration), 0, Hand.LEVELS.size() - 1)
		player.lift = clampf(settings.get_value("player", "lift", 0.0), Player.LIFTS.x, Player.LIFTS.y)
	var xr := XRServer.find_interface("OpenXR")
	var in_headset := xr != null and xr.is_initialized()
	if in_headset:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		xr.session_begun.connect(_match_refresh_rate.bind(xr))
		xr.session_focussed.connect(_on_headset_ready)
		xr.pose_recentered.connect(_on_recentred)
		if xr.is_initialized() and Engine.get_process_frames() > 100:
			# Built again after a changed setting: the session is already running.
			get_tree().create_timer(0.3).timeout.connect(_face_menu)
		xr.session_visible.connect(_on_headset_off)
	_build_light()
	add_child(sfx)
	add_child(kitchen)
	add_child(player)
	player.setup(not (in_headset or made_up_headset), sfx)
	add_child(pause)
	pause.setup(self, player)
	add_child(_frames)
	add_child(_numbers)
	add_child(_map)
	add_child(friend)
	friend.setup(kitchen, player, sfx)
	friend.tricks.append(SockTrick.new(self))
	friend.tricks.append(ShoeTrick.new(self))
	friend.tricks.append(ConsoleTrick.new(self))
	friend.tricks.append_array(SoleTricks.all(self))
	kitchen.light.her = friend
	sfx.setup(kitchen)
	add_child(soundscape)
	soundscape.setup(sfx, kitchen, friend)
	Layers.in_blur(kitchen, 9.0)
	player.goo.warm_up()
	kitchen.cloth.player = player
	kitchen.cloth.friend = friend
	kitchen.cloth.sfx = sfx
	player.made.connect(friend.hear)
	player.touched_her.connect(friend.feel)
	player.crashed.connect(friend.hear_fall)
	friend.found_helpless.connect(_on_found_helpless)
	friend.found_home.connect(func() -> void: nest.discover())
	player.pinned.connect(_on_pinned)
	player.treated.connect(func(kind: String, part: int) -> void:
		player.voice.cry("sting" if kind in ["ointment", "water"] else ("better" if player.health.bleed.max() == BodyHealth.Bleed.NONE and kind != "match" else "bandage"))
		hint("%s on your %s" % [kind.capitalize(), BodyHealth.PART_NAMES[part]]))
	player.retched.connect(func(bad: bool) -> void:
		# She can't stand that noise. Keep a hand over your mouth, or she sees to it herself.
		if bad and phase == Phase.KEPT and not testing and not player.mouth_covered and captivity.visit != null and captivity.forfeit == "" and player.senses.lips <= 0.0 and player.senses.mask <= 0.0 and randf() < 0.3:
			captivity.forfeit = "glue"
		if phase == Phase.KEPT and captivity.act in ["scrub", "lick", "tease", "toes", "rag"] and friend.quiet() and randf() < 0.25:
			friend.say(Talk.pick("you gagged"), 3.0))
	player.consumed.connect(_on_consumed)
	player.hinted.connect(hint)
	add_child(gallery)
	player.drew.connect(gallery.add)
	add_child(accidents)
	add_child(handling)
	add_child(den)
	den.setup(self)
	add_child(heists)
	heists.setup(self)
	add_child(nest)
	nest.setup(self)
	add_child(cars)
	cars.setup(self)
	van_trick = VanTrick.new(self)
	friend.tricks.append(van_trick)
	kitchen.living.snacks.add = _add_item
	add_child(blood)
	player.bled.connect(blood.burst)
	accidents.setup(friend, player, kitchen, sfx)
	friend.took_laundry.connect(_on_laundry)
	friend.arrived.connect(func(spot: int) -> void: kitchen.visited(spot, _add_item))
	friend.came_home.connect(func() -> void:
		# Something always falls out of her pocket on the mat.
		_add_item("sugar", Vector3(25.0, 1.0, 86.0) * Kitchen.K))
	kitchen.bedroom.bed.tucked_in.connect(func() -> void:
		if phase == Phase.PLAYING:
			for f: Array in Bedroom.night_food():
				_add_item(f[0], f[1]))
	kitchen.phone.ordered.connect(func() -> void: _groceries = true)
	friend.captured.connect(_on_captured)
	friend.stepped.connect(_on_step)
	friend.dropped_crumb.connect(func(pos: Vector3) -> void:
		var crumb := _add_item("biscuit" if randf() < 0.1 else "crumb", pos)
		if Kitchen.room_of(pos) == Kitchen.KITCHEN:
			friend.crumbs.append(crumb)  # she only ever wipes the kitchen floor
		_scatter(crumb, 2))
	friend.laid_bait.connect(func(kind: String, pos: Vector3) -> void:
		var bait := _add_item(kind, pos)
		bait.laid = pos
		friend.wits.baits.append(bait))
	Scraps.versions("tiny")  # loads them now, not in the middle of a game
	var record := ConfigFile.new()
	if record.load(RECORD) == OK:
		best = record.get_value("best", _record_key(), 0)
	_build_menu()
	_build_labels()
	to_menu()
	if player.model_error != "" or friend.body.model_error != "":
		hint((friend.body.model_error + "\n" + player.model_error).strip_edges(), 12.0)


func _match_refresh_rate(xr: XRInterface) -> void:
	# At 72 Hz every frame has 13.9 ms, a quarter more than at 90.
	for possible: float in xr.get_available_display_refresh_rates():
		if roundi(possible) == 72:
			xr.set_display_refresh_rate(possible)
			Engine.physics_ticks_per_second = 72
			return
	var rate: float = xr.get_display_refresh_rate()
	if rate > 0.0:
		Engine.physics_ticks_per_second = roundi(rate)


## The headset came off, or its own menu is open.
func _on_headset_off() -> void:
	if not get_tree().paused:
		_left_eye = player.head()
		_left_way = player.facing()
		_left = phase != Phase.MENU
	get_tree().paused = true


func _on_headset_ready() -> void:
	if _left:
		# You may have sat down somewhere else. Your body and its grip stay where they were.
		_left = false
		await get_tree().create_timer(0.3).timeout
		player.wake_from_pause(_left_eye, _left_way)
		get_tree().paused = pause.is_open()
		return
	get_tree().paused = pause.is_open()
	# The headset only reports where you are looking once it is being worn.
	await get_tree().create_timer(0.3).timeout
	_face_menu()


func _on_recentred() -> void:
	if pause.is_open():
		pause.recentre()
	elif phase == Phase.MENU:
		_face_menu()
	else:
		player.hold_view()


func _face_menu() -> void:
	if phase == Phase.MENU:
		player.reset(Kitchen.HOME, START_YAW)


## Who she is. `id` is the name of a folder in models/friends.
func set_character(id: String) -> void:
	Character.chosen = id
	_remember("friend", "character", id)
	get_tree().reload_current_scene()


## What you wear. `id` is the name of a file in models/player.
func set_outfit(id: String) -> void:
	Character.outfit = id
	_remember("player", "outfit", id)
	get_tree().reload_current_scene()


## How much work goes into shadows: one of HouseLight.LEVELS.
func set_shadows(level: int) -> void:
	kitchen.light.set_shadows(level)
	_remember("graphics", "shadows", HouseLight.shadows)


## How strongly the controllers shake: one of Hand.LEVELS.
func set_vibration(level: int) -> void:
	Hand.vibration = level
	_remember("player", "vibration", level)


func show_frames(yes: bool) -> void:
	_frames.visible = yes
	_remember("graphics", "frame_counter", yes)


func counting() -> bool:
	return _frames.visible


## The bars as numbers, at the edge of your view.
func show_numbers(yes: bool) -> void:
	_numbers.visible = yes
	_remember("cheats", "numbers", yes)


func showing_numbers() -> bool:
	return _numbers.visible


## Where she thinks you are, painted on the floor.
func show_map(yes: bool) -> void:
	_map.visible = yes
	_remember("cheats", "map", yes)


func showing_map() -> bool:
	return _map.visible


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version", "?")


## Any item, dropped in front of you: a cheat, see ItemCatalog. False while she holds you.
func conjure(kind: String) -> bool:
	if phase not in [Phase.PLAYING, Phase.KEPT] or player.held or player.is_pinned:
		return false
	_conjured += 1
	var from := player.global_position + Vector3(0, 1.0, 0)
	# Side by side, so that they don't land on top of each other.
	var way := player.facing().rotated(Vector3.UP, [0.0, 0.5, -0.5, 1.0, -1.0][_conjured % 5])
	var item := Item.create(kind)
	var room := maxf(item._size.x, item._size.z) / 2.0
	var far := 0.9 + room
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * (far + room), Layers.WORLD | Layers.HOUSE)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		far = maxf(0.3, from.distance_to(hit.position) - room - 0.1)
	item.free()
	_add_item(kind, from + way * far, Photos.all()[-1] if kind in DenThings.PICTURES and Photos.count() > 0 else -1)
	return true


func remember_lift(metres: float) -> void:
	_remember("player", "lift", metres)


func can_pause() -> bool:
	return phase != Phase.CARD and not get_tree().paused


func what_leaving_costs() -> String:
	if _enthralled != null:
		return "She keeps walking on you.\nDay %d is kept" % _enthralled.day if Enthralled.saved() and not testing else "This run isn't saved.\nIt will be gone"
	return "Your last saved morning\nis kept" if FileAccess.file_exists(SAVE) else "This run isn't saved.\nIt will be gone"


## Out of a run from the pause menu, at any moment.
func leave() -> void:
	_drop_false_end()
	_end_enthralled()
	if _glimpse != null:
		_glimpse.end()
		_glimpse = null
	_quieten()
	_hands_clear = false
	to_menu()


## One of her actions, straight away: a fresh run, mostly with you in her hand. See ActionList.
func rehearse(what: String, way := "") -> void:
	var mode := friend.mode if phase in [Phase.PLAYING, Phase.KEPT] and friend.mode != Friend.Mode.CLUELESS else Friend.Mode.HUNTER
	if captivity != null:
		remove_child(captivity)  # it lets go of you both now, not a frame later
		captivity.queue_free()
		captivity = null
	leave()
	start(mode)
	testing = true
	_hint_time = 0.0
	if what == "false end":
		day = FalseEnd.SINCE
		FalseEnd.fate = "yes"
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "her bare foot")
		FalseEnd.fate = ""
		return
	if what.begins_with("nest "):
		nest.rehearse(what.trim_prefix("nest "))
		return
	if what == "insole":
		_enthralled = Enthralled.new(self, "", way)
		_begin_ending("enthralled")
		return
	if what.begins_with("free "):
		OutThere.rehearse(self, what.trim_prefix("free "), way)
		return
	captivity = Captivity.new(self)
	add_child(captivity)
	phase = Phase.KEPT
	captivity.rehearse(what, way)


## The pause has cards of its own.
func hide_signs(on: bool) -> void:
	_hint.visible = _hint_time > 0.0 and not on
	_menu.visible = phase == Phase.MENU and not on
	if _false_end != null and _false_end.is_inside_tree():
		_false_end.hide_cards(on)


func _remember(section: String, key: String, value: Variant) -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	settings.set_value(section, key, value)
	settings.save(SETTINGS)


func to_menu() -> void:
	_drop_false_end()
	phase = Phase.MENU
	day = 1
	clock = 0.0
	recap.visible = false
	blood.clear()
	gallery.clear()
	_end_captivity()
	_menu.visible = true
	den.leave()
	nest.leave()
	heists.tow.clear()
	_buttons[3].visible = FileAccess.file_exists(SAVE) or Enthralled.saved()
	player.active = false
	player.reset(Kitchen.HOME, START_YAW)
	sfx.muffle(0.0)
	friend.enabled = false
	friend.stage(Vector3(2, 0, -11) * Kitchen.K, Vector3(2, 14, -30) * Kitchen.K, 0.0)
	_clear_items()
	for s: Array in kitchen.supply_spawns():
		_add_item(s[0], s[1])
	_lay_out_food()
	_set_daylight()


func start(mode: Friend.Mode) -> void:
	phase = Phase.PLAYING
	testing = false
	survived = 0.0
	_health_before = -1.0
	_phantom = 20.0
	_menu.visible = false
	player.goo.warm_up()
	player.active = true
	player.voice.belong_to(player.health)
	player.health.died.connect(_on_died)
	player.health.part_fractured.connect(func(_part: int) -> void:
		sfx.snap(player.head())
		if captivity != null:
			friend.past.note("broke"))
	kitchen.settle()
	accidents.reset()
	_groceries = false
	kitchen.laundry.visible = true
	kitchen.phone.reset("%04d" % (randi() % 10000))
	for where: String in Kitchen.HOUSE_SPOTS:
		Kitchen.house_at = where
		window_pose()
	kitchen.house_to("kitchen")
	kitchen.dollhouse.console = Console.HIDDEN
	kitchen.dollhouse.gamepad = Console.HIDDEN
	kitchen.dollhouse.computer = Console.HIDDEN
	kitchen.dollhouse.printed = {"keyboard": Console.HIDDEN, "mouse": Console.HIDDEN, "smartphone": Console.HIDDEN}
	Browser.get_one().close()
	Browser.get_one().visited.clear()
	friend.forget()
	friend.dirt = 0.0  # none of what a tried out action left on them
	kitchen.dollhouse.loft.reset()
	kitchen.dollhouse.workshop.reset()
	den.reset()
	nest.reset()
	heists.reset()
	cars.reset()
	for p: Vector3 in kitchen.food_spots().slice(0, BEADS):
		_add_item("bead", p + Vector3(0.5, 0.1, 0.4))
	friend.roll_traits()
	friend.reset(mode)
	hint("Survive as many days as you can.\nEat, drink, and sleep on the tissue in here.", 7.0)


func hint(text: String, time := 3.0) -> void:
	_hint.text = text
	_hint_time = time


func _physics_process(dt: float) -> void:
	tremor.tick(player, dt)
	match phase:
		Phase.MENU:
			_check_menu()
		Phase.PLAYING:
			if _false_end != null and _false_end.tick(dt):
				_drop_false_end()
			survived += dt
			var hours := dt * nest.pace()  # they pass faster while she waits for you
			friend.wits.hour = clock / Needs.DAY
			_leave_blood(dt)
			player.health.tick(dt)
			player.needs.tick(hours * (2.0 if clock > Needs.DAY else 1.0))
			player.health.stamina_modifiers["needs"] = player.needs.strength()
			_smell(dt)
			_hazards(dt)
			if player.health.dead:
				return
			if player.needs.dying():
				player.health.die_of(player.needs.failing_from)
				return
			friend.nest_known = nest.found
			for meal: String in ["breakfast", "lunch", "dinner"]:
				if _due(meal, hours):
					friend.hungry = true
			if _due("bed", hours):
				friend.sleepy = true
			if _due("snack", hours):
				friend.peckish = true
			for show: String in ["morning show", "evening show"]:
				if _due(show, hours):
					friend.film = true
			if _due("post", hours):
				kitchen.hall.deliver()
			if _due("errand", hours):
				friend.errand = true
			if day % 2 == 0 and _due("vacuum", hours):
				friend.dusty = true
			if day % LAUNDRY_DAYS == 0 and _due("wash", hours):
				friend.washing = true
			if day % LAUNDRY_DAYS == LAUNDRY_DAYS - 1 and _reaches(0.7, hours):
				friend.say("Laundry day tomorrow. Yay.", 5.0)
			if _reaches(SPILL, hours):
				kitchen.spill(Vector3(randf_range(-28.0, -12.0), 0, randf_range(-14.0, -9.0)) * Kitchen.K, 3.0 * Kitchen.K, 0.85, 260.0, Color("bfe9ff"))
			clock += hours
			Dial.now = clock / Needs.DAY
			_set_daylight()
			_check_sleep()
		Phase.KEPT:
			_be_kept(dt)
		Phase.ENDING:
			_run_ending(dt)
		Phase.CARD:
			# A button you were holding as you died doesn't skip the card.
			if not _confirm_pressed():
				_card_read = true
			elif _card_read:
				if _false_end != null:
					start_false_end()
				else:
					to_menu()


## It looks like the menu, and it is where the menu would be.
func start_false_end() -> void:
	var it := _false_end
	_false_end = null
	to_menu()
	_false_end = it
	it.begin()


func _process(dt: float) -> void:
	player.update_wrist()
	kitchen.show_around(player.head())
	if player.own != null:
		player.own.wear = clampf((day - 1) / 14.0, 0.0, 1.0)
	_hint_time -= dt
	_hint.visible = _hint_time > 0.0
	friend.mind_hint(_hint.visible)
	if phase != Phase.MENU:
		blood.tick(dt, player)
	if _hint.visible:
		var ahead := player.head() + player.facing() * 1.6 + Vector3(0, player.rest.hint_height(), 0)
		_hint.global_position = _hint.global_position.lerp(ahead, minf(1.0, dt * 4.0)) \
			if _hint.global_position.distance_to(ahead) < 4.0 else ahead
	sfx.listen(player.head())
	# Nobody hears whether these follow in every frame or in every third.
	_unheard += dt
	if Engine.get_process_frames() % 3 == 0:
		sfx.wrap(around_you())
		soundscape.tick(_unheard, phase in [Phase.MENU, Phase.PLAYING, Phase.KEPT], phase in [Phase.PLAYING, Phase.KEPT])
		_unheard = 0.0
	if phase in [Phase.PLAYING, Phase.KEPT]:
		var fear := friend.dread() if phase == Phase.PLAYING else captivity.dread()
		player.dread = move_toward(player.dread, 0.0 if Mind.Scar.VOICE in player.mind.scars else fear * (1.0 - player.rest.away()), dt * 0.8)
	player.voice.on = (phase in [Phase.PLAYING, Phase.KEPT] or _enthralled != null) and not player.health.dead
	player.voice.shut_in = phase == Phase.KEPT and captivity != null and captivity.act == ""
	player.voice.squeezed = captivity != null and captivity.act == "squeeze" and captivity.pinching > 0.6
	if phase == Phase.PLAYING:
		var after_you := friend.enabled and friend.hostile and friend.state in [Friend.State.NOTICED, Friend.State.HUNT, Friend.State.GRAB]
		if after_you and not _found_you:
			player.voice.cry("fright", 0.0, 25.0)
		_found_you = after_you
		if at_home() != _was_home:
			_was_home = not _was_home
			if _was_home:
				player.voice.cry("home", 0.0, 120.0)
		var shade := friend.foot_over_player()
		player.fx.set_layer("shadow", shade * 0.45)
		sfx.muffle(0.75 if player.is_pinned else shade * 0.55)


## What is between your ears and the rest of the house: one of Sfx.AROUND, or "".
func around_you() -> String:
	if phase not in [Phase.PLAYING, Phase.KEPT, Phase.ENDING]:
		return ""
	if player.wrapped_in != "":
		return player.wrapped_in
	if player.held:
		return "hand"
	if captivity != null and captivity.place == "jar":
		return "jar"
	if kitchen.laundry.visible and Bathroom.in_basket(player.head()):
		return "laundry"
	if kitchen.shoe_at(player.global_position + Vector3(0, 0.3, 0)) != null:
		return "shoe"
	if Headphones.inside(player.head()):
		return "cup"
	if kitchen.old_boot.at(player.global_position).inside != "":
		return "boot"
	var inside: String = kitchen.smells.at(player.global_position).inside
	return inside if inside != "sock" or kitchen.smells.sock_open else ""


func _confirm_pressed() -> bool:
	return Input.is_key_pressed(KEY_R) or player.hands[1].is_button_pressed("ax_button")


# --- Rules ----------------------------------------------------------------

func _clear_items() -> void:
	for i in _items:
		if is_instance_valid(i):
			i.queue_free()
	_items.clear()


func _add_item(kind: String, pos: Vector3, look := -1) -> Item:
	var item := Item.create(kind, look)
	item.position = pos
	add_child(item)
	_items.append(item)
	kitchen.bedroom.figures.hold(item)
	return item


## Tiny crumbs jump off a scrap in all directions. Past TINY_MOST the oldest ones go.
func _scatter(from: Item, count: int) -> void:
	if not TINY_FROM.has(from.kind):
		return
	for i in count:
		var version: int = TINY_FROM[from.kind].pick_random()
		var tiny := _add_item("tiny", from.position, version + Item.TINY * (randi() % 40000))
		tiny.rotation.y = randf() * TAU
		tiny.linear_velocity = Vector3(randf_range(0.8, 3.2), randf_range(0.0, 1.5), 0).rotated(Vector3.UP, randf() * TAU)
	var loose := _items.filter(func(i: Variant) -> bool:
		return is_instance_valid(i) and not i.is_queued_for_deletion() and i.kind == "tiny" and not _stays(i))
	for i in loose.size() - TINY_MOST:
		loose[i].queue_free()


## Each day brings new crumbs and drips. Whatever you stored at home stays.
func _lay_out_food() -> void:
	var kept: Array[Item] = []
	for i in _items:
		if not is_instance_valid(i) or i.is_queued_for_deletion():
			continue
		if i.is_food() and i.holder == null and not Kitchen.in_hole(i.global_position, 0.0):
			i.queue_free()
		else:
			kept.append(i)
	_items = kept
	var spots := kitchen.food_spots()
	var rich := spots.slice(-2)
	var poor := spots.slice(0, -2)
	poor.shuffle()
	# Little to find on the floor, and most of it is old. Fresh crumbs fall
	# when she eats.
	for i in 3:
		_add_item("stale" if i < 2 else "sugar", poor[i])
	rich.shuffle()
	_add_item("cheese", rich[0])
	_add_item("grape", rich[1])
	for p: Vector3 in kitchen.water_spots():
		_add_item("water", p)
	for f: Array in Bedroom.food() + Hall.food() + Living.food():
		_add_item(f[0], f[1])
	for i: Item in _items.duplicate():
		if not i.is_queued_for_deletion() and i.holder == null and i.position.y < 0.7 and not Kitchen.in_hole(i.position, 0.0):
			_scatter(i, randi_range(2, 5))
	handling.settle()
	kitchen.sink.settle()
	kitchen.bedroom.settle()
	kitchen.hall.settle()
	kitchen.living.settle()
	kitchen.bedroom.traps.bait(_add_item)
	kitchen.hall.lay_bait(_add_item)
	kitchen.living.lounge.lay_bait(_add_item)
	for p: Vector3 in kitchen.smells.sweat_spots():
		_add_item("sweat", p)
	kitchen.laundry.visible = true
	if _groceries:
		# A torn bag by the front door. She doesn't remember ordering it.
		_groceries = false
		for i in 4:
			_add_item(["cheese", "biscuit", "sugar", "cheese"][i], Vector3(24.0 + 1.6 * i, 0, 81.0 - i % 2) * Kitchen.K + Vector3(0, 0.5, 0))


func _on_consumed(kind: String) -> void:
	if kind.begins_with("toy_"):
		hint("Plastic. Your teeth hurt.", 2.0)
		sfx.play("crack", player.head(), -14.0, 1.8)
		return
	var dry: bool = player.needs.level.water < 30.0
	if kind == "water" and player.senses.taste:
		player.senses.rinsed = Senses.RINSED
	player.needs.consume(kind, player.portion * (1.0 if kind == "water" else player.senses.portion()))
	if phase == Phase.PLAYING and not at_home():
		friend.wits.trace("food", player.global_position, kind)  # crumbs
	if captivity != null:
		captivity.owning.swallowed(kind)
	var sick := player.needs.risk(kind, randf())
	if sick or Mind.VILE.has(kind):
		player.voice.cry("awful")
	elif kind == "water":
		player.voice.cry("refreshed" if dry and player.needs.level.water > 60.0 else "drink", 0.0, 4.0)
	else:
		player.voice.cry("tasty" if kind.begins_with("real_") or kind in ["cheese", "grape", "candy", "sugar"] else "bite", 0.0, 6.0)
	if Mind.VILE.has(kind):
		player.mind.hurt(Mind.VILE[kind])
		hint("Grit and sweat. Your stomach turns." if sick else {"leftover": "Soft. Warm. Already chewed.", "solecrumb": "It tastes of her foot.",
			"saliva": "Thick and warm. It goes down slowly.", "foul_apple": "Real! And so is the dirt on it.", "foul_cheese": "Real! And it was under her foot first.",
			"foul_cake": "Real! With hair in it. Hers.", "foul_egg": "Real! It crunches. It shouldn't.", "sweat": "Salt. Her salt. You drink it anyway.", "grime": "You try not to think about where she walked."}[kind], 4.0)
		return
	if sick:
		hint("That was rotten. Your stomach turns.", 4.0)
		return
	if player.senses.taste:
		hint("For a few minutes you taste nothing at all." if kind == "water" else "It tastes of her feet." if player.senses.rinsed <= 0.0 else "Almost like food.", 3.0)
		return
	hint({"water": "Cold. Tastes like floor.", "cheese": "Oh, that is good.", "stale": "Stale. You got lucky.", "grape": "Sweet and wet.", "tiny": "Hardly a taste.",
		"real_apple": "It is real!", "real_cheese": "It is real!", "real_cake": "It is real!", "real_egg": "It is real!"}.get(kind, "Crunchy."), 2.0)


## A wound marks where you have been.
func _leave_blood(dt: float) -> void:
	_drop_in -= dt
	if _drop_in > 0.0:
		return
	_drop_in = 4.0
	if player.health.bleed.max() > BodyHealth.Bleed.NONE and player.is_on_floor() and not at_home():
		friend.wits.trace("blood", player.global_position)


func at_home() -> bool:
	return Kitchen.in_hole(player.global_position, -1.0)


## On the bed in the back of the van, and it stands still.
func in_van() -> bool:
	return captivity == null and player.driving != null and player.driving.place == "bed" and not player.driving.held and player.driving.speed() < 0.5


func can_sleep() -> bool:
	return not (captivity == null and nest.under_siege()) and (at_home() or captivity != null or in_van()) and (player.needs.level.energy < 60.0 or clock > Needs.DAY * 0.6)


## Time for one of her habits.
func _due(what: String, dt: float) -> bool:
	return friend.life.due(what, clock / Needs.DAY, dt / Needs.DAY, friend)


func _reaches(share: float, dt: float) -> bool:
	return clock < share * Needs.DAY and clock + dt >= share * Needs.DAY


## Her feet, and what she took off at the door. A hand over the mouth and nose halves it.
func _smell(dt: float) -> void:
	var mind := player.mind
	var was_broken := mind.broken
	var strongest := friend.foot_smell(player.head())
	player.smell_from = friend.nearest_foot(player.head())
	if captivity != null:
		strongest = 0.0
	else:
		strongest = maxf(strongest, accidents.smell(player.head()))
	var things: Dictionary = captivity.smell(player.head()) if captivity != null else kitchen.smell_at(player.head())
	if captivity == null:
		var home := nest.smell(player.head())
		if home.strength > things.strength:
			things = home
	if things.strength > strongest:
		strongest = things.strength
		player.smell_from = things.from
	strongest *= kitchen.living.snacks.clears(player.head())
	player.marks.tick(dt)
	if player.marks.reek() > strongest:
		strongest = player.marks.reek()
		player.smell_from = Vector3.INF  # it comes along
	player.senses.tick(player, dt)
	if player.senses.mask > 0.0 and Senses.SOCK > strongest:
		strongest = Senses.SOCK
		player.smell_from = Vector3.INF
	sfx.dull(player.senses.ear)
	mind.tick(dt, strongest * (0.5 if player.mouth_covered else 1.0), player.marks.grief(), player.rest.shelter(), player.senses.mending())
	var health := 0.0
	for hp in player.health.hp:
		health += hp
	mind.pain(_health_before - health if _health_before >= 0.0 else 0.0)
	_health_before = health
	_live_with_scars(dt)
	player.health.stamina_modifiers["smell"] = mind.strength()
	player.health.stamina = minf(player.health.stamina, player.health.max_stamina())
	if mind.broken and not was_broken:
		hint("You can't make yourself leave the smell.", 5.0)


## Wet floors, hot metal and the vacuum cleaner.
func _hazards(dt: float) -> void:
	kitchen.dry(dt)
	if player.held:
		den.leave()
		# In her sock, far from everything that lies about.
		InHand.swing_doors(self, dt)
		kitchen.hall.front.watch(friend)
		player.push = Vector3.ZERO
		return
	player.slick = kitchen.slick_at(player.global_position)
	player.in_water = kitchen.in_water(player.global_position)
	accidents.tick(dt)
	gallery.tick(dt, friend)
	kitchen.phone.tick(dt, player, friend, _plans)
	den.tick(dt)
	nest.tick(dt)
	heists.tick(dt)
	cars.tick(dt)
	var wind := accidents.wind(player.global_position)
	if wind != Vector3.ZERO:
		for i in _items:
			if is_instance_valid(i) and i.holder == null:
				i.apply_central_force(accidents.wind(i.global_position) * i.mass * 2.0)
	kitchen.bedroom.tick(dt, player, friend, _items, sfx)
	kitchen.hall.tick(dt, player, _items, sfx)
	for shoe in kitchen.shoes:
		shoe.tick(player, self)
	kitchen.living.tick(dt, player, friend, _items, sfx)
	kitchen.living.snacks.tick(dt, clock / Needs.DAY, player, sfx)
	kitchen.sink.tick(dt, player, sfx)
	kitchen.paper.tick(dt, player, sfx)
	handling.tick(dt, player, _items, kitchen, sfx)
	player.lit = handling.bright()
	player.push = nest.scene.blows + friend.suction(player.global_position) + wind \
		+ kitchen.wind(player.global_position) * (0.3 if player.prone else 1.0)
	if friend.state == Friend.State.VACUUM and player.push != Vector3.ZERO:
		var gap := (friend.nozzle_mouth() - player.global_position) * Vector3(1, 0, 1)
		if gap.length() < 1.3 * Kitchen.K and not kitchen.is_covered(player.global_position):
			player.health.damage(BodyHealth.Part.THORAX, 999.0, "the vacuum cleaner")
			return
		for i in _items:
			if is_instance_valid(i) and i.holder == null:
				i.apply_central_force(friend.suction(i.global_position) * i.mass * 4.0)
	if friend.enabled:
		kitchen.door.watch(friend)
		kitchen.bedroom.door.watch(friend)
		kitchen.hall.door.watch(friend)
		kitchen.hall.front.watch(friend)
		kitchen.living.door.watch(friend)
	kitchen.door.swing(dt, player, sfx)
	_sticky_and_sharp(dt)
	for h in player.hands:
		if h.climbing != null:
			_burn(BodyHealth.Part.L_ARM + h.index, kitchen.heat_at(h.global_position), dt)
	if player.is_on_floor():
		for leg: int in BodyHealth.LEGS:
			_burn(leg, kitchen.heat_at(player.global_position), dt)


## The clothes go into the washing machine, with everything between them.
func _on_laundry() -> void:
	kitchen.laundry.visible = false
	for i in _items:
		if is_instance_valid(i) and i.holder == null and Bathroom.in_basket(i.global_position):
			i.queue_free()
	if Bathroom.in_basket(player.global_position):
		player.health.die_of("the washing machine")


## What her phone says about the rest of the day.
func _plans() -> String:
	var out := []
	for meal: float in friend.life.meals():
		out.append([meal, "eat"])
	out.append([friend.life.at("bed"), "bed"])
	if day % 2 == 0:
		out.append([friend.life.at("vacuum"), "vacuum"])
	for show: float in friend.life.shows():
		out.append([show, "watch TV"])
	out.append([friend.life.at("post"), "post"])
	out.append([friend.life.at("errand"), "go out"])
	if day % LAUNDRY_DAYS == 0:
		out.append([friend.life.at("wash"), "laundry"])
	out.sort()
	var lines := ["TODAY"]
	for plan: Array in out:
		var minutes := ceili((plan[0] * Needs.DAY - clock) / 60.0)
		if minutes > 0:
			lines.append("%s in %d min" % [plan[1], minutes])
	return "\n".join(lines)


## Gum, nail clippings, and hairs that catch on a pin.
func _sticky_and_sharp(dt: float) -> void:
	_cut_wait -= dt
	if player.is_on_floor():
		var gum := kitchen.gum_at(player.global_position)
		if gum.is_empty() and not player.glued and not kitchen.bedroom.traps.on_glue(player.global_position) \
				and kitchen.living.lounge.held < 0:
			player.in_gum = false
			player.stuck = 0.0
		elif not gum.is_empty():
			if player.stuck <= 0.0 and not player.in_gum:
				player.in_gum = true
				player.stuck = 1.0
				hint("Stuck in gum! Yank your arms to tear loose.", 4.0)
			elif player.stuck <= 0.0:
				player.in_gum = false
				kitchen.take_gum(gum)
				_add_item("gum", player.global_position + player.facing() * 0.6 + Vector3(0, 0.3, 0))
	for i in _items:
		if not is_instance_valid(i) or i.kind != "hair" and i.kind != "nail" or i.is_queued_for_deletion() or i.holder != null:
			continue
		if i.kind == "hair":
			var hook := kitchen.hook_at(i.global_position)
			if hook >= 0:
				kitchen.hang_hair(hook)
				friend.wits.trace("hair", i.global_position)
				i.queue_free()
				sfx.play("pop", i.global_position, -4.0, 0.8)
				hint("The hair caught. Climb!")
		elif i.kind == "nail" and _cut_wait <= 0.0 and player.velocity.length() > 0.5 \
				and i.global_position.distance_to(player.global_position) < 0.45:
			_cut_wait = 3.0
			var leg: int = BodyHealth.LEGS[randi() % 2]
			player.health.damage(leg, 8.0, "a toenail")
			player.health._set_bleed(leg, maxi(player.health.bleed[leg], BodyHealth.Bleed.LIGHT), false)
			hint("Ow! A nail clipping cut your foot.")


func _burn(part: int, heat: float, dt: float) -> void:
	if heat <= 0.0:
		return
	if _hint_time <= 0.0:
		hint("HOT!", 1.0)
	player.hands[part % 2].buzz(0.6, 0.05)
	player.health.damage(part, 14.0 * heat * dt, "burns")


func _live_with_scars(dt: float) -> void:
	var scars := player.mind.scars
	for h in player.hands:
		h.tremble(Mind.Scar.SHAKING in scars)
	_be_drawn(dt)
	if Mind.Scar.STEPS not in scars:
		return
	_phantom -= dt
	if _phantom > 0.0:
		return
	# A few steps behind you, coming closer. Nobody is there.
	var from := player.head() - player.facing() * (9.0 - 2.0 * _phantom_steps) * Kitchen.K
	sfx.step(from, false, false, -6.0 + 2.0 * _phantom_steps)
	_phantom_steps += 1
	_phantom = 0.9
	if _phantom_steps >= 4:
		_phantom_steps = 0
		_phantom = randf_range(40.0, 120.0)


## The fifth scar: whoever stands still near her smell finds that their feet have taken a step
## towards it. One, and then a while nothing. Any push of the stick is stronger.
func _be_drawn(dt: float) -> void:
	const AFTER := 3.0  # seconds
	const STEP := 0.55  # seconds, for about half a metre
	player.drawn = Vector3.ZERO
	var to := (player.smell_from - player.global_position) * Vector3(1, 0, 1) if player.smell_from != Vector3.INF else Vector3.ZERO
	if Mind.Scar.DRAWN not in player.mind.scars or player.mind.smell < 0.12 or to.length() < 1.2 or not player.active or player.is_pinned \
			or player.held or player.rest.on or player.driving != null or not player.is_on_floor() or player.climbing() or player.raw_stick().length() > 0.2:
		_stood = 0.0
		return
	_stood += dt
	if _stood > AFTER:
		player.drawn = to.normalized() * 0.9 * sin(PI * (_stood - AFTER) / STEP)
	if _stood > AFTER + STEP:
		_stood = 0.0
		player.drawn = Vector3.ZERO


## You pass out in her hands: there was no air left in whatever she did to you. It counts like
## any other blackout. `inside` is the thing of hers you were in.
func faint(inside: String) -> void:
	_lost_in = inside
	_begin_ending("mind gave out")
	_ending = 2.0  # your sight has been going for a while


func _check_sleep() -> void:
	if player.mind.passing_out() and not player.is_pinned:
		player.active = false
		_lost_in = kitchen.smells.at(player.head()).inside
		player.collapse()
		_begin_ending("mind gave out")
		return
	if player.needs.level.energy <= 0.0 and not player.is_pinned:
		# Too tired to go on: asleep on the spot.
		player.active = false
		player.collapse()
		_begin_ending("passed out")
		return
	if (at_home() or captivity != null or in_van()) and player.still_time > 3.0:
		if can_sleep():
			_begin_ending("slept")
			player.active = false
		elif _hint_time <= 0.0 and player.still_time < 4.0:
			hint("You can't sleep while she waits outside" if captivity == null and nest.under_siege() else "Not tired enough to sleep yet")


## Sleeping in the open is asking for it.
func _found_asleep() -> bool:
	if captivity == null and at_home() and nest.under_siege():
		return true  # she was waiting for that
	if captivity != null or at_home() or in_van() or friend.mode == Friend.Mode.CLUELESS:
		return false
	return randf() < (0.15 if kitchen.is_covered(player.global_position) else 0.6)


func _wake_up() -> void:
	if captivity == null:
		den.slept(maxf(0.0, Needs.DAY - clock))
	var slept_at_home := captivity == null and at_home() and _ending_kind == "slept"
	var van: Car = player.driving if in_van() else null
	var night := van_trick.night(van) if van != null else ""
	day += 1
	friend.past.day = day
	player.senses.pass_time(maxf(0.0, 1.0 - clock / Needs.DAY))
	player.harm.rest()
	clock = 0.0
	player.needs.sleep()
	player.mind.sleep()
	player.health.sleep()
	if slept_at_home:
		den.decor.slept()
	player.marks.sleep()
	player.goo.clean()
	player.still_time = 0.0
	player.limp = false
	player.stuck = 0.0
	player.fx.clear()  # whatever held you in the evening is over
	kitchen.dry(Needs.DAY)
	gallery.next_day()
	_keep_record()
	player.active = true
	_lay_out_food()
	heists.morning()
	_set_daylight()
	if captivity != null:
		friend.pass_night()
		captivity.wake()
		phase = Phase.KEPT
		hint("DAY %d. Still hers." % day, 4.0)
		return
	var knows := friend.knows
	friend.reset(friend.mode)
	friend.wits.sleep()
	friend.night()
	friend.pass_night()
	friend.knows = knows
	friend.alertness = 1.0 + 0.12 * (day - 1)
	phase = Phase.PLAYING
	hint("DAY %d" % day, 4.0)
	if slept_at_home:
		nest.slept()
	if night == "found":
		_hint_time = 0.0
		van_trick.wake(van)
		return  # nothing is saved with her outside
	if night == "away":
		van_trick.tidy(van)
		hint("You wake up, and the van is somewhere else.\nShe has tidied it away, with you in it.", 6.0)
	_save_run()


## Sleeping saves. Dying or being kept erases the save.
func _save_run() -> void:
	if testing:
		return
	Enthralled.erase()  # there is only ever one run of yours
	run_now().save(SAVE)


## All there is to know about this run.
func run_now() -> ConfigFile:
	var f := ConfigFile.new()
	f.set_value("run", "day", day)
	f.set_value("run", "mode", friend.mode)
	f.set_value("run", "size_cm", Kitchen.size_cm)
	f.set_value("run", "knows", friend.knows)
	f.set_value("run", "dirt", friend.dirt)
	f.set_value("run", "traits", friend.traits)
	f.set_value("run", "habits", friend.wits.to_dict())
	f.set_value("run", "past", friend.past.to_dict())
	f.set_value("run", "mind_of_hers", friend.mind_to_dict())
	Talk.keep()
	f.set_value("run", "hairs", kitchen.hung())
	f.set_value("run", "code", kitchen.phone.code)
	f.set_value("run", "carry", player.carry.to_dict())
	f.set_value("run", "things", _lying_about())
	f.set_value("run", "needs", player.needs.level)
	f.set_value("run", "mind", player.mind.to_dict())
	f.set_value("run", "health", player.health.to_dict())
	f.set_value("run", "marks", player.marks.to_dict())
	f.set_value("run", "senses", player.senses.to_dict())
	f.set_value("run", "gadgets", player.gadgets.to_dict())
	f.set_value("run", "den", den.to_dict())
	f.set_value("run", "nest", nest.to_dict())
	f.set_value("run", "heists", heists.to_dict())
	f.set_value("run", "cars", cars.to_dict())
	f.set_value("run", "in_van", in_van())
	f.set_value("run", "drawings", gallery.to_dict())
	var house := kitchen.dollhouse
	f.set_value("run", "dollhouse", {"console": house.console, "gamepad": house.gamepad, "computer": house.computer, "workshop": house.workshop.to_dict()})
	return f


## What stays when a new day comes: tools anywhere, and everything in the mouse hole.
func _lying_about() -> Array:
	var out := []
	for i in _items:
		if is_instance_valid(i) and not i.is_queued_for_deletion() and _stays(i):
			out.append([i.kind, i.global_position, i.bites, i.look, i.uses, i.global_rotation])
	return out


func _stays(i: Item) -> bool:
	return not i.stowed and (not i.is_food() or i.holder != null or Kitchen.in_hole(i.global_position, 0.0))


func _erase_run() -> void:
	if not testing and FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## Continue from the last morning, in the mouse hole.
func resume() -> void:
	var f := ConfigFile.new()
	if f.load(SAVE) != OK:
		if Enthralled.saved():
			start(Friend.Mode.HUNTER)
			_enthralled = Enthralled.new(self, "", "saved")
			_enthralled.go_on()
			_begin_ending("enthralled")
		return
	restore(f)


func restore(f: ConfigFile) -> void:
	# Runs from when you could choose your size: every place in the house was elsewhere then.
	var moved: bool = f.get_value("run", "size_cm", Kitchen.size_cm) != Kitchen.size_cm
	start(f.get_value("run", "mode", Friend.Mode.HUNTER))
	day = f.get_value("run", "day", 1)
	friend.knows = f.get_value("run", "knows", false)
	friend.dirt = f.get_value("run", "dirt", 0.0)
	friend.alertness = 1.0 + 0.12 * (day - 1)
	player.mind.from_dict(f.get_value("run", "mind", {}))
	player.needs.level.merge(f.get_value("run", "needs", {}), true)
	player.health.from_dict(f.get_value("run", "health", player.health.to_dict()))
	player.marks.from_dict(f.get_value("run", "marks", {}))
	player.senses.from_dict(f.get_value("run", "senses", {}))
	player.gadgets.from_dict(f.get_value("run", "gadgets", {}))
	var house: Dictionary = f.get_value("run", "dollhouse", {})
	kitchen.dollhouse.console = house.get("console", Console.HIDDEN)
	kitchen.dollhouse.gamepad = house.get("gamepad", Console.HIDDEN)
	kitchen.dollhouse.computer = house.get("computer", Console.HIDDEN)
	kitchen.dollhouse.workshop.from_dict(house.get("workshop", {}))
	friend.traits = f.get_value("run", "traits", friend.traits)
	friend.wits.from_dict(f.get_value("run", "habits", {}))
	friend.past.from_dict(f.get_value("run", "past", {}))
	friend.mind_from_dict(f.get_value("run", "mind_of_hers", {}))
	friend.past.day = day
	kitchen.phone.reset(f.get_value("run", "code", kitchen.phone.code))
	for i: int in f.get_value("run", "hairs", []):
		kitchen.hang_hair(i)
	if f.has_section_key("run", "things"):
		for i in _items:
			if is_instance_valid(i) and not i.is_queued_for_deletion() and _stays(i):
				i.queue_free()
		for thing: Array in f.get_value("run", "things"):
			if not Item.KINDS.has(thing[0]):
				continue  # no longer in the game
			var item := _add_item(thing[0], Kitchen.HOME + Vector3.UP * 0.3 if moved else thing[1], thing[3] if thing.size() > 3 else -1)
			while item.bites > thing[2]:
				item.bite()
			if thing.size() > 4:
				item.uses = thing[4]
			if thing.size() > 5:
				item.rotation = thing[5]
			den.decor.restored(item)
	heists.from_dict(f.get_value("run", "heists", {}))
	gallery.from_dict(f.get_value("run", "drawings", {}))
	den.from_dict(f.get_value("run", "den", {}))
	nest.from_dict(f.get_value("run", "nest", {}))
	if f.has_section_key("run", "cars"):  # saves from before there were any
		cars.from_dict(f.get_value("run", "cars"))
		if f.get_value("run", "in_van", false) and not cars.one("van").gone:
			cars.one("van").enter.call_deferred("bed")
	var carried: Dictionary = f.get_value("run", "carry", {"bag": false, "kinds": []})
	if carried.bag:
		player.carry.give_bag()
	var looks: Array = carried.get("looks", [])
	for i in carried.kinds.size():
		if carried.kinds[i] != "":
			var item := _add_item(carried.kinds[i], player.head(), looks[i] if i < looks.size() else -1)
			item.uses = carried.uses[i] if carried.has("uses") else item.uses
			player.carry.put(item, player.carry.slots[i])
	hint("DAY %d" % day, 4.0)


## Warm by day, dim and blue once evening comes.
func _set_daylight() -> void:
	var t := clampf((clock / Needs.DAY - 0.6) / 0.4, 0.0, 1.0)
	if t == _evening or absf(t - _evening) < 0.001 and t > 0.0 and t < 1.0:
		return
	_evening = t
	_light.light_energy = lerpf(0.62, 0.16, t)
	_light.light_color = Color("fff0d8").lerp(Color("9fb4ff"), t)
	_env.ambient_light_energy = lerpf(0.4, 0.24, t)
	_env.fog_light_color = Color("ffe3c4").lerp(Color("3a3560"), t)
	kitchen.set_sun(1.0 - t)
	if HouseLight.on:
		_env.fog_light_color = kitchen.light.fog
		# Seen through the gaps around a door, when the room behind it is not drawn.
		_env.background_color = kitchen.light.fog.darkened(0.5)
	HouseLight.set_old(_light, _env)


func _on_step(pos: Vector3, weight: float) -> void:
	if phase in [Phase.PLAYING, Phase.KEPT] and not player.health.dead:
		# First what it does to your calm: deep in it you only feel what wakes you.
		var d := pos.distance_to(player.global_position)
		player.rest.shaken(weight * clampf(1.0 - d / (44.0 * Kitchen.K), 0.0, 1.0))
		tremor.step(player, pos, weight)
	# Now and then a scrap comes off her sole.
	if weight >= 0.5 and randf() < 0.004 * friend.dirt:
		_add_item("grime", pos + Vector3(0, 0.3, 0))
	# Loose things hop when she walks past.
	for i in _items:
		if is_instance_valid(i) and i.holder == null and i.global_position.y < 2.0:
			var near := clampf(1.0 - pos.distance_to(i.global_position) / (12.0 * Kitchen.K), 0.0, 1.0)
			if near > 0.0 and not kitchen.is_covered(i.global_position):
				i.apply_central_impulse(Vector3(0, 2.4 * near * weight * i.mass, 0))


func _on_pinned() -> void:
	var tip := "PINNED! Push her toes away with your hands"
	if friend.hostile:
		tip += "\nor lie completely still"
	hint(tip, 5.0)


func _on_died(_cause: String) -> void:
	player.active = false
	if _false_end == null and FalseEnd.happens(self):
		_false_end = FalseEnd.new(self)
	player.collapse()
	_begin_ending("died")


## You can't get up, and she stands over you. She doesn't keep what is broken.
func _on_found_helpless() -> void:
	if phase == Phase.PLAYING and not player.health.dead:
		_be_taken(false, Finish.pick(self))


func _on_captured() -> void:
	if player.health.dead:
		return  # you bled out in her fingers
	_be_taken(false)


## In her sock, with a knot in it. That is where she keeps you now.
func tied_in_sock() -> void:
	den.leave()
	nest.leave()
	heists.tow.clear()
	accidents.release()
	_end_captivity()
	_erase_run()
	_hint_time = 0.0
	sfx.set_loop(sfx.hum, false)
	captivity = Captivity.new(self)
	add_child(captivity)
	phase = Phase.KEPT
	captivity.tied()


## In her hand, and on the way to the dollhouse. `woke`: you passed out where she could find you.
func _be_taken(woke: bool, end := "") -> void:
	_drop_false_end()
	kitchen.paper.let_go(player)
	den.leave()
	nest.taken()
	heists.tow.clear()
	accidents.release()
	_end_captivity()
	_erase_run()
	_hint_time = 0.0
	sfx.set_loop(sfx.hum, false)
	captivity = Captivity.new(self)
	add_child(captivity)
	phase = Phase.KEPT
	player.floored = 0.0
	if end != "":
		captivity.finish_off(end)
	else:
		captivity.begin(woke)


## Out of the van and into her mouth, or into the toilet. See VanTrick.
func poured_out(how: String) -> void:
	kitchen.paper.let_go(player)
	den.leave()
	nest.taken()
	heists.tow.clear()
	accidents.release()
	friend._caught_so_far()
	friend._end_trick()
	_end_captivity()
	_erase_run()
	_hint_time = 0.0
	sfx.set_loop(sfx.hum, false)
	captivity = Captivity.new(self)
	add_child(captivity)
	phase = Phase.KEPT
	player.floored = 0.0
	captivity.poured_out(how)


func _begin_ending(kind: String) -> void:
	phase = Phase.ENDING
	kitchen.paper.let_go(player)
	den.leave()
	heists.tow.clear()
	accidents.release()
	_ending = 0.0
	_ending_kind = kind
	if kind == "enthralled" or kind == "died" and _false_end == null:
		_erase_run()
	_hint_time = 0.0
	if kind != "died":
		sfx.set_loop(sfx.hum, false)
	else:
		if player.health.hp[BodyHealth.Part.HEAD] <= 0.0:
			sfx.play("skull", player.head(), 3.0)
		elif player.health.hp[BodyHealth.Part.THORAX] <= 0.0:
			sfx.snap(player.head())
		for h in player.hands:
			h.buzz(1.0, 1.2)


func _run_ending(dt: float) -> void:
	_ending += dt
	var fx := player.fx
	match _ending_kind:
		"died":
			if player.health.instant:
				_run_instant_death()
			else:
				_run_slow_death()
		"slept":
			fx.blackout = clampf(_ending / 1.5, 0.0, 1.0)
			if _ending > 3.0:
				_wake_up()
		"passed out":
			fx.set_layer("nodding", clampf(_ending / 3.0, 0.0, 1.0) * 0.9)
			fx.blackout = clampf((_ending - 2.0) / 1.5, 0.0, 1.0)
			if _ending > 5.0:
				fx.set_layer("nodding", 0.0)
				if _found_asleep():
					_be_taken(true)
				else:
					_wake_up()
					if captivity != null and captivity.place == "attic":
						captivity.found_out()
		"mind gave out":
			var last := player.mind.blackouts + 1 >= Mind.LAST_BLACKOUT
			var whole := player.mind.blackouts + 2 == Mind.LAST_BLACKOUT
			fx.set_layer("smell", clampf(_ending / 3.0, 0.0, 1.0) * 0.9 * float(_ending < 3.5), Color(0.36, 0.38, 0.08))
			fx.blackout = clampf((_ending - 2.0) / 1.5, 0.0, 1.0)
			if not last and _ending > 3.5:
				if _glimpse == null:
					_glimpse = Glimpse.new(self, whole)
					_glimpse.begin()
				fx.blackout = _glimpse.run(_ending, dt)
			if _ending > (5.0 if last else Glimpse.lasts(whole)):
				fx.set_layer("smell", 0.0)
				if _glimpse != null:
					_glimpse.end()
					_glimpse = null
				_come_to()
		"enthralled":
			if _enthralled.run(dt, _confirm_pressed()):
				Enthralled.erase()
				day = _enthralled.day
				_end_enthralled()
				_show_recap("your own mind: you never left her")


## After a blackout of your mind. After the last one you only wake because she has you.
func _come_to() -> void:
	if player.mind.black_out():
		if Enthralled.fate == "execution" or Enthralled.fate == "" and randf() >= Enthralled.INSOLE:
			_be_taken(true, Executions.HARD.pick_random())
			return
		_end_captivity()
		_enthralled = Enthralled.new(self, _lost_in)
		_begin_ending("enthralled")
	elif _found_asleep():
		_be_taken(true)
	elif captivity != null and captivity.place == "attic":
		# It went quiet up there. No night goes by: the roof comes off.
		phase = Phase.KEPT
		captivity.found_out()
		hint(Mind.SCAR_TEXT[player.mind.scars.back()], 7.0)
	else:
		_wake_up()
		hint(Mind.SCAR_TEXT[player.mind.scars.back()], 7.0)


func _end_enthralled() -> void:
	friend.body.toe_grip[1] = 0.0
	if _enthralled == null:
		return
	_enthralled.stop()
	_enthralled = null
	player.voice.mute = false
	friend.reset(friend.mode)
	player.reset(Kitchen.HOME, START_YAW)


## A full stomp: the light goes out before you know it.
func _run_instant_death() -> void:
	player.fx.blackout = 1.0
	sfx.muffle(1.0)
	sfx.set_loop(sfx.heart, false)
	sfx.set_loop(sfx.breath, false)
	if _ending > 2.5:
		_show_recap(player.health.cause)


## Everything else: the body stops answering, but you see and hear the end.
func _run_slow_death() -> void:
	const AWARE := 7.0
	var t := clampf(_ending / AWARE, 0.0, 1.0)
	var fx := player.fx
	fx.blackout = maxf(clampf(1.0 - _ending * 4.0, 0.0, 1.0) if player.limp and _ending < 0.25 else 0.0,
		clampf((_ending - AWARE + 1.2) / 1.2, 0.0, 1.0))
	fx.set_layer("dying", lerpf(0.25, 0.95, t * t), Color(0.35, 0.0, 0.02).lerp(Color.BLACK, t))
	sfx.muffle(lerpf(0.15, 1.0, t))
	sfx.set_loop(sfx.heart, t < 0.85, lerpf(5.0, -8.0, t), lerpf(1.1, 0.35, t))
	player.voice.breathe(t < 0.7, "dying", lerpf(0.0, -14.0, t), lerpf(1.2, 0.6, t))
	if _ending > AWARE + 1.5:
		_show_recap(player.health.cause)


func _be_kept(dt: float) -> void:
	survived += dt
	player.health.tick(dt)
	player.needs.tick(dt)
	player.health.stamina_modifiers["needs"] = player.needs.strength()
	_smell(dt)
	if player.health.dead:
		return
	if player.needs.dying():
		player.health.die_of(player.needs.failing_from)
		return
	captivity.tick(dt)
	if player.health.dead:
		return
	if captivity.free:
		_get_away()
		return
	clock += dt
	Dial.now = clock / Needs.DAY
	_set_daylight()
	if captivity.act == "":
		_check_sleep()


## Out, but she knows you now, and she will notice.
func _get_away() -> void:
	var place := captivity.place
	var let_slip := captivity.let_slip
	# Between the house and the edge of what it stands on.
	var edge := Kitchen.house_edge()
	var outside := Kitchen.DOLLHOUSE + Vector3(0, 0.05, 3.2)
	outside.z = minf(outside.z, edge - 0.5)
	_end_captivity()
	var dirt := friend.dirt
	friend.reset(friend.mode)
	friend.hostile = true
	friend.knows = true
	friend.past.note("escaped")
	friend.moods.escaped(place)
	friend.dirt = dirt
	friend.alertness = 1.0 + 0.12 * day
	if place in ["dollhouse", "jar", "attic"]:
		player.put(outside, PI)
	else:
		var line := kitchen.smells.line(place)
		player.put(line[0] * Vector3(1, 0, 1) + (line[0] - line[1]).normalized() * Vector3(1, 0, 1) * 2.2 + Vector3(0, 0.05, 0), atan2(line[1].x - line[0].x, line[1].z - line[0].z))
	phase = Phase.PLAYING
	if Kitchen.house_at == "kitchen" and place in ["dollhouse", "jar", "attic"]:
		hint("OUT. Before she notices, run.\nOn your right a kitchen roll hangs down to the floor. Slide.", 7.0)
	else:
		hint("OUT. Before she notices, run.", 5.0)
	if let_slip:
		friend.comes_after(player.global_position, window_pose().at)


func _end_captivity() -> void:
	if captivity != null:
		var over := captivity
		captivity = null
		# It lets go of you now, not when the next one has you already.
		over.get_parent().remove_child(over)
		over.queue_free()
	kitchen.push_aside(false)
	kitchen.spare_jar.away(false)
	friend.body.lounge = 0.0


## Her face fills the window.
func wake_in_dollhouse() -> void:
	player.put(Kitchen.DOLLHOUSE + Vector3(0, 0.05, -0.8), PI)
	stage_at_window()


func stage_at_window() -> void:
	var pose := window_pose()
	friend.stage(pose.at, pose.look, pose.crouch)


## Where she stands and how far she bends for that. Working it out moves her, so it is done
## once, before a run begins.
func window_pose() -> Dictionary:
	if _window.has(Kitchen.house_at):
		return _window[Kitchen.house_at]
	# One eye is as big as the window.
	var aside := 1.12 * Kitchen.K  # half the distance between her eyes
	var house := Kitchen.house_stands(Kitchen.house_at)
	var crouch := 0.55 - (1.65 / Kitchen.K - 0.58) / 26.0 + (18.0 - house.y / Kitchen.K) / 26.0
	var at := Vector3(house.x + aside, 0, house.z + 3.55 + 8.32 * Kitchen.K)
	var look := house + Vector3(aside, 1.6, 0)
	friend.stage(at, look, crouch)
	if friend.body.rig != null or Kitchen.house_at != "kitchen":
		# A model has its eyes elsewhere, and lower down she bends differently: bend her until they are level with the window.
		var eye := house + Vector3(aside, 1.95, 12.3)
		for i in 14:
			if friend.body.rig != null:
				friend.body.settle()
			else:
				friend.body.pose(1.0, false)
			var off := eye - friend.body.eye()
			crouch = clampf(crouch - off.y / (30.0 * Kitchen.K), 0.3, 1.0)
			at.z += off.z
			friend.stage(at, look, crouch)
	_window[Kitchen.house_at] = {at = at, look = look, crouch = crouch}
	return _window[Kitchen.house_at]


## Each size has its own record.
func _record_key() -> String:
	return "days_%s" % str(Kitchen.size_cm).replace(".", "_")


## Every morning, so that leaving a run doesn't lose it.
func _drop_false_end() -> void:
	if _false_end != null:
		_false_end.queue_free()
		_false_end = null


func _keep_record() -> void:
	if testing or day <= best:
		return
	best = day
	var record := ConfigFile.new()
	record.load(RECORD)
	record.set_value("best", _record_key(), best)
	record.save(RECORD)


func _quieten() -> void:
	tremor.stop()
	friend.enabled = false
	player.fx.clear()
	player.goo.clean()
	player.voice.hush()
	friend.voice.quiet()
	for loop: Node in [sfx.hum, sfx.heart, sfx.breath]:
		sfx.set_loop(loop, false)
	sfx.muffle(0.0)


## The end of a run, whatever ended it.
func _show_recap(cause: String) -> void:
	phase = Phase.CARD
	_card_read = false
	_quieten()
	player.fx.blackout = 1.0
	if _false_end == null:
		_keep_record()
	var aware := friend.mode != Friend.Mode.CLUELESS and (friend.knows or captivity != null)
	recap.show_run(day, maxi(day, best) if _false_end != null else best, clock / Needs.DAY, cause, aware or _ending_kind == "enthralled",
		friend.body.who.title, "R" if player.flat else "A")
	recap.hang(player.camera.global_transform, player.facing())
	friend.voice.tell(recap.comment, "", true)


# --- Building -------------------------------------------------------------

func _build_light() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("ffe9d2")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("c9b8e8")
	_env.ambient_light_energy = 0.4
	# A light haze makes the far side of the room look as far as it feels.
	_env.fog_enabled = true
	_env.fog_light_color = Color("ffe3c4")
	_env.fog_density = 0.0014 / Kitchen.K
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_light.rotation_degrees = Vector3(-55, 35, 0)
	_light.light_color = Color("fff0d8")
	_light.light_energy = 0.62
	add_child(_light)


func _build_menu() -> void:
	add_child(_menu)
	for i in MODES.size():
		var b := Node3D.new()
		b.position = Kitchen.HOME + Vector3(0.62, 1.2, -0.42 + 0.42 * i)
		b.rotation.y = START_YAW
		b.add_child(Toon.box(Vector3(0.34, 0.24, 0.03), Toon.mat(MODES[i].color, 0.008)))
		b.add_child(_label(MODES[i].name, 0.0011, Vector3(0, 0.06, 0.02)))
		b.add_child(_label(MODES[i].note, 0.0007, Vector3(0, -0.04, 0.02)))
		_menu.add_child(b)
		_buttons.append(b)
	_friend_button = _setting_card(0.88, Color("ffb35c"), friend.body.who.title.to_upper().left(16), "change\nhow she looks", 5)
	var worn := Character.wearing()
	_outfit_button = _setting_card(1.2, Color("c58bff"), worn.title.to_upper().left(16) if worn != null else "", "change\nyour outfit", 6)
	_options_button = _setting_card(0.88, Color("6fd0c0"), "OPTIONS", "height, shadows,\nvibration", 7)
	_options_button.position.z = Kitchen.HOME.z + 0.84
	_outfit_button.visible = Character.outfits().size() > 1
	var help := "Touch a card to choose how she behaves"
	if player.flat:
		help = "Press 1, 2 or 3 to choose how she behaves"
	var title := _label("SHRUNK\nVersion %s\n%s" % [version(), help], 0.0011, Kitchen.HOME + Vector3(0.8, 1.55, 0))
	title.rotation.y = START_YAW
	_menu.add_child(title)
	var keys := "Left stick: move   Click it once, or hold the trigger: sprint\nRight stick: turn, look up and down   Click it: look straight again\nA: jump   B: lie down or stand   Hold B: crouch\nGrips: climb and grab, let go to throw\nEat and drink: hold it to your mouth\nOut of breath: empty hand over your mouth keeps you quiet\nFirst aid: wrap, rub or hold it on the wound\nBelt: let go of small things at your hips\nBag: hold a tissue and a thread together\nTrigger: grappling hook and suction gloves\nMenu or Y: pause, and options here"
	if player.flat:
		keys = "WASD: move   Shift: sprint   C: lie down   Ctrl: crouch   Space: jump\nMouse buttons: left and right hand\nHold a grip on a towel, then Space: pull up\nE: eat or drink what you hold   Q: cover your mouth\nE: also first aid, or a bag from tissue and thread\nF: grappling hook and suction gloves\nEsc: pause"
	var controls := _label(keys, 0.0009, Kitchen.HOME + Vector3(0.65, 0.85, 0))
	controls.rotation.y = START_YAW
	_menu.add_child(controls)
	Toon.by_lamp(_menu)


func _setting_card(height: float, color: Color, heading: String, does: String, key: int) -> Node3D:
	var b := Node3D.new()
	b.position = Kitchen.HOME + Vector3(0.62, height, -0.84)
	b.rotation.y = START_YAW
	b.add_child(Toon.box(Vector3(0.34, 0.24, 0.03), Toon.mat(color, 0.008)))
	b.add_child(_label(heading, 0.001, Vector3(0, 0.06, 0.02)))
	b.add_child(_label(("Touch to " if not player.flat else "Press %d to " % key) + does, 0.0007, Vector3(0, -0.04, 0.02)))
	_menu.add_child(b)
	return b


func _label(text: String, size: float, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = size
	l.outline_size = 14
	l.outline_modulate = Color("2a1530")
	l.position = pos
	return l


func _build_labels() -> void:
	add_child(recap)
	_hint.font_size = 64
	_hint.outline_size = 20
	_hint.no_depth_test = true
	_hint.render_priority = 120
	_hint.outline_render_priority = 119
	_hint.visible = false
	add_child(_hint)
	_hint.pixel_size = 0.0008
	_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint.layers = FaceGoo.HIDDEN


func _check_menu() -> void:
	var touched := -1
	var cards: Array[Node3D] = _buttons.duplicate()
	cards.append_array([_friend_button, _outfit_button, _options_button])
	for i in cards.size():
		if not cards[i].visible:
			continue
		var chosen := Input.is_key_pressed(KEY_1 + i)
		if not player.flat:
			for h in player.hands:
				chosen = chosen or h.global_position.distance_to(cards[i].global_position) < 0.13
		if chosen:
			touched = i
	if touched < 0:
		_hands_clear = true
		return
	if not _hands_clear:
		return
	_hands_clear = false
	sfx.play("pop", cards[touched].global_position)
	if touched == _buttons.size():
		set_character(Character.after(friend.body.who.id).id)
	elif touched == _buttons.size() + 1:
		set_outfit(Character.outfit_after(Character.wearing().id))
	elif touched == _buttons.size() + 2:
		pause.open()
	elif MODES[touched].mode < 0:
		resume()
	else:
		start(MODES[touched].mode)
