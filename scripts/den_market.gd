class_name DenMarket
extends Market
## The same shop, seen from the mouse hole: it knows that you have a home there, and has
## three more shelves for it. A click on the name of the shelf shows the next one.

const SHELVES := ["Gadgets", "Furniture", "Lights", "Photo"]
## Kind, name, beads, plastic, seconds.
const MORE := [
	[["kit_chair", "Gaming chair", 4, 3, 60.0], ["kit_shelf", "Trophy shelf", 2, 2, 35.0], ["nest_mint", "Mint leaf", 1, 1, 15.0], ["nest_figure", "Little figure", 1, 1, 20.0], ["nest_polish", "Nail polish", 1, 1, 15.0]],
	[["nest_leds", "Light strip", 2, 2, 35.0], ["kit_sign", "Neon sign", 3, 2, 45.0], ["kit_fairy", "Fairy lights", 2, 1, 30.0], ["nest_glow", "Glow stick", 1, 1, 15.0]],
	[["cam_body", "Polaroid, body", 2, 2, 35.0], ["cam_lens", "Polaroid, lens", 2, 1, 20.0], ["cam_flash", "Polaroid, flash", 1, 1, 20.0],
		["pho_body", "Photo printer, half", 2, 2, 40.0], ["pho_roller", "Its roller", 1, 1, 20.0], ["pho_ink", "Its ink", 1, 1, 20.0], ["nest_paper", "Photo paper, 10x", 1, 1, 15.0]],
]

var shelf := 0


func offers() -> Array:
	return super() if shelf == 0 else MORE[shelf - 1]


func goods() -> Array:
	var out := GOODS.duplicate()
	for more: Array in MORE:
		out.append_array(more)
	return out


func spots() -> Array:
	var out := super()
	if _shop.works():
		out.append([Rect2(3, 1, 76, 14), "shelf"])
	return out


func title() -> String:
	return "< %s >" % SHELVES[shelf]


func turn() -> void:
	shelf = posmod(shelf + 1, SHELVES.size())
	said = ""
