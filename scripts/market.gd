class_name Market
extends RefCounted
## The shop on the dollhouse computer. You pay in beads and the printer makes it on the spot.
## Drawn by Desktop, in its small picture of 192 by 144.

## Kind, name, beads, plastic, seconds.
const GOODS := [
	["bandage", "Bandages, 3x", 1, 1, 20.0],
	["mouse", "Mouse", 2, 1, 25.0],
	["keyboard", "Keyboard", 3, 3, 40.0],
	["parachute", "Parachute", 4, 2, 45.0],
	["gloves", "Suction gloves", 5, 2, 45.0],
	["grapple", "Grappling hook", 6, 3, 60.0],
	["smartphone", "Smartphone", 10, 4, 90.0],
]
const ONCE := ["mouse", "keyboard", "smartphone"]
const FIRST := ["mouse", "keyboard", "parachute", "gloves", "grapple"]  # before you may have the phone
const TOP := 21.0
const STEP := 15.0
const INK := Color("201828")

var said := ""  # what the shop answered
var _shop: Workshop
var _house: Node3D


func _init(shop: Workshop, house: Node3D) -> void:
	_shop = shop
	_house = house


## What is on the shelf now, as rows of GOODS.
func offers() -> Array:
	return GOODS.filter(func(g: Array) -> bool:
		return Item.KINDS.has(g[0]) and not (g[0] in ONCE and _has(g[0])) and (g[0] != "smartphone" or _earned()))


## Everything that is ever sold here.
func goods() -> Array:
	return GOODS


func title() -> String:
	return "Bead Market"


func _has(kind: String) -> bool:
	return kind in _shop.made or not _shop.job.is_empty() and _shop.job.kind == kind or _house.has_method("owns") and _house.call("owns", kind)


func _earned() -> bool:
	return FIRST.all(_has)


func spots() -> Array:
	var out := []
	if _shop.works():
		for i in offers().size():
			out.append([Rect2(5, TOP + STEP * i, 182, STEP - 1.0), "buy %d" % i])
	return out


func click(which: int) -> void:
	var all := offers()
	if which >= all.size():
		return
	var g: Array = all[which]
	if not _shop.job.is_empty():
		said = "One at a time, please."
	elif _shop.busy():
		said = "Take the last one off the plate."
	elif _shop.beads < g[2]:
		said = "Not enough beads."
	elif _shop.plastic < g[3]:
		said = "The printer needs plastic."
	else:
		_shop.order(g[0], g[4], g[3], g[2])
		said = "Thank you, tiny customer!"


func draw(d: Desktop) -> void:
	d._window(title())
	if not _shop.works():
		_draw_missing(d)
		return
	d._text(Vector2(82, 12), "beads %d   plastic %d" % [_shop.beads, _shop.plastic], 8, Color.WHITE)
	var all := offers()
	for i in all.size():
		var g: Array = all[i]
		var r := Rect2(5, TOP + STEP * i, 182, STEP - 1.0)
		var can: bool = _shop.beads >= g[2] and _shop.plastic >= g[3] and not _shop.busy()
		d.draw_rect(r, Color("ffd9e8") if r.has_point(d.arrow) else Color.WHITE)
		d._text(r.position + Vector2(4, 11), g[1], 9, INK if can else Color("9a90ac"))
		var at := r.position + Vector2(128, 7)
		d.draw_circle(at, 4.0, Color("4fb4ff"))
		d.draw_circle(at, 1.6, Color.WHITE)
		d._text(at + Vector2(7, 4), str(g[2]), 9, INK if _shop.beads >= g[2] else Color("e0405a"))
		d.draw_rect(Rect2(at + Vector2(24, -4), Vector2(9, 7)), Color("ff8fb0"))
		d._text(at + Vector2(37, 4), str(g[3]), 9, INK if _shop.plastic >= g[3] else Color("e0405a"))
	var line := said
	if not _shop.job.is_empty():
		var name: String = goods().filter(func(g: Array) -> bool: return g[0] == _shop.job.kind)[0][1]
		line = "JAMMED. Slap it." if _shop.job.stuck else "Printing: %s" % name
		d.draw_rect(Rect2(5, 139, 182, 3), Color("d8cfe8"))
		d.draw_rect(Rect2(5, 139, 182 * _shop.progress(), 3), Color("ff7fae"))
	elif line == "":
		line = "Beads go in at the computer."
	d._text(Vector2(6, 136), line, 8, Color("4a3fc0"))


## No printer, no shop. But it knows where printers go to pieces.
func _draw_missing(d: Desktop) -> void:
	d._text(Vector2(8, 30), "No printer found. Parts: %d of %d" % [_shop.found(), Workshop.PARTS.size()], 9, Color("e0405a"))
	d._text(Vector2(8, 43), "Other customers looked here:", 8, Color("8a80a0"))
	var y := 57.0
	for part: String in Workshop.PARTS:
		if _shop.parts[part] == Workshop.HIDDEN:
			d._text(Vector2(8, y), "- " + Workshop.RIDDLES[part], 9, Color("4a3fc0"))
			y += 15.0
	if _shop.found() == Workshop.PARTS.size():
		d._text(Vector2(8, y), "You have them all.\nPut it together, and turn\nevery screw until it is tight.", 10)
