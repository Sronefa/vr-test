class_name Pastimes
extends RefCounted
## What you do in the dollhouse while she is gone: throw a ball at the plastic pans, and
## watch the little television. Both are good for your mind. Both make noise.

enum Channel { OFF, CARTOON, NEWS, SHOP, CAMERA, NOISE, GAME, COMPUTER }
const FRAMES := {Channel.CARTOON: [0, 1, 2, 3], Channel.NEWS: [4, 5], Channel.SHOP: [6, 7, 8, 9]}  # in props/tv_shows.png
const PACE := {Channel.CARTOON: 0.16, Channel.NEWS: 0.22, Channel.SHOP: 4.5}  # seconds for each frame
const SOUND := {Channel.CARTOON: "tv_tune", Channel.NEWS: "tv_talk", Channel.SHOP: "tv_talk", Channel.CAMERA: "tv_hiss", Channel.NOISE: "tv_hiss", Channel.GAME: "tv_tune", Channel.COMPUTER: "fan"}
const GLOW := {Channel.CARTOON: Vector3(0.5, 1.0, 1.2), Channel.NEWS: Vector3(0.4, 0.5, 1.2), Channel.SHOP: Vector3(1.3, 0.75, 0.7),
	Channel.CAMERA: Vector3(0.3, 0.75, 0.4), Channel.NOISE: Vector3(0.75, 0.8, 0.95), Channel.GAME: Vector3(0.6, 0.6, 1.1), Channel.COMPUTER: Vector3(0.9, 0.85, 1.05)}
const LINES := {
	Channel.CARTOON: ["Run, Crumb! The broom is coming!", "Will Crumb ever stop running?", "Next week: Crumb meets the vacuum cleaner."],
	Channel.NEWS: ["Good evening. A person is still missing.", "Last seen on a kitchen floor. About %s cm tall.", "The friend is very worried, she says. She smiled a lot.",
		"If you find someone this small, please put them back.", "And now the weather. Rain, but only if she cries."],
	Channel.SHOP: ["A bed! It is only gone sometimes.", "Clean up after her! She won't.", "Is yours running around? Not any more!", "And with every order, one of these. FREE!"],
	Channel.CAMERA: ["LIVE"],
}
const READS := 4.5  # seconds for each line
const CALM := {Channel.CARTOON: 0.7, Channel.NEWS: -0.1, Channel.SHOP: 0.25}  # points of mind a second
const CONTENT := 0.85 * Mind.FULL  # better than this it doesn't get in here
const LOUD := 0.25  # seconds sooner that she comes, for each second it runs
const TWIST := 0.55  # radians for one click of the knob
const LIVE := 0.3  # seconds between two pictures of the camera
## Where the camera hangs in the room the house stands in, and what it is turned to, in layout units.
const CAMERAS := {
	"kitchen": [Vector3(6, 45, 26), Vector3(-26, 16, -14)],
	"bedroom": [Vector3(-4, 44, 86), Vector3(-36, 14, 44)],
	"living": [Vector3(103, 42, 88), Vector3(73, 9, 64)],
}
const PITCHES := [1.0, 1.12, 1.26, 1.5]
const PATIENCE := 3  # rings of the bell that she finds sweet
const CLANG := 1.6  # seconds sooner, for each pan you hit

var console: Console
var channel := Channel.OFF
var no_knob := false  # she has it
var ball: Item
var streak := 0
var best := 0
var _c: Captivity
var _game: Node3D
var _p: Player
var _house: Dollhouse
var _on_for := 0.0
var _ghost := 0.0
var _seen := 0.0
var _twist := [NAN, NAN]
var _held := [false, false]
var _voice := AudioStreamPlayer3D.new()
var _view: SubViewport  # only there once you have found the channel
var _eye: Camera3D
var _next_live := 0.0
var _swing := [0.0, 0.0, 0.0, 0.0]
var _speed := [0.0, 0.0, 0.0, 0.0]
var _in_hand := false
var _thrown_from := ""
var _rang := false
var _wait := 0.0
var _rings := 0
var _hush := 0.0  # until the bell can ring again
var _lost := 0.0


func _init(c: Captivity, game: Node3D) -> void:
	_c = c
	_game = game
	_p = game.player
	_house = game.kitchen.dollhouse
	_voice.bus = Sfx.WALLS[0]
	_voice.unit_size = 1.2
	_voice.position = Dollhouse.TV + Vector3(0, 0.6, 0)
	_house.add_child(_voice)
	_house.knob.visible = true
	switch_to(Channel.OFF)
	console = Console.new(self, c, game)


func leave() -> void:
	_house.workshop.leave()
	console.leave()
	switch_to(Channel.OFF)
	_house.knob.visible = true
	_voice.queue_free()
	if _view != null:
		_view.queue_free()
	if is_instance_valid(ball) and ball.holder == null:
		ball.queue_free()
	for pan in _house.pans:
		pan.rotation.x = 0.0


func tick(dt: float) -> void:
	console.tick(dt)
	if _c.place != "dollhouse":
		if channel != Channel.OFF:
			switch_to(Channel.OFF)
		return
	_play_ball(dt)
	_ring_bell(dt)
	_turn_knob()
	_show(dt)


func tell(text: String) -> void:
	_c.filth.tell(text)


## She comes sooner, but never all of a sudden.
func _heard(seconds: float) -> void:
	if _c.act == "" and _c.time < _c.alone_for - 14.0:
		_c.alone_for -= seconds


func _calm(points: float) -> void:
	var mind := _p.mind
	if points < 0.0:
		mind.hurt(-points)
	elif not mind.broken and mind.level < minf(CONTENT, mind.most):
		mind.level = minf(minf(CONTENT, mind.most), mind.level + points)


# --- The television -------------------------------------------------------

func switch_to(to: int) -> void:
	channel = to as Channel
	_on_for = 0.0
	_ghost = 0.0
	_seen = 0.0
	_house.screen.set_shader_parameter("mode", {Channel.OFF: 0, Channel.CAMERA: 2, Channel.NOISE: 3, Channel.GAME: 4, Channel.COMPUTER: 4}.get(channel, 1))
	_house.screen.set_shader_parameter("ghost", 0.0)
	_house.knob.rotation.z = channel * TAU / Channel.size()
	_house.caption.text = ""
	if channel == Channel.OFF:
		HouseLight._tell("doll_tv", Vector3.ZERO)
		_voice.stop()
	else:
		_voice.stream = _game.sfx.sounds[SOUND[channel]]
		_voice.volume_db = -9.0
		_voice.pitch_scale = 1.25 if channel == Channel.SHOP else (0.8 if channel == Channel.GAME else 1.0)
		_voice.play()
	if channel == Channel.CAMERA:
		_hang_camera()
	elif channel in [Channel.GAME, Channel.COMPUTER]:
		console.show_channel(channel)


## Hold the knob and turn your hand.
## Slap the bell on the tea table and she comes much sooner. She likes to be called, to a point.
func _ring_bell(dt: float) -> void:
	_house.bell.scale.y = lerpf(_house.bell.scale.y, 1.0, minf(1.0, dt * 14.0))
	_hush -= dt
	if not _c.rung:
		_rings = 0
	var at := _house.position + Dollhouse.BELL
	for h in _p.hands:
		var near := h.global_position.distance_to(at)
		var hit: bool = near < 0.16 and h.velocity.y < -0.25 if not _p.flat else near < 0.9 and h.gripping and h.item == null
		if not hit:
			continue
		if _hush <= 0.0:
			_house.bell.scale.y = 0.8
			h.buzz(0.5, 0.05)
			_game.sfx.play("bell", at, 0.0, 1.5)
			_rings += 1
			_c.call_her(_rings > PATIENCE)
		_hush = 0.3


func _turn_knob() -> void:
	var at := _house.position + Dollhouse.KNOB
	for i in 2:
		var h := _p.hands[i]
		var on: bool = h.gripping and h.item == null and h.global_position.distance_to(at) < (0.9 if _p.flat else 0.22)
		if not on:
			_held[i] = false
			_twist[i] = NAN
			continue
		if no_knob:
			if not _held[i]:
				_game.hint("The knob is gone. She has it.", 3.0)
			_held[i] = true
			continue
		if _p.flat:
			if not _held[i]:
				_click(1, h)
			_held[i] = true
			continue
		_held[i] = true
		var up := h.global_basis.y
		var side := h.global_basis.x
		var now := atan2(side.y - up.x, up.y + side.x)  # how far the hand is turned, seen along the knob
		if is_nan(_twist[i]):
			_twist[i] = now
			continue
		var turned := angle_difference(_twist[i], now)
		if absf(turned) > TWIST:
			_twist[i] = now
			_click(1 if turned > 0.0 else -1, h)


func _click(way: int, h: Hand) -> void:
	h.buzz(0.6, 0.05)
	_game.sfx.play("joint", h.global_position, -2.0, 1.6)
	if console.spiral > 0.0:
		return  # it doesn't let go that easily
	var channels: Array[int] = []
	channels.assign(range(Channel.GAME))
	channels.append_array(console.channels())
	switch_to(channels[posmod(channels.find(channel) + way, channels.size())])


## You are in there and look at the screen.
func watching() -> bool:
	if channel == Channel.OFF or _c.eyes_covered():
		return false
	var to := _house.position + Dollhouse.TV + Vector3(0.12, 0.62, -0.25) - _p.head()
	return to.z > 0.2 and to.length() < 3.8 and (-_p.camera.global_basis.z).angle_to(to) < 0.45


func _show(dt: float) -> void:
	if channel == Channel.OFF:
		return
	_on_for += dt
	_heard(LOUD * dt)
	var t := _on_for
	var night: bool = _game.clock > 0.6 * Needs.DAY
	if FRAMES.has(channel):
		var frames: Array = FRAMES[channel]
		var frame := int(t / PACE[channel]) % frames.size()
		_house.screen.set_shader_parameter("frame", float(frames[frame]))
	var snow := 1.0 - smoothstep(0.0, 0.35, t)
	_house.screen.set_shader_parameter("snow", maxf(snow, 0.12 if night or channel == Channel.CAMERA else 0.04))
	if LINES.has(channel):
		var lines: Array = LINES[channel]
		var line: String = lines[int(t / READS) % lines.size()]
		if "%s" in line:
			line = line % str(Kitchen.size_cm)
		if t > 0.4 and _house.caption.text != line:
			_house.caption.text = line
	if console.spiral > 0.0:
		return
	var flicker := 0.85 + 0.15 * sin(t * 6.0) * sin(t * 2.1)
	HouseLight._tell("doll_tv", GLOW[channel] * flicker * smoothstep(0.0, 0.3, t))
	if channel == Channel.CAMERA:
		film(dt)
	if not watching():
		_ghost = maxf(0.0, _ghost - dt)
		_house.screen.set_shader_parameter("ghost", _ghost)
		return
	_calm(CALM.get(channel, 0.0) * dt)
	if channel == Channel.NOISE and (night or _p.mind.share() < 0.5):
		# Look at nothing for long enough, and there is something in it.
		_seen += dt
		_ghost = clampf((_seen - 5.0) / 4.0, 0.0, 1.0)
		_house.screen.set_shader_parameter("ghost", _ghost)
		if _seen > 10.5:
			_p.mind.hurt(9.0)
			_game.sfx.play("heart", _p.head(), 4.0, 0.7)
			for h in _p.hands:
				h.buzz(1.0, 0.3)
			switch_to(Channel.OFF)
			_game.hint("It smiled at you.", 4.0)


func film(dt: float) -> void:
	if _view == null:
		_hang_camera()
	_next_live -= dt
	if _next_live <= 0.0:
		_next_live = LIVE
		_aim_camera()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Somebody hung it up there. It shows your house, from outside, and whoever comes for you.
func _hang_camera() -> void:
	if _view == null:
		_view = SubViewport.new()
		_view.size = Vector2i(192, 144)
		_view.positional_shadow_atlas_size = 0
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_eye = Camera3D.new()
		_eye.fov = 44.0
		_eye.far = 160.0 * Kitchen.K
		_view.add_child(_eye)
		_c.add_child(_view)
		_eye.current = true
		_house.screen.set_shader_parameter("live", _view.get_texture())
	_next_live = 0.0


func _aim_camera() -> void:
	var from: Array = CAMERAS[Kitchen.house_at]
	_eye.look_at_from_position(from[0] * Kitchen.K, from[1] * Kitchen.K)


## She is back, and it is still on.
func caught() -> void:
	var print_ := _house.workshop.caught(_c)
	if print_ != "":
		tell(print_)
	if channel == Channel.OFF:
		return
	switch_to(Channel.OFF)
	if _c.anger > 0.45:
		no_knob = true
		_house.knob.visible = false
		var both := console.take_away()
		tell("She switched your television off and took the knob.\nThe controller is back in the mould." if both else "She switched your television off.\nAnd she took the knob.")
	else:
		_c.anger = minf(1.0, _c.anger + 0.05)
		_c.filth.tell("She heard your television\nand switched it off.")


func left() -> void:
	if _c.place == "dollhouse":
		_house.workshop.scatter(_game)
	console.read_history()
	if no_knob and _c.anger < 0.35:
		no_knob = false
		_house.knob.visible = true
		_c.filth.tell("The knob is back on your television.")


# --- The ball -------------------------------------------------------------

func _pan(i: int) -> Vector3:
	return _house.position + Dollhouse.pan_hook(i) + Vector3(0, -0.42, 0.04) + (_house.pulled_by if _house.pulled == "kitchen" else Vector3.ZERO)


func _play_ball(dt: float) -> void:
	for i in Dollhouse.PANS:
		_speed[i] += (-_swing[i] * 90.0 - _speed[i] * 2.2) * dt
		_swing[i] = clampf(_swing[i] + _speed[i] * dt, -0.12, 1.2)
		_house.pans[i].rotation.x = -_swing[i]
	if not is_instance_valid(ball):
		ball = _game._add_item("ball", _house.position + Dollhouse.BALL)
		return
	_wait -= dt
	var room := _house.room_at(ball.global_position)
	if ball.holder != null:
		if not _in_hand and _thrown_from != "" and not _rang:
			streak = 0  # you had to go and get it for nothing
		_in_hand = true
		_rang = false
		_lost = 0.0
		return
	if _in_hand:
		_in_hand = false
		_thrown_from = _house.room_at(_p.global_position)
	# It never stays away: she throws it back in.
	_lost = _lost + dt if room == "" or room == "attic" else 0.0
	if _lost > 4.0:
		_lost = 0.0
		ball.linear_velocity = Vector3.ZERO
		ball.global_position = _house.position + Dollhouse.BALL
	if _wait > 0.0 or ball.linear_velocity.length() < 1.2:
		return
	for i in Dollhouse.PANS:
		if ball.global_position.distance_to(_pan(i)) < 0.4:
			_ring(i)
			return


func _ring(i: int) -> void:
	_wait = 0.25
	_speed[i] = minf(9.0, 2.0 + ball.linear_velocity.length())
	_game.sfx.play("clang", _pan(i), 0.0, PITCHES[i])
	_heard(CLANG)
	if _rang or _thrown_from == "":
		return  # one point for each throw
	_rang = true
	streak += 1
	best = maxi(best, streak)
	var far := _thrown_from != "kitchen"
	_calm((1.5 + 0.5 * mini(streak, 5)) * (2.0 if far else 1.0))
	if far:
		_game.hint("From another room!\n%d in a row." % streak, 2.0)
	elif streak > 1:
		_game.hint("%d in a row." % streak, 1.5)
