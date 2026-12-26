class_name ActionList
extends RefCounted
## Everything she can do with you once she has you, for the ACTIONS page of the pause menu.
## Choosing one puts you in her hand and it begins, whatever was going on before.
##
## Something new for her needs one line here: `id` is the name of the act in Captivity, or of
## a scene in Captivity.rehearse(). `ways` are the variants you can ask for, as [id, name].
## Whoever runs the act gets the chosen one from Captivity.asked_for(), and "" leaves it to
## her. tests/action_tests.gd plays all of them, and fails if an act is missing here.

const SECTIONS := [
	{name = "IN HER HAND", note = "Held in front of her face", color = Color("ff9ec4"), actions = [
		{id = "squeeze", name = "SQUEEZE", note = "She closes her fingers"},
		{id = "taste", name = "TASTE", note = "Into her mouth", ways = [
			["head", "HEAD FIRST"], ["legs", "LEGS FIRST"], ["swallowed", "SWALLOWED"], ["finished", "SPAT OUT, STEPPED ON"]]},
		{id = "smear", name = "LICK", note = "From your feet to your face"},
		{id = "snot", name = "SNEEZE", note = "All over you"},
		{id = "stare", name = "STARING CONTEST", note = "Don't look away"},
		{id = "nurse", name = "BAD NURSE", note = "With a broken leg"},
		{id = "bell", name = "BELL", note = "On your ankle"},
		{id = "collar", name = "COLLAR", note = "Hers, officially"},
		{id = "dress", name = "DOLL DRESS", note = "Arms up"},
	]},
	{name = "HER FEET", note = "Under them, or in front", color = Color("ffb35c"), actions = [
		{id = "crush", name = "STEPPED ON", note = "On your back, under it", ways = [
			["flat", "JUST HER FOOT"], ["spit", "SHE SPITS FIRST"], ["heel", "HER HEEL"]]},
		{id = "hover", name = "HOVERING FOOT", note = "Stay under it"},
		{id = "nudge", name = "HER TOES", note = "They push you over"},
		{id = "tease", name = "TWO SOLES", note = "Look away"},
		{id = "rag", name = "FOOT RAG", note = "You are the rag", ways = [["calm", "SLOWLY"], ["harsh", "AS A PUNISHMENT"]]},
		{id = "wipe", name = "DOORMAT", note = "She wipes her feet on you"},
		{id = "scrub", name = "SCRUB", note = "Clean her sole by hand", ways = [["side", "ONE ON ITS SIDE"], ["other", "THE OTHER ONE"], ["heels", "BOTH ON THEIR HEELS"], ["open", "BOTH FALLEN OPEN"], ["over", "TOES OVER YOU"]]},
		{id = "lick", name = "LICK IT CLEAN", note = "Clean her sole", ways = [["side", "ONE ON ITS SIDE"], ["other", "THE OTHER ONE"], ["heels", "BOTH ON THEIR HEELS"], ["open", "BOTH FALLEN OPEN"], ["over", "TOES OVER YOU"]]},
		{id = "leash", name = "WALKIES", note = "On a thread", ways = [["ankle", "HER ANKLE"], ["toe", "HER TOE"]]},
	]},
	{name = "GAMES", note = "Losing one costs you", color = Color("6fa8ff"), actions = [
		{id = "music", name = "MUSICAL FEET", note = "Find your square"},
		{id = "redlight", name = "RED LIGHT", note = "Reach her toes"},
		{id = "simon", name = "SIMON SAYS", note = "At the window"},
		{id = "fists", name = "TWO FISTS", note = "Pick a hand", ways = [["treat", "A TREAT IN ONE"], ["both", "BOTH ARE BAD"]]},
	]},
	{name = "PUNISHMENTS", note = "And where else she keeps you", color = Color("a77bff"), actions = [
		{id = "ice", name = "ICE TRAY", note = "Keep moving"},
		{id = "shaker", name = "SHAKER", note = "Brace yourself"},
		{id = "flypaper", name = "FLYPAPER", note = "Tear loose, or wait"},
		{id = "jar", name = "JAR", note = "With her sock"},
		{id = "attic", name = "ATTIC", note = "With her laundry"},
		{id = "shoe", name = "HER BOOT", note = "Laced shut"},
		{id = "bedtime", name = "HER SOCK", note = "Tied shut for the night"},
	]},
	{name = "DOLLHOUSE", note = "While you live there", color = Color("55c9a0"), actions = [
		{id = "order", name = "ORDER", note = "Do as she says", ways = [
			["come", "COME HERE"], ["down", "LIE DOWN"], ["still", "DON'T MOVE"], ["dance", "WAVE AT ME"]]},
		{id = "gift", name = "GIFT", note = "Food and water"},
		{id = "slop", name = "HER LEFTOVERS", note = "Eat them", ways = [["leftover", "FROM HER TEETH"], ["solecrumb", "FROM HER SOLE"]]},
		{id = "spit", name = "BATH", note = "Go to the bathroom"},
		{id = "fetch", name = "OUT OF YOUR ROOM", note = "You start in the living room", ways = [
			["shake", "SHE SHAKES THE HOUSE"], ["drawer", "SHE PULLS THE ROOM OUT"]]},
		{id = "housewarming", name = "HOUSEWARMING", note = "Through the window"},
		{id = "move", name = "MOVING HOUSE", note = "With you inside", ways = [["bedroom", "TO HER BEDROOM"], ["living", "TO THE LIVING ROOM"]]},
	]},
	{name = "YOUR MOUSE HOLE", note = "She has found it", color = Color("ff8f5c"), actions = [
		{id = "nest warn", name = "AT THE WALL", note = "She heard something"},
		{id = "nest eye", name = "HER EYE", note = "She only looks"},
		{id = "nest sock", name = "SOCK IN THE DOOR", note = "Pull the threads out"},
		{id = "nest finger", name = "HER FINGER", note = "Lie flat and still"},
		{id = "nest breath", name = "HER BREATH", note = "Hold on to something"},
		{id = "nest siege", name = "SIEGE", note = "Outlast her"},
		{id = "nest tape", name = "TAPE", note = "Cut your way out"},
		{id = "nest talk", name = "NEIGHBOURS", note = "She talks to you"},
	]},
	{name = "START AND END", note = "Being caught, and her endings", color = Color("ff5470"), actions = [
		{id = "picked up", name = "PICKED UP", note = "From the floor, then home"},
		{id = "carried", name = "CARRIED HOME", note = "You wake up in her hand"},
		{id = "underfoot", name = "STOP ON THE WAY", note = "Down, and under her foot"},
		{id = "end crush", name = "END: HER FOOT", note = "The run is over"},
		{id = "end eat", name = "END: EATEN", note = "The run is over"},
		{id = "end toilet", name = "END: FLUSHED", note = "The run is over"},
	]},
]


## The entry of an action, or {}.
static func find(id: String) -> Dictionary:
	for s: Dictionary in SECTIONS:
		for a: Dictionary in s.actions:
			if a.id == id:
				return a
	return {}


## Its name on a card, with the variant if you asked for one.
static func title(id: String, way := "") -> String:
	var a := find(id)
	for w: Array in a.get("ways", []):
		if w[0] == way:
			return "%s: %s" % [a.name, w[1]]
	return a.get("name", id.to_upper())
