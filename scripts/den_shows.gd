class_name DenShows
extends Node2D
## What is on in the mouse hole. Drawn in 640 by 360 points, each show in its own style. It
## runs whether you watch or not, and starts again when it is over.

const NAMES := ["THE BIG CRUMB", "LIFE UNDER THE FRIDGE", "THE LATE SHOE"]
const TONES := [Color("ffb878"), Color("6fb8ff"), Color("b8bcd0")]
const READS := 5.0  # seconds for each line
const LINES := [
	["Crumb had one dream: the table top.", "\"They say nobody ever came back.\"", "\"Then nobody will be waiting.\"", "The broom never sleeps. Neither does he.", "Next time: the sugar bowl."],
	["Deep below, where the light ends...", "...the dust bunny looks for a mate.", "It has waited eleven months.", "A lost pea. Food for a whole winter.", "And then, the big one. The mop.", "Few have seen it and lived."],
	["It was a night like any other. Wet.", "She left at eight. The shoe stayed.", "\"Who are you?\" \"I am what is in it.\"", "He should not have looked inside.", "He looked inside."],
]
const INK := Color("120c20")

var now := 0
var _t := 0.0
var _font: Font = ThemeDB.fallback_font


func open(which: int) -> void:
	now = which


func tint() -> Color:
	return TONES[now]


func step(dt: float) -> void:
	_t = fmod(_t + dt, 3600.0)
	queue_redraw()


func _draw() -> void:
	match now:
		0: _crumb_film()
		1: _fridge()
		2: _late()
	var lines: Array = LINES[now]
	var line: String = lines[int(_t / READS) % lines.size()]
	var wide := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string_outline(_font, Vector2(320 - wide / 2.0, 338), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, INK)
	draw_string(_font, Vector2(320 - wide / 2.0, 338), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("fff8e8"))
	var show := clampf(3.0 - fmod(_t, 60.0), 0.0, 1.0)
	if show > 0.0:
		draw_string(_font, Vector2(24, 40), NAMES[now], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, show))


func _fade(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top, top, bottom, bottom]))


func _oval(at: Vector2, half: Vector2, color: Color, turn := 0.0) -> void:
	var points := PackedVector2Array()
	for i in 24:
		points.append(at + (Vector2.from_angle(TAU * i / 24.0) * half).rotated(turn))
	draw_colored_polygon(points, color)


## Hills of furniture in the evening sun, in five layers that pass at their own speed.
func _crumb_film() -> void:
	var dusk := 0.5 + 0.5 * sin(_t * 0.05)
	_fade(Rect2(0, 0, 640, 360), Color("4a3a8e").lerp(Color("2a2058"), dusk), Color("ffb06a").lerp(Color("ff7f8a"), dusk))
	draw_circle(Vector2(470, 190), 74.0, Color("ffd98a", 0.25))
	draw_circle(Vector2(470, 190), 52.0, Color("fff0c0"))
	for layer in 4:
		var tone := Color("a85a7e").lerp(Color("33204e"), layer / 3.0)
		var ground := 210.0 + 24.0 * layer
		var speed := 6.0 * pow(2.1, layer)
		var gap := 210.0 - 20.0 * layer
		var from := int(_t * speed / gap)
		draw_rect(Rect2(0, ground + 20, 640, 200), tone)
		for i in range(from - 1, from + 6):
			var x := i * gap - _t * speed
			match posmod(i * 7 + layer * 3, 5):
				0:  # a chair
					draw_rect(Rect2(x, ground - 60, 70, 10), tone)
					draw_rect(Rect2(x, ground - 130, 10, 160), tone)
					draw_rect(Rect2(x + 60, ground - 60, 10, 90), tone)
				1:  # a bottle
					draw_rect(Rect2(x + 10, ground - 70, 34, 100), tone)
					draw_rect(Rect2(x + 20, ground - 110, 14, 50), tone)
				2:
					_oval(Vector2(x + 40, ground + 14), Vector2(90, 40), tone)
				3:  # books, leaning
					for n in 4:
						draw_colored_polygon(PackedVector2Array([Vector2(x + 18 * n, ground + 30), Vector2(x + 14 + 18 * n, ground + 30), Vector2(x + 22 + 18 * n, ground - 50 - 9 * (n % 3)), Vector2(x + 8 + 18 * n, ground - 50 - 9 * (n % 3))]), tone)
				4:
					draw_rect(Rect2(x, ground - 30, 90, 60), tone)
					draw_circle(Vector2(x + 45, ground - 40), 20, tone)
	draw_rect(Rect2(0, 292, 640, 70), Color("241638"))
	for i in 14:
		var x := fposmod(i * 50.0 - _t * 120.0, 700.0) - 30.0
		draw_line(Vector2(x, 300 + (i * 13) % 26), Vector2(x + 24, 300 + (i * 13) % 26), Color("4a3060"), 2.0)
	# Crumb himself, with a cape made of a chewing gum wrapper.
	var hop := absf(sin(_t * 7.0))
	var at := Vector2(230 + 20 * sin(_t * 0.7), 290 - 12 * hop)
	_oval(Vector2(at.x, 294), Vector2(28 - 6 * hop, 5), Color(0, 0, 0, 0.35))
	for i in 6:
		var a := i / 5.0
		draw_line(at + Vector2(-8, -30 + 4 * i), at + Vector2(-56 - 6 * sin(_t * 9.0 + i), -34 + 5 * i + 8 * sin(_t * 8.0 + i * 0.6)), Color("e8405a").lerp(Color("ff8f9a"), a), 7.0)
	for side: float in [-1.0, 1.0]:
		var foot := at + Vector2(side * 6 + 14 * sin(_t * 14.0 + side * 1.57), 4)
		draw_line(at + Vector2(side * 6, -14), foot, INK, 5.0)
		_oval(foot + Vector2(3, 0), Vector2(9, 5), Color("ce2830"))
	_oval(at + Vector2(0, -28), Vector2(27, 24), INK)
	_oval(at + Vector2(0, -28), Vector2(24, 21), Color("f0b45c"))
	_oval(at + Vector2(-8, -36), Vector2(10, 7), Color("ffd98a"))
	for x: float in [5.0, 15.0]:
		_oval(at + Vector2(x, -32), Vector2(5, 7), Color.WHITE)
		draw_circle(at + Vector2(x + 2, -31), 2.8, INK)
	draw_line(at + Vector2(1, -42), at + Vector2(9, -39), INK, 2.5)
	draw_line(at + Vector2(12, -39), at + Vector2(20, -43), INK, 2.5)
	# Behind him, always.
	var near := 20.0 + 26.0 * sin(_t * 0.9)
	draw_line(Vector2(near - 60, 40), Vector2(near + 20, 230), Color("6b4430"), 12.0)
	for i in 9:
		draw_line(Vector2(near + 8 + 3 * i, 226), Vector2(near - 22 + 12 * i + 6 * sin(_t * 11.0), 300), Color("d8b070"), 6.0)
	draw_rect(Rect2(near - 2, 214, 48, 16), Color("c8433f"))


## Blue and slow, with a torch that looks for something.
func _fridge() -> void:
	_fade(Rect2(0, 0, 640, 360), Color("081420"), Color("143448"))
	draw_rect(Rect2(0, 0, 640, 60), Color("050c14"))
	for i in 16:
		draw_rect(Rect2(i * 42 + 6, 60, 20, 8), Color("050c14"))
	var beam := Vector2(320 + 170 * sin(_t * 0.23), 236)
	draw_colored_polygon(PackedVector2Array([Vector2(beam.x * 0.6 + 60, 0), Vector2(beam.x * 0.6 + 90, 0), beam + Vector2(130, 60), beam + Vector2(-130, 60)]), Color("9fd8ff", 0.10))
	_oval(beam + Vector2(0, 58), Vector2(140, 22), Color("9fd8ff", 0.16))
	for i in 40:
		var p := Vector2(fposmod(i * 83.0 + _t * (4 + i % 5), 640.0), 70 + fposmod(i * 47.0 + 9 * sin(_t * 0.4 + i), 230.0))
		draw_circle(p, 0.8 + 0.5 * (i % 3), Color("cfeaff", 0.3 + 0.3 * sin(_t + i)))
	draw_rect(Rect2(0, 296, 640, 64), Color("0c2030"))
	for i in 9:
		_oval(Vector2(i * 82 + 10, 300), Vector2(46, 9 + 3 * (i % 3)), Color("122c40"))
	# A pea, a hairpin and a magnet that fell down in spring.
	draw_circle(Vector2(520, 284), 17, Color("4f9a4a"))
	draw_circle(Vector2(514, 278), 5, Color("9fe08a"))
	draw_arc(Vector2(110, 286), 13, PI * 0.5, PI * 1.5, 12, Color("8a94a8"), 4.0)
	draw_line(Vector2(110, 273), Vector2(180, 273), Color("8a94a8"), 4.0)
	draw_line(Vector2(110, 299), Vector2(180, 296), Color("8a94a8"), 4.0)
	for who in 2:
		var turn := fmod(_t + who * 14.0, 40.0)
		var x := 200.0 + who * 170.0 + 40.0 * sin(turn * 0.35)
		var hop := maxf(0.0, sin(_t * 2.4 + who * 2.0)) * 9.0
		var size := 1.0 - 0.2 * who
		var c := Vector2(x, 280 - hop)
		_oval(Vector2(x, 298), Vector2(32, 5) * size, Color(0, 0, 0, 0.4))
		for i in 26:
			var a := TAU * i / 26.0
			var out := Vector2(cos(a) * 30, sin(a) * 23) * size
			draw_line(c + out * 0.6, c + out * (1.15 + 0.12 * sin(_t * 3.0 + i * 2.1)), Color("8aa0b8", 0.8), 2.0)
		_oval(c, Vector2(27, 21) * size, Color("a4b8cc"))
		_oval(c + Vector2(-6, -7) * size, Vector2(13, 8) * size, Color("d0e0ee"))
		for side: float in [-1.0, 1.0]:
			draw_line(c + Vector2(side * 8, -16) * size, c + Vector2(side * 13 + 2 * sin(_t * 2.0), -40) * size, Color("a4b8cc"), 7.0 * size)
			var blink := 0.15 if fmod(_t + who, 4.0) < 0.15 else 1.0
			_oval(c + Vector2(side * 8, -3) * size, Vector2(4, 5 * blink) * size, INK)
			draw_circle(c + Vector2(side * 8 + 1.4, -5) * size, 1.4 * size * blink, Color.WHITE)
	# The mop, once in every round of lines.
	var mop := fmod(_t, READS * 6.0) - READS * 4.0
	if mop > 0.0 and mop < 6.0:
		var x := 760.0 - mop * 150.0
		draw_rect(Rect2(x - 200, 60, 400, 300), Color(0, 0, 0, 0.25))
		for i in 22:
			draw_line(Vector2(x - 110 + 10 * i, 60), Vector2(x - 140 + 13 * i + 20 * sin(_t * 5.0 + i * 0.5), 300), Color("c8d4dc").darkened(0.12 * (i % 4)), 12.0)


## Black and white, rain on the window, and a shoe that is far too large.
func _late() -> void:
	_fade(Rect2(0, 0, 640, 360), Color("0e0e14"), Color("3a3a46"))
	draw_rect(Rect2(60, 40, 170, 180), Color("5a5c6c"))
	for i in 34:
		var x := 64.0 + fposmod(i * 37.0, 160.0)
		var y := 40.0 + fposmod(i * 61.0 + _t * 300.0, 170.0)
		draw_line(Vector2(x, y), Vector2(x - 3, minf(220.0, y + 13)), Color("c8ccd8", 0.7), 1.2)
	draw_rect(Rect2(141, 40, 8, 180), Color("14141c"))
	draw_rect(Rect2(60, 126, 170, 8), Color("14141c"))
	draw_rect(Rect2(60, 40, 170, 180), Color("14141c"), false, 9.0)
	# Light through the blinds falls across the room.
	for i in 7:
		draw_colored_polygon(PackedVector2Array([Vector2(230, 60 + 22 * i), Vector2(230, 70 + 22 * i), Vector2(640, 130 + 32 * i), Vector2(640, 112 + 32 * i)]), Color("d8dce8", 0.10))
	draw_rect(Rect2(0, 290, 640, 70), Color("1a1a22"))
	var flash := fmod(_t, 17.0)
	if flash < 0.12 or flash > 0.25 and flash < 0.32:
		draw_rect(Rect2(0, 0, 640, 360), Color(1, 1, 1, 0.45))
	# The shoe. Its shadow is worse.
	var breath := 3.0 * sin(_t * 1.1)
	draw_colored_polygon(PackedVector2Array([Vector2(330, 292), Vector2(360, 120 - breath * 3), Vector2(470, 90 - breath * 3), Vector2(520, 200), Vector2(640, 230), Vector2(640, 292)]), Color(0, 0, 0, 0.45))
	var pts := PackedVector2Array([Vector2(330, 296), Vector2(330, 220), Vector2(352, 176 - breath), Vector2(430, 170 - breath), Vector2(446, 214), Vector2(520, 236), Vector2(566, 262), Vector2(574, 296)])
	draw_colored_polygon(pts, Color("77798a"))
	pts.append(pts[0])
	draw_polyline(pts, INK, 5.0)
	draw_rect(Rect2(326, 288, 252, 14), Color("d8dae4"))
	_oval(Vector2(391, 174 - breath), Vector2(38, 9), INK)
	for i in 4:
		draw_line(Vector2(440 + 17 * i, 212 + 6 * i), Vector2(462 + 17 * i, 204 + 7 * i), Color("e8eaf2"), 4.0)
	# Two eyes in the dark of it, some of the time.
	if fmod(_t, 9.0) > 4.0:
		for x: float in [380.0, 402.0]:
			_oval(Vector2(x, 173 - breath), Vector2(5, 3.4 if fmod(_t, 2.7) > 0.12 else 0.4), Color("ffffff"))
	# A man in a hat, as tall as the heel. He smokes a match.
	var man := Vector2(270, 292)
	draw_colored_polygon(PackedVector2Array([man + Vector2(-17, 0), man + Vector2(17, 0), man + Vector2(11, -52), man + Vector2(-11, -52)]), Color("23232c"))
	draw_circle(man + Vector2(0, -60), 10, Color("9a9caa"))
	draw_rect(Rect2(man + Vector2(-17, -69), Vector2(34, 5)), INK)
	draw_rect(Rect2(man + Vector2(-10, -82), Vector2(20, 15)), INK)
	draw_line(man + Vector2(9, -56), man + Vector2(24, -58), Color("e8eaf2"), 2.0)
	draw_circle(man + Vector2(25, -58), 2.4 + sin(_t * 8.0), Color.WHITE)
	for i in 5:
		var age := fposmod(_t * 0.5 + i * 0.2, 1.0)
		draw_circle(man + Vector2(27 + 12 * sin(age * 5.0 + i), -62 - 70 * age), 3 + 9 * age, Color(1, 1, 1, 0.22 * (1.0 - age)))
	for i in 26:
		draw_circle(Vector2(fposmod(sin(floorf(_t * 12.0) * 3.1 + i) * 9999.0, 640.0), fposmod(cos(floorf(_t * 12.0) * 1.7 + i) * 9999.0, 360.0)), 0.9, Color(1, 1, 1, 0.35))
