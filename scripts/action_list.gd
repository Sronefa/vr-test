class_name ActionList
extends RefCounted
## Everything she can do, for the ACTIONS page of the pause menu. The page builds itself from
## this list: a new category is a new entry in SECTIONS, and a new action is one new line.
## Choosing one starts it, whatever was going on before.
##
##   id       the name of the act in Captivity, of a scene in Captivity.rehearse(), "nest ..."
##            for a plan of AtNest, or "free ..." for one of OutThere
##   name     on its card, `note` what it says when you point at it
##   changed  the version in which this action was added or last changed. UPDATE IT with every
##            change: the newest ones are collected in the category NEW, see newest()
##   ways     the variants you can ask for, as [id, name]. Whoever runs the act gets the chosen
##            one from Captivity.asked_for(), and "" leaves it to her
##
## Its picture is props/actions/<id>.jpg, or <id>_<way>.jpg for a variant, with "_" for spaces.
## tools/action_pictures.gd takes them in the game. tests/action_tests.gd plays all of them,
## and tests/menu_tests.gd fails if a picture, a note or a version is missing.

const PICTURES := "res://props/actions/"
const SECTIONS := [
	{name = "WHILE YOU ARE FREE", note = "She finds you, or thinks she will", color = Color("f07ad0"), actions = [
		{id = "free stare", name = "SHE SEES YOU", changed = "0.48.0", note = "She stops and stares without a word.\nThen she comes for you, or acts as if nothing happened.", ways = [
			["hunt", "SHE COMES FOR YOU"], ["pretend", "SHE PRETENDS"]]},
		{id = "free stomp", name = "STOMP", changed = "0.77.0", note = "She hunts you across the open floor and stamps.\nA late step to the side saves you."},
		{id = "free grab", name = "GRAB", changed = "0.55.0", note = "You stand on her living room table.\nShe bows over it and takes you in her hand."},
		{id = "free feint", name = "FALSE STEP", changed = "0.78.0", note = "You always jump to the same side, and she has noticed.\nShe stamps, stops in the air, and lands where you jump."},
		{id = "free kick", name = "KICK", changed = "0.78.0", note = "Her foot misses you. If you run from it,\nit kicks you across the floor."},
		{id = "free toes", name = "TOE GRAB", changed = "0.78.0", note = "Her foot misses you. If you stay near it, her toes close over you\nand her hand comes down. Pull free while you have the strength."},
		{id = "free back", name = "THE OTHER SIDE", changed = "0.78.0", note = "She taps her foot in front of the thing you hide under.\nThen her hand comes in from behind."},
		{id = "free wait", name = "SHE HAS TIME", changed = "0.78.0", note = "She can't reach you, so she stands there\nuntil you are out of breath."},
		{id = "free ponder", name = "SHE THINKS", changed = "0.78.0", note = "You were there, and now you aren't. She doesn't move at all.\nThen she looks the other way."},
		{id = "free search", name = "SEARCH", changed = "0.48.0", note = "She walks up to where you are, kneels down\nand looks closely."},
		{id = "free sweep", name = "THE WHOLE ROOM", changed = "0.70.0", note = "Too many noises from one room. She looks under every\npiece of furniture in it, one after the other."},
		{id = "free startle", name = "EYES OPEN", changed = "0.70.0", note = "She sees you breathing with your eyes closed. She comes\non tiptoe and puts her face right in front of yours."},
		{id = "free feet", name = "HER FEET IN YOUR MIND", changed = "0.70.0", note = "You breathe with your eyes closed and next to nothing\nleft of your mind. Turn your head away in time."},
		{id = "free ambush", name = "AMBUSH", changed = "0.48.0", note = "She tiptoes to a place you often use\nand waits there without a sound."},
		{id = "free double", name = "DOUBLE BACK", changed = "0.48.0", note = "She says she is leaving, walks off loudly\nand creeps back."},
		{id = "free bait", name = "BAIT", changed = "0.48.0", note = "She lays out food you like and watches it."},
		{id = "free listen", name = "LISTEN", changed = "0.48.0", note = "She stands still and listens.\nShe hears nearly twice as well."},
		{id = "free hum", name = "HUMMING PHONE", changed = "0.78.0", note = "Her phone hums in the kitchen, with her voice.\nShe stands at your way out."},
		{id = "free dumb", name = "PLAYING DUMB", changed = "0.78.0", note = "She searches the wrong place, sighs and gives up.\nShe knew where you were all along."},
		{id = "free let go", name = "SHE LETS YOU GO", changed = "0.78.0", note = "She sees you and only looks. She wants to know where you live.\nLook back for too long, and she comes."},
		{id = "free follow", name = "FOLLOWED", changed = "0.78.0", note = "You got away too easily. She is behind you,\nand stands still when you turn round."},
		{id = "free leave", name = "THE DOOR CLOSES", changed = "0.78.0", note = "She says goodbye and the door falls shut.\nShe is still inside."},
		{id = "free flour", name = "FLOUR", changed = "0.78.0", note = "She sieves flour where she thinks you come out, and reads it later.\nStay out of it, or keep to the wall.", ways = [["lay", "SHE LAYS IT"], ["read", "SHE READS IT"]]},
		{id = "free hour", name = "YOUR USUAL TIME", changed = "0.78.0", note = "She has learned when you go out,\nand is already there."},
		{id = "free weak", name = "YOU ARE HURT", changed = "0.78.0", note = "She saw you bleed. She waits at the next thing\nthat could help you."},
		{id = "free sock", name = "MOVING SOCK", changed = "0.65.0", note = "You are in her sock on the floor, and she saw it move.", ways = [
			["look", "SHE LOOKS INSIDE"], ["trample", "SHE STAMPS ON IT"], ["knot", "SHE TIES IT SHUT"], ["wear", "SHE PUTS IT ON"]]},
		{id = "free shoes", name = "IN HER SHOE", changed = "0.62.0", note = "You hide in her shoe. She picks it up,\nlooks in and shakes you out."},
	]},
	{name = "HER DAY", note = "Chores. She means no harm here, so you can watch", color = Color("6fd0c0"), actions = [
		{id = "free meal", name = "DINNER", changed = "0.55.0", note = "She sits down at the kitchen table and eats.\nYou stand beneath it."},
		{id = "free vacuum", name = "VACUUM", changed = "0.25.0", note = "Up and down the kitchen floor.\nIt sucks in what lies too close."},
		{id = "free laundry", name = "LAUNDRY", changed = "0.15.0", note = "She fetches the basket from the bathroom."},
		{id = "free film", name = "TELEVISION", changed = "0.61.0", note = "Her show is on. She sits down on the sofa\nand puts her feet up."},
		{id = "free bed", name = "BEDTIME", changed = "0.69.0", note = "She goes to bed and falls asleep."},
		{id = "free snack", name = "MIDNIGHT SNACK", changed = "0.25.0", note = "Half asleep to the fridge.\nHalf of what she takes falls down."},
		{id = "free console", name = "THE CONSOLE", changed = "0.62.0", note = "It started by itself.\nShe goes and switches it off."},
		{id = "free boot", name = "OLD BOOT", changed = "0.64.0", note = "She fishes the old boot from under her bed,\nshakes it and changes her mind."},
	]},
	{name = "IN HER HAND", note = "Held in front of her face", color = Color("ff9ec4"), actions = [
		{id = "squeeze", name = "SQUEEZE", changed = "0.70.0", note = "She closes her fingers around you, tighter and tighter."},
		{id = "taste", name = "TASTE", changed = "0.79.0", note = "You go into her mouth. She may play with you,\nchew, swallow you or spit you out.", ways = [
			["head", "HEAD FIRST"], ["legs", "LEGS FIRST"], ["swallowed", "SWALLOWED"], ["finished", "SPAT OUT, STEPPED ON"]]},
		{id = "smear", name = "LICK", changed = "0.79.0", note = "A slow lick from your feet to your face.\nIt sticks to your view."},
		{id = "snot", name = "SNEEZE", changed = "0.70.0", note = "She sneezes all over you."},
		{id = "stare", name = "STARING CONTEST", changed = "0.70.0", note = "You look her in the eyes. Whoever looks away loses."},
		{id = "nurse", name = "BAD NURSE", changed = "0.70.0", note = "She sets your broken leg, badly."},
		{id = "eat limb", name = "EATING A LIMB", changed = "0.78.0", note = "She bites off an arm or a leg and chews it in front of you.\nIt never grows back.", ways = [["leg", "A LEG"], ["arm", "AN ARM"]]},
		{id = "stuffed", name = "STUFFED", changed = "0.78.0", note = "She pushes what she has left over into your mouth, lump by lump,\nand then her sweat."},
		{id = "tongue", name = "THE TONGUE", changed = "0.78.0", note = "She has warned you twice. Now she takes her nail scissors."},
		{id = "bell", name = "BELL", changed = "0.70.0", note = "She ties a bell to your ankle.\nFrom now on she hears you."},
		{id = "collar", name = "COLLAR", changed = "0.70.0", note = "You get a collar with her name on it."},
		{id = "dress", name = "DOLL DRESS", changed = "0.70.0", note = "She puts a frilly dress over your clothes."},
		{id = "tooth", name = "THE ROTTEN TOOTH", changed = "0.79.0", note = "She pushes you into the hole in her back tooth.\nThen she has lunch."},
		{id = "hotcold", name = "HOT AND COLD", changed = "0.79.0", note = "Blindfolded, you crawl to where she says it is warm.\nIt is her mouth, and she eats you."},
		{id = "needle", name = "THE NEEDLE", changed = "0.79.0", note = "The tip of a needle comes closer to your eye for a full minute.\nHold still.", ways = [["miss", "SHE STOPS IN TIME"], ["touch", "IT TOUCHES"]]},
		{id = "bud", name = "COTTON BUD", changed = "0.79.0", note = "She cleans your ear, and doesn't stop where she should."},
		{id = "glue", name = "SHUT UP", changed = "0.79.0", note = "You gagged too loudly, so she glues your lips.\nPull them apart with your hands."},
		{id = "mask", name = "HER SOCK, ALL DAY", changed = "0.79.0", note = "She ties a piece of her worn sock over your nose.\nIt stays on for a day."},
		{id = "five", name = "ALL FIVE", changed = "0.79.0", note = "She takes all five of your senses in one evening,\nand names each one first."},
	]},
	{name = "HER FEET", note = "Under them, or in front", color = Color("ffb35c"), actions = [
		{id = "crush", name = "STEPPED ON", changed = "0.72.0", note = "You lie on your back and her foot comes down on you.", ways = [
			["flat", "JUST HER FOOT"], ["spit", "SHE SPITS FIRST"], ["heel", "HER HEEL"]]},
		{id = "break", name = "SHE BREAKS IT", changed = "0.78.0", note = "You got away too often. She counts the times out loud,\nchooses an arm or a leg, and puts her heel on it.", ways = [["leg", "A LEG"], ["arm", "AN ARM"]]},
		{id = "hover", name = "HOVERING FOOT", changed = "0.72.0", note = "Her foot hangs over you. Stay under it,\nwherever it goes."},
		{id = "nudge", name = "HER TOES", changed = "0.72.0", note = "Her toes push you over the floor, again and again."},
		{id = "tease", name = "TWO SOLES", changed = "0.70.0", note = "She holds both soles in front of you.\nLook away, or they draw you in."},
		{id = "rag", name = "FOOT RAG", changed = "0.72.0", note = "She wipes her dirty feet with you, held in her hand. Now and then she shows them to you.\nAs a punishment she does both, until you pass out.", ways = [["calm", "SLOWLY"], ["harsh", "AS A PUNISHMENT"]]},
		{id = "wipe", name = "DOORMAT", changed = "0.72.0", note = "You lie on the floor and she wipes both feet on you,\nfrom her heel to her toes."},
		{id = "scrub", name = "SCRUB", changed = "0.70.0", note = "You clean her sole with your own hands.\nShe tells you where.", ways = [["side", "ONE ON ITS SIDE"], ["other", "THE OTHER ONE"], ["heels", "BOTH ON THEIR HEELS"], ["open", "BOTH FALLEN OPEN"], ["over", "TOES OVER YOU"]]},
		{id = "lick", name = "LICK IT CLEAN", changed = "0.70.0", note = "You clean her sole with your tongue.", ways = [["side", "ONE ON ITS SIDE"], ["other", "THE OTHER ONE"], ["heels", "BOTH ON THEIR HEELS"], ["open", "BOTH FALLEN OPEN"], ["over", "TOES OVER YOU"]]},
		{id = "ceiling", name = "THE CEILING", changed = "0.77.0", note = "You lie in a shoebox and her sole is the lid.\nEvery sound you make brings it lower.", ways = [["lid", "ONLY THE LID"], ["roll", "SHE ROLLS YOU"]]},
		{id = "book", name = "BOOKMARK", changed = "0.77.0", note = "She reads and holds you between her two soles.\nWhen she turns a page, one of them rolls you to its heel or its toes, and presses."},
		{id = "toes", name = "BETWEEN HER TOES", changed = "0.72.0", note = "Your head is stuck between two of her toes.\nShe squeezes."},
		{id = "nail", name = "UNDER THE NAIL", changed = "0.72.0", note = "Her big toenail comes down on a part of you, slowly.\nWith your neck under it, don't fight.", ways = [["hand", "YOUR HAND"], ["leg", "YOUR LEG"], ["neck", "YOUR NECK"]]},
		{id = "free phone", name = "PHONE CALL", changed = "0.77.0", note = "She stands on you and talks and talks.\nKeep off the open floor when her phone buzzes.", ways = [["plain", "SHE STANDS THERE"], ["roll", "SHE ROLLS YOU"]]},
		{id = "free scale", name = "BATHROOM SCALE", changed = "0.72.0", note = "You are under it. She doesn't believe the number.\nCrawl out while she is off it."},
		{id = "free arch", name = "THE ARCH", changed = "0.77.0", note = "You fit in the hollow of her foot, until she rocks.\nWriggle when her heel is up.", ways = [["plain", "SHE STANDS THERE"], ["roll", "SHE ROLLS YOU"]]},
		{id = "free asleep", name = "SHE FELL ASLEEP", changed = "0.72.0", note = "Her heel hangs over your face and slips.\nWork yourself loose slowly."},
		{id = "free ticklish", name = "TICKLISH", changed = "0.77.0", note = "Her foot rests on you.\nEvery move you make ends in a kick.", ways = [["plain", "SHE STANDS THERE"], ["roll", "SHE ROLLS YOU"]]},
		{id = "cramp", name = "CRAMP", changed = "0.76.0", note = "Your head is between her toes when her foot cramps, and she can't let go.\nRub them with your hands."},
		{id = "workout", name = "WORKOUT", changed = "0.76.0", note = "Fifty jumping jacks, and you are on the mat.\nApart, together, apart: stay out from under her feet."},
		{id = "demo", name = "DEMONSTRATION", changed = "0.76.0", note = "A grape, a walnut, and you.\nWhich one do you think you're like?", ways = [["grape", "LIKE THE GRAPE"], ["walnut", "LIKE THE WALNUT"]]},
		{id = "free wetfloor", name = "WET FLOOR", changed = "0.76.0", note = "Fresh out of the shower. You stick to her wet sole, a bit flatter with every step.\nPull yourself off while her foot is up."},
		{id = "free flipflop", name = "FLIP-FLOP", changed = "0.77.0", note = "You lie on her sandal, under her heel. Light, slap, light, slap.\nCrawl to the edge while it hangs open."},
		{id = "free pebble", name = "PEBBLE", changed = "0.77.0", note = "You are the pebble in her slipper, and she can't be bothered to stop.\nCrawl back to its open end while her heel is up."},
		{id = "free file", name = "FOOT FILE", changed = "0.77.0", note = "You stick to her foot file. Long, slow strokes.\nTear yourself loose while she looks at her heel."},
		{id = "free splinter", name = "SPLINTER", changed = "0.77.0", note = "You are stuck in the hard skin of her heel. She limps, sits down and takes a needle.\nHold still."},
		{id = "free plaster", name = "PLASTER", changed = "0.77.0", note = "You are under the plaster on her blister, for a long time.\nThen she rips it off."},
		{id = "free cream", name = "NIGHT CREAM", changed = "0.77.0", note = "You stick in the cream on her sole, inside her sock, until morning.\nPull at the wool for air."},
		{id = "free dance", name = "THE DANCE", changed = "0.76.0", note = "She dances barefoot to a record. A step comes with every beat,\nand the same steps come round again."},
		{id = "free roller", name = "FOOT ROLLER", changed = "0.76.0", note = "A wooden roller with ridges, forward and back over you, for a whole film.\nCrawl aside while it is at the far end."},
		{id = "free drain", name = "THE DRAIN", changed = "0.76.0", note = "Her heel blocks the drain of the shower with you under it, and the water rises.\nWriggle when she lifts it."},
		{id = "free footbath", name = "FOOT BATH", changed = "0.77.0", note = "Hot, cloudy water and waves. Keep your arms moving.\nWhen the tub is full you can climb out."},
		{id = "free radiator", name = "COLD FEET", changed = "0.76.0", note = "You are between her cold soles and the hot heater.\nWriggle when it gets too hot for her."},
		{id = "free bedend", name = "END OF THE BED", changed = "0.76.0", note = "Under the duvet, in front of her soles, all night. She kicks in her sleep.\nCrawl to the side slowly."},
		{id = "leash", name = "WALKIES", changed = "0.79.0", note = "You are tied to her foot while she goes about her day.\nUnder her toe, every step is on you.", ways = [["ankle", "HER ANKLE"], ["toe", "HER TOE"]]},
		{id = "savour", name = "THE TASTE", changed = "0.79.0", note = "She cleans both feet with your tongue, spot after spot.\nThe taste never goes away."},
		{id = "ear", name = "EAR TO THE SOLE", changed = "0.79.0", note = "Your ear sticks to her sole while she walks.\nAfterwards you always hear her."},
		{id = "blind", name = "TOE ON YOUR EYES", changed = "0.79.0", note = "Her big toe comes down on your eyes, slowly,\nuntil you see colours."},
		{id = "stuck", name = "STUCK CHEEK", changed = "0.79.0", note = "Your cheek dries onto her sole. She walks,\nand then she pulls you off."},
		{id = "spun", name = "SPINNING TOP", changed = "0.79.0", note = "She spins you between her soles, faster and faster.\nYour steps drift for a day."},
	]},
	{name = "TOY CARS", note = "You drive, or you sleep in the back", color = Color("ffd35c"), actions = [
		{id = "free carchase", name = "CAR CHASE", changed = "0.73.0", note = "You sit in the race car, the engine runs, and she has seen you. Her foot stops you like a wall.\nMiss it three times and she gets down and uses her hands."},
		{id = "free carpick", name = "WHO IS DRIVING?", changed = "0.73.0", note = "She picks up the car and looks in through your window.\nThen she shakes you out into her hand."},
		{id = "free cartipped", name = "UPSIDE DOWN", changed = "0.73.0", note = "Your car lies on its roof. Crawl out and she takes you.\nStay inside and she opens the door."},
		{id = "free carplay", name = "VROOM", changed = "0.73.0", note = "She plays with your car, over the floor and up her arm.\nIt ends in a crash."},
		{id = "free cartread", name = "FLAT AS A COIN", changed = "0.73.0", note = "Her bare foot comes down on your car. You lie under the roof\nand push the metal away, or stick to her sole."},
		{id = "free carkick", name = "OUT OF THE WAY", changed = "0.73.0", note = "A toy in her way. She kicks it across the floor."},
		{id = "free van", name = "SOMEBODY IN THE VAN", changed = "0.73.0", note = "You lie in the van with the curtains closed. It tilts,\nthe curtain slides aside, and there is her eye.", ways = [
			["finger", "HER FINGER"], ["swallowed", "INTO HER MOUTH, DOWN"], ["finished", "INTO HER MOUTH, UNDER HER FOOT"], ["spat", "INTO HER MOUTH, KEPT"], ["toilet", "THE TOILET"], ["away", "TIDIED AWAY"]]},
		{id = "free lurk", name = "SHE WAITS OUTSIDE", changed = "0.73.0", note = "You are in the garage, and she stands at your mouse hole without a sound.\nIt begins when you go home."},
	]},
	{name = "GAMES", note = "Losing one costs you", color = Color("6fa8ff"), actions = [
		{id = "music", name = "MUSICAL FEET", changed = "0.79.0", note = "When the music stops, find your square\nbefore her foot comes down."},
		{id = "redlight", name = "RED LIGHT", changed = "0.70.0", note = "Reach her toes, and stand still when she looks."},
		{id = "simon", name = "SIMON SAYS", changed = "0.70.0", note = "Do what Simon says, and only that."},
		{id = "fists", name = "TWO FISTS", changed = "0.70.0", note = "She holds out two fists. Pick one.", ways = [["treat", "A TREAT IN ONE"], ["both", "BOTH ARE BAD"]]},
	]},
	{name = "PUNISHMENTS", note = "And where else she keeps you", color = Color("a77bff"), actions = [
		{id = "ice", name = "ICE TRAY", changed = "0.21.0", note = "An ice tray with walls of frost.\nKeep moving or you freeze."},
		{id = "shaker", name = "SHAKER", changed = "0.61.0", note = "She shakes you in a shaker. Brace yourself against the walls."},
		{id = "flypaper", name = "FLYPAPER", changed = "0.34.0", note = "You stick to flypaper. Tear loose, or wait for her."},
		{id = "jar", name = "JAR", changed = "0.51.0", note = "A closed jar with her worn sock.\nThe air gets worse."},
		{id = "attic", name = "ATTIC", changed = "0.70.0", note = "The attic of the dollhouse, full of her laundry."},
		{id = "shoe", name = "HER BOOT", changed = "0.51.0", note = "She laces you into her boot."},
		{id = "bedtime", name = "HER SOCK", changed = "0.51.0", note = "She ties you into her sock for the night."},
		{id = "tape", name = "EYES OPEN", changed = "0.79.0", note = "She tapes your eyelids open and makes you look at her dirty foot.\nOnly your hands can cover your eyes."},
		{id = "burnt", name = "BURNT OUT", changed = "0.79.0", note = "Face first into the boot she wears every day.\nShe counts your breaths."},
		{id = "alone", name = "DON'T TURN AROUND", changed = "0.79.0", note = "You are alone in the dark and she whispers behind you.\nStand still for two minutes."},
	]},
	{name = "DOLLHOUSE", note = "While you live there", color = Color("55c9a0"), actions = [
		{id = "order", name = "ORDER", changed = "0.70.0", note = "She stands at the window and gives you an order.", ways = [
			["come", "COME HERE"], ["down", "LIE DOWN"], ["still", "DON'T MOVE"], ["dance", "WAVE AT ME"]]},
		{id = "ask", name = "WHERE DO YOU LIVE?", changed = "0.78.0", note = "She stands at the window and asks. Point somewhere and close your hand.\nYou can lie."},
		{id = "gift", name = "GIFT", changed = "0.70.0", note = "She brings you food and water."},
		{id = "slop", name = "HER LEFTOVERS", changed = "0.36.0", note = "She serves you what she has left over. Eat it.", ways = [["leftover", "FROM HER TEETH"], ["solecrumb", "FROM HER SOLE"]]},
		{id = "spit", name = "BATH", changed = "0.41.0", note = "You are filthy. She sends you to the bathroom\nof the dollhouse and washes you, with her spit."},
		{id = "fetch", name = "OUT OF YOUR ROOM", changed = "0.70.0", note = "You left your room. She gets you back into it.", ways = [
			["shake", "SHE SHAKES THE HOUSE"], ["drawer", "SHE PULLS THE ROOM OUT"], ["above", "SHE TAKES THE ROOF OFF"]]},
		{id = "housewarming", name = "HOUSEWARMING", changed = "0.70.0", note = "She puts her face to the window and welcomes you."},
		{id = "move", name = "MOVING HOUSE", changed = "0.69.0", note = "She carries the whole dollhouse to another room,\nwith you inside.", ways = [["bedroom", "TO HER BEDROOM"], ["living", "TO THE LIVING ROOM"]]},
	]},
	{name = "YOUR MOUSE HOLE", note = "She has found it", color = Color("ff8f5c"), actions = [
		{id = "nest warn", name = "AT THE WALL", changed = "0.70.0", note = "She heard something and stops at your wall.\nShe does not find you yet."},
		{id = "nest eye", name = "HER EYE", changed = "0.70.0", note = "She lies down and looks in through your door."},
		{id = "nest sock", name = "SOCK IN THE DOOR", changed = "0.70.0", note = "She stuffs her worn sock into your door and waits.\nPull the threads out."},
		{id = "nest finger", name = "HER HAND", changed = "0.72.0", note = "Her hand feels its way through your home.\nLie flat and still. Touch it, and it has you."},
		{id = "nest breath", name = "HER BREATH", changed = "0.70.0", note = "She breathes into your home, in and out.\nHold on to something."},
		{id = "nest siege", name = "SIEGE", changed = "0.70.0", note = "She sits down in front of the door until you come out.\nOutlast her."},
		{id = "nest tape", name = "TAPE", changed = "0.70.0", note = "She tapes your door shut. Cut your way out."},
		{id = "nest talk", name = "NEIGHBOURS", changed = "0.70.0", note = "She lies down outside and talks to you."},
	]},
	{name = "THE HEAVY ONES", note = "In a run you see one of them at most", color = Color("b3203a"), actions = [
		{id = "awake", name = "AWAKE", changed = "0.80.0", note = "Your body sleeps and you don't. You can turn your head,\nand that is all.", ways = [["scissors", "HER SCISSORS"], ["fingers", "HER FINGERS"], ["feet", "HER FEET"]]},
		{id = "dried on", name = "DRIED ON", changed = "0.80.0", note = "Your own blood glues you to her sole.\nShe peels you off, slowly."},
		{id = "sewn back", name = "SEWN BACK ON", changed = "0.80.0", note = "She has kept what you lost, and she has a needle.\nIt isn't quite the way it was."},
		{id = "dinner", name = "SHE HAS COOKED", changed = "0.80.0", note = "You have lost a leg, and she is so kind to you.\nWarm meat, in small bites."},
		{id = "good day", name = "THE GOOD DAY", changed = "0.80.0", note = "Real food, a warm bath, and nothing hurts any more.\nA whole day long."},
		{id = "last visit", name = "THE LAST VISIT", changed = "0.80.0", note = "Once all hope is gone, any visit can be this one.\nThe run is over."},
		{id = "false end", name = "THIS IS THE MENU", changed = "0.80.0", note = "You died. Read the card, and choose how she behaves."},
		{id = "insole", name = "THE INSOLE", changed = "0.80.0", note = "The end of your mind: you are never let go again.\nHold A to let go yourself.", ways = [
			["teeth", "YOUR TEETH"], ["arms", "YOUR ARMS"], ["needle", "THE NEEDLE"], ["try", "SHE TRIES YOU ON"], ["day", "A DAY IN HER BOOT"],
			["rag", "TORN OUT: THE RAG"], ["chew", "TORN OUT: CHEWED"], ["stuffing", "TORN OUT: STUFFED"], ["wash", "TORN OUT: THE WASH"],
			["clippers", "TORN OUT: TOO LONG"], ["polish", "TORN OUT: NAIL POLISH"], ["tongue", "TORN OUT: YOUR TONGUE"], ["ribs", "TORN OUT: YOUR RIBS"]]},
	]},
	{name = "START AND END", note = "Being caught, and her endings", color = Color("ff5470"), actions = [
		{id = "picked up", name = "PICKED UP", changed = "0.62.0", note = "She picks you up from the floor and carries you home."},
		{id = "carried", name = "CARRIED HOME", changed = "0.62.0", note = "You wake up in her hand, on the way to the dollhouse."},
		{id = "underfoot", name = "STOP ON THE WAY", changed = "0.72.0", note = "She puts you down on the way, under her foot."},
		{id = "end crush", name = "END: HER FOOT", changed = "0.72.0", note = "She ends it with her foot. The run is over."},
		{id = "end eat", name = "END: EATEN", changed = "0.79.0", note = "She ends it with her mouth. The run is over."},
		{id = "end toilet", name = "END: FLUSHED", changed = "0.62.0", note = "She ends it over the bathroom drain. The run is over."},
		{id = "end grinder", name = "END: THE GRINDER", changed = "0.80.0", note = "She has found her meat grinder. Feet first.\nThe run is over."},
		{id = "end wrung", name = "END: WRUNG OUT", changed = "0.80.0", note = "She wrings you out like a cloth.\nThe run is over."},
		{id = "end bites", name = "END: BITE BY BITE", changed = "0.80.0", note = "One limb after the other, and then the rest.\nThe run is over."},
		{id = "end toes", name = "END: ONE TOE AT A TIME", changed = "0.80.0", note = "Every one of her toes gets a part of you.\nThe run is over."},
		{id = "end heel", name = "END: HER HEEL", changed = "0.80.0", note = "Only the heel. All of her stands on it.\nThe run is over."},
		{id = "end throat", name = "END: ALL THE WAY DOWN", changed = "0.80.0", note = "She doesn't chew. It takes a long time.\nThe run is over."},
		{id = "end tongue", name = "END: HER TONGUE", changed = "0.80.0", note = "It plays with every part of you before her teeth get it.\nThe run is over."},
		{id = "end spat", name = "END: CHEWED UP", changed = "0.80.0", note = "She chews you soft, spits you out and steps on it.\nThe run is over."},
		{id = "end bucket", name = "END: THE BUCKET", changed = "0.80.0", note = "She doesn't feel well, and you are in the bucket.\nThe run is over."},
		{id = "end toy", name = "END: HER TOY", changed = "0.78.0", note = "No arms and no legs left. She doesn't let you die.\nThis goes on until you stop.", ways = [["voice", "YOU CAN STILL CRY"], ["mute", "WITHOUT YOUR TONGUE"]]},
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


## Where its picture is. A variant without one of its own shares that of the action.
static func picture(id: String, way := "") -> String:
	var file := PICTURES + id.replace(" ", "_") + ".jpg"
	var own := PICTURES + (id + "_" + way).replace(" ", "_") + ".jpg"
	return own if way != "" and ResourceLoader.exists(own) else file


## The last version in which any of her actions changed.
static func newest() -> String:
	var last := "0"
	for s: Dictionary in SECTIONS:
		for a: Dictionary in s.actions:
			if later(a.changed, last):
				last = a.changed
	return last


static func later(a: String, b: String) -> bool:
	var one := a.split(".")
	var other := b.split(".")
	for i in maxi(one.size(), other.size()):
		var x := int(one[i]) if i < one.size() else 0
		var y := int(other[i]) if i < other.size() else 0
		if x != y:
			return x > y
	return false
