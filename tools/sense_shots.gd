extends "res://tools/her_shots.gd"
## Pictures of one of her acts, through your eyes and from outside, at chosen seconds of it:
## tools/sense_shots.gd -- FOLDER act [way=..] [at=3,6.5,9] [look=UP,LEFT] [fate=..] [near=0.5] [out] [clean] [kafka]
## Degrees for `look`; "out" adds a picture from outside. Spaces in an act are written as _.

var _args := {}


func _run() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://sense_shots_%d.cfg" % OS.get_process_id()
	var words := OS.get_cmdline_user_args()
	for w in words.slice(2):
		_args[w.get_slice("=", 0)] = w.get_slice("=", 1)
	Character.chosen = "kafka" if _args.has("kafka") else "evelyn"
	var what := words[1].replace("_", " ")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	Talk.fixed = false
	seed(4)
	game.rehearse(what, String(_args.get("way", "")).replace("_", " "))
	var inner := "taste" if what == "end eat" else what
	var pl: Player = game.player
	var kept: Captivity = game.captivity
	if _args.has("fate"):
		kept.tasting.doom = _args.fate
	var spent := 0.0
	while is_instance_valid(kept) and kept.act != inner and not (kept.finish != null and kept.tasting.maw != null) and spent < 90.0:
		await wait(0.05)
		spent += 0.05
	var file: String = words[1] + ("_" + String(_args.way) if _args.has("way") else "") + ("_kafka" if _args.has("kafka") else "")
	if _args.has("turn"):
		pl.origin.rotate_y(deg_to_rad(float(_args.turn)))
	for t: String in String(_args.get("at", "1,4,8")).split(","):
		while game.captivity != null and kept.time < float(t) and spent < 400.0 and not pl.health.dead:
			if _args.has("near") and kept.tasting.hot != null and kept.time > 8.0:
				kept.tasting.hot.far = maxf(kept.tasting.hot.far, float(_args.near))  # HOT AND COLD, that far along
			await wait(1.0 / 72.0 * 3)
			spent += 0.04
		if game.captivity == null:
			break
		var look: PackedStringArray = String(_args.get("look", "0,0")).split(",")
		pl.camera.rotation = Vector3(deg_to_rad(float(look[0])), deg_to_rad(float(look[1])), 0)
		pl.camera.current = true
		game._hint_time = 0.0
		if _args.has("clean"):
			pl.goo.clean()
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		print("SAY %s act %s t %.2f room %.3f hp %s" % [t, kept.act, kept.time, game.friend.body.eye_room(pl.eyes()), pl.health.hp])
		root.get_texture().get_image().save_jpg(out.path_join("%s_%s.jpg" % [file, t]), 0.9)
		if _args.has("out"):
			var at := pl.head()
			var f: Friend = game.friend
			var far := float(_args.out) if _args.out != "out" else 10.0
			await close("%s_%s_out" % [file, t], at + (f._forward() * 0.6 + f._forward().cross(Vector3.UP) * 0.8).normalized() * far + Vector3(0, 2.0, 0), at, 60.0)
			pl.camera.current = true
		pl.camera.rotation = Vector3.ZERO
		if pl.health.dead:
			break
	quit()
