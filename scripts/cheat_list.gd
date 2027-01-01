class_name CheatList
extends RefCounted
## Every number of yours and of hers, for the NUMBERS page of the cheats and for the panel
## that shows them while you play. Both build themselves from this list: a new bar is one new
## line in all(), and a new category one new entry.
##
##   name, note   what it is called, and what the number means
##   get          returns it, and `set_to` (if you can change it) takes the new one
##   step, least, most    how much plus and minus change, and between which numbers
##   say          how it is written, if a plain number won't do
##   short        its name on the panel. Without one it isn't there
##   hers         on her side of the panel
##
## A category can have `buttons`, as [name, note, function].

const LEVELS := ["calm", "curious", "searching", "hunting"]


static func all(game: Node3D) -> Array:
	return [_health(game), _wounds(game), _needs(game), _mind(game), _senses(game), _evelyn(game), _nest(game), _cars(game), _run(game)]


static func _row(name: String, note: String, get_: Callable, set_to := Callable(), step := 1.0, least := 0.0, most := 100.0, short := "", say := Callable()) -> Dictionary:
	return {name = name, note = note, get = get_, set_to = set_to, step = step, least = least, most = most, short = short, say = say}


## A row for a property of an object, whichever object it is by then.
static func _of(name: String, note: String, who: Callable, what: String, step: float, least: float, most: float, short := "", say := Callable()) -> Dictionary:
	return _row(name, note, func() -> float: return float(who.call().get(what)), func(v: float) -> void: who.call().set(what, v), step, least, most, short, say)


static func _yes(v: float) -> String:
	return "yes" if v > 0.0 else "no"


static func _share(v: float) -> String:
	return "%d %%" % roundi(v * 100.0)


# --- You -----------------------------------------------------------------

static func _health(game: Node3D) -> Dictionary:
	var you: Player = game.player
	var rows := []
	for i in BodyHealth.PART_NAMES.size():
		var part: String = BodyHealth.PART_NAMES[i]
		# At nothing left of head or chest you are dead, and that is not what plus and minus are for.
		var least := 1.0 if i <= BodyHealth.Part.THORAX else 0.0
		rows.append(_row(part.to_upper(), "Health of your %s, %d at most.%s" % [part, BodyHealth.MAX_HP[i], "" if least > 0.0 else " At 0 it is crushed."],
			func() -> float: return you.health.hp[i], func(v: float) -> void: you.health.hp[i] = v, 5.0, least, BodyHealth.MAX_HP[i], part))
	return {name = "YOUR HEALTH", note = "Each part of your body", color = Color("ff7f96"), rows = rows,
		buttons = [["HEAL ALL", "Health, wounds and blood", heal.bind(game)]]}


static func _wounds(game: Node3D) -> Dictionary:
	var you: Player = game.player
	var rows := []
	for i in BodyHealth.PART_NAMES.size():
		var part: String = BodyHealth.PART_NAMES[i]
		rows.append(_row(part.to_upper() + ": BLEEDING", "0 not at all, 1 a little, 2 heavily",
			func() -> float: return you.health.bleed[i], func(v: float) -> void: you.health._set_bleed(i, int(v), true), 1.0, 0.0, 2.0))
		rows.append(_row(part.to_upper() + ": INFECTION", "You feel it from %d %%. At 100 %% it kills" % roundi(BodyHealth.SICK_FROM * 100.0),
			func() -> float: return you.health.infection[i], func(v: float) -> void: you.health.infection[i] = v, 0.05, 0.0, 0.95, "", _share))
		if i >= BodyHealth.Part.L_ARM:
			rows.append(_row(part.to_upper() + ": BROKEN", "Whether the bone is broken",
				func() -> float: return float(you.health.fractured[i]), func(v: float) -> void: you.health.fractured[i] = v > 0.0, 1.0, 0.0, 1.0, "", _yes))
	return {name = "YOUR WOUNDS", note = "Bleeding, infection and broken bones", color = Color("ff5470"), rows = rows}


static func _needs(game: Node3D) -> Dictionary:
	var you: Player = game.player
	var rows := [
		_of("BLOOD", "Litres, %.0f at most. It never falls below %.0f" % [BodyHealth.BLOOD_MAX, BodyHealth.BLOOD_LEAST], func() -> Object: return you.health,
			"blood", 0.25, BodyHealth.BLOOD_LEAST, BodyHealth.BLOOD_MAX, "blood", func(v: float) -> String: return "%.2f l" % v),
		_of("STAMINA", "For running, climbing and holding on", func() -> Object: return you.health, "stamina", 10.0, 0.0, 100.0, "stamina"),
		_row("MOST STAMINA", "What wounds, hunger and smell leave of it", func() -> float: return you.health.max_stamina()),
	]
	for need: Array in [["food", "FOOD", "At 0 you starve"], ["water", "WATER", "At 0 you die of thirst"], ["energy", "ENERGY", "You can sleep when it is low"]]:
		rows.append(_row(need[1], need[2], func() -> float: return you.needs.level[need[0]], func(v: float) -> void: you.needs.level[need[0]] = v, 10.0, 0.0, 100.0, need[0]))
	rows.append(_of("FOOD POISONING", "Seconds left of it", func() -> Object: return you.needs, "sick", 15.0, 0.0, 300.0, "poisoned"))
	return {name = "YOUR NEEDS", note = "Blood, stamina, food, water and sleep", color = Color("ffb35c"), rows = rows,
		buttons = [["FILL ALL", "Blood, stamina, food, water and energy", fill.bind(game)]]}


static func _mind(game: Node3D) -> Dictionary:
	var you: Player = game.player
	var mind := func() -> Object: return you.mind
	var rows := [
		_row("MIND", "At 0 it is broken. %.0f is a whole one" % Mind.FULL, func() -> float: return you.mind.level, func(v: float) -> void:
			you.mind.level = minf(v, you.mind.most)
			if you.mind.level >= Mind.WHOLE_AGAIN:
				you.mind.broken = false, 10.0, 0.0, Mind.FULL, "mind"),
		_of("MOST MIND", "Passing out takes some of it for good", mind, "most", 10.0, 50.0, Mind.FULL),
		_of("PASSED OUT", "How often. %d times is the end" % Mind.LAST_BLACKOUT, mind, "blackouts", 1.0, 0.0, Mind.LAST_BLACKOUT - 1.0, "passed out"),
		_row("SMELL AROUND YOU", "Above %d %% it wears your mind down" % roundi(Mind.SAFE * 100.0), func() -> float: return you.mind.smell, Callable(), 1.0, 0.0, 1.0, "smell", _share),
	]
	for dirt: Array in [["saliva", "SALIVA ON YOU"], ["snot", "SNOT ON YOU"], ["dirt", "DIRT ON YOU"]]:
		rows.append(_row(dirt[1], "It smells, and it wears your mind down", func() -> float: return you.marks.get(dirt[0]),
			func(v: float) -> void: you.marks.set(dirt[0], v), 0.1, 0.0, 1.0, "", _share))
	return {name = "YOUR MIND", note = "And what smells", color = Color("c58bff"), rows = rows,
		buttons = [["CLEAR ALL", "A whole mind, and nothing on you", func() -> void:
			you.mind = Mind.new()
			for what: String in ["saliva", "snot", "dirt"]:
				you.marks.set(what, 0.0)]]}


static func _side(v: float) -> String:
	return "no" if v < 0.0 else "left" if v < 0.5 else "right"


static func _days(v: float) -> String:
	return "%.1f days" % v


static func _senses(game: Node3D) -> Dictionary:
	var you: Player = game.player
	var senses := func() -> Object: return you.senses
	return {name = "YOUR SENSES", note = "What she has ruined of them", color = Color("ffb35c"), rows = [
		_of("HURT EYE", "From the needle. Red and cloudy for good", senses, "eye", 1.0, -1.0, 1.0, "", _side),
		_of("DULL EAR", "From the cotton bud. For good", senses, "ear", 1.0, -1.0, 1.0, "", _side),
		_of("STEPS IN ONE EAR", "From being under her sole. For good", senses, "steps", 1.0, -1.0, 1.0, "", _side),
		_row("TASTE OF HER FEET", "Food fills you half. Water helps for a few minutes", func() -> float: return float(you.senses.taste),
			func(v: float) -> void: you.senses.taste = v > 0.0, 1.0, 0.0, 1.0, "", _yes),
		_of("NO NOSE", "Smells wear you down, and nothing warns you", senses, "nose", 0.5, 0.0, Senses.NOSE, "", _days),
		_of("PRINT OF HER TOE", "In the middle of your view", senses, "print_", 0.5, 0.0, Senses.PRINT, "", _days),
		_of("HER SOCK ON YOUR FACE", "You can't take it off", senses, "mask", 0.25, 0.0, Senses.WEARS, "", _days),
		_of("AIR SMELLS WRONG", "Your mind mends half as fast", senses, "wrong_air", 0.5, 0.0, Senses.WRONG, "", _days),
		_row("RAW CHEEK", "Touch it and it stings", func() -> float: return you.senses.raw, func(v: float) -> void:
			you.senses.raw = v
			if you.senses.cheek == 0:
				you.senses.cheek = 1, 0.5, 0.0, Senses.RAW, "", _days),
		_of("DIZZY", "Your steps drift", senses, "dizzy", 0.25, 0.0, Senses.DIZZY, "", _days),
		_of("GLUED LIPS", "Pull them apart with your hand", senses, "lips", 1.0, 0.0, 1.0, "", _yes),
	], buttons = [["ALL WELL", "As good as new", func() -> void: you.senses = Senses.new()]]}


# --- Her -----------------------------------------------------------------

static func _evelyn(game: Node3D) -> Dictionary:
	var her: Friend = game.friend
	var rows := [
		_row("SUSPICION", "Curious from %.0f, searches from %.0f, hunts at %.0f" % [Suspicion.CURIOUS_AT, Suspicion.SEARCH_AT, Suspicion.HUNT_AT],
			func() -> float: return her.suspicion.value, func(v: float) -> void: suspect(her, v), 5.0, 0.0, Suspicion.HUNT_AT, "suspicion"),
		_row("SHE IS", "What her suspicion makes of her", func() -> float: return her.suspicion.level, Callable(), 1.0, 0.0, 3.0, "she is", func(v: float) -> String: return LEVELS[int(v)]),
		_row("SHE DOES", "Her state right now", func() -> float: return her.state, Callable(), 1.0, 0.0, 99.0, "she does", func(_v: float) -> String: return doing(game)),
		_row("SHE SEES YOU", "How clearly, right now", func() -> float: return her.sees_player, Callable(), 1.0, 0.0, 9.0, "sees you", _share),
		_row("SHE THINKS YOU ARE IN", "The room, and how sure she is. HER MAP on the cheats page shows all of it", func() -> float: return 0.0, Callable(), 1.0, 0.0, 1.0, "thinks", func(_v: float) -> String: return her.hunch.words()),
		_row("SHE HEARD", "The last noise of yours, and whether she knows the spot or only where from", func() -> float: return 0.0, Callable(), 1.0, 0.0, 1.0, "heard", func(_v: float) -> String: return her.ears.words()),
		_row("HER MOOD", "It changes how she hunts and what she does with you, never how clever she is", func() -> float: return her.moods.now(), func(v: float) -> void: feel(game, int(v)), 1.0, 0.0, 3.0, "mood", func(v: float) -> String: return Moods.NAMES[int(v)]),
		_row("HER PLAN", "What she wants, and her next steps", func() -> float: return 0.0, Callable(), 1.0, 0.0, 1.0, "plan", func(_v: float) -> String: return her.plan.words()),
		_row("SHE THINKS YOU LIVE", "Her best guess, and how sure she is", func() -> float: return 0.0, Callable(), 1.0, 0.0, 1.0, "your home", func(_v: float) -> String: return her.theories.words()),
		_row("SHE TAKES YOU FOR", "From what she saw you do", func() -> float: return 0.0, Callable(), 1.0, 0.0, 1.0, "takes you for", func(_v: float) -> String: return her.moods.you() if her.moods.you() != "" else "nothing yet"),
		_row("ESCAPES", "Out of the places she keeps you in. From %d on she thinks of nothing else" % Moods.ALWAYS, func() -> float: return her.moods.escapes, func(v: float) -> void: her.moods.escapes = int(v), 1.0, 0.0, 9.0),
		_row("GOT AWAY FROM HER", "Chases she has lost. At %d, %d when angry or %d when obsessed the next catch costs you a limb" % [Moods.LOSSES[0], Moods.LOSSES[2], Moods.LOSSES[3]], func() -> float: return her.moods.losses, func(v: float) -> void: her.moods.losses = int(v), 1.0, 0.0, 9.0, "got away"),
		_row("WHY SHE DOES THIS", "While she keeps you: the reason for what she chose last", func() -> float: return 0.0, Callable(), 1.0, 0.0, 1.0, "why", func(_v: float) -> String: return game.captivity.why.to_lower() if game.captivity != null and game.captivity.why != "" else "no reason"),
		_row("HEARS TWICE AS FAR", "While she rests, listens or has noticed something", func() -> float: return float(her.careful()), Callable(), 1.0, 0.0, 1.0, "careful", _yes),
		_row("HOSTILE", "If not, she means no harm", func() -> float: return float(her.hostile), func(v: float) -> void: her.hostile = v > 0.0, 1.0, 0.0, 1.0, "hostile", _yes),
		_row("SHE KNOWS YOU", "Or takes you for an insect", func() -> float: return float(her.knows), func(v: float) -> void: her.knows = v > 0.0, 1.0, 0.0, 1.0, "knows you", _yes),
		_of("ALERTNESS", "How sharp her senses are. It grows every day", func() -> Object: return her, "alertness", 0.1, 0.1, 5.0, "", func(v: float) -> String: return "x %.2f" % v),
		_row("HOW CRUEL SHE TALKS", "It grows with every day she keeps you. Never while she's clueless", func() -> float: return float(Talk.cruelty if Talk.cruelty >= 0 else her.past.cruelty()), func(v: float) -> void: Talk.cruelty = int(v), 1.0, 0.0, 3.0, "cruel"),
		_of("DIRT ON HER FEET", "It makes the smell stronger", func() -> Object: return her, "dirt", 0.1, 0.0, 1.0, "foot dirt", _share),
	]
	for want: Array in [["hungry", "HUNGRY", "Then she eats at the kitchen table"], ["sleepy", "SLEEPY", "Then she goes to bed"], ["dusty", "WANTS TO CLEAN", "Then she vacuums"], ["film", "HER SHOW IS ON", "Then she sits down on the sofa"]]:
		rows.append(_row(want[1], want[2], func() -> float: return float(her.get(want[0])), func(v: float) -> void: her.set(want[0], v > 0.0), 1.0, 0.0, 1.0, "", _yes))
	for r: Dictionary in rows:
		r.hers = true
	return {name = "EVELYN", note = "What she thinks, knows and does", color = Color("f07ad0"), rows = rows,
		buttons = [["CALM HER", "She forgets what she just noticed", func() -> void:
			her.suspicion.calm()
			her.suspicion.level = Suspicion.Level.CALM
			if her.enabled and her.state in [Friend.State.INVESTIGATE, Friend.State.PEEK, Friend.State.HUNT, Friend.State.NOTICED, Friend.State.PRETEND]:
				her._set_state(Friend.State.ROUTINE)]]}


static func _nest(game: Node3D) -> Dictionary:
	var hunt: NestHunt = game.nest
	var rows := [
		_row("ALL CLUES", "She stops at your wall from %.1f, and finds it from %.1f with %d kinds" % [NestHunt.WARNS[0], NestHunt.FINDS, NestHunt.KINDS],
			func() -> float: return hunt.sum(), Callable(), 1.0, 0.0, 5.0, "nest clues", func(v: float) -> String: return "%.2f" % v)]
	for c: Array in [["light", "LIGHT", "It shows on her floor at night"], ["noise", "NOISE", "Heard through the wall"], ["trail", "TRAIL", "Crumbs and rubbish by your door"], ["seen", "SEEN", "She saw where you ran to"]]:
		rows.append(_row(c[1], c[2] + ". Counts from %.1f" % NestHunt.COUNTS, func() -> float: return hunt.clues[c[0]], func(v: float) -> void: hunt.clues[c[0]] = v,
			0.1, 0.0, NestHunt.MOST, "", func(v: float) -> String: return "%.2f" % v))
	rows.append(_of("WARNINGS", "How often she stopped at your wall", func() -> Object: return hunt, "warned", 1.0, 0.0, 2.0))
	rows.append(_row("NEST FOUND", "She knows where you live", func() -> float: return float(hunt.found), func(v: float) -> void: hunt.found = v > 0.0, 1.0, 0.0, 1.0, "nest found", _yes))
	rows.append(_of("SMELL IN THE NEST", "Left behind by her sock", func() -> Object: return hunt, "stink", 0.1, 0.0, 1.0, "", _share))
	for r: Dictionary in rows:
		r.hers = true
	return {name = "NEST CLUES", note = "How close she is to finding your home", color = Color("ff8f5c"), rows = rows}


static func _cars(game: Node3D) -> Dictionary:
	var rows := []
	for c: Car in game.cars.all:
		var name_: String = c.title().to_upper()
		rows.append(_row(name_ + ": BATTERY", "How full it is", func() -> float: return c.charge, func(v: float) -> void: c.charge = v, 0.1, 0.0, 1.0, "", _share))
		rows.append(_row(name_ + ": CRUSHED", "How often she has trodden on it. After %d it is gone" % Car.LIVES, func() -> float: return c.crushed))
	rows.append(_row("GARAGE", "How far you have drilled", func() -> float: return 1.0 if game.cars.garage.ready_ else game.cars.garage.drilled, Callable(), 0.1, 0.0, 1.0, "", _share))
	rows.append(_row("WALL OUTLET", "Whether its wires are connected", func() -> float: return float(game.cars.garage.mains), Callable(), 1.0, 0.0, 1.0, "", _yes))
	return {name = "THE CARS", note = "Three toy cars and a garage", color = Color("ffd35c"), rows = rows,
		buttons = [["REPAIR ALL CARS", "On four wheels, with a motor and a full battery", func() -> void: for c: Car in game.cars.all: c.whole()],
			["OPEN THE GARAGE", "Without the drill, and with current", func() -> void: game.cars.garage.give()]]}


static func _run(game: Node3D) -> Dictionary:
	return {name = "THE RUN", note = "Day and time", color = Color("6fa8ff"), rows = [
		_of("DAY", "The day you are on", func() -> Object: return game, "day", 1.0, 1.0, 99.0, "day"),
		_of("TIME", "How much of the day is over", func() -> Object: return game, "clock", Needs.DAY / 20.0, 0.0, Needs.DAY * 0.95, "time",
			func(v: float) -> String: return "%d %%" % roundi(v / Needs.DAY * 100.0)),
	]}


# --- What the buttons do ---------------------------------------------------

static func heal(game: Node3D) -> void:
	var was: BodyHealth = game.player.health
	for i in was.hp.size():
		was.hp[i] = BodyHealth.MAX_HP[i]
		was.bleed[i] = BodyHealth.Bleed.NONE
		was.infection[i] = 0.0
		was.dirt[i] = 0.0
		was.clot[i] = 0.0
		for flags: Array[bool] in [was.fractured, was.wounded, was.covered, was.splinted, was.tied, was.crooked, was.ruined, was.gone]:
			flags[i] = false
	was.blood = BodyHealth.BLOOD_MAX


static func fill(game: Node3D) -> void:
	var you: Player = game.player
	you.health.blood = BodyHealth.BLOOD_MAX
	you.needs.sick = 0.0
	you.needs.failing = 0.0
	for k: String in you.needs.level:
		you.needs.level[k] = 100.0
	you.health.stamina_modifiers["needs"] = you.needs.strength()
	you.health.stamina = you.health.max_stamina()


## Puts her in that mood.
static func feel(game: Node3D, mood: int) -> void:
	var m: Moods = game.friend.moods
	m.escapes = mini(m.escapes, Moods.ALWAYS - 1)
	m.boredom = float(mood == Moods.BORED)
	m.anger = float(mood == Moods.ANGRY)
	m.obsession = float(mood == Moods.OBSESSED)


## She gets there as if she had noticed it herself, and knows from where.
static func suspect(her: Friend, v: float) -> void:
	her.suspicion.value = v
	her.suspicion.last_known = her.player.global_position
	her.suspicion.unseen = 0.0
	if her.suspicion.level == Suspicion.Level.HUNTING and v < Suspicion.HUNT_AT:
		her.suspicion.level = Suspicion.Level.SEARCHING


## In her hands it is the act that counts, otherwise her state or her trick.
static func doing(game: Node3D) -> String:
	if game.captivity != null:
		return game.captivity.act if game.captivity.act != "" else "keeps you"
	var her: Friend = game.friend
	if her.trick != null and her.trick.id != "":
		return her.trick.id
	return String(Friend.State.keys()[her.state]).to_lower()


# --- For the page and the panel ---------------------------------------------

static func said(row: Dictionary) -> String:
	var v: float = row.get.call()
	if (row.say as Callable).is_valid():
		return row.say.call(v)
	return str(roundi(v))


## One step up or down. False if it stays as it was.
static func change(row: Dictionary, way: int) -> bool:
	if not (row.set_to as Callable).is_valid():
		return false
	var was: float = row.get.call()
	row.set_to.call(clampf(was + way * row.step, row.least, row.most))
	return not is_equal_approx(was, row.get.call())
