class_name ItemCatalog
extends RefCounted
## Every item of the game, in order, for the ITEMS page of the cheats. The page builds itself
## from this list: a new kind in Item.KINDS needs one line here, `since` is the version that
## brought it, and a new category is a new entry in SECTIONS. What it says when you point at
## an item is its label in Item.KINDS.
##
## Its picture is props/items/<kind>.png. tools/item_pictures.gd takes them.
## tests/menu_tests.gd fails if a kind is missing here or has no picture.

const PICTURES := "res://props/items/"
const SECTIONS := [
	{name = "FOOD", note = "What you find to eat", color = Color("ffb35c"), items = [
		{kind = "crumb", name = "FRESH CRUMB", since = "0.3.0"},
		{kind = "tiny", name = "TINY CRUMB", since = "0.33.0"},
		{kind = "stale", name = "OLD CRUMB", since = "0.3.0"},
		{kind = "sugar", name = "SUGAR CUBE", since = "0.1.0"},
		{kind = "cheese", name = "CHEESE", since = "0.1.0"},
		{kind = "chocolate", name = "CHOCOLATE", since = "0.23.0"},
		{kind = "grape", name = "GRAPE", since = "0.11.0"},
		{kind = "popcorn", name = "POPCORN", since = "0.60.0"},
		{kind = "biscuit", name = "BIG SCRAP", since = "0.11.0"},
		{kind = "water", name = "WATER", since = "0.2.0"},
	]},
	{name = "DOUBTFUL FOOD", note = "From her, and from the toy kitchen", color = Color("c9a35a"), items = [
		{kind = "sweat", name = "SWEAT", since = "0.12.0"},
		{kind = "grime", name = "GRIME", since = "0.12.0"},
		{kind = "leftover", name = "LEFTOVER", since = "0.22.0"},
		{kind = "solecrumb", name = "SOLE CRUMB", since = "0.22.0"},
		{kind = "saliva", name = "SALIVA", since = "0.22.0"},
		{kind = "real_apple", name = "REAL APPLE", since = "0.32.0"},
		{kind = "real_cheese", name = "REAL CHEESE", since = "0.32.0"},
		{kind = "real_cake", name = "REAL CAKE", since = "0.32.0"},
		{kind = "real_egg", name = "REAL EGG", since = "0.32.0"},
		{kind = "foul_apple", name = "FOUL APPLE", since = "0.32.0"},
		{kind = "foul_cheese", name = "FOUL CHEESE", since = "0.32.0"},
		{kind = "foul_cake", name = "FOUL CAKE", since = "0.32.0"},
		{kind = "foul_egg", name = "FOUL EGG", since = "0.32.0"},
		{kind = "toy_apple", name = "TOY APPLE", since = "0.32.0"},
		{kind = "toy_cheese", name = "TOY CHEESE", since = "0.32.0"},
		{kind = "toy_cake", name = "TOY CAKE", since = "0.32.0"},
		{kind = "toy_egg", name = "TOY EGG", since = "0.32.0"},
	]},
	{name = "MEDICINE", note = "For wounds and broken bones", color = Color("ff7f96"), items = [
		{kind = "tissue", name = "TISSUE", since = "0.1.0"},
		{kind = "thread", name = "THREAD", since = "0.1.0"},
		{kind = "bandage", name = "BANDAGE ROLL", since = "0.46.0"},
		{kind = "ointment", name = "OINTMENT", since = "0.11.0"},
		{kind = "match", name = "SPLINT", since = "0.1.0"},
		{kind = "wand", name = "WITCH'S WAND", since = "0.62.0"},
	]},
	{name = "TOOLS", note = "To cut, climb and carry", color = Color("6fa8ff"), items = [
		{kind = "hair", name = "HER HAIR", since = "0.13.0"},
		{kind = "nail", name = "NAIL CLIPPING", since = "0.13.0"},
		{kind = "sword", name = "SWORD POINT", since = "0.62.0"},
		{kind = "gum", name = "GUM", since = "0.13.0"},
		{kind = "grapple", name = "GRAPPLING HOOK", since = "0.46.0"},
		{kind = "gloves", name = "SUCTION GLOVES", since = "0.46.0"},
		{kind = "parachute", name = "PARACHUTE", since = "0.46.0"},
	]},
	{name = "PRINTER AND MARKET", note = "Parts, plastic and money", color = Color("55c9a0"), items = [
		{kind = "shard", name = "PLASTIC", since = "0.46.0"},
		{kind = "bead", name = "GLASS BEAD", since = "0.46.0"},
		{kind = "earring", name = "HER EARRING", since = "0.46.0"},
		{kind = "robot_arm", name = "ROBOT HAND", since = "0.62.0"},
		{kind = "rattler", name = "RATTLING CAKE", since = "0.46.0"},
		{kind = "printer_frame", name = "PRINTER FRAME", since = "0.46.0"},
		{kind = "printer_plate", name = "PRINTER PLATE", since = "0.46.0"},
		{kind = "printer_motor", name = "PRINTER MOTOR", since = "0.46.0"},
		{kind = "printer_arm", name = "PRINTER RAIL", since = "0.46.0"},
		{kind = "printer_nozzle", name = "PRINTER NOZZLE", since = "0.46.0"},
	]},
	{name = "GADGETS", note = "From the dollhouse, and the big four", color = Color("c58bff"), items = [
		{kind = "den_console", name = "TINY CONSOLE", since = "0.64.0"},
		{kind = "den_pad", name = "CONTROLLER", since = "0.64.0"},
		{kind = "den_tv", name = "TELEVISION", since = "0.64.0"},
		{kind = "den_computer", name = "COMPUTER", since = "0.64.0"},
		{kind = "den_printer", name = "3D PRINTER", since = "0.64.0"},
		{kind = "battery", name = "BATTERY", since = "0.64.0"},
		{kind = "console", name = "OLD CONSOLE", since = "0.37.0"},
		{kind = "gamepad", name = "OLD CONTROLLER", since = "0.37.0"},
		{kind = "computer", name = "ATTIC COMPUTER", since = "0.37.0"},
		{kind = "keyboard", name = "KEYBOARD", since = "0.42.0"},
		{kind = "mouse", name = "MOUSE", since = "0.42.0"},
		{kind = "smartphone", name = "SMARTPHONE", since = "0.42.0"},
		{kind = "ball", name = "BALL", since = "0.37.0"},
		{kind = "pad", name = "COTTON PILLOW", since = "0.37.0"},
	]},
	{name = "NEST FURNITURE", note = "For the mouse hole", color = Color("ff9ec4"), items = [
		{kind = "nest_matchbox", name = "MATCHBOX", since = "0.66.0"},
		{kind = "nest_bed", name = "BED", since = "0.66.0"},
		{kind = "nest_spool", name = "COTTON REEL", since = "0.66.0"},
		{kind = "nest_cap", name = "STOOL", since = "0.66.0"},
		{kind = "nest_ruler", name = "BROKEN RULER", since = "0.66.0"},
		{kind = "nest_desk", name = "DESK", since = "0.66.0"},
		{kind = "nest_chair", name = "GAMING CHAIR", since = "0.66.0"},
		{kind = "nest_shelf", name = "SHELF", since = "0.66.0"},
		{kind = "nest_rug", name = "FELT RUG", since = "0.66.0"},
		{kind = "nest_button", name = "BUTTON RUG", since = "0.66.0"},
		{kind = "nest_lid", name = "DOOR", since = "0.66.0"},
		{kind = "nest_cloth", name = "CLOTH", since = "0.66.0"},
		{kind = "nest_curtain", name = "CURTAIN", since = "0.66.0"},
		{kind = "nest_earbud", name = "EARBUD", since = "0.66.0"},
		{kind = "nest_speaker", name = "LOUDSPEAKER", since = "0.66.0"},
		{kind = "nest_figure", name = "LITTLE FIGURE", since = "0.66.0"},
		{kind = "kit_chair", name = "CHAIR KIT", since = "0.66.0"},
		{kind = "kit_shelf", name = "SHELF KIT", since = "0.66.0"},
		{kind = "kit_sign", name = "SIGN KIT", since = "0.66.0"},
		{kind = "kit_fairy", name = "LIGHTS KIT", since = "0.66.0"},
	]},
	{name = "NEST COMFORT", note = "Light, paint, cleaning and photos", color = Color("f2c14e"), items = [
		{kind = "nest_sign", name = "NEON SIGN", since = "0.66.0"},
		{kind = "nest_fairy", name = "FAIRY LIGHTS", since = "0.66.0"},
		{kind = "nest_leds", name = "LIGHT STRIP", since = "0.66.0"},
		{kind = "nest_glow", name = "GLOW STICK", since = "0.66.0"},
		{kind = "nest_polish", name = "NAIL POLISH", since = "0.66.0"},
		{kind = "nest_mint", name = "MINT LEAF", since = "0.66.0"},
		{kind = "nest_broom", name = "BROOM", since = "0.66.0"},
		{kind = "nest_cotton", name = "COTTON PAD", since = "0.66.0"},
		{kind = "nest_paper", name = "PHOTO PAPER", since = "0.66.0"},
		{kind = "nest_polaroid", name = "POLAROID", since = "0.66.0"},
		{kind = "nest_photo_printer", name = "PHOTO PRINTER", since = "0.66.0"},
		{kind = "nest_photo", name = "PHOTO", since = "0.66.0"},
		{kind = "nest_poster", name = "POSTER", since = "0.66.0"},
		{kind = "nest_instant", name = "INSTANT PICTURE", since = "0.66.0"},
		{kind = "cam_body", name = "CAMERA BODY", since = "0.66.0"},
		{kind = "cam_lens", name = "CAMERA LENS", since = "0.66.0"},
		{kind = "cam_flash", name = "CAMERA FLASH", since = "0.66.0"},
		{kind = "pho_body", name = "PRINTER HALF", since = "0.66.0"},
		{kind = "pho_roller", name = "ROLLER", since = "0.66.0"},
		{kind = "pho_ink", name = "INK", since = "0.66.0"},
	]},
	{name = "CARS AND GARAGE", note = "Market and printer make them", color = Color("ffd35c"), items = [
		{kind = "hand_drill", name = "HAND DRILL", since = "0.73.0"},
		{kind = "car_wheel", name = "CAR WHEEL", since = "0.73.0"},
		{kind = "car_motor", name = "CAR MOTOR", since = "0.73.0"},
		{kind = "car_panel", name = "SHEET METAL", since = "0.73.0"},
		{kind = "car_glass", name = "WINDSCREEN", since = "0.73.0"},
		{kind = "car_paint", name = "SPRAY CAN", since = "0.73.0"},
		{kind = "car_quiet", name = "FELT FOR TYRES", since = "0.73.0"},
		{kind = "car_boost", name = "GAS BOTTLE", since = "0.73.0"},
		{kind = "car_glow", name = "LIGHT UNDERNEATH", since = "0.73.0"},
	]},
]


## The entry of a kind, or {}.
static func find(kind: String) -> Dictionary:
	for s: Dictionary in SECTIONS:
		for i: Dictionary in s.items:
			if i.kind == kind:
				return i
	return {}


static func picture(kind: String) -> String:
	return PICTURES + kind + ".png"
