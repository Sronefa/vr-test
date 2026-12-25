extends "res://tools/bedroom_shots.gd"
## Pictures of the kitchen's light: tools/light_shots.gd -- FOLDER [day|evening|night|late] [cosy|neon|horror|old] [NAMES,...]

const ROOM_VIEWS := [
	["bed_wide", Vector3(11, 40, 35), Vector3(-34, 8, 74)],
	["bed_wide_door", Vector3(-54, 38, 36), Vector3(-10, 8, 76)],
	["bed_floor", Vector3(-6, 0.55, 40), Vector3(-40, 14, 66)],
	["bed_under", Vector3(-26, 0.55, 74), Vector3(-10, 4, 46)],
	["hall_wide", Vector3(36, 40, 35), Vector3(24, 6, 80)],
	["hall_floor", Vector3(27.5, 0.55, 38), Vector3(27.5, 16, 91)],
	["hall_back", Vector3(24, 0.55, 86), Vector3(29, 14, 34)],
	["living_wide", Vector3(44, 42, 88), Vector3(92, 6, 48)],
	["living_wide_sofa", Vector3(104, 40, 36), Vector3(62, 8, 84)],
	["living_floor", Vector3(47, 0.55, 80), Vector3(86, 12, 42)],
	["living_tv", Vector3(76, 0.55, 72), Vector3(75, 14, 36)],
	["bath_wide", Vector3(80, 42, 28), Vector3(54, 6, -8)],
	["bath_floor", Vector3(58, 0.55, 26), Vector3(56, 16, -13)],
	["bath_under", Vector3(47, 0.55, -10), Vector3(70, 6, 20)],
	["wide_corner", Vector3(37, 40, 28), Vector3(-6, 6, -8)],
	["wide_window", Vector3(14, 24, 28), Vector3(-20, 20, -28)],
	["wide_table", Vector3(-36, 30, -14), Vector3(18, 10, 12)],
	["wide_west", Vector3(36, 30, -8), Vector3(-30, 6, 12)],
	["eye_from_home", Vector3(-38.5, 0.55, 15), Vector3(0, 7, 4)],
	["eye_to_window", Vector3(-14, 0.55, 22), Vector3(-19, 21, -28)],
	["eye_open_floor", Vector3(-31, 0.55, 2), Vector3(2, 6, 9)],
	["eye_along_counter", Vector3(-36, 0.55, -14), Vector3(10, 6, -14)],
	["eye_to_fridge", Vector3(6, 0.55, -2), Vector3(31, 16, -20)],
	["hide_table", Vector3(14, 0.55, 14), Vector3(-14, 5, 0)],
	["hide_counter", Vector3(-31, 0.55, -26), Vector3(-10, 3.5, 2)],
	["hide_fridge", Vector3(33, 0.4, -26), Vector3(24, 2.0, 0)],
	["close_litter", Vector3(-10.5, 0.7, 20), Vector3(-15.5, 0.5, 14)],
	["close_counter", Vector3(-1, 19.2, -19.5), Vector3(-22, 21, -28)],
	["close_table", Vector3(3, 16.5, 16), Vector3(19, 16, 8)],
	["close_towel", Vector3(-1, 1.2, -9), Vector3(5, 9, -18)],
]
## Name, where she stands, what she looks at, the camera and what it looks at.
const HER_VIEWS := [
	["bed_her", Vector3(-6, 0, 70), Vector3(-20, 0, 45), Vector3(-34, 0.55, 41), Vector3(-6, 15, 70)],
	["hall_her", Vector3(27.5, 0, 66), Vector3(27.5, 0, 40), Vector3(29, 0.55, 38), Vector3(27.5, 15, 66)],
	["living_her", Vector3(74, 0, 66), Vector3(60, 0, 50), Vector3(52, 0.55, 48), Vector3(74, 15, 66)],
	["living_her_wide", Vector3(74, 0, 66), Vector3(60, 0, 50), Vector3(46, 36, 36), Vector3(82, 6, 72)],
	["bath_her", Vector3(56, 0, 4), Vector3(66, 0, 20), Vector3(70, 0.55, 24), Vector3(54, 15, 0)],
	["her_at_sink", Vector3(-20, 0, -13), Vector3(-20, 0, -30), Vector3(-24, 0.55, 19), Vector3(-19, 15, -13)],
	["her_at_sink_wide", Vector3(-20, 0, -13), Vector3(-20, 0, -30), Vector3(6, 32, 27), Vector3(-20, 8, -4)],
	["her_shadow_by_window", Vector3(-20, 0, -13), Vector3(-20, 0, -30), Vector3(-9, 0.55, 3), Vector3(-22, 0.4, 19)],
	["her_shadow_by_lamp", Vector3(-12, 0, 12), Vector3(-30, 0, 14), Vector3(-23, 0.55, 4), Vector3(-40, 13, 14)],
	["her_shadow_wide", Vector3(-12, 0, 12), Vector3(-30, 0, 14), Vector3(30, 38, 0), Vector3(-34, 10, 14)],
	["her_by_table", Vector3(-8, 0, 10), Vector3(-30, 0, 14), Vector3(-29, 0.55, 17), Vector3(-9, 15, 10)],
	["her_by_table_wide", Vector3(-8, 0, 10), Vector3(-30, 0, 14), Vector3(-36, 34, -18), Vector3(-8, 12, 10)],
	["her_face", Vector3(-8, 0, 10), Vector3(-30, 0, 14), Vector3(-19, 24, 13.5), Vector3(-9, 28.5, 10.3)],
	["her_from_hiding", Vector3(-8, 0, 10), Vector3(10, 0, 10), Vector3(16, 0.55, 12), Vector3(-7, 5, 10)],
	["her_feet", Vector3(-12, 0, 6), Vector3(-30, 0, 14), Vector3(-19, 0.55, 11), Vector3(-12, 1.6, 6)],
]
const CLOCKS := {day = 0.2, evening = 0.78, night = 0.95, late = 1.0}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var moment: String = args[1] if args.size() > 1 else "day"
	var only: PackedStringArray = args[3].split(",") if args.size() > 3 else PackedStringArray()
	var look: String = args[2] if args.size() > 2 else "neon"
	HouseLight.on = look != "old"
	if HouseLight.on:
		HouseLight.look = look
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k := Kitchen.K
	await wait(0.3)
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.active = false
	pl.global_position = Vector3(-37, 0.05, 28) * Vector3(k, 1, k)
	game.clock = CLOCKS[moment] * Needs.DAY
	game._set_daylight()
	if moment == "late":
		game.kitchen.bedroom.bed.phase = Bed.Phase.ASLEEP  # she has switched off the lamp
	fr.stage(Vector3(60, 0, 60) * k, Vector3(60, 0, 80) * k, 0.0)
	await wait(0.5)
	for s: Array in ROOM_VIEWS:
		if only.is_empty() or s[0] in only:
			await _take(s[0], s[1], s[2])
	for s: Array in HER_VIEWS:
		if only.is_empty() or s[0] in only:
			fr.stage(s[1] * k, s[2] * k, 0.0)
			await wait(0.6)
			await _take(s[0], s[3], s[4])
	quit()


func _take(file: String, from: Vector3, at: Vector3) -> void:
	paused = true
	game.kitchen.show_around(from * Kitchen.K)  # you are elsewhere
	await still(file, from * Kitchen.K, at * Kitchen.K)
	print("%s: %d draws, %d k triangles" % [file, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
