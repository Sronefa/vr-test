class_name Talk
extends RefCounted
## Everything she can say, from the files in words/. The scripts still ask for a line of their
## own, such as "Hm? What was that?". That line is one of many for the same moment, and
## instead() chooses between all of them: never one she has said before while there are others
## left, more often one that fits what really happened, and crueller ones the longer she has you.
##
## A file looks like this:
##
##   # moment             what the lines are for. "# moment ~" if she may also say nothing
##   = Hm? What was that? the lines in the scripts it stands for. She says these too
##   What was that noise? another line
##   [2] I'll find you.   how cruel it is, 1 to 3. Without a number anyone could say it
##   [1 kept>2 leg] ...   only if it is true: names from Past.facts(), alone for "at least
##                        once", or with > < =, or with ! for "never"
##   ... <kept> days ...  the number itself, in words
##
## Crueller lines need Past.cruelty(), and a friend who isn't clueless.
## New content: give its lines in the scripts a moment in words/, or they are said as they are.
## tests/talk_tests.gd checks all of it.

const FOLDER := "res://words"
const KEPT := "user://said.cfg"
const NOTHING := 0.07  # chance that she only looks at you
const OUT_LOUD := 0.55  # chance that she looks for a line that was recorded
const REST := 8  # and how many others come before she says the same one again
const NUMBERS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]

## The lines as they are in the scripts, for tests that wait for one of them.
static var fixed := false
## 0 to 3 if the cheats have set it, or -1.
static var cruelty := -1
static var her: Friend
static var moments := {}  # name: {lines: Array[Dictionary], silent: bool}
static var _of := {}  # line in the scripts: name of its moment
static var moment := ""  # what the last line was for, or "" if it had no moment
static var loud := true  # lines that she can say with her own voice come more often
static var _said := {}  # moment: {hash of a line: true}. Kept from one run to the next
static var _picked := ""  # the line that was chosen last
static var _fresh := false  # something was said since the file was written


static func instead(text: String) -> String:
	read()
	moment = _of.get(text, moment if _picked == text else "")
	if fixed or not _of.has(text) or her == null:
		return text
	var out := pick(_of[text])
	return text if out == "?" else out


## A line for this moment, "" if she says nothing, or "?" if there is none.
static func pick(what: String) -> String:
	read()
	moment = what
	var m: Dictionary = moments[moment]
	if m.silent and randf() < NOTHING:
		return ""
	var facts := her.past.facts(her)
	var most := level()
	var fits: Array = m.lines.filter(func(l: Dictionary) -> bool: return l.cruel <= most and _true(l.needs, facts))
	if fits.is_empty():
		return "?"
	var said: Dictionary = _said.get_or_add(moment, {})
	var left := fits.filter(func(l: Dictionary) -> bool: return not said.has(l.id))
	if left.is_empty():
		# All of them. She starts again, but not with what she said last.
		var last := said.keys().slice(-REST if fits.size() > REST * 2 else -1)
		for l: Dictionary in fits:
			if not l.id in last:
				said.erase(l.id)
		left = fits.filter(func(l: Dictionary) -> bool: return not l.id in last)
		if left.is_empty():
			left = fits
	if loud and Voice.any() and Sfx.dice.randf() < OUT_LOUD:
		left = _loud_ones(fits, said, left)
	var total := 0.0
	for l: Dictionary in left:
		total += _weight(l, most)
	var at := randf() * total
	var line: Dictionary = left.back()
	for l: Dictionary in left:
		at -= _weight(l, most)
		if at <= 0.0:
			line = l
			break
	said.erase(line.id)  # to the end of the row
	said[line.id] = true
	_fresh = true
	_picked = _fill(line.text, facts)
	return _picked


## Of those that were recorded the ones she hasn't said, or else what she said longest ago.
static func _loud_ones(fits: Array, said: Dictionary, left: Array) -> Array:
	var mine := fits.filter(func(l: Dictionary) -> bool: return Voice.recorded(l.text))
	var fresh := mine.filter(func(l: Dictionary) -> bool: return not said.has(l.id))
	if not fresh.is_empty():
		return fresh
	var order := said.keys()
	var old := mine.filter(func(l: Dictionary) -> bool: return order.find(l.id) < order.size() - REST)
	if old.is_empty():
		return left
	old.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return order.find(a.id) < order.find(b.id))
	return [old[0]]


## How cruel she may be by now.
static func level() -> int:
	if her.mode == Friend.Mode.CLUELESS or not her.knows:
		return 0
	return cruelty if cruelty >= 0 else her.past.cruelty()


static func _weight(l: Dictionary, most: int) -> float:
	return (1.0 + 0.5 * float(l.cruel) * most) * (1.0 if l.needs.is_empty() else 3.0)


static func _true(needs: Array, facts: Dictionary) -> bool:
	for n: Array in needs:
		var v: int = facts.get(n[0], 0)
		var ok := false
		match n[1]:
			">": ok = v > n[2]
			"<": ok = v < n[2]
			"=": ok = v == n[2]
		if not ok:
			return false
	return true


static func _fill(text: String, facts: Dictionary) -> String:
	if not "<" in text:
		return text
	for what: String in facts:
		var hole := "<%s>" % what
		if hole in text:
			var n: int = facts[what]
			var word: String = NUMBERS[n] if n < NUMBERS.size() else str(n)
			if text.begins_with(hole):
				word = word.capitalize()
			text = text.replace(". " + hole, ". " + word.capitalize()).replace(hole, word)
	return text


static func read() -> void:
	if not moments.is_empty():
		return
	var condition := RegEx.create_from_string("^(!?)([a-z_]+)(?:([<>=])(\\d+))?$")
	for file in DirAccess.get_files_at(FOLDER):
		if not file.ends_with(".txt"):
			continue
		var now := {}
		var name := ""
		for raw in FileAccess.get_file_as_string(FOLDER.path_join(file)).split("\n"):
			var line := raw.strip_edges()
			if line == "" or line.begins_with("//"):
				continue
			if line.begins_with("# "):
				name = line.trim_prefix("# ").trim_suffix(" ~")
				now = moments.get_or_add(name, {lines = [], silent = false})
				now.silent = now.silent or line.ends_with(" ~")
				continue
			var cruel := 0
			var needs := []
			if line.begins_with("= "):
				line = line.trim_prefix("= ")
				_of[line] = name
			elif line.begins_with("["):
				var end := line.find("]")
				for word in line.substr(1, end - 1).split(" ", false):
					if word.is_valid_int():
						cruel = int(word)
						continue
					var c := condition.search(word)
					if c == null:
						push_error("%s: what does [%s] mean?" % [file, word])
					elif c.get_string(1) == "!":
						needs.append([c.get_string(2), "=", 0])
					elif c.get_string(3) == "":
						needs.append([c.get_string(2), ">", 0])
					else:
						needs.append([c.get_string(2), c.get_string(3), int(c.get_string(4))])
				line = line.substr(end + 1).strip_edges()
			now.lines.append({text = line, cruel = cruel, needs = needs, id = line.hash()})
	var f := ConfigFile.new()
	if f.load(KEPT) == OK:
		_said = f.get_value("said", "lines", {})


## So that she doesn't repeat herself tomorrow either.
static func keep() -> void:
	if not _fresh or fixed:
		return
	_fresh = false
	var f := ConfigFile.new()
	f.set_value("said", "lines", _said)
	f.save(KEPT)


static func forget() -> void:
	_said = {}


## How many lines there are, for the tests and the cheats.
static func count() -> int:
	read()
	var n := 0
	for m: Dictionary in moments.values():
		n += m.lines.size()
	return n
