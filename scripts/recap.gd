class_name Recap
extends Node3D
## The card at the end of a run: how many days you survived, what killed you, and what she
## has to say about it. It hangs in the dark in front of your eyes.

const SIZE := Vector2(1.76, 1.36)
const AWAY := 2.2
const LEVEL := 0.6  # radians you may look up or down before the card follows, for playing lying down
const STEEPEST := 1.1
const PLUM := Color("2a1530")
const ROSE := Color("ff7f9f")
const PALE := Color("ffe3ea")
const DIM := Color("c9a9c4")
const FADE := 0.6
const APPEAR := [0.0, 1.0, 2.2, 3.4]  # seconds until the days, the cause, her comment and the button

## The first word that is part of the cause decides what she talks about.
const KINDS := [
	["meat grinder", "grinder"], ["wrung out", "wrung"], ["sick bucket", "bucket"], ["in your sleep", "foot"], ["stitches", "hand"],
	["rotten tooth", "tooth"], ["her needle", "needle"], ["cotton bud", "needle"], ["her glue", "glue"], ["her tape", "tape"],
	["stuck to her sole", "taste"], ["in your cheeks", "taste"], ["step by step", "walkies"], ["yours on it", "stuck"], ["on your eyes", "toe"], ["between her soles", "spun"],
	["wet sole", "wet"], ["flip-flop", "flipflop"], ["pebble", "pebble"], ["foot file", "file"], ["danced on", "dance"], ["foot roller", "roller"], ["in the shower", "drain"],
	["jumping jacks", "workout"], ["like the grape", "science"], ["like the walnut", "science"],
	["kicked across", "kick"], ["her toes", "foot"],
	["inside a toy car", "car"], ["roof of a car", "car"], ["step after step", "car"], ["scraped over", "car"], ["about in a car", "shaken"], ["out of a van", "shaken"], ["a kick", "car"],
	["car crash", "crash"], ["windscreen", "crash"], ["steering wheel", "crash"], ["her finger", "hand"],
	["one step after the other", "walkies"], ["after rolling you", "rolled"],
	["never left", "mind"],
	["musical feet", "game"], ["red light", "game"], ["Simon", "game"], ["ice tray", "game"], ["shaker", "game"], ["flypaper", "game"], ["peeled", "game"],
	["thread", "game"],
	["swallowed", "eaten"], ["spat out", "eaten"], ["teeth", "eaten"], ["deep breath", "breath"], ["sneeze", "sneeze"],
	["flushed", "flushed"], ["wiped up", "wiped"], ["vacuum", "vacuum"], ["washing machine", "washed"],
	["the dishes", "washed up"],
	["thirst", "thirst"], ["hunger", "hunger"], ["infected", "infected"],
	["fall", "fall"], ["a slip", "fall"],
	["sitting down", "sat on"], ["lying down", "sat on"], ["getting up", "sat on"], ["turning over", "sat on"],
	["inside her sock", "sock"],
	["her old boot", "boot"], ["her boot", "boot"],
	["foot", "foot"], ["feet", "foot"], ["toe", "foot"], ["heel", "foot"], ["stepped on", "foot"], ["sole", "foot"],
	["fingers", "hand"], ["clock", "slap"], ["snooze", "slap"], ["shaken out", "hand"], ["first aid", "hand"],
]
const OTHER := "house"  # her traps and everything else that lies around

## If she knew you were there.
const KNOWING := {
	"grinder": ["I made meatballs. Small ones.", "It takes ages to clean that thing."],
	"wrung": ["Not a drop left in you. I checked.", "I hung you over the tap to dry."],
	"bucket": ["I feel SO much better now.", "Never again. I mean the shrimp. Not you."],
	"tooth": ["My tooth stopped hurting. So did you, I guess.", "I got you out with a toothpick in the end."],
	"needle": ["I said hold still.", "It only had to go in a tiny bit."],
	"glue": ["Finally, some quiet.", "I did tell you to stop making that noise."],
	"tape": ["You saw it coming, at least. You had to.", "Your eyes are still open. That's a bit creepy."],
	"taste": ["You missed the best bit.", "My feet have never been this clean."],
	"stuck": ["Some of you is still on there. I left it.", "You came off in the end. Mostly."],
	"toe": ["I only wanted to close your eyes.", "You didn't even blink. Oh. Right."],
	"spun": ["You were the best spinning top I ever had.", "I got a bit carried away. Round and round~"],
	"wet": ["I left footprints all over the house. You're in every one.", "Mopping is so much work. Look what you made me do."],
	"flipflop": ["Slap, slap, slap. The third one was the best.", "You were a better insole than the insole."],
	"pebble": ["I KNEW something was in my slipper.", "You should have been a softer pebble."],
	"file": ["Baby-soft heels. Thank you.", "That was hard skin AND you? Hm."],
	"dance": ["You were right on the beat. Under it, really.", "I never miss a step. You did."],
	"roller": ["You can't imagine how good that felt.", "I didn't even get to the end of the film."],
	"drain": ["So that's why the water wouldn't run off.", "Clean, at least. And very quiet."],
	"workout": ["You didn't even make it to fifty.", "Apart, TOGETHER, apart. How hard can it be?"],
	"kick": ["Goal~", "I only wanted to see how far you'd go.", "You rolled SO well."],
	"science": ["Result: a grape. Definitely a grape.", "I'd need a second one of you to be sure."],
	"car": ["No airbags, huh?", "You can hardly tell which part was the car.", "That parking space was taken. By my foot.", "I kept a wheel. As a souvenir."],
	"shaken": ["I just wanted to see what was rattling in there.", "Like the last mint in the box."],
	"crash": ["Eyes on the ROAD, silly.", "I wasn't even chasing you yet!", "And that's why I don't let you drive."],
	"walkies": ["I told you I wouldn't walk differently for you.", "You were flat by the time I got to the sink.", "The thread held. You didn't.", "I got all my steps in today. All of them on you."],
	"rolled": ["You make a terrible rolling pin.", "Round and round, and then just flat."],
	"sock": ["You chose the sock. I only wore it.", "I could feel you wriggle. And then I couldn't.", "That one goes in the wash now. Thanks."],
	"mind": ["You stopped looking at the door. That's how I knew.", "See? Staying isn't so hard.", "I told you you'd like it here."],
	"game": ["You were so bad at that game.", "I didn't say it was a FAIR game.", "Best of three? ...Hello?"],
	"eaten": ["Tiny. A bit salty. Would snack again.", "You tickled all the way down.", "Oops. I swallowed. I ALWAYS swallow."],
	"breath": ["I just breathed in! That's not even my fault!", "So that's what was in my nose."],
	"sneeze": ["Bless me.", "You're supposed to say bless you."],
	"flushed": ["You waved. That was cute.", "Say hi to the goldfish for me.", "Round and round and gone~"],
	"wiped": ["You were just another crumb in the end.", "Now I need a new sponge."],
	"vacuum": ["I'm not going through that bag to look for you.", "You always did hate cleaning day."],
	"washed": ["Well, at least you're clean now.", "Thirty degrees, gentle cycle. I thought you'd be fine."],
	"washed up": ["I finally do the dishes and THIS happens.", "You were down there the whole time? With the noodles?"],
	"thirst": ["There's a whole tap in the kitchen, silly.", "I would have given you water. You only had to beg."],
	"hunger": ["You could have asked. I drop food all the time.", "Starved, in MY kitchen? That's almost an insult."],
	"infected": ["Eww. You should have washed that.", "I had plasters, you know. In the drawer. Way up there."],
	"fall": ["I heard that from the other room.", "Did you think you'd bounce?", "You climbed all the way up there. For THAT."],
	"sat on": ["Wait. Was that YOU?", "I thought the cushion felt lumpy.", "You picked the worst seat in the house."],
	"foot": ["You're still stuck between my toes, you know.", "I barely even felt it.", "Now I have to wash my foot. Thanks.", "Crunchy."],
	"hand": ["I only squeezed a little.", "You break so EASILY.", "Hm. You were softer than you looked."],
	"slap": ["That was supposed to be my alarm clock.", "Mmh. Five more minutes."],
	"boot": ["I haven't worn those in YEARS.", "Of all the places to hide. Did you SMELL it in there?"],
	"house": ["I didn't even do anything this time!", "Beaten by my furniture. Wow.", "The house got you before I could. Not fair."],
}
## If you were never more to her than a noise, or a bug.
const CLUELESS := {
	"grinder": ["Something's stuck in the grinder."],
	"wrung": ["That cloth was really dirty."],
	"bucket": ["I think I ate something bad."],
	"wet": ["Why are my footprints red?", "I just mopped here! What IS that?"],
	"flipflop": ["Something keeps sticking to my flip-flop."],
	"pebble": ["Finally. That pebble's gone. ...Ew, what's that?"],
	"file": ["That's a lot of dust for one foot."],
	"dance": ["Did something crunch? Whatever, this is my favourite part!", "There's something on my rug. And on my foot."],
	"roller": ["Who spilled jam on my foot roller?"],
	"drain": ["Something's stuck in the drain again. Yuck, hair."],
	"car": ["Ow! Who leaves toy cars lying around?", "Oh no. I liked that little car."],
	"crash": ["Did that toy just drive into the wall by itself?"],
	"shaken": ["Something was rattling in there. It stopped."],
	"kick": ["Did I just kick something?", "Huh. Something went flying."],
	"rolled": ["Something was rolling around under my foot. It stopped.", "There's a pencil under there somewhere. Was."],
	"sock": ["There's something stuck in my sock. Ew.", "Why is my sock wet on the inside?"],
	"foot": ["Eww. What did I just step in?", "Something went crunch. Please let it be cereal.", "Ugh, is that a raisin?"],
	"sat on": ["There's a stain on here. When did THAT happen?", "Did something just pop?"],
	"hand": ["Ugh, what's this on my hand?", "Got it! Stupid bug."],
	"slap": ["Why is the snooze button sticky?"],
	"eaten": ["That crumb had a weird taste.", "Huh. Crunchy."],
	"breath": ["Bleh! I think I breathed in a fly."],
	"wiped": ["Where do all these crumbs come from?"],
	"vacuum": ["Something's rattling in the vacuum cleaner. Oh well."],
	"washed": ["There's a stain on my clean sock. Great."],
	"washed up": ["Something's blocking the drain again."],
	"flushed": ["Was there something in there?"],
	"infected": ["Something smells funny in here."],
	"thirst": ["I should really dust under there some day."],
	"hunger": ["I should really dust under there some day."],
	"fall": ["Hm? Did something drop?"],
	"boot": ["Something fell out of that old boot. Ew. Ew. Ew."],
	"house": ["What was that noise? ...Probably nothing.", "Do I have mice?"],
}
## What she adds about how long you lasted: up to this many whole days.
const LASTING := [
	[0, ["Not even one day? I had PLANS for us.", "I didn't even get to name you."]],
	[2, ["I was only just getting used to you.", "And it was going so well."]],
	[6, ["You lasted longer than I thought.", "I'd started saving crumbs for you."]],
	[INF, ["The house is so quiet now. I hate it.", "Nobody else ever stayed this long."]],
]

static var _last := ""  # she doesn't say the same thing twice in a row

var days := 0  # whole days survived
var cause := ""
var comment := ""

var _parts: Array[Array] = []  # the labels of each step
var _time := 0.0
var _title: Label3D
var _days: Label3D
var _when: Label3D
var _what: Label3D
var _cause: Label3D
var _comment: Label3D
var _who: Label3D
var _button: Label3D


func _init() -> void:
	visible = false
	_plate(SIZE + Vector2(0.03, 0.03), ROSE.darkened(0.25), 116)
	_plate(SIZE, PLUM.darkened(0.35), 117)
	_plate(Vector2(1.5, 0.006), ROSE.darkened(0.4), 118, 0.1)
	_plate(Vector2(1.5, 0.006), ROSE.darkened(0.4), 118, -0.21)
	_title = _label(0.58, 0.05, DIM)
	_days = _label(0.4, 0.17, PALE)
	_when = _label(0.215, 0.055, DIM)
	_what = _label(0.035, 0.05, DIM)
	_cause = _label(-0.095, 0.07, ROSE)
	_comment = _label(-0.385, 0.072, PALE)
	_who = _label(-0.6, 0.055, ROSE)
	_button = _label(-0.78, 0.055, DIM)
	_parts = [[_title, _days, _when], [_what, _cause], [_comment, _who], [_button]]


## `day` is the one you died on, `best` the furthest you ever got, both counted from 1.
## `part` is how much of the day had gone, `aware` whether she knew about you.
func show_run(day: int, best: int, part: float, killer: String, aware: bool, her_name: String, button: String) -> void:
	days = day - 1
	cause = killer
	comment = remark(killer, days, aware)
	var lost := kind_of(killer) == "mind"
	_title.text = "YOU SURVIVED"
	_days.text = "%d %s" % [days, "DAY" if days == 1 else "DAYS"]
	_when.text = "%s on day %d, %s" % ["Lost" if lost else "Died", day, time_of(part)]
	if day > 1:
		_when.text += "   Your best run so far" if day >= best else "   Best: %s" % _count(best - 1)
	elif best > 1:
		_when.text += "   Best: %s" % _count(best - 1)
	_what.text = "WHAT ENDED IT" if lost else "WHAT KILLED YOU"
	_cause.text = killer.left(1).to_upper() + killer.substr(1)
	_comment.text = "\"%s\"" % comment
	_who.text = her_name
	_button.text = "%s: try again" % button
	_time = 0.0
	_fade()
	visible = true


## Everything on the card, for tests.
func words() -> String:
	var all := PackedStringArray()
	for group in _parts:
		for l: Label3D in group:
			all.append(l.text)
	return "\n".join(all)


## In front of the eyes, level unless you look far up or down.
func hang(eyes: Transform3D, ahead: Vector3) -> void:
	var pitch := asin(clampf(-eyes.basis.z.normalized().y, -1.0, 1.0))
	pitch = clampf(pitch, -STEEPEST, STEEPEST) if absf(pitch) > LEVEL else 0.0
	var way := ahead * cos(pitch) + Vector3.UP * sin(pitch)
	transform = Transform3D(Basis.looking_at(way), eyes.origin + way * AWAY)


func _process(dt: float) -> void:
	if visible:
		_time += dt
		_fade()


func _fade() -> void:
	for i in _parts.size():
		var a := clampf((_time - APPEAR[i]) / FADE, 0.0, 1.0)
		for l: Label3D in _parts[i]:
			l.modulate.a = a
			l.outline_modulate.a = a


static func kind_of(killer: String) -> String:
	for k: Array in KINDS:
		if killer.contains(k[0]):
			return k[1]
	return OTHER


## What she says about it.
static func remark(killer: String, whole_days: int, aware: bool) -> String:
	var kind := kind_of(killer)
	if not aware:
		return Talk.instead(_pick(CLUELESS.get(kind, CLUELESS[OTHER])))
	var line := Talk.instead(_pick(KNOWING[kind]))
	if kind == "mind":
		return line
	for l: Array in LASTING:
		if whole_days <= l[0]:
			return line + "\n" + Talk.instead(l[1].pick_random())
	return line


static func _pick(lines: Array) -> String:
	var fresh := lines.filter(func(l: String) -> bool: return l != _last)
	_last = (fresh if not fresh.is_empty() else lines).pick_random()
	return _last


static func time_of(part: float) -> String:
	if part < 0.3:
		return "in the morning"
	if part < 0.6:
		return "in the afternoon"
	return "in the evening" if part < 0.8 else "at night"


static func _count(n: int) -> String:
	return "%d day%s" % [n, "" if n == 1 else "s"]


# --- Building -------------------------------------------------------------

func _plate(size: Vector2, color: Color, priority: int, height := 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.disable_fog = true
	m.albedo_color = color
	m.render_priority = priority
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = m
	var plate := MeshInstance3D.new()
	plate.mesh = quad
	plate.position.y = height
	add_child(plate)


func _label(height: float, letters: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.font_size = 64
	l.pixel_size = letters / 64.0
	l.width = (SIZE.x - 0.16) / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.outline_size = 12
	l.no_depth_test = true
	l.render_priority = 120
	l.outline_render_priority = 119
	l.modulate = color
	l.outline_modulate = PLUM
	l.position.y = height
	add_child(l)
	return l
