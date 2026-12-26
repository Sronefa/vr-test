class_name DenApps
extends RefCounted
## Two programs on the computer in the mouse hole: Photos, with everything in your album to
## look at and print, and Sign, where you write what the neon signs say. Drawn by Desktop.

const ROW := 3
const PAGE := 6
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?.-<3"
const LONGEST := 12
const INK := Color("201828")
const PALE := Color("8a80a0")

var decor: DenDecor
var said := ""
var _ids: Array[int] = []
var _from := 0
var _open := 0  # the number of the picture you look at


func _init(d: DenDecor) -> void:
	decor = d


func open(page: int) -> void:
	said = ""
	_from = 0
	if page == Desktop.Page.PHOTOS:
		_ids = Photos.all()
		_ids.reverse()


func spots(page: int) -> Array:
	var out := []
	match page:
		Desktop.Page.PHOTOS:
			for i in mini(PAGE, _ids.size() - _from):
				out.append([_frame(i), "look %d" % i])
			if _ids.size() > PAGE:
				out.append([Rect2(60, 127, 72, 14), "next"])
		Desktop.Page.PHOTO:
			out.append([Rect2(6, 122, 52, 16), "print"])
			out.append([Rect2(62, 122, 56, 16), "poster"])
			out.append([Rect2(134, 122, 52, 16), "forget"])
		Desktop.Page.SIGN:
			for i in LETTERS.length():
				out.append([Rect2(9 + 14.6 * (i % 12), 62 + 15 * (i / 12), 13.6, 14), "letter %d" % i])
			out.append([Rect2(9, 124, 58, 14), "space"])
			out.append([Rect2(70, 124, 58, 14), "rub"])
	return out


static func _frame(i: int) -> Rect2:
	return Rect2(8 + 60 * (i % ROW), 22 + 52 * (i / ROW), 56, 48)


func click(d: Desktop, what: String, which: int) -> void:
	match what:
		"look":
			_open = _ids[_from + which]
			said = ""
			d.page = Desktop.Page.PHOTO
		"next": _from = 0 if _from + PAGE >= _ids.size() else _from + PAGE
		"print", "poster":
			var kind := "nest_photo" if what == "print" else "nest_poster"
			said = decor.photo.refuses(kind)
			if said == "":
				decor.photo.order(_open, kind)
				said = "Printing. Listen."
		"forget":
			if _open in decor.photo.kept():
				said = "That one is still on paper somewhere."
				return
			Photos.remove(_open)
			d.page = Desktop.Page.PHOTOS
			open(d.page)
		"letter": type(LETTERS[which])
		"space": type(" ")
		"rub": type("\b")


func type(text: String) -> void:
	if text == "\b":
		decor.words = decor.words.left(-1)
	elif text.length() == 1 and text.unicode_at(0) >= 32 and decor.words.length() < LONGEST:
		decor.words += text.to_upper()


func draw(d: Desktop) -> void:
	match d.page:
		Desktop.Page.PHOTOS:
			d._window("Photos")
			d._text(Vector2(82, 12), "%d pictures" % _ids.size(), 8, Color.WHITE)
			if _ids.is_empty():
				d._text(Vector2(96, 60), "No pictures yet.", 11, INK, true)
				d._text(Vector2(96, 80), "Take one with a phone or a polaroid,\nor press the yellow button\non the television.", 8, PALE, true)
		Desktop.Page.PHOTO:
			d.draw_rect(Rect2(0, 0, 192, 144), Color("171222"))
			_fit(d, _open, Rect2(4, 4, 168, 102))
			d.draw_rect(Rect2(176, 2, 14, 12), Color("e0405a"))
			d._text(Vector2(183, 12), "x", 10, Color.WHITE, true)
			d._text(Vector2(96, 116), said if said != "" else "%d sheets in the printer" % maxi(0, decor.photo.sheets()), 8, Color("d8cfe8"), true)
		Desktop.Page.SIGN:
			d._window("Sign")
			d.draw_rect(Rect2(8, 21, 176, 34), Color("171222"))
			var c := Color("ff3fa4")
			d._text(Vector2(96, 45), decor.words, 17, c.lerp(Color.WHITE, 0.4), true)
			if decor._lamps.all(func(i: Variant) -> bool: return not is_instance_valid(i) or i.kind != "nest_sign"):
				d._text(Vector2(134, 134), "No sign yet.", 8, PALE)
	for spot: Array in spots(d.page):
		var r: Rect2 = spot[0]
		var over := r.has_point(d.arrow)
		var what: String = spot[1].get_slice(" ", 0)
		var which := int(spot[1].get_slice(" ", 1))
		if what == "look":
			d.draw_rect(r.grow(1.5), Color("ff7fae") if over else Color("d8cfe8"))
			_fit(d, _ids[_from + which], r)
			continue
		d.draw_rect(r, Color("ffb3d0") if over else Color("e2d8f2"))
		var name: String = {"next": "more", "print": "Print", "poster": "Poster", "forget": "Delete", "space": "space", "rub": "rub out"}.get(what, "")
		if what == "letter":
			name = LETTERS[which]
		d._text(r.position + Vector2(r.size.x / 2.0, 11), name, 9, INK, true)


static func _fit(d: Desktop, id: int, into: Rect2) -> void:
	var t := Photos.texture(id)
	var size := t.get_size()
	size *= minf(into.size.x / size.x, into.size.y / size.y)
	d.draw_rect(into, Color("171222"))
	d.draw_texture_rect(t, Rect2(into.position + (into.size - size) / 2.0, size), false)
