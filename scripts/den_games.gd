class_name DenGames
extends Node2D
## The games on the console from her keychain, for the big television: 640 by 360 points and
## every colour there is. You race through her house, hold out against dust and climb her
## curtain. Nothing bad happens when you lose. It gets a stick and a button.

signal ended(won: bool, share: float)  # `share` is how far you got, 0 to 1
signal sound(what: String, pitch: float)

enum { MENU, DRIFT, DUST, CURTAIN }
const SIZE := Vector2(640, 360)
const NAMES := ["", "SKIRTING DRIFT", "DUST SURVIVORS", "CURTAIN CLIMB"]
const ABOUT := ["", "Race a toy car through her house at night.\nStick: steer. Button: boost, when it is full.\nCrumbs fill it. Mind her feet.",
	"They come out of every corner.\nStick: run. You throw needles by yourself.\nPick up fluff to grow stronger.",
	"All the way up her curtain, past her eye.\nStick: move. Button: jump, twice if you like.\nHide in a fold when she looks."]
const INK := Color("1c1430")
const TONES := [Color("ff6fae"), Color("ff9a3c"), Color("b48cff"), Color("5fd0ff")]

var now := MENU
var chosen := 1
var score := 0
var best := [0, 0, 0]
var state := {}  # of the game that runs
var done := 0.0  # seconds since it ended, or 0 while it runs
var _won := false
var _record := false
var _t := 0.0
var _moved := false
var _luck := RandomNumberGenerator.new()
var _font: Font = ThemeDB.fallback_font
var _bits: Array[Dictionary] = []  # sparks: at, v, left, color, size
var _shake := 0.0


func open(game: int) -> void:
	now = game
	score = 0
	done = 0.0
	_t = 0.0
	_bits.clear()
	_shake = 0.0
	match now:
		DRIFT: _open_drift()
		DUST: _open_dust()
		CURTAIN: _open_curtain()
	queue_redraw()


## The colour that it throws into the room.
func tint() -> Color:
	return TONES[now].lerp(Color.WHITE, 0.15)


func idle(dt: float) -> void:
	if now == MENU:
		_t += dt
		queue_redraw()


func step(dt: float, stick: Vector2, press: bool) -> void:
	_t += dt
	_shake = maxf(0.0, _shake - dt * 2.0)
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		b.left -= dt
		b.at += b.v * dt
		b.v *= 1.0 - 2.0 * dt
		if b.left <= 0.0:
			_bits.remove_at(i)
	if done > 0.0:
		done += dt
		if press and done > 0.8:
			open(MENU)
	else:
		match now:
			MENU: _menu(stick, press)
			DRIFT: _drift(dt, stick, press)
			DUST: _dust(dt, stick, press)
			CURTAIN: _curtain(dt, stick, press)
	queue_redraw()


func _finish(won: bool, share: float) -> void:
	done = 0.001
	_won = won
	ended.emit(won, clampf(share, 0.0, 1.0))


## Told by the den, which keeps the records.
func over(won: bool, record: bool) -> void:
	_won = won
	_record = record


func _burst(at: Vector2, color: Color, count: int, speed := 120.0, size := 3.0) -> void:
	for i in count:
		if _bits.size() > 90:
			return
		_bits.append({at = at, v = Vector2.from_angle(_luck.randf() * TAU) * speed * _luck.randf_range(0.3, 1.0), left = _luck.randf_range(0.2, 0.6), color = color, size = size * _luck.randf_range(0.5, 1.2)})


func _menu(stick: Vector2, press: bool) -> void:
	if absf(stick.x) < 0.3 and absf(stick.y) < 0.3:
		_moved = false
	elif not _moved and maxf(absf(stick.x), absf(stick.y)) > 0.6:
		_moved = true
		chosen = posmod(chosen - 1 + int(signf(stick.x if absf(stick.x) > absf(stick.y) else -stick.y)), 3) + 1
		sound.emit("pat", 1.6)
	if press and _t > 0.3:
		sound.emit("joint", 1.4)
		open(chosen)


# --- Skirting drift -------------------------------------------------------
# A road of strips, each with a bend and a slope, seen from behind the car.

const STRIP := 200.0  # length of one
const AHEAD := 70  # strips that are drawn
const WIDE := 1000.0  # half the road
const EYE := 900.0  # height of the camera
const TOP_SPEED := 9500.0
const HOUSE := [["KITCHEN", "2a2f4c", "39406a", "e7eef6", "c9d6e6"], ["HALLWAY", "2b2036", "4a3350", "c98f56", "b57c46"],
	["BEDROOM", "2d1a40", "50306a", "8a5fa8", "7b5298"], ["HOLE IN THE WALL", "14101c", "2a2030", "7a5a44", "6b4d3a"]]
const LEG := 420  # strips in each room


func _open_drift() -> void:
	var road := []
	var bend := 0.0
	var goal := 0.0
	var hill := 0.0
	var y := 0.0
	for i in LEG * HOUSE.size() + AHEAD + 10:
		if i % 60 == 0:
			goal = 0.0 if i < 60 else _luck.randf_range(-4.2, 4.2) * (1.0 + 0.25 * floorf(i / float(LEG)))
			hill = _luck.randf_range(-34.0, 34.0)
		bend = lerpf(bend, goal, 0.06)
		y += hill * sin((i % 60) / 60.0 * PI)
		y = clampf(y, -900.0, 1500.0)
		road.append({bend = bend, y = y, things = []})
	for i in range(50, LEG * HOUSE.size(), 9):
		var kind: String = ["crumb", "crumb", "crumb", "sock", "tack", "ball"][_luck.randi() % 6]
		if kind == "crumb":
			var x := _luck.randf_range(-0.7, 0.7)
			for n in 3:
				road[i + n * 2].things.append([kind, x])
		else:
			road[i].things.append([kind, _luck.randf_range(-0.8, 0.8)])
	for i in range(6, LEG * HOUSE.size(), 14):
		road[i].things.append([["leg", "book", "plug", "leg"][mini(i / LEG, 3)], -1.75 if (i / 14) % 2 == 0 else 1.75])
	state = {road = road, z = 0.0, x = 0.0, v = 0.0, fill = 0.5, boost = 0.0, left = 32.0, tilt = 0.0, foot = _luck.randf_range(6.0, 9.0), foot_x = 0.0, foot_z = 0.0, down = -1.0, spin = 0.0, room = 0}


func _drift(dt: float, stick: Vector2, press: bool) -> void:
	var s := state
	s.left -= dt
	if s.left <= 0.0:
		_finish(false, s.z / (STRIP * LEG * HOUSE.size()))
		return
	if press and s.fill >= 0.99 and s.boost <= 0.0:
		s.boost = 2.6
		s.fill = 0.0
		sound.emit("zap", 0.7)
	s.boost = maxf(0.0, s.boost - dt)
	s.spin = maxf(0.0, s.spin - dt)
	var most: float = TOP_SPEED * (1.55 if s.boost > 0.0 else 1.0) * (0.45 if absf(s.x) > 1.02 else 1.0) * (0.35 if s.spin > 0.0 else 1.0)
	s.v = move_toward(s.v, most, (5200.0 if s.v < most else 14000.0) * dt)
	var share: float = s.v / TOP_SPEED
	var at := int(s.z / STRIP)
	var here: Dictionary = s.road[at]
	s.x += (stick.x * 2.1 - here.bend * 0.42 * share) * share * dt
	s.x = clampf(s.x, -1.5, 1.5)
	s.tilt = lerpf(s.tilt, stick.x, minf(1.0, dt * 8.0))
	# Sliding against a bend throws up dust, and fills the bottle a little.
	if absf(stick.x) > 0.6 and signf(stick.x) == signf(here.bend) and absf(here.bend) > 1.2 and share > 0.7:
		s.fill = minf(1.0, s.fill + 0.14 * dt)
		if _luck.randf() < 0.5:
			_bits.append({at = Vector2(320 + _luck.randf_range(-30, 30), 330), v = Vector2(-signf(stick.x) * 90, -40), left = 0.4, color = Color("fff3dc"), size = 4.0})
	s.z += s.v * dt
	for i in range(at, int(s.z / STRIP) + 1):
		var strip: Dictionary = s.road[i + 3]
		for thing: Array in strip.things.duplicate():
			if absf(thing[1] - s.x) > (0.3 if thing[0] == "crumb" else 0.24):
				continue
			strip.things.erase(thing)
			if thing[0] == "crumb":
				s.fill = minf(1.0, s.fill + 0.09)
				score += 5
				sound.emit("munch", 1.6)
				_burst(Vector2(320, 300), Color("ffd36a"), 6)
			elif s.boost > 0.0:
				_burst(Vector2(320, 290), Color("ffffff"), 16, 260.0, 5.0)
				score += 10
				sound.emit("slap", 1.2)
			elif s.spin <= 0.0:
				s.spin = 0.9
				_shake = 0.6
				sound.emit("thud", 1.3)
				_burst(Vector2(320, 300), Color("ff5c7a"), 12)
	# She crosses the road.
	s.foot -= dt
	if s.down < 0.0 and s.foot <= 0.0:
		s.down = 0.0
		s.foot_x = clampf(s.x + _luck.randf_range(-0.35, 0.35), -0.8, 0.8)
		s.foot_z = s.z + s.v * 1.9
	if s.down >= 0.0:
		s.down += dt
		if s.down - dt < 1.5 and s.down >= 1.5:
			sound.emit("thud", 0.6)
			_shake = 0.8
		if s.down > 1.35 and s.down < 2.4 and absf(s.foot_z - s.z - 3.0 * STRIP) < 420.0 and absf(s.foot_x - s.x) < 0.5 and s.spin <= 0.0:
			s.spin = 1.4
			s.v *= 0.2
			_shake = 1.0
			sound.emit("crack", 1.0)
			_burst(Vector2(320, 300), Color("ff5c7a"), 24, 220.0)
		if s.down > 2.9:
			s.down = -1.0
			s.foot = _luck.randf_range(3.4, 6.5) - 0.6 * s.room
	var room := int(s.z / (STRIP * LEG))
	if room >= HOUSE.size():
		score += int(s.left * 20.0)
		_finish(true, 1.0)
		return
	if room > s.room:
		s.room = room
		s.left += 24.0
		score += 100
		sound.emit("pop", 0.8)
	score = maxi(score, 0)


func _draw_drift() -> void:
	var s := state
	var room: Array = HOUSE[mini(s.room, 3)]
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	# Wall and skirting board, far away, sliding with the bends.
	_fade(Rect2(0, 0, 640, 200), Color(room[1]), Color(room[2]))
	var base := int(s.z / STRIP)
	var slide: float = -fposmod(s.z * 0.002 + s.x * 40.0, 160.0)
	for i in 6:
		var x := slide + 160.0 * i
		if s.room == 0:
			draw_rect(Rect2(x + 10, 60, 120, 130), Color(room[2]).lightened(0.12))
			draw_rect(Rect2(x + 18, 68, 104, 114), Color(room[2]).lightened(0.05))
			draw_circle(Vector2(x + 118, 124), 4, Color("ffd98a"))
		elif s.room == 1:
			draw_rect(Rect2(x + 20, 20, 90, 170), Color(room[2]).lightened(0.15))
			draw_circle(Vector2(x + 98, 110), 5, Color("ffd98a"))
		elif s.room == 2:
			for n in 3:
				draw_circle(Vector2(x + 50 * n, 40 + 20 * (n % 2)), 2.0 + pulse, Color("ffd98a"))
			draw_rect(Rect2(x, 120, 140, 70), Color("7a3f8e"))
			draw_rect(Rect2(x, 112, 140, 14), Color("e6d8f8"))
		else:
			draw_line(Vector2(x + 40, 0), Vector2(x + 60, 200), Color("4a3830"), 9.0)
	# From near to far first, to know what a hill hides; then drawn from far to near.
	var spots: Array[Vector3] = []  # x, y and half the width of the road on the screen
	var way := 0.0
	var turn: float = -fposmod(s.z, STRIP) / STRIP * s.road[base].bend
	var y0: float = lerpf(s.road[base + 3].y, s.road[base + 4].y, fposmod(s.z, STRIP) / STRIP) + EYE
	for n in AHEAD:
		var strip: Dictionary = s.road[base + n]
		var far: float = maxf(40.0, (n + 1) * STRIP - fposmod(s.z, STRIP))
		var size := 0.84 / far
		spots.append(Vector3(320.0 + size * (way - s.x * WIDE) * 320.0, 180.0 - size * (strip.y - y0) * 180.0 - 10.0, size * WIDE * 320.0))
		way += turn * 1.0
		turn += strip.bend
	var line := 360.0
	var seen := PackedInt32Array()
	seen.resize(AHEAD)
	for n in range(1, AHEAD):
		var a := spots[n - 1]
		var b := spots[n]
		seen[n] = int(line)
		if b.y >= line or b.y >= a.y:
			continue
		var low := minf(a.y, line)
		var haze := pow(n / float(AHEAD), 1.6)
		var even := ((base + n) / 3) % 2 == 0
		var ground := Color(room[3] if even else room[4]).lerp(Color(room[2]), 0.25 + 0.75 * haze)
		draw_rect(Rect2(0, b.y, 640, low - b.y + 1.0), ground.darkened(0.45))
		_strip(a, b, 1.12, Color("ff5c9a") if even else Color("fff6fb"), haze, room)
		_strip(a, b, 1.0, ground.darkened(0.08), 0.0, room)
		if even:
			_strip(a, b, 0.03, Color("ffffff"), haze, room)
		line = b.y
	for n in range(AHEAD - 1, 2, -1):
		var strip: Dictionary = s.road[base + n]
		var p := spots[n]
		if p.y > seen[n] + 30:
			continue
		for thing: Array in strip.things:
			_draw_thing(thing[0], Vector2(p.x + p.z * thing[1], p.y), p.z / 300.0, pow(n / float(AHEAD), 2.0))
		if s.down >= 0.0 and int(s.foot_z / STRIP) == base + n:
			_draw_foot(Vector2(p.x + p.z * s.foot_x, p.y), p.z / 300.0, s.down)
	_draw_car()
	# How much is left of everything.
	_bar(Rect2(20, 322, 150, 14), s.fill, Color("5fe8d0") if s.fill < 0.99 else Color("ffe14a").lerp(Color.WHITE, pulse), "BOOST")
	_bar(Rect2(470, 322, 150, 14), s.z / (STRIP * LEG * HOUSE.size()), Color("ff7fae"), room[0])
	_text(Vector2(320, 34), "%.1f" % maxf(0.0, s.left), 26, Color("ff5c7a") if s.left < 6.0 else Color.WHITE)
	_text(Vector2(60, 28), str(score), 18, Color("ffe9a8"))


func _strip(a: Vector3, b: Vector3, wide: float, color: Color, haze: float, room: Array) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(a.x - a.z * wide, a.y), Vector2(a.x + a.z * wide, a.y), Vector2(b.x + b.z * wide, b.y), Vector2(b.x - b.z * wide - 0.01, b.y - 0.01)]), color.lerp(Color(room[2]), haze))


func _draw_thing(kind: String, at: Vector2, size: float, haze: float) -> void:
	if size < 0.02 or at.x < -200 or at.x > 840:
		return
	var dim := func(c: String) -> Color: return Color(c).darkened(haze * 0.5)
	match kind:
		"crumb":
			_ball(at + Vector2(0, -16) * size, 13.0 * size, dim.call("f0b45c"))
			draw_circle(at + Vector2(-4, -20) * size, 4.0 * size, dim.call("ffe0a0"))
		"sock":
			_blob(at + Vector2(0, -18) * size, Vector2(46, 20) * size, dim.call("f4e6ee"))
			_blob(at + Vector2(-30, -34) * size, Vector2(18, 26) * size, dim.call("e58aa6"))
		"tack":
			draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -14) * size, at + Vector2(5, -14) * size, at + Vector2(0, -66) * size]), dim.call("dfe6f2"))
			_blob(at + Vector2(0, -8) * size, Vector2(30, 10) * size, dim.call("ff5a4a"))
		"ball":
			_ball(at + Vector2(0, -28) * size, 28.0 * size, dim.call("5c8bff"))
			draw_arc(at + Vector2(0, -28) * size, 18.0 * size, 0.4, 2.4, 10, dim.call("ffffff"), maxf(1.0, 4.0 * size))
		"leg":
			draw_rect(Rect2(at + Vector2(-22, -420) * size, Vector2(44, 420) * size), dim.call("6e4a3a"))
			draw_rect(Rect2(at + Vector2(-22, -420) * size, Vector2(10, 420) * size), dim.call("8d6148"))
		"book":
			draw_rect(Rect2(at + Vector2(-50, -170) * size, Vector2(100, 170) * size), dim.call("c84b5f"))
			draw_rect(Rect2(at + Vector2(-38, -150) * size, Vector2(76, 26) * size), dim.call("ffe0a0"))
		"plug":
			draw_rect(Rect2(at + Vector2(-45, -150) * size, Vector2(90, 90) * size), dim.call("fff6ee"))
			for x: float in [-14.0, 14.0]:
				draw_circle(at + Vector2(x, -105) * size, 7.0 * size, INK)


## Bare, of course, and it comes down on where you are about to be.
func _draw_foot(at: Vector2, size: float, down: float) -> void:
	var up := 0.0 if down > 1.5 and down < 2.3 else (1.0 - down / 1.5 if down <= 1.5 else (down - 2.3) / 0.6)
	up = clampf(up, 0.0, 1.0)
	_blob(at, Vector2(150, 24) * size * lerpf(1.1, 0.6, up), Color(0, 0, 0, 0.5 * (1.0 - 0.6 * up)), 0.0)
	var p := at - Vector2(0, up * up * 700.0) * size
	var skin := Color("ffd2b8")
	draw_colored_polygon(PackedVector2Array([p + Vector2(-55, -120) * size, p + Vector2(55, -120) * size, p + Vector2(85, -900) * size, p + Vector2(-85, -900) * size]), skin.darkened(0.12))
	_blob(p + Vector2(0, -70) * size, Vector2(110, 72) * size, skin, 3.0 * size)
	for i in 5:
		var toe := p + Vector2(-88 + 42 * i, -24 - 5 * absf(i - 1.5)) * size
		_ball(toe, (30.0 - 3.0 * i) * size, skin)
		_blob(toe + Vector2(0, 5) * size, Vector2(13 - i, 9) * size, Color("ff6fae"), 0.0)


func _draw_car() -> void:
	var s := state
	var at := Vector2(320.0 + _luck.randf_range(-1, 1) * (s.v / TOP_SPEED), 322.0)
	draw_set_transform(at, s.tilt * 0.1 + (sin(s.spin * 14.0) * 0.6 if s.spin > 0.0 else 0.0))
	_part(Vector2(0, 6), Vector2(62, 9), Color(0, 0, 0, 0.45))
	for x: float in [-44.0, 34.0]:
		draw_rect(Rect2(x, -18, 14, 24), Color("241c30"))
	_box(Rect2(-46, -36, 92, 30), Color("ff4f7a"), 8.0)
	_box(Rect2(-32 - s.tilt * 5.0, -60, 64, 28), Color("ff7f9e"), 10.0)
	_box(Rect2(-26 - s.tilt * 5.0, -56, 52, 18), Color("2f3a6a"), 6.0)
	for x: float in [-40.0, 24.0]:
		_box(Rect2(x, -28, 16, 8), Color("ffe14a") if s.boost > 0.0 else Color("ff2a3a"), 3.0)
	_box(Rect2(-14, -22, 28, 10), Color("fff6fb"), 2.0)
	# Your head, with the wind in your hair.
	draw_circle(Vector2(0, -64), 9, Color("a8c4ff"))
	draw_circle(Vector2(-7 - 5 * sin(_t * 17.0), -62), 5, Color("a8c4ff"))
	if s.boost > 0.0:
		for x: float in [-26.0, 26.0]:
			var long := 26.0 + 12.0 * sin(_t * 40.0 + x)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 8, -6), Vector2(x + 8, -6), Vector2(x, long)]), Color("5fe8ff"))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 4, -6), Vector2(x + 4, -6), Vector2(x, long * 0.6)]), Color.WHITE)
	draw_set_transform(Vector2.ZERO)


# --- Dust survivors -------------------------------------------------------

const ROOM := Rect2(-620, -420, 1240, 840)
const BOSS_AT := 110.0
const GIFTS := {
	"needles": ["More needles", "One more with every throw"], "quick": ["Quick hands", "Throw a quarter faster"],
	"beads": ["Bead ring", "Glass beads circle around you"], "match": ["Match", "A burst of fire every few seconds"],
	"boots": ["New shoes", "Run faster"], "heart": ["Crumb of cake", "Heals, and adds a heart"],
	"magnet": ["Fridge magnet", "Fluff comes from farther away"], "sharp": ["Whetstone", "Needles hurt more, and go through"],
}


func _open_dust() -> void:
	state = {you = Vector2.ZERO, way = Vector2.RIGHT, hp = 5, most = 5, hurt = 0.0, foes = [], shots = [], fluff = [], next = 0.5, throw_in = 0.4, level = 1, xp = 0, need = 5,
		has = {"needles": 1, "quick": 0, "beads": 0, "match": 0, "boots": 0, "magnet": 0, "sharp": 0}, choice = [], pick = 1, fire = 4.0, flame = -1.0, boss = null, kills = 0, spin = 0.0, crumbs = []}
	for i in 46:
		state.crumbs.append([Vector2(_luck.randf_range(ROOM.position.x, ROOM.end.x), _luck.randf_range(ROOM.position.y, ROOM.end.y)), _luck.randi() % 4, _luck.randf() * TAU])


func _dust(dt: float, stick: Vector2, press: bool) -> void:
	var s := state
	if not s.choice.is_empty():
		_t -= dt  # the clock stands still
		if absf(stick.x) < 0.3:
			_moved = false
		elif not _moved and absf(stick.x) > 0.6:
			_moved = true
			s.pick = clampi(s.pick + int(signf(stick.x)), 0, 2)
			sound.emit("pat", 1.5)
		if press:
			_take_gift(s.choice[s.pick])
			s.choice = []
			sound.emit("pop", 1.3)
		return
	var has: Dictionary = s.has
	s.hurt = maxf(0.0, s.hurt - dt)
	var going := Vector2(stick.x, -stick.y).limit_length(1.0)
	if going.length() > 0.2:
		s.you += going * (105.0 + 16.0 * has.boots) * dt
		s.way = going.normalized()
	s.you = s.you.clamp(ROOM.position + Vector2(14, 14), ROOM.end - Vector2(14, 14))
	# More of them, and tougher ones.
	s.next -= dt
	if s.next <= 0.0 and s.foes.size() < 70:
		s.next = maxf(0.16, 1.05 - _t * 0.0085)
		var kind: String = "bunny" if _t < 20.0 or _luck.randf() < 0.6 else ("moth" if _luck.randf() < 0.6 else "sock")
		s.foes.append({kind = kind, at = s.you + Vector2.from_angle(_luck.randf() * TAU) * 390.0, hp = {bunny = 2.0, moth = 1.5, sock = 9.0}[kind] * (1.0 + _t / 90.0), hit = 0.0, seed = _luck.randf() * 9.0})
	if _t > BOSS_AT and s.boss == null:
		s.boss = {kind = "boss", at = s.you + Vector2(420, 0), hp = 260.0, whole = 260.0, hit = 0.0, seed = 0.0, dash = 3.0, way = Vector2.LEFT}
		s.foes.append(s.boss)
		sound.emit("motor", 1.3)
	s.spin += dt * 2.6
	for i in range(s.foes.size() - 1, -1, -1):
		var f: Dictionary = s.foes[i]
		f.hit = maxf(0.0, f.hit - dt)
		var to: Vector2 = s.you - f.at
		var speed: float = {bunny = 46.0, moth = 82.0, sock = 30.0, boss = 58.0}[f.kind]
		var side := Vector2.ZERO
		if f.kind == "moth":
			side = to.normalized().orthogonal() * sin(_t * 5.0 + f.seed) * 70.0
		if f.kind == "boss":
			f.dash -= dt
			if f.dash < 0.0:
				speed = 330.0
				if f.dash < -0.55:
					f.dash = _luck.randf_range(1.6, 3.0)
			else:
				f.way = to.normalized()
				if f.dash < 0.5:
					speed = 0.0
			f.at += f.way * speed * dt
		else:
			f.at += (to.normalized() * speed + side) * dt * (0.2 if f.hit > 0.0 else 1.0)
		var reach := 46.0 if f.kind == "boss" else (22.0 if f.kind == "sock" else 15.0)
		for n in has.beads * 2:
			var bead: Vector2 = s.you + Vector2.from_angle(s.spin + TAU * n / (has.beads * 2)) * 52.0
			if f.hit <= 0.0 and bead.distance_to(f.at) < reach + 6.0:
				_harm(f, 2.0 + has.sharp)
		if to.length() < reach + 5.0 and s.hurt <= 0.0:
			s.hurt = 1.1
			s.hp -= 1
			_shake = 0.6
			sound.emit("slap", 0.8)
			_burst(s.you, Color("ff5c7a"), 14, 160.0)
			if s.hp <= 0:
				_finish(false, minf(0.95, _t / (BOSS_AT + 40.0)))
				return
		if f.hp <= 0.0:
			s.foes.remove_at(i)
			_fell(f)
			if f.kind == "boss":
				score += 500
				_finish(true, 1.0)
				return
	# Needles look for the nearest.
	s.throw_in -= dt
	if s.throw_in <= 0.0 and not s.foes.is_empty():
		s.throw_in = 0.75 * pow(0.78, has.quick)
		var near: Array = s.foes.duplicate()
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(s.you) < b.at.distance_squared_to(s.you))
		for n in has.needles:
			var f: Dictionary = near[n % near.size()]
			if f.at.distance_to(s.you) < 330.0:
				s.shots.append({at = s.you, v = (f.at - s.you).normalized().rotated(0.12 * (n / near.size())) * 420.0, left = 0.95, through = 1 + has.sharp, met = []})
	for i in range(s.shots.size() - 1, -1, -1):
		var shot: Dictionary = s.shots[i]
		shot.at += shot.v * dt
		shot.left -= dt
		for f: Dictionary in s.foes:
			if f not in shot.met and shot.at.distance_to(f.at) < (44.0 if f.kind == "boss" else 18.0):
				shot.met.append(f)
				shot.through -= 1
				_harm(f, 2.0 + 1.4 * has.sharp)
				if shot.through <= 0:
					break
		if shot.left <= 0.0 or shot.through <= 0:
			s.shots.remove_at(i)
	if has.match > 0:
		s.fire -= dt
		if s.fire <= 0.0:
			s.fire = 4.2 - 0.6 * has.match
			s.flame = 0.0
			sound.emit("rustle", 0.7)
	if s.flame >= 0.0:
		s.flame += dt * 2.6
		for f: Dictionary in s.foes:
			if f.hit <= 0.0 and absf(f.at.distance_to(s.you) - s.flame * 150.0) < 24.0:
				_harm(f, 3.0 + 2.0 * has.match)
		if s.flame > 1.0:
			s.flame = -1.0
	for i in range(s.fluff.size() - 1, -1, -1):
		var bit: Array = s.fluff[i]
		var gap: float = bit[0].distance_to(s.you)
		if gap < 46.0 + 38.0 * has.magnet:
			bit[0] = bit[0].move_toward(s.you, 260.0 * dt)
		if gap < 12.0:
			s.fluff.remove_at(i)
			s.xp += 1
			score += 1
			if s.xp >= s.need:
				s.xp = 0
				s.need += 4 + s.level
				s.level += 1
				var all := GIFTS.keys()
				all.shuffle()
				s.choice = all.slice(0, 3)
				s.pick = 1
				sound.emit("pop", 0.7)
				return


func _take_gift(gift: String) -> void:
	if gift == "heart":
		state.most += 1
		state.hp = mini(state.hp + 3, state.most)
	else:
		state.has[gift] += 1


func _harm(f: Dictionary, by: float) -> void:
	f.hp -= by
	f.hit = 0.16
	if _luck.randf() < 0.25:
		sound.emit("pat", 1.9)


func _fell(f: Dictionary) -> void:
	state.kills += 1
	score += {bunny = 2, moth = 3, sock = 8, boss = 0}[f.kind]
	_burst(f.at, Color("cdbfe6") if f.kind != "sock" else Color("f4e6ee"), 9, 130.0, 4.0)
	for n in {bunny = 1, moth = 1, sock = 4, boss = 0}[f.kind]:
		state.fluff.append([f.at + Vector2(_luck.randf_range(-12, 12), _luck.randf_range(-12, 12))])


func _draw_dust() -> void:
	var s := state
	var off: Vector2 = SIZE / 2.0 - s.you + Vector2(_luck.randf_range(-1, 1), _luck.randf_range(-1, 1)) * _shake * 9.0
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("120e1e"))
	draw_set_transform(off)
	var from: Vector2 = ((s.you - SIZE / 2.0) / 80.0).floor()
	for x in 10:
		for y in 6:
			var tile := Rect2((from + Vector2(x, y)) * 80.0, Vector2(80, 80)).intersection(ROOM)
			if tile.has_area():
				var even := int(from.x + x + from.y + y) % 2 == 0
				draw_rect(tile.grow(-1.0), Color("3b3358") if even else Color("342c50"))
	draw_rect(ROOM, Color("6a4f8e"), false, 10.0)
	for c: Array in s.crumbs:
		if c[1] < 2:
			draw_line(c[0], c[0] + Vector2.from_angle(c[2]) * 18.0, Color("5a4a78"), 3.0)
		else:
			draw_circle(c[0], 3.0 + c[1], Color("4c4168"))
	for bit: Array in s.fluff:
		draw_circle(bit[0], 5.0, Color("3fb8a4"))
		draw_circle(bit[0] + Vector2(-1, -1), 3.0, Color("a8fff0"))
	if s.flame >= 0.0:
		draw_arc(s.you, s.flame * 150.0, 0, TAU, 40, Color(1.0, 0.6, 0.2, 1.0 - s.flame), 22.0)
		draw_arc(s.you, s.flame * 150.0 + 6.0, 0, TAU, 40, Color(1.0, 0.9, 0.5, 1.0 - s.flame), 7.0)
	for f: Dictionary in s.foes:
		if (f.at - s.you).abs().x < 370.0 and (f.at - s.you).abs().y < 230.0:
			_draw_foe(f, off)
	draw_set_transform(off)
	for shot: Dictionary in s.shots:
		var way: Vector2 = shot.v.normalized()
		draw_line(shot.at - way * 14.0, shot.at + way * 10.0, Color("eaf2ff"), 3.0)
		draw_line(shot.at - way * 14.0, shot.at - way * 34.0, Color("ff7fae", 0.7), 2.0)
	for n in s.has.beads * 2:
		var bead: Vector2 = s.you + Vector2.from_angle(s.spin + TAU * n / (s.has.beads * 2)) * 52.0
		_ball(bead, 8.0, Color("4fb4ff"))
		draw_circle(bead + Vector2(-2, -2), 2.5, Color.WHITE)
	if s.hurt <= 0.0 or int(_t * 18.0) % 2 == 0:
		_you(s.you + Vector2(0, 14), 1.0, _t * 11.0, signf(s.way.x) if s.way.x != 0.0 else 1.0)
	_draw_bits()
	draw_set_transform(Vector2.ZERO)
	for i in s.most:
		var at := Vector2(24 + 24 * i, 24)
		var c := Color("ff4f7a") if i < s.hp else Color("4a3a5e")
		for x: float in [-4.5, 4.5]:
			draw_circle(at + Vector2(x, -3), 6.0, c)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-10, 0), at + Vector2(10, 0), at + Vector2(0, 12)]), c)
	draw_rect(Rect2(0, 352, 640, 8), Color("241c3a"))
	draw_rect(Rect2(0, 352, 640.0 * s.xp / s.need, 8), Color("5fe8d0"))
	_text(Vector2(600, 28), str(score), 18, Color("ffe9a8"))
	_text(Vector2(320, 28), "%d:%02d" % [int(_t) / 60, int(_t) % 60], 20, Color.WHITE)
	if s.boss != null:
		_bar(Rect2(170, 44, 300, 10), s.boss.hp / s.boss.whole, Color("ff4f7a"), "THE VACUUM CLEANER")
	if not s.choice.is_empty():
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.05, 0.02, 0.1, 0.7))
		_text(Vector2(320, 86), "LEVEL %d" % s.level, 30, Color("ffe14a"))
		for i in 3:
			var gift: Array = GIFTS[s.choice[i]]
			var r := Rect2(38 + 192 * i, 120, 180, 130)
			_box(r.grow(5.0 if i == s.pick else 0.0), Color("ff6fae") if i == s.pick else Color("4a3a78"), 14.0)
			_box(r.grow(-4.0), Color("241c3e"), 10.0)
			_text(r.position + Vector2(90, 42), gift[0], 16, Color.WHITE)
			var words: PackedStringArray = gift[1].split(" ")
			var half := words.size() / 2
			_text(r.position + Vector2(90, 74), " ".join(words.slice(0, half)), 12, Color("cdbfe6"))
			_text(r.position + Vector2(90, 92), " ".join(words.slice(half)), 12, Color("cdbfe6"))


func _draw_foe(f: Dictionary, off: Vector2) -> void:
	var white: bool = f.hit > 0.08
	var hop := absf(sin(_t * 7.0 + f.seed)) * 5.0
	var at: Vector2 = off + f.at
	draw_set_transform(at)
	_part(Vector2(0, 14), Vector2(15, 5), Color(0, 0, 0, 0.35))
	match f.kind:
		"bunny":
			var c := Color.WHITE if white else Color("a99cc4")
			for n in 7:
				var a := TAU * n / 7.0 + sin(_t * 3.0 + n) * 0.2
				draw_circle(Vector2(cos(a) * 9.0, sin(a) * 7.0 - hop), 6.0, c.darkened(0.15))
			draw_circle(Vector2(0, -hop), 11.0, c)
			for x: float in [-4.0, 4.0]:
				draw_circle(Vector2(x, -2 - hop), 3.0, INK)
				draw_circle(Vector2(x + 0.8, -3 - hop), 1.0, Color.WHITE)
		"moth":
			var c := Color.WHITE if white else Color("e0b878")
			var flap := absf(sin(_t * 22.0 + f.seed))
			for x: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(0, -6), Vector2(x * 20, -20 + 20 * flap), Vector2(x * 17, 6), Vector2(0, 5)]), c)
				draw_circle(Vector2(x * 12, -7 + 8 * flap), 3.0, Color("8a4f3c"))
			_part(Vector2(0, 0), Vector2(4, 10), Color("6b4a3c"))
		"sock":
			var c := Color.WHITE if white else Color("f0e2ea")
			_box(Rect2(-11, -26 - hop, 22, 36), INK, 8.0)
			_box(Rect2(-9, -24 - hop, 18, 32), c, 7.0)
			_box(Rect2(-9, -24 - hop, 18, 7), Color("e58aa6"), 3.0)
			_box(Rect2(-9, -4 - hop, 30, 14), c, 7.0)
			for x: float in [-3.0, 5.0]:
				draw_circle(Vector2(x, -10 - hop), 2.6, Color("d02a4a"))
		"boss":
			var c := Color.WHITE if white else Color("d8434f")
			var shake := Vector2(_luck.randf_range(-2, 2), _luck.randf_range(-2, 2)) if f.dash < 0.5 else Vector2.ZERO
			draw_set_transform(at + shake)
			_part(Vector2(0, 40), Vector2(60, 14), Color(0, 0, 0, 0.4))
			_part(Vector2(0, 0), Vector2(50, 44), INK)
			_part(Vector2(0, 0), Vector2(46, 40), c)
			_part(Vector2(-10, -14), Vector2(22, 12), c.lightened(0.3))
			var way: Vector2 = f.way
			draw_line(way * 40.0, way * 78.0, INK, 22.0)
			draw_line(way * 40.0, way * 76.0, Color("5a5a70"), 16.0)
			draw_line(way * 78.0 - way.orthogonal() * 26.0, way * 78.0 + way.orthogonal() * 26.0, INK, 14.0)
			for x: float in [-16.0, 16.0]:
				draw_circle(Vector2(x, -4), 9.0, Color("ffe14a"))
				draw_circle(Vector2(x, -4) + way * 3.0, 4.0, INK)


# --- Curtain climb --------------------------------------------------------

const HIGH := 4200.0  # points up to the rail
const COLUMN := Vector2(90, 550)


func _open_curtain() -> void:
	var steps := []
	var x := 320.0
	var y := 0.0
	steps.append({x = 320.0, y = 0.0, wide = 460.0, kind = "floor"})
	while y < HIGH:
		var hard := y / HIGH
		y += _luck.randf_range(52.0, 76.0 + 14.0 * hard)
		x = clampf(x + _luck.randf_range(-170.0, 170.0), COLUMN.x + 60, COLUMN.y - 60)
		var kind: String = "fold" if steps.size() % 4 == 0 else ("pin" if _luck.randf() < 0.25 + 0.3 * hard else "hem")
		steps.append({x = x, y = y, wide = {fold = 96.0, pin = 44.0, hem = 72.0}[kind], kind = kind, gone = 0.0, slide = _luck.randf_range(20.0, 50.0) * hard if kind == "hem" and _luck.randf() < 0.4 else 0.0, seed = _luck.randf() * 6.0})
	steps.append({x = 320.0, y = y + 60.0, wide = 460.0, kind = "rail", gone = 0.0, slide = 0.0, seed = 0.0})
	var crumbs := []
	for i in range(3, steps.size(), 3):
		crumbs.append(Vector2(steps[i].x + _luck.randf_range(-30, 30), steps[i].y + 26.0))
	state = {steps = steps, crumbs = crumbs, at = Vector2(320, 0), v = Vector2.ZERO, on = 0, jumps = 2, cam = 0.0, look = 5.0, eye = 0.0, beam = 320.0, seen = 0.0, hearts = 3, top = 0.0, face = 1.0, safe = false, hurt = 0.0}


func _step_x(step: Dictionary) -> float:
	return step.x + (sin(_t * 1.4 + step.seed) * step.slide if step.get("slide", 0.0) > 0.0 else 0.0)


func _curtain(dt: float, stick: Vector2, press: bool) -> void:
	var s := state
	s.hurt = maxf(0.0, s.hurt - dt)
	s.v.x = lerpf(s.v.x, stick.x * 190.0, minf(1.0, dt * 12.0))
	if absf(stick.x) > 0.2:
		s.face = signf(stick.x)
	if press and s.jumps > 0:
		s.v.y = 340.0 if s.jumps == 2 else 300.0
		s.jumps -= 1
		s.on = -1
		sound.emit("cloth", 1.6)
		_burst(Vector2(s.at.x, s.at.y), Color("fff0d8"), 5, 70.0)
	var before: float = s.at.y
	if s.on < 0:
		s.v.y -= 760.0 * dt
		s.at.y += s.v.y * dt
	else:
		var step: Dictionary = s.steps[s.on]
		s.at.x += _step_x(step) - s.get("was", _step_x(step))
		if absf(s.at.x - _step_x(step)) > step.wide / 2.0 + 5.0 or step.get("gone", 0.0) > 0.9:
			s.on = -1
			s.jumps = mini(s.jumps, 1)
			s.v.y = 0.0
		elif step.kind == "pin":
			step.gone += dt * 0.75  # it slips out under you
	s.at.x = clampf(s.at.x + s.v.x * dt, COLUMN.x + 10, COLUMN.y - 10)
	if s.on < 0 and s.v.y <= 0.0:
		for i in s.steps.size():
			var step: Dictionary = s.steps[i]
			if step.get("gone", 0.0) < 0.9 and before >= step.y - 0.01 and s.at.y <= step.y and absf(s.at.x - _step_x(step)) < step.wide / 2.0 + 5.0:
				s.at.y = step.y
				s.v.y = 0.0
				s.on = i
				s.jumps = 2
				sound.emit("pat", 1.2)
				break
	if s.on >= 0:
		s.was = _step_x(s.steps[s.on])
	for step: Dictionary in s.steps:
		if step.get("gone", 0.0) >= 0.9:
			step.gone += dt
			if step.gone > 3.5:
				step.gone = 0.0
	for i in range(s.crumbs.size() - 1, -1, -1):
		if s.crumbs[i].distance_to(s.at + Vector2(0, 14)) < 22.0:
			_burst(s.crumbs[i], Color("ffd36a"), 7)
			s.crumbs.remove_at(i)
			score += 15
			sound.emit("munch", 1.5)
	s.top = maxf(s.top, s.at.y)
	score = maxi(score, int(s.top / 10.0))
	s.cam = lerpf(s.cam, maxf(0.0, s.at.y - 110.0), minf(1.0, dt * 4.0))
	# Her eye wanders over the cloth. In a fold it finds nothing.
	s.look -= dt
	if s.look < 0.0 and s.eye < 1.0 and s.look > -4.2:
		s.eye = minf(1.0, s.eye + dt * 1.4)
		if s.look + dt >= 0.0:
			sound.emit("sniff", 0.8)
	elif s.look <= -4.2:
		s.eye = maxf(0.0, s.eye - dt * 1.6)
		if s.eye <= 0.0:
			s.look = _luck.randf_range(3.0, 6.0) * lerpf(1.0, 0.7, s.top / HIGH)
	if s.eye > 0.0:
		s.beam = move_toward(s.beam, s.at.x + sin(_t * 1.7) * 150.0, (60.0 + 50.0 * s.top / HIGH) * dt)
	s.safe = s.on >= 0 and s.steps[s.on].kind in ["fold", "floor", "rail"] and s.v.length() < 60.0
	var lit: bool = s.eye > 0.9 and absf(s.beam - s.at.x) < 46.0 and not s.safe
	s.seen = clampf(s.seen + (dt * 1.5 if lit else -dt * 0.8), 0.0, 1.0)
	if s.seen >= 1.0:
		_drop("She shook you off!")
		return
	if s.at.y < s.cam - 60.0 and s.at.y < s.top - 260.0:
		_drop("")
		return
	if s.on >= 0 and s.steps[s.on].kind == "rail":
		score += 100 * s.hearts
		_finish(true, 1.0)


func _drop(_why: String) -> void:
	var s := state
	s.hearts -= 1
	s.seen = 0.0
	_shake = 0.8
	sound.emit("slap", 0.8)
	_burst(s.at, Color("ff5c7a"), 16)
	if s.hearts <= 0:
		_finish(false, s.top / HIGH)
		return
	# Back onto the last fold you passed.
	for i in range(s.steps.size() - 1, -1, -1):
		if s.steps[i].kind in ["fold", "floor"] and s.steps[i].y <= maxf(0.0, s.top - 40.0):
			s.on = i
			s.at = Vector2(_step_x(s.steps[i]), s.steps[i].y)
			s.was = s.at.x
			s.v = Vector2.ZERO
			s.jumps = 2
			s.hurt = 1.5
			s.eye = 0.0
			s.look = 3.0
			return


func _draw_curtain() -> void:
	var s := state
	var up: float = s.cam
	var share := clampf(up / HIGH, 0.0, 1.0)
	# The window: night at the bottom of the run, dawn at the rail.
	_fade(Rect2(0, 0, 640, 360), Color("1a1440").lerp(Color("ff9ab0"), share), Color("3a2a6e").lerp(Color("ffe0a8"), share))
	for i in 30:
		var star := Vector2(fposmod(i * 97.3, 640.0), fposmod(i * 53.7 + up * 0.08, 360.0))
		draw_circle(star, 1.0 + (i % 3) * 0.5, Color(1, 1, 1, (0.5 + 0.4 * sin(_t * 2.0 + i)) * (1.0 - share)))
	draw_circle(Vector2(585, 90 + up * 0.03), 26.0, Color("fff6d8"))
	draw_circle(Vector2(575, 84 + up * 0.03), 23.0, Color("2a1f58").lerp(Color("ffc0b0"), share))
	var shake := Vector2(_luck.randf_range(-1, 1), _luck.randf_range(-1, 1)) * _shake * 8.0
	# The cloth hangs in waves.
	for i in 24:
		var x := COLUMN.x + (COLUMN.y - COLUMN.x) * i / 24.0
		var wave := sin(i * 1.05 + _t * 0.6) * 0.5 + 0.5
		draw_rect(Rect2(x + shake.x, 0, (COLUMN.y - COLUMN.x) / 24.0 + 1.0, 360), Color("a83a6e").lerp(Color("e0709a"), wave))
	for n in 8:
		for i in 6:
			var p := Vector2(COLUMN.x + 40 + 76 * i + (38 if n % 2 == 0 else 0), fposmod(n * 60.0 + up, 480.0) - 60.0)
			draw_circle(p, 7.0, Color("ffd0e0", 0.35))
	var place := func(p: Vector2) -> Vector2: return Vector2(p.x, 320.0 - (p.y - up)) + shake
	for step: Dictionary in s.steps:
		var p: Vector2 = place.call(Vector2(_step_x(step), step.y))
		if p.y < -30 or p.y > 400 or step.get("gone", 0.0) >= 0.9:
			continue
		var r := Rect2(p.x - step.wide / 2.0, p.y, step.wide, 12)
		match step.kind:
			"floor", "rail":
				_box(Rect2(COLUMN.x - 20, p.y, COLUMN.y - COLUMN.x + 40, 18), Color("d8a85a"), 8.0)
				draw_rect(Rect2(COLUMN.x - 14, p.y + 3, COLUMN.y - COLUMN.x + 28, 3), Color("ffe0a0"))
			"fold":
				# Deep enough to stand in the dark.
				_box(Rect2(r.position.x - 5, p.y - 52, step.wide + 10, 62), Color("5c1c44"), 14.0)
				_box(Rect2(r.position.x, p.y - 46, step.wide, 50), Color("3a1030"), 10.0)
				_box(r, Color("ff9ec0"), 5.0)
			"pin":
				var sag: float = step.gone * 14.0
				draw_line(r.position + Vector2(0, 5), r.position + Vector2(step.wide, 5 + sag), INK, 9.0)
				draw_line(r.position + Vector2(0, 5), r.position + Vector2(step.wide, 5 + sag), Color("e6eefc"), 5.0)
				_ball(r.position + Vector2(0, 5), 8.0, Color("4fd8c0"))
			_:
				_box(r.grow(2.0), INK, 6.0)
				_box(r, Color("ffd0e0"), 5.0)
				for n in int(step.wide / 12.0):
					draw_line(r.position + Vector2(5 + 12 * n, 6), r.position + Vector2(11 + 12 * n, 6), Color("c84b7a"), 2.0)
	for c: Vector2 in s.crumbs:
		var p: Vector2 = place.call(c) + Vector2(0, 3.0 * sin(_t * 4.0 + c.x))
		if p.y > -20 and p.y < 380:
			_ball(p, 7.0, Color("f0b45c"))
			draw_circle(p + Vector2(-2, -2), 2.4, Color("ffe6b0"))
	# Her, outside, as large as the window.
	if s.eye > 0.0:
		var middle := Vector2(s.beam, 40.0 - 90.0 * (1.0 - s.eye))
		draw_colored_polygon(PackedVector2Array([middle + Vector2(-14, 0), middle + Vector2(14, 0), Vector2(s.beam + 52, 360), Vector2(s.beam - 52, 360)]), Color(1.0, 0.95, 0.6, 0.24 * s.eye))
		_blob(middle, Vector2(74, 40), Color("fff8f2"), 5.0)
		_blob(middle + Vector2(0, 6), Vector2(27, 27), Color("5fae7a"), 2.0)
		draw_circle(middle + Vector2(0, 8), 13.0 - 5.0 * s.seen, INK)
		draw_circle(middle + Vector2(-9, -3), 5.0, Color.WHITE)
		for i in 7:
			var a := PI + PI * (i + 0.5) / 7.0
			var lash := Vector2(cos(a) * 76.0, sin(a) * 42.0)
			draw_line(middle + lash, middle + lash * 1.24, INK, 5.0)
	if s.hurt <= 0.0 or int(_t * 16.0) % 2 == 0:
		_you(place.call(s.at), 0.9, _t * 12.0 if s.on >= 0 and absf(s.v.x) > 20.0 else 0.6, s.face)
	draw_set_transform(Vector2(0, 320.0 + up) + shake, 0.0, Vector2(1, -1))
	_draw_bits()
	draw_set_transform(Vector2.ZERO)
	if s.seen > 0.0:
		_bar(Rect2(s.at.x - 30, 320.0 - (s.at.y - up) - 62, 60, 7), s.seen, Color("ff4f4a"), "")
	for i in 3:
		_you(Vector2(24 + 26 * i, 346), 0.55, 0.6, 1.0, 1.0 if i < s.hearts else 0.25)
	_bar(Rect2(612, 40, 10, 280), -share, Color("ffe14a"), "")
	_text(Vector2(590, 28), str(score), 18, Color("fff6d8"))


# --- Drawing --------------------------------------------------------------

func _text(at: Vector2, text: String, size := 16, color := Color.WHITE, middle := true) -> void:
	for line in text.split("\n"):
		var x := at.x - (_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0 if middle else 0.0)
		draw_string_outline(_font, Vector2(x, at.y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 4), INK)
		draw_string(_font, Vector2(x, at.y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		at.y += size * 1.35


func _fade(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top, top, bottom, bottom]))


func _box(r: Rect2, color: Color, corner: float) -> void:
	corner = minf(corner, minf(r.size.x, r.size.y) / 2.0 - 0.1)
	var points := PackedVector2Array()
	for c: Array in [[r.position + Vector2(corner, corner), PI], [Vector2(r.end.x - corner, r.position.y + corner), 1.5 * PI], [r.end - Vector2(corner, corner), 0.0], [Vector2(r.position.x + corner, r.end.y - corner), 0.5 * PI]]:
		for i in 5:
			points.append(c[0] + Vector2.from_angle(c[1] + i * PI / 8.0) * corner)
	draw_colored_polygon(points, color)


func _oval(at: Vector2, half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		out.append(at + Vector2.from_angle(TAU * i / 20.0) * half)
	return out


## An oval that keeps whatever transform is set.
func _part(at: Vector2, half: Vector2, color: Color) -> void:
	draw_colored_polygon(_oval(at, half), color)


func _blob(at: Vector2, half: Vector2, color: Color, line := 2.0) -> void:
	if half.x < 0.5 or half.y < 0.5:
		return
	if line > 0.0:
		_part(at, half + Vector2(line, line), INK)
	_part(at, half, color)


func _ball(at: Vector2, radius: float, color: Color) -> void:
	draw_circle(at, radius + maxf(1.0, radius * 0.14), INK)
	draw_circle(at, radius, color)


## Filled from the left, or from below for a negative share.
func _bar(r: Rect2, share: float, color: Color, what: String) -> void:
	_box(r.grow(3.0), INK, 6.0)
	draw_rect(r, Color("4a3a68"))
	if share < 0.0:
		draw_rect(Rect2(r.position + Vector2(0, r.size.y * (1.0 + share)), Vector2(r.size.x, -r.size.y * share)), color)
	else:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(share, 0.0, 1.0), r.size.y)), color)
	if what != "":
		_text(Vector2(r.get_center().x, r.position.y - 6), what, 11)


func _draw_bits() -> void:
	for b in _bits:
		draw_circle(b.at, b.size * minf(1.0, b.left * 4.0), b.color)


## Somebody small with light blue hair. `at` is between the feet.
func _you(at: Vector2, size: float, going: float, face: float, seen := 1.0) -> void:
	var dim := func(c: String) -> Color: return Color(c, seen)
	for side: float in [-1.0, 1.0]:
		var foot := at + Vector2(side * 3.5 + sin(going + side * 1.57) * 5.0, -1.5 - maxf(0.0, cos(going + side * 1.57)) * 3.0) * size
		draw_line(at + Vector2(side * 3.0, -13) * size, foot, dim.call("f4e6ff"), 4.0 * size)
		draw_circle(foot, 3.2 * size, dim.call("3a2f6e"))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -11) * size, at + Vector2(8, -11) * size, at + Vector2(5, -25) * size, at + Vector2(-5, -25) * size]), dim.call("6a4fd0"))
	draw_circle(at + Vector2(-face * 4.0, -30) * size, 10.5 * size, dim.call("8fb0ff"))
	draw_line(at + Vector2(-face * 9.0, -28) * size, at + Vector2(-face * (14.0 + 2.0 * sin(_t * 6.0)), -14) * size, dim.call("8fb0ff"), 5.0 * size)
	draw_circle(at + Vector2(face * 1.0, -31) * size, 8.6 * size, dim.call("ffe2d2"))
	draw_circle(at + Vector2(face * 0.5, -37) * size, 6.0 * size, dim.call("a8c4ff"))
	for x: float in [0.5, 5.5]:
		draw_circle(at + Vector2(face * x, -30) * size, 1.6 * size, dim.call("2a1f58"))


func _draw() -> void:
	match now:
		MENU: _draw_menu()
		DRIFT: _draw_drift()
		DUST: _draw_dust()
		CURTAIN: _draw_curtain()
	if now == DRIFT:
		_draw_bits()
	if now != MENU and _t < 3.2 and done == 0.0:
		var a := clampf((3.2 - _t) * 2.0, 0.0, 1.0)
		draw_rect(Rect2(0, 118, 640, 108), Color(0.08, 0.04, 0.16, 0.75 * a))
		_text(Vector2(320, 148), NAMES[now], 24, Color(TONES[now], a))
		_text(Vector2(320, 172), ABOUT[now], 13, Color(1, 1, 1, a))
	if done > 0.0:
		var a := minf(1.0, done * 2.0)
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.06, 0.02, 0.12, 0.72 * a))
		_text(Vector2(320, 130), "YOU MADE IT!" if _won else "SO CLOSE", 44, Color("ffe14a") if _won else Color("ff8fb8"))
		_text(Vector2(320, 180), "%d points" % score, 26)
		_text(Vector2(320, 212), "NEW RECORD" if _record else "best %d" % best[now - 1], 16, Color("5fe8d0"))
		if _won:
			_text(Vector2(320, 240), "+1 bead for the market", 14, Color("8fd0ff"))
		if done > 0.8:
			_text(Vector2(320, 290), "Button: on", 14, Color(1, 1, 1, 0.6 + 0.4 * sin(_t * 5.0)))


func _draw_menu() -> void:
	_fade(Rect2(Vector2.ZERO, SIZE), Color("1c1038"), Color("5a1f6e"))
	# A floor of neon lines that runs toward you.
	for i in 12:
		var y := 230.0 + 130.0 * pow(fposmod(i / 12.0 + _t * 0.06, 1.0), 2.2)
		draw_line(Vector2(0, y), Vector2(640, y), Color("ff5cc8", (y - 226.0) / 130.0 * 0.8), 1.5)
	for i in 21:
		draw_line(Vector2(320 + (i - 10) * 22, 230), Vector2(320 + (i - 10) * 120, 360), Color("ff5cc8", 0.4), 1.5)
	draw_circle(Vector2(320, 210), 70.0, Color("ffb05c"))
	for i in 5:
		draw_rect(Rect2(240, 192 + 13 * i, 160, 3 + i), Color("4a1a62"))
	draw_rect(Rect2(0, 230, 640, 2), Color("ff9ae0"))
	_text(Vector2(320, 52), "POCKET STAR", 40, Color("ffffff"))
	_text(Vector2(320, 74), "nobody but you knows that it works", 12, Color("d8b8ff"))
	for i in 3:
		var on := chosen == i + 1
		var r := Rect2(28 + 200 * i, 104, 184, 116)
		if on:
			r = r.grow(5.0 + 1.5 * sin(_t * 5.0))
		_box(r.grow(4.0), TONES[i + 1] if on else INK, 16.0)
		_box(r, Color("2a1f4e"), 13.0)
		var m := r.get_center() + Vector2(0, -12)
		match i:
			0:
				draw_colored_polygon(PackedVector2Array([m + Vector2(-70, 38), m + Vector2(70, 38), m + Vector2(12, -26), m + Vector2(-12, -26)]), Color("e7c8a0"))
				draw_line(m + Vector2(0, 34), m + Vector2(0, -24), Color.WHITE, 2.0)
				_box(Rect2(m + Vector2(-20, 8), Vector2(40, 18)), Color("ff4f7a"), 6.0)
				_box(Rect2(m + Vector2(-13, -3), Vector2(26, 13)), Color("ff8fa8"), 5.0)
			1:
				for n in 6:
					var a := TAU * n / 6.0 + _t * 0.4
					draw_circle(m + Vector2(cos(a) * 54, sin(a) * 28 + 4), 9.0, Color("a99cc4"))
					draw_circle(m + Vector2(cos(a) * 54 - 3, sin(a) * 28 + 3), 1.8, INK)
					draw_circle(m + Vector2(cos(a) * 54 + 3, sin(a) * 28 + 3), 1.8, INK)
				_you(m + Vector2(0, 24), 0.9, _t * 8.0, 1.0)
			2:
				for n in 9:
					draw_rect(Rect2(m + Vector2(-72 + 16 * n, -34), Vector2(16, 76)), Color("a83a6e") if n % 2 == 0 else Color("d0608e"))
				_blob(m + Vector2(30, -14), Vector2(26, 15), Color("fff8f2"), 3.0)
				draw_circle(m + Vector2(30, -12), 8.0, Color("5fae7a"))
				draw_circle(m + Vector2(30, -12), 4.0, INK)
				_you(m + Vector2(-30, 34), 0.8, _t * 5.0, 1.0)
		_text(Vector2(r.get_center().x, r.end.y - 9), NAMES[i + 1], 14, Color.WHITE if on else Color("b8a8d8"))
	_box(Rect2(96, 242, 448, 54), Color(INK, 0.82), 12.0)
	_text(Vector2(320, 262), ABOUT[chosen].get_slice("\n", 0), 15, Color("ffe9f6"))
	_text(Vector2(320, 286), "best %d" % best[chosen - 1], 13, Color("5fe8d0"))
	_text(Vector2(320, 336), "Hold the controller. Stick: choose. Button: play", 12, Color("d8b8ff"))
