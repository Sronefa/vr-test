extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/talk_tests.gd
## Her lines in words/: every one can be said, none comes back too soon, cruel ones wait for
## their time, and numbers in them are true.

var _failed := 0
var _count := 0


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func _run() -> void:
	await process_frame
	load("res://scripts/game.gd").SETTINGS = "user://test_talk_settings.cfg"
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://talk_run.cfg"
	await physics_frame
	var her: Friend = game.friend
	Talk.loud = false
	Talk.forget()
	print("%d lines for %d moments" % [Talk.count(), Talk.moments.size()])
	check(Talk.count() >= 6000, "ten times as many lines as she had (%d)" % Talk.count())
	_files()
	her.mode = Friend.Mode.HUNTER
	her.knows = true
	_no_repeats()
	_cruelty(her)
	_truth(her)
	_kept(her)
	_out_loud()
	Talk.forget()
	her.hush()
	Talk.cruelty = -1
	her.say("Hm? What was that?")
	check(her._bubble.text != "" and Talk._of.has("Hm? What was that?"), "a line from the scripts becomes one of many")
	her.hush()
	her.cut_in("This is a line nobody has written.")
	check(her._bubble.text == "This is a line nobody has written.", "a line without a moment is said as it is")
	game._erase_run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SETTINGS))
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _files() -> void:
	var scripts := ""
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			scripts += FileAccess.get_file_as_string("res://scripts/" + file)
	var seen := {}
	var twice := []
	var long := []
	var gone := []
	for name: String in Talk.moments:
		for l: Dictionary in Talk.moments[name].lines:
			if seen.has(l.text):
				twice.append(l.text)
			seen[l.text] = true
			if l.text.length() > 150:
				long.append(l.text)
	for text: String in Talk._of:
		if not text.c_escape() in scripts and not text in scripts:
			gone.append(text)
	check(twice.is_empty(), "no line is there twice %s" % [twice])
	check(long.is_empty(), "none is too long to read %s" % [long])
	check(gone.is_empty(), "each one that stands for a line in a script still does %s" % [gone])
	var known := Talk.her.past.facts(Talk.her)
	var odd := []
	for name: String in Talk.moments:
		for l: Dictionary in Talk.moments[name].lines:
			for n: Array in l.needs:
				if not known.has(n[0]) and not n[0].begins_with("did_") and not n[0] in Past.COUNTED:
					odd.append(n[0])
			if "<" in l.text and not l.needs.any(func(n: Array) -> bool: return "<%s>" % n[0] in l.text and n[1] == ">" and n[2] > 0):
				odd.append(l.text)
	check(odd.is_empty(), "every condition means something, and a number is never one or none %s" % [odd])


## Lines with a recording come up more often, but not the same one again and again.
func _out_loud() -> void:
	if not Voice.any():
		return
	Talk.loud = true
	Talk.cruelty = 3
	Talk.forget()
	var said := 0
	var row := []
	var soon := 0
	for i in 200:
		var line := Talk.pick("taste")
		said += int(Voice.recorded(line))
		soon += int(line in row.slice(-Talk.REST))
		row.append(line)
	check(said > 80, "about every second line is one that she says out loud (%d of 200)" % said)
	check(soon == 0, "and none of them comes back too soon (%d)" % soon)
	Talk.loud = false


func _no_repeats() -> void:
	Talk.cruelty = 0
	var said := {}
	var facts := Talk.her.past.facts(Talk.her)
	var all: int = Talk.moments["a noise"].lines.filter(func(l: Dictionary) -> bool: return l.cruel == 0 and Talk._true(l.needs, facts)).size()
	var early := 0
	for i in all:
		var line := Talk.instead("Hm? What was that?")
		early += int(said.has(line))
		said[line] = true
	check(early == 0 and said.size() == all, "all %d lines for a noise come up before one comes back" % all)
	var last := ""
	var twice := 0
	for i in 400:
		var line := Talk.instead("Tch. Slippery.")
		twice += int(line == last)
		last = line
	check(twice == 0, "and never the same one twice in a row")


func _cruelty(her: Friend) -> void:
	Talk.cruelty = -1
	her.past = Past.new()
	check(Talk.level() == 0, "in the beginning she only teases")
	her.past.day = 1
	her.past.caught()
	her.past.day = 6
	check(her.past.kept() == 5 and Talk.level() == 3, "after five days nothing is too cruel")
	var worst := {}
	for i in 600:
		worst[Talk.pick("musing")] = true
	var cruel: Array = Talk.moments["musing"].lines.filter(func(l: Dictionary) -> bool: return l.cruel == 3 and l.needs.is_empty())
	check(cruel.all(func(l: Dictionary) -> bool: return worst.has(l.text)), "then she says all of it")
	her.mode = Friend.Mode.CLUELESS
	Talk.forget()
	var mean := 0
	for name: String in ["musing", "you lose", "order", "gift"]:
		var bad: Array = Talk.moments[name].lines.filter(func(l: Dictionary) -> bool: return l.cruel > 0).map(func(l: Dictionary) -> String: return l.text)
		for i in 300:
			mean += int(Talk.pick(name) in bad)
	check(mean == 0, "a clueless friend is never cruel")
	her.mode = Friend.Mode.HUNTER


func _truth(her: Friend) -> void:
	her.past = Past.new()
	her.past.day = 2
	her.past.caught()
	her.past.day = 8
	her.past.note("lost", 5)
	Talk.forget()
	var numbers := 0
	var wrong := 0
	for i in 300:
		var line := Talk.pick("musing")
		numbers += int("ix days" in line)
		wrong += int("<" in line)
	check(numbers > 0 and wrong == 0, "she says six days when it was six days")
	Talk.cruelty = 3
	her.past = Past.new()
	Talk.forget()
	var claims := 0
	for i in 400:
		claims += int(" days" in Talk.pick("musing") and "six days" in Talk.pick("musing"))
	check(claims == 0, "and nothing that never happened")


func _kept(her: Friend) -> void:
	var real := Talk.KEPT
	var had := FileAccess.get_file_as_bytes(real) if FileAccess.file_exists(real) else PackedByteArray()
	Talk.forget()
	var line := Talk.pick("order")
	Talk.keep()
	Talk.forget()
	Talk.moments = {}
	Talk.read()
	check((Talk._said.get("order", {}) as Dictionary).has(line.hash()), "she remembers what she has said after the game was closed")
	if had.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(real))
	else:
		FileAccess.open(real, FileAccess.WRITE).store_buffer(had)
	her.past.note("lost", 3)
	var again := Past.new()
	again.from_dict(her.past.to_dict())
	check(again.times("lost") == 3, "and what happened, when the run goes on")
