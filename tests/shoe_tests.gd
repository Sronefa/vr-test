extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/shoe_tests.gd [-- climb | hide | pick]
## Her shoes: up the laces, in at the ankle, forward to the toes, and out again before she
## needs them.

var _failed := 0
var game: Node3D
var pl: Player
var fr: Friend


func _initialize() -> void:
	Rig.use_packed = false
	_run()


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func fresh(pos: Vector3, mode := Friend.Mode.CLUELESS) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.enabled = false
	pl.put(pos, 0.0)
	pl.flat = false
	pl.health.stamina = 100.0
	for h in pl.hands:
		h.forced_grip = false
	await wait(0.2)


func name_of(shoe: Shoe) -> String:
	return ("left " if shoe.left else "right ") + shoe.kind


func along(shoe: Shoe) -> float:
	return shoe.inside(pl.global_position + Vector3(0, 0.3, 0))


## Hand over hand along `path`, in the space of the shoe and in layout units.
func climb(shoe: Shoe, path: Array, done: Callable) -> bool:
	var line := []
	for i in path.size() - 1:
		var from := shoe._side(path[i])
		var to := shoe._side(path[i + 1])
		for n in 8:
			line.append(shoe.to_global(from.lerp(to, n / 8.0) * Kitchen.K))
	line.append(shoe.to_global(shoe._side(path[-1]) * Kitchen.K))
	var free := 1
	var now := 0
	for turn in 60:
		pl.health.stamina = maxf(pl.health.stamina, 60.0)
		# The furthest spot this hand can reach.
		var h := pl.hands[free]
		var shoulder := pl.head() - Vector3(0, 0.25, 0)
		var best := -1
		for i in line.size():
			if (line[i] as Vector3).distance_to(shoulder) < 0.72:
				best = i
		if best < 0:
			best = now
		now = best
		h.position = pl.origin.to_local(line[best])
		h.forced_grip = true
		await wait(0.05)
		pl.hands[1 - free].forced_grip = false
		await wait(0.03)
		if done.call():
			break
		var ahead: Vector3 = line[mini(best + 3, line.size() - 1)] - line[maxi(best - 2, 0)]
		for n in 14:
			if h.climbing == null:
				break
			h.position = pl.origin.to_local(h.global_position - ahead.normalized() * 0.06)
			await physics_frame
		if done.call():
			break
		free = 1 - free
	for h in pl.hands:
		h.forced_grip = false
	await wait(0.5)
	return done.call()


## Walks and crawls to `p` as the stick would. True when there.
func go(p: Vector3, near := 0.45, most := 12.0) -> bool:
	for i in int(most * 72):
		var to := (p - pl.global_position) * Vector3(1, 0, 1)
		if to.length() < near:
			return true
		pl.velocity = to.normalized() * 2.0 + Vector3(0, -3.0, 0)
		pl.move_and_slide()
		await physics_frame
	return false


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_shoes.cfg"
	game.SETTINGS = "user://test_shoes_settings.cfg"
	root.add_child(game)
	await wait(0.3)
	pl = game.player
	fr = game.friend
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "climb" in parts:
		await _climb()
	if parts.is_empty() or "hide" in parts:
		await _hide()
	if parts.is_empty() or "pick" in parts:
		await _pick()
	print("%d failed" % _failed)
	quit(mini(_failed, 1))


func _climb() -> void:
	check(game.kitchen.shoes.size() == 5, "four trainers and the boot that still stands")
	for shoe: Shoe in game.kitchen.shoes:
		var boot := shoe.kind == "boot"
		await fresh(shoe.to_global(shoe._side(Vector3(1.55, 0.05, 1.05 if boot else -0.45)) * Kitchen.K))
		var health := pl.health.hp.duplicate()
		var in_it := func() -> bool: return along(shoe) >= 0.0
		if boot:
			check(await climb(shoe, [Vector3(1.05, 0.1, 1.05), Vector3(1.0, 2.4, 1.05), Vector3(1.15, 4.9, 1.05)], in_it), "up the zip and into the boot")
		else:
			var step: Vector3 = shoe._pair.step
			var b := 0.0 if shoe.kind == "trainer_a" else 0.12
			var on_it := func() -> bool: return shoe.to_local(pl.global_position).y > (step.y - 0.4) * Kitchen.K
			check(await climb(shoe, [Vector3(1.1 + b, 0.1, -0.45), Vector3(1.05 + b, 0.65, -0.45), Vector3(0.75 + b, 1.25, -0.45), Vector3(0.45, 1.6, -0.45)], on_it), name_of(shoe) + ": the laces take you up its side")
			var up := [step, Vector3(0, 2.1, 0.28)] if shoe.kind == "trainer_a" else [Vector3(0, 1.5, -0.5), Vector3(0, 1.8, 0.02), Vector3(0, 3.45, 0.5)]
			check(await climb(shoe, up, in_it), name_of(shoe) + ": and over the tongue into it")
		await wait(1.0)
		check(along(shoe) >= 0.0 and pl.health.hp == health, name_of(shoe) + ": the fall inside doesn't hurt")
		check(game.around_you() == "shoe" and game.kitchen.is_covered(pl.global_position), name_of(shoe) + ": it is quiet and hidden in there")
		var weak: float = game.kitchen.smell_at(pl.global_position + Vector3(0, 0.6, 0)).strength
		pl._set_prone(true, -shoe.global_basis.z)
		var there := await go(shoe.to_global(shoe.seat(0.86, 0.0)))
		var strong: Dictionary = game.kitchen.smell_at(pl.global_position + Vector3(0, 0.3, 0))
		check(there and along(shoe) > 0.7, name_of(shoe) + ": you can crawl to the toes (%.2f)" % along(shoe))
		check(strong.strength > weak + 0.1 and strong.inside == "shoe", name_of(shoe) + ": where it smells worst (%.2f, then %.2f)" % [weak, strong.strength])
		await go(shoe.to_global(shoe._side(Vector3(0.2 if boot else 0.0, 0.5, 0.75 if shoe.kind == "trainer_a" else 1.1)) * Kitchen.K), 0.3)
		pl._set_prone(false, -shoe.global_basis.z)
		await wait(0.3)
		var tired := pl.health.stamina
		var way := [Vector3(0.7, 0.7, 1.05), Vector3(0.62, 2.8, 1.05), Vector3(0.8, 4.8, 1.05)] if boot else [Vector3(0, 0.6, 0.42 if shoe.kind == "trainer_a" else 1.0), Vector3(0, float(shoe._pair.front) - 0.1, 0.42 if shoe.kind == "trainer_a" else 1.0)]
		var out := func() -> bool: return along(shoe) < 0.0
		check(await climb(shoe, way, out), name_of(shoe) + ": and there is a way out")


func _hide() -> void:
	for shoe: Shoe in [game.kitchen.shoes[0], game.kitchen.shoes[1], game.kitchen.shoes[4]]:
		await fresh(shoe.to_global(shoe.seat(0.7, 0.05)), Friend.Mode.HUNTER)
		pl.active = true
		var spot := shoe.global_position + (Vector3(9, 0, 0) if shoe.kind != "boot" else Vector3(0, 0, -9)) * Kitchen.K
		fr.stage(spot * Vector3(1, 0, 1), shoe.global_position * Vector3(1, 0, 1), 0.0)
		await wait(0.2)
		check(fr.visibility() == 0.0, name_of(shoe) + ": she can't see you in it")


func _until(trick: ShoeTrick, step: String, most := 40.0) -> bool:
	for i in int(most * 72):
		if not trick.steps.is_empty() and trick.steps[0] == step:
			return true
		await physics_frame
	return false


func _pick() -> void:
	var trick: ShoeTrick = fr.tricks.filter(func(t: Trick) -> bool: return t is ShoeTrick)[0]
	for n: int in [1, 4, 0]:
		var shoe: Shoe = game.kitchen.shoes[n]
		await fresh(shoe.to_global(shoe.seat(0.75, 0.05)), Friend.Mode.HUNTER)
		fr.stage(Vector3(28, 0, 40 if n > 0 else 10) * Kitchen.K, shoe.global_position * Vector3(1, 0, 1), 0.0)
		fr.enabled = true
		fr.knows = true
		fr._set_state(Friend.State.ROUTINE)
		check(fr.perform(trick), "she goes for her shoes")
		trick.shoe = shoe
		var begun := 0.0
		var most := 0.0
		var where := ""
		var was := pl.head()
		var held := false
		var far := 0.0
		var near := {}
		while fr.trick == trick and begun < 60.0:
			await physics_frame
			begun += 1.0 / 72.0
			if pl.held:
				if held:
					var jump := was.distance_to(pl.head())
					if jump > most:
						most = jump
						where = "%s %.2f" % [trick.steps[0], trick.time]
				if not held:
					print("      in her hand after %.1f s" % begun)
				held = true
				if trick._begun and trick.steps[0] in ["feel", "look"]:
					far = maxf(far, fr.body.grip_point().distance_to(shoe.global_transform * trick._grip) / Kitchen.K)
			was = pl.head()
			if shoe.carried and trick._begun and not trick.steps.is_empty():
				var middle := shoe.to_global(Vector3(0, 1.0, 0) * Kitchen.K)
				var gap: float = middle.distance_to(fr.body.eye()) / Kitchen.K
				if gap < near.get(trick.steps[0], [99.0])[0]:
					near[trick.steps[0]] = [snappedf(gap, 0.1), snappedf(trick.time, 0.1)]
		print("      nearest to her eyes: ", near)
		for step: String in near:
			check(near[step][0] > 3.0, "%s: it stays clear of her head (%s, %.1f)" % [name_of(shoe), step, near[step][0]])
		check(held, name_of(shoe) + ": she picks it up with you in it")
		check(most < 0.7, name_of(shoe) + ": your view moves smoothly (%.2f m in one step at most, %s)" % [most, where])
		check(far < 0.6, name_of(shoe) + ": her fingers stay on it (%.2f)" % far)
		check(not pl.held and along(shoe) < 0.0 and not pl.health.dead, name_of(shoe) + ": and shakes you out")
		check(not shoe.carried and shoe.global_transform.is_equal_approx(shoe._world_home()), name_of(shoe) + ": then it stands where it was")
	# Before she goes out.
	await fresh(Kitchen.HOME)
	fr.enabled = true
	fr.errand = true
	fr._path.clear()
	var tried := false
	for i in 72 * 90:
		await physics_frame
		tried = tried or fr.trick == trick
		if fr.away:
			break
	check(tried and fr.away, "she picks a pair before she goes out, and then she goes")
