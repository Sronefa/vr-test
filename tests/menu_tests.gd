extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/menu_tests.gd
## The big pages of the pause menu: nothing is missing from the lists behind them, every
## number can be read and changed, every item can be conjured up, and the pages show it all.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var menu: Pause


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func _run() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://test_menu_settings.cfg"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://menu_run.cfg"
	await wait(0.3)
	pl = game.player
	menu = game.pause
	_check_lists()
	await _check_version()
	await _check_numbers()
	await _check_items()
	await _check_pages()
	game._erase_run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SETTINGS))
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


## Whoever adds an item or an action has to give it a line, a picture and a version.
func _check_lists() -> void:
	var now: String = game.version()
	var version := RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$")
	var bad := []
	var seen := {}
	for s: Dictionary in ItemCatalog.SECTIONS:
		for i: Dictionary in s.items:
			if seen.has(i.kind) or not Item.KINDS.has(i.kind):
				bad.append(i.kind + ": twice, or no such item")
			seen[i.kind] = true
			if not ResourceLoader.exists(ItemCatalog.picture(i.kind)):
				bad.append(i.kind + ": no picture")
			if version.search(i.since) == null or ActionList.later(i.since, now):
				bad.append(i.kind + ": version " + i.since)
	for kind: String in Item.KINDS:
		if not seen.has(kind):
			bad.append(kind + ": not in scripts/item_catalog.gd")
	check(bad.is_empty(), "every item is on the ITEMS page, with a picture (%s)" % ", ".join(bad))
	bad.clear()
	for s: Dictionary in ActionList.SECTIONS:
		for a: Dictionary in s.actions:
			if String(a.get("note", "")).length() < 10:
				bad.append(a.id + ": no description")
			if version.search(a.get("changed", "")) == null or ActionList.later(a.changed, now):
				bad.append(a.id + ": version")
			for w: Array in [[""]] + a.get("ways", []):
				if not ResourceLoader.exists(ActionList.picture(a.id, w[0])):
					bad.append("%s %s: no picture" % [a.id, w[0]])
	check(bad.is_empty(), "every action has a picture, a description and a version (%s)" % ", ".join(bad))
	check(ActionList.later("0.10.0", "0.9.9") and not ActionList.later("0.9.0", "0.9.0"), "versions are compared as numbers")


func _check_version() -> void:
	var texts: Array = game._menu.find_children("*", "Label3D", true, false).map(func(l: Label3D) -> String: return l.text)
	check(texts.any(func(t: String) -> bool: return "Version " + game.version() in t), "the main menu says which version this is")
	game.start(Friend.Mode.HUNTER)
	game.friend.enabled = false
	await wait(0.3)
	menu.open()
	check("Version " + game.version() in menu._title.text, "and so does the pause menu")
	menu.close()


func press(heading: String) -> void:
	for i in menu.cards.size():
		if heading in (menu.cards[i].get_child(1) as Label3D).text:
			menu._does[i].call()
			await process_frame
			return
	check(false, "there is a card %s" % heading)


func _check_numbers() -> void:
	game.day = 3
	game._save_run()
	menu.open()
	await press("CHEATS")
	await press("NUMBERS")
	check(menu.page == Pause.Page.NUMBERS and menu.big.on, "the numbers are among the cheats")
	var was: float = pl.health.hp[0]
	await press("-")
	check(pl.health.hp[0] == was and not game.testing, "the first change asks whether you mean it")
	await press("-")
	check(pl.health.hp[0] == was - 5.0 and game.testing, "the second one does it, and the run is a test")
	await press("+")
	check(pl.health.hp[0] == was, "plus puts it back")
	var unread := []
	for s: Dictionary in CheatList.all(game):
		for r: Dictionary in s.rows:
			var at: float = r.get.call()
			if CheatList.said(r) == "" or r.note == "":
				unread.append(r.name)
			if not r.set_to.is_valid():
				continue
			for way: int in ([1, -1] if at < r.most else [-1, 1]):
				var before: float = r.get.call()
				if not CheatList.change(r, way) or absf(r.get.call() - before) > r.step + 0.001:
					unread.append("%s %+d (%.2f, %.2f)" % [r.name, way, before, r.get.call()])
			if absf(r.get.call() - at) > 0.011 and at < r.most - 0.02 and r.name != "SUSPICION":
				unread.append("%s: %.2f is not %.2f" % [r.name, r.get.call(), at])
	check(unread.is_empty(), "every number can be read, and changed there and back (%s)" % ", ".join(unread))
	pl.health.damage(BodyHealth.Part.L_LEG, 60.0, "a test")
	pl.health.blood = 3.0
	pl.needs.level.water = 5.0
	CheatList.heal(game)
	CheatList.fill(game)
	check(pl.health.hp[BodyHealth.Part.L_LEG] == 65.0 and not pl.health.fractured[BodyHealth.Part.L_LEG] and pl.health.blood == 5.0 and pl.needs.level.water == 100.0,
		"one card heals everything, another one fills you up")
	menu.close()
	game.friend.hostile = true
	game.friend.enabled = true
	CheatList.suspect(game.friend, 100.0)
	await wait(0.1)
	check(game.friend.suspicion.level == Suspicion.Level.HUNTING, "at a hundred she hunts you")
	game.friend.enabled = false
	check(FileAccess.file_exists(game.SAVE), "your saved morning is still there")
	game.show_numbers(true)
	await wait(0.5)
	var said: Array = game._numbers._sides.map(func(l: Label3D) -> String: return l.text)
	check("head  35" in said[0] and "suspicion" in said[1], "the panel shows yours and hers while you play")
	game.show_numbers(false)


func _check_items() -> void:
	game.leave()
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	pl.put(Vector3(-10, 0.05, 20), 0.0)
	await wait(0.5)
	var bad := []
	for kind: String in Item.KINDS:
		if not game.conjure(kind):
			bad.append(kind)
			continue
		var item: Item = game._items.back()
		await wait(0.4)
		if not is_instance_valid(item) or item.kind != kind or item.global_position.distance_to(pl.global_position) > 5.0 or item.global_position.y < -0.5:
			bad.append("%s %s" % [kind, item.global_position - pl.global_position if is_instance_valid(item) else Vector3.INF])
		if is_instance_valid(item):
			item.queue_free()
	check(bad.is_empty(), "every item lands in front of you (%s)" % ", ".join(bad))
	pl.held = true
	check(not game.conjure("crumb"), "but not while she holds you")
	pl.held = false


## Every category and every page of it, and no two cards on top of each other.
func _check_pages() -> void:
	menu.open()
	for page: Pause.Page in [Pause.Page.ACTIONS, Pause.Page.ITEMS, Pause.Page.NUMBERS]:
		var shown := {}
		var tabs := {"ACTIONS": ActionList.SECTIONS.size() + 1, "ITEMS": ItemCatalog.SECTIONS.size(), "NUMBERS": CheatList.all(game).size()}[Pause.Page.keys()[page]] as int
		var clash := []
		for t in tabs:
			menu.big._tab[page] = t
			menu.big._sheet = 0
			menu._show(page)
			while true:
				await process_frame
				for i in menu.cards.size():
					shown[(menu.cards[i].get_child(1) as Label3D).text] = true
					menu.big.tell(i)
					for j in i:
						var gap := (menu.cards[i].position - menu.cards[j].position).abs()
						var both: Vector2 = (menu.cards[i].get_meta("size") + menu.cards[j].get_meta("size")) / 2.0
						if gap.x < both.x - 0.0001 and gap.y < both.y - 0.0001:
							clash.append("%s, %s" % [(menu.cards[i].get_child(1) as Label3D).text, (menu.cards[j].get_child(1) as Label3D).text])
				for v: Array in menu.big._values:
					shown[v[0].name] = true
				var sheet := menu.big._sheet
				for i in menu.cards.size():
					if (menu.cards[i].get_child(1) as Label3D).text.begins_with("MORE"):
						menu._does[i].call()
						break
				if menu.big._sheet <= sheet:
					break
		check(clash.is_empty(), "%s: no card covers another one (%s)" % [Pause.Page.keys()[page], "; ".join(clash)])
		var missing := []
		match page:
			Pause.Page.ACTIONS:
				for s: Dictionary in ActionList.SECTIONS:
					missing.append_array(s.actions.map(func(a: Dictionary) -> String: return a.name))
			Pause.Page.ITEMS:
				for s: Dictionary in ItemCatalog.SECTIONS:
					missing.append_array(s.items.map(func(i: Dictionary) -> String: return i.name))
			_:
				for s: Dictionary in CheatList.all(game):
					missing.append_array(s.rows.map(func(r: Dictionary) -> String: return r.name))
		missing = missing.filter(func(n: String) -> bool: return not shown.has(n))
		check(missing.is_empty(), "%s: everything on the list can be reached (%s)" % [Pause.Page.keys()[page], ", ".join(missing)])
	menu.close()
