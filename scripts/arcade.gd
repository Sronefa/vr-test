class_name Arcade
extends Node2D
## The three games on the console, drawn on a screen of 192 by 144. It knows nothing about
## the dollhouse: it gets a stick and a button, and tells when you win or lose.

signal ended(won: bool, share: float)  # `share` is how far you got, 0 to 1
signal sound(what: String, pitch: float)

enum Game { MENU, RUN, RAIN, WAKE }
const SIZE := Vector2(192, 144)
const NAMES := ["", "CRUMB RUN", "SHOE RAIN", "DON'T WAKE HER"]
const HOW := ["", "Button: jump", "Stick: get out of the way", "Stick: walk. Freeze when she looks"]
const GOAL := [0, 20, 30, 3]  # brooms, shoes and beds until you have won
const GROUND := 112.0
const INK := Color("201828")

var now := Game.MENU
var chosen := 1
var score := 0
var best := [0, 0, 0, 0]
var you := Vector2(40, GROUND)
var eye := 0.0  # how far hers is open
var things: Array[Vector3] = []  # brooms: x and height; shoes: x, y and speed
var _up := 0.0
var _time := 0.0
var _next := 1.2
var _moved := false  # the stick has been let go of since the last choice
var _watching := 0  # 0 asleep, 1 about to wake, 2 awake
var _for := 2.0
var _message := ""
var _message_for := 0.0
var _luck := RandomNumberGenerator.new()


func open(game: int) -> void:
	now = game as Game
	score = 0
	things.clear()
	_time = 0.0
	_next = 1.2
	_up = 0.0
	eye = 0.0
	_watching = 0
	_for = 2.5
	you = [Vector2(96, GROUND), Vector2(40, GROUND), Vector2(96, 126), Vector2(12, 122)][now]
	if now != Game.MENU:
		say(HOW[now], 2.2)
	queue_redraw()


func say(text: String, seconds: float) -> void:
	_message = text
	_message_for = seconds


func step(dt: float, stick: Vector2, press: bool) -> void:
	_time += dt
	_message_for -= dt
	match now:
		Game.MENU: _menu(stick, press)
		Game.RUN: _run(dt, press)
		Game.RAIN: _rain(dt, stick)
		Game.WAKE: _wake(dt, stick)
	queue_redraw()


func _point() -> void:
	score += 1
	best[now] = maxi(best[now], score)
	if score >= GOAL[now]:
		_end(true)


func _end(won: bool) -> void:
	var share: float = float(score) / GOAL[now]
	things.clear()
	ended.emit(won, share)


func _menu(stick: Vector2, press: bool) -> void:
	if absf(stick.y) < 0.3:
		_moved = false
	elif not _moved and absf(stick.y) > 0.6:
		_moved = true
		chosen = posmod(chosen - 1 - int(signf(stick.y)), 3) + 1
		sound.emit("pat", 1.6)
	if press and _time > 0.3:
		sound.emit("pop", 1.2)
		open(chosen)


## Brooms come faster and faster.
func _run(dt: float, press: bool) -> void:
	var speed := 72.0 + 3.2 * score
	if press and you.y >= GROUND:
		_up = 165.0
		sound.emit("pop", 1.5)
	_up -= 430.0 * dt
	you.y = minf(GROUND, you.y - _up * dt)
	if you.y >= GROUND:
		_up = 0.0
	_next -= dt
	if _next <= 0.0:
		_next = _luck.randf_range(1.05, 1.9) * lerpf(1.0, 0.72, score / 20.0)
		things.append(Vector3(204, _luck.randf_range(12.0, 19.0), 0))
	for i in range(things.size() - 1, -1, -1):
		things[i].x -= speed * dt
		if absf(things[i].x - you.x) < 9.0 and you.y > GROUND - things[i].y:
			_end(false)
			return
		if things[i].x < you.x - 12.0 and things[i].z == 0.0:
			things[i].z = 1.0
			_point()
			if things.is_empty():
				return
		if things[i].x < -20.0:
			things.remove_at(i)


## A shadow shows where the next shoe comes down.
func _rain(dt: float, stick: Vector2) -> void:
	you.x = clampf(you.x + stick.x * 95.0 * dt, 8.0, 184.0)
	_next -= dt
	if _next <= 0.0:
		_next = lerpf(1.15, 0.55, minf(1.0, score / 30.0))
		# Every other one is meant for you.
		var x := you.x + _luck.randf_range(-14.0, 14.0) if _luck.randf() < 0.5 else _luck.randf_range(14.0, 178.0)
		things.append(Vector3(clampf(x, 14.0, 178.0), -34.0, 62.0 + 2.2 * score))
	for i in range(things.size() - 1, -1, -1):
		things[i].z += 85.0 * dt
		things[i].y += things[i].z * dt
		if things[i].y > 112.0 and things[i].y < 130.0 and absf(things[i].x - you.x) < 17.0:
			_end(false)
			return
		if things[i].y >= 128.0:
			things.remove_at(i)
			sound.emit("thud", 1.8)
			_point()
			if things.is_empty():
				return


## Three times past her face. She twitches before she looks.
func _wake(dt: float, stick: Vector2) -> void:
	_for -= dt
	if _for <= 0.0:
		_watching = (_watching + 1) % 3
		_for = [_luck.randf_range(1.3, 3.2) * (1.0 - 0.18 * score), 0.6 - 0.08 * score, _luck.randf_range(1.0, 2.0)][_watching]
		if _watching == 1:
			sound.emit("sniff", 1.4)
	eye = move_toward(eye, [0.0, 0.12, 1.0][_watching], dt * 6.0)
	var going := absf(stick.x) > 0.25
	if going and _watching == 2 and eye > 0.75:
		_end(false)
		return
	if going:
		you.x += signf(stick.x) * 21.0 * dt
	you.x = maxf(8.0, you.x)
	if you.x > 184.0:
		you.x = 12.0
		_point()


# --- Drawing --------------------------------------------------------------

func _text(at: Vector2, text: String, size := 10, color := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _blob(at: Vector2, half: Vector2, color: Color, line := 1.5) -> void:
	draw_set_transform(at, 0.0, half)
	if line > 0.0:
		draw_circle(Vector2.ZERO, 1.0 + line / minf(half.x, half.y), INK)
	draw_circle(Vector2.ZERO, 1.0, color)
	draw_set_transform(Vector2.ZERO)


func _crumb(at: Vector2, size: float, going: float) -> void:
	for s: float in [-1.0, 1.0]:
		var foot := at + Vector2(s * 3.0 + sin(going + s * 1.57) * 5.0, 0) * size
		draw_line(at + Vector2(s * 3.0, -7.0) * size, foot, INK, 2.0 * size)
		_blob(foot + Vector2(1, -0.5) * size, Vector2(3.4, 2.0) * size, Color("ce2830"), 0.8)
	_blob(at + Vector2(0, -13) * size, Vector2(9, 8) * size, Color("ecb864"), 1.4)
	for s: float in [-1.0, 1.0]:
		_blob(at + Vector2(1.5 + s * 3.2, -15) * size, Vector2(2.4, 3.2) * size, Color.WHITE, 0.6)
		draw_circle(at + Vector2(2.3 + s * 3.2, -14.6) * size, 1.2 * size, INK)


func _draw() -> void:
	match now:
		Game.MENU: _draw_menu()
		Game.RUN: _draw_run()
		Game.RAIN: _draw_rain()
		Game.WAKE: _draw_wake()
	if now != Game.MENU:
		_text(Vector2(96, 14), "%d / %d" % [score, GOAL[now]], 10, Color("fff0a0"))
	if _message_for > 0.0:
		_text(Vector2(96, 64), _message, 10)


func _draw_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("3a2266"))
	for i in 8:
		var x := fposmod(i * 27.0 + _time * 9.0, 216.0) - 12.0
		draw_line(Vector2(x, 0), Vector2(x - 40, 144), Color("4a2f80"), 7.0)
	_text(Vector2(96, 27), "TINY STATION", 19, Color("ff9ecb"))
	for i in range(1, 4):
		var y := 40.0 + 21.0 * i
		if i == chosen:
			draw_rect(Rect2(22, y - 13, 148, 18), Color("ff5c9a"))
		_text(Vector2(96, y), NAMES[i] + ("   best %d" % best[i] if best[i] > 0 else ""), 11)
	_crumb(Vector2(17, 136), 1.0, _time * 8.0)
	_text(Vector2(104, 134), "Button: start", 9, Color("d8c8ff"))


func _draw_run() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("7ad0ec"))
	for i in 5:
		var x := fposmod(i * 52.0 - _time * 10.0, 260.0) - 34.0
		_blob(Vector2(x, 34 + 8 * (i % 2)), Vector2(17, 7), Color("f0faff"), 0.0)
	draw_rect(Rect2(0, GROUND, 192, 40), Color("f0d682"))
	for i in 6:
		var x := fposmod(i * 40.0 - _time * (72.0 + 3.2 * score), 240.0) - 24.0
		draw_line(Vector2(x, 126), Vector2(x + 15, 126), Color("ceaa5c"), 3.0)
	for b in things:
		var top := GROUND - b.y
		draw_line(Vector2(b.x, top + 3), Vector2(b.x + 16, top - 34), INK, 5.0)
		draw_line(Vector2(b.x, top + 3), Vector2(b.x + 16, top - 34), Color("c4824a"), 3.0)
		draw_colored_polygon([Vector2(b.x - 6, top - 1), Vector2(b.x + 6, top - 1), Vector2(b.x + 10, GROUND + 1), Vector2(b.x - 10, GROUND + 1)], INK)
		draw_colored_polygon([Vector2(b.x - 5, top), Vector2(b.x + 5, top), Vector2(b.x + 8, GROUND), Vector2(b.x - 8, GROUND)], Color("e85c5c"))
	_crumb(you, 1.0, _time * 16.0 if you.y >= GROUND else 1.0)


func _draw_rain() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("2a2140"))
	draw_rect(Rect2(0, 118, 192, 26), Color("8a5a44"))
	for i in 5:
		draw_line(Vector2(i * 48.0, 118), Vector2(i * 60.0 - 24, 144), Color("6d4435"), 2.0)
	for s in things:
		var near := clampf((s.y + 34.0) / 160.0, 0.15, 1.0)
		_blob(Vector2(s.x, 128), Vector2(17, 4) * near, Color(0.08, 0.04, 0.1, 0.75), 0.0)
	_crumb(you, 0.85, you.x * 0.35)
	for s in things:
		var at := Vector2(s.x, s.y)
		draw_colored_polygon([at + Vector2(-15, -26), at + Vector2(-3, -26), at + Vector2(1, -11), at + Vector2(16, -8), at + Vector2(16, 1), at + Vector2(-15, 1)], INK)
		draw_colored_polygon([at + Vector2(-13, -24), at + Vector2(-5, -24), at + Vector2(-1, -9), at + Vector2(14, -6), at + Vector2(14, -3), at + Vector2(-13, -3)], Color("7a5cc8"))
		draw_rect(Rect2(at + Vector2(-13, -3), Vector2(27, 3)), Color("f0e2ce"))


func _draw_wake() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("171433"))
	_blob(Vector2(152, 26), Vector2(9, 9), Color("ffe9a8"), 0.0)
	# Her face on the pillow, as wide as the screen.
	draw_rect(Rect2(0, 96, 192, 48), Color("d9d2f2"))
	_blob(Vector2(96, 78), Vector2(74, 46), Color("5a3f9c"))
	_blob(Vector2(96, 84), Vector2(56, 38), Color("f6d8c6"))
	draw_colored_polygon([Vector2(38, 80), Vector2(50, 46), Vector2(96, 36), Vector2(142, 46), Vector2(154, 80), Vector2(128, 58), Vector2(104, 66), Vector2(84, 56), Vector2(64, 66)], Color("6c4db4"))
	for s: float in [-1.0, 1.0]:
		var at := Vector2(96 + s * 25, 80)
		if eye > 0.05:
			_blob(at, Vector2(12, 9.0 * eye + 0.5), Color.WHITE, 1.2)
			_blob(at + Vector2(clampf((you.x - at.x) * 0.06, -5, 5), 2.0 * eye), Vector2(4.5, 7.0 * eye), Color("c22a5a"), 0.0)
		else:
			draw_arc(at, 11, 0.35, PI - 0.35, 12, INK, 2.5)
	draw_arc(Vector2(96, 98), 9, 0.3, PI - 0.3, 10, INK, 2.0)
	if _watching == 0:
		for i in 3:
			var t := fposmod(_time * 0.4 + i * 0.33, 1.0)
			_text(Vector2(150 + 14 * t, 56 - 34 * t), "z", 8 + int(6 * t))
	_blob(Vector2(96, 142), Vector2(130, 18), Color("8f7ad0"))
	_crumb(you + Vector2(0, 5), 0.8, you.x * 0.7)
