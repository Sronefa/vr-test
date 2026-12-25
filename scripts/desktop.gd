class_name Desktop
extends Node2D
## The computer you can plug into the television. It looks like it is online. It isn't:
## everything it finds is written here, and she reads along.
## Like Arcade it gets a stick, which moves the arrow, and a button.

signal sound(what: String, pitch: float)
signal scared(points: float)

enum Page { HOME, SEARCH, ANSWER, VIDEOS, VIDEO, MAIL, LETTER, MARKET }
const SHOWS := preload("res://props/tv_shows.png")
const INK := Color("201828")
const APPS := ["search", "videos", "mail", "market"]  # on the home page
const PACE := 78.0  # of the arrow
const ROWS := 6
## What you can look for, what comes up, and how much that costs you.
const ANSWERS := [
	["how to escape a dollhouse", "0 results.\nDid you mean:\nhow to STAY in a dollhouse?", 2.0],
	["when does she come back", "", 0.0],
	["how to get out of a window", "Pull on the bar at the right\nwhile she is gone.\nQuietly.\n(This page was removed.)", 0.0],
	["how to grow bigger", "Drink your milk and wait.\nAverage time: 18 years.", 0.0],
	["is Evelyn a nice person", "Yes! Five stars.\n(1 review, by Evelyn)", 0.0],
	["call the police", "Nearest station: 4 km.\nOn your legs: 5 weeks.", 0.0],
	["what is that smell", "Top answer: feet.\nAll the other answers: also feet.", 0.0],
	["mould, is it dangerous", "No, if you don't breathe.", 0.0],
	["how long do crumbs keep", "Longer than you.", 1.0],
	["what does she do when I sleep", "1 video found.\nLength: every night.", 5.0],
]
const VIDEOS := ["Crumb Run, whole season", "10 hours of a broom", "My tiny pet (LIVE)"]
const LETTERS := [
	["Welcome!", "Hi tiny! I set this up for you.\nI get a copy of everything.\nHave fun~  E."],
	["Your house", "Do you like the pictures?\nThey are in the bathroom now.\nYou have to go there anyway.  E."],
	["Re: help", "You wrote to 'anyone'.\nThat's me!  E."],
	["Lunch", "I had soup. I thought of you.\nThere was something small in it.\nIt was a pea.  E."],
	["(no subject)", "Turn around."],
]

var page := Page.HOME
var arrow := Vector2(96, 80)
var history: Array[String] = []  # what you looked for since she last checked
var searched := ""  # the last thing she read
var letters := 1  # how many have come
var unread := 1
var back_in := 40.0  # seconds until she is back, told by Pastimes
var live: Texture2D
var market: Market
var receipts: Array = []  # mail about what you bought
var _open := 0
var _from := 0
var _time := 0.0
var _seen := {}


func start() -> void:
	page = Page.HOME
	queue_redraw()


## Another one comes, up to the last.
func write() -> void:
	if letters < LETTERS.size() + int(searched != ""):
		letters += 1
		unread += 1


func step(dt: float, stick: Vector2, press: bool) -> void:
	_time += dt
	arrow = (arrow + Vector2(stick.x, -stick.y) * PACE * dt).clamp(Vector2(2, 2), Vector2(188, 140))
	if press:
		_click()
	queue_redraw()


## Everything you can click on this page: where it is, and what it is.
func spots() -> Array:
	var out := []
	if page != Page.HOME:
		out.append([Rect2(176, 2, 14, 12), "back"])
	match page:
		Page.HOME:
			for i in APPS.size():
				out.append([Rect2(14 + 58 * (i % 3), 28 + 51 * (i / 3), 48, 50), APPS[i]])
		Page.SEARCH:
			for i in ROWS - 1:
				out.append([Rect2(8, 38 + 17 * i, 176, 15), "ask %d" % posmod(_from + i, ANSWERS.size())])
			out.append([Rect2(60, 125, 72, 14), "more"])
		Page.VIDEOS:
			for i in 3:
				out.append([Rect2(6 + 62 * i, 40, 56, 60), "watch %d" % i])
		Page.MAIL:
			for i in _box().size():
				out.append([Rect2(8, 24 + 18 * i, 176, 16), "read %d" % i])
		Page.MARKET:
			out.append_array(market.spots())
	return out


func _box() -> Array:
	var out := receipts.duplicate()
	if searched != "" and letters > 1:
		out.append(["I saw that", "You looked for\n'%s'.\nCute.  E." % searched])
	for i in mini(letters - int(searched != "" and letters > 1), LETTERS.size()):
		out.append(LETTERS[i])
	return out.slice(0, ROWS)


func _click() -> void:
	for spot: Array in spots():
		if not (spot[0] as Rect2).has_point(arrow):
			continue
		sound.emit("joint", 2.0)
		var what: String = spot[1].get_slice(" ", 0)
		var which := int(spot[1].get_slice(" ", 1))
		match what:
			"back": page = {Page.ANSWER: Page.SEARCH, Page.VIDEO: Page.VIDEOS, Page.LETTER: Page.MAIL}.get(page, Page.HOME)
			"search": page = Page.SEARCH
			"videos": page = Page.VIDEOS
			"mail":
				page = Page.MAIL
				unread = 0
			"market":
				page = Page.MARKET
				market.said = ""
			"buy": market.click(which)
			"more": _from += ROWS - 1
			"ask":
				_open = which
				page = Page.ANSWER
				if ANSWERS[which][0] not in history:
					history.append(ANSWERS[which][0])
				_scare("ask %d" % which, ANSWERS[which][2])
			"watch":
				_open = which
				_time = 0.0
				page = Page.VIDEO
			"read":
				_open = which
				page = Page.LETTER
				if _box()[which][1] == "Turn around.":
					_scare("turn", 8.0)
		return


## Everything is only frightening the first time.
func _scare(what: String, points: float) -> void:
	if points > 0.0 and not _seen.has(what):
		_seen[what] = true
		scared.emit(points)


# --- Drawing --------------------------------------------------------------

func _text(at: Vector2, text: String, size := 9, color := INK, middle := false) -> void:
	var font := ThemeDB.fallback_font
	for line in text.split("\n"):
		var x := at.x - (font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0 if middle else 0.0)
		draw_string(font, Vector2(x, at.y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		at.y += size + 5


func _window(title: String) -> void:
	draw_rect(Rect2(0, 0, 192, 144), Color("f4f0fa"))
	draw_rect(Rect2(0, 0, 192, 16), Color("ff7fae"))
	_text(Vector2(5, 12), title, 10, Color.WHITE)
	draw_rect(Rect2(176, 2, 14, 12), Color("e0405a"))
	_text(Vector2(183, 12), "x", 10, Color.WHITE, true)


func _draw() -> void:
	match page:
		Page.HOME: _draw_home()
		Page.SEARCH:
			_window("Peek")
			draw_rect(Rect2(8, 20, 176, 14), Color.WHITE)
			draw_rect(Rect2(8, 20, 176, 14), INK, false, 1.0)
			_text(Vector2(12, 31), "I want to know..." + ("|" if fmod(_time, 1.0) < 0.5 else ""), 9, Color("8a80a0"))
		Page.ANSWER:
			_window("Peek")
			_text(Vector2(8, 32), ANSWERS[_open][0], 9, Color("4a3fc0"))
			draw_line(Vector2(8, 38), Vector2(184, 38), Color("c8c0dc"), 1.0)
			var answer: String = ANSWERS[_open][1]
			if answer == "":
				answer = "She is here." if back_in <= 0.0 else "In about %d seconds.\nSource: her." % (maxi(1, roundi(back_in / 5.0)) * 5)
			_text(Vector2(8, 56), answer, 10)
		Page.VIDEOS: _window("TinyTube")
		Page.VIDEO: _draw_video()
		Page.MAIL: _window("Mail")
		Page.MARKET: market.draw(self)
		Page.LETTER:
			_window("Mail")
			_text(Vector2(8, 32), "From: Evelyn", 9, Color("8a80a0"))
			_text(Vector2(8, 46), _box()[_open][0], 11, Color("4a3fc0"))
			_text(Vector2(8, 68), _box()[_open][1], 10)
	for spot: Array in spots():
		var on: bool = (spot[0] as Rect2).has_point(arrow)
		var what: String = spot[1].get_slice(" ", 0)
		var which := int(spot[1].get_slice(" ", 1))
		var r: Rect2 = spot[0]
		match what:
			"ask":
				if on:
					draw_rect(r, Color("ffd9e8"))
				_text(r.position + Vector2(4, 11), ANSWERS[which][0], 9, Color("4a3fc0"))
			"more":
				draw_rect(r, Color("ffb3d0") if on else Color("e2d8f2"))
				_text(r.position + Vector2(36, 11), "more", 9, INK, true)
			"read":
				draw_rect(r, Color("ffd9e8") if on else Color.WHITE)
				_text(r.position + Vector2(4, 12), "Evelyn    " + _box()[which][0], 9)
			"watch":
				draw_rect(r.grow(2), Color("ff7fae") if on else Color("d8cfe8"))
				_still(Rect2(r.position, Vector2(56, 42)), which, 0)
				var words: PackedStringArray = VIDEOS[which].split(", ") if which == 0 else PackedStringArray([["", "Broom, 10 h", "My tiny pet"][which]])
				_text(r.position + Vector2(28, 53), words[0], 8, INK, true)
	# The arrow.
	var tip := PackedVector2Array([arrow, arrow + Vector2(0, 13), arrow + Vector2(3.5, 10), arrow + Vector2(9, 9.5)])
	draw_colored_polygon(tip, Color.WHITE)
	tip.append(arrow)
	draw_polyline(tip, INK, 1.4)


func _still(into: Rect2, which: int, frame: int) -> void:
	if which == 2 and live != null:
		draw_texture_rect(live, into, false)
	elif which == 1:
		draw_texture_rect_region(SHOWS, into, Rect2(0, 48, 96, 72))
	else:
		draw_texture_rect_region(SHOWS, into, Rect2(192 * frame, 0, 192, 144))


func _draw_video() -> void:
	draw_rect(Rect2(0, 0, 192, 144), Color.BLACK)
	_still(Rect2(0, 0, 192, 130), _open, int(_time * 7.0) % 4)
	draw_rect(Rect2(6, 135, 180, 3), Color("5a5468"))
	draw_rect(Rect2(6, 135, 180.0 * fposmod(_time / 60.0, 1.0), 3), Color("e0405a"))
	draw_rect(Rect2(176, 2, 14, 12), Color("e0405a"))
	_text(Vector2(183, 12), "x", 10, Color.WHITE, true)
	if _open == 2:
		_text(Vector2(6, 14), "LIVE  1 watching", 9, Color("ff5c7a"))


func _draw_home() -> void:
	draw_rect(Rect2(0, 0, 192, 144), Color("7fb8f0"))
	draw_circle(Vector2(150, 190), 92, Color("8fd07a"))
	draw_circle(Vector2(30, 200), 88, Color("7cc468"))
	_text(Vector2(96, 20), "Welcome home, tiny", 13, Color.WHITE, true)
	draw_rect(Rect2(0, 130, 192, 14), Color("4a3f78"))
	_text(Vector2(5, 141), "CrumbOS", 9, Color.WHITE)
	for spot: Array in spots():
		var r: Rect2 = spot[0]
		if r.has_point(arrow):
			draw_rect(r, Color(1, 1, 1, 0.35))
		var at := r.position + Vector2(24, 19)
		match spot[1]:
			"search":
				draw_line(at + Vector2(6, 6), at + Vector2(14, 14), INK, 5.0)
				draw_circle(at, 11, INK)
				draw_circle(at, 8.5, Color("d8f4ff"))
			"videos":
				draw_rect(Rect2(at - Vector2(17, 12), Vector2(34, 24)), Color("e0405a"))
				draw_colored_polygon([at + Vector2(-5, -7), at + Vector2(8, 0), at + Vector2(-5, 7)], Color.WHITE)
			"mail":
				draw_rect(Rect2(at - Vector2(17, 11), Vector2(34, 22)), Color.WHITE)
				draw_polyline([at + Vector2(-17, -11), at + Vector2(0, 3), at + Vector2(17, -11)], INK, 1.5)
				if unread > 0:
					draw_circle(at + Vector2(17, -11), 7, Color("e0405a"))
					_text(at + Vector2(17, -7.5), str(unread), 9, Color.WHITE, true)
			"market":
				draw_rect(Rect2(at - Vector2(15, 6), Vector2(30, 18)), Color("fff3dc"))
				for i in 5:
					draw_rect(Rect2(at + Vector2(-17 + 7 * i, -12), Vector2(7, 8)), Color("4fb4ff") if i % 2 == 0 else Color.WHITE)
				draw_circle(at + Vector2(0, 4), 5, Color("4fb4ff"))
				draw_circle(at + Vector2(0, 4), 2, Color("fff3dc"))
		_text(r.position + Vector2(24, 47), {"search": "Peek", "videos": "TinyTube", "mail": "Mail", "market": "Market"}[spot[1]], 9, Color.WHITE, true)
